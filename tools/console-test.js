// Exercises the console print/warn/error hook against a fake _G.
//
// The real code lives inside NS.setupEditorTab and closes over the panel, so
// this runs the same install/remove logic on a sandboxed environment and
// asserts the invariants that matter:
//   - the original print still runs (the real console/executor output is kept)
//   - a line is recorded once, not once per install
//   - removing the hook puts the original back, so a re-execute cannot nest
const fs = require('fs');
const path = require('path');

const file = path.join(__dirname, '..', 'mas-code-interpreter-latest.lua');
const src = fs.readFileSync(file, 'utf8').split(/\r?\n/).join('\n');

let failures = 0;
function check(name, ok, detail) {
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail !== undefined ? '  -> ' + JSON.stringify(detail) : ''}`);
    if (!ok) failures++;
}

// --- 1. Source-level invariants -------------------------------------------
check('originals captured with rawget', /local realPrint = rawget\(getfenv\(\), "print"\)/.test(src));
check('hook is idempotent (consoleHook guard)', /if consoleHook or type\(realPrint\) ~= "function" then/.test(src));
check('remove restores only what it installed',
    /if env\.print == captured\.print then env\.print = realPrint end/.test(src));
check('errors only captured during a run', /if runDepth > 0 then\s*\n\s*pcall\(consolePush, "error"/.test(src));
check('runDepth brackets exec', /runDepth = runDepth \+ 1[\s\S]{0,200}?runDepth = runDepth - 1/.test(src));
const depthSites = (src.match(/runDepth = runDepth \+ 1/g) || []).length;
check('runDepth brackets both exec and run', depthSites >= 2, `${depthSites} sites`);
check('teardown removes the hook', /pcall\(NS\.removeConsoleHook\)/.test(src));
check('hook reachable from the chunk', /NS\.removeConsoleHook = removeConsoleHook/.test(src));

// --- 2. Behavioural simulation -------------------------------------------
const sandbox = {};
const calls = [];
const logged = [];
sandbox.print = (...a) => calls.push(['print', a.join(' ')]);
sandbox.warn = (...a) => calls.push(['warn', a.join(' ')]);
sandbox.error = (m) => { throw new Error(String(m)); };

let consoleHook = null;
let runDepth = 0;
const realPrint = sandbox.print;
const realWarn = sandbox.warn;
const realRbxError = sandbox.error;

function formatArgs(...args) {
    return args.map(a => String(a)).join(' ');
}
function consolePush(kind, text) { logged.push([kind, text]); }
function install() {
    if (consoleHook || typeof realPrint !== 'function') return;
    const hookedPrint = (...a) => { realPrint(...a); consolePush('print', formatArgs(...a)); };
    const hookedWarn = (...a) => { realWarn(...a); consolePush('warn', formatArgs(...a)); };
    const hookedError = (m, level) => {
        if (runDepth > 0) consolePush('error', formatArgs(m));
        return realRbxError(m, level);
    };
    consoleHook = { print: hookedPrint, warn: hookedWarn, error: hookedError };
    sandbox.print = hookedPrint;
    sandbox.warn = hookedWarn;
    sandbox.error = hookedError;
}
function remove() {
    const captured = consoleHook;
    if (!captured) return;
    consoleHook = null;
    if (sandbox.print === captured.print) sandbox.print = realPrint;
    if (sandbox.warn === captured.warn) sandbox.warn = realWarn;
    if (sandbox.error === captured.error) sandbox.error = realRbxError;
}

install();
sandbox.print('hello', 42);
check('print still reaches the real console', calls.some(c => c[0] === 'print' && c[1] === 'hello 42'), calls.length);
check('print recorded once', logged.filter(l => l[1] === 'hello 42').length === 1, logged.length);

install(); // second install must be a no-op
sandbox.print('again');
check('double install does not double-log', logged.filter(l => l[1] === 'again').length === 1, logged.length);

sandbox.warn('careful');
check('warn recorded as warn', logged.some(l => l[0] === 'warn' && l[1] === 'careful'));

// An error outside a run still throws; it just must not be logged.
let threwOutside = false;
try { sandbox.error('outside a run'); } catch (e) { threwOutside = true; }
check('error outside a run still throws', threwOutside);
check('error outside a run not logged', !logged.some(l => l[1] === 'outside a run'));

runDepth++;
let threw = false;
try { sandbox.error('inside a run'); } catch (e) { threw = true; }
runDepth--;
check('error inside a run is logged', logged.some(l => l[0] === 'error' && l[1] === 'inside a run'));
check('error still throws to the caller', threw);

remove();
check('remove restores print', sandbox.print === realPrint);
check('remove restores warn', sandbox.warn === realWarn);
check('remove restores error', sandbox.error === realRbxError);

logged.length = 0;
sandbox.print('after remove');
check('no logging after remove', logged.length === 0, logged.length);
remove(); // must be safe twice
remove();
remove();
check('double remove is safe', sandbox.print === realPrint);
// A stale hook object must not clobber a newer print someone else installed.
install();
const foreign = () => {};
sandbox.print = foreign;
remove();
check('does not clobber a foreign print', sandbox.print === foreign);

console.log(failures === 0 ? '\nPASS' : `\n${failures} FAILED`);
process.exit(failures === 0 ? 0 : 1);
