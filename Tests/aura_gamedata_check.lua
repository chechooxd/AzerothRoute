-- Verifies live WoW Forever DB2 AuraGameData extraction & AuraSpellIndex integration (T1).
local root = "addon"
local mock = assert(loadfile("Tests/mock_wow.lua"))()

local ns = {}
local _G_UnitClass = _G.UnitClass
_G.UnitClass = function() return "Mage", "MAGE", 8 end

local registeredEvents = {}
local origCreateFrame = CreateFrame
_G.CreateFrame = function(...)
	local f = origCreateFrame(...)
	local origReg = f.RegisterEvent
	f.RegisterEvent = function(self, ev, ...)
		assert(ev ~= "LEARNED_SPELL_IN_TAB", "must not register removed Forever event LEARNED_SPELL_IN_TAB")
		registeredEvents[ev] = true
		if origReg then return origReg(self, ev, ...) end
	end
	return f
end

assert(loadfile(root .. "/AzerothRoute/UI/CombatCore.lua"))("AzerothRoute", ns)
assert(loadfile(root .. "/AzerothRoute/UI/AuraGameData.lua"))("AzerothRoute", ns)
assert(loadfile(root .. "/AzerothRoute/UI/AuraSpellIndex.lua"))("AzerothRoute", ns)
_G.CreateFrame = origCreateFrame
assert(registeredEvents["LEARNED_SPELL_IN_SKILL_LINE"], "AuraSpellIndex must register LEARNED_SPELL_IN_SKILL_LINE")

local gd = assert(ns.AuraGameData, "ns.AuraGameData missing")
assert(type(gd.build) == "string" and gd.build ~= "", "AuraGameData.build required")
assert(type(gd.specs) == "table" and type(gd.spells) == "table" and type(gd.byClass) == "table", "AuraGameData sections required")

local ALL_CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
for _, cls in ipairs(ALL_CLASSES) do
	assert(type(gd.specs[cls]) == "table" and #gd.specs[cls] == 3, cls .. " must have 3 specs")
	assert(type(gd.byClass[cls]) == "table" and #gd.byClass[cls] >= 40, cls .. " must have full Forever spell list")
	for _, entry in ipairs(gd.byClass[cls]) do
		assert(not entry.name:find("^Engrave "), "Engrave recipes must be excluded: " .. tostring(entry.name))
	end
end

-- Verify live Forever procs from AuraGameData
local expectedProcs = {
	17941,   -- Warlock Shadow Trance
	440873,  -- Warlock Decimation
	12536,   -- Mage Clearcasting
	400589,  -- Mage Missile Barrage
	400573,  -- Mage Arcane Blast buff/debuff
	400670,  -- Mage Fingers of Frost
	400625,  -- Mage Heating Up
	1312934, -- Mage Wake of Fire
	16870,   -- Druid Clearcasting
	16886,   -- Druid Nature's Grace
	408255,  -- Druid Eclipse
	16246,   -- Shaman Clearcasting
	408505,  -- Shaman Maelstrom Weapon
	6150,    -- Hunter Quick Shots
	415407,  -- Hunter Rapid Killing
	12880,   -- Warrior Enrage
	1289681, -- Warrior Bloodthrill
	1284536, -- Priest Holy Purpose
	437063,  -- Paladin Infusion of Light
	14143,   -- Rogue Remorseless
}
for _, sid in ipairs(expectedProcs) do
	local row = assert(gd.spells[sid], "missing Forever proc ID " .. tostring(sid))
	local m = assert(ns.AuraSpellIndex.MetaFor(sid), "MetaFor failed for " .. tostring(sid))
	assert(m.isProc and m.cat == "proc" and row[3] > 0, "expected proc metadata + icon for " .. tostring(sid))
end

-- Verify multi-rank resolution & class-filtered SearchKnown
local SI = assert(ns.AuraSpellIndex)
local ai = SI.Resolve("arcane intellect")
assert(ai and ai.idSet[1459] and ai.idSet[10157], "Arcane Intellect must resolve Forever multi-ranks")

local swp = SI.Resolve("shadow word: pain")
assert(swp and swp.idSet[589] and #swp.ids >= 4, "Shadow Word: Pain must resolve across Forever ranks")

local druidHits = SI.SearchKnown("clear", 20, "DRUID")
local sawDruidCC = false
for _, h in ipairs(druidHits) do
	if h.spellID == 16870 then sawDruidCC = true end
end
assert(sawDruidCC, "SearchKnown(DRUID) must expose Druid Clearcasting 16870")

local mwMeta = SI.MetaFor(408505)
assert(mwMeta and mwMeta.stacks == 5 and mwMeta.dur == 30, "Maelstrom Weapon 408505 must have 5 stacks & 30s dur")

-- Verify Forever Paladin Echo of * procs & semicolon multi-spell Resolve (S7)
local echoIDs = { 1311701, 1311703, 1311704, 1311705, 1328198, 1328206 }
for _, eid in ipairs(echoIDs) do
	local row = assert(gd.spells[eid], "missing Forever Paladin Echo proc ID " .. tostring(eid))
	assert(row[1] == "PALADIN" and row[4] == "proc", "Echo proc metadata must belong to PALADIN")
end
local echoRes = SI.Resolve("Echo of Fury")
assert(echoRes and echoRes.idSet[1311701], "Echo of Fury must resolve directly from AuraGameData")

local sealsRes = SI.Resolve("Seal of Fury; Seal of Justice; Seal of Command")
assert(sealsRes and sealsRes.idSet[20163] and sealsRes.idSet[20164] and sealsRes.idSet[20375],
	"semicolon multi-spell Resolve must merge IDs across all listed seals")

-- Verifier regression probes: malformed, empty, whitespace, negative, huge, secret, and noisy ';' queries
do
	local secretQ = {}
	local origIsSecret = _G.issecretvalue
	_G.issecretvalue = function(v) return v == secretQ end

	for _, bad in ipairs({ "", ";;", " ; ; ", "-5", "0", "1e500", secretQ }) do
		local r = SI.Resolve(bad)
		assert(r and #r.ids == 0 and next(r.idSet) == nil, "malformed/empty/huge/secret query must return empty ids safely")
	end
	local rNil = SI.Resolve(nil)
	assert(rNil and #rNil.ids == 0)

	local mixed = SI.Resolve(" ; DoesNotExist999 ; Seal of Fury ; 1311701 ; ")
	assert(mixed.idSet[20163] == true and mixed.idSet[1311701] == true and #mixed.ids >= 2 and mixed.name == "Seal of Fury",
		"valid segments in noisy semicolon query must merge all IDs and keep matched spell name")

	_G.issecretvalue = origIsSecret
end

if _G_UnitClass then _G.UnitClass = _G_UnitClass end
print("aura_gamedata_check: Forever DB2 catalog (9 classes, 20+ procs, Echo of *, multi-rank & multi-spell index) passed")
