local GameGUI = { GuiVisible = false, CurrentPopupPage = "" }
local HDAdminMain = _G.HDAdminMain
local gameGui = HDAdminMain.gameGui
local bar = gameGui.GameFrame.Center.Topbar.Bar
local content = gameGui.GameFrame.Center.Content
local center = gameGui.Popup.Center
local home = content.Home
local v = {}
local v2 = {}
local v3 = { "All" }
local coreGuiEnableds = {}

local function updateTransparency() -- 2 equivalent calls inferred from this helper
	content.Parent.BackgroundTransparency = 0.3 * HDAdminMain.guiService.PreferredTransparency
end

HDAdminMain.guiService:GetPropertyChangedSignal("PreferredTransparency"):Connect(function()
	updateTransparency() -- inferred equivalent call
end)
updateTransparency() -- inferred equivalent call
local v4 = { "", "K", "M", "B", "T" }

function abbreviate(p)
	local v5 = tostring(math.floor(p))
	return string.sub(v5, 1, (#v5 - 1) % 3 + 1) .. v4[math.floor((#v5 - 1) / 3) + 1]
end

local function createservericon(state, layoutOrder)
	local clone = gameGui.Templates.ServerIcon:Clone()
	if state.Color ~= Color3.fromRGB(51, 95, 255) then
		if state.Color == Color3.fromRGB(51, 95, 255) then
			state.Color = 0
		end

		if not state.OutlineColor then
			state.OutlineColor = 0
		end

		if state.OutlineColor == Color3.fromRGB(51, 95, 255) then
			state.OutlineColor = 0
		end

		local colorPalette = HDAdminMain:GetModule("ServerDetailsElement"):BuildColorPalette(
			state.Color,
			state.OutlineColor
		)
		clone.ServerName.TextColor3 = colorPalette.FG
		clone.UIGradient.Color = ColorSequence.new(colorPalette.BGT, colorPalette.BGT2)
		if colorPalette.PureOutline ~= Color3.fromRGB(51, 95, 255) then
			clone.UIStroke.Color = colorPalette.PureOutline
			clone.UIStroke.Enabled = true
		end
	end

	if state.Icon == 0 then
		clone.Icon.Visible = false
	else
		clone.Icon.Image = string.format("rbxthumb://type=Asset&id=%s&w=150&h=150", state.Icon)
	end

	if state.Name then
		clone.ServerName.Text = state.Name
	end

	clone.Activated:Connect(function()
		for _, child in content.ExternalServerDetails:GetChildren() do
			if child.Name == "ServerDetails" then
				child:Destroy()
			end
		end

		local create = HDAdminMain:GetModule("ServerDetailsElement"):Create(state)
		create.Parent = content.ExternalServerDetails
		GameGUI:setCurrentGuiPage("ExternalServerDetails", state)
		print(" * * * * * ")
		print(state.Name)
		print("AvgSessionTime: " .. (state.AverageSessionTime or 0))
	end)
	clone.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton3 then
			local v5 = HDAdminMain.signals.Teleport:InvokeServer({ "AC", state.AccessCode })
			GameGUI:setGuiVisible(false)
			HDAdminMain:GetModule("Messages"):Message({
				0,
				"Server",
				"",
				"",
				v5,
				Color3.new(1, 1, 1)
			})
		end
	end)
	clone.MouseEnter:Connect(function()
		HDAdminMain.tweenService:Create(
			clone.Icon,
			TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Size = UDim2.new(1, 8, 1, 8), BackgroundTransparency = 1, ImageTransparency = 1 }
		):Play()
	end)
	clone.MouseLeave:Connect(function()
		HDAdminMain.tweenService:Create(
			clone.Icon,
			TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 0, ImageTransparency = 0 }
		):Play()
	end)
	clone.LayoutOrder = layoutOrder
	clone.Name = "Server " .. layoutOrder
	clone:AddTag("Server")
	clone.Visible = true
	return clone
end

local function loadinganimation(placeholder) -- 1 equivalent call inferred from this helper
	task.spawn(function()
		while placeholder do
			local uiGradient = placeholder:FindFirstChild("UIGradient")
			if uiGradient then
				uiGradient.Offset = Vector2.new(-1, 0)
				local v5 = HDAdminMain.tweenService:Create(
					uiGradient,
					TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
					{ Offset = Vector2.new(1, 0) }
				)
				v5:Play()
				v5.Completed:Wait()
			end

			wait()
		end
	end)
end

function GameGUI:setGuiVisible(p)
	if p == true then
		if GameGUI.GuiVisible == false then
			for _, v5 in pairs(v3) do
				coreGuiEnableds[v5] = HDAdminMain.starterGui:GetCoreGuiEnabled(v5)
				HDAdminMain.starterGui:SetCoreGuiEnabled(Enum.CoreGuiType[v5], false)
			end
		end

		gameGui.Background.Visible = true
		gameGui.GameFrame.Visible = true
		gameGui.Background.BackgroundTransparency = 1
		gameGui.GameFrame.Position = UDim2.new(0, 0, 1, 0)
		local v5 = HDAdminMain.tweenService:Create(
			gameGui.Background,
			TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{
				BackgroundTransparency = HDAdminMain.isLobby and 0 or 0.3
			}
		)
		local v6 = HDAdminMain.tweenService:Create(
			gameGui.GameFrame,
			TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0, 0, 0, 0) }
		)
		v5:Play()
		v6:Play()
		GameGUI.GuiVisible = true
		HDAdminMain:GetModule("TopbarIcon2"):select()
		GameGUI:setCurrentPopupPage("Exit")
	elseif p == false then
		for _, v5 in pairs(v3) do
			local v6 = coreGuiEnableds[v5]
			if v6 then
				HDAdminMain.starterGui:SetCoreGuiEnabled(Enum.CoreGuiType[v5], v6)
			end
		end

		gameGui.Background.BackgroundTransparency = 0.5
		gameGui.GameFrame.Position = UDim2.new(0, 0, 0, 0)
		local v5 = HDAdminMain.tweenService:Create(
			gameGui.Background,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ BackgroundTransparency = 1 }
		)
		local v6 = HDAdminMain.tweenService:Create(
			gameGui.GameFrame,
			TweenInfo.new(0.9, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0, 0, 1, 0) }
		)
		v5:Play()
		v6:Play()
		GameGUI.GuiVisible = false
		HDAdminMain:GetModule("TopbarIcon2"):deselect()
	end
end

function GameGUI:setCurrentGuiPage(p, _)
	for _, frame in bar:GetChildren() do
		if frame:IsA("Frame") and frame:FindFirstChild(frame.Name) and frame[frame.Name]:IsA("ImageButton") then
			local imageLabel = frame[frame.Name]
			if p == "Cmdbar" then
				GameGUI:setGuiVisible(false)
				HDAdminMain:GetModule("CmdBar"):ToggleBar(Enum.KeyCode.Semicolon)
				return
			elseif imageLabel.Name == p then
				if imageLabel:FindFirstChild("ImageLabel") then
					imageLabel = imageLabel.ImageLabel
				end

				HDAdminMain.tweenService:Create(
					imageLabel,
					TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ ImageTransparency = 0 }
				):Play()
				if imageLabel:FindFirstChild("Ping") then
					imageLabel.Ping.Visible = false
				end
			else
				if imageLabel:FindFirstChild("ImageLabel") then
					imageLabel = imageLabel.ImageLabel
				end

				HDAdminMain.tweenService:Create(
					imageLabel,
					TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{
						ImageTransparency = imageLabel.Name == "Home" and 0.45 or 0.6
					}
				):Play()
			end
		end
	end

	for _, guiObject in content:GetChildren() do
		if guiObject:IsA("ScrollingFrame") or guiObject:IsA("Frame") then
			if guiObject.Name == p then
				guiObject.Visible = true
				guiObject.Size = UDim2.new(1, 0, 1, 0)
			else
				guiObject.Visible = false
			end
		end
	end
end

function GameGUI:setCurrentPopupPage(p, p2)
	GameGUI.CurrentPopupPage = p
	if p == "Exit" then
		content.Parent.Visible = true
		center.Parent.Visible = false
		GameGUI.CurrentPopupPage = ""
	else
		center.Parent.Title.Text = p
		for _, guiObject in center:GetChildren() do
			if guiObject:IsA("ScrollingFrame") or guiObject:IsA("Frame") then
				if guiObject.Name == p then
					guiObject.Visible = true
					HDAdminMain:GetModule("Popups"):restartPage(guiObject, p2)
				else
					guiObject.Visible = false
				end
			end
		end

		content.Parent.Visible = false
		center.Parent.Size = UDim2.new(0, 0, 0, 0)
		center.Parent.Visible = true
		HDAdminMain.tweenService:Create(
			center.Parent,
			TweenInfo.new(0.15, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Size = UDim2.new(0, 400, 0.8, 0) }
		):Play()
	end
end

function GameGUI:togglePopupPage(p, p2)
	if GameGUI.CurrentPopupPage == p then
		GameGUI:setCurrentPopupPage("Exit")
	else
		GameGUI:setCurrentPopupPage(p, p2)
	end
end

function GameGUI:initializeServerLists()
	local placeholder = content.Charts.Placeholder
	loadinganimation(placeholder) -- inferred equivalent call
	while true do
		v, v2 = HDAdminMain.signals.GetServers:InvokeServer()
		placeholder.Text = "Loading..."
		for _, child in content.Servers.List:GetChildren() do
			if child:HasTag("Server") then
				child:Destroy()
			end
		end

		for _, descendant in content.Charts:GetDescendants() do
			if descendant:HasTag("Destroy") then
				descendant:Destroy()
			end
		end

		if v then
			for k, v5 in v or {} do
				local createservericon_2 = createservericon(v5, k)
				createservericon_2.Parent = content.Servers.List
			end

			if #v2 > 1 then
				content.Charts.Topbar.Visible = true
			else
				content.Charts.Topbar.Visible = false
			end

			for k, v5 in v2 or {} do
				if v5.Name and v5.Rows then
					local clone = gameGui.Templates.ServerPage:Clone()
					clone.Name = v5.Name
					clone:AddTag("Destroy")
					clone.Parent = content.Charts.Lists
					local clone2 = gameGui.Templates.ServerPageButton:Clone()
					clone2.LayoutOrder = k
					clone2.Name = v5.Name
					clone2.Text = v5.Name
					clone2.Visible = true

					local function updateButtons(clone3)
						wait()
						for _, scrollingFrame in content.Charts.Lists:GetChildren() do
							if scrollingFrame:IsA("ScrollingFrame") then
								if scrollingFrame.Name == clone3.Name then
									scrollingFrame.Visible = true
								else
									scrollingFrame.Visible = false
								end
							end
						end

						for _, button in content.Charts.Topbar:GetChildren() do
							if button:IsA("TextButton") then
								if button.Name == clone3.Name then
									button.BackgroundTransparency = 0
								else
									button.BackgroundTransparency = 1
								end
							end
						end
					end

					if k == 1 then
						clone.Visible = true
						task.spawn(function()
							updateButtons(clone2)
						end)
					end

					clone2.Activated:Connect(function()
						updateButtons(clone2)
					end)
					clone:AddTag("Destroy")
					clone2.Parent = content.Charts.Topbar
					local v6 = 0
					for k2, row in v5.Rows do
						local clone3 = gameGui.Templates.Fieldset:Clone()
						clone3.TextLabel.Text = row.Name
						clone3.LayoutOrder = k2 + 2
						HDAdminMain.collectionService:AddTag(clone3, "Fieldset")
						clone3.Parent = clone
						clone3.Visible = true
						local clone4 = gameGui.Templates.ServersRow:Clone()
						clone4.LayoutOrder = k2 + 2 + 1
						clone4.Parent = clone
						clone4.Visible = true
						if row.Special == true then
							clone4.Size = UDim2.new(1, 0, 0, 160)
						end

						clone4.Left.Activated:Connect(function()
							HDAdminMain.tweenService:Create(
								clone4.List,
								TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
								{
									CanvasPosition = Vector2.new(clone4.List.CanvasPosition.X - 268, 0)
								}
							):Play()
						end)
						clone4.Right.Activated:Connect(function()
							HDAdminMain.tweenService:Create(
								clone4.List,
								TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
								{
									CanvasPosition = Vector2.new(clone4.List.CanvasPosition.X + 268, 0)
								}
							):Play()
						end)
						task.spawn(function()
							while clone4 and clone4.Parent ~= nil do
								if clone4.List.CanvasPosition.X == 0 then
									clone4.Left.Visible = false
								else
									clone4.Left.Visible = true
								end

								if clone4.List.CanvasPosition.X >= clone4.List.AbsoluteCanvasSize.X - clone4.List.AbsoluteWindowSize.X - 4 then
									clone4.Right.Visible = false
								else
									clone4.Right.Visible = true
								end

								wait()
							end
						end)

						if row.Servers then
							for k3, server in row.Servers do
								local createservericon_2 = createservericon(server, k3)
								createservericon_2.Parent = clone4.List
							end
						end

						v6 = k2
					end

					local clone3 = gameGui.Templates.SimpleFooterButton:Clone()
					clone3.Visible = true
					clone3.LayoutOrder = v6 + 2 + 1
					clone3.Parent = clone
					clone3.MainAction.Activated:Connect(function()
						GameGUI:setCurrentGuiPage("Servers")
					end)
				end
			end
		end

		placeholder:Destroy()
		wait(60)
	end
end

function GameGUI:initializePages()
	for _, child in content:GetChildren() do
		GameGUI:initializePage(child.Name, true)
	end
end

local userId = 0
local text = 0

function GameGUI:initializePage(p, p2)
	local children = content:GetChildren()
	for _, v5 in children do
		if p == v5.Name then
			if v5.Name == "Home" then
				local rating = home.Rating
				local fill = rating.Bar.Fill
				local percent = rating.Buttons.Percent
				local likeCount = rating.Buttons.LikeCount
				local dislikeCount = rating.Buttons.DislikeCount

				local function updaterating(list)
					local text2 = list[1]
					local text3 = list[2]
					local v6 = list[3]
					likeCount.Text = text2
					dislikeCount.Text = text3
					percent.Text = math.floor(v6) .. "%"
					HDAdminMain.tweenService:Create(
						fill,
						TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
						{
							Size = UDim2.new(v6 / 100, 0, 1, 0)
						}
					):Play()
				end

				rating.Buttons.Like.Activated:Connect(function()
					updaterating(HDAdminMain.signals.Rate:InvokeServer({ 1 }))
				end)
				rating.Buttons.Dislike.Activated:Connect(function()
					updaterating(HDAdminMain.signals.Rate:InvokeServer({ -1 }))
				end)
				local v6 = HDAdminMain:GetModule("ServerDetailsElement"):Create(HDAdminMain.currentServerData)
				v6.Parent = home
				v6.Info.MainAction.Text = "Edit"
				v6.Info.MainAction.Activated:Connect(function()
					GameGUI:setCurrentPopupPage("Appearance")
				end)

				function GameGUI:updateInfo()
					HDAdminMain:GetModule("ServerDetailsElement"):Update(v6, HDAdminMain.currentServerData)
					if HDAdminMain.pdata.Rank >= 10 then
						v6.Info.MainAction.Visible = true
					else
						v6.Info.MainAction.Visible = false
					end

					updaterating({ HDAdminMain.ratings.likes, HDAdminMain.ratings.dislikes, HDAdminMain.ratingRatio })
					if HDAdminMain.pdata.Rank >= 10 then
						bar.ServerSettings.Visible = true
						bar.Bar.Visible = true
					else
						bar.ServerSettings.Visible = false
					end

					if
						HDAdminMain.pdata.ShowCmdbarButton == 2
						or HDAdminMain.pdata.ShowCmdbarButton == 1 and HDAdminMain.pdata.Rank > 0
					then
						bar.Cmdbar.Visible = true
					else
						bar.Cmdbar.Visible = false
					end

					content.Boosting.Boost.TopFrame.Icon.Counter.Text = HDAdminMain.boosts or 0
					local joinCode = HDAdminMain.joinCode
					for _, frame in home.JoinCode.Display:GetChildren() do
						if frame:IsA("Frame") then
							frame:Destroy()
						end
					end

					home.Fieldset2.Visible = joinCode ~= "!"
					home.JoinCode.Visible = joinCode ~= "!"
					if HDAdminMain.serverAccess == "Locked" then
						local clone = home.JoinCode.Template:Clone()
						clone.TextLabel.Text = "🔒"
						clone.Parent = home.JoinCode.Display
						clone.LayoutOrder = 1
						clone.Visible = true
					else
						for i = 1, string.len(joinCode) do
							local clone = home.JoinCode.Template:Clone()
							clone.TextLabel.Text = string.sub(joinCode, i, i)
							clone.Parent = home.JoinCode.Display
							clone.LayoutOrder = i
							clone.Visible = true
						end
					end

					if HDAdminMain.pdata.BoostCredits == 0 then
						content.Boosting.Boost.CreditAmount.Text = "You don't have any 🎟 credits."
					else
						content.Boosting.Boost.CreditAmount.Text = "You have 🎟 " .. HDAdminMain.pdata.BoostCredits .. " credits."
					end

					for _, frame in content.Boosting.Boost.Boosters:GetChildren() do
						if frame:IsA("Frame") then
							frame:Destroy()
						end
					end

					content.Boosting.Boost.Title3.Visible = false
					local v7 = 4
					for k, booster in pairs(HDAdminMain.boosters) do
						content.Boosting.Boost.Title3.Visible = true
						local quantity = booster.quantity
						local username = booster.username
						local clone = content.Boosting.Templates.Template:Clone()
						clone.Username.Text = username
						clone.Quantity.Text = quantity
						clone.Icon.Image = HDAdminMain:GetModule("cf"):GetUserImage(k)
						clone.LayoutOrder = quantity * -1
						clone.Name = username
						clone.Visible = true
						clone.Parent = content.Boosting.Boost.Boosters
						if booster.leader == true then
							clone.LayoutOrder -= 1
						end

						v7 += 1
					end

					content.Boosting.Boost.Boosters.Size = UDim2.new(1, 0, 0, v7 * 44)
					local uiListLayout = content.Boosting.Boost.UIListLayout
					content.Boosting.CanvasSize = UDim2.new(0, 0, 0, uiListLayout.AbsoluteContentSize.Y)
				end
			elseif v5.Name == "Friends" then
				v5.List.Frame.Join.Activated:Connect(function()
					local v6 = HDAdminMain.signals.Teleport:InvokeServer({
						"JC",
						string.upper(v5.List.Frame.TextBox.Text)
					})
					GameGUI:setGuiVisible(false)
					HDAdminMain:GetModule("Messages"):Message({
						0,
						"Server",
						"",
						"",
						v6,
						Color3.new(1, 1, 1)
					})
				end)

				if HDAdminMain.socialService:CanSendGameInviteAsync(game.Players.LocalPlayer) then
					v5.List.InviteButton.MainAction.Activated:Connect(function()
						GameGUI:setGuiVisible(false)
						HDAdminMain.socialService:PromptGameInvite(game.Players.LocalPlayer)
					end)
				else
					v5.List.InviteButton.Visible = false
				end

				v5.List.FavoriteButton.MainAction.Activated:Connect(function()
					GameGUI:setGuiVisible(false)
					local AvatarEditorService = game:GetService("AvatarEditorService")
					AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
				end)
				v5.List.JoinCommunityButton.MainAction.Activated:Connect(function()
					GameGUI:setGuiVisible(false)
					local GroupService = game:GetService("GroupService")
					GroupService:PromptJoinAsync(34246535)
				end)
				local v6 = {
					"MaS hits different with friends!",
					"Playing MaS solo? You're missing out.",
					"The magic of MaS? Your friends!",
					"Don’t play alone.",
					"Bring the <i>gang</i>"
				}
				v5.List.InviteButton.RandomText.Text = v6[math.random(1, #v6)]
				task.spawn(function()
					local count = 0
					while true do
						local v7 = HDAdminMain.signals.GetFriends:InvokeServer(game.Players.LocalPlayer:GetFriendsOnline())
						for _, frame in v5.List.List:GetChildren() do
							if frame:IsA("Frame") and frame.Name == "Friend" then
								frame:Destroy()
							end
						end

						if HDAdminMain.isStudio then
							v5.List.InviteButton.RandomText.Text = v6[math.random(1, #v6)]
							v7 = {
								{
									Name = "Ultra",
									ReservedServerAccessCode = "",
									UserId = 251824747
								},
								{
									Name = "Creativity",
									ReservedServerAccessCode = "",
									UserId = 495103472
								}
							}
						end

						v5.List.List.Size = UDim2.new(1, 0, 0, #v7 * 34 + 6)
						if #v7 == 0 then
							v5.List.List.Visible = false
						else
							v5.List.List.Visible = true
						end

						for k, v8 in v7 do
							local clone = gameGui.Templates.Friend:Clone()
							clone.Name = "Friend"
							clone.LayoutOrder = k
							clone.Text.Text = v8.Name
							clone.Icon.Image = "rbxthumb://type=AvatarHeadShot&id=" .. v8.UserId .. "&w=48&h=48"
							clone.Join.Activated:Connect(function()
								local v9 = HDAdminMain.signals.Teleport:InvokeServer({
									"AC",
									v8.ReservedServerAccessCode
								})
								GameGUI:setGuiVisible(false)
								HDAdminMain:GetModule("Messages"):Message({
									0,
									"Server",
									"",
									"",
									v9,
									Color3.new(1, 1, 1)
								})
							end)
							clone.Parent = v5.List.List
							clone.Visible = true
						end

						if count == 0 and #v7 > 0 then
							bar.Friends.Friends.Ping.Visible = true
							count += 1
						end

						if HDAdminMain.isStudio then
							wait(5)
						else
							wait(30)
						end
					end
				end)
			elseif v5.Name == "Boosting" then
				for _, frame in v5.Boost.Offers:GetChildren() do
					if
						frame:IsA("Frame")
						and frame:GetAttribute("BoostOfferID")
						and frame:GetAttribute("BoostAmount")
					then
						local boostOfferID = frame:GetAttribute("BoostOfferID")
						local boostAmount = frame:GetAttribute("BoostAmount")
						frame.Stars.Activated:Connect(function()
							HDAdminMain.signals.UseBoostCredits:InvokeServer({ boostAmount })
							HDAdminMain:GetModule("cf"):RetrieveData()
						end)
						frame.Buy.Activated:Connect(function()
							HDAdminMain.marketplaceService:PromptProductPurchase(game.Players.LocalPlayer, boostOfferID)
							HDAdminMain:GetModule("cf"):RetrieveData()
						end)
						local success, result = pcall(function()
							return HDAdminMain.marketplaceService:GetProductInfo(boostOfferID, Enum.InfoType.Product)
						end)

						if success then
							frame.Buy.Text = result.PriceInRobux .. " R$"
						end
					end
				end
			elseif v5.Name == "Report" then
				local flag = false
				for _, button in v5.ReportType:GetChildren() do
					if button:IsA("TextButton") and button:FindFirstChild("UIStroke") and tonumber(button.Name) then
						if tonumber(button.Name) == (v5.ReportPlayer.Visible == true and 2 or 1) then
							button.UIStroke.Enabled = true
						else
							button.UIStroke.Enabled = false
						end

						if p2 then
							button.Activated:Connect(function()
								v5.ReportPlayer.Visible = tonumber(button.Name) == 2
								v5.Fieldset2.Visible = v5.ReportPlayer.Visible
								GameGUI:initializePage("Report")
							end)
						end
					end
				end

				for _, button in v5.ReportPlayer:GetChildren() do
					if button:IsA("TextButton") then
						button:Destroy()
					end
				end

				for _, player in game.Players:GetPlayers() do
					local clone = gameGui.Templates.ReportPlayer:Clone()
					clone.Text = player.Name
					clone.ImageLabel.Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=48&h=48"
					clone.Parent = v5.ReportPlayer
					if userId == player.UserId then
						clone.UIStroke.Enabled = true
					else
						clone.UIStroke.Enabled = false
					end

					clone.Activated:Connect(function()
						userId = player.UserId
						GameGUI:initializePage("Report")
					end)
					clone.Visible = true
				end

				for _, button in v5.ReportCategory:GetChildren() do
					if button:IsA("TextButton") and button:FindFirstChild("UIStroke") then
						if p2 and button.Name == "1" then
							text = button.Text
						end

						if text == button.Text then
							button.UIStroke.Enabled = true
						else
							button.UIStroke.Enabled = false
						end

						if p2 then
							button.Activated:Connect(function()
								if button.Text == "Abuse" then
									GameGUI:setCurrentPopupPage("AbuseReport")
									return
								end

								text = button.Text
								GameGUI:initializePage("Report")
							end)
						end
					end
				end

				v5.ReportPlayer.Size = UDim2.new(1, 0, 0, math.ceil(#game.Players:GetPlayers() / 2) * 40 + 8)
				if p2 then
					v5.ReportButton.Activated:Connect(function()
						if flag then
							return
						end

						flag = true
						v5.ReportButton.BackgroundColor3 = Color3.fromRGB(192, 192, 192)
						v5.ReportButton.Text = "Loading..."
						local v6 = HDAdminMain.signals.Report:InvokeServer({
							v5.ReportPlayer.Visible and userId or 0,
							text,
							v5.ReportReason.TextBox.Text
						})
						v5.ReportButton.Text = tostring(v6) or "Error"
						wait(3)
						v5.ReportButton.BackgroundColor3 = Color3.fromRGB(51, 95, 255)
						v5.ReportButton.Text = "Report"
						flag = false
					end)
				end
			elseif v5.Name == "ServerSettings" then
				local content2 = v5.Content
				for _, button in content2:GetChildren() do
					if button:IsA("TextButton") and button:FindFirstChild("OpenPopupPage") then
						local value = button.OpenPopupPage.Value
						button.Activated:Connect(function()
							GameGUI:setCurrentPopupPage(value)
						end)
					end
				end

				task.spawn(function()
					while wait(10) do
						if HDAdminMain.commandRanks.serversettings > HDAdminMain.pdata.Rank then
							content2.Visible = false
							v5.Access.Visible = true
						else
							content2.Visible = true
							v5.Access.Visible = false
						end
					end
				end)
			elseif v5.Name == "Charts" then
				task.spawn(function()
					GameGUI:initializeServerLists()
				end)
			else
				local _ = v5.Name == "ExternalServerDetails"
			end
		end
	end
end

function GameGUI:initializeGui()
	gameGui.Enabled = false

	local function updatesize()
		local absoluteSize = gameGui.AbsoluteSize
		for _, uiSizeConstraint in gameGui:GetDescendants() do
			if uiSizeConstraint:HasTag("Fit") and uiSizeConstraint:IsA("UISizeConstraint") then
				uiSizeConstraint.MaxSize = Vector2.new(absoluteSize.X - 12, tonumber("inf"))
			end
		end
	end

	local function changeTextSize(instance) -- 2 equivalent calls inferred from this helper
		if instance:FindFirstChild("TextLabel") then
			instance.TextLabel.Size = UDim2.new(0, instance.TextLabel.TextBounds.X + 14, 1, 0)
		end
	end

	local function setupFieldset(instance)
		if instance:FindFirstChild("TextLabel") then
			changeTextSize(instance) -- inferred equivalent call
			instance.TextLabel:GetPropertyChangedSignal("Text"):Connect(function()
				changeTextSize(instance) -- inferred equivalent call
			end)
		end
	end

	for _, instance in gameGui:GetDescendants() do
		if HDAdminMain.collectionService:HasTag(instance, "Fieldset") then
			setupFieldset(instance)
		end
	end

	gameGui.DescendantAdded:Connect(function(descendant)
		if HDAdminMain.collectionService:HasTag(descendant, "Fieldset") then
			setupFieldset(descendant)
		end
	end)

	for _, child in bar:GetChildren() do
		local button = child:FindFirstChild(child.Name)
		if button and button:IsA("ImageButton") then
			button.Activated:Connect(function()
				GameGUI:setCurrentGuiPage(button.Name)
			end)
		end
	end

	bar.Parent.MainAction.Activated:Connect(function()
		if not HDAdminMain.isLobby then
			GameGUI:setCurrentPopupPage("Return")
			return
		end

		local v5 = HDAdminMain.signals.CreateServer:InvokeServer()
		GameGUI:setGuiVisible(false)
		HDAdminMain:GetModule("Messages"):Message({ 0, "Server", "", "", v5, Color3.new(1, 1, 1) })
	end)
	gameGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatesize)
	updatesize()
	local v5
	if HDAdminMain.isLobby then
		GameGUI:setCurrentGuiPage("Charts")
		GameGUI:setGuiVisible(true)
		gameGui.Background.BackgroundColor3 = Color3.fromRGB(18, 19, 20)
		bar.UIPadding.PaddingLeft = UDim.new(0, -4)
		v5 = { "Home", "Bar", "Boosting", "ServerSettings", "Report" }
	else
		GameGUI:setCurrentGuiPage("Home")
		bar.Parent.MainAction.Text = "Lobby"
		v5 = { "Charts" }
	end

	for _, child in bar:GetChildren() do
		if table.find(v5, child.Name) then
			child.Visible = false
		end
	end

	content.Parent.Close.Activated:Connect(function()
		GameGUI:setCurrentGuiPage("Home")
	end)
	center.Parent.Close.Activated:Connect(function()
		GameGUI:setCurrentPopupPage("Exit")
	end)
	content.Report.ReportPlayer.Visible = false
	content.Report.Fieldset2.Visible = false
	GameGUI:initializePages()
end

GameGUI:initializeGui()
gameGui.Enabled = true
return GameGUI