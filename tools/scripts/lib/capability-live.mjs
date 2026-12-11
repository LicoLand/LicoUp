import assert from "node:assert/strict";
import { execFile, execFileSync, spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { createServer } from "node:http";
import { once } from "node:events";
import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import { localModelHelperEnv, localModelOrigin as origin, withLocalModel } from "./local-model-lease.mjs";

export { withLocalModel };
export { cachedSmoke, smokeAdapter } from "./adapter-smoke.mjs";

const model = "gemma4:e4b";

async function isRunning() {
  try {
    const response = await fetch(`${origin}/api/version`, { redirect: "error" });
    assert.ok(response.ok && (await response.json()).version, "Invalid loopback Ollama service");
    return true;
  } catch (error) {
    if (error.cause?.code === "ECONNREFUSED") return false;
    throw error;
  }
}

function runningServiceIdentity(home) {
  let pid;
  try { pid = readFileSync(path.join(home, ".ollama/local-llm/serve.pid"), "utf8").trim(); } catch (error) {
    if (error.code === "ENOENT") return "external";
    throw error;
  }
  if (!/^[1-9]\d*$/.test(pid)) return null;
  const result = spawnSync("ps", ["-p", pid, "-o", "lstart="], { encoding: "utf8", env: { ...process.env, LC_ALL: "C", TZ: "UTC" } });
  if (result.error) throw result.error;
  const started = result.stdout.trim();
  return result.status === 0 && started ? `pid:${pid}:${started}` : null;
}

export function withLocalModelHelper(env, run, { checkRunning = isRunning, ...options } = {}) {
  const helperEnv = localModelHelperEnv(env);
  return withLocalModel(checkRunning, action => execFileSync("local-llm", [action], { env: helperEnv, stdio: "inherit" }), run, {
    ...options, serviceIdentity: () => runningServiceIdentity(helperEnv.HOME),
  });
}

export async function liveTurn(binary, home) {
  const env = { ...process.env, LICOUP_HOME: home, LICOUP_CLI_BIN: binary };
  return withLocalModelHelper(env, async () => {
    const receipt = randomUUID();
    let answered = false;
    // The built-in runtime speaks OpenAI; use a private loopback port rather
    // than reconfiguring the user's gateway. Ollama owns the actual reply.
    const gateway = createServer(async (request, response) => {
      try {
        assert.equal(request.method, "POST");
        assert.equal(request.url, "/v1/chat/completions");
        const chunks = [];
        let size = 0;
        for await (const chunk of request) {
          size += chunk.length;
          assert.ok(size <= 1024 * 1024);
          chunks.push(chunk);
        }
        const body = JSON.parse(Buffer.concat(chunks));
        assert.equal(body.model, model);
        assert.ok(body.messages.some(m => m.role === "user" && m.content.includes(receipt)));
        const upstream = await fetch(`${origin}/api/chat`, {
          method: "POST", redirect: "error", headers: { "content-type": "application/json" },
          body: JSON.stringify({ model, messages: body.messages, tools: body.tools, stream: false, think: false,
            options: { temperature: 0 } }),
        });
        assert.ok(upstream.ok, `Ollama HTTP ${upstream.status}`);
        const result = await upstream.json();
        assert.ok(result.done && result.model === model && result.message.role === "assistant");
        answered = result.message.content.includes(receipt);
        const message = { ...result.message };
        if (message.tool_calls) message.tool_calls = message.tool_calls.map(call => ({ ...call, type: "function",
          function: { ...call.function, arguments: JSON.stringify(call.function.arguments) } }));
        const data = JSON.stringify({ model, choices: [{ index: 0, finish_reason: message.tool_calls?.length ? "tool_calls" : "stop", message }] });
        response.writeHead(200, { "content-type": "application/json", "content-length": Buffer.byteLength(data) }).end(data);
      } catch (error) {
        response.writeHead(502).end(JSON.stringify({ error: error.message }));
      }
    });
    gateway.listen(0, "127.0.0.1");
    await once(gateway, "listening");
    try {
      await promisify(execFile)("flutter", ["test", "--no-pub", "--reporter", "expanded",
        "test/native_json_rpc_cli_contract_test.dart", "--plain-name", "built-in Agent echoes a live model receipt"], {
        cwd: fileURLToPath(new URL("../../../apps/desktop/", import.meta.url)),
        env: { ...env, LICOUP_VERIFY_RECEIPT: receipt, LICOUP_VERIFY_GATEWAY_PORT: String(gateway.address().port) },
      }).catch(error => { throw Error(error.stdout || error.message); });
      assert.ok(answered, "No matching live model response");
      return { agent: "lico-agent", model, receipt };
    } finally {
      await new Promise(resolve => gateway.close(resolve));
    }
  });
}
