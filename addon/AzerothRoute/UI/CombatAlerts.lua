-- AzerothRoute opt-in Combat Alerts: Procs (SPELL_ACTIVATION_OVERLAY_GLOW_*),
-- Execute (<20% HP curve), Low-Mana curve, and Combat Enter/Leave banner (GPL-3.0-only).
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local CC = ns.CombatCore

local CA = {}
ns.CombatAlerts = CA

local PREFIX = "combat."
local floor, max, min = math.floor, math.max, math.min
local readable = (CC and CC.Readable) or (Compat and Compat.Readable) or function(v) return v end

CA.DEFAULT_POS = {
	alerts = { "CENTER", "CENTER", 0, 165 },
	cooldowns = { "CENTER", "CENTER", 0, -135 },
	resources = { "CENTER", "CENTER", 0, -182 },
}

ns.RegisterDefaults("combat", {
	alertsEnabled = false,
	alertsProcs = true,
	alertsExecute = true,
	alertsLowMana = true,
	alertsCombatState = true,
	alertsIconSize = 40,
	cooldownsEnabled = false,
	cooldownIconSize = 34,
	customCooldowns = {},
	cdmSkinEnabled = false,
	resourcesEnabled = false,
	resourcesShowCombo = true,
	resourcesShowShiftMana = true,
	resourcesShowFSR = true,
	resourcesShowManaCost = true,
	pos = {
		alerts = false,
		cooldowns = false,
		resources = false,
	},
})

local rootFrame, executeHolder, lowManaHolder, bannerFrame
local procSlots = {}
local activeProcs = {}
local executeCurve, lowManaCurve
local bannerTimer

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function isEnabled()
	return ns.Get and ns.Get(PREFIX .. "alertsEnabled") and true or false
end

local function getSetting(k, def)
	local v = ns.Get and ns.Get(PREFIX .. k)
	if v == nil then return def end
	return v
end

local function posFor(id)
	local saved = ns.Get and ns.Get(PREFIX .. "pos." .. id)
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	local def = CA.DEFAULT_POS[id] or CA.DEFAULT_POS.alerts
	return def[1], def[2], def[3], def[4]
end

local function applyPos()
	if not rootFrame or inCombat() then return end
	local p, rp, x, y = posFor("alerts")
	rootFrame:ClearAllPoints()
	rootFrame:SetPoint(p, UIParent, rp, x, y)
end

local function spellTexture(spellID)
	local cs = rawget(_G, "C_Spell")
	if cs and type(cs.GetSpellTexture) == "function" then
		local ok, tex = pcall(cs.GetSpellTexture, spellID)
		if ok and tex ~= nil then return tex end
	end
	return 134400
end

local function iconSize()
	return max(24, min(64, floor(tonumber(getSetting("alertsIconSize", 40)) or 40)))
end

local function ensureUI()
	if rootFrame then return rootFrame end
	local sz = iconSize()

	rootFrame = CreateFrame("Frame", "AzerothRouteCombatAlerts", UIParent)
	rootFrame:SetSize(sz * 4 + 24, sz + 26)
	rootFrame:Hide()

	executeHolder = CreateFrame("Frame", nil, rootFrame)
	executeHolder:SetSize(sz, sz)
	executeHolder:SetPoint("LEFT", rootFrame, "LEFT", 0, 0)
	executeHolder:SetAlpha(0)
	local exBg = executeHolder:CreateTexture(nil, "BACKGROUND")
	exBg:SetAllPoints()
	exBg:SetColorTexture(0.12, 0.03, 0.03, 0.90)
	local exIcon = executeHolder:CreateTexture(nil, "ARTWORK")
	exIcon:SetPoint("TOPLEFT", 1, -1)
	exIcon:SetPoint("BOTTOMRIGHT", -1, 1)
	exIcon:SetTexture("Interface\\Icons\\INV_Sword_48")
	exIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local exText = executeHolder:CreateFontString(nil, "OVERLAY")
	exText:SetPoint("BOTTOM", executeHolder, "BOTTOM", 0, 2)
	exText:SetText("EXE")
	if CC and CC.Border then CC.Border(executeHolder, 0.95, 0.25, 0.20, 0.95, 1) end
	if CC and CC.ApplyFont then CC.ApplyFont(exText, "small", 0.78, "OUTLINE") end

	lowManaHolder = CreateFrame("Frame", nil, rootFrame)
	lowManaHolder:SetSize(sz, sz)
	lowManaHolder:SetPoint("RIGHT", rootFrame, "RIGHT", 0, 0)
	lowManaHolder:SetAlpha(0)
	local lmBg = lowManaHolder:CreateTexture(nil, "BACKGROUND")
	lmBg:SetAllPoints()
	lmBg:SetColorTexture(0.03, 0.06, 0.16, 0.90)
	local lmIcon = lowManaHolder:CreateTexture(nil, "ARTWORK")
	lmIcon:SetPoint("TOPLEFT", 1, -1)
	lmIcon:SetPoint("BOTTOMRIGHT", -1, 1)
	lmIcon:SetTexture("Interface\\Icons\\INV_Potion_76")
	lmIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local lmText = lowManaHolder:CreateFontString(nil, "OVERLAY")
	lmText:SetPoint("BOTTOM", lowManaHolder, "BOTTOM", 0, 2)
	lmText:SetText("MANA")
	if CC and CC.Border then CC.Border(lowManaHolder, 0.28, 0.58, 1.0, 0.95, 1) end
	if CC and CC.ApplyFont then CC.ApplyFont(lmText, "small", 0.72, "OUTLINE") end

	bannerFrame = CreateFrame("Frame", nil, rootFrame)
	bannerFrame:SetSize(160, 20)
	bannerFrame:SetPoint("BOTTOM", rootFrame, "TOP", 0, 4)
	bannerFrame:Hide()
	local banText = bannerFrame:CreateFontString(nil, "OVERLAY")
	banText:SetPoint("CENTER", bannerFrame, "CENTER", 0, 0)
	bannerFrame._text = banText
	if CC and CC.ApplyFont then CC.ApplyFont(banText, "label", 0.95, "OUTLINE") end

	return rootFrame
end

local function layoutProcs()
	if not rootFrame then return end
	local sz = iconSize()
	local gap = 6
	local list = {}
	for spellID in pairs(activeProcs) do
		list[#list + 1] = spellID
	end
	table.sort(list)

	for i, spellID in ipairs(list) do
		local slot = procSlots[i]
		if not slot then
			slot = CreateFrame("Frame", nil, rootFrame)
			local bg = slot:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(0.06, 0.06, 0.08, 0.92)
			local icon = slot:CreateTexture(nil, "ARTWORK")
			icon:SetPoint("TOPLEFT", 1, -1)
			icon:SetPoint("BOTTOMRIGHT", -1, 1)
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			slot._icon = icon
			procSlots[i] = slot
		end
		slot:SetSize(sz, sz)
		local totalW = #list * sz + (#list - 1) * gap
		slot:ClearAllPoints()
		slot:SetPoint("LEFT", rootFrame, "CENTER", -totalW / 2 + (i - 1) * (sz + gap), 0)
		slot._spellID = spellID
		slot._icon:SetTexture(spellTexture(spellID))
		if CC and CC.Border then CC.Border(slot, 1.0, 0.80, 0.25, 0.95, 1) end
		slot:Show()
		if CC and CC.Glow then CC.Glow.Show(slot, { color = { 1, 0.82, 0.28, 0.85 } }) end
	end

	for i = #list + 1, #procSlots do
		local slot = procSlots[i]
		if CC and CC.Glow then CC.Glow.Hide(slot) end
		slot._spellID = nil
		slot:Hide()
	end
end

local function isNumericOrSecret(v)
	return v ~= nil and (type(v) == "number" or (CC and CC.IsSecret and CC.IsSecret(v)))
end

local function updateExecute()
	if not executeHolder then return end
	if not (isEnabled() and getSetting("alertsExecute", true)) then
		executeHolder:SetAlpha(0)
		return
	end
	local exists = UnitExists and readable(UnitExists("target"))
	local canAtk = UnitCanAttack and readable(UnitCanAttack("player", "target"))
	if exists == false or canAtk ~= true then
		executeHolder:SetAlpha(0)
		return
	end
	if not executeCurve and CC and CC.CreateStepCurve then
		executeCurve = CC.CreateStepCurve({ { 0, 1 }, { 0.20, 0 } })
	end
	local uhp = rawget(_G, "UnitHealthPercent")
	if executeCurve and type(uhp) == "function" then
		local ok, val = pcall(uhp, "target", true, executeCurve)
		if ok and isNumericOrSecret(val) then
			executeHolder:SetAlpha(val)
			return
		end
	end
	executeHolder:SetAlpha(0)
end

local function updateLowMana()
	if not lowManaHolder then return end
	if not (isEnabled() and getSetting("alertsLowMana", true)) then
		lowManaHolder:SetAlpha(0)
		return
	end
	local pwType = UnitPowerType and readable(UnitPowerType("player"))
	if type(pwType) == "number" and pwType ~= 0 then
		lowManaHolder:SetAlpha(0)
		return
	end
	if not lowManaCurve and CC and CC.CreateLinearCurve then
		lowManaCurve = CC.CreateLinearCurve({ { 0.20, 1 }, { 0.22, 0 } })
	end
	local upp = rawget(_G, "UnitPowerPercent")
	if lowManaCurve and type(upp) == "function" then
		local ok, val = pcall(upp, "player", 0, false, lowManaCurve)
		if ok and isNumericOrSecret(val) then
			lowManaHolder:SetAlpha(val)
			return
		end
	end
	lowManaHolder:SetAlpha(0)
end

local function showCombatBanner(entering)
	if not (bannerFrame and isEnabled() and getSetting("alertsCombatState", true)) then return end
	if bannerTimer and bannerTimer.Cancel then bannerTimer:Cancel() end
	bannerFrame._text:SetText(entering and L["In combat"] or L["Out of combat"])
	if entering then
		bannerFrame._text:SetTextColor(1.0, 0.35, 0.25, 1)
	else
		bannerFrame._text:SetTextColor(0.45, 0.90, 0.55, 1)
	end
	bannerFrame:Show()
	local hideFn = function()
		bannerTimer = nil
		if bannerFrame then bannerFrame:Hide() end
	end
	if ns.NewTimer then
		bannerTimer = ns.NewTimer(1.5, hideFn)
	elseif C_Timer and C_Timer.NewTimer then
		bannerTimer = C_Timer.NewTimer(1.5, hideFn)
	end
end

local function refreshAll()
	local on = isEnabled()
	if on and not rootFrame then ensureUI() end
	if not rootFrame then return end
	local scale = max(0.5, min(2, tonumber(ns.Get and ns.Get("unitFrames.scale")) or 1))
	if not inCombat() then
		rootFrame:SetScale(scale)
		applyPos()
	end
	rootFrame:SetShown(on)
	if on then
		layoutProcs()
		updateExecute()
		updateLowMana()
	else
		activeProcs = {}
		layoutProcs()
		executeHolder:SetAlpha(0)
		lowManaHolder:SetAlpha(0)
		bannerFrame:Hide()
	end
end

local moversRegistered = false
local previewing = false

function CA.IsPreview()
	return previewing
end

function CA.SetPreview(on)
	if inCombat() then return false end
	if not on then
		previewing = false
		refreshAll()
		return true
	end
	if not isEnabled() then return false end
	previewing = true
	ensureUI()
	if not rootFrame then return false end
	local scale = max(0.5, min(2, tonumber(ns.Get and ns.Get("unitFrames.scale")) or 1))
	rootFrame:SetScale(scale)
	applyPos()
	rootFrame:Show()
	local sz = iconSize()
	local slot = procSlots[1]
	if not slot then
		slot = CreateFrame("Frame", nil, rootFrame)
		local bg = slot:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.06, 0.06, 0.08, 0.92)
		local icon = slot:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", -1, 1)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		slot._icon = icon
		procSlots[1] = slot
	end
	slot:SetSize(sz, sz)
	slot:ClearAllPoints()
	slot:SetPoint("CENTER", rootFrame, "CENTER", 0, 0)
	slot._icon:SetTexture("Interface\\Icons\\Spell_Holy_AvengingWrath")
	if CC and CC.Border then CC.Border(slot, 1.0, 0.80, 0.25, 0.95, 1) end
	slot:Show()
	if executeHolder then executeHolder:SetAlpha(getSetting("alertsExecute", true) and 1 or 0) end
	if lowManaHolder then lowManaHolder:SetAlpha(getSetting("alertsLowMana", true) and 1 or 0) end
	return true
end

local function registerMover()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	ns.Movers.Register({
		key = "combat_alerts",
		label = L["Combat alerts"],
		frame = ensureUI,
		size = function()
			local sz = iconSize()
			return sz * 4 + 24, sz + 26
		end,
		get = function() return posFor("alerts") end,
		set = function(p, rp, x, y)
			if ns.Set then ns.Set(PREFIX .. "pos.alerts", { p, rp, x, y }) end
			applyPos()
		end,
		reset = function()
			if ns.Set then ns.Set(PREFIX .. "pos.alerts", nil) end
			applyPos()
		end,
		enabled = isEnabled,
		keys = { PREFIX .. "pos.alerts" },
		settings = "combat.alertsEnabled",
	})
end

local function onEvent(event, arg1)
	if event == "PLAYER_ENTERING_WORLD" then
		registerMover()
		refreshAll()
	elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
		local id = readable(arg1)
		if isEnabled() and getSetting("alertsProcs", true) and type(id) == "number" then
			activeProcs[id] = true
			layoutProcs()
		end
	elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
		local id = readable(arg1)
		if type(id) == "number" and activeProcs[id] then
			activeProcs[id] = nil
			layoutProcs()
		end
	elseif event == "PLAYER_TARGET_CHANGED" or (event == "UNIT_HEALTH" and arg1 == "target") then
		updateExecute()
	elseif (event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_DISPLAYPOWER") and arg1 == "player" then
		updateLowMana()
	elseif event == "PLAYER_REGEN_DISABLED" then
		showCombatBanner(true)
	elseif event == "PLAYER_REGEN_ENABLED" then
		showCombatBanner(false)
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD",
		"SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
		"PLAYER_TARGET_CHANGED", "UNIT_HEALTH",
		"UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_DISPLAYPOWER",
		"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	}) do
		ns.RegisterEvent(ev, onEvent)
	end
end

if Theme and Theme.OnChanged then
	Theme.OnChanged(function()
		if isEnabled() then refreshAll() end
	end)
end
if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "combat" or path:match("^combat%.")) then
			refreshAll()
		end
	end)
	ns.On("MOVERS_UNLOCKED", function() CA.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() CA.SetPreview(false) end)
end
registerMover()

CA._frame = function() return rootFrame end
CA._procSlots = function() return procSlots end
CA._executeHolder = function() return executeHolder end
CA._lowManaHolder = function() return lowManaHolder end
CA._banner = function() return bannerFrame end
CA._refreshAll = refreshAll
