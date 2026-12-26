local PageCredits = {}
local HDAdminMain = _G.HDAdminMain
local loadModule = HDAdminMain.loadModule
local cf = loadModule("cf")
local Credits = loadModule("Credits")
loadModule("Updates")
local credits = HDAdminMain.gui.MainFrame.Pages.Credits
local updates = credits.Updates
local credits2 = credits.Credits
local template = updates.Template
template.Visible = false
local template2 = credits2.Template
template2.Visible = false

function PageCredits.UpdateContributors(_)
	local v = {}
	for k, contributor in pairs(HDAdminMain.infoOnAllCommands.Contributors) do
		table.insert(v, { k, contributor })
	end

	table.sort(v, function(a, b)
		return a[2] > b[2]
	end)

	for _, v2 in pairs(v) do
		local v3 = {
			v2[1],
			{ "Commands: " .. v2[2] }
		}
		table.insert(Credits[3], v3)
	end
end

function PageCredits.CreateCredits(_)
	cf:ClearPage(credits2)
	local total = 0
	for _, credit in pairs(Credits) do
		local aspectRatio = 6
		for k, v in pairs(credit) do
			local clone
			if k == 1 then
				clone = template:Clone()
				aspectRatio = v[1]
				clone.BackgroundColor3 = Color3.fromRGB(95, 95, 95)
				clone.TextLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
				clone.TextLabel.Text = v[2]
				clone.Parent = credits2
			else
				clone = template2:Clone()
				clone.Parent = credits2
				clone.UIAspectRatioConstraint.AspectRatio = aspectRatio
				clone.BackgroundColor3 = cf:GetLabelBackgroundColor(k)
				clone.PlrName.Text = v[1]
				for i = 1, 3 do
					local child = clone:FindFirstChild("Desc" .. i)
					if child then
						local text = v[2][i]
						if text then
							child.Text = text
						else
							child.Text = ""
						end

						local v2, v3, v4
						if aspectRatio <= 5 then
							v2 = (i - 1) * 0.25 + 0.33
							v3 = 0.255
							v4 = 0.31
						else
							v2 = (i - 1) * 0.25 + 0.36
							v3 = 0.26
							v4 = 0.32
						end

						child.Position = UDim2.new(0, 1.15, v2, 0)
						child.Size = UDim2.new(0.75, 0, v3, 0)
						clone.PlrName.Position = UDim2.new(
							0,
							1.15,
							clone.PlrName.Position.Y.Scale,
							clone.PlrName.Position.Y.Offset
						)
						clone.PlrName.Size = UDim2.new(0.75, 0, v4, 0)
					end
				end
			end

			clone.Name = "Label"
			clone.Visible = true
			total += clone.AbsoluteSize.Y
		end
	end

	credits2.CanvasSize = UDim2.new(0, 0, 0, total)
end

return PageCredits