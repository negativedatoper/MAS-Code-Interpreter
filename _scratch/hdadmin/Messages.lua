local HDAdminMain = _G.HDAdminMain
local folder = Instance.new("Folder")
folder.Name = "MessageContainer"
folder.Parent = HDAdminMain.gui
local Messages = {}
for _, name in pairs({ "Messages", "Hints" }) do
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.Position = UDim2.new(0, 0, 0, 0)
	frame.BackgroundTransparency = 1
	frame.Name = name
	if name == "Hints" then
		local uiListLayout = Instance.new("UIListLayout")
		uiListLayout.Parent = frame
	end

	frame.Parent = folder
end

local function getTargetProp(guiObject) -- 4 equivalent calls inferred from this helper
	if guiObject:IsA("Frame") then
		return "BackgroundTransparency"
	end

	if guiObject:IsA("TextLabel") then
		return "TextTransparency"
	end

	if guiObject:IsA("ImageLabel") then
		return "ImageTransparency"
	end
end

local function displayMessages(items, p, duration)
	for _, frame in pairs(items) do
		local v = frame:IsA("Frame") and p < 0.35 and 0.35 or p
		local v2 = { [getTargetProp(frame)] = v } -- inferred equivalent call
		HDAdminMain.tweenService:Create(frame, TweenInfo.new(duration), v2):Play()
	end

	wait(duration)
end

local function getMessageAppearOrder(clone)
	return {
		{ clone.Bg },
		{ clone.Title, clone.SubTitle, clone.Pic },
		{ clone.Desc }
	}
end

function Messages.Message(_, list)
	local messages = folder.Messages
	local v = list[1]
	local v2 = list[2]
	local text = list[3]
	local text2 = list[4]
	local text3 = list[5]
	local textColor = list[6]
	local clone = HDAdminMain.templates.Message:Clone()
	for _, child in pairs(clone:GetChildren()) do
		child[getTargetProp(child)] = 1 -- inferred equivalent call
	end

	clone.Visible = true
	clone.Title.Text = text
	clone.SubTitle.Text = text
	clone.Desc.Text = text3
	clone.Desc.TextColor3 = textColor
	if v2 == "Server" or v == nil then
		clone.Pic.Visible = false
		clone.SubTitle.Visible = false
	else
		clone.Pic.Image = HDAdminMain:GetModule("cf"):GetUserImage(v.UserId)
		clone.SubTitle.Text = text2
	end

	clone.Parent = messages
	local messageAppearOrder = getMessageAppearOrder(clone)
	for i = 1, #messageAppearOrder do
		displayMessages(messageAppearOrder[i], 0, 0.3)
	end

	wait(HDAdminMain:GetModule("cf"):GetMessageTime(text3))
	for i = 1, #messageAppearOrder do
		displayMessages(messageAppearOrder[#messageAppearOrder + 1 - i], 1, 0.3)
	end

	clone:Destroy()
end

function Messages.Hint(_, list)
	local hints = folder.Hints
	local v = list[1]
	local text = list[2]
	local textColor = list[3]
	local clone = HDAdminMain.templates.Hint:Clone()
	local children = {}
	for _, child in pairs(clone:GetChildren()) do
		child[getTargetProp(child)] = 1 -- inferred equivalent call
		table.insert(children, child)
	end

	clone.Desc.Text = text
	clone.Desc.TextColor3 = textColor
	clone.Parent = hints
	clone.Visible = true
	if v == "Countdown" then
		spawn(function()
			displayMessages(children, 0, 0.15)
		end)

		for i = 1, text do
			clone.Desc.Text = text + 1 - i
			wait(1)
		end

		displayMessages(children, 1, 0.15)
	elseif v == "Fast" then
		clone.Desc.Text = text
		clone.Desc.TextColor3 = textColor
		clone.Parent = hints
		displayMessages(children, 0, 0.4)
		displayMessages(children, 1, 0.4)
	else
		clone.Desc.Text = text
		clone.Desc.TextColor3 = textColor
		clone.Parent = hints
		displayMessages(children, 0, 0.15)
		wait(HDAdminMain:GetModule("cf"):GetMessageTime(text))
		displayMessages(children, 1, 0.15)
	end

	clone:Destroy()
end

function Messages.GlobalAnnouncement(_, data)
	local messages = folder.Messages
	local clone = HDAdminMain.templates.GlobalAnnouncement:Clone()
	local displayFrom = data.DisplayFrom
	for _, child in pairs(clone:GetChildren()) do
		child[getTargetProp(child)] = 1 -- inferred equivalent call
	end

	clone.Visible = true
	clone.Title.Text = data.Title
	clone.Pic.Visible = displayFrom
	clone.SubTitle.Visible = displayFrom
	local textSize = HDAdminMain.textService:GetTextSize(
		clone.SubTitle.Text,
		clone.SubTitle.TextSize,
		clone.SubTitle.Font,
		Vector2.new(0, 0)
	)
	clone.Pic.Position = UDim2.new(0.5, -(textSize.X / 2 + 30), 0, 60)
	if displayFrom then
		clone.Pic.Image = HDAdminMain:GetModule("cf"):GetUserImage(data.SenderId)
		clone.SubTitle.Text = "From " .. data.SenderName
	end

	clone.Desc.TextColor3 = Color3.new(data.Color[1], data.Color[2], data.Color[3])
	clone.Desc.Text = data.Message
	clone.Parent = messages
	local messageAppearOrder = getMessageAppearOrder(clone)
	for i = 1, #messageAppearOrder do
		displayMessages(messageAppearOrder[i], 0, 0.3)
	end

	wait(HDAdminMain:GetModule("cf"):GetMessageTime(data.Message) * 3)
	for i = 1, #messageAppearOrder do
		displayMessages(messageAppearOrder[#messageAppearOrder + 1 - i], 1, 0.3)
	end

	clone:Destroy()
end

function Messages.ClearMessageContainer(_)
	for _, child in pairs(folder:GetChildren()) do
		for _, frame in pairs(child:GetChildren()) do
			if frame:IsA("Frame") then
				frame.Visible = false
			end
		end
	end
end

return Messages