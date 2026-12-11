import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

export const workspace = fileURLToPath(new URL("../../../", import.meta.url));

export function releaseProfile(track, root = workspace) {
  if (track !== "stable" && track !== "nightly") throw new Error("Invalid release track");
  const suffix = track === "nightly" ? "-nightly" : "";
  const ref = `tools/release-plane/macos-direct-arm64${suffix}.json`;
  const config = JSON.parse(readFileSync(path.join(root, ref), "utf8"));
  if (config.track !== track) throw new Error("Release configuration track mismatch");
  return config;
}

export function profileForBranch(branch) {
  for (const track of ["nightly", "stable"]) {
    const profile = releaseProfile(track);
    if (branch === profile.source.branch || (profile.candidate?.branch && branch === profile.candidate.branch)) return profile;
  }
  throw new Error("Build requires the configured source branch");
}
