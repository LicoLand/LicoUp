import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import test, { after, before } from "node:test";
import { fileURLToPath } from "node:url";
import { adapterOwners, shippedAdapters } from "./lib/adapter-owners.mjs";
import { transcriptDigest } from "./lib/transcript-digest.mjs";

const root = fileURLToPath(new URL("../../", import.meta.url));
const read = file => JSON.parse(readFileSync(file));
const corpus = process.env.LICOUP_REPLAY_CORPUS_ROOT || path.join(root, "apps/desktop/test/fixtures/adapter-replay");
const expectedAgents = shippedAdapters(root);
assert.equal(expectedAgents.length, 12);
assert.ok(!expectedAgents.includes("cursor"));
const index = path.join(root, "apps/desktop/assets/agent-render-adapters/index.json");
if (existsSync(index)) {
  // VS Code is a render-only client; DeepSeek uses the generic renderer.
  const renderers = ["code", ...expectedAgents.map(id => id === "deepseek-harness" ? "generic" : id)];
  assert.deepEqual(read(index).adapters.toSorted(), renderers.map(id => `${id}.json`).sort());
}
const cliRepo = path.resolve(root, process.env.LICOUP_CLI_REPO || "../LicoUp-CLI");
if (existsSync(cliRepo)) assert.deepEqual([...adapterOwners(cliRepo, expectedAgents).values()].sort(), expectedAgents);
const only = process.env.LICOUP_VERIFY_ADAPTER;
if (only !== undefined) {
  assert.ok(expectedAgents.includes(only) && existsSync(path.join(corpus, only)), `No shipped transcript corpus for ${only}`);
} else {
  const directories = readdirSync(corpus, { withFileTypes: true }).filter(e => e.isDirectory()).map(e => e.name).sort();
  assert.deepEqual(directories, expectedAgents, "Transcript directories must match shipped adapters");
}
const selected = only ? [only] : expectedAgents;
const outcomeSlot = { "normal-turn": 0, "native-resume": 0, "agent-error": 1, "streaming-interruption": 2, "user-cancel": 3 };
const scenarios = Object.keys(outcomeSlot);

// The HTTP/SSE adapters can settle without projecting an error: a reasoning-only
// final message produces no output, and an abort still retrieves the partial reply.
const http = ["message", "reasoning-only", "invalid_json", "aborted-message"];
const acp = ["complete", "acp_prompt_rejected", "acp_json_line_invalid", "acp_turn_not_completed:cancelled"];
const settlements = {
  antigravity: ["terminal", "antigravity_cli_session_drift", "antigravity_hook_receipt_missing", "antigravity_cli_turn_failed"],
  "claude-code": ["protocol_finished", "claude_code_authentication_required", "claude_code_invalid_json", "claude_code_turn_failed"],
  codex: ["complete", "codex_turn_not_completed", "codex_app_server_invalid_json", "codex_turn_cancelled:cancelled"],
  copilot: acp,
  "deepseek-harness": ["turn", "session_mismatch", "invalid_json", "incomplete"],
  hermes: ["complete", "hermes_acp_prompt_failed", "acp_json_line_invalid", "hermes_acp_turn_not_completed:cancelled"],
  "kilo-code": http,
  "kimi-code": acp,
  "lico-agent": ["completed", "lico_agent_transcript_persist_failed", "invalid_json", "failed"],
  openclaw: ["complete", "openclaw_acp_prompt_failed", "openclaw_acp_invalid_json", "openclaw_acp_turn_not_completed:cancelled"],
  opencode: http,
  pi: ["complete", "pi_gateway_credentials_unavailable", "invalid_json", "pi_session_switch_cancelled"],
};

function terminalOutcome(frames, agent) {
  const last = frames.at(-1);
  const projection = last?.projection.at(-1);
  if (settlements[agent] === http && last) {
    if (!last.projection.length) {
      const parts = JSON.parse(last.payload).parts;
      if (parts?.length && parts.every(part => part.type === "reasoning")) return "reasoning-only";
    }
    if (projection?.effect === "message" && frames.some(frame => JSON.parse(frame.payload).aborted === true)) return "aborted-message";
  }
  const failure = projection?.fail ?? projection;
  const error = failure?.error ?? failure?.code;
  if (error) return failure.turnStatus === "cancelled" ? `${error}:cancelled` : error;
  if (projection?.effect === "protocol" && projection.complete?.turnStatus === "completed") return "complete";
  return projection?.effect;
}

// Launch inputs for the synthetic replay, independent of the captured agent responses.
const requestedSessions = {
  antigravity: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee", "lico-agent": "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
  codex: "synthetic-session", "claude-code": "synthetic-session", "deepseek-harness": "resumed-session-1",
  copilot: "native-session", hermes: "native-session", "kimi-code": "native-session", openclaw: "agent:main:acp:native-session",
  "kilo-code": "existing-kilo-native", opencode: "expected-open-native", pi: "pi-native-resume-1",
};

function sessionEvidence(agent, frames, resumed) {
  const why = `Missing ${resumed ? "native-resume" : "normal-turn"} evidence for ${agent}`;
  const effects = frames.flatMap(frame => frame.projection);
  const terminal = effects.at(-1);
  const wire = frame => JSON.parse(frame.payload);
  const identity = value => {
    assert.ok(typeof value === "string" && value.trim(), why);
    return value;
  };
  const session = value => {
    identity(value);
    if (resumed) assert.equal(value, requestedSessions[agent], why);
    return value;
  };
  if (agent === "codex") {
    const threads = effects.map(e => e.send).filter(send => ["thread/start", "thread/resume"].includes(send?.method));
    assert.deepEqual(threads.map(send => send.method), [resumed ? "thread/resume" : "thread/start"], why);
    if (resumed) assert.equal(session(threads[0].params.threadId), terminal.complete.threadId, why);
  } else if (agent === "pi") {
    const switched = frames.findIndex(frame => wire(frame).command === "switch_session");
    const prompt = frames.findIndex(frame => frame.projection.some(e => e.effect === "send" && e.type === "prompt"));
    assert.ok(prompt >= 0, why);
    if (resumed) {
      assert.ok(switched >= 0 && switched < prompt, why);
      const reply = wire(frames[switched]);
      assert.ok(reply.success && reply.data?.cancelled === false, why);
      const state = frames[switched].projection.find(e => e.effect === "send" && e.type === "get_state");
      assert.equal(state?.id, "lico-pi-switched-state", why);
      assert.equal(wire(frames[prompt]).id, state.id, why);
      assert.equal(session(wire(frames[prompt]).data.sessionId), terminal.sessionId, why);
    } else assert.equal(switched, -1, why);
  } else if (agent === "antigravity") {
    const requested = wire(frames.at(-1)).requestedSession;
    if (resumed) {
      assert.equal(session(requested), effects.find(e => e.effect === "session_identity")?.sessionId, why);
      assert.equal(requested, terminal.sessionId, why);
    } else assert.equal(requested, undefined, why);
  } else if (["copilot", "hermes", "kimi-code", "openclaw"].includes(agent)) {
    const opens = effects.filter(e => e.effect === "send" && ["session/new", "session/load"].includes(e.message.method));
    assert.deepEqual(opens.map(e => e.message.method), [resumed ? "session/load" : "session/new"], why);
    const open = opens[0].message;
    const reply = frames.map(wire).find(message => message.id === open.id)?.result;
    assert.equal(identity(reply?.sessionId), terminal.sessionId, why);
    const mode = reply.modes?.currentModeId;
    // Hermes exposes the loaded ACP mode as approvalPolicy; OpenClaw exposes it as reasoningEffort.
    const field = { hermes: "approvalPolicy", openclaw: "reasoningEffort" }[agent] ?? "mode";
    if (resumed) {
      assert.equal(session(open.params.sessionId), terminal.sessionId, why);
      assert.equal(terminal.effective[field], identity(mode), why);
    } else {
      assert.equal(open.params.sessionId, undefined, why);
      assert.notEqual(terminal.sessionId, requestedSessions[agent], why);
      assert.equal(mode, undefined, why);
      assert.equal(terminal.effective[field], null, why);
    }
  } else if (agent === "deepseek-harness") {
    const messages = frames.map(wire);
    const completedSession = session(messages.find(m => m.method === "session.status")?.params.sessionId);
    for (const message of messages.filter(m => m.method === "session.event")) assert.equal(message.params.sessionId, completedSession, why);
    const turn = identity(terminal.turnId);
    assert.ok(messages.some(m => m.result?.messageId === turn), why);
    if (resumed) assert.notEqual(turn, "message-1", why);
    else assert.equal(turn, "message-1", why);
  } else {
    const effect = { "claude-code": "protocol_finished", "lico-agent": "handshake", "kilo-code": "session", opencode: "session" }[agent];
    assert.ok(effect, why);
    const reported = session(effects.find(e => e.effect === effect)?.sessionId);
    const initial = wire(frames[0]);
    assert.equal(initial.session_id ?? initial.data?.sessionId ?? initial.id, reported, why);
    if (!resumed) assert.notEqual(reported, requestedSessions[agent], why);
  }
}

let sandbox, recorded;
before(() => {
  sandbox = mkdtempSync(path.join(os.tmpdir(), "licoup-parser-"));
  recorded = path.join(sandbox, "projections");
  const home = path.join(sandbox, "home");
  mkdirSync(home, { mode: 0o700 });
  for (const agent of selected) {
    mkdirSync(path.join(recorded, agent), { recursive: true });
    for (const scenario of scenarios) {
      const doc = read(path.join(corpus, agent, `${scenario}.json`));
      assert.equal(terminalOutcome(doc.frames, agent), settlements[agent][outcomeSlot[scenario]],
        `Missing terminal outcome for ${agent}/${scenario}`);
      if (scenario === "normal-turn" || scenario === "native-resume") {
        sessionEvidence(agent, doc.frames, scenario === "native-resume");
      }
      assert.equal(doc.redaction?.algorithm, "lico-transcript-redaction-v1", `Unknown redaction algorithm for ${agent}/${scenario}`);
      assert.equal(doc.redaction.contentSha256, transcriptDigest(doc), `Invalid redaction digest for ${agent}/${scenario}`);
      // Removing expected projections ensures an unregistered/skipped arm cannot pass.
      for (const frame of doc.frames) delete frame.projection;
      writeFileSync(path.join(recorded, agent, `${scenario}.json`), JSON.stringify(doc));
    }
  }
  const harness = process.env.LICOUP_REPLAY_HARNESS;
  const filter = "platform::native_agent_parser::replay::adapter_replay_record_projections";
  const flags = [filter, "--exact", "--ignored", "--nocapture"];
  const output = execFileSync(harness || "cargo", harness ? flags : ["test", "--offline", "--locked", "-p", "licoup", "--lib", "--", ...flags], {
    cwd: cliRepo,
    env: { ...process.env, LICOUP_HOME: home, LICO_ADAPTER_REPLAY_RECORD_ROOT: recorded }, encoding: "utf8",
  });
  assert.match(output, /test result: ok\. 1 passed/);
});
after(() => { if (sandbox) rmSync(sandbox, { recursive: true, force: true }); });

for (const agent of selected) {
  for (const scenario of scenarios) {
    test(`${agent} replays ${scenario}`, () => {
      const name = path.join(agent, `${scenario}.json`);
      const expected = read(path.join(corpus, name));
      const actual = read(path.join(recorded, name));
      assert.equal(expected.adapterId, agent);
      assert.equal(expected.scenario, scenario);
      assert.equal(expected.invocation.readOnly, true);
      assert.equal(expected.invocation.interface, "native-adapter-parser-replay");
      assert.ok(expected.frames.length);
      assert.equal(actual.frames.length, expected.frames.length);
      for (const [index, frame] of expected.frames.entries()) {
        assert.equal(frame.index, index);
        assert.equal(frame.direction, "agent-to-client");
        assert.ok(Array.isArray(frame.projection));
        assert.deepEqual(actual.frames[index].projection, frame.projection, `${agent}/${scenario} frame ${index}`);
      }
    });
  }
}
