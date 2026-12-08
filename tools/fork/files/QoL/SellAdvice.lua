-- AzerothRoute: sell advice at the auction house (UI/SellAdvice.lua shows it). Which items in the bags are worth
-- more at auction than at a merchant, from the cheapest listing seen (Materials.Price: the searches made through
-- AzerothRoute, else Auctionator's) against the merchant's price; "Price my bags" searches the house for the ones
-- without a price, or with one over STALE seconds old, one at a time as the house's throttle allows.
--
-- Items: the bags' tradeable ones, not bound, not quest items, not grey; never one marked to keep or kept for a
-- later step (QoL.Marks.Protected) or one a quest still needs (QuestDB.IsItemNeeded), as the merchant's selling
-- (QoL/Vendor.lua). The same item once, its stacks summed.
--
--   SellAdvice.Items() -> list, totals
--       list: { { item, link, name, count, quality, bag, slot (its first stack), each (the cheapest listing,
--         copper; in an empty market the trend price below; nil: no price), vendorEach, age (seconds since that
--         listing was seen, nil from Auctionator without one or for the trend price), source ("search" | "scan" |
--         "auctionator" | "trend"), noCompetition (true in an empty market: each is the trend price), verdict
--         ("auction" | "vendor" | "unpriced"), gain (copper the whole count gains at auction over the merchant) } }:
--         auction (by gain), unpriced, vendor
--       totals: { items, auction (copper the auction rows fetch, after the house's cut), vendor (copper
--         the others fetch at a merchant) }
--       An empty market (Zygor's, reimplemented): no listing seen, or the price only from a full-scan record older
--       than the house's newest full scan (AuctionScan.LastScan: that scan did not see the item), while the item has a
--       15-day trend (AuctionScan.Trend): priced at the trend's hi times OVERPRICE, floored, source "trend".
--       A fresher search's listing (source "search") or Auctionator's price stays the listing.
--       Verdict "unpriced": no listing seen and no trend, or the merchant's price not loaded yet (asked for; GET_ITEM_INFO_RECEIVED
--       fires SELL_ADVICE_CHANGED). Verdict "auction": the listing less the house's CUT is worth more than MARGIN times the merchant's price,
--       and the count gains at least MIN_GAIN.
--   SellAdvice.Scan() -> true when searches started (the Auction House is open and some item needs one: without a
--       listing, an empty market's included, or with a search over STALE seconds old)
--   SellAdvice.Scanning() -> done, total | nil
--   SellAdvice.Undercut(price) -> the price less a step (over 100g: 1g; over 10g: 10s; over 1g: 1s; over 10s: 10c;
--       over 1s: 5c; else 1c), never under 1 | nil without a price
--   SellAdvice.Suggest(item) -> each (the lowest listing undercut), lowest, source, age
--       | each (the trend's hi times OVERPRICE, floored), nil, "trend", nil in an empty market | nil without either
--   SellAdvice.Post(entry) -> true when the item went into the game's sell view (AuctionHouseFrame:SetPostItem)
--
-- The sell flow (Zygor's Auction Tools' Appraiser, reimplemented): Fill puts an auction row's item in the game's sell
-- view and fills its window's quantity and price inputs; the player presses the game's Post (this file never posts).
-- The game's post (C_AuctionHouse.PostCommodity / PostItem, hooksecurefunc) records the price the player posted with:
-- one unlike the suggestion is remembered for the item, account-wide per auction house (DB().sellPrices[house]), one
-- at the suggestion forgets it. Once the posted item's count in the bags drops (BAG_UPDATE_DELAYED, ITEM_COUNT_CHANGED,
-- AUCTION_OWNED_LIST_UPDATE), the same item while some is left, else the first auction row, is filled next.
--   SellAdvice.Quantity(entry) -> the whole count; 1 for an item that does not stack (gear)
--   SellAdvice.PriceFor(item) -> each (the remembered price, else Suggest's), remembered (true when it is) | nil
--   SellAdvice.Fill(entry) -> true when an auction row's item went into the sell view, its inputs filled
--   SellAdvice.Active() -> the item last filled in, until it is posted | nil
--   SellAdvice.Remembered(item) -> copper | nil ; SellAdvice.Forget(item) ; SellAdvice.NotePosted(item, each)
--   Hidden items (per character, CharState().sellHidden), left out of the sell list and of the next item:
--   SellAdvice.HideItem(item) / .ShowItem(item) / .IsHidden(item) -> bool / .Hidden() -> { item, ... } (sorted)
--   SELL_ADVICE_CHANGED: a scan started, moved on or ended, an item's data came in, an item was filled, posted,
--   hidden or shown, or its remembered price changed
local ADDON, ns = ...
local Compat = ns.Compat

local SellAdvice = {}
ns.SellAdvice = SellAdvice

SellAdvice.CUT = 0.05
SellAdvice.MARGIN = 1.5
SellAdvice.MIN_GAIN = 100
SellAdvice.STALE = 86400
SellAdvice.TIMEOUT = 5
SellAdvice.OVERPRICE = 1.2 -- an empty market: the trend's hi times this

local BAGS = { 0, 1, 2, 3, 4, 5 }
local QUEST_CLASS = 12
local RANK = { auction = 1, unpriced = 2, vendor = 3 }

-- Items whose data the client was asked to load: GET_ITEM_INFO_RECEIVED changes the advice.
local loading = {}

-- The merchant's price each; nil while the client has not loaded the item (its load asked for).
local function vendorPrice(item)
	local C = C_Item
	if not (C and type(C.GetItemInfo) == "function") then return 0 end
	local name, _, _, _, _, _, _, _, _, _, price = C.GetItemInfo(item)
	if name == nil then
		if not loading[item] and type(C.RequestLoadItemDataByID) == "function" then
			loading[item] = true
			pcall(C.RequestLoadItemDataByID, item)
		end
		return nil
	end
	return type(price) == "number" and price or 0
end

ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, item)
	item = Compat.Readable(item)
	if not loading[item] then return end
	loading[item] = nil
	ns.Fire("SELL_ADVICE_CHANGED")
end)

local function questItem(item)
	local C = C_Item
	if not (C and type(C.GetItemInfoInstant) == "function") then return false end
	return select(6, C.GetItemInfoInstant(item)) == QUEST_CLASS
end

local function protected(item)
	local Marks = ns.QoL and ns.QoL.Marks
	if Marks and type(Marks.Protected) == "function" and Marks.Protected(item) then return true end
	local Q = ns.QuestDB
	return Q and type(Q.IsItemNeeded) == "function" and Q.IsItemNeeded(item) and true or false
end

-- The bags' sellable items, once each, in bag order.
local function bagItems()
	local C = C_Container
	local out, byItem = {}, {}
	if not (C and type(C.GetContainerNumSlots) == "function" and type(C.GetContainerItemInfo) == "function") then return out end
	for _, bag in ipairs(BAGS) do
		local ok, n = pcall(C.GetContainerNumSlots, bag)
		for slot = 1, (ok and type(n) == "number") and n or 0 do
			local info = C.GetContainerItemInfo(bag, slot)
			local item = type(info) == "table" and Compat.Readable(info.itemID)
			if type(item) == "number" and not info.isBound and (info.quality or 1) > 0 then
				local e = byItem[item]
				if e then
					e.count = e.count + (info.stackCount or 1)
				elseif e == nil then
					if questItem(item) or protected(item) then
						byItem[item] = false
					else
						e = { item = item, link = info.hyperlink, quality = info.quality, count = info.stackCount or 1, bag = bag, slot = slot }
						byItem[item] = e
						out[#out + 1] = e
					end
				end
			end
		end
	end
	return out
end

-- The item's price from a full-scan record older than the house's newest full scan: that scan did not see it.
local function staleScan(item, info)
	if info.source ~= "scan" then return false end
	local A = ns.AuctionScan
	if not (A and type(A.LastScan) == "function" and type(A.Latest) == "function") then return false end
	local last, rec = A.LastScan(), A.Latest(item)
	return type(last) == "number" and type(rec) == "table" and type(rec.t) == "number" and rec.t < last
end

-- The item's listing now (Materials.Price's info: each, age, source) | nil (none, or an empty market).
local function listing(item)
	local M = ns.Materials
	if not (M and type(M.Price) == "function") then return nil end
	local _, info = M.Price(item, 1)
	if not (info and info.each) or staleScan(item, info) then return nil end
	return info
end

-- An empty market's price: the trend's hi times OVERPRICE, floored | nil without a trend.
local function trendPrice(item)
	local A = ns.AuctionScan
	local t = A and type(A.Trend) == "function" and A.Trend(item)
	if not (t and type(t.hi) == "number" and t.hi > 0) then return nil end
	return math.floor(t.hi * SellAdvice.OVERPRICE)
end

local function judge(e)
	local vendorEach = vendorPrice(e.item)
	e.vendorEach = vendorEach or 0
	e.name = Compat.GetItemName and Compat.GetItemName(e.item) or nil
	local info = listing(e.item)
	if info then
		e.each, e.age, e.source, e.noCompetition = info.each, info.age, info.source, nil
	else
		e.each, e.age = trendPrice(e.item), nil
		e.source = e.each and "trend" or nil
		e.noCompetition = e.each and true or nil
	end
	-- No price, or no merchant price yet (the item still loading): no verdict.
	if not e.each or not vendorEach then
		e.verdict, e.gain = "unpriced", 0
		return e
	end
	local net = e.each * (1 - SellAdvice.CUT)
	e.gain = math.floor((net - e.vendorEach) * e.count)
	e.verdict = (net > e.vendorEach * SellAdvice.MARGIN and e.gain >= SellAdvice.MIN_GAIN) and "auction" or "vendor"
	return e
end

-- The suggested price: the lowest listing undercut by a step that grows with it (copper over which each step
-- applies), never under a copper.
local STEPS = { { 1000000, 10000 }, { 100000, 1000 }, { 10000, 100 }, { 1000, 10 }, { 100, 5 } }
function SellAdvice.Undercut(price)
	if type(price) ~= "number" or price < 1 then return nil end
	local step = 1
	for _, s in ipairs(STEPS) do
		if price > s[1] then step = s[2] break end
	end
	return math.max(1, math.floor(price) - step)
end

function SellAdvice.Suggest(item)
	local info = listing(item)
	if info then return SellAdvice.Undercut(info.each), info.each, info.source, info.age end
	local each = trendPrice(item)
	if each then return each, nil, "trend", nil end
	return nil
end

function SellAdvice.Items()
	local list = bagItems()
	for i, e in ipairs(list) do
		judge(e)
		e.order = i
	end
	table.sort(list, function(a, b)
		if RANK[a.verdict] ~= RANK[b.verdict] then return RANK[a.verdict] < RANK[b.verdict] end
		if a.verdict == "auction" and a.gain ~= b.gain then return a.gain > b.gain end
		return a.order < b.order
	end)
	local totals = { items = #list, auction = 0, vendor = 0 }
	for _, e in ipairs(list) do
		if e.verdict == "auction" then
			totals.auction = totals.auction + math.floor(e.each * (1 - SellAdvice.CUT) * e.count)
		else
			totals.vendor = totals.vendor + e.vendorEach * e.count
		end
	end
	return list, totals
end

---------------------------------------------------------------------------
-- Price my bags
---------------------------------------------------------------------------

local queue, current, sentAt, done, total

local function auctionOpen()
	local M = ns.Materials
	return M and type(M.AuctionOpen) == "function" and M.AuctionOpen() or false
end

local function finish()
	queue, current, sentAt, done, total = nil, nil, nil, nil, nil
	ns.Fire("SELL_ADVICE_CHANGED")
end

local nextSearch

-- The search for item is over (its listings came, or TIMEOUT passed): the next one.
local function advance(item)
	if not current or item ~= current then return end
	current, sentAt = nil, nil
	done = done + 1
	ns.Fire("SELL_ADVICE_CHANGED")
	ns.After(0.1, nextSearch)
end

local function waitFor(item)
	ns.After(1, function()
		if current ~= item then return end
		if (GetTime() - (sentAt or 0)) >= SellAdvice.TIMEOUT then
			advance(item)
		else
			waitFor(item)
		end
	end)
end

function nextSearch()
	if not queue then return end
	if not auctionOpen() then return finish() end
	if #queue == 0 then return finish() end
	local AH = C_AuctionHouse
	if type(AH.IsThrottledMessageSystemReady) == "function" and not AH.IsThrottledMessageSystemReady() then
		ns.After(0.3, nextSearch)
		return
	end
	current = table.remove(queue, 1)
	sentAt = GetTime()
	ns.Materials.Watch(current)
	local ok = pcall(AH.SendSearchQuery, AH.MakeItemKey(current), { { sortOrder = 0, reverseSort = false } }, false)
	if not ok then return advance(current) end
	waitFor(current)
end

function SellAdvice.Scan()
	if queue or not auctionOpen() then return false end
	local AH = C_AuctionHouse
	if not (AH and type(AH.SendSearchQuery) == "function" and type(AH.MakeItemKey) == "function") then return false end
	local list = SellAdvice.Items()
	local q = {}
	for _, e in ipairs(list) do
		if not e.each or e.noCompetition or (e.source == "search" and (e.age or 0) > SellAdvice.STALE) then q[#q + 1] = e.item end
	end
	if #q == 0 then return false end
	queue, done, total = q, 0, #q
	ns.Fire("SELL_ADVICE_CHANGED")
	nextSearch()
	return true
end

function SellAdvice.Scanning()
	if not queue then return nil end
	return done, total
end

ns.On("MATERIALS_PRICES", function(item) advance(item) end)
ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
	if queue then finish() end
end)

-- The game's sell view with the entry's item in it, from the stack it was seen in when that still holds it, else
-- the first one in the bags.
function SellAdvice.Post(e)
	local F = AuctionHouseFrame
	if not (e and auctionOpen() and F and type(F.SetPostItem) == "function" and ItemLocation and ItemLocation.CreateFromBagAndSlot) then
		return false
	end
	local C = C_Container
	local function holds(bag, slot)
		local info = C.GetContainerItemInfo(bag, slot)
		return type(info) == "table" and Compat.Readable(info.itemID) == e.item and not info.isBound
	end
	local bag, slot = e.bag, e.slot
	if not (bag and holds(bag, slot)) then
		bag, slot = nil, nil
		for _, b in ipairs(BAGS) do
			local ok, n = pcall(C.GetContainerNumSlots, b)
			for s = 1, (ok and type(n) == "number") and n or 0 do
				if holds(b, s) then bag, slot = b, s break end
			end
			if bag then break end
		end
	end
	if not bag then return false end
	return (pcall(F.SetPostItem, F, ItemLocation:CreateFromBagAndSlot(bag, slot)))
end

---------------------------------------------------------------------------
-- Hidden items, remembered prices
---------------------------------------------------------------------------

local function hiddenSet()
	local s = ns.CharState()
	if type(s.sellHidden) ~= "table" then s.sellHidden = {} end
	return s.sellHidden
end

function SellAdvice.IsHidden(item) return hiddenSet()[item] == true end

function SellAdvice.HideItem(item)
	if type(item) ~= "number" then return end
	hiddenSet()[item] = true
	ns.Fire("SELL_ADVICE_CHANGED")
end

function SellAdvice.ShowItem(item)
	if type(item) ~= "number" then return end
	hiddenSet()[item] = nil
	ns.Fire("SELL_ADVICE_CHANGED")
end

function SellAdvice.Hidden()
	local out = {}
	for item, v in pairs(hiddenSet()) do
		if v == true and type(item) == "number" then out[#out + 1] = item end
	end
	table.sort(out)
	return out
end

local function priceBook(make)
	local db = ns.DB()
	local M = ns.Materials
	local h = M and M.House and M.House() or "?"
	if type(db.sellPrices) ~= "table" then
		if not make then return nil end
		db.sellPrices = {}
	end
	local book = db.sellPrices[h]
	if type(book) ~= "table" then
		if not make then return nil end
		book = {}
		db.sellPrices[h] = book
	end
	return book
end

function SellAdvice.Remembered(item)
	local book = priceBook(false)
	local p = book and book[item]
	return type(p) == "number" and p > 0 and p or nil
end

function SellAdvice.Forget(item)
	local book = priceBook(false)
	if not (book and book[item]) then return end
	book[item] = nil
	ns.Fire("SELL_ADVICE_CHANGED")
end

-- The price the player posted item with: remembered when it is not the suggestion, else forgotten.
function SellAdvice.NotePosted(item, each)
	if type(item) ~= "number" or type(each) ~= "number" or each < 1 then return end
	each = math.floor(each)
	if each == SellAdvice.Suggest(item) then return SellAdvice.Forget(item) end
	priceBook(true)[item] = each
	ns.Fire("SELL_ADVICE_CHANGED")
end

function SellAdvice.PriceFor(item)
	local mine = SellAdvice.Remembered(item)
	if mine then return mine, true end
	local each = SellAdvice.Suggest(item)
	return each, false
end

function SellAdvice.Quantity(e)
	local C = C_Item
	if C and type(C.GetItemInfo) == "function" then
		local stack = select(8, C.GetItemInfo(e.item))
		if type(stack) == "number" and stack <= 1 then return 1 end
	end
	return math.max(1, e.count or 1)
end

---------------------------------------------------------------------------
-- The sell flow: fill the game's sell window, then the next item after a post
---------------------------------------------------------------------------

local active -- { item, q, p, at, refilled }: the item last filled in
local pending -- { item, count }: the item posted, its count in the bags then

function SellAdvice.Active() return active and active.item or nil end

-- The game's sell window on screen: the commodities' or the items'.
local function sellWindow()
	local A = AuctionHouseFrame
	if not A then return nil end
	for _, key in ipairs({ "CommoditiesSellFrame", "ItemSellFrame" }) do
		local f = A[key]
		if type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() then return f end
	end
end

local function call(obj, method, ...)
	if type(obj) ~= "table" or type(obj[method]) ~= "function" then return false end
	local ok = pcall(obj[method], obj, ...)
	return ok
end

local function apply()
	local a = active
	local f = a and sellWindow()
	if not f then return end
	call(f.QuantityInput, "SetQuantity", a.q)
	if a.p then
		local input = f.PriceInput
		if not call(input, "SetAmount", a.p) and type(input) == "table" then call(input.MoneyInputFrame, "SetAmount", a.p) end
	end
end

function SellAdvice.Fill(e)
	if not (e and e.verdict == "auction") then return false end
	if not SellAdvice.Post(e) then return false end
	active = { item = e.item, q = SellAdvice.Quantity(e), p = (SellAdvice.PriceFor(e.item)), at = GetTime() }
	apply()
	-- Again once the game's window has taken the item (Zygor waits a frame too).
	local a = active
	ns.After(0, function() if active == a then apply() end end)
	ns.Fire("SELL_ADVICE_CHANGED")
	return true
end

-- The game's window prices the item from its own search when its listings come: ours goes back in, once.
local function searched(_, key)
	local item = type(key) == "table" and key.itemID or key
	item = Compat.Readable(item)
	local a = active
	if not (a and item == a.item) or a.refilled or GetTime() - a.at > SellAdvice.TIMEOUT then return end
	a.refilled = true
	ns.After(0, function() if active == a then apply() end end)
end
ns.RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED", searched)
ns.RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED", searched)

local function bagCount(item)
	for _, e in ipairs(bagItems()) do
		if e.item == item then return e.count end
	end
	return 0
end

local function posted(loc, each)
	local item
	local C = C_Item
	if loc ~= nil and C and type(C.GetItemID) == "function" then
		local ok, id = pcall(C.GetItemID, loc)
		item = ok and Compat.Readable(id) or nil
	end
	if type(item) ~= "number" then item = active and active.item end
	if type(item) ~= "number" then return end
	SellAdvice.NotePosted(item, each)
	pending = { item = item, count = bagCount(item) }
	active = nil
	ns.Fire("SELL_ADVICE_CHANGED")
end

-- The game's posts, watched (hooksecurefunc: the call itself is the game's, untouched).
local hooked
local function hookPosts()
	local AH = C_AuctionHouse
	if type(AH) ~= "table" or hooked == AH then return end
	if type(AH.PostCommodity) == "function" then
		hooksecurefunc(AH, "PostCommodity", function(loc, _, _, unitPrice) posted(loc, unitPrice) end)
	end
	if type(AH.PostItem) == "function" then
		hooksecurefunc(AH, "PostItem", function(loc, _, _, _, buyout) posted(loc, buyout) end)
	end
	hooked = AH
end
hookPosts()
ns.RegisterEvent("AUCTION_HOUSE_SHOW", hookPosts)

-- After a post, once the item's count in the bags dropped: the same item while some is left and worth it, else the
-- first auction row not hidden.
local function nextItem()
	local p = pending
	if not p then return end
	if not auctionOpen() then pending = nil return end
	local list = SellAdvice.Items()
	local same
	for _, e in ipairs(list) do
		if e.item == p.item then same = e end
	end
	if same and same.count >= p.count then return end -- the bags have not changed yet: the next event
	pending = nil
	local pick
	if same and same.verdict == "auction" and not SellAdvice.IsHidden(same.item) then
		pick = same
	else
		for _, e in ipairs(list) do
			if e.verdict == "auction" and not SellAdvice.IsHidden(e.item) then pick = e break end
		end
	end
	if pick then SellAdvice.Fill(pick) end
end

local nextDue = false
local function afterPost()
	if not pending or nextDue then return end
	nextDue = true
	ns.After(0.2, function()
		nextDue = false
		nextItem()
	end)
end
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_COUNT_CHANGED", "AUCTION_OWNED_LIST_UPDATE" }) do
	ns.RegisterEvent(event, afterPost)
end
ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
	active, pending = nil, nil
end)
