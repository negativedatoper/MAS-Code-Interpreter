local Color3 = {}
Color3.__index = Color3
Color3.__eq = function(a,b) return a.R==b.R and a.G==b.G and a.B==b.B end
function Color3.new(r,g,b) return setmetatable({R=r,G=g,B=b}, Color3) end
function Color3.fromRGB(r,g,b) return Color3.new(r/255,g/255,b/255) end
function Color3.fromHex(h) h = h:gsub("#","") return Color3.fromRGB(tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16)) end
function Color3.fromHSV(h,s,v)
  local i = math.floor(h*6); local f = h*6-i; local p=v*(1-s); local q=v*(1-f*s); local t=v*(1-(1-f)*s); i = i % 6
  if i==0 then return Color3.new(v,t,p) elseif i==1 then return Color3.new(q,v,p) elseif i==2 then return Color3.new(p,v,t)
  elseif i==3 then return Color3.new(p,q,v) elseif i==4 then return Color3.new(t,p,v) else return Color3.new(v,p,q) end
end
function Color3.toHSV(c)
  local mx = math.max(c.R,c.G,c.B); local mn = math.min(c.R,c.G,c.B); local d = mx-mn; local h = 0
  if d ~= 0 then
    if mx==c.R then h = ((c.G-c.B)/d)%6 elseif mx==c.G then h = (c.B-c.R)/d+2 else h = (c.R-c.G)/d+4 end
    h = h/6
  end
  return h,(mx==0 and 0 or d/mx),mx
end
local realType = type
function typeof(v)
  if realType(v) == "table" and getmetatable(v) == Color3 then return "Color3" end
  return realType(v)
end
function type(v)
  if realType(v) == "table" and getmetatable(v) == Color3 then return "userdata" end
  return realType(v)
end
local Instance = {}
local function newInst(class)
  local o = { ClassName = class, _attrs = {}, _kids = {} }
  function o:SetAttribute(k,v) self._attrs[k] = v end
  function o:GetAttribute(k) return self._attrs[k] end
  function o:IsA(c)
    if c == class then return true end
    if c == "GuiObject" then return class ~= "UIStroke" and class ~= "ScreenGui" end
    return false
  end
  function o:GetChildren() return self._kids end
  function o:GetDescendants()
    local out = {}
    local function walk(n) for _,k in ipairs(n._kids) do out[#out+1]=k; walk(k) end end
    walk(self); return out
  end
  function o:FindFirstChildOfClass(c) for _,k in ipairs(self._kids) do if k.ClassName==c then return k end end end
  return o
end
function Instance.new(c) return newInst(c) end
local function attach(parent, child) parent._kids[#parent._kids+1] = child child.Parent = parent return child end
Library = {}
ScreenGui = newInst("ScreenGui")
local Theme = {
	Background = Color3.fromRGB(16, 16, 16),
	Secondary  = Color3.fromRGB(27, 27, 27),
	Element    = Color3.fromRGB(34, 34, 34),
	ElementHover = Color3.fromRGB(42, 42, 42),
	Off        = Color3.fromRGB(55, 55, 55),
	Stroke     = Color3.fromRGB(171, 171, 171),
	Text       = Color3.fromRGB(255, 255, 255),
	SubText    = Color3.fromRGB(175, 175, 175),
	Accent     = Color3.fromRGB(100, 160, 255),
}
-- Which palette slot does this colour come from? Elements are built with the
-- palette baked in, so the slot has to be recovered if a style switch is going
-- to find them again later.
local function themeSlotFor(color)
	if typeof(color) ~= "Color3" then
		return nil
	end
	for key, value in pairs(Theme) do
		if typeof(value) == "Color3" and value == color then
			return key
		end
	end
	return nil
end

local function create(class, props, children)
	local inst = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then inst[k] = v end
	end
	if children then
		for _, c in children do c.Parent = inst end
	end
	if props.Parent then inst.Parent = props.Parent end
	-- Remember the palette slots this element was painted from. Attribute names
	-- match what Library.UpdateTheme reads.
	if inst:IsA("GuiObject") then
		local bg = themeSlotFor(inst.BackgroundColor3)
		if bg then inst:SetAttribute("ElementColor", bg) end
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			local fg = themeSlotFor(inst.TextColor3)
			if fg then inst:SetAttribute("TextColor", fg) end
		end
	end
	return inst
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
local UI_STYLES = {
    Default = { label = "Default (blue)" },
    Custom = { label = "Custom (RGB)" },
    Ocean = {
        label = "Ocean (blue)",
        Accent = Color3.fromRGB(64, 156, 255),
        AccentText = Color3.fromRGB(255, 255, 255),
        Background = Color3.fromRGB(14, 18, 22),
        Secondary = Color3.fromRGB(24, 31, 38),
        Element = Color3.fromRGB(31, 40, 49),
        ElementHover = Color3.fromRGB(40, 51, 62),
        Off = Color3.fromRGB(51, 61, 72),
        Stroke = Color3.fromRGB(68, 82, 96),
        Text = Color3.fromRGB(238, 245, 252),
        SubText = Color3.fromRGB(168, 184, 200),
    },
    Orange = {
        label = "Orange",
        Accent = Color3.fromRGB(255, 150, 61),
        AccentText = Color3.fromRGB(20, 16, 13),
        Background = Color3.fromRGB(20, 16, 13),
        Secondary = Color3.fromRGB(29, 23, 18),
        Element = Color3.fromRGB(38, 30, 23),
        ElementHover = Color3.fromRGB(49, 38, 29),
        Off = Color3.fromRGB(59, 47, 36),
        Stroke = Color3.fromRGB(78, 62, 47),
        Text = Color3.fromRGB(255, 247, 240),
        SubText = Color3.fromRGB(199, 182, 167),
    },
        Red = {
        label = "Red",
        Accent = Color3.fromRGB(242, 74, 74),
        AccentText = Color3.fromRGB(255, 255, 255),
        Background = Color3.fromRGB(20, 13, 13),
        Secondary = Color3.fromRGB(30, 18, 18),
        Element = Color3.fromRGB(38, 25, 25),
        ElementHover = Color3.fromRGB(49, 32, 32),
        Off = Color3.fromRGB(58, 39, 39),
        Stroke = Color3.fromRGB(78, 52, 52),
        Text = Color3.fromRGB(255, 243, 243),
        SubText = Color3.fromRGB(198, 170, 170),
    },
    Peach = {
        label = "Peach",
        Accent = Color3.fromRGB(255, 160, 143),
        AccentText = Color3.fromRGB(40, 20, 17),
        Background = Color3.fromRGB(22, 17, 16),
        Secondary = Color3.fromRGB(33, 25, 24),
        Element = Color3.fromRGB(42, 32, 30),
        ElementHover = Color3.fromRGB(54, 41, 38),
        Off = Color3.fromRGB(64, 50, 47),
        Stroke = Color3.fromRGB(86, 68, 64),
        Text = Color3.fromRGB(255, 246, 243),
        SubText = Color3.fromRGB(206, 185, 180),
    },
    Mint = {
        label = "Mint",
        Accent = Color3.fromRGB(89, 222, 186),
        AccentText = Color3.fromRGB(16, 36, 30),
        Background = Color3.fromRGB(13, 19, 17),
        Secondary = Color3.fromRGB(20, 29, 26),
        Element = Color3.fromRGB(26, 38, 34),
        ElementHover = Color3.fromRGB(34, 49, 44),
        Off = Color3.fromRGB(44, 60, 54),
        Stroke = Color3.fromRGB(58, 79, 71),
        Text = Color3.fromRGB(240, 250, 247),
        SubText = Color3.fromRGB(164, 188, 180),
    },
    Violet = {
        label = "Violet",
        Accent = Color3.fromRGB(167, 139, 250),
        AccentText = Color3.fromRGB(17, 15, 23),
        Background = Color3.fromRGB(17, 15, 23),
        Secondary = Color3.fromRGB(26, 23, 34),
        Element = Color3.fromRGB(34, 30, 44),
        ElementHover = Color3.fromRGB(44, 39, 57),
        Off = Color3.fromRGB(54, 48, 69),
        Stroke = Color3.fromRGB(71, 63, 90),
        Text = Color3.fromRGB(246, 243, 255),
        SubText = Color3.fromRGB(185, 177, 206),
    },
    Gold = {
        label = "Gold",
        Accent = Color3.fromRGB(230, 191, 79),
        AccentText = Color3.fromRGB(36, 27, 6),
        Background = Color3.fromRGB(19, 17, 13),
        Secondary = Color3.fromRGB(28, 25, 19),
        Element = Color3.fromRGB(36, 32, 24),
        ElementHover = Color3.fromRGB(46, 41, 31),
        Off = Color3.fromRGB(56, 50, 38),
        Stroke = Color3.fromRGB(74, 66, 50),
        Text = Color3.fromRGB(252, 249, 240),
        SubText = Color3.fromRGB(192, 184, 164),
    },
    Mono = {
        label = "Mono",
        Accent = Color3.fromRGB(214, 214, 214),
        AccentText = Color3.fromRGB(16, 16, 16),
        Background = Color3.fromRGB(16, 16, 16),
        Secondary = Color3.fromRGB(25, 25, 25),
        Element = Color3.fromRGB(33, 33, 33),
        ElementHover = Color3.fromRGB(42, 42, 42),
        Off = Color3.fromRGB(52, 52, 52),
        Stroke = Color3.fromRGB(70, 70, 70),
        Text = Color3.fromRGB(245, 245, 245),
        SubText = Color3.fromRGB(170, 170, 170),
    },
}
local UI_STYLE_ORDER = { "Default", "Custom", "Ocean", "Orange", "Red", "Peach", "Mint", "Violet", "Gold", "Mono" }
local UI_STYLE_KEYS = {
    "Accent", "AccentText", "Background", "Secondary", "Element",
    "ElementHover", "Off", "Stroke", "Text", "SubText",
}
-- The library palette as it was before any style was applied, captured by the
-- first applyUiStyle call so Default can be restored exactly. A Live pair records
-- the colours currently on screen, so switching styles mid-session never mistakes
-- the previous style's colours for the defaults.
local uiBaseEditor = {}
local uiStyleApplied = false

-- A hover/accent shade one step lighter than the accent, so a red style hover
-- does not flash blue.
local function shadeColor(color, amount)
    if typeof(color) ~= "Color3" then
        return nil
    end
    return Color3.new(
        math.clamp(color.R + amount, 0, 1),
        math.clamp(color.G + amount, 0, 1),
        math.clamp(color.B + amount, 0, 1)
    )
end

-- Elements are built once with their colours baked in, so a style switch has to
-- repaint them. The window labels every element with an ElementColor attribute
-- and every element stroke with StrokeColor, which is what gets rewritten here;
-- text that changes colour by state (tab icons, toggles) reads VLib.Theme live
-- and is refreshed by VLib.UpdateTheme.

-- Forward declarations: applyUiStyle is defined before the window and the editor
-- are built, so it cannot close over their later `local` declarations (the later
-- `local Window` is the Auto Prompt window, and an undeclared EditorTheme read as
-- a nil global, which is what made a style change crash on .repaint).
local MainWindow
local EditorTheme
-- The accent colour is read by the hand-built panels (logic graph chrome, rich text
-- toolbars) long before the editor theme table exists, so it needs the same forward
-- declaration as EditorTheme; without it every ACCENT.R read is a nil-global index.
local ACCENT

-- Hand-built panels (Rich Text, custom accent) are not created through VLib, so
-- they paint from their own colour tables. Each registers a repaint callback here
-- and applyUiStyle runs them; the list has to exist before the panels are built,
-- which is why this sits next to the style helpers instead of at the window.
local styleRepaints = {}

-- Two snapshots, and they are NOT interchangeable:
--   *Base  - what the library shipped with, taken once, not by applyUiStyle but
--            the moment the palette is created (see the hook under UI_STYLE_KEYS,
--            which fires before any code that could exit early). It is what
--            "Default" restores.
--   *Live  - what is on screen right now, updated at the end of every switch. It is
--            what a partial style inherits from.
-- The old code had a single table filled "the first time applyUiStyle runs" and
-- used it for both jobs, so picking Ocean first made Ocean's blues the definition
-- of Default, and a later partial style fell back to those instead of inheriting
-- from the colours actually on screen.
local uiBaseTheme, uiLiveTheme = {}, {}
local function captureBasePalette()
    local theme = VLib and VLib.Theme
    if not theme then
        return
    end
    for _, key in ipairs(UI_STYLE_KEYS) do
        if typeof(theme[key]) == "Color3" then
            uiBaseTheme[key] = theme[key]
            uiLiveTheme[key] = theme[key]
        end
    end
    if EditorTheme then
        for key, value in pairs(EditorTheme) do
            if typeof(value) == "Color3" then
                uiBaseEditor[key] = value
            end
        end
    end
end
if VLib and VLib.Theme then
    captureBasePalette()
end

-- The editor palette is built later than the library one, so its "shipped" snapshot
-- is taken on first sight instead. Called before the saved style is applied, which is
-- the only moment EditorTheme is still guaranteed to hold the colours from the file.
local function captureEditorBase()
    if not EditorTheme or next(uiBaseEditor) ~= nil then
        return
    end
    for key, value in pairs(EditorTheme) do
        if typeof(value) == "Color3" then
            uiBaseEditor[key] = value
        end
    end
end

-- Custom style: one accent colour in, a whole palette out. The greys keep the
-- accent's hue at a low saturation, so a red accent yields warm charcoal rather
-- than the flat greys a fixed table would give it.
local function customPalette(hex)
    local accent = Color3.fromHex(type(hex) == "string" and hex or "#5E73FF")
    local hue = select(1, Color3.toHSV(accent))
    local function tone(value, saturation)
        return Color3.fromHSV(hue, saturation, value)
    end
    local luminance = 0.299 * accent.R + 0.587 * accent.G + 0.114 * accent.B
    return {
        label = "Custom (RGB)",
        Accent = accent,
        AccentText = luminance > 0.62 and Color3.fromRGB(14, 14, 18) or Color3.fromRGB(255, 255, 255),
        Background = tone(0.09, 0.35),
        Secondary = tone(0.14, 0.30),
        Element = tone(0.19, 0.26),
        ElementHover = tone(0.24, 0.24),
        Off = tone(0.30, 0.20),
        Stroke = tone(0.38, 0.16),
        Text = tone(0.97, 0.05),
        SubText = tone(0.72, 0.10),
    }
end

local function applyUiStyle(name)
    local style = UI_STYLES[name] and name or "Default"
    if style == "Custom" then
        UI_STYLES.Custom = customPalette(settings.uiCustom)
    end
    local palette = UI_STYLES[style]
    settings.uiStyle = style
    local theme = VLib and VLib.Theme
    if not theme then
        return style
    end
    -- Normally seeded when the palette was created; this keeps the snapshots alive
    -- if applyUiStyle somehow runs first.
    if next(uiBaseTheme) == nil then
        captureBasePalette()
    end
    -- Default restores the shipped palette; every other style overrides it. A slot
    -- a style leaves out inherits from what is on screen now, not from the defaults,
    -- so a partial style layers onto the current look instead of reverting to black.
    local source = (style == "Default") and uiBaseTheme or palette
    for _, key in ipairs(UI_STYLE_KEYS) do
        local value = source[key]
        if typeof(value) ~= "Color3" then
            value = uiLiveTheme[key] or uiBaseTheme[key]
        end
        if typeof(value) == "Color3" then
            theme[key] = value
        end
    end
    for _, key in ipairs(UI_STYLE_KEYS) do
        if typeof(theme[key]) == "Color3" then
            uiLiveTheme[key] = theme[key]
        end
    end
    -- Shades the editor needs but the library has no slot for.
    theme.AccentHover = shadeColor(theme.Accent, 0.09) or theme.ElementHover
    theme.AccentGlow = shadeColor(theme.Accent, 0.2) or theme.Accent

    -- AccentText is what sits ON the accent (dropdown option rows, the active tab
    -- pill). It is not one of the palette slots the loop above resets, so it has to
    -- be re-derived from the style being applied; leaving it as "whatever the last
    -- light style set" left near-black text on a bright accent after switching.
    theme.AccentText = ((style ~= "Default") and palette.AccentText)
        or uiBaseTheme.AccentText or theme.AccentText or theme.Text
    theme.ElementText = theme.AccentText

    if EditorTheme then
        if style == "Default" then
            captureEditorBase()
        end
        -- The editor has no "shipped" snapshot until its tab has been built, so a
        -- Default switch before that falls back to the library defaults instead of
        -- leaving the previous style's colours in the editor.
        local fromTheme = {
            PanelBg = theme.Background,
            PanelSoft = theme.Secondary,
            EditorBg = theme.Background,
            SidebarBg = theme.Secondary,
            GutterBg = theme.Secondary,
            Element = theme.Element,
            ElementHover = theme.ElementHover,
            Border = theme.Stroke,
            Text = theme.Text,
            Muted = theme.SubText,
            Accent = theme.Accent,
        }
        local editorSource
        if style == "Default" then
            editorSource = next(uiBaseEditor) ~= nil and uiBaseEditor or fromTheme
        else
            editorSource = fromTheme
        end
        for key, value in pairs(editorSource) do
            if typeof(value) == "Color3" then
                EditorTheme[key] = value
            end
        end
    end

    local gui = MainWindow and MainWindow.Instance
    if gui then
        -- VLib tags the colours it baked in with attributes, so only those
        -- elements are rewritten; runtime colours (status text, warnings) stay.
        if type(VLib.UpdateTheme) == "function" then
            pcall(VLib.UpdateTheme, theme)
        end
        -- The editor keeps its palette in EditorTheme and relayouts on demand.
        if EditorTheme and type(EditorTheme.repaint) == "function" then
            pcall(EditorTheme.repaint)
        end
        -- Panels built by hand (Rich Text, accent picker) repaint themselves.
        for _, repaint in ipairs(styleRepaints) do
            pcall(repaint)
        end
    end
    uiStyleApplied = true
    return style
end

VLib = Library
Library.Theme = Theme
settings = { uiStyle = "Default", uiCustom = "#5E73FF" }
MainWindow = { Instance = ScreenGui }
captureBasePalette()

local BG = attach(ScreenGui, Instance.new("Frame"))
BG.BackgroundColor3 = Theme.Background
BG:SetAttribute("ElementColor", "Background")
local TopBar = attach(BG, Instance.new("Frame"))
TopBar.BackgroundColor3 = Theme.Secondary
TopBar:SetAttribute("ElementColor", "Secondary")
local LABEL = attach(BG, Instance.new("TextLabel"))
LABEL.TextColor3 = Theme.SubText
LABEL:SetAttribute("TextColor", "SubText")
local ROW = attach(BG, Instance.new("Frame"))
ROW.BackgroundColor3 = Theme.Element
ROW:SetAttribute("ElementColor", "Element")
local strokeObj = Instance.new("UIStroke")
strokeObj.Color = Theme.Stroke
attach(ROW, strokeObj)
ROW:SetAttribute("StrokeColor", "Stroke")
local RUN = attach(BG, Instance.new("Frame"))
RUN.BackgroundColor3 = Color3.fromRGB(255, 90, 90)
local toggle = attach(BG, Instance.new("Frame"))
toggle.BackgroundColor3 = Theme.Accent
toggle:SetAttribute("ToggleTrack", true)
toggle:SetAttribute("ToggleShown", true)
styleRepaints[#styleRepaints+1] = function() end

local function rgb(c) return string.format("(%3d,%3d,%3d)", math.floor(c.R*255+0.5), math.floor(c.G*255+0.5), math.floor(c.B*255+0.5)) end
local function report(tag)
  print(string.format("%-8s BG=%s Top=%s Row=%s Label=%s Stroke=%s Runtime=%s Toggle=%s",
    tag, rgb(BG.BackgroundColor3), rgb(TopBar.BackgroundColor3), rgb(ROW.BackgroundColor3),
    rgb(LABEL.TextColor3), rgb(strokeObj.Color), rgb(RUN.BackgroundColor3), rgb(toggle.BackgroundColor3)))
end

report("Default")
applyUiStyle("Ocean")
report("Ocean")
applyUiStyle("Mono")
report("Mono")
applyUiStyle("Default")
report("Default2")