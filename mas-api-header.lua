-- MAS Code Interpreter API header
-- Paste this whole file into any Roblox executor.
-- It installs the MAS APIs as globals (and on getgenv) with no GUI and no
-- interpreter needed. Read-only data helpers use the HD Admin remotes and
-- the public ntfy presence relay directly.

do
    local Players = game:GetService("Players")
    local HttpService = game:GetService("HttpService")
    local VERSION = "9"
    local UNIVERSE_ID = 5933739102
    local ROOT_PLACE_ID = 17341382599
    local IS_MAS = game.GameId == UNIVERSE_ID or game.PlaceId == ROOT_PLACE_ID
    local PRESENCE_TOPIC = "https://ntfy.sh/mas-code-interpreter-users-6b1e4d9a"
    local PRESENCE_WINDOW = 240
    local PRESENCE_MAX_ENTRIES = 200
    local INSTALLER = "MAS API header v" .. VERSION
    local env = (type(getgenv) == "function" and getgenv()) or _G

    local function hdInvoke(name, ...)
        local client = game:GetService("ReplicatedStorage"):FindFirstChild("HDAdminClient")
        local signals = client and client:FindFirstChild("Signals")
        if not signals then
            return nil, "HDAdminClient not loaded"
        end
        local remote = signals:FindFirstChild(name)
        if not remote then
            return nil, "missing remote: " .. tostring(name)
        end
        local ok, result = pcall(function(...)
            return remote:InvokeServer(...)
        end, ...)
        if not ok then
            return nil, tostring(result)
        end
        return result, nil
    end

    local function jsonEncode(value)
        local ok, encoded = pcall(function()
            return HttpService:JSONEncode(value)
        end)
        if ok then
            return encoded
        end
        return nil, tostring(encoded)
    end

    local function rankLabel(rankId, ladder)
        if ladder and ladder[rankId] then
            return ladder[rankId]
        end
        return "Rank " .. tostring(rankId)
    end

    local function readServerRanks()
        local ranks, err = hdInvoke("RetrieveServerRanks")
        if type(ranks) ~= "table" then
            return nil, tostring(err or "no data")
        end
        return ranks, nil
    end

    local function readRankLadder()
        local names = {}
        local info = hdInvoke("RetrieveRanksInfo")
        if type(info) == "table" and type(info.Ranks) == "table" then
            for _, pair in ipairs(info.Ranks) do
                if type(pair) == "table" then
                    local id = tonumber(pair[1])
                    if id then
                        names[id] = tostring(pair[2])
                    end
                end
            end
        end
        return names
    end

    local function adminRankId()
        local info = hdInvoke("RetrieveRanksInfo")
        if type(info) == "table" and type(info.Ranks) == "table" then
            for _, pair in ipairs(info.Ranks) do
                if type(pair) == "table" and string.lower(tostring(pair[2])) == "admin" then
                    local id = tonumber(pair[1])
                    if id then
                        return id
                    end
                end
            end
        end
        return 5
    end

    local function normalizeJoinCode(value)
        if type(value) ~= "string" then
            return ""
        end
        local cleaned = string.upper(value)
        cleaned = string.gsub(cleaned, "[^%u%d]", "")
        if #cleaned > 4 then
            cleaned = string.sub(cleaned, 1, 4)
        end
        return cleaned
    end

    local function isJoinCode(value)
        return type(value) == "string"
            and string.match(value, "^[%u%d][%u%d][%u%d][%u%d]$") ~= nil
            and string.match(value, "%u") ~= nil
    end

    -- The interpreter stores the lobby code in its settings file; read it back
    -- when the file API exists and the saved job matches this server.
    local function getJoinCode()
        if not IS_MAS then
            return ""
        end
        if type(readfile) ~= "function" or type(isfile) ~= "function" then
            return ""
        end
        local existsOk, exists = pcall(isfile, "MAS_Code_Interpreter_settings.json")
        if not existsOk or not exists then
            return ""
        end
        local ok, raw = pcall(readfile, "MAS_Code_Interpreter_settings.json")
        if not ok or type(raw) ~= "string" then
            return ""
        end
        local decodedOk, data = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        if not decodedOk or type(data) ~= "table" then
            return ""
        end
        local code = normalizeJoinCode(data.joinCode)
        if isJoinCode(code) and data.joinCodeJob == (game.JobId or "") then
            return code
        end
        return ""
    end

    local function getRank(playerName)
        local me = Players.LocalPlayer
        local wanted = playerName ~= nil and tostring(playerName) or (me and me.Name or "")
        local ranks, err = readServerRanks()
        if not ranks then
            return nil, err
        end
        local ladder = readRankLadder()
        local list = {}
        local found = nil
        for _, entry in ipairs(ranks) do
            local player = entry.Player
            local isInstance = typeof(player) == "Instance"
            local name = isInstance and player.Name or tostring(player)
            local rankId = tonumber(entry.RankId) or 0
            local item = {
                name = name,
                displayName = isInstance and player.DisplayName or name,
                userId = isInstance and player.UserId or nil,
                rankId = rankId,
                rankName = rankLabel(rankId, ladder),
                ranked = rankId > 0,
            }
            list[#list + 1] = item
            if string.lower(name) == string.lower(wanted) then
                found = item
            end
        end
        if not found then
            found = {
                name = wanted,
                displayName = (me and playerName == nil) and me.DisplayName or wanted,
                userId = (me and playerName == nil) and me.UserId or nil,
                rankId = 0,
                rankName = rankLabel(0, ladder),
                ranked = false,
            }
        end
        if playerName ~= nil then
            return found
        end
        return found, { player = found, players = list, ladder = ladder }
    end

    local function getRankJson(playerName)
        local first, second = getRank(playerName)
        if first == nil then
            return nil, second
        end
        return jsonEncode(playerName ~= nil and first or second)
    end

    local function isRanked(playerName)
        local rank = getRank(playerName)
        return rank ~= nil and rank.ranked == true
    end

    local function isAdmin(playerName)
        local rank = getRank(playerName)
        if rank == nil then
            return false
        end
        return rank.rankId >= adminRankId()
    end

    local function isMAS()
        return IS_MAS == true
    end

    local function getVersion()
        return VERSION
    end

    local function getPlaceInfo()
        return {
            placeId = game.PlaceId,
            gameId = game.GameId,
            jobId = game.JobId or "",
            isMAS = IS_MAS == true,
            version = VERSION,
            players = #Players:GetPlayers(),
            maxPlayers = Players.MaxPlayers,
            joinCode = getJoinCode(),
        }
    end

    local function getPlayers()
        local ranks = readServerRanks() or {}
        local ladder = readRankLadder()
        local byName = {}
        for _, entry in ipairs(ranks) do
            local player = entry.Player
            local name = typeof(player) == "Instance" and player.Name or tostring(player)
            byName[string.lower(name)] = entry
        end
        local me = Players.LocalPlayer
        local list = {}
        for _, player in ipairs(Players:GetPlayers()) do
            local entry = byName[string.lower(player.Name)]
            local rankId = entry and (tonumber(entry.RankId) or 0) or 0
            list[#list + 1] = {
                name = player.Name,
                displayName = player.DisplayName,
                userId = player.UserId,
                localPlayer = player == me,
                rankId = rankId,
                rankName = rankLabel(rankId, ladder),
                ranked = rankId > 0,
            }
        end
        return list
    end

    local function presenceGet(url)
        if type(request) == "function" then
            local ok, res = pcall(request, { Url = url, Method = "GET" })
            if ok and type(res) == "table" then
                return res
            end
        end
        if type(http_request) == "function" then
            local ok, res = pcall(http_request, { Url = url, Method = "GET" })
            if ok and type(res) == "table" then
                return res
            end
        end
        local ok, body = pcall(function()
            return game:HttpGet(url)
        end)
        if ok and type(body) == "string" and body ~= "" then
            return { StatusCode = 200, Body = body }
        end
        return nil
    end

    local function getPresence()
        local url = PRESENCE_TOPIC .. "/json?poll=1&since=" .. tostring(PRESENCE_WINDOW) .. "s"
        local res = presenceGet(url)
        if type(res) ~= "table" or tonumber(res.StatusCode) ~= 200 then
            return {}
        end
        local now = os.time()
        local me = Players.LocalPlayer
        local latest = {}
        local accepted = 0
        for line in tostring(res.Body or ""):gmatch("[^\\r\\n]+") do
            local lineOk, event = pcall(HttpService.JSONDecode, HttpService, line)
            if lineOk and type(event) == "table" and (event.event == nil or event.event == "message") then
                local entryOk, data = pcall(HttpService.JSONDecode, HttpService, tostring(event.message or ""))
                local userId = entryOk and type(data) == "table" and tonumber(data.u) or nil
                if userId then
                    local stamp = tonumber(event.time) or tonumber(data.t) or now
                    if stamp >= now - PRESENCE_WINDOW and stamp <= now + 120 then
                        local previous = latest[userId]
                        if not previous and accepted >= PRESENCE_MAX_ENTRIES then
                            -- cap reached
                        elseif not previous or previous.time <= stamp then
                            if not previous then
                                accepted = accepted + 1
                            end
                            if data.x == true or data.x == 1 or data.x == "1" then
                                latest[userId] = { time = stamp, leaving = true }
                            else
                                local code = normalizeJoinCode(data.c)
                                latest[userId] = {
                                    user = userId,
                                    joinCode = isJoinCode(code) and code or "",
                                    name = tostring(data.n or data.a or ("user " .. tostring(userId))),
                                    userName = tostring(data.a or ""),
                                    place = tonumber(data.p) or 0,
                                    placeName = tostring(data.g or ""),
                                    job = tostring(data.j or ""),
                                    version = tostring(data.v or ""),
                                    time = stamp,
                                }
                            end
                        end
                    end
                end
            end
        end
        local selfJob = game.JobId or ""
        local rows = {}
        for _, entry in pairs(latest) do
            if not entry.leaving and now - entry.time <= PRESENCE_WINDOW then
                local inServer = selfJob ~= "" and entry.job == selfJob and entry.place == game.PlaceId
                if not inServer or entry.user == (me and me.UserId) or Players:GetPlayerByUserId(entry.user) ~= nil then
                    rows[#rows + 1] = {
                        name = entry.name,
                        userName = entry.userName,
                        userId = entry.user,
                        placeId = entry.place,
                        placeName = entry.placeName,
                        inServer = inServer,
                        self = me ~= nil and entry.user == me.UserId,
                        joinCode = entry.joinCode,
                        version = entry.version,
                    }
                end
            end
        end
        table.sort(rows, function(a, b)
            if a.self ~= b.self then
                return a.self
            end
            if a.inServer ~= b.inServer then
                return a.inServer
            end
            return tostring(a.name) < tostring(b.name)
        end)
        return rows
    end

    local function normalizeServerCommand(text)
        if type(text) ~= "string" then
            return nil
        end
        local command = string.match(text, "^%s*(.-)%s*$")
        if command == "" then
            return nil
        end
        local first = string.sub(command, 1, 1)
        if first == ";" or first == "!" or first == ":" then
            return command
        end
        return ";" .. command
    end

    local function getLocalRank()
        local me = Players.LocalPlayer
        if not me then
            return nil, nil, "no LocalPlayer"
        end
        local ranks, err = hdInvoke("RetrieveServerRanks")
        if type(ranks) ~= "table" then
            return nil, nil, "rank read failed: " .. tostring(err or "no data")
        end
        for _, entry in ipairs(ranks) do
            local player = entry.Player
            local name = typeof(player) == "Instance" and player.Name or tostring(player)
            if player == me or name == me.Name then
                local rankId = tonumber(entry.RankId)
                if rankId and rankId > 0 then
                    return rankId, entry.RankType
                end
                return nil, nil, "rank " .. tostring(entry.RankId)
            end
        end
        return nil, nil, "not ranked"
    end

    local function ExecuteCommand(text)
        local command = normalizeServerCommand(text)
        if not command then
            return false, "Type a command first."
        end
        local rankId, _, rankReason = getLocalRank()
        if not rankId then
            return false, "Not sent: you do not have the rank to run commands here (" .. tostring(rankReason) .. ")."
        end
        local _, err = hdInvoke("RequestCommand", command)
        if err then
            return false, "Command failed: " .. tostring(err)
        end
        return true, "Sent " .. command .. ". HD Admin does not confirm it; it only runs if your rank allows it."
    end

    -- Event hooks: each takes a callback, returns a stop function, and gives
    -- one table. The Json twin gives the same fields as a JSON string.
    local function addEventApis(installed)
        local function playerFields(player)
            return {
                plr = player.Name,
                displayName = player.DisplayName,
                userId = player.UserId,
            }
        end
        local function payload(eventName, player, extra)
            local data = playerFields(player)
            data.event = eventName
            for key, value in pairs(extra or {}) do
                data[key] = value
            end
            return data
        end
        local function plain(value)
            local out = {}
            for key, item in pairs(value) do
                local kind = type(item)
                if kind == "string" or kind == "number" or kind == "boolean" then
                    out[key] = item
                end
            end
            return out
        end
        local function listen(name, jsonName, wire)
            local function make(jsonMode)
                return function(fn)
                    if type(fn) ~= "function" then
                        return function() end
                    end
                    local stopped = false
                    local connections = {}
                    local function emit(data)
                        if stopped then
                            return
                        end
                        if jsonMode then
                            local text = jsonEncode(plain(data))
                            if text then
                                pcall(fn, text)
                            end
                        else
                            pcall(fn, data)
                        end
                    end
                    for _, connection in ipairs(wire(emit) or {}) do
                        connections[#connections + 1] = connection
                    end
                    return function()
                        if stopped then
                            return
                        end
                        stopped = true
                        for _, connection in ipairs(connections) do
                            pcall(function()
                                connection:Disconnect()
                            end)
                        end
                        table.clear(connections)
                    end
                end
            end
            installed[name] = make(false)
            installed[jsonName] = make(true)
        end
        listen("onJoin", "onJoinJson", function(emit)
            return { Players.PlayerAdded:Connect(function(player)
                emit(payload("join", player))
            end) }
        end)
        listen("onLeave", "onLeaveJson", function(emit)
            return { Players.PlayerRemoving:Connect(function(player)
                emit(payload("leave", player))
            end) }
        end)
        listen("onChat", "onChatJson", function(emit)
            local made = {}
            local function hook(player)
                made[#made + 1] = player.Chatted:Connect(function(message)
                    emit(payload("chat", player, { msg = tostring(message) }))
                end)
            end
            made[#made + 1] = Players.PlayerAdded:Connect(hook)
            for _, player in ipairs(Players:GetPlayers()) do
                hook(player)
            end
            return made
        end)
        listen("onSpawn", "onSpawnJson", function(emit)
            local made = {}
            local function hook(player)
                made[#made + 1] = player.CharacterAdded:Connect(function(character)
                    emit(payload("spawn", player, { character = character }))
                end)
                if player.Character then
                    emit(payload("spawn", player, { character = player.Character }))
                end
            end
            made[#made + 1] = Players.PlayerAdded:Connect(hook)
            for _, player in ipairs(Players:GetPlayers()) do
                hook(player)
            end
            return made
        end)
        listen("onDeath", "onDeathJson", function(emit)
            local made = {}
            local function hookCharacter(player, character)
                local humanoid = character:FindFirstChildOfClass("Humanoid")
                if not humanoid then
                    local ok, found = pcall(function()
                        return character:WaitForChild("Humanoid", 5)
                    end)
                    humanoid = ok and found or nil
                end
                if not humanoid then
                    return
                end
                made[#made + 1] = humanoid.Died:Connect(function()
                    emit(payload("death", player))
                end)
            end
            local function hook(player)
                made[#made + 1] = player.CharacterAdded:Connect(function(character)
                    hookCharacter(player, character)
                end)
                if player.Character then
                    hookCharacter(player, player.Character)
                end
            end
            made[#made + 1] = Players.PlayerAdded:Connect(hook)
            for _, player in ipairs(Players:GetPlayers()) do
                hook(player)
            end
            return made
        end)
        local function classIdsOf(part)
            local ok, raw = pcall(function()
                return part:GetAttribute("ClassId")
            end)
            if not ok or raw == nil then
                return {}
            end
            local ids = {}
            if type(raw) == "table" then
                for _, id in pairs(raw) do
                    ids[#ids + 1] = tostring(id)
                end
            else
                ids[1] = tostring(raw)
            end
            return ids
        end
        local function findBlock(wanted)
            for _, object in ipairs(workspace:GetDescendants()) do
                if object:IsA("BasePart") then
                    for _, id in ipairs(classIdsOf(object)) do
                        if id == wanted then
                            return object
                        end
                    end
                end
            end
            return nil
        end
        local function findPrompt(wanted)
            for _, object in ipairs(workspace:GetDescendants()) do
                if object:IsA("ProximityPrompt") then
                    for _, id in ipairs(classIdsOf(object)) do
                        if id == wanted then
                            return object
                        end
                    end
                    if object.Parent then
                        for _, id in ipairs(classIdsOf(object.Parent)) do
                            if id == wanted then
                                return object
                            end
                        end
                    end
                end
            end
            return nil
        end
        local function listenTouch(jsonMode)
            return function(classId, fn)
                if type(fn) ~= "function" then
                    return function() end
                end
                local wanted = tostring(classId)
                local part = findBlock(wanted)
                if not part then
                    warn("[MAS] onTouch: no block with ClassId " .. wanted)
                    return function() end
                end
                local stopped = false
                local connection = part.Touched:Connect(function(hit)
                    if stopped then
                        return
                    end
                    local player = Players:GetPlayerFromCharacter(hit.Parent)
                    if not player then
                        return
                    end
                    local data = payload("touch", player, { blockId = wanted, part = hit.Name })
                    if jsonMode then
                        local text = jsonEncode(plain(data))
                        if text then
                            pcall(fn, text)
                        end
                    else
                        data.hit = hit
                        pcall(fn, data)
                    end
                end)
                return function()
                    if stopped then
                        return
                    end
                    stopped = true
                    pcall(function()
                        connection:Disconnect()
                    end)
                end
            end
        end
        local function listenPrompt(jsonMode)
            return function(classId, fn)
                if type(fn) ~= "function" then
                    return function() end
                end
                local wanted = tostring(classId)
                local prompt = findPrompt(wanted)
                if not prompt then
                    warn("[MAS] onPrompt: no prompt with ClassId " .. wanted)
                    return function() end
                end
                local stopped = false
                local connection = prompt.Triggered:Connect(function(player)
                    if stopped then
                        return
                    end
                    local data = payload("prompt", player, { blockId = wanted, prompt = prompt.Name })
                    if jsonMode then
                        local text = jsonEncode(plain(data))
                        if text then
                            pcall(fn, text)
                        end
                    else
                        data.promptInstance = prompt
                        pcall(fn, data)
                    end
                end)
                return function()
                    if stopped then
                        return
                    end
                    stopped = true
                    pcall(function()
                        connection:Disconnect()
                    end)
                end
            end
        end
        installed.onTouch = listenTouch(false)
        installed.onTouchJson = listenTouch(true)
        installed.onPrompt = listenPrompt(false)
        installed.onPromptJson = listenPrompt(true)
    end

    local installed = {
        getVersion = getVersion,
        isMAS = isMAS,
        getJoinCode = getJoinCode,
        getPlaceInfo = getPlaceInfo,
        getPlaceInfoJson = function()
            return jsonEncode(getPlaceInfo())
        end,
        getPlayers = getPlayers,
        getPlayersJson = function()
            return jsonEncode(getPlayers())
        end,
        getPresence = getPresence,
        getPresenceJson = function()
            return jsonEncode(getPresence())
        end,
        getRank = getRank,
        getRankJson = getRankJson,
        isRanked = isRanked,
        isAdmin = isAdmin,
        ExecuteCommand = ExecuteCommand,
        MAS_StopClientReading = function()
            return 0
        end,
    }
    addEventApis(installed)

    for name, fn in pairs(installed) do
        env[name] = fn
        _G[name] = fn
    end
    print("[MAS] API header installed: getVersion, getRank, getPlayers, getPresence, ExecuteCommand, onJoin/onChat/onTouch/onPrompt and more.")
end
