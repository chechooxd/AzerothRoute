-- Renamed ids: AzerothRoute's house skin, icon pack and preset are "azeroth", its experimental guide pack
-- "azerothroute-experimental" (its guides "azerothroute-experimental/<name>"). Earlier builds saved them under
-- other ids; those still name the same things:
--   Ids.Skin(id), Ids.Pack(id), Ids.Guide(id) -> the id in use (an id that was never renamed as it is)
--   Ids.MigrateSaved(db, char)   the saved variables: every key and string value holding an old guide or pack id
--                                re-keyed (account and character)
--   Ids.MigrateOnce(db, char)    MigrateSaved over each table not marked renamedIds = 1, then marked: Init.lua's
--                                ADDON_LOADED, before the profiles load and anything reads them
--   Ids.MigrateSettings(t)       one profile's settings table: ui.skin, nav.mapIcons and ui.skinVariants' key
--                                under the new skin id, guide and pack ids as above; a settings migration
--                                (Core/Profiles.lua: the settings in use, every stored profile and a profile
--                                string from before it)
-- Both change only what they know and run any number of times to the same result; a key whose new id is taken
-- already stays where it is (nothing is dropped). Original AzerothRoute code (GPL-3.0-only).

local _, ns = ...
local type, pairs, gsub = type, pairs, string.gsub

local Ids = {}
ns.Ids = Ids

-- Old id -> new id.
Ids.SKINS = { polestar = "azeroth" }
Ids.PACKS = { ["polestar-experimental"] = "azerothroute-experimental" }
-- The pack ids our own packs held before: reserved for no pack (Core/Guides.lua, Guides.RESERVED).
Ids.RETIRED_PACKS = { polestar = true, ["polestar-experimental"] = true }

function Ids.Skin(id)
	return type(id) == "string" and Ids.SKINS[id] or id
end

function Ids.Pack(id)
	return type(id) == "string" and Ids.PACKS[id] or id
end

-- A guide id under an old pack id ("<old pack>/<name>") under the new one.
function Ids.Guide(id)
	if type(id) ~= "string" then return id end
	local pack, rest = id:match("^([^/]+)(/.*)$")
	local to = pack and Ids.PACKS[pack]
	if to then return to .. rest end
	return id
end

-- A saved string: a pack id as a whole, a guide id wherever it stands in it ("<pack>/<name>" in a step key).
local PREFIXES = {} -- { plain "<old>/", its pattern, "<new>/" }
for old, new in pairs(Ids.PACKS) do PREFIXES[#PREFIXES + 1] = { old .. "/", gsub(old, "%p", "%%%0") .. "/", new .. "/" } end
local function text(s)
	local to = Ids.PACKS[s]
	if to then return to end
	for i = 1, #PREFIXES do
		local p = PREFIXES[i]
		if s:find(p[1], 1, true) then s = gsub(s, p[2], p[3]) end
	end
	return s
end

-- Every key and string value under table t, re-keyed in place.
local function rekey(t, seen)
	if seen[t] then return end
	seen[t] = true
	local moves
	for k, v in pairs(t) do
		if type(v) == "table" then
			rekey(v, seen)
		elseif type(v) == "string" then
			local nv = text(v)
			if nv ~= v then t[k] = nv end
		end
		if type(k) == "string" then
			local nk = text(k)
			if nk ~= k then
				moves = moves or {}
				moves[k] = nk
			end
		end
	end
	if moves then
		for k, nk in pairs(moves) do
			if t[nk] == nil then t[nk], t[k] = t[k], nil end
		end
	end
end

function Ids.MigrateSaved(db, char)
	local seen = {}
	if type(db) == "table" then rekey(db, seen) end
	if type(char) == "table" then rekey(char, seen) end
end

-- At load (Init.lua): each saved table walked once, marked renamedIds = 1 after (a later load costs nothing).
function Ids.MigrateOnce(db, char)
	if type(db) == "table" and db.renamedIds ~= 1 then
		Ids.MigrateSaved(db, nil)
		db.renamedIds = 1
	end
	if type(char) == "table" and char.renamedIds ~= 1 then
		Ids.MigrateSaved(nil, char)
		char.renamedIds = 1
	end
end

function Ids.MigrateSettings(s)
	if type(s) ~= "table" then return end
	local ui, nav = s.ui, s.nav
	if type(ui) == "table" then
		ui.skin = Ids.Skin(ui.skin)
		local variants = ui.skinVariants
		if type(variants) == "table" then
			for old, new in pairs(Ids.SKINS) do
				if variants[old] ~= nil and variants[new] == nil then variants[new], variants[old] = variants[old], nil end
			end
		end
	end
	if type(nav) == "table" then nav.mapIcons = Ids.Skin(nav.mapIcons) end
	rekey(s, {})
end

if ns.RegisterMigration then ns.RegisterMigration("standaloneIds", Ids.MigrateSettings) end
