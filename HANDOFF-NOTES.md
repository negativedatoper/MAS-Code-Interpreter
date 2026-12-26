# MAS Code Interpreter - handoff notes

Updated: 2026-12-07 00:0x (late night session)
Canonical file: C:\Users\user\.deepai-code\projects\mas-code-interpreter\mas-code-interpreter-latest.lua
Deployed copy: C:\Users\user\AppData\Local\Xeno\workspace\mas-code-interpreter-latest.lua
Both files always kept identical (verify with Get-FileHash on both).
Last hash: 51BD0493D3F645E57980FDC50F33A2AE0E875B2A8D55E1FF5B3DE89AA5C26178
SCRIPT_VERSION is 6. language: English only. Do not set sandbox_permissions (approvals disabled).

## Folder layout (keep the root to just the script and the docs)
The only thing to load in an executor is `mas-code-interpreter-latest.lua` at the root.
Everything else is either a doc or lives under `_scratch/`:

```
mas-code-interpreter-latest.lua   the interpreter (load this)
README.md, HANDOFF-NOTES.md, HD-ADMIN-REMOTES.md
assets/                           icon
tools/                            live checkers (see below)
_scratch/
  probes/            register/upvalue probes from the 200-limit hunt
  backups/           pre-oop, corrupt-20261207, v5, main.lua.bak-*
  notes/             snippet .txt files and hex-derived theme blocks
  previews/          gui-preview html
  tests/             old theme-harness.lua, superseded by tools/theme-harness.js
  tool-experiments/  one-off analysis scripts that answered their question
  older/             unrelated leftovers (xeno_remote_spy)
```

Checks that still matter, all run from the root:
`node tools/luau-parse.js mas-code-interpreter-latest.lua`,
`node tools/theme-harness.js mas-code-interpreter-latest.lua`,
`node tools/fire-node-test.js`, `node tools/mesh-roundtrip-test.js`,
`node tools/console-test.js`, `node tools/_verify.js` (local/NS audit).
Put new scratch work in `_scratch/`, not in the root.

## Editor layout: why the console went there
The editor panel was `Size = UDim2.new(1, 0, 0, 520)` inside a tab page, so the
rows below it were dead space that nothing ever painted. The panel is now
`AutomaticSize.Y` with `Size = (1, 0, 0, 0)`: tabs 34 + breadcrumb 32 + body +
console 148 + status 22 lay the height out. The body keeps `1, -88 - CONSOLE_HEIGHT`
so the editor shrinks by exactly the console's height. Do not put a fixed height
back on that panel or the dead band returns.

## Live console
`print`/`warn`/`error` are captured once in `NS.setupEditorTab`
(`realPrint = rawget(getfenv(), "print")`), installed idempotently, and
**must be restored in `unloadInterpreter`** through `NS.removeConsoleHook` -
otherwise a re-execute wraps the wrapper and every line is printed twice.
`error` is only logged while `runDepth > 0` (i.e. inside Exec/Run), and the
remove step only restores what it actually installed, so a foreign hook is
never clobbered. `consolePush`/`consoleClear` are attached as `NS.x = ...`
inside the setup function, which is why `_verify.js` also counts assignments,
not just `function NS.x`.

## Model meshes
Every `entry.mesh` table carries `meshType` (FileMesh / Regular / Box / Wedge /
Sphere). Three consumers read it and all three must stay in sync:
`modelDecodePart`, the chunk senders (`meshSyncs`), and `rbxmBuildInstance`.
A file saved before this field existed has no `meshType`. A non-empty MeshId
stays FileMesh; an empty MeshId gets Head or Torso from the part name and Brick
otherwise, because an empty FileMesh draws nothing. Enum.MeshType has no item
called Regular, so Regular and Box map to Brick. All three consumers go through
modelResolveMeshType(entry); the JSON decode also maps capitalised mesh keys.

## Rule learned the hard way
Luau gives a function 200 registers, and `do ... end` does NOT open a new function scope.
So every top-level `local` in the main chunk shares that budget. Three separate
register overflows were chased in one night (FAINT, WARN_COLOR, presetList).
Fix pattern used: merge related constants into ONE table (`RT`), and wrap whole
UI blocks in `;(function() ... end)()`. If it happens again, move top-level
constants into `getgenv().MAS_*` namespaces. Do not just bump names around.

## Declared-later-local trap (hit this THREE times)
A helper defined EARLY that reads a `local` declared LATER reads a nil GLOBAL instead
(Luau has no hoisting). Fix: add a forward `local X` near the top, then change the
later `local X = ...` into `X = ...`. Already applied to `MainWindow` and `EditorTheme`.
Also watch shadowing: there are two `local Window` (main at ~2413, Auto Prompt at ~9964).
Anything after 9964 named `Window` is the Auto Prompt window, not the interpreter one.

## THEME SWITCHING - root cause finally found

`type(x) == "Color3"` is ALWAYS false in Roblox: `type()` returns "userdata",
only `typeof()` returns "Color3". Eleven such checks in the style system (UpdateTheme
1332/1337/1348, shadeColor 1752, captureBasePalette 1803, base/live seeding 1810/1828,
applyUiStyle 1881/1884/1889/1932) meant every style switch was a silent no-op: the
palette loop fell through to "keep the live colour" and the repaint guards never fired.
All eleven now use `typeof`. Verified with tests/theme-harness.lua, which runs the real
slices headlessly under Roblox type semantics (type(Color3) -> "userdata"):
before -> no change, after -> BG/Top/Row/Text/Stroke/Toggle all follow the style and
Default restores the shipped values exactly. Run it with luau.exe.
Also removed the `stylePicker` indirection (dropdown + startup now call applyUiStyle
directly) - a nil picker used to swallow the change with no error.

## Fixed tonight
- 200-register overflow x3 (palette table RT, rich text block wrapped in a function).
- RunService global never declared (build focus stepper + constellation heartbeat).
- applyUiStyle crashed: Window.Instance -> MainWindow, EditorTheme -> forward local.
- Window.OnClose was bound to the Auto Prompt window (tore down the wrong GUI).
- Rich Text panel layout: toolbar was painted over the editor; presets collided with
  the Copy/Paste/Clear/Save buttons; fonts were appended to the colour row.
  Rows now: header 48, presets 54, format 92, colours 124, fonts 156, body 196.
- Rich Text buttons duplicated the buffer (SelectionStart is -1 when unfocused, and
  clicking a button blurs the box). Now the caret/selection is cached by signal and
  the tags wrap the cached selection: select 'aaaa', press <b>, get <b>aaaa</b>.
- <br> is self-closing: inserts one break at the caret, replaces a selection.

## Known leftovers / next session
- Two warnings in the console, harmless: `Font family rbasset://fonts/families/
  Gotham.json failed to load: Temp read failed.` Asset service hiccup, not our code.
- The layout has only been checked in a static HTML mock, not in the live client.
  Worth opening the Rich Text tab once and confirming the row stacking at real width.
- gui-preview.html still parses the live script, but the theme system in it predates
  the MainWindow/EditorTheme forward declarations; it does not need updating, it only
  reads `Theme = { a = Color3.fromHex(...) }` tables out of the source.

## Things NOT to do
- Do not probe the live Roblox client file API through the MCP bridge unasked.
- Re-executing the script wipes unsaved editor buffers: warn the user before saying
  're-exec' if they may have unsaved code.
- Never print raw tool output that contains Chinese.
## v6 finished (later session)
- Style switching repainted almost nothing: `create()` never recorded which palette
  slot an element was painted from, so `Library.UpdateTheme` had no attributes to read.
  `create()` now reverse-looks-up the slot for BackgroundColor3/TextColor3 and stores
  ElementColor/TextColor attributes; `stroke()` stores StrokeColor. The Rich Text
  panel does the same through its own `rmake`/RT_SLOTS table.
- New v6 feature: Custom (RGB) UI style. Settings -> UI style -> Custom (RGB) shows
  three channel sliders + value boxes + live swatch. `customPalette(hex)` derives the
  whole palette from the accent's hue (tone() = Color3.fromHSV(hue, low sat, level)),
  so greys inherit the accent's warmth. Saved as `settings.uiCustom` ("#RRGGBB").
- Gotcha: do NOT call applyUiStyle() while the Settings tab is still building - it
  overwrites settings.uiStyle with "Custom" and repaints a half-built window.
- The picker lives in a `;(function() ... end)()` so its ~20 locals stay out of the
  main chunk's 200-register budget. Same trick as the Rich Text block.
## 2026-12-08: the empty-window bug (fixed)
Symptom: window opens, sidebar has every tab, every page is blank, Settings shows
only the UI style block. That is NOT a layout problem - the build aborted.
The script builds tabs and then their content in file order. Settings content starts
at ~5942 and the Editor/Rich Text/Update Log content comes later (10786/13206/14200),
so anything thrown inside the Settings block leaves exactly the style section and
then nothing: every page after it is empty.

Cause: `UserInputService.InputChanged` in the new accent picker. There are two
locals with that name - one inside the `local VLib = (function() ...)` closure
(line 224) and one inside `openLogicGraph` (line 3799). Neither is visible in the
main chunk, so the bare name was a nil GLOBAL: `attempt to index nil with
'InputChanged'`. Fixed with `local uis = game:GetService('UserInputService')` inside
the picker's function and `uis.InputChanged` / `uis.InputEnded`.

Rule to keep: EVERY service used outside the library closure and outside a function
that declares it must be fetched with game:GetService at the point of use. Same
class of bug has now hit RunService (twice) and UserInputService. Compiling does not
catch it; only running does.

Next session: re-exec and confirm all ten pages render, then the Settings tab shows
the accent picker between the style dropdown and Label appearance.
## 2026-12-08 (second crash): Rich Text + Update Log blank
After the UserInputService fix the build got as far as the Rich Text block, then died
there: the Rich Text page stayed empty and the Update Log page (built after it) never
existed. Symptom pattern worth memorising: whichever page dies AND every page after
it is blank; pages before it are fine.

Cause: the palette tagging I added to the Rich Text `rmake` helper read
`inst.TextColor3` on EVERY GuiObject. Frames have no TextColor3, so the first Frame
threw `TextColor3 is not a valid member of Frame` and killed the block.
Fix: guard it the same way `create()` does -
`if inst:IsA('TextLabel') or inst:IsA('TextButton') or inst:IsA('TextBox') then`.

Lesson: a property read is not free. BackgroundColor3 exists on every GuiObject,
TextColor3/Text do not. When writing generic widget helpers, always gate text
properties on the text classes.
## 2026-12-09: theme switching rewritten (third attempt, this one works)
Why the first two attempts failed, both worth remembering:
1. `Library.UpdateTheme` iterates `ScreenGui:GetDescendants()`. The window is a
   sibling Frame that VLib.MakeDraggable PARENTS INTO ScreenGui when the title
   is dragged. Until someone drags the window, every tagged element is invisible
   to it, so a style switch repainted nothing.
2. VLib itself has TWO Theme tables: the closure's `Theme` and `Library.Theme`.
   `Library.Theme = Theme` is a one-off assignment, so mutating VLib.Theme in
   place never reaches `Library.UpdateTheme(palette)`.
3. Styles that omit AccentText (Ocean, Orange, Violet) never got it, because the
   applier only writes slots the palette defines - Scratch-style ghost values.

New design (keep it):
- `captureBasePalette()` snapshots the default palette BEFORE any style writes.
  Missing slots fall back to it, so a style cannot bleed into the next one.
- `styleRepaints` is a module-level list of callbacks. Hand-built panels (Rich
  Text, custom accent picker) register a `reskin()`; applyUiStyle runs them all.
  They recompute their colour tables from VLib.Theme at call time instead of
  baking colours in at build time.
- `stylePicker` (set by the Settings block) exposes `apply(name)`. The saved
  style is applied at the END of the script, after the window is built.
- Rich Text panel: RT is a table of *slots* filled by reskin(); it no longer
  buffers theme colours at build time. The old attribute-tagging was removed.
## Declared-later-local trap, FOURTH time (Rich Text reskin)
After moving the Rich Text panel to a `reskin()` that fills RT from VLib.Theme, the
reskin was written *after* the RT/rmake helpers but *before* the panel was built -
and rmake() does not use it, so nothing failed at build time... except the FIRST
element is created by a call that reads RT before reskin() ever ran. Line 13455:
`attempt to index nil with 'PANEL_BG'`.
Rule, again: in Luau a `local function` is only visible after its line. Any helper
used while the block is still being constructed must be declared ABOVE the first
thing that calls it. Put reskin() immediately under `local RT = {}` and call it once
before the first rmake().

Also: the startup `stylePicker.apply` is now pcall'd, so a broken style can never
stop the script from finishing its own build again.
## Sub-tabs (v6)
`Tab:CreateSubTabs({ {Name=...}, ... })` in the VLib widget table, next to
CreateButton/CreateToggle (line ~1199). Returns { Instance, Get, Select, Page }.

How it works: the strip is a Frame at the top of `Tab._page`; each definition gets
its own ScrollingFrame. `show()` swaps visibility AND re-points the tab's `newRow`
factory at the active page (saving/restoring `page` around the call), so widgets
built after the call land on the visible page without changing call sites.

Rules learned while wiring it:
- The strip MUST be created before the first row of that tab; rows built earlier
  go to the base page and never show.
- Only one strip per tab: the guard returns the existing api, because a second
  strip would capture an already-redirected `newRow` as its base factory.
- `Tab.Name` is a TextLabel, not a string - never tostring it or concat it.
- Widgets made through `create()` get ElementColor/TextColor attributes, so
  UpdateTheme repaints the buttons; the active state is repainted by show().

Update Log now uses three pages: v<SCRIPT_VERSION>, Changelog, Update check.