import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { lstatSync } from "node:fs";
import path from "node:path";
import { packageClient } from "../../../apps/desktop/scripts/package-client.mjs";
import { releaseProfile, workspace } from "./profile.mjs";

function plist(file) {
  return JSON.parse(execFileSync("/usr/bin/plutil", ["-convert", "json", "-o", "-", file], {
    cwd: workspace, encoding: "utf8",
  }));
}

for (const track of ["stable", "nightly"]) {
  const profile = releaseProfile(track);
  const production = plist(profile.apple.entitlements);
  const local = plist("apps/desktop/macos/Runner/Release.entitlements");
  const applicationId = "$(AppIdentifierPrefix)$(PRODUCT_BUNDLE_IDENTIFIER)";
  assert.equal(production["com.apple.application-identifier"], applicationId);
  assert.deepEqual(production["keychain-access-groups"], [applicationId]);
  assert.notEqual(production["com.apple.security.cs.disable-library-validation"], true);
  assert.ok(!Object.hasOwn(local, "com.apple.application-identifier") && !Object.hasOwn(local, "keychain-access-groups"));
  for (const entitlements of [production, local]) {
    assert.equal(entitlements["com.apple.security.network.client"], true);
    assert.equal(entitlements["com.apple.security.files.user-selected.read-only"], true);
    for (const key of ["get-task-allow", "com.apple.security.get-task-allow", "com.apple.security.cs.debugger",
      "com.apple.security.cs.allow-unsigned-executable-memory"]) assert.notEqual(entitlements[key], true);
  }
  const privacy = plist(profile.apple.privacyManifest);
  assert.equal(privacy.NSPrivacyTracking, false);
  assert.deepEqual(privacy.NSPrivacyTrackingDomains, []);
  assert.deepEqual(privacy.NSPrivacyCollectedDataTypes, []);
  assert.ok(Array.isArray(privacy.NSPrivacyAccessedAPITypes));
  for (const api of privacy.NSPrivacyAccessedAPITypes) {
    assert.ok(api.NSPrivacyAccessedAPIType && api.NSPrivacyAccessedAPITypeReasons?.length);
    assert.ok(api.NSPrivacyAccessedAPITypeReasons.every((reason) => typeof reason === "string" && reason));
  }
  for (const item of profile.build.materials) {
    const info = lstatSync(path.join(workspace, item.path));
    assert.ok(info.isFile() && info.size > 0, "Missing distribution material");
  }
}
packageClient(["--platform", "macos", "--mode", "release", "--dry-run"], { emit(plan) {
  assert.ok(plan.enabledModules.some((m) => m.id === "native-sidecar" && m.required));
  assert.ok(plan.enabledModules.some((m) => m.id === "desktop-app" && m.required));
} });
