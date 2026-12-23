-- AuraEngine.lua: Forever (16001) secret-safe Aura Studio v2 runtime engine.
-- Supports 10 triggers, 5 displays (icon, bar, text, progresstexture, proc overlay + stack pips),
-- Pandemic color curves, native AddAuraGroup missing-buff clipping, castSignal stack reading,
-- resource/health/range gates, dynamic group collapse/GRID, load conditions, and Forever spec templates.

local _, ns = ...

local AE = {}
ns.AuraEngine = AE

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local floor, max, min, abs, ceil = math.floor, math.max, math.min, math.abs, math.ceil
local unpack = unpack or table.unpack

local function CC() return ns.CombatCore end
local function SI() return ns.AuraSpellIndex end
local function Art() return ns.AuraProcArt end
local function Theme() return ns.Theme end

AE.TRIGGERS = { "buff", "debuff", "missing", "cooldown", "cooldown_aura", "proc", "usable", "available", "item_cd", "power", "health", "swing",
	"enchant", "cast", "totem" }
AE.DISPLAYS = { "icon", "bar", "text", "progresstexture", "overlay" }
AE.GROW_DIRS = { "RIGHT", "LEFT", "UP", "DOWN", "CENTER_H", "CENTER_V", "GRID", "STATIC" }
AE.GLOW_STYLES = { "border", "pixel", "autocast", "proc" }
AE.SOUND_KITS = {
	default = 8959,
	raidwarning = 8959,
	readycheck = 8960,
	alarm = 12889,
	ping = 3175,
	none = 0,
}
-- The files those kits play (the client's SoundKitEntry table): an aura's own sound takes a file, not a kit.
AE.SOUND_FILES = {
	default = 567397,
	raidwarning = 567397,
	readycheck = 567409,
	alarm = 567458,
	ping = 567416,
}

AE.DEFAULT_GROUPS = {
	{ id = "grp_buffs",     name = L["Buffs"],          grow = "RIGHT",    spacing = 6, gridCols = 4, collapse = true, sortBy = "none", pos = { "CENTER", "CENTER", 0, 120 } },
	{ id = "grp_dots",      name = L["Debuffs / DoTs"], grow = "DOWN",     spacing = 4, gridCols = 4, collapse = true, sortBy = "none", pos = { "CENTER", "CENTER", 180, -40 } },
	{ id = "grp_cooldowns", name = L["Cooldowns"],      grow = "RIGHT",    spacing = 6, gridCols = 4, collapse = true, sortBy = "none", pos = { "CENTER", "CENTER", 0, -140 } },
	{ id = "grp_missing",   name = L["Missing Buffs"],  grow = "RIGHT",    spacing = 6, gridCols = 4, collapse = true, sortBy = "none", pos = { "CENTER", "CENTER", 0, 190 } },
	{ id = "grp_procs",     name = L["Proc Overlays"] or "Proc Overlays", grow = "CENTER_H", spacing = 8, gridCols = 4, collapse = true, sortBy = "none", pos = { "CENTER", "CENTER", 0, 0 } },
}

local VALID_TRIGGERS = {}
for _, k in ipairs(AE.TRIGGERS) do VALID_TRIGGERS[k] = true end
-- What these show is a time until something can be used again.
local COOLDOWN_TRIGGERS = { cooldown = true, cooldown_aura = true, available = true, usable = true, item_cd = true }
AE.COOLDOWN_TRIGGERS = COOLDOWN_TRIGGERS
-- What these look for is a buff or debuff on someone.
local AURA_TRIGGERS = { buff = true, debuff = true, missing = true }
-- What the addon itself reads, time and all: a weapon's enchant, a cast, a totem.
local TIMED_TRIGGERS = { enchant = true, cast = true, totem = true }
-- What can be watched for its absence too (AE.NormalizeItem's mode).
local MODE_TRIGGERS = { buff = true, debuff = true, missing = true, enchant = true, totem = true }
AE.MODE_TRIGGERS = MODE_TRIGGERS
-- Renew; Innervate, Bloodrage, Mend Pet, Adrenaline Rush and Eviscerate.
local HEALTH_ICON, POWER_ICONS = 135953, { [-1] = 136048, [0] = 136048, 132277, 132179, 136206, 132292 }
AE.TOTEM_ICONS = { [0] = 136098, 135825, 136098, 135127, 136114 } -- any, fire, earth, water, air
-- The global cooldown's own spell: 29515 on Forever, 61304 elsewhere.
local GCD_SPELLS = { [29515] = true, [61304] = true }
-- A cooldown this short is the global one every cast starts (or a wand's), not the spell's.
local GCD_MAX = 2
local VALID_DISPLAYS = {}
for _, k in ipairs(AE.DISPLAYS) do VALID_DISPLAYS[k] = true end
local VALID_GROW = {}
for _, k in ipairs(AE.GROW_DIRS) do VALID_GROW[k] = true end
local VALID_GLOW = {}
for _, k in ipairs(AE.GLOW_STYLES) do VALID_GLOW[k] = true end
local VALID_POINTS = {
	CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
	TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true,
}

local function deepCopy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, val in pairs(v) do out[k] = deepCopy(val) end
	return out
end

local CLASS_SPECS = {
	WARRIOR = { "arms", "fury", "protection" },
	PALADIN = { "holy", "protection", "retribution" },
	HUNTER  = { "beastmastery", "marksmanship", "survival" },
	ROGUE   = { "assassination", "combat", "subtlety" },
	PRIEST  = { "discipline", "holy", "shadow" },
	SHAMAN  = { "elemental", "enhancement", "restoration" },
	MAGE    = { "arcane", "fire", "frost" },
	WARLOCK = { "affliction", "demonology", "destruction" },
	DRUID   = { "balance", "feral", "restoration" },
}
AE.CLASS_SPECS = CLASS_SPECS

-- Forever-native Spec & Proc Templates (verified live against Forever 1.60.1 DB2 / GameTree)
AE.SPEC_TEMPLATES = {
	WARRIOR = {
		general = {
			{ name = "Battle Shout",       query = "Battle Shout",       trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", glow = true, glowStyle = "border", color = { 0.85, 0.35, 0.25, 1 }, combatOnly = true },
			{ name = "Heroic Strike",      query = "Heroic Strike",      trigger = "usable",   unit = "player", display = "icon", group = "grp_cooldowns", size = 36 },
			{ name = "Battle Stance",      query = "Battle Stance",      trigger = "buff",     unit = "player", display = "icon", group = "grp_buffs", size = 32 },
		},
		procs = {
			{ name = "Enrage",             query = "12880",   trigger = "proc", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "blade_slash", overlayPos = "SIDES", color = { 0.90, 0.20, 0.18, 1 }, glow = true, glowStyle = "proc" },
			{ name = "Bloodthrill",        query = "1289681", trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_flame",   overlayPos = "TOP",   color = { 0.95, 0.38, 0.18, 1 }, sound = true, soundKit = "raidwarning" },
			{ name = "Overpower",          query = "7384",    trigger = "usable", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "eye_alert",   overlayPos = "TOP",   color = { 1.00, 0.72, 0.20, 1 } },
			{ name = "Revenge",            query = "6572",    trigger = "usable", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_flame",   overlayPos = "BOTTOM", color = { 0.95, 0.55, 0.20, 1 } },
		},
		arms = {
			{ name = "Mortal Strike",      query = "Mortal Strike",      trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Rend",               query = "Rend",               trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, pandemic = 3, color = { 0.85, 0.22, 0.20, 1 } },
			{ name = "Sweeping Strikes",   query = "Sweeping Strikes",   trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "arms" },
		},
		fury = {
			{ name = "Bloodthirst",        query = "Bloodthirst",        trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Death Wish",         query = "Death Wish",         trigger = "buff",     unit = "player", display = "bar",  group = "grp_buffs", width = 170, height = 18, color = { 0.90, 0.25, 0.20, 1 } },
			{ name = "Flurry",             query = "Flurry",             trigger = "buff",     unit = "player", display = "icon", group = "grp_buffs", specOnly = "fury" },
		},
		protection = {
			{ name = "Shield Slam",        query = "Shield Slam",        trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Shield Block",       query = "Shield Block",       trigger = "buff",     unit = "player", display = "bar",  group = "grp_buffs", width = 170, height = 18, color = { 0.45, 0.68, 0.92, 1 } },
			{ name = "Concussion Blow",    query = "Concussion Blow",    trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "protection" },
		},
	},
	PALADIN = {
		general = {
			{ name = "Devotion Aura",      query = "Devotion Aura",      trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", glow = true },
			{ name = "Blessing of Might",  query = "Blessing of Might",  trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", glow = true },
			{ name = "Divine Shield",      query = "Divine Shield",      trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
		procs = {
			{ name = "Infusion of Light",  query = "437063",  trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_holy", overlayPos = "TOP", color = { 1.00, 0.86, 0.35, 1 }, glow = true, glowStyle = "proc" },
			{ name = "Revelation",         query = "1248808", trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "starburst_top", overlayPos = "RIGHT", color = { 1.00, 0.82, 0.30, 1 } },
		},
		holy = {
			{ name = "Holy Shock",         query = "Holy Shock",         trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Divine Favor",       query = "Divine Favor",       trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "holy" },
			{ name = "Blessing of Wisdom", query = "Blessing of Wisdom", trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", specOnly = "holy" },
		},
		protection = {
			{ name = "Shieldsworn",        query = "1328544",            trigger = "buff",     unit = "player", display = "icon", group = "grp_buffs", specOnly = "protection" },
			{ name = "Holy Shield",        query = "Holy Shield",        trigger = "buff",     unit = "player", display = "bar",  group = "grp_buffs", width = 170, height = 18, color = { 0.96, 0.80, 0.35, 1 } },
			{ name = "Consecration",       query = "Consecration",       trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
		retribution = {
			{ name = "Judgement",          query = "Judgement",          trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Vindication",        query = "67",                 trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 170, height = 18, color = { 0.95, 0.45, 0.65, 1 } },
			{ name = "Seal of Command",    query = "Seal of Command",    trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", specOnly = "retribution", combatOnly = true },
		},
	},
	HUNTER = {
		general = {
			{ name = "Aspect of the Hawk", query = "Aspect of the Hawk", trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", glow = true },
			{ name = "Hunter's Mark",      query = "Hunter's Mark",      trigger = "debuff",   unit = "target", display = "icon", group = "grp_dots", onlyMine = true },
			{ name = "Serpent Sting",      query = "Serpent Sting",      trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, pandemic = 4, color = { 0.32, 0.80, 0.38, 1 } },
		},
		procs = {
			{ name = "Quick Shots",        query = "6150",   trigger = "buff",   unit = "player", display = "overlay", group = "grp_procs", overlayArt = "crosshair_arc", overlayPos = "SIDES", color = { 0.45, 0.88, 0.35, 1 } },
			{ name = "Rapid Killing",      query = "415407", trigger = "buff",   unit = "player", display = "overlay", group = "grp_procs", overlayArt = "crosshair_arc", overlayPos = "TOP",   color = { 0.95, 0.78, 0.25, 1 } },
			{ name = "Counterattack",      query = "19306",  trigger = "usable", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "blade_slash",   overlayPos = "TOP",   color = { 0.85, 0.90, 0.35, 1 } },
			{ name = "Mongoose Bite",      query = "1495",   trigger = "usable", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "blade_slash",   overlayPos = "RIGHT", color = { 0.80, 0.30, 0.28, 1 } },
		},
		beastmastery = {
			{ name = "Bestial Wrath",      query = "Bestial Wrath",      trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Rapid Fire",         query = "Rapid Fire",         trigger = "buff",     unit = "player", display = "bar",  group = "grp_buffs", width = 170, height = 18, color = { 0.90, 0.55, 0.20, 1 } },
		},
		marksmanship = {
			{ name = "Aimed Shot",         query = "Aimed Shot",         trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Trueshot Aura",      query = "Trueshot Aura",      trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", specOnly = "marksmanship" },
		},
		survival = {
			{ name = "Feign Death",        query = "Feign Death",        trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
			{ name = "Deterrence",         query = "Deterrence",         trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
	},
	ROGUE = {
		general = {
			{ name = "Slice and Dice",     query = "Slice and Dice",     trigger = "buff",     unit = "player", display = "bar",  group = "grp_buffs", width = 180, height = 20, pandemic = 3, color = { 0.96, 0.82, 0.24, 1 }, glow = true },
			{ name = "Rupture",            query = "Rupture",            trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots",  onlyMine = true, width = 180, height = 18, pandemic = 4, color = { 0.86, 0.22, 0.22, 1 } },
			{ name = "Blade Flurry",       query = "Blade Flurry",       trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
		procs = {
			{ name = "Remorseless",        query = "14143", trigger = "buff",   unit = "player", display = "overlay", group = "grp_procs", overlayArt = "blade_slash", overlayPos = "SIDES", color = { 0.90, 0.22, 0.24, 1 } },
			{ name = "Riposte",            query = "14251", trigger = "usable", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "blade_slash", overlayPos = "LEFT",  color = { 0.96, 0.65, 0.25, 1 }, sound = true, soundKit = "ping" },
		},
		assassination = {
			{ name = "Mutilate",           query = "Mutilate",           trigger = "usable",   unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Cold Blood",         query = "Cold Blood",         trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "assassination" },
		},
		combat = {
			{ name = "Adrenaline Rush",    query = "Adrenaline Rush",    trigger = "buff",     unit = "player", display = "bar",  group = "grp_buffs", width = 170, height = 18, color = { 0.95, 0.40, 0.20, 1 } },
			{ name = "Evasion",            query = "Evasion",            trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
		subtlety = {
			{ name = "Hemorrhage",         query = "Hemorrhage",         trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 170, height = 18, color = { 0.65, 0.35, 0.85, 1 } },
			{ name = "Ghostly Strike",     query = "Ghostly Strike",     trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "subtlety" },
		},
	},
	PRIEST = {
		general = {
			{ name = "Power Word: Fortitude", query = "Power Word: Fortitude", trigger = "missing", unit = "player", display = "icon", group = "grp_missing", glow = true },
			{ name = "Inner Fire",         query = "Inner Fire",         trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", combatOnly = true },
			{ name = "Power Word: Shield", query = "Power Word: Shield", trigger = "buff",     unit = "player", display = "icon", group = "grp_buffs" },
		},
		procs = {
			{ name = "Holy Purpose",       query = "1284536", trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_holy",      overlayPos = "TOP",   color = { 1.00, 0.90, 0.45, 1 }, glow = true },
			{ name = "Revelation",         query = "1248808", trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "starburst_top", overlayPos = "RIGHT", color = { 0.92, 0.86, 1.00, 1 } },
		},
		discipline = {
			{ name = "Power Infusion",     query = "Power Infusion",     trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "discipline" },
			{ name = "Inner Focus",        query = "Inner Focus",        trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
		holy = {
			{ name = "Prayer of Mending",  query = "401859",             trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Renew",              query = "Renew",              trigger = "buff",     unit = "target", display = "bar",  group = "grp_buffs", onlyMine = true, width = 170, height = 18, color = { 0.35, 0.88, 0.55, 1 } },
		},
		shadow = {
			{ name = "Shadow Word: Pain",  query = "Shadow Word: Pain",  trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 20, pandemic = 5, color = { 0.62, 0.32, 0.90, 1 } },
			{ name = "Shadowform",         query = "Shadowform",         trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", specOnly = "shadow" },
			{ name = "Mind Blast",         query = "Mind Blast",         trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
		},
	},
	SHAMAN = {
		general = {
			{ name = "Lightning Shield",   query = "Lightning Shield",   trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", combatOnly = true },
			{ name = "Flame Shock",        query = "Flame Shock",        trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, pandemic = 4, color = { 0.95, 0.42, 0.16, 1 } },
			{ name = "Earth Shock",        query = "Earth Shock",        trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
		procs = {
			{ name = "Maelstrom Weapon",   query = "408505", trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "lightning_bolt", overlayPos = "BOTTOM", color = { 0.35, 0.72, 1.00, 1 }, pipStyle = "pip_dot", pipCount = 5, pipPos = "BOTTOM", castSignal = { spell = 403, perStack = 0.2, maxStacks = 5 }, sound = true, soundKit = "readycheck" },
			{ name = "Clearcasting",       query = "16246",  trigger = "proc", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_frost",      overlayPos = "TOP",    color = { 0.40, 0.86, 1.00, 1 } },
			{ name = "Flurry",             query = "16257",  trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "lightning_bolt", overlayPos = "SIDES",  color = { 0.38, 0.76, 1.00, 1 } },
		},
		elemental = {
			{ name = "Chain Lightning",    query = "Chain Lightning",    trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Lightning Mastery",  query = "16166",              trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "elemental" },
		},
		enhancement = {
			{ name = "Stormstrike",        query = "Stormstrike",        trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Rage of the Farseer", query = "425336",            trigger = "buff",     unit = "player", display = "bar",  group = "grp_buffs", width = 170, height = 18, specOnly = "enhancement", color = { 0.25, 0.65, 0.95, 1 } },
		},
		restoration = {
			{ name = "Riptide",            query = "408521",             trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Water Shield",       query = "408510",             trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", specOnly = "restoration" },
		},
	},
	MAGE = {
		general = {
			{ name = "Arcane Intellect",   query = "Arcane Intellect",   trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", glow = true, color = { 0.28, 0.72, 0.98, 1 } },
			{ name = "Frost Armor",        query = "Frost Armor",        trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", combatOnly = true },
			{ name = "Fire Blast",         query = "Fire Blast",         trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
		procs = {
			{ name = "Clearcasting",       query = "12536",   trigger = "proc", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "starburst_top", overlayPos = "TOP",    color = { 0.72, 0.88, 1.00, 1 }, glow = true, glowStyle = "proc" },
			{ name = "Missile Barrage",    query = "400589",  trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_arcane",    overlayPos = "SIDES",  color = { 0.92, 0.45, 0.98, 1 } },
			{ name = "Arcane Blast",       query = "400573",  trigger = "debuff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_arcane",  overlayPos = "SIDES",  color = { 0.68, 0.42, 0.98, 1 }, pipStyle = "pip_diamond", pipCount = 4, pipPos = "BOTTOM", castSignal = { spell = 400574, perStack = -1, maxStacks = 4 } },
			{ name = "Fingers of Frost",   query = "400670",  trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_frost",     overlayPos = "SIDES",  color = { 0.35, 0.85, 1.00, 1 }, pipStyle = "pip_shard",   pipCount = 2, pipPos = "BOTTOM" },
			{ name = "Heating Up",         query = "400625",  trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_flame",     overlayPos = "BOTTOM", color = { 1.00, 0.48, 0.16, 1 }, pipStyle = "pip_flame",   pipCount = 3, pipPos = "BOTTOM" },
			{ name = "Wake of Fire",       query = "1312934", trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_flame",     overlayPos = "LEFT",   color = { 1.00, 0.38, 0.15, 1 } },
		},
		arcane = {
			{ name = "Arcane Power",       query = "Arcane Power",       trigger = "buff",     unit = "player", display = "bar",  group = "grp_buffs", width = 180, height = 20, color = { 0.56, 0.68, 1.00, 1 } },
			{ name = "Presence of Mind",   query = "Presence of Mind",   trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "arcane" },
			{ name = "Arcane Barrage",     query = "400610",             trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "arcane" },
		},
		fire = {
			{ name = "Fireball",           query = "Fireball",           trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, color = { 0.96, 0.44, 0.16, 1 } },
			{ name = "Combustion",         query = "Combustion",         trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "fire" },
		},
		frost = {
			{ name = "Frostbolt",          query = "Frostbolt",          trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, color = { 0.35, 0.78, 1.00, 1 } },
			{ name = "Ice Barrier",        query = "Ice Barrier",        trigger = "buff",     unit = "player", display = "icon", group = "grp_buffs", size = 38 },
		},
	},
	WARLOCK = {
		general = {
			{ name = "Demon Armor",        query = "Demon Armor",        trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", glow = true },
			{ name = "Corruption",         query = "Corruption",         trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 20, pandemic = 5, color = { 0.65, 0.30, 0.90, 1 } },
			{ name = "Curse of Agony",     query = "980",                trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, pandemic = 6, color = { 0.85, 0.45, 0.90, 1 } },
		},
		procs = {
			{ name = "Shadow Trance",      query = "17941",   trigger = "proc", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_shadow", overlayPos = "SIDES", color = { 0.72, 0.32, 0.95, 1 }, sound = true, soundKit = "raidwarning" },
			{ name = "Decimation",         query = "440873",  trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_flame",  overlayPos = "TOP",   color = { 0.95, 0.35, 0.25, 1 }, glow = true },
			{ name = "Revelation",         query = "1248808", trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "starburst_top", overlayPos = "RIGHT", color = { 0.80, 0.50, 1.00, 1 } },
		},
		affliction = {
			{ name = "Wrack",              query = "1316697",            trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, specOnly = "affliction", color = { 0.58, 0.22, 0.88, 1 } },
			{ name = "Siphon Life",        query = "Siphon Life",        trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, specOnly = "affliction" },
		},
		demonology = {
			{ name = "Demonic Pact",       query = "425464",             trigger = "buff",     unit = "player", display = "icon", group = "grp_buffs", specOnly = "demonology" },
			{ name = "Soul Link",          query = "Soul Link",          trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", specOnly = "demonology" },
		},
		destruction = {
			{ name = "Immolate",           query = "Immolate",           trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 20, pandemic = 4, color = { 0.94, 0.42, 0.16, 1 } },
			{ name = "Conflagrate",        query = "Conflagrate",        trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Bane of Havoc",      query = "1225228",            trigger = "debuff",   unit = "target", display = "icon", group = "grp_dots", specOnly = "destruction" },
		},
	},
	DRUID = {
		general = {
			{ name = "Mark of the Wild",   query = "Mark of the Wild",   trigger = "missing",  unit = "player", display = "icon", group = "grp_missing", glow = true },
			{ name = "Moonfire",           query = "Moonfire",           trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 20, pandemic = 4, color = { 0.46, 0.72, 0.98, 1 } },
			{ name = "Innervate",          query = "Innervate",          trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns" },
		},
		procs = {
			{ name = "Clearcasting",       query = "16870",  trigger = "proc", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "starburst_top", overlayPos = "TOP",   color = { 0.55, 0.95, 0.65, 1 }, glow = true },
			{ name = "Nature's Grace",     query = "16886",  trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_nature",    overlayPos = "SIDES", color = { 0.40, 0.92, 0.48, 1 } },
			{ name = "Eclipse",            query = "408255", trigger = "buff", unit = "player", display = "overlay", group = "grp_procs", overlayArt = "arc_nature",    overlayPos = "LEFT",  color = { 0.98, 0.78, 0.25, 1 }, pipStyle = "pip_star", pipCount = 4, pipPos = "BOTTOM" },
		},
		balance = {
			{ name = "Insect Swarm",       query = "Insect Swarm",       trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, specOnly = "balance", color = { 0.58, 0.85, 0.35, 1 } },
			{ name = "Starfire",           query = "Starfire",           trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "balance" },
		},
		feral = {
			{ name = "Lacerate",           query = "1328617",            trigger = "debuff",   unit = "target", display = "bar",  group = "grp_dots", onlyMine = true, width = 180, height = 18, specOnly = "feral", color = { 0.88, 0.25, 0.22, 1 } },
			{ name = "Tiger's Fury",       query = "Tiger's Fury",       trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Shifting Power",     query = "1322605",            trigger = "buff",     unit = "player", display = "icon", group = "grp_buffs", specOnly = "feral" },
		},
		restoration = {
			{ name = "Wild Growth",        query = "408120",             trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", size = 38 },
			{ name = "Swiftmend",          query = "Swiftmend",          trigger = "cooldown", unit = "player", display = "icon", group = "grp_cooldowns", specOnly = "restoration" },
			{ name = "Rejuvenation",       query = "Rejuvenation",       trigger = "buff",     unit = "target", display = "bar",  group = "grp_buffs", onlyMine = true, width = 170, height = 18, color = { 0.38, 0.86, 0.45, 1 } },
		},
	},
}

-- Ready-made auras that follow no spell: a resource, a life, a swing, a cast, an enchant or a totem. Those of
-- the "common" bucket suit every class; a class's own are only for that class, with the marks its abilities ask for.
AE.TEMPLATE_GROUPS = {
	{ id = "grp_bars", name = L["Bars"], grow = "DOWN", spacing = 3, gridCols = 4, collapse = true, sortBy = "none", pos = { "CENTER", "CENTER", 0, -200 } },
}
do
	local function bar(name, trigger, color, opts)
		local t = { name = name, query = "", trigger = trigger, unit = "player", display = "bar", group = "grp_bars",
			width = 200, height = 16, color = color }
		for k, v in pairs(opts or {}) do t[k] = v end
		return t
	end
	local function power(name, powerType, color, marks, stances)
		return bar(name, "power", color, { powerType = powerType, marks = marks, stances = stances })
	end
	local function swing(name, hand, marks)
		return bar(name, "swing", hand == "off" and { 0.18, 0.72, 0.85, 1 } or { 0.25, 0.92, 0.42, 1 }, { swingHand = hand, height = 8, showName = false, marks = marks })
	end
	local function cast(name, unit, color, interruptOnly)
		return bar(name, "cast", color, { unit = unit, height = 20, interruptOnly = interruptOnly })
	end
	local function health(name, unit, color, marks, opts)
		local t = bar(name, "health", color, opts)
		t.unit, t.marks = unit, marks
		return t
	end
	-- Shown when the weapon has none, and in its last minute.
	local function enchant(name, hand)
		return { name = name, query = "", trigger = "enchant", unit = "player", display = "icon", group = "grp_missing", swingHand = hand,
			mode = "missing_or_expiring", pandemic = 60, glow = true }
	end
	local function totem(name, slot, color)
		return { name = name, query = "", trigger = "totem", unit = "player", display = "icon", group = "grp_buffs", totemSlot = slot, borderColor = color }
	end

	local MANA, RAGE, ENERGY, FOCUS = { 0.16, 0.50, 0.96, 1 }, { 0.88, 0.22, 0.22, 1 }, { 0.98, 0.84, 0.20, 1 }, { 0.95, 0.58, 0.18, 1 }
	local FOE, FRIEND = { 0.80, 0.26, 0.24, 1 }, { 0.30, 0.80, 0.40, 1 }
	local function mana() return power("Mana", 0, MANA) end
	local function myCast() return cast("My Cast", "player", { 0.35, 0.70, 1.00, 1 }) end
	local function targetCast() return cast("Target Cast", "target", { 0.95, 0.65, 0.20, 1 }, true) end
	-- Execute, Hammer of Wrath and Early Demise ask for a target under 20 %.
	local function targetHealth() return health("Target Health", "target", FOE, "20%") end
	local function petHealth() return health("Pet Health", "pet", FRIEND, "35%", { height = 10 }) end

	AE.COMMON_TEMPLATES = {
		targetCast(),
		cast("Focus Cast", "focus", { 0.72, 0.45, 0.95, 1 }, true),
		myCast(),
		targetHealth(),
		health("My Health", "player", FRIEND, "35%", { combatOnly = true }),
		swing("Main Hand Swing", "main"),
		enchant("Main Hand Enchant", "main"),
		enchant("Off Hand Enchant", "off"),
	}

	-- The marks are what the abilities cost (rage: Heroic Strike, Mortal Strike; energy: Eviscerate, Sinister Strike
	-- or Claw, Backstab or Shred) or the time they take (Slam) or leave (changing seal before the swing).
	local OWN = {
		WARRIOR = {
			general = { power("Rage", 1, RAGE, "15, 30"), targetHealth() },
			arms = { swing("Main Hand Swing", "main", "1.5") },
			fury = { swing("Main Hand Swing", "main"), swing("Off Hand Swing", "off") },
			protection = { swing("Main Hand Swing", "main") },
		},
		PALADIN = {
			general = { mana(), targetHealth() },
			holy = { myCast() },
			protection = { swing("Main Hand Swing", "main") },
			retribution = { swing("Main Hand Swing", "main", "0.4") },
		},
		HUNTER = {
			general = { mana(), swing("Ranged Swing", "ranged"), petHealth(), bar("Pet Focus", "power", FOCUS, { unit = "pet", powerType = 2, height = 10 }) },
			survival = { swing("Main Hand Swing", "main") },
		},
		ROGUE = {
			general = { power("Energy", 3, ENERGY, "35, 45, 60"), enchant("Main Hand Poison", "main"), enchant("Off Hand Poison", "off") },
			combat = { swing("Main Hand Swing", "main"), swing("Off Hand Swing", "off") },
		},
		PRIEST = {
			general = { mana(), targetHealth(), swing("Wand Swing", "ranged") },
			discipline = { myCast() },
			holy = { myCast() },
			shadow = { targetCast() },
		},
		SHAMAN = {
			general = {
				totem("Fire Totem", 1, { 0.95, 0.42, 0.16, 1 }), totem("Earth Totem", 2, { 0.62, 0.45, 0.25, 1 }),
				totem("Water Totem", 3, { 0.25, 0.60, 0.95, 1 }), totem("Air Totem", 4, { 0.75, 0.88, 0.95, 1 }),
				enchant("Main Hand Enchant", "main"),
			},
			elemental = { mana(), targetCast() },
			enhancement = { enchant("Off Hand Enchant", "off"), swing("Main Hand Swing", "main"), swing("Off Hand Swing", "off") },
			restoration = { mana(), myCast() },
		},
		MAGE = {
			general = { mana(), myCast(), targetCast(), swing("Wand Swing", "ranged") },
		},
		WARLOCK = {
			general = { mana(), myCast(), petHealth(), swing("Wand Swing", "ranged") },
			affliction = { targetCast() },
		},
		DRUID = {
			general = { mana() },
			balance = { myCast() },
			feral = { power("Energy", 3, ENERGY, "35, 45, 60", "cat"), power("Rage", 1, RAGE, "15", "bear") },
			restoration = { myCast() },
		},
	}
	for cls, buckets in pairs(OWN) do
		for key, list in pairs(buckets) do
			local bucket = AE.SPEC_TEMPLATES[cls][key]
			for _, tpl in ipairs(list) do
				tpl.classOnly = cls
				bucket[#bucket + 1] = tpl
			end
		end
	end
	for _, buckets in pairs(AE.SPEC_TEMPLATES) do buckets.common = AE.COMMON_TEMPLATES end
end

-- Preserve v1 AE.CLASS_TEMPLATES compatibility (>= 4 curated starter auras per class)
AE.CLASS_TEMPLATES = {}
for cls, buckets in pairs(AE.SPEC_TEMPLATES) do
	local list = {}
	for _, e in ipairs(buckets.general or {}) do list[#list + 1] = deepCopy(e) end
	for i, e in ipairs(buckets.procs or {}) do
		if i <= 2 then list[#list + 1] = deepCopy(e) end
	end
	local firstSpec = CLASS_SPECS[cls] and CLASS_SPECS[cls][1]
	if firstSpec and buckets[firstSpec] and buckets[firstSpec][1] then
		list[#list + 1] = deepCopy(buckets[firstSpec][1])
	end
	AE.CLASS_TEMPLATES[cls] = list
end

if ns.RegisterDefaults then
	ns.RegisterDefaults("auraStudio", {
		enabled = false,
		groups = deepCopy(AE.DEFAULT_GROUPS),
		items = {},
		pos = {},
		learned = {},
		schemaVersion = 2,
	})
end

local groupFrames = {}
local registeredMovers = {}
local nodes = {}
local nodeOrder = {}
local activeProcs = {}
local previewing = false
local pendingRebuild = false
local inFight = false
local soundHandles = {}
local runtimeTimer = nil
local stackTestCounts = {}
local castBaselines = {}
local swingData = {}
local cooldownWatchers = {} -- by aura: see watchCooldown
local layoutList = {}       -- the groups as of the last rebuild
local layoutDirty = true    -- an aura came or went since the groups were laid out

local function isSecret(v)
	local cc = CC()
	if cc and cc.IsSecret then return cc.IsSecret(v) end
	return _G.issecretvalue and _G.issecretvalue(v) or false
end

local function readable(v)
	if isSecret(v) then return nil end
	return v
end

local function inCombat()
	return (InCombatLockdown and InCombatLockdown()) or inFight or false
end

local function playerClass()
	if type(UnitClass) == "function" then
		local _, tok = UnitClass("player")
		if type(tok) == "string" and tok ~= "" then return tok end
	end
	return "WARRIOR"
end

local function pcallCall(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
end

local function traitsGroupTrees(treeID)
	local T = rawget(_G, "C_Traits")
	if not (T and T.GetGroupDisplayInfoByTreeID and type(treeID) == "number") then return nil end
	local shown = pcallCall(T.GetGroupDisplayInfoByTreeID, treeID)
	if type(shown) ~= "table" then return nil end
	local cols = {}
	for i, d in ipairs(shown) do
		local id = type(d) == "table" and readable(d.groupID) or nil
		local order = type(d) == "table" and readable(d.orderIndex) or nil
		if id ~= nil then
			cols[#cols + 1] = { id = id, order = type(order) == "number" and order or i, seq = i }
		end
	end
	if #cols ~= 3 then return nil end
	table.sort(cols, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.seq < b.seq
	end)
	local out = {}
	for i, c in ipairs(cols) do out[c.id] = i end
	return out
end

local function detectForeverTraitsSpecPoints(list)
	local T = rawget(_G, "C_Traits")
	if not (T and T.GetConfigInfo and T.GetTreeNodes and T.GetNodeInfo) then return nil end
	local C = ns.Compat
	local config = (C and C.TalentConfigs and (C.TalentConfigs())[1])
		or (C_ClassTalents and pcallCall(C_ClassTalents.GetActiveConfigID))
	if not config then return nil end
	local info = pcallCall(T.GetConfigInfo, config)
	local treeID = type(info) == "table" and type(info.treeIDs) == "table" and readable(info.treeIDs[1]) or nil
	if type(treeID) ~= "number" then return nil end
	local ids = pcallCall(T.GetTreeNodes, treeID)
	if type(ids) ~= "table" or not ids[1] then return nil end

	local groupCols = traitsGroupTrees(treeID)
	local pts = { 0, 0, 0 }
	local ungrouped, allMinX, allMaxX = {}, nil, nil
	for _, nid in ipairs(ids) do
		local ni = pcallCall(T.GetNodeInfo, config, nid)
		if type(ni) == "table" and readable(ni.isVisible) ~= false then
			local x = readable(ni.posX)
			if type(x) == "number" then
				allMinX = allMinX and min(allMinX, x) or x
				allMaxX = allMaxX and max(allMaxX, x) or x
			end
			local rank = readable(ni.activeRank) or readable(ni.ranksPurchased) or 0
			if type(rank) == "number" and rank > 0 then
				local col
				if groupCols and type(ni.groupIDs) == "table" then
					for _, gid in ipairs(ni.groupIDs) do
						col = groupCols[readable(gid)]
						if col then break end
					end
				end
				if col and pts[col] ~= nil then
					pts[col] = pts[col] + rank
				elseif type(x) == "number" then
					ungrouped[#ungrouped + 1] = { x = x, rank = rank }
				end
			end
		end
	end
	if #ungrouped > 0 and allMinX and allMaxX and allMaxX > allMinX then
		local span = allMaxX - allMinX
		for _, fn in ipairs(ungrouped) do
			local frac = (fn.x - allMinX) / span
			local col = (frac < 0.34 and 1) or (frac < 0.67 and 2) or 3
			pts[col] = pts[col] + fn.rank
		end
	end
	local bestIdx, bestPts = 1, 0
	for i = 1, 3 do
		if pts[i] > bestPts then
			bestPts = pts[i]
			bestIdx = i
		end
	end
	if bestPts > 0 and list[bestIdx] then
		return pts, list[bestIdx]
	end
	return pts, nil
end

function AE.DetectPlayerSpecPoints()
	local cls = playerClass()
	local list = CLASS_SPECS[cls] or {}
	local pts, specKey = detectForeverTraitsSpecPoints(list)
	if specKey then return pts, specKey end
	if type(GetPrimaryTalentTree) == "function" then
		local ok, idx = pcall(GetPrimaryTalentTree)
		if ok and type(idx) == "number" and idx >= 1 and list[idx] then
			return pts or { 0, 0, 0 }, list[idx]
		end
	end
	if type(GetSpecialization) == "function" then
		local ok, idx = pcall(GetSpecialization)
		if ok and type(idx) == "number" and idx >= 1 and list[idx] then
			return pts or { 0, 0, 0 }, list[idx]
		end
	end
	if type(GetNumTalentTabs) == "function" and type(GetTalentTabInfo) == "function" then
		local tabPts = { 0, 0, 0 }
		local bestIdx, bestPts = 1, -1
		local n = GetNumTalentTabs() or 0
		for i = 1, n do
			local _, _, _, _, pointsSpent = GetTalentTabInfo(i)
			if type(pointsSpent) == "number" then
				tabPts[i] = pointsSpent
				if pointsSpent > bestPts then
					bestPts = pointsSpent
					bestIdx = i
				end
			end
		end
		if bestPts > 0 and list[bestIdx] then return tabPts, list[bestIdx] end
	end
	return pts or { 0, 0, 0 }, list[1] or ""
end

function AE.DetectPlayerSpec()
	local _, specKey = AE.DetectPlayerSpecPoints()
	return specKey
end

local function isEnabled()
	return ns.Get and ns.Get("auraStudio.enabled") == true
end

function AE.IsEnabled()
	return isEnabled()
end

function AE.SetEnabled(on)
	if not ns.Set then return end
	ns.Set("auraStudio.enabled", on and true or false)
end

local function clamp(v, lo, hi)
	v = tonumber(v) or lo
	return max(lo, min(hi, v))
end

local idSeq = 0

local function nextID(prefix)
	idSeq = idSeq + 1
	return string.format("%s_%d_%d_%d", prefix, math.floor((GetTime and GetTime() or 0) * 1000) % 1000000, idSeq, math.random(100, 999))
end

local function copyColor(c, def)
	if type(c) ~= "table" then return def and deepCopy(def) or nil end
	return { tonumber(c[1]) or 1, tonumber(c[2]) or 1, tonumber(c[3]) or 1, tonumber(c[4]) or 1 }
end

function AE.NormalizeGroup(raw)
	raw = type(raw) == "table" and raw or {}
	local id = type(raw.id) == "string" and raw.id ~= "" and raw.id or nextID("grp")
	local grow = type(raw.grow) == "string" and VALID_GROW[raw.grow] and raw.grow or "RIGHT"
	local pos = type(raw.pos) == "table" and type(raw.pos[1]) == "string"
		and { raw.pos[1], raw.pos[2] or raw.pos[1], tonumber(raw.pos[3]) or 0, tonumber(raw.pos[4]) or 0 }
		or { "CENTER", "CENTER", 0, 0 }
	local sortBy = (raw.sortBy == "order" or raw.sortBy == "name") and raw.sortBy or "none"
	local cls = type(raw.classOnly) == "string" and raw.classOnly ~= "" and raw.classOnly:upper() or nil
	return {
		id = id,
		name = type(raw.name) == "string" and raw.name ~= "" and raw.name or id,
		parent = type(raw.parent) == "string" and raw.parent or "",
		classOnly = cls,
		grow = grow,
		spacing = clamp(raw.spacing or 6, 0, 48),
		gridCols = floor(clamp(raw.gridCols or 4, 1, 12)),
		collapse = raw.collapse ~= false,
		sortBy = sortBy,
		pos = pos,
	}
end

-- What the screen calls an aura: the name its spell resolved to, else its own, in the client's language.
local function auraLabel(it, resolved)
	return ns.AuraClassKits.AuraLabel(resolved and resolved.name or it.name, it.query)
end

local MAX_MARKS = 5
-- The marks of a bar as written ("0.4, 1.5, 30%"): a number counts in the bar's own unit (seconds left, an
-- amount of power, percent of health); with % it is a share of the bar.
function AE.ParseMarks(text)
	local marks = {}
	if type(text) ~= "string" then return marks end
	text = text:gsub("%f[%d]0,(%d)", "0.%1") -- "0,4", as many languages write it
	for number, percent in text:gmatch("(%d*%.?%d+)%s*(%%?)") do
		local value, share = floor(tonumber(number) * 100 + 0.5) / 100, percent == "%"
		if #marks < MAX_MARKS and value > 0 and not (share and value >= 100) then
			marks[#marks + 1] = { value = value, share = share }
		end
	end
	return marks
end

local function marksText(text)
	local out = AE.ParseMarks(text)
	for i, m in ipairs(out) do out[i] = ("%g"):format(m.value) .. (m.share and "%" or "") end
	return table.concat(out, ", ")
end

function AE.NormalizeItem(raw)
	raw = type(raw) == "table" and raw or {}
	local id = type(raw.id) == "string" and raw.id ~= "" and raw.id or nextID("aura")
	local trig = type(raw.trigger) == "string" and VALID_TRIGGERS[raw.trigger] and raw.trigger or "buff"
	local unit = (raw.unit == "target" or raw.unit == "focus" or raw.unit == "pet") and raw.unit or "player"
	local disp = type(raw.display) == "string" and VALID_DISPLAYS[raw.display] and raw.display or "icon"
	local query = raw.query ~= nil and tostring(raw.query) or ""
	local name = type(raw.name) == "string" and raw.name ~= "" and raw.name
		or (query ~= "" and query or (L["New Aura"] or "New Aura"))
	local mode = MODE_TRIGGERS[trig] and (raw.mode == "missing_or_expiring" or raw.mode == "always") and raw.mode or "normal"
	local glowStyle = type(raw.glowStyle) == "string" and VALID_GLOW[raw.glowStyle] and raw.glowStyle or "border"
	local oPos = (raw.overlayPos == "TOP" or raw.overlayPos == "BOTTOM" or raw.overlayPos == "LEFT"
		or raw.overlayPos == "RIGHT" or raw.overlayPos == "SIDES") and raw.overlayPos or "TOP"
	local pPos = (raw.pipPos == "TOP" or raw.pipPos == "BOTTOM" or raw.pipPos == "LEFT" or raw.pipPos == "RIGHT")
		and raw.pipPos or "BOTTOM"
	local art = Art()
	local defaultOverlay = art and art.OVERLAYS[1] and art.OVERLAYS[1].key or "arc_flame"
	local defaultPip = art and art.PIPS[1] and art.PIPS[1].key or "pip_dot"

	local cs
	if type(raw.castSignal) == "table" and tonumber(raw.castSignal.spell) then
		cs = {
			spell = tonumber(raw.castSignal.spell),
			perStack = tonumber(raw.castSignal.perStack) or 0.2,
			maxStacks = floor(clamp(raw.castSignal.maxStacks or 5, 1, 20)),
		}
	end

	local out = {
		id = id,
		name = name,
		enabled = raw.enabled ~= false,
		query = query,
		exactID = raw.exactID == true,
		trigger = trig,
		unit = unit,
		onlyMine = raw.onlyMine == true,
		swingHand = (raw.swingHand == "off" or raw.swingHand == "ranged") and raw.swingHand or "main",
		display = disp,
		size = clamp(raw.size or 36, 8, 200),
		width = clamp(raw.width or 170, 8, 600),
		height = clamp(raw.height or 20, 2, 120),
		iconHeight = (tonumber(raw.iconHeight) and tonumber(raw.iconHeight) > 0) and clamp(raw.iconHeight, 4, 200) or 0,
		offsetX = tonumber(raw.offsetX) or 0,
		offsetY = tonumber(raw.offsetY) or 0,
		layerOffset = floor(clamp(raw.layerOffset or 0, 0, 32)),
		selfPoint = (type(raw.selfPoint) == "string" and VALID_POINTS[raw.selfPoint]) and raw.selfPoint or "CENTER",
		anchorPoint = (type(raw.anchorPoint) == "string" and VALID_POINTS[raw.anchorPoint]) and raw.anchorPoint or "CENTER",
		showIcon = raw.showIcon ~= false,
		showName = raw.showName ~= false,
		showTimer = raw.showTimer ~= false,
		showStacks = raw.showStacks ~= false,
		showSwipe = raw.showSwipe ~= false,
		customIcon = (type(raw.customIcon) == "number" and raw.customIcon > 0 and floor(raw.customIcon))
			or (type(raw.customIcon) == "string" and raw.customIcon ~= "" and raw.customIcon) or nil,
		innerBorderColor = copyColor(raw.innerBorderColor),
		borderColor = copyColor(raw.borderColor),
		color = copyColor(raw.color),
		bgColor = copyColor(raw.bgColor),
		interruptOnly = raw.interruptOnly == true,
		totemSlot = floor(clamp(raw.totemSlot or 0, 0, 4)),
		marks = marksText(raw.marks),
		pandemic = clamp(raw.pandemic or 0, 0, trig == "enchant" and 600 or 30),
		pandemicColor = copyColor(raw.pandemicColor, { 1, 0.25, 0.15, 1 }),
		tenthsThreshold = clamp(raw.tenthsThreshold or 3, 0, 15),
		glow = raw.glow == true,
		glowStyle = glowStyle,
		glowColor = copyColor(raw.glowColor),
		glowLines = floor(clamp(raw.glowLines or 0, 0, 32)),
		glowThickness = clamp(raw.glowThickness or 0, 0, 8),
		sound = raw.sound == true,
		soundKit = AE.SOUND_KITS[raw.soundKit] ~= nil and raw.soundKit or "default",
		combatOnly = raw.combatOnly == true,
		outOfCombatOnly = raw.outOfCombatOnly == true,
		classOnly = type(raw.classOnly) == "string" and raw.classOnly ~= "" and raw.classOnly or nil,
		specOnly = type(raw.specOnly) == "string" and raw.specOnly ~= "" and raw.specOnly or "",
		talentSpellID = floor(max(0, tonumber(raw.talentSpellID) or 0)),
		knownSpellID = floor(max(0, tonumber(raw.knownSpellID) or 0)),
		notKnownSpellID = floor(max(0, tonumber(raw.notKnownSpellID) or 0)),
		exactKnown = raw.exactKnown == true,
		raceOnly = type(raw.raceOnly) == "string" and raw.raceOnly ~= "" and raw.raceOnly or "",
		instanceOnly = (raw.instanceOnly == "any" or raw.instanceOnly == "party"
			or raw.instanceOnly == "raid" or raw.instanceOnly == "pvp") and raw.instanceOnly or "",
		stanceOnly = floor(clamp(raw.stanceOnly or 0, 0, 6)),
		stances = type(raw.stances) == "string" and raw.stances ~= "" and raw.stances or "",
		group = type(raw.group) == "string" and raw.group or "",
		mode = mode,
		dispelType = (raw.dispelType == "Magic" or raw.dispelType == "Curse"
			or raw.dispelType == "Disease" or raw.dispelType == "Poison") and raw.dispelType or "",
		stealable = raw.stealable == true,
		bossOnly = raw.bossOnly == true,
		minStacks = floor(clamp(raw.minStacks or 0, 0, 20)),
		rangeCheck = raw.rangeCheck == true,
		queuedCheck = raw.queuedCheck == true,
		auraQuery = type(raw.auraQuery) == "string" and raw.auraQuery or "",
		auraUnit = (raw.auraUnit == "target" or raw.auraUnit == "focus" or raw.auraUnit == "pet") and raw.auraUnit or "player",
		auraOnlyMine = raw.auraOnlyMine == true,
		auraDebuff = raw.auraDebuff == true,
		activeBorderColor = copyColor(raw.activeBorderColor),
		multiSlot = raw.multiSlot == true,
		maxSlots = floor(clamp(raw.maxSlots or 6, 1, 12)),
		powerGate = (raw.powerGate == ">=" or raw.powerGate == "<=") and raw.powerGate or "",
		powerThreshold = clamp(raw.powerThreshold or 50, 1, 100),
		powerType = floor(clamp(tonumber(raw.powerType) or 0, -1, 4)),
		healthGate = (raw.healthGate == ">=" or raw.healthGate == "<=") and raw.healthGate or "",
		healthThreshold = clamp(raw.healthThreshold or 35, 1, 100),
		desaturateInactive = raw.desaturateInactive ~= false,
		itemID = floor(max(0, tonumber(raw.itemID) or 0)),
		castSignal = cs,
		textFormat = type(raw.textFormat) == "string" and raw.textFormat ~= "" and raw.textFormat or "%p",
		fontSize = clamp(raw.fontSize or 14, 9, 36),
		barReverse = raw.barReverse == true,
		barElapsed = raw.barElapsed == true,
		barVertical = raw.barVertical == true,
		showOnCooldown = raw.showOnCooldown == true,
		showOnReady = raw.showOnReady == true and raw.showOnCooldown ~= true,
		iconZoom = clamp(raw.iconZoom or 0, 0, 0.5),
		glowBorder = raw.glowBorder == true,
		maxStacks = floor(clamp(raw.maxStacks or 0, 0, 20)),
		missingQuery = type(raw.missingQuery) == "string" and raw.missingQuery or "",
		missingExactID = raw.missingExactID == true,
		overlayArt = type(raw.overlayArt) == "string" and raw.overlayArt ~= "" and raw.overlayArt or defaultOverlay,
		overlayPos = oPos,
		overlayScale = clamp(raw.overlayScale or 1.0, 0.4, 2.0),
		overlayRotate = (floor(tonumber(raw.overlayRotate) or 0) % 360),
		overlayPulse = raw.overlayPulse ~= false,
		overlayTimer = raw.overlayTimer ~= false,
		pipStyle = type(raw.pipStyle) == "string" and raw.pipStyle ~= "" and raw.pipStyle or defaultPip,
		pipCount = floor(clamp(raw.pipCount or 0, 0, 5)),
		pipPos = pPos,
	}
	return out
end

-- The spells an aura is about, with the name and icon it shows: an item has its own.
function AE.ResolveItem(it)
	if it.trigger == "item_cd" and it.itemID > 0 then
		return { ids = {}, idSet = {}, name = it.name, icon = ns.Compat.ItemIcon(it.itemID) or 134400 }
	end
	if TIMED_TRIGGERS[it.trigger] then
		local icon = 135856 -- Counterspell's
		if it.trigger == "totem" then icon = AE.TOTEM_ICONS[it.totemSlot]
		elseif it.trigger == "enchant" then icon = AE.WeaponIcon(it.swingHand) end
		return { ids = {}, idSet = {}, name = it.name, icon = icon }
	end
	local si = SI()
	local resolved = si and si.Resolve(it.query ~= "" and it.query or it.name, it.exactID)
	local icon = it.trigger == "swing" and AE.WeaponIcon(it.swingHand) or it.trigger == "health" and HEALTH_ICON
		or it.trigger == "power" and POWER_ICONS[it.powerType]
	-- A bar named after what it measures, not after a spell, still has an icon.
	if icon and not (resolved and resolved.icon and resolved.icon ~= 134400) then
		return { ids = {}, idSet = {}, name = it.name, icon = icon }
	end
	return resolved or { ids = {}, idSet = {}, name = it.name, icon = 134400 }
end

function AE.GetGroups()
	local raw = ns.Get and ns.Get("auraStudio.groups")
	if type(raw) ~= "table" or #raw == 0 then
		raw = deepCopy(AE.DEFAULT_GROUPS)
	end
	local seen = {}
	local out = {}
	for _, g in ipairs(raw) do
		local ng = AE.NormalizeGroup(g)
		if not seen[ng.id] then
			seen[ng.id] = true
			out[#out + 1] = ng
		end
	end
	return out
end

function AE.GetGroup(id)
	for _, g in ipairs(AE.GetGroups()) do
		if g.id == id then return g end
	end
	return nil
end

function AE.SaveGroup(group)
	if not ns.Set then return nil end
	local ng = AE.NormalizeGroup(group)
	local groups = AE.GetGroups()
	local replaced = false
	for i, g in ipairs(groups) do
		if g.id == ng.id then
			groups[i] = ng
			replaced = true
			break
		end
	end
	if not replaced then groups[#groups + 1] = ng end
	ns.Set("auraStudio.groups", groups)
	return ng
end

function AE.SaveGroups(list)
	if not ns.Set or type(list) ~= "table" then return {} end
	local groups = AE.GetGroups()
	local idxByID = {}
	for i, g in ipairs(groups) do idxByID[g.id] = i end
	local ids = {}
	for _, raw in ipairs(list) do
		local ng = AE.NormalizeGroup(raw)
		local pos = idxByID[ng.id]
		if pos then
			groups[pos] = ng
		else
			groups[#groups + 1] = ng
			idxByID[ng.id] = #groups
		end
		ids[#ids + 1] = ng.id
	end
	ns.Set("auraStudio.groups", groups)
	return ids
end

function AE.GetChildGroups(parentID)
	local out = {}
	if type(parentID) ~= "string" or parentID == "" then return out end
	for _, g in ipairs(AE.GetGroups()) do
		if g.parent == parentID then out[#out + 1] = g end
	end
	return out
end

function AE.DeleteGroup(id, deleteItems)
	if not (ns.Set and id ~= nil) then return false end
	if id == "" then
		if not deleteItems then return false end
		local items = AE.GetItems()
		local kept = {}
		local removedAny = false
		for _, it in ipairs(items) do
			if (it.group or "") == "" then
				removedAny = true
			else
				kept[#kept + 1] = it
			end
		end
		if removedAny then ns.Set("auraStudio.items", kept) end
		return removedAny
	end

	local groups = AE.GetGroups()
	local removedSet = { [id] = true }
	if deleteItems then
		local added = true
		while added do
			added = false
			for _, g in ipairs(groups) do
				if not removedSet[g.id] and g.parent ~= "" and removedSet[g.parent] then
					removedSet[g.id] = true
					added = true
				end
			end
		end
	end

	local filtered = {}
	local removed, groupsChanged = false, false
	for _, g in ipairs(groups) do
		if removedSet[g.id] then
			removed = true
			groupsChanged = true
		else
			if not deleteItems and g.parent == id then
				g.parent = ""
				groupsChanged = true
			end
			filtered[#filtered + 1] = g
		end
	end
	local items = AE.GetItems()
	local kept, itemsChanged = {}, false
	for _, it in ipairs(items) do
		if removedSet[it.group] then
			itemsChanged = true
			if not deleteItems then
				it.group = ""
				kept[#kept + 1] = it
			end
		else
			kept[#kept + 1] = it
		end
	end
	if not removed and not (deleteItems and itemsChanged) then return false end
	if itemsChanged then ns.Set("auraStudio.items", kept) end
	if groupsChanged then ns.Set("auraStudio.groups", filtered) end
	return true
end

function AE.GetItems()
	local raw = ns.Get and ns.Get("auraStudio.items")
	if type(raw) ~= "table" then return {} end
	local out = {}
	for _, item in ipairs(raw) do
		out[#out + 1] = AE.NormalizeItem(item)
	end
	return out
end

function AE.GetItem(id)
	for _, it in ipairs(AE.GetItems()) do
		if it.id == id then return it end
	end
	return nil
end

function AE.SaveItem(item)
	if not ns.Set then return nil end
	local ni = AE.NormalizeItem(item)
	local items = AE.GetItems()
	local replaced = false
	for i, it in ipairs(items) do
		if it.id == ni.id then
			items[i] = ni
			replaced = true
			break
		end
	end
	if not replaced then items[#items + 1] = ni end
	ns.Set("auraStudio.items", items)
	return ni
end

function AE.SaveItems(list)
	if not ns.Set or type(list) ~= "table" then return {} end
	local items = AE.GetItems()
	local idxByID = {}
	for i, it in ipairs(items) do
		idxByID[it.id] = i
	end
	local ids = {}
	for _, raw in ipairs(list) do
		local ni = AE.NormalizeItem(raw)
		local pos = idxByID[ni.id]
		if pos then
			items[pos] = ni
		else
			items[#items + 1] = ni
			idxByID[ni.id] = #items
		end
		ids[#ids + 1] = ni.id
	end
	ns.Set("auraStudio.items", items)
	return ids
end

function AE.DuplicateItem(id)
	local orig = AE.GetItem(id)
	if not orig then return nil end
	local clone = deepCopy(orig)
	clone.id = nextID("aura")
	clone.name = auraLabel(orig) .. " (" .. (L["Copy"] or "Copy") .. ")"
	return AE.SaveItem(clone)
end

function AE.DeleteItem(id)
	if not (ns.Set and id) then return false end
	local items = AE.GetItems()
	local kept = {}
	local removed = false
	for _, it in ipairs(items) do
		if it.id == id then removed = true else kept[#kept + 1] = it end
	end
	if removed then ns.Set("auraStudio.items", kept) end
	return removed
end

-- One place earlier (-1) or later (1) in its group. A group ordered by name keeps the order it had on screen,
-- and is no longer ordered by name.
function AE.MoveItem(id, delta)
	local it = AE.GetItem(id)
	if not (ns.Set and it) then return false end
	local items, places, members = AE.GetItems(), {}, {}
	for i, other in ipairs(items) do
		if other.group == it.group then
			places[#places + 1] = i
			members[#members + 1] = other
		end
	end
	local group = AE.GetGroup(it.group)
	local byName = group and group.sortBy == "name"
	if byName then table.sort(members, function(a, b) return a.name < b.name end) end
	local at
	for i, other in ipairs(members) do if other.id == id then at = i end end
	local to = at + delta
	if not members[to] then return false end
	members[at], members[to] = members[to], members[at]
	for i, place in ipairs(places) do items[place] = members[i] end
	if byName then
		group.sortBy = "none"
		AE.SaveGroup(group)
	end
	ns.Set("auraStudio.items", items)
	return true
end

-- The groups with no aura in them nor in the groups they hold.
function AE.EmptyGroups()
	local saved = ns.Get and ns.Get("auraStudio.groups")
	if type(saved) ~= "table" or #saved == 0 then return {}, {} end
	local groups, parent, used = AE.GetGroups(), {}, {}
	for _, g in ipairs(groups) do parent[g.id] = g.parent end
	for _, it in ipairs(AE.GetItems()) do
		local id = it.group
		while id and id ~= "" and not used[id] do
			used[id] = true
			id = parent[id]
		end
	end
	local empty, kept = {}, {}
	for _, g in ipairs(groups) do
		local list = used[g.id] and kept or empty
		list[#list + 1] = g
	end
	return empty, kept
end

function AE.DeleteEmptyGroups()
	local empty, kept = AE.EmptyGroups()
	if #empty > 0 and ns.Set then ns.Set("auraStudio.groups", kept) end
	return #empty
end

function AE.ToggleItem(id, on)
	local it = AE.GetItem(id)
	if not it then return nil end
	it.enabled = on and true or false
	return AE.SaveItem(it)
end

-- A ready-made aura of a group the player deleted brings the group back: without it, it would be on its own.
local function restoreDefaultGroup(id)
	if id == "" or AE.GetGroup(id) then return end
	for _, list in ipairs({ AE.DEFAULT_GROUPS, AE.TEMPLATE_GROUPS }) do
		for _, g in ipairs(list) do
			if g.id == id then AE.SaveGroup(deepCopy(g)) return end
		end
	end
end

-- What tells a ready-made aura from another: its spell, or what it measures when it follows none.
local MEASURING_TRIGGERS = { enchant = true, cast = true, totem = true, power = true, health = true, swing = true }
local function templateKey(it)
	local key = it.trigger .. ":" .. it.query
	if not MEASURING_TRIGGERS[it.trigger] then return key end
	return table.concat({ key, it.unit, it.swingHand, it.totemSlot, it.powerType }, ":")
end

local function appendTemplates(list, replaceExisting)
	if not ns.Set then return 0 end
	local items = replaceExisting and {} or AE.GetItems()
	local existing = {}
	-- One for every class stands for the same one of any class.
	for _, it in ipairs(items) do
		existing[templateKey(it) .. (MEASURING_TRIGGERS[it.trigger] and it.classOnly or "")] = true
	end
	local added = 0
	for _, tpl in ipairs(list or {}) do
		local row = AE.NormalizeItem(tpl)
		local key = templateKey(row)
		if not (existing[key] or existing[key .. (row.classOnly or playerClass())]) then
			row.id = nextID("tpl")
			restoreDefaultGroup(row.group)
			items[#items + 1] = row
			existing[key .. (MEASURING_TRIGGERS[row.trigger] and row.classOnly or "")] = true
			added = added + 1
		end
	end
	ns.Set("auraStudio.items", items)
	return added
end

function AE.LoadClassTemplate(classToken, replaceExisting)
	local cls = (classToken and classToken ~= "") and classToken or playerClass()
	local list = AE.CLASS_TEMPLATES[cls] or AE.CLASS_TEMPLATES.WARRIOR
	return appendTemplates(list, replaceExisting)
end

function AE.GetTemplateCatalog(classToken)
	local cls = (classToken and classToken ~= "") and classToken or playerClass()
	local buckets = AE.SPEC_TEMPLATES[cls] or AE.SPEC_TEMPLATES.WARRIOR
	local specs = CLASS_SPECS[cls] or {}
	return {
		class = cls,
		specs = specs,
		buckets = buckets,
	}
end

function AE.LoadSpecTemplate(classToken, specKey, replaceExisting)
	local cls = (classToken and classToken ~= "") and classToken or playerClass()
	local buckets = AE.SPEC_TEMPLATES[cls] or AE.SPEC_TEMPLATES.WARRIOR
	local key = (specKey and specKey ~= "") and specKey or "general"
	local list
	if key == "all" then
		list = {}
		for _, section in ipairs({ "general", "procs", (CLASS_SPECS[cls] or {})[1], (CLASS_SPECS[cls] or {})[2], (CLASS_SPECS[cls] or {})[3] }) do
			for _, tpl in ipairs(buckets[section] or {}) do list[#list + 1] = tpl end
		end
	else
		list = buckets[key] or buckets.general
	end
	return appendTemplates(list, replaceExisting)
end

function AE.AddTemplateAura(templateEntry)
	if type(templateEntry) ~= "table" then return nil end
	local row = AE.NormalizeItem(deepCopy(templateEntry))
	row.id = nextID("tpl")
	restoreDefaultGroup(row.group)
	return AE.SaveItem(row)
end

local LEGACY_FLAT_KIT_IDS = {
	grp_kit_buffs = true,
	grp_kit_target = true,
	grp_kit_primary = true,
	grp_kit_bars = true,
	grp_kit_secondary = true,
	grp_kit_procs = true,
}

-- Whether a group belongs to the kit of the class with this slug ("paladin").
local function isKitGroup(gid, slug)
	if type(gid) ~= "string" then return false end
	local prefix = "grp_kit_" .. slug
	return gid == prefix or gid:sub(1, #prefix + 1) == (prefix .. "_") or LEGACY_FLAT_KIT_IDS[gid] == true
end

-- Does the player already have (part of) this class's kit, which LoadClassKit(class, true) replaces?
function AE.HasClassKit(classToken)
	local slug = ((classToken and classToken ~= "") and classToken or playerClass()):lower()
	for _, g in ipairs(AE.GetGroups()) do
		if isKitGroup(g.id, slug) or isKitGroup(g.parent, slug) then return true end
	end
	local itemPrefix = "kit_" .. slug .. "_"
	for _, it in ipairs(AE.GetItems()) do
		if LEGACY_FLAT_KIT_IDS[it.group] or (type(it.id) == "string" and it.id:sub(1, #itemPrefix) == itemPrefix) then return true end
	end
	return false
end

function AE.LoadClassKit(classToken, replaceExisting)
	local K = ns.AuraClassKits
	if not (K and K.Build and ns.Set) then return 0, 0 end
	local cls = (classToken and classToken ~= "") and classToken or playerClass()
	local kit = K.Build(cls)
	if not (kit and kit.groups and kit.items) then return 0, 0 end

	local slug = cls:lower()
	local function isTargetClassGroup(gid) return isKitGroup(gid, slug) end

	if replaceExisting then
		local existingGroups = AE.GetGroups()
		local removedSet = {}
		for _, g in ipairs(existingGroups) do
			if isTargetClassGroup(g.id) or isTargetClassGroup(g.parent) then
				removedSet[g.id] = true
			end
		end
		local keptGroups = {}
		for _, g in ipairs(existingGroups) do
			if not removedSet[g.id] then
				keptGroups[#keptGroups + 1] = g
			end
		end
		local itemPrefix = "kit_" .. slug .. "_"
		local keptItems = {}
		for _, it in ipairs(AE.GetItems()) do
			local gid = it.group
			local isOldTargetItem = removedSet[gid] or LEGACY_FLAT_KIT_IDS[gid]
				or (type(it.id) == "string" and it.id:sub(1, #itemPrefix) == itemPrefix)
			if not isOldTargetItem then
				keptItems[#keptItems + 1] = it
			end
		end
		-- The auras first: without their groups they would show on their own for a moment.
		ns.Set("auraStudio.items", keptItems)
		ns.Set("auraStudio.groups", keptGroups)
	end

	AE.SaveGroups(kit.groups)
	for _, it in ipairs(kit.items) do
		it.classOnly = cls
	end
	local itemIDs = AE.SaveItems(kit.items)
	if not AE.IsEnabled() then
		AE.SetEnabled(true)
	end
	return #(itemIDs or {}), #kit.groups
end

function AE.PreviewSound(soundKey)
	local kit = AE.SOUND_KITS[soundKey or "default"] or AE.SOUND_KITS.default
	if kit and kit > 0 and type(PlaySound) == "function" then
		pcall(PlaySound, kit, "Master")
	end
	return kit
end

function AE.StartStackTest(itemID)
	local it = itemID and AE.GetItem(itemID)
	if not it then return 0 end
	local maxS = max(1, tonumber(it.pipCount) or (it.castSignal and it.castSignal.maxStacks) or 5)
	local nextS = ((stackTestCounts[itemID] or 0) % maxS) + 1
	stackTestCounts[itemID] = nextS
	if nodes[itemID] and nodes[itemID]._visual then
		AE._updatePipState(nodes[itemID], nextS)
	end
	return nextS
end

-- Sound handle management (never persist secret handles)
local function clearSounds()
	if not (C_UnitAuras and C_UnitAuras.RemoveAuraSound) then
		soundHandles = {}
		return
	end
	for _, h in ipairs(soundHandles) do
		pcall(C_UnitAuras.RemoveAuraSound, h)
	end
	soundHandles = {}
end

local function buildSpellIDSet(resolved)
	if not (resolved and resolved.ids and #resolved.ids > 0) then return nil end
	local set = {}
	for _, sid in ipairs(resolved.ids) do
		if type(sid) == "number" and sid > 0 then
			set[sid] = true
		end
	end
	if next(set) == nil then return nil end
	return set
end

local function filterForItem(it)
	if it.trigger == "debuff" then
		return it.onlyMine and "HARMFUL|PLAYER" or "HARMFUL"
	end
	return it.onlyMine and "HELPFUL|PLAYER" or "HELPFUL"
end

-- A buff's sound is the client's to play, since the addon may not know in a fight that it came: one
-- registration per spell. The rest play when their aura shows (soundOnShow).
local AURA_SOUND_TRIGGERS = { buff = "Added", debuff = "Added", missing = "Removed" }

local function registerSounds(nodeList)
	clearSounds()
	local add = C_UnitAuras and C_UnitAuras.AddAuraSound
	local en = rawget(_G, "Enum")
	local when = en and en.UnitAuraSoundTrigger
	if not (type(add) == "function" and when) then return end
	for _, nd in ipairs(nodeList) do
		local it = nd.item
		local file = it.sound and AE.SOUND_FILES[it.soundKit]
		local trigger = AURA_SOUND_TRIGGERS[it.mode == "missing_or_expiring" and "missing" or it.trigger]
		trigger = trigger and when[trigger]
		if file and trigger ~= nil and nd.loadable then
			for _, sid in ipairs(nd.resolved.ids or {}) do
				local ok, handle = pcall(add, trigger, {
					unitToken = it.unit, spellID = sid, soundFileID = file,
					outputChannel = "Master", throttleSeconds = 0.5,
				})
				if ok and isSecret(handle) then
					-- One that cannot be kept could never be taken back.
					pcall(C_UnitAuras.RemoveAuraSound, handle)
				elseif ok and type(handle) == "number" then
					soundHandles[#soundHandles + 1] = handle
				end
			end
		end
	end
end

local function soundOnShow(node)
	local it = node.item
	if not it.sound or previewing or not node._built or AURA_SOUND_TRIGGERS[it.trigger] then return end
	if node._fixed ~= nil then return end -- a cast that may not be one to interrupt: only the client knows
	local kit = AE.SOUND_KITS[it.soundKit]
	if kit and kit > 0 and type(PlaySound) == "function" then pcall(PlaySound, kit, "Master") end
end

local function buildCandidateFilters(it, resolved)
	local f = {}
	local idSet = buildSpellIDSet(resolved)
	if idSet then
		f.includeSpellIDs = idSet
	end
	if it.dispelType and it.dispelType ~= "" then
		f.includeDispelTypes = { [it.dispelType] = true }
	end
	if it.stealable then
		f.isStealable = true
	end
	if it.bossOnly then
		f.isBossAura = true
	end
	return f
end

-- Dimensions & Position persistence
local function itemDimensions(it)
	if it.display == "bar" then return it.width, it.height end
	if it.display == "text" then return max(60, it.width * 0.7), max(22, it.fontSize + 8) end
	if it.display == "overlay" then
		local sc = it.overlayScale or 1
		if it.overlayPos == "LEFT" or it.overlayPos == "RIGHT" or it.overlayPos == "SIDES" then
			local w = floor(96 * sc + 0.5)
			return (it.overlayPos == "SIDES" and w * 2 + 12 or w), floor(140 * sc + 0.5)
		end
		return floor(160 * sc + 0.5), floor(88 * sc + 0.5)
	end
	local h = (it.display == "icon" and it.iconHeight and it.iconHeight > 0) and it.iconHeight or it.size
	return it.size, h
end

local function posForGroup(g)
	local saved = ns.Get and ns.Get("auraStudio.pos." .. g.id)
	if type(saved) == "table" and type(saved.point) == "string" then
		return saved.point, saved.relPoint or saved.point, saved.x or 0, saved.y or 0
	end
	if type(g.pos) == "table" and type(g.pos[1]) == "string" then
		return g.pos[1], g.pos[2] or g.pos[1], g.pos[3] or 0, g.pos[4] or 0
	end
	return "CENTER", "CENTER", 0, 0
end

local function posForItem(id)
	local saved = ns.Get and ns.Get("auraStudio.pos." .. id)
	if type(saved) == "table" and type(saved.point) == "string" then
		return saved.point, saved.relPoint or saved.point, saved.x or 0, saved.y or 0
	end
	return "CENTER", "CENTER", 0, 0
end

local function registerAuraMover(spec)
	if not (ns.Movers and ns.Movers.Register) then return end
	local tag = tostring(spec.label or "") .. "|" .. tostring(spec.category or "")
	if registeredMovers[spec.key] == tag then return end
	registeredMovers[spec.key] = tag
	ns.Movers.Register(spec)
end

local function groupHasActiveClassItems(gid)
	local g = AE.GetGroup(gid)
	if not g then return false end
	local curCls = playerClass()
	if g.classOnly and g.classOnly ~= curCls then return false end
	for _, cg in ipairs(AE.GetGroups()) do
		if cg.parent == gid then return false end
	end
	for _, it in ipairs(AE.GetItems()) do
		if it.enabled and it.group == gid and (not it.classOnly or it.classOnly == curCls) then
			return true
		end
	end
	return false
end

local function groupFallbackSize(g, gid)
	local maxW, maxH, totalW = 0, 0, 0
	local curCls = playerClass()
	local count = 0
	local gap = g and g.spacing or 4
	for _, it in ipairs(AE.GetItems()) do
		if it.enabled and it.group == gid and (not it.classOnly or it.classOnly == curCls) then
			local iw, ih = itemDimensions(it)
			if it.multiSlot then
				local slots = it.maxSlots or 6
				iw = iw * slots + 3 * max(0, slots - 1)
			end
			count = count + 1
			totalW = totalW + iw + (count > 1 and gap or 0)
			maxW = max(maxW, iw)
			maxH = max(maxH, ih)
		end
	end
	if g and (g.grow == "RIGHT" or g.grow == "LEFT" or g.grow == "CENTER_H") then
		return max(80, totalW), max(32, maxH)
	end
	return max(80, maxW), max(32, maxH)
end

local function ensureGroupFrame(g)
	local gid = g.id
	local f = groupFrames[gid]
	if f then
		if not inCombat() and f.ClearAllPoints and f.SetPoint then
			local pt, rel, x, y = posForGroup(g)
			f:ClearAllPoints()
			f:SetPoint(pt, UIParent, rel, x, y)
		end
	else
		f = CreateFrame("Frame", nil, UIParent)
		if f.SetClampedToScreen then f:SetClampedToScreen(true) end
		if f.SetFrameStrata then f:SetFrameStrata("MEDIUM") end
		local pt, rel, x, y = posForGroup(g)
		if f.SetPoint then f:SetPoint(pt, UIParent, rel, x, y) end
		if f.SetSize then f:SetSize(40, 40) end
		groupFrames[gid] = f
	end

	registerAuraMover({
		key = "aura_grp_" .. gid,
		label = ns.AuraClassKits.GroupLabel(g) or gid,
		category = "auras",
		frame = function() return groupFrames[gid] end,
		size = function()
			local gf = groupFrames[gid]
			local gw = gf and gf.GetWidth and gf:GetWidth() or 0
			local gh = gf and gf.GetHeight and gf:GetHeight() or 0
			if gw > 4 and gh > 4 then return gw, gh end
			return groupFallbackSize(AE.GetGroup(gid) or g, gid)
		end,
		get = function()
			local cg = AE.GetGroup(gid)
			if cg then return posForGroup(cg) end
			return "CENTER", "CENTER", 0, 0
		end,
		set = function(point, relPoint, ox, oy)
			if ns.Set then
				ns.Set("auraStudio.pos." .. gid, {
					point = point, relPoint = relPoint, x = floor(ox + 0.5), y = floor(oy + 0.5),
				})
			end
			local gf = groupFrames[gid]
			if gf and not inCombat() and gf.ClearAllPoints and gf.SetPoint then
				gf:ClearAllPoints()
				gf:SetPoint(point, UIParent, relPoint, ox, oy)
			end
		end,
		reset = function()
			if ns.Set then ns.Set("auraStudio.pos." .. gid, nil) end
			local cg = AE.GetGroup(gid)
			local gf = groupFrames[gid]
			if cg and gf and not inCombat() and gf.ClearAllPoints and gf.SetPoint then
				local p, rp, px, py = posForGroup(cg)
				gf:ClearAllPoints()
				gf:SetPoint(p, UIParent, rp, px, py)
			end
		end,
		enabled = function() return isEnabled() and groupHasActiveClassItems(gid) end,
		keys = { "auraStudio.pos." .. gid },
		settings = "auraStudio.enabled",
	})
	return f
end

local function applyOverlayTransform(tex, pos, rotDeg, isRightMirror)
	if not tex then return end
	if tex.SetRotation then
		local r = (rotDeg or 0) * (math.pi / 180)
		pcall(tex.SetRotation, tex, r)
	end
	if tex.SetTexCoord then
		if isRightMirror or pos == "RIGHT" then
			tex:SetTexCoord(1, 0, 0, 1)
		elseif pos == "BOTTOM" then
			tex:SetTexCoord(0, 1, 1, 0)
		else
			tex:SetTexCoord(0, 1, 0, 1)
		end
	end
end

local function layoutOverlayPips(visual, it)
	if not visual or not visual._pips then return end
	local n = floor(clamp(it.pipCount or 0, 0, 5))
	local art = Art()
	local pipPath = art and art.GetPipPath(it.pipStyle)
	local pSz = floor(12 * (it.overlayScale or 1) + 0.5)
	local gap = 3
	local totalW = n > 0 and (n * pSz + (n - 1) * gap) or 0
	local startX = -totalW / 2 + pSz / 2
	for i = 1, 5 do
		local p = visual._pips[i]
		if p then
			if i <= n then
				if pipPath and p.SetTexture then p:SetTexture(pipPath) end
				if p.SetSize then p:SetSize(pSz, pSz) end
				if p.ClearAllPoints then p:ClearAllPoints() end
				if p.SetPoint then
					local anchor = it.pipPos == "TOP" and "TOP" or (it.pipPos == "LEFT" and "LEFT" or (it.pipPos == "RIGHT" and "RIGHT" or "BOTTOM"))
					local ox = (anchor == "LEFT" or anchor == "RIGHT") and (anchor == "LEFT" and -10 or 10) or (startX + (i - 1) * (pSz + gap))
					local oy = (anchor == "TOP" and 12 or (anchor == "BOTTOM" and -12 or (startX + (i - 1) * (pSz + gap))))
					if anchor == "LEFT" or anchor == "RIGHT" then
						p:SetPoint(anchor, visual, anchor, ox, oy)
					else
						p:SetPoint(anchor, visual, anchor, ox, oy)
					end
				end
				if p.Show then p:Show() end
			else
				if p.Hide then p:Hide() end
			end
		end
	end
end

function AE._updatePipState(node, activeCount)
	if not (node and node._visual and node._visual._pips) then return end
	local c = node.item.color
	local r, g, b = c and (c[1] or 1) or 1, c and (c[2] or 0.85) or 0.85, c and (c[3] or 0.25) or 0.25
	local n = node.item.pipCount or 0
	for i = 1, n do
		local p = node._visual._pips[i]
		if p then
			local lit = type(activeCount) == "number" and i <= activeCount
			if p.SetVertexColor then
				if lit then p:SetVertexColor(r, g, b, 1) else p:SetVertexColor(0.35, 0.35, 0.4, 0.35) end
			end
			if p.SetAlpha then p:SetAlpha(lit and 1 or 0.35) end
		end
	end
end

local function applyIconTexCoord(tex, w, h, zoom)
	if not (tex and tex.SetTexCoord) then return end
	local z = tonumber(zoom) or 0
	local margin = (z > 0) and min(0.45, z * 0.5) or 0.08
	local lo, hi = margin, 1 - margin
	local halfSpan = 0.5 - margin
	if w and h and w > 0 and h > 0 then
		if w > h then
			local hs = halfSpan * (h / w)
			tex:SetTexCoord(lo, hi, 0.5 - hs, 0.5 + hs)
			return
		elseif h > w then
			local hs = halfSpan * (w / h)
			tex:SetTexCoord(0.5 - hs, 0.5 + hs, lo, hi)
			return
		end
	end
	tex:SetTexCoord(lo, hi, lo, hi)
end

local function isLiteralTextFormat(fmt)
	return type(fmt) == "string" and fmt ~= "" and not fmt:find("%%[pns]")
end

local function paintRectBorder(frame, field, color, outset, sublevel)
	local edges = frame[field]
	if not color then
		if edges then
			for i = 1, 4 do
				if edges[i] and edges[i].Hide then edges[i]:Hide() end
			end
		end
		return
	end
	local cc = CC()
	local white = (cc and cc.Media and cc.Media("white")) or "Interface\\Buttons\\WHITE8x8"
	if not edges then
		edges = {}
		for i = 1, 4 do
			local t = frame:CreateTexture(nil, "OVERLAY", nil, sublevel or 6)
			if t.SetTexture then t:SetTexture(white) end
			edges[i] = t
		end
		local top, bottom, left, right = edges[1], edges[2], edges[3], edges[4]
		local o = outset or 0
		if top.SetPoint then
			top:SetPoint("TOPLEFT", frame, "TOPLEFT", -o, o)
			top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", o, o)
			if top.SetHeight then top:SetHeight(1) end
			bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -o, -o)
			bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", o, -o)
			if bottom.SetHeight then bottom:SetHeight(1) end
			left:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, 0)
			left:SetPoint("BOTTOMLEFT", bottom, "TOPLEFT", 0, 0)
			if left.SetWidth then left:SetWidth(1) end
			right:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", 0, 0)
			right:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT", 0, 0)
			if right.SetWidth then right:SetWidth(1) end
		end
		frame[field] = edges
	end
	local r, g, b, a = color[1] or 0, color[2] or 0, color[3] or 0, color[4] or 1
	for i = 1, 4 do
		if edges[i].SetVertexColor then edges[i]:SetVertexColor(r, g, b, a) end
		if edges[i].Show then edges[i]:Show() end
	end
end

local function styleDisplayVisual(visual, it)
	if not visual then return end
	local cc = CC()
	local th = Theme()
	local w, h = itemDimensions(it)
	if visual.SetSize then pcall(visual.SetSize, visual, w, h) end

	if it.display == "icon" then
		if visual._bg and visual._bg.SetColorTexture then
			local bg = it.bgColor or { 0.05, 0.06, 0.08, 0.92 }
			visual._bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 0.92)
		end
		applyIconTexCoord(visual._icon, w, h, it.iconZoom)
		if visual._icon and it.customIcon and visual._icon.SetTexture then
			visual._icon:SetTexture(it.customIcon)
		end
		if visual._icon and visual._icon.SetVertexColor then
			local c = it.color
			if c then
				visual._icon:SetVertexColor(c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1)
			else
				visual._icon:SetVertexColor(1, 1, 1, 1)
			end
		end
		if visual._icon and visual._icon.ClearAllPoints and visual._icon.SetPoint then
			pcall(function()
				visual._icon:ClearAllPoints()
				if it.borderColor or it.innerBorderColor then
					if visual._icon.SetAllPoints then visual._icon:SetAllPoints(visual) end
				else
					visual._icon:SetPoint("TOPLEFT", 1, -1)
					visual._icon:SetPoint("BOTTOMRIGHT", -1, 1)
				end
			end)
		end
		if visual._cd and visual._cd.SetShown then visual._cd:SetShown(it.showSwipe ~= false) end
		if cc and cc.ApplyFont then
			if visual._dur then cc.ApplyFont(visual._dur, "number", max(0.7, h / 30), "OUTLINE") end
			if visual._count then cc.ApplyFont(visual._count, "number", max(0.7, h / 32), "OUTLINE") end
		end
		if visual._dur then
			if visual._dur.SetShown then visual._dur:SetShown(it.showTimer ~= false) end
			if it.showTimer == false and visual._dur.SetText then visual._dur:SetText("") end
		end
		if visual._count then
			if visual._count.SetShown then visual._count:SetShown(it.showStacks ~= false) end
			if it.showStacks == false and visual._count.SetText then visual._count:SetText("") end
		end
	elseif it.display == "bar" then
		local r, g, b, a = 0.25, 0.65, 0.95, 1
		if it.color then r, g, b, a = it.color[1] or r, it.color[2] or g, it.color[3] or b, it.color[4] or 1
		elseif th and th.Accent then r, g, b = th.Accent() end
		if visual._bg and visual._bg.SetColorTexture then
			local bg = it.bgColor or { 0.06, 0.07, 0.09, 0.88 }
			visual._bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 0.88)
		end
		if visual._icon and it.customIcon and visual._icon.SetTexture then
			visual._icon:SetTexture(it.customIcon)
		end
		if visual._bar then
			if visual._bar.SetStatusBarTexture and cc and cc.Media then
				visual._bar:SetStatusBarTexture(cc.Media("white"))
			end
			if visual._bar.SetStatusBarColor then visual._bar:SetStatusBarColor(r, g, b, a) end
			if visual._bar.SetOrientation then
				pcall(visual._bar.SetOrientation, visual._bar, it.barVertical and "VERTICAL" or "HORIZONTAL")
			end
			if visual._bar.SetReverseFill then pcall(visual._bar.SetReverseFill, visual._bar, it.barReverse == true) end
			if visual._bar.ClearAllPoints and visual._bar.SetPoint then
				pcall(function()
					visual._bar:ClearAllPoints()
					local inset = (it.borderColor or it.innerBorderColor) and 0 or (h > 8 and 1 or 0)
					local leftOff = it.showIcon and (h + 2) or inset
					visual._bar:SetPoint("TOPLEFT", leftOff, -inset)
					visual._bar:SetPoint("BOTTOMRIGHT", -inset, inset)
				end)
			end
		end
		if visual._iconFrame and visual._iconFrame.SetShown then
			visual._iconFrame:SetShown(it.showIcon)
			if visual._iconFrame.SetSize then pcall(visual._iconFrame.SetSize, visual._iconFrame, h, h) end
		end
		if cc and cc.ApplyFont then
			local scale = max(0.68, h / 22)
			if visual._name then cc.ApplyFont(visual._name, "label", scale, "OUTLINE") end
			if visual._dur then cc.ApplyFont(visual._dur, "number", scale, "OUTLINE") end
			if visual._count then cc.ApplyFont(visual._count, "number", scale * 0.9, "OUTLINE") end
		end
		if visual._name then
			if visual._name.SetShown then visual._name:SetShown(it.showName ~= false) end
			if it.showName == false and visual._name.SetText then visual._name:SetText("") end
		end
		if visual._dur then
			if visual._dur.SetShown then visual._dur:SetShown(it.showTimer ~= false) end
			if it.showTimer == false and visual._dur.SetText then visual._dur:SetText("") end
		end
		if visual._count then
			if visual._count.ClearAllPoints and visual._count.SetPoint then
				pcall(function()
					visual._count:ClearAllPoints()
					if it.showIcon and visual._iconFrame then
						visual._count:SetPoint("BOTTOMRIGHT", visual._iconFrame, "BOTTOMRIGHT", -1, 1)
					elseif visual._bar then
						visual._count:SetPoint("BOTTOMRIGHT", visual._bar, "BOTTOMRIGHT", -1, 1)
					end
				end)
			end
			if visual._count.SetShown then visual._count:SetShown(it.showStacks ~= false) end
			if it.showStacks == false and visual._count.SetText then visual._count:SetText("") end
		end
	elseif it.display == "text" then
		local r, g, b, a = 1, 1, 1, 1
		if it.color then r, g, b, a = it.color[1] or 1, it.color[2] or 1, it.color[3] or 1, it.color[4] or 1 end
		local fontScale = max(0.65, (it.fontSize or 14) / 14)
		if cc and cc.ApplyFont then
			if visual._dur then cc.ApplyFont(visual._dur, "number", fontScale, "OUTLINE") end
			if visual._name then cc.ApplyFont(visual._name, "label", fontScale, "OUTLINE") end
			if visual._count then cc.ApplyFont(visual._count, "number", fontScale, "OUTLINE") end
		end
		for _, fs in ipairs({ visual._dur, visual._name, visual._count }) do
			if fs and fs.SetTextColor then fs:SetTextColor(r, g, b, a) end
		end
	elseif it.display == "progresstexture" then
		local r, g, b, a = 0.35, 0.80, 1.0, 0.95
		if it.color then r, g, b, a = it.color[1] or r, it.color[2] or g, it.color[3] or b, it.color[4] or 0.95 end
		if visual._icon and it.customIcon and visual._icon.SetTexture then visual._icon:SetTexture(it.customIcon) end
		if visual._icon and visual._icon.SetDesaturated then pcall(visual._icon.SetDesaturated, visual._icon, false) end
		if visual._bar and visual._bar.SetStatusBarColor then visual._bar:SetStatusBarColor(r, g, b, 0.55) end
		if cc and cc.ApplyFont then
			if visual._dur then cc.ApplyFont(visual._dur, "number", max(0.7, h / 28), "OUTLINE") end
			if visual._count then cc.ApplyFont(visual._count, "number", max(0.7, h / 32), "OUTLINE") end
		end
	elseif it.display == "overlay" then
		local art = Art()
		local info = art and art.GetOverlay(it.overlayArt)
		local artPath = art and art.GetOverlayPath(it.overlayArt)
		local r, g, b, a = 1, 0.82, 0.30, 0.92
		if it.color then r, g, b, a = it.color[1] or 1, it.color[2] or 1, it.color[3] or 1, it.color[4] or 0.92 end
		if it.overlayPos == "SIDES" then
			local eachW = floor((w - 12) / 2)
			for idx, tex in ipairs({ visual._ovMain, visual._ovMirror }) do
				if tex then
					if artPath and tex.SetTexture then tex:SetTexture(artPath) end
					if tex.SetVertexColor then tex:SetVertexColor(r, g, b, a) end
					if tex.SetSize then tex:SetSize(eachW, h) end
					if tex.ClearAllPoints and tex.SetPoint then
						tex:ClearAllPoints()
						tex:SetPoint(idx == 1 and "LEFT" or "RIGHT", visual, idx == 1 and "LEFT" or "RIGHT", 0, 0)
					end
					applyOverlayTransform(tex, it.overlayPos, it.overlayRotate, idx == 2)
					if tex.Show then tex:Show() end
				end
			end
		else
			if visual._ovMain then
				if artPath and visual._ovMain.SetTexture then visual._ovMain:SetTexture(artPath) end
				if visual._ovMain.SetVertexColor then visual._ovMain:SetVertexColor(r, g, b, a) end
				if visual._ovMain.ClearAllPoints and visual._ovMain.SetAllPoints then
					visual._ovMain:ClearAllPoints()
					visual._ovMain:SetAllPoints(visual)
				end
				applyOverlayTransform(visual._ovMain, it.overlayPos, it.overlayRotate, false)
				if visual._ovMain.Show then visual._ovMain:Show() end
			end
			if visual._ovMirror and visual._ovMirror.Hide then visual._ovMirror:Hide() end
		end
		if cc and cc.ApplyFont and visual._dur then
			cc.ApplyFont(visual._dur, "number", max(0.85, (it.overlayScale or 1) * 1.15), "OUTLINE")
			if visual._dur.SetAlpha then visual._dur:SetAlpha(it.overlayTimer and 1 or 0) end
		end
		if visual._pulseAG then
			if it.overlayPulse and visual._pulseAG.Play then visual._pulseAG:Play()
			elseif not it.overlayPulse and visual._pulseAG.Stop then visual._pulseAG:Stop() end
		end
		layoutOverlayPips(visual, it)
	end

	local bTarget = visual._borderFrame or visual
	if it.innerBorderColor and it.borderColor then
		if bTarget.psBorder then
			for i = 1, 4 do if bTarget.psBorder[i] and bTarget.psBorder[i].Hide then bTarget.psBorder[i]:Hide() end end
			visual._hasCustomBorder = false
		end
		paintRectBorder(bTarget, "_arInnerBorder", it.innerBorderColor, 0, 6)
		paintRectBorder(bTarget, "_arOuterBorder", it.borderColor, 1, 7)
	else
		paintRectBorder(bTarget, "_arInnerBorder", nil)
		paintRectBorder(bTarget, "_arOuterBorder", nil)
		if cc and cc.Border then
			if it.borderColor then
				local bc = it.borderColor
				cc.Border(bTarget, bc[1] or 0, bc[2] or 0, bc[3] or 0, bc[4] or 1, 1, "OVERLAY")
				visual._hasCustomBorder = true
			elseif visual._hasCustomBorder then
				cc.Border(bTarget, 0, 0, 0, 0, 1, "OVERLAY")
				if bTarget.psBorder then
					for i = 1, 4 do if bTarget.psBorder[i] and bTarget.psBorder[i].Hide then bTarget.psBorder[i]:Hide() end end
				end
				visual._hasCustomBorder = false
			end
		end
	end
	if bTarget ~= visual then
		visual._arInnerBorder = bTarget._arInnerBorder
		visual._arOuterBorder = bTarget._arOuterBorder
		visual.psBorder = bTarget.psBorder
	end
end

local function createDisplayVisual(parent, it, texPath, labelText)
	local cc = CC()
	local effectiveIcon = it.customIcon or texPath
	local f = CreateFrame("Frame", nil, parent)
	if f.SetAllPoints then f:SetAllPoints(parent) end

	if it.display == "bar" then
		local bg = f:CreateTexture(nil, "BACKGROUND")
		if bg.SetAllPoints then bg:SetAllPoints() end
		f._bg = bg

		local iconFrame = CreateFrame("Frame", nil, f)
		if iconFrame.SetPoint then iconFrame:SetPoint("LEFT", 0, 0) end
		local icon = iconFrame:CreateTexture(nil, "ARTWORK")
		if icon.SetAllPoints then icon:SetAllPoints() end
		if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		if icon.SetTexture and effectiveIcon then icon:SetTexture(effectiveIcon) end
		f._iconFrame = iconFrame
		f._icon = icon

		local bar = CreateFrame("StatusBar", nil, f)
		if bar.SetMinMaxValues then bar:SetMinMaxValues(0, 1) end
		if bar.SetValue then bar:SetValue((it.trigger == "cooldown" and it.showOnCooldown) and 0 or 1) end
		if bar.SetFrameLevel and f.GetFrameLevel then bar:SetFrameLevel((f:GetFrameLevel() or 1) + 1) end
		f._bar = bar

		local borderFrame = CreateFrame("Frame", nil, f)
		if borderFrame.SetAllPoints then borderFrame:SetAllPoints(f) end
		if borderFrame.SetFrameLevel and bar.GetFrameLevel then
			borderFrame:SetFrameLevel((bar:GetFrameLevel() or 2) + 1)
		end
		f._borderFrame = borderFrame

		local ov = CreateFrame("Frame", nil, bar)
		if ov.SetAllPoints then ov:SetAllPoints() end
		if ov.SetFrameLevel and borderFrame.GetFrameLevel then
			ov:SetFrameLevel((borderFrame:GetFrameLevel() or 3) + 1)
		end
		local nameFS = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if nameFS.SetPoint then nameFS:SetPoint("LEFT", 4, 0) end
		if nameFS.SetJustifyH then nameFS:SetJustifyH("LEFT") end
		f._name = nameFS

		local durFS = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if durFS.SetPoint then durFS:SetPoint("RIGHT", -4, 0) end
		if durFS.SetJustifyH then durFS:SetJustifyH("RIGHT") end
		f._dur = durFS

		local countFS = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if countFS.SetPoint then countFS:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", -1, 1) end
		f._count = countFS

		styleDisplayVisual(f, it)
		if nameFS.SetText and labelText and it.showName ~= false then nameFS:SetText(labelText) end
		return f
	elseif it.display == "text" then
		local durFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if durFS.SetPoint then durFS:SetPoint("CENTER", 0, 0) end
		if durFS.SetJustifyH then durFS:SetJustifyH("CENTER") end
		f._dur = durFS

		local nameFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if nameFS.SetPoint then nameFS:SetPoint("TOP", durFS, "BOTTOM", 0, -2) end
		if nameFS.SetJustifyH then nameFS:SetJustifyH("CENTER") end
		f._name = nameFS

		local countFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if countFS.SetPoint then countFS:SetPoint("LEFT", durFS, "RIGHT", 4, 0) end
		f._count = countFS

		styleDisplayVisual(f, it)
		if isLiteralTextFormat(it.textFormat) then
			if durFS.SetText then durFS:SetText(it.textFormat) end
		else
			local named = labelText and it.textFormat:find("%%n")
			if nameFS.SetText and named then nameFS:SetText(labelText) end
			-- Without a time to say, a text aura says its name.
			if durFS.SetText and not named and it.trigger ~= "buff" and it.trigger ~= "debuff" then
				durFS:SetText(labelText or "")
			end
		end
		return f
	elseif it.display == "progresstexture" then
		local icon = f:CreateTexture(nil, "ARTWORK")
		if icon.SetAllPoints then icon:SetAllPoints() end
		if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		if icon.SetTexture and effectiveIcon then icon:SetTexture(effectiveIcon) end
		f._icon = icon

		local bar = CreateFrame("StatusBar", nil, f)
		if bar.SetAllPoints then bar:SetAllPoints(icon) end
		if bar.SetOrientation then pcall(bar.SetOrientation, bar, "VERTICAL") end
		if bar.SetStatusBarTexture and cc and cc.Media then bar:SetStatusBarTexture(cc.Media("white")) end
		if bar.SetMinMaxValues then bar:SetMinMaxValues(0, 1) end
		if bar.SetValue then bar:SetValue(1) end
		f._bar = bar

		local cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
		if cd.SetAllPoints then cd:SetAllPoints(icon) end
		-- A buff's sweep covers the icon as it runs out; a cooldown's uncovers it, as on an action button.
		if cd.SetReverse then cd:SetReverse(not COOLDOWN_TRIGGERS[it.trigger]) end
		if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
		cd.noCooldownCount = true
		f._cd = cd

		local borderFrame = CreateFrame("Frame", nil, f)
		if borderFrame.SetAllPoints then borderFrame:SetAllPoints(f) end
		if borderFrame.SetFrameLevel and cd.GetFrameLevel then
			borderFrame:SetFrameLevel(max((f:GetFrameLevel() or 1) + 2, (cd:GetFrameLevel() or 1) + 1))
		end
		f._borderFrame = borderFrame

		local ov = CreateFrame("Frame", nil, f)
		if ov.SetAllPoints then ov:SetAllPoints() end
		if ov.SetFrameLevel and borderFrame.GetFrameLevel then
			ov:SetFrameLevel((borderFrame:GetFrameLevel() or 3) + 1)
		end

		local durFS = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if durFS.SetPoint then durFS:SetPoint("CENTER", 0, 0) end
		f._dur = durFS
		local countFS = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if countFS.SetPoint then countFS:SetPoint("BOTTOMRIGHT", -1, 1) end
		f._count = countFS

		styleDisplayVisual(f, it)
		return f
	elseif it.display == "overlay" then
		local main = f:CreateTexture(nil, "OVERLAY")
		main:SetBlendMode("ADD")
		f._ovMain = main
		local mir = f:CreateTexture(nil, "OVERLAY")
		mir:SetBlendMode("ADD")
		mir:Hide()
		f._ovMirror = mir

		local durFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		if durFS.SetPoint then durFS:SetPoint("CENTER", 0, 0) end
		f._dur = durFS

		local pips = {}
		for i = 1, 5 do
			local p = f:CreateTexture(nil, "OVERLAY", nil, 2)
			if p.Hide then p:Hide() end
			pips[i] = p
		end
		f._pips = pips

		if cc and cc.AttachPulseAnimation then
			f._pulseAG = cc.AttachPulseAnimation(f, 0.50, 1.0, 0.65)
		end

		styleDisplayVisual(f, it)
		return f
	end

	-- Default: "icon"
	local bg = f:CreateTexture(nil, "BACKGROUND")
	if bg.SetAllPoints then bg:SetAllPoints() end
	f._bg = bg

	local icon = f:CreateTexture(nil, "ARTWORK")
	if icon.SetPoint then icon:SetPoint("TOPLEFT", 1, -1); icon:SetPoint("BOTTOMRIGHT", -1, 1) end
	if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	if icon.SetTexture and effectiveIcon then icon:SetTexture(effectiveIcon) end
	f._icon = icon

	local cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	if cd.SetAllPoints then cd:SetAllPoints(icon) end
	if cd.SetReverse then cd:SetReverse(not COOLDOWN_TRIGGERS[it.trigger]) end
	if cd.SetDrawEdge then cd:SetDrawEdge(false) end
	if cd.SetDrawBling then cd:SetDrawBling(false) end
	if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
	cd.noCooldownCount = true
	f._cd = cd

	local borderFrame = CreateFrame("Frame", nil, f)
	if borderFrame.SetAllPoints then borderFrame:SetAllPoints(f) end
	if borderFrame.SetFrameLevel and cd.GetFrameLevel then
		borderFrame:SetFrameLevel(max((f:GetFrameLevel() or 1) + 2, (cd:GetFrameLevel() or 1) + 1))
	end
	f._borderFrame = borderFrame

	local ov = CreateFrame("Frame", nil, f)
	if ov.SetAllPoints then ov:SetAllPoints() end
	if ov.SetFrameLevel and borderFrame.GetFrameLevel then
		ov:SetFrameLevel((borderFrame:GetFrameLevel() or 3) + 1)
	end

	local durFS = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	if durFS.SetPoint then durFS:SetPoint("CENTER", 0, 0) end
	f._dur = durFS

	local countFS = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	if countFS.SetPoint then countFS:SetPoint("BOTTOMRIGHT", -1, 1) end
	f._count = countFS

	styleDisplayVisual(f, it)
	return f
end

-- An aura on screen never takes the mouse: a click on it turns the camera, as
-- on the bare world. hover: it still answers a tooltip (the preview). Set after
-- any SetScript: a mouse script may turn the mouse on by itself.
local function passMouse(f, hover)
	if not f then return end
	if f.EnableMouse then pcall(f.EnableMouse, f, false) end
	if f.SetMouseClickEnabled then pcall(f.SetMouseClickEnabled, f, false) end
	if f.EnableMouseMotion then pcall(f.EnableMouseMotion, f, hover and true or false) end
end

-- How long the resolved buff or debuff lasts, by the game's data; nil when unknown.
function AE.AuraSeconds(resolved)
	local si = SI()
	if not (si and resolved and si.MetaFor) then return nil end
	local meta = si.MetaFor((si.HighestKnownID and si.HighestKnownID(resolved)) or resolved.primaryID)
	return meta and tonumber(meta.dur) and tonumber(meta.dur) > 0 and tonumber(meta.dur) or nil
end

-- A length to show an aura's marks against while nothing runs.
function AE.PreviewSeconds(it, resolved)
	local most = 0
	for _, m in ipairs(AE.ParseMarks(it.marks)) do
		if not m.share then most = max(most, m.value) end
	end
	if it.trigger == "health" then return 100 end
	if it.trigger == "power" then return it.powerType == 4 and 5 or max(100, most * 1.5) end
	return AE.AuraSeconds(resolved) or max(3, most * 2)
end

-- total: the bar's whole length in the unit its marks count in; it may be secret. elapsed: the bar fills up
-- as time passes, so what is left is counted from its other end.
local function placeMarks(vis, node, total, elapsed)
	local it = node.item
	if it.display ~= "bar" or not (vis and vis._bar) then return end
	node._marks = node._marks or AE.ParseMarks(it.marks)
	if #node._marks == 0 and not vis._hasMarks then return end
	vis._hasMarks = true
	CC().PlaceMarks(vis._bar, node._marks, total, it.barVertical, it.barReverse ~= (elapsed == true))
end

local function bindSlotVisual(button, node, w, h, cont, host, isMulti)
	local it = node.item
	if button.ClearAllPoints then button:ClearAllPoints() end
	if not isMulti and button.SetAllPoints and host then
		button:SetAllPoints(host)
	elseif button.SetSize then
		button:SetSize(w, h)
	end
	if button.SetFrameLevel and cont and cont.GetFrameLevel then
		button:SetFrameLevel(cont:GetFrameLevel())
	end
	passMouse(button)
	if button.SetHideTooltipInCombat then pcall(button.SetHideTooltipInCombat, button, true) end

	if not button._arVisual then
		button._arVisual = createDisplayVisual(button, it, it.customIcon or node.resolved.icon, auraLabel(it, node.resolved))
		node._nativeVisuals = node._nativeVisuals or {}
		node._nativeVisuals[#node._nativeVisuals + 1] = button._arVisual
	else
		styleDisplayVisual(button._arVisual, it)
	end

	local vis = button._arVisual
	if vis._icon and not it.customIcon and button.SetIcon then pcall(button.SetIcon, button, vis._icon) end
	if vis._cd and it.showSwipe ~= false and button.SetDurationCooldown then pcall(button.SetDurationCooldown, button, vis._cd) end
	if vis._bar and button.SetDurationBar then
		local en = rawget(_G, "Enum")
		local td = en and en.StatusBarTimerDirection
		local dir = it.barElapsed and (td and td.ElapsedTime or 0) or (td and td.RemainingTime or 1)
		pcall(button.SetDurationBar, button, vis._bar, { direction = dir })
		placeMarks(vis, node, AE.AuraSeconds(node.resolved), it.barElapsed)
	end
	if vis._count and it.showStacks ~= false and button.SetApplicationCount then pcall(button.SetApplicationCount, button, vis._count, nil) end
	if vis._name and it.showName ~= false and button.SetSpellName then pcall(button.SetSpellName, button, vis._name) end
	if vis._dur and it.showTimer ~= false and not (it.display == "text" and isLiteralTextFormat(it.textFormat)) and button.SetDurationText then
		local cc = CC()
		local panOpts = cc and cc.CreatePandemicDurationOptions
			and cc.CreatePandemicDurationOptions(it.color, it.pandemic, it.pandemicColor, it.tenthsThreshold)
			or nil
		local durOpts
		if type(panOpts) == "table" and (panOpts.textFormatter or panOpts.textColor) then
			durOpts = { textFormatter = panOpts.textFormatter, textColor = panOpts.textColor }
		else
			local fmt = cc and cc.CreateCountdownFormatter and cc.CreateCountdownFormatter(0) or nil
			if fmt then durOpts = { textFormatter = fmt } end
		end
		pcall(button.SetDurationText, button, vis._dur, durOpts)
	end
	if it.glow and CC() and CC().Glow then
		CC().Glow.Show(button, {
			color = it.glowColor or it.color,
			style = it.glowStyle,
			glowBorder = it.glowBorder,
			lines = it.glowLines > 0 and it.glowLines or nil,
			thickness = it.glowThickness > 0 and it.glowThickness or nil,
			width = w,
			height = h,
		})
	elseif CC() and CC().Glow then
		CC().Glow.Hide(button)
	end
end

local function watchesMissingAura(it)
	return it.trigger == "missing" or (AURA_TRIGGERS[it.trigger] and it.mode == "missing_or_expiring") or false
end

-- Build Forever-safe missing-buff clipper using AddAuraGroup + DisableUntrustedLayoutScriptsTemplate (zero SetParent)
local function buildMissingGroupClip(node, host, w, h, resolvedOverride, marginOverride)
	local it = node.item
	host = host or node.frame
	local cc = CC()
	local container = cc and cc.CreateAuraContainer and cc.CreateAuraContainer(host, it.unit or "player")
	if not (container and type(container.AddAuraGroup) == "function") then
		return nil
	end

	-- TOPLEFT only: Blizzard sets AuraContainer dimensions secretly
	passMouse(container)
	if container.ClearAllPoints and container.SetPoint then
		container:ClearAllPoints()
		container:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
	end
	if container.SetFrameLevel and host.GetFrameLevel then
		container:SetFrameLevel(host:GetFrameLevel())
	end
	if container.SetFlowLayoutAxis then pcall(container.SetFlowLayoutAxis, container, 1) end
	if container.SetUnit then pcall(container.SetUnit, container, it.unit or "player") end

	local m = marginOverride or ((it.display == "text" and 48) or (it.glow and 16 or 0))
	local okClip, clip = pcall(CreateFrame, "Frame", nil, host, "DisableUntrustedLayoutScriptsTemplate")
	if not okClip or not clip then clip = CreateFrame("Frame", nil, host) end
	if clip.SetClipsChildren then pcall(clip.SetClipsChildren, clip, not previewing) end
	if clip.SetFrameLevel and host.GetFrameLevel then clip:SetFrameLevel(host:GetFrameLevel()) end
	if clip.ClearAllPoints and clip.SetPoint then
		clip:ClearAllPoints()
		clip:SetPoint("TOPLEFT", container, "TOPRIGHT", -1 - m, m)
		clip:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", m, -m)
	end

	-- Occupied slot shifts container's right edge across host, collapsing clip to 0px width without touching secrets
	local elemW = w + 1 + 2 * m
	pcall(container.AddAuraGroup, container, "miss_" .. it.id, filterForItem(it), {
		candidateFilters = buildCandidateFilters(it, resolvedOverride or node.resolved),
		maxFrameCount = 1,
		layout = { elementWidth = elemW, elementHeight = h },
		initializeFrame = function(btn)
			if btn.SetSize then btn:SetSize(elemW, h) end
			passMouse(btn)
		end,
	})
	if container.Show then container:Show() end

	node._missingClip = clip
	node._missingContainer = container
	return clip
end

local function buildAuraNode(node)
	local it = node.item
	local cc = CC()
	local w, h = itemDimensions(it)
	if node.frame.SetSize then node.frame:SetSize(w, h) end

	local okHost, host = pcall(CreateFrame, "Frame", nil, node.frame, "DisableUntrustedLayoutScriptsTemplate")
	if not okHost or not host then host = CreateFrame("Frame", nil, node.frame) end
	if host.SetAllPoints then host:SetAllPoints(node.frame) end
	if host.SetFrameLevel and node.frame.GetFrameLevel then
		host:SetFrameLevel(node.frame:GetFrameLevel() or 1)
	end
	node._host = host

	-- Multi-slot native AuraGroup strip (e.g. Seals/Echoes, Class Debuffs/DoTs, Externals)
	if (it.trigger == "buff" or it.trigger == "debuff") and it.multiSlot == true
		and cc and cc.CreateAuraContainer and (#node.resolved.ids > 0 or it.dispelType ~= "" or it.stealable or it.bossOnly) then
		local cont = cc.CreateAuraContainer(host, it.unit or "player")
		if cont and cont.AddAuraGroup then
			passMouse(cont)
			-- TOPLEFT only: container size is secretly managed by Forever's engine
			if cont.ClearAllPoints and cont.SetPoint then
				cont:ClearAllPoints()
				cont:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
			end
			if cont.SetFrameLevel and host.GetFrameLevel then
				cont:SetFrameLevel(host:GetFrameLevel())
			end
			local en = rawget(_G, "Enum")
			local axis = en and en.CustomAuraContainerLayoutAxis and en.CustomAuraContainerLayoutAxis.Horizontal or 1
			if cont.SetFlowLayoutAxis then pcall(cont.SetFlowLayoutAxis, cont, axis) end
			if cont.SetUnit then pcall(cont.SetUnit, cont, it.unit or "player") end

			local ok = pcall(cont.AddAuraGroup, cont, "multi_" .. it.id, filterForItem(it), {
				candidateFilters = buildCandidateFilters(it, node.resolved),
				maxFrameCount = it.maxSlots or 6,
				layout = { elementWidth = w + 3, elementHeight = h },
				initializeFrame = function(btn)
					bindSlotVisual(btn, node, w, h, cont, nil, true)
				end,
			})
			if ok then
				if cont.Show then cont:Show() end
				node._container = cont
				node._isMultiSlot = true
				local pVis = createDisplayVisual(host, it, node.resolved.icon, auraLabel(it, node.resolved))
				if pVis._icon and pVis._icon.SetDesaturated then pcall(pVis._icon.SetDesaturated, pVis._icon, true) end
				if pVis._icon and pVis._icon.SetVertexColor then pVis._icon:SetVertexColor(0.75, 0.85, 1.0, 0.75) end
				if pVis.Hide then pVis:Hide() end
				node._previewVis = pVis
				return
			end
		end
	end

	-- Native aura container path for single-slot Buff & Debuff (preserves exact AddAuraSlot contract)
	if (it.trigger == "buff" or it.trigger == "debuff") and it.multiSlot ~= true
		and cc and cc.CreateAuraContainer and (#node.resolved.ids > 0 or it.dispelType ~= "" or it.stealable or it.bossOnly) then
		local contParent = host
		if it.missingQuery and it.missingQuery ~= "" and SI() then
			local missRes = SI().Resolve(it.missingQuery, it.missingExactID)
			if missRes and #(missRes.ids or {}) > 0 then
				local mClip = buildMissingGroupClip(node, host, w, h, missRes, it.glow and 16 or 4)
				if mClip then contParent = mClip end
			end
		end

		local stackGate, stackGateLE
		if it.minStacks and it.minStacks > 1 then
			local okGate, gate = pcall(CreateFrame, "Frame", nil, contParent, "DisableUntrustedLayoutScriptsTemplate")
			if not okGate or not gate then gate = CreateFrame("Frame", nil, contParent) end
			if gate.SetClipsChildren then pcall(gate.SetClipsChildren, gate, not previewing) end
			if gate.SetAllPoints then gate:SetAllPoints(host) end
			if gate.SetFrameLevel and host.GetFrameLevel then gate:SetFrameLevel(host:GetFrameLevel()) end
			stackGate = gate
			contParent = gate
		end
		if it.maxStacks and it.maxStacks > 0 then
			local okLE, gateLE = pcall(CreateFrame, "Frame", nil, contParent, "DisableUntrustedLayoutScriptsTemplate")
			if not okLE or not gateLE then gateLE = CreateFrame("Frame", nil, contParent) end
			if gateLE.SetClipsChildren then pcall(gateLE.SetClipsChildren, gateLE, not previewing) end
			if gateLE.SetAllPoints then gateLE:SetAllPoints(host) end
			if gateLE.SetFrameLevel and host.GetFrameLevel then gateLE:SetFrameLevel(host:GetFrameLevel()) end
			stackGateLE = gateLE
			contParent = gateLE
		end

		local cont = cc.CreateAuraContainer(contParent, it.unit or "player")
		if cont and cont.AddAuraSlot then
			passMouse(cont)
			-- TOPLEFT only: container size is secretly managed by Forever's engine
			if cont.ClearAllPoints and cont.SetPoint then
				cont:ClearAllPoints()
				cont:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
			end
			if cont.SetFrameLevel and host.GetFrameLevel then
				cont:SetFrameLevel(host:GetFrameLevel())
			end
			local en = rawget(_G, "Enum")
			local axis = en and en.CustomAuraContainerLayoutAxis and en.CustomAuraContainerLayoutAxis.Horizontal or 1
			if cont.SetFlowLayoutAxis then pcall(cont.SetFlowLayoutAxis, cont, axis) end
			if cont.SetUnit then pcall(cont.SetUnit, cont, it.unit or "player") end

			local ok = pcall(cont.AddAuraSlot, cont, "studio_" .. it.id, filterForItem(it), {
				candidateFilters = buildCandidateFilters(it, node.resolved),
				initializeFrame = function(btn)
					bindSlotVisual(btn, node, w, h, cont, host)
				end,
			})
			if ok then
				local function addStackGateSlot(slotKey, gateFrame, kind, threshold)
					local sbMax = (kind == "ge") and threshold or (threshold + 1)
					pcall(cont.AddAuraSlot, cont, slotKey, filterForItem(it), {
						candidateFilters = buildCandidateFilters(it, node.resolved),
						initializeFrame = function(btn)
							if btn.ClearAllPoints then btn:ClearAllPoints() end
							if btn.SetAllPoints and host then
								btn:SetAllPoints(host)
							elseif btn.SetSize then
								btn:SetSize(1, 1)
							end
							if btn.SetFrameLevel and cont.GetFrameLevel then btn:SetFrameLevel(cont:GetFrameLevel()) end
							passMouse(btn)
							if btn.SetHideTooltipInCombat then pcall(btn.SetHideTooltipInCombat, btn, true) end
							if type(btn.SetApplicationBar) == "function" then
								local sb = CreateFrame("StatusBar", nil, btn)
								if sb.SetPoint then
									sb:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 300, 300)
									sb:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 300, -300)
								end
								if sb.SetWidth then sb:SetWidth(100000) end
								if sb.SetStatusBarTexture and cc.Media then
									sb:SetStatusBarTexture(cc.Media("white"))
								end
								if sb.SetStatusBarColor then sb:SetStatusBarColor(0, 0, 0, 0) end
								if sb.SetAlpha then sb:SetAlpha(0) end
								local interp = en and en.StatusBarInterpolation and en.StatusBarInterpolation.Immediate or 0
								pcall(btn.SetApplicationBar, btn, sb, {
									minApplications = 0,
									maxApplications = sbMax,
									interpolation = interp,
								})
								local fill = sb.GetStatusBarTexture and sb:GetStatusBarTexture()
								if fill and gateFrame.ClearAllPoints and gateFrame.SetPoint then
									gateFrame:ClearAllPoints()
									if kind == "ge" then
										gateFrame:SetPoint("TOPLEFT", sb, "TOPLEFT")
										gateFrame:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
									else
										gateFrame:SetPoint("TOPLEFT", fill, "TOPRIGHT")
										gateFrame:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT")
									end
								end
							end
						end,
					})
				end

				if stackGate then
					node._stackGate = stackGate
					addStackGateSlot("stack_" .. it.id, stackGate, "ge", it.minStacks)
				end
				if stackGateLE then
					node._stackGateLE = stackGateLE
					addStackGateSlot("stack_le_" .. it.id, stackGateLE, "le", it.maxStacks)
				end

				if cont.Show then cont:Show() end
				node._container = cont

				-- In "always" mode, keep a desaturated fallback icon behind native container
				if it.mode == "always" then
					local bgVis = createDisplayVisual(node.frame, it, node.resolved.icon, auraLabel(it, node.resolved))
					if bgVis._icon and bgVis._icon.SetDesaturated then pcall(bgVis._icon.SetDesaturated, bgVis._icon, true) end
					if bgVis._icon and bgVis._icon.SetVertexColor then bgVis._icon:SetVertexColor(0.55, 0.55, 0.6, 0.75) end
					if bgVis.SetFrameLevel and cont.GetFrameLevel then
						pcall(bgVis.SetFrameLevel, bgVis, max(0, (cont:GetFrameLevel() or 2) - 1))
					end
					node._alwaysBg = bgVis
				end
				return
			end
		end
		if stackGate and stackGate.Hide then stackGate:Hide() end
		if stackGateLE and stackGateLE.Hide then stackGateLE:Hide() end
	end

	-- Hybrid WA2-style Cooldown + Active Buff/Debuff overlay: base cooldown visual + elevated native AddAuraSlot
	if it.trigger == "cooldown_aura" then
		local vis = createDisplayVisual(host, it, node.resolved.icon, auraLabel(it, node.resolved))
		if vis.ClearAllPoints and vis.SetAllPoints then
			vis:ClearAllPoints()
			vis:SetAllPoints(host)
		end
		node._visual = vis

		local auraQuery = (it.auraQuery and it.auraQuery ~= "") and it.auraQuery or it.query
		local auraRes = SI() and SI().Resolve(auraQuery, it.exactID) or { ids = {}, idSet = {}, name = it.name, icon = node.resolved.icon }
		local auraIDSet = buildSpellIDSet(auraRes)
		if cc and cc.CreateAuraContainer and auraIDSet then
			local cont = cc.CreateAuraContainer(host, it.auraUnit or "player")
			if cont and cont.AddAuraSlot then
				passMouse(cont)
				-- TOPLEFT only: container size is secretly managed by Forever's engine
				if cont.ClearAllPoints and cont.SetPoint then
					cont:ClearAllPoints()
					cont:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
				end
				if cont.SetFrameLevel and host.GetFrameLevel then
					cont:SetFrameLevel((host:GetFrameLevel() or 1) + 8)
				end
				local en = rawget(_G, "Enum")
				local axis = en and en.CustomAuraContainerLayoutAxis and en.CustomAuraContainerLayoutAxis.Horizontal or 1
				if cont.SetFlowLayoutAxis then pcall(cont.SetFlowLayoutAxis, cont, axis) end
				if cont.SetUnit then pcall(cont.SetUnit, cont, it.auraUnit or "player") end

				local activeTint = it.activeBorderColor or (it.auraDebuff and { 0.30, 0.90, 1.00, 1 } or { 1.00, 0.85, 0.20, 1 })
				local ovItem = {}
				for k, v in pairs(it) do ovItem[k] = v end
				ovItem.trigger = it.auraDebuff and "debuff" or "buff"
				ovItem.borderColor = copyColor(activeTint)
				ovItem.innerBorderColor = { 0, 0, 0, 1 }
				ovItem.glow = true
				ovItem.glowStyle = "border"
				ovItem.glowColor = copyColor(activeTint)
				ovItem.customIcon = nil
				node._nativeVisuals = node._nativeVisuals or {}
				local ovNode = { item = ovItem, resolved = auraRes, _nativeVisuals = node._nativeVisuals }
				local ovFilter = (it.auraDebuff and "HARMFUL" or "HELPFUL") .. (it.auraOnlyMine and "|PLAYER" or "")

				local ok = pcall(cont.AddAuraSlot, cont, "studio_" .. it.id, ovFilter, {
					candidateFilters = { includeSpellIDs = auraIDSet },
					initializeFrame = function(btn)
						bindSlotVisual(btn, ovNode, w, h, cont, host)
					end,
				})
				if ok then
					if cont.Show then cont:Show() end
					node._container = cont
				end
			end
		end
		return
	end

	-- Fallback & specialized triggers (missing, cooldown, proc, usable, available, item_cd, power, health, swing)
	local clip = nil
	if watchesMissingAura(it) and #node.resolved.ids > 0 then
		clip = buildMissingGroupClip(node, host, w, h)
	end
	local vis = createDisplayVisual(clip or host, it, node.resolved.icon, auraLabel(it, node.resolved))
	if vis.ClearAllPoints and vis.SetAllPoints then
		vis:ClearAllPoints()
		vis:SetAllPoints(host)
	end
	node._visual = vis

	if it.glow and cc and cc.Glow then
		cc.Glow.Show(vis, {
			color = it.glowColor or it.color,
			style = it.glowStyle,
			glowBorder = it.glowBorder,
			lines = it.glowLines > 0 and it.glowLines or nil,
			thickness = it.glowThickness > 0 and it.glowThickness or nil,
			width = w,
			height = h,
		})
	elseif cc and cc.Glow then
		cc.Glow.Hide(vis)
	end
end

-- Non-secret castSignal stack reader (never compares secrets)
local function readCastSignalStacks(sig)
	if type(sig) ~= "table" or not sig.spell then return nil end
	local spell = sig.spell
	local per = tonumber(sig.perStack) or 0.2
	local maxS = tonumber(sig.maxStacks) or 5

	if per < 0 and C_Spell and C_Spell.GetSpellPowerCost then
		local ok, costs = pcall(C_Spell.GetSpellPowerCost, spell)
		local cost = ok and type(costs) == "table" and costs[1] and readable(costs[1].cost)
		if type(cost) == "number" and cost > 0 then
			local base = castBaselines[spell]
			if not base or cost < base then
				castBaselines[spell] = cost
				base = cost
			end
			local inc = (cost / base) - 1
			local s = floor(inc / abs(per) + 0.5)
			return clamp(s, 0, maxS)
		end
	elseif per > 0 and type(GetSpellInfo) == "function" then
		local _, _, _, castTime = GetSpellInfo(spell)
		local ct = readable(castTime)
		if type(ct) == "number" and ct > 0 then
			local base = castBaselines[spell]
			if not base or ct > base then
				castBaselines[spell] = ct
				base = ct
			end
			local red = 1 - (ct / base)
			local s = floor(red / per + 0.5)
			return clamp(s, 0, maxS)
		end
	end
	return nil
end

local function readAuraCountOOC(it, resolved)
	if inCombat() or not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
	for _, sid in ipairs(resolved.ids or {}) do
		local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, sid)
		if ok and type(a) == "table" then
			local apps = readable(a.applications)
			return type(apps) == "number" and apps or 1
		end
	end
	return 0
end

local SWING_SLOTS = { main = "MainHandSlot", off = "SecondaryHandSlot", ranged = "RangedSlot" }

local function swingHandFromType(swingType)
	local pst = _G.Enum and _G.Enum.PlayerSwingType
	if pst then
		if swingType == pst.MainHand then return "main" end
		if swingType == pst.OffHand then return "off" end
		if swingType == pst.Ranged then return "ranged" end
	end
	if swingType == 1 then return "off" end
	if swingType == 2 then return "ranged" end
	return "main"
end

local function swingWeaponIcon(hand)
	local slotName = SWING_SLOTS[hand or "main"] or "MainHandSlot"
	if type(GetInventorySlotInfo) == "function" and type(GetInventoryItemID) == "function" then
		local okS, slotID = pcall(GetInventorySlotInfo, slotName)
		if okS and type(slotID) == "number" then
			local okI, itemID = pcall(GetInventoryItemID, "player", slotID)
			if okI and type(itemID) == "number" and itemID > 0 and C_Item and C_Item.GetItemInfo then
				local okInfo, _, _, _, _, _, _, _, _, _, tex = pcall(C_Item.GetItemInfo, itemID)
				if okInfo and tex then return tex end
			end
		end
	end
	return 132349
end

local function isSwingActive(node)
	local d = swingData[node.item.swingHand or "main"]
	if not (d and d.duration and d.duration > 0) then return false end
	local now = GetTime and GetTime() or 0
	return now < d.expirationTime
end

local function updateSwingNode(node)
	local vis = node._visual
	if not vis then return end
	local it = node.item
	if vis._icon and not it.customIcon and vis._icon.SetTexture then
		vis._icon:SetTexture(swingWeaponIcon(it.swingHand))
	end
	if previewing then
		if vis._bar then
			if vis._bar.SetMinMaxValues then vis._bar:SetMinMaxValues(0, 1) end
			if vis._bar.SetValue then vis._bar:SetValue(0.65) end
		end
		node._marksFor = nil
		placeMarks(vis, node, AE.PreviewSeconds(it), it.barElapsed)
		if vis._dur and vis._dur.SetText and it.showTimer ~= false then
			vis._dur:SetText("1.6")
		end
		return
	end
	local d = swingData[it.swingHand or "main"]
	if not (d and d.duration > 0) then return end
	local now = GetTime and GetTime() or 0
	local rem = max(0, d.expirationTime - now)
	if vis._bar then
		if vis._bar.SetMinMaxValues then pcall(vis._bar.SetMinMaxValues, vis._bar, 0, d.duration) end
		if vis._bar.SetValue then pcall(vis._bar.SetValue, vis._bar, it.barElapsed and (d.duration - rem) or rem) end
		if node._marksFor ~= d.duration then
			node._marksFor = d.duration
			placeMarks(vis, node, d.duration, it.barElapsed)
		end
	end
	if vis._dur and vis._dur.SetText and it.showTimer ~= false then
		vis._dur:SetText(string.format("%.1f", rem))
	end
end

local function resolveCooldownSpellID(node)
	local id = node._cdSpellID
	if not id then
		local rawID = tonumber(node.item.query)
		if not node.item.exactID and SI() and SI().HighestKnownID and node.resolved then
			id = SI().HighestKnownID(node.resolved) or node.resolved.primaryID or rawID
		else
			id = (node.resolved and node.resolved.primaryID) or rawID
		end
		if not id then return nil end
		node._cdSpellID = id
	end
	if not node.item.exactID and C_Spell then
		-- A spell that has taken this one's place (a talent, a proc) brings its own cooldown.
		local override = readable((pcallCall(C_Spell.GetOverrideSpell, id)))
		if type(override) == "number" and override > 0 then id = override end
	end
	if (id == 29515 or id == 61304) and C_Spell and C_Spell.GetSpellCooldown then
		local ok, info = pcall(C_Spell.GetSpellCooldown, id)
		if not ok or info == nil then
			local alt = (id == 29515) and 61304 or 29515
			local ok2, info2 = pcall(C_Spell.GetSpellCooldown, alt)
			if ok2 and info2 ~= nil then return alt end
		end
	end
	return id
end

local function isProcActive(node)
	for _, sid in ipairs(node.resolved.ids or {}) do
		if activeProcs[sid] then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Cooldowns. In a fight their start and length are secret: only whether one runs can be read, and the time
-- left is the client's duration object, which the client draws. A node keeps what its last reading said:
--   _cdState    { startTime, duration, expirationTime } while the numbers can be read
--   _cdObj      the duration object while they cannot
--   _cdBusy     it cannot be used yet: a cooldown of its own, not the global one
--   _cdCharges  the charges left of a spell that has them (may be secret)
-- A weapon's enchant, a cast and a totem (readTimed) keep theirs in the same fields: _cdBusy says it is there.
---------------------------------------------------------------------------

local function now() return GetTime and GetTime() or 0 end

local function setCooldownTimes(node, start, duration)
	if duration > 0 and start + duration > now() then
		node._cdState = { startTime = start, duration = duration, expirationTime = start + duration }
		return true
	end
	return false
end

local function durationIsZero(durObj) return durObj:IsZero() end

-- The numbers are secret and a cooldown runs: the spell's own, or only the global one?
local function isOwnCooldown(info, durObj, fromEvent, before)
	local ok, zero = pcall(durationIsZero, durObj)
	zero = readable(zero)
	if ok and type(zero) == "boolean" then return not zero end
	-- isOnGCD is only right while the game reports cooldowns (SPELL_UPDATE_COOLDOWN).
	if fromEvent or before == nil then return readable(info.isOnGCD) ~= true end
	return before
end

local function readSpellCooldown(node, spellID, fromEvent, before)
	local isGCD = GCD_SPELLS[spellID] == true
	local info = pcallCall(C_Spell.GetSpellCooldown, spellID)
	if type(info) ~= "table" then
		node._cdObj = pcallCall(C_Spell.GetSpellCooldownDuration, spellID, not isGCD)
		return
	end
	local active = readable(info.isActive)
	local start, duration = readable(info.startTime), readable(info.duration)
	if type(start) == "number" and type(duration) == "number" then
		if active ~= false and (isGCD or duration > GCD_MAX) then
			node._cdBusy = setCooldownTimes(node, start, duration)
		end
	elseif active ~= false then
		node._cdObj = pcallCall(C_Spell.GetSpellCooldownDuration, spellID, not isGCD)
		node._cdBusy = isGCD or isOwnCooldown(info, node._cdObj, fromEvent, before)
	end
	-- Its cooldown waits for something to end (Stealth, a held Presence of Mind).
	if readable(info.isEnabled) == false then node._cdBusy = true end
end

-- A spell with charges left can be used; the next charge's time still shows.
local function readSpellCharges(node, spellID)
	local info = pcallCall(C_Spell.GetSpellCharges, spellID)
	if type(info) ~= "table" then return end
	local most = readable(info.maxCharges)
	if type(most) == "number" and most <= 1 then return end
	node._cdCharges = info.currentCharges
	if node._cdBusy then return end
	local start, duration = readable(info.cooldownStartTime), readable(info.cooldownDuration)
	if type(start) == "number" and type(duration) == "number" then
		setCooldownTimes(node, start, duration)
	elseif readable(info.isActive) == true then
		node._cdObj = pcallCall(C_Spell.GetSpellChargeDuration, spellID, true)
		node._cdRecharging = node._cdObj ~= nil
	end
end

local function readItemCooldown(node)
	local id = node.item.itemID
	if id <= 0 then return end
	for _, fn in ipairs({
		C_Container and C_Container.GetItemCooldown or false,
		C_Item and C_Item.GetItemCooldown or false,
		rawget(_G, "GetItemCooldown") or false,
	}) do
		local start, duration = pcallCall(fn, id)
		start, duration = readable(start), readable(duration)
		if type(start) == "number" and type(duration) == "number" then
			node._cdBusy = duration > GCD_MAX and setCooldownTimes(node, start, duration)
			return
		end
	end
end

-- The game sends no event when a cooldown ends: an unseen sweep that lasts as long tells. Shown at no
-- opacity: a hidden one may never finish.
local onCooldownEnd
local function watchCooldown(node)
	local watcher = cooldownWatchers[node.id]
	local state, durObj = node._cdState, node._cdObj
	if not (node._cdBusy and (state or durObj)) then
		if watcher and watcher.Clear then watcher:Clear() end
		return
	end
	if not watcher then
		local id = node.id
		watcher = CreateFrame("Cooldown", nil, UIParent, "CooldownFrameTemplate")
		watcher:SetSize(1, 1)
		watcher:SetPoint("CENTER")
		watcher:SetAlpha(0)
		watcher:SetDrawSwipe(false)
		watcher:SetDrawEdge(false)
		watcher:SetDrawBling(false)
		watcher:SetHideCountdownNumbers(true)
		watcher:EnableMouse(false)
		watcher.noCooldownCount = true
		watcher:SetScript("OnCooldownDone", function()
			if nodes[id] then onCooldownEnd(nodes[id]) end
		end)
		watcher:Show()
		cooldownWatchers[id] = watcher
	end
	if state then
		local warns = node.item.mode == "missing_or_expiring" and node._canMiss and not node._expiring
		local warnBefore = warns and node.item.pandemic or 0
		pcall(watcher.SetCooldown, watcher, state.startTime, max(0.01, state.duration - warnBefore))
	else
		pcall(watcher.SetCooldownFromDurationObject, watcher, durObj, true)
	end
end

-- fromEvent: called while the game reports cooldowns.
local function readCooldown(node, fromEvent)
	local before = node._cdBusy
	node._cdState, node._cdObj, node._cdBusy, node._cdCharges, node._cdRecharging = nil, nil, false, nil, nil
	if node.item.trigger == "item_cd" then
		readItemCooldown(node)
	else
		local spellID = C_Spell and resolveCooldownSpellID(node)
		if spellID then
			readSpellCooldown(node, spellID, fromEvent, before)
			readSpellCharges(node, spellID)
		end
	end
	watchCooldown(node)
end

local WEAPON_SLOTS = { main = 16, off = 17, ranged = 18 }

function AE.WeaponIcon(hand)
	return readable((pcallCall(GetInventoryItemTexture, "player", WEAPON_SLOTS[hand] or 16))) or 132349
end

-- A shield, a held book or an empty hand has no enchant to miss.
local function holdsWeapon(slot)
	local id = readable((pcallCall(GetInventoryItemID, "player", slot)))
	if type(id) ~= "number" then return false end
	local ok, _, _, _, _, _, class = pcall(C_Item and C_Item.GetItemInfoInstant, id)
	return not ok or class == nil or class == 2
end

-- The client tells what is left of an enchant, not how long it was: that is what was left when it was seen
-- to come, or the usual length that fits.
local enchantSeen = {}
local function enchantLength(hand, left)
	local seen, ends = enchantSeen[hand], now() + left
	if not (seen and seen.ends and abs(seen.ends - ends) < 3) then
		local total = ceil(left)
		for _, usual in ipairs(seen and {} or { 600, 1800, 3600 }) do
			if left <= usual then total = usual break end
		end
		seen = { ends = ends, total = total }
		enchantSeen[hand] = seen
	end
	return seen.total
end

local readTimedBy = {}

function readTimedBy.enchant(node)
	local hand = node.item.swingHand
	local slot = WEAPON_SLOTS[hand]
	node._canMiss = holdsWeapon(slot)
	node._liveIcon = AE.WeaponIcon(hand)
	for _, e in ipairs(ns.PlayerAuras and ns.PlayerAuras.WeaponEnchants() or {}) do
		if e.inv == slot then
			local total = enchantLength(hand, e.remaining)
			node._cdBusy = true
			setCooldownTimes(node, now() + e.remaining - total, total)
			if type(e.charges) == "number" and e.charges > 0 then node._cdCharges = e.charges end
			if e.tex then node._liveIcon = e.tex end
			return
		end
	end
	if node._canMiss then enchantSeen[hand] = {} end
end

function readTimedBy.totem(node, ended)
	node._canMiss = true
	if ended then return end
	local wanted = node.item.totemSlot
	for slot = max(1, wanted), wanted > 0 and wanted or 4 do
		local ok, _, name, start, duration, icon = pcall(GetTotemInfo, slot)
		if ok then
			local from, length = readable(start), readable(duration)
			if type(from) == "number" and type(length) == "number" then
				node._cdBusy = setCooldownTimes(node, from, length)
			else
				node._cdObj = pcallCall(GetTotemDuration, slot)
				node._cdBusy = node._cdObj ~= nil
			end
			if node._cdBusy then
				node._liveName, node._liveIcon = name, icon
				return
			end
		end
	end
end

function readTimedBy.cast(node, ended)
	if ended then return end
	local unit = node.item.unit
	local timer = UnitCastingDuration
	local ok, name, _, icon, starts, ends, _, _, fixed = pcall(UnitCastingInfo, unit)
	if not ok or name == nil then
		timer = UnitChannelDuration
		ok, name, _, icon, starts, ends, _, fixed = pcall(UnitChannelInfo, unit)
		if not ok or name == nil then return end
	end
	if node.item.interruptOnly then
		if readable((pcallCall(UnitCanAttack, "player", unit))) == false then return end
		if isSecret(fixed) then node._fixed = fixed
		elseif fixed == true then return end
	end
	local from, to = readable(starts), readable(ends)
	if type(from) == "number" and type(to) == "number" then
		node._cdBusy = setCooldownTimes(node, from / 1000, (to - from) / 1000)
	else
		node._cdObj = pcallCall(timer, unit)
		node._cdBusy = true
	end
	node._liveName, node._liveIcon = name, icon
end

-- What a weapon's enchant, a cast or a totem says of itself, in a cooldown's fields and these:
--   _canMiss   its absence means something (a weapon is held)
--   _expiring  it ends within the seconds its aura warns before
--   _liveName, _liveIcon   its own (may be secret)
--   _fixed     whether the cast cannot be interrupted, when only the client may know
-- ended: its time is over or an event said so, though the client may still name it.
local function readTimed(node, ended)
	node._cdState, node._cdObj, node._cdBusy, node._cdCharges, node._cdRecharging = nil, nil, false, nil, nil
	node._canMiss, node._expiring, node._liveName, node._liveIcon, node._fixed = false, false, nil, nil, nil
	readTimedBy[node.item.trigger](node, ended)
	local state, it = node._cdState, node.item
	node._canMiss = node._canMiss and it.mode ~= "normal"
	if state and it.mode == "missing_or_expiring" and it.pandemic > 0 then
		node._expiring = state.expirationTime - now() <= it.pandemic + 0.05
	end
	watchCooldown(node)
end

local function timedShown(node)
	local mode = node.item.mode
	if mode == "normal" then return node._cdBusy end
	return node._canMiss and (mode == "always" or not node._cdBusy or node._expiring)
end

-- The font string that says the time left, if this aura shows it.
local function timerText(vis, it)
	if it.showTimer == false or not (vis._dur and vis._dur.SetText) then return nil end
	if it.display == "text" and not it.textFormat:find("%%p") then return nil end
	return vis._dur
end

local function stopTimerText(node)
	if node._cdText and CC() then CC().UnbindDurationText(node._cdText) end
	node._cdText = nil
end

-- What a text aura says when it has no time to tell: its name, for one that shows without a time.
local function timelessText(node)
	local it = node.item
	if previewing then return "8" end
	if it.display ~= "text" or it.textFormat:find("%%n") then return "" end
	if TIMED_TRIGGERS[it.trigger] or it.trigger == "available" or it.trigger == "usable" or it.showOnReady then
		return auraLabel(it, node.resolved) or ""
	end
	return ""
end

-- What runs on readable numbers is written by the addon, tick by tick.
local function tickCooldown(node)
	local state, vis, it = node._cdState, node._visual, node.item
	if not (state and vis) then return end
	local left = max(0, state.expirationTime - now())
	if vis._bar then
		pcall(vis._bar.SetMinMaxValues, vis._bar, 0, state.duration)
		pcall(vis._bar.SetValue, vis._bar, it.barElapsed and (state.duration - left) or left)
	end
	local fs = timerText(vis, it)
	if fs then fs:SetText(left > 0 and CC().FormatTimeLeft(left, it.tenthsThreshold) or "") end
end

local function drawCooldown(node)
	local vis, it, cc = node._visual, node.item, CC()
	if not vis then return end
	local cd, bar, fs = it.showSwipe ~= false and vis._cd or nil, vis._bar, timerText(vis, it)
	local state, durObj = node._cdState, node._cdObj
	local ownNumbers = false -- the sweep's own numbers, where the client binds no text
	if state then
		stopTimerText(node)
		if cd and cd.SetCooldown then pcall(cd.SetCooldown, cd, state.startTime, state.duration) end
		tickCooldown(node)
		placeMarks(vis, node, state.duration, it.barElapsed)
	else
		if durObj then
			if cd and cd.SetCooldownFromDurationObject then pcall(cd.SetCooldownFromDurationObject, cd, durObj, true) end
			if fs then
				node._cdText = cc.BindDurationText(fs, durObj, { formatter = cc.CreateTimerFormatter(it.tenthsThreshold, true) })
				if not node._cdText then
					fs:SetText("")
					ownNumbers = true
				end
			end
		else
			stopTimerText(node)
			if cd and cd.Clear then pcall(cd.Clear, cd) end
			if fs then fs:SetText(timelessText(node)) end
		end
		if bar then
			if durObj and (node._cdBusy or node._cdRecharging or not C_Spell.GetSpellCooldown) then
				cc.SetTimerDuration(bar, durObj, not it.barElapsed, false)
				placeMarks(vis, node, pcallCall(durObj.GetTotalDuration, durObj), it.barElapsed)
			else
				local empty = it.showOnCooldown or (TIMED_TRIGGERS[it.trigger] and it.mode ~= "missing_or_expiring")
				pcall(bar.SetMinMaxValues, bar, 0, 1)
				pcall(bar.SetValue, bar, empty and (previewing and 0.65 or 0) or 1)
				placeMarks(vis, node, previewing and AE.PreviewSeconds(it, node.resolved) or nil, it.barElapsed)
			end
		end
	end
	if cd and cd.SetHideCountdownNumbers and (node._cdNumbers or false) ~= ownNumbers then
		node._cdNumbers = ownNumbers
		cd:SetHideCountdownNumbers(not ownNumbers)
	end
	if node._cdCharges and vis._count and it.showStacks ~= false and vis._count.SetFormattedText then
		pcall(vis._count.SetFormattedText, vis._count, "%d", node._cdCharges)
	end
end

-- The name, icon and charges of what is there, gray for what is missed. A cast that only the client knows to
-- be interruptible is drawn, and the client hides it if it is not.
local function paintTimed(node)
	local vis, it = node._visual, node.item
	if not vis then return end
	local missed = it.mode == "always" and not node._cdBusy and not previewing
	if vis._icon then
		if not it.customIcon then
			local icon = node.resolved.icon
			if node._liveIcon ~= nil then icon = node._liveIcon end
			pcall(vis._icon.SetTexture, vis._icon, icon)
		end
		if it.desaturateInactive ~= false then pcall(vis._icon.SetDesaturated, vis._icon, missed) end
	end
	if vis._name and it.showName ~= false and (it.display == "bar" or it.textFormat:find("%%n")) then
		local name = auraLabel(it, node.resolved)
		if node._liveName ~= nil then name = node._liveName end
		pcall(vis._name.SetText, vis._name, name)
	end
	if vis._count and node._cdCharges == nil then vis._count:SetText("") end
	if it.interruptOnly then
		if node._fixed ~= nil and not previewing then
			CC().SetAlphaFromBool(vis, node._fixed, 0, 1)
		else
			vis:SetAlpha(1)
		end
	end
end

-- The icon's state: gray and dark while it cannot be used, blue without mana, red out of range; a glow while
-- it is queued or lit by a proc.
local function paintUsability(node)
	local vis, it, cc = node._visual, node.item, CC()
	if not vis then return end
	local spellID = it.trigger ~= "item_cd" and resolveCooldownSpellID(node) or nil
	if not spellID and it.trigger ~= "item_cd" then return end
	local busy = node._cdBusy == true

	local usableVal, oomVal
	if spellID and C_Spell and C_Spell.IsSpellUsable then
		local okU, rawU, rawOOM = pcall(C_Spell.IsSpellUsable, spellID)
		if okU then
			usableVal = readable(rawU)
			oomVal = readable(rawOOM)
		end
	end

	if vis._icon and vis._icon.SetDesaturated and it.desaturateInactive ~= false then
		pcall(vis._icon.SetDesaturated, vis._icon, busy or (usableVal == false and oomVal ~= true))
	end

	if vis._icon and vis._icon.SetVertexColor then
		local tint = it.color or { 1, 1, 1, 1 }
		if oomVal == true then
			tint = { 0.38, 0.52, 1.0, 1 }
		elseif busy then
			tint = { 0.62, 0.62, 0.68, 1 }
		end
		local inRange
		if it.rangeCheck and spellID and C_Spell and C_Spell.IsSpellInRange then
			local ok, r = pcall(C_Spell.IsSpellInRange, spellID, it.unit ~= "player" and it.unit or "target")
			if ok then inRange = r end
		end
		if type(inRange) ~= "nil" and cc and cc.SetVertexColorFromBool then
			cc.SetVertexColorFromBool(vis._icon, inRange, tint, { 0.95, 0.25, 0.25, 1 })
		else
			vis._icon:SetVertexColor(tint[1] or 1, tint[2] or 1, tint[3] or 1, tint[4] or 1)
		end
	end

	if it.glow or not (cc and cc.Glow) then return end
	local queued = false
	if it.queuedCheck and spellID and type(IsCurrentSpell) == "function" then
		local okQ, q = pcall(IsCurrentSpell, spellID)
		queued = okQ and readable(q) == true or false
	end
	local w, h = itemDimensions(it)
	if queued then
		cc.Glow.Show(vis, { style = "border", color = { 1.0, 0.88, 0.22, 0.95 }, width = w, height = h })
	elseif COOLDOWN_TRIGGERS[it.trigger] and isProcActive(node) then
		cc.Glow.Show(vis, { style = "proc", color = it.glowColor or { 1.0, 0.82, 0.20, 0.9 }, width = w, height = h })
	else
		cc.Glow.Hide(vis)
	end
end

local function isPlayerSpellKnown(spellID, exactOnly)
	local id = tonumber(spellID)
	if not id or id <= 0 then return true end
	if SI() and SI().IsSpellKnownAnyRank then
		return SI().IsSpellKnownAnyRank(id, exactOnly)
	end
	if type(IsPlayerSpell) == "function" then
		local ok, k = pcall(IsPlayerSpell, id)
		if ok and readable(k) ~= nil then return readable(k) == true end
	end
	if type(IsSpellKnown) == "function" then
		local ok, k = pcall(IsSpellKnown, id)
		if ok and readable(k) ~= nil then return readable(k) == true end
	end
	return false
end

local function matchesRace(raceOnly)
	if type(raceOnly) ~= "string" or raceOnly == "" then return true end
	if type(UnitRace) ~= "function" then return true end
	local ok, locName, fileTok = pcall(UnitRace, "player")
	if not ok then return true end
	locName = readable(locName)
	fileTok = readable(fileTok)
	local l = locName and tostring(locName):lower() or ""
	local t = fileTok and tostring(fileTok):lower() or ""
	for part in raceOnly:gmatch("[^,;]+") do
		local p = part:match("^%s*(.-)%s*$"):lower()
		local pc = p:gsub("%s+", "")
		if p ~= "" and (p == l or p == t or pc == t or (p == "undead" and t == "scourge") or (p == "scourge" and t == "undead")) then
			return true
		end
	end
	return false
end

local DRUID_BEAR_SPELLS = { [5487] = true, [9634] = true }
local DRUID_CAT_SPELLS = { [768] = true }
local DRUID_MOONKIN_SPELLS = { [24858] = true }

local function druidSemanticForm()
	local f = type(GetShapeshiftForm) == "function" and readable(select(2, pcall(GetShapeshiftForm))) or 0
	if f == 0 then return "caster", 0 end
	if type(GetShapeshiftFormInfo) == "function" then
		local ok, _, _, _, sid = pcall(GetShapeshiftFormInfo, f)
		sid = ok and readable(sid) or nil
		if sid then
			if DRUID_BEAR_SPELLS[sid] then return "bear", f end
			if DRUID_CAT_SPELLS[sid] then return "cat", f end
			if DRUID_MOONKIN_SPELLS[sid] then return "moonkin", f end
		end
	end
	if type(UnitPowerType) == "function" then
		local okP, pt = pcall(UnitPowerType, "player")
		pt = okP and readable(pt) or nil
		if pt == 1 then return "bear", f end
		if pt == 3 then return "cat", f end
	end
	if f == 1 then return "bear", f end
	if f == 3 then return "cat", f end
	if f == 5 then return "moonkin", f end
	return "other", f
end

local function matchesStances(it)
	if type(GetShapeshiftForm) ~= "function" then return true end
	if type(it.stances) == "string" and it.stances ~= "" then
		local ok, form = pcall(GetShapeshiftForm)
		local rf = ok and readable(form)
		if type(rf) ~= "number" then return true end
		local sem
		for tok in it.stances:gmatch("[^,;]+") do
			local trimmed = tok:match("^%s*(.-)%s*$"):lower()
			local n = tonumber(trimmed)
			if n then
				if n == rf then return true end
			elseif trimmed ~= "" then
				if not sem then sem = druidSemanticForm() end
				if trimmed == sem then return true end
				if trimmed == "caster" and sem == "moonkin" then return true end
			end
		end
		return false
	end
	if it.stanceOnly and it.stanceOnly > 0 then
		local ok, form = pcall(GetShapeshiftForm)
		if ok and readable(form) ~= it.stanceOnly then return false end
	end
	return true
end

-- The conditions that last: class, talents, race, known spells.
local function isLoadable(it)
	if not it.enabled then return false end
	if it.classOnly and it.classOnly ~= playerClass() then return false end
	if it.specOnly and it.specOnly ~= "" and it.specOnly ~= AE.DetectPlayerSpec() then return false end
	if not matchesRace(it.raceOnly) then return false end
	if it.talentSpellID and it.talentSpellID > 0 and not isPlayerSpellKnown(it.talentSpellID, false) then return false end
	if it.knownSpellID and it.knownSpellID > 0 and not isPlayerSpellKnown(it.knownSpellID, it.exactKnown) then return false end
	if it.notKnownSpellID and it.notKnownSpellID > 0 and isPlayerSpellKnown(it.notKnownSpellID, it.exactKnown) then return false end
	return true
end

local function passesLoadConditions(node)
	local it = node.item
	if not node.loadable then return false end
	if it.combatOnly and not inCombat() then return false end
	if it.outOfCombatOnly and inCombat() then return false end
	if not matchesStances(it) then return false end
	if it.instanceOnly and it.instanceOnly ~= "" then
		if type(IsInInstance) == "function" then
			local ok, inInst, instType = pcall(IsInInstance)
			if ok then
				if not inInst then return false end
				if it.instanceOnly == "party" and instType ~= "party" then return false end
				if it.instanceOnly == "raid" and instType ~= "raid" then return false end
				if it.instanceOnly == "pvp" and instType ~= "pvp" and instType ~= "arena" then return false end
			end
		end
	end
	return true
end

local function isUsableReady(node)
	local spellID = resolveCooldownSpellID(node)
	if not spellID then return false end
	if C_Spell and C_Spell.IsSpellUsable then
		local ok, usable = pcall(C_Spell.IsSpellUsable, spellID)
		if ok and readable(usable) == false then return false end
	end
	return not (node.item.trigger == "available" and node._cdBusy)
end

local function isMissingActiveOOC(node)
	local it = node.item
	if #(node.resolved.ids or {}) == 0 then return false end
	if inCombat() or not C_UnitAuras or not C_UnitAuras.GetPlayerAuraBySpellID then return true end
	if (it.unit or "player") ~= "player" then return true end
	for _, sid in ipairs(node.resolved.ids or {}) do
		local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, sid)
		if ok and a then
			if it.mode == "missing_or_expiring" and it.pandemic > 0 then
				local exp = readable(a.expirationTime)
				local now = GetTime and GetTime() or 0
				if type(exp) == "number" and exp > 0 and (exp - now) <= it.pandemic then
					return true
				end
			end
			return false
		end
	end
	return true
end

local POWER_TYPE_COLORS = {
	[0] = { 0.16, 0.48, 0.96, 1 },
	[1] = { 0.88, 0.22, 0.22, 1 },
	[2] = { 0.95, 0.56, 0.20, 1 },
	[3] = { 0.98, 0.86, 0.20, 1 },
	[4] = { 0.96, 0.78, 0.20, 1 },
}

local identityCurve
local function getIdentityCurve()
	if not identityCurve and CC() and CC().CreateLinearCurve then
		identityCurve = CC().CreateLinearCurve({ { 0, 0 }, { 1, 1 } })
	end
	return identityCurve
end

local function updateItemGatesAndPips(node)
	local it = node.item
	local cc = CC()
	local vis = node._visual
	if (it.trigger == "power" or it.trigger == "health") and vis and vis._bar and vis._bar.SetValue then
		if previewing then
			local isCombo = (it.trigger == "power" and it.powerType == 4)
			pcall(vis._bar.SetMinMaxValues, vis._bar, 0, isCombo and 5 or 100)
			pcall(vis._bar.SetValue, vis._bar, isCombo and 3 or 72)
			placeMarks(vis, node, AE.PreviewSeconds(it))
			if vis._dur and vis._dur.SetText and it.showTimer ~= false then
				vis._dur:SetText(isCombo and "3" or "72")
			end
		elseif it.trigger == "power" then
			local u = it.unit or "player"
			local rawPT = it.powerType or 0
			local pt = rawPT
			if pt == -1 then
				pt = (UnitPowerType and readable(UnitPowerType(u))) or 0
				local col = POWER_TYPE_COLORS[pt]
				if col and vis._bar.SetStatusBarColor then
					vis._bar:SetStatusBarColor(col[1], col[2], col[3], col[4])
				end
			end
			local cur = UnitPower and UnitPower(u, pt)
			if cur == nil and pt == 4 and type(GetComboPoints) == "function" then
				cur = GetComboPoints("player", "target")
			end
			local mx = UnitPowerMax and UnitPowerMax(u, pt)
			if mx == nil and pt == 4 then mx = 5 end
			placeMarks(vis, node, mx)

			if cur ~= nil and mx ~= nil then
				if cc and cc.SetBarMinMax then
					cc.SetBarMinMax(vis._bar, 0, mx)
					cc.SetBarValue(vis._bar, cur, true)
				else
					pcall(vis._bar.SetMinMaxValues, vis._bar, 0, mx)
					pcall(vis._bar.SetValue, vis._bar, cur)
				end
			elseif UnitPowerPercent and getIdentityCurve() then
				local ok, val = pcall(UnitPowerPercent, u, pt, false, getIdentityCurve())
				if ok and val ~= nil then
					pcall(vis._bar.SetMinMaxValues, vis._bar, 0, 1)
					pcall(vis._bar.SetValue, vis._bar, val)
				end
			end

			if vis._dur and it.showTimer ~= false then
				local rc = readable(cur)
				if type(rc) == "number" and vis._dur.SetText then
					vis._dur:SetText(tostring(floor(rc)))
				elseif cur ~= nil and vis._dur.SetFormattedText then
					pcall(vis._dur.SetFormattedText, vis._dur, "%d", cur)
				end
			end
		else
			local u = it.unit or "player"
			local cur = UnitHealth and UnitHealth(u)
			local mx = UnitHealthMax and UnitHealthMax(u)
			placeMarks(vis, node, 100) -- percent
			if cur ~= nil and mx ~= nil then
				if cc and cc.SetBarMinMax then
					cc.SetBarMinMax(vis._bar, 0, mx)
					cc.SetBarValue(vis._bar, cur, true)
				else
					pcall(vis._bar.SetMinMaxValues, vis._bar, 0, mx)
					pcall(vis._bar.SetValue, vis._bar, cur)
				end
			elseif UnitHealthPercent and getIdentityCurve() then
				local ok, val = pcall(UnitHealthPercent, u, false, getIdentityCurve())
				if ok and val ~= nil then
					pcall(vis._bar.SetMinMaxValues, vis._bar, 0, 1)
					pcall(vis._bar.SetValue, vis._bar, val)
				end
			end
			if vis._dur and it.showTimer ~= false then
				local rc = readable(cur)
				if type(rc) == "number" and vis._dur.SetText then
					vis._dur:SetText(tostring(floor(rc)))
				elseif cur ~= nil and vis._dur.SetFormattedText then
					pcall(vis._dur.SetFormattedText, vis._dur, "%d", cur)
				end
			end
		end
	end
	if cc then
		if it.powerGate ~= "" then
			cc.ApplyPowerGate(node.frame, "player", it.powerType, it.powerGate, it.powerThreshold)
		elseif it.healthGate ~= "" then
			cc.ApplyHealthGate(node.frame, it.unit or "player", it.healthGate, it.healthThreshold)
		elseif node.frame.SetAlpha then
			node.frame:SetAlpha(1)
		end
	end
	if it.display == "overlay" and it.pipCount > 0 then
		local count = stackTestCounts[it.id] or readCastSignalStacks(it.castSignal) or readAuraCountOOC(it, node.resolved) or 0
		AE._updatePipState(node, count)
	end
end

-- Whether a cooldown is in the state its aura is made to show.
local function cooldownShown(node)
	local it = node.item
	if previewing then return true end
	if it.showOnCooldown then return node._cdBusy == true end
	if it.showOnReady then return not node._cdBusy end
	return true
end

local function nodeVisible(node)
	local it = node.item
	if not passesLoadConditions(node) then return false end
	if previewing then return true end
	if (it.trigger == "buff" or it.trigger == "debuff") and not node._container then
		return false
	end

	if it.trigger == "proc" then
		return isProcActive(node)
	elseif it.trigger == "swing" then
		return isSwingActive(node)
	elseif it.trigger == "cooldown" or it.trigger == "item_cd" then
		return cooldownShown(node)
	elseif it.trigger == "usable" or it.trigger == "available" then
		return isUsableReady(node)
	elseif TIMED_TRIGGERS[it.trigger] then
		return timedShown(node)
	elseif watchesMissingAura(it) then
		return isMissingActiveOOC(node)
	elseif (it.trigger == "power" or it.trigger == "health") and it.unit ~= "player" then
		if type(UnitExists) == "function" and readable(UnitExists(it.unit)) ~= true then
			return false
		end
	end
	return true
end

-- In a fight the client moves, shows and hides only what is not protected.
local function canChange(frame)
	return not (InCombatLockdown and InCombatLockdown()) or not (frame.IsProtected and frame:IsProtected())
end

-- Shows or hides a node by what was last read of it, and draws what it says.
local function showNode(node)
	local frame = node.frame
	if not frame then return end
	if node._previewVis and node._previewVis.SetShown then
		node._previewVis:SetShown(previewing)
	end
	local vis = nodeVisible(node)
	if vis ~= frame:IsShown() and canChange(frame) then
		frame:SetShown(vis)
		layoutDirty = true
		if vis then soundOnShow(node) end
	end
	if not vis then return end
	local trigger = node.item.trigger
	if trigger == "swing" then
		updateSwingNode(node)
	elseif TIMED_TRIGGERS[trigger] then
		drawCooldown(node)
		paintTimed(node)
	else
		if COOLDOWN_TRIGGERS[trigger] then drawCooldown(node) end
		-- Its other half, the active aura, is the client's to show: only the cooldown comes and goes.
		if trigger == "cooldown_aura" and node._visual then node._visual:SetShown(cooldownShown(node)) end
		paintUsability(node)
	end
	updateItemGatesAndPips(node)
end

local function updateFallbackVisibility(node)
	if COOLDOWN_TRIGGERS[node.item.trigger] then readCooldown(node)
	elseif TIMED_TRIGGERS[node.item.trigger] then readTimed(node) end
	showNode(node)
end

local function hidePreviewTooltip(frame)
	local tip = GameTooltip
	if tip and tip.IsOwned and tip:IsOwned(frame) then tip:Hide() end
end

local function configurePreviewTooltip(node)
	local f = node.frame
	local tip = GameTooltip
	if not (f and tip and tip.SetOwner) then return end
	if not previewing then hidePreviewTooltip(f) end
	-- The scripts are there only while previewing.
	if not previewing and f._arTipBound then
		f._arTipBound = nil
		f:SetScript("OnEnter", nil)
		f:SetScript("OnLeave", nil)
	elseif previewing and not f._arTipBound then
		f._arTipBound = true
		f:SetScript("OnEnter", function(self)
			if inCombat() or not previewing then return end
			local spellID = node.resolved and node.resolved.primaryID
			local label = auraLabel(node.item, node.resolved)
			tip:SetOwner(self, "ANCHOR_TOP")
			if spellID and tip.SetSpellByID then tip:SetSpellByID(spellID)
			elseif tip.SetText then tip:SetText(label) end
			if tip.Show then tip:Show() end
		end)
		f:SetScript("OnLeave", hidePreviewTooltip)
	end
	passMouse(f, previewing)
end

-- Gives every aura its place in its group. In a fight too: auras come and go there.
local function layoutGroups()
	if not layoutDirty then return end
	layoutDirty = false
	local byGroup = {}
	for _, g in ipairs(layoutList) do byGroup[g.id] = {} end

	for _, id in ipairs(nodeOrder) do
		local nd = nodes[id]
		if nd and nd.frame then
			local g = nd.group
			if not canChange(nd.frame) then
				layoutDirty = true -- when the fight ends
			elseif not g then
				local pt, rel, x, y = posForItem(nd.item.id)
				nd.frame:ClearAllPoints()
				nd.frame:SetPoint(pt, UIParent, rel, x, y)
			elseif g.grow ~= "STATIC" and g.collapse and not previewing and not nd.frame:IsShown() then
				-- Without a point of its own it could not be drawn if it had to show before its turn here.
				if not nd.placed then nd.frame:SetPoint("CENTER", groupFrames[g.id], "CENTER", 0, 0) end
			else
				byGroup[g.id][#byGroup[g.id] + 1] = nd
			end
			nd.placed = true
		end
	end

	for _, g in ipairs(layoutList) do
		local gf = groupFrames[g.id]
		local list = byGroup[g.id]
		if g.sortBy == "name" then
			table.sort(list, function(a, b) return (a.item.name or "") < (b.item.name or "") end)
		end
		if gf and #list > 0 then
			local gap = g.spacing or 6
			local n = #list
			local totalW, totalH, maxW, maxH = 0, 0, 0, 0
			for i, nd in ipairs(list) do
				local w, h = itemDimensions(nd.item)
				local effW = w
				if nd.item.multiSlot then
					local slots = nd.item.maxSlots or 6
					effW = w * slots + 3 * max(0, slots - 1)
				end
				totalW = totalW + effW + (i > 1 and gap or 0)
				totalH = totalH + h + (i > 1 and gap or 0)
				maxW = max(maxW, effW)
				maxH = max(maxH, h)
			end
			if gf.SetSize and canChange(gf) then
				if g.grow == "STATIC" then
					gf:SetSize(1, 1)
				elseif g.grow == "GRID" then
					local cols = min(n, g.gridCols or 4)
					local rows = ceil(n / max(1, cols))
					gf:SetSize(cols * (maxW + gap) - gap, rows * (maxH + gap) - gap)
				elseif g.grow == "UP" or g.grow == "DOWN" or g.grow == "CENTER_V" then
					gf:SetSize(maxW, max(20, totalH))
				else
					gf:SetSize(max(20, totalW), maxH)
				end
			end

			if g.grow == "STATIC" then
				for _, nd in ipairs(list) do
					nd.frame:ClearAllPoints()
					nd.frame:SetPoint(nd.item.selfPoint or "CENTER", gf, nd.item.anchorPoint or "CENTER", nd.item.offsetX or 0, nd.item.offsetY or 0)
				end
			elseif g.grow == "GRID" then
				local cols = max(1, g.gridCols or 4)
				for i, nd in ipairs(list) do
					local idx = i - 1
					local col = idx % cols
					local row = floor(idx / cols)
					nd.frame:ClearAllPoints()
					nd.frame:SetPoint("TOPLEFT", gf, "TOPLEFT", col * (maxW + gap), -row * (maxH + gap))
				end
			elseif g.grow == "CENTER_H" then
				local ox = -totalW / 2
				for _, nd in ipairs(list) do
					local w = itemDimensions(nd.item)
					nd.frame:ClearAllPoints()
					nd.frame:SetPoint("LEFT", gf, "CENTER", ox, 0)
					ox = ox + w + gap
				end
			elseif g.grow == "CENTER_V" then
				local oy = totalH / 2
				for _, nd in ipairs(list) do
					local _, h = itemDimensions(nd.item)
					nd.frame:ClearAllPoints()
					nd.frame:SetPoint("TOP", gf, "CENTER", 0, oy)
					oy = oy - h - gap
				end
			else
				local off = 0
				for _, nd in ipairs(list) do
					local w, h = itemDimensions(nd.item)
					nd.frame:ClearAllPoints()
					if g.grow == "LEFT" then
						nd.frame:SetPoint("RIGHT", gf, "RIGHT", -off, 0); off = off + w + gap
					elseif g.grow == "UP" then
						nd.frame:SetPoint("BOTTOM", gf, "BOTTOM", 0, off); off = off + h + gap
					elseif g.grow == "DOWN" then
						nd.frame:SetPoint("TOP", gf, "TOP", 0, -off); off = off + h + gap
					else
						nd.frame:SetPoint("LEFT", gf, "LEFT", off, 0); off = off + w + gap
					end
				end
			end
		end
	end
end

local syncRuntimeDriver

local function refreshVisibility()
	for _, id in ipairs(nodeOrder) do
		local nd = nodes[id]
		if nd then
			if nd._stackGate and nd._stackGate.SetClipsChildren then
				pcall(nd._stackGate.SetClipsChildren, nd._stackGate, not previewing)
			end
			if nd._stackGateLE and nd._stackGateLE.SetClipsChildren then
				pcall(nd._stackGateLE.SetClipsChildren, nd._stackGateLE, not previewing)
			end
			if nd._missingClip and nd._missingClip.SetClipsChildren then
				pcall(nd._missingClip.SetClipsChildren, nd._missingClip, not previewing)
			end
			nd.loadable = isLoadable(nd.item)
			updateFallbackVisibility(nd)
			if previewing or nd.frame._arTipBound then configurePreviewTooltip(nd) end
		end
	end
	layoutDirty = true
	layoutGroups()
	-- What ran on the client's own timer in a fight runs on the addon's once its numbers can be read.
	syncRuntimeDriver()
end

local function teardownNodes()
	clearSounds()
	for _, id in ipairs(nodeOrder) do
		local nd = nodes[id]
		if nd then
			stopTimerText(nd)
			if cooldownWatchers[id] and cooldownWatchers[id].Clear then cooldownWatchers[id]:Clear() end
			if nd._stackGate then nd._stackGate:Hide() end
			if nd._stackGateLE then nd._stackGateLE:Hide() end
			if nd._container then
				if nd._isMultiSlot and nd._container.SetAuraGroupEnabled then
					pcall(nd._container.SetAuraGroupEnabled, nd._container, "multi_" .. id, false)
				elseif nd._container.SetAuraSlotEnabled then
					pcall(nd._container.SetAuraSlotEnabled, nd._container, "studio_" .. id, false)
					if nd._stackGate then pcall(nd._container.SetAuraSlotEnabled, nd._container, "stack_" .. id, false) end
					if nd._stackGateLE then pcall(nd._container.SetAuraSlotEnabled, nd._container, "stack_le_" .. id, false) end
				end
				nd._container:Hide()
			end
			if nd._missingContainer then
				if nd._missingContainer.SetAuraGroupEnabled then pcall(nd._missingContainer.SetAuraGroupEnabled, nd._missingContainer, "miss_" .. id, false) end
				nd._missingContainer:Hide()
			end
			if nd._missingClip then nd._missingClip:Hide() end
			if nd._previewVis and nd._previewVis.Hide then nd._previewVis:Hide() end
			if nd._host then nd._host:Hide() end
			if nd.frame then
				hidePreviewTooltip(nd.frame)
				nd.frame:Hide()
				if nd.frame.ClearAllPoints then nd.frame:ClearAllPoints() end
			end
		end
	end
	nodes = {}
	nodeOrder = {}
	if runtimeTimer then
		runtimeTimer:SetScript("OnUpdate", nil)
		runtimeTimer:Hide()
	end
end

local swingElapsed, slowElapsed = 0, 0

function onCooldownEnd(node)
	local wasBusy = node._cdBusy
	local it = node.item
	local always
	if TIMED_TRIGGERS[it.trigger] then
		readTimed(node, node._cdObj ~= nil)
		always = it.mode == "always"
	else
		node._cdBusy = false -- what the next reading falls back on if the client will not say
		readCooldown(node)
		always = it.trigger ~= "available" and it.trigger ~= "usable" and not it.showOnCooldown and not it.showOnReady
	end
	-- One that is always on screen has no other moment to sound than this one.
	if wasBusy and not node._cdBusy and always and node.frame:IsShown() then soundOnShow(node) end
	showNode(node)
	layoutGroups()
	syncRuntimeDriver()
end

local function onRuntimeTick(_, dt)
	dt = dt or 0.02
	swingElapsed = swingElapsed + dt
	slowElapsed = slowElapsed + dt
	local slow = slowElapsed >= 0.12
	if swingElapsed >= 0.02 then
		swingElapsed = 0
		local ended = false
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and nd.item.trigger == "swing" then
				local was = nd.frame:IsShown()
				if was or nodeVisible(nd) then showNode(nd) end
				ended = ended or (was and not nd.frame:IsShown())
			elseif nd and nd._cdState then
				if now() >= nd._cdState.expirationTime then
					onCooldownEnd(nd)
				elseif nd.frame:IsShown() and (slow or (nd._visual and nd._visual._bar)) then
					tickCooldown(nd)
				end
			end
		end
		if ended then
			layoutGroups()
			syncRuntimeDriver()
		end
	end
	if slow then
		slowElapsed = 0
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and nd.frame and nd.frame:IsShown() then
				updateItemGatesAndPips(nd)
				if nd.item.rangeCheck then paintUsability(nd) end
			end
		end
	end
end

function syncRuntimeDriver()
	local needTimer = false
	for _, id in ipairs(nodeOrder) do
		local nd = nodes[id]
		local it = nd and nd.item
		if it and ((it.trigger == "swing" and isSwingActive(nd))
			or (nd._cdState ~= nil and (nd.frame:IsShown() or not TIMED_TRIGGERS[it.trigger]))
			or it.trigger == "power" or it.trigger == "health"
			or it.powerGate ~= "" or it.healthGate ~= "" or it.castSignal or it.rangeCheck) then
			needTimer = true
			break
		end
	end
	if not needTimer then
		if runtimeTimer then runtimeTimer:SetScript("OnUpdate", nil); runtimeTimer:Hide() end
		return
	end
	if not runtimeTimer then runtimeTimer = CreateFrame("Frame") end
	if runtimeTimer:GetScript("OnUpdate") ~= onRuntimeTick then
		runtimeTimer:SetScript("OnUpdate", onRuntimeTick)
	end
	runtimeTimer:Show()
end

local function rebuildAll()
	if inCombat() then
		pendingRebuild = true
		return false
	end
	pendingRebuild = false
	teardownNodes()

	if not isEnabled() then
		for _, gf in pairs(groupFrames) do gf:Hide() end
		return true
	end

	local curCls = playerClass()
	local groups = AE.GetGroups()
	layoutList, layoutDirty = groups, true
	local validGroup = {}
	for _, g in ipairs(groups) do
		validGroup[g.id] = g
		local gf = ensureGroupFrame(g)
		if g.classOnly and g.classOnly ~= curCls then
			gf:Hide()
		else
			gf:Show()
		end
	end
	for id, gf in pairs(groupFrames) do
		if not validGroup[id] then gf:Hide() end
	end

	local builtList = {}
	for _, it in ipairs(AE.GetItems()) do
		if it.enabled and (not it.classOnly or it.classOnly == curCls) then
			local resolved = AE.ResolveItem(it)
			local group = validGroup[it.group]
			local gf = group and groupFrames[it.group] or nil
			local parent = gf or UIParent
			local f = CreateFrame("Frame", nil, parent)
			if f.SetFrameLevel and parent.GetFrameLevel then
				f:SetFrameLevel((parent:GetFrameLevel() or 1) + 1 + (it.layerOffset or 0))
			end
			if not gf then
				local pt, rel, x, y = posForItem(it.id)
				f:SetPoint(pt, UIParent, rel, x, y)
				local itemID, itemName = it.id, auraLabel(it)
				registerAuraMover({
					key = "aura_item_" .. itemID,
					label = itemName or itemID,
					category = "auras",
					frame = function() return nodes[itemID] and nodes[itemID].frame or nil end,
					size = function()
						local nd = nodes[itemID]
						if nd then return itemDimensions(nd.item) end
						return 36, 36
					end,
					get = function() return posForItem(itemID) end,
					set = function(point, relPoint, ox, oy)
						if ns.Set then
							ns.Set("auraStudio.pos." .. itemID, {
								point = point, relPoint = relPoint, x = floor(ox + 0.5), y = floor(oy + 0.5),
							})
						end
						local nd = nodes[itemID]
						if nd and nd.frame and not inCombat() and nd.frame.ClearAllPoints and nd.frame.SetPoint then
							nd.frame:ClearAllPoints()
							nd.frame:SetPoint(point, UIParent, relPoint, ox, oy)
						end
					end,
					reset = function()
						if ns.Set then ns.Set("auraStudio.pos." .. itemID, nil) end
						local nd = nodes[itemID]
						if nd and nd.frame and not inCombat() and nd.frame.ClearAllPoints and nd.frame.SetPoint then
							local p, rp, px, py = posForItem(itemID)
							nd.frame:ClearAllPoints()
							nd.frame:SetPoint(p, UIParent, rp, px, py)
						end
					end,
					-- On screen, and on its own: one in a group moves with it.
					enabled = function()
						local nd = nodes[itemID]
						return isEnabled() and nd ~= nil and nd.group == nil
					end,
					keys = { "auraStudio.pos." .. itemID },
					settings = "auraStudio.enabled",
				})
			end

			local node = { id = it.id, item = it, resolved = resolved, frame = f, group = group, loadable = isLoadable(it) }
			nodes[it.id] = node
			nodeOrder[#nodeOrder + 1] = it.id
			builtList[#builtList + 1] = node
			buildAuraNode(node)
			updateFallbackVisibility(node)
			configurePreviewTooltip(node)
			node._built = true
		end
	end

	registerSounds(builtList)
	layoutGroups()
	syncRuntimeDriver()
	return true
end

function AE.IsPreview()
	return previewing
end

function AE.SetPreview(on)
	if on and (inCombat() or not isEnabled()) then
		previewing = false
		return false
	end
	previewing = on and true or false
	refreshVisibility()
	return true
end

local function updateNodes(which, update)
	for _, id in ipairs(nodeOrder) do
		local nd = nodes[id]
		if nd and which(nd) then update(nd) end
	end
	layoutGroups()
end

local function isItemCooldown(nd) return nd.item.trigger == "item_cd" end
local function isSpellCooldown(nd) return COOLDOWN_TRIGGERS[nd.item.trigger] and nd.item.trigger ~= "item_cd" end
local function isProcAware(nd) return nd.item.trigger == "proc" or isSpellCooldown(nd) end
local function isEnchant(nd) return nd.item.trigger == "enchant" end
local function isTotem(nd) return nd.item.trigger == "totem" end
local function isUnitBar(nd) return (nd.item.trigger == "power" or nd.item.trigger == "health") and nd.item.unit ~= "player" end

-- false: the cast goes on or another began. true: it is over, though the client may still name it.
local CAST_EVENTS = {
	UNIT_SPELLCAST_START = false, UNIT_SPELLCAST_DELAYED = false, UNIT_SPELLCAST_FAILED = false,
	UNIT_SPELLCAST_CHANNEL_START = false, UNIT_SPELLCAST_CHANNEL_UPDATE = false,
	UNIT_SPELLCAST_INTERRUPTIBLE = false, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = false,
	UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_CHANNEL_STOP = true,
}
local function updateCasts(unit, ended)
	updateNodes(function(nd) return nd.item.trigger == "cast" and nd.item.unit == unit end, function(nd)
		readTimed(nd, ended)
		showNode(nd)
	end)
	syncRuntimeDriver()
end
-- Another cast may have taken the place of the one that ended.
local function castReplaced(unit, endedID)
	local ok, _, _, _, _, _, _, castID = pcall(UnitCastingInfo, unit)
	castID, endedID = readable(castID), readable(endedID)
	return ok and castID ~= nil and endedID ~= nil and castID ~= endedID
end

local function updateFromCooldownEvent(nd)
	readCooldown(nd, true)
	showNode(nd)
end

local function onEvent(event, arg1, arg2)
	if event == "PLAYER_ENTERING_WORLD" then
		inFight = UnitAffectingCombat and readable(UnitAffectingCombat("player")) == true or false
		if SI() and SI().RefreshSpellbook and not inFight then SI().RefreshSpellbook(true) end
		rebuildAll()
	elseif event == "PLAYER_REGEN_DISABLED" then
		inFight = true
		previewing = false
		refreshVisibility()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inFight = false
		if pendingRebuild then
			if SI() and SI().RefreshSpellbook then SI().RefreshSpellbook(true) end
			rebuildAll()
		else
			refreshVisibility()
		end
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_TALENT_UPDATE"
		or event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "TRAIT_CONFIG_UPDATED"
		or event == "ZONE_CHANGED_NEW_AREA" or (event == "UNIT_PET" and arg1 == "player") then
		if inCombat() then
			pendingRebuild = true
			refreshVisibility()
		else
			if SI() and SI().RefreshSpellbook then SI().RefreshSpellbook(true) end
			rebuildAll()
		end
	elseif event == "UPDATE_SHAPESHIFT_FORM" then
		if inCombat() then
			pendingRebuild = true
			refreshVisibility()
		else
			rebuildAll()
		end
	elseif event == "PLAYER_SWING" then
		local dur, st = readable(arg1), readable(arg2)
		if type(dur) == "number" and dur > 0 and dur < math.huge then
			local hand = swingHandFromType(st)
			swingData[hand] = { duration = dur, expirationTime = (GetTime and GetTime() or 0) + dur }
			for _, id in ipairs(nodeOrder) do
				local nd = nodes[id]
				if nd and nd.item.trigger == "swing" then
					updateFallbackVisibility(nd)
				end
			end
			syncRuntimeDriver()
			layoutGroups()
		end
	elseif event == "WEAPON_SLOT_CHANGED" then
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and nd.item.trigger == "swing" and nd.frame and nd.frame:IsShown() then
				updateSwingNode(nd)
			end
		end
		updateNodes(isEnchant, updateFallbackVisibility)
		syncRuntimeDriver()
	elseif event == "WEAPON_ENCHANT_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED"
		or (event == "UNIT_INVENTORY_CHANGED" and arg1 == "player") then
		updateNodes(isEnchant, updateFallbackVisibility)
		syncRuntimeDriver()
	elseif event == "PLAYER_TOTEM_UPDATE" then
		updateNodes(isTotem, updateFallbackVisibility)
		syncRuntimeDriver()
	elseif CAST_EVENTS[event] ~= nil then
		local unit = readable(arg1)
		if unit == "player" or unit == "target" or unit == "focus" or unit == "pet" then
			updateCasts(unit, CAST_EVENTS[event] and not castReplaced(unit, arg2))
		end
	elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
		local id = readable(arg1)
		if type(id) == "number" then
			activeProcs[floor(id)] = true
			updateNodes(isProcAware, showNode)
		end
	elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
		local id = readable(arg1)
		if type(id) == "number" then
			activeProcs[floor(id)] = nil
			updateNodes(isProcAware, showNode)
		end
	elseif event == "SPELL_UPDATE_COOLDOWN" then
		updateNodes(isSpellCooldown, updateFromCooldownEvent)
		syncRuntimeDriver()
	elseif event == "SPELL_UPDATE_CHARGES" then
		updateNodes(isSpellCooldown, updateFallbackVisibility)
		syncRuntimeDriver()
	elseif event == "BAG_UPDATE_COOLDOWN" then
		updateNodes(isItemCooldown, updateFallbackVisibility)
		syncRuntimeDriver()
	elseif event == "SPELL_UPDATE_USABLE" or event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
		-- Cooldowns did not change here, and isOnGCD cannot be trusted: what was read of them stands.
		updateNodes(isSpellCooldown, showNode)
		if event ~= "SPELL_UPDATE_USABLE" then
			updateNodes(isUnitBar, showNode)
			updateCasts(event == "PLAYER_TARGET_CHANGED" and "target" or "focus")
		end
	elseif event == "CURRENT_SPELL_CAST_CHANGED" then
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and nd.item.queuedCheck and nd.frame and nd.frame:IsShown() then
				paintUsability(nd)
			end
		end
	elseif event == "UNIT_DISPLAYPOWER" and arg1 == "player" then
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and nd.item.trigger == "power" and nd.frame and nd.frame:IsShown() then
				updateItemGatesAndPips(nd)
			end
		end
	elseif event == "UNIT_AURA" and arg1 == "player" then
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and (watchesMissingAura(nd.item) or nd.item.display == "overlay") and not nd._container then
				updateFallbackVisibility(nd)
			end
		end
		layoutGroups()
	elseif (event == "UNIT_POWER_UPDATE" or event == "UNIT_HEALTH")
		and (arg1 == "player" or arg1 == "pet" or arg1 == "target") then
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and nd.frame and nd.frame:IsShown() and (nd.item.unit == arg1 or arg1 == "player") then
				updateItemGatesAndPips(nd)
			end
		end
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
		"SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED",
		"TRAIT_CONFIG_UPDATED", "UPDATE_SHAPESHIFT_FORM", "ZONE_CHANGED_NEW_AREA", "UNIT_PET",
		"PLAYER_SWING", "WEAPON_SLOT_CHANGED", "CURRENT_SPELL_CAST_CHANGED",
		"SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
		"SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELL_UPDATE_USABLE",
		"BAG_UPDATE_COOLDOWN", "PLAYER_TARGET_CHANGED", "UNIT_AURA",
		"UNIT_POWER_UPDATE", "UNIT_DISPLAYPOWER", "UNIT_HEALTH", "PLAYER_FOCUS_CHANGED",
		"WEAPON_ENCHANT_CHANGED", "UNIT_INVENTORY_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_TOTEM_UPDATE",
	}) do
		ns.RegisterEvent(ev, onEvent)
	end
	for ev in pairs(CAST_EVENTS) do ns.RegisterEvent(ev, onEvent) end
end

local th = Theme()
if th and th.OnChanged then
	th.OnChanged(function()
		for _, node in pairs(nodes) do
			if node._visual then
				styleDisplayVisual(node._visual, node.item)
				if node.frame:IsShown() then paintUsability(node) end
			end
			for _, visual in ipairs(node._nativeVisuals or {}) do styleDisplayVisual(visual, node.item) end
		end
	end, true)
end

if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "auraStudio" or path:match("^auraStudio%.")) then
			rebuildAll()
		end
	end)
	ns.On("AURASPELLINDEX_UPDATED", rebuildAll)
	ns.On("MOVERS_UNLOCKED", function() AE.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() AE.SetPreview(false) end)
end

if ns.RegisterCommand then
	ns.RegisterCommand("auras", function() ns.Fire("SHOW_OPTIONS", "aurastudio") end, L["Open the Aura Studio editor"])
end

AE._itemFrame = function(id) return nodes[id] and nodes[id].frame or nil end
AE._node = function(id) return nodes[id] end
AE._groupFrame = function(id) return groupFrames[id] end
AE._rebuildAll = rebuildAll
AE._readCastSignal = readCastSignalStacks
