-- The buy list's gaps left against Zygor (odd/tasks/auction-gaps.md, T2: S2, S3, S5, S6): a completed item moves the
-- list on to the next item left to buy and starts its search; each buy row says whether buying now pays, coloured
-- for the buyer; a full scan's end refreshes the materials window and the auction-buys list, once.
-- Run with luajit Tests/auction_gaps_buy_check.lua [generated addon directory].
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

-- The client's items.
local known = { [2589] = "Linen Cloth", [4306] = "Silk Cloth", [2592] = "Wool Cloth", [2770] = "Copper Ore" }
_G.C_Item = _G.C_Item or {}
C_Item.GetItemInfoInstant = function(x)
	if type(x) == "number" then
		if known[x] then return x, "", "", "", 0, 7, 5 end
		return nil
	end
	for id, name in pairs(known) do if name == x then return id, "", "", "", 0, 7, 5 end end
	return nil
end
C_Item.GetItemNameByID = function(id) return known[id] end
C_Item.GetItemInfo = function(x)
	local id = C_Item.GetItemInfoInstant(x)
	if not id then return nil end
	return known[id], "|Hitem:" .. id .. "|h[" .. known[id] .. "]|h", 1, 10, 1, "", "", 20, "", 0, 5
end
_G.ERR_AUCTION_WON_S = "You won an auction for %s"
local now = 1763600000
_G.GetServerTime = function() return now end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
local L = ns.L
local AB, AU, M, P, MA = ns.AuctionBuys, ns.UI.AuctionBuys, ns.Materials, ns.UI.SellAdvice, ns.UI.Materials
assert(type(AU.BuyStatus) == "function", "UI/AuctionBuys.lua must offer AuctionBuys.BuyStatus(item, count)")

-- The Auction House: its display modes and the search a row opens.
local D = { Buy = {}, ItemBuy = {}, CommoditiesBuy = {}, ItemSell = {}, CommoditiesSell = {}, Auctions = {} }
_G.AuctionHouseFrameDisplayMode = D
local AHF = CreateFrame("Frame", "AuctionHouseFrame")
AHF:Hide()
AHF.SetDisplayMode = function(self, mode) self.displayMode = mode end
AHF.GetDisplayMode = function(self) return self.displayMode end
AHF.SelectBrowseResult = function() end
_G.C_AuctionHouse = {
	MakeItemKey = function(id) return { itemID = id } end,
	GetItemKeyInfo = function() return {} end,
}
-- Every search the addon starts, as Materials.Search(item, count).
local calls = {}
local realSearch = M.Search
M.Search = function(item, count)
	calls[#calls + 1] = { item, count }
	return realSearch(item, count)
end
local function lastCall() return calls[#calls] end

-- The profession guide's materials to buy: 2 Copper Ore, less what was bought since.
local oreBase = M.Have(2770)
local oreNeed = 2
M.BuyRows = function()
	local left = oreNeed - (M.Have(2770) - oreBase)
	if left <= 0 then return {} end
	return { { item = 2770, name = "Copper Ore", toBuy = left, need = oreNeed, have = 0, section = "Mining 1-65" } }
end

local function win(name)
	now = now + 60
	mock:Fire("CHAT_MSG_SYSTEM", "You won an auction for " .. name)
	mock:RunTimers(3)
end

local function openHouse()
	AHF:Show()
	AHF.displayMode = D.Buy
	mock:Fire("AUCTION_HOUSE_SHOW")
	mock:RunTimers(3)
end

-- 1. S2 in the side panel's Buy mode: the list is Linen x2, Silk x3 (added by hand), then the guide's 2 Copper Ore.
assert(AB.Add("2 2589") and AB.Add("3 4306"), "items added by hand")
openHouse()
assert(P.Mode() == "buy", "the panel is in Buy mode: " .. tostring(P.Mode()))
local rows = P.BuyRows()
assert(rows[1].psItem == 2589 and rows[2].psItem == 4306 and rows[3].psItem == 2770, "the buy list's order")
rows[1]:Click()
assert(#calls == 1 and lastCall()[1] == 2589 and lastCall()[2] == 2, "a click searches the item for its count")
-- One won: some left, nothing moves on.
win("Linen Cloth")
assert(#calls == 1, "an item with some left to buy stays selected: " .. #calls)
-- The last one won: the next item left, its search started for its count.
win("Linen Cloth")
assert(#calls == 2, "a completed item moves on to the next: " .. #calls)
assert(lastCall()[1] == 4306 and lastCall()[2] == 3, "the next item and its count: " .. tostring(lastCall()[1]) .. " x" .. tostring(lastCall()[2]))
P.Layout()
rows = P.BuyRows()
assert(rows[1].psItem == 4306 and rows[1].Mark:IsShown(), "the panel marks the item searched")
assert(not rows[2].Mark:IsShown(), "and only that one")

-- 2. S2 in the auction-buys list window, the one shown once the panel is closed.
P.Close()
AU.Show()
local LW = assert(_G.AzerothRouteAuctionBuys, "the list window")
assert(LW:IsShown() and not P.Frame():IsShown(), "the list window is the one shown")
LW.orows[1].Search:Click()
assert(#calls == 3 and lastCall()[1] == 4306 and lastCall()[2] == 3, "the list window's Search searches the item")
win("Silk Cloth")
win("Silk Cloth")
assert(#calls == 3, "Silk not complete yet: " .. #calls)
win("Silk Cloth")
assert(#calls == 4 and lastCall()[1] == 2770 and lastCall()[2] == 2, "the list window moves on to the guide's material: "
	.. tostring(lastCall()[1]) .. " x" .. tostring(lastCall()[2]))

-- 3. Nothing left: nothing is searched.
win("Copper Ore")
assert(#calls == 4, "one ore left: no move")
win("Copper Ore")
assert(#M.BuyRows() == 0 and #AB.Own() == 0, "nothing left to buy")
assert(#calls == 4, "with nothing left nothing is searched: " .. #calls)

-- 4. The house closed: nothing is searched, though an item is left.
assert(AB.Add("1 2592") and AB.Add("1 2589"), "two more added by hand")
AU.Layout()
LW.orows[1].Search:Click()
assert(#calls == 5 and lastCall()[1] == 2592 and lastCall()[2] == 1)
AHF:Hide()
mock:Fire("AUCTION_HOUSE_CLOSED")
mock:RunTimers(3)
win("Wool Cloth")
assert(#AB.Own() == 1 and AB.Own()[1].item == 2589, "Wool complete, Linen left")
assert(#calls == 5, "the house closed: no search: " .. #calls)

-- 5. S3: the buy status, from the buyer's side: the lowest price (Materials.Price) against the trend (AuctionScan).
local trends = { [2589] = { lo = 100, md = 200, hi = 300, days = 5 } }
ns.AuctionScan.Trend = function(item) return trends[item] end
local each = {}
M.Price = function(item, count)
	local p = each[item]
	if not p then return nil end
	return p * (count or 1), { each = p, age = 0, source = "search" }
end
local function colored(hex, word) return "|cff" .. hex .. word .. "|r" end
local cases = {
	{ 99, "cheap", colored("4dff4d", L["Good price"]) },
	{ 100, "normal", colored("ffffff", L["Fair price"]) },
	{ 250, "normal", colored("ffffff", L["Fair price"]) },
	{ 251, "rising", colored("ff991a", L["Rising"]) },
	{ 300, "rising", colored("ff991a", L["Rising"]) },
	{ 301, "expensive", colored("ff3333", L["Better wait"]) },
}
for _, c in ipairs(cases) do
	each[2589] = c[1]
	local key, text = AU.BuyStatus(2589, 4)
	assert(key == c[2] and text == c[3], c[1] .. ": " .. tostring(key) .. " " .. tostring(text))
end
each[2589] = 301
-- No trend, or no price: no status.
assert(AU.BuyStatus(2592, 1) == nil, "an item with no price has no status")
each[2592] = 50
assert(AU.BuyStatus(2592, 1) == nil, "an item with no trend has no status")

-- The rows: the list window's (house closed: no Search; it went with the house) and the panel's.
AU.Show()
local why = LW.orows[1].Why:GetText()
assert(why:find(colored("ff3333", L["Better wait"]), 1, true) == 1, "the list window's row starts with its status: " .. why)
assert(AB.Add("1 2592"), "Wool again")
AU.Layout()
local wool = LW.orows[2]
assert(wool.psItem == 2592 and not wool.Why:GetText():find("|cff", 1, true), "no trend: no status: " .. wool.Why:GetText())
P.Open()
openHouse()
assert(P.Mode() == "buy", "the panel is back")
rows = P.BuyRows()
assert(rows[1].psItem == 2589 and rows[1].Why:GetText():find(colored("ff3333", L["Better wait"]), 1, true) == 1,
	"the panel's row starts with its status: " .. rows[1].Why:GetText())
assert(rows[2].psItem == 2592 and not rows[2].Why:GetText():find("|cff", 1, true), "the panel: no trend, no status")
each[2589] = 99
P.Layout()
assert(P.BuyRows()[1].Why:GetText():find(colored("4dff4d", L["Good price"]), 1, true) == 1, "the panel follows the price")

-- 6. S5: a full scan's end refreshes the materials window and the list window, once each, only when shown.
mock:RunTimers(5)
AHF:Hide()
mock:Fire("AUCTION_HOUSE_CLOSED")
mock:RunTimers(3)
MA.Show()
AU.Show()
local MF = assert(_G.AzerothRouteMaterials or (function()
	for _, f in ipairs(mock.frames) do if f._name == "AzerothRouteMaterials" then return f end end
end)(), "the materials window")
MF:Show()
LW:Show()
local laid = { materials = 0, list = 0 }
local realMA, realAU = MA.Layout, AU.Layout
MA.Layout = function() laid.materials = laid.materials + 1 end
AU.Layout = function() laid.list = laid.list + 1 end
mock:RunTimers(5)
laid.materials, laid.list = 0, 0
local function scan(states)
	for _, s in ipairs(states) do ns.Fire("AUCTION_SCAN_CHANGED", s) end
	mock:RunTimers(3)
end
scan({ "querying" })
scan({ "scanning" })
scan({ "scanning", "scanning" })
assert(laid.materials == 0 and laid.list == 0, "no refresh while the scan runs: " .. laid.materials .. " " .. laid.list)
scan({ "idle" })
assert(laid.materials == 1, "the materials window refreshes once after the scan: " .. laid.materials)
assert(laid.list == 1, "the list window refreshes once after the scan: " .. laid.list)
-- A failed query, then idle: no scan ended.
scan({ "querying", "failed", "idle" })
assert(laid.materials == 1 and laid.list == 1, "no scan, no refresh: " .. laid.materials .. " " .. laid.list)
-- Hidden windows are not refreshed.
MF:Hide()
LW:Hide()
scan({ "querying", "scanning", "idle" })
assert(laid.materials == 1 and laid.list == 1, "hidden windows are not refreshed: " .. laid.materials .. " " .. laid.list)
MA.Layout, AU.Layout = realMA, realAU

-- 7. S6: translations.
local realGetLocale = _G.GetLocale
for _, locale in ipairs({ "esMX", "esES", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	_G.GetLocale = function() return locale end
	local t = { L = setmetatable({}, { __index = function(_, k) return k end }) }
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", t)
	for _, text in ipairs({ "Good price", "Fair price", "Rising", "Better wait" }) do
		assert(rawget(t.L, text) and t.L[text] ~= text, locale .. " translation missing: " .. text)
	end
end
_G.GetLocale = realGetLocale

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("auction gaps buy: checked")
print("OK")
os.exit(0)
