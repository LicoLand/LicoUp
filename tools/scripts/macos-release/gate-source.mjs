import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import path from "node:path";
import { loadCliReleasePin } from "../../../apps/desktop/scripts/package-client/cli-release/release-pin.mjs";
import { clientProductIdentity } from "../../../apps/desktop/scripts/package-client/product-identity.mjs";
import { validateUpdateKeys } from "../client-update-manifest.mjs";
import { workspace } from "./profile.mjs";

execFileSync("npm", ["run", "guard:no-slop"], { cwd: workspace, stdio: "inherit" });
clientProductIdentity();
const pin = loadCliReleasePin();
if (pin.repo !== "LicoLand/LicoUp-CLI" || !pin.sha256["aarch64-apple-darwin"]) {
  throw new Error("macOS requires a digest-pinned LicoUp-CLI release");
}
validateUpdateKeys(JSON.parse(readFileSync(path.join(workspace, "tools/client-update-public-keys.json"), "utf8")));
