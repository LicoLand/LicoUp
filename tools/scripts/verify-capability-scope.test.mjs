import assert from "node:assert/strict";
import { spawn, spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { once } from "node:events";
import { cpSync, existsSync, symlinkSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";
import { setTimeout as delay } from "node:timers/promises";

import { affectedTests, buildPlan, classify } from "./verify-capability-scope.mjs";
import { cachedSmoke, smokeAdapter, withLocalModel } from "./lib/capability-live.mjs";
import { manifestDir, shippedAdapters } from "./lib/adapter-owners.mjs";
import { transcriptDigest } from "./lib/transcript-digest.mjs";

const root = fileURLToPath(new URL("../../", import.meta.url));
const manifest = JSON.parse(readFileSync(path.join(root, "schemas/client_bridge/manifest.json")));
function temp(t) {
  const dir = mkdtempSync(path.join(os.tmpdir(), "capability-test-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  return dir;
}
function put(root, file, content) {
  mkdirSync(path.dirname(path.join(root, file)), { recursive: true });
  writeFileSync(path.join(root, file), content);
}

const replay = "apps/desktop/test/fixtures/adapter-replay";
function rejectReplay(t, mutate, diagnostic, only = "") {
  const corpus = path.join(temp(t), "corpus");
  cpSync(path.join(root, replay, only), path.join(corpus, only), { recursive: true });
  mutate(corpus);
  const { NODE_TEST_CONTEXT, LICOUP_VERIFY_ADAPTER, ...env } = process.env;
  if (only) env.LICOUP_VERIFY_ADAPTER = only;
  // Invalid fixtures must be rejected before any Cargo invocation or native replay.
  const harness = path.join(temp(t), "unexpected-replay");
  writeFileSync(harness, "#!/bin/sh\nexit 99\n", { mode: 0o700 });
  const result = spawnSync(process.execPath, ["--test-reporter=spec", "tools/scripts/adapter-transcript.test.mjs"], {
    cwd: root, encoding: "utf8", env: { ...env, LICOUP_HOME: temp(t), LICOUP_REPLAY_HARNESS: harness, LICOUP_REPLAY_CORPUS_ROOT: corpus },
  });
  assert.ifError(result.error);
  assert.equal(result.status, 1);
  assert.match(result.stdout + result.stderr, diagnostic);
}

function writeRedacted(file, doc) {
  doc.redaction.contentSha256 = transcriptDigest(doc);
  writeFileSync(file, JSON.stringify(doc));
}

test("full replay rejects a missing shipped adapter", t => {
  rejectReplay(t, corpus => rmSync(path.join(corpus, "codex"), { recursive: true }), /Transcript directories must match shipped adapters/);
});

test("full replay rejects cancellation without its settlement frame", t => {
  rejectReplay(t, corpus => {
    const file = path.join(corpus, "codex/user-cancel.json");
    const doc = JSON.parse(readFileSync(file));
    doc.frames.pop();
    writeRedacted(file, doc);
  }, /Missing terminal outcome for codex\/user-cancel/);
});

for (const agent of shippedAdapters(root)) {
  test(`${agent} rejects a fresh turn relabeled as native-resume`, t => {
    rejectReplay(t, corpus => {
      const dir = path.join(corpus, agent);
      const doc = JSON.parse(readFileSync(path.join(dir, "normal-turn.json")));
      writeRedacted(path.join(dir, "native-resume.json"), { ...doc, scenario: "native-resume" });
    }, new RegExp(`Missing native-resume evidence for ${agent}`), agent === "codex" ? "" : agent);
  });
}

for (const [agent, freshSession] of Object.entries({
  "lico-agent": "11111111-2222-3333-4444-555555555555", "deepseek-harness": "session-1",
  "claude-code": "fresh-synthetic-session", "kilo-code": "kilo-1", opencode: "open-1",
})) {
  test(`${agent} rejects an unrelated session even with a valid new redaction digest`, t => {
    rejectReplay(t, corpus => {
      const dir = path.join(corpus, agent);
      const content = readFileSync(path.join(dir, "normal-turn.json"), "utf8").replaceAll(freshSession, randomUUID())
        .replaceAll("message-1", "message-7");
      const doc = JSON.parse(content);
      for (const frame of doc.frames) {
        for (const effect of frame.projection) if (effect.effect === "frame") effect.wireBytes = Buffer.byteLength(frame.payload);
      }
      writeRedacted(path.join(dir, "native-resume.json"), { ...doc, scenario: "native-resume" });
    }, new RegExp(`Missing native-resume evidence for ${agent}`), agent);
  });
}

test("DeepSeek cannot claim the initial message as a resumed turn on the requested session", t => {
  rejectReplay(t, corpus => {
    const file = path.join(corpus, "deepseek-harness/native-resume.json");
    writeRedacted(file, JSON.parse(readFileSync(file, "utf8").replaceAll("message-2", "message-1")));
  }, /Missing native-resume evidence for deepseek-harness/, "deepseek-harness");
});

for (const [field, diagnostic] of [["algorithm", /Unknown redaction algorithm/], ["contentSha256", /Invalid redaction digest/]]) {
  test(`replay rejects an invalid redaction ${field}`, t => {
    rejectReplay(t, corpus => {
      const file = path.join(corpus, "codex/native-resume.json");
      const doc = JSON.parse(readFileSync(file));
      doc.redaction[field] += "-stale";
      writeFileSync(file, JSON.stringify(doc));
    }, diagnostic, "codex");
  });
}

test("bridge classification follows manifest ids, including planned families", () => {
  for (const f of manifest.families) {
    assert.deepEqual(classify([f.schema, f.dartOutput], manifest), [f.id]);
  }
  assert.deepEqual(classify(["schemas/client_bridge/manifest.json"], manifest), manifest.families.map(f => f.id).sort());
  assert.deepEqual(classify(["moved/contract.json"], { families: [{ id: "moved", schema: "moved/contract.json" }] }), ["moved"]);
});

test("adapter-specific files, UI, packaging and documentation stay separate", () => {
  for (const file of ["apps/desktop/assets/agent-render-adapters/codex.json", "packages/contracts/client/fixtures/agent-conversation-adapter/manifests/codex.json",
    "apps/desktop/test/fixtures/adapter-replay/codex/normal-turn.json"]) {
    assert.deepEqual(classify([file], manifest), ["adapter:codex"]);
  }
  assert.deepEqual(classify(["apps/desktop/lib/src/frontend/foo.dart", "README.md"], manifest), ["desktop-ui"]);
  assert.deepEqual(classify(["apps/desktop/lib/src/contracts/conversation_attachment_release.dart"], manifest), ["conversation"]);
  assert.deepEqual(classify(["apps/desktop/scripts/unrelated.mjs"], manifest), ["desktop-ui"]);
  assert.deepEqual(classify(["apps/desktop/scripts/stage-cli-release.mjs"], manifest), ["packaging"]);
  assert.deepEqual(classify(["tools/client-release-targets.json"], manifest), ["packaging"]);
  assert.deepEqual(classify(["README.md", "docs/example.md"], manifest), ["docs-only"]);
  const plan = buildPlan({ files: ["apps/desktop/assets/agent-render-adapters/codex.json"], smoke: true, live: true });
  assert.deepEqual(plan.commands.filter(c => c.agent).map(c => c.agent), ["codex", "codex"]);
});

test("reverse graph selects exactly transitive tests across relative imports, exports and parts", t => {
  const repo = temp(t);
  const files = {
    "lib/context.dart": "part 'state.dart';",
    "lib/state.dart": "part of 'context.dart';",
    "lib/barrel.dart": "export\n 'context.dart';",
    "test/support/helper.dart": "import 'package:licoup/barrel.dart';",
    "test/nested/a_test.dart": "import '../support/helper.dart';",
    "test/b_test.dart": "import 'package:licoup/context.dart';",
    "test/unrelated_test.dart": "import 'package:flutter_test/flutter_test.dart';",
  };
  for (const [file, source] of Object.entries(files)) put(repo, `apps/desktop/${file}`, source);
  assert.deepEqual(affectedTests(repo, ["apps/desktop/lib/state.dart"]), ["apps/desktop/test/b_test.dart", "apps/desktop/test/nested/a_test.dart"]);
});

test("a shared package compatibility helper selects its release tests", () => {
  const file = "tools/scripts/lib/client-package-compatibility.mjs";
  const plan = buildPlan({ files: [file] });
  assert.deepEqual(plan.capabilities, ["packaging"]);
  assert.ok(plan.commands.some(c => c.argv?.includes("tools/scripts/macos-release/release.test.mjs")));
});

test("changed JS and MJS dependencies schedule all transitive Node tests", t => {
  const repo = temp(t);
  mkdirSync(path.join(repo, manifestDir), { recursive: true });
  put(repo, "schemas/client_bridge/manifest.json", JSON.stringify(manifest));
  put(repo, "tools/helper.js", "export const value = 1;");
  put(repo, "tools/barrel.mjs", "export { value }\nfrom './helper.js';");
  put(repo, "apps/desktop/scripts/one.test.mjs", "import { value } from '../../../tools/barrel.mjs';");
  put(repo, "tools/two.test.mjs", "await import('./barrel.mjs');");
  put(repo, "tools/unrelated.test.mjs", "");
  const plan = buildPlan({ repo, files: ["tools/helper.js"] });
  assert.deepEqual(plan.capabilities, ["verification"]);
  assert.deepEqual(plan.commands, [{ cwd: ".", argv: ["node", "--test", "apps/desktop/scripts/one.test.mjs", "tools/two.test.mjs"] }]);
});

test("Rust package selection uses manifest package name, not directory name", t => {
  const cliRepo = temp(t);
  put(cliRepo, "Cargo.toml", '[workspace]\nmembers = ["crates/*"]\nresolver = "2"\n');
  put(cliRepo, "crates/storage/src/lib.rs", "");
  put(cliRepo, "crates/ui/src/lib.rs", "");
  put(cliRepo, "crates/ui/Cargo.toml", '[package]\nname = "consumer"\nversion = "0.1.0"\n[dependencies]\nclient-store = { path = "../storage" }');
  put(cliRepo, "crates/storage/Cargo.toml", '[package]\nversion = "0.1.0"\nname = "client-store"\n[dependencies]\n');
  const plan = buildPlan({ files: ["crates/storage/src/lib.rs"], cliRepo });
  assert.ok(plan.commands.some(c => c.cwd === "cli" && c.argv.join(" ") === "cargo test -p client-store -p consumer"));
});

test("only successful probes are cached by agent, version and adapter digest", async t => {
  const home = temp(t);
  let calls = 0;
  const check = (a, v, h) => cachedSmoke(home, a, v, h, () => { calls++; });
  assert.equal(await check("codex", "v1", "a"), "verified");
  assert.equal(await check("codex", "v1", "a"), "cached");
  assert.equal(await check("pi", "v1", "a"), "verified");
  assert.equal(await check("codex", "v2", "a"), "verified");
  await assert.rejects(() => cachedSmoke(home, "codex", "v2", "b", () => { throw Error("not ready"); }));
  assert.equal(await check("codex", "v2", "b"), "verified");
  assert.equal(calls, 4);
});

test("Kimi converter ownership selects the same crate, transcripts and smoke from either repository", t => {
  const cliRepo = temp(t);
  const dir = "crates/licoup-agent-kimi";
  put(cliRepo, "Cargo.toml", '[workspace]\nmembers = ["crates/*"]\nresolver = "2"');
  put(cliRepo, `${dir}/Cargo.toml`, '[package]\nname="licoup-agent-kimi"\nversion="0.1.0"');
  put(cliRepo, `${dir}/src/lib.rs`, "");
  put(cliRepo, `${dir}/package/package-release.json`, '{"converter":{"sourceFormat":"kimi-code.acp.v1"}}');
  for (const file of [`${dir}/src/lib.rs`, "apps/desktop/test/fixtures/adapter-replay/kimi-code/normal-turn.json"]) {
    const plan = buildPlan({ cliRepo, files: [file], smoke: true });
    assert.deepEqual(plan.capabilities, ["adapter:kimi-code"]);
    assert.deepEqual(plan.commands, [
      { cwd: ".", argv: ["node", "--test", "tools/scripts/adapter-transcript.test.mjs"], agent: "kimi-code" },
      { check: "adapter-smoke", agent: "kimi-code" },
      { cwd: "cli", argv: ["cargo", "test", "-p", "licoup-agent-kimi"] },
    ]);
  }
});

test("independent and nested CLI components schedule the nearest Cargo manifest", t => {
  const cliRepo = temp(t);
  const dirs = ["components/analytics", "components/endpoint-collaboration", "components/endpoint-collaboration/cleanup"];
  for (const dir of dirs) put(cliRepo, `${dir}/Cargo.toml`, "[workspace]");
  const files = dirs.map(dir => dir + "/src/lib.rs");
  const plan = buildPlan({ cliRepo, files });
  assert.deepEqual(plan.capabilities, ["cli-component"]);
  assert.deepEqual(plan.commands, dirs.map(dir => ({ cwd: "cli", argv: ["cargo", "test", "--manifest-path", `${dir}/Cargo.toml`] })));
});

test("package source and directly changed package tests run in the owning Flutter package", () => {
  const cwd = "packages/presentation_flutter";
  const file = "test/input_field_test.dart";
  const direct = buildPlan({ files: [`${cwd}/${file}`] });
  assert.deepEqual(direct.commands, [{ cwd, argv: ["flutter", "test", file] }]);
  const source = buildPlan({ files: [`${cwd}/lib/presentation_flutter.dart`] });
  assert.ok(source.commands.find(c => c.cwd === cwd)?.argv.includes(file));
});

test("model lifecycle preserves borrowed services and releases owned ones after success or failure", async t => {
  const leaseDir = temp(t);
  for (const running of [true, false]) for (const fail of [true, false]) {
    const actions = [];
    const run = withLocalModel(() => running, action => actions.push(action), () => {
      actions.push("turn");
      if (fail) throw Error("turn rejected");
      return "receipt";
    }, { leaseDir });
    if (fail) await assert.rejects(run, /turn rejected/);
    else assert.equal(await run, "receipt");
    assert.deepEqual(actions, running ? ["turn"] : ["up", "turn", "down"]);
  }
});

for (const external of [false, true]) {
  test(`overlapping model borrowers respect ${external ? "external" : "pool"} ownership`, async t => {
    const leaseDir = path.join(temp(t), "leases");
    const actions = [];
    let running = external;
    const launch = action => { actions.push(action); running = action === "up"; };
    function borrow() {
      const entered = Promise.withResolvers(), finish = Promise.withResolvers();
      const task = withLocalModel(() => running, launch, () => {
        entered.resolve();
        return finish.promise;
      }, { leaseDir });
      return { entered: entered.promise, finish: finish.resolve, task };
    }
    const a = borrow();
    await a.entered;
    const b = borrow();
    await b.entered;
    a.finish();
    await a.task;
    assert.equal(running, true);
    assert.deepEqual(actions, external ? [] : ["up"]);
    b.finish();
    await b.task;
    assert.deepEqual(actions, external ? [] : ["up", "down"]);
    if (process.getuid) {
      assert.equal(statSync(leaseDir).mode & 0o777, 0o700);
      assert.equal(statSync(path.join(leaseDir, "state.json")).mode & 0o777, 0o600);
    }
  });
}

test("a dead lock owner and dead leases cannot hold the next model borrower", async t => {
  const leaseDir = temp(t);
  const dead = process.pid + 1;
  put(leaseDir, `lock/${dead}-abc`, "");
  put(leaseDir, "state.json", JSON.stringify({ managedByPool: false, serviceIdentity: null, holders: { stale: dead } }));
  const actions = [];
  await withLocalModel(() => true, action => actions.push(action), () => actions.push("borrow"), {
    leaseDir, isPidAlive: pid => pid !== dead,
  });
  assert.deepEqual(actions, ["borrow"]);
  assert.deepEqual(JSON.parse(readFileSync(path.join(leaseDir, "state.json"))), { managedByPool: false, serviceIdentity: null, holders: {} });
  assert.ok(!existsSync(path.join(leaseDir, "lock")));
});

test("separate HOME and TMPDIR borrowers start and stop the same helper and watchdog", async t => {
  const serviceKey = `test-${randomUUID()}`;
  const account = temp(t);
  const helperFiles = home => path.join(home, ".ollama", "local-llm");
  const pool = path.join(helperFiles(account), "licoup-leases", serviceKey);
  const cwd = temp(t);
  writeFileSync(path.join(cwd, "local-llm"), `#!/bin/sh
set -eu
case "$HOME" in "$FAKE_ACCOUNT"|"$BORROWER_HOME") ;; *) exit 64 ;; esac
[ "$LICOUP_HOME" = "$EXPECTED_LICOUP_HOME" ]
dir="$HOME/.ollama/local-llm"
mkdir -p "$dir"
case "$1" in
  up)
    sleep 60 </dev/null >/dev/null 2>&1 &
    pid=$!
    echo "$pid" >"$dir/watchdog.pid"
    echo "$pid" >"$dir/serve.pid"
    echo "$pid" >test-watchdog.pid
    echo 60 >"$dir/deadline"
    touch running
    ;;
  down)
    kill "$(cat "$dir/watchdog.pid")"
    rm "$dir/watchdog.pid" "$dir/serve.pid" "$dir/deadline" running
    ;;
  *) exit 64 ;;
esac
echo "$1:$BORROWER" >>actions
`, { mode: 0o700 });
  const actions = () => readFileSync(path.join(cwd, "actions"), "utf8").trim().split("\n");
  const holders = () => Object.values(JSON.parse(readFileSync(path.join(pool, "state.json"))).holders);
  const workers = [];
  const homes = [account];
  const worker = `
    import { existsSync } from "node:fs";
    import { once } from "node:events";
    import os from "node:os";
    const user = os.userInfo();
    os.userInfo = () => ({ ...user, homedir: process.env.FAKE_ACCOUNT });
    const [module, serviceKey] = process.argv.slice(1);
    const { withLocalModelHelper } = await import(module);
    await withLocalModelHelper(process.env, async () => {
      const finish = once(process, "message");
      process.send("joined");
      await finish;
    }, { serviceKey, checkRunning: () => existsSync("running") });
    process.disconnect();`;
  async function join(name) {
    const module = new URL("./lib/capability-live.mjs", import.meta.url).href;
    const home = temp(t), isolated = temp(t);
    homes.push(home);
    const child = spawn(process.execPath, ["--input-type=module", "-e", worker, module, serviceKey], {
      cwd, stdio: ["ignore", "ignore", "inherit", "ipc"],
      env: { ...process.env, HOME: home, TMPDIR: temp(t), LICOUP_HOME: isolated, EXPECTED_LICOUP_HOME: isolated,
        PATH: cwd + path.delimiter + process.env.PATH, FAKE_ACCOUNT: account, BORROWER: name, BORROWER_HOME: home },
    });
    const closed = once(child, "close");
    workers.push({ child, closed });
    const [message] = await Promise.race([once(child, "message"), closed]);
    assert.equal(message, "joined", `${name} must acquire a lease before exiting`);
    return { pid: child.pid, finish: async () => {
      child.send("finish");
      assert.deepEqual(await closed, [0, null]);
    } };
  }
  const pidFile = path.join(cwd, "test-watchdog.pid");
  const alive = pid => {
    try { process.kill(pid, 0); return true; } catch (error) { if (error.code !== "ESRCH") throw error; return false; }
  };
  let reaped = false;
  try {
    const a = await join("A");
    const pid = Number(readFileSync(pidFile, "utf8"));
    assert.match(JSON.parse(readFileSync(path.join(pool, "state.json"))).serviceIdentity, new RegExp(`^pid:${pid}:.+`));
    const b = await join("B");
    assert.deepEqual(new Set(holders()), new Set([a.pid, b.pid]));
    await a.finish();
    assert.deepEqual(holders(), [b.pid]);
    assert.ok(existsSync(path.join(cwd, "running")));
    assert.ok(alive(pid));
    assert.deepEqual(actions(), ["up:A"]);
    await b.finish();
    assert.ok(!existsSync(path.join(cwd, "running")));
    assert.deepEqual(actions(), ["up:A", "down:B"]);
    for (let tries = 0; tries < 100 && alive(pid); tries++) await delay(20);
    reaped = !alive(pid);
    assert.ok(reaped, "watchdog survived teardown");
    for (const home of homes) for (const file of ["serve.pid", "watchdog.pid", "deadline"]) {
      assert.ok(!existsSync(path.join(helperFiles(home), file)), `leftover helper file: ${file}`);
    }
  } finally {
    for (const { child } of workers) if (child.exitCode === null && child.signalCode === null) child.kill();
    await Promise.allSettled(workers.map(w => w.closed));
    if (!reaped && existsSync(pidFile)) {
      const pid = Number(readFileSync(pidFile, "utf8"));
      if (alive(pid)) process.kill(pid);
    }
  }
});

for (const replacement of [false, true]) {
  test(`crashed model lease ${replacement ? "preserves external replacement" : "adopts its original service"}`, t => {
    const cwd = temp(t), leaseDir = temp(t);
    const worker = `
      import { appendFileSync, existsSync, readFileSync, unlinkSync, writeFileSync } from "node:fs";
      const [module, leaseDir, action] = process.argv.slice(1);
      const { withLocalModel } = await import(module);
      await withLocalModel(() => existsSync("running"), event => {
        if (event === "up") writeFileSync("running", "svc-1", { flag: "wx" });
        else unlinkSync("running");
        appendFileSync("actions", event + "\\n");
      }, () => { if (action === "crash") process.exit(0); }, {
        leaseDir, serviceIdentity: () => readFileSync("running", "utf8"),
      });`;
    const borrow = action => {
      const module = new URL("./lib/local-model-lease.mjs", import.meta.url).href;
      const result = spawnSync(process.execPath, ["--input-type=module", "-e", worker, module, leaseDir, action],
        { cwd, env: { ...process.env, LICOUP_HOME: temp(t) }, encoding: "utf8" });
      assert.ifError(result.error);
      assert.equal(result.status, 0, result.stderr);
      return result.pid;
    };
    const owner = borrow("crash");
    const state = () => JSON.parse(readFileSync(path.join(leaseDir, "state.json")));
    assert.deepEqual(Object.values(state().holders), [owner]);
    assert.equal(state().serviceIdentity, "svc-1");
    if (replacement) put(cwd, "running", "svc-2");
    borrow("finish");
    assert.deepEqual(state(), { managedByPool: false, serviceIdentity: null, holders: {} });
    assert.deepEqual(readFileSync(path.join(cwd, "actions"), "utf8").trim().split("\n"), replacement ? ["up"] : ["up", "down"]);
    if (replacement) assert.equal(readFileSync(path.join(cwd, "running"), "utf8"), "svc-2");
    else assert.ok(!existsSync(path.join(cwd, "running")));
  });
}

test("a partially started model is cleaned up when first lease acquisition fails", async t => {
  const actions = [];
  await assert.rejects(withLocalModel(() => false, action => {
    actions.push(action);
    if (action === "up") throw Error("startup failed");
  }, () => assert.fail("unexpected turn"), { leaseDir: temp(t) }), /startup failed/);
  assert.deepEqual(actions, ["up", "down"]);
});

test("wrong executable cannot populate the native probe cache", async t => {
  const cache = temp(t);
  await assert.rejects(() => smokeAdapter(null, temp(t), root, "codex", cache, null, {
    CODEX_PATH: process.env.LICOUP_CLI_BIN || process.execPath,
  }), /native handshake failed|native response|identity\/version/);
  assert.ok(!existsSync(path.join(cache, "verify-cache.json")));
});

test("a real Codex handshake is cached only for that executable and converter source", async t => {
  const codex = process.env.PATH.split(path.delimiter).map(dir => path.join(dir, "codex")).find(existsSync);
  if (!codex) return t.skip("Codex not installed");
  const cliRepo = temp(t), cache = temp(t);
  put(cliRepo, "crates/vendor/package/package-release.json", '{"converter":{"sourceFormat":"codex.app-server.v1"}}');
  const probe = executable => smokeAdapter(null, temp(t), root, "codex", cache, cliRepo, { CODEX_PATH: executable });
  assert.equal(await probe(codex), "verified");
  assert.equal(await probe(codex), "cached");
  put(cliRepo, "crates/vendor/src/lib.rs", "changed");
  assert.equal(await probe(codex), "verified");
  const alternate = path.join(temp(t), "codex");
  symlinkSync(codex, alternate);
  assert.equal(await probe(alternate), "verified");
  assert.equal(await probe(alternate), "cached");
  const file = path.join(cache, "verify-cache.json");
  const old = JSON.parse(readFileSync(file));
  old.codex.binaryVersion = "previous installed version";
  writeFileSync(file, JSON.stringify(old));
  assert.equal(await probe(alternate), "verified");
});

function codexSmoke(t) {
  const dir = temp(t), repo = path.join(dir, "desktop"), home = temp(t), cache = temp(t);
  for (const file of [`${manifestDir}/codex.json`, "apps/desktop/assets/agent-render-adapters/codex.json", `${replay}/codex`]) {
    cpSync(path.join(root, file), path.join(repo, file), { recursive: true });
  }
  const executable = path.join(dir, "codex");
  writeFileSync(executable, `#!${process.execPath}
if (process.argv[2] === "--version") console.log("codex-cli 1.0.0");
else process.stdin.once("data", data => {
  const { id, params: { clientInfo } } = JSON.parse(data);
  require("node:fs").appendFileSync("handshakes", "1");
  console.log(JSON.stringify({ id, result: { codexHome: process.env.CODEX_HOME, userAgent: clientInfo.name + "/1.0.0 fixture" } }));
});`, { mode: 0o755 });
  return { dir, cache, calls: () => readFileSync(path.join(home, "handshakes"), "utf8"),
    probe: (env = {}) => smokeAdapter(null, home, repo, "codex", cache, undefined, { CODEX_PATH: executable, ...env }) };
}

test("conventional sibling converter changes invalidate smoke without explicit cliRepo", async t => {
  const f = codexSmoke(t);
  const sibling = path.join(f.dir, "LicoUp-CLI");
  const crate = "crates/licoup-agent-codex";
  put(sibling, "Cargo.toml", "[workspace]");
  put(sibling, `${crate}/package/package-release.json`, '{"converter":{"sourceFormat":"codex.app-server.v1"}}');
  assert.equal(await f.probe(), "verified");
  assert.equal(await f.probe(), "cached");
  put(sibling, `${crate}/src/lib.rs`, "changed");
  assert.equal(await f.probe(), "verified");
  assert.equal(f.calls(), "11");
});

test("missing converter checkout always probes live without touching the cache", async t => {
  const f = codexSmoke(t);
  assert.equal(await f.probe(), "verified");
  assert.ok(!existsSync(path.join(f.cache, "verify-cache.json")));
  put(f.cache, "verify-cache.json", "unreadable as JSON");
  assert.equal(await f.probe(), "verified");
  assert.equal(readFileSync(path.join(f.cache, "verify-cache.json"), "utf8"), "unreadable as JSON");
  assert.equal(f.calls(), "11");
});
