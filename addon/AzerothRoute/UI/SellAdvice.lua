-- AzerothRoute: the Auction House side panel (as Zygor's Auction Tools' panel, reimplemented). A window docked outside
-- the house on its right (its top left at the house's top right), which follows the house's own views
-- (hooksecurefunc AuctionHouseFrame:SetDisplayMode; no Blizzard table is written): Sell mode on a sell view
-- (ItemSell, CommoditiesSell), Buy mode on a buy view (Buy, ItemBuy, CommoditiesBuy), gone on the Auctions view and
-- with the house. Its close button leaves a "Side panel" button on the house's right edge to bring it back (kept
-- closed per character, CharState().auctionPanelClosed).
--
-- Sell mode (which items and why: QoL/SellAdvice.lua): what the bags fetch at auction and at a merchant, and a row per
-- item not hidden: its icon, name and count, the price to sell at each (the player's remembered price, else the
-- lowest listing undercut, SellAdvice.PriceFor), the lowest listing and the merchant's price, and a chip: the price's
-- status against the house's 15-day trend (AuctionScan.Status) for an item worth listing that has one, else the
-- verdict (Auction, Merchant, No price yet). A click on an auction row fills the game's sell window, quantity and
-- price (SellAdvice.Fill; the player presses Post, and the next row follows the post); Shift-click links it. The
-- right-click menu hides the item (per character) or shows it again, and forgets a remembered price. "Hidden (N)"
-- lists the hidden items too.
-- Buy mode: the auction-buys list's items (Quests/AuctionBuys.lua: the quests' and those added by hand; the
-- profession guide's materials, Materials.BuyRows), each a click away from the house's search with the count filled
-- in (Materials.Search). Each row starts with its buy status (UI.AuctionBuys.BuyStatus: Good price, Fair price, Rising,
-- Better wait), the item searched last is marked, and when it is bought to the last of it the list moves on to the
-- next item (UI.AuctionBuys.MoveOn). The docked list window (UI/AuctionBuys.lua) gives way to the panel while it is open.
-- The footer: Full scan (AuctionScan.Start; its progress, Stop scan while it runs, why it failed or how much a stalled
-- scan left), Price my bags (SellAdvice.Scan) and the last full scan's age.
--
--   UI.SellAdvice.Layout() ; UI.SellAdvice.Open() / .Close() (the player's close; Open brings it back)
--   UI.SellAdvice.Frame() -> the panel | nil ; .Mode() -> "sell" | "buy" | nil ; .Reopen() -> the house's button | nil
--   UI.SellAdvice.Rows() / .BuyRows() -> the row pools, for tests
local ADDON, ns = ...
local L = ns.L
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local format = string.format

local SA = {}
UI.SellAdvice = SA

local WIDTH, PAD, HEAD_H, FOOT_H, ROW_H, ICON = 398, 16, 84, 92, 44, 32
local DOT = "  \194\183  "
local F, reopen
local rows, buyRows = {}, {}
local mode -- "sell" | "buy" | nil (the house's view has no panel)
local showHidden = false

local function S() return ns.SellAdvice end
local function Scan() return ns.AuctionScan end
local function closed() return ns.CharState().auctionPanelClosed == true end

local function itemIcon(id)
	local C = ns.Compat
	return C and C.ItemIcon and C.ItemIcon(id) or nil
end

local function down(fn) return type(fn) == "function" and fn() and true or false end
local function modified() return down(IsShiftKeyDown) or down(IsControlKeyDown) or down(IsAltKeyDown) end

local VERDICT = {
	auction = { "Auction", "success" },
	vendor = { "Merchant", nil },
	unpriced = { "No price yet", "warning" },
}
local STATUS = {
	normal = { "Normal", nil },
	rising = { "Rising", "accent" },
	expensive = { "Expensive", "success" },
	cheap = { "Cheap", "warning" },
}

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

local function enter(self) if self.psItem then W.ItemTip(self, self.psItem) end end
local function leave(self) W.HideTooltip(self) end

local function rowMenu(r)
	local e = r.psEntry
	if not e then return end
	local items = {}
	if S().IsHidden(e.item) then
		items[#items + 1] = { text = L["Show this item again"], onClick = function() S().ShowItem(e.item) SA.Layout() end }
	else
		items[#items + 1] = { text = L["Hide this item"], onClick = function() S().HideItem(e.item) SA.Layout() end }
	end
	if S().Remembered(e.item) then
		items[#items + 1] = { text = L["Forget my price"], onClick = function() S().Forget(e.item) SA.Layout() end }
	end
	W.ShowMenu(r, items, { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 40, y = 2 })
end

local function sellClick(self, button)
	local e = self.psEntry
	if not e then return end
	if button == "RightButton" then return rowMenu(self) end
	if modified() then return W.ItemClick(e.item) end
	if e.verdict == "auction" and not S().IsHidden(e.item) then S().Fill(e) end
end

local function buyClick(self)
	if not self.psItem then return end
	if modified() then return W.ItemClick(self.psItem) end
	local M = ns.Materials
	if M and M.Search then M.Search(self.psItem, self.psCount) end
end

local function newRow(pool, i, onClick)
	local r = CreateFrame("Button", nil, F.Body)
	r:SetHeight(ROW_H - 4)
	if r.RegisterForClicks then r:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
	W.Hover(r)
	r.Mark = W.Fill(r, "accent", "ARTWORK", 1)
	r.Mark:ClearAllPoints()
	r.Mark:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
	r.Mark:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
	r.Mark:SetWidth(2)
	r.Mark:Hide()
	r.Icon = r:CreateTexture(nil, "ARTWORK")
	r.Icon:SetSize(ICON, ICON)
	r.Icon:SetPoint("LEFT", r, "LEFT", 6, 0)
	r.Count = W.Text(r, "small", "text")
	r.Count:SetPoint("BOTTOMRIGHT", r.Icon, "BOTTOMRIGHT", -1, 1)
	r.Name = W.Text(r, "label", "item")
	r.Name:SetPoint("BOTTOMLEFT", r.Icon, "RIGHT", 8, 1)
	r.Name:SetJustifyH("LEFT")
	r.Name:SetWordWrap(false)
	r:SetScript("OnEnter", enter)
	r:SetScript("OnLeave", leave)
	r:SetScript("OnClick", onClick)
	pool[i] = r
	return r
end

local function sellRow(i)
	local r = rows[i]
	if r then return r end
	r = newRow(rows, i, sellClick)
	r.Prices = W.Text(r, "small", "textMuted")
	r.Prices:SetPoint("TOPLEFT", r.Icon, "RIGHT", 8, -3)
	r.Prices:SetJustifyH("LEFT")
	r.Prices:SetWordWrap(false)
	r.Verdict = W.Chip(r)
	r.Verdict:SetPoint("RIGHT", r, "RIGHT", -4, 0)
	r.Price = W.Text(r, "label", "text")
	r.Price:SetPoint("BOTTOMRIGHT", r.Verdict, "TOPRIGHT", 0, 2)
	r.Price:SetJustifyH("RIGHT")
	-- The price sits over the chip: the chip moves down a little.
	r.Verdict:ClearAllPoints()
	r.Verdict:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -4, 2)
	return r
end

local function buyRow(i)
	local r = buyRows[i]
	if r then return r end
	r = newRow(buyRows, i, buyClick)
	r.Why = W.Text(r, "small", "textMuted")
	r.Why:SetPoint("TOPLEFT", r.Icon, "RIGHT", 8, -3)
	r.Why:SetJustifyH("LEFT")
	r.Why:SetWordWrap(false)
	return r
end

-- "Auction 1s  ·  Merchant 13c", each: the lowest listing and the merchant's price.
local function pricesText(e)
	local parts = {}
	if e.each then parts[#parts + 1] = format(L["Auction %s"], ns.MoneyText(e.each)) end
	parts[#parts + 1] = e.vendorEach > 0 and format(L["Merchant %s"], ns.MoneyText(e.vendorEach)) or L["No merchant price"]
	return table.concat(parts, DOT)
end

local function nameColor(fs, quality)
	local q = quality and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
	if type(q) == "table" and type(q.r) == "number" then fs:SetTextColor(q.r, q.g, q.b) else W.Color(fs, "item") end
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------

local function scanClick()
	local A = Scan()
	if not A then return end
	local state = A.State()
	if state == "querying" or state == "scanning" then A.Abort() else A.Start() end
	SA.Layout()
end

local function build(AHF)
	F = CreateFrame("Frame", "AzerothRouteSellAdvice", AHF)
	F:SetPoint("TOPLEFT", AHF, "TOPRIGHT", 4, 0)
	F:SetPoint("BOTTOMLEFT", AHF, "BOTTOMRIGHT", 4, 0)
	F:SetWidth(WIDTH)
	F:EnableMouse(true)
	F:Hide()
	F.psBgAlpha = 1
	Theme.Skin(F, "window")

	F.Close = W.IconButton(F, "close", 24, L["Close"], function() SA.Close() end, 12)
	F.Close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -10, -10)
	F.Title = W.Text(F, "title", "text")
	F.Title:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -14)
	F.Title:SetPoint("RIGHT", F.Close, "LEFT", -8, 0)
	F.Title:SetJustifyH("LEFT")
	F.Title:SetWordWrap(false)
	F.Totals = W.Text(F, "note", "textDim")
	F.Totals:SetPoint("TOPLEFT", F.Title, "BOTTOMLEFT", 0, -6)
	F.Totals:SetPoint("RIGHT", F, "RIGHT", -PAD, 0)
	F.Totals:SetJustifyH("LEFT")
	F.Totals:SetWordWrap(false)
	F.Hint = W.Text(F, "note", "textMuted")
	F.Hint:SetPoint("TOPLEFT", F.Totals, "BOTTOMLEFT", 0, -4)
	F.Hint:SetWidth(WIDTH - PAD * 2 - 110)
	F.Hint:SetJustifyH("LEFT")
	F.Hint:SetWordWrap(true)
	F.HiddenToggle = W.Button(F, format(L["Hidden (%d)"], 0), function()
		showHidden = not showHidden
		SA.Layout()
	end, { height = 22 })
	F.HiddenToggle:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -(HEAD_H - 30))

	F.Scroll = W.Scroll(F)
	F.Scroll:SetPoint("TOPLEFT", F, "TOPLEFT", PAD - 8, -HEAD_H)
	F.Scroll:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -6, FOOT_H)
	F.Body = F.Scroll.Child
	F.Empty = W.Text(F.Body, "note", "textDim")
	F.Empty:SetPoint("TOPLEFT", F.Body, "TOPLEFT", 8, -8)
	F.Empty:SetWidth(WIDTH - PAD * 2)
	F.Empty:SetJustifyH("LEFT")
	F.Empty:SetWordWrap(true)

	-- The footer.
	F.Rule = W.Divider(F)
	F.Rule:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", 1, FOOT_H)
	F.Rule:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -1, FOOT_H)
	F.FullScan = W.Button(F, L["Full scan"], scanClick, { height = 26 })
	F.FullScan:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", PAD, 12)
	F.Scan = W.Button(F, L["Price my bags"], function() S().Scan() SA.Layout() end, { primary = true, height = 26 })
	F.Scan:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -PAD, 12)
	F.Updated = W.Text(F, "note", "textDim")
	F.Updated:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", PAD, 46)
	F.Updated:SetJustifyH("LEFT")
	F.Progress = W.ProgressLine(F, 2)
	F.Progress:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", PAD, 42)
	F.Progress:SetWidth(WIDTH - PAD * 2)
	F.Progress:Hide()
	F.Status = W.Text(F, "note", "textDim")
	F.Status:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", PAD, 62)
	F.Status:SetWidth(WIDTH - PAD * 2)
	F.Status:SetJustifyH("LEFT")
	F.Status:SetWordWrap(true)
end

-- "Full scan: 12 min ago", or none yet.
local function ageText(t)
	if not t then return L["No full scan yet"] end
	local age = math.max(0, ns.Compat.Now() - t)
	if age < 60 then return L["Full scan: under a minute ago"] end
	if age < 3600 then return format(L["Full scan: %d min ago"], math.floor(age / 60)) end
	if age < 86400 then return format(L["Full scan: %d h ago"], math.floor(age / 3600)) end
	return format(L["Full scan: %d days ago"], math.floor(age / 86400))
end

local function layoutFooter()
	local A = Scan()
	local state, why = "idle", nil
	if A then state, why = A.State() end
	local running = state == "querying" or state == "scanning"
	W.SetButtonText(F.FullScan, running and L["Stop scan"] or L["Full scan"])
	local status
	if state == "querying" then
		status = L["Asking the house for every listing\226\128\166"]
	elseif state == "scanning" then
		local done, total = A.Progress()
		status = format(L["Scanning %d of %d\226\128\166"], done or 0, total or 0)
		F.Progress:Show()
		W.SetProgress(F.Progress, (total and total > 0) and (done or 0) / total or 0, WIDTH - PAD * 2)
	elseif state == "failed" then
		-- A stalled scan: how many listings were still loading and how many items it priced (AuctionScan.Summary).
		local sum = why == "timeout" and A.Summary and A.Summary()
		status = why == "cooldown" and L["The house did not answer: a full scan can only run every so often. Try again later."]
			or (sum and A.ResultLine and A.ResultLine(sum))
			or L["The scan stopped: no listings came for 30 seconds. Try again."]
	end
	if state ~= "scanning" then F.Progress:Hide() end
	F.Status:SetText(status or "")
	F.Status:SetShown(status ~= nil)
	F.Updated:SetText(ageText(A and A.LastScan and A.LastScan()))
	F.Scan:SetShown(mode == "sell")
	local done, total = S().Scanning()
	if done then
		W.SetButtonText(F.Scan, format(L["Pricing %d of %d\226\128\166"], math.min(done + 1, total), total))
		F.Scan:Disable()
	else
		W.SetButtonText(F.Scan, L["Price my bags"])
		F.Scan:Enable()
	end
end

local function place(r, y, w)
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", F.Body, "TOPLEFT", 4, -y)
	r:SetWidth(w)
	r:Show()
	return y + ROW_H
end

local function layoutSell(w)
	local list, totals = S().Items()
	F.Title:SetText(L["What to sell"])
	F.Totals:SetText(format(L["At auction: %s  \194\183  At a merchant: %s"], ns.MoneyText(totals.auction), ns.MoneyText(totals.vendor)))
	F.Hint:SetText(L["Click an item: it goes into the sell window with its count and price. You press Post."])
	local hidden = #S().Hidden()
	if hidden == 0 then showHidden = false end
	F.HiddenToggle:SetShown(hidden > 0)
	W.SetButtonText(F.HiddenToggle, format(L["Hidden (%d)"], hidden))
	local A, active = Scan(), S().Active()
	local y, n = 4, 0
	for _, e in ipairs(list) do
		local isHidden = S().IsHidden(e.item)
		if showHidden or not isHidden then
			n = n + 1
			local r = sellRow(n)
			r.psEntry, r.psItem = e, e.item
			r.Icon:SetTexture(itemIcon(e.item) or Theme.Media("icon-collect"))
			r.Icon:SetAlpha(isHidden and 0.5 or 1)
			r.Count:SetText(e.count > 1 and tostring(e.count) or "")
			r.Name:SetText(e.name or e.link or (L["Item"] .. " " .. e.item))
			nameColor(r.Name, e.quality)
			r.Name:SetWidth(w - ICON - 130)
			r.Prices:SetText(pricesText(e))
			r.Prices:SetWidth(w - ICON - 130)
			local price, mine = S().PriceFor(e.item)
			if e.verdict ~= "auction" then price, mine = nil, false end
			r.Price:SetText(price and (mine and format(L["Your price %s"], ns.MoneyText(price)) or ns.MoneyText(price)) or "")
			local chip = VERDICT[e.verdict]
			local status = e.verdict == "auction" and A and A.Status and A.Status(e.item, price)
			if isHidden then
				chip = { "Hidden", nil }
			elseif status and STATUS[status] then
				chip = STATUS[status]
			end
			W.SetChip(r.Verdict, L[chip[1]], chip[2])
			r.Mark:SetShown(active == e.item)
			y = place(r, y, w)
		end
	end
	for i = n + 1, #rows do rows[i]:Hide() end
	for _, r in ipairs(buyRows) do r:Hide() end
	F.Empty:SetText(L["Nothing in your bags sells at the auction house."])
	F.Empty:SetShown(n == 0)
	F.psCount = n
	return y
end

-- The auction-buys list's items: the quests', those added by hand, the profession guide's materials.
local function buyList()
	local out = {}
	local AB, AU = ns.AuctionBuys, UI.AuctionBuys
	if AB and AB.On and AB.On() and AB.List then
		for _, e in ipairs(AB.List("all")) do
			out[#out + 1] = { item = e.item, count = e.need, name = e.name, why = AU and AU.Why and AU.Why(e) or "" }
		end
	end
	if AB and AB.Own then
		for _, e in ipairs(AB.Own()) do
			out[#out + 1] = { item = e.item, count = e.need, name = e.name, why = L["Added by hand"] }
		end
	end
	local M = ns.Materials
	for _, e in ipairs(M and M.BuyRows and M.BuyRows() or {}) do
		out[#out + 1] = { item = e.item, count = e.toBuy, name = ns.Compat.GetItemName(e.item) or e.name, why = e.section or "" }
	end
	return out
end

local function layoutBuy(w)
	local list = buyList()
	F.Title:SetText(L["What to buy"])
	F.Totals:SetText("")
	F.Hint:SetText(#list > 0 and L["Search opens one in the Auction House with the count filled in; buying is your click."] or "")
	F.HiddenToggle:Hide()
	local M, AU = ns.Materials, UI.AuctionBuys
	local searched = M and M.Searched and M.Searched()
	local y = 4
	for i, e in ipairs(list) do
		local r = buyRow(i)
		r.psItem, r.psCount = e.item, e.count
		r.Icon:SetTexture(itemIcon(e.item) or Theme.Media("icon-collect"))
		r.Count:SetText("")
		r.Name:SetText(format(L["%d %s"], e.count or 1, e.name or (L["Item"] .. " " .. e.item)))
		W.Color(r.Name, "text")
		r.Name:SetWidth(w - ICON - 20)
		local parts = { e.why }
		if AU and AU.BuyStatus then
			local _, status = AU.BuyStatus(e.item, e.count)
			if status then table.insert(parts, 1, status) end
		end
		local price = M and M.Price and M.Price(e.item, e.count)
		if price then parts[#parts + 1] = format(L["\226\137\136 %s"], ns.MoneyText(price)) end
		r.Why:SetText(table.concat(parts, DOT))
		r.Why:SetWidth(w - ICON - 20)
		r.Mark:SetShown(searched ~= nil and searched == e.item)
		y = place(r, y, w)
	end
	for i = #list + 1, #buyRows do buyRows[i]:Hide() end
	for _, r in ipairs(rows) do r:Hide() end
	F.Empty:SetText(L["Nothing to buy for your quests or your profession guide."])
	F.Empty:SetShown(#list == 0)
	F.psCount = #list
	return y
end

function SA.Layout()
	if not (F and F:IsShown() and mode) then return end
	local w = WIDTH - PAD * 2
	F.Body:SetWidth(w + 8)
	local y = mode == "sell" and layoutSell(w) or layoutBuy(w)
	layoutFooter()
	W.SetScrollContent(F.Scroll, math.max(y, 40) + 8)
end

---------------------------------------------------------------------------
-- Docking: the house's views, its opening and closing
---------------------------------------------------------------------------

local function houseShown()
	local AHF = AuctionHouseFrame
	return AHF and AHF.IsShown and AHF:IsShown() and true or false
end

-- The house's display mode, as the panel's: "sell" | "buy" | nil.
local function modeOf(m)
	local D = AuctionHouseFrameDisplayMode
	if m == nil then return "buy" end -- unknown: the house opens on Buy
	if type(D) ~= "table" then return nil end
	if m == D.ItemSell or m == D.CommoditiesSell then return "sell" end
	if m == D.Buy or m == D.ItemBuy or m == D.CommoditiesBuy then return "buy" end
	return nil
end

-- The docked auction-buys window gives way to the panel, which shows its items.
local function quietList()
	local AU = UI.AuctionBuys
	if AU and AU.Hide then AU.Hide() end
end

local function makeReopen(AHF)
	reopen = W.Button(AHF, L["Side panel"], function() SA.Open() end, { height = 24 })
	reopen:SetPoint("TOPLEFT", AHF, "TOPRIGHT", 4, -8)
	reopen:Hide()
end

-- Shows or hides the panel and its button for the house's view.
local function refresh()
	local AHF = AuctionHouseFrame
	local open = houseShown() and mode ~= nil
	if open and not F then build(AHF) end
	if open and not reopen then makeReopen(AHF) end
	if reopen then reopen:SetShown(open and closed()) end
	if not F then return end
	if open and not closed() then
		F:Show()
		SA.Layout()
		quietList()
	elseif F:IsShown() then
		F:Hide()
		if W.MenuShown() then W.HideMenu() end
	end
end

local function setMode(_, m)
	mode = modeOf(m)
	refresh()
end

function SA.Close()
	ns.CharState().auctionPanelClosed = true
	refresh()
end

function SA.Open()
	ns.CharState().auctionPanelClosed = nil
	refresh()
end

function SA.Frame() return F end
function SA.Mode() return F and F:IsShown() and mode or nil end
function SA.Reopen() return reopen end
function SA.Rows() return rows end
function SA.BuyRows() return buyRows end

local hooked
ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
	ns.After(0, function()
		local AHF = AuctionHouseFrame
		if not houseShown() then return end
		if not hooked and type(AHF.SetDisplayMode) == "function" then
			hooksecurefunc(AHF, "SetDisplayMode", setMode)
			hooked = true
		end
		local current
		if type(AHF.GetDisplayMode) == "function" then
			local ok, m = pcall(AHF.GetDisplayMode, AHF)
			current = ok and m or nil
		end
		setMode(nil, current)
	end)
end)

ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
	mode = nil
	showHidden = false
	if F then F:Hide() end
	if reopen then reopen:Hide() end
	if W.MenuShown() then W.HideMenu() end
end)

-- The bags, the prices, the scan and the lists change what the panel says, once the burst is over.
local due = false
local function relayout()
	if due or not (F and F:IsShown()) then return end
	due = true
	ns.After(0.2, function()
		due = false
		SA.Layout()
	end)
end
for _, msg in ipairs({ "SELL_ADVICE_CHANGED", "MATERIALS_PRICES", "AUCTION_SCAN_CHANGED", "AUCTION_BUYS_CHANGED", "MATERIALS_COUNTS", "MATERIALS_SEARCH" }) do
	ns.On(msg, relayout)
end
ns.RegisterEvent("BAG_UPDATE_DELAYED", relayout)
