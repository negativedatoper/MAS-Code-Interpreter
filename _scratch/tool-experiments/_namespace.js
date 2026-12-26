// Moves selected top-level `local function` declarations onto one namespace
// table, so the main chunk stops spending a register slot per helper.
//
//   node tools/_namespace.js [count]
//
// Roblox caps a chunk at 200 local registers and the interpreter died at
// "Out of local registers when trying to allocate focusPart", so the helpers are
// hoisted into `local NS = {}` - one register for all of them. Reference edits
// are made at the exact line/column the AST reports, never by whole-word regex,
// and tools/_upcheck.js checks afterwards that every other local still resolves
// to the same declaration.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const FILE = 'mas-code-interpreter-latest.lua';
const OUT = path.join('tools', 'out', 'namespaced.lua');
const WANT = Number(process.argv[2] || 70);

const src = fs.readFileSync(FILE, 'utf8');
const ast = JSON.parse(
  execFileSync(path.join(process.env.TEMP, 'luau-tools', 'luau-ast.exe'), [FILE], { maxBuffer: 1 << 29 }).toString()
);
const startLine = (n) => Number(n.location.split(',')[0]) + 1;

// Top-level function declarations and how often each is referenced.
const decls = [];
for (const s of ast.root.body) {
  if (s.type === 'AstStatLocalFunction') {
    decls.push({ name: s.name.name, declLoc: s.name.location, line: startLine(s), refs: 0 });
  }
}
const byLoc = new Map(decls.map((d) => [d.declLoc, d]));
(function walk(n) {
  if (!n || typeof n !== 'object') return;
  if (Array.isArray(n)) return n.forEach(walk);
  if (n.type === 'AstExprLocal') {
    const d = byLoc.get(n.local.location);
    if (d) d.refs++;
  }
  for (const k of Object.keys(n)) if (k !== 'location') walk(n[k]);
})(ast.root);

// Cheapest renames first: a helper used twice is two edits plus its declaration.
const chosen = decls.slice().sort((a, b) => a.refs - b.refs || a.line - b.line).slice(0, WANT);
chosen.sort((a, b) => a.line - b.line);

const lines = src.split(/\r?\n/);
const edits = new Map(); // line number -> [{col, endCol, text}]
const addEdit = (loc, text) => {
  const [l, c] = loc.split(',').map(Number);
  const [, ec] = loc.split(' - ')[1].split(',').map(Number);
  if (!edits.has(l)) edits.set(l, []);
  edits.get(l).push({ col: c, endCol: ec, text });
};

for (const d of chosen) addEdit(d.declLoc, 'NS.' + d.name);

// Rewrite the `local function ` prefix of each chosen declaration.
for (const d of chosen) {
  const line = lines[d.line - 1];
  const prefix = 'local function ';
  const at = line.indexOf(prefix);
  if (at < 0) throw new Error('unexpected declaration shape at line ' + d.line);
  lines[d.line - 1] = line.slice(0, at) + 'function ' + line.slice(at + prefix.length);
}

(function walk(n) {
  if (!n || typeof n !== 'object') return;
  if (Array.isArray(n)) return n.forEach(walk);
  if (n.type === 'AstExprLocal' && byLoc.has(n.local.location)) {
    const d = byLoc.get(n.local.location);
    addEdit(n.location, 'NS.' + d.name);
  }
  for (const k of Object.keys(n)) if (k !== 'location') walk(n[k]);
})(ast.root);

// One namespace local, inserted before the first top-level statement.
const firstStmt = Math.min(...ast.root.body.map(startLine));
for (const [lineNo, list] of edits) {
  let text = lines[lineNo - 1];
  list.sort((a, b) => b.col - a.col);
  for (const e of list) text = text.slice(0, e.col) + e.text + text.slice(e.endCol);
  lines[lineNo - 1] = text;
}
lines.splice(firstStmt - 1, 0, 'local NS = {} -- namespace for hoisted helpers: keeps the chunk under the 200-local limit');

fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, lines.join('\n'));
console.log('moved', chosen.length, 'helpers onto NS; registers saved:', chosen.length);
console.log('refs rewritten:', chosen.reduce((n, d) => n + d.refs, 0));
