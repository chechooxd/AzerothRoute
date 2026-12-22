-- The floor plan of a dungeon: a movable window with the dungeon seen from
-- above, north up, put together from the game's own minimap pictures
-- (Dungeons/Floors.lua says which and where; no art is shipped). Over it: the
-- way in, the bosses whose spot is known (ticked once down, as the dungeon
-- panel keeps them) and the parts the game has no picture of.
-- A dungeon with floors shows one at a time, the others as a faint ground;
-- the numbered buttons change it (a dot marks the one you are on) and it
-- follows you when the game names a room of another floor. Wings that are
-- places apart are floors too, with their name on the button.
-- The wheel zooms on the pointer, a drag moves the plan, the title moves the
-- window.
--
-- Where you are: the client gives addons no coordinates inside an instance
-- and this does not work around that. It does name some rooms (the minimap's
-- zone text), so the plan knows the STRETCH of the way you are on: a named
-- room, or the unnamed stretch before or after the last one, by whether its
-- boss is down. That stretch stays bright and your name is on it. Group
-- members who run AzerothRoute say theirs in an addon message (party.share);
-- the others are listed as unknown. Should the client give a unit's position
-- (UnitPosition), it is drawn at its exact spot instead.
--
--   UI.DungeonMap.Has(key) -> whether that dungeon has a plan
--   UI.DungeonMap.Open(key) / .Toggle(key) / .Refresh() / .Frame()
--   UI.DungeonMap.Place(key, north, west) -> x, y in yards on the plan
--   UI.DungeonMap.Zoom(factor [, vx, vy]) / .Fit()   -- vx, vy: the spot of the view that stays put
--   UI.DungeonMap.SetFloor(n) / .Floor()   -- 1 is the lowest
--   UI.DungeonMap.Stretch() -> the player's stretch, 1 up, or nil
-- Opened from the dungeon panel, the Map tab of the dungeon's page and
-- /ar dungeonmap. Its spot is kept in dungeons.mapPos.

local ADDON, ns = ...
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local L = ns.L
local ipairs, pairs, type, tonumber = ipairs, pairs, type, tonumber
local floor, max, min, rad, cos, sin, format = math.floor, math.max, math.min, math.rad, math.cos, math.sin, string.format

local DM = {}
UI.DungeonMap = DM

local VIEW_W, VIEW_H = 780, 500
local PAD, HEAD_H, FOOT_H = 10, 34, 30
local MARGIN = 14       -- px kept free around the whole plan
local MAX_ZOOM, STEP = 5, 1.25
local DIM = 0.5         -- the stretches you are not on
local GHOST = 0.16      -- the floors not shown
local CARD_W = 180
local ROW = 17
local PREFIX = "AZRMap"
-- Texture corners (UL, LL, UR, LR) for a picture turned counterclockwise.
local TURN = {
	[0] = { 0, 0, 0, 1, 1, 0, 1, 1 },
	{ 1, 0, 0, 0, 1, 1, 0, 1 },
	{ 1, 1, 1, 0, 0, 1, 0, 0 },
	{ 0, 1, 1, 1, 0, 0, 1, 0 },
}
local LAYERS = { "BORDER", "ARTWORK" } -- the floor shown; the others are the ground under it

local F
local cur                -- the dungeon shown
local level = 1          -- the floor shown
local zoom, cx, cy = 1   -- times the size that fits; the yards at the middle of the view
local moved = false      -- the player moved the plan: it no longer follows them
local here, hereMap      -- the stretch the player is on
local others = {}        -- group member's full name -> { map, stretch }

local function floors(key) return key and ns.DungeonFloors and ns.DungeonFloors[key] end

function DM.Has(key) return floors(key) ~= nil end
function DM.Frame() return F end
function DM.Stretch() return here end
function DM.Floor() return level end

function DM.Place(key, north, west)
	local d = floors(key)
	if not (d and d.north) then return nil end -- (several buildings: which one is not known)
	local e, n, s = d.west - west, north - d.north, rad(d.slant)
	return e * cos(s) - n * sin(s) - d.left, d.top - (e * sin(s) + n * cos(s))
end

---------------------------------------------------------------------------
-- Where the player is, and telling the group
---------------------------------------------------------------------------

local function bossDown(key, npc)
	for _, b in ipairs(ns.Dungeons.Bosses(key)) do
		if b.npc == npc then return UI.DungeonPanel.IsDown(key, b) end
	end
	return false
end

-- Where a boss stands: { x, y, floor }, or nil. By its creature, or its encounter where that is several.
local function spotOf(d, b)
	return b.npc and d.bosses[b.npc] or b.encounter and d.bosses["e" .. b.encounter] or nil
end

-- The stretch the game's zone text names, or nil.
local function named(d)
	local _, sub = ns.Compat.GetZoneText()
	local mini = ns.Compat.Readable(GetMinimapZoneText and GetMinimapZoneText())
	sub = ns.Compat.Readable(sub)
	for i, s in ipairs(d.stretches) do
		for _, name in ipairs(s.names or {}) do
			if name == sub or name == mini then return i end
		end
	end
end

local lastNamed -- the last named room the player was in, this visit

-- Kept with the run, for a reload in the middle of it.
local function keepRoom(room)
	lastNamed = room
	local run = ns.CharState().dungeonRun
	if type(run) == "table" then run.room = room end
end

local function findStretch(key, d)
	local at = named(d)
	if at then
		if at ~= lastNamed then keepRoom(at) end
		return at
	end
	if not lastNamed then return d.start end
	-- Rooms round a middle: an unnamed one says no more than the last named.
	if not d.ordered then return lastNamed end
	-- Out of a named room: on past it once its boss is down, else back.
	local boss = d.stretches[lastNamed].boss
	local side = boss and bossDown(key, boss) and lastNamed + 1 or lastNamed - 1
	return d.stretches[side] and side or lastNamed
end

local function channel()
	if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
	if IsInRaid and IsInRaid() then return "RAID" end
	return IsInGroup and IsInGroup() and "PARTY" or nil
end

local prefixed = false
local function send(text)
	local to = ns.Get("party.share") and channel()
	if not (to and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
	if not prefixed and C_ChatInfo.RegisterAddonMessagePrefix then
		prefixed = true
		pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
	end
	pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, to)
end

-- At most one message every two seconds, with the latest stretch.
local telling = false
local function tell()
	if telling or not here then return end
	telling = true
	C_Timer.After(2, ns.Safe(function()
		telling = false
		if here then send("1|" .. hereMap .. "|" .. here) end
	end))
end

local function groupUnits()
	local out = {}
	if IsInRaid and IsInRaid() then
		for i = 1, 40 do out[i] = "raid" .. i end
	elseif IsInGroup and IsInGroup() then
		for i = 1, 4 do out[i] = "party" .. i end
	end
	return out
end

local function hear(_, prefix, message, _, sender)
	if prefix ~= PREFIX then return end
	local C = ns.Compat
	message = C.Readable(message)
	local name = C.SenderName(sender)
	if type(message) ~= "string" or not name or C.SenderIsMe(sender) then return end
	local inGroup = false
	for _, u in ipairs(groupUnits()) do
		if C.UnitFullName(u) == name then inGroup = true end
	end
	if not inGroup then return end
	if message == "?" then return tell() end
	local map, stretch = message:match("^1|(%d+)|(%d+)$")
	if not map then return end
	others[name] = { map = tonumber(map), stretch = tonumber(stretch) }
	DM.Refresh()
end

local function readPlace()
	local key, map = UI.DungeonPanel.Locate()
	local d = floors(key)
	local was = here
	if d then
		here, hereMap = findStretch(key, d), map
	else
		here, hereMap, lastNamed = nil, nil, nil
	end
	if here ~= was then
		if here then tell() end
		if here and cur == key and not moved then level = d.stretches[here][3] end
		if here and F and F:IsShown() and cur == key and zoom > 1 and not moved then DM.Me() end
	end
	DM.Refresh()
end

---------------------------------------------------------------------------
-- The view: zoom and pan
---------------------------------------------------------------------------

local function scale()
	local d = floors(cur)
	return min((VIEW_W - MARGIN * 2) / d.width, (VIEW_H - MARGIN * 2) / d.height) * zoom
end

-- Puts everything where the zoom and the middle say.
local function layout()
	local d = floors(cur)
	local k = scale()
	-- The plan never leaves the view: centred while it fits, edge to edge after.
	local halfW, halfH = (VIEW_W / 2 - MARGIN) / k, (VIEW_H / 2 - MARGIN) / k
	cx = d.width <= halfW * 2 and d.width / 2 or max(halfW, min(cx, d.width - halfW))
	cy = d.height <= halfH * 2 and d.height / 2 or max(halfH, min(cy, d.height - halfH))
	F.Plan:SetSize(d.width * k, d.height * k)
	F.Plan:ClearAllPoints()
	F.Plan:SetPoint("TOPLEFT", F.View, "TOPLEFT", VIEW_W / 2 - cx * k, cy * k - VIEW_H / 2)
	for i, t in ipairs(d.tiles) do
		local tex = F.tiles[i]
		tex:ClearAllPoints()
		tex:SetPoint("TOPLEFT", F.Plan, "TOPLEFT", t[2] * k, -t[3] * k)
		tex:SetSize(t[4] * k, t[5] * k)
	end
	F.Percent:SetText(format("%d%%", floor(zoom * 100 + 0.5)))
	F.In:SetEnabled(zoom < MAX_ZOOM)
	F.Out:SetEnabled(zoom > 1)
	W.Color(F.In.Icon, "icon", zoom < MAX_ZOOM and 1 or 0.35)
	W.Color(F.Out.Icon, "icon", zoom > 1 and 1 or 0.35)
end

function DM.Zoom(factor, vx, vy)
	if not (F and cur) then return end
	vx, vy = vx or VIEW_W / 2, vy or VIEW_H / 2
	local k = scale()
	local x, y = cx + (vx - VIEW_W / 2) / k, cy + (vy - VIEW_H / 2) / k
	zoom = max(1, min(MAX_ZOOM, zoom * factor))
	if zoom < 1.02 then zoom, moved = 1, false end
	k = scale()
	cx, cy = x - (vx - VIEW_W / 2) / k, y - (vy - VIEW_H / 2) / k
	layout()
	DM.Refresh()
end

function DM.Fit()
	zoom, moved = 1, false
	layout()
	DM.Refresh()
end

-- The middle on the player, closer in when the whole plan is in view.
function DM.Me()
	local d = floors(cur)
	local s = here and d and d.map == hereMap and d.stretches[here]
	if not s then return end
	if zoom == 1 then zoom = 2 end
	moved = false
	cx, cy, level = s[1], s[2], s[3]
	layout()
	DM.Refresh()
end

function DM.SetFloor(n)
	local d = floors(cur)
	if not (F and d and n >= 1 and n <= d.floors) then return end
	level = n
	-- Looking elsewhere: it stays there until asked back (or all of it is shown again).
	local s = here and d.map == hereMap and d.stretches[here]
	moved = s and s[3] ~= n or false
	DM.Refresh()
end

local function pointer()
	local x, y = GetCursorPosition()
	local s = F.View:GetEffectiveScale()
	return x / s, y / s
end

---------------------------------------------------------------------------
-- What is drawn
---------------------------------------------------------------------------

local function disc(p, size, layer, r, g, b, sub)
	local t = p:CreateTexture(nil, layer, nil, sub)
	t:SetTexture(Theme.Media("circle"))
	t:SetVertexColor(r, g, b, 1)
	t:SetSize(size, size)
	return t
end

local function shadowed(fs)
	fs:SetShadowColor(0, 0, 0, 1)
	fs:SetShadowOffset(1, -1)
	return fs
end

local function pinEnter(self) W.Tooltip(self, "ANCHOR_RIGHT", self.psTitle, self.psLines) end
local function pinLeave(self) W.HideTooltip(self) end

-- A boss or the way in: a dark disc with a coloured ring and its name under it.
local function pin(i)
	local p = F.pins[i]
	if p then return p end
	p = CreateFrame("Frame", nil, F.Plan)
	p:SetSize(26, 26)
	p:SetFrameLevel(F.Plan:GetFrameLevel() + 3)
	p:EnableMouse(true)
	-- Hovering alone: a press goes through to the plan, which it drags.
	if p.SetMouseClickEnabled then p:SetMouseClickEnabled(false) end
	p.Ring = disc(p, 26, "BACKGROUND", 1, 1, 1)
	p.Ring:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.Disc = disc(p, 22, "BORDER", 0.07, 0.07, 0.1)
	p.Disc:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.Icon = W.Tex(p, "ARTWORK", "icon-kill", "accent")
	p.Icon:SetSize(14, 14)
	p.Icon:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.Label = shadowed(W.Text(p, "small", "text"))
	p.Label:SetPoint("TOP", p, "BOTTOM", 0, -2)
	p.Label:SetJustifyH("CENTER")
	p:SetScript("OnEnter", pinEnter)
	p:SetScript("OnLeave", pinLeave)
	F.pins[i] = p
	return p
end

local function setPin(i, at, icon, color, label, muted, lines)
	local p, k = pin(i), scale()
	p.Icon:SetTexture(Theme.Media(icon))
	W.Color(p.Icon, color)
	W.Color(p.Ring, color)
	p.Label:SetText(label or "")
	W.Color(p.Label, muted and "textMuted" or "text")
	p.psTitle, p.psLines, p.at = label, lines, at
	p:ClearAllPoints()
	p:SetPoint("CENTER", F.Plan, "TOPLEFT", at[1] * k, -at[2] * k)
	p:Show()
end

-- Someone: a dot in their class colour with their name.
local function person(i)
	local p = F.people[i]
	if p then return p end
	p = CreateFrame("Frame", nil, F.Plan)
	p:SetSize(14, 14)
	p:SetFrameLevel(F.Plan:GetFrameLevel() + 5)
	p.Rim = disc(p, 14, "BACKGROUND", 1, 1, 1)
	p.Rim:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.Dot = disc(p, 10, "ARTWORK", 1, 1, 1)
	p.Dot:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.Label = shadowed(W.Text(p, "small", "text"))
	p.Label:SetPoint("LEFT", p, "RIGHT", 4, 0)
	F.people[i] = p
	return p
end

local function classOf(unit)
	local _, file = nil, nil
	if UnitClass then _, file = UnitClass(unit) end
	return ns.Compat.Readable(file)
end

-- Unit's exact spot on the plan, where the client gives it (it does not
-- inside instances today).
local function exactSpot(unit, d)
	if not UnitPosition then return nil end
	local ok, north, west, _, map = pcall(UnitPosition, unit)
	local R = ns.Compat.Readable
	if not ok then return nil end
	north, west, map = R(north), R(west), R(map)
	if type(north) ~= "number" or type(west) ~= "number" or map ~= d.map then return nil end
	local x, y = DM.Place(cur, north, west)
	if x and x >= 0 and y >= 0 and x <= d.width and y <= d.height then return x, y end
end

local function drawPeople()
	local d, k = floors(cur), scale()
	local n, rows, unknown, exact = 0, {}, {}, false
	local inside = hereMap == d.map
	local crowd = {} -- floor -> whether someone is on it, "me" for the player's
	local function put(unit, name, stretch, me)
		local x, y = exactSpot(unit, d)
		local s = stretch and d.stretches[stretch]
		if not (x or s) then return false end
		-- Their floor is their stretch's; without one, any.
		local on = s and s[3] or level
		crowd[on] = me and "me" or crowd[on] or "other"
		if on ~= level then return true end
		n = n + 1
		local p = person(n)
		local r, g, b = Theme.ClassColor(classOf(unit))
		p.Dot:SetVertexColor(r or 1, g or 1, b or 1, 1)
		p.Label:SetText(name)
		W.Color(p.Label, me and "accent" or "text")
		p:SetSize(me and 16 or 14, me and 16 or 14)
		p:ClearAllPoints()
		if x then
			exact = exact or me
			p:SetPoint("CENTER", F.Plan, "TOPLEFT", x * k, -y * k)
		else
			-- One under the other at the stretch's spot.
			rows[stretch] = (rows[stretch] or -1) + 1
			p:SetPoint("CENTER", F.Plan, "TOPLEFT", s[1] * k, -s[2] * k - rows[stretch] * ROW)
		end
		p:Show()
		return true
	end
	if inside then
		put("player", L["You"], here, true)
		for _, u in ipairs(groupUnits()) do
			local full, first = ns.Compat.UnitFullName(u)
			if full and not (UnitIsUnit and ns.Compat.Readable(UnitIsUnit(u, "player"))) then
				local o = others[full]
				if not put(u, first or full, o and o.map == d.map and o.stretch or nil) then unknown[#unknown + 1] = first or full end
			end
		end
	end
	for i = n + 1, #F.people do F.people[i]:Hide() end
	F.Center:SetShown(inside and here ~= nil)
	F.Tools:SetWidth(inside and here and 154 or 128)
	for i = 1, d.floors do
		local b = F.floors[i]
		if b then
			b.Dot:SetShown(crowd[i] ~= nil)
			W.Color(b.Dot, crowd[i] == "me" and "accent" or "text")
		end
	end
	if not inside then
		F.Note:SetText(L["You appear here once you are inside."])
	elseif exact then
		F.Note:SetText("")
	elseif not here then
		F.Note:SetText(L["The game does not say which room you are in."])
	elseif #unknown > 0 then
		F.Note:SetText(format(L["You: the lit part, approximate. Without AzerothRoute: %s"], table.concat(unknown, ", ")))
	else
		F.Note:SetText(L["The lit part is where you are. The game gives no exact spot in here."])
	end
end

-- A part with no picture: a quiet card with its name and who waits there.
local function blank(i)
	local b = F.blanks[i]
	if b then return b end
	b = CreateFrame("Frame", nil, F.Plan)
	b:SetFrameLevel(F.Plan:GetFrameLevel() + 1)
	b:SetWidth(CARD_W)
	b.Edge = b:CreateTexture(nil, "BACKGROUND", nil, -2)
	b.Edge:SetAllPoints(b)
	b.Fill = b:CreateTexture(nil, "BACKGROUND", nil, -1)
	b.Fill:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
	b.Fill:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
	b.Fill:SetColorTexture(0.1, 0.11, 0.15, 1)
	b.Title = W.Text(b, "label", "text")
	b.Title:SetPoint("TOPLEFT", b, "TOPLEFT", 12, -10)
	b.Title:SetPoint("RIGHT", b, "RIGHT", -12, 0)
	b.Text = W.Text(b, "small", "textMuted")
	b.Text:SetPoint("TOPLEFT", b.Title, "BOTTOMLEFT", 0, -4)
	b.Text:SetPoint("RIGHT", b, "RIGHT", -12, 0)
	b.Text:SetWordWrap(true)
	b.Text:SetSpacing(3)
	b.Text:SetJustifyV("TOP")
	F.blanks[i] = b
	return b
end

local function rest(pool, from) for i = from, #pool do pool[i]:Hide() end end

local function drawTiles(d)
	for i, t in ipairs(d.tiles) do
		local tex = F.tiles[i]
		if not tex then
			tex = F.Plan:CreateTexture()
			F.tiles[i] = tex
		end
		tex:SetTexture(t[1])
		local c = TURN[t[8]]
		if t[9] then
			tex:SetTexCoord(t[9][1], t[9][2], t[9][3], t[9][4])
		else
			tex:SetTexCoord(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8])
		end
		tex:Show()
	end
	rest(F.tiles, #d.tiles + 1)
end

-- The floor shown over the others, each from its lowest room up (32 and 16
-- steps of draw order), lit where the player is.
local function lightTiles(d, lit)
	local count, at = {}, {}
	for _, t in ipairs(d.tiles) do
		local on = t[7] == level
		count[on] = (count[on] or 0) + 1
	end
	for i, t in ipairs(d.tiles) do
		local on, tex = t[7] == level, F.tiles[i]
		at[on] = (at[on] or -1) + 1
		local steps = on and 32 or 16
		local step = count[on] > steps and floor(at[on] * steps / count[on]) or at[on]
		tex:SetDrawLayer(on and LAYERS[floor(step / 16) + 1] or "BACKGROUND", step % 16 - 8)
		tex:SetShown(on or not d.wings)
		local v = not on and GHOST or (not lit or t[6] == lit or t[9]) and 1 or DIM -- (open ground is one picture for many areas)
		tex:SetVertexColor(v, v, v, 1)
	end
end

-- The floors' buttons, the top one first, over the zoom.
local function floorButton(i)
	local b = F.floors[i]
	if b then return b end
	b = CreateFrame("Button", nil, F.Levels)
	b:SetSize(30, 26)
	W.Hover(b)
	b.On = b:CreateTexture(nil, "BACKGROUND", nil, 1)
	b.On:SetAllPoints(b)
	b.On:SetColorTexture(0.24, 0.25, 0.33, 1)
	b.Label = W.Text(b, "label", "text")
	b.Label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.Dot = W.Tex(b, "OVERLAY", "circle", "accent")
	b.Dot:SetSize(6, 6)
	b.Dot:SetPoint("TOPRIGHT", b, "TOPRIGHT", -3, -3)
	b.Dot:Hide()
	b:SetScript("OnClick", function() DM.SetFloor(i) end)
	b:SetScript("OnEnter", function(self)
		local lines = {}
		for _, who in ipairs(ns.Dungeons.Bosses(cur)) do
			local at = spotOf(floors(cur), who)
			if at and at[3] == i then lines[#lines + 1] = who.name end
		end
		local wings = floors(cur).wings
		W.Tooltip(self, "ANCHOR_LEFT", wings and L[wings[i]] or format(L["Floor %d of %d, from the bottom"], i, floors(cur).floors), lines)
	end)
	b:SetScript("OnLeave", pinLeave)
	F.floors[i] = b
	return b
end

local function drawFloors(d)
	F.Levels:SetShown(d.floors > 1)
	F.Levels:SetHeight(d.floors * 26 + 4)
	F.Levels:SetWidth(d.wings and 124 or 34)
	for i = 1, d.floors do
		local b = floorButton(i)
		b:SetWidth(d.wings and 120 or 30)
		b.Label:SetText(d.wings and L[d.wings[i]] or tostring(i))
		-- Floors from the bottom up, wings from the top down.
		b:ClearAllPoints()
		b:SetPoint("BOTTOM", F.Levels, "BOTTOM", 0, 2 + (d.wings and d.floors - i or i - 1) * 26)
		b.On:SetShown(i == level)
		W.Color(b.Label, i == level and "text" or "textMuted")
		b:Show()
	end
	rest(F.floors, d.floors + 1)
end

-- Names that would run into another's, or over its icon, wait for the pointer
-- or a closer look; the first ones win.
local function spaceLabels(n)
	local k, taken = scale(), {}
	local function clear(l, t, r, b, own)
		for _, o in ipairs(taken) do
			if o[5] ~= own and l < o[3] and r > o[1] and t < o[4] and b > o[2] then return false end
		end
		return true
	end
	for i = 1, n do
		local at = F.pins[i].at
		taken[i] = { at[1] * k - 10, at[2] * k - 10, at[1] * k + 10, at[2] * k + 10, i }
	end
	for i = 1, n do
		local p = F.pins[i]
		local x, y, half = p.at[1] * k, p.at[2] * k + 15, (p.Label:GetStringWidth() or 0) / 2 + 2
		local free = clear(x - half, y, x + half, y + 12, i)
		p.Label:SetShown(free)
		if free then taken[#taken + 1] = { x - half, y, x + half, y + 12 } end
	end
end

function DM.Refresh()
	local d = floors(cur)
	if not (F and F:IsShown() and d) then return end
	local k, isDown = scale(), UI.DungeonPanel.IsDown
	local lit = hereMap == d.map and here or nil
	lightTiles(d, lit)
	drawFloors(d)
	local n = 0
	for _, at in ipairs(d.entrances) do
		if at[3] == level then
			n = n + 1
			setPin(n, at, "icon-gate", "success", L["Entrance"])
		end
	end
	local boss = {}
	for _, b in ipairs(ns.Dungeons.Bosses(cur)) do
		if b.npc then boss[b.npc] = b end
		local at = spotOf(d, b)
		if at and at[3] == level then
			n = n + 1
			local down = isDown(cur, b)
			setPin(n, at, down and "check" or "icon-kill", down and "success" or "danger", b.name, down,
				{ b.level and format(L["Level %s"], tostring(b.level)) or nil, down and L["Defeated"] or nil })
		end
	end
	rest(F.pins, n + 1)
	spaceLabels(n)
	for i, a in ipairs(d.blanks) do
		local b = blank(i)
		b:ClearAllPoints()
		-- As large as its text, at the lower left of the part it stands for.
		b:SetPoint("BOTTOMLEFT", F.Plan, "TOPLEFT", a[1] * k, -(a[2] + a[4]) * k)
		-- The last stretch leads into it.
		local inIt = lit == #d.stretches
		if inIt then b.Edge:SetColorTexture(Theme.Color("accent")) else b.Edge:SetColorTexture(0.25, 0.27, 0.34, 1) end
		b.Title:SetText(L[a.text])
		local lines = {}
		for _, npc in ipairs(a.npcs) do
			local who = boss[npc]
			if who then
				local down = isDown(cur, who)
				lines[#lines + 1] = "|c" .. Theme.Hex(down and "success" or "textDim") .. who.name .. (down and " \194\183 " .. L["Defeated"] or "") .. "|r"
			end
		end
		b.Text:SetText(table.concat(lines, "\n"))
		b:SetHeight(20 + (b.Title:GetStringHeight() or 14) + 4 + (b.Text:GetStringHeight() or 14 * #lines))
		b:Show()
	end
	rest(F.blanks, #d.blanks + 1)
	drawPeople()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function build()
	F = ns.Maps.CompactFrame("AzerothRouteDungeonMap", "dungeons.mapPos", "CENTER", 0, 40)
	F:SetFrameStrata("HIGH")
	F:SetSize(VIEW_W + PAD * 2, VIEW_H + HEAD_H + FOOT_H)
	-- Its own solid ground: the light skin lets the world through, which a map cannot use.
	F.Ground = F:CreateTexture(nil, "BACKGROUND", nil, 7)
	F.Ground:SetPoint("TOPLEFT", F, "TOPLEFT", 3, -3)
	F.Ground:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -3, 3)
	F.Ground:SetColorTexture(0.09, 0.09, 0.12, 1)
	F.Title = W.Text(F, "label", "text")
	F.Title:SetPoint("TOPLEFT", F, "TOPLEFT", PAD + 2, -10)
	F.Close = W.IconButton(F, "close", 22, L["Close"], function() F:Hide() end, 11)
	F.Close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -7, -6)

	F.View = CreateFrame("Frame", nil, F)
	F.View:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -HEAD_H)
	F.View:SetSize(VIEW_W, VIEW_H)
	F.View:SetClipsChildren(true)
	F.View.Ground = F.View:CreateTexture(nil, "BACKGROUND")
	F.View.Ground:SetAllPoints(F.View)
	F.View.Ground:SetColorTexture(0.03, 0.03, 0.045, 1)
	F.Plan = CreateFrame("Frame", nil, F.View)

	F.View:EnableMouse(true)
	F.View:EnableMouseWheel(true)
	F.View:SetScript("OnMouseWheel", function(_, delta)
		local x, y = pointer()
		DM.Zoom(delta > 0 and STEP or 1 / STEP, x - (F.View:GetLeft() or 0), (F.View:GetTop() or 0) - y)
	end)
	local drag
	F.View:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" then return end
		local x, y = pointer()
		drag = { x = x, y = y, cx = cx, cy = cy }
	end)
	local function drop() drag = nil end
	F.View:SetScript("OnMouseUp", drop)
	F.View:SetScript("OnHide", drop)

	-- Zoom, over the plan's bottom right corner.
	F.Tools = CreateFrame("Frame", nil, F.View)
	F.Tools:SetFrameLevel(F.View:GetFrameLevel() + 20)
	F.Tools:SetSize(158, 30)
	F.Tools:SetPoint("BOTTOMRIGHT", F.View, "BOTTOMRIGHT", -8, 8)
	F.Tools:EnableMouse(true)
	F.Tools.Fill = F.Tools:CreateTexture(nil, "BACKGROUND")
	F.Tools.Fill:SetAllPoints(F.Tools)
	F.Tools.Fill:SetColorTexture(0.12, 0.12, 0.16, 1)
	F.Out = W.IconButton(F.Tools, "white", 26, L["Zoom out"], function() DM.Zoom(1 / STEP) end, 12)
	F.Out.Icon:SetSize(11, 2)
	F.Out:SetPoint("LEFT", F.Tools, "LEFT", 2, 0)
	F.Percent = W.Text(F.Tools, "small", "text")
	F.Percent:SetPoint("LEFT", F.Out, "RIGHT", 0, 0)
	F.Percent:SetWidth(46)
	F.Percent:SetJustifyH("CENTER")
	F.In = W.IconButton(F.Tools, "plus", 26, L["Zoom in"], function() DM.Zoom(STEP) end, 12)
	F.In:SetPoint("LEFT", F.Percent, "RIGHT", 0, 0)
	F.FitBtn = W.IconButton(F.Tools, "reset", 26, L["Show the whole plan"], DM.Fit, 13)
	F.FitBtn:SetPoint("LEFT", F.In, "RIGHT", 0, 0)
	F.Center = W.IconButton(F.Tools, "icon-user", 26, L["Center on me"], DM.Me, 14)
	F.Center:SetPoint("LEFT", F.FitBtn, "RIGHT", 0, 0)

	F.Levels = CreateFrame("Frame", nil, F.View)
	F.Levels:SetFrameLevel(F.View:GetFrameLevel() + 20)
	F.Levels:SetWidth(34)
	F.Levels:SetPoint("BOTTOMRIGHT", F.Tools, "TOPRIGHT", 0, 6)
	F.Levels:EnableMouse(true)
	F.Levels.Fill = F.Levels:CreateTexture(nil, "BACKGROUND")
	F.Levels.Fill:SetAllPoints(F.Levels)
	F.Levels.Fill:SetColorTexture(0.12, 0.12, 0.16, 1)

	F.Hint = W.Text(F, "small", "textMuted")
	F.Hint:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -PAD - 2, 10)
	F.Hint:SetText(L["Wheel: zoom. Drag: move the plan."])
	F.Note = W.Text(F, "small", "textDim")
	F.Note:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", PAD + 2, 10)
	F.Note:SetPoint("RIGHT", F.Hint, "LEFT", -12, 0)
	F.tiles, F.pins, F.blanks, F.people, F.floors = {}, {}, {}, {}, {}

	local wait = 0
	F:SetScript("OnUpdate", function(_, elapsed)
		if drag then
			if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
				drop()
			else
				local x, y = pointer()
				local k = scale()
				if x ~= drag.x or y ~= drag.y then
					moved = true
					cx, cy = drag.cx - (x - drag.x) / k, drag.cy + (y - drag.y) / k
					layout()
				end
			end
		end
		-- Exact spots, should the client give them.
		wait = wait - (elapsed or 0)
		if wait > 0 then return end
		wait = 0.25
		drawPeople()
	end)
	ns.CloseOnEscape("AzerothRouteDungeonMap")
end

function DM.Open(key)
	local d = floors(key)
	if not d then return false end
	if not F then build() end
	if cur ~= key then
		zoom, moved = 1, false
		cx, cy = d.width / 2, d.height / 2
		level = d.entrances[1] and d.entrances[1][3] or 1
	end
	cur = key
	local at = select(2, UI.DungeonPanel.Locate()) == d.map and here
	if at and not moved then level = d.stretches[at][3] end
	local info = ns.Dungeons.Get(key)
	F.Title:SetText(info and info.name or "")
	drawTiles(d)
	F:Show()
	layout()
	readPlace()
	if here then send("?") end
	return true
end

function DM.Toggle(key)
	if F and F:IsShown() and (key == nil or key == cur) then return F:Hide() end
	if not DM.Open(key or UI.DungeonPanel.Locate()) then
		ns.Print(L["There is no floor plan for this place yet."])
	end
end

ns.RegisterEvent("CHAT_MSG_ADDON", hear)
for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do ns.RegisterEvent(event, readPlace) end
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(_, login, reload)
	local run = ns.CharState().dungeonRun
	-- In by the portal, else where the reload left off.
	keepRoom((login or reload) and type(run) == "table" and run.room or nil)
	readPlace()
	if here then
		send("?")
		tell()
	end
end)
ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
	local here_ = {}
	for _, u in ipairs(groupUnits()) do
		local name = ns.Compat.UnitFullName(u)
		if name then here_[name] = others[name] end
	end
	others = here_
	tell()
	DM.Refresh()
end)
ns.On("SETTING_CHANGED", function(path)
	if F and path == "dungeons.mapPos" then F.Place() end
end)

ns.RegisterCommand("dungeonmap", function() DM.Toggle() end, L["Show or hide the dungeon's floor plan"])
