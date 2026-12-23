-- Exercise Aura Studio Phase A (S1/S4): UI/AuraSpellIndex.lua & UI/AuraEngine.lua
-- Run with luajit Tests/aura_studio_engine_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.class = "MAGE"

local inCombat = false
_G.InCombatLockdown = function() return inCombat end
_G.UnitAffectingCombat = function() return inCombat end
_G.UnitClass = function() return "Mage", "MAGE" end
_G.UnitExists = function(u) return u == "player" or u == "target" end
_G.UnitCanAttack = function(_, u) return u == "target" end

local secretVal = {}
local secretSound = {}
_G.issecretvalue = function(v) return v == secretVal or v == secretSound end
_G.canaccessvalue = function(v) return not _G.issecretvalue(v) end

_G.Enum = {
	LuaCurveType = { Step = 0, Linear = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	SpellBookSpellBank = { Player = 0 },
	SpellBookItemType = { Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 },
	UnitAuraSoundTrigger = { Added = 0, Removed = 1, ApplicationsIncreased = 2 },
	CustomAuraButtonDispelTypeTextureStyle = { Border = 1, PreserveAsset = 2 },
	AuraContainerSortMethod = { Index = 0, ExpirationOnly = 1 },
	AuraContainerSortDirection = { Normal = 0, Reverse = 1 },
}

_G.CreateColor = function(r, g, b, a)
	return { r = r, g = g, b = b, a = a or 1, GetRGB = function(self) return self.r, self.g, self.b end }
end

_G.C_CurveUtil = {
	CreateCurve = function()
		local c = { _points = {} }
		c.SetType = function(self, t) self._type = t end
		c.AddPoint = function(self, x, y) self._points[#self._points + 1] = { x, y } end
		return c
	end,
	CreateColorCurve = function()
		local c = { _points = {} }
		c.SetType = function(self, t) self._type = t end
		c.AddPoint = function(self, x, col) self._points[#self._points + 1] = { x, col } end
		return c
	end,
	EvaluateColorValueFromBoolean = function(b, tVal, fVal)
		return (b == secretVal or b == true) and tVal or fVal
	end,
}

-- Spellbook & spell mocks
local spellNames = {
	[1459] = "Arcane Intellect",
	[1460] = "Arcane Intellect",
	[10157] = "Arcane Intellect",
	[133] = "Fireball",
	[116] = "Frostbolt",
	[168] = "Frost Armor",
	[7302] = "Ice Armor",
	[12042] = "Arcane Power",
	[12043] = "Presence of Mind",
	[12536] = "Arcane Concentration",
	[99001] = "Passive Talent",
	[99002] = "Offspec Spell",
}

local spellbookItems = {
	{ itemType = 1, spellID = 1459, name = "Arcane Intellect", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 1460, name = "Arcane Intellect", isPassive = false, isOffSpec = false },
	{ itemType = 2, spellID = 10157, name = "Arcane Intellect", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 133, name = "Fireball", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 116, name = "Frostbolt", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 168, name = "Frost Armor", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 12042, name = "Arcane Power", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 99001, name = "Passive Talent", isPassive = true, isOffSpec = false },
	{ itemType = 1, spellID = 99002, name = "Offspec Spell", isPassive = false, isOffSpec = true },
}

_G.C_SpellBook = {
	GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #spellbookItems } end,
	GetSpellBookItemInfo = function(idx) return spellbookItems[idx] end,
}

local cdSetCalls = {}
local timerBarCalls = {}
local cdDurationObjs = {}
local spellDisplayCounts = {}
local spellInRangeState = {}
local spellUsableState = {}

_G.C_Spell = {
	GetSpellName = function(id) return spellNames[id] end,
	GetSpellInfo = function(q)
		if type(q) == "number" and spellNames[q] then
			return { spellID = q, name = spellNames[q], iconID = 135932 }
		end
		for id, nm in pairs(spellNames) do
			if type(q) == "string" and nm:lower() == q:lower() then
				return { spellID = id, name = nm, iconID = 135932 }
			end
		end
		return nil
	end,
	GetSpellTexture = function(id) return 135000 + (tonumber(id) or 0) end,
	IsSpellPassive = function(id) return id == 99001 end,
	GetSpellCooldownDuration = function(id)
		cdDurationObjs[id] = cdDurationObjs[id] or { id = id }
		return cdDurationObjs[id]
	end,
	GetSpellChargeDuration = function() return nil end,
	GetSpellDisplayCount = function(id) return spellDisplayCounts[id] or "" end,
	IsSpellInRange = function(id, u)
		if u == "target" and spellInRangeState[id] ~= nil then return spellInRangeState[id] end
		return true
	end,
	IsSpellUsable = function(id)
		local st = spellUsableState[id]
		if st then return st[1], st[2] end
		return true, false
	end,
}

local unitAuras = { player = { HELPFUL = {}, HARMFUL = {} }, target = { HELPFUL = {}, HARMFUL = {} } }
local addedSounds = {}
local removedSounds = {}
local nextSoundHandle = 100
local nextSoundSecret = false

_G.C_UnitAuras = {
	GetAuraDataByIndex = function(unit, idx, filter)
		local bucket = unitAuras[unit] and unitAuras[unit][filter]
		return bucket and bucket[idx] or nil
	end,
	GetPlayerAuraBySpellID = function(id)
		for _, a in ipairs(unitAuras.player.HELPFUL) do
			if a.spellId == id then return a end
		end
		return nil
	end,
	AddAuraSound = function(trigger, opts)
		if nextSoundSecret then return secretSound end
		nextSoundHandle = nextSoundHandle + 1
		addedSounds[nextSoundHandle] = { trigger = trigger, opts = opts }
		return nextSoundHandle
	end,
	RemoveAuraSound = function(handle)
		removedSounds[#removedSounds + 1] = handle
		addedSounds[handle] = nil
	end,
}

-- CustomAuraContainerTemplate & FontString strict mocks
local createdContainers = {}
local createdSlots = {}

local origCreateFrame = CreateFrame
local function contSetUnit(self, u) self._unit = u end
local function contAddSlot(self, key, filter, opts)
	local btn = origCreateFrame("Frame", nil, self)
	btn.SetIcon = function(b, tex) b._boundIcon = tex end
	btn.SetDurationCooldown = function(b, cd) b._boundCD = cd end
	btn.SetDurationBar = function(b, bar, barOpts) b._boundBar = bar; b._boundBarOpts = barOpts end
	btn.SetDurationText = function(b, fs, fmt) b._boundDurFS = fs; b._boundFmt = fmt end
	btn.SetApplicationCount = function(b, fs, appOpts) b._boundAppFS = fs; b._boundAppOpts = appOpts end
	btn.SetSpellName = function(b, fs) b._boundNameFS = fs end
	btn.SetMouseClickEnabled = function(b, v) b._mouseClick = v end
	btn.EnableMouseMotion = function(b, v) b._mouseMotion = v end
	btn.SetHideTooltipInCombat = function() end
	btn.ClearDispelTypeTextures = function() end
	btn.AddDispelTypeTexture = function() end
	self._slots = self._slots or {}
	local slotInfo = { container = self, key = key, filter = filter, opts = opts, button = btn }
	self._slots[key] = slotInfo
	createdSlots[#createdSlots + 1] = slotInfo
	if opts and opts.initializeFrame then opts.initializeFrame(btn) end
	return btn
end
local function contSetSlotCandidateFilters(self, key, filters)
	if self._slots and self._slots[key] then
		self._slots[key].opts = self._slots[key].opts or {}
		self._slots[key].opts.candidateFilters = filters
	end
end
local function contSetFlowAxis(self, axis) self._axis = axis end
local function contSetFlowSpacing(self, x, y) self._gapX, self._gapY = x, y end

local function sbSetTimerDuration(self, durObj, interp, dir)
	timerBarCalls[#timerBarCalls + 1] = { bar = self, dur = durObj, interp = interp, dir = dir }
end
local function cdSetCooldownFromDurationObject(self, durObj)
	cdSetCalls[#cdSetCalls + 1] = { cd = self, dur = durObj }
end
local function frameSetClipsChildren(self, v) self._clips = v end

_G.CreateFrame = function(kind, name, parent, template)
	local f = origCreateFrame(kind, name, parent, template)
	f.SetClipsChildren = frameSetClipsChildren
	-- The client turns the mouse on, clicks included, for a frame given a mouse script.
	local setScript = f.SetScript
	f.SetScript = function(self, k, fn)
		if fn and (k == "OnEnter" or k == "OnLeave") then self._mouseClick, self._mouseMotion = true, true end
		return setScript(self, k, fn)
	end
	f.EnableMouse = function(self, on) self._mouseClick, self._mouseMotion = on, on end
	f.SetMouseClickEnabled = function(self, on) self._mouseClick = on end
	f.EnableMouseMotion = function(self, enabled) self._mouseMotion = enabled end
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
	if kind == "StatusBar" then
		f.SetTimerDuration = sbSetTimerDuration
	elseif kind == "Cooldown" then
		f.SetCooldownFromDurationObject = cdSetCooldownFromDurationObject
	end
	if template == "CustomAuraContainerTemplate" then
		f.SetUnit = contSetUnit
		f.AddAuraSlot = contAddSlot
		f.AddAuraGroup = contAddSlot
		f.SetAuraSlotCandidateFilters = contSetSlotCandidateFilters
		f.SetFlowLayoutAxis = contSetFlowAxis
		f.SetFlowLayoutSpacing = contSetFlowSpacing
		createdContainers[#createdContainers + 1] = f
	end
	return f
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

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)

-- 1. AuraSpellIndex checks (T1)
local SI = assert(ns.AuraSpellIndex, "ns.AuraSpellIndex required")
local resName = SI.Resolve("arcane intellect")
assert(resName and resName.idSet[1459] and resName.idSet[1460] and resName.idSet[10157],
	"name Resolve must return all 3 ranks of Arcane Intellect")
assert(not resName.idSet[99001] and not resName.idSet[99002],
	"passive talents and off-spec entries must be excluded")

local resID = SI.Resolve(1459)
assert(resID and resID.idSet[1459] and resID.idSet[1460] and resID.idSet[10157],
	"numeric Resolve in name-mode must expand to all ranks of the same spell")
local resExact = SI.Resolve(1459, true)
assert(resExact and resExact.idSet[1459] and not resExact.idSet[10157],
	"exactIDOnly=true Resolve must keep only the single ID")

-- Passive OOC UNIT_AURA learning & secret guard
unitAuras.target.HARMFUL[1] = { name = "Shadow Word: Pain", spellId = 2767 }
unitAuras.target.HARMFUL[2] = { name = secretVal, spellId = 99998 }
unitAuras.target.HARMFUL[3] = { name = "Secret ID Buff", spellId = secretVal }
mock:Fire("UNIT_AURA", "target")

local resLearned = SI.Resolve("Shadow Word: Pain")
assert(resLearned and resLearned.idSet[2767], "OOC UNIT_AURA must learn readable spellId for spell name")
local resSecret = SI.Resolve("Secret ID Buff")
assert(not resSecret.idSet[secretVal], "secret spellId must never be stored in learned cache")

inCombat = true
unitAuras.target.HARMFUL[4] = { name = "Combat Only Debuff", spellId = 88881 }
mock:Fire("UNIT_AURA", "target")
inCombat = false
assert(not SI.Resolve("Combat Only Debuff").idSet[88881], "must not scan/learn unit auras during InCombatLockdown")

local hits = SI.SearchKnown("arcane")
assert(#hits >= 2, "SearchKnown must match multiple known Arcane spells")

-- 2. AuraEngine checks (T2)
local AE = assert(ns.AuraEngine, "ns.AuraEngine required")
assert(not AE.IsEnabled(), "AuraEngine must be opt-in (disabled by default)")

-- CRUD & Class template seeding
AE.SetEnabled(true)
assert(AE.IsEnabled() == true, "SetEnabled(true) must enable AuraEngine")
local added = AE.LoadClassTemplate("MAGE", true)
assert(added >= 4, "MAGE class template should seed at least 4 starter auras")
local items = AE.GetItems()
assert(#items == added, "GetItems must list seeded items")
local dup = AE.DuplicateItem(items[1].id)
assert(dup and dup.id ~= items[1].id and #AE.GetItems() == added + 1, "DuplicateItem must clone item cleanly")
assert(AE.DeleteItem(dup.id) and #AE.GetItems() == added, "DeleteItem must remove item")

-- Test all 5 trigger types & both display types ('icon' and 'bar')
createdContainers, createdSlots, cdSetCalls, timerBarCalls = {}, {}, {}, {}
addedSounds, removedSounds = {}, {}
ns.Set("auraStudio.items", {
	{
		id = "t_buff_icon", enabled = true, group = "grp_buffs",
		query = "Arcane Intellect", trigger = "buff", unit = "player",
		display = "icon", size = 36, glow = true, sound = true,
	},
	{
		id = "t_dot_bar", enabled = true, group = "grp_dots",
		query = "Shadow Word: Pain", trigger = "debuff", unit = "target", onlyMine = true,
		display = "bar", width = 180, height = 20, pandemic = 5,
		color = { 0.85, 0.25, 0.20, 1 },
	},
	{
		id = "t_missing_icon", enabled = true, group = "grp_missing",
		query = "Frost Armor", trigger = "missing", unit = "player",
		display = "icon", size = 34, glow = true, combatOnly = false,
	},
	{
		id = "t_missing_bar", enabled = true, group = "grp_missing",
		query = "Arcane Intellect", trigger = "missing", unit = "player",
		display = "bar", width = 150, height = 18, glow = true, combatOnly = true,
	},
	{
		id = "t_cd_icon", enabled = true, group = "grp_cooldowns",
		query = "12042", trigger = "cooldown",
		display = "icon", size = 36,
	},
	{
		id = "t_cd_bar", enabled = true, group = "grp_cooldowns",
		query = "133", trigger = "cooldown",
		display = "bar", width = 170, height = 18,
	},
	{
		id = "t_proc_icon", enabled = true, group = "",
		query = "Arcane Intellect", trigger = "proc",
		display = "icon", size = 40, glow = true,
	},
})

-- Native Buff icon assertions (Forever 16001 requires includeSpellIDs as a set { [id] = true })
local buffSlot
for _, s in ipairs(createdSlots) do
	if s.key == "studio_t_buff_icon" and s.filter == "HELPFUL" and s.opts and s.opts.candidateFilters and s.opts.candidateFilters.includeSpellIDs then
		local ids = s.opts.candidateFilters.includeSpellIDs
		if ids[10157] == true and ids[1459] == true and ids[1] == nil then buffSlot = s end
	end
end
assert(buffSlot, "buff icon item must create native AddAuraSlot with all resolved ranks in set form")
assert(buffSlot.button._boundIcon and buffSlot.button._boundCD and buffSlot.button._boundDurFS and buffSlot.button._boundAppFS,
	"buff icon slot must bind icon, cooldown, duration text, and application count")
assert(buffSlot.button._mouseClick == false, "buff icon slot must be click-through")

-- Native Debuff bar assertions
local dotSlot
for _, s in ipairs(createdSlots) do
	if s.filter == "HARMFUL|PLAYER" then dotSlot = s end
end
assert(dotSlot, "onlyMine debuff bar item must create native HARMFUL|PLAYER AddAuraSlot")
assert(dotSlot.button._boundBar and dotSlot.button._boundNameFS and dotSlot.button._boundDurFS,
	"debuff bar slot must bind StatusBar via SetDurationBar alongside spell name and duration text")

-- Sound registration + secret sound handle guard
local soundBySpell = {}
for _, entry in pairs(addedSounds) do soundBySpell[entry.opts.spellID] = entry end
for _, sid in ipairs({ 1459, 10157 }) do
	local entry = soundBySpell[sid]
	assert(entry and entry.trigger == Enum.UnitAuraSoundTrigger.Added and entry.opts.unitToken == "player"
		and entry.opts.soundFileID == 567397, "sound=true aura must register one AddAuraSound per rank, with a sound file")
end
nextSoundSecret = true
AE.SaveItem({
	id = "t_secret_sound", enabled = true, group = "grp_buffs",
	query = "116", trigger = "buff", unit = "player", display = "icon", sound = true,
})
nextSoundSecret = false
for h in pairs(addedSounds) do
	assert(not _G.issecretvalue(h), "secret sound handles must never be retained")
end
AE.DeleteItem("t_secret_sound")

-- Cooldown icon & bar assertions
assert(#cdSetCalls >= 1, "cooldown icon item must call SetCooldownFromDurationObject")
assert(#timerBarCalls >= 1, "cooldown bar item must drive StatusBar via SetTimerDuration")
spellInRangeState[12042] = secretVal
mock:Fire("SPELL_UPDATE_USABLE")

-- Proc across multiple rank IDs
mock:Fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 10157)
local procFrame = AE._itemFrame("t_proc_icon")
assert(procFrame and procFrame:IsShown(), "proc trigger must show on any resolved rank ID (10157)")
mock:Fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 10157)
assert(not procFrame:IsShown(), "proc trigger must hide on GLOW_HIDE")

-- combatOnly visibility gate
local missBarFrame = AE._itemFrame("t_missing_bar")
assert(missBarFrame and not missBarFrame:IsShown(), "combatOnly=true aura must stay hidden out of combat")
inCombat = true
mock:Fire("PLAYER_REGEN_DISABLED")
assert(missBarFrame:IsShown(), "combatOnly=true aura must show when entering combat")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(not missBarFrame:IsShown(), "combatOnly=true aura must hide on combat end")

-- Mover registration & combat-guarded preview
assert(ns.Movers, "ns.Movers must exist")
local tip = GameTooltip
tip.SetOwner = function(self, owner) self._owner = owner end
tip.IsOwned = function(self, owner) return self._owner == owner end
tip.SetSpellByID = function(self, spellID) self._spellID = spellID end
tip:Hide()
local polishErrors = {}
local function check(ok, message)
	if not ok then polishErrors[#polishErrors + 1] = message end
end
local cdFrame = AE._itemFrame("t_cd_icon")
local fontCalls = 0
local originalApplyFont = ns.CombatCore.ApplyFont
ns.CombatCore.ApplyFont = function(fs, ...)
	fontCalls = fontCalls + 1
	return originalApplyFont(fs, ...)
end
local originalNativeSlots, originalSoundCount = #createdSlots, #removedSounds
ns.Theme.Refresh()
check(fontCalls > 0 and AE._itemFrame("t_cd_icon") == cdFrame
	and #createdSlots == originalNativeSlots and #removedSounds == originalSoundCount,
	"theme changes repaint aura fonts without replacing nodes, native slots, or sounds")
ns.CombatCore.ApplyFont = originalApplyFont

check(not cdFrame._mouseClick, "a click passes through an aura on screen")
check(not cdFrame:GetScript("OnEnter") and not cdFrame:GetScript("OnLeave") and not cdFrame._mouseMotion and not tip:IsShown(), "live aura nodes must remain click-through with no preview tooltip")
assert(AE.SetPreview(true) == true and AE.IsPreview() == true, "SetPreview(true) must activate out of combat when enabled")
local enter, leave = cdFrame:GetScript("OnEnter"), cdFrame:GetScript("OnLeave")
check(not cdFrame._mouseClick, "a click passes through a previewed aura")
check(cdFrame._mouseMotion and enter and leave, "preview enables hover and installs tooltip handlers")
if enter and leave then
	enter(cdFrame)
	check(tip:IsOwned(cdFrame) and tip._spellID == 12042 and tip:IsShown(), "hovering a preview shows the resolved spell tooltip")
	leave(cdFrame)
	check(not tip:IsShown(), "leaving the preview hides its tooltip")
	enter(cdFrame)
end
assert(AE.SetPreview(false) == true and AE.IsPreview() == false, "SetPreview(false) must exit preview")
check(not cdFrame._mouseMotion and not tip:IsShown(), "exiting preview restores click-through behavior and hides the tooltip")
assert(AE.SetPreview(true))
if enter then enter(cdFrame) end
inCombat = true
mock:Fire("PLAYER_REGEN_DISABLED")
check(not cdFrame._mouseMotion and not tip:IsShown(), "entering combat closes a preview tooltip and disables hover")
check(AE.SetPreview(true) == false and AE.IsPreview() == false, "SetPreview(true) must refuse during combat lockdown")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(#polishErrors == 0, table.concat(polishErrors, "\n"))

-- All 9 class templates resolve cleanly without errors
for _, cls in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
	local n = AE.LoadClassTemplate(cls, true)
	assert(n and n >= 3, "class template failed for " .. cls)
end

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_studio_engine_check (Fase A): SpellIndex multi-rank, AuraEngine Icons/Bars/Groups/Templates/Preview passed")
