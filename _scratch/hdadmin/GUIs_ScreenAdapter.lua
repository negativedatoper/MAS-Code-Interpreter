local HDAdminMain = _G.HDAdminMain
local v = 0
local v2 = {
	[HDAdminMain.gui.MainFrame] = 0.78,
	[HDAdminMain.gui.MenuTemplates.Template5] = 0.78,
	[HDAdminMain.gui.MenuTemplates.Template6] = 0.78,
	[HDAdminMain.gui.MenuTemplates.Template7] = 0.78,
	[HDAdminMain.gui.MenuTemplates.Template9] = 0.78,
	[HDAdminMain.gui.MenuTemplates.Template10] = 1.17,
	[HDAdminMain.gui.MenuTemplates.Template11] = 1.17,
	[HDAdminMain.gui.MenuTemplates.Template12] = 0.78,
	[HDAdminMain.gui.MenuTemplates.Template13] = 0.78
}
local _ = { Phone = 1, Tablet = 0.8, Computer = 0.6 }

local function updateUIs()
	local v3 = HDAdminMain.device ~= "Mobile" and 0.6 or HDAdminMain.tablet and 0.8 or 1
	for k, v4 in pairs(v2) do
		local v5
		if v4 > 1 then
			v5 = v3 / 1.5
		else
			v5 = v3
		end

		k.Position = UDim2.new(0, 0, (1 - v5) / 2, 0)
		k.Size = UDim2.new(0, 0, v5, 0)
		local v6 = k.AbsoluteSize.Y * v4
		k.Position = UDim2.new(0.5, -v6 / 2, k.Position.Y.Scale, k.Position.Y.Offset)
		k.Size = UDim2.new(0, v6, k.Size.Y.Scale, k.Size.Y.Offset)
	end
end

local function screenChanged() -- 1 equivalent call inferred from this helper
	v += 1
	wait(0.5)
	v -= 1
	if v == 0 then
		updateUIs()
		HDAdminMain:GetModule("PageAbout"):CreateCredits()
	end
end

HDAdminMain.gui.Changed:Connect(function(p)
	if p == "AbsoluteSize" then
		screenChanged() -- inferred equivalent call
	end
end)
updateUIs()
return {}