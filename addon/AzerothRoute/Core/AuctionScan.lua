-- AuctionScan: the whole Auction House in one query (C_AuctionHouse.ReplicateItems), as Zygor's Auction Tools'
-- full scan does, kept as a 15-day price history per auction house (realm and faction, as Materials' prices).
--
--   AuctionScan.Start() -> true | false, why ("closed": no Auction House open; "busy": a scan runs; "unavailable":
--     the client has no replicate query)
--   AuctionScan.Abort() -> true when a scan was running; nothing of it is kept
--   AuctionScan.State() -> "idle" | "querying" | "scanning" | "failed", why (failed: "cooldown" when the house did
--     not answer the query in QUERY_TIMEOUT seconds, the full scan still on its server cooldown; "timeout" when the
--     rows stopped coming for STALL_TIMEOUT seconds; the rows read until then are kept)
--   AuctionScan.Progress() -> done, total while scanning | nil
--   AuctionScan.Summary() -> the last scan's numbers | nil: { listings (rows in the list), read (rows priced), skipped
--     (the player's own or without a buyout), waited (rows still loading at the end), items (distinct items stored),
--     state ("done" | "failed"), why (failed: "cooldown" | "timeout"), at (time) }, kept in the house's scan record
--   AuctionScan.Latest(item) -> { min, lo, md, hi, n, t }, age | nil: the item's record of the newest day it was seen
--   AuctionScan.LastScan() -> time of this house's last full scan | nil
--   AuctionScan.Trend(item) -> { lo, md, hi, days } | nil: the median of each day's lo, md and hi over the days kept
--   AuctionScan.Status(item, price) -> "expensive" (over hi) | "rising" (over (md + hi) / 2) | "cheap" (under lo)
--     | "normal" | nil (no trend or no price)
--   AuctionScan.Quality(item) -> how far to trust the trend and the status, from the days kept (Trend's days):
--     "none" (0) | "low" (under 5) | "fair" (under 10) | "good"
--
-- AUCTION_SCAN_CHANGED fires on every state change and when a scan's prices are stored.
--
-- The scan: after the query, REPLICATE_ITEM_LIST_UPDATE (not on the query's own frame) or the replicate list's count
-- changing to a non-empty list starts the reading (the count right after the query may still be the previous list's,
-- so a list of the same size only shows by the update). Each frame looks at up to BATCH unread rows
-- (GetReplicateItemInfo, rows 0 to count - 1), going on from where the last frame stopped and wrapping to the first
-- unread row, so rows still loading never hide the rows after them. A row that names its item and carries a buyout
-- and a count is read at once, loaded or not (those come from the server; only the name, quality and link need the
-- item's data). A row without its item id, or not loaded and without a buyout or count, is passed and looked at again,
-- its item asked for once per scan (C_Item.RequestLoadItemDataByID). A loaded row without a buyout and the player's own
-- auctions are left out. A unit's price is the buyout over the auction's count.
-- The scan ends when every row was read or left out, the count held for a frame, and the list update came (or the
-- count held SETTLE seconds). It fails only after STALL_TIMEOUT seconds of silence: rows read, the count changing, a
-- list update and a load event (ITEM_DATA_LOAD_RESULT, GET_ITEM_INFO_RECEIVED) for an item asked for are progress.
-- Every end prints one chat line (Core/AuctionScanText.lua has its words); /ar scan prints the last summary.
--
-- Stored (AzerothRouteDB.auctionScan[house] = { last = time, days = { [day] = { [item] = record } } }): one record per
-- item per day (the server's day, a newer scan of the same day replacing it), never the listings:
-- { min = lowest unit buyout, lo, md, hi = the 10th, 50th and 90th percentiles of the unit buyouts weighted by
-- units, n = units listed, t = time of the scan }. Days older than DAYS are not read and are dropped at login and
-- after each scan.

local _, ns = ...
local Compat = ns.Compat
local pairs, ipairs, type, next, floor, sort = pairs, ipairs, type, next, math.floor, table.sort

local AuctionScan = {}
ns.AuctionScan = AuctionScan

AuctionScan.QUERY_TIMEOUT = 5 -- seconds after the query without the replicate count growing: on cooldown
AuctionScan.STALL_TIMEOUT = 30 -- seconds without any progress (rows read, list changes, item loads): failed
AuctionScan.SETTLE = 2 -- seconds the count holds, without a list update, before every row read ends the scan
AuctionScan.BATCH = 1000 -- rows looked at per frame
AuctionScan.DAYS = 15 -- days of history kept, today included

local DAY = 86400

---------------------------------------------------------------------------
-- History
---------------------------------------------------------------------------

local function house()
	local M = ns.Materials
	if M and M.House then return M.House() end
	local info = Compat.GetPlayerInfo()
	return (info.realm or "?") .. "-" .. (info.faction or "?")
end

local function all()
	local db = ns.DB()
	if type(db.auctionScan) ~= "table" then db.auctionScan = {} end
	return db.auctionScan
end

-- This house's history, made when `make`.
local function history(make)
	local a, h = all(), house()
	local rec = a[h]
	if type(rec) ~= "table" or type(rec.days) ~= "table" then
		if not make then return nil end
		rec = { days = {} }
		a[h] = rec
	end
	return rec
end

local function today() return floor(Compat.Now() / DAY) end

local function oldestKept() return today() - AuctionScan.DAYS + 1 end

local function prune(rec)
	local oldest = oldestKept()
	for day in pairs(rec.days) do
		if type(day) ~= "number" or day < oldest then rec.days[day] = nil end
	end
end

-- The item's records of the days kept, newest first: { { day, record } }.
local function daysOf(item)
	local rec = history(false)
	local out = {}
	if not rec then return out end
	local oldest = oldestKept()
	for day, items in pairs(rec.days) do
		local r = type(day) == "number" and day >= oldest and type(items) == "table" and items[item]
		if type(r) == "table" then out[#out + 1] = { day = day, rec = r } end
	end
	sort(out, function(a, b) return a.day > b.day end)
	return out
end

function AuctionScan.Latest(item)
	local d = daysOf(item)[1]
	if not d then return nil end
	return d.rec, Compat.Now() - (d.rec.t or 0)
end

function AuctionScan.LastScan()
	local rec = history(false)
	if not rec or type(rec.last) ~= "number" or floor(rec.last / DAY) < oldestKept() then return nil end
	return rec.last
end

local function median(list)
	sort(list)
	local n = #list
	if n % 2 == 1 then return list[(n + 1) / 2] end
	return floor((list[n / 2] + list[n / 2 + 1]) / 2)
end

function AuctionScan.Trend(item)
	local d = daysOf(item)
	if #d == 0 then return nil end
	local lo, md, hi = {}, {}, {}
	for i, e in ipairs(d) do
		lo[i], md[i], hi[i] = e.rec.lo, e.rec.md, e.rec.hi
	end
	return { lo = median(lo), md = median(md), hi = median(hi), days = #d }
end

function AuctionScan.Quality(item)
	local days = #daysOf(item)
	if days < 1 then return "none" end
	if days < 5 then return "low" end
	if days < 10 then return "fair" end
	return "good"
end

function AuctionScan.Status(item, price)
	if type(price) ~= "number" then return nil end
	local t = AuctionScan.Trend(item)
	if not t then return nil end
	if price > t.hi then return "expensive" end
	if price > (t.md + t.hi) / 2 then return "rising" end
	if price < t.lo then return "cheap" end
	return "normal"
end

ns.OnLogin(function()
	for _, rec in pairs(all()) do
		if type(rec) == "table" and type(rec.days) == "table" then prune(rec) end
	end
end)

---------------------------------------------------------------------------
-- The scan
---------------------------------------------------------------------------

local state, why = "idle", nil
local run -- the running scan: { queriedAt, baseline, lastProgress, lastChange, listed, total, next, cursor, done, read, priced, skipped, units, asked }

local function announce()
	ns.Fire("AUCTION_SCAN_CHANGED", state)
end

local function setState(s, reason)
	state, why = s, reason
	if s ~= "querying" and s ~= "scanning" then run = nil end
	announce()
end

function AuctionScan.State() return state, why end

function AuctionScan.Progress()
	if state ~= "scanning" or not run then return nil end
	return run.done, run.total
end

function AuctionScan.Summary()
	local rec = history(false)
	local s = rec and rec.summary
	return type(s) == "table" and s or nil
end

local function houseOpen()
	local F = AuctionHouseFrame
	return F and F.IsShown and F:IsShown() and true or false
end

local function count()
	local n = C_AuctionHouse.GetNumReplicateItems()
	return type(n) == "number" and n or 0
end

local function isPlayer(owner, ownerFull)
	local name = Compat.GetPlayerInfo().name
	if not name then return false end
	if owner == name or ownerFull == name then return true end
	local realm = GetRealmName and GetRealmName()
	return type(realm) == "string" and ownerFull == name .. "-" .. realm:gsub("%s", "")
end

-- Reads row i (0-based): "read" (priced), "skipped" (left out) or nil while it waits for the client. The price data
-- (item id, count, buyout) is the server's: a row carrying them is read whether its item is loaded or not. A row
-- without its item id, or not loaded and without a buyout or count, waits; its item is asked for once per scan (an
-- item never seen this session would otherwise never come).
local function readRow(i, units, asked)
	local _, _, quantity, _, _, _, _, _, _, buyout, _, _, _, owner, ownerFull, _, item, hasAllInfo = C_AuctionHouse.GetReplicateItemInfo(i)
	if type(item) ~= "number" or item <= 0 then return nil end
	local priced = type(buyout) == "number" and buyout > 0
	local counted = type(quantity) == "number" and quantity > 0
	if not hasAllInfo and not (priced and counted) then
		if not asked[item] then
			asked[item] = true
			local C = C_Item
			if C and type(C.RequestLoadItemDataByID) == "function" then pcall(C.RequestLoadItemDataByID, item) end
		end
		return nil
	end
	if not priced or isPlayer(owner, ownerFull) then return "skipped" end
	quantity = counted and quantity or 1
	local each = quantity > 1 and floor(buyout / quantity) or buyout
	local prices = units[item]
	if not prices then
		prices = {}
		units[item] = prices
	end
	prices[each] = (prices[each] or 0) + quantity
	return "read"
end

-- The smallest price whose units, cheapest first, reach share of all.
local function percentile(list, total, share)
	local want, sum = share * total, 0
	for _, e in ipairs(list) do
		sum = sum + e[2]
		if sum >= want then return e[1] end
	end
	return list[#list][1]
end

local function condense(prices, t)
	local list, n = {}, 0
	for p, q in pairs(prices) do
		list[#list + 1] = { p, q }
		n = n + q
	end
	sort(list, function(a, b) return a[1] < b[1] end)
	return { min = list[1][1], lo = percentile(list, n, 0.1), md = percentile(list, n, 0.5), hi = percentile(list, n, 0.9), n = n, t = t }
end

-- A whole scan replaces its day; a partial one (keep) only updates the items it read. Returns the items stored.
local function store(units, keep)
	local rec = history(true)
	local t = Compat.Now()
	local key = floor(t / DAY)
	local day = keep and type(rec.days[key]) == "table" and rec.days[key] or {}
	local items = 0
	for item, prices in pairs(units) do
		if next(prices) then
			day[item] = condense(prices, t)
			items = items + 1
		end
	end
	rec.days[key] = day
	rec.last = t
	prune(rec)
	local E = ns.Engine
	if E and E.RequestUpdate then E.RequestUpdate() end
	return items
end

-- 48210 -> "48,210" (the client's own grouping when it has one).
local function num(n)
	if type(BreakUpLargeNumbers) == "function" then return BreakUpLargeNumbers(n) end
	local s = tostring(floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function L(key) return ns.L and ns.L[key] or key end

-- The summary's result in one line.
local function resultLine(s)
	if s.state == "done" then
		return L("Auction scan: %s listings, %s items priced."):format(num(s.listings), num(s.items))
	end
	if s.why == "cooldown" then
		return L("The house did not answer: a full scan can only run every so often. Try again later.")
	end
	return L("Auction scan stopped: %s listings still loading; %s items priced so far."):format(num(s.waited), num(s.items))
end
AuctionScan.ResultLine = resultLine

-- The scan's end: the summary kept in the house's record and said in chat.
local function finish(r, n, items, s, reason)
	local sum = {
		listings = n, read = r.priced, skipped = r.skipped, waited = math.max(0, n - r.priced - r.skipped), items = items,
		state = s == "idle" and "done" or "failed", why = reason, at = Compat.Now(),
	}
	history(true).summary = sum
	local line = resultLine(sum)
	if items > 0 then line = line .. " " .. L("Saved at your next logout or /reload.") end
	if ns.Print then ns.Print(line) end
	setState(s, reason)
end

local tick

local function schedule(r)
	ns.After(0, function()
		if run == r then tick() end
	end)
end

-- One frame of the scan.
tick = function()
	local r = run
	if not r then return end
	local now = GetTime()
	local n = count()
	if state == "querying" then
		-- The client may empty the list after the query: a list growing again from there is an answer.
		if n == 0 then r.baseline = 0 end
		if not r.listed and (n == r.baseline or n == 0) then
			if now - r.queriedAt >= AuctionScan.QUERY_TIMEOUT then return finish(r, 0, 0, "failed", "cooldown") end
			return schedule(r)
		end
		r.lastProgress = now -- r.total stays 0: the count has not held a frame yet
		setState("scanning")
		run = r
	end
	if n < r.total then
		-- A new list replaced the one being read: read it from the start.
		r.next, r.cursor, r.done, r.priced, r.skipped, r.read, r.units = 0, 0, 0, 0, 0, {}, {}
	end
	local grew = n ~= r.total
	if grew then r.lastProgress, r.lastChange = now, now end
	r.total = n
	local looked, progressed, wrapped = 0, false, false
	local i = r.cursor
	if i >= n then i = r.next end
	while i < n and looked < AuctionScan.BATCH do
		if not r.read[i] then
			looked = looked + 1
			local got = readRow(i, r.units, r.asked)
			if got then
				r.read[i], r.done, progressed = true, r.done + 1, true
				if got == "read" then r.priced = r.priced + 1 else r.skipped = r.skipped + 1 end
			end
		end
		i = i + 1
		if i >= n and not wrapped then
			wrapped = true
			i = r.next
		end
	end
	r.cursor = i
	while r.read[r.next] do
		r.read[r.next] = nil
		r.next = r.next + 1
	end
	if progressed then r.lastProgress = now end
	if r.done >= n and n > 0 and not grew and (r.listed or now - r.lastChange >= AuctionScan.SETTLE) then
		return finish(r, n, store(r.units), "idle")
	end
	if now - r.lastProgress >= AuctionScan.STALL_TIMEOUT then
		-- Rows that never came: what was read is kept, the scan still reported as failed.
		local items = r.done > 0 and store(r.units, true) or 0
		return finish(r, n, items, "failed", "timeout")
	end
	schedule(r)
end

function AuctionScan.Start()
	if state == "querying" or state == "scanning" then return false, "busy" end
	local AH = C_AuctionHouse
	if not (AH and type(AH.ReplicateItems) == "function" and type(AH.GetNumReplicateItems) == "function" and type(AH.GetReplicateItemInfo) == "function") then
		return false, "unavailable"
	end
	if not houseOpen() then return false, "closed" end
	AH.ReplicateItems()
	local r = {
		queriedAt = GetTime(), baseline = count(), total = 0, next = 0, cursor = 0, done = 0, priced = 0, skipped = 0,
		read = {}, units = {}, asked = {},
	}
	r.lastProgress, r.lastChange = r.queriedAt, r.queriedAt
	setState("querying")
	run = r
	schedule(r)
	return true
end

function AuctionScan.Abort()
	if state ~= "querying" and state ~= "scanning" then return false end
	setState("idle")
	return true
end

-- The replicate list's update: the answer came (not on the query's own frame, when the client empties the list), or
-- the client delivered more of it; either is progress.
ns.RegisterEvent("REPLICATE_ITEM_LIST_UPDATE", function()
	local r = run
	if not r or GetTime() == r.queriedAt then return end
	r.listed = true
	r.lastProgress = GetTime()
end)

-- An item the scan asked for arrived: progress, its rows read on the next frames.
local function itemLoaded(_, item)
	local r = run
	if r and r.asked[item] then r.lastProgress = GetTime() end
end
ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", itemLoaded)
ns.RegisterEvent("GET_ITEM_INFO_RECEIVED", itemLoaded)

ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
	if state == "querying" or state == "scanning" then setState("idle") end
end)

-- /ar scan: the last full scan's numbers (or the running scan's progress).
local function scanCommand()
	if state == "querying" then return ns.Print(L("Asking the house for every listing\226\128\166")) end
	if state == "scanning" and run then return ns.Print(L("Scanning %d of %d\226\128\166"):format(run.done, run.total)) end
	local s = AuctionScan.Summary()
	if not s then return ns.Print(L("No full scan yet")) end
	ns.Print(resultLine(s))
	local when = type(date) == "function" and date("%Y-%m-%d %H:%M", s.at or 0) or tostring(s.at)
	ns.Print(L("Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."):format(
		when, num(s.listings or 0), num(s.read or 0), num(s.skipped or 0), num(s.waited or 0), num(s.items or 0)))
end
ns.OnInit(function()
	if ns.RegisterCommand then ns.RegisterCommand("scan", scanCommand, L("Show the last full auction scan's numbers"), true) end
end)
