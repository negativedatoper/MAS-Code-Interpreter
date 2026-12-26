// Locates the inclusive end line of a top-level Lua/Luau block.
//
// Uses luau-ast as the oracle: after each candidate closing line it appends a
// `local __probe` line and keeps the first candidate where that parses, which is
// exactly the point the block closed. Comments, strings and nested functions are
// therefore handled by the real parser instead of a regex guess.
const { execFileSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const AST = path.join(process.env.TEMP, 'luau-tools', 'luau-ast.exe');
const PROBE = '\nlocal __probe = 1\n';

function parses(code) {
  const tmp = path.join(os.tmpdir(), `_balance_${process.pid}.lua`);
  fs.writeFileSync(tmp, code);
  try {
    execFileSync(AST, [tmp], { stdio: 'ignore' });
    return true;
  } catch {
    return false;
  }
}

// lines: source lines; startIdx: 0-based index of the block's first line.
// Returns the 0-based index of the closing line, or -1 when it never closes.
function structuralEnd(lines, startIdx) {
  const start = lines[startIdx];
  const indent = start.length - start.replace(/^[ \t]+/, '').length;
  const closer = new RegExp('^[ \\t]{' + indent + '}(end|until)\\b');
  let last = startIdx;
  for (let i = startIdx + 1; i < lines.length; i++) {
    if (closer.test(lines[i])) break;
    last = i;
  }
  for (let i = last + 1; i >= startIdx; i--) {
    if (parses(lines.slice(startIdx, i + 1).join('\n') + PROBE)) return i;
  }
  return -1;
}

module.exports = { structuralEnd };
