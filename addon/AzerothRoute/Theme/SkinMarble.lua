-- AzerothRoute: the Marble skin, white marble and gold over AzerothRoute's layout (the top bar, the tabs
-- and the short header of Theme/Battlenet.lua stay). Grounds are a warm white marble with beige veins
-- and gold threads (Media/UI/marble, drawn by tools/fork/make_skin_art.lua), tinted by the palette so
-- the player's ground colour and opacity still apply; windows have a gold rule with a fine gold line
-- inside it, buttons, stepped selectors, sliders, checkboxes, scrollbars, section cards and nav rows carry
-- carved alabaster surfaces with antique-gold trim, dark ink text, square corners, and the game font.
-- Registered through the Skin API (Theme/SkinApi.lua, Theme/SkinCheck.lua) and Theme/SkinChrome.lua.
-- Original AzerothRoute code and art (GPL-3.0-only).

local ADDON, ns = ...
local Theme, L = ns.Theme, ns.L
if not (Theme and Theme.RegisterSkin and Theme.Battlenet and L) then return end

local ID = "marble"
Theme.Battlenet.SQUARE[ID] = true

local C = Theme.Chrome
local MARBLE = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\marble"
-- The marble's mean brightness (tools/fork/make_skin_art.lua prints it): the colours are lifted by it,
-- so the stone averages the palette's ground, the colour the legibility checks read against.
local GRAIN = 0.917
local TILE = 512
local GOLD = { 0.72, 0.55, 0.24 }
local GOLD_DARK = { 0.48, 0.35, 0.12 }

local INK = "#2a241d"
local TOKENS = {
	bg = "#ece7de", panel = "#f3efe8", panelAlt = "#e0d9cc", sidebar = "#e5dfd4", footer = "#e7e1d7", sky = "#ddd3c2",
	text = "#211c16", textDim = "#3b332a", textMuted = "#4b4237",
	ink = INK, star = "#ffffff00", shade = "#5c5040", scrim = "#f8f5ef", onAccent = "#fbf8f1", shadow = "#2a1f1459",
	-- Antique gold: what you can act on and where you are.
	accent = "#7a5a1c",
	border = "#9a7b3fcc", divider = "#8a734a73", separator = "#8a734a73", rowLine = "#8a734a59",
	hover = INK .. "12", selected = INK .. "22", progress = INK .. "1f", track = INK .. "2e", toggle = INK .. "38",
	box = INK .. "66", thumb = INK .. "4d", swatch = INK .. "4d", chip = INK .. "14", watermark = INK .. "0d", mover = INK .. "14",
	-- The subjects as dark inks that read on the stone.
	success = "#1f5a2e", warning = "#5f3b00", danger = "#962222", quest = "#654200", npc = "#1c477c", item = "#553484",
	place = "#7e3c12", object = "#524026", level = "#1e1a16", skill = "#2f5a12", spell = "#105a64", faction = "#7e2c58",
	area = "#6c3f1a", achievement = "#804208", dungeon = "#45338c", experimental = "#6b2a88", rare = "#8f3414",
	title = "#3a2a10", icon = "#3b332a", iconHover = "#211c16", buttonText = "#211c16", tabRest = "#4b4237", navRest = "#3b332a",
	closeFill = "#7a5a1c", closeEdge = "#9a7b3f", closeGlyph = "#fbf8f1",
}

-- The marble over a frame's ground, tiled at its own size: the house fill goes clear and the stone
-- carries the colour.
local function stone(frame, kit, r, g, b, a)
	local own = kit.store(frame)
	local t = own.stone
	if not t then
		t = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
		t:SetTexture(MARBLE, "REPEAT", "REPEAT")
		if t.SetHorizTile then t:SetHorizTile(true); t:SetVertTile(true) end
		t:SetAllPoints(frame)
		own.stone = t
		if frame.HookScript then
			frame:HookScript("OnSizeChanged", function(f, w, h)
				if own.stone and w and h then own.stone:SetTexCoord(0, w / TILE, 0, h / TILE) end
			end)
		end
	end
	local w, h = frame:GetWidth() or TILE, frame:GetHeight() or TILE
	if (w or 0) > 0 and (h or 0) > 0 then t:SetTexCoord(0, w / TILE, 0, h / TILE) end
	kit.fill(frame):SetVertexColor(r, g, b, 0)
	t:SetVertexColor(math.min(1, r / GRAIN), math.min(1, g / GRAIN), math.min(1, b / GRAIN), a or 1)
	t:Show()
end

-- A 1px gold line `inset` px inside the frame's edge.
local EDGES = {
	{ "TOPLEFT", "TOPRIGHT", 1, -1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 1, 1 },
	{ "TOPLEFT", "BOTTOMLEFT", 1, -1 }, { "TOPRIGHT", "BOTTOMRIGHT", -1, -1 },
}
local function rule(frame, kit, inset, a)
	local own = kit.store(frame)
	if not own.rule then
		own.rule = {}
		for i, e in ipairs(EDGES) do
			local t = frame:CreateTexture(nil, "BORDER", nil, 2)
			t:SetTexture(Theme.Media("white"))
			local dx, dy = e[3] * inset, e[4] * inset
			t:SetPoint(e[1], frame, e[1], dx, dy)
			t:SetPoint(e[2], frame, e[2], (i <= 2 and -dx or dx), (i <= 2 and dy or -dy))
			if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
			own.rule[i] = t
		end
	end
	for i = 1, 4 do
		own.rule[i]:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], a)
		own.rule[i]:Show()
	end
end
local function noRule(frame, kit)
	local own = kit.store(frame)
	if own.rule then for i = 1, 4 do own.rule[i]:Hide() end end
end

local function goldEdge(frame, kit, a, size)
	kit.border(frame, GOLD[1], GOLD[2], GOLD[3], a or 1, nil, size)
end

-- A window's ground colour: its own (frame.psBgColor) or the palette's.
local function ground(frame, token)
	local c = frame.psBgColor
	if type(c) == "table" and type(c[1]) == "number" then return c[1], c[2], c[3] end
	return Theme.Color(token)
end

local PAINT = {
	-- Windows: the stone, a 2px gold rule and a fine gold line inside it (the player's window border
	-- setting turns them off); a heads-up card docked on the guide window keeps the outer rule alone.
	window = function(frame, base, kit)
		base(frame)
		if frame.psBare then return kit.bare(frame) end
		local r, g, b = ground(frame, "bg")
		stone(frame, kit, r, g, b, frame.psBgAlpha or Theme.GroundAlpha())
		local card = frame.psGuide and not frame.psGuideWindow
		if Theme.WindowBorder() and not frame.psNoBorder then
			goldEdge(frame, kit, 1, 2)
			if card or frame.psLight then noRule(frame, kit) else rule(frame, kit, 5, 0.7) end
		else
			noRule(frame, kit)
		end
	end,
	-- Menus and popups: a lighter stone under a double antique-gold trim.
	panel = function(frame, base, kit)
		base(frame)
		if frame.psBare then return kit.bare(frame) end
		local r, g, b, a = Theme.Color(frame.psMenu and "menuBg" or "panel")
		stone(frame, kit, r, g, b, a)
		if frame.psMenu then
			goldEdge(frame, kit, 0.95)
			rule(frame, kit, 3, 0.45)
		else
			goldEdge(frame, kit, 0.6)
			noRule(frame, kit)
		end
	end,
	sidebar = function(frame, base, kit)
		base(frame)
		local r, g, b, a = Theme.Color("sidebar")
		stone(frame, kit, r, g, b, a)
	end,
	-- Wells: the stone a shade darker, faint gold hairline.
	inset = function(frame, base, kit)
		base(frame)
		local r, g, b = Theme.Color("shade")
		kit.fill(frame):SetVertexColor(r, g, b, 0.08)
		goldEdge(frame, kit, 0.35)
	end,
	-- Buttons: carved alabaster gradient under antique-gold trim (primary stays solid antique gold).
	button = function(frame, base, kit)
		base(frame)
		if frame.psBare or frame.psGhost or frame.psPrimary then return end
		if C then
			if frame.psPressed then
				C.Gradient(kit.fill(frame), { 0.82, 0.76, 0.66, 0.98 }, { 0.93, 0.89, 0.82, 0.98 })
			else
				C.Gradient(kit.fill(frame), { 0.97, 0.95, 0.90, 0.98 }, { 0.85, 0.80, 0.71, 0.98 })
			end
		end
		goldEdge(frame, kit, 0.9)
		rule(frame, kit, 2, 0.35)
	end,
	dropdown = function(frame, base, kit)
		base(frame)
		if C then
			C.Gradient(kit.fill(frame), { 0.96, 0.94, 0.89, 0.98 }, { 0.86, 0.81, 0.72, 0.98 })
		end
		goldEdge(frame, kit, 0.9)
	end,
	tile = function(frame, base, kit)
		base(frame)
		local r, g, b, a = Theme.Color("panel")
		stone(frame, kit, r, g, b, a)
		goldEdge(frame, kit, 0.85)
		rule(frame, kit, 3, 0.35)
	end,
	-- Fields: a lighter sheet under a gold edge (the accent while the field has the cursor).
	editbox = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(Theme.Color("scrim"))
		if not frame.psFocused then goldEdge(frame, kit, 0.85) end
	end,
	-- Check boxes: carved ivory well with antique gold bevel and dark gold checkmark.
	checkbox = function(frame, base, kit)
		base(frame)
		local d = frame.psSkin
		local box = d and d.box
		if not box or frame.psOnWorld then return end
		box:SetSize(16, 16)
		if C then
			C.Gradient(kit.fill(box), { 0.97, 0.95, 0.9, 0.95 }, { 0.86, 0.81, 0.72, 0.95 })
		else
			kit.fill(box):SetVertexColor(0.94, 0.91, 0.84, 0.95)
		end
		kit.border(box, GOLD[1], GOLD[2], GOLD[3], 0.95)
		if d.check then
			d.check:SetTexture(Theme.Media("classic-check-mark"))
			d.check:SetSize(13, 13)
			d.check:SetVertexColor(GOLD_DARK[1], GOLD_DARK[2], GOLD_DARK[3], 1)
		end
	end,
	scrollbar = function(bar)
		if C then
			C.Scrollbar(bar, {
				width = 14, arrowSize = 12, thumbW = 8,
				trackBg = { 0.82, 0.77, 0.68, 0.7 },
				trackEdge = { GOLD[1], GOLD[2], GOLD[3], 0.75 },
				arrowBgTop = { 0.96, 0.93, 0.87, 0.98 },
				arrowBgBottom = { 0.84, 0.79, 0.69, 0.98 },
				arrow = GOLD_DARK,
				thumb = { 0.78, 0.62, 0.3, 0.95 },
				thumbEdge = { 0.56, 0.41, 0.14, 0.95 },
			})
		end
	end,
}

if Theme.RegisterChrome and C then
	Theme.RegisterChrome(ID, {
		-- The surfaces modules draw themselves (Theme.ChromeLook).
		look = {
			unitFrame = {
				plate = { 0.14, 0.12, 0.10 }, name = { 0.93, 0.90, 0.85 }, border = { 0.72, 0.55, 0.24 },
				borderAlpha = 0.95, borderSize = 2, nameText = { 0.96, 0.94, 0.88 },
				nameTile = { media = "marble", size = 512, tint = { 1, 0.97, 0.91, 0.96 } },
				-- Forever's name bar is the bright marble: dark text without an outline.
				forever = { nameText = { 0.13, 0.11, 0.09 }, nameOutline = "" },
			},
			castBar = { bg = { 0.14, 0.12, 0.10 }, edge = { 0.72, 0.55, 0.24 }, edgeSize = 2 },
			targetList = { success = "accent" },
		},
		toggle = function(owner, on, enabled, hover)
			return C.BoxToggle(owner, on, enabled, hover, {
				size = 20,
				bgTop = { 0.97, 0.95, 0.9, 0.98 },
				bgBottom = { 0.85, 0.80, 0.71, 0.98 },
				edge = { GOLD[1], GOLD[2], GOLD[3], 0.95 },
				innerEdge = { 1, 0.98, 0.94, 0.6 },
				markTexture = "classic-check-mark",
				markTint = { GOLD_DARK[1], GOLD_DARK[2], GOLD_DARK[3], 1 },
				hover = { GOLD[1], GOLD[2], GOLD[3], 0.18 },
			})
		end,

		slider = function(owner, slider, thumb, valueHit)
			return C.SliderSteppers(owner, slider, thumb, valueHit, {
				trackH = 7,
				trackBg = { 0.82, 0.77, 0.68, 0.92 },
				trackEdge = { GOLD[1], GOLD[2], GOLD[3], 0.9 },
				fill = { 0.58, 0.42, 0.13, 0.92 },
				thumbTex = "classic-diamond",
				thumbSize = 14,
				thumbTint = { 1, 0.94, 0.78, 1 },
				arrow = GOLD_DARK,
				stepBox = true,
				stepTop = { 0.97, 0.95, 0.9, 0.98 },
				stepBottom = { 0.85, 0.80, 0.71, 0.98 },
				stepRimTint = { GOLD[1], GOLD[2], GOLD[3], 0.95 },
				hideValueBox = false,
				valueToken = "title",
			})
		end,

		headerScale = function(sc)
			local st = Theme.ChromeStore(sc, "headerScale")
			sc.Track:SetHeight(4)
			sc.Track:SetVertexColor(0.8, 0.75, 0.66, 0.9)
			C.BorderLines(st, "edge", sc.Track, GOLD[1], GOLD[2], GOLD[3], 0.85, 1, 0, "BORDER")
			sc.Fill:SetHeight(4)
			sc.Fill:SetVertexColor(0.55, 0.4, 0.12, 0.95)
			sc.Thumb:SetTexture(Theme.Media("classic-diamond"))
			sc.Thumb:SetSize(11, 11)
			sc.Thumb:SetVertexColor(1, 0.92, 0.72, 1)
			local W = ns.Widgets
			if W and W.Color then W.Color(sc.Value, "title") end
			return true
		end,

		dropdown = function(row, button, arrow)
			return C.SteppedDropdown(row, button, arrow, {
				stepSize = 22,
				stepBox = true,
				stepTop = { 0.97, 0.95, 0.9, 0.98 },
				stepBottom = { 0.85, 0.80, 0.71, 0.98 },
				stepRimTint = { GOLD[1], GOLD[2], GOLD[3], 0.95 },
				arrow = GOLD_DARK,
				labelToken = "text",
			})
		end,

		shell = function(win)
			local st = Theme.ChromeStore(win, "shell")
			local bar = rawget(win, "GroupBar") or rawget(win, "Rail")
			if bar and rawget(win, "psTopBar") then
				local ruleLine = st.barRule
				if not ruleLine then
					ruleLine = bar:CreateTexture(nil, "BORDER", nil, 4)
					ruleLine:SetTexture(Theme.Media("white"))
					ruleLine:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
					ruleLine:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
					st.barRule = ruleLine
				end
				ruleLine:SetHeight(1)
				ruleLine:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.75)
				ruleLine:Show()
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
				sideRule:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.6)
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
				C.Gradient(hdr, { 0.89, 0.85, 0.77, 0.9 }, { 0.83, 0.78, 0.69, 0.9 })
				hdr:Show()
				C.BorderLines(st, "hdrEdge", hdr, GOLD[1], GOLD[2], GOLD[3], 0.65, 1, 0, "BORDER")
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
					C.Gradient(sel, { 0.76, 0.58, 0.22, 0.24 }, { 0.86, 0.74, 0.5, 0.08 }, "HORIZONTAL")
					sel:Show()
					if not rail then
						rail = b:CreateTexture(nil, "ARTWORK", nil, 3)
						rail:SetTexture(Theme.Media("white"))
						rail:SetWidth(2)
						rail:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -1)
						rail:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 1)
						st.rail = rail
					end
					rail:SetVertexColor(GOLD_DARK[1], GOLD_DARK[2], GOLD_DARK[3], 0.95)
					rail:Show()
				else
					if sel then sel:Hide() end
					if rail then rail:Hide() end
				end
				if W and W.Color then
					W.Color(b.Label, on and "title" or (item.count == 0 and "textMuted" or "navRest"))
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
			C.Gradient(hdr, { 0.92, 0.88, 0.8, 0.95 }, { 0.86, 0.81, 0.72, 0.95 })
			hdr:Show()
			local ruleLine = st.rule
			if not ruleLine then
				ruleLine = card:CreateTexture(nil, "BORDER", nil, 3)
				ruleLine:SetTexture(Theme.Media("white"))
				ruleLine:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -ns.Widgets.CARD_HEADER)
				ruleLine:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -ns.Widgets.CARD_HEADER)
				st.rule = ruleLine
			end
			ruleLine:SetHeight(1)
			ruleLine:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.8)
			ruleLine:Show()
			local W = ns.Widgets
			if W and W.Color then W.Color(card.Title, "title") end
			return true
		end,

		card = function(card, on, hover)
			local st = Theme.ChromeStore(card, "card")
			Theme.Paint.hideBorder(card)
			if on then
				C.BorderLines(st, "outer", card, GOLD_DARK[1], GOLD_DARK[2], GOLD_DARK[3], 1, 2, 0, "OVERLAY")
				C.BorderLines(st, "inner", card, GOLD[1], GOLD[2], GOLD[3], 0.75, 1, 3, "OVERLAY")
			else
				local a = hover and 0.95 or 0.65
				C.BorderLines(st, "outer", card, GOLD[1], GOLD[2], GOLD[3], a, 1, 0, "OVERLAY")
				if st.inner then for i = 1, 4 do st.inner[i]:Hide() end end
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
			bg:SetTexture(Theme.Media("white"))
			bg:SetVertexColor(0.88, 0.84, 0.75, 0.92)
			bg:Show()
			C.BorderLines(st, "rim", c, GOLD[1], GOLD[2], GOLD[3], 0.85, 1, 0, "BORDER")
			return true
		end,

		progress = function(bar)
			local st = Theme.ChromeStore(bar, "progress")
			bar:SetHeight(math.max(5, bar:GetHeight() or 5))
			bar.Track:SetTexture(Theme.Media("white"))
			bar.Track:SetVertexColor(0.82, 0.77, 0.68, 0.9)
			bar.Fill:SetTexture(Theme.Media("white"))
			bar.Fill:SetVertexColor(GOLD_DARK[1], GOLD_DARK[2], GOLD_DARK[3], 0.95)
			C.BorderLines(st, "rim", bar, GOLD[1], GOLD[2], GOLD[3], 0.9, 1, 0, "OVERLAY")
			return true
		end,

		swatch = function(f)
			local st = Theme.ChromeStore(f, "swatch")
			C.BorderLines(st, "rim", f, GOLD[1], GOLD[2], GOLD[3], 0.95, 1, 0, "OVERLAY")
			return true
		end,
	})
end

-- The layout that reads as stone, offered on the Theme page, never applied behind the player's back.
local PRESET = {
	["ui.style"] = "standard",
	["ui.bgOpacity"] = 1,
	["ui.band"] = true, ["ui.border"] = true, ["ui.borderSize"] = 1, ["ui.shadow"] = true,
	["guideWindow.rules"] = true,
	["ui.backing"] = "soft", ["guideWindow.outline"] = "shadow",
	["nav.arrowBacking"] = true, ["nav.arrowBackingAlpha"] = 0.55,
	["nav.arrowColor"] = { 0.86, 0.68, 0.3 },
}

-- Registered at login: the settings a preset names (UI/UI.lua) are not defined while Theme/ loads.
local function register()
	local ok, why = Theme.RegisterSkin(ID, {
		api = 2,
		name = L["Marble"],
		addon = ADDON,
		author = "AzerothRoute",
		desc = L["White marble with beige veins and gold threads, gold trim and dark ink."],
		base = "polestar",
		tokens = TOKENS,
		font = "game",
		textShadow = false,
		arrow = "halo",
		paint = PAINT,
		preset = PRESET,
	})
	Theme.MarbleSkin = { id = ID, ok = ok, why = why }
end
if ns.OnLogin then ns.OnLogin(register) else register() end
