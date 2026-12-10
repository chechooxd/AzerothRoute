-- Off-spec gear upgrade tooltip line (odd/tasks/zygor-more.md S5, S7). Original AzerothRoute code (GPL-3.0-only).
-- Its words in the client's language: English is the key, the other languages are the LOCALES table below, applied
-- to ns.L at load.
--
-- A dropdown in Options (gear.offSpec.<CLASS>, default "none") picks a second specialization for the character's
-- class. When an item tooltip shows (Gear/Tooltip.lua) and the item is NOT an upgrade for the main spec, compares
-- it against the character's equipped gear using the off-spec's own weights (Gear.WeightsFor directly: no Forever
-- Leveling BiS and no talent stat additions) and adds one line: "Off-spec (<spec>)   +N% upgrade · <Slot>".
-- Adds no bag arrows and changes neither Gear.IsUpgrade nor Gear.FillsEmptySlot.
--
--   Gear.OffSpecSpec() -> key, label | nil
--   Gear.CompareOffSpec(link) -> result | nil
--   Gear.OffSpecLine(link) -> left, right, r, g, b | nil
--   Gear.OffSpecLocales() -> LOCALES

local ADDON, ns = ...
local Gear = ns.Gear or {}
ns.Gear = Gear
local L = ns.L

local LOCALES = {
	es = {
		["Off-spec (%s)"] = "Otra espec (%s)",
		["Off-spec"] = "Otra espec",
		["A second specialization to check on item tooltips. When an item is not an upgrade for your main spec, the tooltip shows whether it upgrades this one. Does not add bag arrows."] = "Una segunda especialización para comprobar en la descripción de los objetos. Cuando un objeto no mejora tu especialización principal, la descripción muestra si mejora esta. No añade flechas en las bolsas.",
	},
	deDE = {
		["Off-spec (%s)"] = "Nebenspezialisierung (%s)",
		["Off-spec"] = "Nebenspezialisierung",
		["A second specialization to check on item tooltips. When an item is not an upgrade for your main spec, the tooltip shows whether it upgrades this one. Does not add bag arrows."] = "Eine zweite Spezialisierung zur Prüfung in Gegenstands-Tooltips. Wenn ein Gegenstand keine Verbesserung für deine Hauptspezialisierung ist, zeigt der Tooltip, ob er diese verbessert. Fügt keine Taschenpfeile hinzu.",
	},
	frFR = {
		["Off-spec (%s)"] = "Spé secondaire (%s)",
		["Off-spec"] = "Spé secondaire",
		["A second specialization to check on item tooltips. When an item is not an upgrade for your main spec, the tooltip shows whether it upgrades this one. Does not add bag arrows."] = "Une seconde spécialisation à vérifier dans les infobulles des objets. Lorsqu'un objet n'améliore pas votre spécialisation principale, l'infobulle indique s'il améliore celle-ci. N'ajoute pas de flèches dans les sacs.",
	},
	ptBR = {
		["Off-spec (%s)"] = "Especialização secundária (%s)",
		["Off-spec"] = "Especialização secundária",
		["A second specialization to check on item tooltips. When an item is not an upgrade for your main spec, the tooltip shows whether it upgrades this one. Does not add bag arrows."] = "Uma segunda especialização para verificar nas dicas de itens. Quando um item não é melhoria para sua especialização principal, a dica mostra se ele melhora esta. Não adiciona setas nas bolsas.",
	},
	ruRU = {
		["Off-spec (%s)"] = "Вторая спец. (%s)",
		["Off-spec"] = "Вторая специализация",
		["A second specialization to check on item tooltips. When an item is not an upgrade for your main spec, the tooltip shows whether it upgrades this one. Does not add bag arrows."] = "Вторая специализация для проверки во всплывающих подсказках предметов. Когда предмет не улучшает основную специализацию, подсказка показывает, улучшает ли он эту. Стрелки в сумках не добавляются.",
	},
	koKR = {
		["Off-spec (%s)"] = "보조 특성 (%s)",
		["Off-spec"] = "보조 특성",
		["A second specialization to check on item tooltips. When an item is not an upgrade for your main spec, the tooltip shows whether it upgrades this one. Does not add bag arrows."] = "아이템 툴팁에서 확인할 두 번째 전문화입니다. 주 전문화에 업그레이드가 아닌 아이템일 때 이 전문화에 업그레이드인지 툴팁에 표시합니다. 가방 화살표는 추가하지 않습니다.",
	},
	zhCN = {
		["Off-spec (%s)"] = "副专精（%s）",
		["Off-spec"] = "副专精",
		["A second specialization to check on item tooltips. When an item is not an upgrade for your main spec, the tooltip shows whether it upgrades this one. Does not add bag arrows."] = "在物品鼠标提示中检查的第二专精。当一件物品对主专精不是提升时，鼠标提示会显示它是否提升此专精。不会在背包中显示箭头。",
	},
	zhTW = {
		["Off-spec (%s)"] = "副專精（%s）",
		["Off-spec"] = "副專精",
		["A second specialization to check on item tooltips. When an item is not an upgrade for your main spec, the tooltip shows whether it upgrades this one. Does not add bag arrows."] = "在物品滑鼠提示中檢查的第二專精。當一件物品對主專精不是提升時，滑鼠提示會顯示它是否提升此專精。不會在背包中顯示箭頭。",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if L and loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

function Gear.OffSpecLocales() return LOCALES end

local type, tonumber, ipairs, pairs, format = type, tonumber, ipairs, pairs, string.format

if Gear.CLASSES and ns.RegisterDefaults then
	local offSpec = {}
	for class in pairs(Gear.CLASSES) do offSpec[class] = "none" end
	ns.RegisterDefaults("gear", { offSpec = offSpec })
end

if not (L and Gear.WeightsFor and Gear.CompareToEquipped) then return end

local SAME = 0.05
local CACHE_CAP = 400
local EQUIPPED_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local MAIN, OFF = 16, 17
local OFFHAND_INV = { [14] = true, [22] = true, [23] = true }
local DUAL_WIELD_SPELL = 674

local eqLink, eqInfo, eqScore = {}, {}, {}
local eqDirty, eqKey = true, nil
local bagMain, bagOff = {}, {}
local bagDirty, bagKey = true, nil
local resultCache, resultCount, resultKey = {}, 0, nil

local function clearResults()
	for k in pairs(resultCache) do resultCache[k] = nil end
	resultCount, resultKey = 0, nil
end

local function clearCaches(what)
	if what ~= "bags" then eqDirty, eqKey = true, nil end
	bagDirty, bagKey = true, nil
	clearResults()
end
ns.On("GEAR_UPDATED", clearCaches)

local function tipColor(name, fr, fg, fb)
	local T = ns.Theme
	if T and T.TipColor then
		local r, g, b = T.TipColor(name)
		if r then return r, g, b end
	end
	return fr, fg, fb
end

local function specByKey(class, key)
	local meta = class and Gear.CLASSES and Gear.CLASSES[class]
	if not meta then return nil end
	for _, spec in ipairs(meta.specs) do
		if spec.key == key then return spec end
	end
	return nil
end

function Gear.OffSpecSpec()
	local p = Gear.GetPlayer and Gear.GetPlayer()
	local class = p and p.class
	if not class then return nil end
	local chosen = ns.Get("gear.offSpec." .. class)
	if not chosen or chosen == "none" then return nil end
	local spec = specByKey(class, chosen)
	if not spec then return nil end
	local mainKey = Gear.GetSpec and Gear.GetSpec()
	if chosen == mainKey then return nil end
	return spec.key, spec.label
end

local function canDualWield()
	local p = Gear.GetPlayer()
	local prof = p and p.class and Gear.PROFICIENCY and Gear.PROFICIENCY[p.class]
	if prof and prof.dualWield and (p.level or 1) >= prof.dualWield then return true end
	return Gear.Client and Gear.Client.KnowsSpell and Gear.Client.KnowsSpell(DUAL_WIELD_SPELL) and true or false
end

local function refreshEquipped(w, key)
	if not eqDirty and eqKey == key then return end
	local Client = Gear.Client
	for i = 1, #EQUIPPED_SLOTS do
		local slot = EQUIPPED_SLOTS[i]
		local link = Client.InventoryLink(slot)
		local info = link and Gear.GetItemInfo(link)
		eqLink[slot] = link or false
		eqInfo[slot] = info or false
		eqScore[slot] = info and Gear.ScoreWith(info, w, slot == OFF) or 0
	end
	eqDirty, eqKey = false, key
end

local function keepBest(t, link, s)
	if t[1] == nil or s > t[1] then
		t[3], t[4] = t[1], t[2]
		t[1], t[2] = s, link
	elseif t[3] == nil or s > t[3] then
		t[3], t[4] = s, link
	end
end

local function refreshBags(w, key)
	if not bagDirty and bagKey == key then return end
	bagDirty, bagKey = false, key
	for i = 1, 4 do bagMain[i], bagOff[i] = nil, nil end
	if not ns.Get("gear.useBags") then return end
	local Client = Gear.Client
	local p = Gear.GetPlayer()
	local dw = canDualWield()
	for b = 0, 4 do
		for s = 1, Client.BagSlots(b) do
			local link = Client.BagLink(b, s)
			local info = link and Gear.GetItemInfo(link)
			if info then
				local ok, _, minLevel = Gear.Usability(info)
				local inv = info.inv
				if ok and minLevel <= (p.level or 1) then
					if inv == 13 or inv == 21 then keepBest(bagMain, link, Gear.ScoreWith(info, w, false)) end
					if (OFFHAND_INV[inv] and (inv ~= 22 or dw)) or (inv == 13 and dw) then
						keepBest(bagOff, link, Gear.ScoreWith(info, w, true))
					end
				end
			end
		end
	end
end

local function bagBest(t, exceptLink)
	if t[1] and t[2] ~= exceptLink then return t[1] end
	return t[3] or 0
end

local function option(r, slot, old, new, empty)
	local delta = new - old
	if r.delta == nil or delta > r.delta then
		r.slot, r.old, r.new, r.delta, r.empty = slot, old, new, delta, empty and true or false
	end
end

local function compare(link, key, w)
	local info = Gear.GetItemInfo(link)
	if not info then return nil end
	local usable, reason, minLevel = Gear.Usability(info)
	local r = { usable = usable, reason = reason, minLevel = minLevel, equipped = false }
	if not usable then return r end
	refreshEquipped(w, key)
	local inv = info.inv
	local slots = Gear.SLOTS_OF[inv]
	if not slots then return nil end
	for i = 1, #slots do
		if eqLink[slots[i]] == link then
			r.equipped, r.slot = true, slots[i]
		end
	end
	local asOff = OFFHAND_INV[inv] or false
	r.score = Gear.ScoreWith(info, w, asOff)
	if r.equipped then
		r.old, r.new, r.delta = eqScore[r.slot], eqScore[r.slot], 0
	elseif inv == 11 or inv == 12 then
		local a, b = slots[1], slots[2]
		local ia, ib = eqInfo[a], eqInfo[b]
		if info.unique and ia and ia.id == info.id then
			option(r, a, eqScore[a], r.score, false)
		elseif info.unique and ib and ib.id == info.id then
			option(r, b, eqScore[b], r.score, false)
		else
			local slot = (not eqLink[a] and a) or (not eqLink[b] and b) or (eqScore[b] < eqScore[a] and b or a)
			option(r, slot, eqScore[slot], r.score, not eqLink[slot])
		end
	elseif inv == 17 then
		option(r, MAIN, eqScore[MAIN] + eqScore[OFF], r.score, not eqLink[MAIN] and not eqLink[OFF])
	elseif inv == 13 or inv == 21 or OFFHAND_INV[inv] then
		local main = eqInfo[MAIN]
		local twoHander = main and main.inv == 17
		if twoHander then refreshBags(w, key) end
		if inv == 13 or inv == 21 then
			if twoHander then
				option(r, MAIN, eqScore[MAIN], r.score + bagBest(bagOff, link), false)
			else
				option(r, MAIN, eqScore[MAIN], r.score, not eqLink[MAIN])
			end
		end
		if OFFHAND_INV[inv] or (inv == 13 and canDualWield()) then
			local asOffScore = OFFHAND_INV[inv] and r.score or Gear.ScoreWith(info, w, true)
			if twoHander then
				option(r, OFF, eqScore[MAIN], asOffScore + bagBest(bagMain, link), false)
			else
				option(r, OFF, eqScore[OFF], asOffScore, not eqLink[OFF])
			end
		end
	else
		local slot = slots[1]
		option(r, slot, eqScore[slot], r.score, not eqLink[slot])
	end
	if r.old and r.old > 0 and not r.empty then r.pct = r.delta / r.old * 100 end
	return r
end

function Gear.CompareOffSpec(link)
	if link == nil then return nil end
	local key = Gear.OffSpecSpec()
	if not key then return nil end
	local p = Gear.GetPlayer()
	local cacheTag = tostring(p.class) .. ":" .. tostring(key) .. ":" .. tostring(p.level)
	if resultKey ~= cacheTag then
		clearResults()
		resultKey = cacheTag
	end
	local hit = resultCache[link]
	if hit ~= nil then return hit or nil end
	if resultCount >= CACHE_CAP then clearResults(); resultKey = cacheTag end
	local w = Gear.WeightsFor(p.class, key, p.level)
	if not w then return nil end
	local r = compare(link, cacheTag, w)
	resultCache[link] = r or false
	resultCount = resultCount + 1
	return r
end

function Gear.OffSpecLine(link)
	local key, label = Gear.OffSpecSpec()
	if not key then return nil end
	local main = Gear.CompareToEquipped(link)
	if main and (main.equipped or main.pending) then return nil end
	if main and not main.flbis and not main.usable then return nil end
	local minUp = tonumber(ns.Get("gear.minUpgrade")) or 0
	if main and main.usable and main.delta then
		local mainUp
		if main.empty then
			mainUp = main.delta >= 0
		elseif main.flbis then
			mainUp = main.delta >= (Gear.FLB_GAIN or 0.05)
		else
			mainUp = main.delta > 0 and main.pct and main.pct >= minUp and main.pct >= SAME
		end
		if mainUp then return nil end
	end
	local off = Gear.CompareOffSpec(link)
	if not (off and off.usable and not off.equipped and off.delta) then return nil end
	local right, cr, cg, cb
	if off.empty then
		if off.delta < 0 then return nil end
		right = L["upgrade (empty slot)"]
		cr, cg, cb = tipColor("success", 0.42, 0.85, 0.6)
	else
		if off.delta <= 0 or not off.pct or off.pct < minUp or off.pct < SAME then return nil end
		local text, outsized = Gear.GainText(off.pct)
		right = outsized and text or (text .. " " .. L["upgrade"])
		cr, cg, cb = tipColor("success", 0.42, 0.85, 0.6)
	end
	if (off.minLevel or 0) > (Gear.PlayerLevel and Gear.PlayerLevel() or 0) then
		right = right .. " " .. L["at level"] .. " " .. off.minLevel
		cr, cg, cb = tipColor("warning", 0.98, 0.75, 0.3)
	end
	local slotName = off.slot and not off.empty and Gear.SlotName and Gear.SlotName(off.slot)
	if slotName then right = right .. " · " .. slotName end
	return format(L["Off-spec (%s)"], L[label or key]), right, cr, cg, cb
end
