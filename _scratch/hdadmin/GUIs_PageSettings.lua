local HDAdminMain = _G.HDAdminMain
local v = { custom = HDAdminMain.gui.MainFrame.Pages.Settings.Custom }
local themeColors = HDAdminMain.settings.ThemeColors or {
	{ "Red", Color3.fromRGB(150, 0, 0) },
	{ "Orange", Color3.fromRGB(150, 75, 0) },
	{ "Brown", Color3.fromRGB(120, 80, 30) },
	{ "Yellow", Color3.fromRGB(130, 120, 0) },
	{ "Green", Color3.fromRGB(0, 120, 0) },
	{ "Blue", Color3.fromRGB(0, 100, 150) },
	{ "Purple", Color3.fromRGB(100, 0, 150) },
	{ "Pink", Color3.fromRGB(150, 0, 100) },
	{ "Black", Color3.fromRGB(60, 60, 60) }
}
local aspectRatio = 6.1 / #themeColors
local abThemeSelection = v.custom["AB ThemeSelection"]

local function updateThemeSelection(p, p2)
	if p == nil then
		for _, themeColor in pairs(themeColors) do
			if themeColor[1] == HDAdminMain.pdata.Theme then
				p = themeColor[1]
				p2 = themeColor[2]
				break
			end
		end
	end

	if p then
		local parents = {}
		for _, boolValue in pairs(HDAdminMain.gui:GetDescendants()) do
			if boolValue:IsA("BoolValue") and boolValue.Name == "Theme" then
				table.insert(parents, boolValue.Parent)
			end
		end

		for _, label in pairs(parents) do
			local color
			if label.Theme.Value then
				local hsv, v2, v3 = Color3.toHSV(p2)
				color = Color3.fromHSV(hsv, v2, v3 * 1.35)
			else
				color = p2
			end

			if label:IsA("TextLabel") then
				local hsv, v2, v3 = Color3.toHSV(p2)
				label.TextColor3 = Color3.fromHSV(hsv, v2, v3 * 2)
			else
				label.BackgroundColor3 = color
			end
		end

		for _, button in pairs(abThemeSelection:GetChildren()) do
			if button:IsA("TextButton") then
				if button.Name == p then
					button.BorderSizePixel = 1
				else
					button.BorderSizePixel = 0
				end
			end
		end
	end
end

local flag = true
for _, themeColor in pairs(themeColors) do
	local name = themeColor[1]
	local backgroundColor = themeColor[2]
	local clone = abThemeSelection.ThemeTemplate:Clone()
	clone.Name = name
	clone.UIAspectRatioConstraint.AspectRatio = aspectRatio
	clone.BackgroundColor3 = backgroundColor
	clone.MouseButton1Down:Connect(function()
		if flag then
			flag = false
			HDAdminMain.signals.ChangeSetting:InvokeServer({ "Theme", name })
			updateThemeSelection(name, backgroundColor)
			flag = true
		end
	end)
	clone.Visible = true
	clone.Parent = abThemeSelection
end

local function updateSettings()
	for _, child in pairs(v.custom:GetChildren()) do
		local v2 = string.sub(child.Name, 5)
		if child:FindFirstChild("SettingValue") then
			child.SettingName.TextLabel.Text = v2 .. ":"
			local v3 = HDAdminMain.pdata[v2]
			if v2 == "ShowCmdbarButton" then
				child.SettingValue.TextButton.Text = ({ "When ranked", "Always", "Never" })[HDAdminMain.pdata.ShowCmdbarButton]
			else
				child.SettingValue.TextBox.Text = tostring(v3)
				local v4 = nil
				local v5 = nil
				if string.sub(v2, 1, 5) == "Error" then
					v4 = "Error"
					v5 = 6
				elseif string.sub(v2, 1, 6) == "Notice" then
					v4 = "Notice"
					v5 = 7
				end

				if v4 then
					local v6 = HDAdminMain.audio[v4]
					local v7 = string.sub(v2, v5)
					if v7 == "SoundId" then
						v3 = "rbxassetid://" .. v3
					end

					v6[v7] = v3
				end
			end
		end
	end

	updateThemeSelection()
end

for _, child in pairs(v.custom:GetChildren()) do
	local v2 = string.sub(child.Name, 5)
	if child:FindFirstChild("SettingValue") then
		local flag2 = true
		if v2 == "ShowCmdbarButton" then
			local v3 = { "When ranked", "Always", "Never" }
			child.SettingValue.TextButton.MouseButton1Down:Connect(function()
				if flag2 then
					local v4 = HDAdminMain.pdata[v2] + 1
					local v5 = #v3 < v4 and 1 or v4
					HDAdminMain.signals.ChangeSetting:InvokeServer({ v2, v5 })
					updateSettings()
				end
			end)
		else
			local textBox = child.SettingValue.TextBox
			local textLabel = child.SettingValue.TextLabel
			child.SettingValue.TextBox.FocusLost:connect(function(_)
				if flag2 then
					local text = child.SettingValue.TextBox.Text
					flag2 = false
					textBox.Visible = false
					textLabel.Visible = true
					textLabel.Text = "Loading..."
					local text2 = HDAdminMain.signals.ChangeSetting:InvokeServer({ v2, text })
					if text2 == "Success" then
						updateSettings()
						local v3 = string.sub(v2, 1, 5)
						local v4 = v3 ~= "Error" and v3 ~= "Alert" and "Notice" or v3
						if v2 == "Prefix" then
							HDAdminMain:GetModule("PageCommands"):CreateCommands()
						end

						local v5 = "Successfully changed '" .. v2 .. "' to '" .. text .. "'"
						if v4 == "Alert" then
							HDAdminMain:GetModule("cf"):CreateNewCommandMenu(
								"settings",
								{ "Settings Alert", v5 },
								8,
								true
							)
						else
							HDAdminMain:GetModule("Notices"):Notice(v4, "Settings", v5)
						end
					else
						textLabel.Text = text2
						wait(1)
					end

					textBox.Visible = true
					textLabel.Visible = false
					child.SettingValue.TextBox.Text = tostring(HDAdminMain.pdata[v2])
					flag2 = true
				end
			end)
		end
	end
end

updateSettings()
local axRestore = v.custom["AX Restore"]
local loading = axRestore.Loading
local v2 = 0
axRestore.MouseButton1Down:Connect(function()
	if v2 < 2 then
		local hsv, v3, v4 = Color3.toHSV(axRestore.BackgroundColor3)
		loading.BackgroundColor3 = Color3.fromHSV(hsv, v3, v4 * 0.5)
		loading.Visible = true
		if v2 == 0 then
			v2 = 1
			loading.Blocker.Visible = false
			loading.TextLabel.Text = "Confirm?"
			wait(1)
		elseif v2 == 1 then
			v2 = 2
			loading.Blocker.Visible = true
			loading.TextLabel.Text = "Loading..."
			local text = HDAdminMain.signals.RestoreDefaultSettings:InvokeServer()
			if text == "Success" then
				updateSettings()
				HDAdminMain:GetModule("PageCommands"):CreateCommands()
				local formatNotice = HDAdminMain:GetModule("cf"):FormatNotice("RestoreDefaultSettings")
				HDAdminMain:GetModule("Notices"):Notice("Notice", formatNotice[1], formatNotice[2])
			else
				axRestore.TextLabel.Text = text
			end

			wait(1)
		end

		v2 = 0
		loading.Visible = false
		loading.Blocker.Visible = false
	end
end)
local a0Space = v.custom["A0 Space"]
local azSpace = v.custom["AZ Space"]
v.custom.CanvasSize = UDim2.new(
	0,
	0,
	0,
	azSpace.AbsolutePosition.Y - a0Space.AbsolutePosition.Y + azSpace.AbsoluteSize.Y * 1
)
return {}