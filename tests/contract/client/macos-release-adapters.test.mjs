import assert from 'node:assert/strict';
import test from 'node:test';
import { mkdir, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import path from 'node:path';
import { gateSource } from '../../../tools/scripts/macos-release/gate-source.mjs';
import { gateReleasePolicy } from '../../../tools/scripts/macos-release/gate-release-policy.mjs';
import { build } from '../../../tools/scripts/macos-release/build.mjs';
import { writeUpdateManifest } from '../../../tools/scripts/macos-release/write-update-manifest.mjs';
const syntheticValue = (label) => `${label}-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;

const sv_synthetic = syntheticValue('synthetic');
const execFileAsync = promisify(execFile);

const document = JSON.parse(await readFile('tools/client-version.json'));
const publicKeys = JSON.parse(await readFile('tools/client-update-public-keys.json'));
const [offlineRootKeyId, onlineSigningKeyId] = Object.keys(publicKeys.keys || {});
const argv = ['--tag', `v${document.productVersion}`, '--repository', 'LicoLand/LicoUp', '--version', document.productVersion];
const unsignedEnv = () => ({
  LICO_UPDATE_MANIFEST_UNSIGNED: '1',
  LICO_UPDATE_AUTHORIZATION_DIGEST: `sha256:${'a'.repeat(64)}`,
  LICO_UPDATE_OFFLINE_ROOT_KEY_ID: offlineRootKeyId,
  LICO_UPDATE_ONLINE_SIGNING_KEY_ID: onlineSigningKeyId,
});

test('four adapters delegate once and force stable build track', async () => {
  const calls = [], run = async (...args) => calls.push(args);
  await gateSource({ run }); await gateReleasePolicy({ run });
  await build({ run, env: { LICO_CLIENT_RELEASE_TRACK: 'nightly' } });
  await writeUpdateManifest({
    run,
    argv,
    env: {
      ...unsignedEnv(),
      LICO_UPDATE_OFFLINE_ROOT_KEY: sv_synthetic,
      LICO_UPDATE_ONLINE_SIGNING_KEY: sv_synthetic,
    },
  });
  assert.deepEqual(calls.slice(0, 3).map(call => call[1]), [
    ['run', 'client:gate:source'], ['run', 'client:gate:release-policy'], ['run', 'client:build', '--', '--platform', 'macos']]);
  assert.equal(calls[2][2].env.LICO_CLIENT_RELEASE_TRACK, 'stable');
  assert.ok(calls.every(call => call[2].cwd === process.cwd() || call[2].cwd === `${process.cwd()}/`));
  assert.deepEqual(calls[3][1], ['tools/scripts/client-update-manifest.mjs', '--assets', 'build/release-plane',
    '--tag', `v${document.productVersion}`, '--repo', 'LicoLand/LicoUp', '--targets', 'macos-direct-arm64',
    '--release-track', 'stable', '--minimum-supported-version', '0.0.0']);
  assert.equal(calls[3][2].env.LICO_UPDATE_MANIFEST_UNSIGNED, '1');
  assert.equal(calls[3][2].env.LICO_UPDATE_AUTHORIZATION_DIGEST, `sha256:${'a'.repeat(64)}`);
  assert.equal(calls[3][2].env.LICO_UPDATE_OFFLINE_ROOT_KEY, undefined);
  assert.equal(calls[3][2].env.LICO_UPDATE_ONLINE_SIGNING_KEY, undefined);
});
test('adapters propagate first failure and reject mismatched source or unsigned contract', async () => {
  let calls = 0; const run = async () => { calls++; throw new Error('synthetic failure'); };
  for (const adapter of [gateSource, gateReleasePolicy, build]) await assert.rejects(adapter({ run }));
  assert.equal(calls, 3);
  await assert.rejects(writeUpdateManifest({ argv: [...argv.slice(0, 5), '9.9.9'], run, env: unsignedEnv() }));
  await assert.rejects(writeUpdateManifest({ argv, run, env: { ...unsignedEnv(), LICO_UPDATE_AUTHORIZATION_DIGEST: 'wrong-authority' } }));
  await assert.rejects(writeUpdateManifest({ argv, run, env: { ...unsignedEnv(), LICO_UPDATE_OFFLINE_ROOT_KEY_ID: 'unknown-root' } }));
  await assert.rejects(writeUpdateManifest({ argv, run, env: { LICO_UPDATE_OFFLINE_ROOT_KEY: sv_synthetic, LICO_UPDATE_ONLINE_SIGNING_KEY: sv_synthetic } }));
  assert.equal(calls, 3);
});

test('unsigned producer emits the authorization-bound manifest without signatures or private keys', async () => {
  await mkdir(path.join(process.cwd(), 'build'), { recursive: true });
  const assets = await mkdtemp(path.join(process.cwd(), 'build/update-manifest-producer-'));
  try {
    await writeFile(path.join(assets, 'LicoUp-macos-arm64-update.zip'), 'synthetic-update-bytes');
    const args = ['tools/scripts/client-update-manifest.mjs', '--assets', path.relative(process.cwd(), assets),
      '--tag', `v${document.productVersion}`, '--repo', 'LicoLand/LicoUp', '--targets', 'macos-direct-arm64',
      '--release-track', 'stable', '--minimum-supported-version', '0.0.0'];
    await execFileAsync(process.execPath, args, {
      cwd: process.cwd(),
      env: { PATH: process.env.PATH, ...unsignedEnv() },
    });
    const manifest = JSON.parse(await readFile(path.join(assets, 'LicoUp-update-manifest.json'), 'utf8'));
    assert.equal(manifest.signatures, undefined);
    assert.equal(manifest.releaseTrackPolicy.offlineRootKeyId, offlineRootKeyId);
    assert.equal(manifest.releaseTrackPolicy.onlineSigningKeyId, onlineSigningKeyId);
    assert.equal(manifest.releases[0].authorizationDigest, `sha256:${'a'.repeat(64)}`);
    await assert.rejects(execFileAsync(process.execPath, args, {
      cwd: process.cwd(),
      env: { PATH: process.env.PATH, ...unsignedEnv(), LICO_UPDATE_OFFLINE_ROOT_KEY: sv_synthetic },
    }));
  } finally {
    await rm(assets, { recursive: true, force: true });
  }
});
