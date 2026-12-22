-- Verifies WA2-grade adaptive AuraEngine + all 9 Forever 16001 6-zone Class Kits:
-- 9 class kits loading + custom group preservation, Paladin C_Traits spec & multi-rank adaptation,
-- Warrior OOC/in-combat stance switching + IsCurrentSpell queued glow, Druid form detection & auto-power,
-- Hunter pet bar gating, Racial filtering, hybrid cooldown_aura, multiSlot AddAuraGroup,
-- upgraded AuraWAImport (!WA:2!) translations, and !AR1: round-trip.
-- Run with luajit Tests/aura_class_kits_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.class = "PALADIN"

local inCombat = false
local currentClass = { name = "Paladin", tok = "PALADIN", id = 2 }
local currentRace = { name = "Human", tok = "Human" }
local knownSpells = {}
local spellbookItems = {}
local currentSpells = {}
local hasPet = false
local stance = 0
local formInfoMap = {}
local unitPowerTypeVal = 0
local unitPowerByType = { [0] = 60, [1] = 35, [2] = 75, [3] = 80, [4] = 3 }
local unitPowerMaxByType = { [0] = 100, [1] = 100, [2] = 100, [3] = 100, [4] = 5 }
local cooldownState = {}
local usableState = {}
local rangeState = {}
local traitsCols = { 0, 0, 31 }
local activeProcs = {}

local secretVal = {}
_G.issecretvalue = function(v) return v == secretVal end
_G.canaccessvalue = function(v) return v ~= secretVal end

_G.InCombatLockdown = function() return inCombat end
_G.UnitAffectingCombat = function() return inCombat end
_G.UnitClass = function() return currentClass.name, currentClass.tok, currentClass.id end
_G.UnitRace = function() return currentRace.name, currentRace.tok end
_G.UnitExists = function(u)
	if u == "pet" then return hasPet end
	return u == "player" or u == "target"
end
_G.GetShapeshiftForm = function() return stance end
_G.GetShapeshiftFormInfo = function(idx)
	local sid = formInfoMap[idx]
	if sid then return 132276, true, true, sid end
	return nil
end
_G.UnitPowerType = function() return unitPowerTypeVal end
_G.UnitPower = function(u, pt) return unitPowerByType[pt or unitPowerTypeVal] or 0 end
_G.UnitPowerMax = function(u, pt) return unitPowerMaxByType[pt or unitPowerTypeVal] or 100 end
_G.GetComboPoints = function() return unitPowerByType[4] or 0 end
_G.UnitHealth = function() return 85 end
_G.UnitHealthMax = function() return 100 end
_G.IsPlayerSpell = function(id) return knownSpells[id] == true end
_G.IsSpellKnown = function(id) return knownSpells[id] == true end
_G.IsCurrentSpell = function(id) return currentSpells[id] == true end

_G.Enum = {
	LuaCurveType = { Step = 0, Linear = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	NumericRuleFormatRounding = { Down = 0 },
	DurationTextBindingProperty = { RemainingDuration = 1 },
	SpellBookSpellBank = { Player = 0, Pet = 1 },
	SpellBookItemType = { Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 },
	CustomAuraContainerLayoutAxis = { Horizontal = 1, Vertical = 2 },
	CompressionMethod = { Deflate = 0, Zlib = 1, Gzip = 2 },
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
}

_G.C_StringUtil = {
	CreateNumericRuleFormatter = function(...)
		assert(select("#", ...) == 0, "CreateNumericRuleFormatter expects 0 arguments")
		local f = {}
		function f:SetBreakpoints(bp) self._breakpoints = bp end
		return f
	end,
}

_G.C_SpellBook = {
	GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #spellbookItems } end,
	GetSpellBookItemInfo = function(idx, bank)
		if bank == 1 then return nil end
		return spellbookItems[idx]
	end,
	HasPetSpells = function() return 0 end,
}

local spellNames = {
	[7744] = "Will of the Forsaken",
	[20594] = "Stoneform",
	[1311606] = "Holy Shock",
}

_G.C_Spell = {
	GetSpellName = function(id) return spellNames[id] end,
	GetSpellTexture = function(id) return 135000 + (tonumber(id) or 0) end,
	GetSpellCooldown = function(id)
		return cooldownState[id] or { startTime = 0, duration = 0, isActive = false }
	end,
	GetSpellCooldownDuration = function(id) return { spellID = id } end,
	IsSpellUsable = function(id)
		local st = usableState[id]
		if st then return st[1], st[2] end
		return true, false
	end,
	IsSpellInRange = function(id, u)
		if rangeState[id] ~= nil then return rangeState[id] end
		return true
	end,
	GetSpellDisplayCount = function() return "" end,
}

_G.C_Traits = {
	GetConfigInfo = function(cfg)
		if cfg == 9001 then return { treeIDs = { 501 } } end
		return nil
	end,
	GetGroupDisplayInfoByTreeID = function(treeID)
		if treeID ~= 501 then return nil end
		return {
			{ groupID = 101, orderIndex = 0 },
			{ groupID = 102, orderIndex = 1 },
			{ groupID = 103, orderIndex = 2 },
		}
	end,
	GetTreeNodes = function(treeID)
		if treeID ~= 501 then return {} end
		return { 1, 2, 3 }
	end,
	GetNodeInfo = function(cfg, nid)
		return {
			isVisible = true,
			posX = nid * 100,
			activeRank = traitsCols[nid] or 0,
			ranksPurchased = traitsCols[nid] or 0,
			groupIDs = { 100 + nid },
		}
	end,
}

local createdSlots = {}
local multiGroups = {}
local groupDisabledCalls = {}
local strictFontGuard = false

local origCreateFrame = CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
	local f = origCreateFrame(kind, name, parent, template)
	f._template = template
	if parent then
		parent._children = parent._children or {}
		parent._children[#parent._children + 1] = f
	end
	local origSetParent = f.SetParent
	f.SetParent = function(s, newParent)
		if s._template == "CustomAuraContainerTemplate" or s._template == "DisableUntrustedLayoutScriptsTemplate"
			or (newParent and newParent._template == "DisableUntrustedLayoutScriptsTemplate")
			or newParent == nil then
			error("Frame:SetParent(): forbidden aspect / nil teardown reparent on " .. tostring(s._template))
		end
		if origSetParent then return origSetParent(s, newParent) end
	end
	f.SetWidth = function(s, w) s._w = w end
	f.GetWidth = function(s) return s._w or 100 end
	f.SetHeight = function(s, h) s._h = h end
	f.GetHeight = function(s) return s._h or 20 end
	f.SetSize = function(s, w, h) s._w = w; s._h = h end
	f.GetSize = function(s) return s._w or 100, s._h or 20 end
	f.SetFrameLevel = function(s, lvl) s._lvl = lvl end
	f.GetFrameLevel = function(s) return s._lvl or 1 end
	f.ClearAllPoints = function(s) s._pts = {}; s._allPointsTarget = nil end
	f.SetPoint = function(s, ...) s._pts = s._pts or {}; s._pts[#s._pts + 1] = { ... } end
	f.SetAllPoints = function(s, tgt)
		s._allPointsTarget = tgt or s:GetParent()
		s._pts = { { "ALLPOINTS", s._allPointsTarget } }
	end
	f.CreateTexture = function(s, texName, layer, sub)
		local tex = origCreateFrame("Texture", texName, s)
		tex.SetAllPoints = function(t, tgt) t._allPointsTarget = tgt or s end
		tex.ClearAllPoints = function(t) t._pts = {} end
		tex.SetPoint = function(t, ...) t._pts = t._pts or {}; t._pts[#t._pts + 1] = { ... } end
		tex.SetDesaturated = function(t, v) t._desat = v and true or false end
		tex.SetVertexColor = function(t, r, g, b, a) t._vc = { r, g, b, a or 1 } end
		tex.SetVertexColorFromBoolean = function(t, b, cT, cF) t._vcBool = { b = b, cT = cT, cF = cF } end
		s._textures = s._textures or {}
		s._textures[#s._textures + 1] = tex
		return tex
	end
	local origCreateFS = f.CreateFontString
	f.CreateFontString = function(s, fsName, layer, inheritsFrom)
		local fs = origCreateFS(s, fsName, layer, inheritsFrom)
		fs._hasFont = (type(inheritsFrom) == "string" and inheritsFrom ~= "")
		local origSetFont = fs.SetFont
		fs.GetFont = function(self)
			if self._font then return unpack(self._font) end
			return nil
		end
		fs.SetFont = function(self, p, sz, fl)
			if p then self._font = { p, sz, fl }; self._hasFont = true end
			if origSetFont then return origSetFont(self, p, sz, fl) end
			return true
		end
		local origSetFontObj = fs.SetFontObject
		fs.SetFontObject = function(self, obj)
			if obj then self._font = { "Fonts\\FRIZQT__.TTF", 12, "" }; self._hasFont = true end
			if origSetFontObj then return origSetFontObj(self, obj) end
		end
		local origSetText = fs.SetText
		fs.SetText = function(self, txt)
			if strictFontGuard and txt ~= nil and txt ~= "" and not self._hasFont then
				error("FontString:SetText(): Font not set")
			end
			if origSetText then return origSetText(self, txt) end
		end
		local origSetFmt = fs.SetFormattedText
		fs.SetFormattedText = function(self, fmt, ...)
			if strictFontGuard and not self._hasFont then error("FontString:SetText(): Font not set") end
			if origSetFmt then return origSetFmt(self, fmt, ...) end
		end
		fs.GetStringWidth = function(self)
			if type(self._text) == "string" and self._text ~= "" then return #self._text * 7 end
			return 40
		end
		return fs
	end
	if kind == "StatusBar" then
		f.SetMinMaxValues = function(s, lo, hi) s._min, s._max = lo, hi end
		f.GetMinMaxValues = function(s) return s._min or 0, s._max or 1 end
		f.SetValue = function(s, v) s._val = v end
		f.GetValue = function(s) return s._val or 0 end
		f.SetStatusBarColor = function(s, r, g, b, a) s._barColor = { r, g, b, a or 1 } end
		f.GetStatusBarTexture = function(s)
			s._fillTex = s._fillTex or origCreateFrame("Texture", nil, s)
			return s._fillTex
		end
	elseif kind == "Cooldown" then
		f.SetCooldown = function(s, st, dur) s._cd = { st, dur } end
		f.SetCooldownFromDurationObject = function(s, obj) s._cdDurObj = obj end
		f.Clear = function(s) s._cleared = true; s._cd = nil; s._cdDurObj = nil end
	end
	if template == "CustomAuraContainerTemplate" then
		f.SetUnit = function(s, u) s._unit = u end
		f.SetFlowLayoutAxis = function(s, a) s._axis = a end
		f.AddAuraSlot = function(s, key, filter, opts)
			local btn = origCreateFrame("Frame", nil, s)
			btn.SetAllPoints = function(b, tgt) b._allPointsTarget = tgt or s; b._pts = { { "ALLPOINTS", b._allPointsTarget } } end
			btn.ClearAllPoints = function(b) b._pts = {}; b._allPointsTarget = nil end
			btn.SetPoint = function(b, ...) b._pts = b._pts or {}; b._pts[#b._pts + 1] = { ... } end
			btn.SetSize = function(b, w, h) b._w = w; b._h = h end
			btn.SetFrameLevel = function(b, lvl) b._lvl = lvl end
			btn.GetFrameLevel = function(b) return b._lvl or s:GetFrameLevel() or 1 end
			btn.SetIcon = function(b, tex) b._boundIcon = tex end
			btn.SetDurationCooldown = function(b, cd) b._boundCD = cd end
			btn.SetDurationBar = function(b, bar, bo) b._boundBar = bar; b._boundBarOpts = bo end
			btn.SetDurationText = function(b, fs, po) b._boundDurFS = fs; b._boundPan = po end
			btn.SetApplicationCount = function(b, fs, ao) b._boundAppFS = fs; b._boundAppOpts = ao end
			btn.SetApplicationBar = function(b, sb, bo) b._boundAppBar = sb; b._boundAppBarOpts = bo end
			btn.SetSpellName = function(b, fs) b._boundNameFS = fs end
			btn.SetMouseClickEnabled = function(b, v) b._mouseClick = v end
			btn.EnableMouseMotion = function(b, v) b._mouseMotion = v end
			btn.SetHideTooltipInCombat = function() end
			if opts and opts.initializeFrame then opts.initializeFrame(btn) end
			createdSlots[key] = { container = s, filter = filter, opts = opts, btn = btn }
			return btn
		end
		f.AddAuraGroup = function(s, key, filter, opts)
			local btn = origCreateFrame("Frame", nil, s)
			btn.SetAllPoints = function(b, tgt) b._allPointsTarget = tgt or s; b._pts = { { "ALLPOINTS", b._allPointsTarget } } end
			btn.ClearAllPoints = function(b) b._pts = {}; b._allPointsTarget = nil end
			btn.SetPoint = function(b, ...) b._pts = b._pts or {}; b._pts[#b._pts + 1] = { ... } end
			btn.SetSize = function(b, w, h) b._w = w; b._h = h end
			btn.SetFrameLevel = function(b, lvl) b._lvl = lvl end
			btn.GetFrameLevel = function(b) return b._lvl or s:GetFrameLevel() or 1 end
			btn.SetIcon = function(b, tex) b._boundIcon = tex end
			btn.SetDurationCooldown = function(b, cd) b._boundCD = cd end
			btn.SetDurationBar = function(b, bar, bo) b._boundBar = bar; b._boundBarOpts = bo end
			btn.SetDurationText = function(b, fs, po) b._boundDurFS = fs; b._boundPan = po end
			btn.SetApplicationCount = function(b, fs, ao) b._boundAppFS = fs; b._boundAppOpts = ao end
			btn.SetSpellName = function(b, fs) b._boundNameFS = fs end
			btn.SetMouseClickEnabled = function() end
			btn.EnableMouseMotion = function() end
			btn.SetHideTooltipInCombat = function() end
			if opts and opts.initializeFrame then opts.initializeFrame(btn) end
			multiGroups[key] = { container = s, filter = filter, opts = opts, btn = btn, enabled = true }
			return btn
		end
		f.SetAuraGroupEnabled = function(s, key, en)
			groupDisabledCalls[#groupDisabledCalls + 1] = { key = key, enabled = en }
			if multiGroups[key] then multiGroups[key].enabled = en end
		end
	end
	return f
end

local ns = {}
local function loadManifest(toc)
	local f = assert(io.open(toc, "rb"))
	local txt = f:read("*a"); f:close()
	local dir = toc:match("^(.*/)")
	local function scan(src, d)
		for list in src:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
			for variable in list:gmatch("[%w_]+") do mock.saved[variable] = true end
		end
		for line in src:gmatch("[^\r\n]+") do
			local e = line:match("^%s*([%w%._/\\%-]+)%s*$")
			if e and not line:match("^%s*#") then
				local p = d .. e:gsub("\\", "/")
				if p:sub(-4) == ".lua" then assert(loadfile(p))("AzerothRoute", ns)
				elseif p:sub(-4) == ".xml" then
					local xf = assert(io.open(p, "rb")); local x = xf:read("*a"); xf:close()
					for s in x:gmatch('<Script file="([^"]+)"') do
						assert(loadfile(p:match("^(.*/)") .. s:gsub("\\", "/")))("AzerothRoute", ns)
					end
				end
			end
		end
	end
	scan(txt, dir)
end
_G.UIParent.SetSize = function(s, w, h) s._w = w; s._h = h end
_G.UIParent.GetWidth = function(s) return s._w or 1920 end
_G.UIParent.GetHeight = function(s) return s._h or 1080 end
_G.UIParent:SetSize(1920, 1080)

loadManifest(root .. "/AzerothRoute/AzerothRoute.toc")
ns.Compat = ns.Compat or {}
ns.Compat.TalentConfigs = function() return { 9001 } end

mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
ns.UI = ns.UI or {}
ns.UI.LoadOptions = function()
	if not ns.UI.Options then loadManifest(root .. "/AzerothRoute_Options/AzerothRoute_Options.toc") end
	return true
end
strictFontGuard = true

local AE = assert(ns.AuraEngine)
local SI = assert(ns.AuraSpellIndex)
local CC = assert(ns.CombatCore)
local AStr = assert(ns.AuraStrings)
local WAI = assert(ns.AuraWAImport)

local function findItemByName(name)
	for _, it in ipairs(AE.GetItems()) do
		if it.name == name and (not it.classOnly or it.classOnly == currentClass.tok) then
			return AE._itemFrame(it.id), it
		end
	end
	return nil, nil
end

local function findVisualTree(rootFrame)
	local out = {}
	local function walk(fr)
		out[#out + 1] = fr
		for _, ch in ipairs(fr._children or {}) do walk(ch) end
	end
	if rootFrame then walk(rootFrame) end
	return out
end

-- 1. All 9 Class Kits load 7 hierarchical groups (1 parent + 6 child zones), preserve coexistence & custom items
local customGrp = AE.SaveGroup({ id = "grp_user_custom", name = "My Custom", grow = "RIGHT" })
local customItem = AE.SaveItem({ name = "My Custom Buff", query = "1459", trigger = "buff", group = customGrp.id })
assert(customGrp and customItem, "custom fixture creation failed")
AE.SetEnabled(false)

local allClasses = {
	{ tok = "WARRIOR", name = "Warrior", id = 1 },
	{ tok = "PALADIN", name = "Paladin", id = 2 },
	{ tok = "HUNTER",  name = "Hunter",  id = 3 },
	{ tok = "ROGUE",   name = "Rogue",   id = 4 },
	{ tok = "PRIEST",  name = "Priest",  id = 5 },
	{ tok = "SHAMAN",  name = "Shaman",  id = 7 },
	{ tok = "MAGE",    name = "Mage",    id = 8 },
	{ tok = "WARLOCK", name = "Warlock", id = 9 },
	{ tok = "DRUID",   name = "Druid",   id = 11 },
}

local subZones = { "buffs", "target", "primary", "bars", "secondary", "procs" }
for _, cls in ipairs(allClasses) do
	currentClass = cls
	local nItems, nGroups = AE.LoadClassKit(cls.tok, true)
	assert(AE.IsEnabled() == true, cls.tok .. ": LoadClassKit must auto-enable Aura Studio")
	assert(nGroups == 7 and nItems >= 20, cls.tok .. ": kit must load 7 hierarchical groups and >= 20 items")
	local parentID = "grp_kit_" .. cls.tok:lower()
	local parentGrp = AE.GetGroup(parentID)
	assert(parentGrp and parentGrp.parent == "" and parentGrp.classOnly == cls.tok, cls.tok .. ": missing parent group " .. parentID)
	local kids = AE.GetChildGroups(parentID)
	assert(#kids == 6, cls.tok .. ": expected 6 child subgroups under " .. parentID)
	for _, z in ipairs(subZones) do
		local sg = AE.GetGroup(parentID .. "_" .. z)
		assert(sg and sg.parent == parentID and sg.classOnly == cls.tok, cls.tok .. ": missing child subgroup " .. z)
	end
	assert(AE.GetGroup("grp_user_custom"), cls.tok .. ": replaceExisting=true must preserve user custom groups")
	assert(AE.GetItem(customItem.id), cls.tok .. ": replaceExisting=true must preserve user custom auras")
end

-- Coexistence: Hunter + Paladin kits coexist, only current class renders active nodes
assert(AE.GetGroup("grp_kit_hunter") and AE.GetGroup("grp_kit_hunter_primary"), "Hunter kit must coexist after loading other classes")
assert(AE.GetGroup("grp_kit_paladin") and AE.GetGroup("grp_kit_paladin_primary"), "Paladin kit must coexist")
currentClass = { tok = "HUNTER", name = "Hunter", id = 3 }
AE._rebuildAll()
assert(findItemByName("Aimed Shot") ~= nil and findItemByName("Judgement") == nil,
	"Hunter character must build Hunter frames and skip Paladin frames")

-- Legacy flat kit cleanup + Cascade DeleteGroup("grp_kit_paladin", true)
currentClass = { tok = "PALADIN", name = "Paladin", id = 2 }
AE.SaveGroup({ id = "grp_kit_buffs", name = "Old Flat Buffs" })
AE.SaveGroup({ id = "grp_kit_primary", name = "Old Flat Primary" })
AE.SaveItem({ id = "legacy_flat_1", name = "Legacy", query = "20271", group = "grp_kit_buffs" })
AE.LoadClassKit("PALADIN", true)
assert(AE.GetGroup("grp_kit_buffs") == nil and AE.GetGroup("grp_kit_primary") == nil and AE.GetItem("legacy_flat_1") == nil,
	"LoadClassKit must clean up legacy flat grp_kit_* groups without touching other classes")
assert(AE.GetGroup("grp_kit_hunter") and AE.GetGroup("grp_user_custom"),
	"legacy cleanup must preserve Hunter kit and custom groups")

assert(AE.DeleteGroup("grp_kit_paladin", true) == true, "cascade delete of parent folder must succeed")
assert(AE.GetGroup("grp_kit_paladin") == nil and AE.GetGroup("grp_kit_paladin_primary") == nil,
	"cascade DeleteGroup must remove parent and all 6 child subgroups")
assert(AE.GetGroup("grp_kit_hunter") and findItemByName("Judgement") == nil,
	"cascade DeleteGroup(grp_kit_paladin, true) must remove Paladin items while keeping Hunter intact")

-- 2. Paladin Ret vs Prot vs Holy live spec adaptation + multi-rank Exorcism (Rank 6 = 10314 matches knownSpellID = 879)
currentClass = { tok = "PALADIN", name = "Paladin", id = 2 }
knownSpells = { [20271] = true, [679] = true, [26573] = true, [10314] = true, [24275] = true }
spellbookItems = {
	{ itemType = 1, spellID = 20271, name = "Judgement" },
	{ itemType = 1, spellID = 679,   name = "Holy Strike" },
	{ itemType = 1, spellID = 26573, name = "Consecration" },
	{ itemType = 1, spellID = 10314, name = "Exorcism" },
	{ itemType = 1, spellID = 24275, name = "Hammer of Wrath" },
}
traitsCols = { 0, 0, 31 }
AE.LoadClassKit("PALADIN", true)
mock:Fire("SPELLS_CHANGED")

assert(AE.DetectPlayerSpec() == "retribution", "C_Traits col 3 must detect retribution, got " .. tostring(AE.DetectPlayerSpec()))
assert(SI.IsSpellKnownAnyRank(879) == true, "Exorcism rank 6 (10314) must match knownSpellID 879")
assert(SI.IsSpellKnownAnyRank(879, true) == false, "exactOnly=true must reject rank 1 when only rank 6 is known")

local exoF = findItemByName("Exorcism")
local hsF = findItemByName("Holy Shield")
local shockF = findItemByName("Holy Shock")
assert(exoF and exoF:IsShown(), "Retribution Paladin must show Exorcism")
assert(hsF and not hsF:IsShown(), "Retribution Paladin without Holy Shield must hide Holy Shield")
assert(shockF and not shockF:IsShown(), "Retribution Paladin without Holy Shock must hide Holy Shock")

-- Switch to Protection
traitsCols = { 0, 31, 0 }
knownSpells[20925] = true
spellbookItems[#spellbookItems + 1] = { itemType = 1, spellID = 20925, name = "Holy Shield" }
mock:Fire("ACTIVE_TALENT_GROUP_CHANGED")
mock:Fire("SPELLS_CHANGED")
assert(AE.DetectPlayerSpec() == "protection", "C_Traits col 2 must detect protection")
hsF = findItemByName("Holy Shield")
assert(hsF and hsF:IsShown(), "Protection Paladin learning Holy Shield must show Holy Shield")

-- Switch to Holy
traitsCols = { 31, 0, 0 }
knownSpells[1311606] = true
spellbookItems[#spellbookItems + 1] = { itemType = 1, spellID = 1311606, name = "Holy Shock" }
mock:Fire("TRAIT_CONFIG_UPDATED")
mock:Fire("SPELLS_CHANGED")
assert(AE.DetectPlayerSpec() == "holy", "C_Traits col 1 must detect holy")
shockF = findItemByName("Holy Shock")
assert(shockF and shockF:IsShown(), "Holy Paladin learning Holy Shock must show Holy Shock")

-- 3. Warrior Battle (1) / Defensive (2) / Berserker (3) OOC + IN COMBAT + IsCurrentSpell queued glow
currentClass = { tok = "WARRIOR", name = "Warrior", id = 1 }
knownSpells = { [100] = true, [20252] = true, [355] = true, [78] = true, [12294] = true }
spellbookItems = {
	{ itemType = 1, spellID = 100,   name = "Charge" },
	{ itemType = 1, spellID = 20252, name = "Intercept" },
	{ itemType = 1, spellID = 355,   name = "Taunt" },
	{ itemType = 1, spellID = 78,    name = "Heroic Strike" },
	{ itemType = 1, spellID = 12294, name = "Mortal Strike" },
}
stance = 1
AE.LoadClassKit("WARRIOR", true)
mock:Fire("SPELLS_CHANGED")
local chgF = findItemByName("Charge")
local intF = findItemByName("Intercept")
local tauntF = findItemByName("Taunt")
assert(chgF:IsShown() and not intF:IsShown() and not tauntF:IsShown(), "Battle stance must show Charge and hide Intercept/Taunt")

stance = 2
mock:Fire("UPDATE_SHAPESHIFT_FORM")
chgF = findItemByName("Charge"); intF = findItemByName("Intercept"); tauntF = findItemByName("Taunt")
assert(not chgF:IsShown() and not intF:IsShown() and tauntF:IsShown(), "Defensive stance OOC must show Taunt")

inCombat = true
mock:Fire("PLAYER_REGEN_DISABLED")
stance = 3
mock:Fire("UPDATE_SHAPESHIFT_FORM")
assert(not chgF:IsShown() and intF:IsShown() and not tauntF:IsShown(), "Berserker stance IN COMBAT must show Intercept immediately")

-- Queued Action glow via IsCurrentSpell
local heroF = findItemByName("Heroic Strike")
currentSpells[78] = true
mock:Fire("CURRENT_SPELL_CAST_CHANGED")
local heroGlowFound = false
for _, ch in ipairs(findVisualTree(heroF)) do
	if CC.Glow.IsShown(ch) then heroGlowFound = true break end
end
assert(heroGlowFound, "IsCurrentSpell queued swing must light Heroic Strike border glow")
currentSpells[78] = nil
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")

-- 4. Druid Caster / Bear (slot 1 -> 5487) / Cat (slot 2 -> 768 without Aquatic Form!) + auto-power -1 + Combo Points 4
currentClass = { tok = "DRUID", name = "Druid", id = 11 }
knownSpells = { [8921] = true, [1079] = true, [407995] = true }
spellbookItems = {
	{ itemType = 1, spellID = 8921,   name = "Moonfire" },
	{ itemType = 1, spellID = 1079,   name = "Rip" },
	{ itemType = 1, spellID = 407995, name = "Primal Bite" },
}
formInfoMap = { [1] = 5487, [2] = 768 }
stance = 0; unitPowerTypeVal = 0
AE.LoadClassKit("DRUID", true)
mock:Fire("SPELLS_CHANGED")

local mfF = findItemByName("Moonfire")
local ripF = findItemByName("Rip")
local pbF = findItemByName("Primal Bite")
local cpF = findItemByName("Combo Points")
local smF = findItemByName("Shift Mana")
local pwrF = findItemByName("Power")
assert(mfF:IsShown() and not ripF:IsShown() and not pbF:IsShown() and not cpF:IsShown() and not smF:IsShown(),
	"Druid caster form must show Moonfire and hide Bear/Cat/Shift Mana/Combo Points")

local function findBar(fr)
	for _, ch in ipairs(findVisualTree(fr)) do
		if ch.GetObjectType and ch:GetObjectType() == "StatusBar" then return ch end
	end
end
stance = 1; unitPowerTypeVal = 1
mock:Fire("UPDATE_SHAPESHIFT_FORM")
mock:Fire("UNIT_DISPLAYPOWER", "player")
assert(not findItemByName("Moonfire"):IsShown() and findItemByName("Primal Bite"):IsShown() and findItemByName("Shift Mana"):IsShown() and not findItemByName("Combo Points"):IsShown(),
	"Druid Bear form must show Primal Bite + Shift Mana and hide Moonfire + Combo Points")
local bearBar = findBar(findItemByName("Power"))
assert(bearBar and bearBar._barColor and bearBar._barColor[1] > 0.8 and bearBar._barColor[2] < 0.3,
	"powerType=-1 in Bear form must apply Rage red color")

stance = 2; unitPowerTypeVal = 3
mock:Fire("UPDATE_SHAPESHIFT_FORM")
mock:Fire("UNIT_DISPLAYPOWER", "player")
assert(not findItemByName("Moonfire"):IsShown() and findItemByName("Rip"):IsShown()
	and findItemByName("Combo Points"):IsShown() and findItemByName("Shift Mana"):IsShown(),
	"Low-level Druid Cat at slot 2 (no Aquatic Form) must resolve semantic cat and show Rip/Combo/Shift Mana")
local catBar = findBar(findItemByName("Power"))
assert(catBar and catBar._barColor and catBar._barColor[1] > 0.9 and catBar._barColor[2] > 0.8,
	"powerType=-1 in Cat form must apply Energy yellow color")

-- Hunter Pet bar gating (UnitExists("pet") false -> hidden, true + UNIT_PET -> shown)
stance = 0; formInfoMap = {}; unitPowerTypeVal = 0
currentClass = { tok = "HUNTER", name = "Hunter", id = 3 }
knownSpells = { [19434] = true }
spellbookItems = { { itemType = 1, spellID = 19434, name = "Aimed Shot" } }
hasPet = false
AE.LoadClassKit("HUNTER", true)
mock:Fire("SPELLS_CHANGED")
assert(not findItemByName("Pet Focus"):IsShown(), "Pet Focus bar must stay hidden when no pet exists")
hasPet = true
mock:Fire("UNIT_PET", "player")
assert(findItemByName("Pet Focus"):IsShown(), "Pet Focus bar must show after UNIT_PET when pet exists")

-- 5. raceOnly filtering (Scourge vs Human)
currentRace = { name = "Human", tok = "Human" }
AE.SetEnabled(true)
local undeadItem = AE.SaveItem({ name = "WotF Test", query = "7744", trigger = "cooldown", raceOnly = "Scourge" })
local allianceItem = AE.SaveItem({ name = "HumanOrDwarf", query = "20594", trigger = "cooldown", raceOnly = "Human, Dwarf" })
assert(not AE._itemFrame(undeadItem.id):IsShown(), "Human must hide raceOnly=Scourge aura")
assert(AE._itemFrame(allianceItem.id):IsShown(), "Human must show raceOnly='Human, Dwarf' aura")
currentRace = { name = "Undead", tok = "Scourge" }
AE._rebuildAll()
assert(AE._itemFrame(undeadItem.id):IsShown(), "Undead/Scourge must show raceOnly=Scourge aura")
assert(not AE._itemFrame(allianceItem.id):IsShown(), "Undead/Scourge must hide raceOnly='Human, Dwarf' aura")

-- 6. Hybrid cooldown_aura (base cooldown visual: swipe, text, desat, OOM blue, secret range red + elevated AddAuraSlot overlay)
knownSpells[20925] = true
cooldownState[20925] = { startTime = 995, duration = 10, isActive = true }
usableState[20925] = { false, false }
rangeState[20925] = true
createdSlots = {}
local hyb = AE.SaveItem({
	name = "Hybrid Test", query = "20925", trigger = "cooldown_aura",
	auraQuery = "20925; 20927; 20928", auraUnit = "player", rangeCheck = true, queuedCheck = true,
})
local hybF = AE._itemFrame(hyb.id)
assert(hybF, "cooldown_aura item must build host frame")
local slot = createdSlots["studio_" .. hyb.id]
assert(slot and slot.opts and slot.opts.candidateFilters and slot.opts.candidateFilters.includeSpellIDs[20927] == true,
	"cooldown_aura must bind native AddAuraSlot with all auraQuery spellIDs")
assert(slot.container:GetFrameLevel() >= hybF:GetFrameLevel() + 8,
	"cooldown_aura native overlay container must elevate above base cooldown frame")

local cdFound, iconTex
for _, ch in ipairs(findVisualTree(hybF)) do
	if ch._cd and ch._cd[2] == 10 then cdFound = ch._cd end
	for _, tex in ipairs(ch._textures or {}) do
		if tex._desat ~= nil then iconTex = tex end
	end
end
assert(cdFound, "cooldown_aura base visual must update cooldown swipe")
assert(iconTex and iconTex._desat == true, "cooldown_aura base icon must desaturate on active cooldown")

-- OOM blue tint & secret-safe out-of-range red tint
usableState[20925] = { false, true }
mock:Fire("SPELL_UPDATE_USABLE")
assert(iconTex._vc and iconTex._vc[3] == 1.0 and iconTex._vc[1] < 0.5, "OOM state must tint cooldown_aura icon blue")

rangeState[20925] = secretVal
mock:Fire("SPELL_UPDATE_USABLE")
assert(iconTex._vcBool and iconTex._vcBool.b == secretVal and iconTex._vcBool.cF and iconTex._vcBool.cF.r > 0.9,
	"secret IsSpellInRange must route through SetVertexColorFromBoolean without crashing")

-- 7. multiSlot AddAuraGroup + no SetAllPoints + SetAuraGroupEnabled(false) on teardown
multiGroups = {}; groupDisabledCalls = {}
local mItem = AE.SaveItem({
	name = "Multi Strip Test", query = "20375; 21082; 20154", trigger = "buff", unit = "player",
	multiSlot = true, maxSlots = 7, size = 28, iconHeight = 28,
})
local mg = multiGroups["multi_" .. mItem.id]
assert(mg and mg.opts and mg.opts.maxFrameCount == 7, "multiSlot must create native AddAuraGroup with maxFrameCount=7")
assert(mg.btn._allPointsTarget == nil and mg.btn._w == 28, "multiSlot initializeFrame must size button directly and never SetAllPoints(host)")
assert(mg.opts.candidateFilters.includeSpellIDs[20375] == true and mg.opts.candidateFilters.includeSpellIDs[21082] == true,
	"multiSlot must include semicolon-separated spell IDs")

AE.SetEnabled(false)
local sawDisable = false
for _, call in ipairs(groupDisabledCalls) do
	if call.key == "multi_" .. mItem.id and call.enabled == false then sawDisable = true break end
end
assert(sawDisable, "teardown must call SetAuraGroupEnabled(multi_<id>, false)")
AE.SetEnabled(true)

-- 8. Upgraded AuraWAImport (!WA:2!) + !AR1: round-trip of all new adaptive fields
local LD = LibStub("LibDeflate")
local LS = LibStub("LibSerialize")
local waPayload = {
	m = "d",
	v = 2000,
	s = "5.0.0",
	d = {
		id = "WA2 Adaptive Kit",
		regionType = "dynamicgroup",
		grow = "CUSTOM",
		space = 4,
		controlledChildren = { "Empty Spacer", "WA2 Hybrid Icon" },
	},
	c = {
		{ id = "Empty Spacer", regionType = "empty" },
		{
			id = "WA2 Hybrid Icon",
			regionType = "icon",
			width = 40, height = 38, cooldown = true,
			triggers = {
				activeTriggerMode = -10,
				[1] = { trigger = { type = "secretAura", unit = "player", auranames = { "20925", "20927" }, useName = true } },
				[2] = { trigger = { type = "spell", event = "Cooldown Progress (Spell)", spellName = 20925, use_exact_spellName = true } },
				[3] = { trigger = { type = "spell", event = "Queued Action", spellName = 78 } },
			},
			load = {
				use_spellknown = true,
				spellknown = 879,
				use_exact_spellknown = false,
				use_race = true,
				race = { single = "Human" },
				use_stance = false,
				stance = { multi = { ["1"] = true, ["3"] = true } },
			},
		},
	},
}
local waStr = "!WA:2!" .. LD:EncodeForPrint(LD:CompressDeflate(LS:SerializeEx({ errorOnUnserializableType = false }, waPayload)))
local okWA, resWA, errWA = WAI.Import(waStr)
assert(okWA and resWA, "WA2 import failed: " .. tostring(errWA))
assert(resWA.count == 1, "empty region must be skipped so exactly 1 item imports, got " .. tostring(resWA.count))
local waGrp = AE.GetGroup(resWA.groupIDs[1])
assert(waGrp and waGrp.grow == "CENTER_H", "grow=CUSTOM must map to CENTER_H")
local waItem = AE.GetItem(resWA.itemIDs[1])
assert(waItem.trigger == "cooldown_aura" and waItem.query == "20925" and waItem.exactID == true,
	"hybrid secretAura+CD must upgrade to cooldown_aura with spell query and exactID")
assert(waItem.auraQuery:find("20925", 1, true) and waItem.auraQuery:find("20927", 1, true),
	"hybrid trigger must retain auraQuery IDs")
assert(waItem.queuedCheck == true, "Queued Action trigger must set queuedCheck=true")
assert(waItem.knownSpellID == 879 and waItem.exactKnown == false, "use_spellknown must map knownSpellID/exactKnown")
assert(waItem.raceOnly == "Human", "use_race must map raceOnly")
assert(waItem.stances == "1,3", "use_stance=false multi must map stances='1,3'")

-- !AR1: round-trip for all new adaptive fields
local rtGrp = AE.SaveGroup({ id = "grp_rt_test", name = "RT Adaptive", grow = "CENTER_H" })
local rtOrig = AE.SaveItem({
	name = "RT Hybrid",
	query = "20925",
	trigger = "cooldown_aura",
	unit = "player",
	knownSpellID = 879,
	notKnownSpellID = 99999,
	exactKnown = true,
	raceOnly = "Human,Dwarf",
	stances = "1,2",
	queuedCheck = true,
	auraQuery = "20925; 20927",
	auraUnit = "target",
	auraOnlyMine = true,
	auraDebuff = true,
	activeBorderColor = { 0.3, 0.9, 1.0, 1 },
	group = rtGrp.id,
})
local rtMulti = AE.SaveItem({
	name = "RT Multi",
	query = "20375; 21082",
	trigger = "buff",
	multiSlot = true,
	maxSlots = 9,
	group = rtGrp.id,
})
local rtAutoPower = AE.SaveItem({
	name = "RT AutoPower",
	query = "Power",
	trigger = "power",
	display = "bar",
	powerType = -1,
	group = rtGrp.id,
})
local exported, expCount = AStr.ExportGroup(rtGrp.id)
assert(exported and expCount == 3, "ExportGroup must export all 3 round-trip items")
AE.DeleteGroup(rtGrp.id, true)
local okRT, resRT, errRT = AStr.Import(exported)
assert(okRT and resRT and resRT.count == 3, "!AR1: re-import failed: " .. tostring(errRT))

local byName = {}
for _, id in ipairs(resRT.itemIDs) do
	local it = AE.GetItem(id)
	byName[it.name] = it
end
local rH = assert(byName["RT Hybrid"])
assert(rH.trigger == "cooldown_aura" and rH.knownSpellID == 879 and rH.notKnownSpellID == 99999
	and rH.exactKnown == true and rH.raceOnly == "Human,Dwarf" and rH.stances == "1,2"
	and rH.queuedCheck == true and rH.auraQuery == "20925; 20927" and rH.auraUnit == "target"
	and rH.auraOnlyMine == true and rH.auraDebuff == true
	and rH.activeBorderColor and math.abs(rH.activeBorderColor[1] - 0.3) < 0.01,
	"!AR1: round-trip must preserve all cooldown_aura & adaptive load fields")

local rM = assert(byName["RT Multi"])
assert(rM.multiSlot == true and rM.maxSlots == 9, "!AR1: round-trip must preserve multiSlot and maxSlots")

local rP = assert(byName["RT AutoPower"])
assert(rP.powerType == -1, "!AR1: round-trip must preserve powerType=-1")

-- 9. Clean Movers sizing/hiding, Category Filter Bar & AuraStudio 3-level Hierarchy Tree UI
do
	ns.UI = ns.UI or {}
	ns.UI.LoadOptions = function()
		if not ns.UI.Options then loadManifest(root .. "/AzerothRoute_Options/AzerothRoute_Options.toc") end
		return true
	end
	AE.DeleteGroup("grp_kit_hunter", true)
	AE.DeleteGroup("grp_kit_paladin", true)
	currentClass = { tok = "HUNTER", name = "Hunter", id = 3 }
	AE.LoadClassKit("HUNTER", true)
	currentClass = { tok = "PALADIN", name = "Paladin", id = 2 }
	AE.LoadClassKit("PALADIN", true)

	ns.UI.LoadOptions()
	local M = assert(ns.Movers)
	local palPriMover = assert(M.Spec("aura_grp_grp_kit_paladin_primary"), "missing Paladin primary mover")
	local palParentMover = assert(M.Spec("aura_grp_grp_kit_paladin"), "missing Paladin parent mover")
	local hunPriMover = assert(M.Spec("aura_grp_grp_kit_hunter_primary"), "missing Hunter primary mover")
	local emptyDefMover = M.Spec("aura_grp_grp_buffs")
	assert(palPriMover.enabled() == true and palPriMover.category == "auras" and palPriMover.settings == "auraStudio.enabled",
		"Paladin active subgroup mover must be enabled in auras category with valid settings key")
	assert(palParentMover.enabled() == false, "pure parent kit folder must never appear as a mover box")
	assert(hunPriMover.enabled() == false, "other class kit movers must stay disabled on Paladin")
	assert(not emptyDefMover or emptyDefMover.enabled() == false, "empty default group movers must stay disabled")
	local palBuffSpec = assert(M.Spec("aura_grp_grp_kit_paladin_buffs"))
	local bw, bh = palBuffSpec.size()
	assert(bw >= 150 and bh >= 24, ("Active Buffs strip mover size must not be 1x1, got %dx%d"):format(bw, bh))

	-- Movers Category filtering across auras / units / guide / alerts / all
	ns.Set("unitFrames.mainEnabled", true)
	ns.Set("nav.arrow", true)
	M.Unlock()
	assert(M.Category() == "all", "plain Unlock must default to all category")
	assert(M.Box("uf_player"):IsShown() and M.Box("arrow"):IsShown() and M.Box("aura_grp_grp_kit_paladin_primary"):IsShown(),
		"all category must show units, guide arrow and active aura kit movers")

	M.SetCategory("auras")
	assert(M.Category() == "auras")
	assert(not M.Box("uf_player"):IsShown() and not M.Box("arrow"):IsShown() and M.Box("aura_grp_grp_kit_paladin_primary"):IsShown(),
		"auras category must hide unit/guide boxes and keep active aura groups shown")
	assert(M.Box("aura_grp_grp_kit_paladin") == nil or not M.Box("aura_grp_grp_kit_paladin"):IsShown(),
		"pure parent folder must stay hidden in Movers")
	assert(M.Box("aura_grp_grp_kit_hunter_primary") == nil or not M.Box("aura_grp_grp_kit_hunter_primary"):IsShown(),
		"wrong class kit boxes must stay hidden in Movers")

	M.SetCategory("units")
	assert(M.Box("uf_player"):IsShown() and not M.Box("aura_grp_grp_kit_paladin_primary"):IsShown(),
		"units category must show unit frames and hide aura groups")

	M.SetCategory("guide")
	assert(M.Box("arrow"):IsShown() and not M.Box("uf_player"):IsShown() and not M.Box("aura_grp_grp_kit_paladin_primary"):IsShown(),
		"guide category must show guide/quest frames only")

	M.SetCategory("alerts")
	assert(not M.Box("uf_player"):IsShown() and not M.Box("aura_grp_grp_kit_paladin_primary"):IsShown(),
		"alerts category must filter out non-alert frames")
	M.Lock()
	assert(M.Category() == "all", "Lock must reset Movers category back to all")

	-- Open AuraStudio, test Kit reload UI, Hierarchy Tree, MoveBtn & MoveItemBtn
	ns.RunCommand("auras")
	local O = assert(ns.UI.Options)
	local AS = assert(ns.UI.AuraStudio)
	local v = assert(AS.view)
	v.LoadKitBtn:Click("LeftButton")
	if v.LoadKitBtn.psArmed then v.LoadKitBtn:Click("LeftButton") end -- the kit is loaded already: it asks

	local hunParentHdr, palParentHdr, palPriHdr, palBarsHdr
	for _, hb in ipairs(v.TreeHeaderBtns or {}) do
		if hb:IsShown() then
			if hb._groupID == "grp_kit_hunter" then hunParentHdr = hb
			elseif hb._groupID == "grp_kit_paladin" then palParentHdr = hb
			elseif hb._groupID == "grp_kit_paladin_primary" then palPriHdr = hb
			elseif hb._groupID == "grp_kit_paladin_bars" then palBarsHdr = hb end
		end
	end
	assert(palParentHdr and palParentHdr._isExpanded == true, "Paladin parent kit folder must start expanded")
	assert(palPriHdr and palPriHdr._isExpanded == true, "Paladin primary subgroup must start expanded")
	assert(palBarsHdr and palBarsHdr._isExpanded == false, "non-selected Paladin child subgroup must start collapsed")
	assert(hunParentHdr and hunParentHdr._isExpanded == false, "Hunter parent kit must start collapsed on Paladin")
	assert(v.TreeRows[1]:IsShown() and v.TreeRows[1]:GetHeight() == 36, "tree rows must use 36px height to prevent text overlap")

	-- Click header to toggle expand/collapse on child subgroup
	palBarsHdr:Click("LeftButton")
	assert(palBarsHdr._isExpanded == true, "clicking collapsed child header must expand it")

	-- MoveBtn hides Options and opens Movers filtered to auras; Lock brings Options back
	assert(O.frame:IsShown(), "Options frame must be visible before clicking MoveBtn")
	v.MoveBtn:Click("LeftButton")
	assert(M.IsUnlocked() and M.Category() == "auras" and not O.frame:IsShown(),
		"AuraStudio MoveBtn must hide Options and open Movers in auras category")
	M.Lock()
	assert(O.frame:IsShown(), "closing Movers must restore Options frame")

	-- MoveItemBtn selects and focuses the item's aura_grp_* mover
	AS.Select(assert(AS.SelectedID()))
	v.MoveItemBtn:Click("LeftButton")
	assert(M.IsUnlocked() and M.Category() == "auras" and M.Selected() == "aura_grp_grp_kit_paladin_primary",
		"MoveItemBtn must select aura_grp_grp_kit_paladin_primary in auras category, got " .. tostring(M.Selected()))
	M.Lock()
end

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_class_kits_check: 9 Class Kits (7-group hierarchy + class coexistence), Movers categories, Tree UI, C_Traits & multi-rank, OOC/combat stances, Druid forms/auto-power, Pet gating, raceOnly, cooldown_aura, multiSlot, !WA:2! & !AR1: round-trip passed")
