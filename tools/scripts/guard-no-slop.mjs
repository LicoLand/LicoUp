import { readdirSync, readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../../", import.meta.url));
function check(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const name = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (name !== path.join(root, ".git")) check(name);
      continue;
    }
    const relative = path.relative(root, name).split(path.sep).join("/");
    if (/-source-bundle|-self-test/.test(entry.name)) {
      throw Error(`Forbidden test artifact: ${relative}`);
    }
    if (!relative.startsWith("apps/desktop/test/") || !name.endsWith(".dart")) continue;
    // Dart imports are not reads of source text. Examine non-directive strings
    // together with file, asset, and stream readers, including in test helpers.
    const source = readFileSync(name, "utf8").replace(/^\s*(?:import|export|part)\s+[^;]+;/gm, "");
    // Reject production paths even when a separate helper performs the read.
    const productionPath = /['"](?:package:licoup\/|(?:[^'"\s]*[\\/])?lib(?:['"]|[\\/]src(?:[\\/'"])|[\\/][^'"\s]*\.dart['"]))/;
    const dartFile = /\.dart['"]/;
    const reader = /\b(?:readAs(?:String|Bytes|Lines)(?:Sync)?|openRead|loadString|readByteSync|resolvePackageUri(?:Sync)?)\b/;
    if (productionPath.test(source) || (dartFile.test(source) && reader.test(source))) {
      throw Error(`Test reads Dart source rather than exercising it: ${relative}`);
    }
  }
}
check(root);
console.log("No forbidden test artifacts or Dart source-reading tests.");
