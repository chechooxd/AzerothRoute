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
--         copper; nil: no price), vendorEach, age (seconds since that listing was seen, nil from Auctionator
--         without one), source ("search" | "auctionator"), verdict ("auction" | "vendor" | "unpriced"), gain
--         (copper the whole count gains at auction over the merchant) } }: auction (by gain), unpriced, vendor
--       totals: { items, auction (copper the auction rows fetch, after the house's cut), vendor (copper
--         the others fetch at a merchant) }
--       Verdict "unpriced": no listing seen, or the merchant's price not loaded yet (asked for; GET_ITEM_INFO_RECEIVED
--       fires SELL_ADVICE_CHANGED). Verdict "auction": the listing less the house's CUT is worth more than MARGIN times the merchant's price,
--       and the count gains at least MIN_GAIN.
--   SellAdvice.Scan() -> true when searches started (the Auction House is open and some item needs one)
--   SellAdvice.Scanning() -> done, total | nil
--   SellAdvice.Undercut(price) -> the price less a step (over 100g: 1g; over 10g: 10s; over 1g: 1s; over 10s: 10c;
--       over 1s: 5c; else 1c), never under 1 | nil without a price
--   SellAdvice.Suggest(item) -> each (the lowest listing undercut), lowest, source, age | nil without a listing
--   SellAdvice.Post(entry) -> true when the item went into the game's sell view (AuctionHouseFrame:SetPostItem)
--   SELL_ADVICE_CHANGED: a scan started, moved on or ended, or an item's data came in
local ADDON, ns = ...
local Compat = ns.Compat

local SellAdvice = {}
ns.SellAdvice = SellAdvice

SellAdvice.CUT = 0.05
SellAdvice.MARGIN = 1.5
SellAdvice.MIN_GAIN = 100
SellAdvice.STALE = 86400
SellAdvice.TIMEOUT = 5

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

local function judge(e)
	local vendorEach = vendorPrice(e.item)
	e.vendorEach = vendorEach or 0
	e.name = Compat.GetItemName and Compat.GetItemName(e.item) or nil
	local M = ns.Materials
	local _, info
	if M and type(M.Price) == "function" then _, info = M.Price(e.item, 1) end
	e.each = info and info.each or nil
	e.age, e.source = info and info.age or nil, info and info.source or nil
	-- No listing, or no merchant price yet (the item still loading): no verdict.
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
	local M = ns.Materials
	if not (M and type(M.Price) == "function") then return nil end
	local _, info = M.Price(item, 1)
	local lowest = info and info.each
	if not lowest then return nil end
	return SellAdvice.Undercut(lowest), lowest, info.source, info.age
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
		if not e.each or (e.source == "search" and (e.age or 0) > SellAdvice.STALE) then q[#q + 1] = e.item end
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
