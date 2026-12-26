local MainFramework = setmetatable({}, {
	__index = function(services, key)
		local success, service = pcall(game.GetService, game, key:sub(1, 1):upper() .. key:sub(2))
		if not success then
			return
		end

		services[key] = service
		return service
	end
})

function MainFramework:Initialize(value, _)
	MainFramework.rs = game:GetService("ReplicatedStorage")
	MainFramework.ss = game:GetService("ServerStorage")
	MainFramework.sss = game:GetService("ServerScriptService")

	local function ConvertToCamelCase(value2)
		return string.lower(string.sub(value2, 1, 1)) .. string.sub(value2, 2)
	end

	if value == "Server" then
		MainFramework.mainModule = script:FindFirstAncestor("MainModule")
		MainFramework.server = MainFramework.mainModule.Server
		MainFramework.client = MainFramework.mainModule.Client
		local settings = MainFramework.server.Assets:FindFirstChild("Settings")
		if settings then
			MainFramework.settings = require(settings)
		end

		local v = { Client = MainFramework.rs, Server = MainFramework.ss }
		local v2 = {
			HDAdminLocalFirst = MainFramework.replicatedFirst,
			HDAdminStarterCharacter = MainFramework.starterPlayer.StarterCharacterScripts,
			HDAdminStarterPlayer = MainFramework.starterPlayer.StarterPlayerScripts,
			HDAdminGUIs = MainFramework.starterGui,
			Preload = MainFramework.replicatedFirst
		}

		local function CheckToMove(child)
			local name = child.Name
			local parent = v[name] or v2[name]
			if parent and not parent:FindFirstChild(name) then
				if v[name] then
					child.Name = "HDAdmin" .. name
					child.Parent = parent
				elseif v2[name] then
					local clone = child:Clone()
					clone.Parent = parent
					if clone:IsA("LocalScript") then
						clone.Disabled = false
					end
				end
			end
		end

		for _, child in pairs(MainFramework.mainModule:GetChildren()) do
			CheckToMove(child)
			for _, child2 in pairs(child:GetChildren()) do
				CheckToMove(child2)
				for _, child3 in pairs(child2:GetChildren()) do
					CheckToMove(child3)
				end
			end
		end

		local setupQuickJoiners = MainFramework.server.Assets.SetupQuickJoiners
		for _, child in pairs(MainFramework.players:GetChildren()) do
			local clone = setupQuickJoiners:Clone()
			clone.Parent = child.PlayerGui
		end

		local folder = Instance.new("Folder")
		folder.Name = "HDAdminMapBackups"
		folder.Parent = MainFramework.ss
		local folder2 = Instance.new("Folder")
		folder2.Name = "HDAdminStarterStats"
		folder2.Parent = MainFramework.rs
	elseif value == "Client" then
		MainFramework.client = MainFramework.rs:WaitForChild("HDAdminClient")
		for _, _ in pairs(MainFramework.client:GetChildren()) do

		end

		MainFramework.player = game.Players.LocalPlayer
		MainFramework.playerGui = MainFramework.player:WaitForChild("PlayerGui")
		MainFramework.gui = MainFramework.playerGui:WaitForChild("HDAdminGUIs")
		MainFramework.gameGui = MainFramework.playerGui:WaitForChild("MakeAServerGUIs")
		MainFramework.templates = MainFramework.gui.Templates
		MainFramework.warnings = MainFramework.gui.MainFrame:WaitForChild("Warnings")
		MainFramework.camera = workspace.CurrentCamera
		MainFramework.tablet = false
		if MainFramework.guiService:IsTenFootInterface() then
			MainFramework.device = "Console"
		elseif MainFramework.userInputService.TouchEnabled and not MainFramework.userInputService.MouseEnabled then
			MainFramework.device = "Mobile"
		else
			MainFramework.device = "Computer"
		end

		if MainFramework.gui.AbsoluteSize.Y < 1 then
			repeat
				wait()
			until MainFramework.gui.AbsoluteSize.Y > 0
		end

		if MainFramework.device == "Mobile" and MainFramework.gui.AbsoluteSize.Y >= 650 then
			MainFramework.tablet = true
		end

		local ClientCoreFunctions = require(MainFramework.client.Modules.ClientCoreFunctions)
		ClientCoreFunctions:RetrieveData()
		task.spawn(function()
			while true do
				ClientCoreFunctions:RetrieveData()
				wait(5)
			end
		end)
	end

	os.date("*t", os.time())
	MainFramework.hdAdminCoreName = "Admin"
	MainFramework.modules = {}
	MainFramework.coreFolder = MainFramework[string.lower(value)]
	MainFramework.moduleGroup = MainFramework.coreFolder.Modules
	MainFramework.sharedModules = MainFramework.client.SharedModules
	MainFramework.signals = MainFramework.client.Signals
	MainFramework.audio = MainFramework.client.Audio
	local v = {}

	function MainFramework:GetModule(name)
		if not MainFramework.modules[name] then
			local v2 = { name = name, addedSignal = Instance.new("BindableEvent") }
			v[#v + 1] = v2
			v2.addedSignal.Event:Wait()
		end

		return MainFramework.modules[name]
	end

	function MainFramework.loadModule(name)
		if not MainFramework.modules[name] then
			local v2 = { name = name, addedSignal = Instance.new("BindableEvent") }
			v[#v + 1] = v2
			v2.addedSignal.Event:Wait()
		end

		return MainFramework.modules[name]
	end

	local v2 = {}
	for k, v3 in pairs({
		cf = { "ClientCoreFunctions", "SharedCoreFunctions", "ServerCoreFunctions" }
	}) do
		for _, v4 in pairs(v3) do
			v2[v4] = k
		end
	end

	local function SetupModules(folder, modules)
		for _, moduleScript in pairs(folder:GetDescendants()) do
			if moduleScript:IsA("ModuleScript") and moduleScript.Name ~= script.Name then
				coroutine.wrap(function()
					local name = moduleScript.Name
					local v3 = v2[name] or name
					local success, result = pcall(function()
						if not moduleScript.Parent then
							print("MODULE IS MISSING:", moduleScript.Name, moduleScript, moduleScript.Parent)
						end

						return require(moduleScript)
					end)

					if not success then
						warn("HD Admin Module Error | " .. moduleScript.Name .. " | " .. tostring(result))
					elseif modules[v3] then
						for k, v4 in pairs(result) do
							if tonumber(k) then
								table.insert(modules[v3], v4)
							else
								modules[v3][k] = v4
							end
						end
					else
						modules[v3] = result
						for i = #v, 1, -1 do
							local v4 = v[i]
							if v4.name == v3 then
								table.remove(v, i)
								v4.addedSignal:Fire()
							end
						end
					end
				end)()
			end
		end
	end

	local MainVariables = require(script.MainVariables)
	MainVariables:SetupMainVariables(value)
	SetupModules(MainFramework.moduleGroup, MainFramework.modules)
	SetupModules(MainFramework.sharedModules, MainFramework.modules)
	if value == "Server" then
		local hdAdminSetup = MainFramework.server.Assets:WaitForChild("HDAdminSetup")
		hdAdminSetup.Parent = MainFramework.rs
		if not MainFramework.ownerName then
			MainFramework.ownerName = MainFramework:GetModule("cf"):GetName(MainFramework.ownerId)
		end

		MainFramework:GetModule("CommandHandler"):Setup()
		MainFramework:GetModule("LoaderHandler"):Setup()
		local chatServiceRunner = MainFramework.sss:WaitForChild("ChatServiceRunner", 2)
		local chatService = chatServiceRunner and chatServiceRunner:WaitForChild("ChatService", 1)
		if chatService then
			MainFramework.chatService = require(chatService)
		end
	end

	MainFramework.initialized = true
	MainFramework.client.Signals.Initialized:Fire()
end

function MainFramework:CheckInitialized()
	if not MainFramework.initialized then
		script.Parent.Parent:WaitForChild("Signals"):WaitForChild("Initialized").Event:Wait()
	end

	return MainFramework
end

_G.HDAdminMain = MainFramework
return MainFramework