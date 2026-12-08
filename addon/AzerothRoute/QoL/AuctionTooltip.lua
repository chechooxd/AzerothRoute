-- AzerothRoute: auction prices on item tooltips (qol.auctionTooltip, on by default), as Zygor's Auction Tools show
-- them (its behavior reimplemented, none of its code copied). For an item with a price seen at the Auction House
-- (Materials.Price: the latest search, full scan or Auctionator, the freshest winning):
--
--   Auction: <the lowest listing, each>
--   Suggested: <that listing undercut a step (SellAdvice.Suggest)>
--   Low / Typical / High: <the 15-day trend (AuctionScan.Trend)>   -- only with a trend
--   Price status: <cheap | normal | rising | expensive>            -- the lowest against that trend, coloured
--   History: <N> days (low | fair | good)                           -- only with a trend: AuctionScan.Quality, low
--                                                                      yellow, fair the normal colour, good green
--   Updated <N> min / h / d ago                                     -- the normal colour up to AGE_YELLOW seconds,
--                                                                      yellow over it, red over AGE_RED
--
-- An empty market (SellAdvice.Suggest's source "trend": no listing now, a trend): no Auction, status or age lines;
--   Suggested: <the trend's high times SellAdvice.OVERPRICE>
--   No competition
--   Low / Typical / High: ... ; History: ...
--
-- No lines for an item without a price, or one that cannot be traded: bound on pickup or a quest item (its bind
-- type), or the tooltip saying it is soulbound or account-bound (a bound copy of a tradeable item).
--
--   AuctionTooltip.Lines(item) -> { { text, r, g, b } } | nil without a price
--   AuctionTooltip.Bound(tooltip, item) -> true when the item shown cannot go to auction
local _, ns = ...
local L = ns.L
local Compat = ns.Compat
local format, floor, type, pcall = string.format, math.floor, type, pcall

local AuctionTooltip = {}
ns.AuctionTooltip = AuctionTooltip

AuctionTooltip.AGE_YELLOW = 600 -- seconds: older data is shown yellow
AuctionTooltip.AGE_RED = 7200 -- seconds: older data is shown red

ns.RegisterDefaults("qol", { auctionTooltip = true })

local TEXT = { 1, 1, 1 }
local YELLOW = { 1, 0.93, 0 }
local RED = { 1, 0.2, 0.2 }
local STATUS = { cheap = { 0.3, 1, 0.3 }, normal = TEXT, rising = { 1, 0.6, 0.1 }, expensive = RED }
local STATUS_TEXT = { cheap = L["Price status: cheap"], normal = L["Price status: normal"],
	rising = L["Price status: rising"], expensive = L["Price status: expensive"] }
local HISTORY = { low = YELLOW, fair = TEXT, good = STATUS.cheap }
local HISTORY_TEXT = { low = L["History: %d days (low)"], fair = L["History: %d days (fair)"], good = L["History: %d days (good)"] }
local BOUND_TYPES = { [1] = true, [4] = true } -- bind on pickup, quest item
-- The client's lines that mark a copy as bound (global strings; absent ones skipped).
local BOUND_LINES = { "ITEM_SOULBOUND", "ITEM_BIND_ON_PICKUP", "ITEM_BIND_QUEST", "ITEM_CONJURED", "ITEM_ACCOUNTBOUND",
	"ITEM_BNETACCOUNTBOUND", "ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT", "ITEM_ACCOUNTBOUND_UNTIL_EQUIP",
	"ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP" }

local function line(text, c) return { text, c[1], c[2], c[3] } end

local function ageLine(age, source)
	local c = age > AuctionTooltip.AGE_RED and RED or age > AuctionTooltip.AGE_YELLOW and YELLOW or TEXT
	local text
	if source == "auctionator" and age < 86400 then
		text = L["Updated today"] -- Auctionator tells whole days
	elseif age < 60 then
		text = L["Updated just now"]
	elseif age < 3600 then
		text = format(L["Updated %d min ago"], floor(age / 60))
	elseif age < 86400 then
		text = format(L["Updated %d h ago"], floor(age / 3600))
	else
		text = format(L["Updated %d d ago"], floor(age / 86400))
	end
	return line(text, c)
end

-- Money as the game writes it, with its coin icons (ns.MoneyText: GetMoneyString, else the coin letters).
local function money(c) return ns.MoneyText(c) end

function AuctionTooltip.Lines(item)
	local S = ns.SellAdvice
	if type(item) ~= "number" or not (S and S.Suggest) then return nil end
	local each, lowest, source, age = S.Suggest(item)
	if not each then return nil end
	local out = {}
	if lowest then out[#out + 1] = line(format(L["Auction: %s"], money(lowest)), TEXT) end
	out[#out + 1] = line(format(L["Suggested: %s"], money(each)), TEXT)
	if source == "trend" then out[#out + 1] = line(L["No competition"], TEXT) end
	local A = ns.AuctionScan
	local trend = A and A.Trend and A.Trend(item)
	if trend then
		out[#out + 1] = line(format(L["Low / Typical / High: %s / %s / %s"], money(trend.lo), money(trend.md), money(trend.hi)), TEXT)
		local status = lowest and A.Status and A.Status(item, lowest)
		if STATUS[status] then out[#out + 1] = line(STATUS_TEXT[status], STATUS[status]) end
		local quality = A.Quality and A.Quality(item)
		if HISTORY[quality] then
			local text = trend.days == 1 and L["History: 1 day (low)"] or format(HISTORY_TEXT[quality], trend.days)
			out[#out + 1] = line(text, HISTORY[quality])
		end
	end
	if type(age) == "number" then out[#out + 1] = ageLine(math.max(0, age), source) end
	return out
end

local function boundType(item)
	local C = C_Item
	if not (C and C.GetItemInfo) then return false end
	local ok, name, _, _, _, _, _, _, _, _, _, _, _, _, bind = pcall(C.GetItemInfo, item)
	return ok and name ~= nil and BOUND_TYPES[Compat.Readable(bind)] or false
end

-- The tooltip's own left lines, colour codes taken out, against the client's bound markers.
local function boundLine(tooltip)
	local name = tooltip and tooltip.GetName and tooltip:GetName()
	local okN, n = pcall(function() return tooltip:NumLines() end)
	if type(name) ~= "string" or not okN or type(n) ~= "number" or Compat.IsSecret(n) then return false end
	local marks = {}
	for _, key in ipairs(BOUND_LINES) do
		local s = _G[key]
		if type(s) == "string" then marks[s] = true end
	end
	if next(marks) == nil then return false end
	for i = 1, n do
		local fs = _G[name .. "TextLeft" .. i]
		local ok, text = pcall(function() return fs:GetText() end)
		if ok and type(text) == "string" and not Compat.IsSecret(text) then
			text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if marks[text] then return true end
		end
	end
	return false
end

function AuctionTooltip.Bound(tooltip, item)
	return boundType(item) or boundLine(tooltip)
end

-- Hooks (Core/Hooks.lua) owns the tooltips; a partial load without it has none.
local H = ns.Hooks
if H and H.ItemLines then
	H.ItemLines("auction-tooltip", function(tooltip, _, item)
		if not ns.Get("qol.auctionTooltip") then return end
		local lines = AuctionTooltip.Lines(item)
		if not lines or AuctionTooltip.Bound(tooltip, item) then return end
		for _, l in ipairs(lines) do H.AddLine(tooltip, l[1], nil, l[2], l[3], l[4]) end
	end)
end
