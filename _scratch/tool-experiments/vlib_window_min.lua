local TweenService = { Create = function() return { Cancel = function() end } end, GetValue = function() return 0 end }
local function conn() return { Disconnect = function() end } end
local UserInputService = { InputBegan = { Connect = function() return conn() end }, InputChanged = { Connect = function() return conn() end }, InputEnded = { Connect = function() return conn() end }, GetMouseLocation = function() return { X = 0, Y = 0 } end }
local function rgb(r, g, b) return { R = r / 255, G = g / 255, B = b / 255 } end
Color3 = { new = function(r, g, b) return rgb(r * 255, g * 255, b * 255) end, fromRGB = function(r, g, b) return rgb(r, g, b) end, fromHex = function() return rgb(0, 0, 0) end }
Vector2 = { new = function() return {} end }
UDim = { new = function() return {} end }
UDim2 = { new = function() return {} end, fromOffset = function() return {} end, fromScale = function() return {} end }
TweenInfo = { new = function() return {} end }
Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return {} end }) end })
Font = { new = function() return {} end }
task = { wait = function() end, spawn = function() end, defer = function() end }
game = { GetService = function() return {} end }
workspace = { CurrentCamera = nil }
local function create(class, props, children)
  local o = { ClassName = class, _kids = {} }
  o.SetAttribute = function() end
  o.GetAttribute = function() end
  o.GetDescendants = function() return {} end
  o.GetChildren = function() return {} end
  o.FindFirstChildOfClass = function() return nil end
  o.IsA = function() return false end
  return o
end
local TI, TI_S, STROKE_T = {}, {}, 0
local ScreenGui = { GetDescendants = function() return {} end, Destroy = function() end }
local Theme = { Background = rgb(16,16,16), Secondary = rgb(27,27,27), Element = rgb(34,34,34), ElementHover = rgb(42,42,42), Off = rgb(55,55,55), Stroke = rgb(171,171,171), Text = rgb(255,255,255), SubText = rgb(175,175,175), Accent = rgb(100,160,255) }
local FONT_TITLE, FONT_MAIN, FONT_ICON, FONT_ICON_BOLD = {}, {}, {}, {}
local corner = function() end
local stroke = function() end
local icon = function() return {} end
local themeSlotFor = function() end



local library = { Tabs = {} }
function library:CreateWindow(cfg)
	cfg = cfg or {}
	if cfg.Accent then Theme.Accent = cfg.Accent end

	-- Store resize state in a side table, not on the Frame: CoreGui rejects
	-- assigning new members to instances.
	local Window = { Tabs = {}, _current = nil }

	-- Plain Frame, not a CanvasGroup: rendering the whole window (and the
	-- editor text inside it) through a group canvas blurs small text.
	local BG = create("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(532, 410),
		BackgroundColor3 = Theme.Background,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Parent = ScreenGui,
	})
	corner(BG, 6)
	stroke(BG, Theme.Stroke, 0.5)
	addShadow(BG, 20, 0.5)

	-- Top bar
	local TopBar = create("Frame", {
		Name = "TopBar",
		BackgroundColor3 = Theme.Secondary,
		BackgroundTransparency = 0.05,
		Size = UDim2.new(1, 0, 0, 45),
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = BG,
	})
	TopBar:SetAttribute("ElementColor", "Secondary")
	stroke(TopBar, Theme.Stroke, STROKE_T)
	addShadow(TopBar, 10, 0.86)

	local titleLabel = create("TextLabel", {
		Name = "Title", Text = cfg.Title or "Lib Name",
		FontFace = FONT_TITLE, TextColor3 = Theme.Text, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.new(1, -130, 0, 22),
		Parent = TopBar,
	})
	Window._title = titleLabel

	local function ctrlBtn(iconName, offsetX, hoverColor)
		local b = create("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Element,
			BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, offsetX, 0.5, 0), Size = UDim2.fromOffset(26, 26),
			Parent = TopBar,
		})
		corner(b, 6)
		local ic = icon(iconName, 16, false, Theme.SubText)
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.new(0.5, 0, 0.5, 0)
		ic.Parent = b
		b.MouseEnter:Connect(function()
			tween(b, TI, { BackgroundTransparency = 0 })
			tween(ic, TI, { TextColor3 = hoverColor or Theme.Text })
		end)
		b.MouseLeave:Connect(function()
			tween(b, TI, { BackgroundTransparency = 1 })
			tween(ic, TI, { TextColor3 = Theme.SubText })
		end)
		return b
	end

	-- Extra close handlers, so the window can hand its teardown to the script
	-- that owns it instead of only destroying its own ScreenGui.
	local closeHooks = {}

	local CloseBtn = ctrlBtn("x", -10, Color3.fromRGB(255, 90, 90))
	local MinBtn   = ctrlBtn("minus", -42, Theme.Text)

	-- Body
	local Body = create("Frame", {
		Name = "Body", BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 45), Size = UDim2.new(1, 0, 1, -45),
		Parent = BG,
	})

	-- Tab list (left)
	local TabList = create("ScrollingFrame", {
		Name = "TabList", BackgroundColor3 = Theme.Secondary, BackgroundTransparency = 0.2,
		BorderSizePixel = 0, Size = UDim2.new(0, 140, 1, 0),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke, ScrollBarImageTransparency = 0.5,
		Parent = Body,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
	})

	-- Content (right)
	local Content = create("Frame", {
		Name = "Content", BackgroundTransparency = 1,
		Position = UDim2.new(0, 141, 0, 0), Size = UDim2.new(1, -141, 1, 0),
		Parent = Body,
	})

	-- Divider between sidebar and content
	create("Frame", {
		Name = "SideDivider", BackgroundColor3 = Theme.Stroke, BackgroundTransparency = STROKE_T,
		BorderSizePixel = 0, Position = UDim2.new(0, 140, 0, 0), Size = UDim2.new(0, 1, 1, 0),
		ZIndex = 2, Parent = Body,
	})

	makeDraggable(BG, TopBar)

	-- Close / minimize
	CloseBtn.Activated:Connect(function()
		-- A handler that returns true has taken over, so the default vanish
		-- (which would leave the owner's connections and world objects alive)
		-- is skipped.
		local handled = false
		for _, handler in ipairs(closeHooks) do
			local ok, result = pcall(handler)
			if ok and result then
				handled = true
			end
		end
		if handled then
			return
		end
		tween(BG, TI, { BackgroundTransparency = 1, Size = UDim2.fromOffset(BG.AbsoluteSize.X, 0) })
		task.wait(0.18); ScreenGui:Destroy()
	end)

	local minimized = false
	-- Remember the last dragged size so restoring does not reset it to 532x410.
	local lastExpandedSize = BG.Size
	BG:GetPropertyChangedSignal("Size"):Connect(function()
		if not minimized and BG.Size.Y.Offset > 60 then
			lastExpandedSize = BG.Size
		end
	end)

	MinBtn.Activated:Connect(function()
		minimized = not minimized
		if minimized then
			Body.Visible = false
			tween(BG, TI_S, { Size = UDim2.fromOffset(math.max(BG.AbsoluteSize.X, 532), 45) })
		else
			tween(BG, TI_S, { Size = lastExpandedSize })
			task.wait(0.12); Body.Visible = true
		end
	end)

	-- Toggle visibility keybind (desktop)
	local hidden = false
	UserInputService.InputBegan:Connect(function(inp, gp)
		if gp then return end
		if inp.KeyCode == (cfg.ToggleKey or Enum.KeyCode.RightShift) then
			hidden = not hidden
			BG.Visible = not hidden
		end
	end)

	----------------------------------------------------------------
	-- Tabs
	----------------------------------------------------------------
	function Window:CreateTab(tcfg)
		tcfg = tcfg or {}
		local Tab = { _order = 0 }

		local btn = create("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Element,
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34),
			Parent = TabList,
		})
		corner(btn, 6)

		local ic = icon(tcfg.Icon or "circle", 18, false, Theme.SubText)
		ic.AnchorPoint = Vector2.new(0, 0.5)
		ic.Position = UDim2.new(0, 8, 0.5, 0)
		ic.Parent = btn
		ic:SetAttribute("TextColor", "Accent")

		local nameLbl = create("TextLabel", {
			BackgroundTransparency = 1, Text = tcfg.Name or "Tab",
			FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 34, 0.5, 0),
			Size = UDim2.new(1, -40, 1, 0), Parent = btn,
		})
		nameLbl:SetAttribute("TextColor", "Text")

		-- Frame rather than CanvasGroup: grouping the page rasterises the
		-- TextBox glyphs, which reads as blurry code at 12-13px.
		local pageWrap = create("Frame", {
			Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 1, 0), Visible = false, ClipsDescendants = true,
			Parent = Content,
		})
		local page = create("ScrollingFrame", {
			BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 1, 0), CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3,
			ScrollBarImageColor3 = Theme.Stroke, ScrollBarImageTransparency = 0.5,
			Parent = pageWrap,
		}, {
			create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			create("UIPadding", {
				PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12),
				PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
			}),
		})

		local function select()
			if Window._current == Tab then return end
			for _, t in Window.Tabs do
				if t ~= Tab then t._wrap.Visible = false end
				tween(t._btn, TI, { BackgroundTransparency = 1 })
				tween(t._icon, TI, { TextColor3 = Theme.SubText })
				tween(t._name, TI, { TextColor3 = Theme.SubText })
			end
			Window._current = Tab
			pageWrap.Visible = true
			pageWrap.Position = UDim2.new(0.04, 0, 0, 0)
			tween(pageWrap, TI_S, { Position = UDim2.new(0, 0, 0, 0) })
			tween(btn, TI, { BackgroundTransparency = 0 })
			tween(ic, TI, { TextColor3 = Theme.Accent })
			tween(nameLbl, TI, { TextColor3 = Theme.Text })
		end

		btn.MouseEnter:Connect(function()
			if not pageWrap.Visible then tween(btn, TI, { BackgroundTransparency = 0.6 }) end
		end)
		btn.MouseLeave:Connect(function()
			if not pageWrap.Visible then tween(btn, TI, { BackgroundTransparency = 1 }) end
		end)
		btn.Activated:Connect(select)

		Tab._btn, Tab._icon, Tab._name, Tab._page, Tab._wrap, Tab._select = btn, ic, nameLbl, page, pageWrap, select
		table.insert(Window.Tabs, Tab)
		if #Window.Tabs == 1 then select() end

		-- shared row factory
		local function newRow(height)
			Tab._order += 1
			local row = create("Frame", {
				BackgroundColor3 = Theme.Element, Size = UDim2.new(1, 0, 0, height or 34),
				LayoutOrder = Tab._order, BorderSizePixel = 0, Parent = page,
			})
			corner(row, 6)
			stroke(row, Theme.Stroke, STROKE_T)
			return row
		end

		------------------------------------------------------------
		-- 1. Label
		------------------------------------------------------------
		function Tab:CreateLabel(text)
			Tab._order += 1
			local row = create("Frame", {
				BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = Tab._order,
				BorderSizePixel = 0, Parent = page,
			})
			local lbl = create("TextLabel", {
				BackgroundTransparency = 1, Text = text or "Label",
				FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
				AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, -8, 0, 0),
				Position = UDim2.new(0, 4, 0, 0), Parent = row,
			})
			create("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), Parent = row })
			return { Set = function(_, t) lbl.Text = t end, Instance = row }
		end

		------------------------------------------------------------
		-- 2. Button
		------------------------------------------------------------
		function Tab:CreateButton(bcfg)
			bcfg = bcfg or {}
			Tab._order += 1
			local btnEl = create("TextButton", {
				Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Element,
				Size = UDim2.new(1, 0, 0, 36), LayoutOrder = Tab._order, BorderSizePixel = 0, Parent = page,
			})
			corner(btnEl, 6); stroke(btnEl, Theme.Stroke, STROKE_T)
			btnEl:SetAttribute("ElementColor", "Element")
			btnEl:SetAttribute("StrokeColor", "Stroke")
			create("TextLabel", {
				BackgroundTransparency = 1, Text = bcfg.Name or "Button",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				Size = UDim2.new(1, 0, 1, 0), Parent = btnEl,
			})
			btnEl.MouseEnter:Connect(function() tween(btnEl, TI, { BackgroundColor3 = Theme.ElementHover }) end)
			btnEl.MouseLeave:Connect(function() tween(btnEl, TI, { BackgroundColor3 = Theme.Element }) end)
			btnEl.Activated:Connect(function()
				tween(btnEl, TI, { BackgroundColor3 = Theme.Accent })
				-- Do not hold the callback behind the press flash; schedule the
				-- reset and run the action immediately.
				task.delay(0.12, function()
					if btnEl.Parent then
						tween(btnEl, TI, { BackgroundColor3 = Theme.Element })
					end
				end)
				if bcfg.Callback then task.spawn(bcfg.Callback) end
			end)
			return { Instance = btnEl }
		end

		------------------------------------------------------------
		-- 3. Toggle
		------------------------------------------------------------
		function Tab:CreateToggle(tocfg)
			tocfg = tocfg or {}
			local state = tocfg.Default or false
			local row = newRow(36)
			local btnEl = create("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Parent = row })
			create("TextLabel", {
				BackgroundTransparency = 1, Text = tocfg.Name or "Toggle",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(1, -70, 1, 0), Parent = btnEl,
			})
			local track = create("Frame", {
				BackgroundColor3 = state and Theme.Accent or Theme.Off,
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(40, 20), BorderSizePixel = 0, Parent = btnEl,
			})
			-- A toggle repaints its own track, so it only needs to know it has one.
			track:SetAttribute("ToggleTrack", true)
			corner(track, 10)
			local knob = create("Frame", {
				BackgroundColor3 = Theme.Text, AnchorPoint = Vector2.new(0, 0.5),
				Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
				Size = UDim2.fromOffset(16, 16), BorderSizePixel = 0, Parent = track,
			})
			corner(knob, 8)
			knob:SetAttribute("ElementColor", "Text")
			track:SetAttribute("ToggleShown", state == true)

			local api = {}
			function api:Set(v)
				state = v
				track:SetAttribute("ToggleShown", state == true)
				tween(track, TI, { BackgroundColor3 = state and Theme.Accent or Theme.Off })
				tween(knob, TI, { Position = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0) })
				if tocfg.Callback then task.spawn(tocfg.Callback, state) end
			end
			function api:Get() return state end
			btnEl.Activated:Connect(function() api:Set(not state) end)
			-- Do not fire the callback for the Default state. Callers already own
			-- that state, and startup would otherwise rebuild visuals and write
			-- the settings file several times while the window is still being built.
			api.Instance = row
			return api
		end

		------------------------------------------------------------
		-- 4. Textbox
		------------------------------------------------------------
		function Tab:CreateTextbox(txcfg)
			txcfg = txcfg or {}
			local row = newRow(36)
			create("TextLabel", {
				BackgroundTransparency = 1, Text = txcfg.Name or "Textbox",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
				TextWrapped = true, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(0.4, -10, 1, 0), Parent = row,
			})
			-- wrapper hugs the textbox; textbox grows with text but is clamped so it can't overlap the label
			local boxWrap = create("Frame", {
				BackgroundColor3 = Theme.Secondary, AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 0, 0, 24),
				AutomaticSize = Enum.AutomaticSize.X, ClipsDescendants = true,
				BorderSizePixel = 0, Parent = row,
			}, {
				create("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }),
			})
			corner(boxWrap, 5)
			boxWrap:SetAttribute("ElementColor", "Secondary")
			local tbStroke = stroke(boxWrap, Theme.Stroke, STROKE_T)
			local tb = create("TextBox", {
				BackgroundTransparency = 1, Text = txcfg.Default or "",
				PlaceholderText = txcfg.Placeholder or "...", PlaceholderColor3 = Theme.SubText,
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 13,
				ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), Parent = boxWrap,
			}, {
				create("UISizeConstraint", {
					MinSize = Vector2.new(txcfg.MinWidth or 56, 0),
					MaxSize = Vector2.new(txcfg.MaxWidth or 180, math.huge),
				}),
			})
			tb.Focused:Connect(function() tween(tbStroke, TI, { Color = Theme.Accent, Transparency = 0.2 }) end)
			tb.FocusLost:Connect(function()
				tween(tbStroke, TI, { Color = Theme.Stroke, Transparency = STROKE_T })
				if txcfg.Callback then task.spawn(txcfg.Callback, tb.Text) end
			end)
			return {
				Set = function(_, t) tb.Text = t end,
				Get = function() return tb.Text end,
				Instance = row,
			}
		end

		------------------------------------------------------------
		-- 5. Dropdown (single or multi, inline expand)
		------------------------------------------------------------
		function Tab:CreateDropdown(dcfg)
			dcfg = dcfg or {}
			local options = dcfg.Options or {}
			local multi = dcfg.Multi or false
			local selected = {}
			if dcfg.Default then
				if type(dcfg.Default) == "table" then
					for _, d in dcfg.Default do selected[d] = true end
				else selected[dcfg.Default] = true end
			end

			local row = newRow(36)
			row.ClipsDescendants = true
			local header = create("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), Parent = row })
			create("TextLabel", {
				BackgroundTransparency = 1, Text = dcfg.Name or "Dropdown",
				FontFace = FONT_MAIN, TextColor3 = Theme.Text, TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = header,
			})
			local valLbl = create("TextLabel", {
				BackgroundTransparency = 1, Text = "",
				FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -32, 0.5, 0),
				Size = UDim2.new(0.5, -8, 1, 0), Parent = header,
			})
			local chev = icon("chevron-down", 16, false, Theme.SubText)
			chev.AnchorPoint = Vector2.new(1, 0.5)
			chev.Position = UDim2.new(1, -10, 0.5, 0)
			chev.Parent = header

			local list = create("Frame", {
				BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 36),
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				Visible = false, Parent = row,
			}, {
				create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
				create("UIPadding", { PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8), PaddingBottom = UDim.new(0,8) }),
			})

			local function updateValLabel()
				local picked = {}
				for _, o in options do if selected[o] then table.insert(picked, o) end end
				valLbl.Text = #picked == 0 and "None" or table.concat(picked, ", ")
			end

			local api = {}
			local optionBtns = {}

			local function rebuild()
				for _, b in optionBtns do b.btn:Destroy() end
				table.clear(optionBtns)
				for i, opt in options do
					local ob = create("TextButton", {
						Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Secondary,
						Size = UDim2.new(1, 0, 0, 28), LayoutOrder = i, BorderSizePixel = 0, Parent = list,
					})
					corner(ob, 5)
					ob:SetAttribute("ElementColor", "Secondary")
					local txt = create("TextLabel", {
						BackgroundTransparency = 1, Text = opt, FontFace = FONT_MAIN,
						TextColor3 = selected[opt] and Theme.Accent or Theme.SubText, TextSize = 13,
						TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
						Position = UDim2.new(0, 8, 0, 0), Size = UDim2.new(1, -30, 1, 0), Parent = ob,
					})
					local check = icon("check", 14, false, Theme.Accent)
					check.AnchorPoint = Vector2.new(1, 0.5)
					check.Position = UDim2.new(1, -8, 0.5, 0)
					check.Visible = selected[opt] == true
					check.Parent = ob

					ob.MouseEnter:Connect(function() tween(ob, TI, { BackgroundColor3 = Theme.ElementHover }) end)
					ob.MouseLeave:Connect(function() tween(ob, TI, { BackgroundColor3 = Theme.Secondary }) end)
					ob.Activated:Connect(function()
						if multi then
							selected[opt] = not selected[opt]
						else
							table.clear(selected); selected[opt] = true
						end
						for _, b in optionBtns do
							local on = selected[b.opt] == true
							b.check.Visible = on
							tween(b.txt, TI, { TextColor3 = on and Theme.Accent or Theme.SubText })
						end
						updateValLabel()
						if dcfg.Callback then
							if multi then
								local out = {}
								for _, o in options do if selected[o] then table.insert(out, o) end end
								task.spawn(dcfg.Callback, out)
							else
								task.spawn(dcfg.Callback, opt)
							end
						end
						if not multi then
							task.wait(0.05)
							api._toggle(false)
						end
					end)
					table.insert(optionBtns, { btn = ob, opt = opt, txt = txt, check = check })
				end
				updateValLabel()
			end

			local function openHeight()
				local n = #options
				if n == 0 then return 44 end
				return 36 + (n * 28) + ((n - 1) * 2) + 8
			end

			local open = false
			function api._toggle(force)
				if force ~= nil then open = force else open = not open end
				if open then list.Visible = true end
				tween(row, TI_S, { Size = UDim2.new(1, 0, 0, open and openHeight() or 36) })
				tween(chev, TI, { Rotation = open and 180 or 0 })
				if not open then task.delay(0.12, function() if not open then list.Visible = false end end) end
			end
			header.Activated:Connect(function() api._toggle() end)

			function api:Refresh(newOpts)
				options = newOpts or options
				rebuild()
				if open then api._toggle(true) end
			end
			function api:Set(val)
				table.clear(selected)
				if type(val) == "table" then for _, x in val do selected[x] = true end
				else selected[val] = true end
				rebuild()
			end
			function api:Get()
				local out = {}
				for _, o in options do if selected[o] then table.insert(out, o) end end
				return multi and out or out[1]
			end
			api.Instance = row
			rebuild()
			return api
		end

		------------------------------------------------------------
		-- Sub-tabs: a strip inside the page that swaps which set of rows is
		-- visible. Each sub-tab is a page of its own, and the row factories are
		-- re-pointed at whichever one is showing, so code written for a tab
		-- keeps working after it is split up.
		------------------------------------------------------------
		function Tab:CreateSubTabs(defs)
			defs = defs or {}
			local strip = create("Frame", {
				BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 30),
				LayoutOrder = -1, Visible = false, Parent = page,
			})
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6), Parent = strip,
			})

			if Tab._subtabs then
				warn("MAS: this tab already has sub-tabs; only one strip per tab")
				return Tab._subtabs
			end

			local groups = {}
			local buttons = {}
			local current

			local function show(target)
				if current == target then return end
				current = target
				for _, g in ipairs(groups) do
					g.page.Visible = (g == target)
				end
				-- Move the page upvalue itself. Wrapping newRow was not enough:
				-- Tab:CreateLabel and Tab:CreateButton parent their element
				-- straight onto `page`, so every label and button built after
				-- this call piled onto the tab's base page while the sub-page
				-- stayed empty. Everything in this closure reads `page`, so
				-- assigning here re-points the whole set of factories.
				page = target.page
				for _, b in ipairs(buttons) do
					local on = b.group == target
					b.btn.BackgroundColor3 = on and Theme.Element or Theme.Secondary
					b.label.TextColor3 = on and Theme.Text or Theme.SubText
					b.rule.Visible = on
				end
			end

			for index, def in ipairs(defs) do
				local subPage = create("ScrollingFrame", {
					BackgroundTransparency = 1, BorderSizePixel = 0,
					Size = UDim2.new(1, 0, 1, -38), Position = UDim2.new(0, 0, 0, 38),
					CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke,
					ScrollBarImageTransparency = 0.5, Visible = false, LayoutOrder = index,
					Parent = page,
				}, {
					create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
					create("UIPadding", {
						PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 12),
						PaddingLeft = UDim.new(0, 0), PaddingRight = UDim.new(0, 0),
					}),
				})
				local group = { page = subPage, order = 0, def = def }
				groups[index] = group

				local btn = create("TextButton", {
					Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Secondary,
					Size = UDim2.new(0, 0, 0, 26), AutomaticSize = Enum.AutomaticSize.X,
					BorderSizePixel = 0, LayoutOrder = index, Parent = strip,
				})
				corner(btn, 6)
				btn:SetAttribute("ElementColor", "Secondary")
				create("UIPadding", {
					PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = btn,
				})
				local label = create("TextLabel", {
					BackgroundTransparency = 1, Text = def.Name or ("Tab " .. index),
					FontFace = FONT_MAIN, TextColor3 = Theme.SubText, TextSize = 13,
					Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = btn,
				})
				label:SetAttribute("TextColor", "SubText")
				-- A thin accent rule under the active sub-tab; the label colour alone is
				-- easy to miss at 13px against a dark strip.
				local rule = create("Frame", {
					BackgroundColor3 = Theme.Accent, BorderSizePixel = 0,
					Size = UDim2.new(1, -12, 0, 2), Position = UDim2.new(0, 6, 1, -3),
					Visible = false, Parent = btn,
				})
				rule:SetAttribute("ElementColor", "Accent")

				btn.Activated:Connect(function() show(group) end)
				buttons[index] = { btn = btn, label = label, rule = rule, group = group }
			end

			if #groups > 0 then
				strip.Visible = true
				show(groups[1])
			end

			local api = { Instance = strip }
			function api:Get()
				return current and current.def.Name or nil
			end
			function api:Select(name)
				for _, g in ipairs(groups) do
					if g.def.Name == name then
						show(g)
						return true
					end
				end
				return false
			end
			-- The active page, so a caller can parent things that are not rows.
			function api:Page()
				return current and current.page or page
			end

			Tab._subtabs = api
			return api
		end

		return Tab
	end

	-- Repaint every element whose colour came from the palette. Called after a UI
	-- style changes the theme; runtime colours (status labels, errors) carry no
	-- ElementColor attribute and are left alone.
	function Library.UpdateTheme(theme)
		theme = theme or Theme
		for _, obj in ipairs(ScreenGui:GetDescendants()) do
			local key = obj:GetAttribute("ElementColor")
			if type(key) == "string" then
				-- A toggle track keeps its own on/off colour; ask it to repaint.
				local color = theme[key]
				if typeof(color) == "Color3" then
					pcall(function() obj.BackgroundColor3 = color end)
				end
			end
			local strokeKey = obj:GetAttribute("StrokeColor")
			if type(strokeKey) == "string" and typeof(theme[strokeKey]) == "Color3" then
				local line = obj:FindFirstChildOfClass("UIStroke")
				if line then
					line.Color = theme[strokeKey]
				end
			end
			if obj:GetAttribute("ToggleTrack") and type(obj:GetAttribute("ToggleShown")) == "boolean" then
				pcall(function() obj.BackgroundColor3 = obj:GetAttribute("ToggleShown") and theme.Accent or theme.Off end)
			end
			-- Tab icons and names ease back to these, so refresh the resting colour.
			local textKey = obj:GetAttribute("TextColor")
			if type(textKey) == "string" and typeof(theme[textKey]) == "Color3" and obj:IsA("GuiObject") then
				obj.TextColor3 = theme[textKey]
			end
			-- Icons drawn from frames copy their colour once, at paint time.
			if obj:GetAttribute("PaintedIcon") then
				local host = obj.Parent
				local color = host and host.TextColor3
				if host and color then
					for _, shape in ipairs(obj:GetChildren()) do
						if shape:IsA("Frame") then
							shape.BackgroundColor3 = color
						end
					end
				end
			end
		end
	end

	local resizer = makeResizable(BG, ScreenGui)
	Window.Instance = BG
	Window.SetSize = function(_, size)
		resizer.applySize(size)
	end
	Window.OnSizeChanged = resizer.onSizeChanged
	Window.OnClose = function(_, handler)
		table.insert(closeHooks, handler)
	end
	return Window
end
local ok, err = pcall(function()
	local Window = library:CreateWindow({ Title = "MAS Code Interpreter v6", ToggleKey = nil, Accent = Color3.fromRGB(94, 115, 255) })
	Window.SetSize(Window, { X = 800, Y = 600 })
	Window.OnSizeChanged(function() end)
end)
print("CreateWindow:", ok, err)