-- Bank withdrawals for the guide (odd/tasks/zygor-more.md S4, S7; qol.bankPanel, on by default). Original AzerothRoute
-- code (GPL-3.0-only). Its words in the client's language: English is the key, the other languages are the LOCALES
-- table below, applied to ns.L at load. UI/BankPanel.lua draws the panel beside BankFrame.
--
-- At the bank (BANKFRAME_OPENED), lists items that the current step's open goals, kept guide steps
-- (Engine.KeptItems), or remaining profession guide materials (Engine.MaterialRows) still need in the bags and that
-- sit in the bank. Items move ONLY on the player's click (Take or Take all), never automatically, and never in combat
-- (InCombatLockdown / UnitAffectingCombat).
--
--   Bank.IsOpen() -> bool
--   Bank.BankBags() -> { bagID, ... }
--   Bank.Needed() -> { { item, name, icon, need, inBags, inBank, want }, ... }
--   Bank.Take(item, want) -> moved | false, why ("closed" | "combat" | "cursor" | "none" | "full")
--   Bank.TakeAll() -> taken, skipped, message | nil, why
--   Bank.Locales() -> LOCALES
--   messages BANK_PANEL_SHOW, BANK_PANEL_UPDATE, BANK_PANEL_CLOSED

local ADDON, ns = ...
local L = ns.L
local QoL = ns.QoL
if not (L and QoL and QoL.Client) then return end

local LOCALES = {
	es = {
		["Bank items"] = "Objetos del banco",
		["Take"] = "Sacar",
		["Take all"] = "Sacar todo",
		["Take %d (have %d/%d  ·  %d in bank)"] = "Sacar %d (tienes %d/%d  ·  %d en banco)",
		["Nothing left to take from the bank."] = "No queda nada por sacar del banco.",
		["You cannot take bank items in combat."] = "No puedes sacar objetos del banco en combate.",
		["Your bags are full."] = "Tus bolsas están llenas.",
		["Took %d items from your bank."] = "Sacados %d objetos del banco.",
		["Took 1 item from your bank."] = "Sacado 1 objeto del banco.",
		["Could not take: %s."] = "No se pudo sacar: %s.",
		["Bank items for the guide"] = "Objetos del banco para la guía",
		["At the bank, lists the items your guide still needs that are stored in your bank, with Take and Take all buttons. Nothing moves until you click, and never in combat."] = "En el banco, muestra los objetos que tu guía aún necesita y tienes guardados, con botones para sacarlos. No mueve nada hasta que hagas clic, y nunca en combate.",
	},
	deDE = {
		["Bank items"] = "Bankgegenstände",
		["Take"] = "Nehmen",
		["Take all"] = "Alle nehmen",
		["Take %d (have %d/%d  ·  %d in bank)"] = "%d nehmen (hast %d/%d  ·  %d auf der Bank)",
		["Nothing left to take from the bank."] = "Nichts mehr von der Bank zu holen.",
		["You cannot take bank items in combat."] = "Im Kampf kannst du nichts von der Bank nehmen.",
		["Your bags are full."] = "Deine Taschen sind voll.",
		["Took %d items from your bank."] = "%d Gegenstände von der Bank geholt.",
		["Took 1 item from your bank."] = "1 Gegenstand von der Bank geholt.",
		["Could not take: %s."] = "Konnte nicht geholt werden: %s.",
		["Bank items for the guide"] = "Bankgegenstände für den Leitfaden",
		["At the bank, lists the items your guide still needs that are stored in your bank, with Take and Take all buttons. Nothing moves until you click, and never in combat."] = "Listet auf der Bank Gegenstände auf, die dein Leitfaden noch braucht und die dort liegen, mit Knöpfen zum Holen. Bewegt nichts vor deinem Klick und nie im Kampf.",
	},
	frFR = {
		["Bank items"] = "Objets de la banque",
		["Take"] = "Prendre",
		["Take all"] = "Tout prendre",
		["Take %d (have %d/%d  ·  %d in bank)"] = "Prendre %d (en stock %d/%d  ·  %d en banque)",
		["Nothing left to take from the bank."] = "Plus rien à retirer de la banque.",
		["You cannot take bank items in combat."] = "Impossible de retirer des objets en combat.",
		["Your bags are full."] = "Vos sacs sont pleins.",
		["Took %d items from your bank."] = "%d objets retirés de la banque.",
		["Took 1 item from your bank."] = "1 objet retiré de la banque.",
		["Could not take: %s."] = "Impossible de prendre : %s.",
		["Bank items for the guide"] = "Objets de banque pour le guide",
		["At the bank, lists the items your guide still needs that are stored in your bank, with Take and Take all buttons. Nothing moves until you click, and never in combat."] = "À la banque, affiche les objets dont votre guide a encore besoin qui s'y trouvent, avec des boutons pour les retirer. Rien ne bouge sans votre clic, et jamais en combat.",
	},
	ptBR = {
		["Bank items"] = "Itens do banco",
		["Take"] = "Pegar",
		["Take all"] = "Pegar tudo",
		["Take %d (have %d/%d  ·  %d in bank)"] = "Pegar %d (tem %d/%d  ·  %d no banco)",
		["Nothing left to take from the bank."] = "Não há mais nada para pegar do banco.",
		["You cannot take bank items in combat."] = "Você não pode pegar itens do banco em combate.",
		["Your bags are full."] = "Suas bolsas estão cheias.",
		["Took %d items from your bank."] = "%d itens retirados do banco.",
		["Took 1 item from your bank."] = "1 item retirado do banco.",
		["Could not take: %s."] = "Não foi possível pegar: %s.",
		["Bank items for the guide"] = "Itens do banco para o guia",
		["At the bank, lists the items your guide still needs that are stored in your bank, with Take and Take all buttons. Nothing moves until you click, and never in combat."] = "No banco, lista os itens que seu guia ainda precisa e estão guardados lá, com botões para retirá-los. Nada se move até você clicar, e nunca em combate.",
	},
	ruRU = {
		["Bank items"] = "Предметы в банке",
		["Take"] = "Взять",
		["Take all"] = "Взять всё",
		["Take %d (have %d/%d  ·  %d in bank)"] = "Взять %d (есть %d/%d  ·  %d в банке)",
		["Nothing left to take from the bank."] = "В банке больше нечего брать.",
		["You cannot take bank items in combat."] = "Нельзя брать предметы из банка в бою.",
		["Your bags are full."] = "Ваши сумки заполнены.",
		["Took %d items from your bank."] = "Взято предметов из банка: %d.",
		["Took 1 item from your bank."] = "Взят 1 предмет из банка.",
		["Could not take: %s."] = "Не удалось взять: %s.",
		["Bank items for the guide"] = "Предметы из банка для гида",
		["At the bank, lists the items your guide still needs that are stored in your bank, with Take and Take all buttons. Nothing moves until you click, and never in combat."] = "В банке показывает предметы, которые ещё нужны вашему гиду и лежат в банке, с кнопками «Взять». Ничего не перемещается без нажатия и никогда в бою.",
	},
	koKR = {
		["Bank items"] = "은행 아이템",
		["Take"] = "꺼내기",
		["Take all"] = "모두 꺼내기",
		["Take %d (have %d/%d  ·  %d in bank)"] = "%d개 꺼내기 (보유 %d/%d  ·  은행 %d)",
		["Nothing left to take from the bank."] = "은행에서 더 꺼낼 것이 없습니다.",
		["You cannot take bank items in combat."] = "전투 중에는 은행에서 꺼낼 수 없습니다.",
		["Your bags are full."] = "가방이 가득 찼습니다.",
		["Took %d items from your bank."] = "은행에서 %d개 꺼냈습니다.",
		["Took 1 item from your bank."] = "은행에서 1개 꺼냈습니다.",
		["Could not take: %s."] = "꺼내지 못함: %s.",
		["Bank items for the guide"] = "가이드용 은행 아이템",
		["At the bank, lists the items your guide still needs that are stored in your bank, with Take and Take all buttons. Nothing moves until you click, and never in combat."] = "은행에서 가이드에 아직 필요한 보관 아이템을 꺼내기 버튼과 함께 표시합니다. 클릭하기 전에는 옮기지 않으며 전투 중에는 작동하지 않습니다.",
	},
	zhCN = {
		["Bank items"] = "银行物品",
		["Take"] = "取出",
		["Take all"] = "全部取出",
		["Take %d (have %d/%d  ·  %d in bank)"] = "取出 %d（已有 %d/%d  ·  银行 %d）",
		["Nothing left to take from the bank."] = "银行里没有需要再取出的物品了。",
		["You cannot take bank items in combat."] = "战斗中无法从银行取出物品。",
		["Your bags are full."] = "你的背包已满。",
		["Took %d items from your bank."] = "已从银行取出 %d 件物品。",
		["Took 1 item from your bank."] = "已从银行取出 1 件物品。",
		["Could not take: %s."] = "无法取出：%s。",
		["Bank items for the guide"] = "指南所需银行物品",
		["At the bank, lists the items your guide still needs that are stored in your bank, with Take and Take all buttons. Nothing moves until you click, and never in combat."] = "在银行处列出指南仍然需要且存放在银行中的物品，并提供取出按钮。未点击前不会移动任何物品，战斗中也绝不操作。",
	},
	zhTW = {
		["Bank items"] = "銀行物品",
		["Take"] = "取出",
		["Take all"] = "全部取出",
		["Take %d (have %d/%d  ·  %d in bank)"] = "取出 %d（已有 %d/%d  ·  銀行 %d）",
		["Nothing left to take from the bank."] = "銀行裡沒有需要再取出的物品了。",
		["You cannot take bank items in combat."] = "戰鬥中無法從銀行取出物品。",
		["Your bags are full."] = "你的背包已滿。",
		["Took %d items from your bank."] = "已從銀行取出 %d 件物品。",
		["Took 1 item from your bank."] = "已從銀行取出 1 件物品。",
		["Could not take: %s."] = "無法取出：%s。",
		["Bank items for the guide"] = "指南所需銀行物品",
		["At the bank, lists the items your guide still needs that are stored in your bank, with Take and Take all buttons. Nothing moves until you click, and never in combat."] = "在銀行處列出指南仍然需要且存放在銀行中的物品，並提供取出按鈕。未點擊前不會移動任何物品，戰鬥中也絕不操作。",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

local Client = QoL.Client
local Compat = ns.Compat
local type, pairs, ipairs, tonumber, rawget = type, pairs, ipairs, tonumber, rawget
local floor, min, max, sort, format, concat = math.floor, math.min, math.max, table.sort, string.format, table.concat

ns.RegisterDefaults("qol", { bankPanel = true })

local Bank = {}
QoL.Bank = Bank

function Bank.Locales() return LOCALES end

local bankOpen = false

function Bank.IsOpen() return bankOpen end

local function numVal(v)
	return type(v) == "number" and v or nil
end

local function fn(f)
	if type(f) == "function" then return f end
	return nil
end

function Bank.BankBags()
	local bagIdx = rawget(_G, "Enum") and rawget(_G.Enum, "BagIndex")
	local main = (type(bagIdx) == "table" and numVal(rawget(bagIdx, "Bank"))) or numVal(rawget(_G, "BANK_CONTAINER")) or -1
	local first = (type(bagIdx) == "table" and numVal(rawget(bagIdx, "BankBag_1"))) or ((numVal(rawget(_G, "NUM_BAG_SLOTS")) or 4) + 1)
	local count = numVal(rawget(_G, "NUM_BANKBAGSLOTS")) or 6
	local out = { main }
	for bag = first, first + count - 1 do
		out[#out + 1] = bag
	end
	local unlock = fn(rawget(_G, "IsReagentBankUnlocked"))
	if unlock and unlock() then
		local reagent = (type(bagIdx) == "table" and numVal(rawget(bagIdx, "REAGENTBANK_CONTAINER")))
			or numVal(rawget(_G, "REAGENTBANK_CONTAINER")) or -3
		out[#out + 1] = reagent
	end
	return out
end

local function itemName(id, hint)
	local N = ns.Names
	local name = (N and N.Item and N.Item(id)) or (Compat and Compat.GetItemName and Compat.GetItemName(id))
	if type(name) == "string" and name ~= "" then return name end
	if type(hint) == "string" and hint ~= "" then return hint end
	return "item:" .. id
end

local function itemIcon(id)
	return Compat and Compat.ItemIcon and Compat.ItemIcon(id) or Client.ItemIcon(id)
end

local function scanContainers(bags)
	local totals, slots = {}, {}
	for _, bag in ipairs(bags) do
		for slot = 1, Client.NumSlots(bag) do
			local info = Client.SlotInfo(bag, slot)
			local id = info and Compat.Readable and Compat.Readable(info.itemID) or (info and info.itemID)
			if type(id) == "number" and id > 0 then
				local n = tonumber(Compat.Readable and Compat.Readable(info.stackCount) or info.stackCount) or 1
				if n > 0 then
					totals[id] = (totals[id] or 0) + n
					local list = slots[id]
					if not list then
						list = {}
						slots[id] = list
					end
					list[#list + 1] = { bag = bag, slot = slot, count = n }
				end
			end
		end
	end
	return totals, slots
end

local function bagIds()
	local out = {}
	for bag = 0, Client.NumBags() do out[#out + 1] = bag end
	return out
end

-- Collect itemID -> need across current step open goals, Engine.KeptItems, and remaining profession materials.
local function collectNeeds()
	local needs, hints = {}, {}
	local function wantAtLeast(id, count, hint)
		if type(id) ~= "number" or id <= 0 then return end
		count = max(1, floor(tonumber(count) or 1))
		if not needs[id] or count > needs[id] then needs[id] = count end
		if hint and not hints[id] then hints[id] = hint end
	end

	-- 1. Current step open goals (collect, buy, auction, use, accept, craft reagents).
	local ok, view, raw = pcall(QoL.CurrentStep)
	if ok and type(view) == "table" and type(view.goals) == "table" then
		local E = ns.Engine
		local craftNeeds = {}
		for g, gv in ipairs(view.goals) do
			local goal = type(raw) == "table" and raw[g] or nil
			if QoL.Open(gv) then
				local t = (type(goal) == "table" and goal.t) or (type(gv) == "table" and gv.t)
				if t == "collect" or t == "buy" or t == "auction" or t == "use" or t == "accept" then
					local id = (type(goal) == "table" and goal.item) or gv.item
					local cnt = (type(goal) == "table" and goal.count) or gv.need or gv.count or 1
					local hint = (type(goal) == "table" and goal.itemName) or gv.itemName
					wantAtLeast(id, cnt, hint)
				elseif t == "craft" then
					local reagents = (type(goal) == "table" and goal.reagents) or gv.reagents
					if type(reagents) == "table" then
						local crafts = (E and E.CraftsLeft and type(goal) == "table" and goal.spell and E.CraftsLeft(goal))
							or (type(goal) == "table" and tonumber(goal.count))
							or tonumber(gv.need) or tonumber(gv.count) or 1
						if crafts > 0 then
							for _, r in ipairs(reagents) do
								if type(r) == "table" and type(r.item) == "number" then
									local per = max(1, tonumber(r.count) or 1)
									craftNeeds[r.item] = (craftNeeds[r.item] or 0) + crafts * per
								end
							end
						end
					end
				end
			end
		end
		for id, cnt in pairs(craftNeeds) do wantAtLeast(id, cnt) end
	end

	-- 2. Kept items for upcoming guide steps.
	local E = ns.Engine
	if E and E.KeptItems then
		local kOk, kept = pcall(E.KeptItems)
		if kOk and type(kept) == "table" then
			for id in pairs(kept) do wantAtLeast(id, 1) end
		end
	end

	-- 3. Remaining profession guide materials (summed across sections).
	if E and E.MaterialRows then
		local mOk, rows = pcall(E.MaterialRows, "rest")
		if mOk and type(rows) == "table" then
			local matTotals = {}
			for _, sec in ipairs(rows) do
				for _, row in ipairs(type(sec) == "table" and type(sec.items) == "table" and sec.items or {}) do
					if type(row) == "table" and type(row.item) == "number" then
						local cnt = tonumber(row.need) or 0
						if cnt > 0 then
							matTotals[row.item] = (matTotals[row.item] or 0) + cnt
							if row.name and not hints[row.item] then hints[row.item] = row.name end
						end
					end
				end
			end
			for id, cnt in pairs(matTotals) do wantAtLeast(id, cnt) end
		end
	end

	return needs, hints
end

function Bank.Needed()
	local needs, hints = collectNeeds()
	local bagTotals = scanContainers(bagIds())
	local bankTotals = scanContainers(Bank.BankBags())
	local out = {}
	for id, need in pairs(needs) do
		local inBags = bagTotals[id] or 0
		local inBank = bankTotals[id] or 0
		local short = need - inBags
		if short > 0 and inBank > 0 then
			out[#out + 1] = {
				item = id,
				name = itemName(id, hints[id]),
				icon = itemIcon(id),
				need = need,
				inBags = inBags,
				inBank = inBank,
				want = min(short, inBank),
			}
		end
	end
	sort(out, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.item < b.item
	end)
	return out
end

local function itemFamily(item)
	local C = rawget(_G, "C_Item")
	local f = type(C) == "table" and C.GetItemFamily
	if not f then return 0 end
	local ok, fam = pcall(f, item)
	return ok and type(fam) == "number" and fam or 0
end

local function maxStackOf(item)
	local C = rawget(_G, "C_Item")
	local get = (type(C) == "table" and C.GetItemInfo) or rawget(_G, "GetItemInfo")
	if not get then return 1 end
	local ok, _, _, _, _, _, _, _, stack = pcall(get, item)
	return ok and type(stack) == "number" and stack >= 1 and stack or 1
end

local function familyAllows(bagFam, itemFam)
	bagFam = tonumber(bagFam) or 0
	if bagFam == 0 then return true end
	if itemFam <= 0 or not (_G.bit and _G.bit.band) then return false end
	return _G.bit.band(itemFam, bagFam) > 0
end

local function findFreeBag(item)
	local itemFam = itemFamily(item)
	for bag = 0, Client.NumBags() do
		local free, bagFam = Client.FreeSlots(bag)
		if free > 0 and familyAllows(bagFam, itemFam) then
			for slot = 1, Client.NumSlots(bag) do
				if not Client.SlotInfo(bag, slot) then return bag end
			end
		end
	end
	return nil
end

local function canFitStack(item, count)
	if findFreeBag(item) ~= nil then return true end
	local maxStack = maxStackOf(item)
	if maxStack <= 1 then return false end
	local room = 0
	for bag = 0, Client.NumBags() do
		for slot = 1, Client.NumSlots(bag) do
			local info = Client.SlotInfo(bag, slot)
			if info and info.itemID == item then
				local cur = tonumber(info.stackCount) or 1
				if cur < maxStack then room = room + (maxStack - cur) end
			end
		end
	end
	return room >= count
end

local function cursorBusy()
	local c = rawget(_G, "CursorHasItem")
	return c and c() and true or false
end

local function clearCursor()
	local clr = rawget(_G, "ClearCursor")
	if clr then pcall(clr) end
end

local function putInBag(dstBag)
	if dstBag == 0 then
		local put = rawget(_G, "PutItemInBackpack")
		if put then pcall(put) end
	else
		local C = rawget(_G, "C_Container")
		local toInv = type(C) == "table" and C.ContainerIDToInventoryID
		local put = rawget(_G, "PutItemInBag")
		if toInv and put then
			local inv = toInv(dstBag)
			if inv then pcall(put, inv) end
		end
	end
end

local function ready()
	if not bankOpen then return false, "closed" end
	if Compat and Compat.InCombat and Compat.InCombat() then
		ns.Print(L["You cannot take bank items in combat."])
		return false, "combat"
	end
	if cursorBusy() then return false, "cursor" end
	return true
end

function Bank.Take(item, want)
	local ok, why = ready()
	if not ok then return 0, why end
	if type(item) ~= "number" or item <= 0 then return 0, "none" end
	local _, bankSlots = scanContainers(Bank.BankBags())
	local list = bankSlots[item]
	if not list or #list == 0 then return 0, "none" end
	local C = rawget(_G, "C_Container")
	if type(C) ~= "table" then return 0, "api" end

	local left = want and floor(tonumber(want) or 0) or nil
	if left and left <= 0 then return 0, "none" end
	local moved = 0
	for _, s in ipairs(list) do
		if left and left <= 0 then break end
		if cursorBusy() then return moved > 0 and moved or 0, "cursor" end
		local take = left and min(s.count, left) or s.count
		if take >= s.count then
			if not canFitStack(item, s.count) then
				return moved > 0 and moved or false, "full"
			end
			if not C.UseContainerItem then return moved > 0 and moved or 0, "api" end
			C.UseContainerItem(s.bag, s.slot)
			if cursorBusy() then
				clearCursor()
				return moved > 0 and moved or false, "full"
			end
			moved = moved + s.count
			if left then left = left - s.count end
		else
			local dst = findFreeBag(item)
			if dst == nil then
				return moved > 0 and moved or false, "full"
			end
			if not C.SplitContainerItem then return moved > 0 and moved or 0, "api" end
			C.SplitContainerItem(s.bag, s.slot, take)
			if cursorBusy() then
				putInBag(dst)
				if cursorBusy() then
					clearCursor()
					return moved > 0 and moved or false, "full"
				end
			end
			moved = moved + take
			if left then left = left - take end
		end
	end
	return moved
end

function Bank.TakeAll()
	local ok, why = ready()
	if not ok then return nil, why end
	local list = Bank.Needed()
	local taken, skipped, totalCount = {}, {}, 0
	for _, e in ipairs(list) do
		local res, err = Bank.Take(e.item, e.want)
		if type(res) == "number" and res > 0 then
			taken[#taken + 1] = { item = e.item, name = e.name, count = res }
			totalCount = totalCount + res
		end
		if err then
			skipped[#skipped + 1] = { item = e.item, name = e.name, why = err }
			if err == "combat" or err == "closed" or err == "cursor" then break end
		end
	end
	local parts = {}
	if totalCount == 1 then
		parts[#parts + 1] = L["Took 1 item from your bank."]
	elseif totalCount > 1 then
		parts[#parts + 1] = format(L["Took %d items from your bank."], totalCount)
	end
	if #skipped > 0 then
		if skipped[1].why == "full" then
			parts[#parts + 1] = L["Your bags are full."]
		else
			local names = {}
			for i, s in ipairs(skipped) do names[i] = s.name end
			parts[#parts + 1] = format(L["Could not take: %s."], concat(names, ", "))
		end
	end
	local message = concat(parts, " ")
	if message ~= "" then ns.Print(message) end
	return taken, skipped, message
end

local function refreshOpen()
	if bankOpen then ns.Fire("BANK_PANEL_UPDATE") end
end

ns.RegisterEvent("BANKFRAME_OPENED", function()
	bankOpen = true
	ns.Fire("BANK_PANEL_SHOW")
end)
ns.RegisterEvent("BANKFRAME_CLOSED", function()
	bankOpen = false
	ns.Fire("BANK_PANEL_CLOSED")
end)
ns.RegisterEvent("PLAYERBANKSLOTS_CHANGED", refreshOpen)
ns.RegisterEvent("BAG_UPDATE_DELAYED", refreshOpen)
if QoL.OnStep then QoL.OnStep(refreshOpen) end
ns.On("SETTING_CHANGED", function(path)
	if path == "" or path == "qol" or path == "qol.bankPanel" then refreshOpen() end
end)
