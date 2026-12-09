-- The class trainer's panel and the "a trainer is near" card (QoL/Trainer.lua; odd/tasks/zygor-rest.md S1a).
-- Original AzerothRoute code (GPL-3.0-only).
--
-- The panel: at a class trainer of the character's class (CLASS_TRAINER_SHOW, with qol.trainerPanel), a window
-- docked on the right of the game's trainer window (ClassTrainerFrame; the screen's left without it) lists the
-- spells the trainer can teach now (Trainer.Services): each row its icon, "Name (Rank N)", its cost, and a Learn
-- button; a row the money does not cover in the plan (Trainer.Plan) says "Can't afford" in the warning colour.
-- The header: what they all cost and the money. "Learn all" (Trainer.LearnAll) buys what the money covers; the
-- status line says what was learned and what the money did not cover (also said in chat). Nothing is bought but
-- on those clicks. It follows the list (CLASS_TRAINER_UPDATE: a spell learned, the money changed) and closes with
-- the trainer. The game's tooltip for a row's spell on hover (GameTooltip:SetTrainerService).
--
-- The card: TRAINER_NEAR(notice) shows the guide window's heads-up card (UI.ClassToast.ShowCard): the level,
-- "N new spells to train", their icons, what they cost, "Garen Largo, your class trainer, is 40 yards away.",
-- "Show me" (the arrow there: UI.SpellCards.ShowTrainer, a trip to the trainer) and "Turn these off"
-- (qol.trainerNear). Without the card (the guide window hidden, another heads-up up) a chat line says it.
-- Opening the trainer takes the card away.
--
--   UI.TrainerPanel.Frame() -> the panel | nil ; .Rows() -> its rows ; .Count() -> rows in use ; .Layout()
--   UI.TrainerPanel.NearModel(notice) -> the card's model
local ADDON, ns = ...
local L = ns.L
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local format, ipairs, max, min = string.format, ipairs, math.max, math.min

local TP = {}
UI.TrainerPanel = TP

local WIDTH, PAD, HEAD_H, FOOT_H, ROW_H, ICON = 330, 14, 62, 74, 34, 24
local ROWS_MAX = 14
local DOT = "  \194\183  "
local F
local rows, used = {}, 0

local function T() return ns.QoL and ns.QoL.Trainer end

function TP.Frame() return F end
function TP.Rows() return rows end
function TP.Count() return used end

local function setStatus(text)
	if F then F.Status:SetText(text or "") end
end

local function learnClick(self)
	local Tr = T()
	if not (Tr and self.psIndex) then return end
	local ok, why, e = Tr.Learn(self.psIndex)
	if not ok and why == "money" and e then
		setStatus(format(L["Not enough money for: %s."], Tr.Names({ e })))
	elseif not ok and why == "combat" then
		setStatus(L["You cannot train in combat."])
	end
end

local function learnAllClick()
	local Tr = T()
	if not Tr then return end
	local bought, skipped, message = Tr.LearnAll()
	if bought == nil then
		if skipped == "combat" then setStatus(L["You cannot train in combat."]) end
		return
	end
	setStatus(message)
end

local function rowEnter(self)
	if not (self.psIndex and GameTooltip and GameTooltip.SetTrainerService) then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetTrainerService(self.psIndex)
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
	r.Learn = W.Button(r, L["Learn"], learnClick, { height = 22 })
	r.Learn:SetPoint("RIGHT", r, "RIGHT", -2, 0)
	r.Name = W.Text(r, "label", "text")
	r.Name:SetPoint("BOTTOMLEFT", r.Icon, "RIGHT", 8, 1)
	r.Name:SetPoint("RIGHT", r.Learn, "LEFT", -6, 0)
	r.Name:SetJustifyH("LEFT")
	r.Name:SetWordWrap(false)
	r.Cost = W.Text(r, "small", "textMuted")
	r.Cost:SetPoint("TOPLEFT", r.Icon, "RIGHT", 8, -2)
	r.Cost:SetJustifyH("LEFT")
	r.Cost:SetWordWrap(false)
	r:SetScript("OnEnter", rowEnter)
	r:SetScript("OnLeave", rowLeave)
	rows[i] = r
	return r
end

local function build()
	F = CreateFrame("Frame", "AzerothRouteTrainerPanel", UIParent)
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
	F.Title:SetText(L["New spells"])
	F.Totals = W.Text(F, "note", "textDim")
	F.Totals:SetPoint("TOPLEFT", F.Title, "BOTTOMLEFT", 0, -6)
	F.Totals:SetPoint("RIGHT", F, "RIGHT", -PAD, 0)
	F.Totals:SetJustifyH("LEFT")
	F.Totals:SetWordWrap(false)
	F.Rule = W.Divider(F)
	F.Rule:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", 1, FOOT_H)
	F.Rule:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -1, FOOT_H)
	F.Status = W.Text(F, "note", "textDim")
	F.Status:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", PAD, 44)
	F.Status:SetWidth(WIDTH - PAD * 2)
	F.Status:SetJustifyH("LEFT")
	F.Status:SetWordWrap(true)
	F.LearnAll = W.Button(F, L["Learn all"], learnAllClick, { primary = true, height = 26 })
	F.LearnAll:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -PAD, 12)
	F:SetScript("OnHide", function() setStatus("") end)
end

local function dock()
	F:ClearAllPoints()
	local host = _G.ClassTrainerFrame
	if type(host) == "table" and host.IsShown and host:IsShown() then
		F:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
	else
		F:SetPoint("LEFT", UIParent, "LEFT", 420, 60)
	end
end

function TP.Layout()
	local Tr = T()
	if not (F and Tr) then return end
	local list, total, money, why = Tr.Services()
	local plan = {}
	for _, e in ipairs((Tr.Plan(list, money))) do plan[e] = true end
	used = min(#list, ROWS_MAX)
	for i = 1, used do
		local e, r = list[i], row(i)
		r.psIndex = e.index
		r.Learn.psIndex = e.index
		r.Icon:SetTexture(e.icon or Theme.Media("icon-train"))
		r.Name:SetText(e.rank and format("%s (%s)", e.name, e.rank) or e.name)
		if plan[e] then
			r.Cost:SetText(ns.MoneyText(e.cost))
			W.Color(r.Cost, "textMuted")
		else
			r.Cost:SetText(ns.MoneyText(e.cost) .. DOT .. L["Can't afford"])
			W.Color(r.Cost, "warning")
		end
		r:Show()
	end
	for i = used + 1, #rows do
		rows[i].psIndex, rows[i].Learn.psIndex = nil, nil
		rows[i]:Hide()
	end
	F.Totals:SetText(format(L["Total %s  \194\183  You have %s"], ns.MoneyText(total), ns.MoneyText(money)))
	W.Color(F.Totals, money >= total and "textDim" or "warning")
	if why == "filter" then
		setStatus(L["The trainer's list hides the spells you can learn: tick \"Available\" in its filter."])
	elseif #list == 0 then
		setStatus(L["Nothing left to learn here."])
	end
	F.LearnAll:SetShown(#list > 0)
	F:SetHeight(HEAD_H + max(used, 1) * ROW_H + FOOT_H + 6)
end

ns.On("CLASS_TRAINER_SHOW", function()
	local CT = UI.ClassToast
	if CT and CT.current and CT.current.kind == "trainerNear" and CT.Hide then CT.Hide() end
	if not ns.Get("qol.trainerPanel") then return end
	local Tr = T()
	if not Tr then return end
	if not F then build() end
	setStatus("")
	dock()
	F:Show()
	TP.Layout()
end)

ns.On("CLASS_TRAINER_UPDATE", function()
	if F and F:IsShown() then TP.Layout() end
end)

ns.On("CLASS_TRAINER_CLOSED", function()
	if F then F:Hide() end
end)

---------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------

local function trainerName(t)
	local N = ns.Names
	return (N and N.Npc and N.Npc(t.npc)) or t.npcName or L["Class trainer"]
end

function TP.NearModel(n)
	local p = ns.Compat.GetPlayerInfo() or {}
	local t = n.trainer
	local count = #n.spells
	local class = UI.ClassName and p.class and UI.ClassName(p.class) or ""
	local m = { kind = "trainerNear", class = p.class, quiet = true, hideAfter = 30, icon = Theme.Media("icon-train") }
	m.head = format(L["LEVEL %d · %s"], n.level, ns.Upper(class))
	m.facts = format(L["Level %d · %s"], n.level, class)
	m.title = count == 1 and L["1 new spell to train"] or format(L["%d new spells to train"], count)
	m.titleColor = "text"
	local spells = {}
	for i, s in ipairs(n.spells) do spells[i] = { id = s.id, rank = s.rank, cost = s.cost } end
	m.spells = spells
	m.icon = (spells[1] and ns.Compat.SpellIcon and ns.Compat.SpellIcon(spells[1].id)) or m.icon
	m.giver = format(L["%s, your class trainer, is %d yards away."], trainerName(t), math.floor((n.yards or 0) + 0.5))
	local can = (n.money or 0) >= (n.cost or 0)
	local line = can and format(L["Cost %s: you can pay for all of them."], ns.MoneyText(n.cost or 0))
		or format(L["Cost %s: you have %s."], ns.MoneyText(n.cost or 0), ns.MoneyText(n.money or 0))
	m.route = "|c" .. Theme.Hex(can and "success" or "warning") .. line .. "|r"
	m.act = { label = L["Show me"], run = function()
		local SC = UI.SpellCards
		local named = {}
		for k, v in pairs(t) do named[k] = v end
		named.npcName = trainerName(t)
		return SC and SC.ShowTrainer and SC.ShowTrainer(named) or false
	end }
	m.spellTip = function(tip, s)
		if s.cost and s.cost > 0 then tip:AddLine(format(L["Training cost: %s"], ns.MoneyText(s.cost)), 1, 1, 1) end
	end
	m.off = { label = L["Turn these off"], run = function()
		ns.Set("qol.trainerNear", false)
		ns.Print(L["Trainer reminders are off."])
	end }
	return m
end

ns.On("TRAINER_NEAR", function(n)
	if type(n) ~= "table" or type(n.spells) ~= "table" or #n.spells == 0 or type(n.trainer) ~= "table" then return end
	local CT = UI.ClassToast
	local shown = false
	if CT and CT.ShowCard and not (CT.current and CT.current.kind ~= "trainerNear") then
		shown = CT.ShowCard(TP.NearModel(n)) and true or false
	end
	if not shown then
		ns.Print(format(L["New spells to train: %s, your class trainer, is %d yards away."], trainerName(n.trainer),
			math.floor((n.yards or 0) + 0.5)))
	end
end)
