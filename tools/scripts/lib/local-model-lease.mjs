import { randomUUID } from "node:crypto";
import { existsSync, lstatSync, mkdirSync, readdirSync, readFileSync, realpathSync, renameSync, rmdirSync, unlinkSync, writeFileSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import { setTimeout as delay } from "node:timers/promises";

export const localModelOrigin = "http://127.0.0.1:11434";

export function localModelHelperEnv(baseEnv = process.env) {
  const home = os.userInfo().homedir;
  if (!existsSync(home)) throw Error("The local model helper requires an account home for its PID and watchdog files");
  return { ...baseEnv, HOME: home };
}

function accountLeaseDir(serviceKey = new URL(localModelOrigin).host) {
  const key = serviceKey.toLowerCase().replaceAll(":", "-");
  if (!/^[a-z0-9][a-z0-9._-]*$/.test(key)) throw Error("Invalid local model service key");
  // The same loopback service is visible to verifiers with different HOME and TMPDIR.
  const home = os.userInfo().homedir;
  if (existsSync(home)) return path.join(home, ".ollama", "local-llm", "licoup-leases", key);
  if (process.platform === "win32") throw Error("Local model leases require an account profile directory");
  return path.join(realpathSync("/tmp"), `licoup-local-llm-lease-${process.getuid()}-${key}`);
}

function pidAlive(pid) {
  try { process.kill(pid, 0); return true; } catch (error) {
    if (error.code === "ESRCH") return false;
    if (error.code === "EPERM") return true;
    throw error;
  }
}

function removeMarker(dir, owner) {
  if (owner) {
    try { unlinkSync(path.join(dir, owner)); } catch (error) {
      if (error.code !== "ENOENT") throw error;
    }
  }
  // Another contender may already have replaced an empty directory with its
  // populated claim. Never recursively delete a lock by its reusable name.
  try { rmdirSync(dir); } catch (error) {
    if (!["ENOENT", "ENOTEMPTY", "EEXIST"].includes(error.code)) throw error;
  }
}

async function underLock(dir, isPidAlive, action) {
  const lock = path.join(dir, "lock");
  const owner = `${process.pid}-${randomUUID()}`;
  const claim = path.join(dir, `claim-${owner}`);
  mkdirSync(claim, { mode: 0o700 });
  let acquired = false;
  try {
    // Publish an already populated lock: a crash cannot leave an unidentifiable owner.
    writeFileSync(path.join(claim, owner), "", { mode: 0o600, flag: "wx" });
    while (!acquired) {
      try {
        renameSync(claim, lock);
        acquired = true;
      } catch (error) {
        if (!["ENOTEMPTY", "EEXIST", "EPERM"].includes(error.code)) throw error;
        let entries;
        try { entries = readdirSync(lock); } catch (readError) {
          if (readError.code === "ENOENT" && error.code !== "EPERM") continue;
          throw readError;
        }
        const [marker] = entries;
        if (entries.length > 1 || (marker && !/^[1-9]\d*-[\da-f-]+$/.test(marker))) throw Error("Invalid local model lock");
        if (!marker || !isPidAlive(Number(marker.split("-")[0]))) removeMarker(lock, marker);
        else await delay(50);
      }
    }
    return await action();
  } finally {
    removeMarker(acquired ? lock : claim, owner);
  }
}

function readState(file, isPidAlive) {
  let state;
  try { state = JSON.parse(readFileSync(file, "utf8")); } catch (error) {
    if (error.code === "ENOENT") return { managedByPool: false, serviceIdentity: null, holders: {} };
    throw error;
  }
  for (const [id, pid] of Object.entries(state.holders)) if (!isPidAlive(pid)) delete state.holders[id];
  return state;
}

export async function withLocalModel(isRunning, launch, run, {
  serviceKey, leaseDir = accountLeaseDir(serviceKey),
  isPidAlive = pidAlive, serviceIdentity,
} = {}) {
  mkdirSync(leaseDir, { recursive: true, mode: 0o700 });
  const stat = lstatSync(leaseDir);
  if (!stat.isDirectory() || (process.getuid && (stat.uid !== process.getuid() || (stat.mode & 0o077)))) {
    throw Error("Local model leases require a private state directory");
  }
  const id = randomUUID();
  const file = path.join(leaseDir, "state.json");
  const currentIdentity = serviceIdentity ?? (() => "pool-managed");
  const locked = action => underLock(leaseDir, isPidAlive, () => action(readState(file, isPidAlive)));
  const save = state => {
    const tmp = path.join(leaseDir, `state-${id}.tmp`);
    writeFileSync(tmp, JSON.stringify(state), { mode: 0o600, flag: "wx" });
    renameSync(tmp, file);
  };
  await locked(async state => {
    const running = await isRunning();
    const first = !Object.keys(state.holders).length;
    try {
      if (!running) {
        await launch("up");
        state.managedByPool = true;
        state.serviceIdentity = await currentIdentity();
      } else if (first && state.managedByPool) {
        // A dead holder leaves ownership behind, but a replacement service is not ours.
        const current = await currentIdentity();
        state.managedByPool = current != null && current !== "external" && current === (state.serviceIdentity ?? "pool-managed");
        if (!state.managedByPool) state.serviceIdentity = null;
      }
      state.holders[id] = process.pid;
      save(state);
    } catch (error) {
      // A failed first launch can already have started the service.
      if (first && !running) await launch("down");
      throw error;
    }
  });
  try {
    return await run();
  } finally {
    await locked(async state => {
      delete state.holders[id];
      const stop = state.managedByPool && !Object.keys(state.holders).length;
      if (stop) {
        state.managedByPool = false;
        state.serviceIdentity = null;
      }
      save(state);
      if (stop) await launch("down");
    });
  }
}
