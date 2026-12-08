-- The full Auction House scan (Core/AuctionScan.lua): one ReplicateItems query prices every item, its rows read in
-- batches, kept as one condensed record per item per day for 15 days; the trend and price status over those days;
-- Materials.Price taking the freshest of the scan, the searches and Auctionator.
-- Run with luajit Tests/auction_scan_check.lua [generated addon directory].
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

-- The server's clock (days) and the frame clock (timeouts) are the test's.
local DAY = 86400
local serverNow = 20000 * DAY + 3600
_G.GetServerTime = function() return serverNow end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
local A = assert(ns.AuctionScan, "Core/AuctionScan.lua must set ns.AuctionScan")
local M = ns.Materials

-- The house's replicate list: rows { item, count, buyout, owner, all = hasAllInfo }, read 0-based.
local rows, queries = {}, 0
local clearOnQuery = true
_G.C_AuctionHouse = {
	ReplicateItems = function()
		queries = queries + 1
		if clearOnQuery then rows = {} end
	end,
	GetNumReplicateItems = function() return #rows end,
	GetReplicateItemInfo = function(i)
		local r = rows[i + 1]
		if not r then return nil end
		-- A row the client has not loaded: its item id is there (Auctionator loads the item from it), the rest not yet.
		if r.all == false then return nil, nil, -1, -1, nil, 0, nil, 0, 0, 0, 0, nil, nil, nil, nil, 0, r[1], false end
		return "Item " .. r[1], 134400, r[2], 1, true, 1, 0, 0, 0, r[3], 0, false, nil, r[4] or "Someone", r[4] and (r[4] .. "-Forever") or "Someone-Forever", 0, r[1], true
	end,
	GetReplicateItemLink = function(i)
		local r = rows[i + 1]
		return r and r.all ~= false and ("|Hitem:" .. r[1] .. "|h[Item " .. r[1] .. "]|h") or nil
	end,
}
local changes = 0
ns.On("AUCTION_SCAN_CHANGED", function() changes = changes + 1 end)
-- The client loads an item's data when asked (C_Item.RequestLoadItemDataByID).
local requested = {}
_G.C_Item = _G.C_Item or {}
C_Item.RequestLoadItemDataByID = function(id) requested[#requested + 1] = id end

local function tick(n)
	for _ = 1, n or 1 do
		mock.now = mock.now + 0.1
		mock:RunTimers(1)
	end
end

-- 1. The house closed: no scan.
local AHF = CreateFrame("Frame", "AuctionHouseFrame")
AHF:Hide()
local ok, why = A.Start()
assert(ok == false and why == "closed", "a closed house is not scanned: " .. tostring(why))
assert(A.State() == "idle" and A.Progress() == nil, "nothing runs")
assert(queries == 0)
AHF:Show()

-- 2. A scan: one query, rows read in batches, the player's own auctions and those without a buyout left out, a row
-- whose data the client is still loading waited for.
A.BATCH = 3
local before = changes
ok, why = A.Start()
assert(ok == true and why == nil, "the scan starts: " .. tostring(why))
assert(queries == 1, "one ReplicateItems query")
assert(A.State() == "querying", "querying: " .. tostring(A.State()))
assert(A.Progress() == nil, "no progress before the rows come")
assert(changes == before + 1, "the state change is announced")
ok, why = A.Start()
assert(ok == false and why == "busy" and queries == 1, "a second Start while scanning is refused: " .. tostring(why))
rows = {
	{ 100, 1, 100 }, -- 1 unit at 100
	{ 100, 4, 600 }, -- 4 units at 150
	{ 100, 1, 10, "Pato" }, -- the player's own: left out
	{ 101, 1, 0 }, -- no buyout: left out
	{ 102, 5, 500, all = false }, -- still loading: 5 units at 100
	{ 100, 5, 1000 }, -- 5 units at 200
	{ 103, 2, 0 }, -- no buyout
}
mock:Fire("REPLICATE_ITEM_LIST_UPDATE")
tick()
assert(A.State() == "scanning", "the rows came: scanning, " .. tostring(A.State()))
local done, total = A.Progress()
assert(total == 7 and done == 3, "a batch of three rows per frame: " .. tostring(done) .. "/" .. tostring(total))
tick()
done = A.Progress()
assert(done == 5, "the next batch passes the loading row and reads on: " .. tostring(done))
tick(5)
assert(A.State() == "scanning", "the loading row is waited for")
assert(#requested == 1 and requested[1] == 102, "the loading row's item is asked for, once: " .. table.concat(requested, ","))
assert(A.Progress() == 6 and A.Latest(100) == nil, "nothing stored before the last row")
rows[5].all = true
tick()
assert(A.State() == "idle", "the scan ends after the last row: " .. tostring(A.State()))
assert(A.Progress() == nil)
local r = A.Latest(100)
assert(r, "item 100 has today's record")
assert(r.min == 100 and r.lo == 100 and r.md == 150 and r.hi == 200 and r.n == 10 and r.t == serverNow,
	string.format("item 100: min %s lo %s md %s hi %s n %s", tostring(r.min), tostring(r.lo), tostring(r.md), tostring(r.hi), tostring(r.n)))
local _, age = A.Latest(100)
assert(age == 0, "the record's age: " .. tostring(age))
local r102 = A.Latest(102)
assert(r102 and r102.min == 100 and r102.md == 100 and r102.n == 5, "a waited-for row is read, its buyout over its count")
assert(A.Latest(101) == nil and A.Latest(103) == nil, "an item listed only without a buyout has no record")
assert(A.LastScan() == serverNow, "the last scan's time")
assert(changes >= before + 3, "querying, scanning and the end are announced")

-- Per auction house: the other faction's house has none of it.
mock.player.faction = "Alliance"
assert(A.Latest(100) == nil and A.LastScan() == nil, "another house's prices are its own")
mock.player.faction = "Horde"

-- 3. Abort: the scan stops, nothing stored, no more reads.
A.BATCH = 1
assert(A.Start())
rows = { { 100, 1, 1 }, { 100, 1, 1 }, { 100, 1, 1 } }
tick()
assert(A.State() == "scanning" and A.Progress() == 1)
before = changes
assert(A.Abort() == true, "Abort stops a running scan")
assert(A.State() == "idle" and A.Progress() == nil, "aborted: idle")
assert(changes == before + 1, "the abort is announced")
tick(5)
assert(A.State() == "idle" and A.Latest(100).min == 100, "an aborted scan stores nothing")
assert(A.Abort() == false, "nothing to abort")

-- 4. No answer in QUERY_TIMEOUT (5 s) after the query: failed, the scan still on cooldown.
A.BATCH = 1000
clearOnQuery = false
rows = { { 100, 1, 1 } } -- the last answer's rows stay; the count never grows
assert(A.Start())
mock.now = mock.now + 4.8
mock:RunTimers(1)
assert(A.State() == "querying", "4.8 s: still waiting")
mock.now = mock.now + 0.3
mock:RunTimers(1)
local state, reason = A.State()
assert(state == "failed" and reason == "cooldown", "5 s without an answer: " .. tostring(state) .. " " .. tostring(reason))
assert(A.Latest(100).min == 100, "a failed scan stores nothing")
tick(3)
assert(A.State() == "failed", "a failed scan stays failed until the next")
clearOnQuery = true

-- 5. STALL_TIMEOUT (30 s) without progress while the rows come: failed.
ok = A.Start()
assert(ok, "a failed scan can be started again")
rows = { { 104, 1, 50 }, { 104, 1, 60, all = false } }
tick()
assert(A.State() == "scanning" and A.Progress() == 1)
mock.now = mock.now + 29.5
mock:RunTimers(1)
assert(A.State() == "scanning", "29.6 s: still waiting for the row")
mock.now = mock.now + 0.6
mock:RunTimers(1)
state, reason = A.State()
assert(state == "failed" and reason == "timeout", "30 s without progress: " .. tostring(state) .. " " .. tostring(reason))
local r104 = A.Latest(104)
assert(r104 and r104.min == 50 and r104.n == 1, "a timed-out scan keeps the rows it read")
assert(A.Latest(100) and A.Latest(100).min == 100, "a partial scan adds to its day: the items read earlier that day stay")

-- Closing the house stops a scan.
assert(A.Start())
mock:Fire("AUCTION_HOUSE_CLOSED")
assert(A.State() == "idle", "closing the house ends the scan")
tick(2)
assert(A.State() == "idle")

-- 6. 15 days: one record per item per day; the trend is the median of each day's lo, md and hi over the days kept;
-- a day older than 15 days is dropped.
local function scanAt(when, list)
	serverNow = when
	assert(A.Start())
	rows = list
	tick(3)
	assert(A.State() == "idle", "scan at day " .. math.floor(when / DAY) .. " ended: " .. tostring(A.State()))
end
-- 1 unit at a, 4 at b, 4 at c, 1 at d: lo a, md b, hi c.
local function spread(item, a, b, c, d)
	return { { item, 1, a }, { item, 4, b * 4 }, { item, 4, c * 4 }, { item, 1, d } }
end
local today = 20010 * DAY + 7200
scanAt(today - 15 * DAY, spread(200, 1000, 1000, 1000, 1000))
assert(A.Trend(200).days == 1)
scanAt(today - 14 * DAY, spread(200, 10, 20, 30, 99))
scanAt(today - 1 * DAY, spread(200, 40, 50, 65, 99))
scanAt(today, spread(200, 5, 25, 90, 99))
local t = A.Trend(200)
assert(t and t.days == 3, "the day 15 days back is dropped, 14 kept: " .. tostring(t and t.days))
assert(t.lo == 10 and t.md == 25 and t.hi == 65, string.format("median per field: lo %s md %s hi %s", tostring(t.lo), tostring(t.md), tostring(t.hi)))
local l200 = A.Latest(200)
assert(l200.lo == 5 and l200.md == 25 and l200.hi == 90 and l200.min == 5, "Latest is today's")
-- A new scan the same day replaces that day's record.
scanAt(today + 600, spread(200, 6, 25, 90, 99))
t = A.Trend(200)
assert(t.days == 3 and A.Latest(200).lo == 6, "a rescan replaces the day's record")
assert(A.Trend(999) == nil, "no record: no trend")
-- An item the newest scan did not see keeps its older days.
assert(A.Latest(100) and A.Latest(100).t < today, "an item not seen today keeps its last record")

-- 7. Status against the trend lo 10, md 25, hi 65 ((md + hi) / 2 = 45).
local cases = {
	{ 66, "expensive" }, { 65, "rising" }, { 46, "rising" }, { 45, "normal" }, { 25, "normal" },
	{ 10, "normal" }, { 9, "cheap" },
}
scanAt(today + 1200, spread(200, 5, 25, 90, 99))
for _, c in ipairs(cases) do
	local s = A.Status(200, c[1])
	assert(s == c[2], "Status(" .. c[1] .. "): " .. tostring(s) .. ", wants " .. c[2])
end
assert(A.Status(999, 50) == nil, "no trend: no status")
assert(A.Status(200, nil) == nil, "no price: no status")

-- 8. Materials.Price: the freshest of the scan, the searches and Auctionator.
scanAt(today + 3000, { { 300, 1, 700 }, { 300, 3, 2700 } })
serverNow = today + 4000
local price, info = M.Price(300, 2)
assert(price == 1400 and info.source == "scan" and info.each == 700 and info.age == 1000,
	"only the scan: " .. tostring(price) .. " " .. tostring(info and info.source) .. " " .. tostring(info and info.age))
M.NoteSearch(300, { { price = 650, quantity = 1 }, { price = 800, quantity = 5 } })
price, info = M.Price(300, 2)
assert(price == 650 + 800 and info.source == "search" and info.age == 0, "a newer search wins: " .. tostring(info.source))
serverNow = today + 5000
scanAt(today + 5000, { { 300, 1, 720 } })
price, info = M.Price(300, 2)
assert(price == 1440 and info.source == "scan" and info.each == 720, "a newer scan wins: " .. tostring(info.source))
-- Same time: the search, which prices the count listing by listing.
M.NoteSearch(300, { { price = 710, quantity = 1 }, { price = 800, quantity = 5 } })
price, info = M.Price(300, 2)
assert(info.source == "search", "a tie goes to the search")
-- Auctionator: its age is in whole days; ours wins on the same day, it wins on a fresher day.
local atorPrice, atorDays = 900, 0
_G.Auctionator = { API = { v1 = {
	GetAuctionPriceByItemID = function() return atorPrice end,
	GetAuctionAgeByItemID = function() return atorDays end,
} } }
scanAt(today + 6000, { { 301, 1, 500 } })
serverNow = today + 6000 + 3 * 3600
price, info = M.Price(301, 1)
assert(info.source == "scan", "Auctionator from today does not beat today's scan: " .. tostring(info.source))
serverNow = today + 6000 + 2 * DAY
price, info = M.Price(301, 1)
assert(price == 900 and info.source == "auctionator" and info.age == 0, "Auctionator fresher by days wins: " .. tostring(info.source))
atorDays = 3
price, info = M.Price(301, 1)
assert(info.source == "scan" and info.age == 2 * DAY, "an older Auctionator loses: " .. tostring(info.source))
price, info = M.Price(302, 2)
assert(price == 1800 and info.source == "auctionator", "Auctionator alone still prices")
_G.Auctionator = nil
assert(M.Price(302, 1) == nil, "no source: no price")

-- Past 15 days nothing is read.
serverNow = today + 20 * DAY
assert(A.Trend(200) == nil and A.Latest(300) == nil and A.Status(200, 50) == nil, "past 15 days nothing is read")
price, info = M.Price(300, 1)
assert(price == nil, "nor priced: " .. tostring(info and info.source))

-- 9. The history's reliability (odd/tasks/auction-gaps.md, S4), from the days kept: none (0), low (under 5), fair
-- (under 10), good.
assert(A.Quality(400) == "none", "no day: none, " .. tostring(A.Quality(400)))
local start = serverNow
local want = { [1] = "low", [4] = "low", [5] = "fair", [9] = "fair", [10] = "good" }
for d = 1, 10 do
	scanAt(start + (d - 1) * DAY, { { 400, 1, 100 } })
	assert(A.Trend(400).days == d, "days kept: " .. tostring(A.Trend(400).days))
	if want[d] then assert(A.Quality(400) == want[d], d .. " days: " .. tostring(A.Quality(400)) .. ", wants " .. want[d]) end
end
assert(A.Quality(999) == "none", "an item never seen: none")

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("auction scan: checked")
print("OK")
os.exit(0)
