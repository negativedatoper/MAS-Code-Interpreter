local HDAdminMain = _G.HDAdminMain
for _, child in pairs(HDAdminMain.signals:GetChildren()) do
	if child:IsA("RemoteEvent") then
		child.OnClientEvent:Connect(function(p)
			if not HDAdminMain.initialized then
				HDAdminMain.client.Signals.Initialized.Event:Wait()
			end

			if child.Name == "ChangeStat" then
				local v = p[1]
				local v2 = p[2]
				HDAdminMain.pdata[v] = v2
			elseif child.Name == "InsertStat" then
				local v = p[1]
				local v2 = p[2]
				table.insert(HDAdminMain.pdata[v], v2)
			elseif child.Name == "RemoveStat" then
				local v = p[1]
				local v2 = p[2]
				for k, v3 in pairs(HDAdminMain.pdata[v]) do
					if tostring(v3) == tostring(v2) then
						table.remove(HDAdminMain.pdata[v], k)
						return
					end
				end
			elseif child.Name == "ClearNotices" then
				HDAdminMain:GetModule("Notices"):ClearNotices()
			elseif child.Name == "Return" then
				HDAdminMain.teleportService:Teleport(game.PlaceId)
			elseif child.Name == "Notice" or child.Name == "Error" then
				HDAdminMain:GetModule("Notices"):Notice(child.Name, p[1], p[2], p[3])
			elseif child.Name == "ShowPage" then
				HDAdminMain:GetModule("GUIs"):ShowSpecificPage(p[1], p[2])
			elseif child.Name == "ShowGamePage" then
				if p[3] == true or not table.find({ "Logs" }, HDAdminMain:GetModule("GameGUI").CurrentPopupPage) then
					HDAdminMain:GetModule("GameGUI"):setGuiVisible(true)
					HDAdminMain:GetModule("GameGUI"):setCurrentGuiPage(p[1])
				end
			elseif child.Name == "ShowPopup" then
				if p[3] == true or table.find({ "", "Custom" }, HDAdminMain:GetModule("GameGUI").CurrentPopupPage) then
					HDAdminMain:GetModule("GameGUI"):setCurrentPopupPage(p[1], p[2])
				end
			elseif child.Name == "ShowBannedUser" then
				HDAdminMain:GetModule("GUIs"):ShowSpecificPage("Admin", "Banland")
				if type(p) == "table" then
					HDAdminMain:GetModule("cf"):ShowBannedUser(p)
				end
			elseif child.Name == "SetCameraSubject" then
				HDAdminMain:GetModule("cf"):SetCameraSubject(p)
			elseif child.Name == "LockCamera" then
				HDAdminMain:GetModule("cf"):LockCamera(p)
			elseif child.Name == "Clear" then
				HDAdminMain:GetModule("Messages"):ClearMessageContainer()
			elseif child.Name == "ShowWarning" then
				HDAdminMain:GetModule("cf"):ShowWarning(p)
			elseif child.Name == "Message" then
				HDAdminMain:GetModule("Messages"):Message(p)
			elseif child.Name == "Hint" then
				HDAdminMain:GetModule("Messages"):Hint(p)
			elseif child.Name == "GlobalAnnouncement" then
				HDAdminMain:GetModule("Messages"):GlobalAnnouncement(p)
			elseif child.Name == "SystemMessage" then
				HDAdminMain:GetModule("ChatLocal"):FireSystemMessage(p[1])
			elseif child.Name == "SetCoreGuiEnabled" then
				HDAdminMain.starterGui:SetCoreGuiEnabled(Enum.CoreGuiType[p[1]], p[2])
			elseif child.Name == "CreateLog" then
				HDAdminMain:GetModule("cf"):CreateNewCommandMenu(p[1], p[2], 5)
			elseif child.Name == "CreateAlert" then
				HDAdminMain:GetModule("cf"):CreateNewCommandMenu("alert", p, 8, true)
			elseif child.Name == "CreateBanMenu" then
				HDAdminMain:GetModule("cf"):CreateNewCommandMenu("banMenu", p, 6)
			elseif child.Name == "CreatePollMenu" then
				HDAdminMain:GetModule("cf"):CreateNewCommandMenu("pollMenu", p, 9)
			elseif child.Name == "CreateMenu" then
				HDAdminMain:GetModule("cf"):CreateNewCommandMenu(p.MenuName, p.Data, p.TemplateId)
			elseif child.Name == "CreateCommandMenu" then
				local v = p[1]
				local v2 = p[2]
				local v3 = p[3]
				HDAdminMain:GetModule("cf"):CreateNewCommandMenu(v, v2, v3)
			elseif child.Name == "RankChanged" then
				HDAdminMain:GetModule("cf"):RankChangedUpdater()
			elseif child.Name == "ExecuteClientCommand" then
				local v = p[1]
				local v2 = p[2]
				local v3 = p[3]
				local v4 = p[4].UnFunction and "UnFunction" or "Function"
				local v5 = HDAdminMain:GetModule("ClientCommands")[v3]
				local v6 = v5 and v5[v4]
				if v6 then
					v6(v, v2, v5)
				end
			elseif child.Name == "ReplicationEffectClientCommand" then
				local v = p[1]
				local v2 = p[2]
				local v3 = p[3]
				local v4 = HDAdminMain:GetModule("ClientCommands")[v]
				local replicationEffect = v4 and v4.ReplicationEffect
				if replicationEffect then
					replicationEffect(v2, v3, v4)
				end
			elseif child.Name == "ActivateClientCommand" then
				local v = p[1]
				local v2 = p[2]
				local speed = v2 and (v2.Speed ~= 0 and v2.Speed or nil)
				if speed then
					HDAdminMain.commandSpeeds[v] = speed
					local commandMenufly = HDAdminMain.gui:FindFirstChild("CommandMenufly")
					HDAdminMain:GetModule("cf"):DestroyCommandMenuFrame(commandMenufly)
				end

				if HDAdminMain.commandSpeeds[v] then
					for k, _ in pairs(HDAdminMain.commandSpeeds) do
						if k ~= v then
							HDAdminMain:GetModule("cf"):DeactivateCommand(k)
						end
					end
				end

				HDAdminMain.commandsAllowedToUse[v] = true
				HDAdminMain:GetModule("cf"):ActivateClientCommand(v, v2)
				local v3 = nil
				local v4 = nil
				for k, v5 in pairs(HDAdminMain.commandsWithMenus) do
					v3 = v5[v]
					if v3 then
						v4 = tonumber(k:match("%d+"))
						break
					end
				end

				if v3 then
					HDAdminMain:GetModule("cf"):CreateNewCommandMenu(v, v3, v4)
				end
			elseif child.Name == "DeactivateClientCommand" then
				HDAdminMain:GetModule("cf"):DeactivateCommand(p[1])
			elseif child.Name == "IconNotify" then
				HDAdminMain:GetModule("TopbarIcon2"):notify()
			elseif child.Name == "ChangeMainVariable" then
				HDAdminMain[p[1]] = p
			end
		end)
	elseif child:IsA("RemoteFunction") then
		child.OnClientInvoke = function(p)
			if not HDAdminMain.initialized then
				HDAdminMain.client.Signals.Initialized.Event:Wait()
			end

			if child.Name == "GetLocalDate" then
				return os.date("*t", p)
			end
		end
	end
end

return {}