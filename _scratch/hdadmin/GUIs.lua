local GUIs = {}
local HDAdminMain = _G.HDAdminMain
local v = {
	Credits = { "Credits" },
	Commands = { "Commands", "Models", "Details" },
	Admin = { "Server Ranks", "Rank List", "Banland" },
	Settings = { "Custom" },
	Cmdbars = { "Custom" }
}
local mainFrame = HDAdminMain.gui.MainFrame
local pages = mainFrame.Pages
local home = pages.Home

local function displayHomeArrowIcons(visible)
	for _, child in pairs(mainFrame.Pages.Home:GetChildren()) do
		if child:FindFirstChild("Arrow") then
			child.Arrow.Visible = visible
		end
	end
end

local function updateDragBar()
	if home.Name == "Home" then
		mainFrame.DragBar.Title.Text = "HD Admin"
		mainFrame.DragBar.Back.Visible = false
		mainFrame.DragBar.Title.Position = UDim2.new(0.04, 0, 0.15, 0)
		displayHomeArrowIcons(true)
	else
		if home.Name == "Settings" then
			mainFrame.DragBar.Title.Text = "TWEAKS"
		else
			mainFrame.DragBar.Title.Text = string.upper(home.Name)
		end

		mainFrame.DragBar.Back.Visible = true
		mainFrame.DragBar.Title.Position = UDim2.new(0.15, 0, 0.15, 0)
		displayHomeArrowIcons(false)
	end
end

local function tweenPages(udim, p, p2)
	local tweenInfo = TweenInfo.new(p2 and 0 or 0.3, Enum.EasingStyle.Quad)
	local v2 = home
	local v3 = HDAdminMain.tweenService:Create(home, tweenInfo, { Position = udim })
	local v4 = HDAdminMain.tweenService:Create(p, tweenInfo, { Position = UDim2.new(0, 0, 0, 0) })
	if p.Name == "Home" then
		p.Position = UDim2.new(-1, 0, 0, 0)
	else
		p.Position = UDim2.new(1, 0, 0, 0)
		if p.Name == "Admin" then
			spawn(function()
				HDAdminMain:GetModule("PageAdmin"):UpdatePages()
			end)
		end
	end

	p.Visible = true
	v3:Play()
	v4:Play()
	home = p
	updateDragBar()
	v4.Completed:Wait()
	v2.Visible = false
end

mainFrame.Visible = false
local flag = true
for _, button in pairs(pages.Home:GetChildren()) do
	if button:IsA("TextButton") then
		local fade = button.Fade

		local function pressButton() -- 2 equivalent calls inferred from this helper
			if flag then
				flag = false
				local child = pages:FindFirstChild(button.Name)
				if child then
					tweenPages(UDim2.new(-1, 0, 0, 0), child)
				end

				flag = true
			end
		end

		if HDAdminMain.device == "Mobile" then
			button.MouseButton1Up:Connect(function()
				pressButton() -- inferred equivalent call
			end)
		else
			button.MouseButton1Down:Connect(function()
				pressButton() -- inferred equivalent call
			end)
		end

		button.InputBegan:Connect(function(_)
			if not button.RankBlocker.Visible then
				HDAdminMain.tweenService:Create(fade, TweenInfo.new(0.2), {
					BackgroundTransparency = 0.8
				}):Play()
			end
		end)
		button.InputEnded:Connect(function(_)
			HDAdminMain.tweenService:Create(fade, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		end)
	end
end

local function navigateNewPage(child, p, p2, p3, p4)
	local tweenInfo = TweenInfo.new(p4 and 0 or 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local v2 = v[child.Name]
	local scrollingFrame
	if tonumber(p) then
		scrollingFrame = child[v2[p]]
	else
		scrollingFrame = nil
	end

	local scrollingFrame2 = child[v2[p2]]
	if scrollingFrame and scrollingFrame:IsA("ScrollingFrame") then
		scrollingFrame.ScrollBarImageTransparency = 1
	end

	if scrollingFrame2:IsA("ScrollingFrame") then
		scrollingFrame2.ScrollBarImageTransparency = 0
	end

	local searchBar = child:FindFirstChild("SearchBar")
	if searchBar then
		if scrollingFrame2.Size.Y.Scale < 0.85 then
			searchBar.Visible = true
		else
			searchBar.Visible = false
		end
	end

	for _, v3 in pairs(v2) do
		local v4 = child[v3]
		if v4 ~= scrollingFrame2 and v4 ~= scrollingFrame then
			v4.Position = UDim2.new(-2, 0, v4.Position.Y.Scale, 0)
		end
	end

	local v3 = p3 == "Right" and 1 or p3 == "Left" and -1 or nil
	local v4 = v3 * -1
	child.NavigateButtons.TextLabel.Text = string.upper(scrollingFrame2.Name)
	scrollingFrame2.Position = UDim2.new(v3, 0, scrollingFrame2.Position.Y.Scale, scrollingFrame2.Position.Y.Offset)
	HDAdminMain.tweenService:Create(scrollingFrame2, tweenInfo, {
		Position = UDim2.new(0, 0, scrollingFrame2.Position.Y.Scale, 0)
	}):Play()
	if scrollingFrame then
		local v5 = HDAdminMain.tweenService:Create(scrollingFrame, tweenInfo, {
			Position = UDim2.new(v4, 0, scrollingFrame.Position.Y.Scale, 0)
		})
		v5:Play()
		spawn(function()
			v5.Completed:Wait()
			if scrollingFrame.Position.X.Scale == v4 then
				scrollingFrame.Position = UDim2.new(-2, 0, scrollingFrame.Position.Y.Scale, 0)
			end
		end)
	end
end

for _, child in pairs(pages:GetChildren()) do
	if child:FindFirstChild("NavigateButtons") then
		local v2 = v[child.Name]
		local v3 = 0
		local v4 = 1
		for k, v5 in pairs(v2) do
			local v6 = child[v5]
			if k == 1 then
				child.NavigateButtons.TextLabel.Text = string.upper(v5)
			else
				v3 = 1
			end

			v6.Position = UDim2.new(v3, 0, v6.Position.Y.Scale, 0)
			v6.Visible = true
		end

		for _, button in pairs(child.NavigateButtons:GetChildren()) do
			if button:IsA("TextButton") then
				button.MouseButton1Down:Connect(function()
					local v5 = v4
					if button.Name == "Right" then
						v4 += 1
						if v4 > #v2 then
							v4 = 1
						end
					elseif button.Name == "Left" then
						v4 -= 1
						if v4 < 1 then
							v4 = #v2
						end
					end

					navigateNewPage(child, v5, v4, button.Name)
				end)
			end
		end
	end
end

for _, button in pairs(mainFrame.DragBar:GetChildren()) do
	if button:IsA("TextButton") then
		button.MouseButton1Down:Connect(function()
			if flag then
				flag = false
				if button.Name == "Minimise" then
					if button.TextLabel.Text == "-" then
						HDAdminMain.tweenService:Create(pages, TweenInfo.new(0.5), {
							Position = UDim2.new(0, 0, -0.8, 0)
						}):Play()
						button.TextLabel.Text = "+"
					else
						pages.Parent.Visible = true
						HDAdminMain.tweenService:Create(pages, TweenInfo.new(0.5), {
							Position = UDim2.new(0, 0, 0.1, 0)
						}):Play()
						button.TextLabel.Text = "-"
					end
				elseif button.Name == "Close" then
					GUIs:CloseMainFrame()
				elseif button.Name == "Back" then
					tweenPages(UDim2.new(1, 0, 0, 0), pages.Home)
				end

				flag = true
			end
		end)
	end
end

function GUIs:OpenMainFrame()
	HDAdminMain:GetModule("TopbarIcon"):select()
end

function GUIs:CloseMainFrame()
	HDAdminMain:GetModule("TopbarIcon"):deselect()
end

GUIs:CloseMainFrame()
updateDragBar()

function GUIs:ShowSpecificPage(p, p2)
	for _, child in pairs(pages:GetChildren()) do
		if child.Name == p then
			if home == child then
				child.Visible = true
			else
				tweenPages(UDim2.new(-1, 0, 0, 0), child, true)
			end

			local v2 = v[child.Name]
			if v2 then
				local v3 = nil
				local v4 = nil
				for k, v5 in pairs(v2) do
					local v6 = child[v5]
					if v6.Name == p2 then
						v4 = k
					elseif v6.Position.X.Scale == 0 then
						v3 = k
					end
				end

				if v3 == nil then
					for i = 1, #v2 do
						if i ~= v4 then
							v3 = i
						end
					end
				end

				if p == "Admin" and home.Name == "Admin" then
					spawn(function()
						HDAdminMain:GetModule("PageAdmin"):UpdatePages()
					end)
				end

				GUIs:OpenMainFrame()
				if child:FindFirstChild("NavigateButtons") then
					navigateNewPage(child, v3, v4, "Left", true)
				end
			end
		else
			child.Visible = false
		end
	end
end

local function showLoading(child, p) -- 6 equivalent calls inferred from this helper
	if p then
		child.LoadingButton.Visible = true
		child.MainButton.Visible = false
	else
		child.LoadingButton.Visible = false
		child.MainButton.Visible = true
	end
end

for _, child in pairs(HDAdminMain.warnings:GetChildren()) do
	child.CloseX.MouseButton1Down:Connect(function()
		HDAdminMain.warnings.Visible = false
	end)
	local mainButton = child:FindFirstChild("MainButton")
	if mainButton then
		local flag2 = true
		mainButton.MouseButton1Down:Connect(function()
			if flag2 then
				flag2 = false
				if child.Name == "BuyFrame" then
					local value = mainButton.ProductId.Value
					if mainButton.ProductType.Value == "Gamepass" then
						HDAdminMain.marketplaceService:PromptGamePassPurchase(HDAdminMain.player, value)
					else
						HDAdminMain.marketplaceService:PromptPurchase(HDAdminMain.player, value)
					end
				elseif child.Name == "UnBan" then
					showLoading(child, true) -- inferred equivalent call
					HDAdminMain.signals.RequestCommand:InvokeServer(HDAdminMain.pdata.Prefix .. "undirectban " .. child.PlrName.Text)
					HDAdminMain:GetModule("PageAdmin"):CreateBanland()
					showLoading(child, false) -- inferred equivalent call
					HDAdminMain.warnings.Visible = false
				elseif child.Name == "PermRank" then
					showLoading(child, true) -- inferred equivalent call
					local text = child.PlrName.Text
					local v2 = { HDAdminMain:GetModule("cf"):GetUserId(text), text }
					HDAdminMain.signals.RemovePermRank:InvokeServer(v2)
					HDAdminMain:GetModule("PageAdmin"):CreateRanks()
					showLoading(child, false) -- inferred equivalent call
					HDAdminMain.warnings.Visible = false
				elseif child.Name == "Teleport" then
					showLoading(child, true) -- inferred equivalent call
					local value = child.MainButton.PlaceId.Value
					HDAdminMain.teleportService:Teleport(value)
					HDAdminMain.teleportService.TeleportInitFailed:Wait()
					showLoading(child, false) -- inferred equivalent call
				end

				flag2 = true
			end
		end)
	end
end

HDAdminMain.warnings.Visible = false
local _ = { "About", "Commands", "Special", "Admin", "Settings", "Cmdbars" }

function GUIs:DisplayPagesAccordingToRank(_)
	for childName, v2 in pairs(HDAdminMain.settings.RankRequiredToViewPage) do
		local child = pages.Home:FindFirstChild(childName)
		local v3 = tonumber(v2) or 0
		if child then
			if HDAdminMain.pdata.Rank < v3 then
				child.RankBlocker.Visible = true
				local rankName = HDAdminMain:GetModule("cf"):GetRankName(v3)
				child.RankBlocker.TextLabel.Text = rankName .. "+"
			else
				child.RankBlocker.Visible = false
			end
		end
	end
end

local menuTemplates = HDAdminMain.gui.MenuTemplates
for _, frame in pairs(menuTemplates:GetChildren()) do
	if frame:IsA("Frame") then
		frame.Visible = false
	end
end

return GUIs