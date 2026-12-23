-- AuraClassKits.lua: Adaptive Forever 16001 6-zone Class HUD kits for all 9 classes.
-- Every kit dynamically adapts to learned spells (knownSpellID), talent specs (C_Traits),
-- stances/forms (Warrior stances, Druid forms), pets, and player race without custom Lua.

local _, ns = ...

local Kits = {}
ns.AuraClassKits = Kits

local EXTERNALS_QUERY = table.concat({
	"29166", "1022", "6940", "1044", "19753", "10060", "6346", "20707",
	"1277456", "1277462", "16191", "139", "17", "401877", "1213221",
	"1240848", "1240849", "431624", "774", "8936", "408120", "408521",
	"552", "1310909", "1311593", "1311597", "1326168",
}, "; ")

local DARK_BORDER = { 0, 0, 0, 1 }

local CLASS_DISPLAY = {
	WARRIOR = "Warrior",
	PALADIN = "Paladin",
	HUNTER  = "Hunter",
	ROGUE   = "Rogue",
	PRIEST  = "Priest",
	SHAMAN  = "Shaman",
	MAGE    = "Mage",
	WARLOCK = "Warlock",
	DRUID   = "Druid",
}

-- A kit group is saved under its English name; the screen shows it in the client's language.
-- A group the user renamed keeps the user's name.
local KIT_GROUP_NAMES = {
	["Active Buffs"] = true, ["Target Debuffs"] = true, ["Primary Rotation"] = true,
	["Resource & Timers"] = true, ["Utility & Racials"] = true, ["Class Procs"] = true,
}
function Kits.GroupLabel(g)
	local name = g.name
	if type(g.id) ~= "string" or g.id:sub(1, 8) ~= "grp_kit_" then return name end
	if KIT_GROUP_NAMES[name] then return ns.L_Aura(name) end
	local class = CLASS_DISPLAY[g.classOnly]
	if class and name == class .. " Kit" then
		return ns.L_Aura("%s Kit"):format(ns.UI.ClassName(g.classOnly))
	end
	return name
end

local function kitGroups(classToken)
	local slug = classToken:lower()
	local parentID = "grp_kit_" .. slug
	local classLabel = CLASS_DISPLAY[classToken] or classToken
	return {
		{ id = parentID,                  name = classLabel .. " Kit",  parent = "",       classOnly = classToken, grow = "STATIC",   spacing = 4, gridCols = 1, collapse = false, sortBy = "none", pos = { "CENTER", "CENTER", 0, -145 } },
		{ id = parentID .. "_buffs",      name = "Active Buffs",        parent = parentID, classOnly = classToken, grow = "RIGHT",    spacing = 3, gridCols = 8, collapse = false, sortBy = "none", pos = { "CENTER", "CENTER", -150, -96 } },
		{ id = parentID .. "_target",     name = "Target Debuffs",      parent = parentID, classOnly = classToken, grow = "RIGHT",    spacing = 3, gridCols = 6, collapse = false, sortBy = "none", pos = { "CENTER", "CENTER", 12, -96 } },
		{ id = parentID .. "_primary",    name = "Primary Rotation",    parent = parentID, classOnly = classToken, grow = "CENTER_H", spacing = 2, gridCols = 8, collapse = true,  sortBy = "none", pos = { "CENTER", "CENTER", 0, -138 } },
		{ id = parentID .. "_bars",       name = "Resource & Timers",   parent = parentID, classOnly = classToken, grow = "DOWN",     spacing = 1, gridCols = 1, collapse = true,  sortBy = "none", pos = { "CENTER", "CENTER", 0, -162 } },
		{ id = parentID .. "_secondary",  name = "Utility & Racials",   parent = parentID, classOnly = classToken, grow = "CENTER_H", spacing = 2, gridCols = 8, collapse = true,  sortBy = "none", pos = { "CENTER", "CENTER", 0, -214 } },
		{ id = parentID .. "_procs",      name = "Class Procs",         parent = parentID, classOnly = classToken, grow = "CENTER_H", spacing = 6, gridCols = 6, collapse = true,  sortBy = "none", pos = { "CENTER", "CENTER", 0, -22 } },
	}
end

local function priIcon(name, id, opts)
	local t = {
		name = name,
		query = tostring(id),
		trigger = (opts and opts.trigger) or "cooldown",
		unit = "player",
		display = "icon",
		size = 42,
		iconHeight = 38,
		iconZoom = 0.08,
		borderColor = DARK_BORDER,
		knownSpellID = (opts and opts.knownSpellID ~= nil) and opts.knownSpellID or tonumber(id) or 0,
		notKnownSpellID = opts and opts.notKnownSpellID or 0,
		exactKnown = opts and opts.exactKnown == true,
		rangeCheck = opts and opts.rangeCheck == true,
		queuedCheck = opts and opts.queuedCheck == true,
		stances = opts and opts.stances or "",
		auraQuery = opts and opts.auraQuery or "",
		auraUnit = opts and opts.auraUnit or "player",
		auraOnlyMine = opts and opts.auraOnlyMine == true,
		auraDebuff = opts and opts.auraDebuff == true,
		activeBorderColor = opts and opts.activeBorderColor or nil,
		desaturateInactive = true,
		showTimer = true,
		showStacks = true,
		showSwipe = true,
		group = "grp_kit_primary",
	}
	return t
end

local function secIcon(name, id, opts)
	local t = priIcon(name, id, opts)
	t.size = 30
	t.iconHeight = 30
	t.group = "grp_kit_secondary"
	if opts and opts.raceOnly then t.raceOnly = opts.raceOnly end
	return t
end

local function hybridPri(name, id, auraUnit, auraDebuff, extra)
	local effUnit = (extra and extra.auraUnit) or auraUnit or "player"
	local opts = {
		trigger = "cooldown_aura",
		auraUnit = effUnit,
		auraDebuff = auraDebuff == true,
		auraOnlyMine = (extra and extra.auraOnlyMine ~= nil) and extra.auraOnlyMine or (effUnit == "target" and auraDebuff == true),
		auraQuery = extra and extra.auraQuery or tostring(id),
		stances = extra and extra.stances or "",
		rangeCheck = extra and extra.rangeCheck == true,
		exactKnown = extra and extra.exactKnown == true,
		knownSpellID = extra and extra.knownSpellID or nil,
		notKnownSpellID = extra and extra.notKnownSpellID or nil,
	}
	return priIcon(name, id, opts)
end

local function hybridSec(name, id, auraUnit, auraDebuff, extra)
	local t = hybridPri(name, id, auraUnit, auraDebuff, extra)
	t.size = 30
	t.iconHeight = 30
	t.group = "grp_kit_secondary"
	if extra and extra.raceOnly then t.raceOnly = extra.raceOnly end
	return t
end

local function barEntry(name, trigger, opts)
	return {
		name = name,
		query = (opts and opts.query) or name,
		exactID = opts and opts.exactID == true,
		trigger = trigger,
		unit = (opts and opts.unit) or "player",
		display = "bar",
		width = 300,
		height = (opts and opts.height) or 18,
		color = (opts and opts.color) or { 0.25, 0.65, 0.95, 1 },
		bgColor = { 0.05, 0.06, 0.08, 0.85 },
		borderColor = DARK_BORDER,
		showIcon = false,
		showName = (opts and opts.showName) == true,
		showTimer = (opts and opts.showTimer) ~= false,
		powerType = (opts and opts.powerType) or 0,
		swingHand = (opts and opts.swingHand) or "main",
		showOnCooldown = (opts and opts.showOnCooldown) == true,
		stances = (opts and opts.stances) or "",
		knownSpellID = (opts and opts.knownSpellID) or 0,
		group = "grp_kit_bars",
	}
end

local function multiStrip(name, query, unit, trigger, onlyMine, maxSlots, groupID, x, y, color)
	return {
		name = name,
		query = query,
		trigger = trigger,
		unit = unit,
		onlyMine = onlyMine == true,
		multiSlot = true,
		maxSlots = maxSlots or 6,
		display = "icon",
		size = 28,
		iconHeight = 28,
		iconZoom = 0.08,
		borderColor = DARK_BORDER,
		color = color,
		offsetX = x or 0,
		offsetY = y or 0,
		selfPoint = "TOPLEFT",
		anchorPoint = "TOPLEFT",
		showTimer = true,
		showStacks = true,
		showSwipe = true,
		group = groupID,
	}
end

local function procPopup(name, query, opts)
	local trigger = (opts and opts.trigger) or "buff"
	local q = tostring(query)
	local isMulti = (trigger == "buff" and q:find(";", 1, true) ~= nil)
	return {
		name = name,
		query = q,
		trigger = trigger,
		unit = "player",
		multiSlot = isMulti,
		maxSlots = isMulti and 4 or 1,
		display = "icon",
		size = 38,
		iconHeight = 38,
		iconZoom = 0.08,
		borderColor = (opts and opts.borderColor) or { 1.0, 0.82, 0.22, 1 },
		innerBorderColor = DARK_BORDER,
		glow = true,
		glowStyle = "proc",
		glowColor = (opts and opts.color) or { 1.0, 0.82, 0.22, 1 },
		knownSpellID = (opts and opts.knownSpellID) or 0,
		stances = (opts and opts.stances) or "",
		sound = (opts and opts.sound) == true,
		soundKit = (opts and opts.soundKit) or "default",
		group = "grp_kit_procs",
	}
end

local function addSharedRacials(items, casterEurekaID)
	local racials = {
		{ "Will to Survive",     1259718, false, nil },
		{ "Will of the Forsaken",   7744, false, nil },
		{ "Stoneform",             20594, true,  nil },
		{ "Perception",            20600, true,  nil },
		{ "Shadowmeld",            20580, true,  nil },
		{ "Escape Artist",         20589, false, nil },
		{ "Blood Fury",            20572, true,  nil },
		{ "Berserking",            20554, true,  nil },
		{ "War Stomp",             20549, false, nil },
		{ "Cannibalize",           20577, true,  "20578" },
		{ "Elune Light",         1259799, true,  nil },
		{ "Skysight",            1259686, true,  "1259688" },
		{ "Walk on Air",         1259416, true,  nil },
		{ "Read Ley Line",       1259705, true,  "1270842" },
		{ "Shatter Curse",       1299026, true,  nil },
		{ "Rapid Regeneration",  1260270, true,  nil },
	}
	for _, r in ipairs(racials) do
		if r[3] then
			items[#items + 1] = hybridSec(r[1], r[2], "player", false, { exactKnown = false, auraQuery = r[4] })
		else
			items[#items + 1] = secIcon(r[1], r[2])
		end
	end
	if casterEurekaID then
		items[#items + 1] = hybridSec("Eureka", casterEurekaID, "player", false)
	end
end

local function buildPaladin(items)
	local p = {
		priIcon("Holy Shock",         1311606, { rangeCheck = true }),
		priIcon("Light's Vigil",      1310911),
		hybridPri("Holy Shield",       20925, "player", false, { auraQuery = "20925; 20927; 20928" }),
		hybridPri("Templar's Bulwark",1311015, "player", false),
		hybridPri("Oath of Light",    1328548, "target", false),
		priIcon("Judgement",           20271, { rangeCheck = true }),
		priIcon("Holy Strike",           679, { rangeCheck = true }),
		priIcon("Consecration",        26573),
		priIcon("Exorcism",              879, { rangeCheck = true }),
		priIcon("Hammer of Wrath",     24275, { rangeCheck = true }),
		priIcon("Swift Judgement",   1310994, { rangeCheck = true }),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		hybridSec("Hammer of Justice",      853, "target", true,  { rangeCheck = true }),
		hybridSec("Repentance",           20066, "target", true,  { rangeCheck = true }),
		hybridSec("Divine Favor",         20216, "player", false),
		hybridSec("Blessing of Freedom",   1044, "player", false),
		hybridSec("Blessing of Protection",1022, "player", false, { auraQuery = "1022; 5599; 10278" }),
		hybridSec("Divine Protection",      498, "player", false, { auraQuery = "498; 5573" }),
		hybridSec("Divine Shield",          642, "player", false, { auraQuery = "642; 1020" }),
		secIcon("Lay on Hands",             633),
		secIcon("Holy Wrath",              2812),
		hybridSec("Turn Undead",          10326, "target", true,  { rangeCheck = true }),
		secIcon("Divine Intervention",    19752),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, 1259813)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Mana",            "power",    { height = 18, powerType = 0, showName = false, color = { 0.16, 0.50, 0.96, 1 } })
	items[#items + 1] = barEntry("Melee Swing",     "swing",    { height = 4, swingHand = "main", showTimer = true, color = { 0.25, 0.92, 0.42, 1 } })

	local palBuffs = "20375; 21082; 20154; 1311649; 20164; 20165; 20166; 1311701; 1311703; 1311704; 1311705; 1328198; 1328206; 1328544; 20925; 642; 498; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Seals, Echoes & Buffs", palBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local palTarget = "20184; 21183; 20185; 20186; 20232; 20170; 1310910; 1311594; 1311599; 67; 853; 20066"
	items[#items + 1] = multiStrip("Judgements & Target Effects", palTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Infusion of Light", query = "437063", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "arc_holy", overlayPos = "TOP",
		color = { 1.00, 0.86, 0.35, 1 }, glow = true, glowStyle = "proc", group = "grp_kit_procs",
	}
	items[#items + 1] = {
		name = "Seal Echo Alert", query = "1311701; 1311703; 1311704; 1311705; 1328198; 1328206",
		trigger = "buff", unit = "player", display = "overlay", overlayArt = "starburst_top", overlayPos = "BOTTOM",
		color = { 0.98, 0.78, 0.25, 1 }, group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Paladin Procs", "437063; 20128; 1311033; 20050; 1326084; 1328551; 1323419; 1248808", { sound = false })
end

local function buildWarrior(items)
	local p = {
		hybridPri("Mortal Strike",   12294, "target", true,  { rangeCheck = true }),
		priIcon("Bloodthirst",       23881, { rangeCheck = true }),
		priIcon("Shield Slam",       23922, { rangeCheck = true }),
		hybridPri("Reckless Swings",1329555, "player", false),
		priIcon("Overpower",          7384, { rangeCheck = true, stances = "1" }),
		priIcon("Revenge",            6572, { rangeCheck = true, stances = "2" }),
		hybridPri("Shield Block",     2565, "player", false, { stances = "2" }),
		priIcon("Whirlwind",          1680, { stances = "3" }),
		priIcon("Slam",            1240193, { rangeCheck = true }),
		priIcon("Heroic Strike",        78, { queuedCheck = true, rangeCheck = true }),
		priIcon("Cleave",              845, { queuedCheck = true, rangeCheck = true }),
		hybridPri("Thunder Clap",     6343, "target", true,  { stances = "1,2" }),
		hybridPri("Rend",              772, "target", true,  { rangeCheck = true, stances = "1,2" }),
		hybridPri("Sunder Armor",     7386, "target", true,  { rangeCheck = true }),
		priIcon("Execute",            5308, { rangeCheck = true, stances = "1,3" }),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		secIcon("Charge",               100, { rangeCheck = true, stances = "1" }),
		secIcon("Intercept",          20252, { rangeCheck = true, stances = "3" }),
		secIcon("Shield Bash",           72, { rangeCheck = true, stances = "1,2" }),
		secIcon("Pummel",              6552, { rangeCheck = true, stances = "3" }),
		secIcon("Spearing Strike",  1310222, { rangeCheck = true }),
		hybridSec("Victory Rush",    402927, "player", false, { auraQuery = "402975", rangeCheck = true }),
		hybridSec("Taunt",              355, "target", true,  { rangeCheck = true, stances = "2" }),
		secIcon("Mocking Blow",         694, { rangeCheck = true, stances = "1" }),
		secIcon("Disarm",               676, { rangeCheck = true, stances = "2" }),
		secIcon("Concussion Blow",    12809, { rangeCheck = true }),
		hybridSec("Sweeping Strikes", 12292, "player", false),
		hybridSec("Death Wish",       12328, "player", false),
		hybridSec("Recklessness",      1719, "player", false, { stances = "3" }),
		hybridSec("Berserker Rage",   18499, "player", false),
		hybridSec("Bloodrage",         2687, "player", false),
		hybridSec("Shield Wall",        871, "player", false, { stances = "2" }),
		hybridSec("Retaliation",      20230, "player", false, { stances = "1" }),
		hybridSec("Last Stand",       12975, "player", false),
		hybridSec("Intimidating Shout",5246, "target", true),
		hybridSec("Demoralizing Shout",1160, "target", true),
		secIcon("Challenging Shout",   1161),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, nil)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Rage",            "power",    { height = 18, powerType = 1, showName = false, color = { 0.88, 0.22, 0.22, 1 } })
	items[#items + 1] = barEntry("Main Hand Swing", "swing",    { height = 4, swingHand = "main", color = { 0.25, 0.92, 0.42, 1 } })
	items[#items + 1] = barEntry("Off Hand Swing",  "swing",    { height = 4, swingHand = "off",  color = { 0.18, 0.72, 0.85, 1 } })

	local warBuffs = "6673; 5242; 12292; 12328; 1719; 18499; 2687; 871; 20230; 12975; 2565; 12880; 12966; 1289681; 1323969; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Shouts, Buffs & Externals", warBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local warTarget = "12294; 772; 7386; 6343; 1160; 1715; 676; 5246; 355"
	items[#items + 1] = multiStrip("Target Bleeds & Debuffs", warTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Enrage", query = "12880", trigger = "proc", unit = "player",
		display = "overlay", overlayArt = "blade_slash", overlayPos = "SIDES",
		color = { 0.90, 0.22, 0.20, 1 }, glow = true, glowStyle = "proc", group = "grp_kit_procs",
	}
	items[#items + 1] = {
		name = "Bloodthrill", query = "1289681", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "arc_flame", overlayPos = "TOP",
		color = { 0.96, 0.42, 0.18, 1 }, group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Overpower Ready", "7384", { trigger = "usable", knownSpellID = 7384, stances = "1", color = { 1.0, 0.78, 0.20, 1 } })
	items[#items + 1] = procPopup("Revenge Ready",   "6572", { trigger = "usable", knownSpellID = 6572, stances = "2", color = { 0.95, 0.55, 0.20, 1 } })
	items[#items + 1] = procPopup("Execute Ready",   "5308", { trigger = "usable", knownSpellID = 5308, stances = "1,3", color = { 0.92, 0.20, 0.22, 1 } })
end

local function buildDruid(items)
	local p = {
		-- Caster / Balance / Restoration
		hybridPri("Moonfire",     8921, "target", true,  { rangeCheck = true, stances = "caster" }),
		hybridPri("Insect Swarm", 5570, "target", true,  { rangeCheck = true, stances = "caster" }),
		hybridPri("Faerie Fire",   770, "target", true,  { rangeCheck = true, stances = "caster,cat" }),
		hybridPri("Wild Growth",408120, "player", false, { stances = "caster" }),
		priIcon("Swiftmend",     18562, { stances = "caster" }),
		hybridPri("Nature's Swiftness", 17116, "player", false, { stances = "caster" }),
		hybridPri("Rejuvenation",  774, "target", false, { auraOnlyMine = false, stances = "caster" }),
		hybridPri("Regrowth",     8936, "target", false, { auraOnlyMine = false, stances = "caster" }),
		-- Cat Form
		hybridPri("Rip",          1079, "target", true,  { rangeCheck = true, stances = "cat" }),
		hybridPri("Rake",         1822, "target", true,  { rangeCheck = true, stances = "cat" }),
		priIcon("Tiger's Fury",   5217, { stances = "cat" }),
		priIcon("Feral Charge",1238122, { rangeCheck = true, stances = "cat,bear" }),
		priIcon("Shifting Power",1322605,{ stances = "cat" }),
		hybridPri("Dash",         1850, "player", false, { stances = "cat" }),
		-- Bear Form
		priIcon("Primal Bite",  407995, { rangeCheck = true, stances = "bear" }),
		hybridPri("Lacerate",  1328617, "target", true,  { auraQuery = "1328617; 1328616; 414644; 1235826; 1235827", rangeCheck = true, stances = "bear" }),
		priIcon("Maul",           6807, { queuedCheck = true, rangeCheck = true, stances = "bear" }),
		hybridPri("Growl",        6795, "target", true,  { rangeCheck = true, stances = "bear" }),
		hybridPri("Enrage",       5229, "player", false, { stances = "bear" }),
		hybridPri("Bash",         5211, "target", true,  { rangeCheck = true, stances = "bear" }),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		hybridSec("Barkskin",             22812, "player", false),
		hybridSec("Innervate",            29166, "player", false),
		secIcon("Rebirth",                20484),
		hybridSec("Nature's Grasp",       16689, "player", false),
		hybridSec("Frenzied Regeneration",22842, "player", false),
		hybridSec("Tranquility",            740, "player", false),
		hybridSec("Challenging Roar",      5209, "target", true),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, nil)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Combo Points",    "power",    { height = 10, powerType = 4, stances = "cat", showName = false, color = { 0.96, 0.78, 0.20, 1 } })
	items[#items + 1] = barEntry("Power",           "power",    { height = 18, powerType = -1, showName = false, color = { 0.16, 0.50, 0.96, 1 } })
	items[#items + 1] = barEntry("Shift Mana",      "power",    { height = 6,  powerType = 0, stances = "bear,cat", showName = false, showTimer = false, color = { 0.16, 0.44, 0.92, 1 } })
	items[#items + 1] = barEntry("Melee Swing",     "swing",    { height = 4, swingHand = "main", color = { 0.25, 0.92, 0.42, 1 } })

	local drBuffs = "1126; 467; 16870; 16886; 408255; 1323400; 22812; 29166; 5217; 1850; 22842; 16689; 1322605; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Forms, Procs & Externals", drBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local drTarget = "8921; 5570; 770; 1079; 1822; 1328617; 1328616; 414644; 99; 9007; 339; 2637"
	items[#items + 1] = multiStrip("Target Bleeds & Nature DoTs", drTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Eclipse", query = "408255", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "arc_nature", overlayPos = "LEFT",
		color = { 0.98, 0.78, 0.25, 1 }, pipStyle = "pip_star", pipCount = 4, pipPos = "BOTTOM", group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Clearcasting",    "16870", { color = { 0.48, 0.96, 0.58, 1 } })
	items[#items + 1] = procPopup("Nature's Grace",  "16886", { color = { 0.40, 0.92, 0.48, 1 } })
	items[#items + 1] = procPopup("Revelation",    "1323400", { color = { 0.98, 0.82, 0.35, 1 } })
end

local function buildHunter(items)
	local p = {
		priIcon("Aimed Shot",       19434, { rangeCheck = true }),
		priIcon("Multi-Shot",        2643, { rangeCheck = true }),
		priIcon("Arcane Shot",       3044, { rangeCheck = true }),
		priIcon("Summon Hawk",    1293241),
		hybridPri("Sniper Shot",  1310687, "player", false, { auraQuery = "1310687; 1310785; 1310786", rangeCheck = true }),
		priIcon("Raptor Strike",     2973, { queuedCheck = true, rangeCheck = true }),
		hybridPri("Mongoose Bite",   1495, "player", false, { rangeCheck = true }),
		hybridPri("Bestial Wrath",  19574, "pet",    false),
		hybridPri("Intimidation",   19577, "pet",    false),
		hybridPri("Counterattack",  19306, "target", true,  { rangeCheck = true }),
		hybridPri("Strider Kick", 1317257, "player", false),
		hybridPri("Serpent Sting",   1978, "target", true,  { auraQuery = "1978; 13549; 13550; 13551; 13552; 13553; 13554; 13555; 25295", rangeCheck = true }),
		hybridPri("Rapid Fire",      3045, "player", false),
		priIcon("Volley",            1510, { rangeCheck = true }),
		hybridPri("Concussive Shot", 5116, "target", true,  { rangeCheck = true }),
		hybridPri("Scatter Shot",   19503, "target", true,  { rangeCheck = true }),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		hybridSec("Freezing Trap",      1499, "target", true),
		hybridSec("Frost Trap",        13809, "target", true),
		hybridSec("Immolation Trap",   13795, "target", true),
		hybridSec("Explosive Trap",    13813, "target", true, { auraQuery = "13812; 14314; 14315" }),
		hybridSec("Feign Death",        5384, "player", false),
		hybridSec("Deterrence",        19263, "player", false),
		hybridSec("Trickster's Dance",1310612,"pet",    false),
		secIcon("Disengage",             781),
		secIcon("Tranquilizing Shot",  19801, { rangeCheck = true }),
		secIcon("Distracting Shot",    20736, { rangeCheck = true }),
		hybridSec("Viper Sting",        3034, "target", true, { rangeCheck = true }),
		secIcon("Flare",                1543),
		secIcon("Enchanted Flare",   1221404),
		hybridSec("Scare Beast",        1513, "target", true, { rangeCheck = true }),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, nil)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Mana",            "power",    { height = 18, powerType = 0, showName = false, color = { 0.16, 0.50, 0.96, 1 } })
	items[#items + 1] = barEntry("Pet Focus",       "power",    { height = 6,  unit = "pet", powerType = 2, showName = false, color = { 0.95, 0.58, 0.18, 1 } })
	items[#items + 1] = barEntry("Ranged Swing",    "swing",    { height = 4,  swingHand = "ranged", color = { 0.25, 0.92, 0.42, 1 } })

	local hunBuffs = "13165; 5118; 3045; 19263; 5384; 6150; 415407; 1242688; 1242512; 1299448; 1310726; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Aspects, Procs & Externals", hunBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local hunTarget = "1130; 1978; 3034; 3043; 2974; 5116; 19503; 1499; 13795; 13812; 19306"
	items[#items + 1] = multiStrip("Stings, Marks & Traps", hunTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Quick Shots", query = "6150", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "crosshair_arc", overlayPos = "SIDES",
		color = { 0.45, 0.88, 0.35, 1 }, group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Hunter Procs", "6150; 415407; 1242688; 1242512; 1299448; 1310726; 1323410", {})
	items[#items + 1] = procPopup("Mongoose Bite Ready", "1495", { trigger = "usable", knownSpellID = 1495, color = { 0.92, 0.35, 0.25, 1 } })
	items[#items + 1] = procPopup("Counterattack Ready", "19306",{ trigger = "usable", knownSpellID = 19306, color = { 0.85, 0.90, 0.35, 1 } })
end

local function buildMage(items)
	local p = {
		priIcon("Arcane Barrage",  400610, { rangeCheck = true }),
		priIcon("Arcane Wrath",   1326079, { rangeCheck = true }),
		hybridPri("Arcane Blast",  400574, "player", true,  { auraQuery = "400573", rangeCheck = true }),
		priIcon("Fire Blast",        2136, { rangeCheck = true }),
		hybridPri("Living Bomb",   400613, "target", true,  { rangeCheck = true }),
		hybridPri("Living Flame",  401556, "target", true,  { rangeCheck = true }),
		hybridPri("Blast Wave",     11113, "target", true),
		priIcon("Ice Lance",       400640, { rangeCheck = true }),
		hybridPri("Cone of Cold",     120, "target", true),
		hybridPri("Frost Nova",       122, "target", true),
		hybridPri("Frozen Orb",    440802, "player", false),
		hybridPri("Combustion",     11129, "player", false, { auraQuery = "11129; 28682" }),
		hybridPri("Arcane Power",   12042, "player", false),
		hybridPri("Icy Veins",     425121, "player", false),
		hybridPri("Presence of Mind",12043,"player", false),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		secIcon("Counterspell",      2139, { rangeCheck = true }),
		secIcon("Blink",             1953),
		hybridSec("Ice Barrier",    11426, "player", false),
		hybridSec("Mana Shield",     1463, "player", false),
		hybridSec("Ice Block",      11958, "player", false),
		secIcon("Cold Snap",        12472),
		hybridSec("Evocation",      12051, "player", false),
		hybridSec("Fire Ward",        543, "player", false),
		hybridSec("Frost Ward",      6143, "player", false),
		secIcon("Rewind Time",     401462),
		secIcon("Arcane Surge",    425124),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, nil)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Mana",            "power",    { height = 18, powerType = 0, showName = false, color = { 0.16, 0.50, 0.96, 1 } })
	items[#items + 1] = barEntry("Wand / Melee",    "swing",    { height = 4, swingHand = "ranged", color = { 0.45, 0.86, 1.0, 1 } })

	local mageBuffs = "1459; 23028; 168; 7302; 6117; 11426; 12042; 12043; 11129; 28682; 425121; 12536; 400589; 400670; 400625; 1312934; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Armors, Procs & Externals", mageBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local mageTarget = "133; 116; 400613; 401556; 22959; 11180; 11366; 412532; 122; 120; 118; 2139"
	items[#items + 1] = multiStrip("Target Burns, Chills & CC", mageTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Arcane Blast Stacks", query = "400573", trigger = "debuff", unit = "player",
		display = "overlay", overlayArt = "arc_arcane", overlayPos = "SIDES",
		color = { 0.68, 0.42, 0.98, 1 }, pipStyle = "pip_diamond", pipCount = 4, pipPos = "BOTTOM",
		castSignal = { spell = 400574, perStack = -1, maxStacks = 4 }, group = "grp_kit_procs",
	}
	items[#items + 1] = {
		name = "Heating Up", query = "400625", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "arc_flame", overlayPos = "BOTTOM",
		color = { 1.00, 0.48, 0.16, 1 }, pipStyle = "pip_flame", pipCount = 3, pipPos = "BOTTOM", group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Mage Procs", "12536; 400589; 400670; 400625; 1312934; 1239832", { color = { 0.45, 0.85, 1.00, 1 } })
end

local function buildPriest(items)
	local p = {
		hybridPri("Prayer of Mending", 1240827, "target", false, { auraQuery = "401859; 1240827" }),
		priIcon("Penance",             1316991, { rangeCheck = true }),
		hybridPri("Holy Fire",           14914, "target", true,  { rangeCheck = true }),
		hybridPri("Power Word: Shield",     17, "target", false),
		priIcon("Mind Blast",             8092, { rangeCheck = true }),
		hybridPri("Shadow Word: Pain",     589, "target", true,  { rangeCheck = true }),
		hybridPri("Devouring Plague",     2944, "target", true,  { rangeCheck = true }),
		priIcon("Shadow Word: Death",  1309595, { rangeCheck = true }),
		hybridPri("Vampiric Embrace",    15286, "target", true,  { rangeCheck = true }),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		hybridSec("Inner Focus",       14751, "player", false),
		hybridSec("Power Infusion",    10060, "player", false),
		hybridSec("Silence",           15487, "target", true,  { rangeCheck = true }),
		hybridSec("Psychic Scream",     8122, "target", true),
		hybridSec("Fade",                586, "player", false),
		hybridSec("Fear Ward",          6346, "player", false),
		secIcon("Starshards",          10797, { rangeCheck = true }),
		hybridSec("Confounding Flash",1277455,"target", true),
		hybridSec("Chastise",        1277331, "target", true),
		secIcon("Divine Grace",      1277370),
		hybridSec("Dark Sacrifice",  1277324, "player", false),
		secIcon("Contingency Plan",  1277462),
		secIcon("Desperate Prayer",    13908),
		hybridSec("Elune's Grace",      2651, "player", false),
		hybridSec("Feedback",          13896, "player", false),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, 1259823)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Mana",            "power",    { height = 18, powerType = 0, showName = false, color = { 0.16, 0.50, 0.96, 1 } })
	items[#items + 1] = barEntry("Wand Swing",      "swing",    { height = 4, swingHand = "ranged", color = { 0.45, 0.86, 1.0, 1 } })

	local prBuffs = "1243; 588; 17; 139; 15473; 14751; 10060; 6346; 15271; 1284536; 1323377; 1326168; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Wards, Procs & Externals", prBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local prTarget = "589; 2944; 15286; 14914; 15407; 6788; 15487; 8122; 9484; 2943"
	items[#items + 1] = multiStrip("Shadow DoTs & Target Effects", prTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Holy Purpose", query = "1284536", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "arc_holy", overlayPos = "TOP",
		color = { 1.00, 0.90, 0.45, 1 }, glow = true, glowStyle = "proc", group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Priest Procs", "15271; 1284536; 27813; 27828; 1323377; 1248808", { color = { 0.95, 0.88, 1.00, 1 } })
end

local function buildRogue(items)
	local p = {
		priIcon("Shank",          1329283, { rangeCheck = true }),
		hybridPri("Slice and Dice",  5171, "player", false),
		hybridPri("Rupture",         1943, "target", true,  { rangeCheck = true }),
		hybridPri("Garrote",          703, "target", true,  { rangeCheck = true }),
		hybridPri("Ghostly Strike", 14278, "player", false, { auraQuery = "14278; 1329326", rangeCheck = true }),
		hybridPri("Hemorrhage",     16511, "target", true,  { rangeCheck = true }),
		hybridPri("Blade Flurry",   13877, "player", false),
		hybridPri("Adrenaline Rush",13750, "player", false),
		hybridPri("Cold Blood",     14177, "player", false),
		hybridPri("Riposte",        14251, "target", true,  { rangeCheck = true }),
		hybridPri("Death Mark",   1316709, "target", true,  { rangeCheck = true }),
		hybridPri("Gouge",           1776, "target", true,  { rangeCheck = true }),
		hybridPri("Kidney Shot",      408, "target", true,  { rangeCheck = true }),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		secIcon("Kick",             1766, { rangeCheck = true }),
		hybridSec("Evasion",        5277, "player", false),
		hybridSec("Vanish",         1856, "player", false),
		hybridSec("Sprint",         2983, "player", false),
		secIcon("Preparation",     14185),
		hybridSec("Premeditation", 14183, "player", false),
		hybridSec("Blind",          2094, "target", true,  { rangeCheck = true }),
		secIcon("Distract",         1725),
		hybridSec("Poised",      1328825, "player", false, { auraQuery = "1328826; 1330741" }),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, 1259812)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Combo Points",    "power",    { height = 10, powerType = 4, showName = false, color = { 0.96, 0.78, 0.20, 1 } })
	items[#items + 1] = barEntry("Energy",          "power",    { height = 18, powerType = 3, showName = false, color = { 0.98, 0.84, 0.20, 1 } })
	items[#items + 1] = barEntry("Main Hand Swing", "swing",    { height = 4, swingHand = "main", color = { 0.25, 0.92, 0.42, 1 } })
	items[#items + 1] = barEntry("Off Hand Swing",  "swing",    { height = 4, swingHand = "off",  color = { 0.18, 0.72, 0.85, 1 } })

	local rogBuffs = "5171; 13877; 13750; 14177; 5277; 2983; 14278; 1329326; 14143; 1310703; 1329282; 1330741; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Buffs, Procs & Externals", rogBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local rogTarget = "1943; 703; 16511; 8647; 408; 1776; 1833; 14251; 2094; 1316709"
	items[#items + 1] = multiStrip("Bleeds, Armor Break & CC", rogTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Remorseless / Venom", query = "14143", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "blade_slash", overlayPos = "SIDES",
		color = { 0.92, 0.24, 0.24, 1 }, group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Riposte Ready", "14251", { trigger = "usable", knownSpellID = 14251, color = { 0.98, 0.72, 0.22, 1 } })
	items[#items + 1] = procPopup("Rogue Procs",   "14143; 1310703; 1329326; 1330741", { color = { 0.98, 0.84, 0.24, 1 } })
end

local function buildShaman(items)
	local p = {
		priIcon("Stormstrike",         17364, { rangeCheck = true }),
		priIcon("Earth Shock",          8042, { rangeCheck = true }),
		hybridPri("Flame Shock",        8050, "target", true, { rangeCheck = true }),
		priIcon("Chain Lightning",       421, { rangeCheck = true }),
		priIcon("Fire Nova",          408341),
		hybridPri("Riptide",          408521, "target", false),
		hybridPri("Rage of the Farseer",425336,"player", false),
		hybridPri("Nature's Swiftness",16188, "player", false),
		hybridPri("Lightning Mastery", 16166, "player", false),
		priIcon("Lightning Bolt",        403, { rangeCheck = true }),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		secIcon("Reincarnation", 20608),
		secIcon("Astral Recall",   556),
		hybridSec("Lightning Shield", 324, "player", false, { notKnownSpellID = 408510 }),
		hybridSec("Water Shield",  408510, "player", false),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, nil)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Mana",            "power",    { height = 18, powerType = 0, showName = false, color = { 0.16, 0.50, 0.96, 1 } })
	items[#items + 1] = barEntry("Main Hand Swing", "swing",    { height = 4, swingHand = "main", color = { 0.25, 0.92, 0.42, 1 } })
	items[#items + 1] = barEntry("Off Hand Swing",  "swing",    { height = 4, swingHand = "off",  color = { 0.18, 0.72, 0.85, 1 } })

	local shmBuffs = "324; 408510; 16257; 16246; 408505; 425336; 16166; 16188; 1238931; 30165; 1323418; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Shields, Flurry & Procs", shmBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local shmTarget = "8050; 8056; 17364; 408521"
	items[#items + 1] = multiStrip("Shocks & Stormstrike", shmTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Maelstrom Weapon", query = "408505", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "lightning_bolt", overlayPos = "BOTTOM",
		color = { 0.35, 0.72, 1.00, 1 }, pipStyle = "pip_dot", pipCount = 5, pipPos = "BOTTOM",
		castSignal = { spell = 403, perStack = 0.2, maxStacks = 5 }, group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Clearcasting", "16246", { color = { 0.40, 0.86, 1.00, 1 } })
	items[#items + 1] = procPopup("Revelation",   "1323418", { color = { 0.45, 0.80, 1.00, 1 } })
end

local function buildWarlock(items)
	local p = {
		hybridPri("Corruption",      172, "target", true,  { rangeCheck = true }),
		hybridPri("Immolate",        348, "target", true,  { rangeCheck = true }),
		hybridPri("Bane of Agony",   980, "target", true,  { rangeCheck = true }),
		hybridPri("Siphon Life",   18265, "target", true,  { rangeCheck = true }),
		priIcon("Conflagrate",   1293817, { rangeCheck = true }),
		priIcon("Shadowburn",      17877, { rangeCheck = true }),
		priIcon("Soul Fire",        6353, { rangeCheck = true }),
		hybridPri("Death Coil",     6789, "target", true,  { rangeCheck = true }),
		hybridPri("Amplify Curse", 18288, "player", false),
		hybridPri("Howl of Terror", 5484, "target", true),
		hybridPri("Fel Domination",18708, "player", false),
		hybridPri("Demonic Brand",1293695,"target", true,  { auraQuery = "1293696", rangeCheck = true }),
	}
	for _, it in ipairs(p) do items[#items + 1] = it end

	local s = {
		secIcon("Spell Lock",      19244, { rangeCheck = true }),
		secIcon("Devour Magic",    19505, { rangeCheck = true }),
		hybridSec("Bane of Doom",    603, "target", true,  { rangeCheck = true }),
		hybridSec("Shadow Ward",    6229, "player", false),
		secIcon("Inferno",          1122),
		secIcon("Ritual of Doom",  18540),
	}
	for _, it in ipairs(s) do items[#items + 1] = it end
	addSharedRacials(items, 1259821)

	items[#items + 1] = barEntry("Global Cooldown", "cooldown", { query = "29515", exactID = true, height = 4, showOnCooldown = true, showTimer = false, color = { 0.96, 0.96, 0.98, 0.92 } })
	items[#items + 1] = barEntry("Mana",            "power",    { height = 18, powerType = 0, showName = false, color = { 0.16, 0.50, 0.96, 1 } })
	items[#items + 1] = barEntry("Pet Health",      "health",   { height = 6,  unit = "pet", showName = false, color = { 0.25, 0.85, 0.35, 1 } })
	items[#items + 1] = barEntry("Wand Swing",      "swing",    { height = 4,  swingHand = "ranged", color = { 0.45, 0.86, 1.0, 1 } })

	local lkBuffs = "706; 19028; 6229; 18288; 18708; 17941; 440873; 1242853; 426311; 1293816; 1323392; 425464; " .. EXTERNALS_QUERY
	items[#items + 1] = multiStrip("Active Armors, Procs & Externals", lkBuffs, "player", "buff", false, 8, "grp_kit_buffs")
	local lkTarget = "172; 348; 980; 603; 18265; 1316697; 17794; 1490; 17862; 1714; 702; 704; 6789; 5782; 1225228"
	items[#items + 1] = multiStrip("Curses & Damage Over Time", lkTarget, "target", "debuff", false, 6, "grp_kit_target")

	items[#items + 1] = {
		name = "Shadow Trance", query = "17941", trigger = "proc", unit = "player",
		display = "overlay", overlayArt = "arc_shadow", overlayPos = "SIDES",
		color = { 0.72, 0.32, 0.95, 1 }, glow = true, glowStyle = "proc", group = "grp_kit_procs",
	}
	items[#items + 1] = {
		name = "Decimation", query = "440873", trigger = "buff", unit = "player",
		display = "overlay", overlayArt = "arc_flame", overlayPos = "TOP",
		color = { 0.96, 0.35, 0.25, 1 }, group = "grp_kit_procs",
	}
	items[#items + 1] = procPopup("Warlock Procs", "17941; 440873; 1242853; 426311; 1293816; 1323392", { color = { 0.78, 0.42, 0.98, 1 } })
end

local BUILDERS = {
	PALADIN = buildPaladin,
	WARRIOR = buildWarrior,
	DRUID   = buildDruid,
	HUNTER  = buildHunter,
	MAGE    = buildMage,
	PRIEST  = buildPriest,
	ROGUE   = buildRogue,
	SHAMAN  = buildShaman,
	WARLOCK = buildWarlock,
}

function Kits.Classes()
	return { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
end

function Kits.Build(classToken)
	local cls = type(classToken) == "string" and classToken:upper() or "WARRIOR"
	local fn = BUILDERS[cls] or BUILDERS.WARRIOR
	local groups = kitGroups(cls)
	local parentID = "grp_kit_" .. cls:lower()
	local zoneMap = {
		grp_kit_buffs     = parentID .. "_buffs",
		grp_kit_target    = parentID .. "_target",
		grp_kit_primary   = parentID .. "_primary",
		grp_kit_bars      = parentID .. "_bars",
		grp_kit_secondary = parentID .. "_secondary",
		grp_kit_procs     = parentID .. "_procs",
	}
	local items = {}
	fn(items)
	for i, it in ipairs(items) do
		it.id = string.format("kit_%s_%02d", cls:lower(), i)
		it.classOnly = cls
		if zoneMap[it.group] then
			it.group = zoneMap[it.group]
		end
	end
	return {
		class = cls,
		groups = groups,
		items = items,
	}
end

-- Names the kits and templates give their auras: [English name] = query. Saved data keeps them in
-- English, so a shared profile reads right in any language; the screen shows AuraLabel.
local defaultNames
function Kits.DefaultNames()
	if defaultNames then return defaultNames end
	defaultNames = {}
	local AE = ns.AuraEngine
	for class in pairs(CLASS_DISPLAY) do
		for _, it in ipairs(Kits.Build(class).items) do
			defaultNames[it.name] = defaultNames[it.name] or tostring(it.query)
		end
		for _, bucket in pairs(AE.GetTemplateCatalog(class).buckets) do
			for _, it in ipairs(bucket) do
				if it.name then defaultNames[it.name] = defaultNames[it.name] or tostring(it.query) end
			end
		end
	end
	return defaultNames
end

-- The kits' strips list what they hold in English; elsewhere one short name says it.
local STRIPS = {
	["Bleeds, Armor Break & CC"] = true, ["Curses & Damage Over Time"] = true,
	["Judgements & Target Effects"] = true, ["Shadow DoTs & Target Effects"] = true,
	["Shocks & Stormstrike"] = true, ["Stings, Marks & Traps"] = true,
	["Target Bleeds & Debuffs"] = true, ["Target Bleeds & Nature DoTs"] = true,
	["Target Burns, Chills & CC"] = true,
}

local LABELS = {
	["Seal Echo Alert"] = true, ["Global Cooldown"] = true, ["Combo Points"] = true, ["Energy"] = true,
	["Rage"] = true, ["Mana"] = true, ["Power"] = true, ["Shift Mana"] = true, ["Pet Focus"] = true,
	["Pet Health"] = true, ["Main Hand Swing"] = true, ["Off Hand Swing"] = true, ["Melee Swing"] = true,
	["Ranged Swing"] = true, ["Wand Swing"] = true, ["Wand / Melee"] = true,
	["Target Cast"] = true, ["Focus Cast"] = true, ["My Cast"] = true, ["Target Health"] = true, ["My Health"] = true,
	["Main Hand Enchant"] = true, ["Off Hand Enchant"] = true, ["Main Hand Poison"] = true, ["Off Hand Poison"] = true,
	["Fire Totem"] = true, ["Earth Totem"] = true, ["Water Totem"] = true, ["Air Totem"] = true,
}

local CLASS_PROCS = {}
for token, display in pairs(CLASS_DISPLAY) do CLASS_PROCS[display .. " Procs"] = token end

-- An aura's name in the client's language. The client names the spells; the kits' own labels come
-- from AuraStudioText. A name the user or an import gave stays as it is.
function Kits.AuraLabel(name, query)
	local locale = GetLocale and GetLocale() or "enUS"
	if locale == "enUS" or locale == "enGB" or type(name) ~= "string" then return name end
	local SI, T = ns.AuraSpellIndex, ns.L_Aura
	if Kits.DefaultNames()[name] then
		if LABELS[name] then return T(name) end
		if STRIPS[name] then return T("Effects on the target") end
		if name:match("^Active .*[&,]") then return T("Buffs & procs") end
		if CLASS_PROCS[name] then return T("%s Procs"):format(ns.UI.ClassName(CLASS_PROCS[name])) end
		local id = tonumber(query)
		local spell = id and SI.NameForID(id)
		if spell then
			if name:match(" Ready$") then return T("%s Ready"):format(spell) end
			if name:match(" Stacks$") then return T("%s Stacks"):format(spell) end
			return spell
		end
	end
	return SI.LocalName(name) or name
end
