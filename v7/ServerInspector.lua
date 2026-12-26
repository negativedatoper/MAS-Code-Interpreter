--[[
	MAS Server Inspector (v7 module)
	Verified against a live server: place 17341382599 "Make a Server!"

	Every remote call in this file was shape-checked against the running server
	before being written. Nothing here is inferred from the wiki.

	READ SURFACE (rank-independent, verified):
	  SSGeneral      { Mode = "Retrieve" }  -> 8 values
	  SSLighting     { Mode = "Retrieve" }  -> 34 values
	  SSTools        { Mode = "Retrieve" }  -> map id -> tool record
	  SSGlobalSaves  { Mode = "Retrieve" }  -> map id -> { Id, Name, Access }
	  SSMapSaves     { Mode = "Retrieve" }
	  RetrieveRanksInfo   ()               -> { Ranks, PermRanks, Permissions }
	  RetrieveServerRanks ()               -> { { Player, RankId, RankType } }

	RANK-GATED (verified to return nil / Error without rank):
	  RequestCommand, SSStats, SSTeams

	NOTE: HDAdminMain is NOT reachable from an injected script (_G.HDAdminMain is nil,
	getgenv() ~= _G). Everything must go through Signals.
]]

local API = {}

-- Resolve the signals folder lazily: HDAdminClient may load after this script.
local function getSignals()
	local rs = game:GetService("ReplicatedStorage")
	local client = rs:FindFirstChild("HDAdminClient")
	if not client then return nil end
	return client:FindFirstChild("Signals")
end

local function invoke(signals, name, ...)
	local remote = signals and signals:FindFirstChild(name)
	if not remote then return nil, "missing remote: " .. tostring(name) end
	local ok, result = pcall(function(...)
		return remote:InvokeServer(...)
	end, ...)
	if not ok then return nil, tostring(result) end
	return result, nil
end

----------------------------------------------------------------------
-- readers
----------------------------------------------------------------------

-- Returns serverName, description, access, colours or nil+err.
function API.getGeneral()
	local s = getSignals()
	if not s then return nil, "HDAdminClient not loaded" end
	local data, err = invoke(s, "SSGeneral", { Mode = "Retrieve" })
	if type(data) ~= "table" then return nil, err or "SSGeneral returned " .. type(data) end
	return data
end

-- Returns the full Lighting property map (34 entries on the probe server).
function API.getLighting()
	local s = getSignals()
	if not s then return nil, "HDAdminClient not loaded" end
	local data, err = invoke(s, "SSLighting", { Mode = "Retrieve" })
	if type(data) ~= "table" then return nil, err or "SSLighting returned " .. type(data) end
	return data
end

-- Returns map of toolId -> { Name, Category, Id, CanBeDropped, TextureId, ... }
function API.getTools()
	local s = getSignals()
	if not s then return nil, "HDAdminClient not loaded" end
	local data, err = invoke(s, "SSTools", { Mode = "Retrieve" })
	if type(data) ~= "table" then return nil, err or "SSTools returned " .. type(data) end
	return data
end

-- Returns map of saveId -> { Id, Name, Access }
function API.getGlobalSaves()
	local s = getSignals()
	if not s then return nil, "HDAdminClient not loaded" end
	local data, err = invoke(s, "SSGlobalSaves", { Mode = "Retrieve" })
	if type(data) ~= "table" then return nil, err or "SSGlobalSaves returned " .. type(data) end
	return data
end

function API.getMapSaves()
	local s = getSignals()
	if not s then return nil, "HDAdminClient not loaded" end
	local data, err = invoke(s, "SSMapSaves", { Mode = "Retrieve" })
	if type(data) ~= "table" then return nil, err or "SSMapSaves returned " .. type(data) end
	return data
end

-- Returns { Ranks = { [rankId] = name }, PermRanks, Permissions }
-- Verified ladder: 0 Player, 1 VIP, 3 Mod, 5 Admin, 7 Head Admin,
--                  10 Server Owner, 11 Overseers, 12 Developer
function API.getRankTable()
	local s = getSignals()
	if not s then return nil, "HDAdminClient not loaded" end
	local data, err = invoke(s, "RetrieveRanksInfo")
	if type(data) ~= "table" then return nil, err or "RetrieveRanksInfo returned " .. type(data) end
	return data
end

-- Returns { { Player = <Player>, RankId = n, RankType = n }, ... }
-- IMPORTANT: these entries belong to whoever the SERVER ranks, which is not
-- necessarily the local player. Compare Player.Name against LocalPlayer.Name.
function API.getServerRanks()
	local s = getSignals()
	if not s then return nil, "HDAdminClient not loaded" end
	local data, err = invoke(s, "RetrieveServerRanks")
	if type(data) ~= "table" then return nil, err or "RetrieveServerRanks returned " .. type(data) end
	return data
end

-- Convenience: the local player's own rank entry, or nil if unranked.
function API.getMyRank()
	local ranks, err = API.getServerRanks()
	if not ranks then return nil, err end
	local me = game:GetService("Players").LocalPlayer
	if not me then return nil, "no LocalPlayer" end
	for _, row in ipairs(ranks) do
		if row.Player == me.Name then
			return row.RankId, row.RankType
		end
	end
	return nil, "unranked"
end

----------------------------------------------------------------------
-- command channel (rank-gated)
----------------------------------------------------------------------

-- Sends a chat command. Returns true if the invoke did not error.
-- WARNING: a non-error return does NOT prove the command ran. Without rank the
-- server answers with an Error RemoteEvent and nothing happens. Always verify
-- with a side effect (a hint rendering, a tool appearing in the Backpack, a
-- Humanoid property changing) rather than trusting the return value.
function API.sendCommand(text)
	local s = getSignals()
	if not s then return false, "HDAdminClient not loaded" end
	local body = tostring(text)
	if string.sub(body, 1, 1) ~= ";" and string.sub(body, 1, 1) ~= "!" then
		body = ";" .. body
	end
	local _, err = invoke(s, "RequestCommand", body)
	if err then return false, err end
	return true
end

----------------------------------------------------------------------
-- diagnostics
----------------------------------------------------------------------

-- One-line health report. Useful before trusting anything else.
function API.diagnose()
	local s = getSignals()
	if not s then return "HDAdminClient not loaded" end
	local rankId, rankType = API.getMyRank()
	local lighting = API.getLighting()
	local parts = {
		"signals=" .. tostring(#s:GetChildren()),
		"lighting=" .. (lighting and tostring((function()
			local n = 0 for _ in pairs(lighting) do n = n + 1 end return n
		end)()) or "nil"),
		"myRank=" .. (rankId and (tostring(rankId) .. "/" .. tostring(rankType)) or "unranked"),
	}
	return table.concat(parts, " ")
end

return API
