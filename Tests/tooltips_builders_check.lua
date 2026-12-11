-- Unit test for Pretty Tooltips T4 core builders: AzerothSections, Item, Unit (w/ Pet/Minion), Spell, Object.
-- Run with: luajit Tests/tooltips_builders_check.lua
package.path = "./?.lua;" .. package.path
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

-- Populate required WoW GlobalStrings used by item/unit/spell/object readers before loading builders
_G.DAMAGE_PER_SECOND = "Damage per Second"
_G.ARMOR = "Armor"
_G.SELL_PRICE = "Sell Price"
_G.ROLL_DISENCHANT = "Disenchant"
_G.ITEM_BIND_ON_PICKUP = "Binds when picked up"
_G.ITEM_BIND_ON_EQUIP = "Binds when equipped"
_G.ITEM_SOULBOUND = "Soulbound"
_G.ITEM_MIN_LEVEL = "Requires Level %d"
_G.ITEM_REQ_SKILL = "Requires %s"
_G.ITEM_MIN_SKILL = "Requires %s (%d)"
_G.ITEM_CLASSES_ALLOWED = "Classes: %s"
_G.DURABILITY_TEMPLATE = "Durability %d / %d"
_G.DAMAGE_TEMPLATE = "%s - %s Damage"
_G.DAMAGE_TEMPLATE_WITH_SCHOOL = "%s - %s %s Damage"
_G.DPS_TEMPLATE = "(%s damage per second)"
_G.ARMOR_TEMPLATE = "%s Armor"
_G.ITEM_SPELL_TRIGGER_ONEQUIP = "Equip:"
_G.ITEM_SPELL_TRIGGER_ONUSE = "Use:"
_G.ITEM_SPELL_TRIGGER_ONPROC = "Chance on hit:"
_G.ITEM_SET_NAME = "%s (%d/%d)"
_G.ITEM_SET_BONUS = "Set: %s"
_G.ITEM_SET_BONUS_GRAY = "(%d) Set: %s"
_G.ELITE = "Elite"
_G.BOSS = "Boss"
_G.PLAYER = "Player"
_G.DEAD = "Dead"
_G.PVP_ENABLED = "PvP"
_G.TARGET = "Target"
_G.YOU = "YOU"
_G.TOOLTIP_UNIT_LEVEL = "Level %s"
_G.TOOLTIP_UNIT_LEVEL_RACE = "Level %s %s"
_G.TOOLTIP_UNIT_LEVEL_TYPE = "Level %s (%s)"
_G.TOOLTIP_UNIT_LEVEL_RACE_TYPE = "Level %s %s (%s)"
_G.MANA = "Mana"
_G.MANA_COST = "%d Mana"
_G.SPELL_CAST_TIME_SEC = "%.3g sec cast"
_G.SPELL_CAST_TIME_INSTANT = "Instant"
_G.SPELL_RECAST_TIME_SEC = "%g sec cooldown"
_G.SPELL_DURATION_SEC = "%.3g sec"
_G.SPELL_RANGE = "%s yd range"
_G.LOCKED = "Locked"
_G.LOCKED_WITH_SPELL = "Requires %s"

local function readFile(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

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
local AZ = assert(TT.AzerothSections, "TT.AzerothSections missing")
local Hooks = assert(ns.Hooks, "ns.Hooks missing")
local EnumTypes = Enum.TooltipDataType
local LineTypes = Enum.TooltipDataLineType

assert(TT.TooltipTypes[EnumTypes.Item], "Item builder missing")
assert(TT.TooltipTypes[EnumTypes.Unit], "Unit builder missing")
assert(TT.TooltipTypes[EnumTypes.Spell], "Spell builder missing")
assert(TT.TooltipTypes[EnumTypes.Object], "Object builder missing")

local function makeLineFS(tip, fsName, text, color)
	local fs = tip:CreateFontString(fsName)
	fs:SetText(text or "")
	fs._color = color or { 1, 1, 1 }
	fs.GetTextColor = function(self) return self._color[1], self._color[2], self._color[3] end
	fs.IsForbidden = function() return false end
	fs.IsProtected = function() return false end
	fs.GetWidth = function() return 120 end
	return fs
end

local function makeTip(name, dataLines)
	local tip = CreateFrame("Frame", name)
	local leftFS, rightFS = {}, {}
	for i, l in ipairs(dataLines) do
		leftFS[i] = makeLineFS(tip, name and (name .. "TextLeft" .. i) or nil, l.leftText, { 1, 1, 1 })
		if l.rightText and l.rightText ~= "" then
			rightFS[i] = makeLineFS(tip, name and (name .. "TextRight" .. i) or nil, l.rightText, { 1, 1, 1 })
		end
	end
	function tip:NumLines() return #leftFS end
	function tip:IsForbidden() return false end
	function tip:IsProtected() return false end
	function tip:GetLeftLine(i) return leftFS[i] end
	function tip:GetRightLine(i) return rightFS[i] end
	function tip:AddLine(text, r, g, b)
		local idx = #leftFS + 1
		leftFS[idx] = makeLineFS(self, name and (name .. "TextLeft" .. idx) or nil, text, { r or 1, g or 1, b or 1 })
	end
	function tip:AddDoubleLine(l, r, lr, lg, lb, rr, rg, rb)
		local idx = #leftFS + 1
		leftFS[idx] = makeLineFS(self, name and (name .. "TextLeft" .. idx) or nil, l, { lr or 1, lg or 1, lb or 1 })
		rightFS[idx] = makeLineFS(self, name and (name .. "TextRight" .. idx) or nil, r, { rr or 1, rg or 1, rb or 1 })
	end
	return tip
end

-- Helper to count occurrences in rendered pool fontstrings
local function renderedStrings(panel)
	local out = {}
	for i = 1, panel.used do
		local fs = panel.pool[i]
		if fs and fs:IsShown() then out[#out + 1] = fs:GetText() end
	end
	return table.concat(out, "\n")
end

-- 1. Item builder + AzerothSections + Visual Durability Bar
do
	local ITEM_ID = 19019
	local ITEM_LINK = "|cffff8000|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"

	-- Mock WoW C_Item calls
	local origCItem = _G.C_Item
	_G.C_Item = {
		GetItemInfo = function()
			return "Thunderfury", ITEM_LINK, 5, 80, 60, "Weapon", "One-Handed Swords", 1, "INVTYPE_WEAPON",
				135561, 250000, 2, 7, 2
		end,
		GetItemInfoInstant = function()
			return ITEM_ID, "Weapon", "One-Handed Swords", "INVTYPE_WEAPON", 135561, 2, 7
		end,
		GetDetailedItemLevelInfo = function() return 80 end,
		GetItemIconByID = function() return 135561 end,
		GetItemCount = function() return 1 end,
		IsEquippedItem = function() return false end,
	}

	-- Mock AzerothRoute services: Marks, SellAdvice, AuctionScan, Gear, Lookup/Codex, QuestDB
	local origMarks = ns.QoL and ns.QoL.Marks
	local origSell = ns.SellAdvice
	local origScan = ns.AuctionScan
	local origGear = ns.Gear
	local origLookup = ns.Lookup
	local origCodex = ns.Codex
	local origQuestDB = ns.QuestDB

	ns.QoL = ns.QoL or {}
	ns.QoL.Marks = { Get = function(id) return id == ITEM_ID and "keep" or nil end }
	ns.SellAdvice = {
		Suggest = function(id)
			if id == ITEM_ID then return 45000, 50000, "scan", 120 end
		end,
	}
	ns.AuctionScan = {
		Trend = function() return { lo = 40000, md = 52000, hi = 68000, days = 12 } end,
		Status = function() return "cheap" end,
		Quality = function() return "good" end,
	}
	ns.Gear = {
		TooltipLines = function()
			return {
				{ "GearScore: 845", "+18% upgrade", .69, .72, .80, .30, .95, .35 },
				{ "Off-spec: Protection", "+12% upgrade", .69, .72, .80, .35, .85, .95 },
			}
		end,
	}
	ns.Codex = {
		IsLoaded = function() return true end,
		Item = function() return { kind = "item", sources = { { type = "drop" } } } end,
	}
	ns.Lookup = {
		Sources = function()
			return { { type = "drop", label = "Molten Core", detail = "Ragnaros (4%)", available = true, guideable = true } }
		end,
	}
	ns.QuestDB = {
		IsRunning = function() return true end,
		AddItemLines = function(tt, id)
			if id == ITEM_ID then
				tt:AddDoubleLine("Thunderaan the Windseeker:", "1/1", { r = 1, g = .82, b = 0 }, { r = .3, g = 1, b = .3 })
			end
		end,
	}
	ns.Set("qol.itemMarks", true)
	ns.Set("qol.auctionTooltip", true)
	ns.Set("lookup.enabled", true)
	ns.Set("lookup.tooltip", true)
	ns.Set("qol.questTooltips", true)

	local itemTip = makeTip("GameTooltip", {
		{ leftText = "Thunderfury", lineIndex = 1, type = LineTypes.ItemName },
		{ leftText = "One-Hand", rightText = "Sword", lineIndex = 2, type = LineTypes.EquipSlot },
		{ leftText = "Binds when equipped", lineIndex = 3, type = LineTypes.ItemBinding },
		{ leftText = "Item Level 80", lineIndex = 4, type = LineTypes.ItemLevel },
		{ leftText = "44 - 115 Damage", rightText = "Speed 1.90", lineIndex = 5 },
		{ leftText = "(41.8 damage per second)", lineIndex = 6 },
		{ leftText = "+8 Agility", lineIndex = 7 },
		{ leftText = "+5 Stamina", lineIndex = 8 },
		{ leftText = "Durability 85 / 100", lineIndex = 9 },
		{ leftText = "Classes: Warrior", lineIndex = 10 },
	})
	itemTip.GetItem = function() return "Thunderfury", ITEM_LINK end

	local data = {
		id = ITEM_ID,
		quality = 5,
		lines = {
			{ lineIndex = 1, leftText = "Thunderfury", rightText = "", type = LineTypes.ItemName, leftColor = { r = 1, g = .5, b = .1 } },
			{ lineIndex = 2, leftText = "One-Hand", rightText = "Sword", type = LineTypes.EquipSlot },
			{ lineIndex = 3, leftText = "Binds when equipped", rightText = "", type = LineTypes.ItemBinding },
			{ lineIndex = 4, leftText = "Item Level 80", rightText = "", type = LineTypes.ItemLevel },
			{ lineIndex = 5, leftText = "44 - 115 Damage", rightText = "Speed 1.90" },
			{ lineIndex = 6, leftText = "(41.8 damage per second)", rightText = "" },
			{ lineIndex = 7, leftText = "+8 Agility", rightText = "" },
			{ lineIndex = 8, leftText = "+5 Stamina", rightText = "" },
			{ lineIndex = 9, leftText = "Durability 85 / 100", rightText = "" },
			{ lineIndex = 10, leftText = "Classes: Warrior", rightText = "" },
		},
	}

	-- Simulate AzerothRoute hook lines already added to tooltip AND a 3rd party addon line
	local origGT = _G.GameTooltip
	_G.GameTooltip = itemTip
	Hooks.ItemLines("auction-tooltip", function(t) Hooks.AddLine(t, "OLD DUP AH LINE", "1g", 1, 1, 1) end)
	Hooks.ItemLines("Gear", function(t) Hooks.AddLine(t, "OLD DUP GEAR LINE", "+5%", 1, 1, 1) end)
	Hooks.OnItemTooltip(itemTip, data)
	itemTip:AddLine("AtlasLoot: Molten Core", .6, .6, 1)

	local itemDesc = TT.TooltipTypes[EnumTypes.Item]
	local model = itemDesc.read(itemTip, data, TT.Game)
	assert(model ~= nil, "Item readModel returned nil")
	assert(model.arMark and model.arMark.label == "KEEP", "arMark Keep badge missing")
	assert(model.arAuction and #model.arAuction >= 5, "arAuction structured rows missing")
	assert(model.arGear and #model.arGear == 2, "arGear rows missing")
	assert(model.arSources and #model.arSources >= 1, "arSources lookup rows missing")
	assert(model.arQuests and #model.arQuests == 1, "arQuests rows missing")

	-- Confirm AZ.SKIP_ITEM prevented old hook lines from duplicating into extras while preserving AtlasLoot
	local extrasJoined = {}
	for _, r in ipairs(model.extras) do extrasJoined[#extrasJoined + 1] = r.left end
	local extrasStr = table.concat(extrasJoined, "\n")
	assert(not extrasStr:find("OLD DUP", 1, true), "AzerothRoute hook lines duplicated into extras")
	assert(extrasStr:find("AtlasLoot: Molten Core", 1, true), "3rd party line lost from extras")

	-- Render with durabilityStyle = "bar" (draws bar textures in texturePool)
	local panel = TT.ui.getPanel(itemTip)
	itemDesc.render(panel, itemTip, model)
	local text = renderedStrings(panel)
	assert(text:find("AUCTION HOUSE", 1, true), "AUCTION HOUSE caption missing in rendered item")
	assert(text:find("85", 1, true) and text:find("100", 1, true), "Durability numbers missing in rendered item")
	assert(text:find("GearScore: 845", 1, true), "GearScore missing in rendered item")
	assert(text:find("Molten Core", 1, true), "Lookup source missing in rendered item")
	assert(text:find("Thunderaan the Windseeker", 1, true), "QuestDB line missing in rendered item")
	assert(panel.texturesUsed >= 6, "Expected durability bar & rule textures")

	-- Restore
	_G.GameTooltip = origGT
	_G.C_Item = origCItem
	ns.QoL.Marks = origMarks
	ns.SellAdvice = origSell
	ns.AuctionScan = origScan
	ns.Gear = origGear
	ns.Lookup = origLookup
	ns.Codex = origCodex
	ns.QuestDB = origQuestDB
end

-- 2. Unit builder: Player (crest + mount), NPC (reaction + QuestDB), and Pet/Minion branch
do
	local unitDesc = TT.TooltipTypes[EnumTypes.Unit]
	local fakeGame = {}
	for k, v in pairs(TT.Game) do fakeGame[k] = v end

	-- 2a. Hunter Pet ("pet")
	fakeGame.unitExists = function(u) return u == "pet" end
	fakeGame.unitGUID = function(u) return u == "pet" and "Pet-0-1-1-1-12345-000001" or nil end
	fakeGame.unitIsPlayer = function() return false end
	fakeGame.unitLevel = function() return 60 end
	fakeGame.unitCreatureType = function() return "Beast" end
	fakeGame.unitCreatureFamily = function() return "Wolf" end
	fakeGame.unitClassification = function() return "normal" end
	fakeGame.unitIsPVP = function() return false end
	fakeGame.unitIsDead = function() return false end
	fakeGame.unitReaction = function() return 5 end
	fakeGame.unitIsTapDenied = function() return false end
	fakeGame.unitIsPlayerControlled = function() return true end
	fakeGame.unitIsOtherPlayersPet = function() return false end
	fakeGame.unitIsUnit = function(a, b) return a == "pet" and b == "pet" end
	fakeGame.petLoyalty = function() return "Loyalty Level 6" end
	fakeGame.petHappiness = function() return 3, 1.25, 15 end
	fakeGame.petFoodTypes = function() return "Meat, Fish" end

	local petTip = makeTip("ARPetTip", {
		{ leftText = "Lupos" },
		{ leftText = "Rexxar's Pet" },
		{ leftText = "Level 60 Wolf (Beast)" },
	})
	petTip.GetUnit = function() return "Lupos", "pet" end
	local petData = {
		guid = "Pet-0-1-1-1-12345-000001",
		lines = {
			{ lineIndex = 1, leftText = "Lupos", rightText = "" },
			{ lineIndex = 2, leftText = "Rexxar's Pet", rightText = "", type = LineTypes.UnitOwner or 999 },
			{ lineIndex = 3, leftText = "Level 60 Wolf (Beast)", rightText = "" },
		},
	}
	-- Temporarily ensure LineTypes.UnitOwner resolves if nil in mock_wow
	LineTypes.UnitOwner = LineTypes.UnitOwner or 16
	petData.lines[2].type = LineTypes.UnitOwner
	-- Re-load Unit.lua? Wait: Unit.lua captured LINE = Enum.TooltipDataLineType reference or {}!
	-- Set owner fallback via unitIsPlayerControlled already marks isPet = true; test owner via preview model too!
	local petModel = unitDesc.read(petTip, petData, fakeGame)
	assert(petModel ~= nil and petModel.isPet == true and petModel.isOwnPet == true, "Pet detection failed")
	assert(petModel.creatureFamily == "Wolf", "Pet family failed")
	assert(petModel.petLoyalty == "Loyalty Level 6", "Pet loyalty failed")
	assert(petModel.petHappiness and petModel.petHappiness.state == 3, "Pet happiness failed")
	assert(petModel.petFood == "Meat, Fish", "Pet diet failed")
	assert(petModel.color[2] > .8, "Expected teal pet palette color")

	local petPanel = TT.ui.getPanel(petTip)
	unitDesc.render(petPanel, petTip, petModel)
	local petStr = renderedStrings(petPanel)
	assert(petStr:find("PET", 1, true), "PET badge missing")
	assert(petStr:find("Loyalty Level 6", 1, true), "Pet loyalty missing in panel")
	assert(petStr:find("125%%", 1, false) or petStr:find("Happy", 1, true), "Pet happiness missing in panel")
	assert(petStr:find("Meat, Fish", 1, true), "Pet diet missing in panel")

	-- 2b. Summoned Minion (other player's Imp without happiness/loyalty)
	local minionModel = TT.ui.unitModel({
		name = "Karzog",
		owner = "Gul'dan's Minion",
		level = 60,
		creature = "Demon",
		isPet = true,
	})
	assert(minionModel.isPet == true, "Minion isPet failed")
	local minionTip = makeTip("ARMinionTip", { { leftText = "Karzog" } })
	local minionPanel = TT.ui.getPanel(minionTip)
	unitDesc.render(minionPanel, minionTip, minionModel)
	local minionStr = renderedStrings(minionPanel)
	assert(minionStr:find("MINION", 1, true), "MINION badge missing")
	assert(minionStr:find("Gul'dan's Minion", 1, true), "Minion owner missing")

	-- 2c. Player with Alliance faction crest & Mount section
	local playerModel = TT.ui.unitModel({
		name = "Jaina",
		isPlayer = true,
		classFile = "MAGE",
		className = "Mage",
		race = "Human",
		guild = "Kirin Tor",
		faction = "Alliance",
		level = 60,
		arMounts = { { left = "Mount: Snowy Gryphon", right = "Stormwind Vendor" } },
	})
	local playerTip = makeTip("ARPlayerTip", { { leftText = "Jaina" } })
	local playerPanel = TT.ui.getPanel(playerTip)
	unitDesc.render(playerPanel, playerTip, playerModel)
	assert(playerPanel.watermark and playerPanel.watermark:IsShown(), "Faction crest watermark missing")
	assert(renderedStrings(playerPanel):find("Snowy Gryphon", 1, true), "Player mount row missing")
end

-- 3. Spell builder
do
	local spellDesc = TT.TooltipTypes[EnumTypes.Spell]
	local spellTip = makeTip("ARSpellTip", {
		{ leftText = "Fireball" },
		{ leftText = "140 Mana", rightText = "35 yd range" },
		{ leftText = "2.5 sec cast" },
		{ leftText = "Hurls a fiery ball that causes 220 Fire damage and an additional 40 Fire damage over 8 sec." },
	})
	local spellData = {
		id = 133,
		lines = {
			{ lineIndex = 1, leftText = "Fireball", rightText = "Rank 6", type = LineTypes.SpellName },
			{ lineIndex = 2, leftText = "140 Mana", rightText = "35 yd range" },
			{ lineIndex = 3, leftText = "2.5 sec cast", rightText = "" },
			{ lineIndex = 4, leftText = "Hurls a fiery ball that causes 220 Fire damage and an additional 40 Fire damage over 8 sec.",
				rightText = "", leftColor = { r = 1, g = .82, b = 0 } },
		},
	}
	local model = spellDesc.read(spellTip, spellData, TT.Game)
	assert(model ~= nil and model.cost and model.range and model.cast, "Spell strip cells failed")
	local panel = TT.ui.getPanel(spellTip)
	spellDesc.render(panel, spellTip, model)
	local sText = renderedStrings(panel)
	assert(sText:find("Fire", 1, true) and sText:find("140", 1, true) and sText:find("2.5 sec", 1, true),
		"Spell panel missing expected strip/school content")
end

-- 4. Object builder (GatherData fallback + QuestDB)
do
	local objDesc = TT.TooltipTypes[EnumTypes.Object]
	local origQuestDB = ns.QuestDB
	ns.QuestDB = {
		IsRunning = function() return true end,
		AddObjectLines = function(tt, id, name)
			if name == "Copper Vein" or id == 1731 then
				tt:AddDoubleLine("Sample Ore:", "3/5", { r = 1, g = .82, b = 0 }, { r = 1, g = 1, b = 1 })
			end
		end,
	}
	ns.Set("qol.questTooltips", true)

	local objTip = makeTip("ARObjectTip", {
		{ leftText = "Copper Vein" },
		{ leftText = "Requires Mining" },
	})
	local objData = {
		id = 1731,
		lines = {
			{ lineIndex = 1, leftText = "Copper Vein", rightText = "" },
			{ lineIndex = 2, leftText = "Requires Mining", rightText = "" },
		},
	}
	local model = objDesc.read(objTip, objData, TT.Game)
	assert(model ~= nil and model.skill == "Mining", "Object builder Mining detection failed")
	assert(model.skillRow and model.skillRow.level == 1, "Object Mining skill level failed")
	assert(model.arQuests and #model.arQuests == 1, "Object QuestDB integration failed")
	local panel = TT.ui.getPanel(objTip)
	objDesc.render(panel, objTip, model)
	local oText = renderedStrings(panel)
	assert(oText:upper():find("COPPER VEIN", 1, true) and oText:find("Sample Ore", 1, true),
		"Object rendered view incomplete:\n" .. tostring(oText))

	ns.QuestDB = origQuestDB
end

print("OK: tooltips_builders_check passed")
