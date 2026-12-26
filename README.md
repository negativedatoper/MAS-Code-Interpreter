<img src="assets/icon.svg" width="64" height="64" alt="">

# MAS Code Interpreter

Created in DeepAI Code.

Current release: v9 (MCP).

An executor-only companion for *Make a Server!*. It reads the logic blocks the
game builds in your workspace, labels them, draws their wires, and can export or
import the build as a local JSON or binary RBXM model.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/.../main.lua"))()
```

Press **RightShift** to toggle the window. The UI library is embedded, so it
does not fetch VLib at startup; Xeno 1.3.65 is what it is tested on.

## Where it runs

- **Inside Make a Server!** (universe `5933739102`, root place `17341382599`) you
  get the full window: Main, Stats, Model, Validate, Scripts, Editor,
  Rich Text, Snippets, Chat, Settings, Users, Players, Server, Crashing and
  Update Log.
- **Any other game** gets **Export**, **Scripts**, **Editor**, **Rich Text**,
  **Snippets**, **Chat**, **Users**, **Players** and **Update Log** tabs. Nothing is scanned, no billboards or wires are created, and the logic
  graph and model importing do not exist there — there is no build remote to
  import into, so the export tab dumps the place to a JSON or RBXM file you can
  carry into Make a Server!.

## Main tab

- **Open logic graph** builds the graph from the current workspace blocks.
- **Wire connectors**, **Logic block labels** and **Sequencer wires** toggle the
  in-world billboards and wire meshes. Ports sit in a tight two-row cluster in the
  centre of each block (outputs on one row, inputs on the other) and wires attach
  to the ports instead of one shared point.
- **Max render distance** and **Max rendered logic blocks** cap how much is drawn;
  press **Apply render limits** to rebuild with the new caps.
- **Freeze visuals** stops automatic rebuilds while you edit; clear it to rescan.
- **Rescan workspace now** forces an immediate rebuild if a change was missed.
- **Destroy GUI** unloads everything the script made — window, graph, labels,
  wires, neon signal balls and connector cubes — so nothing is left running
  until you execute it again. The **×** in the title bar runs the same teardown
  (it fades the window out first), so closing the window by its cross never
  leaves billboards, wires, the graph or connections behind.

## Settings tab

- Changes save automatically to `MAS_Code_Interpreter_settings.json` in the
  executor workspace and load on the next execution; **Save settings now** forces
  a write. Toggles keep their off state when reloaded.
- **Label style** switches between Detailed (the original two-line card),
  Compact (one line), Badge (a type chip above the card) and Minimal (text-only
  with an accent stripe). **Label scale** and **Label background transparency**
  resize and fade the billboards; **Show ClassId on labels** removes or restores
  the extra `ClassId=...` line.
- **Animate wire dots** can be turned off to leave static beams and skip the
  marker update loop; **Wire thickness** changes the beam width.
- **Logic graph** settings hide or restore connection wires, pause the drifting
  backdrop, fade the window background, and remember the graph's size, pan and
  zoom across sessions. **Reset graph layout** returns it to the centred default.
- **Performance presets** set the Main tab's render distance and block cap:
  Low (250 studs / 80 blocks), Balanced (500 / 200), High (1,000 / 500).
- **Auto-reload after teleport** queues this script with `queue_on_teleport` so
  it runs again on the next server; it needs the script file in the executor
  workspace and an executor that exposes `queue_on_teleport`. If this script
  was saved under another name (for example `mas-code-interpreter-latest_2.lua`),
  auto-reload also finds it by its file header in the workspace root and
  `MAS_Code`. The status line says when the queue call or the script file is missing.
- The status line reports whether the file loaded, saved, or could not be
  written by the current executor.

## Logic graph

- Scroll to zoom, drag the canvas to pan, drag the bottom-right corner to resize,
  use the zoom buttons (**Zoom Out**, **Zoom In**, **Fit**) on the graph toolbar,
  and use the refresh button to rebuild from the workspace without losing the
  window rect or your pan/zoom. Each fresh open zooms and pans the canvas to fit
  every node (root branches included) centred in the view, so it never opens on
  empty space. With **Remember graph layout** enabled, closing and reopening it —
  or starting a later executor session — restores the same window rect; the
  camera still fits the graph on open.
- The search box filters nodes by block name and code text; **All types** opens a
  checkbox menu with every block kind and its count — tick as many as you like,
  and **All types** clears the ticks. Both filters combine, and the title shows
  `Logic graph • n/total shown` until you clear them.
- The **[?]** button next to the search box explains the syntax: plain text,
  `signal:9201,9203`, and both together as `signal:9201,9203 luck`.
- Every node has **i** and **TP** buttons in its top-right corner: **i** opens a
  black card listing the signal ids that node listens to and sends, **TP**
  teleports the character next to that block in the world.
- **✎ Edit mode** is available only when you hold btools (Building Tools) or
  your HD Admin rank is Admin or higher; otherwise the button shows
  **✎ Edit (locked)** and does nothing. Turned on, every node gets two extra
  buttons: **✎** opens an edit panel with the block's **command text**
  (CommandExecutor blocks), its **input signal ids** (the wiring, comma
  separated, so deleting an id disconnects that wire) and its **full data
  JSON** (delays, gates, sequencers and every other payload field). **Save**
  writes the input ids to the block's `ClassId` attribute and the payload to
  its `Inserted` value on your client, then refreshes the graph. **Clear
  inputs** empties the id box so Save removes every input wire. **W** on a
  source node marks it, then **W** on another node adds the source's first
  output signal to that node's inputs (press **W** on the same node again to
  cancel). Edits are client-side: they change this graph and what this client
  sees, not the server-side save. The edit panel also has a **Reset** button
  that reloads the command text, input ids and data JSON boxes from the
  block's current values, so you can undo in-memory edits without saving.
- **Vacant IDs** opens a sub-window listing every unused whole-number ClassId
  from 1 to 9999 as intervals (`1-9100, 9102-9999`); non-integers and ids
  outside that range are ignored. Every node also has an **F** button next to **i** and
  **TP**. It opens a separate **Fire node** window for that node. It fires the
  node's own ClassId; a node with no ClassId uses the lowest vacant temp id.
  The firing player dropdown lists the players in the server, and the field
  still accepts a typed name. **Fire ;signalas** sends HD Admin's
  `;signalas <player> <id>` command.
- **→ Luau** converts the whole graph to one Luau script and shows it in a
  window. **Refresh** rebuilds the script from the current graph, and View,
  Save and Copy rebuild it first too. **View in editor** opens it in the
  Editor tab as an unsaved buffer without writing a file; **Save** writes
  `MAS_Code/LogicGraph.luau`; **Copy** copies the source. Each event root gets
  its own `local function tree_N()`; `;setvariable`/`;set` and
  `;changevariable`/`;add`/`;subtract` store values with `setVar`, and
  `;getvariable`/`;getstat` (and logic gates) read them with `getVar`, so
  variables work across trees. Other commands stay `sendCommand` calls (a
  generated `sendCommand` checks your rank first and skips the command when
  you are unranked). Event blocks bind their tree with
  `onJoin`, `onChat`, `onTouch` and so on; touch and prompt blocks bind every
  matching part and retry for 15 seconds while the workspace loads. Every
  block emits its output signal ids; delays, sequences, gates and
  randomizers become `task.wait` and `if` blocks. The generated script can be
  stopped: the chunk returns a `stop` function, and it also registers
  `getgenv().MAS_StopClientReading()`, which stops every generated graph script
  started this session. Stopping disconnects every event and listener it made.
- **→ JSON** saves the open graph snapshot to `MAS_Models/LogicGraph.json`
  (Model tab **Export logic graph** writes the same file). **Import logic
  graph** reads `MAS_Models/*.json`: each entry stores the part's full name,
  its block data and its input signal ids, so import finds the workspace block
  by name and writes its Inserted data and ClassId inputs back.
- GUI bricks appear only when one of their buttons sends a signal; bricks with
  plain signs or no buttons are left out of the graph.
- Search understands `signal:9201,9203 luck`: it keeps nodes that emit or
  listen to any of those signal ids whose text also contains `luck`.
- Every block that emits a signal gets a small **▼** button in its bottom-right
  corner with a highlighted list of its payload, signals and connections; gates,
  prompts and sequencers keep the full-width **Show details** button.
- Gates render as a black box: the comparison on the first line, then the
  `true->` and `false->` branches. Every node has a **Show details** list with
  syntax-highlighted steps.
- Command blocks read as left-aligned code: long commands wrap with a two-space
  hanging indent, and nodes with more than five lines get a **▼** chevron that
  grows the node to show every line (up to 520 px) and collapses it again.

## Model tab (MaS: export / import; other games: export only)

- **Export workspace JSON** writes every build part to `MAS_Models/<name>.json` in
  the executor workspace folder (`C:\Users\<you>\AppData\Local\Xeno\workspace` on
  Xeno). Shape, size, CFrame, colour, material, surfaces, anchored/collide/massless/
  shadow flags, attributes, lights, decals/textures and mesh ids are saved.
  Script source (`Inserted` payloads, including LocalScript source) is deliberately
  omitted from every export; Script/LocalScript instances are never copied either.
- **Export workspace RBXM** writes a binary `.rbxm` that Roblox Studio can open.
  It keeps the same part geometry, colour, material, surfaces, lights,
  decals/textures, mesh ids and part classes (Part, WedgePart,
  CornerWedgePart, Seat, VehicleSeat, TrussPart, MeshPart). Chunks are written
  uncompressed, which Studio accepts. Custom attributes and `ClassId` are
  JSON-only because they need extra serialisation.
- **Backup name** is available in both modes; outside MaS it controls the exported
  file name. The import field and saved-model queue remain MaS-only.
- **Import model** (Make a Server! only) accepts either `.json` or `.rbxm` and rebuilds the file through the game's own
  `Building Tools.SyncAPI.ServerEndpoint` remotes (`CreatePart1`, `SyncResize1`,
  `SyncColor1`, `SyncAppearance1`, `SyncBehavior1`, `SetName1`, `CreateGroup1`, plus
  the mesh/light/decoration/texture operations). `Offset X,Y,Z` places the copy
  somewhere else; the result is grouped into one `Imported HH:MM:SS` model.
- Import needs server-sided **Building Tools**: if the tool is in your backpack it is
  equipped automatically (one copy), and if you do not own it the import is refused
  instead of building client-only parts.
- Import creates anchored parts first, applies `SyncBehavior1` before any loose
  part starts, then keeps up to 32 create calls in flight. Everything else is
  batched into list calls: names are grouped so one `SetName1` covers every part
  with the same name, the four property syncs go out as chunks with all four
  calls in flight together, and meshes, decorations, textures, `SyncConfigure`
  and `CreateGroup1` are sent as chunks instead of one call per part, with several chunks in flight at once, and unique names are sent a few at a time. A plain
  build needs roughly half the server calls it did before; textured or
  logic-heavy builds save much more. The visual refresh runs once at the end.
- **Saved models** scans `MAS_Models` and up to three levels of subfolders for
  every `.json` and `.rbxm`; the filter box narrows the list by file or folder name.
  The multi-select queue is still there, and the new single-select **Pick import
  file** dropdown fills the import box with one exact path. Under it: **Model info**,
  **Copy selected path**, **Rename selected**, **Duplicate selected**, **Delete
  selected** (two clicks on the same file within five seconds), **Copy build to
  clipboard**, **Import from clipboard**, **Download model from URL** and **Import
  selected models**. Rename and duplicate keep the original extension and subfolder,
  and importing an `.rbxm` no longer appends `.json` to its path.
- RBXM import handles uncompressed and LZ4-compressed chunks. Zstd-compressed RBXM
  is rejected with a mobile-friendly message; re-save it from Studio as a normal
  model, or use the JSON export.
- **Merge (skip parts already there)** skips incoming parts whose position already holds
  a part, so re-importing a tweaked build does not duplicate it.
- **Auto snapshot every 5 min** writes `auto_<date>_<time>.json` and keeps the newest 8;
  **Snapshot build now** does the same on demand. Snapshots omit script payloads too.
- `Inserted` code payloads and non-`ClassId` attributes live on your client after
  import. New exports never write the scripts; old JSON/RBXM files that still contain
  them are accepted on import. `ClassId` is also written server-side through
  `SyncConfigure`. After rejoining, re-import a model to restore labels and attributes;
  the game's own save system does not know about them.

## Editor tab

- A multi-file Luau editor. Files live in the executor workspace, rooted at
  `MAS_Code` (created on first use), and the sidebar browser can navigate into any
  folder by typing a path or pressing **Up**, or by clicking a `▸` folder row.
  Files, folders and arbitrary paths are supported; the name box is used by
  **New file**, **Folder**, **Rename** and **Save As**. Executors disagree about
  `listfiles` (some return bare names, Xeno returns `./MAS_Code/...` paths for the
  whole subtree), so the browser resolves each entry and only shows the direct
  children of the current folder.
- A fixed **Info** tab sits first in the tab strip. It lists the MAS script
  APIs: the `MAS_...` globals, `LocalRequire`, `ExecuteCommand` and the
  `masInterpreter` helpers. They are plain globals in every Editor Run and Exec
  chunk, with no setup step: `MAS_StopClientReading()` is always installed and
  `MASCodeEditor` is always available (no debug flag). `getgenv()` still works
  too. Click a file tab to go back to the code. The same install adds read-only
  data collectors: `getRank(name)`, `getRankJson(name)`, `isRanked(name)`,
  `isAdmin(name)`, `isMAS()`, `getVersion()`, `getJoinCode()`, `getPlaceInfo()`,
  `getPlayers()`, `getPresence()` and JSON variants of the table results
  (`getPlaceInfoJson()`, `getPlayersJson()`, `getPresenceJson()`).
- Event hooks are plain globals too: `onJoin(fn)`, `onLeave(fn)`, `onSpawn(fn)`,
  `onDeath(fn)`, `onChat(fn)`, `onTouch(classId, fn)` and `onPrompt(classId, fn)`,
  each with a `...Json` twin (`onChatJson`, `onSpawnJson` and so on). The plain
  hook calls your function with one table. Every event table has these fields:

  | Field | Type | Meaning |
  | --- | --- | --- |
  | `event` | string | `"join"`, `"leave"`, `"spawn"`, `"death"`, `"chat"`, `"touch"` or `"prompt"` |
  | `plr` | string | player name |
  | `displayName` | string | player display name |
  | `userId` | number | player user id |

  Each event adds its own fields: chat adds `msg` (string, the chat text); touch
  adds `blockId` (string), `part` (string, name of the touched part) and `hit`
  (the touched part Instance); prompt adds `blockId` (string), `prompt` (string,
  prompt name) and `promptInstance` (the ProximityPrompt Instance); spawn adds
  `character` (the character model Instance). The `...Json` twin calls your
  function with a JSON string instead of a table, with the same string and
  number fields; Instance fields (`character`, `hit`, `promptInstance`) are left
  out. Example for `onChatJson`:
  `{"event":"chat","plr":"p0rtant","displayName":"p0rtant","userId":7582175129,"msg":"hello"}`.
  Each call returns a stop function, and unload disconnects every listener.
- Open files get their own tabs with a dirty dot, an active accent line and a
  close button. Clicking a tab switches buffers without losing cursor position.
  Closing a changed buffer asks for a second click within four seconds; deleting
  asks for a second click within six seconds. Renaming or deleting a folder keeps
  open buffers and the current folder path in sync.
- **Save** writes the current buffer; **Save As** writes to the typed path,
  preserving any extension and adding `.luau` when none is given. Parent folders
  are created recursively. The editor refuses files over 195,000 characters (the
  point where Roblox stops accepting `TextBox.Text`) and files that look binary,
  and it refuses to overwrite a file that is already open in another tab.
- The code pane paints Luau tokens in colour: keywords, strings, numbers,
  comments, globals, Roblox types and operators. There is exactly one glyph
  renderer: the text box keeps focus, input state and the real text but its own
  glyphs are hidden, and a single `RichText` layer draws every visible character,
  so nothing can drift or double up. Because the native caret and selection go with
  the hidden glyphs, both are drawn by hand from `CursorPosition`/`SelectionStart`
  with the same monospace metrics (selection bands only for the rows on screen, a
  caret that blinks only while the pane is focused). Long files are painted as
  stacked labels, because one TextLabel stops drawing after 16,384 characters.
  Click and drag selection is mapped to text offsets by hand for the same
  reason: a TextBox only hit-tests its first 16,384 glyphs, so selecting below
  about line 400 used to snap back near the top. Shift-click, double-click word
  selection and auto-scroll while dragging outside the pane are handled there
  too. Mouse-down converts its position with the GUI inset before mapping, so
  the selection starts at the clicked character. Every file the editor can
  open (up to the 195,000-character TextBox cap) keeps its colours; long files
  repaint after a short delay so typing stays smooth, the colour pass and chunk
  splitter are single-pass, and the caret, selection, status bar and pointer
  mapper share one cached line index and one monospace advance width.
- The code pane has a line-number gutter, a modified pill in the breadcrumb and a
  status bar with `Ln`/`Col`, line count and path. **Check** compiles the buffer
  with `loadstring` without running it; **Run** compiles and runs the whole buffer
  on a spawned task; **Exec** runs the selected text, or the whole buffer when
  nothing is selected, and shows the value a single-line expression returns (so
  `1 + 1` answers `2`). Clicking a button takes focus from the text box, and the
  engine clears `SelectionStart`/`CursorPosition` when that happens, so the editor
  remembers the last real caret and selection and Exec falls back to it: pressing
  **Exec** with text selected runs that text, never one line less than **Run**.
  Syntax, load and runtime errors are shown in the status bar.
- **LocalRequire(path)** loads a module file from `MAS_Code` and returns what the
  file returns (a file that returns nothing returns `true`): `"./util"` resolves
  next to the file that is running, `"lib/util"` and `"lib.util"` resolve from the
  `MAS_Code` root, the `.luau`/`.lua` suffix is optional and a folder falls back to
  its `init` file. Modules are cached per file, a module that requires itself
  raises a circular require error, nested requires resolve next to the module that
  made them, and errors carry the module path. Roblox's own `require` is
  untouched, so `require(ModuleScript)` still loads a replicated module inside
  Run and Exec.
- **ExecuteCommand(command)** is available to any script run from the editor
  (Run or Exec). It sends the text to HD Admin's `RequestCommand` and adds the
  default `;` prefix when it is missing. It returns `true` and the sent
  command, or `false` and the reason it was refused. Example:
  `local ok, message = ExecuteCommand("speed me 50")` sends `;speed me 50`.
  It reads your rank from `RetrieveServerRanks` first and refuses without
  sending when you have no rank on the server. HD Admin still checks the
  command's own required rank on the server.
- The editor is available in Make a Server! and in other games. It uses the
  executor file API (`listfiles`, `readfile`, `writefile`, `makefolder`,
  `renamefile`, `delfile`, `delfolder`); unsupported operations report a status
  message instead of failing silently.
- The window itself is resizable: drag any edge or corner (minimum 480×300,
  clamped to the viewport). The opposite edge stays pinned while you drag, so a
  corner grows towards the cursor instead of sliding the window, and minimize
  restores the size you dragged to. The minus button shrinks the window to a
  small logo with the window title at the top edge of the screen; drag the logo
  to move the strip, or click it to expand back to the size and place you left
  it. The editor relays out as you resize.

- **Find** in the sidebar, or **Ctrl+F** while the code pane is focused, opens a
  find bar over the code pane. It searches the active file case-insensitively,
  selects each match and scrolls it into view; **Prev** / **Next** step through
  the matches, and Enter in the find box jumps to the next one. **Replace**
  replaces the current match or the next one, **Replace All** replaces every
  match at once, and Escape (or **×**) closes the bar.
- Readability: code text is 15 px instead of 14 px, line numbers and comments
  use brighter colours, and a faint band marks the current line while the code
  pane is focused. The caret, selection bands and mouse mapping use the same
  measured text metrics as the coloured glyphs, so they stay aligned.
- Editor drafts: unsaved buffers are written to `MAS_Code/editor-drafts.json`
  1.5 seconds after a change and reopened the next time the script runs.
  Settings -> **Keep Editor drafts between runs** turns it off.
- Editor run history: **Run** and **Exec** save the code they ran (time, mode,
  file and length) to `MAS_Code/editor-history.json`, newest first, up to 25
  entries. `MASCodeEditor.history()` returns the list and
  `MASCodeEditor.clearHistory()` empties it.

## Snippets tab

`MAS_Code/editor-snippets.json` holds named snippets. Type a name and code and
press **Save snippet** (type `\n` in the code box for a line break). Pick one
from **Saved snippets** to **Open snippet in Editor**, **Run snippet in
Editor**, **Copy snippet code** or **Delete snippet**. Below that, **Recent
runs** lists the last 10 Editor Run/Exec entries; **Open selected run in
Editor** reopens one and **Clear run history** empties the list.
- Server tab: press **Up** or **Down** in the Command box to recall commands
  sent in this session, up to 30.

## Chat tab

- Shows every player's chat in this server, newest last, and keeps the last
  200 lines (the label shows the newest 12).
- Type in the **Message** box and press Enter (or **Send message**) to chat as
  yourself. **Send gg**, **Send ez** and **Send nice** send a quick message.
- Sending uses TextChatService `SendAsync` when that chat system is active,
  and the legacy `SayMessageRequest` remote otherwise.
- **Freeze chat log** pauses the display while new messages still collect;
  **Copy chat log** copies every kept line; **Clear chat log** empties it.

## MCP server (relay, zero install)

The default path needs nothing on the PC and no site to visit: the setup is
all in the script (MCP tab). The relay URL starts with `https://` because the
relay host (Cloudflare) redirects plain `http://` to `https://`.
`relay/worker.js` is a small public
relay (Freebuff Sites Worker + D1) at
`https://mas-mcp-relay-26elnb.freebuff.site`. The first time MAS Code
Interpreter v9 runs, it makes its own random room key, saves it in settings,
and connects out to `https://mas-mcp-relay-26elnb.freebuff.site/r/<room>` with
the executor request function. Point any MCP client at
`https://mas-mcp-relay-26elnb.freebuff.site/r/<room>/mcp` (MCP tab -> **Copy
client config**). The relay serves the 21 MAS tools (`mas_get_version`,
`mas_code_eval`, `mas_editor_*`, ...). The room key is the shared secret; use
**New relay room key** in the MCP tab to replace it. The relay is built from
`mcp-server.js` tools with `node _scratch/build-relay.mjs`; site id and URLs
are in `relay/site.json`. **Use public relay** in the MCP tab turns it off.

`mcp-server.js` stays as the local fallback and speaks the same protocol:
Streamable HTTP (or `--stdio`). It
puts the MAS APIs in front of any MCP client. It listens on a localhost port
you choose (default `16385`, flag `--port` or `MAS_MCP_PORT`). The MAS script
v9 connects to it by itself when executed; when no script client is connected,
the server falls back to **roblox-executor-mcp** on
`http://localhost:16384/mcp` (override with `--roblox-url` or
`MAS_ROBLOX_MCP_URL`).

**Local server over stdio:** let the MCP client start the server itself.
No port to open, no server to launch by hand.

```bash
node tools/install-mcp.js
# adds "mas-code-interpreter": node <path>/mcp-server.js --stdio to the MCP
# client configs that already exist on this PC (Gemini CLI, GitHub Copilot,
# Claude Code, Cursor, Codex, Claude Desktop).
# --remove takes it out again, --dry-run only prints.
```

Manual entry for a stdio client:

```json
{"mcpServers":{"mas-code-interpreter":{"command":"node","args":["C:/path/to/mcp-server.js","--stdio"]}}}
```

`--stdio` still listens on the bridge port (default `16385`) when it is free,
so the script connects to the client-started server by itself. If another copy
already holds the port, the server keeps serving over stdio and uses the
roblox-executor-mcp fallback (the MAS APIs are plain globals, so tools work
there too).

Background HTTP mode (optional):

```bash
node mcp-server.js --port 16385
# then point an MCP client at http://127.0.0.1:16385/mcp
```

- **Script setup:** execute MAS Code Interpreter v9 in the Roblox client. It
  connects to the MCP server by itself: open **Settings -> MCP bridge** and
  check the toggle (on by default), and set the port box if you did not use
  the default `16385`. The script long-polls
  `http://127.0.0.1:<port>/client/poll` with the executor `request`,
  `http_request` or `syn.request` function, runs the queued Luau call with the
  MAS globals, and posts the result back to `/client/result`. The Settings tab
  shows the live bridge status (connecting, connected, waiting, off).
- **roblox-executor-mcp fallback:** when no script client is connected, the
  server falls back to **roblox-executor-mcp** on `http://localhost:16384/mcp`
  (override with `--roblox-url` or `MAS_ROBLOX_MCP_URL`). The `roblox_*` tools
  always use that server. The MCP server binds to `127.0.0.1` only.
  `GET /health` reports the port, bridge URL, `scriptClients` list and tool
  count.
- **MAS tools:** `mas_get_version`, `mas_is_mas`, `mas_get_join_code`,
  `mas_get_place_info`, `mas_get_players`, `mas_get_presence`, `mas_get_rank`,
  `mas_is_ranked`, `mas_is_admin`, `mas_execute_command`,
  `mas_stop_client_reading`, `mas_local_require`, `mas_code_eval`, and the
  editor controls `mas_editor_get_text`, `mas_editor_set_text`,
  `mas_editor_select`, `mas_editor_run`, `mas_editor_exec`, `mas_editor_focus`,
  `mas_editor_blur` and `mas_editor_refresh`. Each tool returns JSON text; a
  Luau error comes back as an error message, not a crash. Every tool accepts
  an optional `clientId` to pick one client from roblox-executor-mcp.
- **roblox-executor-mcp tools:** `roblox_list_clients`,
  `roblox_set_active_client`, `roblox_get_data`, `roblox_execute` and
  `roblox_console_output` proxy the matching roblox-executor-mcp tools.
- Options: `--port`, `--roblox-url`, `--client-id` (default clientId for
  every call; env `MAS_ROBLOX_CLIENT_ID`), `--thread-context` (default 8; env
  `MAS_ROBLOX_THREAD_CONTEXT`), `--timeout` (ms for one roblox-executor-mcp
  request, default 60000; env `MAS_ROBLOX_TIMEOUT_MS`), `--poll-wait` (ms one
  script long poll waits, default 10000; env `MAS_MCP_POLL_WAIT_MS`) and
  `--command-timeout` (ms a tool call waits for the script, default 30000; env
  `MAS_MCP_COMMAND_TIMEOUT_MS`). `node mcp-server.js --help` prints the full
  list.
- MAS tools prefer a connected script client. Without one they use the
  roblox-executor-mcp Streamable HTTP protocol: `initialize` /
  `notifications/initialized`, `mcp-session-id`, then `tools/call` for
  `get-data-by-code` and `execute`; JSON and SSE replies are both handled and
  the session is re-initialized once when it expires.
- Event hooks (`onJoin`, `onLeave`, `onSpawn`, `onDeath`, `onChat`, `onTouch`,
  `onPrompt`) are callbacks inside the client and are not MCP tools; use
  `mas_code_eval` when you need to register one.

## AI agent (bring your own API key)

`agent/mas-agent.mjs` is a small Node runner (Node 18+, no dependencies) that
puts a model in a tool loop over the relay. Each person enters their own API
key; nothing is shared and nothing is sent anywhere except the provider they
pick and their own relay room.

```bash
node agent/mas-agent.mjs --setup        # pick provider, type key hidden, paste relay URL or room key
node agent/mas-agent.mjs "list the players and their ranks"
node agent/mas-agent.mjs --help         # flags and env vars
```

- **Key entry:** the key is typed hidden (no echo) and saved to
  `agent/keys.local.json` (mode `0600`, listed in `.gitignore`). Running the
  agent without a saved key in a terminal starts `--setup` by itself. The key is
  never printed, and error text is redacted.
- **Providers:** `anthropic` (default, `claude-sonnet-4-5`), `openai`
  (`gpt-4o-mini`), `openrouter`, `groq`, `deepseek`, `ollama` (local, no key) and
  `custom` (any OpenAI-compatible base URL). Pick with `--provider`, override the
  model with `--model`.
- **Env vars for headless runs:** `MAS_AGENT_API_KEY` (or the provider's own
  `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `OPENROUTER_API_KEY`, `GROQ_API_KEY`,
  `DEEPSEEK_API_KEY`), `MAS_AGENT_PROVIDER`, `MAS_AGENT_MODEL`,
  `MAS_AGENT_BASE_URL`, `MAS_RELAY_URL` (full `https://host/r/<room>`) or
  `MAS_MCP_ROOM` (room key). Env vars override the saved file.
- **Relay input:** paste either the full relay URL or just the room key; a bare
  key uses `https://mas-mcp-relay-26elnb.freebuff.site/r/<key>`. Get the URL from
  the script's MCP tab -> **Copy client config**.
- **Loop:** the runner lists the relay's tools, sends them to the model, runs
  each tool call through `/r/<room>/mcp`, feeds the result back, and stops when
  the model answers without a tool call or after `--max-steps` (default 12).
  Progress goes to stderr, the final answer to stdout.
- The agent can call `mas_code_eval`, so it runs Luau in your client. Use one
  agent per room and give it narrow goals.
- **Safe mode:** `mas_code_eval` asks for your yes before it runs. Pass
  `--yes` (or `-y`) to skip the prompt.
- `node _scratch/agent-test.mjs` checks both provider loops against a local mock.

## Crashing tab

- One button, **Crash server**. It is enabled only when you hold btools (a
  Tool in your character or backpack whose name matches `Building Tools`,
  `BuildingTools`, `Building Tools by F3X`, `B-Tools` or any F3X tool, or a
  classic HopperBin tool) or your HD Admin rank is Admin or higher, read from
  `RetrieveServerRanks` with the Admin threshold from `RetrieveRanksInfo`. When
  you have neither, the label says Disabled and the button does nothing.
- **Target part amount** is a slider (default 100000) that sets the total
  number of parts to reach.
- Pressing the button selects all parts and then duplicates them (each new
  part is a copy of an existing part), repeating until the target part
  amount is reached. New parts are parented to the folder the source parts
  are in, so they spawn where the originals are.
- Only parts are duplicated. The logic blocks' physical I/O nodes and
  wires are left unaffected.
- **Parts per second** sets the pace of the duplicates (default 200, must
  be a positive number). Lower the rate if your own laptop lags.
- When the target is reached, every part is sized to 2048×2048×2048 and
  the status says Done.
- The tab is also shown outside Make a Server!, where it is disabled unless
  HD Admin answers with an Admin rank.

## Scripts tab

- **Loader preset** offers Infinite Yield, Dark Dex, Dex++, Cobalt Spy, Hydroxide,
  SimpleSpy, **Auto Prompt (VLib)** and **Custom URL**. Infinite Yield, Dark Dex and
  Dex++ run the standard `loadstring(game:HttpGet("https://..."))()` form; Cobalt and
  SimpleSpy download their official sources; Hydroxide uses its official multi-file
  loader. Dark Dex needs `cloneref`/`getgenv`, while Dex++ adds mobile input,
  saveinstance and decompiler fallbacks.
- **Auto Prompt (VLib)** runs inline (no loader URL): it fetches VLib and builds an
  "Auto Prompt" autofarm window that fires ProximityPrompts within a configurable
  range, with auto-fire, instant-hold, a once-only hold button, and delay/range
  sliders. It is the CalmLib original ported to VLib, with the loop tokens fixed so
  toggling off stops the running loop immediately.
- Paste any direct `https://` URL into **Loader URL** for a custom loader. The tab
  checks for `loadstring` and `game:HttpGet` first, compiles with `pcall`, runs the
  loader on a spawned task, and reports download/compile/runtime errors in the
  status line. **Copy loader code** copies the wrapper for sharing or inspection.
- These are third-party scripts with the executor's full permissions. Nothing
  runs until **Load script** is pressed, and the tab shows a warning before the
  controls. Cobalt's author notes that it may not work on Xeno/Solara; use another
  executor or a supported loader if it fails.
- The Scripts tab is available in Make a Server! and in other games. **Destroy GUI**
  closes the window; it does not stop a loader that is already running.

## Validate tab

- **Run validation** reports unconnected inputs per block and output signal ids emitted
  by more than one block, with the first dozen issues listed.
- **Focus next issue** cycles through the issues: the camera flies to the block and a
  temporary highlight marks it.

## Remote spy (standalone)

- `xeno_remote_spy.lua` is a separate Xeno-only script: execute it next to the
  interpreter and it lists every RemoteEvent, UnreliableRemoteEvent and
  RemoteFunction in the game with its full path and call counts.
- It records incoming `OnClientEvent` arguments, keeps the last call per remote
  plus a 20-call history shown in the detail pane, and offers search, All/In/Out
  filters, pause, clear, Copy call, Copy args and **Save dump** (writes
  `XenoRemoteSpy_dump.txt` to the executor workspace).
- Every row has a **▶** button that replays that remote with its last recorded
  arguments (`FireServer`, or `InvokeServer` for RemoteFunctions); the detail pane
  has the same **▶ Fire** button and the footer reports the result. Manually fired
  calls are logged as `out`, so you can still probe a remote by hand in
  incoming-only mode.
- Xeno v1.3.x has no `getrawmetatable`/`getnamecallmethod`, so outgoing
  `FireServer`/`InvokeServer` calls cannot be hooked from Luau; the footer says
  `incoming only` instead of pretending otherwise. The script does not overwrite
  `OnClientInvoke` and it prunes remotes that get destroyed.
- `getgenv().XenoRemoteSpy` exposes `remotes`, `order`, `log`, `dump()`, `record()`,
  `fire()`, `select()`, `refresh()` and `unload`; `getgenv().XenoRemoteSpy_Unload()`
  closes the window and removes the listeners.

## Users tab

- **All documented users** (second sub-tab) is cloud based and read-only.
  The whole list lives in one free [MantleDB](https://mantledb.sh) JSON entry
  (`https://mantledb.sh/v2/mas-code-interpreter-doc-6b1e4d9a/users`) marked
  `public_read`, so every copy of the script reads it without a key. The write
  key is not in the script: a copy cannot change the shared list. Only the
  owner's `node tools/publish-users.js` writes the entry; it merges the cloud
  copy and the relay history and reads the key from `MANTLEDB-KEY.txt`.
  **Refresh** reads the cloud copy and the relay history and saves the local
  `MAS_Code_Interpreter_documented_users.json` cache. If the cloud cannot be
  reached, the tab shows the local copy and says so in the status line.
  Records from the cloud, the relay and the cache are cleaned and capped:
  control characters removed, names and usernames up to 40 characters, place
  names up to 80, user ids, place ids and times checked, and only the newest
  400 users kept. **Settings -> List people using this script** off stops all
  cloud reads too.
- Lists the copies of this script that are running **right now**, not just in
  your server: you first, then the same server, then other servers with the
  place name next to them.
- A copy publishes one small heartbeat through the public
  [ntfy.sh](https://ntfy.sh) relay when it loads and every 90 seconds after; the
  tab reads the last four minutes back. A copy also sends a leave message when
  the script unloads or the player leaves, and same-server rows are checked
  against `Players`, so a player who left drops off quickly instead of waiting
  for the whole window. A copy that crashes still drops off when its heartbeat
  expires. No account and no server of our own is involved.
- Only **display name, username, user id, place id/name, server id and join
  code** are sent, plus the script version so you can see who is on an older
  build. **Settings -> List people using this script** turns the whole thing
  off: nothing is sent and nothing is read.
- Each user is a large stat card with the display name, `@username`, user id,
  version, age, and tiles for Place ID, Join code, Place and Server ID. **Join**
  teleports to the other server with `TeleportToPlaceInstance`. If the place is
  restricted or the teleport fails, the button says so; **Copy info** copies the
  place link, join link, server id and join code for those cases. Inside Make a
  Server! the **Join** button uses the server code instead: it fills the game's
  own code box and presses the game's Join button, so the game runs its own
  teleport and restricted servers can be joined too. If that lobby box is not
  found, the code is copied to the clipboard to paste in the game's Join box. A
  **Refresh** button polls the relay right away.
- The search box filters the cards by name, username, user id, place name or
  id, join code or server id as you type, and **Clear** empties it.
- Every card prints the server's **join code**, the four characters the game's
  lobby screen shows (for example `4C3P`), so two copies showing the same code are
  in the same server. The code belongs to the experience and Roblox never hands it
  to the client, so the tab reads it back off the lobby panel by itself: it keeps
  watching that panel (the four tiles or the four character label under a "code"
  heading) from load time until it shows a code, whether or not the panel is open,
  and adopts it with no input. There is no box to type a code in, so a copy cannot
  claim a code its lobby panel is not showing. A saved code only applies to the
  server it was read in, is dropped when you join a different one, and is replaced
  by whatever the panel shows if the two disagree.
- The window title shows the live count (for example "12 using") while the
  counter has people in it. The list re-reads the relay every 20 seconds on its
  own; Refresh polls it at once. The relay is public, so a flood of invented
  user ids is capped at 200 entries and cannot push the real rows out.
- The join code is a Make a Server! feature: in any other experience the tab
  shows only the list, and no code is read, sent or displayed.
- ntfy.sh allows 250 messages a day per visitor, which is about six hours of
  running at 90 seconds. After that the heartbeat pauses for ten minutes at a
  time ("relay daily limit") and the list keeps updating from everyone else.

## Players tab

- Lists every player in the server. It is available in Make a Server! and in
  other games. Each card shows the display name (with `(you)` for you), the
  `@username`, user id, account age in days, and live distance and health from
  your character.
- The rank badge comes from HD Admin's `RetrieveServerRanks` and
  `RetrieveRanksInfo` when the server runs HD Admin; the badge shows the rank
  name and number, for example `Admin  (5)`. Without HD Admin on the server the
  badge says `No rank`. Ranks are re-read every 15 seconds while the tab is
  open.
- **Teleport** moves your character next to that player's character. It fails
  with a message when you or the other player have no character, and does
  nothing when the row is you. **Copy info** copies the display name, `@username`
  and user id to the clipboard when the executor has `setclipboard`.
- The search box filters cards by name, username or user id as you type, and
  **Clear** empties it. **Refresh** re-reads the players and the ranks at once.
  The top line shows how many players are in the server, how many are ranked,
  and how many cards are showing.
- The list updates by itself while the tab is open: a new or leaving player
  rebuilds the cards, and distance and health refresh every second.

## Stats and Update Log

- **Stats** lists scanned blocks, rendered blocks, wire links and a per-opcode
  breakdown of the decoded blocks, plus the active render limits. **Refresh stats**
  rescans the workspace instead of only redrawing the last counts.
- **Update Log** prints the changelog embedded at the top of
  `mas-code-interpreter-latest.lua`. It also checks
  `https://pastebin.com/raw/Kj7ktJZE` once at startup and through the **Check for
  updates** button, compares the published number with the running `v6`, and
  reports up to date/update available. When a newer number is published, the
  window title becomes `MAS Code Interpreter v6 - vN available`; if the request or
  the executor HttpGet API is unavailable, the status line says so instead.
