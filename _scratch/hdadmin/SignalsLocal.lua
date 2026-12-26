local HDAdminMain = _G.HDAdminMain
local HttpService = game:GetService("HttpService")

local function jsondecode(json)
	local success, result = pcall(function()
		return HttpService:JSONDecode(json)
	end)

	if success then
		return result
	end

	return nil
end

local function getClassIds(parent)
	if parent then
		local classId = parent:GetAttribute("ClassId")
		local success, result = pcall(function()
			return HttpService:JSONDecode(classId)
		end)

		if not success then
			result = nil
		end

		if result then
			return HttpService:JSONDecode(parent:GetAttribute("ClassId"))
		end
	end

	return {}
end

local LocalPlayer = game.Players.LocalPlayer
local mouse = LocalPlayer:GetMouse()

function configureTool(tool)
	if tool:IsA("Tool") and not tool:HasTag("ConfiguredLocally") then
		tool:AddTag("ConfiguredLocally")
		local handle = tool:FindFirstChild("Handle")
		if handle and handle:GetAttribute("SignalId") then
			tool.Activated:Connect(function()
				local target = mouse.Target
				local playerFromCharacter = nil
				if target then
					local model = target:FindFirstAncestorWhichIsA("Model")
					if model and model:FindFirstChild("Humanoid") and game.Players:GetPlayerFromCharacter(model) then
						playerFromCharacter = game.Players:GetPlayerFromCharacter(model)
					end
				end

				if handle and handle:FindFirstChild("RemoteEvent") then
					handle.RemoteEvent:FireServer(playerFromCharacter)
				end
			end)
		end
	end
end

LocalPlayer.CharacterAdded:Connect(function(_)
	LocalPlayer.Character.ChildAdded:Connect(function(child)
		configureTool(child)
	end)
end)

function configureGUI(p)
	local v = {}
	if p.Parent:IsA("BasePart") then
		local function refresh()
			for _, v2 in pairs(v) do
				HDAdminMain.customGuis[v2] = nil
			end

			v = getClassIds(p.Parent)
			for _, v2 in pairs(v) do
				HDAdminMain.customGuis[v2] = p
			end
		end

		p.Parent.AttributeChanged:Connect(function()
			refresh()
		end)
		refresh()
	end
end

function configureButton(instance)
	local mouseButton1ClickConnection = nil

	local function destroyConnection() -- 2 equivalent calls inferred from this helper
		if mouseButton1ClickConnection then
			mouseButton1ClickConnection:Disconnect()
		end
	end

	mouseButton1ClickConnection = instance.MouseButton1Click:Connect(function()
		local remoteEvent = instance:FindFirstChild("RemoteEvent")
		if remoteEvent and remoteEvent:IsA("RemoteEvent") then
			remoteEvent:FireServer()
			return
		end

		destroyConnection() -- inferred equivalent call
	end)
	instance.Destroying:Connect(function()
		destroyConnection() -- inferred equivalent call
	end)
	instance.AncestryChanged:Connect(function()
		if not instance:IsDescendantOf(game) and mouseButton1ClickConnection then
			mouseButton1ClickConnection:Disconnect()
		end
	end)
end

for _, descendant in pairs(workspace:GetDescendants()) do
	if descendant:IsA("GuiButton") then
		configureButton(descendant)
	end

	if descendant:IsA("SurfaceGui") or descendant:IsA("BillboardGui") then
		configureGUI(descendant)
	end
end

game.Workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("GuiButton") then
		configureButton(descendant)
	end

	if descendant:IsA("SurfaceGui") or descendant:IsA("BillboardGui") then
		configureGUI(descendant)
	end
end)
return {}