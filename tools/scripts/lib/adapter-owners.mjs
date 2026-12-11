import { existsSync, readFileSync, readdirSync } from "node:fs";
import path from "node:path";

export const manifestDir = "packages/contracts/client/fixtures/agent-conversation-adapter/manifests";

export function shippedAdapters(repo) {
  return readdirSync(path.join(repo, manifestDir), { withFileTypes: true })
    .filter(entry => entry.isFile() && entry.name.endsWith(".json"))
    .map(entry => path.basename(entry.name, ".json")).sort();
}

export function resolveConverterRepo(repo, cliRepo, env) {
  if (cliRepo) return path.resolve(cliRepo);
  const candidate = path.resolve(repo, env.LICOUP_CLI_REPO || "../LicoUp-CLI");
  return existsSync(path.join(candidate, "Cargo.toml")) ? candidate : null;
}

export function adapterOwners(cliRepo, ids) {
  const owners = new Map();
  if (!cliRepo || !existsSync(path.join(cliRepo, "crates"))) return owners;
  for (const entry of readdirSync(path.join(cliRepo, "crates"), { withFileTypes: true })) {
    if (!entry.isDirectory()) continue;
    const dir = `crates/${entry.name}`;
    const manifest = path.join(cliRepo, dir, "package/package-release.json");
    if (!existsSync(manifest)) continue;
    const format = JSON.parse(readFileSync(manifest)).converter?.sourceFormat;
    if (!format) continue;
    const id = [...ids].find(id => format.startsWith(`${id}.`) || format.startsWith(`${id}-`));
    if (!id) continue;
    if ([...owners.values()].includes(id)) throw Error(`Ambiguous converter ownership: ${id}`);
    owners.set(dir, id);
  }
  return owners;
}
