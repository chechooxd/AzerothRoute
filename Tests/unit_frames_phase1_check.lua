-- Exercise Phase 1 Unit Frames v2: CustomAuraContainerTemplate, Kick-Ready & secret notInterruptible,
-- combat indicators, fadeHolders & Range Fade, Threat, Damage Trail, Low-HP curve, Boss & Raid frames.
-- Run with luajit Tests/unit_frames_phase1_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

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

-- Mock Forever 16001 CustomAuraContainerTemplate & Secrets / Curves / Spells
local secretBoolTrue = {}
local secretBoolFalse = {}
local secretVal = {}
_G.issecretvalue = function(v)
	return v == secretBoolTrue or v == secretBoolFalse or v == secretVal
end
_G.canaccessvalue = function(v)
	return not _G.issecretvalue(v)
end

_G.Enum = {
	LuaCurveType = { Step = 0, Linear = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	AuraContainerSortMethod = { ExpirationOnly = 1 },
	AuraContainerSortDirection = { Normal = 0 },
	CustomAuraButtonDispelTypeTextureStyle = { Border = 1, PreserveAsset = 2 },
}

_G.CustomAuraContainerGroupDefaultOptions = {
	maxFrameCount = 16,
	sortMethod = 1,
	sortDirection = 0,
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
		if b == secretBoolTrue or b == true then return tVal end
		return fVal
	end,
}

local auraContainers = {}
local origCreateFrame = _G.CreateFrame
local inCombat = false
local combatRaidMutations = {}
local function checkRaidMutation(frame, operation)
	if inCombat and frame._protectedRaid then
		combatRaidMutations[#combatRaidMutations + 1] = operation
	end
end
_G.CreateFrame = function(kind, name, parent, template)
	local f = origCreateFrame(kind, name, parent, template)
	f._template = template
	if (name and (name:match("^AzerothRouteUF_BossCast") or name:match("^AzerothRouteRaid") or name:match("^AzerothRouteUF_Raid")))
		or (parent and parent:GetName() == "AzerothRouteRaidPreview") then
		function f:SetSize(w, h) self._w, self._h = w, h end
		function f:SetWidth(w) self._w = w end
		function f:GetWidth() return self._w or 0 end
		function f:GetHeight() return self._h or 0 end
		function f:SetScale(s) self._s = s end
		function f:GetScale() return self._s or 1 end
		function f:GetEffectiveScale() return self:GetScale() end
		function f:ClearAllPoints() self._points = {} end
		function f:SetPoint(...) self._points[#self._points + 1] = { ... } end
	end
	if name and (name == "AzerothRouteRaidHolder" or name:match("^AzerothRouteRaidGroup") or name:match("^AzerothRouteUF_Raid")) then
		f._protectedRaid = true
		for _, method in ipairs({ "ClearAllPoints", "SetPoint", "SetSize", "SetScale", "SetParent", "SetAttribute", "Show", "Hide", "SetShown" }) do
			local original = f[method]
			f[method] = function(self, ...)
				checkRaidMutation(self, method)
				return original(self, ...)
			end
		end
	end
	if template and template:find("CustomAuraContainerTemplate", 1, true) then
		f._unit = nil
		f._groups = {}
		f._slots = {}
		f.SetUnit = function(self, u) self._unit = u end
		f.SetFlowLayoutAxis = function(self, axis) self._axis = axis end
		f.SetFlowLayoutSpacing = function(self, x, y) self._spacing = { x, y } end
		f.AddAuraGroup = function(self, key, filter, opts)
			self._groups[key] = { filter = filter, opts = opts, enabled = true, max = opts and opts.maxFrameCount or 16 }
			if opts and opts.initializeFrame then
				local btn = origCreateFrame("Button", nil, self)
				opts.initializeFrame(btn)
			end
		end
		f.SetAuraGroupFilterString = function(self, key, filter)
			if self._groups[key] then self._groups[key].filter = filter end
		end
		f.SetAuraGroupMaxFrameCount = function(self, key, n)
			if self._groups[key] then self._groups[key].max = n end
		end
		f.SetAuraGroupSortMethod = function(self, key, m, d)
			if self._groups[key] then self._groups[key].sort = { m, d } end
		end
		f.SetAuraGroupLayout = function(self, key, layout)
			if self._groups[key] then self._groups[key].layout = layout end
		end
		f.SetAuraGroupEnabled = function(self, key, en)
			if self._groups[key] then self._groups[key].enabled = en and true or false end
		end
		f.AddAuraSlot = function(self, key, filter, opts)
			self._slots[key] = { filter = filter, opts = opts, enabled = true }
			if opts and opts.initializeFrame then
				local btn = origCreateFrame("Button", nil, self)
				opts.initializeFrame(btn)
			end
		end
		f.SetAuraSlotEnabled = function(self, key, en)
			if self._slots[key] then self._slots[key].enabled = en and true or false end
		end
		auraContainers[#auraContainers + 1] = f
	end
	return f
end

local origDoesExist = _G.C_AddOns.DoesAddOnExist
local origIsLoaded = _G.C_AddOns.IsAddOnLoaded
_G.C_AddOns.DoesAddOnExist = function(name)
	if name == "Blizzard_AuraContainer" then return true end
	return origDoesExist(name)
end
_G.C_AddOns.IsAddOnLoaded = function(name)
	if name == "Blizzard_AuraContainer" then return true end
	return origIsLoaded(name)
end

-- Mock Blizzard unit frames (modern TargetFrame with TargetFrameContainer)
local function makeBlizzFrame(name)
	local f = origCreateFrame("Frame", name, UIParent)
	_G[name] = f
	return f
end
local blizzPlayer = makeBlizzFrame("PlayerFrame")
local blizzTarget = makeBlizzFrame("TargetFrame")
blizzTarget.TargetFrameContainer = origCreateFrame("Frame", nil, blizzTarget)
blizzTarget.TargetFrameContent = origCreateFrame("Frame", nil, blizzTarget)
local blizzFocus = makeBlizzFrame("FocusFrame")
blizzFocus.TargetFrameContainer = origCreateFrame("Frame", nil, blizzFocus)
blizzFocus.TargetFrameContent = origCreateFrame("Frame", nil, blizzFocus)
makeBlizzFrame("PetFrame")
makeBlizzFrame("TargetFrameToT")
makeBlizzFrame("PartyFrame")
makeBlizzFrame("CompactPartyFrame")
makeBlizzFrame("PlayerCastingBarFrame")
makeBlizzFrame("BossTargetFrameContainer")
for i = 1, 5 do makeBlizzFrame("Boss" .. i .. "TargetFrame") end
local blizzRaidContainer = makeBlizzFrame("CompactRaidFrameContainer")
makeBlizzFrame("CompactRaidFrameManager")
local blizzRaidFrames = {}
for i = 1, 5 do
	local rf = origCreateFrame("Frame", "CompactRaidFrame" .. i, blizzRaidContainer)
	_G["CompactRaidFrame" .. i] = rf
	rf:RegisterEvent("UNIT_HEALTH")
	rf.onUpdateFrame = origCreateFrame("Frame", nil, rf)
	rf.onUpdateFrame:SetScript("OnUpdate", function() end)
	blizzRaidFrames[i] = rf
end
local inRaid = false
_G.IsInRaid = function() return inRaid end

_G.InCombatLockdown = function() return inCombat end
local watched = {}
_G.RegisterUnitWatch = function(f)
	checkRaidMutation(f, "RegisterUnitWatch")
	watched[f] = true
	if f._protectedRaid then f:SetShown(UnitExists(f:GetAttribute("unit"))) else f:Show() end
end
_G.UnregisterUnitWatch = function(f)
	checkRaidMutation(f, "UnregisterUnitWatch")
	watched[f] = nil
end

local unitState = {
	player = { exists = true, isPlayer = true, name = "Garrus", class = "PALADIN", level = 60, hp = 3500, hpMax = 4000, pw = 2000, pwMax = 2400, pwType = 0, attackable = false, friend = true },
	target = { exists = true, isPlayer = false, name = "Onyxia", class = "WARRIOR", level = -1, hp = 8000, hpMax = 10000, pw = 100, pwMax = 100, pwType = 1, attackable = true, friend = false, reaction = 2 },
	focus = { exists = true, isPlayer = true, name = "Jaina", class = "MAGE", level = 60, hp = 2200, hpMax = 2500, pw = 3000, pwMax = 3000, pwType = 0, attackable = false, friend = true, reaction = 5 },
	pet = { exists = true, isPlayer = false, name = "Wolf", level = 60, hp = 900, hpMax = 1000, pw = 80, pwMax = 100, pwType = 2, attackable = false, friend = true, reaction = 5 },
	party1 = { exists = true, isPlayer = true, name = "Thrall", class = "SHAMAN", level = 60, hp = 2800, hpMax = 3500, pw = 2100, pwMax = 2800, pwType = 0, attackable = false, friend = true },
}
_G.UnitExists = function(u) return unitState[u] and unitState[u].exists or false end
_G.UnitIsPlayer = function(u) return unitState[u] and unitState[u].isPlayer or false end
_G.UnitName = function(u) return unitState[u] and unitState[u].name end
_G.UnitClass = function(u) local c = unitState[u] and unitState[u].class return c, c end
_G.UnitLevel = function(u) return unitState[u] and unitState[u].level or 0 end
_G.UnitHealth = function(u) return unitState[u] and unitState[u].hp or 0 end
_G.UnitHealthMax = function(u) return unitState[u] and unitState[u].hpMax or 100 end
_G.UnitPower = function(u) return unitState[u] and unitState[u].pw or 0 end
_G.UnitPowerMax = function(u) return unitState[u] and unitState[u].pwMax or 100 end
_G.UnitPowerType = function(u) return unitState[u] and unitState[u].pwType or 0 end
_G.UnitCanAttack = function(_, u) return unitState[u] and unitState[u].attackable or false end
_G.UnitIsFriend = function(_, u) return unitState[u] and unitState[u].friend or false end
_G.UnitReaction = function(u) return unitState[u] and unitState[u].reaction end
_G.UnitIsConnected = function() return true end

local knownSpells = { [2139] = true } -- Counterspell
local kickCooldown = { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false }
_G.IsSpellKnown = function(id) return knownSpells[id] == true end
_G.C_Spell = {
	GetSpellCooldown = function(id)
		if id == 2139 then return kickCooldown end
		return { startTime = 0, duration = 0, isEnabled = true, isOnGCD = false }
	end,
	IsSpellUsable = function() return true, false end,
}

local targetCast = nil
_G.UnitCastingInfo = function(u)
	if u == "target" and targetCast then return unpack(targetCast) end
end
_G.UnitChannelInfo = function() return nil end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

local CC = assert(ns.CombatCore, "CombatCore required")
local UF = assert(ns.UnitFrames, "UnitFrames required")

-- T1.1: 1. Native AuraContainer support detected & replaces setNativeHost
assert(CC.HasAuraContainerSupport() == true, "HasAuraContainerSupport must detect mocked CustomAuraContainerTemplate")

ns.Set("unitFrames.mainEnabled", true)
ns.Set("unitFrames.partyEnabled", true)
ns.Set("unitFrames.targetAuras", true)
ns.Set("unitFrames.targetCastBarEnabled", true)
ns.Set("unitFrames.onlyMyDebuffs", true)
mock:RunTimers(2)

local tf = assert(UF._frames.target, "target frame created")
local tcb = assert(UF._targetCastEntry(), "target castbar created")
assert(UF._nativeHosted.target ~= true, "setNativeHost must NOT activate when CustomAuraContainerTemplate is supported")
assert(blizzTarget:GetParent() == AzerothRouteUnitFrameHider, "Blizzard TargetFrame hidden cleanly in hider")
assert(tf.nativeAuraContainer ~= nil, "target frame precreates native CustomAuraContainerTemplate")
assert(tcb.enabled == true, "custom target castbar remains enabled (uf_target_castbar mover works)")

-- Check enemy aura lanes: purgeable buffs + other buffs + onlyMyDebuffs ("HARMFUL|PLAYER")
local enemyGroups = tf.nativeAuraContainer._groups
local foundPurge, foundMyDebuffs = false, false
for _, g in pairs(enemyGroups) do
	if g.enabled and g.filter == "HELPFUL|RAID_PLAYER_DISPELLABLE" then foundPurge = true end
	if g.enabled and g.filter == "HARMFUL|PLAYER" then foundMyDebuffs = true end
end
assert(foundPurge, "enemy target aura container configures purgeable lead lane")
assert(foundMyDebuffs, "enemy target aura container respects onlyMyDebuffs = HARMFUL|PLAYER")

-- Switch target to friendly -> buffs + all HARMFUL debuffs + DispelHighlight active
unitState.target.attackable = false
unitState.target.friend = true
unitState.target.reaction = 5
mock:Fire("PLAYER_TARGET_CHANGED")
local foundFriendlyHarmful = false
for _, g in pairs(tf.nativeAuraContainer._groups) do
	if g.enabled and g.filter == "HARMFUL" then foundFriendlyHarmful = true end
end
assert(foundFriendlyHarmful, "friendly target switches debuff lane to HARMFUL")
assert(tf.dispelHighlight ~= nil and tf.dispelHighlight.container ~= nil, "friendly target has DispelHighlight slot")

-- T1.1: 2. Castbar Kick-Ready green color + secret notInterruptible SetVertexColorFromBoolean
unitState.target.attackable = true
unitState.target.friend = false
unitState.target.reaction = 2
mock:Fire("PLAYER_TARGET_CHANGED")

local barTex = origCreateFrame("Texture", nil, tcb.view.Bar)
tcb.view.Bar.GetStatusBarTexture = function() return barTex end
local vcBoolCalls = 0
barTex.SetVertexColorFromBoolean = function(_, b, cT, cF)
	vcBoolCalls = vcBoolCalls + 1
end

-- Kick ready + interruptible cast -> green KICK color
assert(UF.IsKickReady() == true, "Kick must be ready when Counterspell has 0 cooldown")
targetCast = { "Shadow Bolt", "Shadow Bolt", 136197, 1000000, 1002000, false, nil, false }
local sbColor = nil
tcb.view.Bar.SetStatusBarColor = function(_, r, g, b) sbColor = { r, g, b } end
mock:Fire("UNIT_SPELLCAST_START", "target")
assert(sbColor and sbColor[2] > sbColor[1] and sbColor[2] > sbColor[3], "enemy interruptible cast tints green when Kick is ready")

-- Kick on cooldown -> returns to normal cast color
kickCooldown = { startTime = 1000, duration = 24, isEnabled = true, isOnGCD = false }
mock:Fire("SPELL_UPDATE_COOLDOWN")
mock:Fire("UNIT_SPELLCAST_START", "target")
assert(sbColor and sbColor[1] > sbColor[3], "castbar reverts from Kick green when interrupt is on cooldown")

-- Secret notInterruptible routes through CC.SetVertexColorFromBool -> Texture:SetVertexColorFromBoolean
targetCast = { "Bellowing Roar", "Bellowing Roar", 136197, 1000000, 1002000, false, nil, secretBoolTrue }
mock:Fire("UNIT_SPELLCAST_START", "target")
assert(vcBoolCalls >= 1, "secret notInterruptible routes through SetVertexColorFromBoolean")

print("unit_frames_phase1_check (T1.1): native AuraContainer, mover fix, DispelHighlight, Kick-Ready, and secret notInterruptible passed")

-- T1.2: Holder Frames for OverAbsorbGlow, fadeHolders, Range Fade, Indicators, Damage Trail, Low-HP Curve
do
	local pf = assert(UF._frames.player)
	local p1 = assert(UF._frames.party1)
	local tf = assert(UF._frames.target)

	-- 1. OverAbsorbGlow & OverHealAbsorbGlow are holder Frames (Forever 16001 Texture SetAlphaFromBoolean fix)
	assert(pf.view.OverAbsorbGlow:IsObjectType("Frame"), "OverAbsorbGlow must be a holder Frame, not raw Texture")
	assert(pf.view.OverHealAbsorbGlow:IsObjectType("Frame"), "OverHealAbsorbGlow must be a holder Frame, not raw Texture")

	-- 2. fadeHolder full-screen wrapper
	assert(pf.fadeHolder ~= nil and pf.fadeHolder:GetParent() == UIParent, "player has full-screen fadeHolder on UIParent")
	assert(pf.frame:GetParent() == pf.fadeHolder, "player frame parented inside fadeHolder")

	-- 3. Range Fade with secret UnitInRange on party1 and C_Spell.IsSpellInRange on target
	local origUnitInRange = _G.UnitInRange
	local partyInRange, partyChecked = secretBoolFalse, secretBoolTrue
	_G.UnitInRange = function(u)
		if u == "party1" then return partyInRange, partyChecked end
		return true, true
	end
	p1.frame.SetAlphaFromBoolean = function(self, b, tA, fA)
		self:SetAlpha((b == secretBoolTrue or b == true) and tA or fA)
	end
	mock:Fire("UNIT_IN_RANGE_UPDATE", "party1")
	assert(math.abs(p1.frame:GetAlpha() - 0.42) < 0.01, "party1 fades to 0.42 when secret UnitInRange is false")
	partyInRange = secretBoolTrue
	mock:Fire("UNIT_IN_RANGE_UPDATE", "party1")
	assert(math.abs(p1.frame:GetAlpha() - 1.0) < 0.01, "party1 restores alpha 1.0 when secret UnitInRange is true")
	_G.UnitInRange = origUnitInRange

	local origIsSpellInRange = _G.C_Spell.IsSpellInRange
	local spellInRangeVal = secretBoolFalse
	knownSpells[116] = true -- Frostbolt
	_G.C_Spell.IsSpellInRange = function(_, u)
		if u == "target" then return spellInRangeVal end
		return true
	end
	tf.frame.SetAlphaFromBoolean = function(self, b, tA, fA)
		self:SetAlpha((b == secretBoolTrue or b == true) and tA or fA)
	end
	UF._updateRange(tf)
	assert(math.abs(tf.frame:GetAlpha() - 0.45) < 0.01, "target fades to 0.45 when secret C_Spell.IsSpellInRange is false")
	_G.C_Spell.IsSpellInRange = origIsSpellInRange

	-- 4. PvpHolder secret SetAlphaFromBoolean, Role, ReadyCheck, CenterStatus, Threat
	local origUnitIsPVP, origFaction = _G.UnitIsPVP, _G.UnitFactionGroup
	_G.UnitIsPVP = function(u) return u == "player" and secretBoolTrue or false end
	_G.UnitFactionGroup = function() return "Horde", "Horde" end
	local pvpBoolCalls = 0
	pf.view.PvpHolder.SetAlphaFromBoolean = function(self, b, tA, fA)
		pvpBoolCalls = pvpBoolCalls + 1
		self:SetAlpha((b == secretBoolTrue or b == true) and tA or fA)
	end
	mock:Fire("UNIT_FACTION", "player")
	assert(pvpBoolCalls >= 1 and pf.view.PvpHolder:GetAlpha() == 1, "PvpHolder routes secret UnitIsPVP via SetAlphaFromBoolean")
	_G.UnitIsPVP, _G.UnitFactionGroup = origUnitIsPVP, origFaction

	local origRole = _G.UnitGroupRolesAssigned
	_G.UnitGroupRolesAssigned = function(u) return u == "party1" and "HEALER" or "NONE" end
	mock:Fire("PLAYER_ROLES_ASSIGNED")
	assert(p1.view.RoleIcon:IsShown() == true, "party1 RoleIcon shows for HEALER")
	_G.UnitGroupRolesAssigned = origRole

	local origRC = _G.GetReadyCheckStatus
	_G.GetReadyCheckStatus = function(u) return u == "party1" and "ready" or nil end
	mock:Fire("READY_CHECK")
	assert(p1.view.ReadyCheckIcon:IsShown() == true, "party1 ReadyCheckIcon shows on READY_CHECK")
	_G.GetReadyCheckStatus = origRC

	local origRes = _G.UnitHasIncomingResurrection
	_G.UnitHasIncomingResurrection = function(u) return u == "party1" end
	mock:Fire("INCOMING_RESURRECT_CHANGED", "party1")
	assert(p1.view.CenterStatusIcon:IsShown() == true, "party1 CenterStatusIcon shows for incoming resurrection")
	_G.UnitHasIncomingResurrection = origRes

	local origThreatSit, origThreatDet = _G.UnitThreatSituation, _G.UnitDetailedThreatSituation
	_G.UnitThreatSituation = function(_, u) return u == "target" and 3 or 0 end
	_G.UnitDetailedThreatSituation = function(_, u) return true, 3, 125, 125, 5000 end
	mock:Fire("UNIT_THREAT_SITUATION_UPDATE", "target")
	assert(tf.view.ThreatBorder:IsShown() == true, "ThreatBorder shows when threat >= 2")
	assert(tf.view.ThreatText:IsShown() == true and tf.view.ThreatText:GetText() == "125%", "ThreatText formats threat %")
	_G.UnitThreatSituation, _G.UnitDetailedThreatSituation = origThreatSit, origThreatDet

	-- 5. Damage Trail activates on HP drop and detaches OnUpdate once finished
	assert(pf.view.DamageTrailBar ~= nil, "DamageTrailBar exists on unit view")
	unitState.player.hp = 3500
	mock:Fire("UNIT_HEALTH", "player")
	unitState.player.hp = 2000
	mock:Fire("UNIT_HEALTH", "player")
	assert(pf.view.DamageTrailBar:IsShown() == true, "DamageTrailBar shows on HP drop")
	local trailDriver = UF._trailDriver()
	assert(trailDriver and type(trailDriver:GetScript("OnUpdate")) == "function", "trail driver active while trailing")
	local onUp = trailDriver:GetScript("OnUpdate")
	for _ = 1, 30 do
		if not trailDriver:GetScript("OnUpdate") then break end
		onUp(trailDriver, 0.1)
	end
	assert(trailDriver:GetScript("OnUpdate") == nil, "trail driver detaches OnUpdate once trail completes")

	-- 6. Low-HP curve tint (opt-in)
	local origUHP = _G.UnitHealthPercent
	_G.UnitHealthPercent = function(u, _, curve)
		if u == "player" and curve then return _G.CreateColor(0.90, 0.18, 0.18, 1) end
		return 20
	end
	local hpBarCol = nil
	local origHBSetCol = pf.view.HealthBar.SetStatusBarColor
	pf.view.HealthBar.SetStatusBarColor = function(self, r, g, b, a)
		hpBarCol = { r, g, b, a }
		return origHBSetCol(self, r, g, b, a)
	end
	ns.Set("unitFrames.lowHealthTint", true)
	mock:RunTimers(2)
	mock:Fire("UNIT_HEALTH", "player")
	assert(hpBarCol and math.abs(hpBarCol[1] - 0.90) < 0.01 and math.abs(hpBarCol[2] - 0.18) < 0.01,
		"lowHealthTint evaluates UnitHealthPercent color curve")
	pf.view.HealthBar.SetStatusBarColor = origHBSetCol
	_G.UnitHealthPercent = origUHP
	ns.Set("unitFrames.lowHealthTint", false)
	mock:RunTimers(2)
end

print("unit_frames_phase1_check (T1.1 + T1.2): indicators, fadeHolders, range fade, threat, trail, low-HP curve passed")

-- T1.3: UnitFrameTile, BossFrames (boss1..5), RaidFrames (raid1..40), 10 locales, mirrors
do
	local Tile = assert(ns.UnitFrameTile, "ns.UnitFrameTile required")
	local BF = assert(ns.BossFrames, "ns.BossFrames required")
	local RF = assert(ns.RaidFrames, "ns.RaidFrames required")
	local failures = {}
	local function checkPolish(rule, fn)
		local ok, err = pcall(fn)
		if not ok then failures[#failures + 1] = rule .. ": " .. err end
	end

	-- 1. Opt-in defaults leave Blizzard Boss & Raid frames untouched
	assert(Boss1TargetFrame:GetParent() == UIParent, "Boss1TargetFrame untouched when bossEnabled=false")
	assert(blizzRaidContainer:GetParent() == UIParent, "CompactRaidFrameContainer untouched when raidEnabled=false")
	assert(CompactRaidFrame1:IsEventRegistered("UNIT_HEALTH"), "CompactRaidFrame1 keeps events while raidEnabled=false")

	-- 2. BossFrames (boss1..5)
	unitState.boss1 = { exists = true, isPlayer = false, name = "Vaelastrasz", class = "WARRIOR", level = -1, hp = 6000, hpMax = 10000, pw = 50, pwMax = 100, pwType = 1, attackable = true, friend = false, reaction = 2 }
	BossTargetFrameContainer:Show()
	Boss1TargetFrame:Show()
	Boss2TargetFrame:Hide()
	Boss1TargetFrame:RegisterEvent("UNIT_HEALTH")
	ns.Set("unitFrames.bossEnabled", true)
	mock:RunTimers(2)

	assert(Boss1TargetFrame:GetParent() == AzerothRouteUnitFrameHider, "Boss1TargetFrame hidden when bossEnabled=true")
	assert(BossTargetFrameContainer:GetParent() == AzerothRouteUnitFrameHider, "BossTargetFrameContainer hidden")
	assert(not AzerothRouteUnitFrameHider:IsShown(), "parked native boss frames cannot draw while the replacement is on")
	local b1 = assert(BF._tiles()[1], "Boss1 tile created")
	assert(b1.unit == "boss1" and _G.ClickCastFrames[b1.frame] == true, "Boss1 registered in ClickCastFrames")
	assert(b1.view.HealthText:GetText() == "60%", "Boss1 displays initial health %")

	unitState.boss1.hp = 4500
	mock:Fire("UNIT_HEALTH", "boss1")
	mock:RunTimers(1)
	if b1._dirtyFlush then b1._dirtyFlush() end
	assert(b1.view.HealthText:GetText() == "45%", "Boss1 updates on UNIT_HEALTH")

	local function findMover(key)
		if not (ns.Movers and ns.Movers.pending) then return nil end
		for _, spec in ipairs(ns.Movers.pending) do
			if spec.key == key then return spec end
		end
	end

	-- Mover uf_boss registered
	assert(findMover("uf_boss") ~= nil, "uf_boss mover registered")

	checkPolish("hover", function()
		local tooltip, anchor = GameTooltip, GameTooltip_SetDefaultAnchor
		local actualUnit, owner, tooltipShown
		GameTooltip = {
			SetUnit = function(_, unit) actualUnit, tooltipShown = unit, true end,
			Hide = function() tooltipShown = false end,
		}
		GameTooltip_SetDefaultAnchor = function(_, frame) owner = frame end
		local ok, err = pcall(function()
			for _, entry in ipairs({ UF._frames.player, b1 }) do
				local f = entry.frame
				local highlight = assert(entry.view.HoverHighlight, entry.unit .. " needs a hover highlight")
				assert(not highlight:IsShown(), "hover starts hidden")
				f:GetScript("OnEnter")(f)
				assert(highlight:IsShown(), "hover highlight follows mouse entry")
				assert(owner == f and actualUnit == entry.unit and tooltipShown, "unit tooltip is preserved")
				f:GetScript("OnLeave")(f)
				assert(not highlight:IsShown() and not tooltipShown, "hover and tooltip clear on leave")
				f:GetScript("OnEnter")(f)
				f:GetScript("OnHide")(f)
				assert(not highlight:IsShown(), "hidden unit cannot retain hover")
			end
		end)
		GameTooltip, GameTooltip_SetDefaultAnchor = tooltip, anchor
		assert(ok, err)
	end)

	checkPolish("boss cast bar width", function()
		local cast = AzerothRouteUF_BossCast1
		local style = ns.Get("unitFrames.style")
		ns.Set("unitFrames.style", "addon")
		local compact = cast:GetWidth()
		inCombat = true
		ns.Set("unitFrames.style", "flare")
		local locked = cast:GetWidth()
		inCombat = false
		mock:Fire("PLAYER_REGEN_ENABLED")
		local wide = cast:GetWidth()
		ns.Set("unitFrames.style", style)
		assert(compact == ns.UnitFrameSkin.SizeFor("boss", "addon").w, "existing cast bar resizes to compact style")
		assert(locked == compact, "protected layout remains stable in combat")
		assert(wide == ns.UnitFrameSkin.SizeFor("boss", "flare").w, "deferred layout resizes to the new style")
	end)

	-- Combat deferral on disable
	inCombat = true
	ns.Set("unitFrames.bossEnabled", false)
	mock:RunTimers(2)
	assert(Boss1TargetFrame:GetParent() == AzerothRouteUnitFrameHider, "Boss disable deferred in combat")
	inCombat = false
	mock:Fire("PLAYER_REGEN_ENABLED")
	assert(Boss1TargetFrame:GetParent() == UIParent, "Boss frames restored after PLAYER_REGEN_ENABLED")
	checkPolish("restore native boss frames", function()
		assert(BossTargetFrameContainer:GetParent() == UIParent and BossTargetFrameContainer:IsShown(), "restore the visible boss container")
		assert(Boss1TargetFrame:IsShown() and not Boss2TargetFrame:IsShown(), "keep Blizzard's shown and hidden boss slots")
		assert(Boss1TargetFrame:IsEventRegistered("UNIT_HEALTH"), "native boss health events survive replacement")
	end)

	-- 3. RaidFrames (raid1..40) with reversible parking of native frames
	local keyCountsBefore = {}
	for i = 1, 5 do
		local cnt = 0
		for _ in pairs(blizzRaidFrames[i]) do cnt = cnt + 1 end
		keyCountsBefore[i] = cnt
	end

	inRaid = true
	unitState.raid1 = { exists = true, isPlayer = true, name = "Thrall", class = "SHAMAN", level = 60, hp = 3000, hpMax = 4000, pw = 1000, pwMax = 2000, pwType = 0, attackable = false, friend = true }
	blizzRaidContainer:Show()
	CompactRaidFrameManager:Show()
	local nativeRaidUpdate = blizzRaidFrames[1].onUpdateFrame:GetScript("OnUpdate")
	ns.Set("unitFrames.raidEnabled", true)
	mock:RunTimers(2)

	assert(blizzRaidContainer:GetParent() == AzerothRouteUnitFrameHider, "CompactRaidFrameContainer hidden when raidEnabled=true")
	assert(CompactRaidFrameManager:GetParent() == AzerothRouteUnitFrameHider, "CompactRaidFrameManager hidden")
	for i = 1, 5 do
		local cnt = 0
		for _ in pairs(blizzRaidFrames[i]) do cnt = cnt + 1 end
		assert(cnt == keyCountsBefore[i], "parking must not write fields onto Blizzard raid frames")
	end

	local headers = RF._headers()
	assert(#headers == 8, "RaidFrames creates 8 SecureGroupHeaderTemplate group headers")
	local raidTiles = RF._tiles()
	assert(#raidTiles >= 1, "RaidFrames initializes unit tiles")
	local raidMover = assert(findMover("uf_raid"), "uf_raid mover registered")

	checkPolish("raid preview", function()
		local holder = raidMover.frame()
		local originalScale = ns.Get("unitFrames.scale")
		local originalPos = ns.Get("unitFrames.pos.raid")
		local live = raidTiles[1]
		local liveAtStart = live.enabled and watched[live.frame] and live.view.HealthText:GetText() == "75%"
		-- Unlock mode measures the live holder before it broadcasts this event.
		ns.Fire("MOVERS_UNLOCKED")
		local preview = raidMover.frame()
		local previewStarted = RF.IsPreview() and preview:IsShown()
		local sampleFrames = {}
		for _, frame in ipairs(mock.frames) do
			if frame:GetParent() == preview and frame.psUFView then sampleFrames[#sampleFrames + 1] = frame end
		end
		local first, last = sampleFrames[1], sampleFrames[#sampleFrames]
		local lastPoint = last and last._points[1]
		local independentPreview = preview ~= holder and preview:GetParent() == UIParent and not preview._template
		local fullGrid = #sampleFrames == 40 and last:IsShown() and last._kind == "Frame" and not last._template
			and lastPoint[2] == preview and lastPoint[4] + last:GetWidth() == preview:GetWidth()
			and -lastPoint[5] + last:GetHeight() == preview:GetHeight()
		ns.Set("unitFrames.scale", 1.25)
		raidMover.set("CENTER", "CENTER", 100, -30)
		local point, livePoint = preview._points[1], holder._points[1]
		local w, h = raidMover.size()
		local scalesAndAnchorsAlign = preview:GetScale() == 1.25 and preview:GetScale() == holder:GetScale()
			and w == preview:GetWidth() * 1.25 and h == preview:GetHeight() * 1.25
			and point[2] == UIParent and point[4] == 100 and point[5] == -30
			and point[4] == livePoint[4] and point[5] == livePoint[5]
		local sampleIsStable = first and first.psUFView.HealthText:GetText() == "85%"
		local liveBeforeCombat = live.enabled and watched[live.frame] and live.view.HealthText:GetText() == "75%"
		inCombat = true
		mock:Fire("PLAYER_REGEN_DISABLED")
		local hiddenOnCombat = not RF.IsPreview() and not preview:IsShown() and raidMover.frame() == holder
		unitState.raid1.hp = 1000
		mock:Fire("UNIT_HEALTH", "raid1")
		for _, frame in ipairs(mock.frames) do
			local tick = frame:IsShown() and frame:GetScript("OnUpdate")
			if tick then tick(frame, 0.016) end
		end
		local liveInCombat = live.frame:IsShown() and watched[live.frame] and live.enabled and live.view.HealthText:GetText() == "25%"
		local emptyLiveCellHidden = not raidTiles[#raidTiles].frame:IsShown()
		local combatPreviewRejected = not RF.SetPreview(true)
		raidMover.set("CENTER", "CENTER", 80, -20)
		local combatMoveDeferred = holder._points[1][4] == 100
		inCombat = false
		mock:Fire("PLAYER_REGEN_ENABLED")
		combatMoveDeferred = combatMoveDeferred and holder._points[1][4] == 80
		RF.SetPreview(false)
		assert(liveAtStart and liveBeforeCombat, "preview never replaces the watched live tile's health")
		assert(previewStarted and independentPreview and fullGrid, "unprotected preview fills the mover's full grid")
		assert(scalesAndAnchorsAlign and sampleIsStable, "preview and live grid align after scale or position changes")
		assert(hiddenOnCombat and emptyLiveCellHidden and combatPreviewRejected, "combat entry removes samples and cannot start a preview")
		assert(liveInCombat, "watched live raid health updates during combat before regeneration")
		assert(combatMoveDeferred, "positions saved during combat apply after lockdown")
		assert(#combatRaidMutations == 0, "no protected raid mutations in combat: " .. table.concat(combatRaidMutations, ", "))

		loadPack("AzerothRoute_Options", {})
		local M = ns.Movers
		assert(M.Unlock("uf_raid"), "the normal unlock UI starts")
		local _, _, mw, mh = M.Rect("uf_raid")
		assert(raidMover.frame() == preview and mw == w and mh == h, "normal unlock targets the same scaled preview")
		M.Lock()
		assert(not preview:IsShown() and raidMover.frame() == holder, "normal lock restores the live mover target")
		ns.Set("unitFrames.scale", originalScale)
		ns.Set("unitFrames.pos.raid", originalPos)
	end)
	-- Staggered range batching runs cleanly
	RF._runNextRangeBatch()

	ns.Set("unitFrames.raidEnabled", false)
	mock:RunTimers(2)
	assert(blizzRaidContainer:GetParent() == UIParent, "CompactRaidFrameContainer restored when raidEnabled=false")
	checkPolish("restore native raid frames", function()
		assert(blizzRaidContainer:IsShown() and CompactRaidFrameManager:IsShown()
			and CompactRaidFrameManager:GetParent() == UIParent, "restore the visible raid container and controls")
		assert(blizzRaidFrames[1]:IsEventRegistered("UNIT_HEALTH"), "native raid health events survive replacement")
		assert(blizzRaidFrames[1].onUpdateFrame:GetScript("OnUpdate") == nativeRaidUpdate, "the native raid update callback survives replacement")
	end)
	assert(#failures == 0, table.concat(failures, "\n"))
	inRaid = false

	-- 4. 10-locale completeness for new Phase 1 strings
	local NEW_KEYS = {
		"Boss frames", "Custom frames for boss encounters.",
		"Raid frames", "Custom frames for your raid group.",
		"Low-health tint", "Only my debuffs",
	}
	local origGetLocale = GetLocale
	for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local Lloc = setmetatable({}, { __index = function(_, k) return k end })
		GetLocale = function() return loc end
		assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = Lloc })
		for _, key in ipairs(NEW_KEYS) do
			assert(rawget(Lloc, key) ~= nil, string.format("Locale %s missing Phase 1 key '%s'", loc, key))
		end
	end
	GetLocale = origGetLocale

	-- 5. Byte-for-byte fork mirror parity
	local function readAll(path)
		local f = assert(io.open(path, "rb"))
		local s = f:read("*a")
		f:close()
		return s
	end
	for _, pair in ipairs({
		{ "addon/AzerothRoute/UI/CombatCore.lua", "tools/fork/files/UI/CombatCore.lua" },
		{ "addon/AzerothRoute/UI/UnitFrameSkin.lua", "tools/fork/files/UI/UnitFrameSkin.lua" },
		{ "addon/AzerothRoute/UI/UnitFrames.lua", "tools/fork/files/UI/UnitFrames.lua" },
		{ "addon/AzerothRoute/UI/UnitFramesDebug.lua", "tools/fork/files/UI/UnitFramesDebug.lua" },
		{ "addon/AzerothRoute/UI/UnitFrameTile.lua", "tools/fork/files/UI/UnitFrameTile.lua" },
		{ "addon/AzerothRoute/UI/BossFrames.lua", "tools/fork/files/UI/BossFrames.lua" },
		{ "addon/AzerothRoute/UI/RaidFrames.lua", "tools/fork/files/UI/RaidFrames.lua" },
		{ "addon/AzerothRoute/Core/Identity.lua", "tools/fork/files/Core/Identity.lua" },
	}) do
		assert(readAll(pair[1]) == readAll(pair[2]), pair[1] .. " must match " .. pair[2] .. " byte-for-byte")
	end
end

print("unit_frames_phase1_check (T1.1 + T1.2 + T1.3): full Phase 1 suite passed")
