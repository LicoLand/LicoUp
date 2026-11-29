#!/usr/bin/env node
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { entry, execute, workspace } from './adapter.mjs';

const UPDATE_PRIVATE_KEY_NAMES = ['LICO_UPDATE_OFFLINE_ROOT_KEY', 'LICO_UPDATE_ONLINE_SIGNING_KEY'];
const DIGEST_PATTERN = /^sha256:[a-f0-9]{64}$/u;

function keyIdKnown(document, keyId) {
  return Object.prototype.hasOwnProperty.call(document.keys || {}, keyId);
}

export async function writeUpdateManifest({ argv = process.argv.slice(2), run = execute, cwd = workspace, env = process.env } = {}) {
  if (argv.length !== 6 || argv[0] !== '--tag' || argv[2] !== '--repository' || argv[4] !== '--version') throw new Error('adapter_contract_invalid');
  const [, tag, , repository, , version] = argv;
  const document = JSON.parse(await readFile(path.join(cwd, 'tools/client-version.json'), 'utf8'));
  const publicKeys = JSON.parse(await readFile(path.join(cwd, 'tools/client-update-public-keys.json'), 'utf8'));
  const offlineRootKeyId = env.LICO_UPDATE_OFFLINE_ROOT_KEY_ID || '';
  const onlineSigningKeyId = env.LICO_UPDATE_ONLINE_SIGNING_KEY_ID || '';
  if (version !== document.productVersion || tag !== `v${version}` || repository !== 'LicoLand/LicoUp' ||
      env.LICO_UPDATE_MANIFEST_UNSIGNED !== '1' ||
      !DIGEST_PATTERN.test(env.LICO_UPDATE_AUTHORIZATION_DIGEST || '') ||
      !offlineRootKeyId || !onlineSigningKeyId || offlineRootKeyId === onlineSigningKeyId ||
      !keyIdKnown(publicKeys, offlineRootKeyId) || !keyIdKnown(publicKeys, onlineSigningKeyId)) {
    throw new Error('adapter_contract_invalid');
  }
  const childEnv = { ...env };
  for (const name of UPDATE_PRIVATE_KEY_NAMES) delete childEnv[name];
  await run(process.execPath, ['tools/scripts/client-update-manifest.mjs', '--assets', 'build/release-plane',
    '--tag', tag, '--repo', repository, '--targets', 'macos-direct-arm64', '--release-track', 'stable',
    '--minimum-supported-version', '0.0.0'], { cwd, env: childEnv });
}
await entry(import.meta.url, writeUpdateManifest);
