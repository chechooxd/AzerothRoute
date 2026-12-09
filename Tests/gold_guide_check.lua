-- The gold guide (Core/GoldGuide.lua, UI/GoldGuide.lua; odd/tasks/zygor-rest.md S4, S5). Crafting profit: the
-- recipes the character knows (read from its open profession windows), the materials priced at auction (or at a
-- merchant for the reagents merchants sell) against the product's auction value after the house's 5% cut (or its
-- merchant price when that is more), ranked by profit, with the prices' age and the product's history quality; only
-- recipes whose prices are all known. Gold per hour on the gathering routes: measured from the player's own gathering
-- while following a route (items from gathering nodes, time on the route), stored per route, priced the same way.
-- Run with luajit Tests/gold_guide_check.lua [generated addon directory].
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

-- Whatever spends gold or crafts: recorded, must never be called.
local spent = {}
local function spend(name) return function(...) spent[#spent + 1] = name end end
_G.DoTradeSkill = spend("DoTradeSkill")
_G.BuyMerchantItem = spend("BuyMerchantItem")
_G.PlaceAuctionBid = spend("PlaceAuctionBid")

-- The client's classic trade-skill window: rows { name, kind, link item, made min, made max, reagents { item, count } }.
local window = {}
local windowName = "Tailoring"
_G.GetTradeSkillLine = function() return windowName, 75, 150 end
_G.GetNumTradeSkills = function() return #window end
_G.GetTradeSkillInfo = function(i) local r = window[i] return r and r[1], r and r[2] end
_G.GetTradeSkillItemLink = function(i) local r = window[i] return r and r[3] and ("|Hitem:" .. r[3] .. "::|h[x]|h") or nil end
_G.GetTradeSkillNumMade = function(i) local r = window[i] return r and r[4], r and r[5] end
_G.GetTradeSkillNumReagents = function(i) local r = window[i] return r and r[6] and #r[6] or 0 end
_G.GetTradeSkillReagentInfo = function(i, j) local g = window[i][6][j] return "R", nil, g[2], 0 end
_G.GetTradeSkillReagentItemLink = function(i, j) local g = window[i][6][j] return g[1] and ("|Hitem:" .. g[1] .. "::|h[x]|h") or nil end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

local GG = assert(ns.GoldGuide, "Core/GoldGuide.lua must set ns.GoldGuide")
local GV = assert(ns.UI.GoldGuide, "UI/GoldGuide.lua must set ns.UI.GoldGuide")
local M, L = ns.Materials, ns.L

local ranks = { Tailoring = 75 }
ns.Compat.GetSkillRank = function(line) return ranks[line] end
local sells = { [7026] = 150, [4307] = 1200 }
_G.C_Item = _G.C_Item or {}
C_Item.GetItemInfo = function(id) return "Item " .. id, nil, 1, 10, 1, "", "", 20, "", 0, sells[id] or 0 end

-- 0. At load: no recipes, no merchant prices, no route figures.
local list, skipped = GG.Crafting()
assert(#list == 0 and skipped == 0, "nothing known at load")
assert(GG.VendorPrice(2320) == nil, "no merchant price at load")
assert(GG.PerHour("1429:182") == nil, "no route measured at load")

-- 1. Merchant prices are learned at a merchant: unlimited stock, plain gold price, per unit; the rest is not.
local merchant = {
	{ 2320, 50, 5, -1 }, -- Coarse Thread: 5 for 50c, unlimited
	{ 2324, 25, 1, 3 }, -- a limited-stock dye: not a reliable source
	{ 4291, 500, 1, -1, true }, -- paid with tokens: not gold
}
_G.GetMerchantNumItems = function() return #merchant end
_G.GetMerchantItemID = function(i) return merchant[i][1] end
_G.GetMerchantItemInfo = function(i) local m = merchant[i] return "Item", nil, m[2], m[3], m[4], true, true, m[5] or false end
mock:Fire("MERCHANT_SHOW")
mock:RunTimers(2)
assert(GG.VendorPrice(2320) == 10, "thread: 10c each, " .. tostring(GG.VendorPrice(2320)))
assert(GG.VendorPrice(2324) == nil, "a limited-stock item is not learned")
assert(GG.VendorPrice(4291) == nil, "an item paid with tokens is not learned")
assert(#spent == 0, "nothing bought at the merchant")

-- 2. Prices. Linen 100c (search, now); bolt 500c (search, now); thread 50c at auction (the merchant's 10c wins); the
-- bag 2000c from a full scan an hour old, seen on 10 days (history "good"); belt 100c; item 9000 80c; gloves none.
local now = ns.Compat.Now()
local day = math.floor(now / 86400)
local days = {}
for d = 0, 9 do days[day - d] = { [4238] = { min = 2000, lo = 1800, md = 2100, hi = 2400, n = 4, t = now - 3600 - d * 86400 } } end
ns.DB().auctionScan = { [M.House()] = { last = now - 3600, days = days } }
M.NoteSearch(2589, { { price = 100, quantity = 50 } })
M.NoteSearch(2996, { { price = 500, quantity = 50 } })
M.NoteSearch(2320, { { price = 50, quantity = 50 } })
M.NoteSearch(7026, { { price = 100, quantity = 5 } })
M.NoteSearch(9000, { { price = 80, quantity = 5 } })

-- 3. The profession window opens: its known recipes are read (headers and rows without a product or reagents left
-- out), and nothing is crafted.
window = {
	{ "Cloth", "header" },
	{ "Bolt of Linen Cloth", "easy", 2996, 1, 1, { { 2589, 2 } } },
	{ "Linen Bag", "easy", 4238, 1, 1, { { 2996, 3 }, { 2320, 1 } } },
	{ "Brown Linen Shirt", "easy", 2568, 1, 1, { { 2996, 1 }, { 2324, 1 } } }, -- the dye has no price
	{ "Heavy Linen Gloves", "easy", 4307, 1, 1, { { 2996, 2 }, { 2320, 1 } } }, -- no auction price for the gloves
	{ "Linen Belt", "easy", 7026, 1, 1, { { 2589, 1 } } }, -- the merchant pays more than the auction
	{ "Double Cloth", "easy", 9000, 2, 2, { { 2589, 1 } } }, -- makes two
	{ "Broken", "easy", nil, 1, 1, { { 2589, 1 } } }, -- no product: not read
	{ "Odd", "easy", 9100, 1, 1, { { nil, 1 } } }, -- a reagent without its item: not read
}
mock:Fire("TRADE_SKILL_SHOW")
mock:RunTimers(3)
assert(#spent == 0, "reading the recipes crafts nothing: " .. table.concat(spent, ","))
local recipes = GG.Recipes()
assert(recipes.Tailoring and recipes.Tailoring.count == 6, "six recipes read for Tailoring: " .. tostring(recipes.Tailoring and recipes.Tailoring.count))

-- 4. Ranked by profit; only recipes with every price.
list, skipped = GG.Crafting()
local order = {}
for i, e in ipairs(list) do order[i] = e.name end
assert(table.concat(order, ",") == "Linen Bag,Bolt of Linen Cloth,Double Cloth,Linen Belt", "the order: " .. table.concat(order, ","))
assert(skipped == 2, "the shirt (dye) and the gloves (no auction price) lack prices: " .. tostring(skipped))
local bag, bolt, double, belt = list[1], list[2], list[3], list[4]
assert(bag.cost == 3 * 500 + 10 and bag.value == 1900 and bag.profit == 1900 - 1510, "the bag: " .. bag.cost .. " " .. bag.value .. " " .. bag.profit)
assert(bag.reagents[2].source == "vendor" and bag.reagents[2].each == 10, "the thread is priced at the merchant")
assert(bag.age == 3600 and bag.quality == "good", "the bag's age is its oldest auction price, its history good: " .. tostring(bag.age) .. " " .. tostring(bag.quality))
assert(bolt.cost == 200 and bolt.value == 475 and bolt.profit == 275 and bolt.age == 0 and bolt.quality == "none", "the bolt")
assert(double.made == 2 and double.value == 2 * 76 and double.profit == 152 - 100, "two made: " .. double.value)
assert(belt.value == 150 and belt.sellTo == "vendor" and belt.profit == 50, "the merchant's price when it pays more: " .. tostring(belt.sellTo))
assert(bolt.sellTo == "auction" and bolt.profession == "Tailoring", "the bolt sells at auction")
-- A losing recipe stays, ranked last, its profit negative.
M.NoteSearch(9000, { { price = 10, quantity = 5 } })
list = GG.Crafting()
assert(list[#list].name == "Double Cloth" and list[#list].profit == 2 * 9 - 100, "a loss ranks last: " .. list[#list].name)

-- 5. The window read again with a collapsed list keeps the recipes it no longer shows.
local full = window
window = { { "Cloth", "header" }, full[2] }
mock:Fire("TRADE_SKILL_SHOW")
mock:RunTimers(3)
assert(GG.Recipes().Tailoring.count == 6, "a shorter list forgets nothing")
window = full
-- A profession the character dropped leaves the list.
ranks.Tailoring = nil
assert(#(GG.Crafting()) == 0, "a dropped profession's recipes are left out")
ranks.Tailoring = 75

-- 6. The modern client's recipes (C_TradeSkillUI schematics).
local realLine = _G.GetTradeSkillLine
_G.GetNumTradeSkills = nil
_G.GetTradeSkillLine = nil
_G.C_TradeSkillUI = {
	GetBaseProfessionInfo = function() return { professionID = 171, professionName = "Alchemy" } end,
	GetAllRecipeIDs = function() return { 3170, 3171 } end,
	GetRecipeInfo = function(id) return { recipeID = id, name = id == 3170 and "Elixir" or "Unknown one", learned = id == 3170 } end,
	GetRecipeSchematic = function(id) return { outputItemID = 3390, quantityMin = 1, quantityMax = 1,
		reagentSlotSchematics = { { reagents = { { itemID = 2589 } }, quantityRequired = 2, reagentType = 1 } } } end,
	CraftRecipe = spend("CraftRecipe"),
}
ranks.Alchemy = 50
M.NoteSearch(3390, { { price = 1000, quantity = 5 } })
mock:Fire("TRADE_SKILL_SHOW")
mock:RunTimers(3)
assert(GG.Recipes().Alchemy and GG.Recipes().Alchemy.count == 1, "only the learned recipe is read")
local found
for _, e in ipairs(GG.Crafting()) do if e.name == "Elixir" then found = e end end
assert(found and found.cost == 200 and found.value == 950 and found.profession == "Alchemy", "the elixir's profit")
assert(#spent == 0, "nothing crafted: " .. table.concat(spent, ","))
_G.GetTradeSkillLine = realLine

-- 7. The page: the crafting rows with the money, the skipped count.
local root = GV.Build(CreateFrame("Frame"), nil)
GV.Render()
local shown = GV.Shown()
assert(shown.recipes == #GG.Crafting() and shown.skipped == 2, "the page shows the ranked recipes: " .. tostring(shown.recipes))
local first = GV.Rows()[1]
assert(first.Title:GetText():find("Elixir", 1, true), "the first row is the best (750c): " .. tostring(first.Title:GetText()))
assert(first.Sub:GetText():find(ns.MoneyText(750), 1, true), "it shows the profit: " .. first.Sub:GetText())
local second = GV.Rows()[2]
assert(second.Title:GetText():find("Linen Bag", 1, true) and second.Sub:GetText():find(ns.MoneyText(390), 1, true), "then the bag")
assert(second.Sub:GetText():find(L["history good"], 1, true), "with its history: " .. second.Sub:GetText())
assert(second.Sub:GetText():find(L["prices %s old"]:format("1 h"), 1, true), "and its prices' age: " .. second.Sub:GetText())

-- 8. Gold per hour on a route: only what gathering nodes give while the route is followed, once per node.
local herb = "GameObject-0-1-0-12-1618-0000AAAA" -- Peacebloom's object
local loot = {}
_G.GetNumLootItems = function() return #loot end
_G.GetLootSlotLink = function(i) return "|Hitem:" .. loot[i][1] .. "::|h[x]|h" end
_G.GetLootSlotInfo = function(i) return nil, "x", loot[i][2] end
_G.GetLootSourceInfo = function(i) return loot[i][3], loot[i][2] end
M.NoteSearch(2447, { { price = 200, quantity = 50 } })
loot = { { 2447, 3, herb } }
mock:Fire("LOOT_OPENED")
assert(GG.PerHour("1429:182") == nil, "no route followed: nothing measured")
local route = { map = 1429, line = 182, points = { {}, {} } }
assert(GG.RouteKey(route) == "1429:182", "a route's key")
mock.now = 1000
ns.Fire("ROUTE_CHANGED", route, 1)
mock:Fire("LOOT_OPENED")
mock:Fire("LOOT_OPENED") -- the same node again (the window refreshed): not counted twice
loot = { { 2589, 2, "Creature-0-1-0-12-1234-0000BBBB" } }
mock:Fire("LOOT_OPENED") -- a mob's loot: not gathering
loot = { { 9999, 1, "GameObject-0-1-0-12-1617-0000CCCC" } } -- Silverleaf's node, an unpriced item
mock:Fire("LOOT_OPENED")
mock.now = 1300
ns.Fire("ROUTE_CHANGED", route, 2) -- the next spot: the same route
local gph, info = GG.PerHour("1429:182")
assert(info and info.secs == 300 and info.nodes == 2 and not info.enough, "5 minutes, two nodes, not enough yet: " .. tostring(info and info.secs))
mock.now = 2200
ns.Fire("ROUTE_CHANGED", nil, nil) -- stopped
mock.now = 5000 -- time off the route is not counted
gph, info = GG.PerHour("1429:182")
assert(info.secs == 1200 and info.enough, "20 minutes on the route: " .. tostring(info.secs))
assert(gph == math.floor(3 * 190 * 3600 / 1200), "gold per hour from the gathered items after the cut: " .. tostring(gph))
assert(info.nodesPerHour == 6 and info.unpriced == 1, "nodes per hour and the unpriced item: " .. tostring(info.nodesPerHour))
assert(GG.PerHour("1430:182") == nil, "another route is untouched")
assert(#spent == 0, "nothing spent")

-- A client without the loot's source: a gathering cast just before the loot counts it, nothing else.
_G.GetLootSourceInfo = nil
ns.Fire("ROUTE_CHANGED", route, 1)
loot = { { 2447, 1 } }
mock:Fire("LOOT_OPENED")
assert(select(2, GG.PerHour("1429:182")).nodes == 2, "loot without a gathering cast: not counted")
mock:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2366) -- Herb Gathering
mock:Fire("LOOT_OPENED")
assert(select(2, GG.PerHour("1429:182")).nodes == 3, "after Herb Gathering: counted")
mock.now = mock.now + 30
mock:Fire("LOOT_OPENED")
assert(select(2, GG.PerHour("1429:182")).nodes == 3, "one loot per cast")
ns.Fire("ROUTE_CHANGED", nil, nil)

-- 9. The page's gathering rows: a measured route shows its gold per hour.
ranks[182] = 60
ns.Routes.Candidates = function(line) return line == 182 and { { map = 1429, kinds = { 1 }, count = 12 }, { map = 1430, kinds = { 1 }, count = 9 } } or {} end
ns.Routes.Build = function(map, kinds, line) return { map = map, line = line, kinds = kinds, points = { {}, {}, {} }, length = 900 } end
GV.Render()
shown = GV.Shown()
assert(shown.routes == 2, "both routes listed: " .. tostring(shown.routes))
local measured, unmeasured = GV.RouteRows()[1], GV.RouteRows()[2]
assert(measured.Sub:GetText():find(ns.MoneyText(select(1, GG.PerHour("1429:182"))), 1, true), "the measured route's gold per hour: " .. measured.Sub:GetText())
assert(unmeasured.Sub:GetText():find(L["Not measured yet: follow this route and gather."], 1, true), "the other is not measured: " .. unmeasured.Sub:GetText())

-- 10. Translations: every locale has every key the Spanish one has.
local locales = GG.Locales()
local keys = 0
for _ in pairs(locales.es) do keys = keys + 1 end
assert(keys >= 20, "the strings are translated: " .. keys)
for _, loc in ipairs({ "es", "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	assert(locales[loc], "locale missing: " .. loc)
	for k in pairs(locales.es) do assert(locales[loc][k], loc .. " lacks: " .. k) end
end
assert(L["Gold guide"] == "Gold guide", "English keys")

assert(#spent == 0, "nothing spent or crafted: " .. table.concat(spent, ","))
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("gold_guide_check: OK")
