-- The dungeon panel (UI/DungeonPanel.lua): bosses in order with what is down, your quests with their progress,
-- what a run keeps and when it starts clean. Run with luajit Tests/dungeon_panel_check.lua.
local mock = require("Tests.mock_wow")
mock.player.locale, mock.player.class, mock.player.faction, mock.player.level = "enUS", "WARRIOR", "Alliance", 20
local ns = dofile("Tests/lib_load.lua")(mock)
_G.AzerothRoute = _G.AzerothRoute or ns
_G.AzerothRoute.Dungeons = ns.Dungeons
assert(loadfile("addon/AzerothRoute_Codex/Dungeons1.lua"))("AzerothRoute_Codex", {})
local DP, C, D, Maps = ns.UI.DungeonPanel, ns.Compat, ns.Dungeons, ns.Maps

local map, kind = 36, "party"
local now, run, onQuest, ready, done = 100000, nil, {}, {}, {}
C.Now = function() return now end
C.IsInInstance = function() if map then return true, kind end return false end
C.GetInstanceMapID = function() return map end
C.GetPlayerInfo = function() return { faction = "Alliance", level = 20, class = "WARRIOR", race = "Human" } end
C.IsOnQuest = function(q) return onQuest[q] == true end
C.IsQuestReadyForTurnIn = function(q) return ready[q] == true end
C.IsQuestCompleted = function(q) return done[q] == true end
C.IsQuestFailed = function() return false end
C.GetQuestObjectives = function(q) if q == 214 then return { { text = "Red Silk Bandana: 4/10", finished = ready[q] == true } } end end
Maps.GetInstanceStatus = function() return { run = run } end
C.GetItemName = function(id) return "Item " .. id end

local function fire(...) mock:Fire(...) mock:RunTimers(3) end
local function text()
	local out = {}
	for _, r in ipairs(DP.Frame().rows) do if r:IsShown() then out[#out + 1] = r.Text:GetText() .. "|" .. (r.Right:GetText() or "") end end
	return out
end
local function count() return DP.Frame().Count:GetText() end

run = { id = 36, entered = 1 }
onQuest[214] = true
fire("PLAYER_ENTERING_WORLD", true, false)
assert(DP.Frame() and DP.Frame():IsShown(), "the panel opens by itself inside a dungeon")
assert(DP.Frame().Title:GetText() == D.Get("deadmines").name, "it is titled with the dungeon")
local list = D.Bosses("deadmines")
local rows = text()
for i, b in ipairs(list) do assert(rows[i]:find(b.name, 1, true) == 1, "boss " .. i .. " in kill order: " .. rows[i]) end
assert(count():match("^0/%d+$"), "no boss is down on the way in: " .. count())
local joined = table.concat(rows, "\n")
assert(joined:find("Red Silk Bandanas|0/1", 1, true) and joined:find("Red Silk Bandana: 4/10", 1, true), "your quest and what is left of it: " .. joined)

-- Down: by its encounter's end, only on a win; by its corpse.
fire("ENCOUNTER_END", list[1].encounter, list[1].name, 1, 5, 0)
assert(count():match("^0/"), "a wipe leaves the boss up")
fire("ENCOUNTER_END", list[1].encounter, list[1].name, 1, 5, 1)
assert(count():match("^1/"), "a won encounter marks it: " .. count())
fire("BOSS_KILL", list[1].encounter, list[1].name)
assert(count():match("^1/"), "the same boss counts once")
local dead = false
_G.UnitIsDead = function() return dead end
C.GetNpcID = function() return list[2].npc end
fire("PLAYER_TARGET_CHANGED")
assert(count():match("^1/"), "a living target marks nothing")
dead = true
fire("PLAYER_TARGET_CHANGED")
assert(count():match("^2/"), "a corpse marks its boss: " .. count())
dead = false
-- By hand, and back.
local r = DP.Frame().rows[3]
r:Click()
assert(count():match("^3/"), "a click marks a boss")
r:GetScript("OnEnter")(r)
r:Click()
assert(count():match("^2/"), "a second click takes it back")

-- A quest done.
ready[214] = true
fire("QUEST_LOG_UPDATE")
assert(table.concat(text(), "\n"):find("Red Silk Bandanas|Done", 1, true), "a finished quest says so")

-- Out: gone. A corpse run (the same run) keeps the marks, a new copy starts clean.
map = nil
fire("PLAYER_ENTERING_WORLD", false, false)
assert(not DP.Frame():IsShown(), "outside, the panel is gone")
map = 36
fire("PLAYER_ENTERING_WORLD", false, false)
assert(count():match("^2/"), "back into the same run, the bosses stay down: " .. count())
run = { id = 36, entered = 5000 }
fire("PLAYER_ENTERING_WORLD", false, false)
assert(count():match("^0/"), "a new copy of the dungeon starts clean: " .. count())

-- Without the instance tracker, an hour away is another run.
run = nil
fire("ENCOUNTER_END", list[1].encounter, list[1].name, 1, 5, 1)
now = now + 1800
fire("QUEST_LOG_UPDATE")
assert(count():match("^1/"), "half an hour is the same run")
now = now + 3700
fire("QUEST_LOG_UPDATE")
assert(count():match("^0/"), "over an hour unseen is another run")

-- Closed for this dungeon; back in the next one; off with its setting; a longer list is cut.
DP.Frame().Close:Click()
assert(not DP.Frame():IsShown(), "the cross hides it")
fire("QUEST_LOG_UPDATE")
assert(not DP.Frame():IsShown(), "and it stays hidden in there")
map = 230
fire("PLAYER_ENTERING_WORLD", false, false)
assert(DP.Frame():IsShown(), "the next dungeon opens it again")
local n = #D.Bosses("blackrock-depths")
assert(n > 12 and table.concat(text(), "\n"):find((n - 12) .. " more on its page", 1, true), "a long list says how many more")
ns.Set("dungeons.panel", false)
mock:RunTimers(3)
assert(not DP.Frame():IsShown(), "its setting turns it off")
ns.Set("dungeons.panel", true)
mock:RunTimers(3)
kind = "pvp"
fire("PLAYER_ENTERING_WORLD", false, false)
assert(not DP.Frame():IsShown(), "no panel in a battleground")

-- Every dungeon and raid of the data paints.
kind = "party"
for _, d in ipairs(D.List()) do
	map, onQuest = d.map, setmetatable({}, { __index = function() return true end })
	C.IsOnQuest = function() return true end
	fire("PLAYER_ENTERING_WORLD", false, false)
	if DP.Frame():IsShown() then
		for _, row in ipairs(DP.Frame().rows) do
			if row:IsShown() then row:GetScript("OnEnter")(row) end
		end
	end
end
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
-- The floor plan (UI/DungeonMap.lua, Dungeons/Floors.lua): from the panel, with the run's bosses on it.
local DM = ns.UI.DungeonMap
C.IsOnQuest = function() return false end
C.IsInInstance = function() return map ~= nil, kind end
map, run, now = 36, { id = 36, entered = 9000 }, now + 9000
fire("PLAYER_ENTERING_WORLD", false, false)
assert(DP.Frame().Plan:IsShown(), "the panel offers the plan of a dungeon that has one")
DP.Frame().Plan:Click()
local f, d = DM.Frame(), ns.DungeonFloors.deadmines
assert(f and f:IsShown(), "the plan opens")
for i, t in ipairs(d.tiles) do
	assert(f.tiles[i]:IsShown() and f.tiles[i]:GetTexture() == t[1], "picture " .. i)
	assert(t[2] > -10 and t[3] > -10 and t[2] < d.width and t[3] < d.height, "picture " .. i .. " is on the plan")
end
local function pinOf(npc)
	for _, b in ipairs(D.Bosses("deadmines")) do
		if b.npc == npc then for _, p in ipairs(f.pins) do if p:IsShown() and p.psTitle == b.name then return p, b end end end
	end
end
for npc in pairs(d.bosses) do assert(pinOf(npc), "boss " .. npc .. " is on the plan") end
for _, a in ipairs(d.blanks) do for _, npc in ipairs(a.npcs) do
	local known = false
	for _, b in ipairs(D.Bosses("deadmines")) do known = known or b.npc == npc end
	assert(known, "boss " .. npc .. " of a blank part is one of the dungeon's")
end end
local _, rhahk = pinOf(644)
assert(not DP.IsDown("deadmines", rhahk), "up on the way in")
C.GetNpcID, dead = function() return 644 end, true
fire("PLAYER_TARGET_CHANGED")
assert(DP.IsDown("deadmines", rhahk) and table.concat(pinOf(644).psLines, " "):find("Defeated", 1, true), "a boss down is ticked on the plan")
-- World coordinates: the entrance, just inside the portal; you, only where the client says so.
local x, y = DM.Place("deadmines", -16.4, -383.1)
assert(math.abs(x - d.entrances[1][1]) < 0.2 and math.abs(y - d.entrances[1][2]) < 0.2, "a world position lands where the tool put it")
-- Where you are: the stretch the game's zone text names, or the one beside the last named, by its boss.
local sub, sent, roster = nil, {}, {}
C.GetZoneText = function() return "The Deadmines", sub end
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.SendAddonMessage = function(prefix, text, to) if prefix == "AZRMap" then sent[#sent + 1] = to .. " " .. text end return 0 end
local function people()
	local out = {}
	for _, p in ipairs(f.people) do if p:IsShown() then out[#out + 1] = p.Label:GetText() end end
	return table.concat(out, ",")
end
local function lit() local n = {} for i, t in ipairs(d.tiles) do if f.tiles[i]:GetVertexColor() == 1 then n[t[6]] = true end end return n end
local function go(name) sub = name fire("ZONE_CHANGED_INDOORS") return DM.Stretch() end
dead = false
assert(go(nil) == 1 and people() == "You", "in by the portal: the first stretch, with you on it: " .. people())
assert(lit()[1] and not lit()[2], "only that stretch is lit")
assert(go("Sala del M\195\161stil") == 2, "a named room, in any language")
assert(go("") == 1, "out of it with its boss up: back")
go("Mast Room")
C.GetNpcID, dead = function() return 643 end, true
fire("PLAYER_TARGET_CHANGED")
dead = false
assert(go("") == 3 and lit()[3] and not lit()[1], "out of it with its boss down: on")
fire("PLAYER_ENTERING_WORLD", false, true)
assert(DM.Stretch() == 3, "a reload keeps the place")
assert(go("Ironclad Cove") == 6, "the cove is the last")
sub = nil
fire("PLAYER_ENTERING_WORLD", false, false)
assert(go(nil) == 1, "in again by the portal: the first stretch")

-- The group: those who say theirs, and only them.
assert(#sent == 0, "alone, nothing is sent")
_G.IsInGroup = function(kind) return kind == nil and #roster > 0 end
_G.IsInRaid = function() return false end
local full = C.UnitFullName
C.UnitFullName = function(u) if u == "player" then return full(u) end local n = roster[tonumber(u:match("^party(%d)$"))] return n, n end
C.SenderIsMe = function() return false end
C.SenderName = function(s) return s end
roster = { "Ana", "Ben" }
fire("GROUP_ROSTER_UPDATE")
mock:RunTimers(5)
assert(sent[#sent] == "PARTY 1|36|1", "the group hears your stretch: " .. tostring(sent[#sent]))
fire("CHAT_MSG_ADDON", "AZRMap", "1|36|4", "PARTY", "Ana")
fire("CHAT_MSG_ADDON", "AZRMap", "1|36|2", "PARTY", "Stranger")
fire("CHAT_MSG_ADDON", "AZRMap", "1|36|99", "PARTY", "Ben")
assert(people() == "You,Ana", "a member who said so is on the plan; a stranger and a wrong stretch are not: " .. people())
assert(f.Note:GetText():find("Ben", 1, true) and not f.Note:GetText():find("Ana", 1, true), "the rest are named as unknown")
ns.Set("party.share", false)
local before = #sent
fire("GROUP_ROSTER_UPDATE")
mock:RunTimers(5)
assert(#sent == before, "with sharing off nothing is sent")
ns.Set("party.share", true)

-- The mock keeps no anchors or sizes: these frames do, from here.
local at, width = {}
f.Plan.SetSize = function(_, w) width = w end
f.Plan.GetWidth = function() return width end
for _, w in ipairs({ f.Plan, f.people[1] }) do w.SetPoint = function(self, _, _, _, ox, oy) at[self] = { ox, oy } end end

-- An exact spot, should the client give one.
_G.UnitPosition = function() return -16.4, -383.1, 0, 36 end
DM.Fit()
local px, py = at[f.people[1]][1], at[f.people[1]][2]
local k = f.Plan:GetWidth() / d.width
assert(math.abs(px - d.entrances[1][1] * k) < 1 and math.abs(py + d.entrances[1][2] * k) < 1, "drawn where the client says")
_G.UnitPosition = nil

-- Zoom: on the pointer's spot, within its limits; a drag cannot lose the plan; back to all of it.
local w0 = f.Plan:GetWidth()
local function under(vx, vy)
	local ox, oy = at[f.Plan][1], at[f.Plan][2]
	local s = f.Plan:GetWidth() / d.width
	return (vx - ox) / s, (vy + oy) / s
end
DM.Zoom(2)
local ax, ay = under(300, 220)
DM.Zoom(1.25, 300, 220)
local bx, by = under(300, 220)
assert(math.abs(ax - bx) < 0.01 and math.abs(ay - by) < 0.01, "what is under the pointer stays under it")
for _ = 1, 20 do DM.Zoom(1.25, 0, 0) end
assert(math.abs(f.Plan:GetWidth() / w0 - 5) < 0.01 and not f.In:IsEnabled(), "it stops at 500%")
local ex, ey = under(0, 0)
assert(ex >= -20 and ey >= -20, "the plan's edge stays in view")
DM.Fit()
assert(math.abs(f.Plan:GetWidth() - w0) < 0.01 and not f.Out:IsEnabled(), "back to the whole plan")
DM.Me()
assert(f.Plan:GetWidth() > w0 and f.Percent:GetText() == "200%", "on you, closer in")

-- Floors: one at a time with its own bosses, following you by the game's names; one-floor plans have no buttons.
assert(not f.Levels:IsShown(), "the Deadmines have one floor")
roster, map, sub = {}, nil, nil
fire("PLAYER_ENTERING_WORLD", false, false)
assert(DM.Open("sunken-temple"), "Sunken Temple has a plan, from outside too")
local st = ns.DungeonFloors["sunken-temple"]
assert(f.Levels:IsShown() and f.floors[3]:IsShown() and DM.Floor() == st.entrances[1][3], "its floors, from the entrance's")
local function shownBosses()
	local out = {}
	for _, p in ipairs(f.pins) do if p:IsShown() then out[p.psTitle] = true end end
	return out
end
assert(shownBosses()["Entrance"] and shownBosses()["Atal'alarion"] and not shownBosses()["Avatar of Hakkar"], "the lowest floor's own")
f.floors[2]:Click()
assert(DM.Floor() == 2 and shownBosses()["Avatar of Hakkar"] and not shownBosses()["Atal'alarion"] and not shownBosses()["Entrance"], "a click changes floor")
for i, t in ipairs(st.tiles) do
	assert(t[7] >= 1 and t[7] <= 3 and (f.tiles[i]:GetVertexColor() == 1) == (t[7] == 2), "only the floor shown is lit: " .. t[1])
end
-- Every plan: its pictures, spots and stretches are on it, and its bosses are the dungeon's.
for key, plan in pairs(ns.DungeonFloors) do
	assert(D.Get(key) and D.Get(key).map == plan.map, key .. " is a dungeon, by its map")
	local known = {}
	for _, b in ipairs(D.Bosses(key)) do
		if b.npc then known[b.npc] = true end
		if b.encounter then known["e" .. b.encounter] = true end
	end
	local function on(at, what)
		assert(at[1] >= 0 and at[2] >= 0 and at[1] <= plan.width and at[2] <= plan.height, key .. ": " .. what .. " is on the plan")
		assert(at[3] >= 1 and at[3] <= plan.floors, key .. ": " .. what .. " is on a floor")
	end
	for id, at in pairs(plan.bosses) do
		on(at, "boss " .. id)
		assert(known[id], key .. ": boss " .. id .. " is one of its own")
	end
	for i, at in ipairs(plan.entrances) do on(at, "entrance " .. i) end
	for i, at in ipairs(plan.stretches) do on(at, "stretch " .. i) end
	assert(plan.start == nil or plan.stretches[plan.start], key .. ": it starts on a stretch")
	assert(plan.wings == nil or #plan.wings == plan.floors, key .. ": a name for each wing")
	local used = {}
	for _, t in ipairs(plan.tiles) do
		used[t[7]] = true
		assert(t[6] == 0 or plan.stretches[t[6]], key .. ": picture " .. t[1] .. " has a stretch it knows")
		assert(t[8] >= 0 and t[8] <= 3, key .. ": picture " .. t[1] .. " has its turn")
		local part = t[9]
		assert(not part or part[1] >= 0 and part[1] < part[2] and part[2] <= 1 and part[3] >= 0 and part[3] < part[4] and part[4] <= 1
			and math.abs((part[2] - part[1]) * t[5] - (part[4] - part[3]) * t[4]) < 1, key .. ": picture " .. t[1] .. " is cut in proportion")
	end
	for i = 1, plan.floors do assert(used[i], key .. ": floor " .. i .. " has pictures") end
end
map, run = 109, { id = 109, entered = 20000 }
fire("PLAYER_ENTERING_WORLD", false, false)
assert(go("Sala de los Malditos") == 3 and DM.Floor() == 3 and people() == "You", "up to the ring the game names: " .. DM.Floor())
assert(f.floors[3].Dot:IsShown() and not f.floors[1].Dot:IsShown(), "your floor is marked")
assert(go("") == 3, "an unnamed stair says no more than the last room")
f.floors[1]:Click()
assert(DM.Floor() == 1 and people() == "", "looking at another floor, you are not on it")
go("Lair of the Chosen")
assert(DM.Floor() == 1 and f.floors[2].Dot:IsShown(), "it does not pull you back")
DM.Me()
assert(DM.Floor() == 2 and people() == "You", "until you ask for yourself")
-- Wings are places apart: named, none under another, and nobody is anywhere until the game names a room.
map, run = 189, { id = 189, entered = 30000 }
fire("PLAYER_ENTERING_WORLD", false, false)
go("")
assert(DM.Open("scarlet-monastery") and DM.Stretch() == nil and people() == "" and not f.Center:IsShown(), "four ways in: which one is not known")
assert(f.Note:GetText() == ns.L["The game does not say which room you are in."], "and it says so")
assert(f.floors[1].Label:GetText() == ns.L["Graveyard"] and f.floors[4].Label:GetText() == ns.L["Cathedral"], "the wings by name")
f.floors[4]:Click()
for i, t in ipairs(ns.DungeonFloors["scarlet-monastery"].tiles) do
	assert(f.tiles[i]:IsShown() == (t[7] == 4), "only this wing's pictures: " .. t[1])
end
DM.Fit()
go("Athenaeum")
assert(DM.Floor() == 2 and people() == "You", "a named room says which wing")
-- An event of several enemies has its pin by its encounter; two ways in, two pins.
map, run = 230, { id = 230, entered = 40000 }
fire("PLAYER_ENTERING_WORLD", false, false)
DM.Open("blackrock-depths")
DM.SetFloor(2)
assert(shownBosses()["Ring of Law"], "the Ring of Law is on the plan")
assert(DM.Open("gnomeregan"))
local ways = 0
for floor_ = 1, 3 do
	DM.SetFloor(floor_)
	for _, p in ipairs(f.pins) do if p:IsShown() and p.psTitle == "Entrance" then ways = ways + 1 end end
end
assert(ways == 2, "both ways into Gnomeregan: " .. ways)
-- Under the open sky: the terrain's pictures, all lit, with you at the area the game names.
map, run = 309, { id = 309, entered = 50000 }
fire("PLAYER_ENTERING_WORLD", false, false)
assert(DM.Open("zulgurub") and shownBosses()["Entrance"], "Zul'Gurub has a plan")
go("Naze of Shirvallah")
local zg = ns.DungeonFloors.zulgurub
assert(people() == "You" and zg.stretches[DM.Stretch()].names[1] == "Naze of Shirvallah", "at the tiger's place")
for i in ipairs(zg.tiles) do assert(f.tiles[i]:GetVertexColor() == 1, "the ground is not dimmed") end
local zx, zy = DM.Place("zulgurub", -11701, -1999)
assert(math.abs(zx - zg.bosses[14509][1]) < 1 and math.abs(zy - zg.bosses[14509][2]) < 1, "world positions land on it")
-- Names never run into each other, on any plan: the first keeps its place, the rest wait for the pointer.
local hidden = 0
for key, plan in pairs(ns.DungeonFloors) do
	DM.Open(key)
	for n = 1, plan.floors do
		DM.SetFloor(n)
		local k, shown = f.Plan:GetWidth() / plan.width, {}
		for _, p in ipairs(f.pins) do
			if p:IsShown() then
				if p.Label:IsShown() then shown[#shown + 1] = p else hidden = hidden + 1 end
			end
		end
		for i = 1, #shown do
			for j = i + 1, #shown do
				local a, b = shown[i], shown[j]
				assert(math.abs(a.at[1] - b.at[1]) * k >= a.Label:GetStringWidth() or math.abs(a.at[2] - b.at[2]) * k >= 12,
					key .. ": " .. a.psTitle .. " and " .. b.psTitle .. " are both readable")
			end
		end
	end
end
assert(hidden > 0, "some have to wait")
map = 36
fire("PLAYER_ENTERING_WORLD", false, false)
DM.Open("deadmines")
assert(not f.Levels:IsShown() and DM.Floor() == 1, "back to a plan of one floor")
DP.Frame().Plan:Click()
assert(not f:IsShown(), "a second click closes it")
map = 2970
fire("PLAYER_ENTERING_WORLD", false, false)
assert(not DP.Frame().Plan:IsShown(), "no button where there is no plan")
assert(not DM.Open("alcaz-prison"), "and nothing opens")
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("dungeon panel: checked")
