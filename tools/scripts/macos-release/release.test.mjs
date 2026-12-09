import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { createHash, generateKeyPairSync, verify } from "node:crypto";
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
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
  return { root, args, content, env, keysFile, publicKeys, manifest };
}

for (const releaseTrack of ["nightly", "stable"]) {
  test(`${releaseTrack} release binds both roles to the archive and selected profile`, (t) => {
    const { root, args, content, env, publicKeys, manifest } = signingFixture(t, releaseTrack);
    const profile = releaseProfile(releaseTrack);
    assert.equal(profileForBranch(profile.candidate.branch).track, releaseTrack);
    assert.equal(profileForBranch(profile.source.branch).track, releaseTrack);
    assert.throws(() => profileForBranch("main"));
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
    const manifest = preparePortableManifest({}, [], [], {
      root, portableDataDir: path.join(root, "portable-data"), flutterExecutable: path.join(root, "licoup"),
    }, { configPath: path.join(workspace, "apps/desktop/packaging.modules.json"), platform: "linux", mode: "release",
      releaseTrack, releaseSourceStateDigest: `sha256:${"0".repeat(64)}` });
    const record = JSON.parse(readFileSync(manifest));
    for (const [key, value] of Object.entries(identity)) assert.equal(record[key], value);
    assert.throws(() => clientProductIdentity({ releaseTrack: "other" }));
  });

  test(`${releaseTrack} manifest passes the Rust CLI and a tampered digest fails`, { skip: !process.env.LICOUP_CLI_BIN }, (t) => {
    const { root, args, env, keysFile, manifest } = signingFixture(t, releaseTrack);
    writeUpdateManifest(args, root, env);
    const check = () => spawnSync(process.env.LICOUP_CLI_BIN, ["update", "check", "--source", "local",
      "--target-release-track", releaseTrack, "--manifest-path", manifest, "--public-keys-path", keysFile,
      "--state-root", root, "--json"], { cwd: root, encoding: "utf8",
      env: { ...process.env, LICOUP_HOME: process.env.LICOUP_HOME || root } });
    const result = check();
    assert.equal(result.status, 0, result.stderr);
    const verified = JSON.parse(result.stdout);
    assert.equal(verified.ok, true);
    assert.equal(verified.targetReleaseTrack, releaseTrack);
    t.diagnostic(`CLI ${releaseTrack}: ${verified.phase}, running ${verified.runningVersion}, ` +
      `available ${verified.availableVersion || "none"}, ${verified.verifiedKeyIds.length} verified keys`);
    assert.deepEqual(verified.verifiedKeyIds, ["offline-root-test", "online-channel-stable-test"]);
    const document = JSON.parse(readFileSync(manifest));
    document.releases[0].artifacts[0].sha256 = `sha256:${"0".repeat(64)}`;
    writeFileSync(manifest, JSON.stringify(document));
    assert.notEqual(check().status, 0);
  });
}
