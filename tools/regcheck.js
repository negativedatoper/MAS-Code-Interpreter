// Register/upvalue budget heuristic for Luau, aimed at the "Out of local
// registers when trying to allocate <something>: exceeded limit 200" error.
//
// Model: every `function` literal compiles to its own proto. A local referenced
// inside a nested function must be captured, and since Luau has no upvalue
// flattening a variable living S blocks above the function costs S+1 registers
// (one per proto on the chain). Function parameters and inner locals are paid in
// their own proto and are therefore harmless.
//
// What this tool reports:
//   * outermost functions and the registers they need (locals + captures)
//   * the capture chain S for every local that is referenced from a function
//   * the worst S in the file and where it comes from
//
// Usage: node tools/regcheck.js [file] [--json]
const fs = require('fs');

const file = process.argv[2] || 'mas-code-interpreter-latest.lua';
const src = fs.readFileSync(file, 'utf8');

// ---------------------------------------------------------------------------
// lexer: strip comments and blank out string/table-literal contents
// ---------------------------------------------------------------------------
function strip(code) {
  let out = '';
  let i = 0;
  const n = code.length;
  while (i < n) {
    const c = code[i];
    if (code.startsWith('--', i)) {
      if (code.startsWith('--[[', i) || /^--\[=+\[/.test(code.slice(i, i + 8))) {
        const m = /^--\[(=*)\[/.exec(code.slice(i, i + 8));
        const close = ']' + (m ? m[1] : '') + ']';
        const start = i + (m ? m[0].length : 4);
        let e = code.indexOf(close, start);
        e = e < 0 ? n : e + close.length;
        out += code.slice(i, e).replace(/[^\n]/g, ' ');
        i = e;
      } else {
        let e = code.indexOf('\n', i);
        e = e < 0 ? n : e;
        out += ' '.repeat(e - i);
        i = e;
      }
      continue;
    }
    if (c === '"' || c === "'" || c === '`') {
      let j = i + 1;
      while (j < n && code[j] !== c) {
        if (code[j] === '\\') j++;
        if (code[j] === '\n') break;
        j++;
      }
      const inner = code.slice(i + 1, j).replace(/[^\n]/g, ' ');
      out += c + inner + c;
      i = j + 1;
      continue;
    }
    if (c === '[' && /^\[(=*)\[/.test(code.slice(i, i + 8))) {
      const m = /^\[(=*)\[/.exec(code.slice(i, i + 8));
      const close = ']' + m[1] + ']';
      let e = code.indexOf(close, i + m[0].length);
      e = e < 0 ? n : e + close.length;
      out += code.slice(i, e).replace(/[^\n]/g, ' ');
      i = e;
      continue;
    }
    out += c;
    i++;
  }
  return out;
}

const code = strip(src);
const lines = code.split('\n');

// ---------------------------------------------------------------------------
// block tree
// ---------------------------------------------------------------------------
const OPEN = /\b(function|then|do|repeat)\b/g;
const CLOSE = /\b(end|until)\b/g;

const blocks = [{ id: 0, parent: null, kind: 'root', line: 0, locals: [], fn: null }];
const stack = [0];
const functions = []; // {id, line, name}

for (let li = 0; li < lines.length; li++) {
  const line = lines[li];
  const toks = [];
  let m;
  OPEN.lastIndex = 0;
  while ((m = OPEN.exec(line))) toks.push({ at: m.index, kind: m[1] });
  CLOSE.lastIndex = 0;
  while ((m = CLOSE.exec(line))) toks.push({ at: m.index, kind: 'end' });
  toks.sort((a, b) => a.at - b.at);

  for (const t of toks) {
    if (t.kind === 'end') {
      if (stack.length > 1) stack.pop();
    } else {
      const parent = stack[stack.length - 1];
      const id = blocks.length;
      let name = null;
      if (t.kind === 'function') {
        // nearest `local function NAME` / `function NAME` / `function obj:Name`
        const head = lines.slice(Math.max(0, li - 2), li + 1).join(' ');
        const fm = /(?:local\s+)?function\s+([A-Za-z_][\w.]*(?:[:.][A-Za-z_]\w*)?)/.exec(head);
        name = fm ? fm[1] : '<anonymous>';
      }
      blocks.push({ id, parent, kind: t.kind, line: li + 1, locals: [], fn: t.kind === 'function' ? name : null });
      if (t.kind === 'function') functions.push({ id, line: li + 1, name });
      stack.push(id);
    }
  }
}

// ---------------------------------------------------------------------------
// declarations and references
// ---------------------------------------------------------------------------
const decls = [];
const refs = new Map();
for (let li = 0; li < lines.length; li++) {
  const line = lines[li];
  const dm = /^\s*local\s+(?:function\s+)?([A-Za-z_][A-Za-z0-9_]*)/.exec(line);
  if (dm) decls.push({ name: dm[1], line: li + 1, block: null });
  for (const id of line.match(/[A-Za-z_][A-Za-z0-9_]*/g) || []) {
    refs.set(id, (refs.get(id) || 0) + 1);
  }
}
// assign each declaration the block it appears in
{
  let ptr = 0;
  const byLine = new Map();
  for (const b of blocks) byLine.set(b.line, b);
  // walk lines, tracking stack again (cheap second pass)
  const st = [0];
  let di = 0;
  const sortedDecls = decls.slice().sort((a, b) => a.line - b.line);
  for (let li = 0; li < lines.length; li++) {
    const line = lines[li];
    // declarations first (they belong to the block they are written in)
    while (di < sortedDecls.length && sortedDecls[di].line === li + 1) {
      sortedDecls[di].block = st[st.length - 1];
      di++;
    }
    const toks = [];
    let m;
    OPEN.lastIndex = 0;
    while ((m = OPEN.exec(line))) toks.push({ at: m.index, kind: m[1] });
    CLOSE.lastIndex = 0;
    while ((m = CLOSE.exec(line))) toks.push({ at: m.index, kind: 'end' });
    toks.sort((a, b) => a.at - b.at);
    for (const t of toks) {
      if (t.kind === 'end') { if (st.length > 1) st.pop(); }
      else {
        // a declaration on this line that opens a function belongs inside it
        const next = blocks.find(b => b.line === li + 1 && b.kind === t.kind && b.parent === st[st.length - 1]);
        st.push(next ? next.id : st[st.length - 1]);
      }
    }
  }
}
for (const d of decls) if (d.block !== null) blocks[d.block].locals.push(d);

// ---------------------------------------------------------------------------
// capture chain
// ---------------------------------------------------------------------------
function chainOf(blockId) {
  // number of function protos between the declaration and where it is used
  let n = 0;
  let b = blocks[blockId];
  while (b) {
    if (b.kind === 'function') n++;
    b = blocks[b.parent];
  }
  return n;
}

const live = decls.filter(d => (refs.get(d.name) || 0) > 1 && d.name !== '_');
live.sort((a, b) => a.line - b.line);

const FAST = 200;
const fast = live.slice(0, FAST);
const captured = live.slice(FAST);
const capturedRegs = captured.map(d => ({ ...d, S: chainOf(d.block), chain: chainOf(d.block) }));

// registers used by an outermost function: its own locals + captures through one proto
function funcCost(fnId) {
  let own = 0;
  let cap = 0;
  for (const [id, b] of blocks.entries()) {
    for (const d of b.locals) {
      if ((refs.get(d.name) || 0) < 2) continue;
      // is this block inside fnId?
      let b2 = b;
      let inside = false;
      while (b2) { if (b2.id === fnId) { inside = true; break; } b2 = blocks[b2.parent]; }
      if (inside) own++;
    }
  }
  for (const c of capturedRegs) {
    let b2 = blocks[c.block];
    let inside = false;
    while (b2) { if (b2.id === fnId) { inside = true; break; } b2 = blocks[b2.parent]; }
    if (inside) cap++;
  }
  return own + cap;
}

const outermost = functions.filter(f => chainOf(f.id) === 1);
const costs = outermost.map(f => ({ ...f, cost: funcCost(f.id) })).sort((a, b) => b.cost - a.cost);

const out = [];
out.push(`file: ${file}`);
out.push(`blocks: ${blocks.length}  function literals: ${functions.length}`);
out.push(`live locals: ${live.length}  fastpath: ${fast.length}  captured: ${captured.length}`);
out.push(`last fastpath slot: line ${fast.length ? fast[fast.length - 1].line : '-'} (${fast.length ? fast[fast.length - 1].name : '-'})`);
out.push('');
out.push('heaviest outermost functions (protos with the deepest chains):');
for (const c of costs.slice(0, 12)) out.push(`  line ${c.line}  ${c.name}  ~${c.cost} registers`);
const worstS = capturedRegs.reduce((a, c) => Math.max(a, c.S), 0);
const worst = capturedRegs.filter(c => c.S === worstS);
out.push('');
out.push(`worst capture chain S: ${worstS} (${worst.length} locals, first: line ${worst.length ? worst[0].line : '-'} ${worst.length ? worst[0].name : '-'})`);
out.push('captured locals (top 25 by chain):');
for (const c of capturedRegs.slice().sort((a, b) => b.S - a.S).slice(0, 25)) {
  out.push(`  line ${c.line}  ${c.name}  S=${c.S}`);
}
console.log(out.join('\n'));

if (process.argv.includes('--json')) {
  fs.writeFileSync('tools/regcheck.json', JSON.stringify({ live, capturedRegs, costs }, null, 2));
}
