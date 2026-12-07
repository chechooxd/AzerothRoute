-- AzerothRoute opt-in Classic+ Class Resources: Combo Points (secret-safe),
-- Druid Shift Mana, 5-Second Rule (no secret mana reads), and Mana Cost Preview (GPL-3.0-only).
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local CC = ns.CombatCore

local CR = {}
ns.ClassResources = CR

local PREFIX = "combat."
local FSR_DURATION = 5.0
local MANA_TYPE = 0
local COMBO_TYPE = 4

local floor, max, min = math.floor, math.max, math.min
local readable = (CC and CC.Readable) or (Compat and Compat.Readable) or function(v) return v end

local rootFrame, shiftManaBar, manaCostBar, fsrBar
local comboPips = {}
local fsrExpires = nil
local fsrRunning = false
local pendingRefresh = false
local previewing = false

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

-- Classic is the game's own UI (Theme.NativeUI): the module stands down, its toggles kept.
local function nativeUI()
	return ns.Theme and ns.Theme.NativeUI and ns.Theme.NativeUI() or false
end

local function isEnabled()
	return not nativeUI() and ns.Get and ns.Get(PREFIX .. "resourcesEnabled") and true or false
end

local function getSetting(k, def)
	local v = ns.Get and ns.Get(PREFIX .. k)
	if v == nil then return def end
	return v
end

local function playerClass()
	if UnitClass then
		local _, cls = UnitClass("player")
		cls = readable(cls)
		if type(cls) == "string" then return cls end
	end
	return "WARRIOR"
end

local function posFor()
	local saved = ns.Get and ns.Get(PREFIX .. "pos.resources")
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	return "CENTER", "CENTER", 0, -182
end

local function applyPos()
	if not rootFrame or inCombat() then return end
	local p, rp, x, y = posFor()
	rootFrame:ClearAllPoints()
	rootFrame:SetPoint(p, UIParent, rp, x, y)
end

local function spellManaCost(spellID)
	local rid = readable(spellID)
	if type(rid) ~= "number" then return 0 end
	local cs = rawget(_G, "C_Spell")
	if not (cs and type(cs.GetSpellPowerCost) == "function") then return 0 end
	local ok, costs = pcall(cs.GetSpellPowerCost, rid)
	if not ok or type(costs) ~= "table" then return 0 end
	for _, c in ipairs(costs) do
		local cType = readable(c.type)
		local cVal = readable(c.cost)
		if cType == MANA_TYPE and type(cVal) == "number" and cVal > 0 then
			return cVal
		end
	end
	return 0
end

local function stopFSR()
	fsrRunning = false
	if fsrBar then
		fsrBar:SetScript("OnUpdate", nil)
		fsrBar:Hide()
	end
end

local function onFSRUpdate()
	local now = GetTime and GetTime() or 0
	if not (isEnabled() and getSetting("resourcesShowFSR", true) and fsrExpires and fsrExpires > now) then
		fsrExpires = nil
		stopFSR()
		return false
	end
	local rem = fsrExpires - now
	if fsrBar then
		if CC and CC.SetBarMinMax then
			CC.SetBarMinMax(fsrBar, 0, FSR_DURATION)
			CC.SetBarValue(fsrBar, rem, false)
		else
			fsrBar:SetMinMaxValues(0, FSR_DURATION)
			fsrBar:SetValue(rem)
		end
	end
	return true
end
local safeFSRUpdate = (ns.Safe and ns.Safe(onFSRUpdate)) or onFSRUpdate

local function showFSR()
	if not (fsrBar and onFSRUpdate()) then return end
	fsrBar:Show()
	if not fsrRunning then
		fsrRunning = true
		fsrBar:SetScript("OnUpdate", safeFSRUpdate)
	end
end

local function startFSR()
	if not (isEnabled() and getSetting("resourcesShowFSR", true) and fsrBar) then return end
	local now = GetTime and GetTime() or 0
	fsrExpires = now + FSR_DURATION
	if not previewing then showFSR() end
end

function CR.GetFSRState()
	local now = GetTime and GetTime() or 0
	if fsrExpires and fsrExpires > now then
		return FSR_DURATION, fsrExpires, true
	end
	return 0, 0, false
end

local function repaint()
	if not (rootFrame and CC and CC.Border) then return end
	local ar, ag, ab = 0.85, 0.72, 0.35
	if CC.Accent then ar, ag, ab = CC.Accent() end
	for _, pip in ipairs(comboPips) do CC.Border(pip, ar, ag, ab, 0.80, 1) end
	CC.Border(shiftManaBar, ar, ag, ab, 0.80, 1)
	CC.Border(fsrBar, ar, ag, ab, 0.75, 1)
end

local function ensureUI()
	if rootFrame then return rootFrame end
	local w = 216
	local white = (CC and CC.Media and CC.Media("white")) or "Interface\\Buttons\\WHITE8x8"
	rootFrame = CreateFrame("Frame", "AzerothRouteClassResources", UIParent)
	rootFrame:SetSize(w, 34)
	rootFrame:Hide()

	-- 5 Segmented Combo Point pips (secret-safe bounds i-1..i)
	local pipW = floor((w - 16) / 5)
	for i = 1, 5 do
		local pip = CreateFrame("StatusBar", nil, rootFrame)
		pip:SetSize(pipW, 8)
		pip:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", (i - 1) * (pipW + 4), 0)
		pip:SetStatusBarTexture(white)
		pip:SetStatusBarColor(0.95, 0.78, 0.20, 1)
		pip:SetMinMaxValues(i - 1, i)
		pip:SetValue(0)
		local bg = pip:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.06, 0.06, 0.08, 0.90)
		pip:Hide()
		comboPips[i] = pip
	end

	-- Druid Shift Mana Bar + Clipped Mana Cost Preview
	shiftManaBar = CreateFrame("StatusBar", nil, rootFrame)
	shiftManaBar:SetSize(w, 10)
	shiftManaBar:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 0, -12)
	shiftManaBar:SetStatusBarTexture(white)
	shiftManaBar:SetStatusBarColor(0.16, 0.44, 0.88, 1)
	local smBg = shiftManaBar:CreateTexture(nil, "BACKGROUND")
	smBg:SetAllPoints()
	smBg:SetColorTexture(0.04, 0.06, 0.12, 0.90)
	shiftManaBar:Hide()

	manaCostBar = CreateFrame("StatusBar", nil, rootFrame)
	manaCostBar:SetSize(w, 10)
	manaCostBar:SetPoint("TOPLEFT", rootFrame, "TOPLEFT", 0, -12)
	manaCostBar:SetFrameLevel((shiftManaBar:GetFrameLevel() or 1) + 2)
	manaCostBar:SetStatusBarTexture(white)
	manaCostBar:SetStatusBarColor(0.65, 0.85, 1.0, 0.55)
	if manaCostBar.SetReverseFill then manaCostBar:SetReverseFill(true) end
	manaCostBar:Hide()

	-- 5-Second Rule Bar (zero-idle OnUpdate)
	fsrBar = CreateFrame("StatusBar", nil, rootFrame)
	fsrBar:SetSize(w, 6)
	fsrBar:SetPoint("BOTTOMLEFT", rootFrame, "BOTTOMLEFT", 0, 0)
	fsrBar:SetStatusBarTexture(white)
	fsrBar:SetStatusBarColor(0.35, 0.72, 0.98, 0.95)
	local fsrBg = fsrBar:CreateTexture(nil, "BACKGROUND")
	fsrBg:SetAllPoints()
	fsrBg:SetColorTexture(0.04, 0.05, 0.08, 0.85)
	fsrBar:Hide()

	repaint()
	return rootFrame
end

local function updateCombo()
	if not rootFrame or previewing then return end
	local cls = playerClass()
	local maxPts = UnitPowerMax and readable(UnitPowerMax("player", COMBO_TYPE))
	local show = isEnabled() and getSetting("resourcesShowCombo", true)
		and (cls == "ROGUE" or cls == "DRUID" or (type(maxPts) == "number" and maxPts > 0))
	if not show then
		for _, pip in ipairs(comboPips) do pip:Hide() end
		return
	end
	local pts = UnitPower and UnitPower("player", COMBO_TYPE)
	if pts == nil and GetComboPoints then pts = GetComboPoints("player", "target") end
	for i, pip in ipairs(comboPips) do
		pip:Show()
		if pts ~= nil then
			if CC and CC.SetBarValue then
				CC.SetBarValue(pip, pts, true)
			else
				pcall(pip.SetValue, pip, pts)
			end
		end
	end
end

local function updateShiftMana()
	if not shiftManaBar or previewing then return end
	local cls = playerClass()
	local pwType = UnitPowerType and readable(UnitPowerType("player"))
	local show = isEnabled() and getSetting("resourcesShowShiftMana", true)
		and cls == "DRUID" and type(pwType) == "number" and pwType ~= MANA_TYPE
	if not show then
		shiftManaBar:Hide()
		return
	end
	local mana = UnitPower and UnitPower("player", MANA_TYPE)
	local manaMax = UnitPowerMax and UnitPowerMax("player", MANA_TYPE)
	if mana ~= nil and manaMax ~= nil then
		if CC and CC.SetBarMinMax then
			CC.SetBarMinMax(shiftManaBar, 0, manaMax)
			CC.SetBarValue(shiftManaBar, mana, true)
		else
			pcall(shiftManaBar.SetMinMaxValues, shiftManaBar, 0, manaMax)
			pcall(shiftManaBar.SetValue, shiftManaBar, mana)
		end
	end
	shiftManaBar:Show()
end

local function updateManaCostPreview(isStart)
	if not manaCostBar or previewing then return end
	if not (isEnabled() and getSetting("resourcesShowManaCost", true) and isStart and UnitCastingInfo) then
		manaCostBar:Hide()
		return
	end
	local name, _, _, _, _, _, _, _, spellID = UnitCastingInfo("player")
	if name == nil then
		manaCostBar:Hide()
		return
	end
	local cost = spellManaCost(spellID)
	local manaMax = UnitPowerMax and UnitPowerMax("player", MANA_TYPE)
	if cost > 0 and manaMax ~= nil then
		if CC and CC.SetBarMinMax then
			CC.SetBarMinMax(manaCostBar, 0, manaMax)
			CC.SetBarValue(manaCostBar, cost, false)
		else
			pcall(manaCostBar.SetMinMaxValues, manaCostBar, 0, manaMax)
			pcall(manaCostBar.SetValue, manaCostBar, cost)
		end
		manaCostBar:Show()
	else
		manaCostBar:Hide()
	end
end

local function drawPreview()
	local showCombo = getSetting("resourcesShowCombo", true)
	for _, pip in ipairs(comboPips) do
		pip:SetValue(3)
		pip:SetShown(showCombo)
	end
	shiftManaBar:SetMinMaxValues(0, 100)
	shiftManaBar:SetValue(76)
	shiftManaBar:SetShown(getSetting("resourcesShowShiftMana", true))
	manaCostBar:SetMinMaxValues(0, 100)
	manaCostBar:SetValue(24)
	manaCostBar:SetShown(getSetting("resourcesShowManaCost", true))
	stopFSR()
	fsrBar:SetMinMaxValues(0, FSR_DURATION)
	fsrBar:SetValue(FSR_DURATION * 0.6)
	fsrBar:SetShown(getSetting("resourcesShowFSR", true))
end

local function refreshAll()
	local locked = inCombat()
	pendingRefresh = locked
	local on = isEnabled()
	if on and not rootFrame and not locked then ensureUI() end
	if not rootFrame then return end
	if not locked then
		local scale = max(0.5, min(2, tonumber(ns.Get and ns.Get("unitFrames.scale")) or 1))
		rootFrame:SetScale(scale)
		applyPos()
	end
	rootFrame:SetShown(on)
	if on and previewing then
		drawPreview()
		return
	end
	if not on then previewing = false end
	updateCombo()
	updateShiftMana()
	if not on then
		stopFSR()
		if manaCostBar then manaCostBar:Hide() end
	end
end

local moversRegistered = false

function CR.IsPreview()
	return previewing
end

function CR.SetPreview(on)
	if not on then
		local wasPreviewing = previewing
		previewing = false
		refreshAll()
		if wasPreviewing then
			updateManaCostPreview(true)
			showFSR()
		end
		return true
	end
	if inCombat() or not isEnabled() then return false end
	previewing = true
	refreshAll()
	return true
end

local function registerMover()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	ns.Movers.Register({
		key = "combat_resources",
		label = L["Class resources"],
		frame = ensureUI,
		size = function() return 216, 34 end,
		get = posFor,
		set = function(p, rp, x, y)
			if ns.Set then ns.Set(PREFIX .. "pos.resources", { p, rp, x, y }) end
			applyPos()
		end,
		reset = function()
			if ns.Set then ns.Set(PREFIX .. "pos.resources", nil) end
			applyPos()
		end,
		enabled = isEnabled,
		keys = { PREFIX .. "pos.resources" },
		settings = "combat.resourcesEnabled",
	})
end

local function onEvent(event, unit, _, spellID)
	if event == "PLAYER_ENTERING_WORLD" then
		registerMover()
		refreshAll()
	elseif event == "PLAYER_REGEN_DISABLED" and previewing then
		CR.SetPreview(false)
	elseif event == "PLAYER_REGEN_ENABLED" and pendingRefresh then
		refreshAll()
	elseif unit == "player" and (event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER") then
		updateCombo()
		updateShiftMana()
	elseif unit == "player" and event == "UNIT_DISPLAYPOWER" then
		updateCombo()
		updateShiftMana()
	elseif unit == "player" and event == "UNIT_SPELLCAST_SUCCEEDED" then
		if spellManaCost(spellID) > 0 then startFSR() end
	elseif unit == "player" and (event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED") then
		updateManaCostPreview(true)
	elseif unit == "player" and (event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED") then
		updateManaCostPreview(false)
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
		"UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
		"UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED",
		"UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	}) do
		ns.RegisterEvent(ev, onEvent)
	end
end

if Theme and Theme.OnChanged then Theme.OnChanged(repaint) end
if ns.On then
	ns.On("NATIVE_UI_CHANGED", refreshAll)
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "combat" or path:match("^combat%.")
			or path == "unitFrames" or path == "unitFrames.scale") then
			refreshAll()
		end
	end)
	ns.On("MOVERS_UNLOCKED", function() CR.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() CR.SetPreview(false) end)
end
registerMover()

CR._frame = function() return rootFrame end
CR._comboPips = function() return comboPips end
CR._shiftManaBar = function() return shiftManaBar end
CR._manaCostBar = function() return manaCostBar end
CR._fsrBar = function() return fsrBar end
CR._refreshAll = refreshAll
