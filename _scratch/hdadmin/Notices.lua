local HDAdminMain = _G.HDAdminMain
local notices = HDAdminMain.gui.Notices
local template = notices.Template
local flag = true
local clones = {}
local v = {}
local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local tweenInfo2 = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local tweenInfo3 = TweenInfo.new(0.2, Enum.EasingStyle.Exponential, Enum.EasingDirection.In)

local function updateNotices(_)
	for k, v2 in pairs(v) do
		if not v2.Complete.Value then
			local v3 = tweenInfo
			local udim
			if k == 1 then
				udim = template.Position + UDim2.new(0, -v2.Size.X.Offset, 0, 0)
			else
				local _ = v[k - 1]
				udim = UDim2.new(
					v2.Position.X.Scale,
					v2.Position.X.Offset,
					v2.Position.Y.Scale,
					template.Position.Y.Offset - (k - 1) * (template.Size.Y.Offset + 5)
				)
			end

			if udim.Y.Offset > v2.Position.Y.Offset then
				v3 = tweenInfo2
			end

			if udim then
				HDAdminMain.tweenService:Create(v2, v3, { Position = udim }):Play()
			end
		end
	end
end

local function endNotice(instance)
	if instance:FindFirstChild("Complete") and not instance.Complete.Value then
		instance.Complete.Value = true
		for k, v2 in pairs(v) do
			if v2 == instance then
				table.remove(v, k)
				local v3 = HDAdminMain.tweenService:Create(instance, tweenInfo3, {
					Position = instance.Position + UDim2.new(0, instance.Size.X.Offset - 0, 0, 0)
				})
				v3:Play()
				v3.Completed:Wait()
				instance:Destroy()
			end
		end
	end

	updateNotices()
end

local function Queue()
	if flag then
		flag = false
		repeat
			wait()
			if #clones > 0 then
				local v2 = clones[1]
				v2.Parent = notices
				if v2.NoticeType.Value == "Error" then
					HDAdminMain.audio.Error:Play()
				else
					HDAdminMain.audio.Notice:Play()
				end

				table.insert(v, 1, v2)
				if v2.Countdown.Value < 900 then
					spawn(function()
						if v2.Countdown.Value > 0 then
							local text = v2.Desc.Text
							for i = 1, v2.Countdown.Value do
								if not v2:FindFirstChild("Desc") or v2.Desc.Text == "Teleporting..." then
									break
								end

								v2.Desc.Text = text .. "<i> (" .. v2.Countdown.Value + 1 - i .. ")</i>"
								wait(1)
							end
						else
							local lastTime = tick()
							repeat
								wait(0.1)
							until tick() - lastTime >= 7
						end

						endNotice(v2)
					end)
				end

				updateNotices(true)
				wait(0.2)
				table.remove(clones, 1)
			end
		until #clones < 1

		flag = true
	end
end

local Notices = {}

function Notices.Notice(_, p, text, text2, list)
	if not (HDAdminMain.pdata and HDAdminMain.pdata.SetupData) then
		repeat
			wait(0.1)
		until HDAdminMain.pdata and HDAdminMain.pdata.SetupData
	end

	if HDAdminMain.settings.DisableAllNotices ~= true then
		spawn(function()
			local clone = template:Clone()
			clone.Name = "Notice"
			clone.Visible = true
			clone.TopBarBg.Title.Text = text
			clone.Desc.Text = text2
			clone.NoticeType.Value = p
			if type(list) == "table" then
				local v2 = true

				local function checkDe() -- 4 equivalent calls inferred from this helper
					if not v2 then
						return
					end

					v2 = false
					return true
				end

				local v3 = list[1]
				if v3 == "ShowSpecificPage" then
					clone.Countdown.Value = 30
					clone.TextButton.MouseButton1Down:Connect(function()
						if not checkDe() then -- inferred equivalent call
							return
						end

						HDAdminMain:GetModule("GUIs"):ShowSpecificPage(list[2], list[3])
						endNotice(clone)
					end)
				elseif v3 == "OpenMainFrame" then
					clone.Countdown.Value = 30
					clone.TextButton.MouseButton1Down:Connect(function()
						if not checkDe() then -- inferred equivalent call
							return
						end

						HDAdminMain:GetModule("GUIs"):OpenMainFrame(list[2])
						endNotice(clone)
					end)
				elseif v3 == "Teleport" then
					clone.Countdown.Value = 30
					clone.TextButton.MouseButton1Down:Connect(function()
						if not checkDe() then -- inferred equivalent call
							return
						end

						HDAdminMain.teleportService:Teleport(list[2])
						clone.Desc.Text = "Teleporting..."
					end)
				elseif v3 == "PM" then
					clone.Countdown.Value = 999
					clone.TextButton.MouseButton1Down:Connect(function()
						if not checkDe() then -- inferred equivalent call
							return
						end

						HDAdminMain:GetModule("cf"):CreateNewCommandMenu("privateMessage", { list[2], list[3] }, 4)
						endNotice(clone)
					end)
				end
			end

			clone.TopBarBg.CloseX.MouseButton1Down:Connect(function()
				endNotice(clone)
			end)
			table.insert(clones, clone)
			Queue()
		end)
	end
end

function Notices.ClearNotices(_)
	for _, child in pairs(HDAdminMain.gui.Notices:GetChildren()) do
		if child.Name ~= "Template" then
			child.Visible = false
		end
	end

	clones = {}
end

return Notices