#!/usr/bin/env node

import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";
import { ROOT } from "./client-toolchain-runner/constants.mjs";
import { prepareFlutterCommand, runPreparedCommand } from "./client-toolchain-runner/flutter.mjs";
import { verifyToolchain } from "./client-toolchain-runner/process.mjs";

export const FLUTTER_PUB_GET_PROJECTS = Object.freeze([
  "apps/desktop",
  "packages/presentation_contract",
  "packages/presentation_runtime",
  "packages/presentation_flutter",
]);

export async function main() {
  try {
    await verifyToolchain(["flutter"]);
    for (const project of FLUTTER_PUB_GET_PROJECTS) {
      const cwd = path.resolve(ROOT, project);
      const prepared = await prepareFlutterCommand("flutter", ["pub", "get"], cwd);
      console.log(`[client-flutter-pub-get] ${project}$ ${[prepared.command, ...prepared.args].join(" ")}`);
      await runPreparedCommand(prepared, cwd);
    }
  } catch (error) {
    console.error(`[client-flutter-pub-get] ${error.message}`);
    process.exitCode = 1;
  }
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) await main();
