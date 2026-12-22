-- AzerothRoute: which dungeons drop gear upgrades for this character, best first (the Dungeons hub's
-- Upgrades for you, UI/DungeonUpgrades.lua).
--
--   Upgrades.Rank(dungeons[, plevel]) -> ranked, reason
--       dungeons: Dungeons.List entries (the hub passes For your level's); plevel: the player's level.
--       ranked = { { dungeon, gain, items = { item, ... } }, ... }, best first: by gain, the sum over
--       slots of the best upgrade for that slot (its percent; an empty slot counts EMPTY_GAIN, more than
--       BIG counts BIG), then in the order given. A dungeon without an upgrade is left out.
--       item = { id, boss, npc, slot, pct (nil: an empty slot), delta, empty, later (the level it is worn
--       from, when above plevel), chance (its drop percent from that boss, nil when not known) }, best
--       first; an item two bosses drop is listed once, under the first.
--       An item is an upgrade as Gear.IsUpgrade says, except its level: one worn by the dungeon's top
--       level counts, marked later.
--       reason: "gear" (gear advice off), "itemdb" (the item data cannot load), nil otherwise.
local ADDON, ns = ...

local Upgrades = {}
ns.DungeonUpgrades = Upgrades

Upgrades.EMPTY_GAIN = 25
Upgrades.BIG = 100
local FLB_GAIN = 0.05 -- Forever Leveling BiS's smallest gain (Gear.FLB_GAIN)

local function level(plevel)
	if type(plevel) == "number" then return plevel end
	return (UnitLevel and tonumber(UnitLevel("player"))) or 1
end

-- The drop percent of item id from the boss npc (ItemDB.Sources), nil when not known.
local function chanceOf(id, npc)
	local DB = ns.ItemDB
	local list = npc and DB and type(DB.Sources) == "function" and DB.Sources(id)
	for _, s in ipairs(list or {}) do
		if s.kind == "drop" and tonumber(s.npc) == tonumber(npc) and type(s.pct) == "number" then return s.pct end
	end
	return nil
end

-- Gear's verdict on item id as an upgrade worn by level top, nil when it is none.
local function upgrade(id, top, plevel)
	local r = ns.Gear.CompareToEquipped(id)
	if not (r and r.usable and type(r.delta) == "number") or r.equipped or r.pending then return nil end
	if r.delta <= 0 or (r.flbis and r.delta < FLB_GAIN) then return nil end
	if (r.minLevel or 0) > top then return nil end
	if r.pct and not r.empty and r.pct < (tonumber(ns.Get("gear.minUpgrade")) or 0) then return nil end
	local gain = r.empty and Upgrades.EMPTY_GAIN or math.min(r.pct or Upgrades.EMPTY_GAIN, Upgrades.BIG)
	return {
		id = id, slot = r.slot, pct = (not r.empty) and r.pct or nil, delta = r.delta, empty = r.empty and true or nil,
		later = (r.minLevel or 0) > plevel and r.minLevel or nil, gain = gain,
	}
end

local function rankDungeon(d, plevel)
	local items, seen, best = {}, {}, {}
	local top = math.max(d.maxLevel or d.minLevel or plevel, plevel)
	for _, b in ipairs(ns.Dungeons.Bosses(d.key) or {}) do
		for _, id in ipairs(b.loot or {}) do
			if not seen[id] then
				seen[id] = true
				local it = upgrade(id, top, plevel)
				if it then
					it.boss, it.npc, it.chance = b.name, b.npc, chanceOf(id, b.npc)
					items[#items + 1] = it
					local slot = it.slot or id
					if not best[slot] or it.gain > best[slot] then best[slot] = it.gain end
				end
			end
		end
	end
	if #items == 0 then return nil end
	local gain = 0
	for _, g in pairs(best) do gain = gain + g end
	for i, it in ipairs(items) do it.order = i end
	table.sort(items, function(a, b)
		if a.gain ~= b.gain then return a.gain > b.gain end
		return a.order < b.order
	end)
	return { dungeon = d, gain = gain, items = items }
end

-- The upgrades boss b of dungeon d drops for you, best first; {} with none.
-- Second value: why nothing could be read ("gear", "itemdb").
function Upgrades.OfBoss(b, d, plevel)
	local G, DB = ns.Gear, ns.ItemDB
	if not (G and type(G.CompareToEquipped) == "function") or (type(G.IsEnabled) == "function" and not G.IsEnabled()) then return {}, "gear" end
	if not (DB and type(DB.Load) == "function" and DB.Load()) then return {}, "itemdb" end
	plevel = level(plevel)
	local out = {}
	for _, id in ipairs(b.loot or {}) do
		local it = upgrade(id, math.max(d and d.maxLevel or plevel, plevel), plevel)
		if it then out[#out + 1] = it end
	end
	table.sort(out, function(x, y)
		if x.gain ~= y.gain then return x.gain > y.gain end
		return x.id < y.id
	end)
	return out
end

function Upgrades.Rank(dungeons, plevel)
	local G = ns.Gear
	if not (G and type(G.CompareToEquipped) == "function") or (type(G.IsEnabled) == "function" and not G.IsEnabled()) then
		return {}, "gear"
	end
	local DB = ns.ItemDB
	if not (DB and type(DB.Load) == "function" and DB.Load()) then return {}, "itemdb" end
	plevel = level(plevel)
	local ranked = {}
	for i, d in ipairs(dungeons or {}) do
		local r = rankDungeon(d, plevel)
		if r then
			r.order = i
			ranked[#ranked + 1] = r
		end
	end
	table.sort(ranked, function(a, b)
		if a.gain ~= b.gain then return a.gain > b.gain end
		return a.order < b.order
	end)
	return ranked, nil
end
