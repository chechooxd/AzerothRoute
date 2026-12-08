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

-- 4. The tab: What to sell, a tab after the Auction House's Buy, Sell and Auctions, shows its page inside the
-- house's window; each row says its prices and verdict, and a click on an auction row puts the item in the game's
-- sell view. Another of the house's tabs takes the window back.
M.NoteSearch(12, { { price = 900, quantity = 1 } })
local modes = {}
AHF.SetDisplayMode = function(_, mode) modes[#modes + 1] = mode end
local auctionsTab = CreateFrame("Button", nil, AHF)
AHF.Tabs = { CreateFrame("Button", nil, AHF), CreateFrame("Button", nil, AHF), auctionsTab }
-- The house's own tab templates put each tab they make in its parent's Tabs (a Blizzard table the addon must not
-- write to: taint), and a frame cannot anchor to itself.
local joined
local realCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template, ...)
	local made = realCreate(kind, name, parent, template, ...)
	if parent == AHF and kind == "Button" then
		if template == "AuctionHouseFrameDisplayModeTabTemplate" or template == "AuctionHouseFrameTabTemplate" then
			table.insert(parent.Tabs, made)
			joined = true
		end
		local setPoint = made.SetPoint
		made.SetPoint = function(self, point, rel, ...)
			if rel == self then error("Cannot anchor to itself") end
			self.psAnchor = rel
			return setPoint(self, point, rel, ...)
		end
	end
	return made
end
mock:Fire("AUCTION_HOUSE_SHOW")
mock:RunTimers(1)
_G.CreateFrame = realCreate
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
mock:RunTimers(1)
local SAU = assert(ns.UI.SellAdvice, "UI/SellAdvice.lua must set UI.SellAdvice")
local tab = assert(SAU.Tab(), "the Auction House has a What to sell tab")
assert(tab.psAnchor == auctionsTab, "the tab comes after the house's own last tab, not after itself")
assert(not joined, "the tab is made with a template that leaves the house's Tabs alone")
assert(#AHF.Tabs == 3 and AHF.Tabs[3] == auctionsTab, "the house's own tab list is left as it was")
assert(tab:IsShown() and tab:GetParent() == AHF, "the tab is the house's own")
tab:Click()
local win = assert(SAU.Frame(), "no sell advice page")
assert(win:GetParent() == AHF, "the page is inside the house's window")
assert(win:IsShown() and win.psCount == 4, "the page lists the four sellable items: " .. tostring(win.psCount))
AHF:SetDisplayMode(1)
assert(not win:IsShown(), "another tab of the house hides the page")
tab:Click()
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
assert(not win:IsShown(), "the page goes with the Auction House")
mock:Fire("AUCTION_HOUSE_SHOW")
mock:RunTimers(1)
assert(not win:IsShown(), "the house opens on its own tab, not the page")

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

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("sell advice: checked")
print("OK")
os.exit(0)
