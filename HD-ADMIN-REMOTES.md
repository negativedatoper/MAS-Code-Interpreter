# HD Admin remotes — verified map

Source of truth: `place 17341382599 Make a Server(1).rbxl` (297,071 bytes, 3,699 instances),
parsed at the binary level (INST/PRNT/PROP/SSTR chunks, zstd).

**Sections 1-11** are static: derived from that file alone, no live session.
**Sections 12-14** are live: verified against a running server via a sUNC executor. The two
agree exactly on counts (73 = 35 + 34 + 4), so the static parse is confirmed complete for the
`Signals` folder. Where they disagree, section 12 wins.

- Scripts are decompiled (`v_u_*` / `p_u_*` locals).
- Module 2 line 1 reads: `-- Saved by UniversalSynSaveInstance (Join to Copy Games)`.
- The dump is **client-side only**: there is no `onServerInvoke` anywhere in the place.

## 1. Location

```lua
v_u_8.client  = ReplicatedStorage:WaitForChild("HDAdminClient")   -- module 24
v_u_8.signals = v_u_8.client.Signals
```

Everything below lives under `ReplicatedStorage.HDAdminClient.Signals`.
Instance counts read from the binary: **35 RemoteFunction, 34 RemoteEvent, 4 BindableEvent**.

## 2. Payload convention (most important section)

**Remotes take positional arrays, not keyed tables.** The client dispatcher loops every
RemoteEvent and indexes the args array directly:

```lua
for _, v_u_3 in pairs(v_u_1.signals:GetChildren()) do
  if v_u_3:IsA("RemoteEvent") then
    v_u_3.OnClientEvent:Connect(function(p4)
      if v_u_3.Name == "Notice" or v_u_3.Name == "Error" then
        v_u_1:GetModule("Notices"):Notice(v_u_3.Name, p4[1], p4[2], p4[3])
      elseif v_u_3.Name == "ShowPage" then
        v_u_1:GetModule("GUIs"):ShowSpecificPage(p4[1], p4[2])
```

Exceptions — handlers that receive the **whole table** and read named fields:

| Remote | Handler | Fields seen |
|---|---|---|
| `Message` | `Messages:Message(p4)` | `Message`, `Title`, `Color`, `sourceType`, `userId` |
| `Hint` | `Messages:Hint(p4)` | same shape |
| `GlobalAnnouncement` | `Messages:GlobalAnnouncement(p4)` | `Title`, `Message`, `Color`, `DisplayFrom`, `SenderId`, `SenderName` |
| `ChangeMainVariable` | `v_u_1[p4[1]] = p4` | arbitrary key |

## 3. RemoteEvent signatures

| Remote | Args as indexed in the dispatcher |
|---|---|
| `Notice` / `Error` | `(1) type, (2) title, (3) message` — button data rides on the Notices module |
| `ShowPage` | `(1) page, (2) subpage` -> `ShowSpecificPage` |
| `ShowGamePage` | `(1) page, (2)?, (3) force` |
| `ShowPopup` | `(1) pageName, (2) data, (3) force` -> `setCurrentPopupPage` |
| `ShowBannedUser` | whole table -> `cf:ShowBannedUser(p4)` |
| `SystemMessage` | `(1) message` -> `ChatLocal:FireSystemMessage` |
| `SetCoreGuiEnabled` | `(1) CoreGuiType name, (2) bool` |
| `CreateLog` | `(1), (2)` -> `cf:CreateNewCommandMenu(p4[1], p4[2], 5)` |
| `ExecuteClientCommand` | `(1) playerName, (2) commandData, (3) commandName, (4) {UnFunction=bool}` |
| `ReplicationEffectClientCommand` | `(1) name, (2) args, (3) extra` |
| `ActivateClientCommand` | `(1) name, (2) {Speed=number}` (keyed here) |
| `DeactivateClientCommand` | `(1) name` |
| `IconNotify` | none |
| `ChangeMainVariable` | `(1) globalName`, whole table assigned |

`ExecuteClientCommand` does **not** ship the command module — the client resolves
`GetModule("ClientCommands")[p4[3]]` itself. Same for `ReplicationEffectClientCommand`.
That is deliberate: sending a module across the boundary would be remote code execution.

## 4. RemoteFunction signatures

| Remote | Call site / args |
|---|---|
| `Teleport` | `{ "AC", code }` (m13:85, m13:615, m15:94) or `{ "JC", code }` (m13:537) |
| `Rate` | `{ 1 }` / `{ -1 }` (m13:442, m13:446) |
| `Report` | `{ userId, category, reason }` (m13:757) |
| `ReplyToPrivateMessage` | `{ playerName, text }` (m1:693) |
| `ChangeSetting` | `{ "Theme", name }` (m8:81); `{ setting, value }` (m8:139, m8:155) |
| `GetLogs` | bare string `"chat"` (m14:1009) |
| `RemovePermRank` | `InvokeServer(v70)` (m6:339) |
| `RetrieveServerRanks` | `()` (m16:257) |
| `RetrieveBanland` | `()` (m16:336) |
| `RetrieveRanksInfo` | `()` (m16:35) |
| `SSConfigure` | `{ Mode="Set", Instance=<StringValue>, Position=n, SubPosition=?, Type=?, Value=... }` x61 |
| `SSGlobalSaves` / `SSMapSaves` | `{ Mode=Retrieve/Edit/Save/Load/Delete, Id, Name, Build }` |
| `SSGeneral` | `{ Mode, Value, ... }` — server name / description / icon / access |
| `SSTools` | `{ Mode=Retrieve/Edit/Add/Delete, Id, Property, Value, Tool }` |
| `SSLighting` | `{ Mode=Retrieve/Set, Property, Value }` |
| `SSStats` | `{ Mode=Retrieve/Edit/Create, Instance, Property, Value, Type }` |
| `SSTeams` | `{ Mode=Retrieve/Edit/Create/Delete, Instance, Property, Value }` |
| `RequestCommand` | `(commandString)` x7 (m1, m5, m6) |
| `GetPing` | x1 (m19) |
| `GetFriends` | `(LocalPlayer:GetFriendsOnline())` (m13:579) |
| `GetServers` | `()` (m13:269) |
| `CreateServer` | `()` (m13:851) |
| `UseBoostCredits` | `(v115)` (m13:650) |
| `RestoreDefaultSettings` | x1 (m8) |
| `RetrieveAlertData` / `RetrieveBroadcastData` / `RetrievePollData` | preview payload, followed by zero-arg `ExecuteAlert` / `ExecuteBroadcast` / `ExecutePoll` |

`GetLocalDate` is the one RemoteFunction with **`OnClientInvoke`** — server -> client:

```lua
function v_u_3.OnClientInvoke(p37)
  if v_u_3.Name == "GetLocalDate" then return os.date("*t", p37) end
end
```

## 5. Never invoked from this place

- `ClaimGift`, `OUI` — zero textual mentions in all 102 scripts.
- `RetrieveData` — called as `require(client.Modules.ClientCoreFunctions):RetrieveData()`, not through `signals`.
- **Corrected:** an earlier version of this file claimed "no client listens to 32 of the 34
  RemoteEvents". Live enumeration (section 12) shows 15 RemoteEvents were never documented at
  all — see section 13. Treat that table as the reference population.

## 6. Security notes

- **No `onServerInvoke` exists in the place.** Run as-is, every `InvokeServer` hangs forever.
  This dump is the client half only — do not treat it as a working server contract.
- `SSConfigure` ships `["Instance"] = v_u_187`, a **live StringValue instance**, whose `.Value` is
  JSON `[ObjectId, a, b]`. If the server reads that value instead of re-deriving it, a client
  rewrites the StringValue and configures anything it wants.
- `SSGlobalSaves` / `SSMapSaves` accept client-chosen `Build` arrays — unbounded object injection
  unless the server validates and re-parents on its own side.
- `Teleport` hands the client `p_u_20.AccessCode` (a reserved-server code) to send back.
- `ChangeMainVariable` does `v_u_1[p4[1]] = p4` — lets the server overwrite any client global,
  including `signals`, `client`, and `initialized`.
- `RankChanged` (section 12) is an unauthorised RemoteEvent. Since any client can fire it
  locally, rank-gated UI that trusts the event payload is bypassable. The server-side rank check
  on `RequestCommand` is **not** affected — that check never consults the client.
- **CORRECTION (section 15): `RetrieveServerRanks` does NOT hang.** It answers on a live server
  and returns every player's rank. The earlier "no `onServerInvoke`" claim was wrong.

## 7. Corrections to the earlier prose summary

An earlier write-up described these as keyed tables. They are positional; it also missed
five real call sites:

| Claim | Reality |
|---|---|
| `Teleport {action, value}` | `{ "AC", code }` / `{ "JC", code }` |
| `Rate {value}` | `{ 1 }` / `{ -1 }` |
| `ChangeSetting` unused | 3 call sites, module 8 |
| `RetrieveServerRanks` unused | `InvokeServer()` m16:257 |
| `RetrieveBanland` unused | `InvokeServer()` m16:336 |
| `RetrieveRanksInfo` unused | `InvokeServer()` m16:35 |
| `RemovePermRank` unused | `InvokeServer(v70)` m6:339 |
| `ExecuteClientCommand` sends module | sends `{UnFunction=...}` only; module resolved client-side |
| `GetLocalDate` absent | server -> client `OnClientInvoke` |

## 8. Module index (approximate, dump order)

| Index | Role |
|---|---|
| m1 | core / alerts / broadcasts / polls / PM replies |
| m2 | **signal dispatcher** (all 33 RemoteEvent names) |
| m4 | Messages (Message / Hint / GlobalAnnouncement) |
| m6 | perm ranks |
| m8 | theme + settings GUI (`ChangeSetting`) |
| m13 | main admin GUI: Teleport, Rate, Report, GetServers, CreateServer, UseBoostCredits |
| m14 | server-settings GUI: all `SS*` remotes (SSConfigure x61) |
| m15 | secondary teleport path |
| m16 | ranks / banland |
| m24 | bootstrap (`HDAdminMain`, `client`, `signals`) |

Indices follow dump order and will not survive a re-export.

## 9. Parsing notes for the .rbxl

```
header : "<roblox!" + u16 version + u32 classCount + u32 instanceCount + 8 reserved
chunk  : name(4) + u32 compLen + u32 uncompLen + u32 reserved + body   (header 16)
         compLen == 0 -> raw of length uncompLen, else zstd (28 b5 2f fd)
INST   : u32 classId + (u32 len + name) + u8 isService + u32 count + count x u32
PRNT   : u8 version + u32 count + count x (u32 child, u32 parent)
PROP   : u32 classId + (u32 len + propName) + u8 typeId + values (INST order)
         0x01 string = u32 len + bytes; 0x02 bool; 0x03 int32; 0x13 referent
SSTR   : length-prefixed strings (this file: 40, mostly mesh/CSG blobs, NOT scripts)
```

Script `.Source` is a plain string property in PROP, not an SSTR reference. Decoding PROP
`Source` per class yields all 102 scripts (91 ModuleScript, 10 LocalScript, 1 Script).
Referent values in INST/PRNT could not be validated for this file; Name props decoded
correctly because PROP order matches INST order regardless of referent values.

## 10. `ClassId` / `SignalId` / `ObjectId` — attribute-driven wiring

Three attribute names carry the dynamic wiring. All are read with `GetAttribute`, never
through `signals`; the only remote that writes them is `SSConfigure`.

| Attribute | Reader | Stored as | Effect |
|---|---|---|---|
| `ClassId` | module 22 `getClassIds` | JSON array (string) | binds a world GUI to a class id |
| `SignalId` | module 22 `configureTool` | string | arms a Tool's `RemoteEvent` |
| `ObjectId` | module 14 Configure panel | number | routes `SSConfigure` to a widget |

### `ClassId`

```lua
-- module 22
local function v_u_8(p3) -- name: getClassIds
  if p3 then
    local v_u_4 = p3:GetAttribute("ClassId")
    local ok, v7 = pcall(function() return v_u_2:JSONDecode(v_u_4) end)
    if ok and v7 then return v_u_2:JSONDecode(p3:GetAttribute("ClassId")) end
  end
  return {}
end
```

`configureGUI` reads it from the **parent BasePart** of a `SurfaceGui`/`BillboardGui`, then files
the GUI under every id in the array:

```lua
v_u_18 = v_u_8(p_u_17.Parent)
for _, v20 in pairs(v_u_18) do v_u_1.customGuis[v20] = p_u_17 end
p_u_17.Parent.AttributeChanged:Connect(v_u_21)   -- re-reads on every change
```

### `SignalId`

```lua
if v_u_12 and v_u_12:GetAttribute("SignalId") then   -- v_u_12 = tool.Handle
  p11.Activated:Connect(function()
    local target = <player under mouse, or nil>
    if v_u_12:FindFirstChild("RemoteEvent") then
      v_u_12.RemoteEvent:FireServer(target)
    end
  end)
end
```

### `ObjectId`

The Configure panel matches a template Frame to the payload carried by a `StringValue`:

```lua
local v190 = v_u_4:JSONDecode(v_u_187.Value)      -- v_u_187 is the StringValue
if v191:GetAttribute("ObjectId") == v190[1] then
```

so the wire format is `JSON [ObjectId, a, b]`, and `SSConfigure` writes back with:

```lua
{ Mode = "Set", Instance = <StringValue>, Position = 3, SubPosition = n,
  Property = "sI", Value = text }
```

`Property` uses compressed keys, not real property names:

| Setting | Property | Meaning |
|---|---|---|
| `SetSignalId` | `sI` | SignalId of the object |
| `SetImage` | `i` | image asset |
| `SetTextSize` | `tS` | text size |
| *(unnamed)* | `cR` | see m14:2263 |

### What is actually present in this dump

Decoded `AttributesSerialize` blobs (u32 count + name/type/value records): **24 attributes on 21 instances**.

```
Frame#279..#281  BoostAmount = 1/10/100, BoostOfferID = 1827488096/1828327709/1828327708
Frame#545..635   ObjectId    = 1,3,4,5,6,7,8,100,101,102,103,104,105,106,107,108,200,201
```

- `ClassId` — **0 instances**. The whole `getClassIds` / `customGuis` path is dormant here.
- `SignalId` — **0 instances**. `configureTool` never arms anything in this place.
- `ObjectId` — **18 Frames**, ids 1-8 for the core pages and 100-108 / 200-201 for the extras.
- `BoostAmount` / `BoostOfferID` are game monetisation, unrelated to HD Admin.

### Why this matters

`ClassId` and `SignalId` are read from **workspace objects the client can see**, and
`AttributeChanged` re-binds `customGuis` with no validation. A client that sets `ClassId` on a
part (or reparents a GUI) re-points which admin GUI answers to which class id. The server
must scope `customGuis` per player, not globally. Likewise `SignalId` decides whether a Tool
can `FireServer` on activation at all — client-set, so not a security gate.


## 11. Vacant id map (intervals)

The three attribute namespaces do not share a range, so vacancy is computed per namespace.

| Namespace | Type | Occupied | Vacant |
|---|---|---|---|
| `ClassId` | JSON array of numbers | 0 instances | 1-9999 (everything) |
| `SignalId` | string | 0 instances | n/a (not numeric) |
| `ObjectId` | number | 18 values | `2, 9-99, 109-199, 202-9999` |

### `ObjectId` gap intervals

Occupied, sorted:

```
1, 3, 4, 5, 6, 7, 8
100, 101, 102, 103, 104, 105, 106, 107, 108
200, 201
```

Vacant, interval form:

```
2
9-99
109-199
202-9999
```

### Allocation graph

`#` occupied, `.` vacant, one column per id:

```
  1-99     #.######...........................................................................................
100-199    #########...........................................................................................
200-299    ##..................................................................................................
300-999    (all 700 vacant)
1000-9999  (all 9000 vacant)
```

### Band structure

| Band | Occupied | Vacant |
|---|---|---|
| 1-99 | 1, 3-8 | 2, 9-99 |
| 100-199 | 100-108 | 109-199 |
| 200-299 | 200-201 | 202-299 |
| 300-999 | none | 300-999 |
| 1000-9999 | none | 1000-9999 |

### Reading

- The scheme is blocked by hundreds: 1xx for extra pages, 2xx for a second extras group.
- `2` is the only hole inside the low block — deleted or never authored, not a reserved slot.
- Everything above `201` is untouched, so any new `SSConfigure` target can take `202+` or a fresh
  band (`300+`) without colliding.
- `ClassId` is entirely vacant: no instance in the dump carries it, so module 22's
  `customGuis[classId]` table is never populated here. Any id in 1-9999 is free.

## 12. Live verification (runtime enumeration)

Confirmed against a running server by enumerating `HDAdminClient.Signals:GetChildren()` in a
live client (2026-12, full sUNC executor). This is the first evidence in this document that
comes from a real server rather than the static `.rbxl`.

### Counts reconcile exactly

| Class | Static dump | Live | Match |
|---|---|---|---|
| RemoteFunction | 35 | 35 | yes |
| RemoteEvent | 34 | 34 | yes |
| BindableEvent | 4 | 4 | yes |
| **Total** | **73** | **73** | **yes** |

No duplicate names. All 50 remotes cited in sections 3, 4 and 5 above exist live, including
`RequestCommand`, `SSConfigure`, `OUI` and `ClaimGift`. The binary parse was therefore complete
for the signals folder — the earlier "only 3 Source records" result was a bad scan of PROP, not
a defect in the file.

### Correction: the "32 unhandled RemoteEvents" claim was wrong

The old section 5 line ("no client listens to 32 of the 34 RemoteEvents by name") undercounted
the dispatcher. Sixteen RemoteEvents have **no handler documented at all** and are now listed in
section 13. Treat 34 as the true RemoteEvent population and that table as the reference.

### `RankChanged` is a live rank oracle (verified)

Earlier notes asserted admin rank was unknowable client-side. That is **false** for the
trigger path: `RankChanged` fires on the client and was confirmed working against a second
account (rank change on an alt was observed from the main client).

```lua
local s = game:GetService("ReplicatedStorage").HDAdminClient.Signals
s.RankChanged.OnClientEvent:Connect(function(...) print("RankChanged", ...) end)
```

Consequences:

- Rank **state** is still not queryable: `RetrieveServerRanks` has no `onServerInvoke` here and
  hangs. The oracle is passive — it reports changes as they happen, it does not answer "what am
  I now".
- Because it is a `RemoteEvent` with no authorisation, its payload is **client-forgeable** when
  fired locally. Anything that keys off `RankChanged` alone is spoofable. See section 6.
- It fires for *any* player's rank change, not only the local player, so a client sees other
  players' rank transitions too.

## 13. Undocumented remotes (live-only)

Present in a live server, absent from every table above. Handlers unverified — these are
names and classes only, not signatures.

### RemoteEvents (16)

| Remote | Notes / hypothesis |
|---|---|
| `ChangeStat` | stat replication, write path; pairs with `InsertStat` / `RemoveStat` |
| `InsertStat` | adds an entry to the client stat table |
| `RemoveStat` | removes an entry from the client stat table |
| `LockCamera` | server forces the camera; pairs with `SetCameraSubject` |
| `SetCameraSubject` | server retargets camera to a given instance (spectator primitive) |
| `Clear` | clears UI surfaces; distinct from `ClearNotices` |
| `ClearNotices` | dismisses active notices |
| `CreateAlert` | pushes an alert menu; pairs with `RetrieveAlertData` / `ExecuteAlert` |
| `CreateMenu` | pushes a menu onto the navigation stack |
| `CreatePollMenu` | pushes a poll menu; pairs with `RetrievePollData` / `ExecutePoll` |
| `CreateBanMenu` | pushes a ban menu; pairs with `RetrieveBanland` |
| `CreateCommandMenu` | pushes a command menu; distinct from `CreateLog` |
| `RankChanged` | **verified** rank-change oracle, see section 12 |
| `ReplicateEffect` | effect replication; distinct from `ReplicationEffectClientCommand` |
| `Return` | pops the menu stack pushed by `CreateMenu` |
| `ShowWarning` | warning surface; distinct from `Error` |

### BindableEvents (4)

Client-local, never cross the network, so not a spoofing surface:

| Event | Notes |
|---|---|
| `Initialized` | local bootstrap signal, fired once the client module tree is up |
| `EndDisco` | internal effect teardown |
| `PlayerChatted` | local chat pipeline, pre-command-parse |
| `PlayerChattedIgnoreCommands` | same pipeline, commands excluded |

`PlayerChatted` / `PlayerChattedIgnoreCommands` being **bindable** means the chat -> command
parse happens locally before anything reaches `RequestCommand`. That is consistent with the
client-side prefix construction in section 14.

## 14. `;` command format as observed in the client

Reconstructed from the seven `RequestCommand:InvokeServer` call sites plus the live command
panel. The payload is a flat **string**, not a table.

```lua
client.pdata.Prefix .. commandName .. client.pdata.SplitKey .. args
```

- `Prefix` is the admin prefix (`";"` by default) and `SplitKey` the argument separator.
- Toggle form bypasses `Prefix` and uses a `!` family: `"!" .. name` to enable,
  `"!Un" .. name` to disable.
- Examples read out of the client: `Prefix .. "directBan" .. SplitKey .. ...`,
  `"!Un" .. name`, `Prefix .. "talk" .. SplitKey .. text`.

Aliases are resolved server-side, so the client may send either form. Known aliases include
`;sh` (server hint), `;h` (hint), `;dh` (direct hint), `;m` / `;sm` / `;dm` (messages),
`;cmds` (commands).

### Rank IDs

Two public wiki pages disagree. The `Commands` page matches the stock HD Admin enum and is the
one to trust:

| Rank | ID |
|---|---|
| Player / NonAdmin | 0 |
| VIP | 1 |
| Mod | 2 |
| Admin | 4 |
| Head Admin | 6 |
| Owner | 10 |
| Overseer | 11 |

The `MaS_Commands` page lists Mod 3 / Admin 5 / HeadAdmin 7 — inconsistent with its own
"unknown why there are no ranks 3, 5, 7" trivia on the other page. Do not use those.

## 15. Live server probe — decompiled source + live responses

Obtained by driving a sUNC-class executor through `roblox-executor-mcp` (Streamable HTTP on
`http://localhost:16384/mcp`). This section supersedes every "hypothesis" above.

### The MCP gateway (how this was done)

```
GET  http://localhost:16384/api/overview   -> 200 "MCP Server Running"
POST http://localhost:16384/mcp            -> Streamable HTTP, no auth token
init -> mcp-session-id header -> tools/call
```

17 tools including `execute`, `get-data-by-code`, `get-script-content`, `script-grep`,
`remote-spy`, `decompile` (via `get-data-by-code`). The dashboard port **is** the MCP port.
A previously-tried `scriptblox.exe --mcp-stdio` is a no-op stub (exit 0, 2.2 s, no output);
`mcp-runtime.json` on port 57929 is a separate token-gated surface and is not needed.

Executor file API quirk: `writefile` rejects absolute paths —
`"path must be relative to the workspace"`. Use `writefile("dir/file.lua", src)`, which lands
in `%LOCALAPPDATA%\ScriptBlox\workspace\`.

### Rank IDs — RESOLVED from the server, not the wiki

`RetrieveRanksInfo:InvokeServer()` returns the authoritative table:

| RankId | Name |
|---|---|
| 0 | Player |
| 1 | VIP |
| **3** | **Mod** |
| **5** | **Admin** |
| **7** | **Head Admin** |
| 10 | Server Owner |
| 11 | Overseers |
| 12 | Developer |

So the **`MaS_Commands` page was right and the `Commands` page was wrong.** Section 14's table
(stock HD Admin 2/4/6) does not apply to this fork. The trivia note "unknown why there are no
ranks 3, 5, 7" is itself wrong — 3, 5 and 7 all exist.

### `RetrieveServerRanks` works — the rank oracle is real

```lua
ReplicatedStorage.HDAdminClient.Signals.RetrieveServerRanks:InvokeServer()
-- -> { { Player=<Player>, RankId=10, RankType=4 } }
```

Returns one entry per player with a rank, namespaced by `Player` (a Player instance, not a
string), `RankId` and `RankType`. Live result on the probe server: one entry,
`memsets RankId=10 RankType=4`.

**The `RankId` seen belongs to the server-side account, not the client executing the code.**
The probe client was `p0rtant`; the returned entry was `memsets`. The server keys rank by its
own view of the session, so a self-elevated client does not appear here.

### `RetrieveRanksInfo` also works

Returns `{ Ranks, PermRanks, Permissions }` — the full rank ladder plus the permission model:

```
assets, specificusers, owner, friends, groups,
gamepasses, vipserverowner, vipserverplayer, freeadmin
```

`owner=true`, `groups={34246535=<table>}` (the game's creator group), `specificusers={7=...}`.
This is what `GUIs_PageAdmin:CreateRanks` consumes.

### `RequestCommand` — accepts, does not error, returns nil

```
;sh hi      -> ok (nil)
;ping       -> ok (nil)
;commands   -> ok (nil)
;god me     -> ok (nil)
;btools me  -> ok (nil)
;shutdown   -> ok (nil)
```

Every command returns `nil` and raises no error. `nil` means "accepted quietly", which is also
what a silent rank rejection looks like from the client. **Do not infer success from the
absence of an error.** Verify by observing a side effect (a hint rendered, a tool granted).

### `HDAdminMain` is not reachable by name

`_G.HDAdminMain` is `nil` from an injected script, and `getgenv() ~= _G`. The client module
chain is loaded into a different environment, so `pdata.Prefix` / `pdata.SplitKey` cannot be
read this way. Drive commands through `Signals.RequestCommand:InvokeServer(";"..cmd)` instead.

### Full decompiled module set

Saved to `_scratch/hdadmin/` (23 files, 488,968 bytes):

| Module | Bytes |
|---|---|
| ClientCoreFunctions | 167,174 |
| ClientCommands | 140,989 |
| CmdBar | 53,767 |
| GUIs_GameGUI | 27,472 |
| shared_SharedCoreFunctions | 17,246 |
| GUIs_PageAdmin | 10,804 |
| GUIs_PageCommands | 10,339 |
| GUIs | 10,138 |
| shared_MainFramework | 7,270 |
| GUIs_PageSettings | 6,223 |
| ClientNetwork | 5,782 |
| Messages | 4,960 |
| Notices | 4,825 |
| shared_CoreNotices | 4,673 |
| InputHandler | 4,381 |
| SignalsLocal | 3,277 |
| FlyCommand | 2,698 |
| GUIs_PageCredits | 2,349 |
| ChatLocal | 1,450 |
| GUIs_ScreenAdapter | 1,391 |
| GUIs_TopbarIcon | 404 |
| GUIs_TopbarIcon2 | 754 |
| shared_Events | 602 |

`decompile` is available and returns full source for every `ModuleScript` (the `Source`
property is empty; the modules are bytecode-only at runtime).

## 16. Section 13 resolved — real handlers from `ClientNetwork`

`Modules/ClientNetwork` is the whole RemoteEvent dispatcher (156 lines, decompiled). Every
section-13 "hypothesis" is now readable. Payloads are **positional** unless noted.

| Remote | Handler (verbatim) | Payload |
|---|---|---|
| `ChangeStat` | `HDAdminMain.pdata[p[1]] = p[2]` | `(key, value)` |
| `InsertStat` | `table.insert(HDAdminMain.pdata[p[1]], p[2])` | `(key, value)` |
| `RemoveStat` | iterate `pdata[p[1]]`, `table.remove` on `tostring(v)==tostring(p[2])` | `(key, value)` |
| `ClearNotices` | `GetModule("Notices"):ClearNotices()` | none |
| `Return` | `HDAdminMain.teleportService:Teleport(game.PlaceId)` | none — **rejoins the place** |
| `SetCameraSubject` | `GetModule("cf"):SetCameraSubject(p)` | whole table |
| `LockCamera` | `GetModule("cf"):LockCamera(p)` | whole table |
| `Clear` | `GetModule("Messages"):ClearMessageContainer()` | none |
| `ShowWarning` | `GetModule("cf"):ShowWarning(p)` | whole table |
| `CreateLog` | `cf:CreateNewCommandMenu(p[1], p[2], 5)` | `(name, data)` |
| `CreateAlert` | `cf:CreateNewCommandMenu("alert", p, 8, true)` | whole table, template 8 |
| `CreateBanMenu` | `cf:CreateNewCommandMenu("banMenu", p, 6)` | whole table, template 6 |
| `CreatePollMenu` | `cf:CreateNewCommandMenu("pollMenu", p, 9)` | whole table, template 9 |
| `CreateCommandMenu` | `cf:CreateNewCommandMenu(p[1], p[2], p[3])` | `(name, data, templateId)` |
| `CreateMenu` | `cf:CreateNewCommandMenu(p.MenuName, p.Data, p.TemplateId)` | **keyed table** |
| `RankChanged` | `cf:RankChangedUpdater()` | **no payload used** |

### `RankChanged` carries nothing

```lua
elseif child.Name == "RankChanged" then
    HDAdminMain:GetModule("cf"):RankChangedUpdater()
```

It takes no arguments and ignores whatever is sent. `RankChangedUpdater` then calls
`PageAbout:UpdateRankName()`, `GUIs:DisplayPagesAccordingToRank(true)` and
`PageCommands:CreateCommands()`. Those re-read rank **from data the server already pushed**.
So `RankChanged` is a *refresh trigger*, not a rank payload — observing it tells you that a
rank changed, never to what value. Section 12's "passive oracle" framing stands, but the
mechanism is a re-render, not a value carry.

### Other confirmed handler details

- `Notice` / `Error`: `Notices:Notice(name, p[1], p[2], p[3])` — positional `(type, title, message)`.
- `ShowBannedUser`: only calls `cf:ShowBannedUser(p)` `if type(p)=="table"`.
- `ChangeMainVariable`: `HDAdminMain[p[1]] = p` — still the most dangerous handler; `p[1]`
  arbitrarily selects the global, and the **whole args table** is written to it.
- `ExecuteClientCommand`: `p[4].UnFunction and "UnFunction" or "Function"` — unguarded index
  on `p[4]`; a payload without a 4th element errors the handler.
- `GetLocalDate` is the only `OnClientInvoke`, returning `os.date("*t", p)`.

### Note on firing remotes from a client

`Signals.Hint:FireServer{...}` and `Signals.Notice:FireServer(...)` fire without error, but the
message/hint containers did not populate on the probe server. `OnClientEvent` handlers exist and
are connected (`ClientNetwork` lines 30-33); the lack of visible output most likely means the
Home/inner containers had not been instantiated yet, not that the dispatch path is broken.
Re-test after opening the admin GUI once.

## 17. Command channel: verified refusal (NOT rank-bypassable)

The single most important correction in this document.

Setup: `LocalPlayer = p0rtant` (UserId 7582175129). Server roster contained **two** players —
`p0rtant(7582175129)` and `memsets(11415755678)`. `RetrieveServerRanks` returned exactly one
entry: `memsets RankId=10 RankType=4`.

So the only ranked account is **a different player in the same server**, not the caller.

### Measured behaviour

| Command sent | Observable target | Before | After | Server response |
|---|---|---|---|---|
| `;speed me 100` | `Humanoid.WalkSpeed` | 16 | **16** | pushed `Error` |
| `;god me` | `Humanoid.MaxHealth` | 100 | **100** | (no change) |
| `;btools me` | `Backpack` contents | 0 items | **0 items** | (no change) |
| `;shutdown` | — | — | — | returns `nil` |

A control write (`hum.WalkSpeed = 42`) confirmed the probe detects changes, so the flat readings
are real, not a broken measurement. A hook on all 34 RemoteEvents captured the server pushing
`Error` in response to the command.

### Conclusion

`RequestCommand` **reaches the server and the server refuses it.** A well-formed command string
is not a granted command. There is no payload to forge: the rank check uses the sender's
identity from the connection and never consults client-sent data.

- `;` commands work **only** if the sending account holds the rank.
- `p0rtant` holds none here, so every command is refused while `memsets` (Owner) is present.
- Read-only `SS*` retrieves are **not** gated — `SSLighting` returned 34 live properties and
  `SSGeneral` returned the server name, so the server half is genuinely responsive.

### Read surface that works without rank (verified shapes)

| Remote | Args | Returns |
|---|---|---|
| `SSGeneral` | `{Mode="Retrieve"}` | `serverName, serverDescription, serverBanner, serverIcon, serverAccess, serverColor, serverCategory, serverOutlineColor` |
| `SSLighting` | `{Mode="Retrieve"}` | 34 Lighting properties |
| `SSTools` | `{Mode="Retrieve"}` | map `toolId -> { Name, Category, Id, CanBeDropped, TextureId }` |
| `SSGlobalSaves` | `{Mode="Retrieve"}` | map `saveId -> { Id, Name, Access }` |
| `SSMapSaves` | `{Mode="Retrieve"}` | map (1 entry) |
| `RetrieveRanksInfo` | `()` | `{ Ranks[8], PermRanks, Permissions[9] }` |
| `RetrieveServerRanks` | `()` | `{ { Player=<Player>, RankId, RankType } }` |

Rank-gated (returned `nil`): `SSStats`, `SSTeams`.
