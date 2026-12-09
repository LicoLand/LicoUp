import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { clientProductIdentity } from "../product-identity.mjs";

import {
  packageClientRuntime,
  packageFailure,
} from "../cli-policy.mjs";
import {
  runPackageProcess,
} from "../process-runner.mjs";

export function macosAppDirFromBundle(bundle) {
  return path.resolve(bundle.executableDir, "..", "..");
}

export const macosCustodyHelper = Object.freeze({
  bundleId: "land.lico.licoup.custody",
  appName: "LicoUpCustody.app",
  executableName: "licoup",
  relativeAppPath: "Contents/Helpers/LicoUpCustody.app",
  relativeExecutablePath:
    "Contents/Helpers/LicoUpCustody.app/Contents/MacOS/licoup",
});

export function macosCustodyHelperPaths(appDir) {
  const appPath = path.join(appDir, macosCustodyHelper.relativeAppPath);
  return {
    appPath,
    executablePath: path.join(appDir, macosCustodyHelper.relativeExecutablePath),
    infoPath: path.join(appPath, "Contents", "Info.plist"),
    profilePath: path.join(appPath, "Contents", "embedded.provisionprofile"),
  };
}

export function stageMacosCustodyMetadata(appDir, options) {
  const helper = macosCustodyHelperPaths(appDir);
  const version = clientProductIdentity(options);
  const plist = readFileSync(path.join(
    packageClientRuntime.flutterClientRoot, "macos", "CustodyHelper", "Info.plist",
  ), "utf8")
    .replaceAll("$(PRODUCT_VERSION)", version.productVersion)
    .replaceAll("$(BUILD_NUMBER)", String(version.buildNumber))
    .replaceAll("$(RELEASE_TRACK)", version.releaseTrack);
  mkdirSync(path.dirname(helper.executablePath), { recursive: true });
  writeFileSync(helper.infoPath, plist, "utf8");
  return helper;
}

export function updateMacosAppMetadata(bundle, options) {
  if (options.platform !== "macos") return;
  stampMacosAppPlist(macosAppDirFromBundle(bundle), options);
}

export function stampMacosAppPlist(appDir, options) {
  const plistPath = path.join(appDir, "Contents", "Info.plist");
  const version = clientProductIdentity(options);
  if (!existsSync(plistPath)) packageFailure("macos_info_plist_missing");
  for (const [key, value] of [
    ["CFBundleIdentifier", packageClientRuntime.bundleId],
    ["CFBundleName", "LicoUp"],
    ["CFBundleDisplayName", "LicoUp"],
    ["CFBundleShortVersionString", version.productVersion],
    ["CFBundleVersion", String(version.buildNumber)],
    ["LicoReleaseTrack", version.releaseTrack],
    [
      "NSHumanReadableCopyright",
      "Copyright (c) 2026 LicoLand. All rights reserved.",
    ],
  ]) {
    runPackageProcess(
      "plutil",
      ["-replace", key, "-string", value, plistPath],
      {
        failureCode: "macos_metadata_update_failed",
        stage: "macos-metadata",
      },
    );
  }
}

// Direct Flutter builds assemble the helper through Xcode instead of package-client.
// Stamp both plists before the caller seals the helper and then the enclosing app.
export function stampLocalMacosBundle(appDir, options) {
  if (!existsSync(macosCustodyHelperPaths(appDir).executablePath)) packageFailure("custody_helper_missing");
  stageMacosCustodyMetadata(appDir, options);
  stampMacosAppPlist(appDir, options);
}
