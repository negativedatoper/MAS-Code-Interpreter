local SharedCoreFunctions = {}
local HDAdminMain = _G.HDAdminMain

function SharedCoreFunctions:WaitForEvent(...)
	local bindableEvent = ({ ... })[1]
	local v
	if typeof(bindableEvent) == "Instance" and bindableEvent:IsA("BindableEvent") then
		v = bindableEvent
	else
		v = Instance.new("BindableEvent")
	end

	local connections = {}
	for _, v2 in pairs({ ... }) do
		if v2 ~= bindableEvent then
			connections[#connections + 1] = v2:Connect(function()
				v:Fire()
			end)
		end
	end

	v.Event:Wait()
	v:Destroy()
	for _, connection in pairs(connections) do
		connection:Disconnect()
	end
end

function SharedCoreFunctions.CreateSound(_, items)
	local sound = Instance.new("Sound")
	for k, item in pairs(items) do
		if k == "SoundId" then
			item = "rbxassetid://" .. item
		end

		sound[k] = item
	end

	return sound
end

function SharedCoreFunctions:FormatNotice2(p, p2, ...)
	local notice = HDAdminMain:GetModule("CoreNotices"):GetNotice(p)
	notice[2] = string.format(notice[2], ...)
	notice[3] = p2
	return notice
end

function SharedCoreFunctions:FormatNotice(p, ...)
	local notice = HDAdminMain:GetModule("CoreNotices"):GetNotice(p)
	notice[2] = string.format(notice[2], ...)
	return notice
end

function SharedCoreFunctions:RandomiseTable(list, p)
	local v = p and math.floor(os.time() / p)
	local result = {}
	if list[1] ~= nil then
		for i = 1, #list do
			if p then
				math.randomseed(v + i)
			end

			table.insert(result, math.random(1, #result + 1), list[i])
		end
	end

	return result
end

function SharedCoreFunctions.IsPunished(_, player)
	return not (player and player.Character) or player.Character.Parent ~= workspace
end

function SharedCoreFunctions:UnSeatPlayer(p)
	local humanoid = SharedCoreFunctions:GetHumanoid(p)
	if humanoid then
		local seatPart = humanoid.SeatPart
		local seatWeld = seatPart and seatPart:FindFirstChild("SeatWeld")
		if seatWeld then
			seatWeld:Destroy()
			wait()
		end
	end
end

function SharedCoreFunctions:GetBanDateString(data, data2)
	local min = data.min or data2.min
	local hour = data.hour or data2.hour
	local day = data.day or data2.day
	local v = HDAdminMain:GetModule("cf"):GetMonths()[data.month or data2.month]
	local year = data.year or data2.year
	if min < 10 then
		min = "0" .. min
	end

	if hour < 10 then
		hour = "0" .. hour
	end

	local v2 = tonumber(string.sub(day, -1))
	return hour .. ":" .. min .. ", " .. day .. ((v2 < 10 or v2 > 15) and (v2 == 1 and "st" or v2 == 2 and "nd" or v2 == 3 and "rd") or "th") .. " " .. v .. " " .. year
end

function SharedCoreFunctions:GetTimeAmount(p, p2)
	local v = 0
	local v2 = ""
	local v3 = p2 < 0 and 0 or p2
	if p == "m" then
		v3 = v3 > 60 and 60 or v3
		v = v3 * 60
		v2 = "Minutes"
	elseif p == "h" then
		v3 = v3 > 24 and 24 or v3
		v = v3 * 3600
		v2 = "Hours"
	elseif p == "d" then
		v3 = v3 > 100000 and 100000 or v3
		v = v3 * 86400
		v2 = "Days"
	end

	return v, v2, v3
end

function SharedCoreFunctions:GetMonths()
	return {
		"January",
		"February",
		"March",
		"April",
		"May",
		"June",
		"July",
		"August",
		"September",
		"October",
		"November",
		"December"
	}
end

function SharedCoreFunctions:AnchorModel(folder, anchored)
	for _, part in pairs(folder:GetDescendants()) do
		if part:IsA("BasePart") and not part.Parent:IsA("Accessory") then
			part.Anchored = anchored
		end
	end
end

function SharedCoreFunctions:TweenModel(instance, p, p2)
	local cframeValue = Instance.new("CFrameValue")
	cframeValue.Value = instance:GetPrimaryPartCFrame()
	local valueChangedConnection = nil
	valueChangedConnection = cframeValue:GetPropertyChangedSignal("Value"):Connect(function()
		if instance.PrimaryPart == nil then
			valueChangedConnection:Disconnect()
		else
			instance:SetPrimaryPartCFrame(cframeValue.Value)
		end
	end)
	local v = HDAdminMain.tweenService:Create(cframeValue, p2, { Value = p })
	v:Play()
	v.Completed:Connect(function()
		cframeValue:Destroy()
	end)
end

function SharedCoreFunctions:Movement(p, player)
	if player == nil then
		player = HDAdminMain.player
	end

	local hrp = SharedCoreFunctions:GetHRP(player)
	local humanoid = SharedCoreFunctions:GetHumanoid(player)
	if hrp and humanoid then
		if p then
			hrp.Anchored = false
		else
			local walkSpeed = humanoid.WalkSpeed
			humanoid.WalkSpeed = 0
			wait()
			humanoid.WalkSpeed = walkSpeed
			hrp.Anchored = true
		end
	end
end

function SharedCoreFunctions:SetFakeBodyParts(instance, items)
	for _, child in pairs(instance:GetChildren()) do
		if HDAdminMain:GetModule("cf"):CheckBodyPart(child) then
			local fakeBodyPart = HDAdminMain:GetModule("MorphHandler"):CreateFakeBodyPart(instance, child)
			for k, item in pairs(items) do
				if k == "Material" then
					fakeBodyPart.Material = item
					if item == Enum.Material.Glass then
						fakeBodyPart.Transparency = 0.5
					else
						fakeBodyPart.Transparency = 0
					end
				elseif k == "Reflectance" then
					fakeBodyPart.Reflectance = item
				elseif k == "Transparency" then
					fakeBodyPart.Transparency = item
				elseif k == "Color" then
					fakeBodyPart.Color = item
				end
			end
		end
	end
end

function SharedCoreFunctions:CheckBodyPart(part)
	if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and string.sub(part.Name, 1, 4) ~= "Fake" then
		return true
	end

	return false
end

function SharedCoreFunctions.CreateClone(_, character)
	if character == nil then
		character = HDAdminMain.player.Character
	end

	local humanoid = character:FindFirstChild("Humanoid")
	if not humanoid then
		return
	end

	character.Archivable = true
	local clone = character:Clone()
	local humanoid2 = clone.Humanoid
	clone.Name = character.Name .. "'s HDAdminClone"
	local v = clone:FindFirstChild("Chest") and true or false
	for _, descendant in pairs(clone:GetDescendants()) do
		if descendant:IsA("Humanoid") then
			descendant.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		elseif descendant:IsA("BillboardGui") then
			descendant:Destroy()
		elseif descendant:IsA("Weld") and descendant.Part1 ~= nil then
			descendant.Part0 = descendant.Parent
			if clone:FindFirstChild(descendant.Part1.Name) then
				descendant.Part1 = clone[descendant.Part1.Name]
			elseif not v then
				descendant:Destroy()
			end
		end
	end

	clone.Parent = workspace
	local tracksByName = {}
	humanoid:GetAppliedDescription()
	if clone:FindFirstChild("Animate") then
		for _, child in pairs(clone.Animate:GetChildren()) do
			local v2 = child:GetChildren()[1]
			if v2 then
				tracksByName[child.Name] = humanoid2:LoadAnimation(v2)
			end
		end

		tracksByName.idle:Play()
	end

	return clone, tracksByName
end

function SharedCoreFunctions:SetTransparency(folder, transparency, p)
	local playerFromCharacter = HDAdminMain.players:GetPlayerFromCharacter(folder)
	if
		playerFromCharacter
		and HDAdminMain.pd[playerFromCharacter]
		and HDAdminMain.pd[playerFromCharacter].Items.UnderControl
		and not p
		or not folder
	then
		return
	end

	local v = folder:FindFirstChild("FakeHead") and true or false
	for _, descendant in pairs(folder:GetDescendants()) do
		if
			descendant:IsA("BasePart") and descendant.Name ~= "HumanoidRootPart"
			or descendant.Name == "face" and descendant:IsA("Decal")
		then
			local originalTransparency = descendant:FindFirstChild("OriginalTransparency")
			if transparency == 1 and descendant.Transparency ~= 0 and not originalTransparency then
				local intValue = Instance.new("IntValue")
				intValue.Name = "OriginalTransparency"
				intValue.Value = descendant.Transparency
				intValue.Parent = descendant
			elseif transparency == 0 and originalTransparency then
				descendant.Transparency = originalTransparency.Value
				originalTransparency:Destroy()
			elseif not v or folder:FindFirstChild(descendant.Name .. "Fake") == nil then
				descendant.Transparency = transparency
			end
		elseif
			descendant:IsA("ParticleEmitter") and descendant.Name == "BodyEffect"
			or descendant:IsA("PointLight")
		then
			if transparency == 1 then
				descendant.Enabled = false
			elseif transparency == 0 then
				descendant.Enabled = true
			end
		elseif descendant:IsA("BillboardGui") then
			if transparency == 1 then
				descendant.Enabled = false
			elseif transparency == 0 then
				descendant.Enabled = true
			end
		end
	end
end

function SharedCoreFunctions:GetMessageTime(value)
	return string.len(value) / 30 + 3
end

function SharedCoreFunctions:GetProductInfo(p)
	local success, result = pcall(function()
		return HDAdminMain.marketplaceService:GetProductInfo(p)
	end)
	return not success and {} or result
end

function SharedCoreFunctions:CheckIfValidSound(p)
	return SharedCoreFunctions:GetProductInfo(p).AssetTypeId == 3
end

function SharedCoreFunctions:GetChar(player)
	if player == nil then
		player = HDAdminMain.player
	end

	if player then
		return player.Character
	end
end

function SharedCoreFunctions:GetHRP(player)
	if player == nil then
		player = HDAdminMain.player
	end

	if player and player.Character then
		return (player.Character:FindFirstChild("HumanoidRootPart"))
	end
end

function SharedCoreFunctions:GetTorso(player)
	if player == nil then
		player = HDAdminMain.player
	end

	if player and player.Character then
		return player.Character:FindFirstChild("Torso") or player.Character:FindFirstChild("UpperTorso")
	end
end

function SharedCoreFunctions:GetNeck(player)
	if player == nil then
		player = HDAdminMain.player
	end

	local head = player and player.Character and player.Character:FindFirstChild("Head")
	if not head then
		return
	end

	local neck = head:FindFirstChild("Neck")
	local torso = player.Character:FindFirstChild("Torso")
	if not neck and torso then
		neck = torso:FindFirstChild("Neck")
	end

	return neck
end

function SharedCoreFunctions:GetHead(player)
	if player == nil then
		player = HDAdminMain.player
	end

	if player and player.Character then
		return (player.Character:FindFirstChild("Head"))
	end
end

function SharedCoreFunctions:GetFace(player)
	if player == nil then
		player = HDAdminMain.player
	end

	if not (player and player.Character) then
		return
	end

	local head = player.Character:FindFirstChild("Head")
	if not head then
		return head
	end

	local face = head:FindFirstChild("face")
	if face and face.ClassName == "Decal" then
		return face
	end

	return head
end

function SharedCoreFunctions:GetHumanoid(player)
	if player == nil then
		player = HDAdminMain.player
	end

	if player and player.Character then
		return (player.Character:FindFirstChild("Humanoid"))
	end
end

function SharedCoreFunctions:GetProductInfo(p, p2)
	local productInfo = {}
	local _, _ = pcall(function()
		productInfo = HDAdminMain.marketplaceService:GetProductInfo(p, p2)
	end)
	return productInfo
end

function SharedCoreFunctions:GetFriends(p)
	local idsByUsername = {}
	local success, result = pcall(function()
		return HDAdminMain.players:GetFriendsAsync(p)
	end)

	if success then
		repeat
			local currentPage = result:GetCurrentPage()
			for _, v in pairs(currentPage) do
				idsByUsername[v.Username] = v.Id
			end

			if not result.IsFinished then
				result:AdvanceToNextPageAsync()
			end
		until result.IsFinished
	end

	return idsByUsername
end

function SharedCoreFunctions:GetRankName(p)
	local v = ""
	for _, rank in pairs(HDAdminMain.settings.Ranks) do
		local v2 = rank[1]
		local v3 = rank[2]
		if p == v2 then
			v = v3
		elseif p == "Donor" then
			v = "Donor"
		end
	end

	return v
end

function SharedCoreFunctions:GetRankId(p)
	local v = 0
	for _, rank in pairs(HDAdminMain.settings.Ranks) do
		local v2 = rank[1]
		if p == rank[2] then
			v = v2
		end
	end

	return v
end

function SharedCoreFunctions:CheckRankExists(p)
	for _, rank in pairs(HDAdminMain.settings.Ranks) do
		if string.lower(rank[2]) == p then
			return true
		end
	end

	return false
end

function SharedCoreFunctions:GetUserId(p)
	tick()
	local userIdFromNameAsync = HDAdminMain.UserIdsFromName[p]
	if not userIdFromNameAsync or userIdFromNameAsync <= 1 then
		userIdFromNameAsync = 1
		local _, _ = pcall(function()
			userIdFromNameAsync = HDAdminMain.players:GetUserIdFromNameAsync(p)
		end)
		HDAdminMain.UserIdsFromName[p] = userIdFromNameAsync
		HDAdminMain.UsernamesFromUserId[tostring(userIdFromNameAsync)] = p
	end

	return userIdFromNameAsync
end

function SharedCoreFunctions:GetName(p)
	local v = tostring(p)
	local v2 = tonumber(p)
	local nameFromUserIdAsync = HDAdminMain.UsernamesFromUserId[v]
	if not nameFromUserIdAsync then
		nameFromUserIdAsync = ""
		if v2 then
			local success, _ = pcall(function()
				nameFromUserIdAsync = HDAdminMain.players:GetNameFromUserIdAsync(v2)
			end)

			if success then
				HDAdminMain.UsernamesFromUserId[v] = nameFromUserIdAsync
				HDAdminMain.UserIdsFromName[nameFromUserIdAsync] = v2
			end
		end
	end

	return nameFromUserIdAsync
end

function SharedCoreFunctions:FindValue(items, p)
	for _, item in pairs(items) do
		if tostring(item) == tostring(p) then
			return true
		end
	end

	return false
end

HDAdminMain.lightingProperties = {
	"Ambient",
	"Brightness",
	"ColorShiftBottom",
	"ColorShiftTop",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
	"OutdoorAmbient",
	"ShadowSoftness",
	"ExposureCompensation",
	"FogColor",
	"FogEnd",
	"FogStart",
	"GlobalShadows",
	"CelestialBodiesShown",
	"SunraysSpread",
	"SunraysIntensity",
	"CloudsDensity",
	"CloudsCover",
	"CloudsColor",
	"ColorCorrectionBrightness",
	"ColorCorrectionContrast",
	"ColorCorrectionSaturation",
	"ColorCorrectionTintColor"
}

function SharedCoreFunctions:ChangeLighting(p)
	local property = p.Property
	local lighting = game.Lighting
	local sky = lighting:FindFirstChild("Sky")
	local sunRays = lighting:FindFirstChild("SunRays")
	local colorCorrection = lighting:FindFirstChild("ColorCorrection")
	local v = string.gsub(p.Value, "%s+$", "")
	local color = Color3.new(0, 0, 0)
	if pcall(function()
		Color3.fromHex(v)
	end) then
		color = Color3.fromHex(v)
	elseif BrickColor.new(v) then
		color = BrickColor.new(v).Color
	end

	local v2 = {
		ExposureCompensation = 0,
		FogColor = 0,
		FogEnd = 0,
		EnvironmentDiffuseScale = 0,
		CelestialBodiesShown = 0,
		ColorCorrectionContrast = 0,
		Brightness = 0,
		SunraysIntensity = 0,
		ColorCorrectionTintColor = 0,
		ColorCorrectionSaturation = 0,
		ColorCorrectionBrightness = 0,
		CloudsColor = 0,
		CloudsCover = 0,
		GlobalShadows = 0,
		EnvironmentSpecularScale = 0,
		SunraysSpread = 0,
		FogStart = 0,
		Ambient = function()
			lighting.Ambient = color
		end,
		OutdoorAmbient = 0,
		ColorShiftBottom = 0,
		CloudsDensity = 0,
		ShadowSoftness = 0,
		ColorShiftTop = 0
	}

	function v2.Brightness()
		lighting.Brightness = tonumber(v) or 0
	end

	function v2.ColorShiftBottom()
		lighting.ColorShift_Bottom = color
	end

	function v2.ColorShiftTop()
		lighting.ColorShift_Top = color
	end

	function v2.EnvironmentDiffuseScale()
		lighting.EnvironmentDiffuseScale = tonumber(v) or 0
	end

	function v2.EnvironmentSpecularScale()
		lighting.EnvironmentSpecularScale = tonumber(v) or 0
	end

	function v2.OutdoorAmbient()
		lighting.OutdoorAmbient = color
	end

	function v2.ShadowSoftness()
		lighting.ShadowSoftness = tonumber(v) or 0
	end

	function v2.ExposureCompensation()
		lighting.ExposureCompensation = tonumber(v) or 0
	end

	function v2.FogColor()
		lighting.FogColor = color
	end

	function v2.FogEnd()
		lighting.FogEnd = tonumber(v) or 0
	end

	function v2.FogStart()
		lighting.FogStart = tonumber(v) or 0
	end

	function v2.GlobalShadows()
		lighting.GlobalShadows = v == "true"
	end

	function v2.CelestialBodiesShown()
		if sky then
			sky.CelestialBodiesShown = v == "true"
		end
	end

	function v2.SunraysSpread()
		if sunRays then
			sunRays.Spread = tonumber(v) or 0
		end
	end

	function v2.SunraysIntensity()
		if sunRays then
			sunRays.Intensity = tonumber(v) or 0
		end
	end

	function v2.CloudsDensity()
		if HDAdminMain.clouds then
			HDAdminMain.clouds.Density = tonumber(v) or 0
		end
	end

	function v2.CloudsCover()
		if HDAdminMain.clouds then
			HDAdminMain.clouds.Cover = tonumber(v) or 0
		end
	end

	function v2.CloudsColor()
		if HDAdminMain.clouds then
			HDAdminMain.clouds.Color = color
		end
	end

	function v2.ColorCorrectionBrightness()
		if colorCorrection then
			colorCorrection.Brightness = tonumber(v) or 0
		end
	end

	function v2.ColorCorrectionContrast()
		if colorCorrection then
			colorCorrection.Contrast = tonumber(v) or 0
		end
	end

	function v2.ColorCorrectionSaturation()
		if colorCorrection then
			colorCorrection.Saturation = tonumber(v) or 0
		end
	end

	function v2.ColorCorrectionTintColor()
		if colorCorrection then
			colorCorrection.TintColor = color
		end
	end

	local v3 = {}
	local v4 = { "MoonAngularSize", "SunAngularSize", "StarCount" }
	local v5 = {
		"SkyboxDn",
		"SkyboxFt",
		"SkyboxLf",
		"SkyboxRt",
		"SkyboxUp",
		"SkyboxBk",
		"SunTextureId",
		"MoonTextureId"
	}
	for k in pairs(v2) do
		v3[k:lower()] = k
	end

	for _, v6 in ipairs(v4) do
		v3[v6:lower()] = v6
	end

	for _, v6 in ipairs(v5) do
		v3[v6:lower()] = v6
	end

	local v6 = v3[property:lower()] or property
	if v2[v6] then
		v2[v6]()
	elseif table.find(v4, v6) and sky then
		sky[v6] = tonumber(v) or 0
	elseif table.find(v5, v6) and sky and tonumber(v) then
		sky[v6] = "rbxassetid://" .. v
	end
end

return SharedCoreFunctions