// Converts the interpreter's top-level helpers from camelCase free functions
// into methods on one namespace object.
//
//   node tools/oopify.js [--apply]
//
// Without --apply it only reports. The rewrite is driven by the AST, so every
// edit is an exact byte range (line/column from luau-ast) applied in descending
// offset order - no regex passes over the text, which is what mangled the first
// attempt. `local function foo(` becomes `function NS.foo(`, references to
// `foo` become `NS.foo`, and calls `foo(` become `NS.foo(`. The `local NS = {}`
// line costs the chunk one register where each helper used to cost one, which is
// the point: Roblox refuses to compile a chunk past 200 locals and the
// interpreter died on exactly that.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const FILE = 'mas-code-interpreter-latest.lua';
const APPLY = process.argv.includes('--apply');
const AST = path.join(process.env.TEMP, 'luau-tools', 'luau-ast.exe');

// Roblox wants CRLF. Work on an LF copy so luau-ast byte offsets map 1:1, then
// put the line endings back on the way out.
const src = fs.readFileSync(FILE, 'utf8');
const crlfCount = (src.match(/\r\n/g) || []).length;
const lfCount = (src.match(/\n/g) || []).length;
if (crlfCount !== lfCount) throw new Error('mixed line endings; refusing to edit');
const CRLF = crlfCount > 0;
const srcLf = CRLF ? src.split('\r\n').join('\n') : src;
fs.writeFileSync(path.join(process.env.TEMP, '_oop_input.lua'), srcLf);
const ast = JSON.parse(execFileSync(AST, [path.join(process.env.TEMP, '_oop_input.lua')], { maxBuffer: 1 << 29 }).toString());

// luau-ast positions are byte offsets into the file, and this one has UTF-8
// bullets in string literals, so everything below works on a Buffer. Doing the
// same arithmetic on JS string indices silently shifted references by two bytes
// per non-ASCII character before them, which is what split `labelShortName` in
// half on the first attempt.
const buf = Buffer.from(srcLf, 'utf8');
const lineStarts = [0];
for (let i = 0; i < buf.length; i++) if (buf[i] === 0x0a) lineStarts.push(i + 1);
const offsetOf = (line, col) => lineStarts[line] + col;
const textAt = (start, end) => buf.subarray(start, end).toString('utf8');
function range(location) {
  const [a, b] = location.split(' - ');
  const [l1, c1] = a.split(',').map(Number);
  const [l2, c2] = b.split(',').map(Number);
  return [offsetOf(l1, c1), offsetOf(l2, c2)];
}

const decls = [];
for (const s of ast.root.body) {
  if (s.type !== 'AstStatLocalFunction') continue;
  const name = s.name.name;
  // Only camelCase helpers; ALL_CAPS constants and plain names keep their form.
  if (!/^[a-z]+[A-Z]/.test(name)) continue;
  decls.push({ name, declLoc: s.name.location, stmtLoc: s.location, refs: [] });
}
const byDeclLoc = new Map(decls.map((d) => [d.declLoc, d]));
const wanted = new Set(decls.map((d) => d.name));

// Shadowing is harmless here: the AST resolves every reference to its own
// declaration, so only real references to these helpers get rewritten.
(function collect(n) {
  if (!n || typeof n !== 'object') return;
  if (Array.isArray(n)) return n.forEach(collect);
  if (n.type === 'AstExprLocal' && byDeclLoc.has(n.local.location)) {
    byDeclLoc.get(n.local.location).refs.push(n.location);
  }
  for (const k of Object.keys(n)) if (k !== 'location') collect(n[k]);
})(ast.root);

const edits = [];
for (const d of decls) {
  const [start] = range(d.stmtLoc);
  // Replace the whole `local function ` prefix; the name itself follows.
  const head = textAt(start, start + 64);
  const m = head.match(/^local\s+function\s+/);
  if (!m) throw new Error(`unexpected declaration head at ${d.stmtLoc}: ${head.slice(0, 40)}`);
  edits.push({ start, end: start + Buffer.byteLength(m[0]), text: 'function ' });
  const [ns, ne] = range(d.declLoc);
  if (textAt(ns, ne) !== d.name) throw new Error(`stale declaration offset for ${d.name} at ${d.declLoc}`);
  edits.push({ start: ns, end: ne, text: 'NS.' + d.name });
  for (const ref of d.refs) {
    const [rs, re] = range(ref);
    // The declaration's own name is already handled above.
    if (rs === ns) continue;
    // Byte offsets only stay honest if each range really holds this identifier.
    const seen = textAt(rs, re);
    if (seen !== d.name) throw new Error(`stale offset for ${d.name} at ${ref}: "${seen}"`);
    edits.push({ start: rs, end: re, text: 'NS.' + d.name });
  }
}

// One namespace local, above the first statement of the chunk.
const firstLine = Math.min(...ast.root.body.map((s) => Number(s.location.split(',')[0])));
const banner = '-- Helpers are methods on one namespace table: the chunk gets a single local slot\n' +
  '-- instead of one per helper, which keeps it under Roblox\'s 200-local register cap.\n';
edits.push({ start: lineStarts[firstLine === 0 ? 0 : firstLine], end: lineStarts[firstLine === 0 ? 0 : firstLine], text: banner + 'local NS = {}\n' });

edits.sort((a, b) => b.start - a.start);
const parts = [];
let cursor = buf.length;
for (const e of edits) {
  if (e.end > cursor) {
    const at = (off) => buf.subarray(0, off).toString('utf8').split(/\n/).length;
    console.error('overlap at line', at(e.start), JSON.stringify(textAt(e.start, e.end)), '->', e.text);
    throw new Error('overlapping edits');
  }
  parts.push(buf.subarray(e.end, cursor));
  parts.push(Buffer.from(e.text, 'utf8'));
  cursor = e.start;
}
parts.push(buf.subarray(0, cursor));
let out = Buffer.concat(parts.reverse()).toString('utf8');

const refTotal = decls.reduce((n, d) => n + d.refs.length, 0);
console.log(`helpers to convert: ${decls.length}`);
console.log(`references to rewrite: ${refTotal}`);
console.log(`registers saved: ${decls.length - 1}`);
console.log(decls.map((d) => d.name).join(', '));

if (APPLY) {
  const backup = FILE.replace(/\.lua$/, '.pre-oop.lua');
  fs.copyFileSync(FILE, backup);
  fs.writeFileSync(FILE, out);
  console.log(`applied; backup at ${backup}`);
} else {
  console.log('dry run - pass --apply to write');
}
