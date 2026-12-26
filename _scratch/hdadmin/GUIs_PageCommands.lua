local PageCommands = {}
local HDAdminMain = _G.HDAdminMain
local commands = HDAdminMain.gui.MainFrame.Pages.Commands
local v = { models = 0, commands = commands.Commands, details = 0 }
v.models = commands.Models
v.details = commands.Details
local templateOne = v.commands.TemplateOne
local templateTwo = v.commands.TemplateTwo
local template = v.models.Template
local v2 = { "Aliases", "Undo", "Desc", "Rank", "Loop", "Tags", "Credit" }
local v3 = { "Aliases", "UnFunction", "Description", "Rank", "Loopable", "Tags", "Contributors" }
local flag = true
commands.SearchBar.Frame.TextBox.FocusLost:connect(function(_)
	if flag then
		flag = false
		local v4 = nil
		for _, v5 in pairs(v) do
			if v5.Position.X.Scale == 0 then
				v4 = v5
			end
		end

		if v4 then
			PageCommands["Create" .. v4.Name]()
		end

		wait(0.5)
		flag = true
	end
end)
local v4 = false

function PageCommands:SetupCommands(items, parent, count)
	local y = templateOne.TextLabel.TextBounds.Y
	for k, item in pairs(items) do
		if not item.SpecialColor then
			string.lower(item.Name)
			count += 1
			local tagFromId = HDAdminMain:GetModule("cf"):GenerateTagFromId(count)
			local clone = templateOne:Clone()
			clone.BackgroundColor3 = HDAdminMain:GetModule("cf"):GetLabelBackgroundColor(k)
			clone.TextLabel.TextColor3 = Color3.fromRGB(235, 235, 235)
			local flag2 = false
			if item.Prefixes[1] == HDAdminMain.settings.UniversalPrefix then
				clone.TextLabel.Text = HDAdminMain.settings.UniversalPrefix .. item.Name
				flag2 = true
			else
				clone.TextLabel.Text = HDAdminMain.pdata.Prefix .. item.Name
			end

			local textLabel = clone.TextLabel
			HDAdminMain.textService:GetTextSize(textLabel.Text, y, textLabel.Font, textLabel.AbsoluteSize)
			local v5 = {}
			for _, arg in pairs(item.Args) do
				if (not flag2 or arg ~= "player") and arg ~= "details" then
					table.insert(v5, arg == "playerarg" and "player" or arg == "userid" and "userId/username" or arg)
				end
			end

			textLabel.Text ..= "  <font transparency=\"0.5\">" .. table.concat(v5, ",  ") .. "</font>"
			clone.Name = tagFromId
			clone.Arrow.Text = "►"
			clone.Visible = true
			local clones = {}
			local textButton = Instance.new("TextButton")
			textButton.BackgroundTransparency = 1
			textButton.ZIndex = clone.ZIndex + 5
			textButton.Size = UDim2.new(1, 0, 1, 0)
			textButton.Text = ""

			local function pressButton()
				if #clones > 0 then
					parent.CanvasSize -= UDim2.new(0, 0, 0, #clones * templateTwo.AbsoluteSize.Y)
					for _, v6 in pairs(clones) do
						v6:Destroy()
					end

					clones = {}
				end

				if clone.Arrow.Text == "►" then
					clone.Arrow.Text = "▼"
					local count2 = 0
					for k2, v6 in pairs(v2) do
						local text = item[v3[k2]]
						if text and (type(text) ~= "table" and type(text) ~= "string" or #text > 0) then
							count2 += 1
							local clone2 = templateTwo:Clone()
							clone2.Name = tagFromId .. " Info" .. HDAdminMain.alphabet[count2]
							clone2.Title.Text = v6 .. ":"
							if count2 % 2 == 0 then
								clone2.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
							else
								clone2.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
							end

							local textLabel2 = clone2.TextLabel
							clone2.Parent = parent
							local prefix = HDAdminMain.pdata.Prefix
							if flag2 then
								prefix = HDAdminMain.settings.UniversalPrefix
							end

							if v6 == "Loop" then
								if text == true then
									textLabel2.Text = "Yes"
								else
									textLabel2.Text = "No"
								end
							elseif v6 == "Undo" then
								textLabel2.Text = prefix .. item.UnFunction
							elseif v6 == "Alias" then
								local v7 = {}
								for _, item2 in pairs(text) do
									table.insert(v7, prefix .. item2)
								end

								textLabel2.Text = table.concat(v7, " | ")
							elseif type(text) == "table" then
								textLabel2.Text = table.concat(text, ", ")
							elseif v6 == "Rank" then
								textLabel2.Text = item.Rank .. " (" .. item.RankName .. ")"
							else
								textLabel2.Text = text
								if v6 == "Desc" then
									local absoluteSize = clone2.Title.AbsoluteSize
									local absoluteSize2 = clone2.AbsoluteSize
									local v7 = (clone2.Title.AbsolutePosition.Y - clone2.AbsolutePosition.Y) / 2
									local absoluteSize3 = textLabel2.AbsoluteSize
									local y2 = absoluteSize3.Y
									local font = textLabel2.Font
									local vector = Vector2.new(absoluteSize3.X, absoluteSize3.Y * 100)
									local textSize = HDAdminMain.textService:GetTextSize(text, y2, font, vector)
									clone2.UIAspectRatioConstraint:Destroy()
									textLabel2.Size = UDim2.new(0, textSize.X, 0, textSize.Y)
									clone2.Title.Size = UDim2.new(0, absoluteSize.X, 0, absoluteSize.Y)
									clone2.Size = UDim2.new(
										0,
										absoluteSize2.X,
										0,
										absoluteSize2.Y + (textSize.Y - math.ceil(absoluteSize3.Y))
									)
									clone2.Title.Position = UDim2.new(clone2.Title.Position.X.Scale, 0, 0, v7)
									clone2.TextLabel.Position = UDim2.new(clone2.TextLabel.Position.X.Scale, 0, 0, v7)
								end
							end

							clone2.Visible = true
							table.insert(clones, clone2)
						end
					end

					local v6 = #clones * templateTwo.AbsoluteSize.Y
					parent.CanvasSize += UDim2.new(0, 0, 0, v6)
					if clone.AbsolutePosition.Y > parent.AbsolutePosition.Y + parent.AbsoluteSize.Y - v6 / 1.5 then
						parent.CanvasPosition += Vector2.new(0, v6)
					end
				else
					clone.Arrow.Text = "►"
				end
			end

			if HDAdminMain.device == "Mobile" then
				textButton.MouseButton1Click:Connect(function()
					pressButton()
				end)
			else
				textButton.MouseButton1Down:Connect(function()
					pressButton()
				end)
			end

			textButton.Parent = clone
			clone.Parent = parent
		end
	end

	return count
end

function PageCommands:CreateCommands()
	if not v4 then
		v4 = true
		HDAdminMain:GetModule("cf"):ClearPage(v.commands)
		local text = commands.SearchBar.Frame.TextBox.Text
		local v5 = {}
		local v6 = {}
		local v7 = 0
		for k, rank in pairs(HDAdminMain.settings.Ranks) do
			local v8 = rank[1]
			local v9 = rank[2]
			table.insert(v5, { v8, v9, {} })
			v6[v9] = k
		end

		for _, v8 in pairs(HDAdminMain.commandInfo) do
			local name = string.lower(v8.Name)
			if v8.RankName ~= "Donor" then
				local v9 = false
				if #text > 0 then
					for _, alias in pairs(v8.Aliases) do
						if string.lower(string.sub(text, 1, #alias)) == alias then
							v9 = true
							break
						end
					end
				end

				if string.match(name, text) or v9 then
					local v10 = v6[v8.RankName]
					if not v10 then
						local rank = v8.Rank
						for _, rank2 in pairs(HDAdminMain.settings.Ranks) do
							local v11 = rank2[1]
							local v12 = rank2[2]
							if rank < v11 then
								v10 = v6[v12]
								break
							end
						end
					end

					if v10 then
						table.insert(v5[v10][3], v8)
					end
				end
			end
		end

		for _, v8 in pairs(v5) do
			local _ = v8[1]
			local text2 = v8[2]
			local v9 = v8[3]
			if #v9 ~= 0 then
				local clone = templateOne:Clone()
				clone.BackgroundColor3 = Color3.fromRGB(95, 95, 95)
				clone.TextLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
				clone.TextLabel.Text = text2
				local v10 = v7 + 1
				clone.Name = HDAdminMain:GetModule("cf"):GenerateTagFromId(v10)
				clone.TextLabel.Position = clone.Arrow.Position
				clone.Arrow:Destroy()
				clone.Visible = true
				clone.Parent = v.commands
				v7 = PageCommands:SetupCommands(v9, v.commands, v10)
			end
		end

		v.commands.CanvasSize = UDim2.new(0, 0, 0, v7 * templateOne.AbsoluteSize.Y)
		coroutine.wrap(function()
			wait(0.5)
			v4 = false
		end)()
	end
end

function PageCommands:CreateModels()
	HDAdminMain:GetModule("cf"):ClearPage(v.models)
	local text = commands.SearchBar.Frame.TextBox.Text
	local v5 = {}
	for k, _ in pairs(HDAdminMain.modelNames) do
		local lowered = string.lower(k)
		if string.match(lowered, text) then
			table.insert(v5, k)
		end
	end

	table.sort(v5)
	table.insert(v5, 1, HDAdminMain.pdata.Prefix .. "insert <model>")
	for k, v6 in pairs(v5) do
		local clone = template:Clone()
		if k == 1 then
			clone.BackgroundColor3 = Color3.fromRGB(95, 95, 95)
			clone.TextLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		else
			clone.BackgroundColor3 = HDAdminMain:GetModule("cf"):GetLabelBackgroundColor(k)
			clone.TextLabel.TextColor3 = Color3.fromRGB(235, 235, 235)
		end

		clone.TextLabel.Text = v6
		clone.Name = v6
		clone.Visible = true
		clone.Parent = v.models
	end

	v.models.CanvasSize = UDim2.new(0, 0, 0, #v5 * template.AbsoluteSize.Y)
end

local v5 = {
	{
		{ 0, "Colors" }
	},
	{
		{ 0, "Qualifiers" },
		{ "Me" },
		{ "All" },
		{ "Random" },
		{ "Admins/NonAdmins" },
		{ "Friends/NonFriends" },
		{ "NBC/BC/TBC/OBC/Premium(prem)" },
		{ "R6/R15" },
		{ "Rthro/NonRthro" },
		{ "@(RankName)" },
		{ "%(TeamName)" },
		{ "#(Tag)" },
		{ "!(ToolCategory)" }
	},
	{
		{ 0, "Shortcuts" },
		{ "' (Quote) to toggle cmdbar" },
		{ "; (Semicolon) to toggle cmdbar2" }
	}
}
local v6 = nil
for k, v7 in pairs(v5) do
	if v7[1][1] == 0 and v7[1][2] == "Colors" then
		v6 = k
	end
end

for _, color in pairs(HDAdminMain.settings.Colors) do
	local v7 = color[1]
	local v8 = color[2]
	local v9 = { v8 .. " (" .. v7 .. ")" }
	table.insert(v5[v6], v9)
	table.insert(HDAdminMain.colors, v8)
end

function PageCommands:CreateDetails()
	HDAdminMain:GetModule("cf"):ClearPage(v.details)
	local count = 0
	for _, v7 in pairs(v5) do
		for k, v8 in pairs(v7) do
			local clone = template:Clone()
			if k == 1 then
				clone.BackgroundColor3 = Color3.fromRGB(95, 95, 95)
				clone.TextLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
				clone.TextLabel.Text = v8[2]
			else
				clone.BackgroundColor3 = HDAdminMain:GetModule("cf"):GetLabelBackgroundColor(k)
				clone.TextLabel.TextColor3 = Color3.fromRGB(235, 235, 235)
				clone.TextLabel.Text = v8[1]
			end

			clone.Visible = true
			clone.Parent = v.details
			count += 1
		end
	end

	v.details.CanvasSize = UDim2.new(0, 0, 0, count * template.AbsoluteSize.Y)
end

function PageCommands:UpdatePages()
	PageCommands:CreateModels()
	PageCommands:CreateDetails()
	PageCommands:CreateCommands()
end

commands.SearchBar.Refresh.Activated:Connect(function()
	PageCommands:UpdatePages()
end)
PageCommands:UpdatePages()
return PageCommands