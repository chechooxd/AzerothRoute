-- Auction prices on item tooltips (QoL/AuctionTooltip.lua; odd/tasks/auction-zygor.md, S5, S6): the lowest
-- listing, the suggested price, the 15-day trend and the price's status when a trend exists, and the data's age
-- (yellow over 10 minutes, red over 2 hours). Nothing for an item without a price, or a bound one.
-- Run with luajit Tests/auction_tooltip_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

-- A client without TooltipDataProcessor: Core/Hooks.lua falls back to GameTooltip's OnTooltipSetItem.
rawset(_G, "TooltipDataProcessor", false)

local now = 1763600000
_G.GetServerTime = function() return now end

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
assert(ns.AuctionTooltip, "QoL/AuctionTooltip.lua must set ns.AuctionTooltip")
local M = ns.Materials
assert(ns.Get("qol.auctionTooltip") == true, "the tooltip prices are on by default")

-- Items: 10 with a trend, 11 without, 12 never seen, 13 bound on pickup, 14 a soulbound copy of a tradeable item.
local bindType = { [13] = 1 }
_G.C_Item = _G.C_Item or {}
C_Item.GetItemInfo = function(id)
	return "Item " .. id, nil, 1, 10, 1, "", "", 20, "", 0, 5, 2, 0, bindType[id] or 0
end
_G.ITEM_SOULBOUND = "Soulbound"

-- GameTooltip as the client fills it: its own lines, then the addon's (AddLine / AddDoubleLine), counted.
local GT = GameTooltip
local shown -- the item link GameTooltip shows
local added -- the lines added: { text, r, g, b }
local own -- the client's lines (text)
GT.GetItem = function() return shown and "Item" or nil, shown end
GT.NumLines = function() return #own + #added end
GT.AddLine = function(_, text, r, g, b) added[#added + 1] = { text = text, r = r, g = g, b = b } end
GT.AddDoubleLine = function(_, left, right, r, g, b) added[#added + 1] = { text = left .. " " .. right, r = r, g = g, b = b } end
for i = 1, 4 do CreateFrame("Frame", "GameTooltipTextLeft" .. i) end

local function hover(item, clientLines)
	local cleared = GT:GetScript("OnTooltipCleared")
	if cleared then cleared(GT) end
	shown, added, own = "|cffffffff|Hitem:" .. item .. "::::::::18:::::|h[Item " .. item .. "]|h|r", {}, clientLines or { "Item " .. item }
	for i = 1, 4 do _G["GameTooltipTextLeft" .. i]:SetText(own[i]) end
	local onSet = GT:GetScript("OnTooltipSetItem")
	assert(onSet, "without TooltipDataProcessor, item tooltips are hooked through OnTooltipSetItem")
	onSet(GT)
	return added
end

local function texts(lines)
	local out = {}
	for i, l in ipairs(lines) do out[i] = l.text end
	return table.concat(out, " | ")
end

local function colour(line)
	return string.format("%.2f,%.2f,%.2f", line.r or -1, line.g or -1, line.b or -1)
end
local WHITE, YELLOW, RED, GREEN = "1.00,1.00,1.00", "1.00,0.93,0.00", "1.00,0.20,0.20", "0.30,1.00,0.30"

-- The history (D1): a scan record a day ago for item 10, so the trend exists while the search stays the freshest.
local day = math.floor(now / 86400)
local db = ns.DB()
db.auctionScan = { [M.House()] = { last = now - 86400, days = { [day - 1] = {
	[10] = { min = 11000, lo = 10000, md = 15000, hi = 20000, n = 50, t = now - 86400 },
	[14] = { min = 11000, lo = 10000, md = 15000, hi = 20000, n = 50, t = now - 86400 },
} } } }
-- Item 15: last seen two days ago, not by the newest scan (an empty market); 16: five days kept; 17: ten.
local days = db.auctionScan[M.House()].days
for d = 1, 10 do
	local t = days[day - d] or {}
	days[day - d] = t
	local r = { min = 11000, lo = 10000, md = 15000, hi = 20000, n = 50, t = now - d * 86400 }
	if d == 2 then t[15] = r end
	if d <= 5 then t[16] = r end
	t[17] = r
end

-- 1. A known price and a trend: lowest, suggested (undercut a step), low / typical / high, status, the history's
-- reliability (S4: low under 5 days, yellow), age.
M.NoteSearch(10, { { price = 12345, quantity = 4 }, { price = 13000, quantity = 2 } })
now = now + 300
local lines = hover(10)
assert(texts(lines) == "Auction: 1g 23s 45c | Suggested: 1g 22s 45c | Low / Typical / High: 1g / 1g 50s / 2g"
	.. " | Price status: normal | History: 1 day (low) | Updated 5 min ago", "the lines of a priced item with a trend: " .. texts(lines))
assert(colour(lines[5]) == YELLOW, "a low history: yellow, " .. colour(lines[5]))
assert(colour(lines[6]) == WHITE, "five minutes old: the normal colour, " .. colour(lines[6]))

-- 2. The status word follows the price against the trend, coloured.
M.NoteSearch(10, { { price = 9000, quantity = 1 } })
lines = hover(10)
assert(lines[4].text == "Price status: cheap", "under the low: cheap, " .. tostring(lines[4].text))
local cheap = colour(lines[4])
M.NoteSearch(10, { { price = 18000, quantity = 1 } })
lines = hover(10)
assert(lines[4].text == "Price status: rising", "over the typical-to-high middle: rising, " .. tostring(lines[4].text))
local rising = colour(lines[4])
M.NoteSearch(10, { { price = 25000, quantity = 1 } })
lines = hover(10)
assert(lines[4].text == "Price status: expensive", "over the high: expensive, " .. tostring(lines[4].text))
assert(colour(lines[4]) == RED and rising ~= cheap and rising ~= RED and cheap ~= WHITE, "each status has its colour")
assert(texts(lines):find("Updated just now", 1, true), "a price seen this minute: " .. texts(lines))

-- 3. Without a trend: no trend line and no status.
M.NoteSearch(11, { { price = 500, quantity = 1 } })
lines = hover(11)
assert(texts(lines) == "Auction: 5s | Suggested: 4s 95c | Updated just now", "no trend, no trend lines: " .. texts(lines))

-- 3b. Where the game writes money (GetMoneyString: the amounts with the gold, silver and copper icons), the
-- tooltip writes it the game's way.
_G.GetMoneyString = function(c) return "<coins " .. c .. ">" end
lines = hover(11)
_G.GetMoneyString = nil
assert(texts(lines) == "Auction: <coins 500> | Suggested: <coins 495> | Updated just now", "the game's coins: " .. texts(lines))

-- 4. The age's colour: the normal one up to 600 s, yellow over 600 s, red over 7200 s.
local base = now
local function ageLine(age)
	now = base + age
	local l = hover(11)
	return l[#l]
end
local l = ageLine(600)
assert(l.text == "Updated 10 min ago" and colour(l) == WHITE, "600 s: " .. l.text .. " " .. colour(l))
l = ageLine(601)
assert(l.text == "Updated 10 min ago" and colour(l) == YELLOW, "601 s: " .. l.text .. " " .. colour(l))
l = ageLine(7200)
assert(l.text == "Updated 2 h ago" and colour(l) == YELLOW, "7200 s: " .. l.text .. " " .. colour(l))
l = ageLine(7201)
assert(l.text == "Updated 2 h ago" and colour(l) == RED, "7201 s: " .. l.text .. " " .. colour(l))
l = ageLine(3 * 86400 + 5)
assert(l.text == "Updated 3 d ago" and colour(l) == RED, "days old: " .. l.text)
now = base

-- 4b. An empty market (S1): the newest scan did not see the item, its history did. No "Auction:" line (no listing
-- now), the suggested price the history's high x 1.2, "No competition", the trend and the history; no status, no age.
lines = hover(15)
assert(texts(lines) == "Suggested: 2g 40s | No competition | Low / Typical / High: 1g / 1g 50s / 2g | History: 1 day (low)",
	"an empty market: " .. texts(lines))
assert(colour(lines[2]) == WHITE and colour(lines[4]) == YELLOW, "the note and a low history's colours")

-- 4c. The history's reliability by days kept: fair (5 to 9) in the normal colour, good (10 or more) green.
local function historyLine(item)
	for _, h in ipairs(hover(item)) do
		if h.text:find("^History") then return h end
	end
end
l = historyLine(16)
assert(l and l.text == "History: 5 days (fair)" and colour(l) == WHITE, "five days: " .. texts(added))
l = historyLine(17)
assert(l and l.text == "History: 10 days (good)" and colour(l) == GREEN, "ten days: " .. texts(added))
assert(historyLine(11) == nil, "no trend: no history line")

-- 5. Nothing for an item never priced, one bound on pickup, or a soulbound copy.
assert(#hover(12) == 0, "no price, no lines: " .. texts(added))
M.NoteSearch(13, { { price = 700, quantity = 1 } })
assert(#hover(13) == 0, "a bind-on-pickup item gets no prices: " .. texts(added))
M.NoteSearch(14, { { price = 700, quantity = 1 } })
assert(#hover(14, { "Item 14", "|cffffffffSoulbound|r" }) == 0, "a soulbound item gets no prices: " .. texts(added))
assert(#hover(14, { "Item 14", "Binds when equipped" }) == 6, "the same item unbound gets them: " .. texts(added))

-- 6. The option turns them off: a toggle in the settings window, beside the auction-house buys (S5, S10).
loadPack("AzerothRoute_Options", {})
local O = assert(ns.UI.Options, "ns.UI.Options missing")
local toggle, buys, toggleAt, buysAt
for i, c in ipairs(O.AllControls()) do
	if c.key == "qol.auctionTooltip" and not toggle then toggle, toggleAt = c, i end
	if c.key == "qol.auctionBuys" and not buys then buys, buysAt = c, i end
end
assert(toggle, "the settings offer a toggle for qol.auctionTooltip")
assert(toggle.kind == "toggle" and toggle.label == ns.L["Auction prices on tooltips"],
	"the toggle's kind and label: " .. tostring(toggle.kind) .. " " .. tostring(toggle.label))
assert(type(toggle.help) == "string" and toggle.help == ns.L["Shows the lowest listing, the suggested price, the 15-day low, typical and high prices with the price's status, and how old the data is on item tooltips."],
	"the toggle's help: " .. tostring(toggle.help))
assert(type(toggle.search) == "string" and toggle.search:find("tooltip", 1, true) and toggle.search:find("auction", 1, true),
	"the toggle's search keywords: " .. tostring(toggle.search))
assert(buys and toggle.page == buys.page and toggle.tab == buys.tab and toggle.section == buys.section
	and toggleAt == buysAt + 1, "the toggle stands right after the auction-house buys")
ns.Set(toggle.key, false)
assert(#hover(11) == 0, "off: no lines")
ns.Set(toggle.key, true)
assert(#hover(11) == 3, "on again: the lines")

-- 7. Translations, in every locale.
local realGetLocale = _G.GetLocale
for _, locale in ipairs({ "esMX", "esES", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	_G.GetLocale = function() return locale end
	local t = { L = setmetatable({}, { __index = function(_, k) return k end }) }
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", t)
	for _, text in ipairs({ "Auction: %s", "Suggested: %s", "Low / Typical / High: %s / %s / %s",
		"Price status: cheap", "Price status: normal", "Price status: rising", "Price status: expensive", "Updated just now", "Updated today", "Updated %d min ago",
		"Updated %d h ago", "Updated %d d ago", "Auction prices on tooltips", "No competition", "History: 1 day (low)",
		"History: %d days (low)", "History: %d days (fair)", "History: %d days (good)",
		"Shows the lowest listing, the suggested price, the 15-day low, typical and high prices with the price's status, and how old the data is on item tooltips." }) do
		assert(t.L[text] ~= text, locale .. " translation missing: " .. text)
	end
end
_G.GetLocale = realGetLocale

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("auction tooltip: checked")
print("OK")
os.exit(0)
