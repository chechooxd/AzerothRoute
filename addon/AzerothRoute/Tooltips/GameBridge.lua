-- AzerothRoute Pretty Tooltips — WoW API bridge, secret-value wrappers, profiler, and TooltipDataProcessor pipeline.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local addonName, _ar = ...
local ns = _ar.TT
local util = ns.util
local isSecret, readable, call, number, rgb = util.isSecret, util.readable, util.call, util.number, util.rgb
local game = {}
ns.Game = game

function game.mailAttachments(index)
	if not (GetInboxItem and GetInboxItemLink) then return {} end
	local items = {}
	for slot = 1, ATTACHMENTS_MAX_RECEIVE or 12 do
		local ok, name, id, icon, count = pcall(GetInboxItem, index, slot)
		if not ok then return end
		if isSecret(name) or isSecret(id) or isSecret(icon) or isSecret(count) then return end
		local linked, link = pcall(GetInboxItemLink, index, slot)
		if not linked or isSecret(link) then return end
		link = util.safeText(link)
		if link == "" then link = nil end
		name, id, icon, count = util.safeText(name), number(id), readable(icon), number(count)
		if name and name ~= "" and (link or id) then
			items[#items + 1] = { name = name, id = id or tonumber(link:match("item:(%d+)")),
				link = link, icon = icon, count = count }
		end
	end
	return items
end

-- Items -----------------------------------------------------------------------

function game.itemInfo(item)
	if isSecret(item) then return end
	if not (item and C_Item and C_Item.GetItemInfo) then return end
	local ok, name, link, quality, _, _, _, _, _, _, icon, price = pcall(C_Item.GetItemInfo, item)
	if not ok then return end
	return { name = readable(name), link = readable(link), quality = readable(quality), icon = readable(icon),
		price = readable(price) }
end

function game.itemType(item)
	if isSecret(item) then return end
	if not (item and C_Item and C_Item.GetItemInfoInstant) then return end
	local ok, id, className, subClassName, equipLoc, _, classID, subClassID = pcall(C_Item.GetItemInfoInstant, item)
	if not ok or isSecret(id) or isSecret(className) or isSecret(subClassName) or isSecret(equipLoc)
		or isSecret(classID) or isSecret(subClassID) then return end
	return { id = id, className = className, subClassName = subClassName, equipLoc = equipLoc, classID = classID,
		subClassID = subClassID }
end

function game.loadItem(itemID)
	if isSecret(itemID) then return end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
end

function game.itemName(itemID)
	if not (C_Item and C_Item.GetItemNameByID) then return end
	local name = call(C_Item.GetItemNameByID, itemID)
	if type(name) == "string" then return name end
end

function game.itemIcon(item)
	if not (item and C_Item and C_Item.GetItemIconByID) then return end
	return (call(C_Item.GetItemIconByID, item))
end

function game.itemLevel(item)
	if not (item and C_Item and C_Item.GetDetailedItemLevelInfo) then return end
	return number((call(C_Item.GetDetailedItemLevelInfo, item)))
end

function game.itemCount(item)
	if not (C_Item and C_Item.GetItemCount) then return end
	return number((call(C_Item.GetItemCount, item)))
end

function game.stackCount(guid)
	if isSecret(guid) or type(guid) ~= "string" or not (C_Item and C_Item.GetItemLocation and C_Item.GetStackCount) then
		return
	end
	local ok, count = pcall(function() return C_Item.GetStackCount(C_Item.GetItemLocation(guid)) end)
	count = ok and number(count)
	if count and count > 0 then return count end
end

function game.isEquipped(link)
	if isSecret(link) then return end
	if not (link and C_Item and C_Item.IsEquippedItem) then return end
	local ok, equipped = pcall(C_Item.IsEquippedItem, link)
	if ok and not isSecret(equipped) then return equipped == true end
end

-- Queries AzerothRoute Materials/SellAdvice first, then Auctionator as fallback.
function game.auctionPrice(itemID)
	if isSecret(itemID) or type(itemID) ~= "number" then return end
	local mats = _ar and _ar.Materials
	if mats and mats.Price then
		local ok, price = pcall(mats.Price, itemID)
		price = ok and number(price)
		if price and price > 0 then return price end
	end
	local sa = _ar and _ar.SellAdvice
	if sa and sa.Suggest then
		local ok, each, lowest = pcall(sa.Suggest, itemID)
		if ok then
			local p = number(lowest) or number(each)
			if p and p > 0 then return p end
		end
	end
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.GetAuctionPriceByItemID) then return end
	local ok, price = pcall(api.GetAuctionPriceByItemID, "AzerothRoute", itemID)
	price = ok and number(price)
	if price and price > 0 then return price end
end

-- Spells ----------------------------------------------------------------------

function game.spellIcon(spellID)
	if isSecret(spellID) or type(spellID) ~= "number" then return end
	local getter = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
	if not getter then return end
	local ok, icon = pcall(getter, spellID)
	if ok and not isSecret(icon) and icon then return icon end
end

function game.spellName(spellID)
	if isSecret(spellID) or type(spellID) ~= "number" then return end
	local getter = C_Spell and C_Spell.GetSpellName or GetSpellInfo
	if not getter then return end
	local ok, name = pcall(getter, spellID)
	if ok and not isSecret(name) and type(name) == "string" then return name end
end

function game.spellDescription(spellID)
	if isSecret(spellID) or type(spellID) ~= "number" then return end
	local getter = C_Spell and C_Spell.GetSpellDescription or GetSpellDescription
	if not getter then return end
	local ok, text = pcall(getter, spellID)
	if ok and not isSecret(text) and type(text) == "string" and text ~= "" then return text end
end

function game.localSpellName(spellID, english)
	if (GetLocale and GetLocale() or "enUS") == "enUS" then return english end
	return game.spellName(spellID) or english
end

local scanner
function game.spellTooltip(spellID)
	if isSecret(spellID) or type(spellID) ~= "number" then return end
	if not scanner then
		scanner = CreateFrame("GameTooltip", "AzerothRouteTooltipSpellScanner", UIParent, "GameTooltipTemplate")
		scanner.prettyTooltipScanner = true
	end
	local ok, data = pcall(function()
		scanner:SetOwner(UIParent, "ANCHOR_NONE")
		scanner:SetSpellByID(spellID)
		return scanner:GetTooltipData()
	end)
	if ok and not isSecret(data) and type(data) == "table" then return scanner, data end
end

-- Weapons ---------------------------------------------------------------------

local WEAPON_SLOTS = { [16] = 1, [17] = 2, [18] = 3 }

local function weaponEnchants(slot)
	if not (C_Item and C_Item.GetWeaponEnchantInfo) then return end
	local ok, enchants = pcall(C_Item.GetWeaponEnchantInfo, WEAPON_SLOTS[slot] - 1)
	if not ok or isSecret(enchants) or type(enchants) ~= "table" then return end
	local list = {}
	for _, enchant in ipairs(enchants) do
		if not isSecret(enchant) and type(enchant) == "table" and readable(enchant.hasEnchant) then
			local id, left = number(enchant.enchantID), number(enchant.timeLeft)
			if id then
				list[#list + 1] = { enchantID = id, remaining = left and left / 1000,
					charges = number(enchant.charges) }
			end
		end
	end
	return list
end

function game.weaponImbues(slot)
	if isSecret(slot) or not WEAPON_SLOTS[slot] then return {} end
	return weaponEnchants(slot) or { game.weaponImbue(slot) }
end

function game.weaponImbue(slot)
	if isSecret(slot) or not WEAPON_SLOTS[slot] then return end
	local id, left, charges
	if C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo then
		local ok, info = pcall(C_PaperDollInfo.GetTemporaryEnchantmentInfo, slot)
		if not ok or isSecret(info) or type(info) ~= "table" then return end
		id, left, charges = number(info.enchantID), number(info.remainingTimeMs), number(info.chargesRemaining)
	elseif GetWeaponEnchantInfo then
		local values = util.pack(pcall(GetWeaponEnchantInfo))
		if not values[1] then return end
		local first = 2 + (WEAPON_SLOTS[slot] - 1) * 4
		if not readable(values[first]) then return end
		left, charges, id = number(values[first + 1]), number(values[first + 2]), number(values[first + 3])
	end
	if not id then return end
	return { enchantID = id, remaining = left and left / 1000, charges = charges }
end

function game.slotIcon(slot)
	if isSecret(slot) or not GetInventoryItemTexture then return end
	local ok, icon = pcall(GetInventoryItemTexture, "player", slot)
	if ok and not isSecret(icon) and icon then return icon end
end

-- Macros ----------------------------------------------------------------------

function game.macro(name)
	if isSecret(name) or not GetMacroInfo or type(name) ~= "string" then return end
	local _, icon, body = call(GetMacroInfo, name)
	if type(body) ~= "string" then return end
	return { icon = icon, body = body }
end

function game.macroShowing(dataType, id)
	if isSecret(dataType) or isSecret(id) then return end
	local isItem = Enum and Enum.TooltipDataType and dataType == Enum.TooltipDataType.Item
	local shows = isItem and GetMacroItem or GetMacroSpell
	if not (GetNumMacros and shows and GetMacroInfo) or type(id) ~= "number" then return end
	local account, character = call(GetNumMacros)
	local indices = {}
	for index = 1, number(account) or 0 do indices[#indices + 1] = index end
	local offset = MAX_ACCOUNT_MACROS or 120
	for index = offset + 1, offset + (number(character) or 0) do indices[#indices + 1] = index end
	for _, index in ipairs(indices) do
		local found
		if isItem then
			local _, link = call(shows, index)
			found = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
		else
			found = number((call(shows, index)))
		end
		if found == id then
			local name, _, body = call(GetMacroInfo, index)
			if type(body) == "string" and body:lower():match("^%s*#showtooltip") then return name end
		end
	end
end

-- The pet bar -----------------------------------------------------------------

function game.petAction(name)
	if isSecret(name) or not GetPetActionInfo or type(name) ~= "string" then return end
	for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
		local ok, slotName, icon, isToken, isActive, autocastAllowed, autocastEnabled = pcall(GetPetActionInfo, slot)
		slotName, icon, isToken = readable(slotName), readable(icon), readable(isToken)
		if ok and type(slotName) == "string" then
			if isToken then slotName, icon = _G[slotName] or slotName, _G[icon] or icon end
			if slotName == name then
				local autocast
				if readable(autocastAllowed) then autocast = readable(autocastEnabled) == true end
				return { icon = icon, active = readable(isActive) == true, autocast = autocast }
			end
		end
	end
end

-- The player ------------------------------------------------------------------

function game.playerLevel()
	if not UnitLevel then return end
	return number((call(UnitLevel, "player")))
end

function game.bindLocation()
	if not GetBindLocation then return end
	return util.safeText((call(GetBindLocation)))
end

function game.spellDamage(school)
	if not GetSpellBonusDamage then return end
	return number((call(GetSpellBonusDamage, school)))
end

function game.spellHealing()
	if not GetSpellBonusHealing then return end
	return number((call(GetSpellBonusHealing)))
end

function game.knowsSpell(spellID)
	if not IsPlayerSpell then return false end
	return call(IsPlayerSpell, spellID) == true
end

function game.hasAura(spellID)
	local getter = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
	if not getter then return false end
	return call(getter, spellID) ~= nil
end

function game.talentRank(nodeID)
	if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetNodeInfo) then return 0 end
	local configID = call(C_ClassTalents.GetActiveConfigID)
	local info = configID and call(C_Traits.GetNodeInfo, configID, nodeID)
	if type(info) ~= "table" then return 0 end
	return number(info.activeRank) or number(info.currentRank) or 0
end

function game.spellManaCost(_spellID) end

function game.globalCooldown()
	return 1.5
end

function game.skill(key)
	if isSecret(key) then return end
	local names = {}
	for _, name in ipairs(ns.Locale.skillNames(key)) do names[name] = true end
	if GetNumSkillLines and GetSkillLineInfo then
		for index = 1, number((call(GetNumSkillLines))) or 0 do
			local skillName, isHeader, _, rank = call(GetSkillLineInfo, index)
			if not isHeader and names[skillName] and type(rank) == "number" then return rank end
		end
	end
	if GetProfessions and GetProfessionInfo then
		local found = util.pack(pcall(GetProfessions))
		for position = 2, found[1] and found.n or 1 do
			local index = found[position]
			if not isSecret(index) and index ~= nil then
				local skillName, _, rank = call(GetProfessionInfo, index)
				if names[skillName] and type(rank) == "number" then return rank end
			end
		end
	end
end

-- Units -----------------------------------------------------------------------

function game.unitExists(unit) return call(UnitExists, unit) end
function game.unitGUID(unit) return call(UnitGUID, unit) end
function game.unitToken(guid) return UnitTokenFromGUID and call(UnitTokenFromGUID, guid) or nil end
function game.unitName(unit) return (call(UnitName, unit)) end
function game.unitIsUnit(unit, other) return call(UnitIsUnit, unit, other) end
function game.unitIsPlayer(unit) return call(UnitIsPlayer, unit) end
function game.unitLevel(unit) return call(UnitEffectiveLevel or UnitLevel, unit) end
function game.unitClass(unit) return call(UnitClass, unit) end
function game.unitRace(unit) return call(UnitRace, unit) end
function game.unitGuild(unit) return call(GetGuildInfo, unit) end
function game.unitFaction(unit) return call(UnitFactionGroup, unit) end
function game.unitIsAFK(unit) return call(UnitIsAFK, unit) end
function game.unitIsDND(unit) return call(UnitIsDND, unit) end
function game.unitCreatureType(unit) return call(UnitCreatureType, unit) end
function game.unitCreatureFamily(unit) return UnitCreatureFamily and call(UnitCreatureFamily, unit) or nil end
function game.unitClassification(unit) return call(UnitClassification, unit) end
function game.unitIsPVP(unit) return call(UnitIsPVP, unit) end
function game.unitIsDead(unit) return call(UnitIsDeadOrGhost, unit) end
function game.unitReaction(unit, other) return call(UnitReaction, unit, other) end
function game.unitIsTapDenied(unit) return call(UnitIsTapDenied, unit) end
function game.unitIsPlayerControlled(unit) return UnitPlayerControlled and call(UnitPlayerControlled, unit) == true or false end
function game.unitIsOtherPlayersPet(unit) return UnitIsOtherPlayersPet and call(UnitIsOtherPlayersPet, unit) == true or false end
function game.petLoyalty() return GetPetLoyalty and util.safeText(call(GetPetLoyalty)) or nil end
function game.petHappiness()
	if not GetPetHappiness then return end
	return call(GetPetHappiness)
end
function game.petFoodTypes()
	if not GetPetFoodTypes then return nil end
	local ok, a, b, c, d = pcall(GetPetFoodTypes)
	if not ok or isSecret(a) or type(a) ~= "string" then return nil end
	local list = { a }
	for _, x in ipairs({ b, c, d }) do
		if type(x) == "string" and not isSecret(x) and x ~= "" then list[#list + 1] = x end
	end
	return table.concat(list, ", ")
end
function game.classSpecs(_classID) end

function game.classColor(classFile)
	if not isSecret(classFile) and classFile and RAID_CLASS_COLORS then return rgb(RAID_CLASS_COLORS[classFile]) end
end

local watching
function game.customClassColor(classFile)
	local colors = CUSTOM_CLASS_COLORS
	if isSecret(classFile) or not classFile or isSecret(colors) or type(colors) ~= "table" then return end
	if not watching and type(colors.RegisterCallback) == "function" then
		watching = pcall(colors.RegisterCallback, colors, function()
			ns.settingsVersion = (ns.settingsVersion or 0) + 1
		end)
	end
	local ok, color = pcall(function() return rgb(colors[classFile]) end)
	if ok then return color end
end

function game.difficultyColor(level)
	if isSecret(level) or type(level) ~= "number" or not GetQuestDifficultyColor then return end
	return rgb((call(GetQuestDifficultyColor, level)))
end

-- Auras -----------------------------------------------------------------------

function game.aura(unit, which, filter, byInstance)
	if isSecret(unit) or isSecret(which) or isSecret(filter) or isSecret(byInstance) then return end
	if not C_UnitAuras then return end
	local ok, aura
	if byInstance and C_UnitAuras.GetAuraDataByAuraInstanceID then
		ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, which)
	elseif C_UnitAuras.GetAuraDataByIndex then
		ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, which, filter)
	end
	if ok and not isSecret(aura) and type(aura) == "table" then return aura end
end

-- Quests ----------------------------------------------------------------------

function game.questName(questID)
	if isSecret(questID) then return end
	if not (C_QuestLog and (C_QuestLog.GetTitleForQuestID or C_QuestLog.GetQuestInfo)) then return end
	local name = call(C_QuestLog.GetTitleForQuestID or C_QuestLog.GetQuestInfo, questID)
	if type(name) == "string" and name ~= "" then return name end
	if C_QuestLog.RequestLoadQuestByID then pcall(C_QuestLog.RequestLoadQuestByID, questID) end
end

function game.questCompleted(questID)
	if C_QuestLog then return call(C_QuestLog.IsQuestFlaggedCompleted, questID) == true end
end

function game.onQuest(questID)
	if C_QuestLog then return call(C_QuestLog.IsOnQuest, questID) == true end
end

function game.questLevel(questID)
	if not (C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetInfo) then return end
	local index = call(C_QuestLog.GetLogIndexForQuestID, questID)
	if type(index) ~= "number" then return end
	local info = call(C_QuestLog.GetInfo, index)
	if type(info) == "table" then
		local level = number(info.level)
		if level and level > 0 then return level end
	end
end

-- Art -------------------------------------------------------------------------

function game.atlasInfo(name)
	if not (C_Texture and C_Texture.GetAtlasInfo) then return end
	local info = call(C_Texture.GetAtlasInfo, name)
	if type(info) ~= "table" then return end
	local safe = {}
	for _, key in ipairs({ "file", "width", "height", "leftTexCoord", "rightTexCoord", "topTexCoord", "bottomTexCoord" }) do
		local value = readable(info[key])
		if value == nil then return end
		if key ~= "file" and type(value) ~= "number" then return end
		if key == "file" and type(value) ~= "number" and type(value) ~= "string" then return end
		safe[key] = value
	end
	if safe.width > 0 and safe.height > 0 then return safe end
end

-- Other addons ----------------------------------------------------------------

function game.addonInstalled(addon)
	if isSecret(addon) then return false end
	if not C_AddOns then return false end
	if C_AddOns.DoesAddOnExist then
		local okEx, exists = pcall(C_AddOns.DoesAddOnExist, addon)
		if okEx and not isSecret(exists) and exists == false then return false end
	end
	if C_AddOns.GetAddOnInfo then
		local ok, name, _, _, _, reason = pcall(C_AddOns.GetAddOnInfo, addon)
		return ok and not isSecret(name) and not isSecret(reason) and name ~= nil and reason ~= "MISSING"
	end
	if C_AddOns.DoesAddOnExist then
		local okEx, exists = pcall(C_AddOns.DoesAddOnExist, addon)
		return okEx and not isSecret(exists) and exists == true or false
	end
	return false
end

function game.questieText(phrase)
	local modules = QuestieLoader and QuestieLoader._modules
	local l10n = type(modules) == "table" and modules.l10n
	if l10n then
		local ok, text = pcall(l10n, phrase)
		if ok and not isSecret(text) and type(text) == "string" then return text end
	end
	return phrase
end

-- The profiler ------------------------------------------------------------------

local profiler = { on = false }
ns.Profiler = profiler
local EXIT = "ptip <"
local children = {}

function profiler.reset()
	profiler.calls, profiler.self, profiler.total, profiler.max = {}, {}, {}, {}
	profiler.depth, profiler.work = 0, 0
	profiler.frames, profiler.slotStart, profiler.slotWork, profiler.slotData = nil, nil, 0, 0
end
profiler.reset()

local function finish(name, marked, start, level, ok, ...)
	local elapsed = debugprofilestop() - start
	local mark = profiler.mark
	if marked and mark then mark(EXIT) end
	profiler.depth = level - 1
	local calls, total, own = profiler.calls, profiler.total, profiler.self
	calls[name] = (calls[name] or 0) + 1
	total[name] = (total[name] or 0) + elapsed
	own[name] = (own[name] or 0) + elapsed - children[level]
	if elapsed > (profiler.max[name] or 0) then profiler.max[name] = elapsed end
	if level > 1 then
		children[level - 1] = children[level - 1] + elapsed
	else
		profiler.work = profiler.work + elapsed
		profiler.slotWork = profiler.slotWork + elapsed
	end
	if not ok then error((...), 0) end
	return ...
end

function profiler.probe(name, fn)
	local event = ("ptip " .. name):sub(1, 47)
	return function(...)
		if not profiler.on then return fn(...) end
		local level = profiler.depth + 1
		profiler.depth = level
		children[level] = 0
		local marked = profiler.mark ~= nil
		if marked then profiler.mark(event) end
		local start = debugprofilestop()
		return finish(name, marked, start, level, pcall(fn, ...))
	end
end

function profiler.tally(name)
	if profiler.on then profiler.calls[name] = (profiler.calls[name] or 0) + 1 end
end

function profiler.frame()
	local now, frames = debugprofilestop(), profiler.frames
	if profiler.slotStart and frames then
		local count = frames.n + 1
		frames.n = count
		frames.interval[count] = now - profiler.slotStart
		frames.work[count] = profiler.slotWork
		frames.data[count] = profiler.slotData
	end
	profiler.slotStart, profiler.slotWork, profiler.slotData = now, 0, 0
end

function profiler.startFrames()
	profiler.frames = { n = 0, interval = {}, work = {}, data = {} }
	profiler.slotStart, profiler.slotWork, profiler.slotData = nil, 0, 0
end

function profiler.stopFrames()
	local frames = profiler.frames
	profiler.frames, profiler.slotStart = nil, nil
	return frames
end

local function handover(tooltip)
	if isSecret(tooltip) or type(tooltip) ~= "table" or tooltip.prettyTooltipScanner then return end
	profiler.slotData = profiler.slotData + 1
	local name = call(tooltip.GetName, tooltip)
	profiler.tally(type(name) == "string" and name:find("ShoppingTooltip%d$") and "data: comparison" or "data: main")
end

local ENGINE_METRICS = { "CountTimeOver1Ms", "CountTimeOver5Ms", "CountTimeOver10Ms", "CountTimeOver50Ms" }

local function engine()
	local api = C_AddOnProfiler
	if isSecret(api) or type(api) ~= "table" or call(api.IsEnabled) ~= true then return end
	return api
end

function profiler.engineAvailable() return engine() ~= nil end

function profiler.canMeasure()
	local api = engine()
	return api ~= nil and type(api.MeasureCall) == "function" and type(api.AddMeasuredCallEvent) == "function"
end

function profiler.engineMetrics()
	local api, metrics = engine(), Enum and Enum.AddOnProfilerMetric
	if not api or isSecret(metrics) or type(metrics) ~= "table" then return end
	local values = { game = {}, addons = {}, own = {} }
	for _, metric in ipairs(ENGINE_METRICS) do
		local id = readable(metrics[metric])
		if id ~= nil then
			values.game[metric] = number((call(api.GetApplicationMetric, id)))
			values.addons[metric] = number((call(api.GetOverallMetric, id)))
			values.own[metric] = number((call(api.GetAddOnMetric, addonName, id)))
		end
	end
	return values
end

function profiler.busiestAddOns(count)
	local api, metrics = engine(), Enum and Enum.AddOnProfilerMetric
	if not api or isSecret(metrics) or type(metrics) ~= "table" then return {} end
	local results = call(api.GetTopKAddOnsForMetric, readable(metrics.RecentAverageTime), count)
	local busiest = {}
	for _, result in ipairs(type(results) == "table" and results or {}) do
		local name = not isSecret(result) and type(result) == "table" and util.safeText(result.addOnName)
		local value = name and number(result.metricValue)
		if value then busiest[#busiest + 1] = { name = name, ms = value } end
	end
	return busiest
end

function profiler.measure(fn, ...)
	local api = engine()
	if not (api and profiler.canMeasure()) then return nil, "the game's profiler is unavailable" end
	local ok, results = pcall(api.MeasureCall, fn, ...)
	if not ok then return nil, util.safeText(results) or "restricted" end
	if isSecret(results) or type(results) ~= "table" or not number(results.elapsedMilliseconds)
		or not number(results.allocatedBytes) then
		return nil, "the game's profiler returned no timing"
	end
	return results
end

function profiler.startEvents()
	local api = engine()
	profiler.mark = api and type(api.AddMeasuredCallEvent) == "function" and api.AddMeasuredCallEvent or nil
	return profiler.mark ~= nil
end

function profiler.stopEvents() profiler.mark = nil end

function profiler.addEvents(events, scopes)
	if isSecret(events) or type(events) ~= "table" then return false end
	local stack, depth, ms, bytes = {}, 0, 0, 0
	for _, event in ipairs(events) do
		local name = not isSecret(event) and type(event) == "table" and util.safeText(event.name)
		local at, allocated = name and number(event.elapsedMilliseconds), name and number(event.allocatedBytes)
		if name and at and allocated and name:sub(1, 5) == "ptip " then
			if name == EXIT then
				local open = stack[depth]
				if not open then return false end
				stack[depth], depth = nil, depth - 1
				local spent, used = at - open.at, allocated - open.allocated
				local scope = scopes[open.name]
				if not scope then
					scope = { calls = 0, ms = 0, self = 0, bytes = 0, selfBytes = 0 }
					scopes[open.name] = scope
				end
				scope.calls, scope.ms, scope.bytes = scope.calls + 1, scope.ms + spent, scope.bytes + used
				scope.self = scope.self + spent - open.childMs
				scope.selfBytes = scope.selfBytes + used - open.childBytes
				local parent = stack[depth]
				if parent then
					parent.childMs, parent.childBytes = parent.childMs + spent, parent.childBytes + used
				else
					ms, bytes = ms + spent, bytes + used
				end
			else
				depth = depth + 1
				stack[depth] = { name = name:sub(6), at = at, allocated = allocated, childMs = 0, childBytes = 0 }
			end
		end
	end
	return depth == 0, ms, bytes
end

-- The tooltip processor --------------------------------------------------------

local processor = {}
ns.Processor = processor

local ORDER = { "wording", "panel", "details", "cursor" }
local RANK = {}
for rank, stage in ipairs(ORDER) do RANK[stage] = rank end

local byType = {}
local onKeys = {}
local watcher

local function run(handler, ...)
	local ok, failure = pcall(handler, ...)
	if ok then return end
	local report = geterrorhandler and geterrorhandler()
	if report then report(failure) else error(failure, 0) end
end

local function insert(list, stage, handler)
	assert(RANK[stage], "unknown stage " .. tostring(stage))
	list[#list + 1] = { stage = stage, rank = RANK[stage], handler = handler }
	table.sort(list, function(a, b) return a.rank < b.rank end)
end

function processor.available()
	local tdp = rawget(_G, "TooltipDataProcessor")
	return type(tdp) == "table" and type(tdp.AddTooltipPostCall) == "function"
end

function processor.onData(stage, dataType, handler)
	local list = byType[dataType]
	if not list then
		list = {}
		byType[dataType] = list
		local tdp = rawget(_G, "TooltipDataProcessor")
		if type(tdp) == "table" and type(tdp.AddTooltipPostCall) == "function" then
			tdp.AddTooltipPostCall(dataType, function(tooltip, data)
				if profiler.frames or profiler.on then handover(tooltip) end
				if processor.watcher then processor.watcher(tooltip, data) end
				if ns.suspended or not ns.option("enabled") then return end
				for _, entry in ipairs(list) do run(entry.handler, tooltip, data) end
			end)
		end
	end
	insert(list, stage, profiler.probe(stage .. " data", handler))
end

function processor.onKey(stage, handler)
	if not watcher then
		watcher = CreateFrame("Frame")
		watcher:RegisterEvent("MODIFIER_STATE_CHANGED")
		watcher:SetScript("OnEvent", function(_, _, key)
			if ns.suspended or not ns.option("enabled") then return end
			for _, entry in ipairs(onKeys) do run(entry.handler, key) end
		end)
	end
	insert(onKeys, stage, profiler.probe(stage .. " key", handler))
end

function processor.stages(dataType)
	local names = {}
	for index, entry in ipairs(byType[dataType] or {}) do names[index] = entry.stage end
	return names
end
