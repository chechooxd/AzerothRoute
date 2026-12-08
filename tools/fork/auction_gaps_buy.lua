-- The buy list's gaps left against Zygor (odd/tasks/auction-gaps.md, T2: S2, S3, S5): an item bought to the last of
-- it moves the list on to the next item left to buy and starts its search; each row says, for the buyer, whether its
-- lowest price is a good buy against the house's 15-day trend (Good price, Fair price, Rising, Better wait); the
-- end of a full scan refreshes the materials window and the auction-buys list. Zygor's Auction Tools work this way;
-- reimplemented, none of its code copied. Loaded by tools/fork/patches.lua after its own list.
return {
    -- Materials: the item the last search opened, and a message for each search.
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = "--   Materials.Search(item, count) -> true: the game's buy view of item at the open Auction House, count filled in\n",
        replace = [=[
--   Materials.Search(item, count) -> true: the game's buy view of item at the open Auction House, count filled in
--   Materials.Searched() -> item | nil: AzerothRoute: the item the last search opened, until the house closes;
--     MATERIALS_SEARCH(item, count) fires on each search
]=],
        why = "auction gaps: Materials.Searched in the module's contract",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = [=[
function Materials.Search(item, count)
	if type(item) ~= "number" or not (Materials.AuctionOpen() and AuctionHouseFrame.SelectBrowseResult) then return false end
	searching[item] = max(1, count or 1)
	openItem(item)
	return true
end
]=],
        replace = [=[
-- AzerothRoute: the item the last search opened (the buy list's selected item), until the house closes.
local searched
function Materials.Searched() return searched end

function Materials.Search(item, count)
	if type(item) ~= "number" or not (Materials.AuctionOpen() and AuctionHouseFrame.SelectBrowseResult) then return false end
	searching[item] = max(1, count or 1)
	searched = item
	openItem(item)
	ns.Fire("MATERIALS_SEARCH", item, searching[item])
	return true
end
ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function() searched = nil end)
]=],
        why = "auction gaps: the searched item is remembered and told, forgotten when the house closes",
    },
    -- The auction-buys list: the buy status, moving on, the scan's end.
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "--   UI.AuctionBuys.MenuItem() -> the guide menu's entry | nil\n",
        replace = [=[
--   UI.AuctionBuys.MenuItem() -> the guide menu's entry | nil
--
-- AzerothRoute: each row starts with its buy status, for the buyer: its lowest price (Materials.Price) against the
-- house's 15-day trend (AuctionScan.Status): Good price (cheap, green), Fair price (normal, white), Rising (orange),
-- Better wait (expensive, red); none without a trend. The item last searched (Materials.Searched) bought to the
-- last of it, the next item left to buy is searched, as a click on it would, while the house is open and the side
-- panel's Buy mode or this window shows the list (Zygor's Auction Tools move on so). A full scan's end refreshes
-- the window.
--
--   UI.AuctionBuys.BuyStatus(item, count) -> status, coloured word, word, { r, g, b } | nil
--   UI.AuctionBuys.BuyList() -> { { item, count } }: what is left to buy, in the list's order
--   UI.AuctionBuys.MoveOn(item) -> true when the next item's search started
]=],
        why = "auction gaps: the buy status and moving on in the module's contract",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = [=[
-- "15 Silk Cloth for Caught!"
function AU.Line(e)
	return format(L["%d %s for %s"], e.need, e.name, questNames(e))
end
]=],
        replace = [=[
-- "15 Silk Cloth for Caught!"
function AU.Line(e)
	return format(L["%d %s for %s"], e.need, e.name, questNames(e))
end

-- AzerothRoute: buying now, against the house's 15-day trend (AuctionScan.Status), in the buyer's words and colours.
AU.BUY_STATUS = {
	cheap = { L["Good price"], { 0.3, 1, 0.3 } },
	normal = { L["Fair price"], { 1, 1, 1 } },
	rising = { L["Rising"], { 1, 0.6, 0.1 } },
	expensive = { L["Better wait"], { 1, 0.2, 0.2 } },
}

function AU.BuyStatus(item, count)
	local M, A = ns.Materials, ns.AuctionScan
	if not (M and M.Price and A and A.Status) then return nil end
	local _, info = M.Price(item, count)
	local status = info and A.Status(item, info.each)
	local s = status and AU.BUY_STATUS[status]
	if not s then return nil end
	local c = s[2]
	local hex = format("%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
	return status, "|cff" .. hex .. s[1] .. "|r", s[1], c
end
]=],
        why = "auction gaps: the buy status",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "\tr.Title:SetText(title)\n\tr.Why:SetText(why)\n",
        replace = [=[
	r.Title:SetText(title)
	-- AzerothRoute: the row's buy status first (AU.BuyStatus): the quest items', those added by hand, the materials'.
	local _, status = AU.BuyStatus(item, count)
	r.Why:SetText(status and (status .. DOT .. why) or why)
]=],
        why = "auction gaps: each row starts with its buy status",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = [=[
for _, msg in ipairs({ "MATERIALS_CHANGED", "MATERIALS_COUNTS", "MATERIALS_PRICES", "STEP_CHANGED", "GUIDE_CHANGED" }) do ns.On(msg, relayout) end
]=],
        replace = [=[
for _, msg in ipairs({ "MATERIALS_CHANGED", "MATERIALS_COUNTS", "MATERIALS_PRICES", "STEP_CHANGED", "GUIDE_CHANGED" }) do ns.On(msg, relayout) end

-- AzerothRoute: a full scan's end (AuctionScan back to idle after scanning) brings its prices in, once.
local scanState
ns.On("AUCTION_SCAN_CHANGED", function(state)
	local ended = scanState == "scanning" and state == "idle"
	scanState = state
	if ended then relayout() end
end)

-- AzerothRoute: what is left to buy, in the list's order: the quest items, those added by hand, the materials.
function AU.BuyList()
	local out = {}
	if on() then
		for _, e in ipairs(AB().List("all")) do out[#out + 1] = { item = e.item, count = e.need } end
	end
	for _, e in ipairs(ownItems()) do out[#out + 1] = { item = e.item, count = e.need } end
	for _, e in ipairs(materials()) do out[#out + 1] = { item = e.item, count = e.toBuy } end
	return out
end

-- The list on screen: the side panel's Buy mode (UI/SellAdvice.lua), else this window.
local function listShown()
	local P = UI.SellAdvice
	if P and P.Mode and P.Mode() == "buy" then return true end
	return F ~= nil and F:IsShown()
end

-- The list's items when the last search started, in order: the next one is the first after the item done.
local order = {}
ns.On("MATERIALS_SEARCH", function()
	order = {}
	for i, e in ipairs(AU.BuyList()) do order[i] = e.item end
end)

function AU.MoveOn(done)
	local M = ns.Materials
	if not (M and M.Search and auctionOpen() and listShown()) then return false end
	local list, left = AU.BuyList(), {}
	for _, e in ipairs(list) do
		if e.item == done then return false end -- some of it is still to buy
		left[e.item] = e
	end
	local pick
	for i, item in ipairs(order) do
		if item == done then
			for j = i + 1, #order do
				pick = left[order[j]]
				if pick then break end
			end
			break
		end
	end
	pick = pick or list[1]
	if not pick then return false end
	return M.Search(pick.item, pick.count) and true or false
end

-- Bought (Materials' AUCTION_BOUGHT): once the lists have counted it, the item searched, done, moves the list on.
ns.On("AUCTION_BOUGHT", function(item)
	local M = ns.Materials
	if not (M and M.Searched and M.Searched() == item) then return end
	ns.After(0.3, function()
		if M.Searched() == item then AU.MoveOn(item) end
	end)
end)
]=],
        why = "auction gaps: the list moves on to the next item and refreshes after a full scan",
    },
    -- The materials window: the scan's end.
    {
        file = "AzerothRoute/UI/Materials.lua",
        find = [=[
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "PLAYER_MONEY" }) do ns.RegisterEvent(event, relayout) end
]=],
        replace = [=[
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "PLAYER_MONEY" }) do ns.RegisterEvent(event, relayout) end
-- AzerothRoute: a full scan's end (AuctionScan back to idle after scanning) brings its prices in, once.
local scanState
ns.On("AUCTION_SCAN_CHANGED", function(state)
	local ended = scanState == "scanning" and state == "idle"
	scanState = state
	if ended then relayout() end
end)
]=],
        why = "auction gaps: the materials window refreshes after a full scan",
    },
}
