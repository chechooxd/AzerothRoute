-- Interactive preview sample models and live ID lookup for Tooltip Studio.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local ns = AzerothRoute
local TT = ns and ns.TT
if not (TT and TT.ui and TT.Game) then return end

local ui = TT.ui
local game = TT.Game
-- The addon's words first, then the tooltips' own table (the names of their rows).
local L = setmetatable({}, { __index = function(_, k)
	local own = ns.L and ns.L[k]
	if own and own ~= k then return own end
	return (TT.L and TT.L[k]) or k
end })
local dt = (Enum and Enum.TooltipDataType) or {}

local Samples = { L = L }
ns.UI = ns.UI or {}
ns.UI.TooltipSamples = Samples
TT.Samples = Samples

local function moneyText(copper)
	return ui.formatMoney and ui.formatMoney(copper) or tostring(copper)
end

local function makeAuctionGearItem()
	return ui.itemModel({
		id = 19019,
		link = "|cffff8000|Hitem:19019:0:0:0:0:0:0:0:60|h[Thunderfury, Blessed Blade of the Windseeker]|h|r",
		name = "Thunderfury, Blessed Blade of the Windseeker",
		icon = "Interface\\Icons\\INV_Sword_39",
		quality = 4,
		level = 80,
		equippable = true,
		slot = "One-Hand",
		subType = "Sword",
		header = { { left = L["Soulbound"] or "Soulbound", right = "" } },
		weaponDps = "53.9",
		weaponDamage = "84 - 157 Damage",
		weaponSpeed = "Speed 1.90",
		primary = {
			{ left = "+14 Agility", right = "" },
			{ left = "+18 Stamina", right = "" },
		},
		secondary = {
			{ left = "+8 Fire Resistance", right = "" },
			{ left = "+9 Nature Resistance", right = "" },
		},
		equipEffects = {
			{ left = "Chance on hit: Blasts your enemy with lightning, dealing 300 Nature damage.", right = "", onHit = true },
		},
		arMark = { label = "BiS", color = { 0.95, 0.78, 0.25 } },
		arAuction = {
			-- The rows the real tooltip shows (Tooltips/AzerothSections.lua).
			{ left = L["Auction"], right = moneyText(4850000) },
			{ left = L["Suggested"], right = moneyText(4840000), rightColor = { .95, .84, .46 } },
			{ left = L["Price status"], right = L["Cheap"], rightColor = { 0.36, 0.90, 0.44 } },
			{ left = L["Updated"], right = "2 min", rightColor = { .90, .88, .82 } },
		},
		arGear = {
			{ left = "GearScore", right = "428", rightColor = { 0.45, 0.88, 0.52 } },
			{ left = "Main Spec", right = "+14.2% Upgrade", rightColor = { 0.36, 0.90, 0.44 } },
			{ left = "Off-Spec (Protection)", right = "+18.5% Upgrade", rightColor = { 0.46, 0.78, 0.98 } },
		},
		arSources = {
			{ left = "Drop: Molten Core", right = "Prince Thunderaan", rightColor = { 0.82, 0.78, 0.71 } },
		},
		arQuests = {
			{ left = "Quest: Thunderaan the Windseeker", right = "1/1", rightColor = { 0.48, 0.92, 0.50 } },
		},
		extras = { { left = L["Item ID: %s"]:format(19019), right = "" } },
		footerLeft = { { left = "85 / 100", right = "", durability = { 85, 100 } } },
		footerRight = {
			{ left = "Requires Level 60", right = "", requirement = true, met = true },
			{ left = moneyText(246800), right = "", sellPrice = true },
		},
	})
end

local function makeWeaponItem()
	return ui.itemModel({
		id = 22802,
		name = "Kingsfall",
		icon = "Interface\\Icons\\INV_Weapon_ShortBlade_37",
		quality = 4,
		level = 89,
		equippable = true,
		slot = "One-Hand",
		subType = "Dagger",
		header = { { left = "Binds when picked up", right = "" } },
		weaponDps = "77.2",
		weaponDamage = "105 - 158 Damage",
		weaponSpeed = "Speed 1.80",
		primary = {
			{ left = "+16 Agility", right = "" },
			{ left = "+14 Stamina", right = "" },
		},
		secondary = {
			{ left = "+1% Critical Strike", right = "" },
			{ left = "+1% Hit", right = "" },
		},
		enchants = { { left = "Crusader", right = "" } },
		disenchant = {
			skill = 275,
			player = 300,
			value = 185000,
			rows = { { name = "Nexus Crystal", count = { 1, 1 }, chance = 100, icon = "Interface\\Icons\\INV_Enchant_ShardNexusLarge" } },
		},
		extras = { { left = "Item ID: 22802", right = "" } },
		footerLeft = { { left = "64 / 75", right = "", durability = { 64, 75 } } },
		footerRight = {
			{ left = "Requires Level 60", right = "", requirement = true, met = true },
			{ left = moneyText(118450), right = "", sellPrice = true },
		},
	})
end

local function makeSetPieceItem()
	return ui.itemModel({
		id = 22416,
		name = "Redemption Tunic",
		icon = "Interface\\Icons\\INV_Chest_Plate03",
		quality = 4,
		level = 88,
		equippable = true,
		slot = "Chest",
		subType = "Plate",
		header = { { left = "Binds when picked up", right = "" } },
		armor = { { value = "1027", left = "1027 Armor", right = "" } },
		primary = {
			{ left = "+31 Intellect", right = "" },
			{ left = "+25 Stamina", right = "" },
		},
		secondary = {
			{ left = "+1% Critical Strike Chance", right = "" },
			{ left = "+59 Healing Power", right = "" },
			{ left = "+10 Mana per 5 sec", right = "" },
		},
		enchants = { { left = "+4 All Stats", right = "" } },
		setName = "Redemption Armor",
		setCount = "3/9",
		setItems = {
			{ left = "Redemption Tunic", right = "", active = true },
			{ left = "Redemption Legguards", right = "", active = true },
			{ left = "Redemption Handguards", right = "", active = true },
			{ left = "Redemption Headpiece", right = "", active = false },
			{ left = "Redemption Spaulders", right = "", active = false },
		},
		setBonuses = {
			{ pieces = "2", text = "Increases the amount healed by your Judgement of Light by 20.", active = true },
			{ pieces = "4", text = "Reduces cooldown on your Lay on Hands by 12 min.", active = false },
		},
		footerLeft = { { left = "165 / 165", right = "", durability = { 165, 165 } } },
		footerRight = {
			{ left = "Requires Argent Dawn - Revered", right = "", requirement = true, met = false },
			{ left = moneyText(123767), right = "", sellPrice = true },
		},
	})
end

local function makePotionItem()
	return ui.itemModel({
		id = 13512,
		name = "Flask of Supreme Power",
		icon = "Interface\\Icons\\INV_Potion_41",
		quality = 1,
		level = 60,
		slot = "Consumable",
		subType = "Flask",
		effects = {
			{ left = "Use: Increases damage done by magical spells and effects by up to 150 for 2 hrs.", right = "", use = true },
		},
		flavor = { { left = "A shimmering elixir favored by arcane scholars.", right = "" } },
		footerRight = {
			{ left = "Requires Level 50", right = "", requirement = true, met = true },
			{ left = moneyText(5000), right = "", sellPrice = true },
		},
	})
end

local function makeRecipeItem()
	return ui.itemModel({
		id = 13494,
		name = "Recipe: Greater Fire Protection Potion",
		icon = "Interface\\Icons\\INV_Scroll_03",
		quality = 2,
		level = 58,
		slot = "Recipe · Alchemy",
		reagents = {
			{ name = "Elemental Fire", count = 1, have = 3 },
			{ name = "Dreamfoil", count = 1, have = 12 },
			{ name = "Crystal Vial", count = 1, have = 20 },
		},
		created = {
			name = "Greater Fire Protection Potion",
			icon = "Interface\\Icons\\INV_Potion_24",
			quality = 1,
			slot = "Potion",
			paired = false,
			header = {},
			armor = {},
			primary = {},
			secondary = {},
			equipEffects = {},
			enchants = {},
			effects = {
				{ left = "Use: Absorbs 1950 to 3250 fire damage. Lasts 1 hr.", right = "", use = true },
			},
			flavor = {},
			setItems = {},
			setBonuses = {},
			extras = {},
			footerLeft = {},
			footerRight = {},
			weaponBonus = {},
			sockets = {},
			kinds = {},
		},
		footerRight = {
			{ left = "Requires Alchemy 290", right = "", requirement = true, met = true },
			{ left = moneyText(15000), right = "", sellPrice = true },
		},
	})
end

local function makePetUnit()
	return ui.unitModel({
		name = "Broken Tooth",
		iconPath = "Interface\\Icons\\Ability_Hunter_Pet_Cat",
		isPlayer = false,
		isPet = true,
		isOwnPet = true,
		owner = "Rexxar",
		creature = "Beast",
		creatureFamily = "Cat",
		petHappiness = { state = 3, damage = 125, rate = 15 },
		petLoyalty = "Best Friend (Rank 6)",
		petFood = "Meat, Fish",
		level = 60,
		reaction = 5,
		healthShare = 0.92,
		extras = {},
	})
end

local function makeMinionUnit()
	return ui.unitModel({
		name = "Krakthok",
		iconPath = "Interface\\Icons\\Spell_Shadow_SummonFelHunter",
		isPlayer = false,
		isPet = true,
		isOwnPet = false,
		owner = "Gul'dan",
		creature = "Demon",
		level = 60,
		reaction = 5,
		healthShare = 0.88,
		extras = {},
	})
end

local function makePlayerUnit()
	return ui.unitModel({
		name = "Uther",
		iconPath = "Interface\\Icons\\Achievement_Character_Human_Male",
		realm = "Silver Hand",
		guild = "Knights of the Silver Hand",
		guildRank = "Grandmaster",
		isPlayer = true,
		className = "Paladin",
		classFile = "PALADIN",
		race = "Human",
		faction = "Alliance",
		level = 60,
		pvp = true,
		reaction = 5,
		target = "Kel'Thuzad",
		healthShare = 1,
		arMounts = { { left = "Mount: Charger", right = "Collected", rightColor = { 0.45, 0.88, 0.52 } } },
		extras = {},
	})
end

local function makeNpcUnit()
	return ui.unitModel({
		name = "Baron Rivendare",
		iconPath = "Interface\\Icons\\Achievement_Boss_KelThuzad",
		tag = "Scourge Commander",
		factionName = "Naxxramas",
		isPlayer = false,
		creature = "Undead",
		classification = "worldboss",
		level = -1,
		reaction = 2,
		healthShare = 0.64,
		arMounts = { { left = "Drops: Deathcharger's Reins", right = "0.8%", rightColor = { 0.95, 0.78, 0.25 } } },
		arQuests = { { left = "Quest: The Fall of Rivendare", right = "0/1", rightColor = { 0.96, 0.84, 0.34 } } },
		extras = { { left = "NPC ID: 10440", right = "" } },
	})
end

local function makeDamageSpell()
	return ui.spellModel({
		spellID = 25306,
		name = "Fireball",
		rank = "Rank 12",
		icon = "Interface\\Icons\\Spell_Fire_FlameBolt",
		cost = { "410 Mana", L["Cost"] or "Cost" },
		cast = { "3.5 sec", L["Cast"] or "Cast" },
		range = { "35 yd", L["Range"] or "Range" },
		description = {
			"Hurls a fiery ball that causes 596 to 760 Fire damage and an additional 76 Fire damage over 8 sec.",
		},
		extras = { { left = "Spell ID: 25306", right = "" } },
	})
end

local function makeBuffSpell()
	return ui.spellModel({
		spellID = 25291,
		name = "Greater Blessing of Kings",
		rank = "Rank 1",
		icon = "Interface\\Icons\\Spell_Magic_GreaterBlessingofKings",
		cost = { "150 Mana", L["Cost"] or "Cost" },
		cast = { "Instant", L["Cast"] or "Cast" },
		range = { "30 yd", L["Range"] or "Range" },
		description = {
			"Places a Blessing on the friendly target, increasing total stats by 10% for 15 min.",
		},
		reagents = { { name = "Symbol of Kings", count = 1, missing = false } },
		extras = { { left = "Spell ID: 25291", right = "" } },
	})
end

local function makeOreObject()
	return ui.objectModel({
		name = "Rich Thorium Vein",
		skill = "Mining",
		skillRow = { name = "Mining", level = 275, player = 300 },
		prices = {},
		loot = {
			{ left = "|TInterface\\Icons\\INV_Ore_Thorium_02:14|t Thorium Ore", right = "100%" },
			{ left = "|TInterface\\Icons\\INV_Misc_Gem_Topaz_01:14|t Arcane Crystal", right = "3.2%", rare = true },
		},
		arQuests = { { left = "Quest: Thorium Brotherhood Supplies", right = "4/10", rightColor = { 0.96, 0.84, 0.34 } } },
	})
end

local function makeHerbObject()
	return ui.objectModel({
		name = "Black Lotus",
		skill = "Herbalism",
		skillRow = { name = "Herbalism", level = 300, player = 285 },
		prices = {},
		loot = {
			{ left = "|TInterface\\Icons\\INV_Misc_Herb_BlackLotus:14|t Black Lotus", right = "100%", rare = true },
		},
	})
end

local function makeBuffAura()
	local now = GetTime and GetTime() or 100
	return ui.auraModel({
		spellID = 22888,
		name = "Rallying Cry of the Dragonslayer",
		icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
		harmful = false,
		caster = "Afrasiabi",
		remaining = "1 hr 42 min",
		duration = 7200,
		expires = now + 6120,
		text = "Increases critical chance of spells by 10%, melee and ranged critical chance by 5%, and grants 140 attack power.",
	})
end

local function makeDebuffAura()
	local now = GetTime and GetTime() or 100
	return ui.auraModel({
		spellID = 122,
		name = "Frost Nova",
		icon = "Interface\\Icons\\Spell_Frost_FrostNova",
		harmful = true,
		dispel = "Magic",
		stacks = 1,
		caster = "Jaina",
		remaining = "6 sec",
		duration = 8,
		expires = now + 6,
		text = "Frozen in place and unable to move.",
	})
end

local function makeQuestSample()
	return ui.questModel({
		name = "For Great Honor",
		zone = "Orgrimmar",
		level = 60,
		active = true,
		tags = { "PvP", "Daily" },
		description = {
			"Bring Battleground Marks of Honor from Alterac Valley, Warsong Gulch, and Arathi Basin.",
		},
		objectives = {
			{ left = "Alterac Valley Mark of Honor", right = "1/1", completed = true },
			{ left = "Warsong Gulch Mark of Honor", right = "1/1", completed = true },
			{ left = "Arathi Basin Mark of Honor", right = "0/1", completed = false },
		},
		extras = { { left = "Reward: 2,550 Honor", right = "" } },
	})
end

local function makeMacroSample()
	return ui.macroModel({
		name = "Quick Heal",
		icon = "Interface\\Icons\\Spell_Holy_FlashHeal",
		body = {
			"#showtooltip Flash of Light",
			"/cast [@mouseover,help,nodead][help,nodead][@player] Flash of Light",
		},
	})
end

local function makeMailSample()
	return ui.mailModel({
		name = "Auction successful: Black Lotus",
		attachments = {
			{
				link = "Black Lotus",
				count = 2,
				icon = "Interface\\Icons\\INV_Misc_Herb_BlackLotus",
				prices = {
					{ left = L["Auction"], right = moneyText(425000) },
				},
			},
		},
		totals = {
			{ left = "Postage", right = moneyText(30) },
			{ left = "Sale Proceeds", right = moneyText(425000) },
		},
	})
end

Samples.categories = {
	{
		key = "item",
		label = "Items",
		dataType = dt.Item,
		searchable = true,
		searchPrompt = "Item ID or shift-click link",
		samples = {
			{ key = "auction_gear", label = "Auction & Gear", build = makeAuctionGearItem },
			{ key = "weapon", label = "Weapon", build = makeWeaponItem },
			{ key = "set", label = "Set piece", build = makeSetPieceItem },
			{ key = "potion", label = "Potion", build = makePotionItem },
			{ key = "recipe", label = "Recipe", build = makeRecipeItem },
		},
	},
	{
		key = "unit",
		label = "Units",
		dataType = dt.Unit,
		samples = {
			{ key = "pet", label = "Pet", build = makePetUnit },
			{ key = "minion", label = "Minion", build = makeMinionUnit },
			{ key = "player", label = "Player", build = makePlayerUnit },
			{ key = "npc", label = "NPC", build = makeNpcUnit },
		},
	},
	{
		key = "spell",
		label = "Spells",
		dataType = dt.Spell,
		searchable = true,
		searchPrompt = "Spell ID or link",
		samples = {
			{ key = "damage", label = "Damage spell", build = makeDamageSpell },
			{ key = "buff", label = "Buff / Aura", build = makeBuffSpell },
		},
	},
	{
		key = "object",
		label = "Objects",
		dataType = dt.Object,
		samples = {
			{ key = "ore", label = "Mining vein", build = makeOreObject },
			{ key = "herb", label = "Herb", build = makeHerbObject },
		},
	},
	{
		key = "aura",
		label = "Buffs",
		dataType = dt.UnitAura,
		samples = {
			{ key = "buff", label = "Buff", build = makeBuffAura },
			{ key = "debuff", label = "Debuff", build = makeDebuffAura },
		},
	},
	{
		key = "quest",
		label = "Quests",
		dataType = dt.Quest,
		samples = {
			{ key = "quest", label = "Quest", build = makeQuestSample },
		},
	},
	{
		key = "macro",
		label = "Macros",
		dataType = dt.Macro,
		samples = {
			{ key = "macro", label = "Macro", build = makeMacroSample },
		},
	},
	{
		key = "mail",
		label = "Mail",
		dataType = "mail",
		samples = {
			{ key = "mail", label = "Mail", build = makeMailSample },
		},
	},
}

Samples.byKey = {}
for _, cat in ipairs(Samples.categories) do
	Samples.byKey[cat.key] = cat
end

function Samples.model(catKey, index)
	local cat = Samples.byKey[catKey] or Samples.categories[1]
	local entry = cat.samples[index or 1] or cat.samples[1]
	local model = entry and entry.build and entry.build()
	return model, cat.dataType, cat, entry
end

function Samples.partsFor(catKey)
	local parts = {}
	for _, element in ipairs(TT.ELEMENTS or {}) do
		local t = element.tooltipType
		if t == catKey or (t == nil and catKey == "item") or (t == "shared" and catKey ~= "mail") then
			parts[#parts + 1] = element
		end
	end
	return parts
end

local scanner
local function ensureScanner()
	if scanner then return scanner end
	if type(CreateFrame) ~= "function" then return nil end
	local uiParent = rawget(_G, "UIParent")
	local ok, frame = pcall(CreateFrame, "GameTooltip", "AzerothRouteTooltipEditorScanner", uiParent, "GameTooltipTemplate")
	if not ok or type(frame) ~= "table" then return nil end
	frame.prettyTooltipScanner = true
	if frame.SetOwner and uiParent then frame:SetOwner(uiParent, "ANCHOR_NONE") end
	scanner = frame
	return scanner
end

local function parseHyperlink(catKey, raw)
	if type(raw) ~= "string" then return nil end
	local text = raw:match("^%s*(.-)%s*$") or ""
	if text == "" then return nil end
	local link = text:match("|H([^|]+)|h")
	if link then return link end
	local id = tonumber(text)
	if id and id > 0 then
		return (catKey == "spell" and "spell:" or "item:") .. math.floor(id)
	end
	if text:match("^item:%d+") or text:match("^spell:%d+") then
		return text
	end
	return nil
end

function Samples.lookup(catKey, query)
	local cat = Samples.byKey[catKey]
	if not (cat and cat.searchable and cat.dataType) then return nil, L["Live lookup is available for items and spells."] end
	local link = parseHyperlink(catKey, query)
	if not link then return nil, L["Enter a valid numeric ID or item/spell link."] end
	local tip = ensureScanner()
	if not (tip and tip.SetHyperlink) then return nil, L["Live scanner unavailable outside the game client."] end
	local handler = TT.TooltipTypes and TT.TooltipTypes[cat.dataType]
	if not (handler and handler.read) then return nil, L["Tooltip reader unavailable."] end
	if tip.ClearLines then tip:ClearLines() end
	if tip.SetOwner then tip:SetOwner(rawget(_G, "UIParent"), "ANCHOR_NONE") end
	local ok = pcall(tip.SetHyperlink, tip, link)
	if not ok then return nil, L["Could not load that ID from the game cache yet."] end
	local numLines = tip.NumLines and tip:NumLines() or 0
	if numLines == 0 then return nil, L["Item or spell not cached yet — try again in a moment."] end
	local data = TT.Processor and TT.Processor.readData and TT.Processor.readData(tip) or nil
	local model = handler.read(tip, data)
	if not model or not model.name then return nil, L["Could not parse that tooltip."] end
	return model, nil
end
