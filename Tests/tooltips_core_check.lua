-- Unit test for Pretty Tooltips T1 core modules: Util, Palette, Settings, PlacementPlan, 10 Locales, Art.
-- Run with: luajit Tests/tooltips_core_check.lua
package.path = "./?.lua;" .. package.path
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local function readFile(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

-- 1. Art & license files
for _, fname in ipairs({
	"band.tga", "glow.tga", "stat-marker.tga", "marker-sword.tga",
	"marker-sparkle.tga", "marker-gear.tga", "marker-anvil.tga",
	"faction-alliance.tga", "faction-horde.tga", "LICENSE-PrettyTooltip-MIT.txt",
}) do
	assert(readFile("addon/AzerothRoute/Media/Tooltips/" .. fname) ~= nil, "Missing asset: " .. fname)
end

-- 2. Load AzerothRoute in .toc order (tests Tooltips.xml integration & enUS default)
local ns = {}
local function loadManifest(path)
	local content = assert(readFile(path), "missing manifest " .. path)
	local dir = path:match("^(.*/)")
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
		local child = dir .. entry:gsub("\\", "/")
		if child:sub(-4) == ".lua" then
			assert(loadfile(child))("AzerothRoute", ns)
		elseif child:sub(-4) == ".xml" then
			loadManifest(child)
		end
	end
end

loadManifest("addon/AzerothRoute/AzerothRoute.toc")
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
local TT = assert(ns.TT, "ns.TT missing")
local util = assert(TT.util, "TT.util missing")
local palette = assert(TT.Palette, "TT.Palette missing")
local plan = assert(TT.PlacementPlan, "TT.PlacementPlan missing")

-- Confirm deDE/esES guards prevented overwriting enUS on an enUS client
assert(TT.Locale.formats.weaponSpeed == "Speed %s", "Non-enUS file overwrote enUS weaponSpeed: " .. tostring(TT.Locale.formats.weaponSpeed))
assert(TT.Locale.supported == true, "enUS locale should be supported")

-- 3. Util checks
local sents = util.splitSentences("Deals 1.5 Fire damage. Heals 20 over 4 sec.")
assert(#sents == 2 and sents[1] == "Deals 1.5 Fire damage." and sents[2] == "Heals 20 over 4 sec.", "splitSentences failed")

local colored = util.colorNumbers("Causes 42 to 65 Fire damage and 10% haste|cffff0000 kept|r.", "FF6D1B")
assert(colored:find("|cffFF6D1B42|r", 1, true), "colorNumbers missed first number")
assert(colored:find("|cffFF6D1B10%|r", 1, true), "colorNumbers missed percent")
assert(colored:find("|cffff0000 kept|r", 1, true), "colorNumbers altered existing escape")

local d1, d2 = util.unformat("Durability 85 / 100", "Durability %d / %d")
assert(d1 == "85" and d2 == "100", "unformat failed")
local p1, p2 = util.unformat("200 Armor and 15 Stamina", "%2$s and %1$d Stamina")
assert(p1 == "15" and p2 == "200 Armor", "positional unformat failed")
assert(util.parseNumber("1,250.5", ",") == 1250.5, "parseNumber failed")
assert(util.upper("éclair ж") == "ÉCLAIR Ж", "UTF-8 upper failed")
assert(util.lower("Ж") == "ж", "UTF-8 lower failed")

-- Secret safety
local realIsSecret = _G.issecretvalue
_G.issecretvalue = function(v) return v == "SECRET" end
local utilSecretTest = {}
-- reload Util with mocked issecretvalue
do
	local tmpNs = { Compat = { IsSecret = function(v) return v == "SECRET" end }, TT = {} }
	assert(loadfile("addon/AzerothRoute/Tooltips/Util.lua"))("AzerothRoute", tmpNs)
	assert(tmpNs.TT.util.isSecret("SECRET") == true)
	assert(tmpNs.TT.util.readable("SECRET") == nil)
	assert(tmpNs.TT.util.readable("OK") == "OK")
	assert(tmpNs.TT.util.number("SECRET") == nil)
end
_G.issecretvalue = realIsSecret

-- 4. Palette checks
assert(palette.detectSchool({ "Hurls a fiery ball that causes 20 Fire damage." }, "Fireball") == "Fire")
assert(palette.detectSchool({ "Hurls a bolt of Frostfire." }, "Frostfire Bolt") == "Frostfire")
local grad = palette.gradient("Frostfire")
assert(#grad == 2 and grad[1] and grad[2], "dual-school gradient failed")
assert(palette.roles.pet and palette.roles.minion and palette.roles.azeroth, "missing Pet/Minion/Azeroth roles")
assert(palette.skillUpColor(100, 90) == palette.roles.unmet, "below skill color wrong")

-- 5. Settings cascade & AzerothRoute DB backing
assert(ns.Get("tooltips.enabled") == true, "tooltips.enabled should default true")
assert(ns.Get("tooltips.backdropStyle") == "azeroth", "tooltips.backdropStyle should default 'azeroth'")
assert(TT.option("durabilityStyle") == "bar", "durabilityStyle should default 'bar'")
assert(TT.option("followCursor", "object") == true, "legacy cursorObjects alias failed")

local v0 = TT.settingsVersion
TT.setOption("padding", 22)
assert(TT.settingsVersion > v0, "settingsVersion did not increment")
assert(TT.option("padding") == 22 and ns.Get("tooltips.padding") == 22, "padding failed to sync with ns.Get")

TT.setTooltipSetting("unit", "padding", 14)
assert(TT.option("padding", "unit") == 14 and TT.option("padding", "item") == 22, "per-type override cascade failed")

TT.setElementSetting("title", "size", 24)
assert(TT.style("title", "item").size == 24, "element override failed")

TT.setTooltipSetting("item", "titleColor", { 0.1, 0.2, 0.3 })
assert(TT.style("title", "item").color[2] == 0.2, "type titleColor failed")
TT.setElementSetting("title", "color", "automatic")
assert(TT.style("title", "item").color == nil, "automatic sentinel failed to restore semantic color")

TT.resetStyles()
assert(TT.elementSetting("title", "size") == nil and TT.tooltipSetting("item", "titleColor") == nil, "resetStyles failed")
assert(TT.option("padding", "unit") == 14, "resetStyles should preserve geometry settings like padding")
TT.resetTooltipStyles("unit")
assert(TT.option("padding", "unit") == 22, "resetTooltipStyles failed")
TT.resetOptions()
assert(TT.option("padding") == 19, "resetOptions failed")

-- Bundled fonts
local fnames = TT.fontNames()
local hasFira = false
for _, n in ipairs(fnames) do if n == "Fira Sans" then hasFira = true end end
assert(hasFira and TT.fontPath("Fira Sans"):find("FiraSans%-Regular%.ttf"), "bundled Fira Sans font missing")

-- 6. PlacementPlan checks
local solved, err = plan.solve({
	main = { left = 900, top = 600, width = 280, height = 300 },
	comparisons = {
		{ id = "ShoppingTooltip1", width = 260, height = 250 },
		{ id = "ShoppingTooltip2", width = 260, height = 240 },
	},
	screen = { left = 0, right = 1920, top = 1080, bottom = 0 },
	gap = 4,
})
assert(solved and solved.side == "left", "PlacementPlan should pick left side: " .. tostring(err))
assert(solved.comparisons.ShoppingTooltip1.right == solved.main.left - 4, "ShoppingTooltip1 not adjacent on left")
assert(solved.comparisons.ShoppingTooltip2.right == solved.comparisons.ShoppingTooltip1.left - 4, "ShoppingTooltip2 not adjacent")

local solvedRight = plan.solve({
	main = { left = 100, top = 600, width = 280, height = 300 },
	comparisons = {
		{ id = "ShoppingTooltip1", width = 260, height = 250 },
		{ id = "ShoppingTooltip2", width = 260, height = 240 },
	},
	screen = { left = 0, right = 1920, top = 1080, bottom = 0 },
	gap = 4,
})
assert(solvedRight and solvedRight.side == "right", "PlacementPlan should pick right side when near left edge")
assert(solvedRight.comparisons.ShoppingTooltip2.left == solvedRight.main.right + 4, "ShoppingTooltip2 nearest main on right")

-- 7. Regional locale check (esES & esMX)
for _, loc in ipairs({ "esES", "esMX" }) do
	mock.player.locale = loc
	local locNs = { L = {}, TT = {}, Compat = ns.Compat }
	assert(loadfile("addon/AzerothRoute/Tooltips/Util.lua"))("AzerothRoute", locNs)
	assert(loadfile("addon/AzerothRoute/Tooltips/Locale.lua"))("AzerothRoute", locNs)
	assert(loadfile("addon/AzerothRoute/Tooltips/Locales/enUS.lua"))("AzerothRoute", locNs)
	assert(loadfile("addon/AzerothRoute/Tooltips/Locales/" .. loc .. ".lua"))("AzerothRoute", locNs)
	assert(locNs.TT.Locale.formats.weaponSpeed == "Velocidad %s", loc .. " weaponSpeed failed")
	assert(locNs.TT.Locale.schoolWords.Shadow == "Sombras", loc .. " schoolWords failed")
	assert(locNs.TT.L["Auction House"] == "Casa de subastas", loc .. " AR string failed")
	assert(locNs.TT.L["Pet"] == "Mascota", loc .. " Pet string failed")
end
mock.player.locale = "enUS"

-- 8. Data tables loaded via Tooltips.xml
for _, set in ipairs({ "disenchant", "coefficients", "nodeLoot", "nodeNames", "nodeSkills", "skinningLoot" }) do
	assert(TT.hasData(set) == true, "Missing provided data set: " .. set)
end
assert(TT.spellSchool("Fireball", 133) == "Fire", "Schools.lua Fireball lookup failed")
assert(TT.imbues[2685] and TT.imbues[2685][1] == 28898, "Imbues.lua lookup failed")
assert(TT.nodeSkills["Copper Vein"][2] == 1 and TT.nodeLoot["Copper Vein"].taps[2] == 4, "Node data lookup failed")
local _, gdReq = TT.nodeSkillLookup("Copper Vein", "Filón de cobre")
assert(gdReq == 1, "nodeSkillLookup failed")
local gdSk = TT.skinningLoot(10184)
assert(gdSk and #gdSk > 0, "Skinning lookup failed")
assert(TT.spellParts[133], "SpellParts Fireball lookup failed")

local deRes = TT.disenchantFor(4, 2, 30, "INVTYPE_CHEST", 99999, {
	skill = function() return 150 end,
	itemName = function(id) return TT.disenchantMaterials[id] end,
	itemIcon = function() return 134400 end,
	auctionPrice = function(id)
		if id == 11083 then return 500 end
		if id == 11082 then return 2000 end
		if id == 11084 then return 4000 end
		return nil
	end,
})
assert(deRes and deRes.skill == 50 and deRes.player == 150 and deRes.value > 0, "Disenchant calculation failed")

-- 9. Stats.itemWording (enUS) + SpellAmounts + Coefficients with realistic WoW GlobalStrings
do
	local savedGlobals = {}
	local testGlobals = {
		TOOLTIP_ITEM_STAT_FORMAT = "%c%s %s",
		ITEM_MOD_STRENGTH_SHORT = "Strength",
		ITEM_MOD_STAMINA_SHORT = "Stamina",
		ITEM_MOD_INTELLECT_SHORT = "Intellect",
		ITEM_MOD_SPIRIT_SHORT = "Spirit",
		ITEM_MOD_SPELL_POWER_SHORT = "Spell Power",
		ITEM_MOD_MANA_SHORT = "Mana",
		DAMAGE_SCHOOL2 = "Holy", DAMAGE_SCHOOL3 = "Fire", DAMAGE_SCHOOL4 = "Nature",
		DAMAGE_SCHOOL5 = "Frost", DAMAGE_SCHOOL6 = "Shadow", DAMAGE_SCHOOL7 = "Arcane",
		RESISTANCE0_NAME = "Armor", RESISTANCE1_NAME = "Holy Resistance", RESISTANCE2_NAME = "Fire Resistance",
		RESISTANCE3_NAME = "Nature Resistance", RESISTANCE4_NAME = "Frost Resistance",
		RESISTANCE5_NAME = "Shadow Resistance", RESISTANCE6_NAME = "Arcane Resistance",
		ITEM_RESIST_ALL = "%c%d All Resistances",
		ITEM_RESIST_SINGLE = "%c%d %s",
		ITEM_SPELL_TRIGGER_ONEQUIP = "Equip:",
		ITEM_SPELL_TRIGGER_ONPROC = "Chance on hit:",
		SPELL_CAST_TIME_INSTANT = "Instant",
		SPELL_CAST_TIME_INSTANT_NO_MANA = "Instant",
		SPELL_CAST_CHANNELED = "Channeled",
		SPELL_DURATION_SEC = "%s sec",
		DAMAGE_PER_SECOND = "Damage per Second",
		MANA = "Mana",
		LARGE_NUMBER_SEPERATOR = ",",
		DECIMAL_SEPERATOR = ".",
		DAMAGE_TEMPLATE_WITH_SCHOOL = "%s - %s %s Damage",
		PLUS_DAMAGE_TEMPLATE_WITH_SCHOOL = "+%s - %s %s Damage",
	}
	for k, v in pairs(testGlobals) do savedGlobals[k] = rawget(_G, k); rawset(_G, k, v) end

	local stNs = { L = {}, Compat = ns.Compat, TT = {} }
	for _, path in ipairs({
		"addon/AzerothRoute/Tooltips/Util.lua",
		"addon/AzerothRoute/Tooltips/Palette.lua",
		"addon/AzerothRoute/Tooltips/Locale.lua",
		"addon/AzerothRoute/Tooltips/Locales/enUS.lua",
		"addon/AzerothRoute/Tooltips/SpellAmounts.lua",
		"addon/AzerothRoute/Tooltips/Data/Schools.lua",
		"addon/AzerothRoute/Tooltips/Data/Stats.lua",
		"addon/AzerothRoute/Tooltips/Data/SpellParts.lua",
		"addon/AzerothRoute/Tooltips/Data/Coefficients.lua",
	}) do
		assert(loadfile(path))("AzerothRoute", stNs)
	end

	local wording = stNs.TT.Stats.itemWording("Equip: Increases healing done by spells and effects by up to 59.", false, true, true)
	assert(wording and wording.display:find("Healing Power", 1, true), "Stats.itemWording failed: " .. tostring(wording and wording.display))
	assert(wording.display:find("Media\\Tooltips\\stat-marker", 1, true), "Stats marker path wrong")

	local parsed = stNs.TT.Stats.read("+12 Intellect")
	assert(parsed and parsed.key == "INTELLECT" and parsed.amount == "12", "Stats.read failed")

	local dmgStyled = stNs.TT.Stats.styleDamage("30 - 57 Shadow Damage", true)
	assert(dmgStyled:find("|cffC174FF", 1, true), "styleDamage Shadow failed: " .. tostring(dmgStyled))

	local coeffRows, rateRows = stNs.TT.spellPowerRows({
		name = "Fireball",
		spellID = 133,
		cost = { "30", "Mana" },
		cast = { "1.5 sec" },
		description = { "Hurls a fiery ball that causes 32 to 46 Fire damage and an additional 2 Fire damage over 4 sec." },
		spellPower = 100,
	}, "FF6D1B", {
		globalCooldown = function() return 1.5 end,
		spellDamage = function() return 100 end,
		spellHealing = function() return 0 end,
	})
	assert(coeffRows and #coeffRows >= 1, "Coefficients.spellPowerRows returned no rows")
	assert(rateRows and #rateRows >= 1, "Coefficients.spellPowerRows returned no rateRows")

	for k, v in pairs(savedGlobals) do rawset(_G, k, v) end
end

-- 10. NodeNames esES localization check
do
	mock.player.locale = "esES"
	local nnNs = { TT = { provideData = function() end } }
	assert(loadfile("addon/AzerothRoute/Tooltips/Data/NodeNames.lua"))("AzerothRoute", nnNs)
	assert(nnNs.TT.nodeNames["Filón de cobre"] == "Copper Vein", "NodeNames esES lookup failed")
	mock.player.locale = "enUS"
end

print("tooltips_core_check: Util, Palette, Settings, PlacementPlan, Data, Assets, and Locales passed")
