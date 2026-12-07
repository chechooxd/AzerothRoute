-- AzerothRoute: the Classic skin, the modern World of Warcraft UI kit (Dragonflight / The War Within). It draws
-- with the game's own art, never AzerothRoute's: windows and panels copy Blizzard's NineSlice borders
-- (SettingsPanel's, ButtonFrameTemplate's, InsetFrameTemplate's, else the UI-Frame-Metal / UI-Frame-Inner atlases,
-- else the game's dialog / tooltip border files); sliders, scrollbars, steppers, dropdowns, checkboxes, tabs, close
-- boxes, grey square icon buttons and the search box use the modern atlases named in ATLAS below, each guarded
-- with C_Texture.GetAtlasInfo and backed by a Blizzard template or interface file. /ar atlas lists the ones the
-- client lacks. Only the colours (dark slate grounds, grey metal trim, gold reserved for titles and the active
-- or hovered, WoW-native quest/NPC colours) are AzerothRoute's.
-- Registered through the Skin API (Theme/SkinApi.lua, Theme/SkinCheck.lua) and Theme/SkinChrome.lua.
-- Original AzerothRoute code (GPL-3.0-only).

local ADDON, ns = ...
local Theme, L = ns.Theme, ns.L
if not (Theme and Theme.RegisterSkin and Theme.Battlenet and L) then return end

local ID = "classicwow"
Theme.Battlenet.SQUARE[ID] = true

local C = Theme.Chrome
local GOLD = { 1, 0.82, 0 }          -- GameFontNormal yellow (#ffd100)
local METAL_DARK = { 0.30, 0.31, 0.35 }  -- shadowed edge of the grey metal frames
local METAL_HI = { 0.55, 0.57, 0.62 }    -- lit bevel
local METAL = { 0.46, 0.48, 0.53 }       -- plain grey metal

local TOKENS = {
	bg = "#0d0e11", panel = "#15171b", panelAlt = "#1d1f25", sidebar = "#101216", footer = "#0b0c0f", sky = "#15171c",
	text = "#f5f5f2", textDim = "#cfd0d4", textMuted = "#9fa1a8",
	shade = "#000000", scrim = "#08090b", onAccent = "#1a1206",
	accent = "#ffd100",
	title = "#ffd100", buttonText = "#ffd100", icon = "#ffd100", iconHover = "#fff1a8",
	tabRest = "#d4d5d9", navRest = "#e6e7ea", rowLabel = "#ffffff",
	border = "#4c4f57", divider = "#3b3e45", separator = "#464951", rowLine = "#2b2d33",
	hover = "#ffd1001c", selected = "#ffd10028",
	control = "#1e2025", inputBg = "#090a0c", menuBg = "#111317",
	closeFill = "#8b1a10", closeEdge = "#c9a227", closeGlyph = "#ffd100",
	frameEdge = "#6d7079", frameEdgeDark = "#25272c", titleLine = "#4c4f57",
	-- WoW-native quest/NPC/subject colors (verified legible on #0d0e11 / #15171b).
	quest = "#ffd100", npc = "#f5f5f2", personName = "#ffd100", place = "#e6c387", object = "#e0cfa6",
	item = "#c8a2ff", dungeon = "#c2a8ff", link = "#ffd100",
	success = "#4dff6a", warning = "#ff9944", danger = "#ff6666",
}

-- Every atlas Classic paints with, in one table: the painters below read their names from here and /ar atlas
-- (Theme.ClassicAtlasReport) checks this same table, so the probe cannot drift from what is painted.
local ATLAS = {
	-- Window (ButtonFrameTemplateNoPortrait) and inset (InsetFrameTemplate) NineSlice pieces: "_" tiles
	-- horizontally, "!" vertically.
	window = {
		TopLeftCorner = "UI-Frame-Metal-CornerTopLeft", TopRightCorner = "UI-Frame-Metal-CornerTopRight",
		BottomLeftCorner = "UI-Frame-Metal-CornerBottomLeft", BottomRightCorner = "UI-Frame-Metal-CornerBottomRight",
		TopEdge = "_UI-Frame-Metal-EdgeTop", BottomEdge = "_UI-Frame-Metal-EdgeBottom",
		LeftEdge = "!UI-Frame-Metal-EdgeLeft", RightEdge = "!UI-Frame-Metal-EdgeRight",
	},
	inset = {
		TopLeftCorner = "UI-Frame-InnerTopLeft", TopRightCorner = "UI-Frame-InnerTopRight",
		BottomLeftCorner = "UI-Frame-InnerBotLeftCorner", BottomRightCorner = "UI-Frame-InnerBotRight",
		TopEdge = "_UI-Frame-InnerTopTile", BottomEdge = "_UI-Frame-InnerBotTile",
		LeftEdge = "!UI-Frame-InnerLeftTile", RightEdge = "!UI-Frame-InnerRightTile",
	},
	-- UIPanelCloseButton's red box: normal, pushed, disabled, highlight.
	close = { "RedButton-Exit", "RedButton-exit-pressed", "RedButton-Exit-Disabled", "RedButton-Highlight" },
	-- CommonSquareIconButtonTemplate: the grey metal square under a glyph.
	square = { up = "common-button-square-gray-up", down = "common-button-square-gray-down" },
	-- MinimalTabTemplate (Settings) and PanelTabButtonTemplate tabs: left, middle, right.
	tabOptions = {
		off = { "Options_Tab_Left", "Options_Tab_Middle", "Options_Tab_Right" },
		on = { "Options_Tab_Active_Left", "Options_Tab_Active_Middle", "Options_Tab_Active_Right" },
	},
	tabPanel = {
		off = { "uiframe-tab-left", "_uiframe-tab-center", "uiframe-tab-right" },
		on = { "uiframe-activetab-left", "_uiframe-activetab-center", "uiframe-activetab-right" },
	},
	check = { box = "checkbox-minimal", mark = "checkmark-minimal", markOff = "checkmark-minimal-disabled" },
	slider = {
		track = { "Minimal_SliderBar_Left", "_Minimal_SliderBar_Middle", "Minimal_SliderBar_Right" },
		thumb = "Minimal_SliderBar_Button", prev = "Minimal_SliderBar_Button_Left", next = "Minimal_SliderBar_Button_Right",
	},
	scroll = {
		track = "!minimal-scrollbar-track-middle", thumb = "minimal-scrollbar-small-thumb-middle",
		up = "minimal-scrollbar-arrow-top", down = "minimal-scrollbar-arrow-bottom",
	},
	dropdown = { field = "common-dropdown-textholder", arrow = "common-dropdown-a-button" },
	search = { "common-search-border-left", "common-search-border-middle", "common-search-border-right" },
	-- The Settings category list: headers, the open row, the hovered row, section headers.
	list = {
		header = "Options_CategoryHeader_1", section = "Options_CategoryHeader_2",
		active = "Options_List_Active", hover = "Options_List_Hover",
	},
	bar = { bg = "common-stat-bar-BG", fill = "common-stat-bar-white" },
}

local function flatten(t, out, seen)
	if type(t) == "string" then
		if not seen[t] then seen[t] = true; out[#out + 1] = t end
		return
	end
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, k in ipairs(keys) do flatten(t[k], out, seen) end
end

local ATLAS_NAMES = {}
flatten(ATLAS, ATLAS_NAMES, {})

local function hasAll(list)
	for i = 1, #list do
		if not C.HasAtlas(list[i]) then return false end
	end
	return true
end

function Theme.ClassicAtlasNames() return ATLAS_NAMES end

-- -> found, total, the names the client lacks
function Theme.ClassicAtlasReport()
	local missing = {}
	for _, name in ipairs(ATLAS_NAMES) do
		if not C.HasAtlas(name) then missing[#missing + 1] = name end
	end
	return #ATLAS_NAMES - #missing, #ATLAS_NAMES, missing
end

local function probe()
	local found, total, missing = Theme.ClassicAtlasReport()
	ns.Print(L["Classic atlases found:"], ("%d / %d"):format(found, total))
	local line = ""
	for _, name in ipairs(missing) do
		if #line + #name > 200 then ns.Print(L["Missing:"], line); line = "" end
		line = line == "" and name or (line .. ", " .. name)
	end
	if line ~= "" then ns.Print(L["Missing:"], line) end
end

-- The game's own border around `f`, kept in `store[key]`: its window border (mode "window") or its inset
-- border (any other mode), copied from Blizzard's templates (Theme/SkinChrome.lua, C.ApplyNativeBorder).
local function nativeEdge(store, key, f, mode, out, boost, r, g, b, a)
	local e = store[key]
	if not e then
		e = CreateFrame("Frame", nil, f)
		e:EnableMouse(false)
		store[key] = e
	end
	C.ApplyNativeBorder(e, mode, r or 1, g or 1, b or 1, a or 1, mode == "window" and ATLAS.window or ATLAS.inset)
	e:ClearAllPoints()
	e:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out)
	e:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
	e:SetFrameLevel((f:GetFrameLevel() or 0) + boost)
	e:Show()
	return e
end

local function edge(f, kit, mode, out, r, g, b, a)
	return nativeEdge(kit.store(f), "edge", f, mode, out, 12, r, g, b, a)
end

-- The game's own window background under the (translucent) house ground, when its window template has one.
local function nativeGround(f, kit)
	local own = kit.store(f)
	local bg = own.nativeBg
	if not bg then
		bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
		bg:SetAllPoints(f)
		own.nativeBg = bg
	end
	if C.NativeWindowBg(bg) then
		bg:SetVertexColor(0.34, 0.36, 0.41, 1)
		bg:Show()
	else
		bg:Hide()
	end
end

local function noEdge(f, kit)
	local own = kit.store(f)
	if own.edge then own.edge:Hide() end
	if own.nativeBg then own.nativeBg:Hide() end
end

local function panelEdge(frame, kit, r, g, b, a)
	kit.hideBorder(frame)
	local own = kit.store(frame)
	if own.nativeBg then own.nativeBg:Hide() end
	edge(frame, kit, "panel", 1, r or 1, g or 1, b or 1, a or 1)
end

-- The floating target list uses the same red as the small controls, without
-- overriding a transparent backing or the player's own background colour.
local function targetBacking(_, kind, parts)
	if kind ~= "targetRow" and kind ~= "targetMark" then return end
	local ground = parts.ground
	if ground:IsShown() and not ns.Get("buttons.backingColor") then
		ground:SetVertexColor(0.4, 0.08, 0.04, 1)
	end
end

-- The game's own folder tab, in three pieces: Opciones' Options_Tab_* atlases when the client has them, else
-- the interface files its option tabs are drawn from (UI-OptionsFrame-ActiveTab / -InActiveTab).
local TAB_FILE = "Interface\\OptionsFrame\\UI-OptionsFrame-"
local TAB_COORDS = { { 0, 0.15625 }, { 0.15625, 0.84375 }, { 0.84375, 1 } }

-- The tab set the client has whole (Settings' Options_Tab_*, else PanelTabButtonTemplate's uiframe-tab-*), or nil.
local function tabSet()
	for _, set in ipairs({ ATLAS.tabOptions, ATLAS.tabPanel }) do
		if hasAll(set.on) and hasAll(set.off) then return set end
	end
end

local function edgeW(name)
	local info = C_Texture.GetAtlasInfo(name)
	return math.max(6, math.min(16, info and info.width or 8))
end

local function tabArt(frame, pieces, selected, flipped)
	local set = not flipped and C and tabSet()
	local atlas = set and true or false
	local names = set and (selected and set.on or set.off)
	for i = 1, 3 do
		local t = pieces[i] or frame:CreateTexture(nil, "BACKGROUND", nil, -3)
		pieces[i] = t
		if atlas then
			t:SetAtlas(names[i], false)
		else
			t:SetTexture(TAB_FILE .. (selected and "ActiveTab" or "InActiveTab"))
			t:SetTexCoord(TAB_COORDS[i][1], TAB_COORDS[i][2], flipped and 1 or 0, flipped and 0 or 1)
		end
		t:SetVertexColor(1, 1, 1, 1)
		t:ClearAllPoints()
		if i == 1 then
			t:SetPoint("TOPLEFT", frame); t:SetPoint("BOTTOMLEFT", frame); t:SetWidth(atlas and edgeW(names[1]) or 10)
		elseif i == 3 then
			t:SetPoint("TOPRIGHT", frame); t:SetPoint("BOTTOMRIGHT", frame); t:SetWidth(atlas and edgeW(names[3]) or 10)
		end
		t:Show()
	end
	pieces[2]:SetPoint("TOPLEFT", pieces[1], "TOPRIGHT")
	pieces[2]:SetPoint("BOTTOMRIGHT", pieces[3], "BOTTOMLEFT")
	pieces.style = atlas and "atlas-tab" or "file-tab"
	pieces.state = selected and "active" or "inactive"

	local highlight = pieces.highlight or frame:CreateTexture(nil, "HIGHLIGHT")
	pieces.highlight = highlight
	highlight:SetTexture(Theme.Media("white"))
	highlight:SetBlendMode("ADD")
	highlight:SetVertexColor(1, 0.82, 0.25, 0.08)
	highlight:SetAllPoints(frame)
	highlight:Show()
end

-- The tab strips also use the shared art without replacing their existing buttons or layout.
function Theme.PaintClassicTab(frame, selected, flipped)
	local pieces = frame.psClassicTab
	if Theme.SkinId() ~= ID then
		if pieces then
			for k, v in pairs(pieces) do
				if type(v) == "table" and v.Hide then v:Hide() end
			end
		end
		return false
	end
	pieces = pieces or {}
	frame.psClassicTab = pieces
	tabArt(frame, pieces, selected, flipped)
	return true
end

local BUTTON_ART = "Interface\\Buttons\\"
local STATES = { "Normal", "Pushed", "Disabled", "Highlight" }
-- UIPanelCloseButton's own files, used when the client has neither its template nor the red close atlases.
local CLOSE_ART = { "Up", "Down", "Disabled", "Highlight" }
local CLOSE_ATLAS = ATLAS.close

local function restoreIconStates(frame, paint)
	if paint and paint.active then
		for i, state in ipairs(STATES) do
			local previous = paint.previous[i]
			if not previous then
				previous = frame:CreateTexture(nil, state == "Highlight" and "HIGHLIGHT" or "BACKGROUND")
			end
			frame["Set" .. state .. "Texture"](frame, previous)
			if paint[i] then paint[i]:Hide() end
		end
		paint.active = false
	end
end

local function clearIconChrome(st)
	if not st then return end
	if st.tbBg then st.tbBg:Hide() end
	if st.tbEdge then for i = 1, 4 do st.tbEdge[i]:Hide() end end
	if st.tbHi then st.tbHi:Hide() end
	if st.closeRim then for i = 1, 4 do st.closeRim[i]:Hide() end end
end

local function classifyIconButton(frame)
	if frame.psWindowClose then return "close" end
	if frame.psFramed ~= nil or frame.psToolbar then return "toolbar" end
	return "bare"
end

-- 3-tier WoW Forever icon buttons:
--   close   -> the modern red close box (RedButton-Exit)
--   toolbar -> the grey metal square (common-button-square-gray) + gold glyph, else a dark metal plate
--   bare    -> clean gold glyph with subtle hover wash (inline chevrons, tab close, clear, reset)
function Theme.PaintClassicIcon(frame)
	local paint = frame.psClassicIcon
	if Theme.SkinId() ~= ID or not frame.psIconName then
		restoreIconStates(frame, paint)
		if frame.psClassicIconStyle then frame.psClassicIconStyle = nil end
		if frame.psIconHover then frame.psIconHover:Show() end
		local st = rawget(frame, "psChrome") and frame.psChrome[ID] and frame.psChrome[ID].iconButton
		clearIconChrome(st)
		return false
	end

	local tier = classifyIconButton(frame)
	local st = Theme.ChromeStore(frame, "iconButton")
	frame.psClassicIconStyle = tier

	if tier == "close" then
		paint = paint or { previous = {} }
		frame.psClassicIcon = paint
		local modernClose = hasAll(CLOSE_ATLAS)
		for i, state in ipairs(STATES) do
			local t = paint[i] or frame:CreateTexture(nil, i == 4 and "HIGHLIGHT" or "BACKGROUND")
			paint[i] = t
			if not paint.active then paint.previous[i] = frame["Get" .. state .. "Texture"](frame) end
			-- The modern red close box (RedButton-Exit), else UIPanelCloseButton's own textures, else its files.
			if modernClose then
				t:SetAtlas(CLOSE_ATLAS[i], false)
			elseif not C.DonorArt("UIPanelCloseButton", "Get" .. state .. "Texture", t, "Button") then
				if t.SetTexCoord then t:SetTexCoord(0.1875, 0.78125, 0.21875, 0.78125) end
				t:SetTexture(BUTTON_ART .. "UI-Panel-MinimizeButton-" .. CLOSE_ART[i])
			end
			if i == 4 then t:SetBlendMode("ADD") end
			frame["Set" .. state .. "Texture"](frame, t)
			t:SetDrawLayer(i == 4 and "HIGHLIGHT" or "BACKGROUND", -1)
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
			t:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
			t:Show()
		end
		paint.active = true
		if st.tbBg then st.tbBg:Hide() end
		if st.tbEdge then for i = 1, 4 do st.tbEdge[i]:Hide() end end
		if st.tbHi then st.tbHi:Hide() end
		if modernClose then
			if st.closeRim then for i = 1, 4 do st.closeRim[i]:Hide() end end
		else
			C.BorderLines(st, "closeRim", frame, METAL_HI[1], METAL_HI[2], METAL_HI[3], 0.95, 1, 0, "OVERLAY")
		end
		frame.psIconHover:Hide()
		return true
	elseif tier == "toolbar" and hasAll({ ATLAS.square.up, ATLAS.square.down }) and frame.Icon then
		-- The modern grey metal square (common-button-square-gray); the glyph is gold and lights up additively.
		paint = paint or { previous = {} }
		frame.psClassicIcon = paint
		for i, state in ipairs(STATES) do
			local t = paint[i] or frame:CreateTexture(nil, i == 4 and "HIGHLIGHT" or "BACKGROUND")
			paint[i] = t
			if not paint.active then paint.previous[i] = frame["Get" .. state .. "Texture"](frame) end
			t:ClearAllPoints()
			if i == 4 then
				-- Highlight: the glyph itself, drawn additively.
				if t.SetTexCoord then t:SetTexCoord(0, 1, 0, 1) end
				t:SetTexture(frame.Icon:GetTexture())
				t:SetBlendMode("ADD")
				t:SetVertexColor(1, 1, 1, 0.4)
				local w, h = frame.Icon:GetSize()
				t:SetSize(w or 14, h or 14)
				t:SetPoint("CENTER", frame, "CENTER", 0, 0)
			else
				t:SetAtlas(i == 2 and ATLAS.square.down or ATLAS.square.up, false)
				t:SetVertexColor(1, 1, 1, i == 3 and 0.6 or 1)
				t:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
				t:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
			end
			frame["Set" .. state .. "Texture"](frame, t)
			t:SetDrawLayer(i == 4 and "HIGHLIGHT" or "BACKGROUND", -1)
			t:Show()
		end
		paint.active = true
		clearIconChrome(st)
		frame.psIconHover:Hide()
		return true
	elseif tier == "toolbar" then
		restoreIconStates(frame, paint)
		if st.closeRim then for i = 1, 4 do st.closeRim[i]:Hide() end end
		local bg = st.tbBg
		if not bg then
			bg = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
			bg:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
			bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
			st.tbBg = bg
		end
		if C then
			C.Gradient(bg, { 0.17, 0.18, 0.2, 0.96 }, { 0.08, 0.085, 0.1, 0.96 })
		else
			bg:SetTexture(Theme.Media("white"))
			bg:SetVertexColor(0.1, 0.105, 0.12, 0.96)
		end
		bg:Show()
		C.BorderLines(st, "tbEdge", frame, METAL[1], METAL[2], METAL[3], 0.95, 1, 0, "BORDER")
		local hi = st.tbHi
		if not hi then
			hi = frame:CreateTexture(nil, "ARTWORK", nil, 1)
			hi:SetTexture(Theme.Media("white"))
			hi:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
			hi:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
			hi:SetHeight(1)
			st.tbHi = hi
		end
		hi:SetVertexColor(0.7, 0.72, 0.78, 0.35)
		hi:Show()
		frame.psIconHover:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.16)
		frame.psIconHover:Show()
		return true
	else
		restoreIconStates(frame, paint)
		clearIconChrome(st)
		frame.psIconHover:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.14)
		frame.psIconHover:Show()
		return true
	end
end

local PAINT = {
	-- Main windows: the game's own window border and background; light windows/cards: its inset border.
	window = function(frame, base, kit)
		base(frame)
		if frame.psBare then return kit.bare(frame) end
		local card = frame.psGuide and not frame.psGuideWindow
		if frame.psLight or card then
			panelEdge(frame, kit, 0.86, 0.88, 0.92, 0.92)
			return
		end
		if Theme.WindowBorder() and not frame.psNoBorder then
			kit.hideBorder(frame)
			edge(frame, kit, "window", 4, 1, 1, 1, 1)
			nativeGround(frame, kit)
		else
			noEdge(frame, kit)
		end
	end,
	panel = function(frame, base, kit)
		base(frame)
		if frame.psBare then return kit.bare(frame) end
		if frame.psMenu then
			kit.fill(frame):SetVertexColor(0.07, 0.075, 0.09, 0.96)
			panelEdge(frame, kit, 0.86, 0.88, 0.92, 0.96)
		else
			kit.fill(frame):SetVertexColor(0.08, 0.085, 0.10, 0.88)
			panelEdge(frame, kit, 0.84, 0.86, 0.90, 0.92)
		end
	end,
	sidebar = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0.055, 0.06, 0.072, 0.88)
	end,
	inset = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0.035, 0.04, 0.05, 0.85)
		panelEdge(frame, kit, 0.74, 0.76, 0.80, 0.85)
	end,
	tab = function(frame, base, kit)
		base(frame)
		local own = kit.store(frame)
		own.classicTab = own.classicTab or {}
		tabArt(frame, own.classicTab, frame.psSelected)
		kit.fill(frame):Hide()
		kit.hideBorder(frame)
	end,
	-- Buttons: WoW's crimson panel button with gold text and press feedback.
	button = function(frame, base, kit)
		base(frame)
		if frame.psBare or frame.psGhost then return end
		Theme.Paint.redButton(frame)
		kit.fill(frame):Hide()
		kit.hoverWash(frame):SetVertexColor(1, 1, 1, 0)
		kit.hideBorder(frame)
	end,
	-- Stepped selector center field: the modern dropdown's text holder, else a dark slate bar.
	dropdown = function(frame, base, kit)
		base(frame)
		local fill = kit.fill(frame)
		if C and C.TryAtlas(fill, { ATLAS.dropdown.field }, false) then
			fill:SetVertexColor(1, 1, 1, 1)
			if fill.SetTextureSliceMargins then fill:SetTextureSliceMargins(10, 10, 10, 10) end
			noEdge(frame, kit)
			kit.hideBorder(frame)
		else
			if fill.SetTexCoord then fill:SetTexCoord(0, 1, 0, 1) end
			if C then
				C.Gradient(fill, { 0.15, 0.16, 0.18, 0.96 }, { 0.075, 0.08, 0.09, 0.96 })
			else
				fill:SetVertexColor(0.105, 0.11, 0.125, 0.96)
			end
			panelEdge(frame, kit, 0.86, 0.88, 0.92, 1)
		end
		kit.hoverWash(frame):SetVertexColor(1, 0.82, 0, 0.08)
	end,
	-- Edit/search wells: sunken dark slate in the modern search border (gold when focused).
	-- The search border is one-line art: a taller (multi-line) well wears the inset edge instead.
	editbox = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0.028, 0.03, 0.036, 0.94)
		local own = kit.store(frame)
		local sp = own.search
		local h = frame.GetHeight and frame:GetHeight() or 0
		if h > 0 and h <= 40 and hasAll(ATLAS.search) then
			-- The modern search box border (common-search-border), gold when focused.
			kit.hideBorder(frame)
			if own.edge then own.edge:Hide() end
			if not sp then
				sp = {}
				for i = 1, 3 do sp[i] = frame:CreateTexture(nil, "BORDER", nil, 5) end
				own.search = sp
			end
			for i = 1, 3 do
				sp[i]:SetAtlas(ATLAS.search[i], false)
				sp[i]:ClearAllPoints()
				if frame.psFocused then sp[i]:SetVertexColor(1, 0.85, 0.35, 1) else sp[i]:SetVertexColor(1, 1, 1, 1) end
				sp[i]:Show()
			end
			sp[1]:SetPoint("TOPLEFT", frame); sp[1]:SetPoint("BOTTOMLEFT", frame); sp[1]:SetWidth(edgeW(ATLAS.search[1]))
			sp[3]:SetPoint("TOPRIGHT", frame); sp[3]:SetPoint("BOTTOMRIGHT", frame); sp[3]:SetWidth(edgeW(ATLAS.search[3]))
			sp[2]:SetPoint("TOPLEFT", sp[1], "TOPRIGHT"); sp[2]:SetPoint("BOTTOMRIGHT", sp[3], "BOTTOMLEFT")
			return
		end
		if sp then for i = 1, 3 do sp[i]:Hide() end end
		if frame.psFocused then
			panelEdge(frame, kit, 1, 0.85, 0.25, 1)
		else
			panelEdge(frame, kit, 0.80, 0.82, 0.88, 0.92)
		end
	end,
	-- Real CheckButton (manual quest goals): the game's own check box and mark.
	checkbox = function(frame, base, kit)
		base(frame)
		local d = frame.psSkin
		local box = d and d.box
		if not box then return end
		box:SetSize(20, 20)
		kit.hideBorder(box)
		local fill = kit.fill(box)
		local boxKind = C.NativeCheck(fill, "box", { ATLAS.check.box }, true)
		fill:SetVertexColor(1, 1, 1, frame.psOnWorld and 0.94 or 1)
		if boxKind == "file" then box:SetSize(24, 24) end
		if d.check then
			local markKind = C.NativeCheck(d.check, "mark", { ATLAS.check.mark }, true)
			d.check:SetSize(markKind == "file" and 24 or 20, markKind == "file" and 24 or 20)
			d.check:SetVertexColor(1, 1, 1, 1)
		end
	end,
	-- Action tiles: dark bronze-beveled surface with gold hover glow.
	tile = function(frame, base, kit)
		base(frame)
		if C then
			C.Gradient(kit.fill(frame), { 0.13, 0.14, 0.16, 0.95 }, { 0.075, 0.08, 0.09, 0.95 })
		else
			kit.fill(frame):SetVertexColor(0.1, 0.105, 0.12, 0.95)
		end
		panelEdge(frame, kit, 0.86, 0.88, 0.92, 0.95)
		kit.hoverWash(frame):SetVertexColor(1, 0.82, 0, 0.1)
	end,
	-- The modern minimal scrollbar: a track, a slim thumb and the minimal-scrollbar arrows.
	scrollbar = function(bar)
		if C then
			C.Scrollbar(bar, {
				minimal = true,
				width = 12,
				arrowSize = 10,
				thumbW = 8,
				nativeArrow = true,
				trackAtlas = ATLAS.scroll.track,
				thumbAtlases = { ATLAS.scroll.thumb },
				upAtlases = { ATLAS.scroll.up },
				downAtlases = { ATLAS.scroll.down },
				arrow = { 0.74, 0.76, 0.82, 0.94 },
				thumb = { 0.44, 0.46, 0.52, 0.95 },
				thumbHi = { 0.66, 0.68, 0.74, 0.96 },
				thumbEdge = { 0.22, 0.23, 0.27, 0.85 },
			})
		end
	end,
}

-- Register full-UI widget chrome handlers for Classic.
if Theme.RegisterChrome and C then
	Theme.RegisterChrome(ID, {
		rowLabelToken = "rowLabel",
		-- The surfaces modules draw themselves (Theme.ChromeLook).
		look = {
			meters = { groundMax = 0.72, titleToken = "text", rule = { 0.79, 0.60, 0.18, 0.85 } },
			-- Modern Blizzard unit frames: dark slate plates, grey-metal rims, white names.
			unitFrame = {
				plate = { 0.05, 0.055, 0.065 }, name = { 0.09, 0.10, 0.12 }, border = { 0.46, 0.48, 0.52 },
				borderAlpha = 0.95, nameText = { 1, 1, 1 },
				edge = { file = "Interface\\Tooltips\\UI-Tooltip-Border", size = 12, inset = 3, color = { 0.62, 0.64, 0.68, 1 } },
			},
			castBar = { bg = { 0.05, 0.055, 0.065 }, edge = { 0.46, 0.48, 0.52 } },
			guide = { gameProgress = true },
			shell = { noBand = true },
			targetList = { name = "title", idleMark = "title", face = "title" },
			chat = { tabCap = { 0.22, 0.24, 0.28, 0.55 }, tabLine = 0.85, groundMax = 0.72, headerAlpha = 0.35, ruleAlpha = 0.55 },
		},

		toggle = function(owner, on, enabled, hover)
			return C.BoxToggle(owner, on, enabled, hover, {
				size = 20,
				native = true,
				fileSize = 24,
				atlasFirst = true,
				boxAtlases = { ATLAS.check.box },
				markAtlases = { ATLAS.check.mark },
				markDisabledAtlases = { ATLAS.check.markOff, ATLAS.check.mark },
				atlasMarkSize = 20,
				atlasMarkTint = { 1, 1, 1, 1 },
				hover = { 1, 0.82, 0, 0.18 },
			})
		end,

		slider = function(owner, slider, thumb, valueHit)
			return C.SliderSteppers(owner, slider, thumb, valueHit, {
				trackH = 6,
				trackBg = { 0.035, 0.04, 0.05, 0.92 },
				trackEdge = { 0.34, 0.36, 0.42, 0.9 },
				fill = { 0.68, 0.50, 0.18, 0.78 },
				trackAtlases = ATLAS.slider.track,
				trackAtlasH = 12,
				thumbAtlases = { ATLAS.slider.thumb },
				thumbFile = "Interface\\Buttons\\UI-SliderBar-Button-Horizontal",
				nativeArrow = true,
				thumbSize = 16,
				thumbTint = { 1, 1, 1, 1 },
				prevAtlases = { ATLAS.slider.prev },
				nextAtlases = { ATLAS.slider.next },
				arrow = { 0.78, 0.8, 0.86, 0.95 },
				stepBox = false,
				hideValueBox = true,
				valueToken = "accent",
			})
		end,

		headerScale = function(sc)
			local st = Theme.ChromeStore(sc, "headerScale")
			sc.Track:SetHeight(5)
			sc.Track:SetVertexColor(0.035, 0.04, 0.05, 0.9)
			C.BorderLines(st, "edge", sc.Track, 0.36, 0.38, 0.44, 0.9, 1, 0, "BORDER")
			sc.Fill:SetHeight(5)
			sc.Fill:SetVertexColor(0.76, 0.56, 0.16, 0.92)
			if not C.TryAtlas(sc.Thumb, { ATLAS.slider.thumb }, false) then
				if sc.Thumb.SetTexCoord then sc.Thumb:SetTexCoord(0, 1, 0, 1) end
				sc.Thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
			end
			sc.Thumb:SetSize(12, 12)
			sc.Thumb:SetVertexColor(1, 1, 1, 1)
			local W = ns.Widgets
			if W and W.Color then W.Color(sc.Value, "accent") end
			return true
		end,

		dropdown = function(row, button, arrow)
			return C.SteppedDropdown(row, button, arrow, {
				stepSize = 22,
				-- The slider arrow art is small: stretched to the 22px button it looked oversized.
				stepArrowSize = 12,
				stepBox = true,
				stepNative = true,
				stepAtlases = { ATLAS.square.up },
				prevAtlases = { ATLAS.slider.prev },
				nextAtlases = { ATLAS.slider.next },
				arrowAtlases = { ATLAS.dropdown.arrow },
				nativeArrow = true,
				arrow = GOLD,
				labelToken = "accent",
			})
		end,

		iconButton = function(frame)
			return Theme.PaintClassicIcon(frame)
		end,

		tab = function(frame, selected, flipped)
			local painted = Theme.PaintClassicTab(frame, selected, flipped)
			return painted, painted
		end,

		shell = function(win)
			local st = Theme.ChromeStore(win, "shell")
			local bar = rawget(win, "GroupBar") or rawget(win, "Rail")
			if bar and rawget(win, "psTopBar") then
				local bg = st.barBg
				if not bg then
					bg = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
					bg:SetAllPoints(bar)
					st.barBg = bg
				end
				C.Gradient(bg, { 0.13, 0.14, 0.16, 0.94 }, { 0.07, 0.075, 0.09, 0.94 })
				bg:Show()
				local rule = st.barRule
				if not rule then
					rule = bar:CreateTexture(nil, "BORDER", nil, 4)
					rule:SetTexture(Theme.Media("white"))
					rule:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
					rule:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
					st.barRule = rule
				end
				rule:SetHeight(1)
				rule:SetVertexColor(METAL_HI[1], METAL_HI[2], METAL_HI[3], 0.75)
				rule:Show()
			end
			if rawget(win, "Sidebar") then
				local sideRule = st.sideRule
				if not sideRule then
					sideRule = win.Sidebar:CreateTexture(nil, "BORDER", nil, 4)
					sideRule:SetTexture(Theme.Media("white"))
					sideRule:SetPoint("TOPRIGHT", win.Sidebar, "TOPRIGHT", 0, 0)
					sideRule:SetPoint("BOTTOMRIGHT", win.Sidebar, "BOTTOMRIGHT", 0, 0)
					st.sideRule = sideRule
				end
				sideRule:SetWidth(1)
				sideRule:SetVertexColor(METAL_DARK[1], METAL_DARK[2], METAL_DARK[3], 0.82)
				sideRule:Show()
			end
			return true
		end,

		navRow = function(b, item, on)
			local st = Theme.ChromeStore(b, "navRow")
			local W = ns.Widgets
			if item.heading or item.group then
				local hdr = st.hdr
				if not hdr then
					hdr = b:CreateTexture(nil, "BACKGROUND", nil, -4)
					hdr:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -3)
					hdr:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -10, 3)
					st.hdr = hdr
				end
				if C.TryAtlas(hdr, { ATLAS.list.header }, false) then
					hdr:SetVertexColor(1, 1, 1, 0.95)
					if st.hdrEdge then for i = 1, 4 do st.hdrEdge[i]:Hide() end end
				else
					if hdr.SetTexCoord then hdr:SetTexCoord(0, 1, 0, 1) end
					C.Gradient(hdr, { 0.12, 0.13, 0.15, 0.88 }, { 0.07, 0.075, 0.09, 0.88 })
					C.BorderLines(st, "hdrEdge", hdr, 0.38, 0.4, 0.46, 0.82, 1, 0, "BORDER")
				end
				hdr:Show()
				if W and W.Color then W.Color(b.Label, "text") end
				if st.sel then st.sel:Hide() end
				if st.rail then st.rail:Hide() end
				if st.hover then st.hover:Hide() end
			else
				if st.hdr then st.hdr:Hide() end
				if st.hdrEdge then for i = 1, 4 do st.hdrEdge[i]:Hide() end end
				b.Selected:Hide()
				local sel = st.sel
				local rail = st.rail
				-- Settings-style rows: the hovered row and the open row wear Options_List_Hover / _Active.
				local modernRows = C.HasAtlas(ATLAS.list.active) and C.HasAtlas(ATLAS.list.hover)
				if modernRows then
					if not st.hover then
						st.hover = b:CreateTexture(nil, "HIGHLIGHT")
						st.hover:SetAllPoints(b)
					end
					st.hover:SetAtlas(ATLAS.list.hover, false)
					st.hover:Show()
				elseif st.hover then
					st.hover:Hide()
				end
				if on then
					if not sel then
						sel = b:CreateTexture(nil, "BACKGROUND", nil, -4)
						sel:SetAllPoints(b)
						st.sel = sel
					end
					if modernRows then
						sel:SetAtlas(ATLAS.list.active, false)
						sel:SetVertexColor(1, 1, 1, 1)
					else
						if sel.SetTexCoord then sel:SetTexCoord(0, 1, 0, 1) end
						C.Gradient(sel, { 0.32, 0.25, 0.08, 0.50 }, { 0.12, 0.10, 0.04, 0.12 }, "HORIZONTAL")
					end
					sel:Show()
					if modernRows then
						if rail then rail:Hide() end
					else
						if not rail then
							rail = b:CreateTexture(nil, "ARTWORK", nil, 3)
							rail:SetTexture(Theme.Media("white"))
							rail:SetWidth(2)
							rail:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -1)
							rail:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 1)
							st.rail = rail
						end
						rail:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.95)
						rail:Show()
					end
				else
					if sel then sel:Hide() end
					if rail then rail:Hide() end
				end
				if W and W.Color then
					W.Color(b.Label, on and "text" or (item.count == 0 and "textMuted" or "navRest"))
				end
			end
			return true
		end,

		sectionCard = function(card)
			local st = Theme.ChromeStore(card, "sectionCard")
			local hdr = st.hdr
			if not hdr then
				hdr = card.Header:CreateTexture(nil, "BACKGROUND", nil, -5)
				hdr:SetPoint("TOPLEFT", card.Header, "TOPLEFT", 1, -1)
				hdr:SetPoint("BOTTOMRIGHT", card.Header, "BOTTOMRIGHT", -1, 0)
				st.hdr = hdr
			end
			if C.TryAtlas(hdr, { ATLAS.list.section }, false) then
				hdr:SetVertexColor(1, 1, 1, 0.95)
			else
				if hdr.SetTexCoord then hdr:SetTexCoord(0, 1, 0, 1) end
				C.Gradient(hdr, { 0.14, 0.15, 0.17, 0.90 }, { 0.085, 0.09, 0.105, 0.90 })
			end
			hdr:Show()
			local rule = st.rule
			if not rule then
				rule = card:CreateTexture(nil, "BORDER", nil, 3)
				rule:SetTexture(Theme.Media("white"))
				rule:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -ns.Widgets.CARD_HEADER)
				rule:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -ns.Widgets.CARD_HEADER)
				st.rule = rule
			end
			rule:SetHeight(1)
			rule:SetVertexColor(METAL_HI[1], METAL_HI[2], METAL_HI[3], 0.72)
			rule:Show()
			local W = ns.Widgets
			if W and W.Color then W.Color(card.Title, "text") end
			return true
		end,

		card = function(card, on, hover)
			local st = Theme.ChromeStore(card, "card")
			Theme.Paint.hideBorder(card)
			local tint = on and { 1, 0.84, 0.25, 1 } or hover and { 0.9, 0.92, 0.96, 1 } or { 0.7, 0.72, 0.78, 0.9 }
			nativeEdge(st, "rim", card, "panel", 1, 5, tint[1], tint[2], tint[3], tint[4])
			if on then
				C.BorderLines(st, "active", card, GOLD[1], GOLD[2], GOLD[3], 0.95, 2, 0, "OVERLAY")
			elseif st.active then
				for i = 1, 4 do st.active[i]:Hide() end
			end
			local W = ns.Widgets
			if W and W.Color then W.Color(card.Name, (on or hover) and "title" or "textDim") end
			return true
		end,

		chip = function(c, kind)
			local st = Theme.ChromeStore(c, "chip")
			local bg = st.bg
			if not bg then
				bg = c:CreateTexture(nil, "BACKGROUND", nil, -5)
				bg:SetAllPoints(c)
				st.bg = bg
			end
			local r, g, b = Theme.Color((kind == "success" or kind == "warning" or kind == "dungeon" or kind == "experimental") and kind or "accent")
			bg:SetTexture(Theme.Media("white"))
			bg:SetVertexColor(r * 0.16, g * 0.16, b * 0.16, 0.92)
			bg:Show()
			C.BorderLines(st, "rim", c, METAL_DARK[1], METAL_DARK[2], METAL_DARK[3], 0.9, 1, 0, "BORDER")
			return true
		end,

		progress = function(bar)
			local st = Theme.ChromeStore(bar, "progress")
			bar:SetHeight(math.max(6, bar:GetHeight() or 6))
			if C.HasAtlas(ATLAS.bar.bg) and C.HasAtlas(ATLAS.bar.fill) then
				-- The modern stat bar: its dark well and a white fill tinted gold.
				bar.Track:SetAtlas(ATLAS.bar.bg, false)
				bar.Track:SetVertexColor(1, 1, 1, 1)
				bar.Fill:SetAtlas(ATLAS.bar.fill, false)
				bar.Fill:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
				if st.rim then for i = 1, 4 do st.rim[i]:Hide() end end
				return true
			end
			if bar.Track.SetTexCoord then bar.Track:SetTexCoord(0, 1, 0, 1) end
			if bar.Fill.SetTexCoord then bar.Fill:SetTexCoord(0, 1, 0, 1) end
			bar.Track:SetTexture(Theme.Media("white"))
			bar.Track:SetVertexColor(0.04, 0.045, 0.055, 0.9)
			bar.Fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
			if bar.Fill.SetGradient and CreateColor then
				bar.Fill:SetVertexColor(1, 1, 1, 1)
				bar.Fill:SetGradient("VERTICAL", CreateColor(0.58, 0.42, 0.05, 1), CreateColor(0.95, 0.76, 0.12, 1))
			else
				bar.Fill:SetVertexColor(0.9, 0.7, 0.1, 1)
			end
			C.BorderLines(st, "rim", bar, METAL_DARK[1], METAL_DARK[2], METAL_DARK[3], 0.95, 1, 0, "OVERLAY")
			return true
		end,

		swatch = function(f)
			local st = Theme.ChromeStore(f, "swatch")
			C.BorderLines(st, "rim", f, METAL_HI[1], METAL_HI[2], METAL_HI[3], 0.95, 1, 0, "OVERLAY")
			return true
		end,
	})
end

-- Primary buttons are red panel buttons too, so their words stay the game's gold, not onAccent.
local primaryText = Theme.PrimaryText
function Theme.PrimaryText()
	if Theme.SkinId() == ID then return GOLD[1], GOLD[2], GOLD[3], 1 end
	if primaryText then return primaryText() end
	return Theme.Color("onAccent")
end

local PRESET = {
	["ui.style"] = "standard",
	["ui.bgOpacity"] = 0.85,
	["ui.border"] = true,
	["ui.shadow"] = true,
	["nav.arrowColor"] = { 1, 0.82, 0 },
}

-- Registered at login: the settings a preset names (UI/UI.lua) are not defined while Theme/ loads.
local function register()
	if ns.RegisterCommand then
		ns.RegisterCommand("atlas", probe, L["Check which modern atlases the Classic look draws with this game has"], true)
	end
	local ok, why = Theme.RegisterSkin(ID, {
		api = 2,
		name = L["Classic"],
		addon = ADDON,
		author = "AzerothRoute",
		desc = L["The game's own red buttons, gold-trimmed dialog frames and gold titles on dark grounds."],
		base = "polestar",
		tokens = TOKENS,
		font = "game",
		textShadow = { 1, -1, 1 },
		paint = PAINT,
		hooks = { actionButton = targetBacking },
		preset = PRESET,
	})
	Theme.ClassicSkin = { id = ID, ok = ok, why = why }
end
if ns.OnLogin then ns.OnLogin(register) else register() end
