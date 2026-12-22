-- The floor plan of a dungeon: a movable window with the dungeon seen from
-- above, north up, put together from the game's own minimap pictures
-- (Dungeons/Floors.lua says which and where; no art is shipped). Over it: the
-- way in, the bosses whose spot is known (ticked once down, as the dungeon
-- panel keeps them), the parts the game has no picture of with who waits
-- there, and you, where the client gives a position inside (many do not).
--
--   UI.DungeonMap.Has(key) -> whether that dungeon has a plan
--   UI.DungeonMap.Open(key) / .Toggle(key) / .Refresh() / .Frame()
--   UI.DungeonMap.Place(key, north, west) -> x, y in yards on the plan
-- Opened from the dungeon panel, the Map tab of the dungeon's page and
-- /ar dungeonmap. Its spot is kept in dungeons.mapPos.

local ADDON, ns = ...
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local L = ns.L
local ipairs, pairs, floor, rad, cos, sin, format = ipairs, pairs, math.floor, math.rad, math.cos, math.sin, string.format

local DM = {}
UI.DungeonMap = DM

local WIDTH, PAD, HEAD_H, FOOT_H = 720, 12, 32, 24
local MAX_H = 520
-- Texture corners (UL, LL, UR, LR) for a picture turned counterclockwise.
local TURN = {
	[0] = { 0, 0, 0, 1, 1, 0, 1, 1 },
	{ 1, 0, 0, 0, 1, 1, 0, 1 },
	{ 1, 1, 1, 0, 0, 1, 0, 0 },
	{ 0, 1, 1, 1, 0, 0, 1, 0 },
}
local LAYERS = { "BACKGROUND", "BORDER", "ARTWORK" }

local F
local cur -- the dungeon shown
local shownAt -- its scale

local function floors(key) return key and ns.DungeonFloors and ns.DungeonFloors[key] end

function DM.Has(key) return floors(key) ~= nil end
function DM.Frame() return F end

function DM.Place(key, north, west)
	local d = floors(key)
	if not d then return nil end
	local e, n, s = d.west - west, north - d.north, rad(d.slant)
	return e * cos(s) - n * sin(s) - d.left, d.top - (e * sin(s) + n * cos(s))
end

local function bossOf(npc)
	for _, b in ipairs(ns.Dungeons.Bosses(cur)) do
		if b.npc == npc then return b end
	end
end

local function pinEnter(self) W.Tooltip(self, "ANCHOR_RIGHT", self.psTitle, self.psLines) end
local function pinLeave(self) W.HideTooltip(self) end

local function pin(i)
	local p = F.pins[i]
	if p then return p end
	p = CreateFrame("Frame", nil, F.Plan)
	p:SetSize(22, 22)
	p:SetFrameLevel(F.Plan:GetFrameLevel() + 2)
	p:EnableMouse(true)
	p.Disc = W.Tex(p, "BACKGROUND", "circle", "window")
	p.Disc:SetAllPoints(p)
	p.Icon = W.Tex(p, "ARTWORK", "icon-kill", "accent")
	p.Icon:SetSize(13, 13)
	p.Icon:SetPoint("CENTER", p, "CENTER", 0, 0)
	p:SetScript("OnEnter", pinEnter)
	p:SetScript("OnLeave", pinLeave)
	F.pins[i] = p
	return p
end

local function setPin(i, at, icon, color, title, lines)
	local p = pin(i)
	p.Icon:SetTexture(Theme.Media(icon))
	W.Color(p.Icon, color)
	p.psTitle, p.psLines = title, lines
	p:ClearAllPoints()
	p:SetPoint("CENTER", F.Plan, "TOPLEFT", at[1] * shownAt, -at[2] * shownAt)
	p:Show()
end

-- You, when the client says where: a dot, read five times a second.
local function track()
	local d = floors(cur)
	local x, y
	if d then
		local north, west, _, map = ns.Compat.GetPlayerUnitPosition()
		if north and map == d.map then x, y = DM.Place(cur, north, west) end
	end
	local on = x and x >= 0 and y >= 0 and x <= d.width and y <= d.height
	F.You:SetShown(on and true or false)
	if on then
		F.You:ClearAllPoints()
		F.You:SetPoint("CENTER", F.Plan, "TOPLEFT", x * shownAt, -y * shownAt)
	end
end

local function build()
	F = ns.Maps.CompactFrame("AzerothRouteDungeonMap", "dungeons.mapPos", "CENTER", 0, 40)
	F:SetFrameStrata("HIGH")
	F.Title = W.Text(F, "label", "text")
	F.Title:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -9)
	F.Close = W.IconButton(F, "close", 20, L["Close"], function() F:Hide() end, 11)
	F.Close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -6, -6)
	F.Plan = CreateFrame("Frame", nil, F)
	F.Plan:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -HEAD_H)
	F.Over = CreateFrame("Frame", nil, F.Plan)
	F.Over:SetAllPoints(F.Plan)
	F.Over:SetFrameLevel(F.Plan:GetFrameLevel() + 3)
	F.You = W.Tex(F.Over, "OVERLAY", "circle", "success")
	F.You:SetSize(10, 10)
	F.You:Hide()
	F.Note = W.Text(F, "small", "textMuted")
	F.Note:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", PAD, 8)
	F.Note:SetPoint("RIGHT", F, "RIGHT", -PAD, 0)
	F.Note:SetText(L["Put together from the game's minimap pictures. North is up."])
	F.tiles, F.pins, F.blanks = {}, {}, {}
	local wait = 0
	F:SetScript("OnUpdate", function(_, elapsed)
		wait = wait - (elapsed or 0)
		if wait > 0 then return end
		wait = 0.2
		track()
	end)
	ns.CloseOnEscape("AzerothRouteDungeonMap")
end

local function blank(i)
	local b = F.blanks[i]
	if b then return b end
	b = CreateFrame("Frame", nil, F.Plan)
	b.Fill = W.Tex(b, "BACKGROUND", nil, "panelAlt")
	b.Fill:SetAllPoints(b)
	b.Fill:SetAlpha(0.6)
	b.Text = W.Text(b, "small", "textDim")
	b.Text:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -10)
	b.Text:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -10, 10)
	b.Text:SetJustifyH("CENTER")
	b.Text:SetWordWrap(true)
	b.Text:SetSpacing(3)
	F.blanks[i] = b
	return b
end

local function rest(pool, from) for i = from, #pool do pool[i]:Hide() end end

local function drawPlan(d)
	local k = shownAt
	F.Plan:SetSize(d.width * k, d.height * k)
	F:SetSize(d.width * k + PAD * 2, d.height * k + HEAD_H + FOOT_H)
	local n = #d.tiles
	for i, t in ipairs(d.tiles) do
		local tex = F.tiles[i]
		if not tex then
			tex = F.Plan:CreateTexture()
			F.tiles[i] = tex
		end
		-- The higher floor over the lower one: 48 steps of draw order.
		local step = n > 48 and floor((i - 1) * 48 / n) or i - 1
		tex:SetDrawLayer(LAYERS[floor(step / 16) + 1], step % 16 - 8)
		tex:SetTexture(t[1])
		local c = TURN[d.turn]
		tex:SetTexCoord(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8])
		tex:ClearAllPoints()
		tex:SetPoint("TOPLEFT", F.Plan, "TOPLEFT", t[2] * k, -t[3] * k)
		tex:SetSize(t[4] * k, t[5] * k)
		tex:Show()
	end
	rest(F.tiles, n + 1)
end

function DM.Refresh()
	local d = floors(cur)
	if not (F and F:IsShown() and d) then return end
	local isDown = UI.DungeonPanel.IsDown
	local n = 0
	if d.entrance then
		n = 1
		setPin(1, d.entrance, "icon-gate", "success", L["Entrance"])
	end
	for _, b in ipairs(ns.Dungeons.Bosses(cur)) do
		local at = d.bosses[b.npc]
		if at then
			n = n + 1
			local down = isDown(cur, b)
			setPin(n, at, down and "check" or "icon-kill", down and "success" or "accent", b.name,
				{ b.level and format(L["Level %s"], tostring(b.level)) or nil, down and L["Defeated"] or nil })
		end
	end
	rest(F.pins, n + 1)
	for i, a in ipairs(d.blanks) do
		local b = blank(i)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", F.Plan, "TOPLEFT", a[1] * shownAt, -a[2] * shownAt)
		b:SetSize(a[3] * shownAt, a[4] * shownAt)
		local lines = { L[a.text], L["The game has no picture of this part."] }
		for _, npc in ipairs(a.npcs) do
			local boss = bossOf(npc)
			if boss then lines[#lines + 1] = "|c" .. Theme.Hex(isDown(cur, boss) and "success" or "text") .. boss.name .. "|r" end
		end
		b.Text:SetText(table.concat(lines, "\n"))
		b:Show()
	end
	rest(F.blanks, #d.blanks + 1)
	track()
end

function DM.Open(key)
	local d = floors(key)
	if not d then return false end
	if not F then build() end
	cur = key
	local info = ns.Dungeons.Get(key)
	F.Title:SetText(info and info.name or "")
	shownAt = math.min((WIDTH - PAD * 2) / d.width, (MAX_H - HEAD_H - FOOT_H) / d.height)
	drawPlan(d)
	F:Show()
	DM.Refresh()
	return true
end

function DM.Toggle(key)
	if F and F:IsShown() and (key == nil or key == cur) then return F:Hide() end
	if not DM.Open(key or ns.UI.DungeonPanel.Locate()) then
		ns.Print(L["There is no floor plan for this place yet. The Deadmines have one, on the Map tab of their page."])
	end
end

ns.On("SETTING_CHANGED", function(path)
	if F and path == "dungeons.mapPos" then F.Place() end
end)

ns.RegisterCommand("dungeonmap", function() DM.Toggle() end, L["Show or hide the dungeon's floor plan"])
