local InputHandler = {}
local HDAdminMain = _G.HDAdminMain
local MouseMovement = Enum.UserInputType.MouseMovement
local MouseButton1 = Enum.UserInputType.MouseButton1
local Touch = Enum.UserInputType.Touch
HDAdminMain.userInputService.InputBegan:Connect(function(_, gameProcessed)
	if gameProcessed then
		HDAdminMain.chatting = true
	else
		HDAdminMain.chatting = false
	end
end)
local v = { HDAdminMain.gui.MainFrame }
local v2 = nil
local position = nil
local position2 = nil

local function dragFrame(input, state)
	local v3 = input.Position - position
	state.Position = UDim2.new(
		position2.X.Scale,
		position2.X.Offset + v3.X,
		position2.Y.Scale,
		position2.Y.Offset + v3.Y
	)
	if state.AbsolutePosition.Y < 0 then
		state.Position += UDim2.new(0, 0, 0, -state.AbsolutePosition.Y)
	end
end

function InputHandler:MakeFrameDraggable(p)
	p.DragBar.Drag.InputBegan:Connect(function(input)
		if input.UserInputType == MouseButton1 or input.UserInputType == Touch then
			v2 = p
			position = input.Position
			position2 = p.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					v2 = nil
				end
			end)
		end
	end)
end

for _, v3 in pairs(v) do
	InputHandler:MakeFrameDraggable(v3)
end

local v3 = { "laserEyes" }

local function checkPressFunctions(position3)
	HDAdminMain.lastHitPosition = position3
	for _, v4 in pairs(v3) do
		HDAdminMain:GetModule("cf"):ActivateClientCommand(v4)
	end
end

HDAdminMain.userInputService.InputChanged:Connect(function(input, gameProcessed)
	if
		(input.UserInputType == MouseMovement or input.UserInputType == Touch)
		and (not gameProcessed or v2)
		and HDAdminMain.mouseDown
		and ((HDAdminMain.lastHitPosition - input.Position).magnitude < 150 or HDAdminMain.device ~= "Mobile")
	then
		if v2 then
			dragFrame(input, v2)
		end

		checkPressFunctions(input.Position)
	end
end)
local cmdBar = HDAdminMain.gui.CmdBar
local textBox = cmdBar.SearchFrame.TextBox
local v4 = {
	[Enum.KeyCode.Left] = true,
	[Enum.KeyCode.Right] = true,
	[Enum.KeyCode.Up] = true,
	[Enum.KeyCode.Down] = true
}
local v5 = {
	[Enum.KeyCode.Left] = "Left",
	[Enum.KeyCode.Right] = "Right",
	[Enum.KeyCode.Up] = "Forwards",
	[Enum.KeyCode.Down] = "Backwards",
	[Enum.KeyCode.A] = "Left",
	[Enum.KeyCode.D] = "Right",
	[Enum.KeyCode.W] = "Forwards",
	[Enum.KeyCode.S] = "Backwards",
	[Enum.KeyCode.Space] = "Up",
	[Enum.KeyCode.E] = "Up",
	[Enum.KeyCode.Q] = "Down"
}
HDAdminMain.movementKeysPressed = {}
HDAdminMain.userInputService.InputBegan:Connect(function(input, gameProcessed)
	if
		(input.UserInputType == MouseButton1 or input.UserInputType == Touch)
		and (not gameProcessed or v2)
		and not HDAdminMain.mouseDown
	then
		HDAdminMain.mouseDown = true
		checkPressFunctions(input.Position)
	elseif not HDAdminMain.chatting or cmdBar.Visible and #textBox.Text < 2 then
		local v6 = v5[input.KeyCode]
		if v6 then
			table.insert(HDAdminMain.movementKeysPressed, v6)
		elseif input.KeyCode == Enum.KeyCode.LeftControl then
			for k, _ in pairs(HDAdminMain.commandSpeeds) do
				if HDAdminMain.commandsActive[k] then
					HDAdminMain:GetModule("cf"):EndCommand(k)
				else
					HDAdminMain:GetModule("cf"):ActivateClientCommand(k)
				end
			end
		elseif input.KeyCode == Enum.KeyCode.Quote or input.KeyCode == Enum.KeyCode.Semicolon then
			HDAdminMain:GetModule("CmdBar"):ToggleBar(input.KeyCode)
		end
	end

	if v4[input.KeyCode] then
		HDAdminMain:GetModule("CmdBar"):PressedArrowKey(input.KeyCode)
	end
end)
HDAdminMain.userInputService.InputEnded:Connect(function(input, _)
	local v6 = v5[input.KeyCode]
	if input.UserInputType == MouseButton1 or input.UserInputType == Touch then
		HDAdminMain.mouseDown = false
	elseif v6 then
		for k, v7 in pairs(HDAdminMain.movementKeysPressed) do
			if v7 == v6 then
				table.remove(HDAdminMain.movementKeysPressed, k)
			end
		end
	end
end)
local humanoid = (HDAdminMain.player.Character or HDAdminMain.player.CharacterAdded:Wait()):WaitForChild("Humanoid")
local module = HDAdminMain:GetModule("Events")
if HDAdminMain.device ~= "Computer" then
	module:New("DoubleJumped", humanoid).Event:Connect(function()
		for k, _ in pairs(HDAdminMain.commandSpeeds) do
			if HDAdminMain.commandsActive[k] then
				HDAdminMain:GetModule("cf"):EndCommand(k)
			else
				HDAdminMain:GetModule("cf"):ActivateClientCommand(k)
			end
		end
	end)
end

return InputHandler