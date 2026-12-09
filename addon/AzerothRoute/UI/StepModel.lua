-- The step's NPC beside the guide window (odd/tasks/zygor-rest.md S1b): a 3D model of the creature the current
-- step sends you to (QoL.StepExtras.StepNpc: its talk, accept, turn-in, kill... target), with its name under it.
-- Drag to turn it. With qol.stepModel (on by default); hidden on a step with no NPC, with the guide window, and in
-- combat unless qol.stepModelCombat. A creature the client has not cached yet is drawn once it has it (SetCreature
-- draws only cached creatures), asked again each second for WAIT seconds. A plain frame: nothing secure, so it may
-- come and go in combat. Original AzerothRoute code (GPL-3.0-only).
--
--   StepModel.Refresh()   now (the events below ask for it on the next frame)
--   StepModel.Frame()     its frame, nil until first shown
--   StepModel.Shown()     the creature id drawn while shown, else nil

local ADDON, ns = ...
local UI, Theme, W, QoL = ns.UI, ns.Theme, ns.Widgets, ns.QoL
if not (UI and Theme and W and QoL and QoL.StepExtras) then return end

local SM = {}
UI.StepModel = SM

local WIDTH, HEIGHT, GAP, WAIT = 150, 190, 6, 30

local box, model, name
local drawn, shown
local fight = false
local waitFor, waitTries, waitPending = nil, 0, false

local function inCombat()
	if fight then return true end
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function build()
	if box then return box end
	box = CreateFrame("Frame", nil, UIParent)
	Theme.Skin(box, "panel")
	box:SetSize(WIDTH, HEIGHT)
	model = CreateFrame("PlayerModel", nil, box)
	model:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -4)
	model:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -4, 22)
	local PV = UI.LookupPreview
	if PV and PV.Turnable then PV.Turnable(model) end
	name = W.Text(box, "note", "textDim")
	name:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 6, 6)
	name:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -6, 6)
	name:SetJustifyH("CENTER")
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

local function hide()
	shown = nil
	if box then box:Hide() end
end

-- The creature to show now, or nil.
local function wanted()
	if not ns.Get("qol.stepModel") then return nil end
	if ns.Hidden and ns.Hidden() then return nil end
	local GF = UI.GuideFrame
	local F = GF and GF.frame
	if not (F and F:IsVisible()) then return nil end
	if inCombat() and not ns.Get("qol.stepModelCombat") then return nil end
	return QoL.StepExtras.StepNpc(), F
end

function SM.Refresh()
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
QoL.OnStep(refreshSoon)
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
	local GF = UI.GuideFrame
	local F = GF and GF.frame
	if F and F.HookScript then
		F:HookScript("OnShow", refreshSoon)
		F:HookScript("OnHide", hide)
	end
	refreshSoon()
end)
