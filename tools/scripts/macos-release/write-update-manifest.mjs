import { readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { clientProductIdentity } from "../../../apps/desktop/scripts/package-client/product-identity.mjs";
import { signClientRelease } from "../client-update-manifest.mjs";
import { resolveContainedExistingPath, stableHashFileSnapshot } from "../lib/client-release-artifact-digest.mjs";
import { loadClientReleaseTargetCatalog } from "../lib/client-release-targets.mjs";
import { releaseProfile, workspace } from "./profile.mjs";

export function writeUpdateManifest(argv, root = workspace, env = process.env) {
  if (argv.length !== 6 || argv[0] !== "--tag" || argv[2] !== "--repository" || argv[4] !== "--version") {
    throw new Error("Expected --tag TAG --repository REPO --version VERSION");
  }
  const [, tag, , repository, , version] = argv;
  const config = releaseProfile(tag === "nightly" ? "nightly" : "stable", root);
  const { productVersion, releaseTrack } = clientProductIdentity({ releaseTrack: config.track });
  if (repository !== config.github.repository || version !== productVersion ||
      tag !== config.github.tagTemplate.replace("{version}", version) ||
      (releaseTrack === "stable" && version.includes("-"))) throw new Error("Release identity mismatch");
  const archive = config.artifacts.find((a) => a.role === "update-archive");
  const output = config.artifacts.find((a) => a.role === "update-manifest");
  const target = loadClientReleaseTargetCatalog().targets.find((t) => t.id === config.apple.target);
  if (target?.update.kind !== "signed-http-manifest" ||
      target.artifacts.find((a) => a.role === target.update.artifactRole)?.file !== archive.publicName) {
    throw new Error("Update archive does not match release catalog");
  }
  const archivePath = resolveContainedExistingPath(root, path.join(root, archive.path), { expectedKind: "file" });
  const outputDirectory = resolveContainedExistingPath(root, path.dirname(path.join(root, output.path)), {
    expectedKind: "directory",
  });
  const { size, digest } = stableHashFileSnapshot(archivePath, { maxBytes: 4 * 1024 ** 3 });
  if (!size) throw new Error("Empty update archive");
  const artifact = {
    targetId: target.runtimeTargetId, platform: target.platform, osFamily: target.platform, arch: target.arch,
    installerStrategy: "app-bundle-replacement", applicationName: path.basename(config.build.app),
    bundleId: config.apple.bundleIdentifier, fileName: archive.publicName,
    url: `https://github.com/${repository}/releases/download/${tag}/${archive.publicName}`,
    size, sha256: digest,
  };
  const keys = JSON.parse(readFileSync(path.join(root, "tools/client-update-public-keys.json"), "utf8"));
  const manifest = signClientRelease({ releaseTrack, version, tag, repository, artifact }, keys, env);
  writeFileSync(path.join(outputDirectory, path.basename(output.path)), `${JSON.stringify(manifest, null, 2)}\n`, {
    flag: "wx", mode: 0o644,
  });
}

if (fileURLToPath(import.meta.url) === path.resolve(process.argv[1] || "")) {
  writeUpdateManifest(process.argv.slice(2));
}
