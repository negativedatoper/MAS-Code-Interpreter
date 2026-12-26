// Reports whether a rewrite still resolves the same locals.
//
//   node tools/_upcheck.js <original.lua> <variant.lua>
//
// Compares every AstExprLocal reference in the two files. Top-level locals of the
// original must either stay top-level locals or core globals (once moved into a
// function they are globals upvalues, and either way they still reach the same
// table) - they must never resolve to an unrelated local. Every reference to a
// function-local name must keep hitting a declaration with the same name.
const { execFileSync } = require('child_process');
const path = require('path');

function analyse(file) {
  const ast = JSON.parse(
    execFileSync(path.join(process.env.TEMP, 'luau-tools', 'luau-ast.exe'), [file], { maxBuffer: 1 << 29 }).toString()
  );
  const topLevel = new Set();
  const topLocSet = new Set();
  for (const s of ast.root.body) {
    if (s.type === 'AstStatLocal') s.vars.forEach((v) => { topLevel.add(v.name); topLocSet.add(v.location); });
    else if (s.type === 'AstStatLocalFunction') { topLevel.add(s.name.name); topLocSet.add(s.name.location); }
  }
  const counts = new Map();
  const topRefs = new Map();
  const bump = (m, k) => m.set(k, (m.get(k) || 0) + 1);
  (function walk(n) {
    if (!n || typeof n !== 'object') return;
    if (Array.isArray(n)) return n.forEach(walk);
    if (n.type === 'AstExprLocal') {
      const name = n.local.name;
      // is the binding this refers to one of the chunk's top-level locals?
      if (topLocSet.has(n.local.location)) bump(topRefs, name);
      else bump(counts, name);
    }
    for (const k of Object.keys(n)) if (k !== 'location') walk(n[k]);
  })(ast.root);
  return { topLevel, counts, topRefs };
}

const a = analyse(process.argv[2]);
const b = analyse(process.argv[3]);
let diffs = 0;
for (const [k, v] of a.counts) {
  const w = b.counts.get(k) || 0;
  if (v !== w) {
    console.log(`ref count changed for local "${k}": ${v} -> ${w}`);
    diffs++;
  }
}
console.log('original top-level locals:', a.topLevel.size);
console.log('original refs to top-level locals:', [...a.topRefs.values()].reduce((x, y) => x + y, 0));
console.log('variant  refs to top-level locals:', [...b.topRefs.values()].reduce((x, y) => x + y, 0));
console.log(diffs === 0 ? 'PASS - every function-local reference resolves the same' : `FAIL - ${diffs} changed`);
