-- The step's NPC beside the guide window (odd/tasks/zygor-rest.md S1b, S7): a 3D model of the creature the current
-- step sends you to (QoL.StepExtras.StepNpc: its talk, accept, turn-in, kill... target), with its name under it.
-- Drag to turn it. By default it shows only while the pointer is on the step (the guide window's step card,
-- GF.parts.card) and hides LEAVE seconds after the pointer leaves both the step and the model, so the pointer can
-- cross to the model to turn it; with qol.stepModelAlways it stays up. Its close button hides it until the next
-- step (STEP_CHANGED, GUIDE_CHANGED, TABS_CHANGED). With qol.stepModel (on by default); hidden on a step with no NPC,
-- with the guide window, and in combat unless qol.stepModelCombat. A creature the client has not cached yet is
-- drawn once it has it (SetCreature draws only cached creatures), asked again each second for WAIT seconds. A plain
-- frame: nothing secure, so it may come and go in combat. Original AzerothRoute code (GPL-3.0-only).
--
-- The pointer: OnEnter/OnLeave hooked (HookScript, never replacing a script) on the guide window, its step card's
-- header and goal rows, and the model; while it is over the window a light watcher (every WATCH seconds) sees moves
-- between the window's parts that raise no event.
--
--   StepModel.Refresh()   now (the events below ask for it on the next frame)
--   StepModel.Frame()     its frame, nil until first shown; .Close is its close button
--   StepModel.Shown()     the creature id drawn while shown, else nil

local ADDON, ns = ...
local UI, Theme, W, QoL = ns.UI, ns.Theme, ns.Widgets, ns.QoL
if not (UI and Theme and W and QoL and QoL.StepExtras) then return end
local L = ns.L

local SM = {}
UI.StepModel = SM

local WIDTH, HEIGHT, GAP, WAIT = 150, 190, 6, 30
local LEAVE, WATCH = 0.4, 0.1

local box, model, name
local drawn, shown
local fight = false
local waitFor, waitTries, waitPending = nil, 0, false
-- The pointer on the step or the model; the pending leave's token; closed until the next step.
local hovering, leaving, closed = false, nil, false
local hooked = setmetatable({}, { __mode = "k" })
local watcher

local function inCombat()
	if fight then return true end
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function hide()
	shown = nil
	if box then box:Hide() end
end

---------------------------------------------------------------------------
-- The pointer
---------------------------------------------------------------------------

local function guideFrame()
	local GF = UI.GuideFrame
	return GF and GF.frame
end

-- The guide window's step: the card with the step's header and goals.
local function stepCard()
	local GF = UI.GuideFrame
	return GF and GF.parts and GF.parts.card
end

local function over(f)
	return f and f.IsVisible and f:IsVisible() and f.IsMouseOver and f:IsMouseOver() and true or false
end

local function pointerIn() return over(stepCard()) or over(box) end

local function stopWatch()
	if watcher then watcher:SetScript("OnUpdate", nil) end
end

local function leaveSoon()
	if leaving then return end
	local token = {}
	leaving = token
	local function done()
		if leaving ~= token then return end
		leaving = nil
		if pointerIn() then return end
		if hovering then
			hovering = false
			SM.Refresh()
		end
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(LEAVE, function() ns.SafeCall(done) end)
	else
		done()
	end
end

-- Where the pointer is now: on the step or the model shows it; elsewhere, it hides after LEAVE.
local function check()
	if pointerIn() then
		leaving = nil
		if not hovering then
			hovering = true
			SM.Refresh()
		end
	elseif hovering then
		leaveSoon()
	end
end

local function watch(self, elapsed)
	self.psWait = (self.psWait or 0) - (elapsed or 0)
	if self.psWait > 0 then return end
	self.psWait = WATCH
	check()
	if not hovering and not over(guideFrame()) and not over(box) then stopWatch() end
end

local function startWatch()
	if not watcher then watcher = CreateFrame("Frame") end
	watcher.psWait = WATCH
	watcher:SetScript("OnUpdate", ns.Safe and ns.Safe(watch) or watch)
end

local function onEnter()
	check()
	startWatch()
end

local function onLeave()
	if hovering then leaveSoon() end
end

local function hookPointer(f)
	if not f or hooked[f] or not f.HookScript then return end
	hooked[f] = true
	f:HookScript("OnEnter", onEnter)
	f:HookScript("OnLeave", onLeave)
end

local function stopHover()
	hovering, leaving = false, nil
	stopWatch()
	hide()
end

-- The guide window, its step card's header and goal rows (made as steps need them): hooked once each.
local function hookGuide()
	local GF = UI.GuideFrame
	local F = GF and GF.frame
	if not F then return end
	if not hooked[F] and F.HookScript then
		F:HookScript("OnShow", SM.RefreshSoon)
		F:HookScript("OnHide", stopHover)
	end
	hookPointer(F)
	local parts = GF.parts
	if parts then
		hookPointer(parts.person)
		hookPointer(parts.goals)
	end
	local rows = GF.rows
	if type(rows) == "table" then
		for _, r in pairs(rows) do hookPointer(r) end
	end
end

---------------------------------------------------------------------------
-- The model
---------------------------------------------------------------------------

local function build()
	if box then return box end
	box = CreateFrame("Frame", nil, UIParent)
	Theme.Skin(box, "panel")
	box:SetSize(WIDTH, HEIGHT)
	if box.EnableMouse then box:EnableMouse(true) end
	model = CreateFrame("PlayerModel", nil, box)
	model:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -4)
	model:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -4, 22)
	local PV = UI.LookupPreview
	if PV and PV.Turnable then PV.Turnable(model) end
	name = W.Text(box, "note", "textDim")
	name:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 6, 6)
	name:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -6, 6)
	name:SetJustifyH("CENTER")
	-- Hidden until the next step.
	box.Close = W.IconButton(box, "close", 18, L["Hide until the next step"], function()
		closed = true
		SM.Refresh()
	end, 10)
	box.Close:SetPoint("TOPRIGHT", box, "TOPRIGHT", -3, -3)
	if box.Close.SetFrameLevel and model.GetFrameLevel then
		box.Close:SetFrameLevel((tonumber(model:GetFrameLevel()) or 1) + 2)
	end
	hookPointer(box)
	hookPointer(model)
	hookPointer(box.Close)
	box:Hide()
	return box
end

-- Beside the window, on the side with more room.
local function place(F)
	if box:GetParent() ~= F then box:SetParent(F) end
	box:ClearAllPoints()
	local fx = F:GetCenter()
	local ux = UIParent:GetCenter()
	local right = not (fx and ux and fx * (F:GetEffectiveScale() or 1) > ux * (UIParent:GetEffectiveScale() or 1))
	if right then
		box:SetPoint("TOPLEFT", F, "TOPRIGHT", GAP, 0)
	else
		box:SetPoint("TOPRIGHT", F, "TOPLEFT", -GAP, 0)
	end
end

-- The creature to show now, or nil.
local function wanted()
	if not ns.Get("qol.stepModel") then return nil end
	if closed then return nil end
	if ns.Hidden and ns.Hidden() then return nil end
	local F = guideFrame()
	if not (F and F:IsVisible()) then return nil end
	if inCombat() and not ns.Get("qol.stepModelCombat") then return nil end
	if not (hovering or ns.Get("qol.stepModelAlways")) then return nil end
	return QoL.StepExtras.StepNpc(), F
end

function SM.Refresh()
	hookGuide()
	local id, F = wanted()
	if not id then
		waitFor = nil
		return hide()
	end
	local C = ns.Compat
	if C and C.CreatureCached and C.CreatureCached(id) == false then
		hide()
		if waitFor ~= id then waitFor, waitTries = id, 0 end
		waitTries = waitTries + 1
		if waitTries <= WAIT and not waitPending and C_Timer and C_Timer.After then
			waitPending = true
			C_Timer.After(1, function()
				waitPending = false
				ns.SafeCall(SM.Refresh)
			end)
		end
		return
	end
	waitFor = nil
	build()
	place(F)
	if drawn ~= id then
		drawn = id
		if model.ClearModel then model:ClearModel() end
		model:SetCreature(id)
		model.psFacing = 0
		if model.SetFacing then model:SetFacing(0) end
	end
	local N = ns.Names
	name:SetText(N and N.Npc and N.Npc(id) or "")
	box:Show()
	shown = id
end

function SM.Frame() return box end
function SM.Shown() return shown end

local refreshSoon = QoL.Coalesce(SM.Refresh)
SM.RefreshSoon = refreshSoon
QoL.OnStep(refreshSoon)
-- A new step (or guide, or tab) undoes the close.
local function reopen() closed = false end
ns.On("STEP_CHANGED", reopen)
ns.On("GUIDE_CHANGED", reopen)
ns.On("TABS_CHANGED", reopen)
ns.On("GUIDE_SHOWN", refreshSoon)
ns.On("AZEROTHROUTE_HIDDEN", refreshSoon)
ns.On("NAME_LEARNED", refreshSoon)
ns.On("SETTING_CHANGED", function(path)
	if type(path) ~= "string" then return end
	if path == "" or path == "qol" or path == "ui" or path:sub(1, 9) == "qol.stepM" or path:sub(1, 3) == "ui." then refreshSoon() end
end)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
	fight = true
	SM.Refresh()
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	fight = false
	SM.Refresh()
end)
-- With the guide window: hooked once it is built.
ns.OnLogin(function()
	hookGuide()
	refreshSoon()
end)
