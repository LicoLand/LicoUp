#!/usr/bin/env node
// Installs the desktop client into /Applications from the current workspace:
// builds the sibling LicoUp-CLI release binary fresh, stages it as the native
// sidecar, builds the macOS Flutter bundle, ad-hoc signs every bundle layer,
// replaces /Applications/LicoUp.app through the shared lifecycle owner, and
// smoke-checks the installed custody helper against a throwaway data home.
//
//   node apps/desktop/scripts/install-macos-client.mjs [--launch]
//     [--skip-cli-build] [--sign-identity <identity>]
//
// LICOUP_CLI_BIN pins an explicit CLI binary; without it the sibling
// LicoUp-CLI checkout is rebuilt in release mode so the installed app never
// bundles a stale sidecar.
import {
  chmodSync, copyFileSync, existsSync, mkdirSync, mkdtempSync, readdirSync,
  rmSync, symlinkSync,
} from "node:fs";
import { spawnSync } from "node:child_process";
import os from "node:os";
import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";

import { installMacosApplication } from "../../../tools/scripts/lib/macos-app-lifecycle.mjs";
import { stampLocalMacosBundle } from "./package-client/macos/metadata.mjs";

const desktopRoot = fileURLToPath(new URL("../", import.meta.url));
const repoRoot = path.resolve(desktopRoot, "../..");
const siblingRepo = path.resolve(repoRoot, "../LicoUp-CLI");
const entitlements = path.join(desktopRoot, "macos", "Runner", "Release.entitlements");

function run(command, args, options = {}) {
  const result = spawnSync(command, args, { stdio: "inherit", ...options });
  if (result.error || result.status !== 0) {
    throw new Error(`${command} ${args.join(" ")} failed`);
  }
}

function parseArguments(argv) {
  const options = { launch: false, skipCliBuild: false, signIdentity: "-" };
  for (let index = 0; index < argv.length; index += 1) {
    if (argv[index] === "--launch") options.launch = true;
    else if (argv[index] === "--skip-cli-build") options.skipCliBuild = true;
    else if (argv[index] === "--sign-identity" && argv[index + 1]) {
      options.signIdentity = argv[index + 1];
      index += 1;
    } else {
      throw new Error(`unknown argument: ${argv[index]}`);
    }
  }
  return options;
}

function resolveCliBinary({ skipCliBuild }) {
  const explicit = (process.env.LICOUP_CLI_BIN || "").trim();
  if (explicit) {
    const resolved = path.resolve(explicit);
    if (!existsSync(resolved)) throw new Error(`Explicit CLI binary does not exist: ${resolved}`);
    return resolved;
  }
  if (!existsSync(path.join(siblingRepo, "Cargo.toml"))) {
    throw new Error("Set LICOUP_CLI_BIN or check out ../LicoUp-CLI next to this workspace.");
  }
  if (!skipCliBuild) {
    run("cargo", ["build", "--release", "-p", "licoup", "--bin", "licoup"], { cwd: siblingRepo });
  }
  const candidates = [
    path.join(siblingRepo, "build/crates/licoup/target/release/licoup"),
    path.join(siblingRepo, "target/release/licoup"),
  ];
  for (const candidate of candidates) {
    if (existsSync(candidate)) return candidate;
  }
  throw new Error("Release licoup binary missing after cargo build.");
}

function stageCliSidecar(cliBin) {
  const stagingDir = path.join(repoRoot, "build/native-artifacts/macos-arm64");
  mkdirSync(stagingDir, { recursive: true });
  const staged = path.join(stagingDir, "licoup");
  copyFileSync(cliBin, staged);
  chmodSync(staged, 0o755);
  return stagingDir;
}

function repairFrameworkSymlinks(appDir) {
  const frameworksDir = path.join(appDir, "Contents", "Frameworks");
  if (!existsSync(frameworksDir)) return [];
  const repaired = [];
  for (const entry of readdirSync(frameworksDir)) {
    if (!entry.endsWith(".framework")) continue;
    const frameworkPath = path.join(frameworksDir, entry);
    const frameworkName = path.basename(entry, ".framework");
    const versionsDir = path.join(frameworkPath, "Versions");
    const versionRoot = path.join(versionsDir, "A");
    if (!existsSync(versionRoot)) continue;
    rmSync(path.join(versionsDir, "Current"), { force: true });
    symlinkSync("A", path.join(versionsDir, "Current"));
    const binary = path.join(versionRoot, frameworkName);
    if (existsSync(binary)) {
      rmSync(path.join(frameworkPath, frameworkName), { force: true });
      symlinkSync(
        path.join("Versions", "Current", frameworkName),
        path.join(frameworkPath, frameworkName),
      );
    }
    const resources = path.join(versionRoot, "Resources");
    if (existsSync(resources)) {
      rmSync(path.join(frameworkPath, "Resources"), { force: true });
      symlinkSync(
        path.join("Versions", "Current", "Resources"),
        path.join(frameworkPath, "Resources"),
      );
    }
    repaired.push(frameworkPath);
  }
  return repaired;
}

function sign(artifact, identity, withEntitlements) {
  const args = ["--force", "--sign", identity];
  if (withEntitlements) args.push("--entitlements", entitlements);
  args.push(artifact);
  run("codesign", args);
}

function signApp(appPath, identity) {
  for (const frameworkPath of repairFrameworkSymlinks(appPath)) {
    sign(frameworkPath, identity, false);
  }
  const custodyApp = path.join(appPath, "Contents", "Helpers", "LicoUpCustody.app");
  if (existsSync(custodyApp)) sign(custodyApp, identity, true);
  sign(appPath, identity, true);
  run("codesign", ["--verify", "--deep", "--strict", appPath]);
}

function rpcLineReader(child) {
  let buffer = "";
  const pending = [];
  const lines = [];
  child.stdout.on("data", (chunk) => {
    buffer += chunk;
    for (;;) {
      const newline = buffer.indexOf("\n");
      if (newline < 0) break;
      const line = buffer.slice(0, newline).trim();
      buffer = buffer.slice(newline + 1);
      if (!line) continue;
      lines.push(line);
      const waiter = pending.shift();
      if (waiter) waiter(line);
    }
  });
  return () => new Promise((resolve, reject) => {
    if (lines.length) {
      resolve(lines.shift());
      return;
    }
    const waiter = (line) => {
      clearTimeout(timer);
      resolve(line);
    };
    const timer = setTimeout(() => {
      const index = pending.indexOf(waiter);
      if (index >= 0) pending.splice(index, 1);
      reject(new Error("rpc response timeout"));
    }, 20_000);
    timer.unref();
    pending.push(waiter);
  });
}

async function smokeCheckInstalled(helperBin) {
  const home = mkdtempSync(path.join(os.tmpdir(), "licoup-install-smoke-"));
  chmodSync(home, 0o700);
  const env = {
    ...process.env,
    LICOUP_HOME: home,
    HOME: home,
    LICOUP_PORTABLE_DIR: "",
  };
  const { spawn } = await import("node:child_process");
  const host = spawn(helperBin, ["serve", "--stdio"], {
    env,
    stdio: ["pipe", "pipe", "ignore"],
  });
  try {
    const nextLine = rpcLineReader(host);
    const request = (id, method, params) => {
      host.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", id, method, params })}\n`);
      return nextLine().then((line) => JSON.parse(line));
    };
    const ping = await request(1, "rpc.ping", {});
    if (ping?.result?.ok !== true) {
      throw new Error("smoke rpc.ping rejected");
    }
    const list = await request(2, "client.conversation.execute", { action: "conversation.list" });
    if (list?.result?.ok !== true) {
      throw new Error("smoke conversation.list rejected");
    }
    await request(3, "shutdown", { host: true });
    host.stdin.end();
  } finally {
    host.kill("SIGTERM");
    spawnSync(helperBin, ["rpc", "conversation-host", "--stop"], { env });
    rmSync(home, { recursive: true, force: true });
  }
}

async function main() {
  if (process.platform !== "darwin" || process.arch !== "arm64") {
    throw new Error("client:install:macos supports macOS arm64 only.");
  }
  const options = parseArguments(process.argv.slice(2));
  const cliBin = resolveCliBinary(options);
  const stagingDir = stageCliSidecar(cliBin);

  const env = { ...process.env, LICO_CLI_ARTIFACTS_DIR: stagingDir };
  run("flutter", ["build", "macos", "--release"], { cwd: desktopRoot, env });
  const sourceApp = path.join(desktopRoot, "build/macos/Build/Products/Release/LicoUp.app");
  if (!existsSync(sourceApp)) throw new Error("flutter build did not produce LicoUp.app");

  stampLocalMacosBundle(sourceApp);
  signApp(sourceApp, options.signIdentity);

  const result = installMacosApplication({
    sourceApp,
    installDir: "/Applications",
  });
  console.log(JSON.stringify({ ok: true, ...result }, null, 2));

  const helperBin = path.join(
    "/Applications/LicoUp.app/Contents/Helpers/LicoUpCustody.app/Contents/MacOS/licoup",
  );
  if (!existsSync(helperBin)) throw new Error("installed custody helper missing");
  await smokeCheckInstalled(helperBin);
  console.log(JSON.stringify({ ok: true, smoke: "rpc.ping+conversation.list" }));

  if (options.launch) run("open", ["/Applications/LicoUp.app"]);
}

if (fileURLToPath(import.meta.url) === path.resolve(process.argv[1] || "")) {
  try {
    await main();
  } catch (error) {
    console.error(error instanceof Error ? error.message : error);
    process.exitCode = 1;
  }
}
