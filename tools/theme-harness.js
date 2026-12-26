// Theme regression harness.
//
//   node tools/theme-harness.js [file.lua]
//
// Pulls the real UI-style code out of the interpreter (theme table, create()
// attribute tagging, Library.UpdateTheme and the whole UI styles block), runs it
// under Roblox type semantics - type(Color3) is "userdata", only typeof() says
// "Color3" - and applies three styles to a stand-in window.
//
// The point is the regression that made every style switch a silent no-op:
// `type(x) == "Color3"` is always false in Roblox, so the palette loop kept the
// old colour and UpdateTheme's guards never fired. With typeof() the rows below
// must change per style, and Default must restore the shipped colours exactly.
const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const { structuralEnd } = require('./_balance.js');

const file = process.argv[2] || 'mas-code-interpreter-latest.lua';
const src = fs.readFileSync(file, 'utf8').split(/\r?\n/);
const slice = (a, b) => src.slice(a - 1, b).join('\n');

function findLine(re, from = 1) {
  for (let i = from - 1; i < src.length; i++) if (re.test(src[i])) return i + 1;
  throw new Error('pattern not found: ' + re);
}
const blockEnd = (re) => structuralEnd(src, findLine(re) - 1) + 1;

const themeStart = findLine(/^\s*local Theme = \{$/);
const themeEnd = findLine(/^\s*\}$/, themeStart);
const helperStart = findLine(/^\s*(local )?function (NS\.)?themeSlotFor\(/);
const helperEnd = findLine(/^\s*(local )?function (NS\.)?stroke\(parent/, helperStart);
const updateStart = findLine(/^\s*function (NS\.)?(Library\.)?UpdateTheme\(theme\)$/);
const updateEnd = blockEnd(/^\s*function (NS\.)?(Library\.)?UpdateTheme\(theme\)$/);
const stylesStart = findLine(/^\s*local UI_STYLES = \{$/);
const stylesEnd = findLine(/^\s*(local )?function (NS\.)?accentColor\(\)$/, stylesStart) - 1;
const shadeStart = findLine(/^\s*(local )?function (NS\.)?shadeColor\(/, themeEnd);
const shadeEnd = blockEnd(/^\s*(local )?function (NS\.)?shadeColor\(/);
// The palette snapshots applyUiStyle depends on; they sit between the snapshot
// hooks and shadeColor in the source, so they have to be sliced in too.
const captureStart = findLine(/^\s*local uiBaseTheme, uiLiveTheme = \{\}, \{\}$/);
const captureEnd = findLine(/^\s*(local )?function (NS\.)?customPalette\(/, captureStart) - 1;
// applyUiStyle calls NS.shadeColor and NS.customPalette, so those must be in the
// namespace object before the styles block runs.
const moved = ['shadeColor', 'customPalette', 'captureBasePalette', 'captureEditorBase', 'applyUiStyle'].map(
  (name) => `NS.${name} = ${name}`
);

const body = [
  'local NS = {}',
  slice(themeStart, themeEnd),
  slice(helperStart, helperEnd - 1),
  // The source declares its fonts and tween infos between the theme table and
  // the helpers; the harness supplies stand-ins instead of slicing them.
  'local FONT_TITLE, FONT_MAIN, FONT_ICON, FONT_ICON_BOLD = {}, {}, {}, {}',
  'local TI, TI_S, STROKE_T = {}, {}, 0.83',
  slice(updateStart, updateEnd),
  slice(captureStart, captureEnd),
  ...moved,
  slice(shadeStart, shadeEnd),
  slice(stylesStart, stylesEnd),
].join('\n');

const prelude = `
local Color3 = {}
Color3.__index = Color3
Color3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
function Color3.new(r, g, b) return setmetatable({ R = r, G = g, B = b }, Color3) end
function Color3.fromRGB(r, g, b) return Color3.new(r / 255, g / 255, b / 255) end
function Color3.fromHex(h)
  h = h:gsub("#", "")
  return Color3.fromRGB(tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16))
end
function Color3.fromHSV(h, s, v)
  local i = math.floor(h * 6); local f = h * 6 - i
  local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
  i = i % 6
  if i == 0 then return Color3.new(v, t, p) elseif i == 1 then return Color3.new(q, v, p)
  elseif i == 2 then return Color3.new(p, v, t) elseif i == 3 then return Color3.new(p, q, v)
  elseif i == 4 then return Color3.new(t, p, v) else return Color3.new(v, p, q) end
end
function Color3.toHSV(c)
  local mx = math.max(c.R, c.G, c.B); local mn = math.min(c.R, c.G, c.B); local d = mx - mn; local h = 0
  if d ~= 0 then
    if mx == c.R then h = ((c.G - c.B) / d) % 6 elseif mx == c.G then h = (c.B - c.R) / d + 2 else h = (c.R - c.G) / d + 4 end
    h = h / 6
  end
  return h, (mx == 0 and 0 or d / mx), mx
end
local realType = type
function typeof(v)
  if realType(v) == "table" and getmetatable(v) == Color3 then return "Color3" end
  return realType(v)
end
-- Roblox semantics: type() on a Color3 is never "Color3".
function type(v)
  if realType(v) == "table" and getmetatable(v) == Color3 then return "userdata" end
  return realType(v)
end

local function newInst(class)
  local o = { ClassName = class, _attrs = {}, _kids = {} }
  function o:SetAttribute(k, v) self._attrs[k] = v end
  function o:GetAttribute(k) return self._attrs[k] end
  function o:IsA(c)
    if c == class then return true end
    if c == "GuiObject" then return class ~= "UIStroke" and class ~= "ScreenGui" end
    return false
  end
  function o:GetChildren() return self._kids end
  function o:GetDescendants()
    local out = {}
    local function walk(n) for _, k in ipairs(n._kids) do out[#out + 1] = k; walk(k) end end
    walk(self)
    return out
  end
  function o:FindFirstChildOfClass(c)
    for _, k in ipairs(self._kids) do if k.ClassName == c then return k end end
  end
  return o
end
local Instance = { new = newInst }
local function attach(parent, child) parent._kids[#parent._kids + 1] = child; child.Parent = parent; return child end

VLib = {}
Library = {}
ScreenGui = newInst("ScreenGui")
`;

const epilogue = `
VLib.Theme = Theme
Library.Theme = Theme
-- Count the repaint calls so a style switch that never reaches the library is a
-- failure rather than a silent no-op.
VLib.UpdateThemeCalls = 0
function VLib.UpdateTheme(t)
  VLib.UpdateThemeCalls = VLib.UpdateThemeCalls + 1
  return Library.UpdateTheme(t)
end
settings = { uiStyle = "Default", uiCustom = "#5E73FF" }
MainWindow = { Instance = ScreenGui }
styleRepaints = {}
NS.captureBasePalette()

local BG = attach(ScreenGui, newInst("Frame"))
BG.BackgroundColor3 = Theme.Background; BG:SetAttribute("ElementColor", "Background")
local TOP = attach(BG, newInst("Frame"))
TOP.BackgroundColor3 = Theme.Secondary; TOP:SetAttribute("ElementColor", "Secondary")
local ROW = attach(BG, newInst("Frame"))
ROW.BackgroundColor3 = Theme.Element; ROW:SetAttribute("ElementColor", "Element")
local line = newInst("UIStroke"); line.Color = Theme.Stroke; attach(ROW, line)
ROW:SetAttribute("StrokeColor", "Stroke")
local TEXT = attach(BG, newInst("TextLabel"))
TEXT.TextColor3 = Theme.SubText; TEXT:SetAttribute("TextColor", "SubText")
local TOGGLE = attach(BG, newInst("Frame"))
TOGGLE.BackgroundColor3 = Theme.Accent
TOGGLE:SetAttribute("ToggleTrack", true); TOGGLE:SetAttribute("ToggleShown", true)
local RUNTIME = attach(BG, newInst("Frame"))
RUNTIME.BackgroundColor3 = Color3.fromRGB(255, 90, 90)

local function rgb(c) return string.format("(%3d,%3d,%3d)", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5) end
local function row(tag)
  return string.format("%-9s bg=%s top=%s row=%s text=%s stroke=%s toggle=%s runtime=%s",
    tag, rgb(BG.BackgroundColor3), rgb(TOP.BackgroundColor3), rgb(ROW.BackgroundColor3),
    rgb(TEXT.TextColor3), rgb(line.Color), rgb(TOGGLE.BackgroundColor3), rgb(RUNTIME.BackgroundColor3))
end

local baseline
local failures = 0
local function check(label, ok) if not ok then failures = failures + 1; print("FAIL " .. label) end end
-- A row is only proof if the element's attribute still points at the slot that
-- changed, so check that directly instead of trusting the printed pixels.
local function expect(label, got, want)
  if got ~= want then
    failures = failures + 1
    print(string.format("FAIL %s: got %s want %s", label, tostring(got), tostring(want)))
  end
end
local function probe(label)
  NS.applyUiStyle(label)
  print(row(label))
  local want = UI_STYLES[label]
  expect(label .. " UpdateTheme reached VLib", VLib.UpdateThemeCalls > 0, true)
  if label ~= "Default" then
    expect(label .. " Background follows the style", BG.BackgroundColor3, want.Background)
    expect(label .. " border follows the style", line.Color, want.Stroke)
    expect(label .. " text follows the style", TEXT.TextColor3, want.SubText)
  end
  expect(label .. " runtime colour untouched", RUNTIME.BackgroundColor3, Color3.fromRGB(255, 90, 90))
end

local shipped = { BG = BG.BackgroundColor3, line = line.Color, TEXT = TEXT.TextColor3 }
baseline = row("Default")
print(baseline)
probe("Ocean")
probe("Mono")
probe("Default")
expect("Default restores background", BG.BackgroundColor3, shipped.BG)
expect("Default restores border", line.Color, shipped.line)
expect("Default restores text", TEXT.TextColor3, shipped.TEXT)
print(failures == 0 and "PASS" or ("FAILURES: " .. failures))
`;

const out = path.join(process.env.TEMP, 'mas_theme_harness.lua');
fs.writeFileSync(out, prelude + body + epilogue);
const res = execFileSync(path.join(process.env.TEMP, 'luau-tools', 'luau.exe'), [out], { encoding: 'utf8' });
process.stdout.write(res);
process.exit(res.includes('FAIL') ? 1 : 0);
