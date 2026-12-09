import { execFileSync } from "node:child_process";
import { lstatSync } from "node:fs";
import path from "node:path";
import { profileForBranch, workspace } from "./profile.mjs";

const branch = execFileSync("git", ["symbolic-ref", "--short", "HEAD"], { cwd: workspace, encoding: "utf8" }).trim();
const profile = profileForBranch(branch);
const child = { cwd: workspace, stdio: "inherit", env: { ...process.env, LICO_CLIENT_RELEASE_TRACK: profile.track } };
execFileSync(process.execPath, ["apps/desktop/scripts/package-client.mjs", "--platform", "macos", "--mode", "release"], child);
if (!lstatSync(path.join(workspace, profile.build.app)).isDirectory()) throw new Error("Packaged app missing");
// The engine applies production signing after this build returns.
execFileSync(process.execPath, ["apps/desktop/scripts/verify-macos-client-bundle.mjs", "--local"], child);
