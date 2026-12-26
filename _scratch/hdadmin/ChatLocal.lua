local ChatLocal = {}
local textChatService = _G.HDAdminMain.textChatService

function ChatLocal:FireSystemMessage(p)
	textChatService.TextChannels.RBXSystem:DisplaySystemMessage(p)
end

textChatService.OnIncomingMessage = function(state)
	local textChatMessageProperties = Instance.new("TextChatMessageProperties")
	if not (state.TextSource and game.Players:FindFirstChild(state.TextSource.Name)) then
		return textChatMessageProperties
	end

	local child = game.Players:FindFirstChild(state.TextSource.Name)
	if child:GetAttribute("Muted") == true then
		state.PrefixText = ""
		state.Text = ""
		return textChatMessageProperties
	else
		local tag = child:GetAttribute("Tag")
		local v = not child:GetAttribute("Incognito")
		if tag ~= nil and v == true and string.len(tag) > 0 then
			textChatMessageProperties.PrefixText = tag .. " " .. state.PrefixText
		end

		local chatColor = child:GetAttribute("ChatColor")
		if chatColor ~= nil then
			textChatMessageProperties.Text = string.format(
				"<font color=\"#%s\">%s</font>",
				chatColor:ToHex(),
				state.Text
			)
		end

		return textChatMessageProperties
	end
end

textChatService.MessageReceived:Connect(function(p)
	if
		p.TextSource
		and game.Players:FindFirstChild(p.TextSource.Name) == game.Players.LocalPlayer
		and game.Players.LocalPlayer:GetAttribute("Muted") == true
	then
		ChatLocal:FireSystemMessage("<font color=\"#dddddd\">You are muted.</font>")
	end
end)
return ChatLocal