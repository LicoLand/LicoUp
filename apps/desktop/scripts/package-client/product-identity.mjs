import { readFileSync } from "node:fs";
import { parseVersion } from "../../../../tools/scripts/lib/client-package-compatibility.mjs";

const versionFile = new URL("../../../../tools/client-version.json", import.meta.url);

export function clientProductIdentity(options, manifestFile = versionFile) {
  const { schemaVersion, productVersion, buildNumber } = JSON.parse(readFileSync(manifestFile, "utf8"));
  if (schemaVersion !== "v0.0.1:client-version-manifest-1" ||
      !parseVersion(productVersion) || productVersion.includes("+") ||
      !Number.isSafeInteger(buildNumber) || buildNumber < 1) {
    throw new Error("Invalid client version manifest");
  }
  const defaultTrack = productVersion.includes("-") ? "nightly" : "stable";
  const releaseTrack = options?.releaseTrack || process.env.LICO_CLIENT_RELEASE_TRACK || defaultTrack;
  if (releaseTrack !== "nightly" && releaseTrack !== "stable") {
    throw new Error("Invalid client release track");
  }
  return { productVersion, buildNumber, releaseTrack };
}
