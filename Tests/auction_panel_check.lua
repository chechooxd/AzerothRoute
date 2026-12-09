-- The Auction House side panel (odd/tasks/auction-zygor.md, T2: S2, S3, S7, S8, D2): docked outside the house on
-- its right, Sell mode on Blizzard's sell views, Buy mode on its buy views, hidden on the Auctions view and with the
-- house; a click on a row fills Blizzard's sell window (quantity and price, never posting) and, after the player's
-- post, the next row; a price posted unlike the suggestion is remembered; rows are hidden per character; the footer
-- runs the full scan (AuctionScan) and Price my bags.
-- Run with luajit Tests/auction_panel_check.lua [generated addon directory].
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

-- Every frame made from here on remembers its anchors.
local realCreate = _G.CreateFrame
_G.CreateFrame = function(...)
	local f = realCreate(...)
	f.psPoints = {}
	f.SetPoint = function(self, point, rel, relPoint, x, y)
		self.psPoints[#self.psPoints + 1] = { point, rel, relPoint, x, y }
	end
	f.ClearAllPoints = function(self) self.psPoints = {} end
	return f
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
for _, fn in ipairs({ "Fill", "Remembered", "Forget", "HideItem", "ShowItem", "IsHidden", "Hidden" }) do
	assert(type(S[fn]) == "function", "SellAdvice." .. fn .. " is missing")
end

-- The bags: { item, count, quality }; item 20 is gear (stacks of 1), two of it.
local slots = { { 10, 25, 1 }, { 12, 1, 1 }, { 11, 1, 2 }, { 20, 1, 3 }, { 20, 1, 3 } }
local vendor = { [10] = 13, [11] = 500, [12] = 50, [20] = 10 }
local stack = { [20] = 1 }
_G.C_Container = {
	GetContainerNumSlots = function(bag) return bag == 0 and #slots or 0 end,
	GetContainerItemInfo = function(bag, slot)
		local s = bag == 0 and slots[slot]
		if not s or s.gone then return nil end
		return { itemID = s[1], stackCount = s[2], quality = s[3], isBound = false, hyperlink = "|Hitem:" .. s[1] .. "|h[Item " .. s[1] .. "]|h" }
	end,
}
_G.C_Item = _G.C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 0, 2, 0 end
C_Item.GetItemInfo = function(id) return "Item " .. id, nil, 1, 10, 1, "", "", stack[id] or 20, "", 0, vendor[id] end
C_Item.GetItemNameByID = function(id) return "Item " .. id end
C_Item.GetItemID = function(loc) local s = loc and slots[loc.slot] return s and s[1] end
ns.QoL.Marks.Protected = function() return false end
ns.QuestDB.IsItemNeeded = function() return false end
M.NoteSearch(10, { { price = 100, quantity = 40 } })
M.NoteSearch(12, { { price = 900, quantity = 1 } })
M.NoteSearch(11, { { price = 600, quantity = 1 } })
M.NoteSearch(20, { { price = 5000, quantity = 1 } })

-- The Auction House: its display modes, its two sell windows (a quantity and a price input each), SetPostItem
-- switching to the sell view the item needs, as Blizzard's does.
local D = { Buy = {}, ItemBuy = {}, CommoditiesBuy = {}, WoWTokenBuy = {}, ItemSell = {}, CommoditiesSell = {}, WoWTokenSell = {}, Auctions = {} }
_G.AuctionHouseFrameDisplayMode = D
local AHF = CreateFrame("Frame", "AuctionHouseFrame")
local function sellWindow()
	local w = CreateFrame("Frame", nil, AHF)
	w.QuantityInput = { SetQuantity = function(_, n) w.q = n end }
	w.PriceInput = { SetAmount = function(_, p) w.p = p end }
	w:Hide()
	return w
end
local CSF, ISF = sellWindow(), sellWindow()
AHF.CommoditiesSellFrame, AHF.ItemSellFrame = CSF, ISF
AHF.SetDisplayMode = function(self, mode)
	self.displayMode = mode
	CSF:SetShown(mode == D.CommoditiesSell)
	ISF:SetShown(mode == D.ItemSell)
end
AHF.GetDisplayMode = function(self) return self.displayMode end
local postedLoc
AHF.SetPostItem = function(self, loc)
	postedLoc = loc
	self:SetDisplayMode(stack[slots[loc.slot][1]] == 1 and D.ItemSell or D.CommoditiesSell)
end
_G.ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
local tabs = { CreateFrame("Button", nil, AHF), CreateFrame("Button", nil, AHF), CreateFrame("Button", nil, AHF) }
local tabList = { tabs[1], tabs[2], tabs[3] }
AHF.Tabs = tabList

-- The house's API: searches, the full scan's replicate list, and the posts (counted: the addon never posts).
local posts = 0
local replicate = {}
local function row(item, buyout, all)
	return { "Item " .. item, 0, 1, 1, true, 1, 0, 0, 0, buyout, 0, nil, nil, "Seller", "Seller-Forever", 0, item, all ~= false }
end
_G.C_AuctionHouse = {
	MakeItemKey = function(id) return { itemID = id } end,
	IsThrottledMessageSystemReady = function() return true end,
	SendSearchQuery = function() end,
	ReplicateItems = function() end,
	GetNumReplicateItems = function() return #replicate end,
	GetReplicateItemInfo = function(i) local r = replicate[i + 1] return unpack(r, 1, 18) end,
	PostCommodity = function() posts = posts + 1 end,
	PostItem = function() posts = posts + 1 end,
}

-- The auction-buys list's data (Quests/AuctionBuys.lua's API), and the search a buy row starts.
local AB = ns.AuctionBuys
AB.On = function() return true end
AB.List = function() return { { item = 30, name = "Silk Cloth", need = 5, have = 0, count = 5, quests = { { id = 1, title = "Silk" } }, why = "farm", kills = 40 } } end
AB.Own = function() return { { item = 31, name = "Wool Cloth", need = 3, own = true } } end
M.BuyRows = function() return {} end
local searched
M.Search = function(item, count) searched = { item, count } return true end

local menuItems
ns.Widgets.ShowMenu = function(_, items) menuItems = items end
local function menuEntry(text)
	for _, it in ipairs(menuItems or {}) do if it.text == text then return it end end
end

-- 1. The house opens (on its Buy view): the panel docks outside it on its right, in Buy mode.
AHF:Show()
mock:Fire("AUCTION_HOUSE_SHOW")
mock:RunTimers(2)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
local P = assert(ns.UI.SellAdvice, "UI/SellAdvice.lua must set UI.SellAdvice")
assert(P.Tab == nil, "the What to sell tab is gone")
local F = assert(P.Frame(), "the house's opening makes the side panel")
assert(F:IsShown(), "the panel shows with the house")
assert(P.Mode() == "buy", "the house opens on Buy: the panel's Buy mode, not " .. tostring(P.Mode()))
local docked
for _, p in ipairs(F.psPoints) do
	if p[1] == "TOPLEFT" and p[2] == AHF and p[3] == "TOPRIGHT" and (p[4] or 0) >= 0 then docked = true end
	assert(not (p[2] == AHF and p[3] ~= "TOPRIGHT" and p[3] ~= "BOTTOMRIGHT"), "the panel is anchored to the house's right edge only")
end
assert(docked, "the panel's top left is at the house's top right, outside it")
assert(F:GetParent() == AHF or F:GetParent() == UIParent, "the panel is the house's or UIParent's")
local listWin = rawget(_G, "AzerothRouteAuctionBuys")
assert(not (listWin and listWin:IsShown()), "the panel takes the docked auction-buys window's place")

-- 2. Buy mode: the auction-buys list's items; a click starts the house's search for the count to buy.
local buyRows = P.BuyRows()
assert(buyRows[1]:IsShown() and buyRows[2]:IsShown(), "the quest item and the hand-added item are listed")
assert(buyRows[1].Name:GetText():find("Silk Cloth", 1, true), "a buy row names its item: " .. tostring(buyRows[1].Name:GetText()))
assert(buyRows[2].Why:GetText():find(L["Added by hand"], 1, true), "a hand-added item says so")
buyRows[1]:Click()
assert(searched and searched[1] == 30 and searched[2] == 5, "a buy row's click searches the house for the count to buy")

-- 3. The panel follows Blizzard's display modes.
AHF:SetDisplayMode(D.CommoditiesSell)
assert(F:IsShown() and P.Mode() == "sell", "a sell view: Sell mode")
AHF:SetDisplayMode(D.Auctions)
assert(not F:IsShown() and P.Mode() == nil, "the Auctions view: no panel")
AHF:SetDisplayMode(D.ItemBuy)
assert(F:IsShown() and P.Mode() == "buy", "a buy view: Buy mode")
AHF:SetDisplayMode(D.ItemSell)
assert(F:IsShown() and P.Mode() == "sell", "the item sell view: Sell mode")
assert(F.Title:GetText() == L["What to sell"], "Sell mode's title")

-- 4. Sell rows: icon, name, count, the price to sell at, the verdict chip; merchant rows last.
local function sellRow(item)
	for _, r in ipairs(P.Rows()) do
		if r:IsShown() and r.Name:GetText() == "Item " .. item then return r end
	end
end
local linen = assert(sellRow(10), "the linen row")
assert(linen.Count:GetText() == "25", "the row's count: " .. tostring(linen.Count:GetText()))
assert(linen.Price:GetText():find(ns.MoneyText(S.Suggest(10)), 1, true), "the row's price is the suggestion: " .. tostring(linen.Price:GetText()))
assert(linen.Verdict.Text:GetText() == L["Auction"], "without a trend the chip is the verdict")
assert(sellRow(11).Verdict.Text:GetText() == L["Merchant"], "a merchant row says Merchant")
assert(F.psCount == 4, "four sellable items listed: " .. tostring(F.psCount))

-- 5. The full scan from the footer: starts, shows its progress, stops on a click, says why it failed.
assert(F.FullScan.Label:GetText() == L["Full scan"], "the footer's Full scan")
replicate = {}
F.FullScan:Click()
assert(ns.AuctionScan.State() == "querying", "Full scan starts the house's scan")
assert(F.FullScan.Label:GetText() == L["Stop scan"], "while it runs the button stops it")
replicate = { row(10, 50), row(10, 60), row(10, 0, false) } -- the last still incomplete: waited for
mock.now = mock.now + 0.1
mock:Fire("REPLICATE_ITEM_LIST_UPDATE")
mock:RunTimers(1)
P.Layout()
assert(ns.AuctionScan.State() == "scanning", "the rows came")
assert(F.Status:GetText() == string.format(L["Scanning %d of %d\226\128\166"], 2, 3), "progress: " .. tostring(F.Status:GetText()))
F.FullScan:Click()
assert(ns.AuctionScan.State() == "idle" and F.FullScan.Label:GetText() == L["Full scan"], "Stop scan aborts")
replicate = {}
F.FullScan:Click()
mock.now = mock.now + ns.AuctionScan.QUERY_TIMEOUT + 1
mock:RunTimers(1)
P.Layout()
assert(ns.AuctionScan.State() == "failed", "an unanswered query fails")
assert(F.Status:GetText() == L["The house did not answer: a full scan can only run every so often. Try again later."], "the cooldown in plain words: " .. tostring(F.Status:GetText()))
assert(F.Updated:GetText() == L["No full scan yet"], "no scan yet: " .. tostring(F.Updated:GetText()))
-- 30 s without a list update with 200 rows still incomplete: the scan stops, the panel says how much was left.
replicate = {}
F.FullScan:Click()
replicate = { row(10, 50) }
for i = 2, 201 do replicate[i] = row(10, 0, false) end
mock.now = mock.now + 0.1
mock:Fire("REPLICATE_ITEM_LIST_UPDATE")
mock:RunTimers(2)
mock.now = mock.now + ns.AuctionScan.STALL_TIMEOUT + 1
mock:RunTimers(1)
P.Layout()
assert(ns.AuctionScan.State() == "failed", "a stalled scan fails")
assert(F.Status:GetText() == string.format(L["Auction scan stopped: %s listings still loading; %s items priced so far."], "200", "1"),
	"the stop in plain words: " .. tostring(F.Status:GetText()))
replicate = {}
F.FullScan:Click()
replicate = { row(10, 50), row(10, 60), row(10, 70) }
mock.now = mock.now + 0.1
mock:Fire("REPLICATE_ITEM_LIST_UPDATE")
mock:RunTimers(4)
P.Layout()
assert(ns.AuctionScan.State() == "idle" and ns.AuctionScan.LastScan(), "the scan completes")
assert(F.Updated:GetText() == L["Full scan: under a minute ago"], "the last scan's age: " .. tostring(F.Updated:GetText()))
-- With a trend the chip is the price's status: the suggestion (99) over the 90th percentile (70) is expensive.
linen = sellRow(10)
assert(linen.Verdict.Text:GetText() == L["Expensive"], "the status chip: " .. tostring(linen.Verdict.Text:GetText()))
-- Price my bags is in the footer too.
assert(F.Scan.Label:GetText() == L["Price my bags"], "the footer's Price my bags")

-- 6. A click fills the sell window: the whole count and the suggested price; gear one at a time. Never posted.
linen:Click()
mock:RunTimers(1)
assert(postedLoc and postedLoc.slot == 1, "the click puts the item in the sell view")
assert(CSF:IsShown() and CSF.q == 25 and CSF.p == S.Suggest(10), "quantity and price filled: " .. tostring(CSF.q) .. " " .. tostring(CSF.p))
sellRow(20):Click()
mock:RunTimers(1)
assert(ISF:IsShown() and ISF.q == 1 and ISF.p == S.Suggest(20), "gear: one, at the suggestion: " .. tostring(ISF.q) .. " " .. tostring(ISF.p))
postedLoc, CSF.q, CSF.p = nil, nil, nil
sellRow(11):Click()
mock:RunTimers(1)
assert(postedLoc == nil and CSF.q == nil, "a merchant row does nothing")
assert(posts == 0, "the addon never posts")

-- 7. The player posts linen at another price: it is remembered and wins over the suggestion next time.
sellRow(10):Click()
mock:RunTimers(1)
C_AuctionHouse.PostCommodity({ bag = 0, slot = 1 }, 1, 25, 80)
assert(S.Remembered(10) == 80, "the posted price is remembered: " .. tostring(S.Remembered(10)))
-- The linen leaves the bags: the next auction row is put in the sell window, filled.
slots[1].gone = true
postedLoc = nil
mock:Fire("BAG_UPDATE_DELAYED")
mock:RunTimers(3)
assert(postedLoc and slots[postedLoc.slot][1] ~= 10, "after the post the next row goes into the sell window")
local nextItem = slots[postedLoc.slot][1]
local nextWin = stack[nextItem] == 1 and ISF or CSF
assert(nextWin.p == S.Suggest(nextItem), "and its price is filled: " .. tostring(nextWin.p))
-- Back in the bags: the remembered price fills in and shows on the row.
slots[1].gone = nil
P.Layout()
assert(sellRow(10).Price:GetText():find(ns.MoneyText(80), 1, true), "the row shows the remembered price")
sellRow(10):Click()
mock:RunTimers(1)
assert(CSF.p == 80, "the remembered price wins over the suggestion: " .. tostring(CSF.p))
-- Forgotten from the right-click menu: the suggestion again.
sellRow(10):Click("RightButton")
local forget = assert(menuEntry(L["Forget my price"]), "the row's menu offers to forget the price")
forget.onClick()
assert(S.Remembered(10) == nil, "forgotten")
sellRow(10):Click()
mock:RunTimers(1)
assert(CSF.p == S.Suggest(10), "the suggestion fills in again")
-- Posting at the suggestion remembers nothing.
C_AuctionHouse.PostCommodity({ bag = 0, slot = 1 }, 1, 25, S.Suggest(10))
assert(S.Remembered(10) == nil, "a post at the suggestion is not remembered")
assert(posts == 2, "only the player's two posts: " .. posts)

-- 8. Hidden per character: the menu hides a row; "Hidden (N)" shows them again; the menu unhides.
P.Layout()
local before = F.psCount
sellRow(12):Click("RightButton")
assert(menuEntry(L["Hide this item"]), "the row's menu offers to hide it").onClick()
assert(S.IsHidden(12) and F.psCount == before - 1 and not sellRow(12), "a hidden item leaves the list")
assert(F.HiddenToggle:IsShown() and F.HiddenToggle.Label:GetText() == string.format(L["Hidden (%d)"], 1), "the toggle counts the hidden: " .. tostring(F.HiddenToggle.Label:GetText()))
local mine = _G.AzerothRouteCharData
_G.AzerothRouteCharData = {}
assert(not S.IsHidden(12), "another character's list is its own")
_G.AzerothRouteCharData = mine
assert(S.IsHidden(12), "kept for this character")
F.HiddenToggle:Click()
local hiddenRow = assert(sellRow(12), "the toggle shows the hidden items")
assert(hiddenRow.Verdict.Text:GetText() == L["Hidden"], "marked hidden")
hiddenRow:Click("RightButton")
assert(menuEntry(L["Show this item again"]), "the menu unhides").onClick()
assert(not S.IsHidden(12) and #S.Hidden() == 0, "unhidden")
F.HiddenToggle:Click()
assert(sellRow(12) and F.psCount == before, "back in the list")

-- 9. Closed by the player: a button on the house's edge opens it again.
F.Close:Click()
assert(not F:IsShown(), "the close button hides the panel")
local reopen = assert(P.Reopen(), "a button opens the panel again")
assert(reopen:IsShown(), "shown while the panel is closed")
reopen:Click()
assert(F:IsShown() and not reopen:IsShown(), "the panel is back")

-- 10. The house closes: the panel goes; Blizzard's tables are untouched.
mock:Fire("AUCTION_HOUSE_CLOSED")
AHF:Hide()
assert(not F:IsShown() and not reopen:IsShown(), "the panel goes with the house")
assert(AHF.Tabs == tabList and #AHF.Tabs == 3 and AHF.Tabs[1] == tabs[1] and AHF.Tabs[3] == tabs[3], "the house's tabs are untouched")
assert(posts == 2, "the addon never posts")

-- 11. Translations.
local realGetLocale = _G.GetLocale
local texts = { "What to buy", "Full scan", "Stop scan", "Asking the house for every listing\226\128\166", "Scanning %d of %d\226\128\166",
	"The house did not answer: a full scan can only run every so often. Try again later.",
	"The scan stopped: no listings came for 30 seconds. Try again.", "Full scan: under a minute ago", "Full scan: %d min ago",
	"Full scan: %d h ago", "Full scan: %d days ago", "No full scan yet", "Hidden (%d)", "Hide this item", "Show this item again",
	"Forget my price", "Hidden", "Your price %s", "Normal", "Rising", "Expensive", "Cheap", "Side panel",
	"Nothing to buy for your quests or your profession guide.",
	"Click an item: it goes into the sell window with its count and price. You press Post." }
for _, loc in ipairs({ "esMX", "esES", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	_G.GetLocale = function() return loc end
	local tNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", tNs)
	for _, text in ipairs(texts) do
		assert(rawget(tNs.L, text), loc .. " translation missing: " .. text)
	end
end
_G.GetLocale = realGetLocale

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("auction panel: checked")
print("OK")
os.exit(0)
