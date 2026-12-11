-- AzerothRoute Pretty Tooltips — shared colors and school/class/armor/pet palette.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, ns = ...
local TT = ns.TT
local util = TT.util

local palette = {}
TT.Palette = palette

palette.roles = {
	title = { .96, .92, .84 },
	detail = { .82, .78, .71 },
	description = { .92, .87, .76 },
	caption = { .60, .57, .52 },
	neutral = { .62, .66, .74 },
	unmet = { 1, .34, .28 },
	quest = { 1, .82, 0 },
	objective = { .90, .85, .74 },
	done = { .45, .80, .40 },
	flavor = { .86, .74, .45 },
	extras = { .60, .60, .63 },
	pet = { .36, .84, .72 },
	minion = { .62, .56, .96 },
	azeroth = { .90, .73, .40 },
}

palette.SCHOOLS = {
	{ key = "Arcane", label = "Arcane", color = { .92, .38, .84 }, statValue = "EB60D6", statName = "F0ADE6" },
	{ key = "Fire", label = "Fire", color = { 1, .43, .11 }, statValue = "FF6D1B", statName = "EE9F72" },
	{ key = "Frost", label = "Frost", color = { .30, .78, .97 }, statValue = "4CC6F7", statName = "9EDCF5" },
	{ key = "Holy", label = "Holy", color = { .98, .73, .22 }, statValue = "FBBA38", statName = "F6D28A" },
	{ key = "Nature", label = "Nature", color = { .50, .80, .28 }, statValue = "7FCD48", statName = "A6D783" },
	{ key = "Shadow", label = "Shadow", color = { .76, .45, 1 }, statValue = "C174FF", statName = "C9A2EE" },
	{ key = "Holyfire", label = "Holyfire", color = { .99, .58, .165 } },
	{ key = "Frostfire", label = "Frostfire", color = { .18, .78, .72 } },
	{ key = "Physical", label = "Physical" },
	{ key = "Bleed", label = "Bleed" },
}
palette.PHYSICAL = { Physical = true, Bleed = true }
palette.schools = {}
local SCHOOL = {}
for _, school in ipairs(palette.SCHOOLS) do
	palette.schools[school.key] = school.color
	SCHOOL[school.key] = school
end
palette.roles.place = palette.schools.Frost

palette.CLASSES = {
	{ key = "WARRIOR", label = "Warrior" }, { key = "PALADIN", label = "Paladin" },
	{ key = "HUNTER", label = "Hunter" }, { key = "ROGUE", label = "Rogue" },
	{ key = "PRIEST", label = "Priest" }, { key = "SHAMAN", label = "Shaman" },
	{ key = "MAGE", label = "Mage" }, { key = "WARLOCK", label = "Warlock" },
	{ key = "DRUID", label = "Druid" },
}
for _, extra in ipairs(TT.contributions("classes")) do
	for _, class in ipairs(extra) do
		util.insertAfter(palette.CLASSES, class.after, { key = class.key, label = class.label }, "class")
	end
end

palette.ARMOR = {
	{ key = "Cloth", label = "Cloth", subClass = 1, color = { .90, .70, .78 } },
	{ key = "Leather", label = "Leather", subClass = 2, color = { .78, .58, .35 } },
	{ key = "Mail", label = "Mail", subClass = 3, color = { .37, .75, .68 } },
	{ key = "Plate", label = "Plate", subClass = 4, color = { .68, .73, .80 } },
}
local ARMOR = {}
for _, armor in ipairs(palette.ARMOR) do ARMOR[armor.key] = armor end

local function customColor(key)
	local color = TT.option and TT.option(key)
	if type(color) ~= "table" then return end
	for index = 1, 3 do
		if type(color[index]) ~= "number" or not (color[index] >= 0 and color[index] <= 1) then return end
	end
	return color
end

function palette.school(name)
	local school = name and SCHOOL[name]
	if school then return customColor("schoolColor" .. name) or school.color end
end

function palette.armorColor(key)
	local armor = key and ARMOR[key]
	if armor then return customColor("armorColor" .. key) or armor.color end
end

function palette.schoolName(school)
	local names = { Holy = DAMAGE_SCHOOL2, Fire = DAMAGE_SCHOOL3, Nature = DAMAGE_SCHOOL4, Frost = DAMAGE_SCHOOL5,
		Shadow = DAMAGE_SCHOOL6, Arcane = DAMAGE_SCHOOL7 }
	return names[school] or (TT.L and TT.L[school]) or school
end

function palette.schoolStatColors(name)
	local color = palette.school(name)
	if not color then return end
	local school = SCHOOL[name]
	if color == school.color and school.statValue then return school.statValue, school.statName end
	local shade = {}
	for index = 1, 3 do shade[index] = color[index] + (1 - color[index]) * .45 end
	return util.hex(color), util.hex(shade)
end

function palette.classColor(classFile, game)
	if type(classFile) ~= "string" then return end
	game = game or TT.Game
	local color = game and game.customClassColor and game.customClassColor(classFile)
	if color then return color end
	color = customColor("classColor" .. classFile)
	if color then return color end
	if game and game.classColor then return game.classColor(classFile) end
end

function palette.addonClassColors(game)
	game = game or TT.Game
	return game and game.customClassColor and game.customClassColor("WARRIOR") ~= nil or false
end

local DUAL_SCHOOLS = { Frostfire = { "Frost", "Fire" }, Holyfire = { "Holy", "Fire" } }

function palette.gradient(school)
	local parts = school and DUAL_SCHOOLS[school]
	if parts then return { palette.school(parts[1]), palette.school(parts[2]) } end
end

local SKILL_UP = { { 25, { 1, .50, .25 } }, { 50, { 1, 1, 0 } }, { 100, { .25, .75, .25 } } }
local TRIVIAL = { .50, .50, .50 }

function palette.skillUpColor(level, player)
	if type(level) ~= "number" or type(player) ~= "number" then return end
	if player < level then return palette.roles.unmet end
	for _, step in ipairs(SKILL_UP) do
		if player < level + step[1] then return step[2] end
	end
	return TRIVIAL
end

local function isLetter(char)
	return char ~= "" and char:match("[%a\128-\255]") ~= nil
end

local function wordsAt(text, phrase)
	local position = 1
	while true do
		local start, stop = text:find(phrase, position, true)
		if not start then return end
		if TT.Locale.schoolBoundaries == false
			or (not isLetter(text:sub(start - 1, start - 1)) and not isLetter(text:sub(stop + 1, stop + 1))) then
			return start
		end
		position = start + 1
	end
end

local function straightQuotes(text)
	return (util.lower(text):gsub("\226\128\153", "'"))
end

function palette.schoolIn(text, phrases, only)
	local plain = straightQuotes(util.plainText(text))
	local found, at, length
	for school, words in pairs(TT.Locale.schoolWords) do
		if not only or only[school] then
			for _, word in ipairs(type(words) == "table" and words or { words }) do
				for _, phrase in ipairs(phrases) do
					phrase = straightQuotes(util.fill(phrase, word))
					local start = wordsAt(plain, phrase)
					if start and (not at or start < at or (start == at and #phrase > length)) then
						found, at, length = school, start, #phrase
					end
				end
			end
		end
	end
	return found
end

function palette.detectSchool(description, name, spellID)
	local known = TT.spellSchool and TT.spellSchool(name, spellID)
	if known and not palette.PHYSICAL[known] then return known end
	for _, text in ipairs(description) do
		local found = palette.schoolIn(text, TT.Locale.descriptions.school)
		if found then return found end
	end
	if known then return known end
	local lower = name and util.lower(name) or ""
	local leading, length
	for school, words in pairs(TT.Locale.schoolWords) do
		for _, word in ipairs(type(words) == "table" and words or { words }) do
			word = util.lower(word)
			if lower:sub(1, #word) == word
				and (TT.Locale.schoolBoundaries == false or not isLetter(lower:sub(#word + 1, #word + 1)))
				and (not length or #word > length) then
				leading, length = school, #word
			end
		end
	end
	return leading
end

function palette.numberCode(color)
	return color and util.hex({ color[1] * .7 + .3, color[2] * .7 + .3, color[3] * .7 + .3 }) or "FFF6E4"
end
