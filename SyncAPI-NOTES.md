# SyncAPI notes — Building Tools

Live probe on the Make a Server! place (client `memsets`), 2026-12-26.

## Location

- Path: `Workspace.memsets["Building Tools"].SyncAPI`.
- The same Tool also sits in `Players.LocalPlayer.Character["Building Tools"]`.
- Tool version `3.1.0`, `Loaded = true`, tool mode `"Tool"`.

## Structure

`SyncAPI` is a `BindableFunction` with 3 children:

| Child | Class | Role |
|---|---|---|
| `SyncModule` | ModuleScript | Holds the action table and all logic |
| `LocalEndpoint` | LocalScript | Sets `SyncAPI.OnInvoke` |
| `ServerEndpoint` | RemoteFunction | Server side entry point |

### Call flow

`LocalEndpoint`:

```lua
function parent.OnInvoke(...)
    if not RunService:IsServer() then
        return serverEndpoint:InvokeServer(...)
    end
    local SyncModule2 = require(parent:WaitForChild("SyncModule"))
    return SyncModule2.PerformAction(game.Players.LocalPlayer, ...)
end
```

So on the client, `SyncAPI:Invoke(actionName, ...)` goes to `ServerEndpoint:InvokeServer(actionName, ...)`.

`ServerEndpoint` has no client-readable source. It is the server RemoteFunction.

### What `SyncModule` returns

```lua
return {
    Options = Options, -- { DisallowLocked = false }
    PerformAction = function(p, p2, ...)
        local action = Actions[p2]
        if not action then return end
        if ToolMode == "Tool" then
            assert(Player and p == Player, "Permission denied for client")
        end
        return action(...)
    end
}
```

`Actions` is a local table inside the module and is not exported. Actions are looked up by name.

## Calling from the client

```lua
local api = game.Players.LocalPlayer.Character["Building Tools"].SyncAPI
local ok = api:Invoke("IsHttpServiceEnabled") -- returned true in the live probe
```

## Actions

| Action | Arguments |
|---|---|
| `RecolorHandle1` | `brickColor` |
| `Clone1` | `items, parent` |
| `CreatePart1` | `partType, cframe, parent` |
| `CreateGroup1` | `"Folder"` or `"Model", parent, items` |
| `Ungroup1` | `list` |
| `SetParent1` | `items, parent` (one Instance or a table `{[item] = parent}`) |
| `SetName1` | `items, name` |
| `Remove1` | `items` |
| `UndoRemove1` | `items` |
| `SyncMove1` | `items` — each `{Part = part, CFrame = cf}` or `{Model = model, Pivot = pivot}` |
| `SyncResize1` | `items` — each `{Part = part, Size = size}` |
| `SyncRotate1` | `items` — each `{Part = part, CFrame = cf}` or `{Model = model, Pivot = pivot}` |
| `SyncColor1` | `items` — each `{Part = part, Color = color, UnionColoring = bool}` |
| `SyncAppearance1` | `items` — each `{Part = part, Material = ..., MaterialVariant = ..., Transparency = ..., Reflectance = ..., TopSurface = ..., BottomSurface = ..., LeftSurface = ..., RightSurface = ..., FrontSurface = ..., BackSurface = ...}` |
| `CreateLights1` | `items` — each `{Part = part, LightType = "SurfaceLight" / "PointLight" / "SpotLight"}` |
| `SyncLighting1` | `items` — each `{Part = part, LightType = ..., ...}` |
| `CreateWelds` | `items, basePart` |
| `RemoveWelds` | `items` |
| `UndoRemovedWelds` | `items` |
| `IsHttpServiceEnabled` | none — returns boolean |
| `ExtractMeshFromAsset` | `assetId` (number) |
| `ExtractImageFromDecal` | `decalId` |
| `SetMouseLockEnabled` | `enabled` (boolean) |
| `SetLocked` | `items, locked` (boolean or table `{[item] = bool}`) |

`CreatePart1` part types: `"Normal"`, `"Truss"`, `"Wedge"`, `"Corner"`, `"Cylinder"`, `"Ball"`, `"Seat"`, `"Vehicle Seat"`.

## Server-side guards

- `PerformAction` rejects a call if the player argument does not match the Tool owner (tool mode).
- Every changing action first checks:
  - `Security.IsItemAllowed(item, Player)` via `CanModifyItems`.
  - `Security.IsLocationAllowed(parent, Player)` where a parent is given.
  - `Security.ArePartsViolatingAreas(parts, Player, ...)` with `Security.GetPermissions` where relevant.
- `Options.DisallowLocked` blocks locked parts when `true`. It is `false` now.
- Some actions also check `LastParents` / `CreatedInstances`, so undo works only on items this module touched.

## Live probe results

- `SyncAPI:Invoke("IsHttpServiceEnabled")` -> `true`.
- `require(SyncAPI.SyncModule).Options` -> `{ DisallowLocked = false }`.
- `SyncAPI` children and classes as listed above.
- `ServerEndpoint` is a `RemoteFunction`; `RunService:IsServer()` is `false` on the client.

## Tooling

- Local MCP helper: `_scratch/rmcp.mjs`. Usage: `node rmcp.mjs <tool> '<json args>'`, or `node rmcp.mjs --list`.
- Roblox MCP server runs at `http://127.0.0.1:16384/mcp`.
