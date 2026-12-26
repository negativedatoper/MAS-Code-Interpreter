// Exercises the fire-node helpers from the interpreter under stubs.
//
//   node tools/fire-node-test.js
//
// Covers what the button depends on: vacant-id pick, id normalisation, and the
// click delivery itself (connection objects and bare callbacks, plus the two
// failure paths the node reports).
const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const FILE = 'mas-code-interpreter-latest.lua';
const src = fs.readFileSync(FILE, 'utf8').split(/\r?\n/);

function findLine(re) {
  for (let i = 0; i < src.length; i++) if (re.test(src[i])) return i + 1;
  throw new Error('not found: ' + re);
}

const { structuralEnd } = require('./_balance.js');

// Pull the four functions out by name; the block finder handles nesting.
function grab(name) {
  const start = findLine(new RegExp(`^function NS\\.${name}\\(`));
  const end = structuralEnd(src, start - 1);
  if (end < 0) throw new Error('unbalanced: ' + name);
  return src.slice(start - 1, end + 1).join('\n');
}

const body = ['signalKey', 'collectSignalCallbacks', 'fireSignalId', 'nextVacantSignalId'].map(grab).join('\n\n');

const harness = `
local NS = {}
local function newInst(className)
  local o = {ClassName = className, _attrs = {}, _kids = {}}
  function o:GetAttribute(k) return self._attrs[k] end
  function o:SetAttribute(k, v) self._attrs[k] = v end
  function o:FindFirstChild(name)
    for _, k in ipairs(self._kids) do if k.ClassName == name then return k end end
    return nil
  end
  function o:GetDescendants()
    local out = {}
    local function walk(n) for _, k in ipairs(n._kids) do out[#out + 1] = k; walk(k) end end
    walk(self)
    return out
  end
  return o
end

-- stub PlayerGui with three clickable objects and one with an unrelated id
local playerGui = newInst("PlayerGui")
local a = newInst("TextButton"); a:SetAttribute("SignalId", "7"); playerGui._kids[#playerGui._kids + 1] = a
local b = newInst("TextButton"); b:SetAttribute("SignalId", "7"); playerGui._kids[#playerGui._kids + 1] = b
local c = newInst("Frame"); c:SetAttribute("SignalId", "8"); playerGui._kids[#playerGui._kids + 1] = c

local localPlayer = newInst("Player")
localPlayer._kids[#localPlayer._kids + 1] = playerGui
local Players = {LocalPlayer = localPlayer}
game = {GetService = function(_, name) if name == "Players" then return Players end end}

-- connection objects with :Fire, and one bare function callback
local firedA, firedB, firedC = 0, 0, 0
a.onClick = {}
b.onClick = {}
c.onClick = {}
function getconnections(signal)
  if signal == a.onClick then return {{Fire = function(self) firedA = firedA + 1 end}} end
  if signal == b.onClick then return {function() firedB = firedB + 1 end} end
  if signal == c.onClick then return {{Fire = function(self) firedC = firedC + 1 end}} end
  return {}
end

${body}

-- nextVacantSignalId asks the source for a block's input ids; stub it so the
-- test covers the vacancy scan rather than the ClassId decoder.
NS.getClassIds = function(part)
  local raw = part:GetAttribute("ClassId")
  if not raw then return {} end
  local ids = {}
  for id in raw:gmatch("%d+") do ids[#ids + 1] = id end
  return ids
end

local failures = 0
local function check(label, ok) if not ok then failures = failures + 1; print("FAIL " .. label) end end

check("signalKey strips numeric form", NS.signalKey("7.0") == "7")
check("signalKey keeps text ids", NS.signalKey("HD_Admin") == "HD_Admin")

local clicked, how = NS.fireSignalId("7")
check("fires both listeners for 7", clicked == 2)
check("success is not reported as a problem", how == "clicked")
check("listener A ran", firedA == 1)
check("bare callback ran", firedB == 1)
check("unrelated id untouched", firedC == 0)
print("fire 7 ->", clicked, how)

local none, why = NS.fireSignalId("999")
check("missing id reports nothing fired", none == 0)
check("missing id explains why", why ~= nil and why:find("no listener") ~= nil)
print("fire 999 ->", none, why)

local nodes = {
  {outputSignalIds = {"1", "2"}, part = nil},
  {outputSignalIds = {3}, part = {GetAttribute = function() return "[5]" end}},
}
local got = NS.nextVacantSignalId(nodes)
print("vacant id with 1,2,3,5 taken ->", got)
check("picks the first free id", got == 4)

check("empty graph starts at 1", NS.nextVacantSignalId({}) == 1)

-- getconnections missing is the one case the node must call out clearly
local saved = getconnections
getconnections = nil
local blocked, reason = NS.fireSignalId("7")
check("missing getconnections is reported", blocked == 0 and reason == "needs getconnections")
getconnections = saved

print(failures == 0 and "PASS" or ("FAILURES: " .. failures))
`;

const out = path.join(process.env.TEMP, 'mas_fire_node_test.lua');
fs.writeFileSync(out, harness);
const res = execFileSync(path.join(process.env.TEMP, 'luau-tools', 'luau.exe'), [out], { encoding: 'utf8' });
process.stdout.write(res);
process.exit(res.includes('FAIL') ? 1 : 0);
