import { accessSync, chmodSync, constants, copyFileSync, existsSync, lstatSync, mkdirSync, realpathSync, statSync } from "node:fs";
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

function executableStat(file) {
  const stat = statSync(file, { throwIfNoEntry: false });
  if (stat?.isFile()) {
    try { accessSync(file, constants.X_OK); return stat; } catch (error) {
      if (error.code !== "EACCES" && error.code !== "ENOENT") throw error;
    }
  }
}

export function resolveLocalCliBinary(env = process.env, options = {}) {
  const explicit = (env.LICOUP_CLI_BIN || env.LICO_CLIENT_PATH || "").trim();
  if (explicit) {
    const resolved = path.resolve(explicit);
    if (!existsSync(resolved)) throw new Error(`Explicit CLI binary does not exist: ${resolved}`);
    return resolved;
  }

  const root = options.repoRoot ?? repoRoot;
  const stagedArch = (options.arch ?? process.arch) === "x64" ? "macos-x64" : "macos-arm64";
  const exe = process.platform === "win32" ? "licoup.exe" : "licoup";
  const staged = path.join(root, "build/native-artifacts", options.stagedTarget ?? stagedArch, exe);
  const siblingRepo = path.resolve(options.siblingRepo ?? (env.LICOUP_CLI_REPO || path.join(root, "../LicoUp-CLI")));
  const siblingManifest = path.join(siblingRepo, "Cargo.toml");
  let targets = [path.join(siblingRepo, "build/crates/licoup/target"), path.join(siblingRepo, "target")];
  if (env.CARGO_TARGET_DIR) targets = [path.resolve(siblingRepo, env.CARGO_TARGET_DIR)];
  else if (existsSync(siblingManifest)) {
    // Cargo resolves includes, environment overrides and config-relative paths.
    const metadata = spawnSync("cargo", ["metadata", "--offline", "--locked", "--no-deps", "--format-version", "1"], {
      cwd: siblingRepo, env, encoding: "utf8", maxBuffer: 16 * 1024 * 1024,
    });
    if (!metadata.error && metadata.status === 0) targets = [JSON.parse(metadata.stdout).target_directory];
  }
  const candidates = targets.flatMap(dir => ["release", "debug"].map(profile => path.join(dir, profile, exe)));
  const newest = candidates
    .map(file => ({ file, stat: executableStat(file) }))
    .filter(({ stat }) => stat)
    .sort((a, b) => b.stat.mtimeMs - a.stat.mtimeMs)[0];
  const stagedStat = executableStat(staged);
  if (newest && (!stagedStat || newest.stat.mtimeMs >= stagedStat.mtimeMs)) return newest.file;
  if (stagedStat) return staged;

  if (existsSync(siblingManifest)) {
    const build = spawnSync("cargo", ["build", "-p", "licoup", "--bin", "licoup"], { cwd: siblingRepo, env, stdio: ["ignore", 2, 2] });
    if (build.error?.code !== "ENOENT") {
      if (build.error || build.status !== 0) throw build.error ?? new Error(`cargo build -p licoup --bin licoup failed (exit ${build.status ?? build.signal})`);
      const built = candidates.find(executableStat);
      if (built) return built;
      throw new Error(`cargo build succeeded without producing ${exe} in ${targets.join(", ")}`);
    }
  }

  const fromPath = (env.PATH ?? "").split(path.delimiter).filter(Boolean)
    .map(dir => path.resolve(dir, exe)).find(executableStat);
  if (fromPath) return fromPath;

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
    if (process.argv[2] === "--resolve-only") {
      console.log(resolveLocalCliBinary(process.env, { stagedTarget: process.argv[3] }));
    } else main();
  } catch (error) {
    console.error(error instanceof Error ? error.message : error);
    process.exitCode = 1;
  }
}
