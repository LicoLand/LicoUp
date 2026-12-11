import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { createHash, createPrivateKey, generateKeyPairSync, sign, verify } from "node:crypto";
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import { stampLocalMacosBundle, macosCustodyHelperPaths } from "../../../apps/desktop/scripts/package-client/macos/metadata.mjs";
import { preparePortableManifest } from "../../../apps/desktop/scripts/package-client/portable-manifest.mjs";
import { clientProductIdentity } from "../../../apps/desktop/scripts/package-client/product-identity.mjs";
import { verifyMacosCustodyHelper } from "../../../apps/desktop/scripts/verify-macos-client-bundle.mjs";
import { canonicalJson } from "../lib/client-release-artifact-digest/helpers.mjs";
import { profileForBranch, releaseProfile, workspace } from "./profile.mjs";
import { writeUpdateManifest } from "./write-update-manifest.mjs";

function sandbox(t) {
  const root = mkdtempSync(path.join(os.tmpdir(), "client-release-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  return root;
}

function signingFixture(t, track) {
  const root = sandbox(t);
  const profile = releaseProfile(track);
  const identity = clientProductIdentity({ releaseTrack: track });
  const tag = profile.github.tagTemplate.replace("{version}", identity.productVersion);
  const args = ["--tag", tag, "--repository", profile.github.repository, "--version", identity.productVersion];
  const artifactPath = (role) => path.join(root, profile.artifacts.find((a) => a.role === role).path);
  const archive = artifactPath("update-archive");
  const manifest = artifactPath("update-manifest");
  mkdirSync(path.dirname(archive), { recursive: true });
  const content = Buffer.from("synthetic archive");
  writeFileSync(archive, content);
  mkdirSync(path.join(root, "tools/release-plane"), { recursive: true });
  const config = `tools/release-plane/macos-direct-arm64${track === "nightly" ? "-nightly" : ""}.json`;
  copyFileSync(path.join(workspace, config), path.join(root, config));
  const keysFile = path.join(root, "tools/client-update-public-keys.json");
  const keys = {};
  const env = {};
  const publicKeys = {};
  for (const [role, variable] of [["offline-root", "LICO_UPDATE_OFFLINE_ROOT_KEY"],
    ["online-channel-stable", "LICO_UPDATE_ONLINE_SIGNING_KEY"]]) {
    const { privateKey, publicKey } = generateKeyPairSync("ed25519");
    const id = `${role}-test`;
    keys[id] = { publicKey: Buffer.from(publicKey.export({ format: "jwk" }).x, "base64url").toString("base64") };
    publicKeys[id] = publicKey;
    env[variable] = privateKey.export({ format: "pem", type: "pkcs8" });
  }
  writeFileSync(keysFile, JSON.stringify({ keys }));
  return { root, args, content, env, publicKeys, manifest };
}

function portableManifest(root, releaseTrack) {
  return preparePortableManifest({}, [], [], {
    root, portableDataDir: path.join(root, "portable-data"), flutterExecutable: path.join(root, "licoup"),
  }, { configPath: path.join(workspace, "apps/desktop/packaging.modules.json"), platform: "linux", mode: "release",
    releaseTrack, releaseSourceStateDigest: `sha256:${"0".repeat(64)}` });
}

const productionCli = process.env.LICOUP_CLI_BIN;

function resolveInteropPair() {
  let { LICOUP_INTEROP_VERIFIER: verifier, LICOUP_INTEROP_SIGNERS: signers } = process.env;
  if (verifier || signers) {
    assert.ok(verifier && signers, "Set both LICOUP_INTEROP_VERIFIER and LICOUP_INTEROP_SIGNERS to paired outputs");
  } else if (productionCli && existsSync(productionCli)) {
    const git = spawnSync("git", ["-C", path.dirname(realpathSync(productionCli)), "rev-parse", "--show-toplevel"], { encoding: "utf8" });
    const repo = git.status === 0 ? git.stdout.trim() : null;
    if (repo && existsSync(path.join(repo, "tools/scripts/build-interop-verifier.rs")) && existsSync(path.join(repo, "build"))) {
      const build = path.join(repo, "build");
      const dirs = readdirSync(build, { withFileTypes: true }).filter((d) => d.isDirectory() && d.name.startsWith("interop-test-only-"));
      if (dirs.length === 1) {
        verifier = path.join(build, dirs[0].name, "licoup-interop-test-only");
        signers = path.join(build, dirs[0].name, "interop-test-signers.json");
      }
    }
  }
  if (!verifier || !signers) return null;
  const document = JSON.parse(readFileSync(signers, "utf8"));
  assert.equal(document.testOnly, true);
  assert.equal(document.offlineRootKeyId, "offline-root-interop-test");
  assert.equal(document.onlineSigningKeyId, "online-channel-interop-test");
  return { verifier, document };
}

const interopPair = resolveInteropPair();

function signInteropManifest(manifest, { offlineRootKeyId, onlineSigningKeyId, keys }) {
  const body = JSON.parse(readFileSync(manifest));
  // The verifier pins a test-only online role ID that the production signer must not accept.
  delete body.signatures;
  body.releaseTrackPolicy = { ...body.releaseTrackPolicy, offlineRootKeyId, onlineSigningKeyId };
  const bytes = Buffer.from(canonicalJson(body), "utf8");
  const signatures = [offlineRootKeyId, onlineSigningKeyId].map((keyId) => {
    const { publicKey, seedBase64 } = keys[keyId];
    const key = createPrivateKey({ format: "jwk", key: { kty: "OKP", crv: "Ed25519",
      d: Buffer.from(seedBase64, "base64").toString("base64url"), x: Buffer.from(publicKey, "base64").toString("base64url") } });
    return { keyId, algorithm: "Ed25519", signature: sign(null, bytes, key).toString("base64") };
  });
  writeFileSync(manifest, JSON.stringify({ ...body, signatures }));
}

function desktopCli(root, binary, track) {
  const contents = path.join(root, "LicoUp.app/Contents");
  const cli = path.join(contents, "MacOS/licoup");
  const home = path.join(root, "home"), data = path.join(root, "data"), state = path.join(root, "state");
  for (const dir of [path.dirname(cli), home, data, state]) mkdirSync(dir, { recursive: true, mode: 0o700 });
  copyFileSync(binary, cli);
  writeFileSync(path.join(contents, "Info.plist"), `<plist version="1.0"><dict>
<key>CFBundleShortVersionString</key><string>0.0.1</string>
<key>LicoReleaseTrack</key><string>${track}</string></dict></plist>`);
  return (action, ...options) => {
    const result = spawnSync(cli, ["update", action, "--source", "local", "--state-root", state,
      "--target-release-track", track, ...options, "--json"], { cwd: root, encoding: "utf8",
      env: { PATH: process.env.PATH, HOME: home, USERPROFILE: home, LICOUP_HOME: data } });
    if (result.error) throw result.error;
    assert.equal(result.signal, null, result.stderr);
    return { status: result.status, body: JSON.parse(result.stdout) };
  };
}

test("product identity defaults to stable for clean versions and nightly for prereleases", (t) => {
  const manifest = path.join(sandbox(t), "client-version.json");
  const env = process.env.LICO_CLIENT_RELEASE_TRACK;
  t.after(() => {
    if (env === undefined) delete process.env.LICO_CLIENT_RELEASE_TRACK;
    else process.env.LICO_CLIENT_RELEASE_TRACK = env;
  });
  delete process.env.LICO_CLIENT_RELEASE_TRACK;
  for (const [productVersion, track] of [["1.2.3-nightly.1", "nightly"], ["1.2.3", "stable"]]) {
    writeFileSync(manifest, JSON.stringify({ schemaVersion: "v0.0.1:client-version-manifest-1", productVersion, buildNumber: 1 }));
    assert.equal(clientProductIdentity(undefined, manifest).releaseTrack, track);
  }
  process.env.LICO_CLIENT_RELEASE_TRACK = "nightly";
  assert.equal(clientProductIdentity(undefined, manifest).releaseTrack, "nightly");
  assert.equal(clientProductIdentity({ releaseTrack: "stable" }, manifest).releaseTrack, "stable");
});

for (const [releaseTrack, branch] of [["nightly", "nightly"], ["stable", "release"]]) {
  test(`${releaseTrack} verifies origin/${branch} without a branch cleanup target`, () => {
    const profile = releaseProfile(releaseTrack);
    assert.deepEqual(profile.source, { branch, remote: "origin", requiredChecks: ["verify"] });
    assert.equal(profile.candidate, undefined);
    assert.equal(profile.cleanup, undefined);
    assert.equal(profileForBranch(branch).track, releaseTrack);
    assert.throws(() => profileForBranch("main"), /Build requires the configured source branch/);
    assert.throws(() => profileForBranch(undefined), /Build requires the configured source branch/);
  });

  test(`${releaseTrack} release binds both roles to the archive and selected profile`, (t) => {
    const { root, args, content, env, publicKeys, manifest } = signingFixture(t, releaseTrack);
    assert.throws(() => writeUpdateManifest(args, root, { ...env, LICO_UPDATE_OFFLINE_ROOT_KEY: env.LICO_UPDATE_ONLINE_SIGNING_KEY }), /Untrusted/);
    writeUpdateManifest(args, root, env);
    const { signatures, ...body } = JSON.parse(readFileSync(manifest));
    assert.equal(body.releaseTrack, releaseTrack);
    const artifact = body.releases[0].artifacts[0];
    assert.equal(artifact.sha256, `sha256:${createHash("sha256").update(content).digest("hex")}`);
    assert.equal(artifact.size, content.length);
    assert.equal(artifact.url, `https://github.com/LicoLand/LicoUp/releases/download/${args[1]}/${artifact.fileName}`);
    assert.deepEqual(signatures.map((s) => s.keyId), Object.keys(publicKeys));
    for (const { keyId, signature } of signatures) {
      assert.ok(verify(null, Buffer.from(canonicalJson(body)), publicKeys[keyId], Buffer.from(signature, "base64")));
    }
  });

  test(`${releaseTrack} product identity survives macOS and portable packaging`, { skip: process.platform !== "darwin" }, async (t) => {
    const root = sandbox(t);
    const app = path.join(root, "LicoUp.app");
    const helper = macosCustodyHelperPaths(app);
    mkdirSync(path.dirname(helper.executablePath), { recursive: true });
    writeFileSync(helper.executablePath, "fixture");
    const mainInfo = path.join(app, "Contents/Info.plist");
    execFileSync("/usr/bin/plutil", ["-create", "binary1", mainInfo]);
    stampLocalMacosBundle(app, { releaseTrack });
    const identity = clientProductIdentity({ releaseTrack });
    assert.deepEqual(await verifyMacosCustodyHelper(app, { identity, architectures: () => ["arm64"] }), []);
    for (const file of [mainInfo, helper.infoPath]) {
      const plist = JSON.parse(execFileSync("/usr/bin/plutil", ["-convert", "json", "-o", "-", file]));
      assert.equal(plist.CFBundleShortVersionString, identity.productVersion);
      assert.equal(plist.CFBundleVersion, String(identity.buildNumber));
      assert.equal(plist.LicoReleaseTrack, releaseTrack);
    }
    const manifest = portableManifest(root, releaseTrack);
    const record = JSON.parse(readFileSync(manifest));
    for (const [key, value] of Object.entries(identity)) assert.equal(record[key], value);
    assert.throws(() => clientProductIdentity({ releaseTrack: "other" }));
  });

  test(`${releaseTrack} production CLI enforces bundle track and rejects untrusted manifest`, {
    skip: !productionCli ? "No LICOUP_CLI_BIN configured" : false,
  }, (t) => {
    const { root, args, env, manifest } = signingFixture(t, releaseTrack);
    writeUpdateManifest(args, root, env);
    const production = desktopCli(path.join(root, "production"), productionCli, releaseTrack);
    const identity = production("status");
    assert.equal(identity.status, 0, JSON.stringify(identity.body));
    assert.equal(identity.body.runningReleaseTrack, releaseTrack);
    const rejected = production("check", "--manifest-path", manifest);
    assert.equal(rejected.status, 1);
    assert.equal(rejected.body.ok, false);
    assert.equal(rejected.body.error.stage, "stdio_rpc/response");
  });

  test(`${releaseTrack} manifest passes the Rust interop verifier and a tampered digest fails`, {
    skip: !interopPair ? "No test-only interop verifier/signer pair configured" : false,
  }, (t) => {
    const { verifier, document: signers } = interopPair;
    const { root, args, env, manifest } = signingFixture(t, releaseTrack);
    writeUpdateManifest(args, root, env);
    signInteropManifest(manifest, signers);
    const cli = desktopCli(path.join(root, "verifier"), verifier, releaseTrack);
    const check = () => cli("check", "--manifest-path", manifest);
    const { status, body: verified } = check();
    assert.equal(status, 0, JSON.stringify(verified));
    assert.equal(verified.ok, true);
    assert.equal(verified.runningReleaseTrack, releaseTrack);
    assert.equal(verified.targetReleaseTrack, releaseTrack);
    t.diagnostic(`CLI ${releaseTrack}: ${verified.phase}, running ${verified.runningVersion}, ` +
      `available ${verified.availableVersion || "none"}, ${verified.verifiedKeyIds.length} verified keys`);
    assert.deepEqual(verified.verifiedKeyIds, [signers.offlineRootKeyId, signers.onlineSigningKeyId]);
    const document = JSON.parse(readFileSync(manifest));
    document.releases[0].artifacts[0].sha256 = `sha256:${"0".repeat(64)}`;
    writeFileSync(manifest, JSON.stringify(document));
    const tampered = check();
    assert.equal(tampered.status, 1);
    assert.equal(tampered.body.ok, false);
    assert.equal(tampered.body.error.stage, "stdio_rpc/response");
  });
}
