-- The target list names only creatures of the player's zone (QoL/Buttons.lua, TL.inReach).
-- Run with luajit Tests/target_zone_check.lua.
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
local helper = dofile("Tests/lib_load.lua")
local ns = helper(mock)
local Buttons, Q, C = ns.QoL.Buttons, ns.QuestDB, ns.Compat

-- Two zones and a cave of the first, one yard a percent apart per map.
local ORIGIN = { [10] = 0, [11] = 0, [20] = 5000 }
C_Map.GetMapInfo = function(m)
	return ({ [10] = { mapType = 3, parentMapID = 1 }, [11] = { mapType = 5, parentMapID = 10 }, [20] = { mapType = 3, parentMapID = 1 } })[m]
end
C.MapToWorld = function(m, x, y) if ORIGIN[m] then return 1, ORIGIN[m] + x * 20, y * 20 end end
local at, inside = { 10, 50, 50 }, false
C.GetPlayerMapPosition = function() if at then return at[1], at[2], at[3] end end
C.GetPlayerWorldPosition = function() if at then return C.MapToWorld(at[1], at[2], at[3]) end end
C.IsInInstance = function() return inside end

local SPAWNS = {
	[1] = { { 10, 50, 50 } },                  -- by the goal's place
	[2] = { { 10, 95, 95 } },                  -- in the zone, far from that place
	[3] = { { 20, 50, 50 } },                  -- in another zone
	[4] = { { 20, 10, 10 }, { 11, 52, 50 } },  -- in both: a cave of this zone
}
Q.IsLoaded = function() return true end
Q.HasSpawns = function(id) return SPAWNS[id] ~= nil end
Q.EachSpawn = function(id, fn, a, b) for i, s in ipairs(SPAWNS[id] or {}) do fn(a, b, s[1], nil, s[2], s[3], 5, i) end end
Q.GetItemDroppers = function()
	return { { id = 3, name = "Far Boar", chance = 90 }, { id = 1, name = "Near Boar", chance = 50 },
		{ id = 2, name = "Edge Boar", chance = 40 }, { id = 4, name = "Cave Boar", chance = 30 }, { id = 5, name = "Unknown Boar", chance = 5 } }
end

local function names(goal, info)
	local out = {}
	for _, n in ipairs((Buttons.TargetNames({ goals = { goal } }, { goal }, true, false, 8, info))) do out[#out + 1] = n end
	return table.concat(out, ",")
end
local function expect(got, want, what) assert(got == want, what .. ": got [" .. got .. "], want [" .. want .. "]") end

local placed = { status = "active", t = "collect", item = 7, map = 10, x = 50, y = 50 }
expect(names(placed, true), "Near Boar,Cave Boar,Unknown Boar", "a placed goal names the creatures at its place")
expect(names({ status = "active", t = "collect", item = 7 }, true), "Near Boar,Edge Boar,Cave Boar,Unknown Boar", "a goal with no place names the zone's creatures")
expect(names(placed, false), "Far Boar,Near Boar,Edge Boar,Cave Boar,Unknown Boar", "the step key keeps every name")
at = { 20, 50, 50 }
expect(names({ status = "active", t = "kill", npc = 1, target = "Near Boar", map = 10, x = 50, y = 50 }, true), "", "a mob of another zone is not named")
at = { 10, 50, 50 }
expect(names({ status = "active", t = "kill", npc = 3, target = "Far Boar", map = 10, x = 50, y = 50 }, true), "Far Boar", "the guide's own mob at a place here is named, whatever the spawn data says")
inside = true
expect(names({ status = "active", t = "kill", npc = 3, target = "Far Boar" }, true), "Far Boar", "an instance leaves nothing out")
inside, at = false, nil
expect(names({ status = "active", t = "kill", npc = 3, target = "Far Boar" }, true), "Far Boar", "no position leaves nothing out")
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("target zone: checked")
