// Builds register-pressure test variants of the interpreter.
//
//   node tools/_wrap.js
//
// Writes two candidate rewrites of the chunk into tools/out/ :
//   chunk-function.lua  - every top-level statement wrapped inside one
//                         `local function __chunk() ... end` + a call at the end.
//                         Every former top-level local becomes a 0-register
//                         upvalue, which is the cheapest fix for "Out of local
//                         registers" (Roblox caps the chunk at 200).
//   tail-block.lua      - top-level locals up to line 6600 stay as they are and
//                         everything after is pushed into one `do ... end` block,
//                         but only if no name is needed on both sides.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const FILE = 'mas-code-interpreter-latest.lua';
const OUT = path.join('tools', 'out');
const src = fs.readFileSync(FILE, 'utf8');
const lines = src.split(/\r?\n/);

const ast = JSON.parse(
  execFileSync(path.join(process.env.TEMP, 'luau-tools', 'luau-ast.exe'), [FILE], { maxBuffer: 1 << 29 }).toString()
);
const loc = (n) => Number(n.location.split(',')[0]) + 1;

const top = [];
for (const s of ast.root.body) {
  if (s.type === 'AstStatLocal') s.vars.forEach((v) => top.push({ name: v.name, line: loc(s) }));
  else if (s.type === 'AstStatLocalFunction') top.push({ name: s.name.name, line: loc(s) });
}
top.sort((a, b) => a.line - b.line);

// Last line inside the chunk that mentions each name, so a later block knows
// what it still owes the code above it.
const lastUse = new Map();
for (const d of top) {
  const re = new RegExp('(^|[^A-Za-z0-9_.:])' + d.name + '([^A-Za-z0-9_]|$)');
  let last = d.line;
  for (let i = d.line; i < lines.length; i++) if (re.test(lines[i])) last = i + 1;
  lastUse.set(d.name, last);
}

fs.mkdirSync(OUT, { recursive: true });

// Variant 1: the whole chunk as one function.
const body = lines.slice(0, lines.length).join('\n');
fs.writeFileSync(
  path.join(OUT, 'chunk-function.lua'),
  'local function __chunk()\n' + body + '\nend\n__chunk()\n'
);

// Variant 2: the tail from SPLIT on lives in a do-block.
const SPLIT = Number(process.argv[2] || 6600);
const crossing = top.filter((d) => lastUse.get(d.name) > SPLIT && d.line <= SPLIT).map((d) => d.name);
fs.writeFileSync(
  path.join(OUT, 'tail-block.lua'),
  lines.slice(0, SPLIT).join('\n') + '\ndo\n' + lines.slice(SPLIT).join('\n') + '\nend\n'
);
console.log('split at', SPLIT, '| names still needed below the split:', crossing.length);
console.log(crossing.join(', '));
