-- AzerothRoute: sell advice on screen (which items and why: QoL/SellAdvice.lua). At the Auction House a "What to
-- sell" button over the game's window opens a window docked beside it (beside the auction house buys window when
-- that one is docked there), which goes with it. The window: what the bags fetch at auction and at a merchant,
-- "Price my bags" (the house searched for the items without a price, its progress while it runs), and a row per
-- item: its icon, name and count, the cheapest listing and the merchant's price each, and the verdict. Hover shows
-- the item; a click on an auction row puts it in the game's sell view (SellAdvice.Post), Shift-click links it.
--
--   UI.SellAdvice.Show() / .Hide() / .Toggle() / .Layout()
--   UI.SellAdvice.Frame() -> the window | nil ; UI.SellAdvice.Button() -> the Auction House button | nil
--   UI.SellAdvice.Rows() -> the row pool, for tests
local ADDON, ns = ...
local L = ns.L
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local format = string.format

local SA = {}
UI.SellAdvice = SA

local WIDTH, HEIGHT, HEAD_H, PAD, ROW_H, ICON = 420, 520, 56, 20, 44, 32
local F, AHButton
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

-- "AH 1g 20s · merchant 13c", each.
local function pricesText(e)
	local parts = {}
	if e.each then parts[#parts + 1] = format(L["Auction %s"], ns.MoneyText(e.each)) end
	parts[#parts + 1] = e.vendorEach > 0 and format(L["Merchant %s"], ns.MoneyText(e.vendorEach)) or L["No merchant price"]
	return table.concat(parts, "  \194\183  ")
end

local function build()
	F = CreateFrame("Frame", "AzerothRouteSellAdvice", ns.UIParent)
	F:SetFrameStrata("DIALOG")
	F:SetToplevel(true)
	F:SetClampedToScreen(true)
	F:EnableMouse(true)
	F:SetMovable(true)
	F:SetSize(WIDTH, HEIGHT)
	F:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
	F:Hide()
	Theme.Skin(F, "window")

	local head = CreateFrame("Frame", nil, F)
	head:SetPoint("TOPLEFT", F, "TOPLEFT", 1, -1)
	head:SetPoint("TOPRIGHT", F, "TOPRIGHT", -1, -1)
	head:SetHeight(HEAD_H)
	ns.DragWindow(head, F)
	F.Band = Theme.Band(head, "BACKGROUND", -5)
	F.Band:SetAllPoints(head)
	F.Band:SetTexCoord(Theme.BandCoords(WIDTH - 2, HEAD_H))
	F.Close = W.IconButton(head, "close", 28, L["Close"], function() F:Hide() end, 14)
	F.Close:SetPoint("TOPRIGHT", head, "TOPRIGHT", -12, -14)
	F.Title = W.Text(head, "title", "text")
	F.Title:SetPoint("LEFT", head, "LEFT", PAD, 0)
	F.Title:SetPoint("RIGHT", F.Close, "LEFT", -8, 0)
	F.Title:SetJustifyH("LEFT")
	F.Title:SetText(L["What to sell"])

	F.Totals = W.Text(F, "note", "textDim")
	F.Totals:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -(HEAD_H + 12))
	F.Totals:SetWidth(WIDTH - PAD * 2)
	F.Totals:SetJustifyH("LEFT")
	F.Totals:SetWordWrap(true)

	F.Scan = W.Button(F, L["Price my bags"], function() S().Scan() end, { primary = true, height = 28 })
	F.Scan:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -(HEAD_H + 56))
	F.Scan:SetWidth(WIDTH - PAD * 2)

	F.Scroll = W.Scroll(F)
	F.Scroll:SetPoint("TOPLEFT", F, "TOPLEFT", PAD - 4, -(HEAD_H + 96))
	F.Scroll:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -8, 12)
	F.Body = F.Scroll.Child
	F.Body:SetWidth(WIDTH - PAD * 2 + 4)

	F.Empty = W.Text(F.Body, "note", "textDim")
	F.Empty:SetPoint("TOPLEFT", F.Body, "TOPLEFT", 4, -8)
	F.Empty:SetWidth(WIDTH - PAD * 2)
	F.Empty:SetJustifyH("LEFT")
	F.Empty:SetText(L["Nothing in your bags sells at the auction house."])

	F:SetScript("OnShow", function() SA.Layout() end)
	ns.CloseOnEscape("AzerothRouteSellAdvice")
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
	local y, w = 4, WIDTH - PAD * 2
	for i, e in ipairs(list) do
		local r = row(i)
		r.psEntry = e
		local icon = itemIcon(e.item)
		r.Icon:SetTexture(icon or Theme.Media("icon-collect"))
		r.Count:SetText(e.count > 1 and tostring(e.count) or "")
		r.Name:SetText(e.name or e.link or (L["Item"] .. " " .. e.item))
		local q = e.quality and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[e.quality]
		if type(q) == "table" and type(q.r) == "number" then r.Name:SetTextColor(q.r, q.g, q.b) else W.Color(r.Name, "item") end
		r.Name:SetWidth(w - ICON - 130)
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

-- Beside the Auction House, or beside the auction house buys window when that one is docked there.
local function dock()
	local AHF = AuctionHouseFrame
	if not AHF then return end
	local buys = _G.AzerothRouteAuctionBuys
	F:ClearAllPoints()
	if buys and buys.psDocked and buys:IsShown() then
		F:SetPoint("TOPLEFT", buys, "TOPRIGHT", 8, 0)
	else
		F:SetPoint("TOPLEFT", AHF, "TOPRIGHT", 8, 0)
	end
	F.psDocked = true
end

function SA.Show()
	if not F then build() end
	if ns.Materials and ns.Materials.AuctionOpen and ns.Materials.AuctionOpen() then dock() end
	F:Show()
	SA.Layout()
end

function SA.Hide()
	if F then F:Hide() end
end

function SA.Toggle()
	if F and F:IsShown() then SA.Hide() else SA.Show() end
end

function SA.Frame() return F end
function SA.Button() return AHButton end
function SA.Rows() return rows end

ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
	ns.After(0, function()
		local AHF = AuctionHouseFrame
		if not (AHF and AHF.IsShown and AHF:IsShown()) or ns.Hidden() then return end
		if not AHButton then
			AHButton = W.Button(AHF, L["What to sell"], SA.Toggle, { height = 24 })
			AHButton:SetWidth(140)
			AHButton:SetPoint("BOTTOMRIGHT", AHF, "TOPRIGHT", -4, 4)
		end
		AHButton:Show()
	end)
end)

ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
	if F and F.psDocked then
		F.psDocked = nil
		F:Hide()
	end
end)

-- The bags, the prices and the scan change what the window says, once the burst is over.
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
