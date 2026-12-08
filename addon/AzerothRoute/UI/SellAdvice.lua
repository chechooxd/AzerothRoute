-- AzerothRoute: sell advice on screen (which items and why: QoL/SellAdvice.lua). At the Auction House a "What to
-- sell" tab after the game's own (Buy, Sell, Auctions) shows a page inside the house's window, over its content:
-- what the bags fetch at auction and at a merchant, "Price my bags" (the house searched for the items without a
-- price, its progress while it runs), and a row per item: its icon, name and count, the cheapest listing and the
-- merchant's price each, and the verdict. Hover shows the item; a click on an auction row puts it in the game's
-- sell view (SellAdvice.Post, which takes the house back to its Sell tab), Shift-click links it. Another of the
-- house's tabs (AuctionHouseFrame:SetDisplayMode) takes the window back; the house opens on its own tab.
--
--   UI.SellAdvice.Show() / .Hide() / .Layout()
--   UI.SellAdvice.Frame() -> the page | nil ; UI.SellAdvice.Tab() -> the tab | nil
--   UI.SellAdvice.Rows() -> the row pool, for tests
local ADDON, ns = ...
local L = ns.L
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local format = string.format

local SA = {}
UI.SellAdvice = SA

local HEAD_H, PAD, ROW_H, ICON = 64, 20, 44, 32
-- The page over the house's content: under its title bar, inside its border.
local INSET_L, INSET_T, INSET_R, INSET_B = 7, 27, 5, 6
local TAB_TEMPLATES = { "AuctionHouseFrameDisplayModeTabTemplate", "AuctionHouseFrameTabTemplate" }
local F, tab
local rows = {}

local function S() return ns.SellAdvice end

local function itemIcon(id)
	local C = C_Item
	if not (C and type(C.GetItemIconByID) == "function") then return nil end
	local ok, icon = pcall(C.GetItemIconByID, id)
	return ok and icon or nil
end

local VERDICT = {
	auction = { "Auction", "success" },
	vendor = { "Merchant", nil },
	unpriced = { "No price yet", "warning" },
}

local function enter(self) if self.psEntry then W.ItemTip(self, self.psEntry.item) end end
local function leave(self) W.HideTooltip(self) end
local function click(self)
	local e = self.psEntry
	if not e then return end
	local function down(fn) return type(fn) == "function" and fn() and true or false end
	if down(IsShiftKeyDown) or down(IsControlKeyDown) or down(IsAltKeyDown) then return W.ItemClick(e.item) end
	if e.verdict == "auction" then S().Post(e) end
end

local function width()
	return math.max(300, (F:GetWidth() or 0) > 0 and F:GetWidth() or 790)
end

local function row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, F.Body)
	r:SetHeight(ROW_H - 4)
	W.Hover(r)
	r.Icon = r:CreateTexture(nil, "ARTWORK")
	r.Icon:SetSize(ICON, ICON)
	r.Icon:SetPoint("LEFT", r, "LEFT", 4, 0)
	r.Count = W.Text(r, "small", "text")
	r.Count:SetPoint("BOTTOMRIGHT", r.Icon, "BOTTOMRIGHT", -1, 1)
	r.Name = W.Text(r, "label", "item")
	r.Name:SetPoint("BOTTOMLEFT", r.Icon, "RIGHT", 10, 1)
	r.Name:SetJustifyH("LEFT")
	r.Name:SetWordWrap(false)
	r.Prices = W.Text(r, "small", "textMuted")
	r.Prices:SetPoint("TOPLEFT", r.Icon, "RIGHT", 10, -3)
	r.Prices:SetJustifyH("LEFT")
	r.Verdict = W.Chip(r)
	r.Verdict:SetPoint("RIGHT", r, "RIGHT", -4, 0)
	r:SetScript("OnEnter", enter)
	r:SetScript("OnLeave", leave)
	r:SetScript("OnClick", click)
	rows[i] = r
	return r
end

-- "Auction 1g 20s · Merchant 13c", each.
local function pricesText(e)
	local parts = {}
	if e.each then parts[#parts + 1] = format(L["Auction %s"], ns.MoneyText(e.each)) end
	parts[#parts + 1] = e.vendorEach > 0 and format(L["Merchant %s"], ns.MoneyText(e.vendorEach)) or L["No merchant price"]
	return table.concat(parts, "  \194\183  ")
end

local function build(AHF)
	F = CreateFrame("Frame", "AzerothRouteSellAdvice", AHF)
	F:SetPoint("TOPLEFT", AHF, "TOPLEFT", INSET_L, -INSET_T)
	F:SetPoint("BOTTOMRIGHT", AHF, "BOTTOMRIGHT", -INSET_R, INSET_B)
	F:SetFrameLevel((AHF:GetFrameLevel() or 1) + 50)
	F:EnableMouse(true)
	F:Hide()
	F.psBgAlpha = 1 -- over the house's own content: no see-through
	Theme.Skin(F, "window")

	F.Title = W.Text(F, "title", "text")
	F.Title:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -14)
	F.Title:SetJustifyH("LEFT")
	F.Title:SetText(L["What to sell"])
	F.Totals = W.Text(F, "note", "textDim")
	F.Totals:SetPoint("TOPLEFT", F.Title, "BOTTOMLEFT", 0, -6)
	F.Totals:SetJustifyH("LEFT")

	F.Scan = W.Button(F, L["Price my bags"], function() S().Scan() end, { primary = true, height = 28 })
	F.Scan:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -16)
	F.Scan:SetWidth(220)

	F.Scroll = W.Scroll(F)
	F.Scroll:SetPoint("TOPLEFT", F, "TOPLEFT", PAD - 4, -HEAD_H)
	F.Scroll:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -8, 8)
	F.Body = F.Scroll.Child

	F.Empty = W.Text(F.Body, "note", "textDim")
	F.Empty:SetPoint("TOPLEFT", F.Body, "TOPLEFT", 4, -8)
	F.Empty:SetJustifyH("LEFT")
	F.Empty:SetText(L["Nothing in your bags sells at the auction house."])

	F:SetScript("OnShow", function() SA.Layout() end)
end

function SA.Layout()
	if not (F and F:IsShown()) then return end
	local list, totals = S().Items()
	F.Totals:SetText(format(L["At auction: %s  \194\183  At a merchant: %s"], ns.MoneyText(totals.auction), ns.MoneyText(totals.vendor)))
	local done, total = S().Scanning()
	if done then
		W.SetButtonText(F.Scan, format(L["Pricing %d of %d\226\128\166"], math.min(done + 1, total), total))
		F.Scan:Disable()
	else
		W.SetButtonText(F.Scan, L["Price my bags"])
		F.Scan:Enable()
	end
	local w = width() - PAD * 2
	F.Body:SetWidth(w + 4)
	local y = 4
	for i, e in ipairs(list) do
		local r = row(i)
		r.psEntry = e
		r.Icon:SetTexture(itemIcon(e.item) or Theme.Media("icon-collect"))
		r.Count:SetText(e.count > 1 and tostring(e.count) or "")
		r.Name:SetText(e.name or e.link or (L["Item"] .. " " .. e.item))
		local q = e.quality and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[e.quality]
		if type(q) == "table" and type(q.r) == "number" then r.Name:SetTextColor(q.r, q.g, q.b) else W.Color(r.Name, "item") end
		r.Name:SetWidth(w - ICON - 140)
		r.Prices:SetText(pricesText(e))
		local v = VERDICT[e.verdict]
		W.SetChip(r.Verdict, L[v[1]], v[2])
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", F.Body, "TOPLEFT", 4, -y)
		r:SetWidth(w)
		r:Show()
		y = y + ROW_H
	end
	for i = #list + 1, #rows do rows[i]:Hide() end
	F.Empty:SetShown(#list == 0)
	W.SetScrollContent(F.Scroll, math.max(y, 40) + 8)
	F.psCount = #list
end

local function selectTab(on)
	local AHF = AuctionHouseFrame
	if type(PanelTemplates_SelectTab) == "function" and type(PanelTemplates_DeselectTab) == "function" then
		if on then
			for _, t in ipairs(AHF and AHF.Tabs or {}) do pcall(PanelTemplates_DeselectTab, t) end
			pcall(PanelTemplates_SelectTab, tab)
		else
			pcall(PanelTemplates_DeselectTab, tab)
		end
	end
end

function SA.Show()
	local AHF = AuctionHouseFrame
	if not (AHF and AHF.IsShown and AHF:IsShown()) then return end
	if not F then build(AHF) end
	F:Show()
	selectTab(true)
	SA.Layout()
end

function SA.Hide()
	if F then F:Hide() end
	if tab then selectTab(false) end
end

function SA.Frame() return F end
function SA.Tab() return tab end
function SA.Rows() return rows end

-- The tab: the house's own template where the client has one, after its last tab.
local function makeTab(AHF)
	local t
	for _, template in ipairs(TAB_TEMPLATES) do
		local ok, made = pcall(CreateFrame, "Button", "AzerothRouteSellAdviceTab", AHF, template)
		if ok and made then t = made break end
	end
	if not t then t = W.Button(AHF, L["What to sell"], nil, { height = 32 }) end
	if t.SetText then t:SetText(L["What to sell"]) end
	if type(PanelTemplates_TabResize) == "function" then pcall(PanelTemplates_TabResize, t, 0) end
	-- The game's template puts the tab it makes in AHF.Tabs: taken out again, so the house's own tab code runs on
	-- its own tabs only, and the tab goes after the last of those (never after itself).
	local tabs = type(AHF.Tabs) == "table" and AHF.Tabs or {}
	for i = #tabs, 1, -1 do
		if tabs[i] == t then table.remove(tabs, i) end
	end
	local last = tabs[#tabs] or _G.AuctionHouseFrameAuctionsTab
	if last == t then last = nil end
	t:ClearAllPoints()
	if last then
		t:SetPoint("TOPLEFT", last, "TOPRIGHT", 3, 0)
	else
		t:SetPoint("TOPLEFT", AHF, "BOTTOMLEFT", 300, 2)
	end
	t:SetScript("OnClick", function()
		if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
		SA.Show()
	end)
	-- The house's own tabs go through SetDisplayMode: the page gives the window back.
	if type(AHF.SetDisplayMode) == "function" then hooksecurefunc(AHF, "SetDisplayMode", function() SA.Hide() end) end
	return t
end

ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
	ns.After(0, function()
		local AHF = AuctionHouseFrame
		if not (AHF and AHF.IsShown and AHF:IsShown()) then return end
		if not tab then tab = makeTab(AHF) end
		tab:Show()
		SA.Hide()
	end)
end)

ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function() SA.Hide() end)

-- The bags, the prices and the scan change what the page says, once the burst is over.
local due = false
local function relayout()
	if due or not (F and F:IsShown()) then return end
	due = true
	ns.After(0.2, function()
		due = false
		SA.Layout()
	end)
end
for _, msg in ipairs({ "SELL_ADVICE_CHANGED", "MATERIALS_PRICES" }) do ns.On(msg, relayout) end
ns.RegisterEvent("BAG_UPDATE_DELAYED", relayout)
