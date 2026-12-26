// Headless syntax check with the bundled luau-parser (no external luau-ast.exe).
// Usage: node _scratch/parse-check.mjs mas-code-interpreter-latest.lua
import fs from "node:fs";
import { luauparser } from "../node_modules/luau-parser/dist/index.js";

const file = process.argv[2] || "mas-code-interpreter-latest.lua";
const src = fs.readFileSync(file, "utf8");
try {
  luauparser.parse(src);
  const lines = src.split(/\r?\n/).length;
  console.log(`PASS  ${file}  (${lines} lines)`);
} catch (e) {
  console.log(`FAIL  ${file}`);
  console.log(`${e.message} at line ${e.line}, column ${e.column}`);
  const lines = src.split(/\r?\n/);
  const n = e.line ?? 0;
  for (let i = Math.max(1, n - 2); i <= Math.min(lines.length, n + 2); i++) {
    console.log(`${i === n ? ">>" : "  "} ${i}: ${lines[i - 1]}`);
  }
  process.exit(1);
}
