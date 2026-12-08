-- The auction-buys list's improvements (odd/tasks/auction-zygor.md, S9): a won auction (the client's
-- ERR_AUCTION_WON_S chat message) lowers what is left to buy of its item, and items added by hand
-- (UI/AuctionBuys.lua's Add box: a Shift-clicked link, an item id or name, a count before it) are kept per
-- character, shown with the guide's items and removable.
-- Run with luajit Tests/auction_buys_more_check.lua [generated addon directory].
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

-- The client's items: what GetItemInfoInstant, GetItemNameByID and GetItemInfo answer for.
local known = { [2589] = "Linen Cloth", [4306] = "Silk Cloth", [2592] = "Wool Cloth", [2770] = "Copper Ore" }
local function link(id) return "|cffffffff|Hitem:" .. id .. "::::::::18:::::|h[" .. known[id] .. "]|h|r" end
_G.C_Item = _G.C_Item or {}
-- id, type, subtype, equip slot, icon, class (7: trade goods), subclass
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
	return known[id], link(id), 1, 10, 1, "", "", 20, "", 0, 5
end
_G.ERR_AUCTION_WON_S = "You won an auction for %s"
local now = 1763600000
_G.GetServerTime = function() return now end
-- The chat's link insertion a Shift-click calls (no chat box open: it inserts nowhere).
_G.ChatEdit_InsertLink = function() return false end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
local L = ns.L
local AB, AU, M = ns.AuctionBuys, ns.UI.AuctionBuys, ns.Materials
assert(AB.Own and AB.Add and AB.Remove, "Quests/AuctionBuys.lua must offer AuctionBuys.Own, .Add and .Remove")

-- What the hand-added list holds: item -> count left, and its saved form.
local function own()
	local out = {}
	for _, e in ipairs(AB.Own()) do out[e.item] = e.need end
	return out
end
local function saved()
	local parts = {}
	for _, e in ipairs(AzerothRouteCharData.auctionOwn or {}) do parts[#parts + 1] = e.item .. "x" .. e.count end
	return table.concat(parts, ",")
end

-- 1. The list window's Add box: an item link with a count before it, an item id, an item name.
AU.Show()
local F = assert(_G.AzerothRouteAuctionBuys, "no list window")
local box = assert(F.AddBox, "the list window has an Add box")
local addButton = assert(F.AddButton, "the list window has an Add button")
box:SetText("3 " .. link(2589))
box:GetScript("OnEnterPressed")(box)
assert(own()[2589] == 3, "a link with a count adds that many: " .. tostring(own()[2589]))
assert(box:GetText() == "", "an added item clears the box")
box:SetText("4306")
addButton:Click()
assert(own()[4306] == 1, "an item id adds one")
box:SetText("Wool Cloth")
addButton:Click()
assert(own()[2592] == 1, "an item name the client knows adds one")
assert(saved() == "2589x3,4306x1,2592x1", "saved in the order added: " .. saved())

-- 2. Bad input is rejected: the saved list stays as it was, the box keeps the text and the window says why.
for _, bad in ipairs({ "nonsense thing", "99999", "   " }) do
	box:SetText(bad)
	addButton:Click()
	assert(saved() == "2589x3,4306x1,2592x1", "a bad input leaves the list unchanged: " .. bad)
	assert(box:GetText() == bad, "the box keeps a rejected input")
end
box:SetText("nonsense thing")
addButton:Click()
assert(F.AddError:IsShown() and F.AddError:GetText() == string.format(L["No item found for \"%s\". Shift-click an item, or type its name or id."], "nonsense thing"),
	"the window says why: " .. tostring(F.AddError:GetText()))
local ok, why = AB.Add("nonsense thing")
assert(ok == false and why == "unknown", "AuctionBuys.Add rejects an unknown item")
box:SetText("")
box:GetScript("OnTextChanged")(box, true)
assert(not F.AddError:IsShown(), "typing again clears the error")

-- 3. A Shift-clicked item while the box has focus goes into it; the same item again adds to its count.
box.HasFocus = function() return true end
box.Insert = function(self, text) self._text = (self._text or "") .. text end
ChatEdit_InsertLink(link(4306))
assert(box:GetText() == link(4306), "a Shift-clicked link goes into the focused box: " .. tostring(box:GetText()))
box:GetScript("OnEnterPressed")(box)
assert(own()[4306] == 2 and saved() == "2589x3,4306x2,2592x1", "the same item adds to its count: " .. saved())
box.HasFocus = function() return false end

-- 4. The window shows them, marked as added by hand; the menu counts them.
mock:RunTimers(3)
assert(F.orows and #F.orows >= 3, "a row per item added by hand")
local first = F.orows[1]
assert(first:IsShown() and first.Title:GetText() == string.format(L["%d %s"], 3, "Linen Cloth"), "row: " .. tostring(first.Title:GetText()))
assert(first.Why:GetText():find(L["Added by hand"], 1, true), "the row says it was added by hand: " .. tostring(first.Why:GetText()))
local menu = AU.MenuItem()
assert(menu and menu.text == string.format(L["Auction house buys (%d)"], 3), "the menu counts them: " .. tostring(menu and menu.text))

-- 5. A won auction lowers what is left of its item, counted once (Materials: on its way by mail); another
-- item's message, or another message, changes nothing.
local haveLinen = M.Have(2589)
mock:Fire("CHAT_MSG_SYSTEM", "You won an auction for Linen Cloth")
assert(own()[2589] == 2, "a won auction lowers the item's count: " .. tostring(own()[2589]))
assert(M.Have(2589) == haveLinen + 1, "the won item is counted as on its way (Materials.Have)")
-- The same purchase told by the house's purchase event too is not counted twice.
mock:Fire("COMMODITY_PURCHASED", 2589, 1)
assert(own()[2589] == 2 and M.Have(2589) == haveLinen + 1, "a purchase told twice counts once")
local haveOre = M.Have(2770)
mock:Fire("CHAT_MSG_SYSTEM", "You won an auction for Copper Ore")
mock:Fire("CHAT_MSG_SYSTEM", "You are now Away: AFK")
assert(saved() == "2589x2,4306x2,2592x1", "another item's message changes nothing: " .. saved())
assert(M.Have(2770) == haveOre, "an item on no list is not counted")
-- The house's purchase events alone still count every purchase, each with its count (as before).
local haveOreBefore = M.Have(2770)
mock:Fire("COMMODITY_PURCHASED", 2770, 2)
mock:Fire("COMMODITY_PURCHASED", 2770, 3)
mock:Fire("ITEM_PURCHASED", 2770)
assert(M.Have(2770) == haveOreBefore + 6, "purchase events count as before: " .. tostring(M.Have(2770) - haveOreBefore))
-- Two more won: none left, it leaves what is to buy.
now = now + 60
mock:Fire("CHAT_MSG_SYSTEM", "You won an auction for Linen Cloth")
assert(own()[2589] == 1)
mock:Fire("CHAT_MSG_SYSTEM", "You won an auction for Linen Cloth")
assert(own()[2589] == nil and saved() == "4306x2,2592x1", "at 0 the item leaves the list: " .. saved())
mock:RunTimers(3)
assert(F.orows[1].Title:GetText() == string.format(L["%d %s"], 2, "Silk Cloth"), "the window follows")
assert(not F.orows[3]:IsShown(), "the bought item's row goes")

-- 6. Removing: the row's remove button.
assert(F.orows[1].Remove, "a hand-added row has a remove button")
F.orows[1].Remove:Click()
assert(saved() == "2592x1", "removed: " .. saved())
assert(AB.Remove(12345) == false, "removing an item not on the list says so")
mock:RunTimers(3)
assert(F.orows[1].Title:GetText() == string.format(L["%d %s"], 1, "Wool Cloth") and not F.orows[2]:IsShown())

-- 7. Per character: another character's list is its own.
local mine = AzerothRouteCharData
_G.AzerothRouteCharData = {}
assert(next(own()) == nil, "another character starts with no items added by hand")
assert(AB.Add("2589") == true and own()[2589] == 1)
_G.AzerothRouteCharData = mine
assert(saved() == "2592x1" and own()[2589] == nil, "each character keeps its own list")

-- 8. Translations, in every locale.
local realGetLocale = _G.GetLocale
for _, locale in ipairs({ "esMX", "esES", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	_G.GetLocale = function() return locale end
	local t = { L = setmetatable({}, { __index = function(_, k) return k end }) }
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", t)
	for _, text in ipairs({ "Add to the list", "Remove from the list", "Added by hand",
		"Shift-click an item, or type its name or id", "No item found for \"%s\". Shift-click an item, or type its name or id.",
		"Items you added by hand. Each comes off the list as you win its auctions." }) do
		assert(t.L[text] ~= text, locale .. " translation missing: " .. text)
	end
end
_G.GetLocale = realGetLocale

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("auction buys more: checked")
print("OK")
os.exit(0)
