-- Exercise Phase 3: CombatAlerts (procs, execute, low-mana, combat enter/leave),
-- CooldownTracker (DurationObject CDs/charges, range/mana curves),
-- CooldownManagerSkin (weak-table in-place Blizzard viewer skin), and ClassResources (Combo, Shift Mana, 5SR, Mana Cost).
-- Run with luajit Tests/combat_alerts_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

do
	local origCreateFrame = CreateFrame
	CreateFrame = function(...)
		local f = origCreateFrame(...)
		local origFS = f.CreateFontString
		f.CreateFontString = function(self, ...)
			local fs = origFS(self, ...)
			local origSetText = fs.SetText
			fs.GetFont = function(s)
				if s._font then return unpack(s._font) end
				return nil
			end
			fs.SetFont = function(s, p, sz, fl)
				if p then s._font = { p, sz, fl }; s._fontSet = true end
				return true
			end
			fs.SetFontObject = function(s, obj)
				if obj then s._font = { "Fonts\\FRIZQT__.TTF", 12, "" }; s._fontSet = true end
			end
			fs.SetText = function(s, txt)
				if txt ~= nil and txt ~= "" then
					assert(s._fontSet, "FontString:SetText() called before SetFont()")
				end
				return origSetText(s, txt)
			end
			return fs
		end
		return f
	end
end

local function loadPack(name, namespace)
	local function loadManifest(path)
		local file = assert(io.open(path, "rb"))
		local content = file:read("*a")
		file:close()
		local directory = path:match("^(.*/)")
		local entries = {}
		if path:sub(-4) == ".toc" then
			for list in content:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for variable in list:gmatch("[%w_]+") do mock.saved[variable] = true end
			end
			for line in content:gmatch("[^\r\n]+") do
				if not line:match("^%s*#") then
					local entry = line:match("^%s*(%S.-)%s*$")
					if entry then entries[#entries + 1] = entry end
				end
			end
		else
			for tag, entry in content:gmatch('<(%a+) file="([^"]+)"') do
				if tag == "Script" or tag == "Include" then entries[#entries + 1] = entry end
			end
		end
		for _, entry in ipairs(entries) do
			local child = directory .. entry:gsub("\\", "/")
			if child:sub(-4) == ".lua" then
				assert(loadfile(child))(name, namespace)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end

-- Secret & Curve mocks
local secretFalse = {}
local secretTrue = {}
local secretMana = {}
_G.issecretvalue = function(v) return v == secretFalse or v == secretTrue or v == secretMana end
_G.canaccessvalue = function(v) return not _G.issecretvalue(v) end

_G.Enum = {
	LuaCurveType = { Step = 0, Linear = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	PowerType = { Mana = 0, Rage = 1, Focus = 2, Energy = 3, ComboPoints = 4 },
}

_G.CreateColor = function(r, g, b, a)
	return { r = r, g = g, b = b, a = a or 1, GetRGB = function(self) return self.r, self.g, self.b end }
end

_G.C_CurveUtil = {
	CreateCurve = function()
		local c = { _points = {} }
		function c:SetType(t) self._type = t end
		function c:AddPoint(x, y) self._points[#self._points + 1] = { x, y } end
		return c
	end,
	CreateColorCurve = function()
		local c = { _points = {} }
		function c:SetType(t) self._type = t end
		function c:AddPoint(x, col) self._points[#self._points + 1] = { x, col } end
		return c
	end,
	EvaluateColorValueFromBoolean = function(b, tVal, fVal)
		if b == secretTrue or b == true then return tVal end
		return fVal
	end,
}

local targetHealthCurveVal = 1
local playerManaCurveVal = 1
local targetAttackable = true
_G.UnitHealthPercent = function(u, _, curve)
	if u == "target" and curve then return targetHealthCurveVal end
	return 100
end
_G.UnitPowerPercent = function(u, _, _, curve)
	if u == "player" and curve then return playerManaCurveVal end
	return 100
end
_G.UnitCanAttack = function(_, u) return u == "target" and targetAttackable or false end
_G.UnitExists = function(u) return u == "player" or u == "target" end

local spellInRangeState = {}
local spellUsableState = {}
local spellCosts = {}
local cdObjects = {}
local cdSetCalls = {}
local displayCounts = {}

_G.C_Spell = {
	GetSpellTexture = function(id) return 134400 + (tonumber(id) or 0) end,
	GetSpellCooldownDuration = function(id)
		if not cdObjects[id] then
			cdObjects[id] = { id = id, GetRemainingDuration = function() return 4.5 end }
		end
		return cdObjects[id]
	end,
	GetSpellChargeDuration = function() return nil end,
	GetSpellDisplayCount = function(id) return displayCounts[id] or "" end,
	IsSpellInRange = function(id, u)
		if u == "target" and spellInRangeState[id] ~= nil then return spellInRangeState[id] end
		return true
	end,
	IsSpellUsable = function(id)
		local st = spellUsableState[id]
		if st then return st[1], st[2] end
		return true, false
	end,
	GetSpellPowerCost = function(id) return spellCosts[id] or {} end,
}

-- Capture SetCooldownFromDurationObject on Cooldown frames
local origCreateFrame = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
	local f = origCreateFrame(kind, name, parent, template)
	if kind == "Cooldown" then
		f.SetCooldownFromDurationObject = function(self, durObj, clear)
			cdSetCalls[#cdSetCalls + 1] = { frame = self, durObj = durObj, clear = clear }
		end
	end
	return f
end

local function findMover(ns, key)
	if not (ns.Movers and ns.Movers.pending) then return nil end
	for _, spec in ipairs(ns.Movers.pending) do
		if spec.key == key then return spec end
	end
end

-- Mock Blizzard CooldownViewer frames + Class/Power/Time state for T3.2
local fakeNow = 1000.0
_G.GetTime = function() return fakeNow end

local playerClassVal = "PALADIN"
_G.UnitClass = function() return playerClassVal, playerClassVal end
local playerPwType, playerMana, playerManaMax, playerCombo = 0, secretMana, 2400, 0
_G.UnitPowerType = function() return playerPwType end
_G.UnitPower = function(_, pt)
	if pt == 4 then return playerCombo end
	if pt == 0 then return playerMana end
	return 100
end
_G.UnitPowerMax = function(_, pt)
	if pt == 4 then return 5 end
	if pt == 0 then return playerManaMax end
	return 100
end

local playerCast = nil
_G.UnitCastingInfo = function(u)
	if u == "player" and playerCast then return unpack(playerCast) end
end

local cdmCVarEnabled = true
_G.C_CooldownViewer = {}
local origGetCVarBool = _G.GetCVarBool
_G.GetCVarBool = function(name)
	if name == "cooldownViewerEnabled" then return cdmCVarEnabled end
	return origGetCVarBool(name)
end

local function makeViewer(name, isBar)
	local v = origCreateFrame("Frame", name, UIParent)
	local items = {}
	local item = origCreateFrame("Frame", nil, v)
	if isBar then
		item.Bar = origCreateFrame("StatusBar", nil, item)
		item.Bar.BarBG = item.Bar:CreateTexture(nil, "BACKGROUND")
		item.Bar.Pip = item.Bar:CreateTexture(nil, "OVERLAY")
		item.Bar.Name = item.Bar:CreateFontString(nil, "OVERLAY")
		item.Bar.Duration = item.Bar:CreateFontString(nil, "OVERLAY")
		item.Icon = origCreateFrame("Frame", nil, item)
		item.Icon.Icon = item.Icon:CreateTexture(nil, "ARTWORK")
	else
		item.Icon = item:CreateTexture(nil, "ARTWORK")
		item.Applications = origCreateFrame("Frame", nil, item)
		item.Applications.Applications = item.Applications:CreateFontString(nil, "OVERLAY")
	end
	items[1] = item
	v.itemFramePool = {
		EnumerateActive = function()
			local i = 0
			return function()
				i = i + 1
				return items[i]
			end
		end,
	}
	v.RefreshLayout = function() end
	v.RefreshData = function() end
	_G[name] = v
	return v, item
end

local essViewer, essItem = makeViewer("EssentialCooldownViewer", false)
local utilViewer, utilItem = makeViewer("UtilityCooldownViewer", false)
local buffIconViewer, buffIconItem = makeViewer("BuffIconCooldownViewer", false)
local buffBarViewer, buffBarItem = makeViewer("BuffBarCooldownViewer", true)

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

-- T3.1: CombatAlerts + CooldownTracker
local CA = assert(ns.CombatAlerts, "ns.CombatAlerts required")
local CT = assert(ns.CooldownTracker, "ns.CooldownTracker required")

-- 1. Opt-in defaults
assert(ns.Get("combat.alertsEnabled") == false, "combat.alertsEnabled defaults to false")
assert(ns.Get("combat.cooldownsEnabled") == false, "combat.cooldownsEnabled defaults to false")
assert(ns.Get("combat.cdmSkinEnabled") == false, "combat.cdmSkinEnabled defaults to false")
assert(ns.Get("combat.resourcesEnabled") == false, "combat.resourcesEnabled defaults to false")

-- 2. CombatAlerts: Proc overlay glow, Execute, Low-Mana, Combat state banner
ns.Set("combat.alertsEnabled", true)
mock:RunTimers(2)

local alertsFrame = assert(CA._frame(), "AzerothRouteCombatAlerts created")
assert(alertsFrame:IsShown(), "CombatAlerts shown when enabled")

mock:Fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 17941)
local procSlots = CA._procSlots()
local activeProc = nil
for _, s in ipairs(procSlots) do
	if s:IsShown() and s._spellID == 17941 then activeProc = s break end
end
assert(activeProc ~= nil, "Proc slot shown on SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
assert(ns.CombatCore.Glow.IsShown(activeProc), "0-CPU Glow active on proc slot")

mock:Fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 17941)
assert(not activeProc:IsShown() and not ns.CombatCore.Glow.IsShown(activeProc),
	"Proc slot and Glow hidden on SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")

-- Execute alert via UnitHealthPercent curve
targetHealthCurveVal = 1
mock:Fire("UNIT_HEALTH", "target")
assert(CA._executeHolder():GetAlpha() == 1, "Execute holder alpha=1 when curve evaluates 1")
targetHealthCurveVal = 0
mock:Fire("UNIT_HEALTH", "target")
assert(CA._executeHolder():GetAlpha() == 0, "Execute holder alpha=0 when curve evaluates 0")

-- Low-Mana alert via UnitPowerPercent curve
playerManaCurveVal = 1
mock:Fire("UNIT_POWER_UPDATE", "player")
assert(CA._lowManaHolder():GetAlpha() == 1, "Low-Mana holder alpha=1 when curve evaluates 1")
playerManaCurveVal = 0
mock:Fire("UNIT_POWER_UPDATE", "player")
assert(CA._lowManaHolder():GetAlpha() == 0, "Low-Mana holder alpha=0 when curve evaluates 0")

-- Combat enter/leave banner
mock:Fire("PLAYER_REGEN_DISABLED")
assert(CA._banner():IsShown() == true, "Combat banner shown on PLAYER_REGEN_DISABLED")
mock:RunTimers(2)
assert(CA._banner():IsShown() == false, "Combat banner auto-hides after timer")

assert(findMover(ns, "combat_alerts") ~= nil, "combat_alerts mover registered")

-- 3. CooldownTracker: 9-class presets, DurationObject, DisplayCount, Range Tint, Custom CDs
for _, cls in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
	local p = assert(CT.GetClassPreset(cls), "cooldown preset required for " .. cls)
	assert(type(p) == "table" and #p >= 4, cls .. " preset must have at least 4 cooldowns")
end

displayCounts[642] = "2"
spellInRangeState[853] = secretFalse
ns.Set("combat.cooldownsEnabled", true)
mock:RunTimers(2)

local cdFrame = assert(CT._frame(), "AzerothRouteCooldowns created")
assert(cdFrame:IsShown(), "CooldownTracker shown when enabled")
local btns = CT._buttons()
assert(#btns >= 5, "CooldownTracker builds preset buttons for player class")
assert(#cdSetCalls >= 5, "CooldownTracker feeds DurationObject via SetCooldownFromDurationObject")

local found642, found853 = nil, nil
for _, b in ipairs(btns) do
	if b._spellID == 642 then found642 = b end
	if b._spellID == 853 then found853 = b end
end
assert(found642 and found642._arCount:GetText() == "2", "DisplayCount rendered on cooldown button")
local vcR, vcG, vcB = found853._arIcon:GetVertexColor()
-- Note: on secretFalse without SetVertexColorFromBoolean mock on texture, ensure secret route works when hooked
local vcSecretCalls = 0
found853._arIcon.SetVertexColorFromBoolean = function() vcSecretCalls = vcSecretCalls + 1 end
mock:Fire("PLAYER_TARGET_CHANGED")
assert(vcSecretCalls >= 1, "Out-of-range secret boolean routes through SetVertexColorFromBoolean")

CT.AddCustomCooldown(20271)
local foundCustom = false
for _, b in ipairs(CT._buttons()) do
	if b:IsShown() and b._spellID == 20271 then foundCustom = true end
end
assert(foundCustom, "AddCustomCooldown adds spell 20271 button")
CT.RemoveCustomCooldown(20271)
local stillCustom = false
for _, b in ipairs(CT._buttons()) do
	if b:IsShown() and b._spellID == 20271 then stillCustom = true end
end
assert(not stillCustom, "RemoveCustomCooldown hides/removes spell 20271")

assert(findMover(ns, "combat_cooldowns") ~= nil, "combat_cooldowns mover registered")

ns.Set("combat.alertsEnabled", false)
ns.Set("combat.cooldownsEnabled", false)
mock:RunTimers(1)

print("combat_alerts_check (T3.1): CombatAlerts and CooldownTracker passed")

-- T3.2: CooldownManagerSkin + ClassResources (Combo, Druid Shift Mana, 5SR, Mana Cost Preview) + 10 locales + mirrors
do
	local CMS = assert(ns.CooldownManagerSkin, "ns.CooldownManagerSkin required")
	local CR = assert(ns.ClassResources, "ns.ClassResources required")

	-- 1. CooldownManagerSkin: weak-table in-place skinning with ZERO fields written to Blizzard frames
	local function countKeys(t)
		local n = 0
		for _ in pairs(t) do n = n + 1 end
		return n
	end
	local essBefore = countKeys(essItem)
	local barBefore = countKeys(buffBarItem)

	ns.Set("combat.cdmSkinEnabled", true)
	mock:RunTimers(2)

	assert(countKeys(essItem) == essBefore, "CooldownManagerSkin must NEVER write fields to EssentialCooldownViewer item")
	assert(countKeys(buffBarItem) == barBefore, "CooldownManagerSkin must NEVER write fields to BuffBarCooldownViewer item")
	assert(CMS._pieces(essItem) ~= nil and CMS._pieces(essItem).border ~= nil, "EssentialCooldownViewer item skinned in weak table")
	assert(CMS._pieces(buffBarItem) ~= nil and CMS._pieces(buffBarItem).barBorder ~= nil, "BuffBarCooldownViewer item skinned in weak table")

	-- Gamepad / CVar off stands aside cleanly
	cdmCVarEnabled = false
	assert(CMS.IsActive() == false, "CooldownManagerSkin stands aside when cooldownViewerEnabled CVar is false")
	cdmCVarEnabled = true
	ns.Set("combat.cdmSkinEnabled", false)

	-- 2. ClassResources: Combo Points, Druid Shift Mana, 5-Second Rule (no secret mana read!), Mana Cost Preview
	playerClassVal = "DRUID"
	playerPwType = 3 -- Energy (Cat Form)
	playerMana = secretMana
	playerCombo = 3
	ns.Set("combat.resourcesEnabled", true)
	mock:RunTimers(2)

	local crFrame = assert(CR._frame(), "AzerothRouteClassResources created")
	assert(crFrame:IsShown(), "ClassResources shown when enabled")
	local pips = CR._comboPips()
	assert(#pips == 5 and pips[1]:IsShown(), "5 segmented Combo Point pips shown for Druid")
	local shiftBar = assert(CR._shiftManaBar(), "ShiftManaBar created")
	assert(shiftBar:IsShown() == true, "ShiftManaBar shown in Druid Cat Form (powerType ~= 0)")

	playerPwType = 0 -- Caster Form
	mock:Fire("UNIT_DISPLAYPOWER", "player")
	assert(shiftBar:IsShown() == false, "ShiftManaBar hidden in Caster Form (powerType == 0)")

	-- 5-Second Rule: zero-cost spell does NOT trigger 5SR
	spellCosts[100] = { { type = 0, cost = 0 } }
	mock:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 100)
	local _, _, fsrActive0 = CR.GetFSRState()
	assert(fsrActive0 == false, "Zero-mana spell must NOT trigger 5-Second Rule")

	-- Mana-cost spell triggers 5.0s 5SR and detaches OnUpdate once expired
	spellCosts[19750] = { { type = 0, cost = 140 } }
	mock:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 19750)
	local fsrDur, fsrExp, fsrActive = CR.GetFSRState()
	local fsrBar = CR._fsrBar()
	assert(fsrActive == true and fsrDur == 5 and fsrExp == 1005.0, "Mana spell starts 5-Second Rule (5.0s)")
	assert(fsrBar:IsShown() == true and type(fsrBar:GetScript("OnUpdate")) == "function", "5SR bar shown with active driver")

	fakeNow = 1005.1
	fsrBar:GetScript("OnUpdate")(fsrBar, 0.1)
	local _, _, fsrActiveAfter = CR.GetFSRState()
	assert(fsrActiveAfter == false and not fsrBar:IsShown() and fsrBar:GetScript("OnUpdate") == nil,
		"5SR bar hides and detaches OnUpdate immediately after 5s")

	-- Mana Cost Preview on UNIT_SPELLCAST_START -> hides on STOP
	playerCast = { "Flash of Light", "Flash of Light", 135907, 1000000, 1001500, false, nil, false, 19750 }
	mock:Fire("UNIT_SPELLCAST_START", "player")
	local costBar = assert(CR._manaCostBar(), "ManaCostBar created")
	assert(costBar:IsShown() == true, "ManaCostBar shown on mana-cost cast start")
	playerCast = nil
	mock:Fire("UNIT_SPELLCAST_STOP", "player")
	assert(costBar:IsShown() == false, "ManaCostBar hidden on cast stop")

	assert(findMover(ns, "combat_resources") ~= nil, "combat_resources mover registered")
	ns.Set("combat.resourcesEnabled", false)

	-- 3. 10-locale completeness for Phase 3 keys
	local COMBAT_KEYS = {
		"Combat alerts", "Cooldown tracker", "Class resources",
		"Cooldown Manager skin", "In combat", "Out of combat",
	}
	local origGetLocale = GetLocale
	for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local Lloc = setmetatable({}, { __index = function(_, k) return k end })
		GetLocale = function() return loc end
		assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = Lloc })
		for _, key in ipairs(COMBAT_KEYS) do
			assert(rawget(Lloc, key) ~= nil, string.format("Locale %s missing Phase 3 key '%s'", loc, key))
		end
	end
	GetLocale = origGetLocale

	-- 4. Mirror parity
	local function readAll(path)
		local f = assert(io.open(path, "rb"))
		local s = f:read("*a")
		f:close()
		return s
	end
	for _, pair in ipairs({
		{ "addon/AzerothRoute/UI/CombatAlerts.lua", "tools/fork/files/UI/CombatAlerts.lua" },
		{ "addon/AzerothRoute/UI/CooldownTracker.lua", "tools/fork/files/UI/CooldownTracker.lua" },
		{ "addon/AzerothRoute/UI/CooldownManagerSkin.lua", "tools/fork/files/UI/CooldownManagerSkin.lua" },
		{ "addon/AzerothRoute/UI/ClassResources.lua", "tools/fork/files/UI/ClassResources.lua" },
		{ "addon/AzerothRoute/Core/Identity.lua", "tools/fork/files/Core/Identity.lua" },
	}) do
		assert(readAll(pair[1]) == readAll(pair[2]), pair[1] .. " must match " .. pair[2] .. " byte-for-byte")
	end
end

print("combat_alerts_check (T3.1 + T3.2): full Phase 3 suite passed")
