-- Gear put back after a quest item (odd/tasks/zygor-more.md S3; qol.reequip, on by default). Original AzerothRoute
-- code (GPL-3.0-only). Its words in the client's language: English is the key, the other languages are the LOCALES
-- table below, applied to ns.L at load.
--
-- When a quest has the player wear one of its items in place of regular gear (a rod or a torch to wield, a disguise),
-- what that slot held is remembered for the character: its item id and link, and its bag slot once it is there. An
-- item counts as the quest's while the current step names it (any of its goals' item), while a quest still needs it
-- (QuestDB.IsItemNeeded: an objective in the log or a quest ahead in the guide), while a quest in the log gives it
-- (QuestDB.ItemQuests and C_QuestLog.IsOnQuest), or when its item class is Quest. A two-hand quest item that also
-- empties the off hand has the off hand remembered with it.
--
-- Once it is no longer needed (none of the above holds: the quest was turned in or abandoned, the step moved past it;
-- an item of class Quest no known quest names is needed while the player has it), or it has left the character
-- altogether, the remembered item goes back on in its slot: never in combat (QoL.Secure waits for
-- PLAYER_REGEN_ENABLED), and only while it is still in the bags (else it is forgotten). The player putting anything
-- else in that slot (or the remembered item back on by hand) ends the memory. Each item put back says so in chat
-- ("Put your <item> back on."). One that does not go on within WAIT seconds is forgotten.
--
--   Reequip.Remembered(slot) -> itemID, link | nil   what goes back on in inventory slot `slot`
--
-- Client: GetInventoryItemID, GetInventoryItemLink; C_Item.EquipItemByName (ItemDocumentation), else EquipItemByName;
-- PLAYER_EQUIPMENT_CHANGED, BAG_UPDATE_DELAYED, QUEST_TURNED_IN, QUEST_REMOVED.

local ADDON, ns = ...
local L = ns.L

local LOCALES = {
	es = {
		["Put your %s back on."] = "Equipado de nuevo: %s.",
		["Put your gear back on"] = "Volver a ponerte tu equipo",
		["When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself."] = "Cuando una misión te hace empuñar un objeto de misión en lugar de tu arma u otra pieza de equipo, vuelve a ponerte lo que llevabas en cuanto la misión ya no lo necesita. Nunca en combate, ni si tú mismo te has puesto otra cosa en esa ranura.",
	},
	deDE = {
		["Put your %s back on."] = "Wieder angelegt: %s.",
		["Put your gear back on"] = "Ausrüstung wieder anlegen",
		["When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself."] = "Wenn eine Quest dich einen Questgegenstand anstelle deiner Waffe oder anderer Ausrüstung tragen lässt, wird das zuvor Getragene wieder angelegt, sobald die Quest ihn nicht mehr braucht. Nie im Kampf und nicht, wenn du selbst etwas anderes in diesen Platz angelegt hast.",
	},
	frFR = {
		["Put your %s back on."] = "Rééquipé : %s.",
		["Put your gear back on"] = "Rééquiper votre équipement",
		["When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself."] = "Quand une quête vous fait manier un objet de quête à la place de votre arme ou d'une autre pièce d'équipement, remet ce que vous portiez dès que la quête n'en a plus besoin. Jamais en combat, ni si vous avez vous-même équipé autre chose à cet emplacement.",
	},
	ptBR = {
		["Put your %s back on."] = "Equipado de novo: %s.",
		["Put your gear back on"] = "Recolocar seu equipamento",
		["When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself."] = "Quando uma missão faz você empunhar um item de missão no lugar da sua arma ou de outra peça de equipamento, coloca de volta o que você usava assim que a missão não precisar mais dele. Nunca em combate, nem se você mesmo tiver equipado outra coisa nesse espaço.",
	},
	ruRU = {
		["Put your %s back on."] = "Снова надето: %s.",
		["Put your gear back on"] = "Возвращать снаряжение",
		["When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself."] = "Когда задание заставляет взять в руки предмет задания вместо оружия или другого снаряжения, прежний предмет надевается обратно, как только задание в нём больше не нуждается. Никогда в бою и не тогда, когда вы сами надели в эту ячейку что-то другое.",
	},
	koKR = {
		["Put your %s back on."] = "다시 착용함: %s.",
		["Put your gear back on"] = "장비 다시 착용",
		["When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself."] = "퀘스트 때문에 무기나 다른 장비 대신 퀘스트 아이템을 착용하면, 퀘스트에 더 이상 필요 없어지는 즉시 원래 착용하던 것을 다시 착용합니다. 전투 중에는 하지 않으며, 그 칸에 직접 다른 것을 착용했다면 하지 않습니다.",
	},
	zhCN = {
		["Put your %s back on."] = "已重新装备：%s。",
		["Put your gear back on"] = "重新穿上装备",
		["When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself."] = "当任务要求你用任务物品替换武器或其他装备时，在任务不再需要它后，重新装备你原来穿戴的物品。战斗中不会进行；如果你自己在该栏位装备了其他物品，也不会进行。",
	},
	zhTW = {
		["Put your %s back on."] = "已重新裝備：%s。",
		["Put your gear back on"] = "重新穿上裝備",
		["When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself."] = "當任務要求你用任務物品替換武器或其他裝備時，在任務不再需要它後，重新裝備你原本穿戴的物品。戰鬥中不會進行；如果你自己在該欄位裝備了其他物品，也不會進行。",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if L and loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

local QoL = ns.QoL
if not (L and QoL and QoL.Client) then return end
local Client = QoL.Client

local type, pairs, ipairs, pcall, next, format = type, pairs, ipairs, pcall, next, string.format

ns.RegisterDefaults("qol", { reequip = true })

local Reequip = {}
QoL.Reequip = Reequip

local SLOTS = 19          -- inventory slots 1..19: everything worn
local MAIN, OFF = 16, 17  -- hand slots
local WAIT = 10           -- seconds an item put back may take to go on

local seen          -- slot -> { id, link } | false: worn at the last look; nil before the first
local pending = {}  -- slot -> true: put back, not on yet

-- Per character: slot -> { quest (the quest item's id), qslot (the slot it is worn in), id, link, bag, bagSlot }.
local function memory()
	local s = QoL.State()
	if type(s.reequip) ~= "table" then s.reequip = {} end
	return s.reequip
end

local function on() return QoL.On("reequip") end

-- The current step names the item in one of its goals.
local function stepItem(id)
	local ok, view, raw = pcall(QoL.CurrentStep)
	local goals = ok and type(view) == "table" and view.goals
	if type(goals) ~= "table" then return false end
	for g = 1, #goals do
		local gv, rg = goals[g], type(raw) == "table" and raw[g]
		if (type(rg) == "table" and rg.item == id) or (type(gv) == "table" and gv.item == id) then return true end
	end
	return false
end

local function questNeeds(id)
	local Q = ns.QuestDB
	if not (Q and type(Q.IsItemNeeded) == "function") then return false end
	local ok, needed = pcall(Q.IsItemNeeded, id)
	return ok and needed and true or false
end

-- true: a quest in the log gives or asks for the item; false: the quests that do are not in the log; nil: no known
-- quest names it.
local function questsOn(id)
	local Q = ns.QuestDB
	if not (Q and type(Q.ItemQuests) == "function") then return nil end
	local ok, list = pcall(Q.ItemQuests, id)
	if not ok or type(list) ~= "table" or #list == 0 then return nil end
	local log = C_QuestLog
	if not (log and log.IsOnQuest) then return nil end
	for _, q in ipairs(list) do
		if log.IsOnQuest(q) then return true end
	end
	return false
end

local function questClass(id) return Client.ItemClass(id) == Client.CLASS_QUEST end

-- Whether a worn item is a quest's rather than regular gear.
local function questItem(id)
	if not id then return false end
	return stepItem(id) or questNeeds(id) or questsOn(id) == true or questClass(id)
end

-- The quest item is still with the character and something still needs it.
local function stillNeeded(m)
	if Client.WornID(m.qslot) ~= m.quest and Client.ItemCount(m.quest) <= 0 then return false end
	if stepItem(m.quest) or questNeeds(m.quest) then return true end
	local log = questsOn(m.quest)
	if log then return true end
	return log == nil and questClass(m.quest)
end

-- Where the remembered item is in the bags: its remembered slot, else a copy with its link, else any copy.
local function findInBags(m)
	if m.bag and m.bagSlot then
		local info = Client.SlotInfo(m.bag, m.bagSlot)
		if info and info.itemID == m.id then return m.bag, m.bagSlot, info.hyperlink end
	end
	local fb, fs, fl
	for bag = 0, Client.NumBags() do
		for slot = 1, Client.NumSlots(bag) do
			local info = Client.SlotInfo(bag, slot)
			if info and info.itemID == m.id then
				if m.link and info.hyperlink == m.link then return bag, slot, info.hyperlink end
				if not fb then fb, fs, fl = bag, slot, info.hyperlink end
			end
		end
	end
	return fb, fs, fl
end

local function wornNow()
	local now = {}
	for slot = 1, SLOTS do
		local id = Client.WornID(slot)
		now[slot] = id and { id = id, link = GetInventoryItemLink and GetInventoryItemLink("player", slot) or nil } or false
	end
	return now
end

-- What is worn against the last look: a quest item over regular gear is remembered; the remembered item back on,
-- or something else the player put on, ends the memory.
local function look()
	local mem = memory()
	local now, before = wornNow(), seen
	seen = now
	local active = on()
	for slot = 1, SLOTS do
		local was, is = before and before[slot], now[slot]
		local wasID, isID = was and was.id, is and is.id
		local m = mem[slot]
		if m and (not before or wasID ~= isID) then
			if isID == m.id then
				mem[slot] = nil
				if pending[slot] then
					pending[slot] = nil
					ns.Print(format(L["Put your %s back on."], is.link or m.link or ("item:" .. m.id)))
				end
			elseif isID and isID ~= m.quest then
				if questItem(isID) then
					m.quest, m.qslot = isID, slot
				else
					mem[slot], pending[slot] = nil, nil
				end
			end
		elseif not m and before and active and wasID and isID and wasID ~= isID and questItem(isID) and not questItem(wasID) then
			local e = { quest = isID, qslot = slot, id = wasID, link = was.link }
			e.bag, e.bagSlot = findInBags(e)
			mem[slot] = e
		end
	end
	-- A two-hand quest item: the off hand it emptied goes back with the main hand.
	local main = mem[MAIN]
	if active and before and not mem[OFF] and main and before[OFF] and not now[OFF] and now[MAIN] and now[MAIN].id == main.quest
		and not questItem(before[OFF].id) then
		local e = { quest = main.quest, qslot = MAIN, id = before[OFF].id, link = before[OFF].link }
		e.bag, e.bagSlot = findInBags(e)
		mem[OFF] = e
	end
end

local function equip(link, slot)
	local fn = (C_Item and C_Item.EquipItemByName) or EquipItemByName
	if fn then pcall(fn, link, slot) end
end

-- Out of combat: each remembered item whose quest item is no longer needed goes back on, main hand first.
local function putBack()
	local mem = memory()
	if not on() then return end
	for slot = 1, SLOTS do
		local m = mem[slot]
		if m and not pending[slot] and not stillNeeded(m) then
			local bag, bagSlot, link = findInBags(m)
			if not bag then
				mem[slot] = nil
			else
				m.bag, m.bagSlot = bag, bagSlot
				pending[slot] = true
				ns.After(WAIT, function()
					if pending[slot] and mem[slot] == m then mem[slot] = nil end
					pending[slot] = nil
				end)
				equip(link or m.link, slot)
			end
		end
	end
end

local function check()
	local mem = memory()
	if next(mem) == nil then return end
	if not on() then
		for slot in pairs(mem) do mem[slot] = nil end
		for slot in pairs(pending) do pending[slot] = nil end
		return
	end
	QoL.Secure("reequip", putBack)
end
local checkSoon = QoL.Coalesce(check)

function Reequip.Remembered(slot)
	local m = memory()[slot]
	if not m then return nil end
	return m.id, m.link
end

ns.OnLogin(function()
	look()
	checkSoon()
end)
ns.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
	look()
	checkSoon()
end)
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_TURNED_IN", "QUEST_REMOVED" }) do
	ns.RegisterEvent(event, checkSoon)
end
QoL.OnStep(checkSoon)
ns.On("SETTING_CHANGED", function(path)
	if path == "" or path == "qol" or path == "qol.reequip" then checkSoon() end
end)
