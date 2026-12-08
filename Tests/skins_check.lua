-- Full-UI skin check for AzerothRoute: exercises Classic, Marble, Terminal, and Polestar round-trip
-- across all widget families plus every skin contract from load_check.lua section 30.
-- Run with: luajit Tests/skins_check.lua [generated addon directory]
package.path = "./?.lua;" .. package.path
local ROOT = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local failures = 0
local function fail(msg)
	failures = failures + 1
	print("FAIL: " .. tostring(msg))
end
local function check(cond, msg)
	if not cond then fail(msg) end
end
local function readFile(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

local function loadPack(name, namespace)
	local function loadManifest(path)
		local content = assert(readFile(path), "missing manifest " .. path)
		local directory = path:match("^(.*/)")
		local entries = {}
		if path:sub(-4) == ".toc" then
			for list in content:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for variable in list:gmatch("[%w_]+") do mock.saved[variable] = true end
			end
			for line in content:gmatch("[^\r\n]+") do
				if not line:match("^%s*#") then
					local entry = line:match("^%s*(%S.-)%s*$")
					if entry then entries[#entries + 1] = entry end
				end
			end
		else
			for tag, entry in content:gmatch('<(%a+) file="([^"]+)"') do
				if tag == "Script" or tag == "Include" then entries[#entries + 1] = entry end
			end
		end
		for _, entry in ipairs(entries) do
			local child = directory .. entry:gsub("\\", "/")
			if child:sub(-4) == ".lua" then
				assert(loadfile(child))(name, namespace)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(ROOT .. "/" .. name .. "/" .. name .. ".toc")
end

-- 1. Verify all procedural TGA skin art files exist on disk.
for _, tga in ipairs({
	"classic-panel.tga", "classic-check-mark.tga", "classic-diamond.tga", "classic-arrow.tga",
	"marble.tga", "scanlines.tga",
}) do
	check(readFile(ROOT .. "/AzerothRoute/Media/UI/" .. tga) ~= nil, "missing media file " .. tga)
end
-- Classic draws with the game's own art: its two imitations are gone (the rest still serve Marble and Terminal).
for _, tga in ipairs({ "classic-frame.tga", "classic-check-box.tga" }) do
	check(readFile(ROOT .. "/AzerothRoute/Media/UI/" .. tga) == nil, "Classic no longer ships " .. tga)
end

-- 2. Load AzerothRoute + AzerothRoute_Options.
local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
loadPack("AzerothRoute_Options", {})

local Theme, W = ns.Theme, ns.Widgets
local function own(f) return f.psSkin and f.psSkin.kit and f.psSkin.kit.api and f.psSkin.kit.api[Theme.SkinId()] or {} end
local function chrome(f, key, id)
	id = id or Theme.SkinId()
	return f.psChrome and f.psChrome[id] and f.psChrome[id][key] or {}
end
local function art(tex, suffix)
	local name = tex and tex:GetTexture()
	return type(name) == "string" and name:sub(-#suffix) == suffix
end
local function gold(tex)
	if not tex then return false end
	local r, g, b = tex:GetVertexColor()
	return r > 0.99 and math.abs(g - 0.82) < 0.01 and b < 0.01
end

-- 3. Check all skins registered cleanly.
for _, rec in ipairs({ { "classicwow", Theme.ClassicSkin }, { "marble", Theme.MarbleSkin }, { "terminal", Theme.TerminalSkin } }) do
	check(rec[2] and rec[2].ok, "skin " .. rec[1] .. " did not register: " .. tostring(rec[2] and rec[2].why))
end

-- 4. Build representative UI widgets and skinned surfaces.
local KINDS = { "window", "panel", "sidebar", "inset", "button", "dropdown", "editbox", "checkbox", "tab", "tile" }
local frames = {}
for _, kind in ipairs(KINDS) do
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetSize(200, 120)
	-- The mock reports a fixed 100x20; these surfaces answer their real size (painters read the height).
	f.GetWidth = function() return 200 end
	f.GetHeight = function() return 120 end
	Theme.Skin(f, kind)
	frames[kind] = f
end

-- A single-line edit box (the size of a search field); frames.editbox stays a tall multi-line well.
local lineBox = CreateFrame("Frame", nil, UIParent)
lineBox:SetSize(200, 24)
Theme.Skin(lineBox, "editbox")

local btn = W.Button(UIParent, "Predeterm.", function() end, {})
btn.IsEnabled = function() return true end
local primary = W.Button(UIParent, "Cerrar", function() end, { primary = true })
primary.IsEnabled = function() return true end
local checkbox = W.Checkbox(UIParent)

-- Real setting widgets inside CompactRow containers + Scroll + SectionCard + Cards + Chip + ProgressLine + Tip.
local toggleVal = true
local toggleRow = W.Toggle(UIParent, "Objetivo constante", nil, "desc", nil, {
	get = function() return toggleVal end,
	set = function(v) toggleVal = v and true or false end,
})
W.CompactRow(toggleRow)
toggleRow:Refresh()

local function trackSize(obj)
	local w, h = 100, 20
	obj.SetSize = function(_, nw, nh) w, h = nw, nh end
	obj.SetWidth = function(_, nw) w = nw end
	obj.SetHeight = function(_, nh) h = nh end
	obj.GetWidth = function() return w end
	obj.GetHeight = function() return h end
end

local sliderVal = 5.5
local sliderRow = W.Slider(UIParent, "Vel. giro camara", nil, 1.0, 10.0, 0.5, "%.1f", "desc", nil, {
	get = function() return sliderVal end,
	set = function(v) sliderVal = v end,
})
sliderRow.Label.SetTextColor = sliderRow.Label.SetVertexColor
trackSize(sliderRow.Thumb)
W.CompactRow(sliderRow)
W.LayoutRow(sliderRow, 360)
sliderRow:Refresh()

local ddVal = "shift"
local ddChoices = {
	{ value = "shift", text = "Mayus" },
	{ value = "ctrl", text = "Ctrl" },
	{ value = "alt", text = "Alt" },
}
local ddRow = W.Dropdown(UIParent, "Tecla Despojar", nil, ddChoices, "desc", nil, {
	get = function() return ddVal end,
	set = function(v) ddVal = v end,
})
trackSize(ddRow.Button)
W.CompactRow(ddRow)
W.LayoutRow(ddRow, 360)
ddRow:Refresh()

local cardsVal = "a"
local cardsRow = W.Cards(UIParent, "Estilo", nil, {
	{ value = "a", text = "Opcion A", draw = function() end },
	{ value = "b", text = "Opcion B", draw = function() end },
}, "desc", { get = function() return cardsVal end, set = function(v) cardsVal = v end })
W.CompactRow(cardsRow)
W.LayoutRow(cardsRow, 360)
cardsRow:Refresh()

local section = W.SectionCard(UIParent)
section:SetTitle("Controles")

local chip = W.Chip(UIParent)
W.SetChip(chip, "1-10", "accent")

local prog = W.ProgressLine(UIParent, 4)
W.SetProgress(prog, 0.6, 120, false)

local scroll = W.Scroll(UIParent)
scroll:SetSize(220, 100)
scroll.GetHeight = function() return 100 end
do
	local sv = 0
	scroll.SetVerticalScroll = function(_, v) sv = v end
	scroll.GetVerticalScroll = function() return sv end
end
trackSize(scroll.Bar)
W.SetScrollContent(scroll, 400, 100)

local tipOwner = CreateFrame("Frame", nil, UIParent)
local tip = W.Tip(tipOwner, "Classic Tip", { "Tooltip line" })

-- GuideFrame copy + Hub + Target list (load_check section 30 parity).
local selected, nTabs, closed = 1, 2, nil
local copy = ns.UI.GuideFrame.Copy(UIParent, {
	GetTabs = function()
		local tabs = {}
		for i = 1, nTabs do tabs[i] = { guideId = "classic-test-" .. i, title = "Guide " .. i } end
		return tabs, selected
	end,
	CloseTab = function(index) closed = index end,
})
copy.RenderTabs()
copy.frame:Show()
copy.parts.strip:Show()
local guideTab, add = copy.tabs[1], copy.parts.strip.Add
local close = guideTab.Close
local nav = copy.parts.nav
nav.Report:Show()
local iconButtons = { close, add, nav.Prev, nav.Next, nav.Nearby, nav.Report, nav.Lookup, nav.Menu }
local enabled = true
add.Enable = function() enabled = true end
add.Disable = function() enabled = false end
add.IsEnabled = function() return enabled end
local buttonStates = { "Normal", "Pushed", "Disabled", "Highlight" }
for _, button in ipairs(iconButtons) do
	local states = {}
	for _, state in ipairs(buttonStates) do
		button["Get" .. state .. "Texture"] = function() return states[state] end
		button["Set" .. state .. "Texture"] = function(_, tex)
			assert(tex, "Usage: self:Set" .. state .. "Texture(asset)")
			states[state] = tex
		end
	end
end
local priorAdd = add:CreateTexture()
priorAdd:SetTexture("prior-add-art")
add:SetNormalTexture(priorAdd)

local hub = W.Shell("AzerothRouteFullSkinHubProbe", { rail = true, title = "Hub" })
hub:Show()
local sections = { { key = "Guides", label = "Guides" }, { key = "Talents", label = "Talents" } }
W.ShellRail(hub, sections, nil, "Guides", function() end)
local navItems = {
	{ heading = true, label = "Juego" },
	{ key = "controles", label = "Controles", icon = "guides" },
	{ key = "interfaz", label = "Interfaz", icon = "palette" },
}
W.ShellNav(hub, navItems, "controles", function() end)

local buttons = ns.QoL.Buttons
local target = CreateFrame("Button", nil, UIParent)
target:SetSize(24, 24)
local list = buttons.NewListFaces(UIParent, 2, true)
for _, row in ipairs(list.rows) do row.Name.SetTextColor = row.Name.SetVertexColor end
local savedPortraits = ns.Get("qol.targetPortraits")
ns.Set("qol.targetPortraits", "flat")
local entries = { { name = "Innkeeper", verb = "turnin" }, { name = "Trainer", verb = "talk", near = true } }
local function paintTargets() buttons.PaintListFaces(list, target, entries, "right") end

local savedSkin = ns.Get("ui.skin")
local white, round = Theme.Media("white"), Theme.Media("round-8")

-- The Blizzard pieces Classic reads, stubbed: atlases the client may have, templates it draws its own art
-- from ("donors"), and the backdrop mixin. The plain mock has none of them, so by default Classic must fall
-- back to the game's interface files.
local blizzard = { atlases = {} }
do
	local meta = getmetatable(UIParent)
	local base = meta.__index
	meta.__index = function(t, k)
		if k == "SetAtlas" then return function(self, a) self._atlas = a; self._texture = nil end end
		if k == "GetAtlas" then return function(self) return self._atlas end end
		if k == "SetTexture" then
			return function(self, x) self._atlas = nil; self._texture = x return true end
		end
		if k == "SetBackdrop" then return function(self, bd) self._backdrop = bd end end
		return base(t, k)
	end
	_G.C_Texture = { GetAtlasInfo = function(name) return blizzard.atlases[name] and { width = 16, height = 16 } or nil end }
	_G.BackdropTemplateMixin = {}
	local realCreate = CreateFrame
	local function piece(owner, atlas, w, h)
		local t = owner:CreateTexture()
		t:SetAtlas(atlas)
		if w then t.GetSize = function() return w, h end end
		return t
	end
	local function nineSlice(owner, tag)
		local n = {}
		for _, k in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner" }) do
			n[k] = piece(owner, tag .. "-" .. k, 16, 16)
		end
		for _, k in ipairs({ "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }) do n[k] = piece(owner, tag .. "-" .. k) end
		return n
	end
	function blizzard.install()
		_G.CreateFrame = function(kind, name, parent, template)
			local f = realCreate(kind, name, parent, template)
			if template == "ButtonFrameTemplateNoPortrait" then
				f.NineSlice = nineSlice(f, "donor-window")
				f.Bg = piece(f, "donor-window-bg")
			elseif template == "InsetFrameTemplate" then
				f.NineSlice = nineSlice(f, "donor-inset")
			elseif template == "UICheckButtonTemplate" then
				local box, mark = piece(f, "donor-checkbox"), piece(f, "donor-checkmark")
				f.GetNormalTexture, f.GetCheckedTexture = function() return box end, function() return mark end
			elseif template == "UIPanelCloseButton" then
				local tex = {}
				for _, state in ipairs({ "Normal", "Pushed", "Disabled", "Highlight" }) do
					tex[state] = piece(f, "donor-close-" .. state)
					f["Get" .. state .. "Texture"] = function() return tex[state] end
				end
			end
			return f
		end
		Theme.Chrome.ResetDonors()
	end
	function blizzard.remove()
		_G.CreateFrame = realCreate
		blizzard.atlases = {}
		Theme.Chrome.ResetDonors()
	end
end
-- Every texture the mock has drawn: none may be one of AzerothRoute's own classic-*.tga.
local function classicArtLeft(shownOnly)
	local found = {}
	for _, f in ipairs(mock.frames) do
		local t = f._texture
		if type(t) == "string" and t:lower():find("classic%-") then
			local visible = true
			local p = f
			while p and visible do
				visible = p:IsShown() and true or false
				p = p._parent
			end
			if not shownOnly or visible then found[#found + 1] = t end
		end
	end
	return found
end

-- =========================================================================
-- 5. CLASSIC (classicwow) FULL-UI CHECKS
-- =========================================================================
ns.Set("ui.skin", "classicwow")
check(Theme.SkinId() == "classicwow", "Classic must be active")
local win = frames.window
check(win.psSkin.bg:GetTexture() == white, "Classic: window must be square")
check(not (win.psSkin.ring and win.psSkin.ring:IsShown()), "Classic: rounded edge must be hidden")
-- Without a Blizzard template to copy, the window and panels wear the game's own border files.
local function backdropFile(f) return own(f).edge and own(f).edge._bdFrame and own(f).edge._bdFrame._backdrop and own(f).edge._bdFrame._backdrop.edgeFile end
check(own(win).edge and own(win).edge:IsShown() and tostring(backdropFile(win)):find("UI-DialogBox-Border", 1, true),
	"Classic: window must use the game's UI-DialogBox-Border")
check(own(tip).edge and own(tip).edge:IsShown() and tostring(backdropFile(tip)):find("UI-Tooltip-Border", 1, true),
	"Classic: tooltip must use the game's UI-Tooltip-Border")

-- Buttons: crimson panel art + press state + gold text
check(btn.psSkin.red and btn.psSkin.red[2]:IsShown(), "Classic: button must use red panel art")
check(not btn.psSkin.bg:IsShown(), "Classic: house ground must be hidden under red button")
check(art(btn.psSkin.red[1], "UI-Panel-Button-Up"), "Classic: button at rest uses Up texture")
btn:GetScript("OnMouseDown")(btn)
check(btn.psPressed == true and art(btn.psSkin.red[1], "UI-Panel-Button-Down"), "Classic: button pressed uses Down texture")
btn:GetScript("OnMouseUp")(btn)
check(not btn.psPressed and art(btn.psSkin.red[1], "UI-Panel-Button-Up"), "Classic: button release restores Up texture")
local pr, pg, pb = Theme.PrimaryText()
check(pr == 1 and pb == 0, "Classic: primary button text must be gold")
check(primary.psSkin.red and primary.psSkin.red[2]:IsShown(), "Classic: primary button must use red panel art")

-- Toggle: square bronze-rimmed checkbox + gold checkmark, capsule hidden
local tog = chrome(toggleRow, "toggle")
check(tog.box and tog.box:IsShown(), "Classic: toggle must show square checkbox")
check(art(tog.box.Bg, "UI-CheckBox-Up"), "Classic: toggle box must use the game's UI-CheckBox-Up")
check(tog.box.Mark:IsShown() and art(tog.box.Mark, "UI-CheckBox-Check"), "Classic: checked toggle must show the game's UI-CheckBox-Check")
check(not toggleRow.Track.Fill:IsShown() and not toggleRow.Knob:IsShown(), "Classic: capsule switch must be hidden")
toggleVal = false
toggleRow:Refresh()
check(not tog.box.Mark:IsShown(), "Classic: unchecked toggle must hide checkmark")
toggleVal = true
toggleRow:Refresh()

-- Real Checkbox
check(art(checkbox.psSkin.box.psSkin.bg, "UI-CheckBox-Up"), "Classic: W.Checkbox must use the game's UI-CheckBox-Up")
check(art(checkbox.psSkin.check, "UI-CheckBox-Check"), "Classic: W.Checkbox must use the game's UI-CheckBox-Check")

-- Slider: diamond thumb, steppers < > click behavior, gold label & value
local sChrome = chrome(sliderRow, "slider")
trackSize(sChrome.track.Fill)
sliderRow:Refresh()
check(art(sliderRow.Thumb, "UI-SliderBar-Button-Horizontal"), "Classic: slider thumb must be the game's slider button")
check(art(sChrome.prev.Arrow, "UI-SpellbookIcon-PrevPage-Up") and art(sChrome.next.Arrow, "UI-SpellbookIcon-NextPage-Up"),
	"Classic: slider steppers must use the game's page arrows")
check(sChrome.track and sChrome.track:IsShown(), "Classic: slider must show custom track")
check(sChrome.prev and sChrome.prev:IsShown() and sChrome.next and sChrome.next:IsShown(), "Classic: slider must show < > steppers")
check(sliderRow.psStepBack == 16 and sliderRow.psStepForward == 16, "Classic: slider must reserve stepper insets")
check(type(sliderRow.psChromeFill) == "function", "Classic: slider must attach psChromeFill for live drag")
local fillBefore = sChrome.track.Fill:GetWidth()
sliderRow.Slider:GetScript("OnValueChanged")(sliderRow.Slider, 8.0, false)
check(sChrome.track.Fill:GetWidth() > fillBefore, "Classic: live slider paint must grow custom track fill")
sChrome.next:GetScript("OnClick")(sChrome.next)
check(math.abs(sliderVal - 6.0) < 0.01, "Classic: slider > stepper must increment value to 6.0")
sChrome.prev:GetScript("OnClick")(sChrome.prev)
check(math.abs(sliderVal - 5.5) < 0.01, "Classic: slider < stepper must decrement value back to 5.5")
check(not sliderRow.ValueHit.psSkin.bg:IsShown(), "Classic: slider value box background must hide at rest")
do
	local r, g, b = sliderRow.Label:GetVertexColor()
	check(r > 0.95 and g > 0.95 and b > 0.95, "Classic: compact option row label is white, as in the modern Settings panel")
end

-- Stepped Dropdown: ◀ [ Mayús ] ▶ click cycling & strict width fit
local dChrome = chrome(ddRow, "dropdown")
check(dChrome.prev and dChrome.prev:IsShown() and dChrome.next and dChrome.next:IsShown(), "Classic: dropdown must show ◀ ▶ steppers")
check(not ddRow.Button.Arrow:IsShown(), "Classic: dropdown default chevron must hide when stepped")
check(ddRow.Button:GetWidth() == 168 - 2 * (22 + 2), "Classic: stepped dropdown center must fit inside psBoxW")
dChrome.next:GetScript("OnClick")(dChrome.next)
check(ddVal == "ctrl" and ddRow.Button.Label:GetText() == "Ctrl", "Classic: dropdown ▶ stepper must cycle to next choice")
dChrome.prev:GetScript("OnClick")(dChrome.prev)
check(ddVal == "shift" and ddRow.Button.Label:GetText() == "Mayus", "Classic: dropdown ◀ stepper must cycle back")

-- Scrollbar: minimal WoW Settings bronze rod + bare clickable ▲ ▼ arrows
local sb = scroll.Bar
local sbChrome = chrome(sb, "scrollbar")
check(sb.psCustomThumb and sb:GetWidth() == 12, "Classic: scrollbar must use 12px minimal width")
check(sbChrome.track and not sbChrome.track:IsShown(), "Classic: minimal scrollbar hides heavy channel box")
check(sbChrome.up and sbChrome.up:IsShown() and sbChrome.down and sbChrome.down:IsShown(), "Classic: scrollbar must show ▲ ▼ arrows")
check(art(sbChrome.up.Arrow, "UI-ScrollBar-ScrollUpButton-Up") and art(sbChrome.down.Arrow, "UI-ScrollBar-ScrollDownButton-Up"),
	"Classic: scrollbar arrows must be the game's own")
check(art(dChrome.prev.Arrow, "UI-SpellbookIcon-PrevPage-Up") and art(dChrome.next.Arrow, "UI-SpellbookIcon-NextPage-Up"),
	"Classic: dropdown steppers must use the game's page arrows")
check(art(dChrome.prev.Bg, "UI-Panel-Button-Up"), "Classic: dropdown steppers must wear the game's panel button")
sbChrome.down:GetScript("OnClick")(sbChrome.down)
check(scroll:GetVerticalScroll() == 60, "Classic: scrollbar ▼ button must scroll down")
sbChrome.up:GetScript("OnClick")(sbChrome.up)
check(scroll:GetVerticalScroll() == 0, "Classic: scrollbar ▲ button must scroll up")

-- Translucent preset opacity & WoW-native subject colors
check(ns.ThemeInternal and ns.ThemeInternal.SKINS.classicwow.preset["ui.bgOpacity"] == 0.85, "Classic: translucent bgOpacity 0.85")
do
	local qr, qg, qb = Theme.Color("quest")
	local nr, ng, nb = Theme.Color("npc")
	check(qr > 0.99 and math.abs(qg - 0.82) < 0.01 and qb < 0.01, "Classic: quest color must be WoW gold #ffd100")
	check(nr > 0.94 and ng > 0.90 and nb > 0.84, "Classic: npc color must be crisp warm white #f5efe0")
end

-- Shell, Nav, SectionCard, Cards, Chip, Progress
check(chrome(hub, "shell").barBg and chrome(hub, "shell").barBg:IsShown(), "Classic: shell header bar gradient must show")
check(chrome(hub.navButtons[1], "navRow").hdr and chrome(hub.navButtons[1], "navRow").hdr:IsShown(), "Classic: nav heading must show bronze bar")
check(chrome(hub.navButtons[2], "navRow").rail and chrome(hub.navButtons[2], "navRow").rail:IsShown(), "Classic: active nav row must show gold left rail")
check(chrome(section, "sectionCard").rule and chrome(section, "sectionCard").rule:IsShown(), "Classic: section card must show bronze divider")
check(chrome(cardsRow.psCardBy.a, "card").rim and chrome(cardsRow.psCardBy.a, "card").rim:IsShown(), "Classic: card must show bronze rim")
check(chrome(chip, "chip").bg and chrome(chip, "chip").bg:IsShown() and not chip.Bg:IsShown(), "Classic: chip must use square bronze backing")
check(chrome(prog, "progress").rim ~= nil, "Classic: progress bar must show bronze rim")

-- Tabs, GuideFrame contour/progress bar, 3-tier IconButtons & Target list
copy.ApplySkin()
copy.ApplyStyle()
copy.RenderTabs()
local guideArt = guideTab.psClassicTab
local railTab = hub.railButtons[1]
check(guideArt and guideArt.style == "file-tab" and guideArt.state == "active" and guideArt[2]:IsShown() and art(guideArt[2], "UI-OptionsFrame-ActiveTab") and not guideTab.Bar:IsShown(),
	"Classic: the active guide tab wears the game's own active tab")
check(railTab.psClassicTab and railTab.psClassicTab.style == "file-tab" and railTab.psClassicTab[2]:IsShown() and not railTab.Under:IsShown(),
	"Classic: hub tab wears the game's own tab")
check(not copy.parts.band:IsShown(), "Classic: Polestar contour band must be hidden on GuideFrame")
check(copy.parts.foot.Status and copy.parts.foot.Status:IsShown() and not copy.parts.foot.Line:IsShown(),
	"Classic: GuideFrame must show classic framed UI-StatusBar progress bar")
check(not hub.Rail.Band:IsShown(), "Classic: modern hub band hidden")
check(hub.BarClose.psClassicIconStyle == "close", "Classic: window close button uses Tier 1 crimson close")
for _, button in ipairs({ add, nav.Prev, nav.Next, nav.Nearby, nav.Report, nav.Lookup, nav.Menu }) do
	local icSt = chrome(button, "iconButton")
	check(button.psClassicIconStyle == "toolbar" and icSt.tbBg and icSt.tbBg:IsShown() and gold(button.Icon),
		"Classic: toolbar iconButton " .. tostring(button.psIconName) .. " must use dark metallic pewter-bronze plate + gold icon")
end
for _, bareBtn in ipairs({ close, copy.parts.card.Tip.Toggle }) do
	local icSt = chrome(bareBtn, "iconButton")
	check(bareBtn.psClassicIconStyle == "bare" and (not icSt.tbBg or not icSt.tbBg:IsShown()) and gold(bareBtn.Icon),
		"Classic: inline/tab-close iconButton must stay bare clean gold glyph")
end
paintTargets()
local function ruby(bg) local r, g, b = bg:GetVertexColor(); return bg:IsShown() and r > 0.28 and g < 0.15 and b < 0.11 end
check(ruby(list.mark.Bg) and ruby(list.rows[1].Bg) and gold(list.rows[1].Name) and gold(list.rows[1].Face), "Classic: target list styling")
check(not Theme.SkinInfo("classicwow").failed, "Classic skin had runtime failure")
check(hub.BarClose.psClassicIcon and art(hub.BarClose.psClassicIcon[1], "UI-Panel-MinimizeButton-Up")
	and art(hub.BarClose.psClassicIcon[2], "UI-Panel-MinimizeButton-Down"), "Classic: the close button must wear the game's own close art")
do
	local left = classicArtLeft()
	check(#left == 0, "Classic: AzerothRoute's own classic-*.tga still painted: " .. tostring(left[1]))
end

-- With the client's own templates and atlases present, Classic copies them instead of the plain files.
-- The probe: with no atlas at all, every one Classic paints with is reported missing.
do
	local names = Theme.ClassicAtlasNames()
	check(#names > 40, "Classic: the atlas list is the one table the painters read")
	local found, total, missing = Theme.ClassicAtlasReport()
	check(found == 0 and total == #names and #missing == #names, "Classic: no atlas in the client -> all reported missing")
end

-- With the modern atlases present, Classic draws with them directly (the templates, when also present, lose).
do
	local names = Theme.ClassicAtlasNames()
	blizzard.install()
	blizzard.atlases = {}
	for _, n in ipairs(names) do blizzard.atlases[n] = true end
	ns.Set("ui.skin", "marble")
	ns.Set("ui.skin", "classicwow")
	sliderRow:Refresh(); toggleRow:Refresh(); ddRow:Refresh(); W.SetScrollContent(scroll, 400, 100)
	copy.ApplySkin(); copy.ApplyStyle(); copy.RenderTabs()
	W.SetProgress(prog, 0.6, 120, false)
	mock:RunTimers(1)
	for _, b in ipairs(iconButtons) do W.SetIcon(b, b.psIconName) end
	local sc, tc, dc = chrome(sliderRow, "slider"), chrome(toggleRow, "toggle"), chrome(ddRow, "dropdown")
	check(sliderRow.Thumb._atlas == "Minimal_SliderBar_Button", "Classic atlases: slider thumb is Minimal_SliderBar_Button")
	check(sc.prev.Arrow._atlas == "Minimal_SliderBar_Button_Left" and sc.next.Arrow._atlas == "Minimal_SliderBar_Button_Right",
		"Classic atlases: slider steppers are Minimal_SliderBar_Button_Left/Right")
	check(sc.trackPieces and sc.trackPieces[1]._atlas == "Minimal_SliderBar_Left" and sc.trackPieces[2]._atlas == "_Minimal_SliderBar_Middle"
		and sc.trackPieces[3]._atlas == "Minimal_SliderBar_Right", "Classic atlases: slider track is the three Minimal_SliderBar pieces")
	check(tc.box.Bg._atlas == "checkbox-minimal" and tc.box.Mark._atlas == "checkmark-minimal",
		"Classic atlases: toggle is checkbox-minimal + checkmark-minimal, not the template's")
	check(checkbox.psSkin.box.psSkin.bg._atlas == "checkbox-minimal" and checkbox.psSkin.check._atlas == "checkmark-minimal",
		"Classic atlases: W.Checkbox is checkbox-minimal + checkmark-minimal")
	local ch = checkbox.psSkin.check
	local cr, cg, cb, ca = ch:GetVertexColor()
	check(cr == 1 and cg == 1 and cb == 1 and (ca or 1) == 1, "Classic atlases: the checkmark is drawn untinted (full strength)")
	local sb2 = chrome(sb, "scrollbar")
	check(sb2.up.Arrow._atlas == "minimal-scrollbar-arrow-top" and sb2.down.Arrow._atlas == "minimal-scrollbar-arrow-bottom",
		"Classic atlases: scrollbar arrows are minimal-scrollbar-arrow-top/-bottom")
	local sbThumb = sb.Thumb or sb.psThumb
	check(sbThumb and sbThumb._atlas == "minimal-scrollbar-small-thumb-middle", "Classic atlases: scrollbar thumb")
	check(sb2.track and sb2.track:IsShown() and sb2.track.Bg._atlas == "!minimal-scrollbar-track-middle", "Classic atlases: scrollbar track")
	check(dc.prev.Arrow._atlas == "Minimal_SliderBar_Button_Left" and dc.prev.Bg._atlas == "common-button-square-gray-up",
		"Classic atlases: dropdown steppers are grey square buttons with the slider arrows")
	check(frames.dropdown.psSkin.bg._atlas == "common-dropdown-textholder", "Classic atlases: dropdown field is common-dropdown-textholder")
	do
		-- The selector arrows sit small inside their 22px grey buttons, not stretched to fill them.
		local sizes = {}
		for _, k in ipairs({ "prev", "next" }) do
			local key = k
			dc[key].Arrow.SetSize = function(_, w, h) sizes[key] = { w, h } end
		end
		ddRow:Refresh()
		local ok = true
		for _, k in ipairs({ "prev", "next" }) do
			local s = sizes[k]
			ok = ok and s and s[1] <= 14 and s[2] <= 14
		end
		check(ok, "Classic atlases: selector arrows are at most 14px, not the 22px button")
	end
	local es = own(lineBox).search
	check(es and es[1]._atlas == "common-search-border-left" and es[2]._atlas == "common-search-border-middle"
		and es[3]._atlas == "common-search-border-right" and es[2]:IsShown(), "Classic atlases: a single-line edit box wears the common-search border")
	local tall = own(frames.editbox)
	check(not (tall.search and tall.search[2]:IsShown()), "Classic atlases: a tall multi-line well never stretches the one-line search border")
	check(tall.edge and tall.edge:IsShown(), "Classic atlases: a tall multi-line well wears the inset edge")
	local close = hub.BarClose.psClassicIcon
	check(close[1]._atlas == "RedButton-Exit" and close[2]._atlas == "RedButton-exit-pressed" and close[3]._atlas == "RedButton-Exit-Disabled"
		and close[4]._atlas == "RedButton-Highlight", "Classic atlases: window close is the RedButton-Exit set, not the template's")
	for _, button in ipairs({ add, nav.Prev, nav.Next, nav.Nearby, nav.Report, nav.Lookup, nav.Menu }) do
		local p = button.psClassicIcon
		check(p and p.active and p[1]._atlas == "common-button-square-gray-up" and p[2]._atlas == "common-button-square-gray-down",
			"Classic atlases: icon button " .. tostring(button.psIconName) .. " is a common-button-square-gray")
		check(p and p[4]:GetTexture() == button.Icon:GetTexture() and gold(button.Icon), "Classic atlases: its glyph is gold and its highlight is the glyph")
		check(not (chrome(button, "iconButton").tbBg and chrome(button, "iconButton").tbBg:IsShown()), "Classic atlases: no flat plate under the grey square")
	end
	local gt = guideTab.psClassicTab
	check(gt and gt.style == "atlas-tab" and gt[1]._atlas == "Options_Tab_Active_Left" and gt[2]._atlas == "Options_Tab_Active_Middle",
		"Classic atlases: tabs are the Options_Tab set")
	check(chrome(hub.navButtons[1], "navRow").hdr._atlas == "Options_CategoryHeader_1", "Classic atlases: nav heading is Options_CategoryHeader_1")
	local on = chrome(hub.navButtons[2], "navRow")
	check(on.sel and on.sel:IsShown() and on.sel._atlas == "Options_List_Active", "Classic atlases: the open nav row is Options_List_Active")
	check(on.hover and on.hover._atlas == "Options_List_Hover", "Classic atlases: nav rows hover with Options_List_Hover")
	-- The square hover shape (Theme/Battlenet.lua) repaints after the row's chrome on a theme change (painters
	-- run in no set order): it reshapes the house's hover only, never the skin's atlas (a white block in game).
	-- (The mock keeps no regions: the row hands back its skin hover as the client does, in the HIGHLIGHT layer.)
	local row = hub.navButtons[2]
	row.GetRegions = function() return on.hover end
	on.hover.GetDrawLayer = function() return "HIGHLIGHT" end
	ns.Widgets.RepaintButton(row)
	row.GetRegions = nil
	check(on.hover._atlas == "Options_List_Hover" and on.hover:GetTexture() == nil,
		"Classic atlases: a repaint keeps the nav row's Options_List_Hover (no white block on hover)")
	check(chrome(section, "sectionCard").hdr._atlas == "Options_CategoryHeader_2", "Classic atlases: section header is Options_CategoryHeader_2")
	check(prog.Track._atlas == "common-stat-bar-BG" and prog.Fill._atlas == "common-stat-bar-white", "Classic atlases: progress is the common-stat-bar")
	check(own(win).edge._kind == "nineslice" and own(win).edge._ns9.TopLeftCorner._atlas == "donor-window-TopLeftCorner",
		"Classic atlases: the game's own window template keeps the frame while it has one")
	local found, total, missing = Theme.ClassicAtlasReport()
	check(found == #names and total == #names and #missing == 0, "Classic atlases: probe reports nothing missing when all exist")
	do
		local lines = {}
		local print0 = ns.Print
		ns.Print = function(...) lines[#lines + 1] = table.concat({ ... }, " ") end
		blizzard.atlases["Options_List_Hover"] = nil
		blizzard.atlases["minimal-scrollbar-arrow-top"] = nil
		ns.RunCommand("atlas")
		ns.Print = print0
		local line = table.concat(lines, "\n")
		local f2, t2, m2 = Theme.ClassicAtlasReport()
		check(f2 == #names - 2 and #m2 == 2, "Classic atlases: probe counts exactly the missing ones")
		check(line:find("Options_List_Hover", 1, true) and line:find("minimal-scrollbar-arrow-top", 1, true)
			and not line:find("Options_List_Active", 1, true), "Classic atlases: /ar atlas names exactly the missing ones: " .. line)
		check(line:find(tostring(#names - 2), 1, true), "Classic atlases: /ar atlas says how many exist")
	end
	do
		local left = classicArtLeft(true)
		check(#left == 0, "Classic (atlases): AzerothRoute's own classic-*.tga still painted: " .. tostring(left[1]))
	end
	blizzard.remove()
end

-- Atlases missing but the client's templates present: Classic copies the templates.
blizzard.install()
blizzard.atlases = { ["Minimal_SliderBar_Button"] = true }
ns.Set("ui.skin", "marble")
ns.Set("ui.skin", "classicwow")
check(own(win).edge and own(win).edge:IsShown() and own(win).edge._kind == "nineslice"
	and own(win).edge._ns9.TopLeftCorner._atlas == "donor-window-TopLeftCorner",
	"Classic: window must copy the game's ButtonFrameTemplate border")
check(own(win).nativeBg and own(win).nativeBg:IsShown() and own(win).nativeBg._atlas == "donor-window-bg",
	"Classic: window must show the template's own background")
check(win.psSkin.bg:GetTexture() == white, "Classic: the window ground stays a plain colour over it")
check(own(tip).edge and own(tip).edge._kind == "nineslice" and own(tip).edge._ns9.TopLeftCorner._atlas == "donor-inset-TopLeftCorner",
	"Classic: panels must copy the game's InsetFrameTemplate border")
check(chrome(toggleRow, "toggle").box.Bg._atlas == "donor-checkbox" and chrome(toggleRow, "toggle").box.Mark._atlas == "donor-checkmark",
	"Classic: toggle must copy the game's UICheckButtonTemplate")
check(checkbox.psSkin.box.psSkin.bg._atlas == "donor-checkbox" and checkbox.psSkin.check._atlas == "donor-checkmark",
	"Classic: W.Checkbox must copy the game's UICheckButtonTemplate")
check(sliderRow.Thumb._atlas == "Minimal_SliderBar_Button", "Classic: slider thumb must use the game's atlas when it has one")
check(hub.BarClose.psClassicIcon[1]._atlas == "donor-close-Normal" and hub.BarClose.psClassicIcon[2]._atlas == "donor-close-Pushed",
	"Classic: close button must copy the game's UIPanelCloseButton")
do
	local left = classicArtLeft(true) -- Marble's own pieces, painted meanwhile, are hidden
	check(#left == 0, "Classic (templates): AzerothRoute's own classic-*.tga still painted: " .. tostring(left[1]))
end
blizzard.remove()

-- =========================================================================
-- 6. MARBLE (marble) FULL-UI CHECKS
-- =========================================================================
ns.Set("ui.skin", "marble")
check(Theme.SkinId() == "marble", "Marble must be active")
check(own(win).stone and own(win).stone:IsShown() and tostring(own(win).stone:GetTexture()):find("marble", 1, true), "Marble: stone texture active")
check(own(win).rule and own(win).rule[1]:IsShown(), "Marble: inner gold rule active")
check(not (own(win, "classicwow") and false) and (win.psSkin.kit.api.classicwow.edge:IsShown() == false), "Marble: Classic window frame hidden")
check(chrome(toggleRow, "toggle").box and chrome(toggleRow, "toggle").box:IsShown(), "Marble: square stone toggle shown")
check(not tog.box:IsShown(), "Marble: Classic toggle chrome hidden")
check(art(sliderRow.Thumb, "classic-diamond") and chrome(sliderRow, "slider").next:IsShown(), "Marble: slider diamond + steppers shown")
check(chrome(ddRow, "dropdown").next:IsShown(), "Marble: stepped dropdown shown")
check(chrome(sb, "scrollbar").up:IsShown(), "Marble: scrollbar arrows shown")
copy.ApplySkin(); copy.ApplyStyle(); copy.RenderTabs()
check(guideTab.Bar:IsShown() and not guideArt[2]:IsShown(), "Marble: guide tab bar restored")
check(not copy.parts.band:IsShown(), "Marble: Polestar contour band must stay hidden")
check(railTab.Under:IsShown() and hub.Rail.Band:IsShown(), "Marble: hub tab underline and band shown")
local mr, mg, mb = Theme.PrimaryText()
local or_, og, ob = Theme.Color("onAccent")
check(mr == or_ and mg == og and mb == ob, "Marble: primary text is onAccent")
paintTargets()
do
	local ar, ag, ab = Theme.Color("accent")
	local sr, sg, sb_ = Theme.Color("success")
	local r1, g1, b1 = list.rows[1].Name:GetVertexColor()
	local f1r, f1g, f1b = list.rows[1].Face:GetVertexColor()
	local f2r, f2g, f2b = list.rows[2].Face:GetVertexColor()
	check(math.abs(r1 - ar) < 0.01 and math.abs(g1 - ag) < 0.01 and math.abs(b1 - ab) < 0.01, "Marble: idle target NPC name uses antique gold accent")
	check(math.abs(f1r - ar) < 0.01 and math.abs(f1g - ag) < 0.01 and math.abs(f1b - ab) < 0.01, "Marble: idle target NPC glyph uses antique gold accent")
	check(math.abs(f2r - sr) < 0.01 and math.abs(f2g - sg) < 0.01 and math.abs(f2b - sb_) < 0.01, "Marble: near target glyph keeps proximity success color")
end
check(not Theme.SkinInfo("marble").failed, "Marble skin had runtime failure")

-- =========================================================================
-- 7. TERMINAL (terminal) FULL-UI CHECKS
-- =========================================================================
ns.Set("ui.skin", "terminal")
check(Theme.SkinId() == "terminal", "Terminal must be active")
check(own(win).scan and own(win).scan:IsShown() and tostring(own(win).scan:GetTexture()):find("scanlines", 1, true), "Terminal: scanlines active")
check(own(win).brackets and #own(win).brackets == 8 and own(win).brackets[1]:IsShown(), "Terminal: 8 HUD brackets shown")
local termTog = chrome(toggleRow, "toggle")
check(termTog.box and termTog.box:IsShown() and termTog.box.Ind:IsShown(),
	"Terminal: sharp rectangular neon toggle shown")
check(sliderRow.Thumb:GetTexture() == white and sliderRow.Thumb:GetWidth() == 6, "Terminal: vertical neon cursor thumb shown")
check(chrome(sliderRow, "slider").next:IsShown(), "Terminal: slider steppers shown")
check(chrome(ddRow, "dropdown").next:IsShown(), "Terminal: stepped dropdown shown")
check(chrome(sb, "scrollbar").up:IsShown(), "Terminal: cyan scrollbar arrows shown")
check(chrome(hub.navButtons[2], "navRow").rail:IsShown(), "Terminal: magenta nav left rail shown")
check(not Theme.SkinInfo("terminal").failed, "Terminal skin had runtime failure")

-- =========================================================================
-- 8. POLESTAR ROUND-TRIP RESTORATION
-- =========================================================================
ns.Set("ui.skin", "polestar")
check(Theme.SkinId() == "polestar", "Polestar must be active")
check(win.psSkin.bg:GetTexture() == round, "Polestar: rounded window restored")
check(not own(win).scan or not win.psSkin.kit.api.terminal.scan:IsShown(), "Polestar: terminal scanlines hidden")
check(not win.psSkin.kit.api.terminal.brackets[1]:IsShown(), "Polestar: terminal brackets hidden")
check(not win.psSkin.kit.api.marble.stone:IsShown(), "Polestar: marble stone hidden")
check(not termTog.box:IsShown(), "Polestar: terminal toggle hidden")
check(toggleRow.Track.Fill:IsShown() and toggleRow.Knob:IsShown(), "Polestar: capsule toggle restored")
check(tostring(sliderRow.Thumb:GetTexture()):find("disc", 1, true), "Polestar: disc slider thumb restored")
check(sliderRow.psStepBack == 0 and sliderRow.psStepForward == 0, "Polestar: slider stepper insets cleared")
check(sliderRow.psChromeFill == nil, "Polestar: slider custom fill hook cleared")
check(sliderRow.ValueHit.psSkin.bg:IsShown(), "Polestar: slider value box restored")
check(ddRow.Button.Arrow:IsShown() and ddRow.Button:GetWidth() == 168, "Polestar: standard dropdown width & arrow restored")
check(not dChrome.next:IsShown() and not chrome(ddRow, "dropdown", "terminal").next:IsShown(), "Polestar: dropdown steppers hidden")
check(not sb.psCustomThumb and sb:GetWidth() == 6 and not sbChrome.up:IsShown(), "Polestar: slim 6px scrollbar restored")
check(chip.Bg:IsShown(), "Polestar: capsule chip restored")
copy.ApplySkin(); copy.ApplyStyle(); copy.RenderTabs()
check(copy.parts.band:IsShown(), "Polestar: GuideFrame contour band restored")
check(not copy.parts.foot.Status:IsShown() and copy.parts.foot.Line:IsShown(), "Polestar: GuideFrame thin progress line restored")
copy.parts.strip:Show()
if copy.parts.strip._scripts and copy.parts.strip._scripts.OnShow then
	copy.parts.strip._scripts.OnShow(copy.parts.strip)
end
check(nav.Menu.psClassicIconStyle == nil and not (chrome(nav.Menu, "iconButton", "classicwow").tbBg and chrome(nav.Menu, "iconButton", "classicwow").tbBg:IsShown()),
	"Polestar: Classic nav toolbar icon chrome cleaned")
check(add.psClassicIconStyle == nil and not (chrome(add, "iconButton", "classicwow").tbBg and chrome(add, "iconButton", "classicwow").tbBg:IsShown()),
	"Polestar: Classic strip add icon chrome cleaned on strip OnShow")

ns.Set("qol.targetPortraits", savedPortraits)
ns.Set("ui.skin", savedSkin)
check(#mock.errors == 0, "unexpected mock errors: " .. table.concat(mock.errors, "\n"))

if failures == 0 then
	print("skins_check: all Classic, Marble, Terminal, and Polestar full-UI skin checks passed")
	os.exit(0)
else
	print(failures .. " failure(s)")
	os.exit(1)
end
