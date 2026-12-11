import assert from "node:assert/strict";
import { once } from "node:events";
import { spawn, spawnSync } from "node:child_process";
import { createHash, randomUUID } from "node:crypto";
import { accessSync, realpathSync, constants, existsSync, readFileSync, readdirSync, renameSync, statSync, writeFileSync } from "node:fs";
import { adapterOwners, manifestDir, resolveConverterRepo } from "./adapter-owners.mjs";
import path from "node:path";

function isolatedEnv(home) {
  return {
    PATH: process.env.PATH, HOME: home, USERPROFILE: home, LICOUP_HOME: home,
    CODEX_HOME: home, XDG_STATE_HOME: home, XDG_CONFIG_HOME: home, XDG_DATA_HOME: home, XDG_CACHE_HOME: home,
    ...(process.platform === "win32" && { SystemRoot: process.env.SystemRoot, APPDATA: home, LOCALAPPDATA: home }),
  };
}

function readCache(home) {
  try {
    return JSON.parse(readFileSync(path.join(home, "verify-cache.json"), {
      encoding: "utf8", flag: constants.O_RDONLY | (constants.O_NOFOLLOW ?? 0),
    }));
  } catch (error) {
    if (error.code === "ENOENT") return {};
    throw error;
  }
}

export async function cachedSmoke(home, agent, binaryVersion, adapterHash, probe) {
  const cache = readCache(home);
  const entry = cache[agent];
  if (entry?.binaryVersion === binaryVersion && entry?.adapterHash === adapterHash) return "cached";
  await probe();
  const partial = path.join(home, `verify-cache-${randomUUID()}.tmp`);
  writeFileSync(partial, JSON.stringify({ ...readCache(home), [agent]: { binaryVersion, adapterHash } }), { mode: 0o600, flag: "wx" });
  renameSync(partial, path.join(home, "verify-cache.json"));
  return "verified";
}

function adapterFingerprint(repo, cliRepo, agent, binary, env) {
  const effectiveCliRepo = resolveConverterRepo(repo, cliRepo, env);
  if (!effectiveCliRepo) return null;
  const [dir] = adapterOwners(effectiveCliRepo, [agent]).keys();
  assert.ok(dir, `Missing native converter package for ${agent}`);
  const stat = statSync(binary, { bigint: true });
  const hash = createHash("sha256").update(`${binary}:${realpathSync(binary)}:${stat.dev}:${stat.ino}:${stat.size}:${stat.mtimeNs}:${stat.ctimeNs}\0`);
  function add(base, file) {
    hash.update(file).update("\0").update(readFileSync(path.join(base, file))).update("\0");
  }
  function tree(base, dir) {
    if (!existsSync(path.join(base, dir))) return;
    for (const entry of readdirSync(path.join(base, dir), { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name))) {
      const name = path.join(dir, entry.name);
      if (entry.isDirectory() && entry.name !== "target") tree(base, name);
      else if (entry.isFile()) add(base, name);
    }
  }
  add(repo, `${manifestDir}/${agent}.json`);
  const render = `apps/desktop/assets/agent-render-adapters/${agent}.json`;
  add(repo, existsSync(path.join(repo, render)) ? render : "apps/desktop/assets/agent-render-adapters/generic.json");
  tree(repo, `apps/desktop/test/fixtures/adapter-replay/${agent}`);
  tree(effectiveCliRepo, dir);
  return hash.digest("hex");
}

async function exchange(executable, args, request, options, agent, id = request.id) {
  const grouped = process.platform !== "win32";
  const child = spawn(executable, args, { cwd: options.cwd, env: options.env, detached: grouped, stdio: ["pipe", "pipe", "ignore"] });
  const closed = once(child, "close");
  const timeout = setTimeout(() => stop(), options.timeout);
  function stop() {
    if (!child.pid || child.exitCode !== null || child.signalCode !== null) return;
    try {
      if (grouped) process.kill(-child.pid, "SIGKILL");
      else child.kill();
    } catch (error) {
      if (error.code !== "ESRCH" && error.code !== "EPERM") throw error;
      child.kill();
    }
  }
  try {
    child.stdin.on("error", () => {});
    child.stdin.write(JSON.stringify(request) + "\n");
    child.stdout.setEncoding("utf8");
    let buffer = "", bytes = 0;
    for await (const chunk of child.stdout) {
      buffer += chunk;
      bytes += Buffer.byteLength(chunk);
      assert.ok(bytes <= options.maxBuffer, `${agent}: probe output limit`);
      let end;
      while ((end = buffer.indexOf("\n")) !== -1) {
        const line = buffer.slice(0, end);
        buffer = buffer.slice(end + 1);
        if (!line.trim()) continue;
        const frame = JSON.parse(line);
        if (frame.id !== id && frame.response?.request_id !== id) continue;
        assert.ok(!frame.error, `${agent}: native response rejected`);
        return frame;
      }
    }
    throw Error(`${agent}: no matching native response`);
  } finally {
    clearTimeout(timeout);
    stop();
    await closed;
  }
}

async function probeProtocol(agent, manifest, executable, version, options) {
  const call = (args, request, id) => exchange(executable, args, request, options, agent, id);
  const args = manifest.transport.fixedLaunchArguments;
  const clientInfo = { name: "licoup-verifier", version: "1" };
  if (agent === "codex") {
    const { result } = await call(["app-server", "--listen", "stdio://"], { id: 1, method: "initialize", params: { clientInfo } });
    const reported = /^codex-cli (\S+)$/.exec(version)?.[1];
    assert.ok(reported && result?.userAgent?.startsWith(`${clientInfo.name}/${reported} `) && result.codexHome,
      "Codex initialize identity/version mismatch");
  } else if (manifest.transport.family === "acp" || ["opencode", "antigravity", "kilo-code"].includes(agent)) {
    const { result } = await call(manifest.transport.family === "acp" ? args : ["acp"], { jsonrpc: "2.0", id: 1, method: "initialize",
      params: { protocolVersion: 1, clientCapabilities: {}, clientInfo } });
    const name = result?.agentInfo?.name?.toLowerCase();
    const product = agent.replace(/-code$/, "");
    assert.ok(result?.protocolVersion === 1 && name?.split(/[^a-z0-9]+/).includes(product) &&
      result.agentInfo.version && version.includes(result.agentInfo.version), `${agent}: ACP identity/version mismatch`);
  } else if (agent === "deepseek-harness") {
    const { result } = await call(args, { jsonrpc: "2.0", id: "initialize", method: "initialize",
      params: { cwd: options.cwd, provider: "deepseek", model: "offline" } });
    assert.ok(result?.serverInfo?.name === "deepseek-harness-sdk-runtime" &&
      result.serverInfo.version && version.includes(result.serverInfo.version), "DeepSeek SDK identity/version mismatch");
  } else if (agent === "lico-agent") {
    const session = randomUUID();
    const state = await call(["agent", "run", ...args, "--workspace", options.cwd, "--gateway-base-url", "http://127.0.0.1:1",
      "--session-id", session, "--model", "offline", "--profile", "base"], { type: "get_state", id: 1 });
    assert.ok(/^licoup \S+$/.test(version) && state.success && state.data.profile === "base" && state.data.sessionId === session);
  } else if (agent === "pi") {
    const state = await call(args, { type: "get_state", id: "verify" });
    assert.ok(state.type === "response" && state.command === "get_state" && state.success && state.data.sessionId &&
      typeof state.data.thinkingLevel === "string" && /\d+\.\d+\.\d+/.test(version), "Pi state probe rejected");
  } else if (agent === "claude-code") {
    const id = randomUUID();
    const { response } = await call([...args, "--verbose"], { type: "control_request", request_id: id, request: { subtype: "initialize" } }, id);
    assert.ok(version.includes("(Claude Code)") && response.subtype === "success" &&
      Array.isArray(response.response.commands), "Claude Code control initialization rejected");
  } else {
    throw Error(`${agent}: no read-only native identity exchange configured for ${manifest.identity.runtimeProtocol}`);
  }
}

export async function smokeAdapter(binary, home, repo, agent, cache, cliRepo, overrides = process.env) {
  const manifest = JSON.parse(readFileSync(path.join(repo, manifestDir, `${agent}.json`), "utf8"));
  const selection = manifest.configuration.binaryEnvironmentKeys?.map(k => overrides[k]).find(Boolean) ??
    ({ "lico-agent": binary, "claude-code": "claude", "deepseek-harness": "dsh", "kimi-code": "kimi", "kilo-code": "kilo", antigravity: "agy" }[agent] ?? agent);
  const candidates = selection.includes(path.sep) ? [path.resolve(selection)] :
    process.env.PATH.split(path.delimiter).map(dir => path.join(dir, selection));
  const executable = candidates.find(file => {
    try { accessSync(file, constants.X_OK); return statSync(file).isFile(); } catch { return false; }
  });
  assert.ok(executable, `${agent}: executable not found`);
  const opts = { cwd: home, env: isolatedEnv(home), encoding: "utf8", timeout: 15000, maxBuffer: 1024 * 1024 };
  const version = spawnSync(executable, ["--version"], opts);
  assert.equal(version.status, 0, `${agent} version probe failed`);
  const label = version.stdout.trim() || version.stderr.trim();
  assert.ok(label && label.length < 1024, "invalid version response");
  const digest = () => adapterFingerprint(repo, cliRepo, agent, executable, overrides);
  const fingerprint = digest();
  if (fingerprint === null) {
    await probeProtocol(agent, manifest, executable, label, opts);
    return "verified";
  }
  return cachedSmoke(cache, agent, label, fingerprint, async () => {
    await probeProtocol(agent, manifest, executable, label, opts);
    assert.equal(digest(), fingerprint, "executable or adapter changed during probe");
  });
}
