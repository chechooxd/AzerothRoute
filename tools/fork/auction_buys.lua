-- The auction-buys list's improvements (odd/tasks/auction-zygor.md, S9): a won auction (the client's
-- ERR_AUCTION_WON_S chat message) lowers what is left to buy of its item, and the player adds items of their own
-- by hand (an Add box in the list window: a Shift-clicked link, an item id or name), saved per character, shown with
-- the guide's items and removable. Zygor's Auction Tools work this way; reimplemented, none of its code copied.
-- Loaded by tools/fork/patches.lua after its own list.
return {
    -- Materials: the one count of what was bought, now told by the won auction's message too.
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = "--   Materials.NoteSearch(item, rows): rows { { price = unit copper, quantity } } a search the player made showed\n",
        replace = [=[
--   Materials.NoteSearch(item, rows): rows { { price = unit copper, quantity } } a search the player made showed
--   Materials.Won(item): AzerothRoute: an auction of item won (its chat message, ERR_AUCTION_WON_S): one counted as
--     bought, unless the house's purchase event told the same purchase; AUCTION_BOUGHT(item, n) fires for each count
]=],
        why = "auction buys: Materials.Won in the module's contract",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = [=[
-- Bought at the Auction House (any item): on its way by mail until the next look at the inbox.
local function bought(item, quantity)
	item = Compat.Readable(item)
	if type(item) ~= "number" then return end
	local coming = state().coming
	coming[item] = (coming[item] or 0) + max(1, Compat.Readable(quantity) or 1)
	counted()
end
]=],
        replace = [=[
-- Bought at the Auction House (any item): on its way by mail until the next look at the inbox.
-- AzerothRoute: a won auction's chat message (Materials.Won) tells a purchase too, often with the house's purchase
-- event for the same one: the second of the two within WON_WINDOW seconds corrects the first instead of adding to it
-- (the message says no count: one; the event's count wins). AUCTION_BOUGHT(item, n) says what was added.
local WON_WINDOW = 10
local lastBuy = {} -- item -> { t, n, won }: the purchase last counted, told by its message (won) or its event
local function bought(item, quantity, won)
	item = Compat.Readable(item)
	if type(item) ~= "number" then return end
	local n = max(1, Compat.Readable(quantity) or 1)
	local now, last = Compat.Now(), lastBuy[item]
	won = won and true or false
	if last and now - last.t <= WON_WINDOW and last.won ~= won then
		lastBuy[item] = nil
		if won then return end
		n = n - last.n
		if n <= 0 then return end
	else
		lastBuy[item] = { t = now, n = n, won = won }
	end
	local coming = state().coming
	coming[item] = (coming[item] or 0) + n
	ns.Fire("AUCTION_BOUGHT", item, n)
	counted()
end
function Materials.Won(item)
	bought(item, 1, true)
end
]=],
        why = "auction buys: a won auction's message counts its item as bought, once",
    },
    -- The lists: the items added by hand, and which item a won auction's message names.
    {
        file = "AzerothRoute/Quests/AuctionBuys.lua",
        find = "--   AuctionBuys.Judge(itemID, count, goal, buys) -> why, kills, skill | false | nil (not known yet)\n",
        replace = [=[
--   AuctionBuys.Judge(itemID, count, goal, buys) -> why, kills, skill | false | nil (not known yet)
--   AzerothRoute: the items the player added by hand, saved per character in the order added:
--   AuctionBuys.Own() -> { { item, name, need, own = true }, ... }
--   AuctionBuys.Add(text) -> true, item | false, why ("empty" | "unknown"): text is an item link, an item id or a name
--       the client knows, a count before it ("20 Silk Cloth", "20x item"; one without); an item already there adds
--       to its count
--   AuctionBuys.Remove(item) -> true | false
--   What was bought (Materials' AUCTION_BOUGHT) comes off them, and at 0 the item goes. A won auction's message
--   (CHAT_MSG_SYSTEM, ERR_AUCTION_WON_S) naming an item of these, of the quest items or of the profession guide's
--   materials to buy counts it as bought (Materials.Won): what is left to buy of it drops.
]=],
        why = "auction buys: the hand-added items in the module's contract",
    },
    {
        file = "AzerothRoute/Quests/AuctionBuys.lua",
        find = [=[
ns.On("SETTING_CHANGED", function(path)
	if path == "" or path == "qol" or path == "qol.auctionBuys" then changed() end
end)
]=],
        replace = [=[
ns.On("SETTING_CHANGED", function(path)
	if path == "" or path == "qol" or path == "qol.auctionBuys" then changed() end
end)

---------------------------------------------------------------------------
-- AzerothRoute: items added by hand, and auctions won
---------------------------------------------------------------------------

AB.OWN_MAX = 999 -- the most of one item the hand-added list holds

local function own()
	local s = ns.CharState()
	if type(s.auctionOwn) ~= "table" then s.auctionOwn = {} end
	return s.auctionOwn
end

function AB.Own()
	local out = {}
	for _, e in ipairs(own()) do
		local need = type(e) == "table" and tonumber(e.count) or 0
		if type(e.item) == "number" and need > 0 then
			out[#out + 1] = { item = e.item, name = C().GetItemName(e.item) or e.name or ("item:" .. e.item), need = need, own = true }
		end
	end
	return out
end

-- The item the client knows by this name (it is in its cache), or nil.
local function byName(name)
	local I = C_Item
	local get = I and I.GetItemInfoInstant
	if get then
		local ok, id = pcall(get, name)
		if ok and type(id) == "number" then return id end
	end
	get = (I and I.GetItemInfo) or GetItemInfo
	if get then
		local ok, _, link = pcall(get, name)
		local id = ok and type(link) == "string" and tonumber(link:match("|Hitem:(%d+)"))
		if id then return id end
	end
	return nil
end

-- text -> item, count | nil, why ("empty" | "unknown").
function AB.ParseItem(text)
	if type(text) ~= "string" then return nil, "empty" end
	text = text:match("^%s*(.-)%s*$")
	if text == "" then return nil, "empty" end
	local count = 1
	local n, rest = text:match("^(%d+)%s*[xX]?%s+(%S.*)$")
	if n then count, text = tonumber(n), rest end
	local id = tonumber(text:match("|Hitem:(%d+)") or text:match("^item:(%d+)") or text:match("^(%d+)$"))
	if not id then id = byName(text:match("^%[(.+)%]$") or text) end
	if not (id and C().ItemKind(id)) then return nil, "unknown" end
	return id, math.max(1, math.min(AB.OWN_MAX, count))
end

function AB.Add(text)
	local item, count = AB.ParseItem(text)
	if not item then return false, count end
	local list = own()
	for _, e in ipairs(list) do
		if e.item == item then
			e.count = math.min(AB.OWN_MAX, (tonumber(e.count) or 0) + count)
			recount()
			return true, item
		end
	end
	local name = C().GetItemName(item)
	if not name then C().RequestItem(item) end
	list[#list + 1] = { item = item, count = count, name = name }
	recount()
	return true, item
end

function AB.Remove(item)
	local list = own()
	for i, e in ipairs(list) do
		if e.item == item then
			table.remove(list, i)
			recount()
			return true
		end
	end
	return false
end

-- Bought (Materials: the house's purchase events and the won auctions' messages): it comes off the list.
ns.On("AUCTION_BOUGHT", function(item, n)
	local list = own()
	for i, e in ipairs(list) do
		if e.item == item then
			e.count = (tonumber(e.count) or 0) - (n or 1)
			if e.count <= 0 then table.remove(list, i) end
			recount()
			return
		end
	end
end)

-- A won auction's message ("You won an auction for %s", the item's name): the item of the hand-added list, the
-- quest items or the profession guide's materials to buy it names is counted as bought (Materials.Won).
ns.RegisterEvent("CHAT_MSG_SYSTEM", function(_, msg)
	msg = C().Readable(msg)
	local f, M = ERR_AUCTION_WON_S, ns.Materials
	if type(msg) ~= "string" or type(f) ~= "string" or not (M and M.Won) then return end
	local function won(item, name)
		name = C().GetItemName(item) or name
		if type(name) ~= "string" then return false end
		local ok, text = pcall(string.format, f, name)
		if not (ok and text == msg) then return false end
		M.Won(item)
		return true
	end
	for _, e in ipairs(AB.Own()) do if won(e.item, e.name) then return end end
	if AB.On() then
		for _, e in ipairs((AB.List("all"))) do if won(e.item, e.name) then return end end
	end
	for _, e in ipairs(M.BuyRows and M.BuyRows() or {}) do if won(e.item, e.name) then return end end
end)
]=],
        why = "auction buys: the items added by hand, and the won auctions' messages",
    },
    -- The list window: the Add box, the hand-added rows.
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "--   UI.AuctionBuys.Show() / .Hide() / .Layout()      the list window\n",
        replace = [=[
-- AzerothRoute: under the hint, an Add box takes the player's own items to buy (AuctionBuys.Add): Shift-click an
-- item while it has focus, or type its id or name, a count before it ("20 Silk Cloth"); Enter or "Add to the list"
-- adds it, else the window says why not. They are listed after the quest items, marked "Added by hand", each with a
-- remove button; the auctions won of an item lower its count (AuctionBuys.lua).
--
--   UI.AuctionBuys.Show() / .Hide() / .Layout()      the list window
--   UI.AuctionBuys.AddText(text) -> true | false      the Add box's text added, or why not shown
]=],
        why = "auction buys: the Add box in the window's contract",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "\tF.rows, F.mrows = {}, {}\n",
        replace = [=[
	-- AzerothRoute: Add, for items of the player's own (AuctionBuys.Add).
	local box = CreateFrame("EditBox", nil, F)
	box:SetAutoFocus(false)
	box:SetHeight(28)
	box:SetTextInsets(10, 10, 0, 0)
	box:SetMaxLetters(255)
	Theme.Font(box, "label")
	W.Color(box, "text")
	Theme.Skin(box, "editbox")
	box.Placeholder = W.Text(box, "label", "textMuted")
	box.Placeholder:SetPoint("LEFT", box, "LEFT", 10, 0)
	box.Placeholder:SetPoint("RIGHT", box, "RIGHT", -10, 0)
	box.Placeholder:SetJustifyH("LEFT")
	box.Placeholder:SetWordWrap(false)
	box.Placeholder:SetText(L["Shift-click an item, or type its name or id"])
	box:SetScript("OnEditFocusGained", function(self) Theme.SetFocused(self, true) end)
	box:SetScript("OnEditFocusLost", function(self) Theme.SetFocused(self, false) end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) AU.AddText(self:GetText()) end)
	box:SetScript("OnTextChanged", function(self, typing)
		self.Placeholder:SetShown((self:GetText() or "") == "")
		if typing and F.AddError:IsShown() then
			F.AddError:Hide()
			AU.Layout()
		end
	end)
	F.AddBox = box
	F.AddButton = W.Button(F, L["Add to the list"], function() AU.AddText(F.AddBox:GetText()) end, { height = 28 })
	F.AddError = W.Text(F, "note", "danger")
	F.AddError:SetJustifyH("LEFT")
	F.AddError:SetWordWrap(true)
	F.AddError:SetWidth(WIDTH - PAD * 2)
	F.AddError:Hide()
	-- A Shift-click on an item (the chat's link insertion) fills the box while it has focus.
	local function insert(link)
		if not (type(link) == "string" and box:HasFocus()) then return end
		local t = GetTime and GetTime() or 0
		if box.psLink == link and box.psLinkAt == t then return end -- told by both names of the insertion
		box.psLink, box.psLinkAt = link, t
		box:Insert(link)
	end
	if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", insert) end
	if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", insert) end
	F.rows, F.mrows, F.orows = {}, {}, {}
]=],
        why = "auction buys: the Add box",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = [=[
local function auctionOpen()
	local M = ns.Materials
	return M and M.AuctionOpen and M.AuctionOpen() or false
end
]=],
        replace = [=[
local function auctionOpen()
	local M = ns.Materials
	return M and M.AuctionOpen and M.AuctionOpen() or false
end

-- AzerothRoute: the items added by hand (AuctionBuys.Own), the quest items on or off.
local function ownItems()
	local A = AB()
	return A and A.Own and A.Own() or {}
end

function AU.AddText(text)
	if not F then return false end
	local ok = AB().Add(text)
	if ok then
		F.AddBox:SetText("")
		F.AddBox:ClearFocus()
		F.AddError:SetText("")
		F.AddError:Hide()
	else
		F.AddError:SetText(format(L["No item found for \"%s\". Shift-click an item, or type its name or id."], (tostring(text or ""):match("^%s*(.-)%s*$"))))
		F.AddError:Show()
	end
	AU.Layout()
	return ok and true or false
end
]=],
        why = "auction buys: the hand-added items and the Add box's action",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = [=[
	local list = on() and AB().List("all") or {}
	local mats = materials()
	local open = auctionOpen()
	local hint
	if #list == 0 and #mats > 0 then
]=],
        replace = [=[
	local list = on() and AB().List("all") or {}
	local mats = materials()
	local owned = ownItems()
	local open = auctionOpen()
	local hint
	if #list == 0 and #mats == 0 and #owned > 0 then
		hint = L["Items you added by hand. Each comes off the list as you win its auctions."]
	elseif #list == 0 and #mats > 0 then
]=],
        why = "auction buys: the hint for a list of hand-added items only",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "\tif open and (#list + #mats) > 0 then hint = ",
        replace = "\tif open and (#list + #mats + #owned) > 0 then hint = ",
        why = "auction buys: Search's hint counts the hand-added items",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "\tlocal y = HEAD_H + 12 + F.Hint:GetStringHeight() + 12\n",
        replace = [=[
	local y = HEAD_H + 12 + F.Hint:GetStringHeight() + 12
	-- AzerothRoute: the Add box under the hint, then why the last text was not added.
	F.AddButton:ClearAllPoints()
	F.AddButton:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -y)
	F.AddBox:ClearAllPoints()
	F.AddBox:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -y)
	F.AddBox:SetPoint("RIGHT", F.AddButton, "LEFT", -8, 0)
	y = y + 28 + 10
	if F.AddError:IsShown() then
		F.AddError:ClearAllPoints()
		F.AddError:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -(y - 4))
		y = y + F.AddError:GetStringHeight() + 8
	end
]=],
        why = "auction buys: the Add box's place",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "\tfor i = #list + 1, #F.rows do F.rows[i]:Hide() end\n",
        replace = [=[
	for i = #list + 1, #F.rows do F.rows[i]:Hide() end
	-- AzerothRoute: the items added by hand, after the guide's, marked so, each with its remove button.
	for i, e in ipairs(owned) do
		local r = row(i, F.orows)
		if not rawget(r, "Remove") then
			r.Remove = W.IconButton(r, "close", 22, L["Remove from the list"], function(self)
				local item = self:GetParent().psItem
				if item then AB().Remove(item) end
			end, 11)
			r.Remove:SetPoint("RIGHT", r, "RIGHT", 0, 0)
			r.Search:ClearAllPoints()
			r.Search:SetPoint("RIGHT", r.Remove, "LEFT", -6, 0)
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -y)
		r:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -y)
		local parts = { L["Added by hand"] }
		local M = ns.Materials
		local price = M and M.Price and M.Price(e.item, e.need)
		if price then parts[#parts + 1] = format(L["≈ %s"], ns.MoneyText(price)) end
		fill(r, e.item, e.need, format(L["%d %s"], e.need, e.name), concat(parts, DOT), open)
		local right = open and r.Search or r.Remove
		r.Title:SetPoint("RIGHT", right, "LEFT", -8, 0)
		r.Why:SetPoint("RIGHT", right, "LEFT", -8, 0)
		r:Show()
		y = y + ROW_H + 6
	end
	for i = #owned + 1, #F.orows do F.orows[i]:Hide() end
]=],
        why = "auction buys: the hand-added rows",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "\tlocal go = (#list + #mats) > 0 and not open\n",
        replace = "\tlocal go = (#list + #mats + #owned) > 0 and not open\n",
        why = "auction buys: Show me the auction house for hand-added items too",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = [=[
	if not on() then return nil end
	local n = #AB().List("all")
	if n == 0 then return nil end
]=],
        replace = [=[
	local n = (on() and #AB().List("all") or 0) + #ownItems()
	if n == 0 then return nil end
]=],
        why = "auction buys: the menu counts the hand-added items",
    },
    {
        file = "AzerothRoute/UI/AuctionBuys.lua",
        find = "if (on() and #AB().List(\"all\") or 0) + #materials() == 0 then",
        replace = "if (on() and #AB().List(\"all\") or 0) + #materials() + #ownItems() == 0 then",
        why = "auction buys: the list opens at the Auction House for hand-added items too",
    },
}
