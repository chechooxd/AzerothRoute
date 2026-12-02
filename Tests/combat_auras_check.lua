-- Exercise Phase 2: PlayerAuras (BuffFrame/DebuffFrame replacement, weapon enchants, private anchors)
-- and CombatAuras (9-class presets, 3 dynamic lanes, Pandemic curves/ticks, missing-buff clip, AddAuraSound).
-- Run with luajit Tests/combat_auras_check.lua [generated addon directory].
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

-- Secret & Curve mocks
local secretSoundId = {}
local secretVal = {}
_G.issecretvalue = function(v) return v == secretSoundId or v == secretVal end
_G.canaccessvalue = function(v) return not _G.issecretvalue(v) end

_G.Enum = {
	LuaCurveType = { Step = 0, Linear = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	AuraContainerSortMethod = { ExpirationOnly = 1 },
	AuraContainerSortDirection = { Normal = 0 },
	CustomAuraButtonDispelTypeTextureStyle = { Border = 1, PreserveAsset = 2 },
	UnitAuraSoundTrigger = { AuraApplied = 1, AuraRemoved = 2, ApplicationsIncreased = 3 },
}

_G.CustomAuraContainerGroupDefaultOptions = { maxFrameCount = 16, sortMethod = 1, sortDirection = 0 }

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
	EvaluateColorValueFromBoolean = function(b, tVal, fVal) return b and tVal or fVal end,
}

local origCreateFrame = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
	local f = origCreateFrame(kind, name, parent, template)
	f._template = template
	if template and template:find("CustomAuraContainerTemplate", 1, true) then
		f._unit = nil
		f._groups = {}
		f._slots = {}
		f.SetUnit = function(self, u) self._unit = u end
		f.SetFlowLayoutAxis = function(self, axis) self._axis = axis end
		f.SetFlowLayoutSpacing = function(self, x, y) self._spacing = { x, y } end
		f.AddAuraGroup = function(self, key, filter, opts)
			self._groups[key] = {
				filter = filter,
				opts = opts,
				enabled = true,
				max = opts and opts.maxFrameCount or 16,
				candidates = opts and opts.candidateFilters,
				sort = opts and opts.sortMethod and { opts.sortMethod, opts.sortDirection } or nil,
			}
			if opts and opts.initializeFrame then
				local btn = origCreateFrame("Button", nil, self)
				btn.SetCancelAuraButtons = function(b, mouseBtn) b._cancelBtn = mouseBtn end
				opts.initializeFrame(btn)
				self._lastBtn = btn
			end
		end
		f.SetAuraGroupFilterString = function(self, key, filter)
			if self._groups[key] then self._groups[key].filter = filter end
		end
		f.SetAuraGroupMaxFrameCount = function(self, key, n)
			if self._groups[key] then self._groups[key].max = n end
		end
		f.SetAuraGroupCandidateFilters = function(self, key, cf)
			if self._groups[key] then self._groups[key].candidates = cf end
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

local blizzBuffFrame = origCreateFrame("Frame", "BuffFrame", UIParent)
local blizzDebuffFrame = origCreateFrame("Frame", "DebuffFrame", UIParent)
_G.BuffFrame = blizzBuffFrame
_G.DebuffFrame = blizzDebuffFrame

local inCombat = false
_G.InCombatLockdown = function() return inCombat end

local enchantSlots = {
	[0] = { { expirationTime = 1600, duration = 1800, charges = 0, enchantID = 42, texture = 135225 } }, -- mainhand timed
	[1] = { { expirationTime = 0, duration = 0, charges = 0, enchantID = 99, texture = 135226 } },       -- offhand permanent (ignore)
}
_G.C_Item = {
	GetWeaponEnchantInfo = function(slot) return enchantSlots[slot] end,
}

local privateAnchors = {}
local nextAnchorId = 100
local removedAnchors = {}

local activeSounds = {}
local removedSounds = {}
local nextSoundId = 1
local forceSecretNextSound = false

_G.C_UnitAuras = {
	AddPrivateAuraAnchor = function(args)
		nextAnchorId = nextAnchorId + 1
		privateAnchors[nextAnchorId] = args
		return nextAnchorId
	end,
	RemovePrivateAuraAnchor = function(id)
		removedAnchors[id] = true
		privateAnchors[id] = nil
	end,
	AddAuraSound = function(trigger, info)
		if forceSecretNextSound then
			forceSecretNextSound = false
			return secretSoundId
		end
		nextSoundId = nextSoundId + 1
		activeSounds[nextSoundId] = { trigger = trigger, info = info }
		return nextSoundId
	end,
	RemoveAuraSound = function(id)
		removedSounds[id] = true
		activeSounds[id] = nil
	end,
}

_G.C_Spell = {
	GetSpellTexture = function(id) return 134400 + (tonumber(id) or 0) end,
}

local function findMover(ns, key)
	if not (ns.Movers and ns.Movers.pending) then return nil end
	for _, spec in ipairs(ns.Movers.pending) do
		if spec.key == key then return spec end
	end
end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

-- T2.1: PlayerAuras tests
local PA = assert(ns.PlayerAuras, "ns.PlayerAuras required")

-- 1. Opt-in default keeps Blizzard BuffFrame/DebuffFrame untouched and 0 private anchors
assert(ns.Get("auras.playerEnabled") == false, "auras.playerEnabled defaults to false")
assert(blizzBuffFrame:GetParent() == UIParent, "BuffFrame stays on UIParent while disabled")
assert(blizzDebuffFrame:GetParent() == UIParent, "DebuffFrame stays on UIParent while disabled")
assert(next(privateAnchors) == nil, "no private aura anchors registered while disabled")

-- 2. Enabling hides BuffFrame/DebuffFrame, builds native containers, cancels on RightButtonUp, adds 4 private anchors + timed enchants
ns.Set("auras.playerEnabled", true)
mock:RunTimers(2)

assert(blizzBuffFrame:GetParent() == AzerothRouteAuraHider, "BuffFrame hidden in AzerothRouteAuraHider")
assert(blizzDebuffFrame:GetParent() == AzerothRouteAuraHider, "DebuffFrame hidden in AzerothRouteAuraHider")
local buffHolder = assert(PA._buffHolder(), "AzerothRoutePlayerBuffs holder created")
local debuffHolder = assert(PA._debuffHolder(), "AzerothRoutePlayerDebuffs holder created")
assert(buffHolder:IsShown() and debuffHolder:IsShown(), "buff and debuff holders shown when enabled")
assert(buffHolder._auraContainer and buffHolder._auraContainer._lastBtn._cancelBtn == "RightButtonUp",
	"player buff buttons support RightButtonUp cancel")

local anchorCount = 0
for _ in pairs(privateAnchors) do anchorCount = anchorCount + 1 end
assert(anchorCount == 4, "4 private aura anchors registered (got " .. anchorCount .. ")")

local enchantBtns = PA._enchantButtons()
assert(#enchantBtns == 1 and enchantBtns[1]:IsShown(), "only timed weapon enchant shown (permanent ignored)")

-- 3. Movers registered
assert(findMover(ns, "auras_buffs") ~= nil, "auras_buffs mover registered")
assert(findMover(ns, "auras_debuffs") ~= nil, "auras_debuffs mover registered")

-- 4. Combat lockdown deferral on disable + restore after PLAYER_REGEN_ENABLED
inCombat = true
ns.Set("auras.playerEnabled", false)
mock:RunTimers(2)
assert(blizzBuffFrame:GetParent() == AzerothRouteAuraHider, "BuffFrame restore deferred in combat")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(blizzBuffFrame:GetParent() == UIParent and blizzDebuffFrame:GetParent() == UIParent,
	"BuffFrame and DebuffFrame restored after PLAYER_REGEN_ENABLED")
assert(next(privateAnchors) == nil, "private aura anchors removed on disable")

print("combat_auras_check (T2.1): PlayerAuras, weapon enchants, private anchors, combat deferral, and movers passed")

-- T2.2: CombatAuras (9-class presets, 3 dynamic lanes, Pandemic curves/ticks, missing-buff clip, AddAuraSound)
do
	local CA = assert(ns.CombatAuras, "ns.CombatAuras required")

	-- 1. All 9 Classic/Forever class presets exist and are non-empty across buffs, dots, missing
	for _, cls in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
		local p = assert(CA.GetClassPreset(cls), "preset required for " .. cls)
		assert(type(p.buffs) == "table" and #p.buffs > 0, cls .. " preset needs buffs")
		assert(type(p.dots) == "table" and #p.dots > 0, cls .. " preset needs dots")
		assert(type(p.missing) == "table" and #p.missing > 0, cls .. " preset needs missing")
	end

	-- 2. Opt-in default keeps CombatAuras disabled and registers 0 AddAuraSound handles
	assert(ns.Get("auras.combatEnabled") == false, "auras.combatEnabled defaults to false")
	assert(next(activeSounds) == nil, "no AddAuraSound registered while combatEnabled=false")

	-- 3. Enable CombatAuras (player is PALADIN in mock_wow)
	forceSecretNextSound = true -- verify secret sound ID is rejected and removed safely
	ns.Set("auras.combatEnabled", true)
	mock:RunTimers(2)

	local buffsLane = assert(CA._buffsLane(), "AzerothRouteCombatBuffs created")
	local dotsLane = assert(CA._dotsLane(), "AzerothRouteCombatDots created")
	local missingLane = assert(CA._missingLane(), "AzerothRouteCombatMissing created")
	assert(buffsLane:IsShown() and dotsLane:IsShown() and missingLane:IsShown(), "3 combat lanes shown when enabled")

	local bGroup = buffsLane._auraContainer._groups["combat_buffs#1"]
	assert(bGroup and bGroup.filter == "HELPFUL" and type(bGroup.candidates) == "table" and #bGroup.candidates.includeSpellIDs > 0,
		"Lane 1 configures HELPFUL + includeSpellIDs")
	assert(bGroup.sort and bGroup.sort[1] == Enum.AuraContainerSortMethod.ExpirationOnly,
		"Lane 1 sorts by ExpirationOnly")

	local dGroup = dotsLane._auraContainer._groups["combat_dots#1"]
	assert(dGroup and dGroup.filter == "HARMFUL|PLAYER" and type(dGroup.candidates) == "table" and #dGroup.candidates.includeSpellIDs > 0,
		"Lane 2 configures HARMFUL|PLAYER + includeSpellIDs")

	-- Pandemic ColorCurve & hidden-StatusBar Tick
	local pCurve = assert(CA.PandemicColorCurve(5), "PandemicColorCurve returns Step ColorCurve")
	assert(pCurve._type == Enum.LuaCurveType.Step and #pCurve._points == 2, "PandemicColorCurve has 2 Step points")

	local sampleBar = origCreateFrame("StatusBar", nil, UIParent)
	local fakeDurObj = { GetRemainingDuration = function() return 3.2 end }
	local tickFrame = assert(CA.BuildPandemicTick(sampleBar, fakeDurObj, 0.3), "BuildPandemicTick creates hidden StatusBar tick")
	assert(tickFrame._posBar ~= nil and tickFrame._mark ~= nil, "PandemicTick uses hidden StatusBar + mark texture")

	-- Lane 3: Missing-Buff 1px vs W+1px clip geometry + 0-CPU glow
	local missSlots = CA._missingSlots()
	assert(#missSlots >= 1, "Lane 3 builds missing-buff slots")
	local ms = missSlots[1]
	assert(ms._container ~= nil and ms._clipFrame ~= nil and ms._icon ~= nil, "Missing slot has container, clipFrame, and icon")
	local gCount = 0
	local gOnly = nil
	for _, g in pairs(ms._container._groups) do gCount = gCount + 1; gOnly = g end
	assert(gCount == 1 and gOnly.max == 1 and gOnly.filter == "HELPFUL", "Missing slot container uses maxFrameCount=1 HELPFUL")
	assert(ns.CombatCore.Glow.IsShown(ms._clipFrame), "Missing clipFrame displays 0-CPU Glow")

	-- 4. Custom Spell API
	CA.AddCustomSpell({ spellID = 12345, lane = "dots", pandemic = 4 })
	local foundCustom = false
	for _, id in ipairs(dotsLane._auraContainer._groups["combat_dots#1"].candidates.includeSpellIDs) do
		if id == 12345 then foundCustom = true end
	end
	assert(foundCustom, "AddCustomSpell adds SpellID 12345 to dots lane filter")
	CA.RemoveCustomSpell(12345)
	local stillCustom = false
	for _, id in ipairs(dotsLane._auraContainer._groups["combat_dots#1"].candidates.includeSpellIDs) do
		if id == 12345 then stillCustom = true end
	end
	assert(not stillCustom, "RemoveCustomSpell removes SpellID 12345 from dots lane filter")

	-- 5. Combat-Safe Audio (AddAuraSound / RemoveAuraSound + secret ID rejection)
	assert(removedSounds[secretSoundId] == true, "secret sound ID from AddAuraSound is immediately removed")
	local soundCount = 0
	for _ in pairs(activeSounds) do soundCount = soundCount + 1 end
	assert(soundCount >= 1, "non-secret AddAuraSound handles retained when combatSounds=true")

	ns.Set("auras.combatSounds", false)
	mock:RunTimers(1)
	assert(next(activeSounds) == nil, "all AddAuraSound handles removed when combatSounds=false")

	ns.Set("auras.combatSounds", true)
	ns.Set("auras.combatEnabled", false)
	mock:RunTimers(1)
	assert(next(activeSounds) == nil, "all AddAuraSound handles removed when combatEnabled=false")

	-- 6. Movers registered
	assert(findMover(ns, "auras_combat_buffs") ~= nil, "auras_combat_buffs mover registered")
	assert(findMover(ns, "auras_combat_dots") ~= nil, "auras_combat_dots mover registered")
	assert(findMover(ns, "auras_combat_missing") ~= nil, "auras_combat_missing mover registered")

	-- 7. 10-locale completeness for Phase 2 strings
	local AURA_KEYS = {
		"Player buffs", "Player debuffs",
		"Combat buffs", "Target DoTs", "Missing buffs",
	}
	local origGetLocale = GetLocale
	for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local Lloc = setmetatable({}, { __index = function(_, k) return k end })
		GetLocale = function() return loc end
		assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = Lloc })
		for _, key in ipairs(AURA_KEYS) do
			assert(rawget(Lloc, key) ~= nil, string.format("Locale %s missing Phase 2 key '%s'", loc, key))
		end
	end
	GetLocale = origGetLocale

	-- 8. Mirror parity
	local function readAll(path)
		local f = assert(io.open(path, "rb"))
		local s = f:read("*a")
		f:close()
		return s
	end
	for _, pair in ipairs({
		{ "addon/AzerothRoute/UI/PlayerAuras.lua", "tools/fork/files/UI/PlayerAuras.lua" },
		{ "addon/AzerothRoute/UI/CombatAuras.lua", "tools/fork/files/UI/CombatAuras.lua" },
		{ "addon/AzerothRoute/Core/Identity.lua", "tools/fork/files/Core/Identity.lua" },
	}) do
		assert(readAll(pair[1]) == readAll(pair[2]), pair[1] .. " must match " .. pair[2] .. " byte-for-byte")
	end
end

print("combat_auras_check (T2.1 + T2.2): full Phase 2 suite passed")
