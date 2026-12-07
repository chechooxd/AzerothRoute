-- AzerothRoute: the Terminal skin, a cyberpunk code terminal over AzerothRoute's layout (the top bar, the
-- tabs and the short header of Theme/Battlenet.lua stay). Near-black grounds under CRT scanlines
-- (Media/UI/scanlines, drawn by tools/fork/make_skin_art.lua), phosphor green text, a neon cyan accent
-- and edges, a magenta line for selections, HUD brackets on the windows' corners, sharp rectangular neon
-- switches, console bar sliders with steppers, stepped cyan selectors, cyan scrollbars, and square corners.
-- Registered through the Skin API (Theme/SkinApi.lua, Theme/SkinCheck.lua) and Theme/SkinChrome.lua.
-- Original AzerothRoute code and art (GPL-3.0-only).

local ADDON, ns = ...
local Theme, L = ns.Theme, ns.L
if not (Theme and Theme.RegisterSkin and Theme.Battlenet and L) then return end

local ID = "terminal"
Theme.Battlenet.SQUARE[ID] = true

local C = Theme.Chrome
local SCAN = "Interface\\AddOns\\" .. ADDON .. "\\Media\\UI\\scanlines"
local SCAN_TILE = 64
local CYAN = { 0, 0.9, 1 }
local MAGENTA = { 1, 0.17, 0.84 }
local PHOSPHOR = { 0.55, 1, 0.68 }

local TOKENS = {
	bg = "#05080a", panel = "#0a1014", panelAlt = "#0f1a1f", sidebar = "#070c0f", footer = "#060a0c", sky = "#0b1418",
	text = "#8dffae", textDim = "#62d68d", textMuted = "#4fb377",
	shade = "#000000", scrim = "#05080a", onAccent = "#00161a",
	accent = "#00e5ff",
	title = "#00e5ff", buttonText = "#8dffae", tabRest = "#62d68d", navRest = "#62d68d", icon = "#62d68d", iconHover = "#00e5ff",
	border = "#00e5ff99", divider = "#00e5ff38", separator = "#00e5ff38", rowLine = "#00e5ff24",
	hover = "#00e5ff1a", selected = "#ff2bd62e",
	closeFill = "#ff2bd6", closeEdge = "#ff2bd6", closeGlyph = "#05080a",
}

-- The scanlines over a frame, tiled at their own size.
local function scanlines(frame, kit, a)
	local own = kit.store(frame)
	local t = own.scan
	if not t then
		t = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
		t:SetTexture(SCAN, "REPEAT", "REPEAT")
		if t.SetHorizTile then t:SetHorizTile(true); t:SetVertTile(true) end
		t:SetAllPoints(frame)
		own.scan = t
		if frame.HookScript then
			frame:HookScript("OnSizeChanged", function(_, w, h)
				if own.scan and w and h then own.scan:SetTexCoord(0, w / SCAN_TILE, 0, h / SCAN_TILE) end
			end)
		end
	end
	local w, h = frame:GetWidth() or SCAN_TILE, frame:GetHeight() or SCAN_TILE
	if (w or 0) > 0 and (h or 0) > 0 then t:SetTexCoord(0, w / SCAN_TILE, 0, h / SCAN_TILE) end
	t:SetVertexColor(1, 1, 1, a or 1)
	t:Show()
end

-- HUD brackets: an L of two short neon lines on each corner, `out` px outside the frame.
local CORNERS = { { "TOPLEFT", 1, -1 }, { "TOPRIGHT", -1, -1 }, { "BOTTOMLEFT", 1, 1 }, { "BOTTOMRIGHT", -1, 1 } }
local ARM, THICK = 14, 2
local function brackets(frame, kit, out)
	local own = kit.store(frame)
	if not own.brackets then
		own.brackets = {}
		for _, c in ipairs(CORNERS) do
			local point, sx, sy = c[1], c[2], c[3]
			for k = 1, 2 do
				local t = frame:CreateTexture(nil, "OVERLAY", nil, 6)
				t:SetTexture(Theme.Media("white"))
				t:SetPoint(point, frame, point, -sx * out, -sy * out)
				if k == 1 then t:SetSize(ARM, THICK) else t:SetSize(THICK, ARM) end
				own.brackets[#own.brackets + 1] = t
			end
		end
	end
	for _, t in ipairs(own.brackets) do
		t:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 1)
		t:Show()
	end
end
local function noBrackets(frame, kit)
	local own = kit.store(frame)
	if own.brackets then for _, t in ipairs(own.brackets) do t:Hide() end end
end

local function neon(frame, kit, c, a, size)
	kit.border(frame, c[1], c[2], c[3], a or 1, nil, size)
end

local PAINT = {
	-- Windows: scanlines, a neon cyan edge and the HUD brackets (the player's window border setting
	-- turns the edge and brackets off); a card docked on the guide window and toasts keep the edge alone.
	window = function(frame, base, kit)
		base(frame)
		if frame.psBare then return kit.bare(frame) end
		scanlines(frame, kit, 0.8)
		if Theme.WindowBorder() and not frame.psNoBorder then
			neon(frame, kit, CYAN, 0.75)
			local card = frame.psGuide and not frame.psGuideWindow
			if card or frame.psLight then noBrackets(frame, kit) else brackets(frame, kit, 3) end
		else
			noBrackets(frame, kit)
		end
	end,
	panel = function(frame, base, kit)
		base(frame)
		if frame.psBare then return kit.bare(frame) end
		if frame.psMenu then
			scanlines(frame, kit, 0.65)
			neon(frame, kit, CYAN, 0.85)
		else
			neon(frame, kit, CYAN, 0.45)
		end
	end,
	sidebar = function(frame, base, kit)
		base(frame)
		scanlines(frame, kit, 0.6)
	end,
	inset = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0, 0.03, 0.04, 0.88)
		neon(frame, kit, CYAN, 0.35)
	end,
	-- Buttons: a dark console key under a neon edge (a primary button is cyan through and through).
	button = function(frame, base, kit)
		base(frame)
		if frame.psBare or frame.psGhost or frame.psPrimary then return end
		if frame.psPressed then
			kit.fill(frame):SetVertexColor(0, 0.16, 0.19, 0.95)
			neon(frame, kit, MAGENTA, 0.85)
		else
			kit.fill(frame):SetVertexColor(0, 0.06, 0.08, 0.92)
			neon(frame, kit, CYAN, 0.75)
		end
	end,
	dropdown = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0.01, 0.05, 0.06, 0.94)
		neon(frame, kit, CYAN, 0.7)
	end,
	tile = function(frame, base, kit)
		base(frame)
		scanlines(frame, kit, 0.45)
		kit.fill(frame):SetVertexColor(0.01, 0.05, 0.06, 0.92)
		neon(frame, kit, CYAN, 0.65)
	end,
	-- Fields: black, a magenta edge (the accent while the field has the cursor).
	editbox = function(frame, base, kit)
		base(frame)
		kit.fill(frame):SetVertexColor(0, 0, 0, 0.92)
		if not frame.psFocused then neon(frame, kit, MAGENTA, 0.75) end
	end,
	checkbox = function(frame, base, kit)
		base(frame)
		local box = frame.psSkin and frame.psSkin.box
		if not box or frame.psOnWorld then return end
		kit.fill(box):SetVertexColor(0, 0, 0, 0.92)
		kit.border(box, CYAN[1], CYAN[2], CYAN[3], 0.95)
		if frame.psSkin.check then
			frame.psSkin.check:SetTexture(Theme.Media("check"))
			frame.psSkin.check:SetSize(12, 12)
			frame.psSkin.check:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 1)
		end
	end,
	scrollbar = function(bar)
		if C then
			C.Scrollbar(bar, {
				width = 14, arrowSize = 12, thumbW = 6,
				trackBg = { 0.01, 0.03, 0.04, 0.88 },
				trackEdge = { CYAN[1], CYAN[2], CYAN[3], 0.65 },
				arrowBgTop = { 0, 0.09, 0.12, 0.95 },
				arrowBgBottom = { 0, 0.04, 0.05, 0.95 },
				arrow = CYAN,
				thumb = { CYAN[1], CYAN[2], CYAN[3], 0.85 },
				thumbEdge = { MAGENTA[1], MAGENTA[2], MAGENTA[3], 0.85 },
			})
		end
	end,
}

if Theme.RegisterChrome and C then
	Theme.RegisterChrome(ID, {
		-- The surfaces modules draw themselves (Theme.ChromeLook).
		look = {
			unitFrame = {
				plate = { 0.02, 0.03, 0.04 }, name = { 0.03, 0.05, 0.07 }, border = { 0, 0.9, 1 },
				borderAlpha = 0.90, nameText = { 0.55, 1.0, 0.68 }, divAlpha = 0.45,
				barTile = { media = "scanlines", size = 64, alpha = 0.65 },
			},
			castBar = { bg = { 0.02, 0.03, 0.04 }, edge = { 0, 0.9, 1 }, barTile = { media = "scanlines", size = 64, alpha = 0.55 } },
		},
		-- Sharp rectangular cyberpunk switch: black well, cyan border, square neon block left/right.
		toggle = function(owner, on, enabled, hover)
			local track = owner.Track
			local st = Theme.ChromeStore(owner, "toggle")
			local box = st.box
			if not box then
				box = CreateFrame("Frame", nil, track)
				box:EnableMouse(false)
				box.Bg = box:CreateTexture(nil, "BACKGROUND", nil, -3)
				box.Bg:SetAllPoints(box)
				box.Ind = box:CreateTexture(nil, "ARTWORK", nil, 3)
				box.Core = box:CreateTexture(nil, "OVERLAY", nil, 4)
				st.box = box
			end
			box:SetSize(34, 16)
			box:ClearAllPoints()
			box:SetPoint("CENTER", track, "CENTER", 0, 0)
			box:SetAlpha(enabled == false and 0.45 or 1)
			box.Bg:SetTexture(Theme.Media("white"))
			box.Bg:SetVertexColor(0.01, 0.03, 0.04, hover and 0.98 or 0.92)
			local edgeColor = hover and MAGENTA or CYAN
			C.BorderLines(st, "edge", box, edgeColor[1], edgeColor[2], edgeColor[3], 0.95, 1, 0, "BORDER")
			box.Ind:SetTexture(Theme.Media("white"))
			box.Ind:SetSize(14, 10)
			box.Ind:ClearAllPoints()
			box.Core:SetTexture(Theme.Media("white"))
			box.Core:SetSize(4, 6)
			box.Core:ClearAllPoints()
			if on then
				box.Ind:SetPoint("RIGHT", box, "RIGHT", -3, 0)
				box.Ind:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 0.95)
				box.Core:SetPoint("CENTER", box.Ind, "CENTER", 0, 0)
				box.Core:SetVertexColor(MAGENTA[1], MAGENTA[2], MAGENTA[3], 1)
			else
				box.Ind:SetPoint("LEFT", box, "LEFT", 3, 0)
				box.Ind:SetVertexColor(0.1, 0.35, 0.42, 0.85)
				box.Core:SetPoint("CENTER", box.Ind, "CENTER", 0, 0)
				box.Core:SetVertexColor(0.3, 0.85, 0.55, 0.45)
			end
			box:Show()
			return true
		end,

		slider = function(owner, slider, thumb, valueHit)
			return C.SliderSteppers(owner, slider, thumb, valueHit, {
				trackH = 6,
				trackBg = { 0, 0.02, 0.03, 0.94 },
				trackEdge = { CYAN[1], CYAN[2], CYAN[3], 0.85 },
				fill = { CYAN[1], CYAN[2], CYAN[3], 0.72 },
				thumbTex = nil,
				thumbW = 6,
				thumbH = 14,
				thumbTint = { MAGENTA[1], MAGENTA[2], MAGENTA[3], 1 },
				arrow = CYAN,
				stepBox = true,
				stepTop = { 0, 0.09, 0.11, 0.95 },
				stepBottom = { 0, 0.03, 0.04, 0.95 },
				stepRimTint = { CYAN[1], CYAN[2], CYAN[3], 0.85 },
				hideValueBox = false,
				valueToken = "text",
			})
		end,

		headerScale = function(sc)
			local st = Theme.ChromeStore(sc, "headerScale")
			sc.Track:SetHeight(4)
			sc.Track:SetVertexColor(0, 0.03, 0.04, 0.94)
			C.BorderLines(st, "edge", sc.Track, CYAN[1], CYAN[2], CYAN[3], 0.8, 1, 0, "BORDER")
			sc.Fill:SetHeight(4)
			sc.Fill:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 0.85)
			sc.Thumb:SetTexture(Theme.Media("white"))
			sc.Thumb:SetSize(4, 11)
			sc.Thumb:SetVertexColor(MAGENTA[1], MAGENTA[2], MAGENTA[3], 1)
			local W = ns.Widgets
			if W and W.Color then W.Color(sc.Value, "text") end
			return true
		end,

		dropdown = function(row, button, arrow)
			return C.SteppedDropdown(row, button, arrow, {
				stepSize = 22,
				stepBox = true,
				stepTop = { 0, 0.09, 0.11, 0.95 },
				stepBottom = { 0, 0.03, 0.04, 0.95 },
				stepRimTint = { CYAN[1], CYAN[2], CYAN[3], 0.85 },
				arrow = CYAN,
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
				ruleLine:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 0.65)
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
				sideRule:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 0.45)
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
				hdr:SetTexture(Theme.Media("white"))
				hdr:SetVertexColor(0.02, 0.08, 0.1, 0.85)
				hdr:Show()
				C.BorderLines(st, "hdrEdge", hdr, CYAN[1], CYAN[2], CYAN[3], 0.45, 1, 0, "BORDER")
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
					C.Gradient(sel, { MAGENTA[1], MAGENTA[2], MAGENTA[3], 0.25 }, { 0, 0.9, 1, 0.06 }, "HORIZONTAL")
					sel:Show()
					if not rail then
						rail = b:CreateTexture(nil, "ARTWORK", nil, 3)
						rail:SetTexture(Theme.Media("white"))
						rail:SetWidth(2)
						rail:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -1)
						rail:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 1)
						st.rail = rail
					end
					rail:SetVertexColor(MAGENTA[1], MAGENTA[2], MAGENTA[3], 0.95)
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
			local bar = st.bar
			if not bar then
				bar = card.Header:CreateTexture(nil, "ARTWORK", nil, 3)
				bar:SetTexture(Theme.Media("white"))
				bar:SetWidth(3)
				bar:SetPoint("TOPLEFT", card.Header, "TOPLEFT", 2, -6)
				bar:SetPoint("BOTTOMLEFT", card.Header, "BOTTOMLEFT", 2, 6)
				st.bar = bar
			end
			bar:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 0.95)
			bar:Show()
			local ruleLine = st.rule
			if not ruleLine then
				ruleLine = card:CreateTexture(nil, "BORDER", nil, 3)
				ruleLine:SetTexture(Theme.Media("white"))
				ruleLine:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -ns.Widgets.CARD_HEADER)
				ruleLine:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -ns.Widgets.CARD_HEADER)
				st.rule = ruleLine
			end
			ruleLine:SetHeight(1)
			ruleLine:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 0.5)
			ruleLine:Show()
			local W = ns.Widgets
			if W and W.Color then W.Color(card.Title, "title") end
			return true
		end,

		card = function(card, on, hover)
			local st = Theme.ChromeStore(card, "card")
			Theme.Paint.hideBorder(card)
			if on then
				C.BorderLines(st, "rim", card, MAGENTA[1], MAGENTA[2], MAGENTA[3], 1, 2, 0, "OVERLAY")
			else
				local a = hover and 0.95 or 0.55
				C.BorderLines(st, "rim", card, CYAN[1], CYAN[2], CYAN[3], a, 1, 0, "OVERLAY")
			end
			local W = ns.Widgets
			if W and W.Color then W.Color(card.Name, on and "title" or (hover and "text" or "textDim")) end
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
			bg:SetVertexColor(0.01, 0.05, 0.07, 0.92)
			bg:Show()
			local edge = kind == "warning" and MAGENTA or CYAN
			C.BorderLines(st, "rim", c, edge[1], edge[2], edge[3], 0.85, 1, 0, "BORDER")
			return true
		end,

		progress = function(bar)
			local st = Theme.ChromeStore(bar, "progress")
			bar:SetHeight(math.max(5, bar:GetHeight() or 5))
			bar.Track:SetTexture(Theme.Media("white"))
			bar.Track:SetVertexColor(0, 0.03, 0.04, 0.92)
			bar.Fill:SetTexture(Theme.Media("white"))
			bar.Fill:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 0.92)
			C.BorderLines(st, "rim", bar, CYAN[1], CYAN[2], CYAN[3], 0.8, 1, 0, "OVERLAY")
			return true
		end,

		swatch = function(f)
			local st = Theme.ChromeStore(f, "swatch")
			C.BorderLines(st, "rim", f, CYAN[1], CYAN[2], CYAN[3], 0.9, 1, 0, "OVERLAY")
			return true
		end,
	})
end

local PRESET = {
	["ui.style"] = "standard",
	["ui.bgOpacity"] = 0.96,
	["ui.border"] = true,
	["nav.arrowColor"] = { 0, 0.9, 1 },
}

-- Registered at login: the settings a preset names (UI/UI.lua) are not defined while Theme/ loads.
local function register()
	local ok, why = Theme.RegisterSkin(ID, {
		api = 2,
		name = L["Terminal"],
		addon = ADDON,
		author = "AzerothRoute",
		desc = L["A neon code terminal: phosphor green text on black under scanlines, cyan edges and HUD corners."],
		base = "polestar",
		tokens = TOKENS,
		font = "fira",
		textShadow = false,
		arrow = "flat",
		paint = PAINT,
		preset = PRESET,
	})
	Theme.TerminalSkin = { id = ID, ok = ok, why = why }
end
if ns.OnLogin then ns.OnLogin(register) else register() end
