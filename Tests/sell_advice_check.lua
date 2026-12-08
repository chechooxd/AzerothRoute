-- Sell advice at the auction house (QoL/SellAdvice.lua, UI/SellAdvice.lua): the bags' items worth more at
-- auction than at a merchant, priced from the listings seen, the unpriced ones searched one at a time.
-- Run with luajit Tests/sell_advice_check.lua [generated addon directory].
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
local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
local L = ns.L
local S = assert(ns.SellAdvice, "QoL/SellAdvice.lua must set ns.SellAdvice")
local M = ns.Materials

-- The bags: { item, count, quality, bound }, the items' class and merchant price.
local slots = {
	{ 10, 20, 1 }, { 11, 1, 2 }, { 12, 1, 1 }, { 13, 1, 2, true }, { 14, 3, 0 },
	{ 15, 1, 1 }, { 16, 1, 1 }, { 17, 1, 1 }, { 18, 3, 1 }, { 10, 5, 1 },
}
local class = { [15] = 12 }
local vendor = { [10] = 13, [11] = 500, [12] = 50, [13] = 100, [14] = 7, [15] = 0, [16] = 40, [17] = 40, [18] = 0 }
_G.C_Container = {
	GetContainerNumSlots = function(bag) return bag == 0 and #slots or 0 end,
	GetContainerItemInfo = function(bag, slot)
		local s = bag == 0 and slots[slot]
		if not s then return nil end
		return { itemID = s[1], stackCount = s[2], quality = s[3], isBound = s[4] or false, hyperlink = "|Hitem:" .. s[1] .. "|h[Item " .. s[1] .. "]|h" }
	end,
}
_G.C_Item = _G.C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 0, class[id] or 2, 0 end
C_Item.GetItemInfo = function(id) return "Item " .. id, nil, 1, 10, 1, "", "", 20, "", 0, vendor[id] end
ns.QoL.Marks.Protected = function(id) return id == 16 end
ns.QuestDB.IsItemNeeded = function(id) return id == 17 end

-- Listings seen: linen at 1s each, the sword at 6s, the cheap thing at 20c.
M.NoteSearch(10, { { price = 100, quantity = 40 } })
M.NoteSearch(11, { { price = 600, quantity = 1 } })
M.NoteSearch(18, { { price = 20, quantity = 10 } })

-- 1. The bags' tradeable items, once each, auction first, then unpriced, then the merchant's.
local list, totals = S.Items()
local order = {}
for i, e in ipairs(list) do order[i] = e.item end
assert(table.concat(order, ",") == "10,12,11,18", "items and order: " .. table.concat(order, ","))
local linen = list[1]
assert(linen.count == 25 and linen.verdict == "auction", "linen: 25 in two stacks, worth auctioning")
assert(linen.each == 100 and linen.vendorEach == 13, "linen's prices each: " .. tostring(linen.each) .. " / " .. tostring(linen.vendorEach))
assert(linen.gain == (95 - 13) * 25, "the gain is the auction's take, less the house's cut, over the merchant's: " .. tostring(linen.gain))
assert(list[2].verdict == "unpriced", "no listing seen: unpriced")
assert(list[3].verdict == "vendor", "a listing barely over the merchant: sell it at the merchant")
assert(list[4].verdict == "vendor", "a gain under a silver: not worth listing")
assert(totals.auction == 95 * 25 and totals.items == 4, "totals: " .. tostring(totals.auction))

-- 2. Price my bags: one search at a time, the unpriced first, its listings recorded.
local AHF = CreateFrame("Frame", "AuctionHouseFrame")
AHF:Show()
local sent = {}
_G.C_AuctionHouse = {
	MakeItemKey = function(id) return { itemID = id } end,
	IsThrottledMessageSystemReady = function() return true end,
	SendSearchQuery = function(key) sent[#sent + 1] = key.itemID end,
	GetNumItemSearchResults = function() return 1 end,
	GetItemSearchResultInfo = function(key) return { quantity = 1, buyoutAmount = 900 } end,
}
assert(S.Scan(), "Price my bags must start at an open auction house")
mock:RunTimers(1)
assert(sent[1] == 12 and #sent == 1, "the unpriced item is searched first, alone: " .. table.concat(sent, ","))
local done, total = S.Scanning()
assert(done == 0 and total == 1, "the scan counts what is left: " .. tostring(done) .. "/" .. tostring(total))
mock:Fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = 12 })
mock:RunTimers(1)
assert(S.Scanning() == nil, "the scan ends after the last search")
list = S.Items()
assert(list[2].item == 12 and list[2].verdict == "auction" and list[2].each == 900, "the search's listing prices the item")

-- 3. A search the house never answers is passed over.
M.NoteSearch(12, {})
sent = {}
assert(S.Scan())
mock:RunTimers(1)
assert(sent[1] == 12)
mock:RunTimers(2)
assert(S.Scanning() ~= nil, "a search is waited for")
mock.now = mock.now + S.TIMEOUT + 1
mock:RunTimers(3)
assert(S.Scanning() == nil, "an unanswered search is given up after TIMEOUT seconds")

-- 4. The side panel: docked outside the Auction House on its right (no tab of its own: the house's Tabs are left
-- alone). It follows the house's views: Buy mode on its Buy view, Sell mode on a sell view, gone on Auctions. In Sell
-- mode each row says its prices and verdict, and a click on an auction row puts the item in the game's sell view.
M.NoteSearch(12, { { price = 900, quantity = 1 } })
local D = { Buy = {}, ItemBuy = {}, CommoditiesBuy = {}, ItemSell = {}, CommoditiesSell = {}, Auctions = {} }
_G.AuctionHouseFrameDisplayMode = D
AHF.SetDisplayMode = function(self, mode) self.displayMode = mode end
local tabList = { CreateFrame("Button", nil, AHF), CreateFrame("Button", nil, AHF), CreateFrame("Button", nil, AHF) }
local auctionsTab = tabList[3]
AHF.Tabs = tabList
mock:Fire("AUCTION_HOUSE_SHOW")
mock:RunTimers(1)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
local SAU = assert(ns.UI.SellAdvice, "UI/SellAdvice.lua must set UI.SellAdvice")
assert(SAU.Tab == nil, "the What to sell tab is gone: the side panel replaces it")
assert(AHF.Tabs == tabList and #AHF.Tabs == 3 and AHF.Tabs[3] == auctionsTab, "the house's own tab list is left as it was")
local win = assert(SAU.Frame(), "no side panel")
assert(win:IsShown() and SAU.Mode() == "buy", "the house opens on Buy: the panel in Buy mode")
AHF:SetDisplayMode(D.CommoditiesSell)
assert(win:IsShown() and SAU.Mode() == "sell", "a sell view: Sell mode")
assert(win.psCount == 4, "the panel lists the four sellable items: " .. tostring(win.psCount))
AHF:SetDisplayMode(D.Auctions)
assert(not win:IsShown(), "the house's Auctions view hides the panel")
AHF:SetDisplayMode(D.ItemSell)
assert(win:IsShown())
local rowsUI = SAU.Rows()
assert(rowsUI[1].Verdict.Text:GetText() == L["Auction"], "the best row says Auction")
assert(rowsUI[1].Prices:GetText():find(ns.MoneyText(100), 1, true), "a row shows the auction price each")
assert(rowsUI[4].Verdict.Text:GetText() == L["Merchant"], "a merchant row says Merchant")
assert(win.Totals:GetText():find(ns.MoneyText(95 * 25 + math.floor(900 * 0.95)), 1, true), "the totals say what the auction rows fetch: " .. win.Totals:GetText())
local posted
AHF.SetPostItem = function(_, loc) posted = loc end
_G.ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
_G.IsShiftKeyDown, _G.IsControlKeyDown, _G.IsAltKeyDown = function() return false end, function() return false end, function() return false end
rowsUI[1]:Click()
assert(posted and posted.bag == 0 and posted.slot == 1, "a click on an auction row puts its item in the sell view")
posted = nil
rowsUI[4]:Click()
assert(posted == nil, "a merchant row is not put up for auction")
local tipped
local realTip = ns.Widgets.ItemTip
ns.Widgets.ItemTip = function(_, id) tipped = id end
rowsUI[1]:GetScript("OnEnter")(rowsUI[1])
ns.Widgets.ItemTip = realTip
assert(tipped == 10, "hovering a row shows its item")
mock:Fire("AUCTION_HOUSE_CLOSED")
assert(not win:IsShown(), "the panel goes with the Auction House")
AHF.displayMode = nil
mock:Fire("AUCTION_HOUSE_SHOW")
mock:RunTimers(1)
assert(win:IsShown() and SAU.Mode() == "buy", "the house opens on its Buy view: the panel in Buy mode")

-- 5. Translations.
local realGetLocale = _G.GetLocale
_G.GetLocale = function() return "esMX" end
local esNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", esNs)
_G.GetLocale = realGetLocale
for _, text in ipairs({ "What to sell", "Price my bags", "Auction", "Merchant", "No price yet", "Auction %s", "Merchant %s",
	"At auction: %s  \194\183  At a merchant: %s", "Pricing %d of %d\226\128\166" }) do
	assert(esNs.L[text] ~= text, "esMX translation missing: " .. text)
end

-- 6. An item whose data the client has not loaded yet: no merchant price known, so no verdict but "No price yet";
-- its data is asked for, and when it comes the advice changes.
slots[#slots + 1] = { 19, 1, 1 }
vendor[19] = 30
M.NoteSearch(19, { { price = 5000, quantity = 1 } })
local loaded, requested = false, {}
local realInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function(id)
	if id == 19 and not loaded then return nil end
	return realInfo(id)
end
C_Item.RequestLoadItemDataByID = function(id) requested[#requested + 1] = id end
local function find(id)
	for _, e in ipairs((S.Items())) do if e.item == id then return e end end
end
assert(find(19).verdict == "unpriced", "an item without its merchant price is not judged: " .. tostring(find(19).verdict))
assert(requested[1] == 19, "the item's data is asked for")
local changed = 0
ns.On("SELL_ADVICE_CHANGED", function() changed = changed + 1 end)
loaded = true
mock:Fire("GET_ITEM_INFO_RECEIVED", 19, true)
assert(changed == 1, "the item's data coming in changes the advice")
mock:Fire("GET_ITEM_INFO_RECEIVED", 99, true)
assert(changed == 1, "another item's data does not")
local e19 = find(19)
assert(e19.verdict == "auction" and e19.vendorEach == 30, "then the item is judged: " .. tostring(e19.verdict))

-- 7. The suggested price: the lowest listing undercut by a step that grows with the price (over 100g: 1g; over 10g:
-- 10s; over 1g: 1s; over 10s: 10c; over 1s: 5c; else 1c), never under a copper.
local U = S.Undercut
for _, case in ipairs({
	{ 1000001, 1000001 - 10000 }, { 1000000, 1000000 - 1000 }, { 100001, 100001 - 1000 }, { 100000, 100000 - 100 },
	{ 10001, 10001 - 100 }, { 10000, 10000 - 10 }, { 1001, 1001 - 10 }, { 1000, 1000 - 5 }, { 101, 101 - 5 },
	{ 100, 99 }, { 2, 1 }, { 1, 1 },
}) do
	assert(U(case[1]) == case[2], "undercut of " .. case[1] .. ": " .. tostring(U(case[1])) .. ", not " .. case[2])
end
assert(U(nil) == nil and U(0) == nil, "no price, no undercut")
local each, lowest, source = S.Suggest(10)
assert(lowest == 100 and each == 99 and source == "search", "Suggest: the lowest listing undercut: " .. tostring(each))
assert(S.Suggest(14) == nil, "Suggest: nothing without a listing")

-- 8. An empty market (odd/tasks/auction-gaps.md, S1): no listing now, but a 15-day history. The newest full scan did
-- not see the item (its last record is older than that scan): the price is the history's high x 1.2, source "trend",
-- judged against the merchant with it and marked as without competition. One seen in the newest scan is undercut as
-- ever, a fresher search's listing wins, and an item with neither has no price.
local now = ns.Compat.Now()
local day = math.floor(now / 86400)
local function rec(lo, md, hi, t) return { min = lo, lo = lo, md = md, hi = hi, n = 5, t = t } end
ns.DB().auctionScan = { [M.House()] = { last = now - 60, days = {
	[day - 1] = { [20] = rec(800, 900, 1000, now - 86400), [21] = rec(800, 900, 1000, now - 86400), [23] = rec(800, 900, 1001, now - 86400) },
	[day] = { [22] = rec(2000, 2500, 3000, now - 60) },
} } }
for _, s in ipairs({ { 20, 1, 1 }, { 21, 1, 1 }, { 22, 1, 1 } }) do slots[#slots + 1] = s end
vendor[20], vendor[21], vendor[22] = 10, 1000, 10
local each, low, src, age = S.Suggest(20)
assert(each == 1200 and low == nil and src == "trend" and age == nil,
	"the last scan did not see it: the high x 1.2, " .. tostring(each) .. " " .. tostring(low) .. " " .. tostring(src) .. " " .. tostring(age))
assert(S.Suggest(23) == 1201, "floored: " .. tostring(S.Suggest(23)))
local e20, e21, e22 = find(20), find(21), find(22)
assert(e20.verdict == "auction" and e20.each == 1200 and e20.source == "trend" and e20.noCompetition == true and e20.age == nil,
	"judged with the trend price: " .. tostring(e20.verdict) .. " " .. tostring(e20.each) .. " " .. tostring(e20.source))
assert(e20.gain == math.floor(1200 * 0.95 - 10), "its gain: " .. tostring(e20.gain))
assert(e21.verdict == "vendor" and e21.noCompetition == true, "the trend price under the merchant's margin: vendor, " .. tostring(e21.verdict))
assert(e22.verdict == "auction" and e22.each == 2000 and e22.source == "scan" and not e22.noCompetition, "seen in the last scan: its listing")
each, low, src = S.Suggest(22)
assert(each == 1990 and low == 2000 and src == "scan", "seen in the last scan: undercut, " .. tostring(each))
assert(S.PriceFor(20) == 1200, "the sell window gets the trend price")
-- No listing at all (Materials has none) but a history: the same price.
local realPrice = M.Price
M.Price = function() return nil end
each, low, src = S.Suggest(20)
M.Price = realPrice
assert(each == 1200 and low == nil and src == "trend", "no listing, a history: " .. tostring(each))
assert(S.Suggest(24) == nil, "no listing, no history: no price")
-- A fresher search's listing beats the stale scan.
M.NoteSearch(20, { { price = 700, quantity = 1 } })
each, low, src = S.Suggest(20)
assert(each == 695 and low == 700 and src == "search", "a search's listing wins: " .. tostring(each) .. " " .. tostring(src))
e20 = find(20)
assert(e20.each == 700 and e20.source == "search" and not e20.noCompetition, "and the verdict uses it")
-- Translation of the UI's note.
_G.GetLocale = function() return "esMX" end
local esNs2 = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", esNs2)
_G.GetLocale = realGetLocale
assert(esNs2.L["No competition"] ~= "No competition", "esMX translation missing: No competition")

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("sell advice: checked")
print("OK")
os.exit(0)
