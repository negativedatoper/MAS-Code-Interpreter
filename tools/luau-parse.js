// Headless compile harness for one Luau source file.
//
//   node tools/luau-parse.js tools/<probe>.lua
//
// Feeds the file to luau-ast.exe (same parser luau.exe runs before execution)
// and prints PASS, or the first syntax error with its line and the source line.
// Use it after editing: a script with a syntax error never reaches runtime, so
// "nothing happens" in an executor is often just a parse failure.
const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const file = process.argv[2];
if (!file) {
  console.error('usage: node tools/luau-parse.js <file.lua>');
  process.exit(2);
}
const ast = path.join(process.env.TEMP, 'luau-tools', 'luau-ast.exe');
const src = fs.readFileSync(file, 'utf8');
const lines = src.split(/\r?\n/);
try {
  execFileSync(ast, [file], { stdio: 'pipe', maxBuffer: 1 << 30 });
  console.log(`PASS  ${file}  (${lines.length} lines)`);
} catch (e) {
  const msg = (e.stderr || e.stdout || '').toString();
  console.log(`FAIL  ${file}`);
  console.log(msg.split('\n').slice(0, 6).join('\n'));
  const m = /:(\d+):/.exec(msg);
  if (m) {
    const n = Number(m[1]);
    for (let i = Math.max(1, n - 2); i <= Math.min(lines.length, n + 2); i++) {
      console.log(`${i === n ? '>>' : '  '} ${i}: ${lines[i - 1]}`);
    }
  }
  process.exit(1);
}
