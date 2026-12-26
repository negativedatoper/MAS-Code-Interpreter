local HDAdminMain = _G.HDAdminMain
local playerGui = HDAdminMain.playerGui
local icon = HDAdminMain.client.Assets.Icon
local module = require(icon)
return (module.new():setCaption("HD Admin"):setImage(4882428756, "deselected"):setImage(6326373239, "selected"):setImageScale(
	0.6,
	"deselected"
):setImageScale(
	0.5,
	"selected"
):bindToggleItem(HDAdminMain.gui.MainFrame):setOrder(0):setEnabled(false))