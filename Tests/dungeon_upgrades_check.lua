-- The Dungeons hub's Upgrades for you: the dungeons of your level ranked by the gear upgrades their bosses
-- drop for you (Dungeons/Upgrades.lua), and the view that lists them (UI/DungeonUpgrades.lua).
-- Run with luajit Tests/dungeon_upgrades_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local function loadPack(name, namespace)
	local function loadManifest(path)
		local file = assert(io.open(path, "rb"))
		local content = file:read("*a")
		file:close()
		local directory = path:match("^(.*/)")
		local entries = {}
		if path:sub(-4) == ".toc" then
			for list in content:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for variable in list:gmatch("[%w_]+") do mock.saved[variable] = true end
			end
			for line in content:gmatch("[^\r\n]+") do
				if not line:match("^%s*#") then
					local entry = line:match("^%s*(%S.-)%s*$")
					if entry then entries[#entries + 1] = entry end
				end
			end
		else
			for tag, entry in content:gmatch('<(%a+) file="([^"]+)"') do
				if tag == "Script" or tag == "Include" then entries[#entries + 1] = entry end
			end
		end
		for _, entry in ipairs(entries) do
			local child = directory .. entry:gsub("\\", "/")
			if child:sub(-4) == ".lua" then
				assert(loadfile(child))(name, namespace)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end
local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
local L = ns.L
local U = assert(ns.DungeonUpgrades, "Dungeons/Upgrades.lua must set ns.DungeonUpgrades")

-- Two dungeons, their bosses' drops, and what Gear says of each drop.
local D = ns.Dungeons
local bosses = {
	dm = {
		{ order = 1, name = "Rhahk'Zor", npc = 644, loot = { 1, 2 } },
		{ order = 2, name = "Van Cleef", npc = 639, loot = { 3, 4, 1 } },
	},
	wc = {
		{ order = 1, name = "Kresh", npc = 3653, loot = { 5 } },
		{ order = 2, name = "Mutanus", npc = 3654, loot = { 6, 7 } },
	},
	sfk = { { order = 1, name = "Arugal", npc = 4275, loot = { 8 } } },
}
D.Bosses = function(key) return bosses[key] or {} end
local verdict = {
	[1] = { usable = true, delta = 4, pct = 10, slot = 1, minLevel = 15 },  -- head +10%
	[2] = { usable = true, delta = 2, pct = 5, slot = 1, minLevel = 15 },   -- head +5%: the dungeon's weaker head
	[3] = { usable = true, delta = 9, pct = 30, slot = 5, minLevel = 19 },  -- chest +30%, wearable from 19
	[4] = { usable = false, delta = 50, pct = 90, slot = 7, reason = "armor" },
	[5] = { usable = true, delta = 3, pct = 8, slot = 6, minLevel = 17 },   -- waist +8%
	[6] = { usable = true, delta = 2, empty = true, slot = 16, minLevel = 20 }, -- empty back
	[7] = { usable = true, delta = 0.2, pct = 0.5, slot = 8, minLevel = 18 }, -- under gear.minUpgrade
	[8] = { usable = true, delta = 1, pct = 4, slot = 9, minLevel = 31 },   -- past the dungeon's top level
}
ns.Gear.CompareToEquipped = function(id) return verdict[id] end
ns.Gear.IsEnabled = function() return true end
ns.ItemDB.Load = function() return true end
ns.ItemDB.Sources = function(id)
	if id == 3 then return { { kind = "drop", npc = 639, pct = 2.5 }, { kind = "drop", npc = 1, pct = 99 } } end
	if id == 1 then return { { kind = "quest", quest = 5 }, { kind = "drop", npc = 644, pct = 20 } } end
	return nil
end
ns.Set("gear.minUpgrade", 2)

local dungeons = {
	{ key = "dm", name = "The Deadmines", minLevel = 17, maxLevel = 26 },
	{ key = "wc", name = "Wailing Caverns", minLevel = 17, maxLevel = 24 },
	{ key = "sfk", name = "Shadowfang Keep", minLevel = 22, maxLevel = 30 },
	{ key = "none", name = "Nothing", minLevel = 17, maxLevel = 24 },
}

-- 1. Ranked by gain, the best upgrade per slot counted once (an empty slot counts as a fixed gain).
local ranked = U.Rank(dungeons, 18)
assert(#ranked == 2, "only dungeons that drop an upgrade are listed: " .. #ranked)
assert(ranked[1].dungeon.key == "dm" and ranked[2].dungeon.key == "wc", "Deadmines (+40%) ranks over Wailing Caverns")
assert(ranked[1].gain == 40, "a dungeon's gain sums the best upgrade of each slot: " .. tostring(ranked[1].gain))
assert(ranked[2].gain == 8 + U.EMPTY_GAIN, "an empty slot counts EMPTY_GAIN: " .. tostring(ranked[2].gain))

-- 2. A dungeon's items: best first, with boss, slot, gain and drop chance; an item two bosses drop once.
local dm = ranked[1].items
assert(#dm == 3, "the Deadmines lists its three upgrades: " .. #dm)
assert(dm[1].id == 3 and dm[1].boss == "Van Cleef" and dm[1].pct == 30 and dm[1].slot == 5, "best item first, with its boss")
assert(dm[1].chance == 2.5, "the drop chance is that boss's: " .. tostring(dm[1].chance))
assert(dm[1].later == 19, "an item worn from a higher level says from which: " .. tostring(dm[1].later))
assert(dm[2].id == 1 and dm[2].boss == "Rhahk'Zor" and dm[2].chance == 20 and not dm[2].later, "head +10% second")
assert(dm[3].id == 2 and dm[3].chance == nil, "no known chance: nil")
local wc = ranked[2].items
assert(#wc == 2 and wc[1].id == 6 and wc[1].empty, "an empty slot comes first: " .. tostring(wc[1] and wc[1].id))
for _, it in ipairs(wc) do assert(it.id ~= 7, "an item under gear.minUpgrade is no upgrade") end

-- 3. Gear advice off, or no item data: nothing ranked, and the reason.
ns.Gear.IsEnabled = function() return false end
local none, why = U.Rank(dungeons, 18)
assert(#none == 0 and why == "gear", "gear advice off: no ranking, reason gear")
ns.Gear.IsEnabled = function() return true end
ns.ItemDB.Load = function() return false end
none, why = U.Rank(dungeons, 18)
assert(#none == 0 and why == "itemdb", "no item data: no ranking, reason itemdb")
ns.ItemDB.Load = function() return true end

-- 4. The hub: Upgrades for you under For your level, the ranked dungeons with their items under them.
for _, d in ipairs(dungeons) do d.quests = { A = 1, H = 1 } end
D.IsEnabled = function() return true end
D.Load = function() return true end
D.List = function() return dungeons end
D.EnemyCapital = function() return nil end
D.BestAt = function() return nil end
pcall(ns.UI.ShowPicker)
local P = assert(ns.UI.Picker, "no hub")
P.ShowSection("Dungeons")
local DS = assert(ns.UI.DungeonsSection, "no Dungeons section")
local nav = DS.Nav()
assert(nav[1].key == "level" and nav[2].key == "upgrades", "Upgrades for you comes right under For your level")
assert(nav[2].label == L["Upgrades for you"], "the sidebar entry says Upgrades for you")
DS.SetBand("upgrades")
DS.Render()
assert(DS.Shown().upgrades == 2, "the view lists the two dungeons with upgrades: " .. tostring(DS.Shown().upgrades))
local heads, rows = ns.UI.DungeonUpgrades.Rows()
assert(heads[1]:IsShown() and heads[1].Name:GetText() == "The Deadmines", "the best dungeon heads the list")
assert(heads[1].Gain:GetText() == "+40%", "a dungeon says its gain: " .. tostring(heads[1].Gain:GetText()))
assert(heads[2]:IsShown() and heads[2].Name:GetText() == "Wailing Caverns", "the second dungeon after it")
assert(not (heads[3] and heads[3]:IsShown()), "only dungeons with upgrades are listed")
local first = rows[1].Kind:GetText()
assert(first:find("Van Cleef", 1, true) and first:find("2.5% drop", 1, true) and first:find(L["From level %d"]:format(19), 1, true),
	"an item says its boss, drop chance and the level it is worn from: " .. first)
assert(rows[1].Gain:GetText() == "+30%", "an item says its gain: " .. tostring(rows[1].Gain:GetText()))
assert(rows[4]:IsShown() and rows[4].Gain:GetText() == L["Empty slot"], "an empty slot says so")
-- Hover shows the item; a dungeon's row opens its page.
local tipped
local realTip = ns.Widgets.ItemTip
ns.Widgets.ItemTip = function(_, id) tipped = id end
rows[1]:GetScript("OnEnter")(rows[1])
ns.Widgets.ItemTip = realTip
assert(tipped == 3, "hovering an item shows it: " .. tostring(tipped))
local opened
local realOpen = DS.Open
DS.Open = function(key) opened = key end
heads[2]:Click()
DS.Open = realOpen
assert(opened == "wc", "a dungeon's row opens its page: " .. tostring(opened))
-- Another band hides the list.
DS.SetBand("level")
DS.Render()
assert(not heads[1]:IsShown() and not rows[1]:IsShown(), "For your level hides the upgrades")

-- 5. Translations.
local realGetLocale = _G.GetLocale
_G.GetLocale = function() return "esMX" end
local esNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", esNs)
_G.GetLocale = realGetLocale
for _, text in ipairs({ "Upgrades for you", "%s%% drop", "Empty slot" }) do
	assert(esNs.L[text] ~= text, "esMX translation missing: " .. text)
end

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("dungeon upgrades: checked")
print("OK")
os.exit(0)
