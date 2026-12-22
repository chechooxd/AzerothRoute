-- The dungeon panel: inside a dungeon or raid the Codex knows, a small movable
-- panel with its bosses in kill order (which ones are down, a mark on those
-- that drop an upgrade for you) and your quests there with their progress.
-- The guide window hides inside instances (ui.instance), so this is what the
-- addon has to say there; it follows neither that hide nor the guide's.
--
-- A boss is down when the client ends its encounter (ENCOUNTER_END, BOSS_KILL),
-- when you target or point at its corpse (rares have no encounter), when a
-- raid lockout says so, or when its row is clicked (a click takes it back).
-- What is down belongs to the run (Maps.GetInstanceStatus().run): a new copy
-- of the instance starts clean; a corpse run or a reload does not. Without the
-- instance tracker, a run ends an hour after its last sight.
-- Kept in CharState().dungeonRun = { map, run, seen, down = { [mark] = bool } }.
--
--   UI.DungeonPanel.Locate() -> key, map | nil   -- the dungeon the player is in
--   UI.DungeonPanel.Model(key) -> { name, bosses = { { boss, down, upgrades } }, down, total, quests, inside }
--       quests: yours in the log for this dungeon, { quest, ready, failed, lines = { { text, done } } };
--       inside: quests that start in here and you may take, { quest, ... }
--   UI.DungeonPanel.IsDown(key, boss)   -- in the run the player is in
--   UI.DungeonPanel.Sync() / .Toggle() / .Frame()
--   UI.DungeonPanel.NewPanel(parent), .Fill(panel, model)   -- a sandbox one for the settings' preview
-- Settings: dungeons.panel, dungeons.panelPos, trackers.dungeon.* (UI/Trackers.lua).
-- /ar bosses shows or hides it.

local ADDON, ns = ...
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local L = ns.L
local type, ipairs, pairs, tostring, format, floor, max, min = type, ipairs, pairs, tostring, string.format, math.floor, math.max, math.min

local DP = {}
UI.DungeonPanel = DP

ns.RegisterDefaults("dungeons", { panel = true })

local WIDTH, PAD, HEAD_H, ROW_H = 230, 10, 28, 18
local MAX_BOSSES = 12 -- rows; a longer list (Blackrock Depths) starts at the first boss still up
local HOUR = 3600

local F
local cur, curMap     -- the dungeon the player is in
local closed          -- its key, once the player closed the panel in there
local retry = false   -- its data could not load yet (combat)
local upgrades = {}   -- boss -> list, for the dungeon and gear it was read with
local upgradesFor

local function readable(v) return ns.Compat.Readable(v) end

---------------------------------------------------------------------------
-- The run and what is down
---------------------------------------------------------------------------

-- The key a boss's mark is kept under: bosses of one encounter share it.
local function markOf(b)
	if b.encounter then return "e" .. b.encounter end
	if b.npc then return "n" .. b.npc end
	if b.object then return "o" .. b.object end
	return "b" .. tostring(b.order or b.name)
end

local function runState()
	if not curMap then return nil end
	local state = ns.CharState()
	local s, now = state.dungeonRun, ns.Compat.Now()
	local M = ns.Maps
	local run = M and M.GetInstanceStatus and M.GetInstanceStatus().run
	local id = run and run.id == curMap and run.entered or nil
	local same = type(s) == "table" and s.map == curMap and type(s.down) == "table"
	if same then
		if id and s.run then same = id == s.run else same = now - (s.seen or 0) <= HOUR end
	end
	if not same then
		s = { map = curMap, down = {} }
		state.dungeonRun = s
	end
	s.run, s.seen = id or s.run, now
	return s
end

local function bosses() return cur and ns.Dungeons.Bosses(cur) or {} end

-- Sets boss b's mark; true when that changed it.
local function setDown(b, on)
	local s = runState()
	if not s then return false end
	local k = markOf(b)
	if (s.down[k] and true or false) == on then return false end
	s.down[k] = on or nil
	return true
end

function DP.IsDown(key, b)
	local s = key == cur and runState()
	return s and s.down[markOf(b)] and true or false
end

local function markWhere(field, value)
	if value == nil then return end
	local changed = false
	for _, b in ipairs(bosses()) do
		if b[field] == value and setDown(b, true) then changed = true end
	end
	if changed then DP.Sync() end
end

---------------------------------------------------------------------------
-- What the panel shows
---------------------------------------------------------------------------

function DP.Locate()
	local C, D = ns.Compat, ns.Dungeons
	local inside, kind = C.IsInInstance()
	if not inside or (kind ~= "party" and kind ~= "raid") then return nil end
	local map = C.GetInstanceMapID()
	if not (map and D and D.ForMap) then return nil end
	local key = D.ForMap(map)
	return key, key and map
end

local function readUpgrades(key)
	if upgradesFor == key then return end
	local U = ns.DungeonUpgrades
	upgrades = {}
	if not (U and U.OfBoss) then return end
	local d, all = ns.Dungeons.Get(key), true
	for _, b in ipairs(ns.Dungeons.Bosses(key)) do
		local list, why = U.OfBoss(b, d)
		if why then all = false end
		if list and #list > 0 then upgrades[b] = list end
	end
	if all then upgradesFor = key end
end

local function questLines(q)
	local out = {}
	for _, o in ipairs(ns.Compat.GetQuestObjectives(q.id) or {}) do
		local text = readable(o.text)
		if type(text) == "string" and text ~= "" then out[#out + 1] = { text = text, done = o.finished } end
	end
	return out
end

-- Whether quest q starts in here and this character may take it now.
local function startsHere(q, level)
	local C, D = ns.Compat, ns.Dungeons
	if not (q.start and q.start.inside) or C.IsQuestCompleted(q.id) or (q.minLevel or 0) > level then return false end
	local _, why = D.QuestFor(q)
	if why then return false end
	for _, id in ipairs(q.chain or {}) do
		if not C.IsQuestCompleted(id) then return false end
	end
	return true
end

function DP.Model(key)
	local C, D = ns.Compat, ns.Dungeons
	local d = D.Get(key)
	if not d then return nil end
	local s = runState()
	local m = { name = d.name, bosses = {}, down = 0, total = 0, quests = {}, inside = {} }
	readUpgrades(key)
	for _, b in ipairs(D.Bosses(key)) do
		local down = s and s.down[markOf(b)] and true or false
		m.bosses[#m.bosses + 1] = { boss = b, down = down, upgrades = upgrades[b] }
		-- Rares, events and optional ones do not count: a run may never see them.
		if not b.role then
			m.total = m.total + 1
			if down then m.down = m.down + 1 end
		end
	end
	local info = C.GetPlayerInfo and C.GetPlayerInfo() or {}
	local side = info.faction == "Horde" and "H" or info.faction == "Alliance" and "A" or nil
	for _, q in ipairs(D.Quests(key, side)) do
		if C.IsOnQuest(q.id) then
			m.quests[#m.quests + 1] = { quest = q, ready = C.IsQuestReadyForTurnIn(q.id), failed = C.IsQuestFailed(q.id), lines = questLines(q) }
		elseif startsHere(q, info.level or 1) then
			m.inside[#m.inside + 1] = q
		end
	end
	return m
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------

local function itemName(id)
	return ns.Compat.GetItemName(id) or (ns.ItemDB and ns.ItemDB.ItemName and ns.ItemDB.ItemName(id)) or ("#" .. id)
end

local function colored(text, name)
	local r, g, b = Theme.TipColor(name)
	return { text, r, g, b }
end

local ROLE = { rare = L["Rare"], event = L["Event"], optional = L["Optional"] }

local function bossTip(row)
	local e = row.psBoss
	local b, lines = e.boss, {}
	local facts = {}
	if b.level then facts[1] = format(L["Level %s"], tostring(b.level)) end
	if ROLE[b.role] then facts[#facts + 1] = ROLE[b.role] end
	if e.down then facts[#facts + 1] = L["Defeated"] end
	if #facts > 0 then lines[1] = table.concat(facts, " \194\183 ") end
	for _, t in ipairs(b.quests or {}) do
		local q = ns.Dungeons.Quest(cur, t.id)
		if q and ns.Compat.IsOnQuest(t.id) then lines[#lines + 1] = colored(format(L["For your quest: %s"], q.title), "accent") end
	end
	local better = {}
	for _, u in ipairs(e.upgrades or {}) do better[u.id] = u end
	if b.loot and #b.loot > 0 then
		lines[#lines + 1] = L["Drops"] .. ":"
		for _, id in ipairs(b.loot) do
			local u = better[id]
			if u then
				lines[#lines + 1] = { left = "|c" .. Theme.Hex("item") .. itemName(id) .. "|r", right = u.pct and format("+%d%%", floor(u.pct + 0.5)) or L["Upgrade here"] }
			else
				lines[#lines + 1] = "  " .. itemName(id)
			end
		end
	end
	lines[#lines + 1] = colored(e.down and L["Click to mark it as not defeated."] or L["Click to mark it as defeated."], "textMuted")
	W.Tooltip(row, "ANCHOR_RIGHT", b.name or "", lines)
end

local function questTip(row)
	local lines = {}
	if row.psInside then
		for _, q in ipairs(row.psInside) do
			lines[#lines + 1] = q.start.name and { left = q.title, right = q.start.name } or q.title
		end
		W.Tooltip(row, "ANCHOR_RIGHT", row.Text:GetText() or "", lines)
		return
	end
	local q = row.psQuest.quest
	for _, o in ipairs(row.psQuest.lines) do lines[#lines + 1] = colored(o.text, o.done and "success" or "textDim") end
	if q.finish and q.finish.name then lines[#lines + 1] = format(L["Turn in to %s"], q.finish.name) end
	W.Tooltip(row, "ANCHOR_RIGHT", q.title or "", lines)
end

local function row(p, i)
	local r = p.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, p)
	W.Hover(r, 0.5)
	r.Icon = W.Tex(r, "ARTWORK", "circle", "textMuted")
	r.Icon:SetSize(12, 12)
	r.Icon:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -3)
	r.Right = W.Text(r, "small", "textMuted")
	r.Right:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, -3)
	r.Right:SetJustifyH("RIGHT")
	r.Text = W.Text(r, "small", "text")
	r.Text:SetPoint("TOPLEFT", r, "TOPLEFT", 18, -3)
	r.Text:SetPoint("RIGHT", r.Right, "LEFT", -6, 0)
	if UI.Trackers then UI.Trackers.AddText(p, {}, { r.Text, r.Right }) end
	if not p.psSandbox then
		r:SetScript("OnClick", function(self)
			if self.psBoss and setDown(self.psBoss.boss, not self.psBoss.down) then
				DP.Sync()
				if self.psBoss and self:IsShown() then bossTip(self) end
			end
		end)
		r:SetScript("OnEnter", function(self)
			if self.psBoss then bossTip(self) elseif self.psQuest or self.psInside then questTip(self) end
		end)
		r:SetScript("OnLeave", function(self) W.HideTooltip(self) end)
	end
	p.rows[i] = r
	return r
end

local function dress(p, sandbox)
	p.psSandbox = sandbox or nil
	p:SetWidth(WIDTH)
	p.Close = W.IconButton(p, "close", 18, L["Hide until the next dungeon"], function()
		if sandbox then return end
		closed = cur
		DP.Sync()
	end, 10)
	p.Close:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, -5)
	p.Page = W.IconButton(p, "icon-dungeon", 18, L["Open its page: quests, bosses and loot"], function()
		if not sandbox and cur then ns.Dungeons.Open(cur) end
	end, 12)
	p.Page:SetPoint("RIGHT", p.Close, "LEFT", -2, 0)
	p.Count = W.Text(p, "small", "textMuted")
	p.Plan = W.IconButton(p, "icon-explore", 18, L["Floor plan"], function()
		if not sandbox and cur then UI.DungeonMap.Toggle(cur) end
	end, 12)
	p.Plan:SetPoint("RIGHT", p.Page, "LEFT", -2, 0)
	p.Plan:Hide()
	p.Title = W.Text(p, "label", "text")
	p.Title:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -8)
	p.Title:SetPoint("RIGHT", p.Count, "LEFT", -6, 0)
	p.rows = {}
	if UI.Trackers then
		UI.Trackers.Attach("dungeon", p, { titles = { p.Title }, bodies = { p.Count }, sandbox = sandbox,
			refresh = not sandbox and function() DP.Sync() end or nil,
			relayout = function(self) if self.psModel then DP.Fill(self, self.psModel) end end })
	end
	return p
end

function DP.NewPanel(parent)
	local p = CreateFrame("Frame", nil, parent)
	p.psLight = true
	Theme.Skin(p, "window")
	return dress(p, true)
end

-- The bosses that get a row: all, or MAX_BOSSES from the first still up.
local function shownBosses(list)
	if #list <= MAX_BOSSES then return 1, #list end
	local first = 1
	for i, e in ipairs(list) do
		if not e.down then first = i break end
	end
	first = max(1, min(first, #list - MAX_BOSSES + 1))
	return first, first + MAX_BOSSES - 1
end

function DP.Fill(p, m)
	p.psModel = m
	local k = max(1, p.psTextK or 1)
	local rowH = floor(ROW_H * k + 0.5)
	local n, y = 0, floor(HEAD_H * k + 0.5)
	local function add(icon, color, text, textColor, right, rightColor)
		n = n + 1
		local r = row(p, n)
		r.psBoss, r.psQuest, r.psInside = nil, nil, nil
		r.Icon:SetShown(icon ~= nil)
		if icon then
			r.Icon:SetTexture(Theme.Media(icon))
			W.Color(r.Icon, color)
		end
		r.Text:SetText(text or "")
		W.Color(r.Text, textColor)
		r.Right:SetText(right or "")
		W.Color(r.Right, rightColor or "textMuted")
		r:SetHeight(rowH)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, -y)
		r:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
		r:Show()
		y = y + rowH
		return r
	end
	p.Title:SetText(m.name or "")
	local plan = not p.psSandbox and UI.DungeonMap and UI.DungeonMap.Has(cur) or false
	p.Plan:SetShown(plan)
	p.Count:ClearAllPoints()
	p.Count:SetPoint("RIGHT", plan and p.Plan or p.Page, "LEFT", -4, 0)
	p.Count:SetText(m.total > 0 and (m.down .. "/" .. m.total) or "")
	local first, last = shownBosses(m.bosses)
	for i = first, last do
		local e = m.bosses[i]
		local better = not e.down and e.upgrades and #e.upgrades > 0
		add(e.down and "check" or "icon-kill", e.down and "success" or (e.boss.role and "textMuted" or "accent"), e.boss.name or L["Boss"],
			e.down and "textMuted" or "text", better and L["Upgrade here"] or (ROLE[e.boss.role] or ""), better and "success" or "textMuted").psBoss = e
	end
	local rest = #m.bosses - (last - first + 1)
	if rest > 0 then add(nil, nil, format(L["%d more on its page"], rest), "textMuted") end
	if #m.quests + #m.inside > 0 and n > 0 then y = y + 6 end
	for _, e in ipairs(m.quests) do
		local done = 0
		for _, o in ipairs(e.lines) do if o.done then done = done + 1 end end
		local right, color = #e.lines > 0 and (done .. "/" .. #e.lines) or "", "textMuted"
		if e.failed then right, color = L["Failed"], "danger" elseif e.ready then right, color = L["Done"], "success" end
		add(e.ready and "icon-turnin" or "icon-note", e.ready and "success" or "accent", e.quest.title, "text", right, color).psQuest = e
		-- What is left of it, with its counts.
		if not (e.ready or e.failed) then
			for _, o in ipairs(e.lines) do
				if not o.done then add(nil, nil, o.text, "textDim").psQuest = e end
			end
		end
	end
	if #m.inside > 0 then
		add("icon-accept", "accent", #m.inside == 1 and L["1 quest to pick up inside"] or format(L["%d quests to pick up inside"], #m.inside), "text").psInside = m.inside
	end
	for i = n + 1, #p.rows do p.rows[i]:Hide() end
	p:SetHeight(floor(y + PAD - 2 + 0.5))
end

---------------------------------------------------------------------------
-- When it shows
---------------------------------------------------------------------------

local function wanted()
	if not cur or closed == cur or not ns.Get("dungeons.panel") or ns.Hidden() or ns.PauseHides("window") then return false end
	return not UI.Trackers or UI.Trackers.Allowed("dungeon") ~= false
end

function DP.Sync()
	if UI.DungeonMap then UI.DungeonMap.Refresh() end
	local m = wanted() and DP.Model(cur)
	if not m or #m.bosses + #m.quests + #m.inside == 0 then
		if F then F:Hide() end
		return
	end
	if not F then F = dress(ns.Maps.CompactFrame("AzerothRouteDungeonPanel", "dungeons.panelPos", "TOPRIGHT", -220, -270)) end
	DP.Fill(F, m)
	F:Show()
end

function DP.Frame() return F end

-- Where the player is, read again (every way in or out passes a loading screen).
local function locate()
	local key, map = DP.Locate()
	retry = not key and ns.Compat.IsInInstance() and ns.Compat.InCombat() or false
	if key ~= cur then closed = nil end
	cur, curMap = key, map
	if key and ns.Maps.Client.RequestRaidInfo then ns.Maps.Client.RequestRaidInfo() end
	DP.Sync()
end

function DP.Toggle()
	if F and F:IsShown() then
		closed = cur
		return DP.Sync()
	end
	closed = nil
	if not ns.Get("dungeons.panel") then ns.Set("dungeons.panel", true) end
	locate()
	if not (F and F:IsShown()) then ns.Print(L["The dungeon panel shows inside the dungeons and raids AzerothRoute knows."]) end
end

-- One repaint for a burst of events, on the next frame.
local queued, queuedLocate
local function soon(again)
	queuedLocate = queuedLocate or again
	if queued then return end
	queued = true
	C_Timer.After(0, ns.Safe(function()
		local where = queuedLocate
		queued, queuedLocate = nil, nil
		if where then locate() elseif cur then DP.Sync() end
	end))
end
local function moved() soon(true) end
local function changed() if cur then soon() end end

local function corpse(unit)
	if not cur or not UnitIsDead or not readable(UnitIsDead(unit)) then return end
	markWhere("npc", ns.Compat.GetNpcID(unit))
end

-- The saved lockout of this copy: a raid gone back to another day.
local function readLockout()
	if not (cur and GetNumSavedInstances and GetSavedInstanceInfo and GetSavedInstanceEncounterInfo) then return end
	local hit = false
	for i = 1, readable(GetNumSavedInstances()) or 0 do
		local _, _, _, _, locked, _, _, _, _, _, total, _, _, map = GetSavedInstanceInfo(i)
		if locked and map == curMap then
			for e = 1, total or 0 do
				local name, _, killed = GetSavedInstanceEncounterInfo(i, e)
				if killed and type(name) == "string" then
					for _, b in ipairs(bosses()) do
						if b.name == name and setDown(b, true) then hit = true end
					end
				end
			end
		end
	end
	if hit then DP.Sync() end
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", moved)
ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", moved)
ns.RegisterEvent("ENCOUNTER_END", function(_, id, _, _, _, success)
	if cur and readable(success) == 1 then markWhere("encounter", readable(id)) end
end)
ns.RegisterEvent("BOSS_KILL", function(_, id) if cur then markWhere("encounter", readable(id)) end end)
ns.RegisterEvent("PLAYER_TARGET_CHANGED", function() corpse("target") end)
ns.RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() corpse("mouseover") end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	corpse("target")
	if retry then moved() end
end)
ns.RegisterEvent("UPDATE_INSTANCE_INFO", readLockout)
ns.RegisterEvent("QUEST_LOG_UPDATE", changed)
ns.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
	upgradesFor = nil
	changed()
end)
ns.On("AZEROTHROUTE_HIDDEN", changed)
ns.On("AZEROTHROUTE_PAUSED", changed)
ns.On("SETTING_CHANGED", function(path)
	if path == "dungeons.panelPos" then
		if F then F.Place() end
	elseif path == "" or path == "dungeons" or path == "dungeons.panel" or path == "dungeons.enabled" then
		moved()
	elseif type(path) == "string" and path:sub(1, 5) == "gear." then
		upgradesFor = nil
		changed()
	end
end)
ns.OnLogin(moved)

ns.RegisterCommand("bosses", DP.Toggle, L["Show or hide the dungeon panel"])
