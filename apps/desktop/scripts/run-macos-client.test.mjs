import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { realpathSync, mkdtempSync, mkdirSync, rmSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import test from "node:test";

import { resolveLocalCliBinary } from "./run-macos-client.mjs";

function layout(t) {
  const dir = mkdtempSync(path.join(tmpdir(), "licoup-binding-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const repoRoot = path.join(dir, "desktop");
  const siblingRepo = path.join(dir, "LicoUp-CLI");
  function put(file, modified) {
    mkdirSync(path.dirname(file), { recursive: true });
    writeFileSync(file, "binary fixture", { mode: 0o755 });
    utimesSync(file, modified, modified);
    return file;
  }
  return {
    put, dir, siblingRepo,
    staged: path.join(repoRoot, "build/native-artifacts/macos-x64/licoup"),
    release: path.join(siblingRepo, "build/crates/licoup/target/release/licoup"),
    debug: path.join(siblingRepo, "target/debug/licoup"),
    resolve: (env = {}, options = {}) => resolveLocalCliBinary(env, { repoRoot, arch: "x64", ...options }),
  };
}

test("explicit binary wins over legacy override, staging and sibling", t => {
  const f = layout(t);
  f.put(f.staged, 300);
  f.put(f.debug, 400);
  const legacy = f.put(path.join(f.dir, "legacy"), 200);
  const cli = f.put(path.join(f.dir, "override"), 100);
  assert.equal(f.resolve({ LICOUP_CLI_BIN: cli, LICO_CLIENT_PATH: legacy }), cli);
  assert.equal(f.resolve({ LICO_CLIENT_PATH: legacy }), legacy);
  assert.throws(() => f.resolve({ LICOUP_CLI_BIN: `${cli}-missing` }), /does not exist/);
});

test("newest sibling candidate wins over stale staging, including ties", t => {
  const f = layout(t);
  f.put(f.staged, 200);
  f.put(f.release, 100);
  f.put(f.debug, 300);
  assert.equal(f.resolve(), f.debug);
  utimesSync(f.debug, 200, 200);
  assert.equal(f.resolve(), f.debug);
});

test("newer staging wins over an ancient sibling build", t => {
  const f = layout(t);
  f.put(f.staged, 300);
  f.put(f.release, 100);
  assert.equal(f.resolve(), f.staged);
});

test("standalone checkout uses staged release", t => {
  const f = layout(t);
  f.put(f.staged, 100);
  assert.equal(f.resolve(), f.staged);
});

test("missing Cargo cannot hide usable staged, sibling or PATH binaries", t => {
  const f = layout(t);
  const env = { PATH: path.join(f.dir, "bin") };
  f.put(path.join(f.siblingRepo, "Cargo.toml"), 100);
  const installed = f.put(path.join(env.PATH, "licoup"), 100);
  assert.equal(f.resolve(env), installed);
  f.put(f.staged, 200);
  assert.equal(f.resolve(env), f.staged);
  f.put(f.debug, 300);
  assert.equal(f.resolve(env), f.debug);
});

test("a separate CLI worktree can be selected by environment or options", t => {
  const f = layout(t);
  const cliRepo = path.join(f.dir, "alternate");
  const cli = f.put(path.join(cliRepo, "target/release/licoup"), 100);
  assert.equal(f.resolve({ LICOUP_CLI_REPO: cliRepo }), cli);
  assert.equal(f.resolve({}, { siblingRepo: cliRepo }), cli);
});

test("an installed CLI cannot hide a failed or missing sibling build output", t => {
  const f = layout(t);
  const env = { PATH: path.join(f.dir, "bin"), BUILD_RESULT: "101" };
  f.put(path.join(f.siblingRepo, "Cargo.toml"), 100);
  f.put(path.join(env.PATH, "licoup"), 100);
  writeFileSync(path.join(env.PATH, "cargo"), `#!${process.execPath}
if (process.argv[2] === "metadata") console.log(JSON.stringify({ target_directory: process.cwd() + "/target" }));
else if (process.argv[2] === "build") process.exit(Number(process.env.BUILD_RESULT));
else process.exit(1);`, { mode: 0o755 });
  assert.throws(() => f.resolve(env), /cargo build -p licoup --bin licoup failed \(exit 101\)/);
  assert.throws(() => f.resolve({ ...env, BUILD_RESULT: "0" }), /cargo build succeeded without producing licoup/);
});

function cargoLayout(t) {
  const f = layout(t);
  mkdirSync(path.join(f.siblingRepo, ".cargo"), { recursive: true });
  mkdirSync(path.join(f.siblingRepo, "src"));
  writeFileSync(path.join(f.siblingRepo, ".cargo/config.toml"), '[build]\ntarget-dir = "../external-target"\n');
  writeFileSync(path.join(f.siblingRepo, "Cargo.toml"), '[package]\nname="licoup"\nversion="0.1.0"\nedition="2021"\n');
  writeFileSync(path.join(f.siblingRepo, "src/main.rs"), 'fn main(){println!("fresh");}\n');
  const { CARGO_TARGET_DIR, LICOUP_CLI_BIN, LICO_CLIENT_PATH, LICOUP_CLI_REPO, ...env } = process.env;
  return { f, env };
}

test("Cargo config and explicit target overrides select fresh release/debug over stale staging", t => {
  const { f, env } = cargoLayout(t);
  f.put(f.staged, 20);
  const config = f.put(path.join(f.dir, "external-target/release/licoup"), 30);
  assert.equal(realpathSync(f.resolve(env)), realpathSync(config));
  const override = f.put(path.join(f.dir, "override-target/debug/licoup"), 25);
  assert.equal(realpathSync(f.resolve({ ...env, CARGO_TARGET_DIR: "../override-target" })), realpathSync(override));
});

test("after a real cargo build the resolver finds the binary in the external target", t => {
  const { f, env } = cargoLayout(t);
  const resolved = f.resolve(env);
  assert.equal(realpathSync(resolved), realpathSync(path.join(f.dir, "external-target/debug/licoup")));
  assert.equal(execFileSync(resolved, { encoding: "utf8" }).trim(), "fresh");
});
