-- Guide bank items panel (QoL/Bank.lua; odd/tasks/zygor-more.md S4, S7). Original AzerothRoute code (GPL-3.0-only).
--
-- At the bank (BANK_PANEL_SHOW, with qol.bankPanel on and at least one needed item in the bank), a window docked on
-- the right of BankFrame (the screen's left without it) lists the items the guide still needs that are stored in the
-- bank: each row its icon, name, how many to take (and bag/need/bank counts), and a Take button. "Take all" withdraws
-- everything that fits. Nothing moves until the player clicks, and never in combat. Follows BANK_PANEL_UPDATE and
-- hides on BANK_PANEL_CLOSED.
--
--   UI.BankPanel.Frame() -> the panel | nil ; .Rows() -> its rows ; .Count() -> rows in use ; .Layout()

local ADDON, ns = ...
local L = ns.L
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
if not (L and UI and Theme and W) then return end

local format, ipairs, max, min = string.format, ipairs, math.max, math.min

local BP = {}
UI.BankPanel = BP

local WIDTH, PAD, HEAD_H, FOOT_H, ROW_H, ICON = 340, 14, 48, 74, 34, 24
local ROWS_MAX = 14
local F
local rows, used = {}, 0

local function B() return ns.QoL and ns.QoL.Bank end

function BP.Frame() return F end
function BP.Rows() return rows end
function BP.Count() return used end

local function setStatus(text)
	if F then F.Status:SetText(text or "") end
end

local function errorText(why)
	if why == "combat" then return L["You cannot take bank items in combat."] end
	if why == "full" then return L["Your bags are full."] end
	return ""
end

local function takeClick(self)
	local Bk = B()
	if not (Bk and self.psItem) then return end
	local _, why = Bk.Take(self.psItem, self.psWant)
	BP.Layout()
	if why then setStatus(errorText(why)) end
end

local function takeAllClick()
	local Bk = B()
	if not Bk then return end
	local taken, whyOrSkipped, message = Bk.TakeAll()
	BP.Layout()
	if taken == nil then
		setStatus(errorText(whyOrSkipped))
	elseif message and message ~= "" then
		setStatus(message)
	end
end

local function rowEnter(self)
	if not (self.psItem and GameTooltip) then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then
		GameTooltip:SetItemByID(self.psItem)
	elseif GameTooltip.SetHyperlink then
		GameTooltip:SetHyperlink("item:" .. self.psItem)
	end
	GameTooltip:Show()
end
local function rowLeave(self) W.HideTooltip(self) end

local function row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, F)
	r:SetHeight(ROW_H - 2)
	r:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -(HEAD_H + (i - 1) * ROW_H))
	r:SetPoint("RIGHT", F, "RIGHT", -PAD, 0)
	W.Hover(r)
	r.Icon = r:CreateTexture(nil, "ARTWORK")
	r.Icon:SetSize(ICON, ICON)
	r.Icon:SetPoint("LEFT", r, "LEFT", 4, 0)
	r.Take = W.Button(r, L["Take"], takeClick, { height = 22 })
	r.Take:SetPoint("RIGHT", r, "RIGHT", -2, 0)
	r.Name = W.Text(r, "label", "text")
	r.Name:SetPoint("BOTTOMLEFT", r.Icon, "RIGHT", 8, 1)
	r.Name:SetPoint("RIGHT", r.Take, "LEFT", -6, 0)
	r.Name:SetJustifyH("LEFT")
	r.Name:SetWordWrap(false)
	r.Counts = W.Text(r, "small", "textMuted")
	r.Counts:SetPoint("TOPLEFT", r.Icon, "RIGHT", 8, -2)
	r.Counts:SetPoint("RIGHT", r.Take, "LEFT", -6, 0)
	r.Counts:SetJustifyH("LEFT")
	r.Counts:SetWordWrap(false)
	r:SetScript("OnEnter", rowEnter)
	r:SetScript("OnLeave", rowLeave)
	rows[i] = r
	return r
end

local function build()
	F = CreateFrame("Frame", "AzerothRouteBankPanel", UIParent)
	F:SetWidth(WIDTH)
	F:EnableMouse(true)
	F:SetFrameStrata("HIGH")
	F:Hide()
	F.psBgAlpha = 1
	Theme.Skin(F, "window")
	F.Close = W.IconButton(F, "close", 24, L["Close"], function() F:Hide() end, 12)
	F.Close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -8, -8)
	F.Title = W.Text(F, "title", "text")
	F.Title:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, -12)
	F.Title:SetPoint("RIGHT", F.Close, "LEFT", -8, 0)
	F.Title:SetJustifyH("LEFT")
	F.Title:SetText(L["Bank items"])
	F.Rule = W.Divider(F)
	F.Rule:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", 1, FOOT_H)
	F.Rule:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -1, FOOT_H)
	F.Status = W.Text(F, "note", "textDim")
	F.Status:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", PAD, 44)
	F.Status:SetWidth(WIDTH - PAD * 2)
	F.Status:SetJustifyH("LEFT")
	F.Status:SetWordWrap(true)
	F.TakeAll = W.Button(F, L["Take all"], takeAllClick, { primary = true, height = 26 })
	F.TakeAll:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -PAD, 12)
	F:SetScript("OnHide", function() setStatus("") end)
end

local function dock()
	F:ClearAllPoints()
	local host = _G.BankFrame
	if type(host) == "table" and host.IsShown and host:IsShown() then
		F:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
	else
		F:SetPoint("LEFT", UIParent, "LEFT", 420, 60)
	end
end

function BP.Layout()
	local Bk = B()
	if not (F and Bk) then return end
	local list = Bk.Needed()
	used = min(#list, ROWS_MAX)
	for i = 1, used do
		local e, r = list[i], row(i)
		r.psItem = e.item
		r.Take.psItem = e.item
		r.Take.psWant = e.want
		r.Icon:SetTexture(e.icon or Theme.Media("icon-loot"))
		r.Name:SetText(e.name)
		r.Counts:SetText(format(L["Take %d (have %d/%d  ·  %d in bank)"], e.want, e.inBags, e.need, e.inBank))
		r:Show()
	end
	for i = used + 1, #rows do
		rows[i].psItem, rows[i].Take.psItem, rows[i].Take.psWant = nil, nil, nil
		rows[i]:Hide()
	end
	if #list == 0 and (F.Status:GetText() or "") == "" then
		setStatus(L["Nothing left to take from the bank."])
	end
	F.TakeAll:SetShown(#list > 0)
	F:SetHeight(HEAD_H + max(used, 1) * ROW_H + FOOT_H + 6)
end

ns.On("BANK_PANEL_SHOW", function()
	if not ns.Get("qol.bankPanel") then return end
	local Bk = B()
	if not Bk then return end
	if #(Bk.Needed()) == 0 then
		if F then F:Hide() end
		return
	end
	if not F then build() end
	setStatus("")
	dock()
	F:Show()
	BP.Layout()
end)

ns.On("BANK_PANEL_UPDATE", function()
	if not (F and F:IsShown()) then return end
	if not ns.Get("qol.bankPanel") then
		F:Hide()
		return
	end
	BP.Layout()
end)

ns.On("BANK_PANEL_CLOSED", function()
	if F then F:Hide() end
end)
