import { execFileSync, spawnSync } from "node:child_process";
import { existsSync, lstatSync, mkdtempSync, readFileSync, readdirSync, realpathSync, rmSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { resolveLocalCliBinary } from "../../apps/desktop/scripts/run-macos-client.mjs";
import { adapterOwners, shippedAdapters } from "./lib/adapter-owners.mjs";
import { liveTurn, smokeAdapter } from "./lib/capability-live.mjs";

const root = fileURLToPath(new URL("../../", import.meta.url));
const desktop = "apps/desktop";
const manifestPath = "schemas/client_bridge/manifest.json";
const replayRoot = `${desktop}/test/fixtures/adapter-replay`;
const json = file => JSON.parse(readFileSync(file, "utf8"));
const sorted = items => [...new Set(items)].sort();
const adapterPattern = /^([a-z][a-z0-9-]*)$/;
const packagingPaths = [
  /^package\.json$/,
  /^apps\/desktop\/(?:packaging[./]|scripts\/(?:package-client[./]|(?:build-platform-release-package|stage-cli-release|(?:install|run)-macos-client|(?:gui-)?smoke-linux-bundle|verify-(?:macos|windows)-client-bundle)(?:\.test)?\.mjs$))/,
  /^tools\/(?:client-(?:release-|version\.|update-public-keys\.)|licoup-cli-release\.|release-plane\/|scripts\/(?:macos-release\/|client-update-manifest\.|lib\/(?:client-release-|release-tool-|update-signing-)))/,
];
const packagingTests = ["apps/desktop/scripts/run-macos-client.test.mjs", "tools/scripts/macos-release/release.test.mjs"];
const verificationTest = "tools/scripts/verify-capability-scope.test.mjs";
const transcriptTest = "tools/scripts/adapter-transcript.test.mjs";
const modulePath = /^(?:tools\/|apps\/desktop\/scripts\/).*\.m?js$/;

function adapterId(file, owners) {
  if (file.startsWith("crates/")) return owners.get(file.split("/").slice(0, 2).join("/"));
  const match = file.match(/(?:^|\/)(?:adapter-replay|adapters)\/([a-z][a-z0-9-]*)(?:\/|$)/) ??
    file.match(/(?:^|\/)(?:agent-render-adapters|agent-conversation-adapter\/manifests)\/([a-z][a-z0-9-]*)\.(?:json|svg)$/);
  return match && !["index", "generic", "code"].includes(match[1]) ? match[1] : null;
}

export function classify(files, manifest, owners = new Map(), graph = nodeDependents(root, files)) {
  const families = new Set();
  for (const file of files) {
    const exact = manifest.families.find(f => [f.schema, f.dartOutput].includes(file));
    const agent = adapterId(file, owners);
    const importers = graph.has(file) ? [...graph.get(file)] : [file];
    if (file === manifestPath) manifest.families.forEach(f => families.add(f.id));
    else if (exact) families.add(exact.id);
    else if (/^(?:docs\/|.*\.md$)/i.test(file)) continue;
    else if (importers.some(f => packagingPaths.some(pattern => pattern.test(f)))) families.add("packaging");
    else if (importers.some(f => f.endsWith(".test.mjs"))) families.add("verification");
    else if (agent) families.add(`adapter:${agent}`);
    else if (/\/native_client\/|\/stdio_rpc/.test(file)) {
      const family = manifest.families.find(f => file.includes(f.id));
      families.add(family?.id ?? "client_error");
    } else if (file.startsWith("components/")) families.add("cli-component");
    else if (file.startsWith("crates/") || /^Cargo\.(toml|lock)$/.test(file)) {
      const matches = manifest.families.filter(f => file.replaceAll("-", "_").includes(f.id));
      for (const f of matches.length ? matches : manifest.families) families.add(f.id);
    } else if (!file.includes("/frontend/") && file.startsWith(`${desktop}/lib/`)) {
      const capability = manifest.families.find(f => file.split(/[/.]/).some(segment =>
        segment === f.id || segment.startsWith(f.id + "_") || segment.endsWith("_" + f.id)));
      families.add(capability?.id ?? "desktop-ui");
    } else families.add("desktop-ui");
  }
  return sorted(families.size ? families : files.length ? ["docs-only"] : []);
}

function* walk(dir, pattern = /\.dart$/) {
  if (!existsSync(dir)) return;
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory() && entry.name !== "node_modules") yield* walk(file, pattern);
    else if (entry.isFile() && pattern.test(file)) yield file;
  }
}

function nodeDependents(repo, changed) {
  const sources = changed.filter(f => modulePath.test(f));
  const graph = new Map();
  if (!sources.length) return graph;
  const reverse = new Map();
  const specifiers = /\b(?:(?:import|export)\s+[\w$*,{}\s]+?\bfrom\s*|import\s*(?:\(\s*)?)["'](\.{1,2}\/[^"'\n]+)["']/g;
  for (const dir of ["tools", `${desktop}/scripts`]) {
    for (const full of walk(path.join(repo, dir), /\.m?js$/)) {
      const file = path.relative(repo, full).split(path.sep).join("/");
      for (const [, uri] of readFileSync(full, "utf8").matchAll(specifiers)) {
        const target = path.posix.join(path.posix.dirname(file), uri);
        if (!modulePath.test(target)) continue;
        if (!reverse.has(target)) reverse.set(target, new Set());
        reverse.get(target).add(file);
      }
    }
  }
  for (const source of sources) {
    const seen = new Set([source]);
    for (const file of seen) for (const importer of reverse.get(file) ?? []) seen.add(importer);
    graph.set(source, seen);
  }
  return graph;
}

export function affectedTests(repo, changed) {
  if (!changed.some(f => f.endsWith(".dart"))) return [];
  const packages = new Map([["licoup", desktop]]);
  const packageRoot = path.join(repo, "packages");
  if (existsSync(packageRoot)) {
    for (const entry of readdirSync(packageRoot, { withFileTypes: true })) {
      const dir = `packages/${entry.name}`;
      const manifest = path.join(repo, dir, "pubspec.yaml");
      if (!entry.isDirectory() || !existsSync(manifest)) continue;
      const name = readFileSync(manifest, "utf8").match(/^name:\s*([\w]+)/m)?.[1];
      if (name) packages.set(name, dir);
    }
  }
  const reverse = new Map();
  const add = (from, to) => {
    if (!reverse.has(from)) reverse.set(from, new Set());
    reverse.get(from).add(to);
  };
  for (const pkg of packages.values()) {
    for (const dir of ["lib", "test"]) {
      for (const full of walk(path.join(repo, pkg, dir))) {
        const file = path.relative(repo, full).split(path.sep).join("/");
        for (const [directive, kind, body] of readFileSync(full, "utf8")
          .matchAll(/^\s*(import|export|part)\s+([^;]+);/gm)) {
          for (const [, uri] of body.matchAll(/['"]([^'"]+\.dart)['"]/g)) {
            const match = uri.match(/^package:([^/]+)\/(.+)$/);
            const target = match ? packages.has(match[1]) && `${packages.get(match[1])}/lib/${match[2]}` :
              path.posix.join(path.posix.dirname(file), uri);
            if (!target) continue;
            add(target, file);
            // A part can reference any import or declaration of its library.
            if (kind === "part" && !directive.trimStart().startsWith("part of")) add(file, target);
          }
        }
      }
    }
  }
  const seen = new Set(changed);
  for (const file of seen) for (const dependent of reverse.get(file) ?? []) seen.add(dependent);
  return sorted([...seen].filter(f => [...packages.values()].some(pkg => f.startsWith(`${pkg}/test/`)) && f.endsWith("_test.dart") && existsSync(path.join(repo, f))));
}

function affectedCrates(repo, files, agentDirs) {
  if (!repo || (!files.some(f => /^crates\/|^Cargo\.(?:toml|lock)$/.test(f)) && !agentDirs.size)) return [];
  const metadata = JSON.parse(execFileSync("cargo", ["metadata", "--offline", "--locked", "--format-version", "1", "--no-deps"], {
    cwd: repo, encoding: "utf8", maxBuffer: 16 * 1024 * 1024,
  }));
  const cliRoot = realpathSync(repo);
  const packages = metadata.packages.map(p => ({
    name: p.name, dir: path.relative(cliRoot, path.dirname(p.manifest_path)).split(path.sep).join("/"),
    dependencies: p.dependencies.filter(d => d.path).map(d => path.resolve(d.path)),
  }));
  const affected = new Set(packages.filter(p =>
    files.some(f => f.startsWith(p.dir + "/") || f === "Cargo.toml" || f === "Cargo.lock") ||
    agentDirs.has(p.dir)));
  for (const changed of affected) {
    const dir = path.resolve(cliRoot, changed.dir);
    for (const pkg of packages) if (pkg.dependencies.includes(dir)) affected.add(pkg);
  }
  return sorted([...affected].map(p => p.name));
}

export function buildPlan({ repo = root, files, cliRepo, live = false, smoke = false }) {
  const manifest = json(path.join(cliRepo && existsSync(path.join(cliRepo, manifestPath)) ? cliRepo : repo, manifestPath));
  files = sorted(files.map(f => f.replaceAll("\\", "/").replace(/^(?:\.\/|LicoUp(?:-CLI)?\/)/, "")));
  if (files.some(f => path.isAbsolute(f) || f.split("/").includes(".."))) throw Error("Use repository-relative file paths");
  const knownAgents = shippedAdapters(repo);
  const owners = adapterOwners(cliRepo, knownAgents);
  const graph = nodeDependents(repo, files);
  const capabilities = classify(files, manifest, owners, graph);
  const seeds = new Set(files);
  const cliFamilies = classify(files.filter(f => f.startsWith("crates/") || /^Cargo\.(toml|lock)$/.test(f)), manifest, owners);
  for (const f of manifest.families) {
    if (files.includes(f.schema) || files.includes(manifestPath) || cliFamilies.includes(f.id)) seeds.add(f.dartOutput);
  }
  const tests = sorted([
    ...affectedTests(repo, [...seeds]),
    ...(files.some(f => f.startsWith(`${desktop}/assets/agent-render-adapters/`)) ? [`${desktop}/test/agent_render_adapter_test.dart`] : []),
  ]);
  const commands = [];
  const nodeTests = new Set();
  for (const dependents of graph.values()) {
    for (const file of dependents) if (file.endsWith(".test.mjs") && existsSync(path.join(repo, file))) nodeTests.add(file);
  }
  const groups = Map.groupBy(tests, file => file.slice(0, file.indexOf("/test/")));
  for (const [cwd, paths] of groups) commands.push({ cwd, argv: ["flutter", "test", ...paths.map(f => f.slice(cwd.length + 1))] });
  const agents = new Set(capabilities.filter(f => f.startsWith("adapter:")).map(f => f.slice(8)));
  if (files.some(f => /agent-render-adapters\/index\.json$|^tools\/agent-(?:conversation|native)/.test(f))) {
    for (const agent of knownAgents) agents.add(agent);
  }
  for (const agent of sorted(agents)) {
    const fixtures = path.join(repo, replayRoot, agent);
    if (!existsSync(fixtures)) {
      if (knownAgents.includes(agent) || files.some(f => adapterId(f, owners) === agent && existsSync(path.join(repo, f)))) throw Error(`Missing transcript corpus for ${agent}`);
      continue;
    }
    if (!nodeTests.has(transcriptTest)) commands.push({ cwd: ".", argv: ["node", "--test", transcriptTest], agent });
    if (smoke) commands.push({ check: "adapter-smoke", agent });
  }
  const manifests = new Set();
  for (const file of files.filter(f => f.startsWith("components/") && !f.endsWith(".md"))) {
    if (!cliRepo) throw Error("CLI component selection needs --cli-repo");
    let dir = path.dirname(file);
    while (dir !== "." && !existsSync(path.join(cliRepo, dir, "Cargo.toml"))) dir = path.dirname(dir);
    if (dir === ".") throw Error(`No owning component manifest for ${file}`);
    manifests.add(`${dir}/Cargo.toml`);
  }
  for (const manifest of sorted(manifests)) commands.push({ cwd: "cli", argv: ["cargo", "test", "--manifest-path", manifest] });
  const agentDirs = new Set([...owners].filter(([, id]) => agents.has(id)).map(([dir]) => dir));
  const crates = affectedCrates(cliRepo, files, agentDirs);
  if (crates.length) commands.push({ cwd: "cli", argv: ["cargo", "test", ...crates.flatMap(pkg => ["-p", pkg])] });
  if (capabilities.includes("packaging")) {
    for (const file of [...packagingTests, verificationTest]) nodeTests.add(file);
  } else if (capabilities.includes("verification") && !nodeTests.size) nodeTests.add(verificationTest);
  if (nodeTests.size) commands.push({ cwd: ".", argv: ["node", "--test", ...sorted(nodeTests)] });
  if (live && capabilities.some(c => manifest.families.some(f => f.id === c))) commands.push({ check: "local-model-stdio", model: "gemma4:e4b" });
  if (commands.length === 0 && capabilities.includes("desktop-ui")) {
    commands.push({ cwd: desktop, argv: ["flutter", "analyze"] });
  }
  return { files, capabilities, tests, commands };
}

function changedFiles(dir, base) {
  if (base.startsWith("-")) throw Error("Invalid git base");
  const git = args => execFileSync("git", args, { cwd: dir, encoding: "utf8" }).split("\0").filter(Boolean);
  return [...git(["diff", "--name-only", "-z", base, "--"]), ...git(["ls-files", "-z", "--others", "--exclude-standard"])];
}

function cacheHome(provided, fallback) {
  if (!provided) return fallback;
  const home = realpathSync(provided);
  const stat = lstatSync(home);
  if (!home.startsWith(realpathSync(os.tmpdir()) + path.sep) || !stat.isDirectory() || (stat.mode & 0o077)) {
    throw Error("Use a private (0700) temporary LICOUP_HOME for the verification cache");
  }
  return home;
}

async function main() {
  const { values: v } = parseArgs({ options: {
    files: { type: "string" }, base: { type: "string", default: "HEAD" }, "cli-repo": { type: "string" },
    "cli-base": { type: "string", default: "HEAD" }, plan: { type: "boolean" }, json: { type: "boolean" },
    run: { type: "boolean" }, "live-local-llm": { type: "boolean" }, "smoke-adapters": { type: "boolean" },
  } });
  if (v.run && (v.json || v.plan)) throw Error("Choose either a plan or --run");
  const cliRepo = v["cli-repo"] && path.resolve(v["cli-repo"]);
  const files = v.files !== undefined ? v.files.split(",").map(f => f.trim()).filter(Boolean) :
    [...changedFiles(root, v.base), ...(cliRepo ? changedFiles(cliRepo, v["cli-base"]) : [])];
  const plan = buildPlan({ files, cliRepo, live: v["live-local-llm"], smoke: v["smoke-adapters"] });
  if (!v.run) return console.log(JSON.stringify(plan, null, 2));
  if (!plan.commands.length && plan.capabilities.some(c => c !== "docs-only")) {
    throw Error(`No executable checks for ${plan.capabilities.join(", ")}; use full verification`);
  }
  const results = [];
  for (const command of plan.commands) {
    const home = mkdtempSync(path.join(os.tmpdir(), "licoup-verify-"));
    const env = { ...process.env, LICOUP_HOME: home };
    try {
      if (command.agent && !adapterPattern.test(command.agent)) throw Error("Invalid adapter id");
      let detail;
      if (command.check) {
        const binary = resolveLocalCliBinary(env, { repoRoot: root, siblingRepo: cliRepo });
        if (command.check === "local-model-stdio") detail = await liveTurn(binary, home);
        else detail = await smokeAdapter(binary, home, root, command.agent, cacheHome(process.env.LICOUP_HOME, home), cliRepo);
      } else {
        if (cliRepo) env.LICOUP_CLI_REPO = cliRepo;
        if (command.agent) env.LICOUP_VERIFY_ADAPTER = command.agent;
        if (command.argv[0] === "flutter" && command.argv.includes("test/native_json_rpc_cli_contract_test.dart")) {
          env.LICOUP_CLI_BIN = resolveLocalCliBinary(env, { repoRoot: root, siblingRepo: cliRepo });
        }
        const result = spawnSync(command.argv[0], command.argv.slice(1), {
          env, stdio: "inherit", cwd: command.cwd === "cli" ? cliRepo : path.join(root, command.cwd),
        });
        if (result.error || result.status !== 0) throw Error(result.error?.message ?? `exit ${result.status ?? result.signal}`);
      }
      results.push({ command, status: "passed", detail });
    } catch (error) {
      results.push({ command, status: "failed", error: error.message });
      process.exitCode = 1;
    } finally {
      rmSync(home, { recursive: true, force: true });
    }
  }
  console.log(JSON.stringify({ capabilities: plan.capabilities, results }, null, 2));
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch(error => { console.error(error.message); process.exitCode = 1; });
}
