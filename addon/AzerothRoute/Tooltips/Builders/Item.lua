-- Items as a panel: reader, view model, visual durability bar, and AzerothRoute sections.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local ui = ns.ui
local ITEM = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
if not (ui and ITEM) then return end

local descriptor = {}
local util = ns.util
local colors = ns.Palette.roles
local isSecret, safeText, number = util.isSecret, util.safeText, util.number
local plainText, rgb, unformat, startsWith = util.plainText, util.rgb, util.unformat, util.startsWith
local formats = ns.Locale.formats
local L = ns.L
local AZ = ns.AzerothSections
local LINE = (Enum and Enum.TooltipDataLineType) or {}
local ART = ns.MEDIA_DIR
local pad, PROSE_WIDTH, COLUMN_GAP = ui.pad, ui.PROSE_WIDTH, ui.COLUMN_GAP
local ICON_SIZE, EXTRA_COLOR, GOLD_RULE, FLAVOR_GOLD, probe, bodyFont = ui.ICON_SIZE, ui.EXTRA_COLOR, ui.GOLD_RULE, ui.FLAVOR_GOLD, ui.probe, ui.bodyFont
local isComparison = ui.isComparison
local isRed, add, colorOf = ns.TooltipData.isRed, ns.TooltipData.add, ns.TooltipData.colorOf
local appendedRows, requirementMet = ns.TooltipData.appendedRows, ns.TooltipData.requirementMet
local formatMoney, enchantRows, styleOf, styledAt, measureStyled = ui.formatMoney, ui.enchantRows, ui.styleOf, ui.styledAt, ui.measureStyled
local rowWidth, drawRow, acquireTexture, divider, drawGroup = ui.rowWidth, ui.drawRow, ui.acquireTexture, ui.divider, ui.drawGroup

local function arL(key)
	local al = _ar and _ar.L
	if al and al[key] and al[key] ~= key then return al[key] end
	return L[key] or key
end

local function strGlobal(val, fallback)
	return type(val) == "string" and val or fallback
end

local QUEST_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Questitem or 12
local CONSUMABLE_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Consumable or 0
local ARMOR_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Armor or 4
local ARMOR_KEYS = {}
for _, armor in ipairs(ns.Palette.ARMOR) do ARMOR_KEYS[armor.subClass] = armor.key end

local APART_SPACE = 5
local EXTRAS_RULE = { .50, .50, .54 }
local DIVIDER_AFTER, RULE_AFTER = 3, 5
local QUALITY = {
	[0] = { .62, .62, .62 },
	[1] = { .77, .77, .77 },
	[2] = { .30, .82, .30 },
	[3] = { .32, .59, .98 },
	[4] = { .72, .40, .94 },
	[5] = { 1.00, .57, .22 },
	[6] = { .90, .80, .50 },
	[7] = { 0, .80, 1 },
	[8] = { 0, .80, 1 },
}

local IMBUE_LINES = { ITEM_ENCHANT_TIME_LEFT_SEC, ITEM_ENCHANT_TIME_LEFT_MIN, ITEM_ENCHANT_TIME_LEFT_HOURS,
	ITEM_ENCHANT_TIME_LEFT_DAYS }
local function imbueLine(text)
	for _, fmt in pairs(IMBUE_LINES) do
		if type(fmt) == "string" then
			local name, left = unformat(text, fmt)
			if name and name ~= "" and tonumber(left) then return true end
		end
	end
	return false
end

local function isGreen(color)
	local c = rgb(color)
	return c ~= nil and c[1] < .2 and c[2] > .9 and c[3] < .2
end

local PRIMARY_STATS = { STRENGTH = true, AGILITY = true, STAMINA = true, INTELLECT = true, SPIRIT = true, ALL_STATS = true }
local lineParts = ns.Stats.lineParts
local QUEST_MARK = "|TInterface\\GossipFrame\\AvailableQuestIcon:0|t "

local ITEM_KINDS = {}
for _, kind in pairs({ PROFESSIONS_USED_IN_COOKING, formats.scarce }) do
	if type(kind) == "string" and kind ~= "" then ITEM_KINDS[#ITEM_KINDS + 1] = kind end
end
for _, extra in ipairs(ns.contributions("itemKinds")) do
	for _, kind in ipairs(extra) do
		if type(kind) == "string" and kind ~= "" then ITEM_KINDS[#ITEM_KINDS + 1] = kind end
	end
end
local ITEM_KIND_NAMES = {}
for _, kind in ipairs(ITEM_KINDS) do ITEM_KIND_NAMES[kind:lower()] = kind end
local function kindNamed(name)
	return ITEM_KIND_NAMES[name:lower()]
end

local BINDINGS = { ITEM_BIND_ON_PICKUP, ITEM_BIND_ON_EQUIP, ITEM_BIND_ON_USE, ITEM_BIND_TO_ACCOUNT,
	ITEM_BIND_TO_BNETACCOUNT, ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP, ITEM_SOULBOUND, ITEM_UNIQUE, ITEM_UNIQUE_EQUIPPABLE,
	ITEM_UNIQUE_MULTIPLE, ITEM_LIMIT_CATEGORY, ITEM_LIMIT_CATEGORY_MULTIPLE }
local function isBinding(text)
	for _, binding in pairs(BINDINGS) do
		if type(binding) == "string" and unformat(text, binding) then return true end
	end
	return false
end

local function amount(text)
	return text and text:match("^[%d%.,]+$")
end

local function weaponDamage(text, fmt)
	if type(fmt) ~= "string" then return false end
	local low, high = unformat(text, fmt)
	return amount(low) ~= nil and amount(high) ~= nil
end

local function getItemInfo(tooltip, data)
	if tooltip.GetItem then
		local ok, _, link = pcall(tooltip.GetItem, tooltip)
		if ok and not isSecret(link) and type(link) == "string" and (link:find("|Hitem:", 1, true)
			or not link:find("|H", 1, true)) then
			return link
		end
	end
	if data and not isSecret(data.hyperlink) and data.hyperlink then return data.hyperlink end
	if data and not isSecret(data.id) then return data.id end
end

local function withBagSlots(item)
	local bag = item.bag
	if not bag then return end
	local slot, kind = item.slot or "", bag.kind
	if slot == "" or kind:sub(-#slot) == slot then
		slot = kind
	elseif slot ~= kind then
		slot = slot .. " \194\183 " .. kind
	end
	item.slot = slot .. " \194\183 " .. util.fill(bag.count == 1 and L["%s Slot"] or L["%s Slots"], bag.count)
end

local function getQuality(itemInfo, data, game)
	local info = game.itemInfo(itemInfo)
	if info and type(info.quality) == "number" then return info.quality end
	return number(data and data.quality) or 1
end

local function getLevel(itemInfo, game)
	local level = game.itemLevel(itemInfo)
	if level and level > 0 then return level end
end

local function isActive(color)
	local grey = ns.TooltipData.isGrey(color)
	if grey == nil then return nil end
	return not grey
end

local function addExtra(model, left, right, leftColor, rightColor)
	add(model.extras, left, right)
	local row = model.extras[#model.extras]
	row.color, row.rightColor = leftColor, rightColor
end

local UNUSABLE_COLOR = colors.unmet

local function unusable(text, color)
	if isRed(color) then return "|cffFF5747" .. text .. "|r" end
	return text
end

local function armorClass(itemType)
	if not itemType or itemType.classID ~= ARMOR_CLASS or itemType.equipLoc == "INVTYPE_CLOAK" then return end
	return ARMOR_KEYS[itemType.subClassID]
end

local function armorSlot(item)
	local color = ns.option("armorColors") and ns.Palette.armorColor(item.armorClass)
	if not color then return item.slot end
	local stop = item.slot:find(" \194\183 ", 1, true) or #item.slot + 1
	return "|cff" .. util.hex(color) .. item.slot:sub(1, stop - 1) .. "|r" .. item.slot:sub(stop)
end

local RARITY = { [0] = ITEM_QUALITY0_DESC, ITEM_QUALITY1_DESC, ITEM_QUALITY2_DESC, ITEM_QUALITY3_DESC,
	ITEM_QUALITY4_DESC, ITEM_QUALITY5_DESC, ITEM_QUALITY6_DESC, ITEM_QUALITY7_DESC, ITEM_QUALITY8_DESC }

local function slotLine(item)
	local text = armorSlot(item)
	local rarity = ns.option("itemRarity") and RARITY[item.quality]
	if type(rarity) == "string" and rarity ~= "" then text = text .. " \194\183 " .. rarity end
	return text
end

local PRICE_DETAIL = "9E9485"

local function itemKind(left, right, color)
	if right ~= "" then return end
	local name = plainText(left):match("^%s*(.-)%s*$")
	local kind = kindNamed(name)
	local extension = descriptor.extension
	if not kind and extension and extension.findKind then kind = extension.findKind(name, ITEM_KINDS) end
	if not kind then return end
	local shown = kindNamed(name) and kind or name
	local code = left:match("|c(%x%x%x%x%x%x%x%x)")
	if code then return kind, "|c" .. code .. shown .. "|r" end
	if isSecret(color) or type(color) ~= "table" then return kind, shown end
	local r, g, b = color.r or color[1], color.g or color[2], color.b or color[3]
	if isSecret(r) or isSecret(g) or isSecret(b)
		or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
		return kind, shown
	end
	return kind, "|cff" .. util.hex({ r, g, b }) .. shown .. "|r"
end

local STAT_MARKER = ns.Stats.MARKER
local EQUIP_EFFECT_COLOR = { .48, .88, .48 }
local MARKER_SIZE = 9
local ON_HIT_MARKER = "|T" .. ART .. "marker-sword:11:11:-1:-2:32:32:0:32:0:32:200:210:225|t"
local ENCHANT_MARKER = "|T" .. ART .. "marker-sparkle:11:11:-1:-2:32:32:0:32:0:32:90:230:60|t"
local USE_MARKER = "|T" .. ART .. "marker-gear:11:11:-1:-2:32:32:0:32:0:32:240:200:90|t"
local MARKED = {
	onHit = { ON_HIT_MARKER, type(ITEM_SPELL_TRIGGER_ONPROC) == "string" and ITEM_SPELL_TRIGGER_ONPROC .. " " or nil },
	use = { USE_MARKER, type(ITEM_SPELL_TRIGGER_ONUSE) == "string" and ITEM_SPELL_TRIGGER_ONUSE .. " " or nil },
}

local function isType(lineType, name)
	return LINE ~= nil and LINE[name] ~= nil and lineType == LINE[name]
end

local function requirementOf(line, lineType, text, game)
	local usable = line.usable
	if isType(lineType, "UsageRequirement") and not isSecret(usable) and type(usable) == "boolean" then
		return usable
	end
	return requirementMet(text, line.leftColor, game)
end

local function withoutLabel(text, label)
	if type(label) == "string" and text:sub(1, #label) == label then
		return (text:sub(#label + 1):gsub("^%s+", ""))
	end
	return text
end

local function readCopyLine(model, left, right)
	if right ~= "" then return false end
	local text = plainText(left):match("^%s*(.-)%s*$")
	local maker = type(ITEM_CREATED_BY) == "string" and unformat(text, ITEM_CREATED_BY)
	if maker then
		model.madeBy = maker
		return true
	end
	local enchant = type(ENCHANTED_TOOLTIP_LINE) == "string" and unformat(text, ENCHANTED_TOOLTIP_LINE)
	if enchant then
		for _, row in ipairs(enchantRows(enchant)) do add(model.enchants, row, "") end
		return true
	end
	return false
end

local VALUE_COLOR, LABEL_COLOR, LARGE_COLOR = "E6ECF2", "AEB9C7", { .90, .93, .95 }

local function valueLabel(value, label)
	return "|cff" .. VALUE_COLOR .. value .. "|r |cff" .. LABEL_COLOR .. label .. "|r"
end

local STOCK_CHANGES = ITEM_DELTA_DESCRIPTION

local PROFESSIONS = {}
for _, key in ipairs({ "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring",
	"Cooking", "First Aid", "Fishing", "Mining", "Herbalism", "Skinning", "Jewelcrafting", "Inscription" }) do
	for _, name in ipairs(ns.Locale.skillNames(key)) do PROFESSIONS[name] = true end
end

local function isProfession(name, marked)
	if PROFESSIONS[name] then return true end
	local extension = descriptor.extension
	return extension ~= nil and extension.isProfession ~= nil and extension.isProfession(name, PROFESSIONS, marked) == true
end

local function professionRequirement(text, lineType)
	if type(ITEM_MIN_SKILL) ~= "string" then return end
	local name, level = unformat(text, ITEM_MIN_SKILL)
	local marked = isType(lineType, "UsageRequirement")
	if name and tonumber(level) and isProfession(name, marked) then return name, tonumber(level) end
end

local function reagentList(text, placed)
	text = plainText(text)
	if professionRequirement(text) or isBinding(text) then return end
	if type(ITEM_REQ_SKILL) == "string" then text = unformat(text, ITEM_REQ_SKILL) or text end
	if not placed and not text:find("%(%d+%)") then return end
	local list = {}
	for piece in (text .. ","):gmatch("%s*(.-)%s*,") do
		if piece == "" then return end
		local name, count = piece:match("^(.-)%s*%((%d+)%)$")
		list[#list + 1] = { name = name or piece, count = tonumber(count) or 1 }
	end
	return list
end

local function itemByName(name, game)
	local info = game.itemInfo(name)
	if info and info.link then return info.link, info.quality, info.icon end
end

local function newItemModel()
	local model = {
		header = {},
		armor = {},
		primary = {},
		secondary = {},
		equipEffects = {},
		enchants = {},
		effects = {},
		flavor = {},
		setItems = {},
		setBonuses = {},
		extras = {},
		footerLeft = {},
		footerRight = {},
		kinds = {},
		weaponBonus = {},
		sockets = {},
	}
	local extension = descriptor.extension
	if extension and extension.initModel then extension.initModel(model) end
	return model
end

ui.itemModel = function(fields)
	local model = newItemModel()
	for key, value in pairs(fields) do model[key] = value end
	return model
end

local function stackCount(data, unitPrice, linePrice, game)
	local count = game.stackCount(data and data.guid)
	if count then return count end
	if linePrice and linePrice > unitPrice and linePrice % unitPrice == 0 then
		return linePrice / unitPrice
	end
	return 1
end

local finishCreated

local function finishRecipe(tooltip, model, data, game)
	local recipeID = data and not isSecret(data.id) and data.id or nil
	if recipeID then
		model.link, model.icon = recipeID, game.itemIcon(recipeID) or model.icon
		model.quality, model.level = getQuality(recipeID, data, game), getLevel(recipeID, game)
	end
	model.levelLine = nil
	if model.skill then
		local text = util.fill(L["Requires %s %s"], model.skill.name, model.skill.level)
		if model.levelRequirement then
			add(model.footerRight, text, "")
			local entry = model.footerRight[#model.footerRight]
			entry.requirement, entry.met = true, model.skill.met
		else
			model.levelRequirement = { text = text, met = model.skill.met }
		end
		model.slot = (model.name:match("^([^:%s]+):") or L["Recipe"]) .. " \194\183 " .. model.skill.name
	end
	if model.created then
		finishCreated(tooltip, model, game)
	elseif model.teaches then
		add(model.effects, model.teaches.left, model.teaches.right)
	end
	for _, reagent in ipairs(model.reagents or {}) do
		local link = itemByName(reagent.name, game)
		reagent.have = game.itemCount(link or reagent.name)
	end
end

finishCreated = function(tooltip, model, game)
	local created = model.created
	do
		local link, quality, icon = itemByName(created.name, game)
		if not link and tooltip.GetItem then
			local ok, _, itemLink = pcall(tooltip.GetItem, tooltip)
			if ok and not isSecret(itemLink) and type(itemLink) == "string"
				and itemLink:match("%[(.-)%]") == created.name then
				link, icon = itemLink, game.itemIcon(itemLink)
				local loaded = itemByName(itemLink, game)
				if loaded then quality = getQuality(itemLink, {}, game) end
			end
		end
		if not link and created.id then
			link, icon = created.id, game.itemIcon(created.id)
			local info = game.itemInfo(created.id)
			if info and type(info.quality) == "number" then quality = info.quality end
		end
		created.link, created.icon = link, icon
		local kinds = {}
		for _, kind in ipairs(ITEM_KINDS) do kinds[#kinds + 1] = created.kinds[kind] end
		if #kinds > 0 then
			local joined = table.concat(kinds, " \194\183 ")
			created.slot = created.slot and created.slot ~= "" and (created.slot .. " \194\183 " .. joined) or joined
		end
		created.quality = type(quality) == "number" and quality or nil
		local recipeBinding = model.header[1] and model.header[1].left
		local bindings = {}
		for _, row in ipairs(created.header) do
			if row.left ~= recipeBinding then bindings[#bindings + 1] = plainText(row.left) end
		end
		created.binding = #bindings > 0 and table.concat(bindings, " \194\183 ") or nil
	end
end

local function listCounts(item, counts)
	counts = counts or { lists = {}, lengths = {} }
	local lists, lengths = counts.lists, counts.lengths
	for key, value in pairs(item) do
		if type(value) == "table" then lists[key], lengths[key] = value, #value end
	end
	return counts
end

local function addedRows(item, counts, added)
	added = added or {}
	for index = #added, 1, -1 do added[index] = nil end
	local lists, lengths = counts.lists, counts.lengths
	for key, value in pairs(item) do
		if type(value) == "table" then
			local from = lists[key] == value and lengths[key] or 0
			for index = from + 1, #value do
				local row = value[index]
				if type(row) == "table" and row.left ~= nil then
					added[#added + 1] = { list = key, rows = value, row = row, at = index }
				end
			end
		end
	end
	return added
end

local function newRead(tooltip, data, game, model)
	local extension = descriptor.extension
	local read = {
		tooltip = tooltip,
		data = data,
		game = game,
		model = model,
		extension = extension,
		item = model,
		inSet = false,
		setTotal = 0,
		teachesLast = false,
		inStockChanges = false,
		blankBefore = false,
		wearable = {},
	}
	if extension then
		read.context = { nativeTooltip = tooltip, data = data, game = game, rootModel = model, state = {} }
		read.lineContext = { __index = read.context }
	end
	return read
end

local function isStockChange(read, text)
	local trimmed = plainText(text):match("^%s*(.-)%s*$")
	if type(STOCK_CHANGES) == "string" and unformat(trimmed, STOCK_CHANGES) then
		read.inStockChanges = true
		return true
	end
	if read.inStockChanges and (trimmed == "" or lineParts(trimmed)) then
		return true
	end
	read.inStockChanges = false
	return false
end

local function readContent(read, line, context, left, right, trimmed, original)
	local item, model, game, extension = read.item, read.model, read.game, read.extension
	local lineType = line.type
	local setFmt = strGlobal(ITEM_SET_NAME, "%s (%d/%d)")
	local setName, count, total = unformat(trimmed, setFmt)
	local durFmt = strGlobal(DURABILITY_TEMPLATE, "Durability %d / %d")
	if setName and tonumber(count) and tonumber(total) and not item.setName then
		item.setName, item.setCount, item.setWorn = setName, count .. "/" .. total, tonumber(count)
		read.inSet, read.setTotal = true, tonumber(total)
	elseif isType(lineType, "SellPrice") then
		item.hasSellPrice = true
	elseif type(ITEM_MIN_LEVEL) == "string" and unformat(trimmed, ITEM_MIN_LEVEL) and right == "" then
		item.levelRequirement = {
			text = trimmed, met = requirementOf(line, lineType, trimmed, game),
		}
	elseif isType(lineType, "UsageRequirement") or (type(ITEM_REQ_SKILL) == "string" and unformat(trimmed, ITEM_REQ_SKILL)) then
		add(item.footerRight, left, right)
		local entry = item.footerRight[#item.footerRight]
		entry.requirement = true
		entry.met = requirementOf(line, lineType, trimmed, game)
	elseif tonumber((unformat(trimmed, durFmt))) then
		add(item.footerLeft, trimmed, right)
		local current, maximum = unformat(trimmed, durFmt)
		item.footerLeft[#item.footerLeft].durability = { tonumber(current), tonumber(maximum) }
	elseif (type(ITEM_CLASSES_ALLOWED) == "string" and unformat(trimmed, ITEM_CLASSES_ALLOWED))
		or (type(ITEM_RACES_ALLOWED) == "string" and unformat(trimmed, ITEM_RACES_ALLOWED))
		or (type(TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN) == "string" and unformat(trimmed, TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN))
		or (type(TRANSMOGRIFY_STYLE_UNCOLLECTED) == "string" and unformat(trimmed, TRANSMOGRIFY_STYLE_UNCOLLECTED))
		or (type(formats.appearance) == "string" and unformat(trimmed, formats.appearance)) then
		add(item.footerLeft, left, right)
		if isRed(line.leftColor) then
			item.footerLeft[#item.footerLeft].color = UNUSABLE_COLOR
		elseif item ~= model then
			item.footerLeft[#item.footerLeft].color = rgb(line.leftColor)
		end
	elseif read.inSet and ((type(ITEM_SET_BONUS_GRAY) == "string" and unformat(trimmed, ITEM_SET_BONUS_GRAY))
		or (type(ITEM_SET_BONUS) == "string" and unformat(trimmed, ITEM_SET_BONUS))) then
		add(item.setBonuses, left, right)
		local bonus = item.setBonuses[#item.setBonuses]
		bonus.active = isActive(line.leftColor)
		local pieces, text = type(ITEM_SET_BONUS_GRAY) == "string" and unformat(trimmed, ITEM_SET_BONUS_GRAY) or nil
		if pieces then
			bonus.pieces, bonus.text = tonumber(pieces), text
		else
			bonus.text = unformat(trimmed, ITEM_SET_BONUS)
		end
	elseif read.inSet and (#item.setItems < read.setTotal
		or (extension and extension.isSetPiece and extension.isSetPiece(left, item, context)))
		and right == "" and trimmed:gsub("[%a'%- \128-\255]", "") == "" then
		add(item.setItems, trimmed, right)
		item.setItems[#item.setItems].active = isActive(line.leftColor)
	elseif amount(type(formats.weaponSpeed) == "string" and unformat(right, formats.weaponSpeed) or nil)
		and (weaponDamage(trimmed, strGlobal(DAMAGE_TEMPLATE, "%s - %s Damage"))
		or weaponDamage(trimmed, strGlobal(DAMAGE_TEMPLATE_WITH_SCHOOL, "%s - %s %s Damage"))) then
		item.weaponDamage, item.weaponSpeed = left, right
	elseif weaponDamage(trimmed, PLUS_DAMAGE_TEMPLATE_WITH_SCHOOL) then
		item.weaponBonus[#item.weaponBonus + 1] = trimmed
	elseif amount(unformat(trimmed, strGlobal(DPS_TEMPLATE, "(%s damage per second)"))) then
		item.weaponDps = unformat(trimmed, strGlobal(DPS_TEMPLATE, "(%s damage per second)"))
	elseif amount(unformat(trimmed, strGlobal(ARMOR_TEMPLATE, "%s Armor"))) then
		add(item.armor, left, right)
		item.armor[#item.armor].value = (unformat(trimmed, strGlobal(ARMOR_TEMPLATE, "%s Armor")):gsub("%D", ""))
	elseif type(SHIELD_BLOCK_TEMPLATE) == "string" and amount(unformat(trimmed, SHIELD_BLOCK_TEMPLATE)) then
		if #item.armor > 0 then
			item.block, item.blockValue = trimmed, unformat(trimmed, SHIELD_BLOCK_TEMPLATE)
		else
			add(item.armor, left, right)
		end
	elseif (isType(lineType, "ItemSpellTriggerOnProc")
		or (type(ITEM_SPELL_TRIGGER_ONPROC) == "string" and startsWith(trimmed, ITEM_SPELL_TRIGGER_ONPROC)))
		and right == "" then
		local text = original or trimmed
		add(item.equipEffects, withoutLabel(text, ITEM_SPELL_TRIGGER_ONPROC), "")
		item.equipEffects[#item.equipEffects].onHit = true
	elseif original or lineParts(trimmed) == "+" then
		for piece in (left .. "|n"):gmatch("(.-)|n") do
			local stat = ns.Stats.read(plainText(piece))
			add(stat and PRIMARY_STATS[stat.key] and item.primary or item.secondary, piece, right)
			right = ""
		end
	elseif isType(lineType, "FlavorText") or trimmed:match('^".+"$') then
		add(item.flavor, left, right)
	elseif isType(lineType, "ItemEnchantmentPermanent") and right == "" then
		local text = util.trim(plainText(left))
		for _, row in ipairs(enchantRows(text:match("^[^:]-:%s*(.+)$") or text)) do add(item.enchants, row, "") end
	elseif readCopyLine(item, left, right) then
		-- Handled above
	elseif trimmed:match("^<.+>$") then
		add(item.effects, left, right)
	elseif (isType(lineType, "ItemSpellTriggerOnEquip")
		or (type(ITEM_SPELL_TRIGGER_ONEQUIP) == "string" and startsWith(trimmed, ITEM_SPELL_TRIGGER_ONEQUIP)))
		and right == "" then
		add(item.equipEffects, withoutLabel(trimmed, ITEM_SPELL_TRIGGER_ONEQUIP), "")
	elseif (isType(lineType, "ItemSpellTriggerOnUse")
		or (type(ITEM_SPELL_TRIGGER_ONUSE) == "string" and startsWith(trimmed, ITEM_SPELL_TRIGGER_ONUSE)))
		and right == "" then
		add(item.effects, withoutLabel(trimmed, ITEM_SPELL_TRIGGER_ONUSE), "")
		item.effects[#item.effects].use = true
		local home = game.bindLocation and game.bindLocation()
		if home and home ~= "" and trimmed:find(home, 1, true) then item.effects[#item.effects].place = home end
	elseif isType(lineType, "ItemSpellTriggerOnUse") or isType(lineType, "ItemSpellTriggerOnEquip")
		or (type(ITEM_SPELL_TRIGGER_ONEQUIP) == "string" and startsWith(trimmed, ITEM_SPELL_TRIGGER_ONEQUIP))
		or (type(ITEM_SPELL_TRIGGER_ONUSE) == "string" and startsWith(trimmed, ITEM_SPELL_TRIGGER_ONUSE)) then
		add(item.effects, left, right)
	else
		addExtra(item, left, right, colorOf(line.leftColor), colorOf(line.rightColor))
	end
end

local function readText(read, line, context)
	local model, game, extension = read.model, read.game, read.extension
	local left, right = safeText(line.leftText), safeText(line.rightText)
	if not left or not right then return false end
	if extension and extension.readText then left, right = extension.readText(left, right, line, context) end
	if context then context.originalText = left end
	local lineType = line.type
	model.lineIndices[line.lineIndex] = true
	local wording = ns.TooltipData.itemWording(line)
	local original = wording and left
	if wording then left = wording.display end
	local trimmed = left:match("^%s*(.-)%s*$")
	local item = read.item
	local startsQuest = type(ITEM_STARTS_QUEST) == "string" and unformat(trimmed, ITEM_STARTS_QUEST)
	if startsQuest or (type(ITEM_BIND_QUEST) == "string" and unformat(trimmed, ITEM_BIND_QUEST)) then
		item.quest = true
	end
	if context then context.leftText, context.text, context.rightText = left, trimmed, right end

	local afterTeaches = read.teachesLast
	read.teachesLast = false
	if isStockChange(read, left) then
		addExtra(item, left, right, colorOf(line.leftColor), colorOf(line.rightColor))
	elseif isType(lineType, "ItemSpellTriggerLearn")
		or (type(formats.recipeTeaches) == "string" and unformat(trimmed, formats.recipeTeaches)) then
		model.teaches = { left = left, right = right }
		read.teachesLast = true
		if model.created then read.item = model end
	elseif afterTeaches and model.created and not model.reagents and right == ""
		and (lineType == nil or isType(lineType, "None")) and reagentList(trimmed, true) then
		model.reagents, read.item = reagentList(trimmed, true), model
	elseif item == model and startsQuest then
		model.startsQuest = trimmed
	elseif professionRequirement(trimmed, lineType) and (item == model or (model.created and not model.skill)) then
		local name, level = professionRequirement(trimmed, lineType)
		model.skill = { name = name, level = level, text = left, met = requirementMet(trimmed, line.leftColor, game) }
	elseif model.created and not model.reagents and reagentList(trimmed) then
		model.reagents, read.item = reagentList(trimmed), model
	elseif isType(lineType, "ItemName") or (line.lineIndex == 1 and not model.name) then
		if not model.name then
			model.name, model.nameColor = left, rgb(line.leftColor)
		elseif not model.created then
			model.created = newItemModel()
			model.created.name, model.created.nameColor = trimmed, rgb(line.leftColor)
			model.created.id = read.nestedID
			read.item = model.created
		end
	elseif isType(lineType, "ItemLevel") then
		local level = left:match("(%d+)")
		if level then item.level, item.levelLine = tonumber(level), true end
	elseif extension and extension.readLine and extension.readLine(item, line, context) == true then
		-- Client extension claimed line
	elseif right == "" and (imbueLine(plainText(trimmed)) or read.imbueMayFollow and item.weaponDamage
		and isType(lineType, "None") and isGreen(line.leftColor)) then
		item.imbues = item.imbues or {}
		for _, row in ipairs(enchantRows(util.trim(plainText(trimmed)))) do add(item.imbues, row, "") end
	elseif isType(lineType, "EquipSlot") then
		item.equippable = true
		local slot = unusable(left, line.leftColor)
		local kind = unusable(right, line.rightColor)
		item.slot = right ~= "" and (kind .. " \194\183 " .. slot) or slot
		read.wearable[item] = right ~= "" and not isRed(line.rightColor)
	elseif isType(lineType, "ItemBinding") or isBinding(trimmed) then
		add(item.header, left, right)
		if isRed(line.leftColor) then item.header[#item.header].color = UNUSABLE_COLOR end
	elseif right == "" and type(CONTAINER_SLOTS) == "string" and tonumber((unformat(trimmed, CONTAINER_SLOTS))) then
		local count, kind = unformat(trimmed, CONTAINER_SLOTS)
		item.bag = { count = tonumber(count), kind = kind }
	elseif itemKind(left, right) then
		local kind, text = itemKind(left, right, line.leftColor)
		item.kinds[kind] = text
	elseif trimmed ~= "" then
		readContent(read, line, context, left, right, trimmed, original)
	end
	if extension and extension.afterReadLine then
		read.added = addedRows(context.lineModel, read.counts, read.added)
		context.added = read.added
		extension.afterReadLine(read.item, line, context)
	end
	return true
end

local function readLine(read, lineNumber, line)
	if isSecret(line) or not line or isSecret(line.type) or isSecret(line.lineIndex) then return false end
	local item = read.item
	local context
	if read.context and line.lineIndex then
		context = setmetatable({ lineNumber = lineNumber, lineModel = item }, read.lineContext)
		read.counts = listCounts(item, read.counts)
	end
	if isType(line.type, "NestedBlock") and not isSecret(line.tooltipType) and line.tooltipType == ITEM then
		read.nestedID = number(line.tooltipID)
	end
	local effects, effectCount = item.effects, #item.effects
	local imbueCount = item.imbues and #item.imbues or 0
	if isType(line.type, "SellPrice") then
		item.hasSellPrice = true
		local price = number(line.price)
		if price then item.sellPrice = price end
	end
	if line.lineIndex and not readText(read, line, context) then return false end
	local kind = line.type
	read.imbueMayFollow = (item.imbues ~= nil and #item.imbues > imbueCount) or isType(kind, "ItemEnchantmentPermanent")
		or isType(kind, "ItemSpellTriggerOnProc") or isType(kind, "ItemSpellTriggerOnEquip")
		or isType(kind, "ItemSpellTriggerOnUse")
	if read.blankBefore and effectCount > 0 and #effects > effectCount then effects[effectCount + 1].apart = true end
	local blankLeft, blankRight = safeText(line.leftText), safeText(line.rightText)
	read.blankBefore = blankLeft ~= nil and blankLeft:match("^%s*$") ~= nil and (blankRight or "") == ""
	return true
end

local function readAppended(read)
	local model = read.model
	local skip = AZ and AZ.SKIP_ITEM or nil
	local appended = appendedRows(read.tooltip, model.lineIndices, skip)
	if not appended then return false end
	local addAppended = ns.TooltipData.extrasAdder(model.extras)
	for _, row in ipairs(appended) do
		local trimmed = row.left:match("^%s*(.-)%s*$")
		if isStockChange(read, row.left) then
			addAppended(row)
		elseif model.created and not model.reagents and reagentList(trimmed) then
			model.reagents = reagentList(trimmed)
		elseif type(SELL_PRICE) == "string" and startsWith(trimmed, SELL_PRICE) then
			model.hasSellPrice = true
		elseif itemKind(row.left, row.right) then
			local kind, text = itemKind(row.left, row.right, row.textColor)
			model.kinds[kind] = text
		elseif readCopyLine(model, row.left, row.right) then
			-- Claimed
		else
			addAppended(row)
		end
	end
	return true
end

local function findPair(read)
	local model = read.model
	if not model.created or model.teaches or model.skill or model.reagents then return end
	model.created.paired = true
	local kept = {}
	for _, row in ipairs(model.created.effects) do
		if plainText(row.left):match("^%s*<.+>%s*$") then
			add(model.effects, row.left, row.right)
		else
			kept[#kept + 1] = row
		end
	end
	model.created.effects = kept
	finishCreated(read.tooltip, model, read.game)
end

local function placeLevelRequirement(model)
	local level = model.levelRequirement
	if not level then return end
	if #model.header == 0 then add(model.header, "", "") end
	local row = model.header[1]
	if row.right == "" then
		row.right = level.text
		row.rightColor = level.met and { .95, .93, .88 } or UNUSABLE_COLOR
	else
		add(model.footerRight, level.text, "")
		local entry = model.footerRight[#model.footerRight]
		entry.requirement, entry.met = true, level.met
	end
end

local function placeMadeBy(model)
	if not model.madeBy then return end
	local at = 1
	for index, entry in ipairs(model.footerLeft) do
		if entry.durability then at = index + 1 end
	end
	table.insert(model.footerLeft, at, {
		left = util.fill(L["Made by %s"], model.madeBy),
		right = "",
		color = FLAVOR_GOLD,
	})
end

local function addKinds(model, itemType)
	local shown = {}
	local className, subClassName = itemType and itemType.className, itemType and itemType.subClassName
	if itemType and itemType.classID == CONSUMABLE_CLASS and type(className) == "string" and className ~= "" then
		shown[1] = className
		if type(subClassName) == "string" and subClassName ~= "" and subClassName ~= className then
			shown[1] = className .. " \194\183 " .. subClassName
		end
	end
	for _, kind in ipairs(ITEM_KINDS) do shown[#shown + 1] = model.kinds[kind] end
	if #shown > 0 then
		local kinds = table.concat(shown, " \194\183 ")
		model.slot = model.slot and model.slot ~= "" and (model.slot .. " \194\183 " .. kinds) or kinds
	end
end

local function addSellPrice(read, itemInfo)
	local model, game = read.model, read.game
	local unitPrice
	local info = model.hasSellPrice and game.itemInfo(itemInfo)
	if info and type(info.price) == "number" and info.price > 0 then unitPrice = info.price end
	local count = unitPrice and stackCount(read.data, unitPrice, model.sellPrice, game) or 1
	local price = count > 1 and unitPrice or model.sellPrice or unitPrice
	if price and price > 0 then
		local text = formatMoney(price * count)
		if count > 1 and ns.option("sellPriceEach") then
			text = text .. "  |cff" .. PRICE_DETAIL .. "(" .. count .. " \195\151 " .. formatMoney(price) .. ")|r"
		end
		add(model.footerRight, text, "")
		model.footerRight[#model.footerRight].sellPrice = true
	end
end

local function countActiveBonuses(item)
	if not item or not item.setWorn then return end
	local uncounted = {}
	for _, bonus in ipairs(item.setBonuses) do
		if not bonus.pieces and bonus.active then uncounted[#uncounted + 1] = bonus end
	end
	if #uncounted == 0 or #uncounted ~= item.setWorn - 1 then return end
	for index, bonus in ipairs(uncounted) do bonus.pieces = index + 1 end
end

local function itemID(model)
	if type(model.link) == "number" then return model.link end
	if type(model.link) == "string" then return tonumber(model.link:match("item:(%d+)")) end
end

local function readModel(tooltip, data, game)
	if isSecret(data) or not data or isSecret(data.lines) or not data.lines then return end
	local itemInfo = getItemInfo(tooltip, data)
	local model = newItemModel()
	model.link = itemInfo
	model.quality = getQuality(itemInfo, data, game)
	model.icon = game.itemIcon(itemInfo)
	model.level = getLevel(itemInfo, game)
	model.lineIndices = {}
	local read = newRead(tooltip, data, game, model)
	for lineNumber, line in ipairs(data.lines) do
		if not readLine(read, lineNumber, line) then return end
	end
	if not model.name or model.name == "" then return end
	if not readAppended(read) then return end
	findPair(read)
	countActiveBonuses(model)
	countActiveBonuses(model.created)
	local recipe = (model.created and not model.created.paired) or (model.skill and model.teaches)
	if recipe then
		finishRecipe(tooltip, model, data, game)
		itemInfo = model.link
	else
		if model.skill then
			add(model.footerRight, model.skill.text, "")
			local entry = model.footerRight[#model.footerRight]
			entry.requirement, entry.met = true, model.skill.met
		end
		if model.teaches then add(model.effects, model.teaches.left, model.teaches.right) end
	end
	local itemType = game.itemType(itemInfo)
	local classID = itemType and itemType.classID
	if read.wearable[model] then model.armorClass = armorClass(itemType) end
	if model.created and read.wearable[model.created] then
		model.created.armorClass = armorClass(game.itemType(model.created.link))
	end
	if ns.hasData("disenchant") and classID and not recipe then
		local ilvl = game.itemLevel(itemInfo) or model.level
		model.disenchant = ns.disenchantFor(classID, model.quality, tonumber(ilvl), itemType.equipLoc, itemType.id, game)
	end
	placeLevelRequirement(model)
	placeMadeBy(model)
	addKinds(model, itemType)
	withBagSlots(model)
	if model.created then withBagSlots(model.created) end
	addSellPrice(read, itemInfo)
	model.quest = model.quest or classID == QUEST_CLASS
	model.comparison = isComparison(tooltip)
	model.equippedWith = model.comparison and game.isEquipped(model.link) == false or nil

	-- First-class AzerothRoute native integrations
	if AZ then
		local id = itemID(model) or number(data.id)
		model.arMark = AZ.itemMarkBadge(id)
		model.arAuction = AZ.itemAuctionRows(tooltip, id)
		model.arGear = AZ.itemGearRows(model.link, id)
		model.arSources = AZ.itemLookupRows(id)
		model.arQuests = AZ.questRows("item", id)
	end

	local extension = read.extension
	if extension and extension.afterRead then
		read.context.itemType, read.context.recipe = itemType, recipe and true or false
		if model.created then extension.afterRead(model.created, read.context) end
		extension.afterRead(model, read.context)
	end
	return model
end
readModel = probe("read item", readModel)

local function readDetails(tooltip, data, game)
	if isSecret(data) or type(data) ~= "table" then return end
	local itemInfo = getItemInfo(tooltip, data)
	local id = number(data.id)
	local shownID = type(itemInfo) == "string" and tonumber(itemInfo:match("item:(%d+)")) or number(itemInfo)
	if id and id ~= shownID then itemInfo = id end
	local model = { link = itemInfo }
	if ns.option("disenchant") and ns.hasData("disenchant") then
		local itemType = game.itemType(itemInfo)
		if itemType and itemType.classID then
			model.disenchant = ns.disenchantFor(itemType.classID, getQuality(itemInfo, data, game),
				getLevel(itemInfo, game), itemType.equipLoc, itemType.id, game)
		end
	end
	return model
end
readDetails = probe("read item details", readDetails)

local function fitAtlases(text, size)
	if type(text) ~= "string" then return text end
	size = math.floor((size or 12) + .5)
	return (text:gsub("|A:([^:|]+)[^|]*|a", function(atlas)
		return "|A:" .. atlas .. ":" .. size .. ":" .. size .. ":0:0|a"
	end))
end
ui.fitAtlases = fitAtlases

local function fittedRows(rows, style)
	local fitted = {}
	for index, row in ipairs(rows or {}) do
		local copy = {}
		for key, value in pairs(row) do copy[key] = value end
		copy.left = fitAtlases(row.left, style.size)
		fitted[index] = copy
	end
	return fitted
end

local function inactiveStyle(style)
	return setmetatable({ color = false }, { __index = style })
end

local function drawRows(panel, rows, y, style, color)
	local inactive = inactiveStyle(style)
	for _, row in ipairs(rows) do
		y = drawRow(panel, row, y, row.inactive and inactive or style, color)
	end
	return y
end

local SOCKET_ICON_GAP = 4
local GEM_COLOR = { .90, .85, .74 }
local FRAME_ASPECT, FRAMED_ICON = 18 / 12, 10 / 12

local function socketIconSize(style)
	return math.floor((style.size or 12) * 1.25 + .5)
end

local function socketArtWidth(row, style)
	if row.frame then return math.floor(socketIconSize(style) * FRAME_ASPECT + .5) end
	if row.icon then return socketIconSize(style) end
	return 0
end

local function socketIndent(row, style)
	local indent = row.indent or 0
	local art = socketArtWidth(row, style)
	if art > 0 then indent = indent + art + SOCKET_ICON_GAP end
	return indent
end

local function socketTexture(panel, y, x, width, height, style, sublevel, row)
	local top = y + (style.size + 2 - height) / 2
	local texture = acquireTexture(panel, nil, sublevel)
	texture:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -ui.snap(panel, top))
	texture:SetSize(width, height)
	if row.desaturated and texture.SetDesaturated then texture:SetDesaturated(true) end
	return texture
end

local function socketsWidth(panel, sockets, style)
	local need = 0
	for _, row in ipairs(sockets) do
		need = math.max(need, rowWidth(panel, row, style) + socketIndent(row, style))
	end
	return need
end

local function drawSockets(panel, sockets, y, style)
	for _, row in ipairs(sockets) do
		local x, size = pad(panel) + (row.indent or 0), socketIconSize(style)
		local width = socketArtWidth(row, style)
		if row.icon then
			local iconSize = row.frame and math.floor(size * FRAMED_ICON + .5) or size
			local icon = socketTexture(panel, y, x + (width - iconSize) / 2, iconSize, iconSize, style, 1, row)
			icon:SetTexture(row.icon)
			local coords = row.iconCoords
			if coords and icon.SetTexCoord then icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
		end
		if row.frame and socketTexture(panel, y, x, width, size, style, 2, row).SetAtlas then
			socketTexture(panel, y, x, width, size, style, 2, row):SetAtlas(row.frame)
		end
		y = drawRow(panel, row, y, style, GEM_COLOR, socketIndent(row, style), 3)
	end
	return y
end

local function markerIndent(panel, style)
	if not ns.option("statMarkers") then return 0 end
	return MARKER_SIZE + measureStyled(panel, "a  a", style) - measureStyled(panel, "aa", style)
end

local function drawMarked(panel, list, y, style, color, marker, numbers)
	local hang = markerIndent(panel, style)
	local width = panel.width - 2 * pad(panel) - hang
	for _, row in ipairs(list) do
		local text, rowStyle, rowColor = row.left, style, color
		if row.inactive then
			text, rowStyle, rowColor = util.uncolored(text), inactiveStyle(style), row.color
		elseif numbers then
			text = ns.Stats.styleEffect(text, ns.option("statColors"))
		end
		if row.place and not row.inactive then
			local first, last = text:find(row.place, 1, true)
			if first then
				text = text:sub(1, first - 1) .. "|cff" .. util.hex(ns.Palette.roles.place) .. row.place .. "|r"
					.. text:sub(last + 1)
			end
		end
		local stands = row.onHit and MARKED.onHit or row.use and MARKED.use
		if row.note then
			if not row.inactive then text, rowColor = row.left, row.color or color end
		elseif hang > 0 then
			local shown = stands and stands[1] or marker
			if row.inactive then shown = ns.Stats.tintedMarker(shown, row.color) end
			styledAt(panel, shown, pad(panel), y, hang, rowStyle, rowColor)
		elseif stands then
			text = (stands[2] or "") .. text
		end
		y = y + styledAt(panel, text, pad(panel) + hang, y, width, rowStyle, rowColor) + 3
	end
	return y
end

local function drawEffects(panel, list, y, style, color)
	for index, row in ipairs(list) do
		if row.apart and index > 1 then y = y + APART_SPACE end
		if row.use or row.note then
			y = drawMarked(panel, { row }, y, style, color, nil, true)
		elseif row.inactive then
			y = drawRow(panel, row, y, inactiveStyle(style), color)
		else
			y = drawRow(panel, row, y, style, color, row.indent)
		end
	end
	return y
end

local function footerText(row)
	if row.right ~= "" then return row.left .. " " .. row.right end
	return row.left
end

local function shownFooterRight(model)
	if ns.option("sellPrice") then return model.footerRight end
	local rows = {}
	for _, row in ipairs(model.footerRight) do
		if not row.sellPrice then rows[#rows + 1] = row end
	end
	return rows
end

local function damageText(text)
	return ns.Stats.styleDamage(text, ns.option("statColors"))
end

local function weaponText(model)
	local text = damageText(model.weaponDamage)
	if model.weaponSpeed then text = text .. "  \194\183  " .. model.weaponSpeed end
	return text
end

local function swapsDamage(model)
	return ns.option("swapDamage") and model.weaponDamage ~= nil and model.weaponDps ~= nil
end

local function valueWords(text, first, last)
	local before, gap = text:sub(1, first - 1):match("^(.-)(%s*)$")
	local space, after = text:sub(last + 1):match("^(%s*)(.*)$")
	local function dim(words) return words ~= "" and "|cff" .. LABEL_COLOR .. words .. "|r" or "" end
	return dim(before) .. gap .. "|cff" .. VALUE_COLOR .. text:sub(first, last) .. "|r" .. space .. dim(after)
end

local function leadDamage(model)
	local text = damageText(model.weaponDamage)
	if text ~= model.weaponDamage then return text end
	local low, high = type(DAMAGE_TEMPLATE_WITH_SCHOOL) == "string" and unformat(util.trim(text), DAMAGE_TEMPLATE_WITH_SCHOOL) or nil
	if not low and type(DAMAGE_TEMPLATE) == "string" then low, high = unformat(util.trim(text), DAMAGE_TEMPLATE) end
	if not (low and high and tostring(high):match("^%d[%d%.,]*$")) then return text end
	local first = text:find(low, 1, true)
	local _, last = text:find(high, first and first + #low or 1, true)
	if not (first and last) then return text end
	return valueWords(text, first, last)
end

local SMALL_COLOR, SMALL_NUMBER = { .62, .65, .70 }, "BBC2CB"

local function brightened(text, value)
	local first, last
	if value then first, last = text:find(value, 1, true) end
	if not first then return text end
	return text:sub(1, first - 1) .. "|cff" .. SMALL_NUMBER .. value .. "|r" .. text:sub(last + 1)
end

local function rateText(model)
	local dpsLabel = strGlobal(DAMAGE_PER_SECOND, L["Damage per Second"])
	local text = "|cff" .. SMALL_NUMBER .. model.weaponDps .. "|r " .. dpsLabel
	if not model.weaponSpeed then return text end
	local speedVal = type(formats.weaponSpeed) == "string" and unformat(model.weaponSpeed, formats.weaponSpeed) or nil
	return text .. "  \194\183  " .. brightened(model.weaponSpeed, speedVal)
end

local function armorText(model, row, index)
	local armorLabel = strGlobal(ARMOR, "Armor")
	local text = row.value and valueLabel(row.value, armorLabel) or row.left
	if index ~= 1 or not model.block then return text end
	local first, last = model.block:find(model.blockValue, 1, true)
	local block = first and valueWords(model.block, first, last) or model.block
	return text .. "  \194\183  " .. block
end

local function setCountStyle(setName)
	local style = {}
	for field, value in pairs(setName) do style[field] = value end
	style.size = math.max(8, setName.size - 3)
	if not setName.customFont then style.font = bodyFont("item") end
	return style
end

local DISENCHANT_GREY = { .55, .53, .50 }
local DISENCHANT_TEXT = { .88, .84, .76 }

local function disenchantHeading(result)
	local row = { left = strGlobal(ROLL_DISENCHANT, L["Disenchant"]),
		right = util.fill(L["Requires %s %s"], ns.Locale.skillName("Enchanting"), result.skill) }
	if not result.player then
		row.rightColor = DISENCHANT_GREY
	elseif result.player < result.skill then
		row.rightColor = UNUSABLE_COLOR
	end
	return row
end

local function disenchantRows(result)
	local rows = {}
	for _, entry in ipairs(result.rows) do
		local count = entry.count[1] == entry.count[2] and (entry.count[1] > 1 and entry.count[1] .. " " or "")
			or (entry.count[1] .. "\226\128\147" .. entry.count[2] .. " ")
		local icon = entry.icon and ("|T" .. entry.icon .. ":0|t ") or ""
		rows[#rows + 1] = {
			left = icon .. count .. (entry.name or "?"),
			right = string.format("%g%%", math.floor(entry.chance * 10 + .5) / 10),
		}
	end
	if result.value then
		rows[#rows + 1] = { left = L["Expected value"], right = formatMoney(result.value), color = DISENCHANT_GREY }
	end
	return rows
end

local CREATED_ICON = 26

local function reagentRows(model)
	local rows = {}
	for _, reagent in ipairs(model.reagents or {}) do
		local row = { left = reagent.name, right = tostring(reagent.count) }
		if reagent.have then
			row.right = reagent.have .. " / " .. reagent.count
			if reagent.have < reagent.count then row.rightColor = UNUSABLE_COLOR end
		end
		rows[#rows + 1] = row
	end
	return rows
end

local function createdUnmet(created)
	return created.levelRequirement and not created.levelRequirement.met
end

local function createdSubtitle(created)
	local parts = {}
	if created.slot and created.slot ~= "" then
		parts[#parts + 1] = createdUnmet(created) and created.slot or armorSlot(created)
	end
	if created.binding then parts[#parts + 1] = created.binding end
	if created.levelRequirement then parts[#parts + 1] = created.levelRequirement.text end
	if #parts > 0 then return table.concat(parts, " \194\183 ") end
end

local function itemIconSize(panel, badge, style)
	if not badge then return ICON_SIZE end
	return math.max(ICON_SIZE, math.ceil(measureStyled(panel, util.fill(L["iLvl %s"], 88), style)) + 8)
end

local function listWidth(panel, list, style, extra, prose)
	local need = 0
	for _, row in ipairs(list) do
		local width = rowWidth(panel, row, style)
		if prose and (not row.right or row.right == "") then width = math.min(width, PROSE_WIDTH) end
		need = math.max(need, width + extra)
	end
	return need
end

local function secondaryStyle(styles)
	return styles.secondaryStats or styles.stats
end

local function socketStyle(styles)
	return styles.gems or styles.enchants
end

local function enchantRowsOf(model, styles)
	return fittedRows(model.enchants, styles.enchants)
end

local function hasSockets(model)
	return #model.sockets > 0
end

local function hasStats(model)
	return model.weaponDps or model.weaponDamage or #model.weaponBonus > 0 or #model.armor > 0
		or #model.primary > 0 or #model.secondary > 0 or #model.equipEffects > 0 or #model.enchants > 0
		or #model.effects > 0 or #model.flavor > 0 or hasSockets(model) or model.imbues ~= nil
end

local function statsWidth(panel, model, styles)
	local need = math.max(
		listWidth(panel, model.armor, styles.armor, 0),
		listWidth(panel, model.primary, styles.stats, 0),
		listWidth(panel, model.secondary, secondaryStyle(styles), 0),
		listWidth(panel, enchantRowsOf(model, styles), styles.enchants, markerIndent(panel, styles.enchants)),
		listWidth(panel, model.imbues or {}, styles.enchants, markerIndent(panel, styles.enchants)),
		listWidth(panel, model.flavor, styles.flavor, 0, true))
	if hasSockets(model) then need = math.max(need, socketsWidth(panel, model.sockets, socketStyle(styles))) end
	for _, row in ipairs(model.equipEffects) do
		need = math.max(need, math.min(measureStyled(panel, row.left, styles.equipEffects), PROSE_WIDTH)
			+ markerIndent(panel, styles.equipEffects))
	end
	for _, row in ipairs(model.effects) do
		need = math.max(need, listWidth(panel, { row }, styles.effects,
			row.use and markerIndent(panel, styles.effects) or 0, true))
	end
	local swapped = swapsDamage(model)
	local dpsLabel = strGlobal(DAMAGE_PER_SECOND, L["Damage per Second"])
	if model.weaponDps then
		need = math.max(need, measureStyled(panel, swapped and leadDamage(model)
			or valueLabel(model.weaponDps, dpsLabel), styles.dps))
	end
	if model.weaponDamage then
		need = math.max(need, measureStyled(panel, swapped and rateText(model) or weaponText(model), styles.damage) + 7)
	end
	for _, bonus in ipairs(model.weaponBonus) do
		need = math.max(need, measureStyled(panel, damageText(bonus), styles.damage) + 7)
	end
	if model.block then need = math.max(need, measureStyled(panel, armorText(model, model.armor[1], 1), styles.armor)) end
	return need
end

local function setWidth(panel, model, styles)
	local countWidth = measureStyled(panel, model.setCount or "", setCountStyle(styles.setName))
	return math.max(measureStyled(panel, model.setName, styles.setName) + math.max(45, countWidth + COLUMN_GAP),
		listWidth(panel, model.setItems, styles.setItems, 20),
		listWidth(panel, model.setBonuses, styles.setBonuses, 3, true))
end

local function createdWidth(panel, created, styles)
	local need = math.max(measureStyled(panel, created.name, styles.createdName) + CREATED_ICON + 8,
		statsWidth(panel, created, styles), created.setName and setWidth(panel, created, styles) or 0)
	local subtitle = createdSubtitle(created)
	if subtitle then
		need = math.max(need, math.min(measureStyled(panel, subtitle, styles.subtitle), PROSE_WIDTH) + CREATED_ICON + 8)
	end
	return need
end

-- Broken, half worn, and whole; visual bar width & color interpolation.
local DURABILITY_COLORS = { { 1, .34, .28 }, { .95, .76, .30 }, { .45, .80, .40 } }
local DURABILITY_BAR_WIDTH, DURABILITY_BAR_HEIGHT, DURABILITY_BAR_GAP = 72, 6, 8
local DURABILITY_MARKER = "|T" .. ART .. "marker-anvil:11:11:0:-1:32:32:0:32:0:32:200:210:225|t"

local function durabilityColor(current, maximum)
	local ratio = maximum > 0 and math.max(0, math.min(1, current / maximum)) or 0
	local from, to = DURABILITY_COLORS[1], DURABILITY_COLORS[2]
	if ratio >= .5 then from, to, ratio = DURABILITY_COLORS[2], DURABILITY_COLORS[3], ratio - .5 end
	ratio = ratio * 2
	return { from[1] + (to[1] - from[1]) * ratio, from[2] + (to[2] - from[2]) * ratio,
		from[3] + (to[3] - from[3]) * ratio }
end

local function durabilityMode()
	local mode = ns.option("durabilityStyle", "item")
	if mode == "bar" or mode == "text" or mode == "icon" then return mode end
	return ns.option("durabilityAsIcon") and "icon" or "bar"
end

local function durabilityText(durability)
	local current, maximum = durability[1], durability[2]
	local mode = durabilityMode()
	local colored = "|cff" .. util.hex(durabilityColor(current, maximum))
	if mode == "bar" then
		return colored .. current .. "|r |cff9E9485/ " .. maximum .. "|r"
	elseif mode == "icon" then
		return DURABILITY_MARKER .. " " .. colored .. current .. " / " .. maximum .. "|r"
	end
	local text = type(DURABILITY_TEMPLATE) == "string" and util.fill(DURABILITY_TEMPLATE, "\1", "\2") or ""
	local first, last = text:find("\1", 1, true), text:find("\2", 1, true)
	if not (first and last and first < last) then return colored .. current .. " / " .. maximum .. "|r" end
	return text:sub(1, first - 1) .. colored .. current .. text:sub(first + 1, last - 1) .. maximum .. "|r"
		.. text:sub(last + 1)
end

local function footerWidth(panel, model, footerRight, style)
	local need = 0
	local mode = durabilityMode()
	for index = 1, math.max(#model.footerLeft, #footerRight) do
		local left, right = model.footerLeft[index], footerRight[index]
		local leftWidth = 0
		if left and left.durability then
			leftWidth = measureStyled(panel, durabilityText(left.durability), style)
			if mode == "bar" then leftWidth = leftWidth + DURABILITY_BAR_WIDTH + DURABILITY_BAR_GAP end
		elseif left then
			leftWidth = measureStyled(panel, left.left, style)
		end
		need = math.max(need, leftWidth + COLUMN_GAP + (right and measureStyled(panel, footerText(right), style) or 0))
	end
	return need
end

local function drawStats(panel, model, styles, y)
	local inner = panel.width - 2 * pad(panel)
	local top = y
	local swapped = swapsDamage(model)
	local dpsLabel = strGlobal(DAMAGE_PER_SECOND, L["Damage per Second"])
	if model.weaponDps then
		y = drawRow(panel, {
			left = swapped and leadDamage(model) or valueLabel(model.weaponDps, dpsLabel),
			right = "",
		}, y, styles.dps, LARGE_COLOR) + 2
	end
	if model.weaponDamage or #model.weaponBonus > 0 then
		if model.weaponDamage then
			y = y + styledAt(panel, swapped and rateText(model) or weaponText(model), pad(panel) + 7, y, inner - 7,
				styles.damage, SMALL_COLOR)
		end
		for _, bonus in ipairs(model.weaponBonus) do
			y = y + 2 + styledAt(panel, damageText(bonus), pad(panel) + 7, y + 2, inner - 7, styles.damage, SMALL_COLOR)
		end
		y = y + 7
	end
	for index, row in ipairs(model.armor) do
		y = drawRow(panel, {
			left = armorText(model, row, index),
			right = row.right, rightColor = row.rightColor,
		}, y, styles.armor, LARGE_COLOR)
	end
	if #model.armor > 0 then y = y + 5 end
	y = drawRows(panel, model.primary, y, styles.stats, { .90, .85, .74 })
	local above = #model.primary > 0 or #model.armor > 0 or model.weaponDps or model.weaponDamage
		or #model.weaponBonus > 0
	local underDivider
	if (#model.secondary > 0 or #model.equipEffects > 0) and above then
		y = divider(panel, y, GOLD_RULE, ui.sectionSpace(DIVIDER_AFTER, panel))
		underDivider = y
	end
	y = drawGroup(panel, model.secondary, y, secondaryStyle(styles), { .90, .85, .74 })
	y = drawMarked(panel, model.equipEffects, y, styles.equipEffects, EQUIP_EFFECT_COLOR, STAT_MARKER, true)
	y = drawMarked(panel, enchantRowsOf(model, styles), y, styles.enchants, { .90, .85, .74 }, ENCHANT_MARKER)
	if model.imbues then y = drawMarked(panel, model.imbues, y, styles.enchants, { .90, .85, .74 }, ENCHANT_MARKER) end
	if hasSockets(model) then
		if y > top and y ~= underDivider then y = y + APART_SPACE end
		y = drawSockets(panel, model.sockets, y, socketStyle(styles))
	end
	if #model.effects > 0 and y > top then y = y + 5 end
	y = drawEffects(panel, model.effects, y, styles.effects, { .48, .88, .48 })
	if #model.flavor > 0 then
		y = drawGroup(panel, model.flavor, y > top and y + 5 or y, styles.flavor, FLAVOR_GOLD)
	end
	return y
end

local function drawSet(panel, model, styles, y)
	local inner = panel.width - 2 * pad(panel)
	local countStyle = setCountStyle(styles.setName)
	local count = model.setCount or ""
	local countWidth = math.max(42, measureStyled(panel, count, countStyle) + 2)
	local titleHeight = styledAt(panel, model.setName, pad(panel), y, inner - countWidth - 3,
		styles.setName, { 1, .76, .18 })
	local countHeight = styledAt(panel, count, panel.width - pad(panel) - countWidth, y, countWidth,
		countStyle, { 1, .76, .18 }, "RIGHT")
	y = y + math.max(24, titleHeight + 7, countHeight + 7)
	for _, row in ipairs(model.setItems) do
		local bullet, color = "|cff756C60-  |r", { .61, .58, .54 }
		if row.active == true then
			bullet, color = "|cffD9B36A-  |r", { .94, .89, .77 }
		elseif row.active == false then
			bullet, color = "|cff4A4540-  |r", { .44, .42, .40 }
		end
		y = drawRow(panel, { left = bullet .. row.left, right = row.right }, y, styles.setItems, color, 5)
	end
	if #model.setBonuses > 0 then y = y + 7 end
	local style = styles.setBonuses
	local piecesWidth = 0
	for _, row in ipairs(model.setBonuses) do
		if row.pieces then piecesWidth = math.max(piecesWidth, measureStyled(panel, "(" .. row.pieces .. ")", style)) end
	end
	local textIndent = 3 + (piecesWidth > 0 and piecesWidth + 6 or 0)
	for _, row in ipairs(model.setBonuses) do
		local color = { .68, .65, .57 }
		if row.active == true then
			color = { .48, .88, .48 }
		elseif row.active == false then
			color = { .44, .42, .40 }
		end
		if row.pieces then
			styledAt(panel, "(" .. row.pieces .. ")", pad(panel) + 3, y, piecesWidth + 2, style, color)
		end
		y = drawRow(panel, { left = row.text or row.left, right = row.right }, y, style, color, textIndent, 5)
	end
	return y
end

local function drawCreated(panel, created, styles, y)
	local inner = panel.width - 2 * pad(panel)
	local quality = QUALITY[created.quality] or created.nameColor or QUALITY[1]
	local indent = 0
	local top = y
	if created.icon then
		local px = ui.pixel(panel)
		local border = acquireTexture(panel, nil, 0)
		border:SetPoint("TOPLEFT", panel, "TOPLEFT", pad(panel), -ui.snap(panel, y))
		border:SetSize(CREATED_ICON + 2 * px, CREATED_ICON + 2 * px)
		border:SetVertexColor(quality[1] * .8, quality[2] * .8, quality[3] * .8, 1)
		local icon = acquireTexture(panel, created.icon, 1)
		icon:SetPoint("TOPLEFT", border, "TOPLEFT", px, -px)
		icon:SetSize(CREATED_ICON, CREATED_ICON)
		if icon.SetTexCoord then icon:SetTexCoord(.08, .92, .08, .92) end
		indent = CREATED_ICON + 10
	end
	y = y + styledAt(panel, created.name, pad(panel) + indent, y, inner - indent, styles.createdName, quality) + 2
	local subtitle = createdSubtitle(created)
	if subtitle then
		y = y + styledAt(panel, subtitle, pad(panel) + indent, y, inner - indent, styles.subtitle,
			createdUnmet(created) and UNUSABLE_COLOR or { quality[1] * .5 + .5, quality[2] * .5 + .5, quality[3] * .5 + .5 }) + 2
	end
	y = math.max(y, top + CREATED_ICON + 2) + 8
	local stats = hasStats(created)
	if stats then y = drawStats(panel, created, styles, y) end
	if created.setName then
		y = drawSet(panel, created, styles, divider(panel, y, GOLD_RULE, ui.sectionSpace(stats and 11 or 0, panel)))
	end
	local footer = {}
	for _, row in ipairs(created.footerLeft) do
		if not row.durability then footer[#footer + 1] = row end
	end
	if #footer > 0 then y = drawGroup(panel, footer, y + 4, styles.footer, { .82, .78, .71 }) end
	return y
end

local function drawFooter(panel, model, footerRight, footer, y)
	local inner = panel.width - 2 * pad(panel)
	local mode = durabilityMode()
	for index = 1, math.max(#model.footerLeft, #footerRight) do
		local left = model.footerLeft[index]
		local right = footerRight[index]
		local h1, h2 = 0, 0
		local rightWidth = 0
		if right then
			local content = footerText(right)
			local color = { .88, .78, .60 }
			if right.requirement then
				color = right.met and { 1, 1, 1 } or { 1, .34, .28 }
			end
			rightWidth = math.min(measureStyled(panel, content, footer) + 2, inner * .6)
			h2 = styledAt(panel, content, panel.width - pad(panel) - rightWidth, y, rightWidth, footer, color, "RIGHT")
		end
		if left then
			if left.durability and mode == "bar" and ui.drawDurabilityBar then
				local cur, maxV = left.durability[1], left.durability[2]
				local dc = durabilityColor(cur, maxV)
				local ratio = maxV > 0 and (cur / maxV) or 0
				local barY = y + math.max(1, math.floor((footer.size + 2 - DURABILITY_BAR_HEIGHT) / 2))
				ui.drawDurabilityBar(panel, pad(panel), barY, DURABILITY_BAR_WIDTH, DURABILITY_BAR_HEIGHT,
					ratio, dc[1], dc[2], dc[3])
				local xText = pad(panel) + DURABILITY_BAR_WIDTH + DURABILITY_BAR_GAP
				h1 = styledAt(panel, durabilityText(left.durability), xText, y,
					math.max(20, inner - DURABILITY_BAR_WIDTH - DURABILITY_BAR_GAP - rightWidth - COLUMN_GAP),
					footer, left.color or { .82, .78, .71 })
			else
				h1 = styledAt(panel, left.durability and durabilityText(left.durability) or left.left, pad(panel), y,
					inner - rightWidth - COLUMN_GAP, footer, left.color or { .82, .78, .71 })
			end
		end
		y = y + math.max(h1, h2, footer.size + 2) + 4
	end
	return y
end

local function itemStyles()
	local styles = {}
	for _, element in ipairs(ns.ELEMENTS) do
		if not element.tooltipType or element.tooltipType == "shared" then
			styles[element.key] = styleOf(element.key, "item")
		end
	end
	return styles
end

local function itemView(panel, model)
	local styles = itemStyles()
	local icon = ns.option("iconItems") and model.icon or nil
	local badge = icon and ns.option("itemLevelBadge") and model.level
		and (model.equippable or model.levelLine) and util.fill(L["iLvl %s"], model.level) or nil
	local quality = QUALITY[model.quality] or model.nameColor or QUALITY[1]
	local accent = model.quest and colors.quest or quality
	local header = { { id = "title", text = model.name, style = styles.title, color = quality, gap = 4 } }
	if model.slot and model.slot ~= "" then
		header[#header + 1] = { id = "slot", text = slotLine(model), style = styles.subtitle,
			color = { quality[1] * .5 + .5, quality[2] * .5 + .5, quality[3] * .5 + .5 }, gap = 4 }
	end
	if model.arMark and ns.option("arGearSection", "item") then
		header[#header + 1] = { badges = { { model.arMark.label, model.arMark.color } }, style = styles.badge, before = 1, gap = 3 }
	end
	header[#header + 1] = { id = "binding", rows = model.header, style = styles.header, color = { .78, .72, .63 }, gap = 3 }

	local sections, sectioned = {}, false
	local function section(entry) sections[#sections + 1] = entry end
	if model.startsQuest then
		section({ separator = { space = 2 }, kind = "rows", rows = { { left = QUEST_MARK .. model.startsQuest, right = "" } },
			style = styles.effects, color = colors.quest, gap = 5 })
	end
	if hasStats(model) then
		section({ separator = { divider = GOLD_RULE }, kind = "custom",
			measure = function(p) return statsWidth(p, model, styles) end,
			draw = function(p, y) return drawStats(p, model, styles, y) end })
		sectioned = true
	end
	if model.setName then
		section({ separator = { divider = GOLD_RULE, before = sectioned and DIVIDER_AFTER or 0 }, kind = "custom",
			measure = function(p) return setWidth(p, model, styles) end,
			draw = function(p, y) return drawSet(p, model, styles, y) end })
		sectioned = true
	end
	if model.created then
		local separator = model.created.paired and { divider = GOLD_RULE, before = sectioned and DIVIDER_AFTER or 0 }
			or { caption = L["Creates"], style = styles.caption, before = sectioned and 6 or 0 }
		section({ separator = separator, kind = "custom",
			measure = function(p) return createdWidth(p, model.created, styles) end,
			draw = function(p, y) return drawCreated(p, model.created, styles, y) end })
		sectioned = true
	end
	if model.reagents then
		section({ separator = { caption = L["Reagents"], style = styles.caption, before = 4 }, kind = "rows",
			rows = reagentRows(model), style = styles.reagents, color = { .90, .85, .74 }, gap = 3 })
		sectioned = true
	end
	if model.disenchant and ns.showsDetail("disenchant", panel) then
		section({ separator = { divider = GOLD_RULE, before = sectioned and DIVIDER_AFTER or 0 }, kind = "rows",
			rows = { disenchantHeading(model.disenchant) }, style = styles.disenchant, color = FLAVOR_GOLD, gap = 4 })
		section({ kind = "rows", rows = disenchantRows(model.disenchant), style = styles.disenchant,
			color = DISENCHANT_TEXT, gap = 2 })
		sectioned = true
	end

	-- AzerothRoute structured sections (gated on both live & preview models)
	if model.arAuction and #model.arAuction > 0 and ns.option("arAuctionSection", "item") then
		section({ separator = { caption = util.upper(arL("Auction House")), style = styles.caption, before = sectioned and 6 or 0 },
			kind = "rows", rows = model.arAuction, style = styles.arAuction, color = { .90, .85, .74 }, gap = 2 })
		sectioned = true
	end
	if model.arGear and #model.arGear > 0 and ns.option("arGearSection", "item") then
		section({ separator = sectioned and { rule = EXTRAS_RULE, before = RULE_AFTER } or { divider = GOLD_RULE },
			kind = "rows", rows = model.arGear, style = styles.arGear, color = colors.detail, gap = 2 })
		sectioned = true
	end
	if model.arSources and #model.arSources > 0 and ns.option("arSourcesSection", "item") then
		section({ separator = sectioned and { rule = EXTRAS_RULE, before = RULE_AFTER } or { divider = GOLD_RULE },
			kind = "rows", rows = model.arSources, style = styles.arGear, color = colors.detail, gap = 2 })
		sectioned = true
	end
	if model.arQuests and #model.arQuests > 0 and ns.option("arQuestsSection", "item") then
		section({ separator = sectioned and { rule = EXTRAS_RULE, before = RULE_AFTER } or { divider = GOLD_RULE },
			kind = "rows", rows = model.arQuests, style = styles.arGear, color = colors.quest, gap = 2 })
		sectioned = true
	end

	local extras = ui.withID(panel, model.extras, L["Item ID: %s"], itemID(model))
	if #extras > 0 then
		section({ separator = sectioned and { rule = EXTRAS_RULE, before = RULE_AFTER } or { space = 12 }, kind = "rows",
			rows = extras, style = styles.extras, color = EXTRA_COLOR, gap = 2, wrap = true })
	end

	local footerRight = shownFooterRight(model)
	local footer
	if #model.footerLeft > 0 or #footerRight > 0 then
		footer = {
			measure = function(p) return footerWidth(p, model, footerRight, styles.footer) end,
			draw = function(p, y) return drawFooter(p, model, footerRight, styles.footer, y) end,
		}
	end
	local view = {
		tooltipType = "item",
		questItem = model.quest,
		color = accent,
		tint = (model.quest or (model.quality or 1) >= 2) and accent or nil,
		icon = icon,
		iconSize = itemIconSize(panel, badge, styles.badge),
		badge = badge,
		tag = model.comparison and util.upper(model.equippedWith and L["Equipped With"] or L["Equipped"]) or nil,
		header = header,
		sections = sections,
		footer = footer,
	}
	local extension = descriptor.extension
	if extension and extension.extendView then extension.extendView(view, model, { panel = panel, styles = styles }) end
	return view
end

local function render(panel, tooltip, model)
	ui.renderView(panel, tooltip, itemView(panel, model))
end
render = probe("render item", render)

ui.createdItem = {
	read = function(tooltip, data, game)
		local ok, item = pcall(readModel, tooltip, data, game)
		if not ok or not item or not item.name then return end
		item.name, item.extras = util.trim(item.name), {}
		if item.skill and not item.levelRequirement then
			item.levelRequirement = { text = item.skill.text, met = item.skill.met }
		end
		return item
	end,
	section = function(created, before)
		local styles = itemStyles()
		return { separator = { caption = L["Creates"], style = styles.caption, before = before }, kind = "custom",
			measure = function(p) return createdWidth(p, created, styles) end,
			draw = function(p, y) return drawCreated(p, created, styles, y) end }
	end,
}

local function details(model, context)
	local rows = {}
	if model.disenchant and ns.showsDetail("disenchant", context) then
		local heading = disenchantHeading(model.disenchant)
		heading.color = FLAVOR_GOLD
		rows[1] = heading
		for _, row in ipairs(disenchantRows(model.disenchant)) do
			row.color = row.color or DISENCHANT_TEXT
			rows[#rows + 1] = row
		end
	end
	rows[#rows + 1] = ui.idRow(context, L["Item ID: %s"], itemID(model))
	return rows
end

descriptor.read = readModel
descriptor.render = render
descriptor.key = getItemInfo
descriptor.option = "itemPanels"
descriptor.readDetails = readDetails
descriptor.details = details
descriptor.detailKeys = { "disenchant", "showIDs" }
ns.TooltipTypes[ITEM] = descriptor
