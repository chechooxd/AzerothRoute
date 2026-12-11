-- AzerothRoute Pretty Tooltips — persistent settings, per-type/per-part cascade, and modifier keys.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, ns = ...
local TT = ns.TT
local colors = TT.Palette.roles
local TYPE_KEYS, LEGACY_KEYS = {}, {}

local DEFAULTS = {
	enabled = true,
	iconRight = false,
	layout = "pretty",
	fadeTooltips = false,
	hideDelay = 1,
	fadeDuration = 1,
	itemPanels = true,
	liteWording = true,
	objectPanels = true,
	plainObjects = true,
	unitPanels = true,
	auraPanels = true,
	imbuePanels = true,
	questPanels = true,
	macroPanels = true,
	petPanels = true,
	minimapPanels = true,
	taxiPanels = true,
	mailPanels = true,
	iconMail = true,
	iconItems = true,
	iconSpells = true,
	iconObjects = true,
	iconUnits = true,
	iconAuras = true,
	iconQuests = false,
	iconMacros = true,
	cursorObjects = true,
	cursorDisableInCombat = true,
	hideInCombat = false,
	cursorOffsetX = 0,
	cursorOffsetY = 0,
	statColors = true,
	armorColors = false,
	itemRarity = false,
	durabilityStyle = "bar", -- "bar" | "text" | "icon"
	durabilityAsIcon = false,
	qualityTint = true,
	statMarkers = true,
	swapDamage = false,
	itemLevelBadge = true,
	unitLevelBadge = true,
	unitRealm = true,
	unitGuildRank = false,
	separators = true,
	spellPanels = true,
	disenchant = true,
	gatheringLoot = true,
	sellPrice = true,
	sellPriceEach = true,
	spellPower = true,
	spellRates = true,
	unitHealthBar = true,
	showIDs = true,
	detailsKey = "SHIFT",
	dialogueBackdrop = true,
	questParchment = false,
	backdropStyle = "azeroth", -- "azeroth" | "automatic" | "native" | "flat" | "dialogue"
	editorStyle = "native",
	originalKey = "ALT",
	bodyFont = nil,
	titleFont = nil,
	titleOutline = "NONE",
	bodyOutline = "NONE",
	fontScale = 1,
	tooltipScale = 1,
	padding = 19,
	minWidth = 260,
	rowSpacing = 1,
	sectionSpacing = 1,
	headerTopAlpha = nil,
	headerBottomAlpha = nil,
	backdropAlpha = .9,
	glowAlpha = 1,
	restyle = true,
	-- First-class AzerothRoute integrations
	arAuctionSection = true,
	arGearSection = true,
	arSourcesSection = true,
	arQuestsSection = true,
	arPetSection = true,
}

if ns.RegisterDefaults then
	ns.RegisterDefaults("tooltips", DEFAULTS)
end

local function copyTable(t)
	if type(t) ~= "table" then return t end
	local out = {}
	for k, v in pairs(t) do
		out[k] = type(v) == "table" and copyTable(v) or v
	end
	return out
end

local function settingsTable()
	if ns.DB then
		local db = ns.DB()
		if type(db.settings) == "table" and type(db.settings.tooltips) == "table" then
			return db.settings.tooltips
		end
	end
	return nil
end

local function ensureSettingsTable()
	if ns.DB then
		local db = ns.DB()
		db.settings = type(db.settings) == "table" and db.settings or {}
		db.settings.tooltips = type(db.settings.tooltips) == "table" and db.settings.tooltips or {}
		return db.settings.tooltips
	end
	return {}
end

TT.settingsVersion = 0
local function changed()
	TT.settingsVersion = TT.settingsVersion + 1
end

if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if path == "" or path == "tooltips" or (type(path) == "string" and (path:match("^tooltips%.") or path:match("^ui%."))) then
			changed()
		end
	end)
end

function TT.tooltipSetting(tooltipType, key)
	local db = settingsTable()
	if type(db) ~= "table" then return nil end
	local types = db.byType
	local own = type(types) == "table" and types[tooltipType]
	if type(own) == "table" and own[key] ~= nil then return own[key] end
	local legacy = TYPE_KEYS[tooltipType] and TYPE_KEYS[tooltipType][key]
	if legacy and db[legacy] ~= nil then return db[legacy] end
	return nil
end

function TT.option(key, tooltipType)
	local legacy = LEGACY_KEYS[key]
	if legacy then return TT.option(legacy.key, legacy.tooltipType) end
	if tooltipType then
		local own = TT.tooltipSetting(tooltipType, key)
		if own ~= nil then return own end
	end
	local db = settingsTable()
	if type(db) == "table" and db[key] ~= nil then return db[key] end
	if tooltipType and DEFAULTS[key] == nil then
		local oldKey = TYPE_KEYS[tooltipType] and TYPE_KEYS[tooltipType][key]
		if oldKey and DEFAULTS[oldKey] ~= nil then return DEFAULTS[oldKey] end
		if key == "followCursor" then return false end
	end
	return DEFAULTS[key]
end

function TT.optionChanged(key)
	local legacy = LEGACY_KEYS[key]
	if legacy then return TT.tooltipSetting(legacy.tooltipType, legacy.key) ~= nil end
	local db = settingsTable()
	if type(db) ~= "table" or db[key] == nil then return false end
	if db[key] == false and DEFAULTS[key] == nil then return false end
	return db[key] ~= DEFAULTS[key]
end

function TT.fadeTiming()
	local function seconds(key)
		local value = TT.util.number(TT.option(key))
		if not value or value ~= value then return 1 end
		return math.max(0, math.min(5, value))
	end
	return seconds("hideDelay"), seconds("fadeDuration")
end

function TT.cursorOffset()
	local function pixels(key)
		local value = TT.util.number(TT.option(key))
		if not value or value ~= value then return 0 end
		return math.max(-100, math.min(100, math.floor(value + .5)))
	end
	return pixels("cursorOffsetX"), pixels("cursorOffsetY")
end

function TT.spacing(key, tooltipType)
	local scale = TT.util.number(TT.option(key, tooltipType))
	if not scale or scale ~= scale then return 1 end
	return math.max(.5, math.min(1.5, scale))
end

function TT.tooltipScale(tooltipType)
	local scale = TT.util.number(TT.option("tooltipScale", tooltipType))
	if not scale or scale ~= scale then return 1 end
	return math.max(.5, math.min(1.5, scale))
end

function TT.restyles(option)
	if not TT.option("enabled") then return false end
	return not TT.suspended and TT.option("layout") ~= "blizzard" and TT.option(option) and true or false
end

function TT.editorStyle()
	if TT.option("editorStyle") == "flat" then
		return "flat"
	end
	return "native"
end

function TT.savedOption(key)
	local db = settingsTable()
	if type(db) == "table" then return db[key] end
	return nil
end

local function setOption(key, value)
	local legacy = LEGACY_KEYS[key]
	local db = ensureSettingsTable()
	if legacy then
		local types = type(db.byType) == "table" and db.byType or {}
		local own = type(types[legacy.tooltipType]) == "table" and types[legacy.tooltipType] or nil
		if own and own[legacy.key] ~= nil then
			own = copyTable(own)
			own[legacy.key] = nil
			if ns.Set then
				ns.Set("tooltips.byType." .. legacy.tooltipType, next(own) and own or nil)
			else
				types[legacy.tooltipType] = next(own) and own or nil
			end
		end
	end
	if ns.Set then
		ns.Set("tooltips." .. key, value)
	else
		if value == DEFAULTS[key] then value = nil end
		db[key] = value
		changed()
	end
end
TT.setOption = setOption

function TT.setTooltipSetting(tooltipType, key, value)
	local db = ensureSettingsTable()
	local types = type(db.byType) == "table" and db.byType or {}
	local own = type(types[tooltipType]) == "table" and copyTable(types[tooltipType]) or {}
	own[key] = type(value) == "table" and copyTable(value) or value
	local stored = next(own) and own or nil
	local legacy = TYPE_KEYS[tooltipType] and TYPE_KEYS[tooltipType][key]
	if ns.Set then
		if legacy then ns.Set("tooltips." .. legacy, nil) end
		ns.Set("tooltips.byType." .. tooltipType, stored)
	else
		types[tooltipType] = stored
		db.byType = next(types) and types or nil
		if legacy then db[legacy] = nil end
		changed()
	end
end

function TT.migrateOptions()
	local db = settingsTable()
	if type(db) ~= "table" then return end
	if db.durabilityAsIcon == true and db.durabilityStyle == nil then
		db.durabilityStyle = "icon"
	end
	local function splitOutline(own)
		if own.outline == nil then return end
		if own.titleOutline == nil then own.titleOutline = own.outline end
		if own.bodyOutline == nil then own.bodyOutline = own.outline end
		own.outline = nil
	end
	splitOutline(db)
	for _, own in pairs(type(db.byType) == "table" and db.byType or {}) do
		if type(own) == "table" then splitOutline(own) end
	end
end

function TT.resetOptions()
	if ns.Set then
		ns.Set("tooltips", nil)
	elseif ns.DB then
		local db = ns.DB()
		if type(db.settings) == "table" then db.settings.tooltips = nil end
	end
	changed()
end

TT.ELEMENTS = {
	{ key = "mailTitle", label = "Mail Title", size = 16, title = true, color = colors.title, tooltipType = "mail" },
	{ key = "mailPrices", label = "Attachments and Prices", size = 12, color = colors.detail, tooltipType = "mail" },
	{ key = "title", label = "Item Name", size = 19, title = true, color = { 1, 1, 1 },
		note = "Quality color unless set." },
	{ key = "subtitle", label = "Type and Slot", size = 13, color = { .9, .9, .9 },
		note = "Half the quality color, red for a type you cannot use." },
	{ key = "header", label = "Binding and Level", size = 12, color = { .78, .72, .63 },
		note = "The required level is red while you are below it." },
	{ key = "dps", label = "Damage per Second", size = 18, color = { .90, .93, .95 } },
	{ key = "damage", label = "Damage and Speed", size = 12, color = { .62, .65, .70 } },
	{ key = "armor", label = "Armor", size = 16, color = { .90, .93, .95 } },
	{ key = "stats", label = "Stats", size = 13, color = { .90, .85, .74 },
		note = "Colored by category unless set." },
	{ key = "equipEffects", label = "Equip Effects", size = 13, color = { .48, .88, .48 },
		note = "On-hit numbers use the spell tooltip's school colors unless set." },
	{ key = "enchants", label = "Enchants", size = 13, color = { .30, .90, .30 } },
	{ key = "effects", label = "Use and Other Effects", size = 13, color = { .48, .88, .48 } },
	{ key = "flavor", label = "Flavor Text", size = 12, color = colors.flavor },
	{ key = "setName", label = "Set Name and Count", size = 15, title = true,
		color = { 1, .76, .18 } },
	{ key = "setItems", label = "Set Pieces", size = 12, color = { .94, .89, .77 },
		note = "Owned pieces bright, missing ones grey, unless set." },
	{ key = "setBonuses", label = "Set Bonuses", size = 12, color = { .48, .88, .48 },
		note = "Active bonuses green, inactive ones grey, unless set." },
	{ key = "extras", label = "Other Addons' Rows", size = 11, color = colors.extras,
		tooltipType = "shared" },
	{ key = "footer", label = "Footer", size = 11, color = colors.detail,
		note = "Durability, crafter, requirements, and sell price." },
	{ key = "badge", label = "Item Level Badge", size = 10, color = { .9, .9, .9 } },
	{ key = "createdName", label = "Crafted Item's Name", size = 14, title = true, color = { 1, 1, 1 },
		note = "On recipes; quality color unless set." },
	{ key = "reagents", label = "Reagents", size = 12, color = { .90, .85, .74 },
		note = "On recipes; the count you carry red while short, unless set." },
	{ key = "caption", label = "Section Captions", size = 9, color = colors.caption, caps = true,
		note = "Creates and Reagents on recipes." },
	{ key = "disenchant", label = "Disenchant Results", size = 11, color = colors.detail, needs = "disenchant",
		note = "The Enchanting needed red while yours is too low, grey without Enchanting, unless set." },
	{ key = "arAuction", label = "Auction House", size = 11, color = { .90, .85, .74 },
		note = "AzerothRoute Auction Scan prices, 15d trend, status, and history." },
	{ key = "arGear", label = "Gear & Progression", size = 11, color = colors.detail,
		note = "AzerothRoute Gear upgrade %, off-spec, sources, and quest lines." },
	{ key = "spellTitle", label = "Spell Name", size = 17, title = true,
		color = colors.title, tooltipType = "spell" },
	{ key = "spellBadges", label = "School and Rank Badges", size = 12, color = { .9, .9, .9 },
		tooltipType = "spell", note = "Colored by school unless set." },
	{ key = "spellValues", label = "Cost, Cast, Cooldown, Range", size = 13,
		color = { .96, .92, .84 }, tooltipType = "spell",
		note = "The cost takes its resource color unless set." },
	{ key = "spellCaptions", label = "Strip Captions", size = 9, color = colors.caption,
		tooltipType = "spell" },
	{ key = "spellDetails", label = "Requirements and Details", size = 11,
		color = colors.detail, tooltipType = "spell",
		note = "Unmet requirements red, time remaining orange, unless set." },
	{ key = "spellText", label = "Description", size = 12, color = colors.description,
		tooltipType = "spell", note = "Numbers in the school color unless set." },
	{ key = "objectTitle", label = "Object Name", size = 17, title = true,
		color = colors.title, tooltipType = "object" },
	{ key = "objectKind", label = "Kind of Object", size = 12, color = { .9, .9, .9 },
		tooltipType = "object", note = "Tinted by the skill it needs, unless set." },
	{ key = "objectDetails", label = "Skill and Requirements", size = 12,
		color = colors.detail, tooltipType = "object",
		note = "The skill in its skill-up color, unmet requirements red, unless set." },
	{ key = "objectQuests", label = "Quest Lines", size = 12, color = colors.objective,
		tooltipType = "object", note = "Quest names yellow, finished objectives green, unless set." },
	{ key = "objectLoot", label = "Contents", size = 11, color = colors.detail, tooltipType = "object", needs = "nodeLoot",
		note = "A herb or ore node's yield over its taps, then what else it may hold and the chance each tap. "
			.. "Turned off by Gathering contents in the options." },
	{ key = "objectPrices", label = "Prices", size = 11, color = { .88, .78, .60 },
		tooltipType = "object", note = "The yielded item's sell price, and its auction price." },
	{ key = "unitName", label = "Name", size = 17, title = true, color = { 1, 1, 1 },
		tooltipType = "unit", note = "Class color for players, reaction color for NPCs, pet teal for companions, unless set." },
	{ key = "unitGuild", label = "Guild or Role", size = 12, color = { .9, .9, .9 }, tooltipType = "unit" },
	{ key = "unitRealm", label = "Guild Realm", size = 11, color = colors.detail, tooltipType = "unit",
		note = "Beside the guild, for a guild from another realm. Turned off by Guild realm in the options." },
	{ key = "unitInfo", label = "Level, Race, and Class", size = 12, color = colors.detail,
		tooltipType = "unit", note = "The level in its difficulty color, unless set." },
	{ key = "petInfo", label = "Pet & Minion Info", size = 12, color = { .78, .92, .88 },
		tooltipType = "unit", note = "Pet family, loyalty, happiness, diet, and owner details." },
	{ key = "unitBadges", label = "Badges", size = 12, color = { .9, .9, .9 }, tooltipType = "unit",
		note = "Elite, rare, pet, faction, PvP, AFK, dead, and Skinnable in its skill-up color." },
	{ key = "unitSkinning", label = "Skinning", size = 11, color = colors.detail, tooltipType = "unit", needs = "skinningLoot",
		note = "On a dead creature that can be skinned: the Skinning it needs, in its skill-up color, and what "
			.. "it may give. Turned off by Gathering contents in the options." },
	{ key = "unitDetails", label = "Target and Owner", size = 11, color = colors.detail,
		tooltipType = "unit" },
	{ key = "unitQuests", label = "Quest Lines", size = 12, color = colors.objective,
		tooltipType = "unit", note = "Quest names yellow, finished objectives green, unless set." },
	{ key = "auraName", label = "Name", size = 15, title = true, color = colors.title,
		tooltipType = "aura" },
	{ key = "auraBadges", label = "Badges", size = 12, color = { .9, .9, .9 }, tooltipType = "aura",
		note = "Buff or debuff, dispel type in the game's colors, and stacks." },
	{ key = "auraText", label = "Description", size = 12, color = colors.description,
		tooltipType = "aura", note = "Numbers in the aura's color unless set." },
	{ key = "auraTime", label = "Time and Caster", size = 11, color = { .88, .78, .60 },
		tooltipType = "aura" },
	{ key = "questTitle", label = "Quest Name", size = 16, title = true, color = colors.title,
		tooltipType = "quest" },
	{ key = "questInfo", label = "Dungeon", size = 12, color = colors.detail, tooltipType = "quest" },
	{ key = "questBadges", label = "Badges", size = 12, color = { .9, .9, .9 }, tooltipType = "quest",
		note = "The level in its difficulty color, tags, and where the quest stands." },
	{ key = "questText", label = "Description", size = 12, color = colors.flavor, tooltipType = "quest" },
	{ key = "questCaption", label = "Section Caption", size = 9, color = colors.caption,
		tooltipType = "quest", caps = true },
	{ key = "questObjectives", label = "Objectives", size = 12, color = colors.objective,
		tooltipType = "quest", note = "Finished objectives green unless set." },
	{ key = "macroName", label = "Name", size = 15, title = true, color = colors.title,
		tooltipType = "macro" },
	{ key = "macroBadges", label = "Badges", size = 12, color = { .9, .9, .9 }, tooltipType = "macro" },
	{ key = "macroText", label = "Macro Lines", size = 12, color = colors.detail, tooltipType = "macro",
		note = "Commands yellow, conditions grey, unless set." },
}

TT.TOOLTIP_TYPES = {
	{ label = "Items", editor = "item", restyle = "itemPanels", cursor = "cursorItems", types = { "Item" } },
	{ label = "Spells", editor = "spell", restyle = "spellPanels", cursor = "cursorSpells", types = { "Spell" } },
	{ label = "Players, Pets, and NPCs", editor = "unit", restyle = "unitPanels", cursor = "cursorUnits",
		types = { "Unit", "Corpse" } },
	{ label = "Buffs and Debuffs", editor = "aura", restyle = "auraPanels", cursor = "cursorAuras",
		types = { "UnitAura" } },
	{ label = "Weapon Imbues", restyle = "imbuePanels", types = {} },
	{ label = "Herbs, Ore, Chests, and Other Objects", editor = "object", restyle = "objectPanels",
		cursor = "cursorObjects", types = { "Object" } },
	{ label = "Flight Paths", restyle = "taxiPanels", types = {} },
	{ label = "Mail", editor = "mail", restyle = "mailPanels", types = {} },
	{ label = "Quests", editor = "quest", restyle = "questPanels", cursor = "cursorQuests", types = { "Quest", "QuestPartyProgress" } },
	{ label = "Macros", editor = "macro", restyle = "macroPanels", cursor = "cursorMacros", types = { "Macro" } },
	{ label = "Currencies", cursor = "cursorCurrencies", types = { "Currency" } },
	{ label = "Dungeon and Raid Lockouts", cursor = "cursorLockouts", types = { "InstanceLock" } },
	{ label = "Pet Abilities", restyle = "petPanels", cursor = "cursorPetActions", types = { "PetAction" } },
	{ label = "Minimap", restyle = "minimapPanels", cursor = "cursorMinimap", types = { "MinimapMouseover" } },
	{ label = "Mounts, Toys, and Pets", cursor = "cursorCollections",
		types = { "Mount", "Toy", "CompanionPet", "BattlePet" } },
	{ label = "Achievements", cursor = "cursorAchievements", types = { "Achievement" } },
	{ label = "Totems", cursor = "cursorTotems", types = { "Totem" } },
	{ label = "Flyout Buttons", cursor = "cursorFlyouts", types = { "Flyout" } },
}

for _, extra in ipairs(TT.contributions("settings")) do
	for key, value in pairs(extra.defaults or {}) do DEFAULTS[key] = value end
	for _, element in ipairs(extra.elements or {}) do
		TT.util.insertAfter(TT.ELEMENTS, element.after, element, "style part")
	end
end

local ELEMENT_BY_KEY = {}
for _, element in ipairs(TT.ELEMENTS) do ELEMENT_BY_KEY[element.key] = element end
TT.ELEMENT_BY_KEY = ELEMENT_BY_KEY

local BUNDLED_FONTS = {
	{ "Fira Sans", "Interface\\AddOns\\AzerothRoute\\Media\\Fonts\\FiraSans-Regular.ttf" },
	{ "Fira Sans Medium", "Interface\\AddOns\\AzerothRoute\\Media\\Fonts\\FiraSans-Medium.ttf" },
	{ "Fira Sans SemiBold", "Interface\\AddOns\\AzerothRoute\\Media\\Fonts\\FiraSans-SemiBold.ttf" },
	{ "Inter", "Interface\\AddOns\\AzerothRoute\\Media\\Fonts\\Inter-Regular.ttf" },
	{ "Inter SemiBold", "Interface\\AddOns\\AzerothRoute\\Media\\Fonts\\Inter-SemiBold.ttf" },
	{ "Open Sans", "Interface\\AddOns\\AzerothRoute\\Media\\Fonts\\OpenSans-Regular.ttf" },
	{ "Open Sans Bold", "Interface\\AddOns\\AzerothRoute\\Media\\Fonts\\OpenSans-Bold.ttf" },
}

local GAME_FONTS = {
	{ "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
	{ "Arial Narrow", "Fonts\\ARIALN.TTF" },
	{ "Morpheus", "Fonts\\MORPHEUS.TTF" },
	{ "Skurri", "Fonts\\SKURRI.TTF" },
}
local curLoc = GetLocale and GetLocale() or "enUS"
if curLoc == "ruRU" then
	GAME_FONTS = {
		{ "Friz Quadrata", "Fonts\\FRIZQT___CYR.TTF" },
		{ "Arial Narrow", "Fonts\\ARIALN.TTF" },
		{ "Morpheus", "Fonts\\MORPHEUS_CYR.TTF" },
		{ "Skurri", "Fonts\\SKURRI_CYR.TTF" },
	}
elseif curLoc == "koKR" then
	GAME_FONTS = {
		{ "기본 글꼴", "Fonts\\2002.TTF" },
		{ "굵은 글꼴", "Fonts\\2002B.TTF" },
		{ "퀘스트 글꼴", "Fonts\\K_Pagetext.TTF" },
	}
elseif curLoc == "zhCN" then
	GAME_FONTS = {
		{ "默认", "Fonts\\ARKai_T.ttf" },
		{ "聊天", "Fonts\\ARHei.ttf" },
		{ "伤害数字", "Fonts\\ARKai_C.ttf" },
	}
elseif curLoc == "zhTW" then
	GAME_FONTS = {
		{ "預設", "Fonts\\bLEI00D.ttf" },
		{ "提示訊息", "Fonts\\bHEI00M.ttf" },
		{ "聊天", "Fonts\\bHEI01B.ttf" },
		{ "傷害數字", "Fonts\\bKAI00M.ttf" },
	}
end

if curLoc ~= "koKR" and curLoc ~= "zhCN" and curLoc ~= "zhTW" and curLoc ~= "ruRU" then
	for _, f in ipairs(BUNDLED_FONTS) do
		GAME_FONTS[#GAME_FONTS + 1] = f
	end
end

local function sharedMedia()
	return LibStub and LibStub:GetLibrary("LibSharedMedia-3.0", true)
end

function TT.fontNames()
	local names, seen = {}, {}
	local media = sharedMedia()
	if media then
		for _, name in ipairs(media:List("font")) do
			if not seen[name] then seen[name] = true; names[#names + 1] = name end
		end
	end
	for _, font in ipairs(GAME_FONTS) do
		if not seen[font[1]] then seen[font[1]] = true; names[#names + 1] = font[1] end
	end
	return names
end

function TT.fontPath(name)
	if type(name) ~= "string" then return end
	local media = sharedMedia()
	if media and media:IsValid("font", name) then return media:Fetch("font", name, true) end
	for _, font in ipairs(GAME_FONTS) do
		if font[1] == name then return font[2] end
	end
end

function TT.elementSetting(key, field)
	local db = settingsTable()
	local styles = db and db.styles
	local saved = styles and styles[key]
	if type(saved) ~= "table" then return nil end
	return saved[field]
end

function TT.setElementSetting(key, field, value)
	local db = ensureSettingsTable()
	local styles = type(db.styles) == "table" and copyTable(db.styles) or {}
	local saved = type(styles[key]) == "table" and copyTable(styles[key]) or {}
	saved[field] = type(value) == "table" and copyTable(value) or value
	styles[key] = next(saved) and saved or nil
	local stored = next(styles) and styles or nil
	if ns.Set then
		ns.Set("tooltips.styles", stored)
	else
		db.styles = stored
		changed()
	end
end

function TT.resetElement(key)
	local db = settingsTable()
	local styles = db and db.styles
	if type(styles) ~= "table" or styles[key] == nil then return end
	local nextStyles = copyTable(styles)
	nextStyles[key] = nil
	local stored = next(nextStyles) and nextStyles or nil
	if ns.Set then
		ns.Set("tooltips.styles", stored)
	else
		db.styles = stored
		changed()
	end
end

TT.BACKDROP_ALPHA = .9
TT.TYPE_SUFFIX = { item = "Items", spell = "Spells", object = "Objects", unit = "Units", aura = "Auras", quest = "Quests",
	macro = "Macros", mail = "Mail" }

local function legacyKey(tooltipType, key, oldKey)
	TYPE_KEYS[tooltipType] = TYPE_KEYS[tooltipType] or {}
	TYPE_KEYS[tooltipType][key] = oldKey
	LEGACY_KEYS[oldKey] = { tooltipType = tooltipType, key = key }
end
for tooltipType, suffix in pairs(TT.TYPE_SUFFIX) do
	for _, key in ipairs({ "icon", "headerTopAlpha", "headerBottomAlpha", "backdropAlpha", "glowAlpha" }) do
		legacyKey(tooltipType, key, key .. suffix)
	end
end
for _, kind in ipairs(TT.TOOLTIP_TYPES) do
	local tooltipType = kind.editor or kind.restyle or kind.cursor
	if kind.restyle then legacyKey(tooltipType, "restyle", kind.restyle) end
	if kind.cursor then legacyKey(tooltipType, "followCursor", kind.cursor) end
end

function TT.headerAlpha(tooltipType, edge)
	return TT.option("header" .. edge .. "Alpha", tooltipType)
end

TT.TOOLTIP_STYLE_KEYS = { "tooltipScale", "fontScale", "bodyFont", "titleFont", "titleSize", "bodySize",
	"titleOutline", "bodyOutline", "titleColor", "bodyColor", "titleCaps", "bodyCaps", "padding", "minWidth",
	"rowSpacing", "sectionSpacing", "backdropStyle", "backdropAlpha", "glowAlpha", "headerTopAlpha", "headerBottomAlpha",
	"icon", "iconRight", "qualityTint", "separators" }

function TT.resetTooltipStyles(tooltipType)
	local fn = function()
		for _, key in ipairs(TT.TOOLTIP_STYLE_KEYS) do TT.setTooltipSetting(tooltipType, key, nil) end
	end
	if ns.Batch then ns.Batch(fn) else fn() end
end

function TT.resetStyles()
	local db = settingsTable()
	if type(db) ~= "table" then return end
	local fn = function()
		if ns.Set then
			ns.Set("tooltips.styles", nil)
		else
			db.styles = nil
		end
		for _, key in ipairs(TT.TOOLTIP_STYLE_KEYS) do
			if key:match("^title") or key:match("^body") or key:find("Alpha", 1, true) then
				setOption(key, nil)
			end
		end
		local snapshot = {}
		for key in pairs(db) do
			if type(key) == "string" and (key:match("^statColor%u") or key:match("^schoolColor%u")
				or key:match("^classColor%u") or key:match("^armorColor%u")) then
				snapshot[#snapshot + 1] = key
			end
		end
		for _, key in ipairs(snapshot) do setOption(key, nil) end
		for _, suffix in pairs(TT.TYPE_SUFFIX) do
			setOption("headerTopAlpha" .. suffix, nil)
			setOption("headerBottomAlpha" .. suffix, nil)
			setOption("backdropAlpha" .. suffix, nil)
			setOption("glowAlpha" .. suffix, nil)
		end
		if type(db.byType) == "table" then
			local typeNames = {}
			for tname in pairs(db.byType) do typeNames[#typeNames + 1] = tname end
			for _, tname in ipairs(typeNames) do
				local own = db.byType[tname]
				if type(own) == "table" then
					for _, key in ipairs(TT.TOOLTIP_STYLE_KEYS) do
						if (key:match("^title") or key:match("^body") or key:find("Alpha", 1, true)) and own[key] ~= nil then
							TT.setTooltipSetting(tname, key, nil)
						end
					end
				end
			end
		end
	end
	if ns.Batch then ns.Batch(fn) else fn() end
	changed()
end

function TT.elementValue(key, field, tooltipType, inherited)
	local element = ELEMENT_BY_KEY[key]
	tooltipType = tooltipType or (element.tooltipType or "item")
	local own
	if not inherited then own = TT.elementSetting(key, field) end
	if own ~= nil then return own end
	local role = element.title and "title" or "body"
	local property = role .. field:sub(1, 1):upper() .. field:sub(2)
	if field == "font" then property = role == "title" and "titleFont" or "bodyFont" end
	local value = TT.tooltipSetting(tooltipType, property)
	if value == nil then value = TT.option(property) end
	if value ~= nil and value ~= "automatic" then return value end
	if value == "automatic" and (field == "font" or field == "color") then return value end
	if field == "size" then return element.size end
	if field == "caps" then return element.caps or element.title == true end
	return nil
end

function TT.style(key, tooltipType)
	local element = ELEMENT_BY_KEY[key]
	tooltipType = tooltipType or (element.tooltipType or "item")
	local outline = TT.elementValue(key, "outline", tooltipType)
	local color = TT.elementValue(key, "color", tooltipType)
	if type(color) ~= "table" then color = nil end
	return {
		key = key,
		title = element.title,
		size = (tonumber(TT.elementValue(key, "size", tooltipType)) or element.size) * TT.option("fontScale", tooltipType),
		font = TT.fontPath(TT.elementValue(key, "font", tooltipType)),
		flags = (outline == "OUTLINE" or outline == "THICKOUTLINE") and outline or "",
		color = color and { color[1], color[2], color[3] },
		caps = TT.elementValue(key, "caps", tooltipType),
	}
end

local MODIFIERS = {
	SHIFT = { down = function() return IsShiftKeyDown and IsShiftKeyDown() end, keys = { LSHIFT = true, RSHIFT = true } },
	CTRL = { down = function() return IsControlKeyDown and IsControlKeyDown() end, keys = { LCTRL = true, RCTRL = true } },
	ALT = { down = function() return IsAltKeyDown and IsAltKeyDown() end, keys = { LALT = true, RALT = true } },
}

local function keyDown(name)
	local modifier = MODIFIERS[name]
	return modifier ~= nil and modifier.down() and true or false
end

local function isKey(name, key)
	local modifier = MODIFIERS[name]
	return modifier ~= nil and modifier.keys[key] == true
end

function TT.originalKeyDown() return keyDown(TT.option("originalKey")) end
function TT.isOriginalKey(key) return isKey(TT.option("originalKey"), key) end

function TT.detailsKeyDown()
	local name = TT.option("detailsKey")
	return not MODIFIERS[name] or keyDown(name)
end
function TT.isDetailsKey(key) return isKey(TT.option("detailsKey"), key) end

function TT.showsDetail(key, panel)
	if not TT.option(key) then return false end
	if panel and (panel.isPreview or panel.allDetails) then return true end
	return TT.detailsKeyDown()
end
