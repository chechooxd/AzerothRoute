-- AzerothRoute: the Classic skin, rebuilt for 100% fidelity to WoW Forever's Opciones (SettingsPanel).
-- Uses live SettingsPanel.NineSlice / UI-Tooltip-Border sculpted bronze window frames (with 3D classic-frame.tga
-- fallback), translucent smoky charcoal-bronze grounds, Opciones bronze folder tabs, crimson action buttons & close
-- square, dark pewter-bronze metallic toolbar icon buttons, bare inline glyphs, native minimal checkboxes & stepped
-- selectors, diamond-thumb sliders with bare < > chevrons, minimal bronze scrollbars, and WoW-native quest/NPC colors.
-- Registered through the Skin API (Theme/SkinApi.lua, Theme/SkinCheck.lua) and Theme/SkinChrome.lua.
-- Original AzerothRoute code (GPL-3.0-only).

local ADDON, ns = ...
local Theme, L = ns.Theme, ns.L
if not (Theme and Theme.RegisterSkin and Theme.Battlenet and L) then return end

local ID = "classicwow"
Theme.Battlenet.SQUARE[ID] = true

local C = Theme.Chrome
local GOLD = { 1, 0.82, 0 }          -- GameFontNormal yellow (#ffd100)
local BRONZE = { 0.45, 0.35, 0.21 }  -- antique bronze trim
local BRONZE_HI = { 0.72, 0.57, 0.34 }
local PEWTER = { 0.56, 0.48, 0.38 }  -- sleek pewter-bronze bevel

local TOKENS = {
	bg = "#0c0a08", panel = "#14100c", panelAlt = "#1d1712", sidebar = "#0f0c09", footer = "#0b0907", sky = "#18130e",
	text = "#f5efe0", textDim = "#d7caa9", textMuted = "#aba08a",
	shade = "#000000", scrim = "#0a0806", onAccent = "#1a1206",
	accent = "#ffd100",
	title = "#ffd100", buttonText = "#ffd100", icon = "#ffd100", iconHover = "#fff1a8",
	tabRest = "#c9b382", navRest = "#ffd100", rowLabel = "#ffd100",
	border = "#6b5436", divider = "#524028", separator = "#5c482d", rowLine = "#3b2e1e",
	hover = "#ffd1001c", selected = "#ffd10028",
	control = "#1d1915", inputBg = "#080706", menuBg = "#120e0a",
	closeFill = "#8b1a10", closeEdge = "#c9a227", closeGlyph = "#ffd100",
	frameEdge = "#7a5e36", frameEdgeDark = "#2d2214", titleLine = "#634d30",
	-- WoW-native quest/NPC/subject colors (verified legible on #0c0a08 / #14100c).
	quest = "#ffd100", npc = "#f5efe0", personName = "#ffd100", place = "#e6c387", object = "#e0cfa6",
	item = "#c8a2ff", dungeon = "#c2a8ff", link = "#ffd100",
	success = "#4dff6a", warning = "#ff9944", danger = "#ff6666",
}

-- Sculpted metallic frame around `f`: uses SettingsPanel.NineSlice / UI-Tooltip-Border for main windows,
-- sleek 3D pewter-bronze bevel (classic-panel.tga) for light frames/panels/cards/menus.
local function edge(f, kit, mode, file, size, out, r, g, b, a)
	local own = kit.store(f)
	local e = own.edge
	if not e then
		e = CreateFrame("Frame", nil, f)
		e:EnableMouse(false)
		e.Tex = e:CreateTexture(nil, "OVERLAY", nil, 5)
		e.Tex:SetAllPoints(e)
		own.edge = e
	end
	if C and C.ApplySettingsBorder then
		C.ApplySettingsBorder(e, mode, file, size, r or 1, g or 1, b or 1, a or 1)
	else
		e.Tex:SetTexture(Theme.Media(file))
		e.Tex:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
		e.Tex:Show()
	end
	e:ClearAllPoints()
	e:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out)
	e:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
	e:SetFrameLevel((f:GetFrameLevel() or 0) + 12)
	e:Show()
	return e
end

local function noEdge(f, kit)
	local own = kit.store(f)
	if own.edge then own.edge:Hide() end
end

local function panelEdge(frame, kit, r, g, b, a)
	kit.hideBorder(frame)
	edge(frame, kit, "panel", "classic-panel", 6, 1, r or 1, g or 1, b or 1, a or 1)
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

-- Opciones (SettingsPanel) 3-side metallic bronze folder tab, probing native Options_Tab_* atlases first.
local function tabArt(frame, pieces, selected, flipped)
	if not flipped and C and C.HasAtlas("Options_Tab_Active_Left") and C.HasAtlas("Options_Tab_Left")
		and C.HasAtlas("Options_Tab_Active_Middle") and C.HasAtlas("Options_Tab_Middle")
		and C.HasAtlas("Options_Tab_Active_Right") and C.HasAtlas("Options_Tab_Right") then
		local pfx = selected and "Options_Tab_Active_" or "Options_Tab_"
		local names = { pfx .. "Left", pfx .. "Middle", pfx .. "Right" }
		for i = 1, 3 do
			local t = pieces[i] or frame:CreateTexture(nil, "BACKGROUND", nil, -3)
			pieces[i] = t
			t:SetAtlas(names[i], false)
			t:SetVertexColor(1, 1, 1, 1)
			t:ClearAllPoints()
			if i == 1 then
				t:SetPoint("TOPLEFT", frame); t:SetPoint("BOTTOMLEFT", frame); t:SetWidth(8)
			elseif i == 3 then
				t:SetPoint("TOPRIGHT", frame); t:SetPoint("BOTTOMRIGHT", frame); t:SetWidth(8)
			end
			t:Show()
		end
		pieces[2]:SetPoint("TOPLEFT", pieces[1], "TOPRIGHT")
		pieces[2]:SetPoint("BOTTOMRIGHT", pieces[3], "BOTTOMLEFT")
		for _, k in ipairs({ "body", "top", "left", "right", "bottom", "hi" }) do
			if pieces[k] then pieces[k]:Hide() end
		end
		pieces.style = "atlas-tab"
	else
		for i = 1, 3 do
			if pieces[i] then pieces[i]:Hide() end
		end
		local body = pieces.body or frame:CreateTexture(nil, "BACKGROUND", nil, -3)
		pieces.body = body
		body:ClearAllPoints()
		body:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
		body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 0)
		if C then
			if selected then
				C.Gradient(body, { 0.16, 0.13, 0.09, 0.96 }, { 0.09, 0.07, 0.05, 0.96 })
			else
				C.Gradient(body, { 0.09, 0.072, 0.054, 0.88 }, { 0.055, 0.044, 0.032, 0.88 })
			end
		else
			body:SetTexture(Theme.Media("white"))
			body:SetVertexColor(selected and 0.14 or 0.07, selected and 0.11 or 0.055, selected and 0.08 or 0.04, 0.94)
		end
		body:Show()

		local function line(k)
			local t = pieces[k] or frame:CreateTexture(nil, "BORDER", nil, 3)
			pieces[k] = t
			t:SetTexture(Theme.Media("white"))
			return t
		end
		local edgeR, edgeG, edgeB, edgeA = selected and 0.58 or 0.36, selected and 0.46 or 0.28, selected and 0.30 or 0.18, selected and 0.98 or 0.88
		local topL, leftL, rightL, botL, hiL = line("top"), line("left"), line("right"), line("bottom"), line("hi")
		local crownPt = flipped and "BOTTOM" or "TOP"
		local basePt = flipped and "TOP" or "BOTTOM"

		topL:ClearAllPoints()
		topL:SetPoint(crownPt .. "LEFT", frame, crownPt .. "LEFT", 0, 0)
		topL:SetPoint(crownPt .. "RIGHT", frame, crownPt .. "RIGHT", 0, 0)
		topL:SetHeight(1)
		topL:SetVertexColor(edgeR, edgeG, edgeB, edgeA)
		topL:Show()

		leftL:ClearAllPoints()
		leftL:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
		leftL:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
		leftL:SetWidth(1)
		leftL:SetVertexColor(edgeR, edgeG, edgeB, edgeA)
		leftL:Show()

		rightL:ClearAllPoints()
		rightL:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
		rightL:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
		rightL:SetWidth(1)
		rightL:SetVertexColor(edgeR, edgeG, edgeB, edgeA)
		rightL:Show()

		hiL:ClearAllPoints()
		hiL:SetPoint(crownPt .. "LEFT", frame, crownPt .. "LEFT", 1, flipped and 1 or -1)
		hiL:SetPoint(crownPt .. "RIGHT", frame, crownPt .. "RIGHT", -1, flipped and 1 or -1)
		hiL:SetHeight(1)
		hiL:SetVertexColor(0.84, 0.70, 0.46, selected and 0.45 or 0.14)
		hiL:Show()

		botL:ClearAllPoints()
		botL:SetPoint(basePt .. "LEFT", frame, basePt .. "LEFT", 1, 0)
		botL:SetPoint(basePt .. "RIGHT", frame, basePt .. "RIGHT", -1, 0)
		botL:SetHeight(1)
		if selected then
			botL:Hide()
		else
			botL:SetVertexColor(0.32, 0.25, 0.16, 0.7)
			botL:Show()
		end
		pieces.style = "opciones-tab"
	end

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
local PANEL_ART = { "Up", "Down", "Disabled", "Highlight" }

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
--   close   -> crimson close box (matches Opciones top-right X)
--   toolbar -> dark pewter-bronze metallic square + gold glyph (matches DamageMeter [G]/[⚙] buttons)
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
		local hasExitAtlas = C and C.HasAtlas("RedButton-Exit") and C.HasAtlas("RedButton-Exit-Pressed")
		for i, state in ipairs(STATES) do
			local t = paint[i] or frame:CreateTexture(nil, i == 4 and "HIGHLIGHT" or "BACKGROUND")
			paint[i] = t
			if not paint.active then paint.previous[i] = frame["Get" .. state .. "Texture"](frame) end
			if hasExitAtlas and i <= 2 then
				t:SetAtlas(i == 1 and "RedButton-Exit" or "RedButton-Exit-Pressed", false)
			else
				if t.SetTexCoord then t:SetTexCoord(0, 0.625, 0, 0.6875) end
				t:SetTexture(BUTTON_ART .. "UI-Panel-Button-" .. PANEL_ART[i])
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
		C.BorderLines(st, "closeRim", frame, BRONZE_HI[1], BRONZE_HI[2], BRONZE_HI[3], 0.95, 1, 0, "OVERLAY")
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
			C.Gradient(bg, { 0.17, 0.145, 0.12, 0.96 }, { 0.08, 0.07, 0.055, 0.96 })
		else
			bg:SetTexture(Theme.Media("white"))
			bg:SetVertexColor(0.12, 0.10, 0.08, 0.96)
		end
		bg:Show()
		C.BorderLines(st, "tbEdge", frame, PEWTER[1], PEWTER[2], PEWTER[3], 0.95, 1, 0, "BORDER")
		local hi = st.tbHi
		if not hi then
			hi = frame:CreateTexture(nil, "ARTWORK", nil, 1)
			hi:SetTexture(Theme.Media("white"))
			hi:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
			hi:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
			hi:SetHeight(1)
			st.tbHi = hi
		end
		hi:SetVertexColor(0.76, 0.64, 0.44, 0.35)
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
	-- Main windows: sculpted SettingsPanel.NineSlice / UI-Tooltip-Border; light windows/cards: sleek classic-panel bevel.
	window = function(frame, base, kit)
		base(frame)
		if frame.psBare then return kit.bare(frame) end
		local card = frame.psGuide and not frame.psGuideWindow
		if frame.psLight or card then
			panelEdge(frame, kit, 0.92, 0.84, 0.70, 0.92)
			return
		end
		if Theme.WindowBorder() and not frame.psNoBorder then
			kit.hideBorder(frame)
			edge(frame, kit, "window", "classic-frame", 12, 4, 1, 1, 1, 1)
		else
			noEdge(frame, kit)
		end
	end,
	panel = function(frame, base, kit)
		base(frame)
		if frame.psBare then return kit.bare(frame) end
		if frame.psMenu then
			kit.fill(frame):SetVertexColor(0.075, 0.06, 0.048, 0.95)
			panelEdge(frame, kit, 0.92, 0.84, 0.70, 0.96)
		else
			kit.fill(frame):SetVertexColor(0.08, 0.065, 0.05, 0.88)
			panelEdge(frame, kit, 0.90, 0.82, 0.68, 0.92)
		end
	end,
	sidebar = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0.06, 0.048, 0.036, 0.88)
	end,
	inset = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0.04, 0.032, 0.024, 0.85)
		panelEdge(frame, kit, 0.78, 0.68, 0.50, 0.85)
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
	-- Stepped selector center capsule: dark charcoal-pewter metallic bar matching Opciones' "Mayús".
	dropdown = function(frame, base, kit)
		base(frame)
		local fill = kit.fill(frame)
		if C and C.TryAtlas(fill, { "common-dropdown-c-button", "common-dropdown-b-button" }, false) then
			fill:SetVertexColor(1, 1, 1, 1)
			noEdge(frame, kit)
			kit.hideBorder(frame)
		else
			if fill.SetTexCoord then fill:SetTexCoord(0, 1, 0, 1) end
			if C then
				C.Gradient(fill, { 0.16, 0.145, 0.13, 0.96 }, { 0.08, 0.072, 0.065, 0.96 })
			else
				fill:SetVertexColor(0.12, 0.105, 0.09, 0.96)
			end
			panelEdge(frame, kit, 0.96, 0.88, 0.76, 1)
		end
		kit.hoverWash(frame):SetVertexColor(1, 0.82, 0, 0.08)
	end,
	-- Edit/search wells: sunken dark obsidian with sleek pewter-bronze bevel (gold when focused).
	editbox = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0.032, 0.026, 0.021, 0.94)
		if frame.psFocused then
			panelEdge(frame, kit, 1, 0.85, 0.25, 1)
		else
			panelEdge(frame, kit, 0.84, 0.74, 0.56, 0.92)
		end
	end,
	-- Real CheckButton (manual quest goals): native checkbox-minimal atlas or sculpted 3D classic-check-box + gold check.
	checkbox = function(frame, base, kit)
		base(frame)
		local d = frame.psSkin
		local box = d and d.box
		if not box then return end
		box:SetSize(20, 20)
		kit.hideBorder(box)
		local fill = kit.fill(box)
		if C and C.TryAtlas(fill, { "checkbox-minimal" }, false) then
			fill:SetVertexColor(1, 1, 1, frame.psOnWorld and 0.94 or 1)
		else
			if fill.SetTexCoord then fill:SetTexCoord(0, 1, 0, 1) end
			fill:SetTexture(Theme.Media("classic-check-box"))
			fill:SetVertexColor(1, 1, 1, frame.psOnWorld and 0.92 or 1)
		end
		if d.check then
			d.check:SetSize(15, 15)
			if C and C.TryAtlas(d.check, { "checkmark-minimal" }, false) then
				d.check:SetVertexColor(1, 0.84, 0.08, 1)
			else
				if d.check.SetTexCoord then d.check:SetTexCoord(0, 1, 0, 1) end
				d.check:SetTexture(Theme.Media("classic-check-mark"))
				d.check:SetVertexColor(1, 1, 1, 1)
			end
		end
	end,
	-- Action tiles: dark bronze-beveled surface with gold hover glow.
	tile = function(frame, base, kit)
		base(frame)
		if C then
			C.Gradient(kit.fill(frame), { 0.14, 0.11, 0.085, 0.95 }, { 0.08, 0.062, 0.048, 0.95 })
		else
			kit.fill(frame):SetVertexColor(0.11, 0.085, 0.06, 0.95)
		end
		panelEdge(frame, kit, 0.95, 0.84, 0.62, 0.95)
		kit.hoverWash(frame):SetVertexColor(1, 0.82, 0, 0.1)
	end,
	-- Minimal brushed bronze scrollbar with bare ▲ ▼ arrows matching Opciones.
	scrollbar = function(bar)
		if C then
			C.Scrollbar(bar, {
				minimal = true,
				width = 12,
				arrowSize = 10,
				thumbW = 6,
				upAtlases = { "Minimal_Scrollbar_Arrow_Up", "minimal-scrollbar-arrow-top" },
				downAtlases = { "Minimal_Scrollbar_Arrow_Down", "minimal-scrollbar-arrow-bottom" },
				arrow = { 0.78, 0.64, 0.38, 0.94 },
				thumb = { 0.54, 0.41, 0.24, 0.95 },
				thumbHi = { 0.80, 0.64, 0.38, 0.96 },
				thumbEdge = { 0.28, 0.21, 0.12, 0.85 },
			})
		end
	end,
}

-- Register full-UI widget chrome handlers for Classic.
if Theme.RegisterChrome and C then
	Theme.RegisterChrome(ID, {
		rowLabelToken = "rowLabel",

		toggle = function(owner, on, enabled, hover)
			return C.BoxToggle(owner, on, enabled, hover, {
				size = 20,
				boxAtlases = { "checkbox-minimal" },
				markAtlases = { "checkmark-minimal" },
				boxTexture = "classic-check-box",
				markTexture = "classic-check-mark",
				atlasMarkTint = { 1, 0.84, 0.08, 1 },
				markTint = { 1, 1, 1, 1 },
				hover = { 1, 0.82, 0, 0.18 },
			})
		end,

		slider = function(owner, slider, thumb, valueHit)
			return C.SliderSteppers(owner, slider, thumb, valueHit, {
				trackH = 6,
				trackBg = { 0.04, 0.032, 0.025, 0.92 },
				trackEdge = { 0.38, 0.30, 0.20, 0.9 },
				fill = { 0.68, 0.50, 0.18, 0.78 },
				thumbAtlases = { "Minimal_Slider_Thumb", "minimal-slider-thumb" },
				thumbTex = "classic-diamond",
				thumbSize = 15,
				thumbTint = { 1, 1, 1, 1 },
				prevAtlases = { "Minimal_Slider_Left", "minimal-slider-left" },
				nextAtlases = { "Minimal_Slider_Right", "minimal-slider-right" },
				arrow = { 0.82, 0.68, 0.40, 0.95 },
				stepBox = false,
				hideValueBox = true,
				valueToken = "accent",
			})
		end,

		headerScale = function(sc)
			local st = Theme.ChromeStore(sc, "headerScale")
			sc.Track:SetHeight(5)
			sc.Track:SetVertexColor(0.04, 0.032, 0.025, 0.9)
			C.BorderLines(st, "edge", sc.Track, 0.42, 0.32, 0.19, 0.9, 1, 0, "BORDER")
			sc.Fill:SetHeight(5)
			sc.Fill:SetVertexColor(0.76, 0.56, 0.16, 0.92)
			if not C.TryAtlas(sc.Thumb, { "Minimal_Slider_Thumb", "minimal-slider-thumb" }, false) then
				if sc.Thumb.SetTexCoord then sc.Thumb:SetTexCoord(0, 1, 0, 1) end
				sc.Thumb:SetTexture(Theme.Media("classic-diamond"))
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
				stepBox = true,
				stepTop = { 0.18, 0.155, 0.13, 0.98 },
				stepBottom = { 0.08, 0.07, 0.06, 0.98 },
				stepRim = "classic-panel",
				stepRimTint = { 0.96, 0.88, 0.74, 1 },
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
				C.Gradient(bg, { 0.14, 0.105, 0.068, 0.94 }, { 0.07, 0.054, 0.036, 0.94 })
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
				rule:SetVertexColor(BRONZE_HI[1], BRONZE_HI[2], BRONZE_HI[3], 0.75)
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
				sideRule:SetVertexColor(BRONZE[1], BRONZE[2], BRONZE[3], 0.82)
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
				if C.TryAtlas(hdr, { "Options_CategoryHeader_1" }, false) then
					hdr:SetVertexColor(1, 1, 1, 0.95)
					if st.hdrEdge then for i = 1, 4 do st.hdrEdge[i]:Hide() end end
				else
					if hdr.SetTexCoord then hdr:SetTexCoord(0, 1, 0, 1) end
					C.Gradient(hdr, { 0.12, 0.092, 0.062, 0.88 }, { 0.075, 0.058, 0.038, 0.88 })
					C.BorderLines(st, "hdrEdge", hdr, 0.44, 0.34, 0.20, 0.82, 1, 0, "BORDER")
				end
				hdr:Show()
				if W and W.Color then W.Color(b.Label, "text") end
				if st.sel then st.sel:Hide() end
				if st.rail then st.rail:Hide() end
			else
				if st.hdr then st.hdr:Hide() end
				if st.hdrEdge then for i = 1, 4 do st.hdrEdge[i]:Hide() end end
				b.Selected:Hide()
				local sel = st.sel
				local rail = st.rail
				if on then
					if not sel then
						sel = b:CreateTexture(nil, "BACKGROUND", nil, -4)
						sel:SetAllPoints(b)
						st.sel = sel
					end
					C.Gradient(sel, { 0.32, 0.23, 0.08, 0.50 }, { 0.12, 0.09, 0.04, 0.12 }, "HORIZONTAL")
					sel:Show()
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
			C.Gradient(hdr, { 0.15, 0.115, 0.075, 0.90 }, { 0.09, 0.07, 0.048, 0.90 })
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
			rule:SetVertexColor(BRONZE_HI[1], BRONZE_HI[2], BRONZE_HI[3], 0.72)
			rule:Show()
			local W = ns.Widgets
			if W and W.Color then W.Color(card.Title, "text") end
			return true
		end,

		card = function(card, on, hover)
			local st = Theme.ChromeStore(card, "card")
			Theme.Paint.hideBorder(card)
			local tint = on and { 1, 0.84, 0.25, 1 } or hover and { 0.95, 0.85, 0.65, 1 } or { 0.76, 0.65, 0.48, 0.9 }
			C.FrameSlice(st, "rim", card, "classic-panel", 6, 1, 5, tint[1], tint[2], tint[3], tint[4])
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
			C.BorderLines(st, "rim", c, BRONZE[1], BRONZE[2], BRONZE[3], 0.9, 1, 0, "BORDER")
			return true
		end,

		progress = function(bar)
			local st = Theme.ChromeStore(bar, "progress")
			bar:SetHeight(math.max(6, bar:GetHeight() or 6))
			bar.Track:SetTexture(Theme.Media("white"))
			bar.Track:SetVertexColor(0.05, 0.04, 0.03, 0.9)
			bar.Fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
			if bar.Fill.SetGradient and CreateColor then
				bar.Fill:SetVertexColor(1, 1, 1, 1)
				bar.Fill:SetGradient("VERTICAL", CreateColor(0.58, 0.42, 0.05, 1), CreateColor(0.95, 0.76, 0.12, 1))
			else
				bar.Fill:SetVertexColor(0.9, 0.7, 0.1, 1)
			end
			C.BorderLines(st, "rim", bar, BRONZE[1], BRONZE[2], BRONZE[3], 0.95, 1, 0, "OVERLAY")
			return true
		end,

		swatch = function(f)
			local st = Theme.ChromeStore(f, "swatch")
			C.BorderLines(st, "rim", f, BRONZE_HI[1], BRONZE_HI[2], BRONZE_HI[3], 0.95, 1, 0, "OVERLAY")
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

-- Classic is the game's own UI: while it is the player's skin, every module that replaces or
-- restyles Blizzard's frames (unit, boss and raid frames, player auras, class resources, the
-- Cooldown Manager, Chat, the damage meter) stands down and Blizzard's frames are back, 100%
-- native. The modules' own toggles stay saved: leaving Classic brings back what was on.
-- Read from the saved choice, so it holds before the skin registers at login and if it failed.
function Theme.NativeUI()
	return ns.Get ~= nil and ns.Get("ui.skin") == ID
end

-- NATIVE_UI_CHANGED (native): the modules above refresh when Classic starts or stops.
local native = Theme.NativeUI()
-- The saved choice is read at login (saved variables are not loaded while this file runs).
if ns.OnLogin then ns.OnLogin(function() native = Theme.NativeUI() end) end
if ns.On and ns.Fire then
	ns.On("SETTING_CHANGED", function(path)
		if path ~= "" and path ~= "ui" and path ~= "ui.skin" then return end
		local now = Theme.NativeUI()
		if now == native then return end
		native = now
		ns.Fire("NATIVE_UI_CHANGED", now)
	end)
end
