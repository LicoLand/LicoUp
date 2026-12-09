import { chmodSync, copyFileSync, existsSync, lstatSync, mkdirSync, realpathSync } from "node:fs";
import { spawnSync } from "node:child_process";
import os from "node:os";
import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";
import { macosCustodyHelperPaths, stampLocalMacosBundle } from "./package-client/macos/metadata.mjs";

const desktopRoot = fileURLToPath(new URL("../", import.meta.url));
const repoRoot = path.resolve(desktopRoot, "../..");

function canonical(file) {
  if (existsSync(file)) return realpathSync(file);
  return path.join(canonical(path.dirname(file)), path.basename(file));
}

export function developmentHome(home = os.homedir(), requested = process.env.LICOUP_HOME) {
  const explicit = requested?.trim();
  const sandbox = path.resolve(explicit || path.join(home, ".lico-up-dev"));
  const actual = canonical(sandbox);
  const live = canonical(path.join(home, ".lico-up"));
  if (
    actual === live ||
    actual.startsWith(live + path.sep) ||
    live.startsWith(actual + path.sep) ||
    actual === path.parse(actual).root
  ) {
    throw new Error("Choose a dedicated development directory outside ~/.lico-up.");
  }
  if (!explicit && lstatSync(sandbox, { throwIfNoEntry: false })?.isSymbolicLink()) {
    throw new Error("The default development directory must not be a symbolic link.");
  }
  mkdirSync(sandbox, { recursive: true, mode: 0o700 });
  if (!explicit) chmodSync(sandbox, 0o700);
  return sandbox;
}

function run(command, args, options) {
  const result = spawnSync(command, args, { stdio: "inherit", ...options });
  if (result.error || result.status !== 0) {
    throw new Error(`${command} ${args.join(" ")} failed`);
  }
}

function resolveLocalCliBinary(env) {
  const explicit = (env.LICOUP_CLI_BIN || env.LICO_CLIENT_PATH || "").trim();
  if (explicit) {
    const resolved = path.resolve(explicit);
    if (!existsSync(resolved)) throw new Error(`Explicit CLI binary does not exist: ${resolved}`);
    return resolved;
  }

  // The pinned release staged by `npm run client:stage:cli` is the same
  // artifact the packaged client ships, so a standalone checkout needs no
  // sibling LicoUp-CLI build.
  const stagedArch = process.arch === "x64" ? "macos-x64" : "macos-arm64";
  const staged = path.join(repoRoot, "build/native-artifacts", stagedArch, "licoup");
  if (existsSync(staged)) return staged;

  const siblingRepo = path.resolve(repoRoot, "../LicoUp-CLI");
  const candidates = [
    path.join(siblingRepo, "build/crates/licoup/target/release/licoup"),
    path.join(siblingRepo, "build/crates/licoup/target/debug/licoup"),
    path.join(siblingRepo, "target/release/licoup"),
    path.join(siblingRepo, "target/debug/licoup"),
  ];
  for (const candidate of candidates) {
    if (existsSync(candidate)) return candidate;
  }

  const siblingManifest = path.join(siblingRepo, "Cargo.toml");
  if (existsSync(siblingManifest)) {
    run("cargo", ["build", "-p", "licoup", "--bin", "licoup"], { cwd: siblingRepo, env });
    for (const candidate of candidates) {
      if (existsSync(candidate)) return candidate;
    }
  }

  const which = spawnSync("which", ["licoup"], { encoding: "utf8", env });
  const fromPath = which.status === 0 ? which.stdout.trim() : "";
  if (fromPath && existsSync(fromPath)) return fromPath;

  throw new Error(
    "Unable to locate local `licoup` CLI binary. Run npm run client:stage:cli, set LICOUP_CLI_BIN, or build ../LicoUp-CLI."
  );
}

function stageLocalCliSidecar(cliBin) {
  const arch = process.arch === "x64" ? "macos-x64" : "macos-arm64";
  const stagingDir = path.join(repoRoot, "build/native-artifacts", arch);
  mkdirSync(stagingDir, { recursive: true });
  const staged = path.join(stagingDir, "licoup");
  // The resolver may return the staged artifact itself; copying a file onto
  // itself truncates it, so skip the copy when both paths are identical.
  if (canonical(cliBin) !== canonical(staged)) {
    copyFileSync(cliBin, staged);
  }
  chmodSync(staged, 0o755);
  return stagingDir;
}

function main() {
  if (process.platform !== "darwin" || process.argv.length !== 2) {
    throw new Error("Use this development command on macOS without arguments.");
  }
  const sandbox = developmentHome();
  const mode = process.env.LICOUP_BUILD_MODE === "debug" ? "Debug" : "Release";
  const buildFlag = mode === "Debug" ? "--debug" : "--release";
  const env = { ...process.env, LICOUP_HOME: sandbox };
  const cliBin = resolveLocalCliBinary(env);
  env.LICO_CLI_ARTIFACTS_DIR = stageLocalCliSidecar(cliBin);

  run("flutter", ["build", "macos", buildFlag], { cwd: desktopRoot, env });
  const app = path.join(desktopRoot, `build/macos/Build/Products/${mode}/LicoUp.app`);
  stampLocalMacosBundle(app);
  run("/usr/bin/codesign", ["--force", "--sign", "-", macosCustodyHelperPaths(app).appPath], { env });
  run("/usr/bin/codesign", ["--force", "--sign", "-", "--preserve-metadata=entitlements,flags", app], { env });
  run("/usr/bin/codesign", ["--verify", "--deep", "--strict", app], { env });
  // Launch a fresh sandboxed instance and forward LICOUP_HOME through LaunchServices.
  run("open", ["-n", "--env", `LICOUP_HOME=${sandbox}`, app], { cwd: desktopRoot, env });
}

if (fileURLToPath(import.meta.url) === path.resolve(process.argv[1] || "")) {
  try {
    main();
  } catch (error) {
    console.error(error instanceof Error ? error.message : error);
    process.exitCode = 1;
  }
}
