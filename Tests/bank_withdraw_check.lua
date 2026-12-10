-- Withdrawing guide items from the bank (QoL/Bank.lua, UI/BankPanel.lua; odd/tasks/zygor-more.md S4, S7):
-- at the bank, items needed by the current step, kept guide steps or profession guide materials that sit in the
-- bank are listed in a panel beside BankFrame, withdrawn only on click (Take or Take all), never in combat.
-- Run with luajit Tests/bank_withdraw_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local function loadPack(name, namespace)
	local function loadManifest(path)
		local file = assert(io.open(path, "rb"))
		local content = file:read("*a")
		file:close()
		local directory = path:match("^(.*/)")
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
			local child = directory .. entry:gsub("\\", "/")
			if child:sub(-4) == ".lua" then
				assert(loadfile(child))(name, namespace)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end

-- Mock bags (0: 4 slots, 1: 4 slots) and bank (-1: 8 slots, 5: 4 slots).
_G.BANK_CONTAINER = -1
_G.NUM_BAG_SLOTS = 4
_G.NUM_BANKBAGSLOTS = 6
local containers = {
	[0] = { size = 4, slots = {} },
	[1] = { size = 4, slots = {} },
	[-1] = { size = 8, slots = {} },
	[5] = { size = 4, slots = {} },
}
local function link(id) return "|cffffffff|Hitem:" .. id .. "::::::::18:::::|h[Item " .. id .. "]|h|r" end

local calls = {}
local cursorItem = nil
local combat = false

_G.InCombatLockdown = function() return combat end
_G.CursorHasItem = function() return cursorItem ~= nil end
_G.ClearCursor = function()
	calls[#calls + 1] = { op = "ClearCursor" }
	cursorItem = nil
end

local function firstFreeBagSlot(bag)
	local c = containers[bag]
	if not c then return nil end
	for s = 1, c.size do if not c.slots[s] then return s end end
end

local function freeCount(bag)
	local c = containers[bag]
	if not c then return 0, 0 end
	local free = 0
	for s = 1, c.size do if not c.slots[s] then free = free + 1 end end
	return free, c.family or 0
end

local function putIntoBag(bag)
	assert(cursorItem, "PutItem with empty cursor")
	local c = containers[bag]
	local slot = c and firstFreeBagSlot(bag)
	if slot then
		c.slots[slot] = { itemID = cursorItem.itemID, stackCount = cursorItem.stackCount }
		cursorItem = nil
		return true
	end
	return false
end

_G.PutItemInBackpack = function()
	calls[#calls + 1] = { op = "PutItemInBackpack" }
	putIntoBag(0)
end
_G.PutItemInBag = function(invID)
	calls[#calls + 1] = { op = "PutItemInBag", invID = invID }
	local bag = invID - 19
	putIntoBag(bag)
end

_G.C_Container = {
	GetContainerNumSlots = function(bag) return containers[bag] and containers[bag].size or 0 end,
	GetContainerNumFreeSlots = function(bag) return freeCount(bag) end,
	ContainerIDToInventoryID = function(bag) return 19 + bag end,
	GetContainerItemInfo = function(bag, slot)
		local e = containers[bag] and containers[bag].slots[slot]
		if not e then return nil end
		return { itemID = e.itemID, stackCount = e.stackCount, hyperlink = link(e.itemID), iconFileID = 130000 + e.itemID }
	end,
	UseContainerItem = function(bag, slot)
		calls[#calls + 1] = { op = "UseContainerItem", bag = bag, slot = slot }
		local e = containers[bag] and containers[bag].slots[slot]
		if not e then return end
		if bag < 0 or bag >= 5 then
			for _, dst in ipairs({ 0, 1 }) do
				local ds = firstFreeBagSlot(dst)
				if ds then
					containers[dst].slots[ds] = { itemID = e.itemID, stackCount = e.stackCount }
					containers[bag].slots[slot] = nil
					return
				end
			end
		end
	end,
	SplitContainerItem = function(bag, slot, count)
		calls[#calls + 1] = { op = "SplitContainerItem", bag = bag, slot = slot, count = count }
		local e = containers[bag] and containers[bag].slots[slot]
		if not e or count <= 0 or count >= e.stackCount then return end
		e.stackCount = e.stackCount - count
		cursorItem = { itemID = e.itemID, stackCount = count }
	end,
}

_G.C_Item = _G.C_Item or {}
C_Item.GetItemNameByID = function(id) return "Item " .. id end
C_Item.GetItemIconByID = function(id) return 130000 + id end
C_Item.GetItemFamily = function() return 0 end
C_Item.GetItemInfo = function(id)
	if type(id) == "string" then id = tonumber(id:match("item:(%d+)")) end
	return "Item " .. tostring(id), link(id or 0), 1, 10, 1, "", "", 20
end
_G.BankFrame = CreateFrame("Frame", "BankFrame", UIParent)
_G.BankFrame:Hide()

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

local L = ns.L
local B = assert(ns.QoL.Bank, "QoL/Bank.lua must set ns.QoL.Bank")
local BP = assert(ns.UI.BankPanel, "UI/BankPanel.lua must set ns.UI.BankPanel")

assert(ns.Get("qol.bankPanel") == true, "qol.bankPanel is on by default")

local printed = {}
ns.Print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local function saidAny(text)
	for _, m in ipairs(printed) do if m:find(text, 1, true) then return true end end
	return false
end

-- Stub step, kept items and material rows.
local stepView, stepRaw = nil, nil
ns.QoL.CurrentStep = function() return stepView, stepRaw end
local kept = {}
ns.Engine.KeptItems = function() return kept end
ns.Engine.CraftsLeft = function(goal) return goal.count or 1 end
local matRows = {}
ns.Engine.MaterialRows = function() return matRows end

local function resetState()
	containers[0].slots = {}
	containers[1].slots = {}
	containers[-1].slots = {}
	containers[5].slots = {}
	calls = {}
	printed = {}
	cursorItem = nil
	combat = false
	stepView, stepRaw, kept, matRows = nil, nil, {}, {}
end

-- 1. Needed() gathers from current step open goals (including craft reagents), KeptItems and MaterialRows,
--    subtracts bags, caps by what is in bank.
stepView = {
	goals = {
		{ t = "collect", status = "active", item = 2589, count = 12 }, -- Linen Cloth: need 12, bags 4, bank 20 -> want 8
		{ t = "collect", status = "done", item = 2592, count = 5 }, -- done: ignored
		{ t = "craft", status = "active", count = 2 }, -- 2 crafts * 3 Silk Cloth (4306) = 6 needed
	},
}
stepRaw = {
	{ t = "collect", item = 2589, count = 12, itemName = "Linen Cloth" },
	{ t = "collect", item = 2592, count = 5, itemName = "Wool Cloth" },
	{ t = "craft", spell = 100, count = 2, reagents = { { item = 4306, count = 3 } } },
}
kept = { [7005] = 4, [7006] = 5 } -- 7005 in bank, 7006 not in bank
matRows = {
	{ items = { { item = 2589, need = 15, name = "Linen Cloth" }, { item = 4338, need = 10, name = "Mageweave Cloth" } } },
	{ items = { { item = 4338, need = 5, name = "Mageweave Cloth" } } }, -- summed: 15 needed total
}
-- Bags: 4 Linen (2589), 1 Silk (4306)
containers[0].slots[1] = { itemID = 2589, stackCount = 4 }
containers[0].slots[2] = { itemID = 4306, stackCount = 1 }
-- Bank: 20 Linen (2589), 4 Silk (4306), 1 Skinning Knife (7005), 10 Wool (2592 - done), 12 Mageweave (4338)
containers[-1].slots[1] = { itemID = 2589, stackCount = 20 }
containers[-1].slots[2] = { itemID = 4306, stackCount = 4 }
containers[-1].slots[3] = { itemID = 2592, stackCount = 10 }
containers[5].slots[1] = { itemID = 7005, stackCount = 1 }
containers[5].slots[2] = { itemID = 4338, stackCount = 12 }

local list = B.Needed()
local byId = {}
for _, e in ipairs(list) do byId[e.item] = e end
assert(byId[2589] and byId[2589].need == 15 and byId[2589].inBags == 4 and byId[2589].inBank == 20 and byId[2589].want == 11,
	"Linen Cloth: need 15, bags 4, bank 20, want 11")
assert(byId[4306] and byId[4306].need == 6 and byId[4306].inBags == 1 and byId[4306].inBank == 4 and byId[4306].want == 4,
	"Silk Cloth (craft reagent): need 6, bags 1, bank 4, want 4")
assert(byId[7005] and byId[7005].want == 1, "kept item in bank")
assert(byId[4338] and byId[4338].need == 15 and byId[4338].want == 12, "material rows summed and capped by bank")
assert(not byId[2592], "done step goal not listed")
assert(not byId[7006], "item not in bank not listed")

-- 2. Opening the bank opens BankPanel when needed items exist, and NEVER moves anything automatically.
_G.BankFrame:Show()
mock:Fire("BANKFRAME_OPENED")
mock:RunTimers(1)
assert(#calls == 0, "opening the bank moves nothing automatically")
local F = assert(BP.Frame(), "BankPanel frame created on BANKFRAME_OPENED")
assert(F:IsShown(), "BankPanel opens when items are needed in bank")
assert(BP.Count() == 4, "4 rows shown: " .. tostring(BP.Count()))

-- 3. Take(item, want): partial stack uses SplitContainerItem + PutItemInBackpack/PutItemInBag; full stack uses UseContainerItem.
-- Take 4 Silk (4306) which has exact stack 4 -> UseContainerItem
local moved = B.Take(4306, 4)
assert(moved == 4, "exact stack moved: " .. tostring(moved))
assert(#calls == 1 and calls[1].op == "UseContainerItem" and calls[1].bag == -1 and calls[1].slot == 2, "full stack uses UseContainerItem")
assert(containers[-1].slots[2] == nil, "bank slot emptied")

-- Take 11 Linen (2589) from stack of 20 -> SplitContainerItem(..., 11) + PutItemInBackpack/PutItemInBag
calls = {}
moved = B.Take(2589, 11)
assert(moved == 11, "partial stack moved: " .. tostring(moved))
assert(calls[1].op == "SplitContainerItem" and calls[1].count == 11, "partial stack splits 11")
assert(calls[2].op == "PutItemInBackpack" or calls[2].op == "PutItemInBag", "puts split stack into free bag slot")
assert(containers[-1].slots[1].stackCount == 9, "9 left in bank: " .. tostring(containers[-1].slots[1].stackCount))

-- 4. Combat block: Take and TakeAll refuse in combat with zero container calls.
combat = true
calls, printed = {}, {}
local resCombat, whyCombat = B.Take(4338, 5)
assert(resCombat == 0 and whyCombat == "combat" and #calls == 0, "Take blocked in combat")
local allRes, allWhy = B.TakeAll()
assert(allRes == nil and allWhy == "combat" and #calls == 0, "TakeAll blocked in combat")
assert(saidAny(L["You cannot take bank items in combat."]), "combat prints chat warning")
combat = false

-- 5. Full bags handling: when bags have no free slots, Take returns false, "full" (and clears cursor if needed).
containers[0].slots = { { itemID = 2589, stackCount = 20 }, { itemID = 2, stackCount = 1 }, { itemID = 3, stackCount = 1 }, { itemID = 4, stackCount = 1 } }
containers[1].slots = { { itemID = 5, stackCount = 1 }, { itemID = 6, stackCount = 1 }, { itemID = 7, stackCount = 1 }, { itemID = 8, stackCount = 1 } }
calls = {}
local okFull, whyFull = B.Take(4338, 12)
assert(okFull == false and whyFull == "full" and #calls == 0, "full bags refuses cleanly: " .. tostring(okFull) .. " " .. tostring(whyFull))

-- Free 1 slot in bag 1: TakeAll takes 7005 (1 slot) and then stops cleanly on 4338 ("full").
containers[1].slots[4] = nil
-- Add 7005 back? Wait: 7005 is still in bank bag 5 slot 1, 4338 in bank bag 5 slot 2.
-- Note Mageweave (4338) is first or 7005? TakeAll handles both; let's check both stop cleanly with 1 free slot.
printed = {}
local taken, skipped, msg = B.TakeAll()
assert(type(taken) == "table" and #taken == 1 and #skipped == 1 and skipped[1].why == "full",
	"TakeAll stops when bags fill up")
assert(type(msg) == "string" and msg ~= "" and saidAny(msg), "TakeAll prints summary")

-- 6. Closing bank hides panel and blocks withdrawals.
mock:Fire("BANKFRAME_CLOSED")
_G.BankFrame:Hide()
assert(not F:IsShown(), "BankPanel hides on BANKFRAME_CLOSED")
local closedRes, closedWhy = B.Take(4338, 1)
assert(closedRes == 0 and closedWhy == "closed", "Take blocked when bank is closed")

-- 7. Cursor occupied: Take refuses without touching cursor.
_G.BankFrame:Show()
mock:Fire("BANKFRAME_OPENED")
cursorItem = { itemID = 999, stackCount = 1 }
calls = {}
local curRes, curWhy = B.Take(4338, 1)
assert(curRes == 0 and curWhy == "cursor" and #calls == 0, "Take refuses when cursor has item")
cursorItem = nil
mock:Fire("BANKFRAME_CLOSED")
_G.BankFrame:Hide()

-- 8. Setting off or nothing needed: BankPanel stays hidden on BANKFRAME_OPENED.
resetState()
kept = { [7005] = 2 }
containers[5].slots[1] = { itemID = 7005, stackCount = 1 }
ns.Set("qol.bankPanel", false)
_G.BankFrame:Show()
mock:Fire("BANKFRAME_OPENED")
mock:RunTimers(1)
assert(not F:IsShown(), "qol.bankPanel off keeps BankPanel hidden")
mock:Fire("BANKFRAME_CLOSED")
_G.BankFrame:Hide()
ns.Set("qol.bankPanel", true)

resetState()
_G.BankFrame:Show()
mock:Fire("BANKFRAME_OPENED")
mock:RunTimers(1)
assert(not F:IsShown(), "no needed items keeps BankPanel hidden")
mock:Fire("BANKFRAME_CLOSED")
_G.BankFrame:Hide()

-- 9. Click row Take and TakeAll buttons on panel.
resetState()
kept = { [7005] = 2, [4338] = 3 }
containers[-1].slots[1] = { itemID = 7005, stackCount = 1 }
containers[-1].slots[2] = { itemID = 4338, stackCount = 5 }
_G.BankFrame:Show()
mock:Fire("BANKFRAME_OPENED")
mock:RunTimers(1)
assert(F:IsShown() and BP.Count() == 2, "panel shows 2 items")
local rows = BP.Rows()
rows[1].Take:Click()
mock:Fire("PLAYERBANKSLOTS_CHANGED")
mock:RunTimers(1)
assert(BP.Count() == 1, "1 item left after clicking Take: " .. tostring(BP.Count()))
F.TakeAll:Click()
mock:Fire("PLAYERBANKSLOTS_CHANGED")
mock:RunTimers(1)
assert(BP.Count() == 0, "0 items left after clicking Take all")
mock:Fire("BANKFRAME_CLOSED")
_G.BankFrame:Hide()

-- 10. Options toggle in Quality of Life > Vendors > Bags.
loadPack("AzerothRoute_Options", {})
local O = assert(ns.UI.Options, "ns.UI.Options missing")
local optCtrl
for _, c in ipairs(O.AllControls()) do
	if c.key == "qol.bankPanel" then optCtrl = c break end
end
assert(optCtrl and optCtrl.kind == "toggle" and optCtrl.page.name == L["Quality of Life"]
	and optCtrl.tab == L["Vendors"] and optCtrl.section == L["Bags"],
	"qol.bankPanel is in Quality of Life > Vendors > Bags")

-- 11. Translations: all 8 locales + esES/esMX in QoL/Bank.lua, placeholders preserved.
local locales = B.Locales()
local keys = {}
for k in pairs(locales.es) do keys[#keys + 1] = k end
assert(#keys >= 8, "Bank has translated keys: " .. #keys)
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local realGetLocale = _G.GetLocale
	_G.GetLocale = function() return loc end
	local fresh = { L = setmetatable({}, { __index = function(_, k) return k end }), QoL = { Client = ns.QoL.Client },
		RegisterDefaults = function() end, RegisterEvent = function() end, On = function() end }
	assert(loadfile(root .. "/AzerothRoute/QoL/Bank.lua"))("AzerothRoute", fresh)
	_G.GetLocale = realGetLocale
	for _, key in ipairs(keys) do
		local v = rawget(fresh.L, key)
		assert(type(v) == "string" and v ~= "" and v ~= key, loc .. " translation missing: " .. key)
		local want, got = select(2, key:gsub("%%[sd]", "")), select(2, v:gsub("%%[sd]", ""))
		assert(want == got, loc .. " keeps placeholders for: " .. key)
	end
end

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("bank_withdraw_check: OK")
os.exit(0)
