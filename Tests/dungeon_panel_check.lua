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
assert(f and f:IsShown() and f:GetWidth() <= 720, "the plan opens")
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
assert(math.abs(x - d.entrance[1]) < 0.2 and math.abs(y - d.entrance[2]) < 0.2, "a world position lands where the tool put it")
assert(not f.You:IsShown(), "no position, no dot")
C.GetPlayerUnitPosition = function() return -16.4, -383.1, nil, 36 end
DM.Refresh()
assert(f.You:IsShown(), "you, where the client gives a position")
DP.Frame().Plan:Click()
assert(not f:IsShown(), "a second click closes it")
map = 230
fire("PLAYER_ENTERING_WORLD", false, false)
assert(not DP.Frame().Plan:IsShown(), "no button where there is no plan")
assert(not DM.Open("blackrock-depths"), "and nothing opens")
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("dungeon panel: checked")
