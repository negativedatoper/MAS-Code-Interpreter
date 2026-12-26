-- Xeno Remote Spy v3
-- Standalone remote logger built for Xeno. Lists every RemoteEvent /
-- UnreliableRemoteEvent / RemoteFunction in the game, records incoming
-- OnClientEvent traffic, and captures outgoing FireServer / InvokeServer
-- calls when the executor exposes namecall hooks. Xeno 1.3.x does not, so
-- there it runs in incoming-only mode and says so in the footer.
--
-- Usage: execute this file, then watch remotes in the window. Rows keep a
-- path, call counts, the last arguments and a short call history; select a
-- row to copy a ready-to-run FireServer/InvokeServer snippet or save a dump.
--
-- Everything is exposed on getgenv().XenoRemoteSpy and the window can be
-- closed with getgenv().XenoRemoteSpy_Unload().

local SPY_VERSION = "3"

local previousUnload = getgenv().XenoRemoteSpy_Unload
if type(previousUnload) == "function" then
    pcall(previousUnload)
end

local guiParent = (type(gethui) == "function" and gethui())
    or game:GetService("CoreGui")
local oldGui = guiParent:FindFirstChild("XenoRemoteSpy")
if oldGui then
    oldGui:Destroy()
end

local CONFIG = {
    maxLog = 400,
    maxArgsText = 3000,
    maxSerializedItems = 40,
    maxSerializeDepth = 4,
}

local paused = false
local filterMode = "all"
local selectedPath = nil
local remoteOrder = {}
local remotes = {}
local callLog = {}
local connections = {}
local attached = {}
local hookErrors = {}
local namecallRestore = nil
local statusNote, statusNoteUntil = "", 0

local frame, header, body, listScroll, listLayout, detailPath, detailMeta,
    detailArgs, detailHistory, statusLabel, searchBox, pauseButton, filterButtons,
    copyCallButton, copyArgsButton, saveButton, fireButton
local historyText
local rowByPath = {}
local refreshList

----------------------------------------------------------------
-- formatting helpers
----------------------------------------------------------------

local function isRemote(value)
    return typeof(value) == "Instance"
        and (value:IsA("RemoteEvent") or value:IsA("UnreliableRemoteEvent")
            or value:IsA("RemoteFunction"))
end

local function remoteKind(value)
    if value:IsA("RemoteFunction") then
        return "RemoteFunction"
    elseif value:IsA("UnreliableRemoteEvent") then
        return "UnreliableRemoteEvent"
    elseif value:IsA("RemoteEvent") then
        return "RemoteEvent"
    end
    return "Instance"
end

local function referencePath(instance)
    if instance == game then
        return "game"
    end
    local parts = {}
    local node = instance
    while node and node ~= game do
        local name = node.Name
        if name:match("^[%a_][%w_]*$") then
            table.insert(parts, 1, "." .. name)
        else
            table.insert(parts, 1, string.format("[%q]", name))
        end
        node = node.Parent
    end
    if not node then
        return string.format("nil --[[ detached %s ]]", instance.Name)
    end
    return "game" .. table.concat(parts)
end

local function numberText(value)
    if value == math.floor(value) and math.abs(value) < 1e15 then
        return string.format("%d", value)
    end
    return string.format("%.14g", value)
end

local function serialize(value, depth, seen)
    local kind = typeof(value)
    if kind == "nil" then
        return "nil"
    elseif kind == "boolean" then
        return tostring(value)
    elseif kind == "number" then
        return numberText(value)
    elseif kind == "string" then
        return string.format("%q", value)
    elseif kind == "Instance" then
        return referencePath(value)
    elseif kind == "Vector3" then
        return string.format("Vector3.new(%s, %s, %s)",
            numberText(value.X), numberText(value.Y), numberText(value.Z))
    elseif kind == "Vector2" then
        return string.format("Vector2.new(%s, %s)",
            numberText(value.X), numberText(value.Y))
    elseif kind == "CFrame" then
        local x, y, z = value:GetComponents()
        return string.format("CFrame.new(%s, %s, %s)",
            numberText(x), numberText(y), numberText(z))
    elseif kind == "Color3" then
        return string.format("Color3.fromRGB(%d, %d, %d)",
            math.floor(value.R * 255 + 0.5),
            math.floor(value.G * 255 + 0.5),
            math.floor(value.B * 255 + 0.5))
    elseif kind == "UDim2" then
        return string.format("UDim2.new(%s, %s, %s, %s)",
            numberText(value.X.Scale), numberText(value.X.Offset),
            numberText(value.Y.Scale), numberText(value.Y.Offset))
    elseif kind == "UDim" then
        return string.format("UDim.new(%s, %s)",
            numberText(value.Scale), numberText(value.Offset))
    elseif kind == "EnumItem" then
        return string.format("Enum.%s.%s", value.EnumType.Name, value.Name)
    elseif kind == "BrickColor" then
        return string.format("BrickColor.new(%q)", value.Name)
    elseif kind == "Ray" then
        return string.format("Ray.new(%s, %s)",
            serialize(value.Origin, depth, seen), serialize(value.Direction, depth, seen))
    elseif kind == "table" then
        if depth >= CONFIG.maxSerializeDepth then
            return "{...}"
        end
        seen = seen or {}
        if seen[value] then
            return "{...}"
        end
        seen[value] = true
        local count = 0
        local length = #value
        local array = length > 0
        if array then
            for index = 1, length do
                if value[index] == nil then
                    array = false
                    break
                end
            end
        end
        local pieces = {}
        if array then
            for index = 1, math.min(length, CONFIG.maxSerializedItems) do
                pieces[#pieces + 1] = serialize(value[index], depth + 1, seen)
            end
            if length > CONFIG.maxSerializedItems then
                pieces[#pieces + 1] = "..."
            end
            seen[value] = nil
            return "{" .. table.concat(pieces, ", ") .. "}"
        end
        for key, item in pairs(value) do
            count += 1
            if count > CONFIG.maxSerializedItems then
                pieces[#pieces + 1] = "..."
                break
            end
            local keyText = (typeof(key) == "string" and key:match("^[%a_][%w_]*$"))
                and key or "[" .. serialize(key, depth + 1, seen) .. "]"
            pieces[#pieces + 1] = keyText .. " = " .. serialize(item, depth + 1, seen)
        end
        seen[value] = nil
        return "{" .. table.concat(pieces, ", ") .. "}"
    end
    return tostring(value)
end

local function describeArgs(args)
    local pieces = {}
    for index = 1, args.n do
        pieces[#pieces + 1] = serialize(args[index], 0, nil)
    end
    local text = table.concat(pieces, ", ")
    if #text > CONFIG.maxArgsText then
        text = text:sub(1, CONFIG.maxArgsText) .. " ...(truncated)"
    end
    return text
end

local function clockText(stamp)
    return os.date("%H:%M:%S", math.floor(stamp))
end

----------------------------------------------------------------
-- recording
----------------------------------------------------------------

local function getEntry(remote)
    local path = referencePath(remote)
    local entry = remotes[path]
    if not entry then
        entry = {
            path = path,
            name = remote.Name,
            className = remoteKind(remote),
            count = 0,
            incoming = 0,
            outgoing = 0,
            lastMethod = "?",
            lastDirection = "?",
            lastTime = 0,
            lastArgs = "",
            lastRaw = nil,
            lastRawCount = 0,
            history = {},
            instance = remote,
        }
        remotes[path] = entry
        table.insert(remoteOrder, path)
        table.sort(remoteOrder)
    end
    entry.name = remote.Name
    entry.className = remoteKind(remote)
    entry.path = path
    return entry
end

local function pruneStale()
    for index = #remoteOrder, 1, -1 do
        local path = remoteOrder[index]
        local entry = remotes[path]
        if entry and not entry.instance:IsDescendantOf(game) then
            table.remove(remoteOrder, index)
            remotes[path] = nil
            if selectedPath == path then
                selectedPath = nil
            end
        end
    end
end

local function record(remote, method, direction, ...)
    if paused or not isRemote(remote) then
        return
    end
    local args = table.pack(...)
    local argsText = describeArgs(args)
    local entry = getEntry(remote)
    entry.count += 1
    entry.lastMethod = method
    entry.lastDirection = direction
    entry.lastTime = tick()
    entry.lastArgs = argsText
    entry.lastRaw = args
    entry.lastRawCount = args.n
    entry.history[#entry.history + 1] = {
        time = entry.lastTime,
        direction = direction,
        method = method,
        args = argsText,
    }
    while #entry.history > 20 do
        table.remove(entry.history, 1)
    end
    if direction == "in" then
        entry.incoming += 1
    else
        entry.outgoing += 1
    end
    local logEntry = {
        path = entry.path,
        name = entry.name,
        className = entry.className,
        method = method,
        direction = direction,
        argsText = argsText,
        time = entry.lastTime,
    }
    table.insert(callLog, 1, logEntry)
    while #callLog > CONFIG.maxLog do
        table.remove(callLog)
    end
    if selectedPath == entry.path and detailArgs then
        detailArgs.Text = argsText
        if detailHistory and historyText then
            detailHistory.Text = historyText(entry)
        end
        detailMeta.Text = string.format("%s | %s | in %d / out %d | %s",
            entry.className, entry.path, entry.incoming, entry.outgoing,
            clockText(entry.lastTime))
    end
    local row = rowByPath and rowByPath[entry.path]
    if row then
        row.count.Text = tostring(entry.count)
    end
    return entry
end

local function attachIncoming(remote)
    if attached[remote] or not isRemote(remote) or remote:IsA("RemoteFunction") then
        return
    end
    attached[remote] = true
    local ok, connection = pcall(function()
        return remote.OnClientEvent:Connect(function(...)
            record(remote, "OnClientEvent", "in", ...)
        end)
    end)
    if ok then
        table.insert(connections, connection)
    else
        hookErrors[#hookErrors + 1] = "listen " .. tostring(remote.Name)
    end
end

local function scanRemotes()
    local roots = {
        game:GetService("ReplicatedStorage"),
        game:GetService("ReplicatedFirst"),
        game:GetService("StarterGui"),
        game:GetService("StarterPack"),
        game:GetService("StarterPlayer"),
        game:GetService("Workspace"),
        game:GetService("Players"),
    }
    for _, root in ipairs(roots) do
        for _, descendant in ipairs(root:GetDescendants()) do
            if isRemote(descendant) then
                getEntry(descendant)
                attachIncoming(descendant)
            end
        end
    end
end

local function installNamecallHook()
    if type(getrawmetatable) ~= "function"
        or type(setreadonly) ~= "function"
        or type(getnamecallmethod) ~= "function" then
        return false, "this build has no namecall hooks"
    end
    local ok, failure = pcall(function()
        local metatable = getrawmetatable(game)
        local oldNamecall = metatable.__namecall
        setreadonly(metatable, false)
        metatable.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            if (method == "FireServer" or method == "InvokeServer") and isRemote(self) then
                record(self, method, "out", ...)
            end
            return oldNamecall(self, ...)
        end)
        setreadonly(metatable, true)
        namecallRestore = function()
            pcall(function()
                setreadonly(metatable, false)
                metatable.__namecall = oldNamecall
                setreadonly(metatable, true)
            end)
        end
    end)
    if not ok then
        hookErrors[#hookErrors + 1] = tostring(failure)
        return false, tostring(failure)
    end
    return true, "namecall"
end

scanRemotes()

local hooked, hookMode = installNamecallHook()
if hooked then
    hookMode = "namecall"
else
    hookMode = "incoming only"
end

local remotesAddedConnection = game.DescendantAdded:Connect(function(descendant)
    if isRemote(descendant) then
        getEntry(descendant)
        attachIncoming(descendant)
        if frame then
            task.defer(function()
                if refreshList then
                    refreshList()
                end
            end)
        end
    end
end)

----------------------------------------------------------------
-- dump
----------------------------------------------------------------

local function buildDump()
    local lines = {
        "-- Xeno Remote Spy v" .. SPY_VERSION,
        "-- " .. os.date("%Y-%m-%d %H:%M:%S"),
        "-- mode: " .. hookMode,
        string.format("-- remotes: %d, calls: %d", #remoteOrder, #callLog),
        "",
    }
    for _, path in ipairs(remoteOrder) do
        local entry = remotes[path]
        lines[#lines + 1] = string.format("%s (%s)", entry.path, entry.className)
        lines[#lines + 1] = string.format("  calls: %d (in %d / out %d)",
            entry.count, entry.incoming, entry.outgoing)
        if entry.count > 0 then
            lines[#lines + 1] = string.format("  last: %s %s at %s",
                entry.lastDirection, entry.lastMethod, clockText(entry.lastTime))
            lines[#lines + 1] = "  args: " .. entry.lastArgs
        end
        lines[#lines + 1] = ""
    end
    lines[#lines + 1] = "recent calls"
    for index = 1, math.min(#callLog, 80) do
        local item = callLog[index]
        lines[#lines + 1] = string.format("[%s] %s %s:%s(%s)",
            clockText(item.time), item.direction, item.path, item.method,
            item.argsText)
    end
    return table.concat(lines, "\n")
end

----------------------------------------------------------------
-- UI
----------------------------------------------------------------

local BG = Color3.fromRGB(22, 22, 25)
local PANEL = Color3.fromRGB(30, 30, 34)
local ROW = Color3.fromRGB(37, 37, 42)
local ROW_HOVER = Color3.fromRGB(46, 46, 52)
local ACCENT = Color3.fromRGB(255, 145, 30)
local TEXT = Color3.fromRGB(235, 235, 240)
local MUTED = Color3.fromRGB(150, 150, 160)

local function make(class, props, parent)
    local instance = Instance.new(class)
    for key, value in pairs(props or {}) do
        instance[key] = value
    end
    if parent then
        instance.Parent = parent
    end
    return instance
end

local function corner(parent, radius)
    make("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, parent)
end

local screenGui = make("ScreenGui", {
    Name = "XenoRemoteSpy",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
    DisplayOrder = 90,
}, guiParent)

frame = make("Frame", {
    Name = "Window",
    BackgroundColor3 = BG,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(120, 100),
    Size = UDim2.fromOffset(760, 470),
}, screenGui)
corner(frame, 10)
make("UIStroke", { Color = Color3.fromRGB(60, 60, 68), Thickness = 1 }, frame)

header = make("Frame", {
    Name = "Header",
    BackgroundColor3 = PANEL,
    BorderSizePixel = 0,
    Size = UDim2.new(1, 0, 0, 38),
}, frame)
corner(header, 10)

local title = make("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(14, 0),
    Size = UDim2.new(0, 260, 1, 0),
    Font = Enum.Font.GothamBold,
    Text = "Remote Spy v" .. SPY_VERSION,
    TextColor3 = TEXT,
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local modeBadge = make("TextLabel", {
    BackgroundColor3 = ACCENT,
    BackgroundTransparency = 0.78,
    Position = UDim2.fromOffset(238, 10),
    Size = UDim2.fromOffset(120, 18),
    Font = Enum.Font.GothamMedium,
    Text = hookMode,
    TextColor3 = ACCENT,
    TextSize = 11,
}, header)
corner(modeBadge, 4)

local closeButton = make("TextButton", {
    BackgroundTransparency = 1,
    Position = UDim2.new(1, -34, 0, 4),
    Size = UDim2.fromOffset(30, 30),
    Font = Enum.Font.GothamBold,
    Text = "X",
    TextColor3 = MUTED,
    TextSize = 16,
}, header)

local minimizeButton = make("TextButton", {
    BackgroundTransparency = 1,
    Position = UDim2.new(1, -66, 0, 4),
    Size = UDim2.fromOffset(30, 30),
    Font = Enum.Font.GothamBold,
    Text = "-",
    TextColor3 = MUTED,
    TextSize = 18,
}, header)

body = make("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(0, 38),
    Size = UDim2.new(1, 0, 1, -38),
}, frame)

local toolbar = make("Frame", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, 0, 0, 34),
}, body)

searchBox = make("TextBox", {
    BackgroundColor3 = ROW,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(10, 4),
    Size = UDim2.new(0, 250, 0, 26),
    Font = Enum.Font.Gotham,
    PlaceholderText = "Search remote or path",
    PlaceholderColor3 = MUTED,
    Text = "",
    TextColor3 = TEXT,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    ClearTextOnFocus = false,
}, toolbar)
corner(searchBox, 5)
make("UIPadding", { PaddingLeft = UDim.new(0, 8) }, searchBox)

local function toolbarButton(text, width, x)
    local button = make("TextButton", {
        BackgroundColor3 = ROW,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(x, 4),
        Size = UDim2.fromOffset(width, 26),
        Font = Enum.Font.GothamMedium,
        Text = text,
        TextColor3 = TEXT,
        TextSize = 11,
    }, toolbar)
    corner(button, 5)
    return button
end

pauseButton = toolbarButton("Pause", 62, 272)
local allButton = toolbarButton("All", 44, 340)
local inButton = toolbarButton("In", 40, 388)
local outButton = toolbarButton("Out", 44, 432)
local clearButton = toolbarButton("Clear", 54, 482)
saveButton = toolbarButton("Save dump", 82, 540)
filterButtons = { all = allButton, ["in"] = inButton, out = outButton }

local function paintFilters()
    for mode, button in pairs(filterButtons) do
        if mode == filterMode then
            button.BackgroundColor3 = ACCENT
            button.TextColor3 = Color3.fromRGB(30, 20, 8)
        else
            button.BackgroundColor3 = ROW
            button.TextColor3 = TEXT
        end
    end
end
paintFilters()

listScroll = make("ScrollingFrame", {
    Name = "List",
    BackgroundColor3 = PANEL,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(10, 42),
    Size = UDim2.new(0, 320, 1, -78),
    CanvasSize = UDim2.new(),
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = Color3.fromRGB(80, 80, 88),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, body)
corner(listScroll, 6)
make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, listScroll)
listLayout = make("UIListLayout", {
    Padding = UDim.new(0, 3),
    SortOrder = Enum.SortOrder.LayoutOrder,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
}, listScroll)

local detail = make("Frame", {
    BackgroundColor3 = PANEL,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(338, 42),
    Size = UDim2.new(1, -348, 1, -78),
}, body)
corner(detail, 6)

detailPath = make("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(12, 8),
    Size = UDim2.new(1, -24, 0, 32),
    Font = Enum.Font.GothamMedium,
    Text = "Select a remote",
    TextColor3 = TEXT,
    TextSize = 12,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
}, detail)

detailMeta = make("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(12, 40),
    Size = UDim2.new(1, -24, 0, 16),
    Font = Enum.Font.Gotham,
    Text = "",
    TextColor3 = MUTED,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
}, detail)

detailArgs = make("TextBox", {
    BackgroundColor3 = BG,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(12, 62),
    Size = UDim2.new(1, -24, 1, -164),
    Font = Enum.Font.Code,
    ClearTextOnFocus = false,
    MultiLine = true,
    Text = "",
    TextColor3 = Color3.fromRGB(210, 210, 215),
    TextSize = 11,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
}, detail)
corner(detailArgs, 5)
make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, detailArgs)

detailHistory = make("TextLabel", {
    Name = "DetailHistory",
    BackgroundColor3 = BG,
    BorderSizePixel = 0,
    Position = UDim2.new(0, 12, 1, -98),
    Size = UDim2.new(1, -24, 0, 54),
    Font = Enum.Font.Code,
    Text = "",
    TextColor3 = Color3.fromRGB(150, 158, 160),
    TextSize = 9,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
}, detail)
corner(detailHistory, 5)
make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, detailHistory)

historyText = function(entry)
    if not entry or #entry.history == 0 then
        return "No calls recorded for this remote yet."
    end
    local lines = {}
    local first = math.max(1, #entry.history - 6)
    for index = first, #entry.history do
        local call = entry.history[index]
        local arrow = call.direction == "in" and "IN " or "OUT"
        local line = string.format("%s %s %s(%s)", clockText(call.time), arrow, call.method, call.args)
        if #line > 120 then
            line = line:sub(1, 117) .. "..."
        end
        lines[#lines + 1] = line
    end
    return table.concat(lines, "\n")
end

copyCallButton = make("TextButton", {
    BackgroundColor3 = ROW,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -300, 1, -40),
    Size = UDim2.fromOffset(88, 28),
    Font = Enum.Font.GothamMedium,
    Text = "Copy call",
    TextColor3 = TEXT,
    TextSize = 11,
}, detail)
corner(copyCallButton, 5)

copyArgsButton = make("TextButton", {
    BackgroundColor3 = ROW,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -206, 1, -40),
    Size = UDim2.fromOffset(88, 28),
    Font = Enum.Font.GothamMedium,
    Text = "Copy args",
    TextColor3 = TEXT,
    TextSize = 11,
}, detail)
corner(copyArgsButton, 5)

saveButton.Parent = detail
saveButton.Position = UDim2.new(1, -112, 1, -40)
saveButton.Size = UDim2.fromOffset(96, 28)

statusLabel = make("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 12, 1, -22),
    Size = UDim2.new(1, -24, 0, 16),
    Font = Enum.Font.Gotham,
    Text = "",
    TextColor3 = MUTED,
    TextSize = 10,
    TextTruncate = Enum.TextTruncate.AtEnd,
    TextXAlignment = Enum.TextXAlignment.Left,
}, body)

local function setStatus(text)
    statusNote = text
    statusNoteUntil = os.clock() + 3
    if statusLabel then
        statusLabel.Text = text
    end
end

fireButton = make("TextButton", {
    BackgroundColor3 = ACCENT,
    BorderSizePixel = 0,
    Position = UDim2.new(0, 12, 1, -40),
    Size = UDim2.fromOffset(76, 28),
    AutoButtonColor = false,
    Font = Enum.Font.GothamBold,
    Text = "\u{25B6} Fire",
    TextColor3 = Color3.fromRGB(8, 12, 14),
    TextSize = 11,
}, detail)
corner(fireButton, 5)

----------------------------------------------------------------
-- list behaviour
----------------------------------------------------------------

local function matchesFilter(entry)
    if filterMode == "in" and entry.incoming == 0 then
        return false
    end
    if filterMode == "out" and entry.outgoing == 0 then
        return false
    end
    return true
end

local function matchesSearch(entry, needle)
    if needle == "" then
        return true
    end
    local haystack = (entry.path .. " " .. entry.className):lower()
    return haystack:find(needle, 1, true) ~= nil
end

local fireRemote

local function selectRemote(path)
    selectedPath = path
    local entry = remotes[path]
    if not entry then
        detailPath.Text = "Select a remote"
        detailMeta.Text = ""
        detailArgs.Text = ""
        if detailHistory then
            detailHistory.Text = ""
        end
        return
    end
    detailPath.Text = entry.path
    detailMeta.Text = string.format("%s | in %d / out %d | %s",
        entry.className, entry.incoming, entry.outgoing,
        entry.count > 0 and (entry.lastDirection .. " " .. entry.lastMethod .. " at " .. clockText(entry.lastTime)) or "no calls yet")
    detailArgs.Text = entry.lastArgs
    if detailHistory then
        detailHistory.Text = historyText(entry)
    end
    for pathKey, row in pairs(rowByPath) do
        row.button.BackgroundColor3 = pathKey == path and ROW_HOVER or ROW
    end
end

refreshList = function()
    pruneStale()
    for _, child in ipairs(listScroll:GetChildren()) do
        if child:IsA("TextButton") or child:IsA("TextLabel") then
            child:Destroy()
        end
    end
    rowByPath = {}
    local needle = searchBox.Text:lower()
    local shown = 0
    for _, path in ipairs(remoteOrder) do
        local entry = remotes[path]
        if matchesFilter(entry) and matchesSearch(entry, needle) then
            shown += 1
            local row = make("TextButton", {
                BackgroundColor3 = path == selectedPath and ROW_HOVER or ROW,
                BorderSizePixel = 0,
                Size = UDim2.new(1, -10, 0, 40),
                AutoButtonColor = false,
                Text = "",
                LayoutOrder = shown,
            }, listScroll)
            corner(row, 5)
            local name = make("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(8, 4),
                Size = UDim2.new(1, -78, 0, 16),
                Font = Enum.Font.GothamMedium,
                Text = entry.name,
                TextColor3 = TEXT,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            local sub = make("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(8, 20),
                Size = UDim2.new(1, -78, 0, 14),
                Font = Enum.Font.Gotham,
                Text = entry.className .. "  " .. entry.path:gsub("^game%.?", ""),
                TextColor3 = MUTED,
                TextSize = 9,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)
            local count = make("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(1, -64, 0, 4),
                Size = UDim2.fromOffset(30, 16),
                Font = Enum.Font.GothamBold,
                Text = tostring(entry.count),
                TextColor3 = entry.count > 0 and ACCENT or MUTED,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Right,
            }, row)
            local rowFire = make("TextButton", {
                BackgroundColor3 = Color3.fromRGB(28, 35, 33),
                BorderSizePixel = 0,
                Position = UDim2.new(1, -26, 0, 11),
                Size = UDim2.fromOffset(18, 18),
                AutoButtonColor = false,
                Font = Enum.Font.GothamBold,
                Text = "\u{25B6}",
                TextColor3 = ACCENT,
                TextSize = 10,
            }, row)
            corner(rowFire, 4)
            rowFire.Activated:Connect(function()
                selectRemote(path)
                if fireRemote then
                    fireRemote(entry)
                end
            end)
            row.MouseEnter:Connect(function()
                if selectedPath ~= path then
                    row.BackgroundColor3 = ROW_HOVER
                end
            end)
            row.MouseLeave:Connect(function()
                if selectedPath ~= path then
                    row.BackgroundColor3 = ROW
                end
            end)
            row.Activated:Connect(function()
                selectRemote(path)
            end)
            rowByPath[path] = { button = row, count = count }
        end
    end
    if shown == 0 then
        local emptyText = "No remotes match"
        if filterMode == "out" then
            emptyText = "No outgoing calls yet - press \u{25B6} on a remote to send one"
        elseif filterMode == "in" then
            emptyText = "No incoming calls yet"
        end
        local empty = make("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -10, 0, 40),
            Font = Enum.Font.Gotham,
            Text = emptyText,
            TextColor3 = MUTED,
            TextSize = 11,
            TextWrapped = true,
        }, listScroll)
    end
end

refreshList()

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    refreshList()
end)

for mode, button in pairs(filterButtons) do
    button.Activated:Connect(function()
        filterMode = mode
        paintFilters()
        refreshList()
    end)
end

pauseButton.Activated:Connect(function()
    paused = not paused
    pauseButton.Text = paused and "Resume" or "Pause"
    pauseButton.TextColor3 = paused and ACCENT or TEXT
end)

clearButton.Activated:Connect(function()
    callLog = {}
    for _, entry in pairs(remotes) do
        entry.count = 0
        entry.incoming = 0
        entry.outgoing = 0
        entry.lastArgs = ""
        entry.lastRaw = nil
        entry.lastRawCount = 0
        entry.history = {}
        entry.lastMethod = "?"
        entry.lastDirection = "?"
        entry.lastTime = 0
    end
    detailArgs.Text = ""
    if selectedPath and remotes[selectedPath] then
        selectRemote(selectedPath)
    end
    refreshList()
end)

local function copyText(text)
    if type(setclipboard) == "function" then
        pcall(setclipboard, text)
        return true
    end
    return false
end

local function selectedEntry()
    return selectedPath and remotes[selectedPath] or nil
end

fireRemote = function(entry)
    if not entry then
        setStatus("Select a remote first")
        return
    end
    local remote = entry.instance
    if not remote or not remote:IsDescendantOf(game) then
        setStatus("Remote no longer exists")
        return
    end
    local raw = entry.lastRaw
    local count = raw and (entry.lastRawCount or raw.n or #raw) or 0
    local isFunction = remote:IsA("RemoteFunction")
    local method = isFunction and "InvokeServer" or "FireServer"
    setStatus(string.format("Firing %s with %d args...", entry.name, count))
    task.spawn(function()
        if isFunction then
            local ok, result = pcall(function()
                return remote:InvokeServer(table.unpack(raw or {}, 1, count))
            end)
            if ok then
                if result ~= nil then
                    record(remote, method, "out", result)
                else
                    record(remote, method, "out")
                end
                setStatus("InvokeServer ok: " .. describeArgs(table.pack(result)):sub(1, 140))
            else
                setStatus("InvokeServer failed: " .. tostring(result):sub(1, 140))
            end
        else
            local ok, err = pcall(function()
                remote:FireServer(table.unpack(raw or {}, 1, count))
            end)
            if ok then
                record(remote, method, "out", table.unpack(raw or {}, 1, count))
                setStatus(string.format("Fired %s with %d args", entry.name, count))
            else
                setStatus("FireServer failed: " .. tostring(err):sub(1, 140))
            end
        end
    end)
end

fireButton.Activated:Connect(function()
    fireRemote(selectedEntry())
end)

copyCallButton.Activated:Connect(function()
    local entry = selectedEntry()
    if not entry then
        return
    end
    local method = entry.lastMethod == "InvokeServer" and "InvokeServer" or "FireServer"
    local snippet = string.format("local remote = %s\nremote:%s(%s)",
        entry.path, method, entry.lastArgs == "" and "" or entry.lastArgs)
    if copyText(snippet) then
        statusLabel.Text = "Copied " .. entry.path .. " call"
    end
end)

copyArgsButton.Activated:Connect(function()
    local entry = selectedEntry()
    if entry and copyText(entry.lastArgs) then
        statusLabel.Text = "Copied arguments for " .. entry.path
    end
end)

saveButton.Activated:Connect(function()
    local text = buildDump()
    if type(writefile) == "function" then
        local path = "XenoRemoteSpy_dump.txt"
        local ok = pcall(writefile, path, text)
        if ok then
            copyText(text)
            statusLabel.Text = "Saved " .. path .. " and copied to clipboard"
            return
        end
    end
    if copyText(text) then
        statusLabel.Text = "Copied dump to clipboard"
    end
end)

closeButton.Activated:Connect(function()
    local unload = getgenv().XenoRemoteSpy_Unload
    if type(unload) == "function" then
        unload()
    end
end)

local minimized = false
minimizeButton.Activated:Connect(function()
    minimized = not minimized
    body.Visible = not minimized
    frame.Size = minimized and UDim2.fromOffset(760, 38) or UDim2.fromOffset(760, 470)
end)

-- dragging
local dragging, dragStart, dragOrigin
header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        dragOrigin = frame.Position
    end
end)
local dragConnection = game:GetService("UserInputService").InputChanged:Connect(function(input)
    if not dragging or input.UserInputType ~= Enum.UserInputType.MouseMovement then
        return
    end
    local delta = input.Position - dragStart
    frame.Position = UDim2.new(
        dragOrigin.X.Scale, dragOrigin.X.Offset + delta.X,
        dragOrigin.Y.Scale, dragOrigin.Y.Offset + delta.Y)
end)
game:GetService("UserInputService").InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

----------------------------------------------------------------
-- status pulse and unload
----------------------------------------------------------------

task.spawn(function()
    while frame and frame.Parent do
        pruneStale()
        local total = 0
        for _, entry in pairs(remotes) do
            total += entry.count
        end
        if statusNote ~= "" and statusNoteUntil > os.clock() then
            statusLabel.Text = statusNote
        else
            statusNote = ""
            statusLabel.Text = string.format("%d remotes | %d calls | %s",
                #remoteOrder, total, hookMode)
        end
        task.wait(0.5)
    end
end)

local function unloadSpy()
    for _, connection in ipairs(connections) do
        pcall(function() connection:Disconnect() end)
    end
    connections = {}
    pcall(function() remotesAddedConnection:Disconnect() end)
    if dragConnection then
        pcall(function() dragConnection:Disconnect() end)
    end
    if namecallRestore then
        namecallRestore()
        namecallRestore = nil
    end
    if screenGui then
        screenGui:Destroy()
        screenGui = nil
    end
    if getgenv().XenoRemoteSpy_Unload == unloadSpy then
        getgenv().XenoRemoteSpy_Unload = nil
    end
end

getgenv().XenoRemoteSpy_Unload = unloadSpy
getgenv().XenoRemoteSpy = {
    version = SPY_VERSION,
    hookMode = hookMode,
    hookErrors = hookErrors,
    remotes = remotes,
    order = remoteOrder,
    log = callLog,
    dump = buildDump,
    record = record,
    fire = fireRemote,
    select = selectRemote,
    refresh = refreshList,
    unload = unloadSpy,
}

if not hooked then
    statusLabel.Text = "Incoming-only mode: " .. tostring(hookErrors[1] or hookMode)
end
