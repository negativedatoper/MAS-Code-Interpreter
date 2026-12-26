local HDAdminMain = _G.HDAdminMain
local playerGui = HDAdminMain.playerGui
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HDAdmin = ReplicatedStorage:FindFirstChild("HDAdmin")
if HDAdmin then
	HDAdmin:FindFirstChild("Topbar+")
end

local icon = HDAdminMain.client.Assets.Icon
local module = require(icon)
local TopbarIcon2 = module.new():setCaption("Server Menu"):setImage(18937663063, "deselected"):setImage(
	17485663533,
	"selected"
):setImageScale(
	0.7,
	"deselected"
):setImageScale(
	0.85,
	"selected"
):align("Left")
TopbarIcon2.toggled:Connect(function(p, _)
	if p == true then
		HDAdminMain:GetModule("GameGUI"):setGuiVisible(true)
	else
		HDAdminMain:GetModule("GameGUI"):setGuiVisible(false)
	end
end)
return TopbarIcon2