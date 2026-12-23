-- Verifies Aura Engine v2 features: 10 triggers, 5 displays (incl. Proc Overlays & pips),
-- castSignal stack detection, Pandemic curves, AddAuraGroup missing clip, always mode, gates,
-- 4 glow styles, load conditions, dynamic collapse/GRID, 27-spec Forever templates & !AR1: share.
local root = "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.class = "MAGE"

local inCombat = false
local playerSpecIdx = 1
local knownSpells = { [12042] = true }
local inInst, instType = false, "none"
local stance = 0
local spellCosts = { [400574] = 100 }
local spellCastTimes = { [403] = 2500 }
local spellPower = 60
local spellPowerMax = 100
local unitHP = 80
local unitHPMax = 100
local inRangeVal = true
local usableVal = true
local playedSounds = {}
local clipTemplatesUsed = {}
local groupSlots = {}

_G.InCombatLockdown = function() return inCombat end
_G.UnitAffectingCombat = function() return inCombat end
_G.UnitClass = function() return "Mage", "MAGE", 8 end
_G.GetPrimaryTalentTree = function() return playerSpecIdx end
_G.IsPlayerSpell = function(id) return knownSpells[id] == true end
_G.IsSpellKnown = function(id) return knownSpells[id] == true end
_G.IsInInstance = function() return inInst, instType end
_G.GetShapeshiftForm = function() return stance end
_G.UnitPower = function() return spellPower end
_G.UnitPowerMax = function() return spellPowerMax end
_G.UnitHealth = function() return unitHP end
_G.UnitHealthMax = function() return unitHPMax end
_G.GetItemCooldown = function(id) return id == 5512 and 100 or 0, id == 5512 and 60 or 0 end
_G.PlaySound = function(kit) playedSounds[#playedSounds + 1] = kit end

local secretVal = {}
_G.issecretvalue = function(v) return v == secretVal end
_G.canaccessvalue = function(v) return v ~= secretVal end

_G.Enum = {
	LuaCurveType = { Step = 0, Linear = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	NumericRuleFormatRounding = { Down = 0 },
	DurationTextBindingProperty = { RemainingDuration = 1 },
}

_G.CreateColor = function(r, g, b, a)
	return { r = r, g = g, b = b, a = a or 1, GetRGB = function(self) return self.r, self.g, self.b end }
end

local createdColorCurves = {}
local createdFormatters = {}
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
		createdColorCurves[#createdColorCurves + 1] = c
		return c
	end,
}
_G.C_StringUtil = {
	CreateNumericRuleFormatter = function(...)
		assert(select("#", ...) == 0, "Forever 16001 CreateNumericRuleFormatter expects 0 arguments")
		local f = {}
		function f:SetBreakpoints(bp) self._breakpoints = bp end
		createdFormatters[#createdFormatters + 1] = f
		return f
	end,
}

_G.C_Spell = {
	GetSpellName = function(id) return "Spell" .. tostring(id) end,
	GetSpellTexture = function(id) return 135000 + (tonumber(id) or 0) end,
	GetSpellPowerCost = function(id) return spellCosts[id] and { { cost = spellCosts[id] } } or nil end,
	IsSpellUsable = function() return usableVal, false end,
	IsSpellInRange = function() return inRangeVal end,
	GetSpellCooldown = function() return { startTime = 0, duration = 0 } end,
	GetSpellCooldownDuration = function() return { dummy = true } end,
}
_G.GetSpellInfo = function(id)
	if spellCastTimes[id] then return "Spell" .. tostring(id), nil, 136048, spellCastTimes[id] end
	return "Spell" .. tostring(id), nil, 135932, 0
end

local strictFontGuard = false
local origCreateFrame = CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
	if template == "DisableUntrustedLayoutScriptsTemplate" then
		clipTemplatesUsed[#clipTemplatesUsed + 1] = template
	end
	local f = origCreateFrame(kind, name, parent, template)
	f._template = template
	local origSetParent = f.SetParent
	f.SetParent = function(s, newParent)
		if s._template == "CustomAuraContainerTemplate" or s._template == "DisableUntrustedLayoutScriptsTemplate"
			or (newParent and newParent._template == "DisableUntrustedLayoutScriptsTemplate")
			or newParent == nil then
			error("Frame:SetParent(): forbidden aspect / nil teardown reparent on " .. tostring(s._template))
		end
		if origSetParent then return origSetParent(s, newParent) end
	end
	f.SetClipsChildren = function(s, v) s._clips = v end
	f.SetSize = function(s, w, h) s._w = w; s._h = h end
	f.GetSize = function(s) return s._w or 100, s._h or 20 end
	f.SetFrameLevel = function(s, lvl) s._lvl = lvl end
	f.GetFrameLevel = function(s) return s._lvl or 1 end
	f.ClearAllPoints = function(s) s._pts = {}; s._allPointsTarget = nil end
	f.SetPoint = function(s, ...) s._pts = s._pts or {}; s._pts[#s._pts + 1] = { ... } end
	f.SetAllPoints = function(s, tgt)
		s._allPointsTarget = tgt or s:GetParent()
		s._pts = s._pts or {}
		s._pts[#s._pts + 1] = { "TOPLEFT", s._allPointsTarget, "TOPLEFT", 0, 0 }
		s._pts[#s._pts + 1] = { "BOTTOMRIGHT", s._allPointsTarget, "BOTTOMRIGHT", 0, 0 }
	end
	f.EnableMouseMotion = function(s, v) s._mouseMotion = v end
	local origCreateFS = f.CreateFontString
	f.CreateFontString = function(s, fsName, layer, inheritsFrom)
		local fs = origCreateFS(s, fsName, layer, inheritsFrom)
		fs._hasFont = (type(inheritsFrom) == "string" and inheritsFrom ~= "")
		local origSetFont = fs.SetFont
		fs.SetFont = function(self, ...)
			self._hasFont = true
			if origSetFont then return origSetFont(self, ...) end
		end
		local origSetFontObj = fs.SetFontObject
		fs.SetFontObject = function(self, ...)
			self._hasFont = true
			if origSetFontObj then return origSetFontObj(self, ...) end
		end
		local origSetText = fs.SetText
		fs.SetText = function(self, txt)
			if strictFontGuard and not self._hasFont then error("FontString:SetText(): Font not set") end
			if origSetText then return origSetText(self, txt) end
		end
		local origSetFmt = fs.SetFormattedText
		fs.SetFormattedText = function(self, fmt, ...)
			if strictFontGuard and not self._hasFont then error("FontString:SetText(): Font not set") end
			if origSetFmt then return origSetFmt(self, fmt, ...) end
		end
		return fs
	end
	if kind == "StatusBar" then
		f.SetMinMaxValues = function(s, lo, hi) s._min, s._max = lo, hi end
		f.GetMinMaxValues = function(s) return s._min or 0, s._max or 1 end
		f.SetValue = function(s, v) s._val = v end
		f.GetValue = function(s) return s._val or 0 end
		f.SetReverseFill = function(s, rev) s._reverseFill = rev end
		f.SetOrientation = function(s, ori) s._orientation = ori end
		f.GetStatusBarTexture = function(s)
			s._fillTex = s._fillTex or origCreateFrame("Frame", nil, s)
			return s._fillTex
		end
	end
	if template == "CustomAuraContainerTemplate" then
		f.SetUnit = function(s, u) s._unit = u end
		f.SetFlowLayoutAxis = function(s, a) s._axis = a end
		f.AddAuraSlot = function(s, key, filter, opts)
			local btn = origCreateFrame("Frame", nil, s)
			btn.SetAllPoints = function(b, tgt) b._allPointsTarget = tgt or s; b._pts = { { "ALLPOINTS", b._allPointsTarget } } end
			btn.ClearAllPoints = function(b) b._pts = {}; b._allPointsTarget = nil end
			btn.SetPoint = function(b, ...) b._pts = b._pts or {}; b._pts[#b._pts + 1] = { ... } end
			btn.SetFrameLevel = function(b, lvl) b._lvl = lvl end
			btn.GetFrameLevel = function(b) return b._lvl or s:GetFrameLevel() or 1 end
			btn.SetIcon = function(b, tex) b._boundIcon = tex end
			btn.SetDurationCooldown = function(b, cd) b._boundCD = cd end
			btn.SetDurationBar = function(b, bar, bo) b._boundBar = bar; b._boundBarOpts = bo end
			btn.SetDurationText = function(b, fs, po) b._boundDurFS = fs; b._boundPan = po end
			btn.SetApplicationCount = function(b, fs, ao) b._boundAppFS = fs; b._boundAppOpts = ao end
			btn.SetApplicationBar = function(b, sb, bo) b._boundAppBar = sb; b._boundAppBarOpts = bo end
			btn.SetSpellName = function(b, fs) b._boundNameFS = fs end
			btn.SetMouseClickEnabled = function() end
			btn.EnableMouseMotion = function() end
			btn.SetHideTooltipInCombat = function() end
			if opts and opts.initializeFrame then opts.initializeFrame(btn) end
			groupSlots[key] = { container = s, filter = filter, opts = opts, btn = btn }
			return btn
		end
		f.AddAuraGroup = function(s, key, filter, opts)
			groupSlots[key] = { container = s, isGroup = true, filter = filter, opts = opts }
			return origCreateFrame("Frame", nil, s)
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
loadManifest(root .. "/AzerothRoute/AzerothRoute.toc")
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)

local AE = assert(ns.AuraEngine)
local CC = assert(ns.CombatCore)
local AStr = assert(ns.AuraStrings)
strictFontGuard = true
AE.SetEnabled(true)

-- 1. All 4 CombatCore glow styles + Pandemic duration options
local h = CreateFrame("Frame", nil, UIParent)
for _, st in ipairs({ "border", "pixel", "autocast", "proc" }) do
	CC.Glow.Show(h, { style = st, color = { 1, 0.5, 0.2, 1 } })
	assert(CC.Glow.IsShown(h) and CC.Glow._getOverlay(h)._style == st, "glow style failed: " .. st)
end
CC.Glow.Hide(h)
assert(not CC.Glow.IsShown(h), "Glow.Hide failed")

local panOpts = CC.CreatePandemicDurationOptions({ 1, 1, 1, 1 }, 5, { 1, 0.2, 0.2, 1 }, 3)
assert(panOpts.pandemicCurve and #panOpts.pandemicCurve._points == 4, "Pandemic ColorCurve must have 4 points")
assert(panOpts.textFormatter._breakpoints and #panOpts.pandemicCurve._points > 0, "NumericRuleFormatter tenths breakpoints required")

-- 2. All 9 classes x (general, procs, 3 specs) templates load cleanly
for cls, buckets in pairs(AE.SPEC_TEMPLATES) do
	assert(buckets.general and #buckets.general >= 2, cls .. " general missing")
	assert(buckets.procs and #buckets.procs >= 1, cls .. " procs missing")
	for _, specKey in ipairs(AE.CLASS_SPECS[cls]) do
		assert(buckets[specKey] and #buckets[specKey] >= 1, cls .. " spec missing: " .. specKey)
		local n = AE.LoadSpecTemplate(cls, specKey, true)
		assert(n >= 1, "LoadSpecTemplate failed for " .. cls .. ":" .. specKey)
	end
end

-- 2b. Ready-made auras for everyone, and of the newer triggers and marks for every class
do
	local NEW = { enchant = true, cast = true, totem = true, swing = true, power = true, health = true }
	for cls, buckets in pairs(AE.SPEC_TEMPLATES) do
		assert(buckets.common == AE.COMMON_TEMPLATES, cls .. " offers what suits every class")
		local own = 0
		for key, bucket in pairs(buckets) do
			assert(#bucket <= 8, cls .. ":" .. key .. " has more entries than the browser has rows")
			for _, tpl in ipairs(bucket) do
				local it = AE.NormalizeItem(tpl)
				assert(it.trigger == tpl.trigger and (not tpl.unit or it.unit == tpl.unit) and (not tpl.marks or it.marks == tpl.marks),
					"a ready-made aura must be saved as it is written: " .. cls .. ":" .. key .. ":" .. tpl.name)
				if key ~= "common" and NEW[tpl.trigger] then own = own + 1 end
			end
		end
		assert(own >= 2, cls .. " must have ready-made auras of its own resources, swings, casts, enchants or totems: " .. own)
	end

	local function load(cls, key, replace)
		local n = AE.LoadSpecTemplate(cls, key, replace)
		return n, AE.GetItems()
	end
	local n, items = load("MAGE", "common", true)
	assert(n == #AE.COMMON_TEMPLATES and #items == n, "each of the common ones is an aura of its own: " .. n)
	assert(load("ROGUE", "common") == 0, "and loading them again adds none")
	local seen = {}
	for _, it in ipairs(items) do
		seen[it.trigger .. ":" .. (it.trigger == "enchant" and it.swingHand or it.unit)] = it
		assert(AE.GetGroup(it.group), "its group must exist: " .. it.group)
	end
	assert(seen["cast:target"].interruptOnly and seen["cast:focus"] and seen["cast:player"], "casts of the target, the focus and mine")
	assert(seen["enchant:main"].mode == "missing_or_expiring" and seen["enchant:off"], "both weapons without their enchant")
	assert(seen["health:target"].marks == "20%", "and the target's health with its mark")

	n, items = load("SHAMAN", "general", true)
	local slots = 0
	for _, it in ipairs(items) do if it.trigger == "totem" then slots = slots + it.totemSlot end end
	assert(slots == 10, "a shaman's four totems, one of each")
	for cls, want in pairs({ ROGUE = "35, 45, 60", WARRIOR = "15, 30" }) do
		n, items = load(cls, "general", true)
		local marks
		for _, it in ipairs(items) do if it.trigger == "power" then marks = it.marks end end
		assert(marks == want, cls .. "'s resource is marked where its abilities cost: " .. tostring(marks))
	end
	ns.Set("auraStudio.groups", {})
end

-- 2c. What measures a resource, a life or a swing has an icon, though it follows no spell
for _, raw in ipairs({ { trigger = "power", powerType = 1 }, { trigger = "power", powerType = 3 }, { trigger = "power", powerType = 4 },
	{ trigger = "health" }, { trigger = "swing" } }) do
	raw.name = "Zzz"
	assert(AE.ResolveItem(AE.NormalizeItem(raw)).icon ~= 134400, raw.trigger .. " must have an icon")
end

-- 3. All 5 displays, 10 triggers, castSignal, overlay + SIDES + pips, StartStackTest, GRID, load conditions
AE.SaveGroup({ id = "grp_grid", name = "Grid Group", grow = "GRID", gridCols = 2, spacing = 4, collapse = true })
ns.Set("auraStudio.items", {
	{ id = "v2_buff", query = "1459", trigger = "buff", unit = "player", display = "icon", mode = "always", pandemic = 5, glow = true, glowStyle = "pixel", group = "grp_grid" },
	{ id = "v2_bar",  query = "589",  trigger = "debuff", unit = "target", onlyMine = true, display = "bar", barReverse = true, bossOnly = true, stealable = true, group = "grp_grid" },
	{ id = "v2_text", query = "403",  trigger = "usable", display = "text", textFormat = "%p (%s)", fontSize = 18, group = "grp_grid" },
	{ id = "v2_ptex", query = "5512", trigger = "item_cd", itemID = 5512, display = "progresstexture", group = "grp_grid" },
	{ id = "v2_miss", query = "168",  trigger = "missing", display = "icon", group = "grp_missing" },
	{
		id = "v2_ov_ab", query = "400573", trigger = "buff", display = "overlay",
		overlayArt = "arc_arcane", overlayPos = "SIDES", overlayScale = 1.2,
		pipStyle = "pip_diamond", pipCount = 4, pipPos = "BOTTOM",
		castSignal = { spell = 400574, perStack = -1, maxStacks = 4 },
		group = "grp_procs",
	},
	{
		id = "v2_ov_mw", query = "408505", trigger = "proc", display = "overlay",
		overlayArt = "lightning_bolt", overlayPos = "BOTTOM",
		pipStyle = "pip_dot", pipCount = 5,
		castSignal = { spell = 403, perStack = 0.2, maxStacks = 5 },
		group = "grp_procs",
	},
	{ id = "v2_pwr", query = "Power", trigger = "power", display = "bar", powerGate = ">=", powerThreshold = 50, group = "grp_buffs" },
	{ id = "v2_hp",  query = "Health", trigger = "health", display = "bar", healthGate = "<=", healthThreshold = 40, group = "grp_buffs" },
	{ id = "v2_avail", query = "12042", trigger = "available", display = "icon", rangeCheck = true, group = "grp_cooldowns" },
	{ id = "v2_spec_only", query = "12042", trigger = "cooldown", display = "icon", specOnly = "fire", talentSpellID = 12042, instanceOnly = "raid", stanceOnly = 1 },
})

assert(#clipTemplatesUsed >= 1, "missing trigger must wrap AddAuraGroup in DisableUntrustedLayoutScriptsTemplate")
assert(groupSlots["miss_v2_miss"] and groupSlots["miss_v2_miss"].isGroup, "AddAuraGroup must bind missing slot")
assert(groupSlots["studio_v2_bar"] and groupSlots["studio_v2_bar"].btn._boundBarOpts
	and groupSlots["studio_v2_bar"].btn._boundBarOpts.direction == Enum.StatusBarTimerDirection.RemainingTime
	and groupSlots["studio_v2_bar"].btn._boundBarOpts.reverseFill == nil
	and groupSlots["studio_v2_bar"].btn._boundBar._reverseFill == true,
	"barReverse must drive StatusBar:SetReverseFill while SetDurationBar receives RemainingTime direction")
assert(not (groupSlots["studio_v2_bar"].btn._boundPan and groupSlots["studio_v2_bar"].btn._boundPan.pandemicCurve ~= nil),
	"SetDurationText options must not include internal pandemicCurve field")
assert(groupSlots["studio_v2_buff"].btn._boundAppOpts == nil,
	"SetApplicationCount must receive nil options on Forever 16001")
assert(groupSlots["studio_v2_bar"].opts.candidateFilters.isBossAura and groupSlots["studio_v2_bar"].opts.candidateFilters.isStealable, "bossOnly/stealable candidateFilters must pass")
assert(AE._itemFrame("v2_ov_ab") and AE._itemFrame("v2_text") and AE._itemFrame("v2_ptex"), "all 5 display nodes must build")

-- castSignal math check (non-secret spell power cost & castTime scaling)
spellCosts[400574] = 100
assert(AE._readCastSignal({ spell = 400574, perStack = -1, maxStacks = 4 }) == 0, "baseline Arcane Blast = 0 stacks")
spellCosts[400574] = 300
assert(AE._readCastSignal({ spell = 400574, perStack = -1, maxStacks = 4 }) == 2, "300% Arcane Blast cost = 2 stacks")
spellCastTimes[403] = 2500
assert(AE._readCastSignal({ spell = 403, perStack = 0.2, maxStacks = 5 }) == 0, "baseline Lightning Bolt = 0 stacks")
spellCastTimes[403] = 1500
assert(AE._readCastSignal({ spell = 403, perStack = 0.2, maxStacks = 5 }) == 2, "1.5s Lightning Bolt = 2 stacks MW")

-- StartStackTest preview cycle
local st1 = AE.StartStackTest("v2_ov_ab")
local st2 = AE.StartStackTest("v2_ov_ab")
assert(st1 == 1 and st2 == 2, "StartStackTest must step pips cleanly")

-- Secret safety on castSignal & PreviewSound
spellCosts[400574] = secretVal
assert(AE._readCastSignal({ spell = 400574, perStack = -1, maxStacks = 4 }) == nil, "secret spell cost must never arithmetic-crash")
AE.PreviewSound("alarm")
assert(playedSounds[#playedSounds] == 12889, "PreviewSound(alarm) must trigger SoundKit 12889")

-- Load conditions gating (spec, talent, instance, stance)
local gatedFrame = AE._itemFrame("v2_spec_only")
assert(not gatedFrame:IsShown(), "spec/instance/stance gated node must stay hidden when unmet")
playerSpecIdx = 2 -- fire
inInst, instType = true, "raid"
stance = 1
mock:Fire("ZONE_CHANGED_NEW_AREA")
assert(AE._itemFrame("v2_spec_only"):IsShown(), "spec/instance/stance gated node must show when conditions match")

-- Power & Health gate alpha behavior
assert(AE._itemFrame("v2_pwr")._alpha == 1, "60 >= 50 power gate must pass (alpha 1)")
assert(AE._itemFrame("v2_hp")._alpha == 0, "80 <= 40 health gate must dim (alpha 0)")

-- !AR1: v2 round-trip preserving overlay, pips, castSignal, gates, grid group
local exported, cnt = AStr.ExportAll()
assert(exported and cnt >= 9, "ExportAll failed for v2 items")
AE.SaveGroup({ id = "grp_grid", name = "Grid Group", grow = "RIGHT", gridCols = 4 })
ns.Set("auraStudio.items", {})
local okImp, resImp = AStr.Import(exported)
assert(okImp and resImp.count >= 9, "Import v2 failed")
local foundOv = false
for _, it in ipairs(AE.GetItems()) do
	if it.display == "overlay" and it.overlayPos == "SIDES" and it.castSignal and it.castSignal.spell == 400574 then
		foundOv = true
	end
end
assert(foundOv, "v2 overlay + castSignal fields must survive !AR1: export/import round-trip")

-- S7: Forever 16001 candidateFilters set format, SetApplicationBar stack gate, unresolved hiding & STATIC layout
AE.SaveGroup({ id = "grp_s7_static", name = "S7 Static", grow = "STATIC", collapse = false, pos = { "CENTER", "CENTER", 0, -150 } })
groupSlots = {}
ns.Set("auraStudio.items", {
	{
		id = "s7_echo2", query = "1311701", exactID = true, trigger = "buff", unit = "player", onlyMine = true,
		display = "bar", width = 59, height = 7, minStacks = 2, dispelType = "Magic",
		showName = false, showTimer = false, showStacks = false,
		innerBorderColor = { 1, 0.98, 0.93, 1 }, borderColor = { 0, 0, 0, 1 },
		glow = true, glowStyle = "pixel", glowLines = 19, glowThickness = 2,
		offsetX = -1, offsetY = -15, selfPoint = "CENTER", anchorPoint = "CENTER",
		group = "grp_s7_static",
	},
	{
		id = "s7_echo3", query = "1311701", exactID = true, trigger = "buff", unit = "player", onlyMine = true,
		display = "bar", width = 59, height = 7, minStacks = 3, maxStacks = 3,
		missingQuery = "1459", missingExactID = true,
		glow = true, glowStyle = "pixel", glowBorder = true, glowLines = 19, glowThickness = 2,
		offsetX = 62, offsetY = -15, group = "grp_s7_static",
	},
	{
		id = "s7_rect", query = "1459", trigger = "buff", unit = "player",
		display = "icon", size = 36, iconHeight = 17, customIcon = 132325, iconZoom = 0.2,
		showSwipe = false, showTimer = false, showStacks = false,
		layerOffset = 8, innerBorderColor = { 1, 0, 0.11, 1 }, borderColor = { 0, 0, 0, 1 },
		offsetX = 0, offsetY = -32, selfPoint = "CENTER", anchorPoint = "CENTER",
		group = "grp_s7_static",
	},
	{
		id = "s7_gcd", query = "29515", exactID = true, trigger = "cooldown", unit = "player",
		display = "bar", width = 36, height = 18, barVertical = true, showOnCooldown = true,
		showIcon = false, showName = false, showTimer = false,
		color = { 0, 0, 0, 0.5 }, bgColor = { 0, 0, 0, 0 }, layerOffset = 32,
		offsetX = 0, offsetY = -32, group = "grp_s7_static",
	},
	{
		id = "s7_wing", query = "1459", trigger = "buff", unit = "player",
		display = "bar", width = 75, height = 5.5, barReverse = true,
		showName = false, showTimer = false,
		offsetX = -55.5, offsetY = -32.5, selfPoint = "RIGHT", anchorPoint = "CENTER",
		group = "grp_s7_static",
	},
	{
		id = "s7_lit", query = "1459", trigger = "missing", unit = "player",
		display = "text", textFormat = "No Seal!", fontSize = 16,
		offsetX = 0, offsetY = 108, group = "grp_s7_static",
	},
	{
		id = "s7_unres_miss", query = "Unresolved Fake Aura", trigger = "missing", unit = "player",
		display = "text", textFormat = "No Seal!", fontSize = 16,
		offsetX = 0, offsetY = 96, group = "grp_s7_static",
	},
	{
		id = "s7_unres_buff", query = "DoesNotExistSpellXYZ", trigger = "buff", unit = "player",
		display = "bar", width = 100, height = 10, group = "grp_s7_static",
	},
	{
		id = "s7_swing", query = "Swing", trigger = "swing", swingHand = "main",
		display = "bar", width = 93, height = 5, barReverse = true, showIcon = false,
		color = { 0, 1, 0.16, 1 }, bgColor = { 0, 0, 0, 0.5 }, borderColor = { 0, 0, 0, 1 },
		offsetX = 0, offsetY = -45, selfPoint = "RIGHT", anchorPoint = "CENTER",
		group = "grp_s7_static",
	},
})

local echoSlot = assert(groupSlots["studio_s7_echo2"], "Echo stack-gated slot must build")
local cf = echoSlot.opts.candidateFilters
assert(cf.includeSpellIDs and cf.includeSpellIDs[1311701] == true and cf.includeSpellIDs[1] == nil,
	"candidateFilters.includeSpellIDs must be a set, not an array")
assert(cf.includeDispelTypes and cf.includeDispelTypes.Magic == true and cf.dispelName == nil,
	"candidateFilters must use includeDispelTypes set instead of dispelName")
assert(cf.minApplications == nil, "invalid candidateFilters.minApplications must not be passed")

local stackSlot = assert(groupSlots["stack_s7_echo2"], "minStacks > 1 must create companion stack_<id> slot")
assert(stackSlot.container == echoSlot.container, "stack gate slot must share the same AuraContainer as the main slot")
assert(echoSlot.container._pts and #echoSlot.container._pts == 1 and echoSlot.container._pts[1][1] == "TOPLEFT"
	and not echoSlot.container._allPointsTarget,
	"AuraContainer must anchor TOPLEFT ONLY (never SetAllPoints) so Blizzard manages secret sizing")
assert(echoSlot.btn._allPointsTarget ~= nil, "AddAuraSlot initializeFrame must anchor button via SetAllPoints(host)")
assert(stackSlot.btn._boundAppBar and stackSlot.btn._boundAppBarOpts
	and stackSlot.btn._boundAppBarOpts.minApplications == 0
	and stackSlot.btn._boundAppBarOpts.maxApplications == 2,
	"stack gate must bind SetApplicationBar with minApplications=0, maxApplications=minStacks")

local echo3Slot = assert(groupSlots["studio_s7_echo3"], "composite minStacks+maxStacks+missingQuery slot must build")
local stack3GE = assert(groupSlots["stack_s7_echo3"], "exact stacks == 3 must create ge stack slot")
local stack3LE = assert(groupSlots["stack_le_s7_echo3"], "exact stacks == 3 must create le stack slot")
assert(stack3LE.btn._boundAppBarOpts.maxApplications == 4 and stack3GE.container == echo3Slot.container
	and stack3LE.container == echo3Slot.container,
	"le stack gate must use maxApplications = maxStacks + 1 on same AuraContainer")
local compMiss = assert(groupSlots["miss_s7_echo3"], "composite missingQuery must add companion AddAuraGroup clip")
assert(compMiss.container._w == nil and compMiss.container:IsShown(),
	"missing-clip AuraContainer must omit SetSize and be explicitly :Show()n")

-- Blocker 1 regression checks: every AuraContainer must be explicitly :Show()n after CreateAuraContainer
assert(echoSlot.container:IsShown(), "native buff/debuff AuraContainer must be explicitly :Show()n")
assert(stackSlot.container:IsShown(), "minStacks companion stack_<id> AuraContainer must be explicitly :Show()n")
assert(groupSlots["miss_s7_lit"] and groupSlots["miss_s7_lit"].container and groupSlots["miss_s7_lit"].container:IsShown(),
	"AddAuraGroup missing-buff AuraContainer must be explicitly :Show()n")

-- Double border above StatusBar/Cooldown, layerOffset, and glowLines propagation
local rectVis = assert(groupSlots["studio_s7_rect"].btn._arVisual)
assert(rectVis._arInnerBorder and rectVis._arInnerBorder[1]:IsShown() and rectVis._arOuterBorder and rectVis._arOuterBorder[1]:IsShown(),
	"double border (innerBorderColor + borderColor) must paint inner and outer edge textures")
assert(rectVis._borderFrame and rectVis._borderFrame:GetFrameLevel() > rectVis._cd:GetFrameLevel(),
	"icon double borders must render on _borderFrame ABOVE Cooldown swipe")
local wingVis = assert(groupSlots["studio_s7_wing"].btn._arVisual)
assert(wingVis._borderFrame and wingVis._borderFrame:GetFrameLevel() > wingVis._bar:GetFrameLevel(),
	"bar borders must render on _borderFrame ABOVE StatusBar")
assert(AE._itemFrame("s7_rect"):GetFrameLevel() > AE._itemFrame("s7_wing"):GetFrameLevel(),
	"layerOffset=8 must elevate frame level above default overlays")
assert(not groupSlots["studio_s7_rect"].btn._boundIcon, "customIcon must not be overwritten by SetIcon")
assert(not groupSlots["studio_s7_rect"].btn._boundCD, "showSwipe=false must skip SetDurationCooldown")
assert(not groupSlots["studio_s7_echo2"].btn._boundNameFS and not groupSlots["studio_s7_echo2"].btn._boundDurFS and not groupSlots["studio_s7_echo2"].btn._boundAppFS,
	"showName/showTimer/showStacks=false must skip text/stack bindings on native slots")

local wingFrame = AE._itemFrame("s7_wing")
local rectFrame = AE._itemFrame("s7_rect")
local gcdFrame = AE._itemFrame("s7_gcd")
local unresFrame = AE._itemFrame("s7_unres_buff")
local litFrame = AE._itemFrame("s7_unres_miss")
local swingFrame = AE._itemFrame("s7_swing")
local statGrpFrame = AE._groupFrame("grp_s7_static")
assert(statGrpFrame and statGrpFrame._w == 1 and statGrpFrame._h == 1, "STATIC group frame must use 1x1 origin size")
assert(gcdFrame and not gcdFrame:IsShown(), "showOnCooldown GCD bar must start hidden when duration == 0")
assert(wingFrame and wingFrame._w == 75 and wingFrame._h == 5.5, "relaxed bar dimensions (75x5.5) must persist")
assert(wingFrame._pts and wingFrame._pts[1] and wingFrame._pts[1][1] == "RIGHT" and wingFrame._pts[1][4] == -55.5 and wingFrame._pts[1][5] == -32.5,
	"STATIC layout must position child using selfPoint, gf, anchorPoint, offsetX, offsetY")
assert(rectFrame and rectFrame._w == 36 and rectFrame._h == 17, "rectangular icon dimensions (36x17) must persist")
assert(unresFrame and not unresFrame:IsShown(), "unresolved buff must remain hidden outside preview")
assert(litFrame and not litFrame:IsShown(), "unresolved missing trigger must remain hidden outside preview")
assert(swingFrame and not swingFrame:IsShown(), "swing bar must start hidden before PLAYER_SWING")

-- showOnCooldown live GCD bar activation & auto-hide on expiration
local origGetSpellCooldown = _G.C_Spell.GetSpellCooldown
local mockCD = { startTime = 0, duration = 0, isActive = false }
_G.C_Spell.GetSpellCooldown = function(sid)
	if sid == 29515 then return mockCD end
	return origGetSpellCooldown(sid)
end
mockCD = { startTime = mock.now, duration = 1.5, isActive = true }
mock:Fire("SPELL_UPDATE_COOLDOWN")
assert(gcdFrame:IsShown(), "showOnCooldown GCD bar must reveal during active GCD")
mock.now = mock.now + 1.6
for _, f in ipairs(mock.frames) do
	if f:GetScript("OnUpdate") and f:IsShown() then f:GetScript("OnUpdate")(f, 0.05) end
end
assert(not gcdFrame:IsShown(), "showOnCooldown GCD bar must auto-hide once GCD expires")
_G.C_Spell.GetSpellCooldown = origGetSpellCooldown

-- Native Forever PLAYER_SWING live updates & auto-hide on expiration
mock:Fire("PLAYER_SWING", 3.0, 0)
assert(swingFrame:IsShown(), "PLAYER_SWING (MainHand) must reveal swing bar")
local function tickActiveFrames(dt)
	local active = {}
	for _, f in ipairs(mock.frames) do
		if f:GetScript("OnUpdate") and f:IsShown() then active[#active + 1] = f end
	end
	assert(#active >= 1, "active swing bar must start runtime OnUpdate driver")
	for _, f in ipairs(active) do f:GetScript("OnUpdate")(f, dt) end
end
mock.now = mock.now + 1.2
tickActiveFrames(0.05)
assert(swingFrame:IsShown(), "swing bar must remain shown while 1.8s remain")
mock.now = mock.now + 2.0
tickActiveFrames(0.05)
assert(not swingFrame:IsShown(), "expired swing bar must auto-hide after duration elapses")

AE.SetPreview(true)
assert(unresFrame:IsShown() and litFrame:IsShown() and swingFrame:IsShown(), "preview mode must reveal unresolved auras & swing bars")
AE.SetPreview(false)
assert(not unresFrame:IsShown() and not swingFrame:IsShown(), "exiting preview must re-hide unresolved auras & inactive swing bars")

local s7Str, s7Cnt = AStr.ExportGroup("grp_s7_static")
assert(s7Str and s7Cnt == 9)
ns.Set("auraStudio.items", {})
AE.DeleteGroup("grp_s7_static")
local okS7Imp, resS7Imp = AStr.Import(s7Str)
assert(okS7Imp and resS7Imp.count == 9, "!AR1: S7 static group must re-import")
local s7Map = {}
for _, id in ipairs(resS7Imp.itemIDs) do
	local it = AE.GetItem(id)
	s7Map[it.display .. ":" .. tostring(it.minStacks) .. ":" .. tostring(it.offsetY)] = it
end
local rtRect = assert(s7Map["icon:0:-32"])
assert(rtRect.size == 36 and rtRect.iconHeight == 17 and rtRect.customIcon == 132325 and rtRect.showSwipe == false
	and rtRect.showTimer == false and rtRect.showStacks == false and rtRect.offsetY == -32
	and rtRect.layerOffset == 8 and rtRect.innerBorderColor and rtRect.borderColor and math.abs(rtRect.iconZoom - 0.2) < 0.001,
	"!AR1: S7 optional fields incl. layerOffset, iconZoom & innerBorderColor must round-trip cleanly")
local rtEcho3 = assert(s7Map["bar:3:-15"])
assert(rtEcho3.maxStacks == 3 and rtEcho3.missingQuery == "1459" and rtEcho3.missingExactID == true and rtEcho3.glowBorder == true,
	"!AR1: S7 maxStacks, missingQuery, missingExactID & glowBorder must round-trip cleanly")
local rtGCD = assert(s7Map["bar:0:-32"])
assert(rtGCD.barVertical == true and rtGCD.showOnCooldown == true,
	"!AR1: S7 barVertical & showOnCooldown must round-trip cleanly")
local rtWing = assert(s7Map["bar:0:-32.5"])
assert(rtWing.width == 75 and rtWing.height == 5.5 and rtWing.selfPoint == "RIGHT" and rtWing.showName == false and rtWing.barReverse == true,
	"!AR1: S7 bar dimensions, selfPoint & showName=false must round-trip cleanly")
local rtEcho = assert(s7Map["bar:2:-15"])
assert(rtEcho.borderColor and rtEcho.innerBorderColor and rtEcho.minStacks == 2 and rtEcho.dispelType == "Magic"
	and rtEcho.glowLines == 19 and rtEcho.glowThickness == 2,
	"!AR1: S7 borderColor, innerBorderColor, minStacks, dispelType & glow params must round-trip cleanly")
local rtSwing = assert(s7Map["bar:0:-45"])
assert(rtSwing.trigger == "swing" and rtSwing.swingHand == "main" and rtSwing.barReverse == true,
	"!AR1: S7 swing trigger must round-trip cleanly")

-- Verifier regression probes: 0-alpha color preservation, borderColor toggle off, invalid anchor fallback, AURASPELLINDEX_UPDATED upgrade
do
	groupSlots = {}
	ns.Set("auraStudio.items", {
		{
			id = "s7_edge_bar", query = "1459", trigger = "buff", unit = "player",
			display = "bar", width = 8, height = 2,
			color = { 0, 0, 0, 0 }, bgColor = { 0, 0, 0, 0 }, borderColor = { 1, 0, 0, 1 },
			selfPoint = "BAD_PT", anchorPoint = "NOPE_PT", offsetX = -12.5, offsetY = 4.25,
			group = resS7Imp.groupIDs[1],
		},
	})
	local normEdge = AE.GetItem("s7_edge_bar")
	assert(normEdge.width == 8 and normEdge.height == 2, "minimum relaxed dimensions 8x2 must hold")
	assert(normEdge.color[4] == 0 and normEdge.bgColor[4] == 0, "zero alpha must not be coerced to 1")
	assert(normEdge.selfPoint == "CENTER" and normEdge.anchorPoint == "CENTER", "invalid anchors must fall back to CENTER")
	local visWithBorder = groupSlots["studio_s7_edge_bar"].btn._arVisual
	assert(visWithBorder and visWithBorder.psBorder and visWithBorder.psBorder[1]:IsShown() and visWithBorder.psBorder[1]._vc[4] == 1,
		"borderColor must show and paint border")
	normEdge.borderColor = nil
	AE.SaveItem(normEdge)
	local visNoBorder = groupSlots["studio_s7_edge_bar"].btn._arVisual
	assert(not visNoBorder.psBorder or (visNoBorder.psBorder[1]._vc[4] == 0 and not visNoBorder.psBorder[1]:IsShown()),
		"clearing borderColor must hide border")

	local origAuraData = _G.C_UnitAuras and _G.C_UnitAuras.GetAuraDataByIndex
	local fakeLearned = { { name = "Unseen Forever Buff", spellId = 1399999 } }
	_G.C_UnitAuras = _G.C_UnitAuras or {}
	_G.C_UnitAuras.GetAuraDataByIndex = function(unit, idx, filter)
		if unit == "player" and filter == "HELPFUL" then return fakeLearned[idx] end
		return nil
	end
	groupSlots = {}
	ns.Set("auraStudio.items", {
		{ id = "s7_upgrade", query = "Unseen Forever Buff", trigger = "buff", unit = "player", display = "icon", group = resS7Imp.groupIDs[1] },
	})
	assert(not groupSlots["studio_s7_upgrade"] and not AE._itemFrame("s7_upgrade"):IsShown(),
		"unresolved buff must remain hidden before AURASPELLINDEX_UPDATED")
	ns.AuraSpellIndex.LearnFromUnit("player")
	local upSlot = assert(groupSlots["studio_s7_upgrade"], "AURASPELLINDEX_UPDATED must upgrade learned buff to native AddAuraSlot")
	assert(upSlot.opts.candidateFilters.includeSpellIDs[1399999] == true and upSlot.container:IsShown() and AE._itemFrame("s7_upgrade"):IsShown(),
		"upgraded native slot must filter learned ID set and show container + node")
	_G.C_UnitAuras.GetAuraDataByIndex = origAuraData
end

-- Batch SaveItems regression: 50 items saved in one frame must yield 50 unique IDs and trigger 1 rebuild
do
	local batch = {}
	for i = 1, 50 do
		batch[i] = {
			name = "BatchIcon" .. i, query = "1459", trigger = "buff", unit = "player",
			display = "icon", showTimer = false, showStacks = false, group = "grp_buffs",
		}
	end
	ns.Set("auraStudio.items", {})
	local setWrites = 0
	local origSet = ns.Set
	ns.Set = function(path, val)
		if path == "auraStudio.items" then setWrites = setWrites + 1 end
		return origSet(path, val)
	end
	local batchIDs = AE.SaveItems(batch)
	ns.Set = origSet
	assert(setWrites == 1 and #batchIDs == 50, "AE.SaveItems must persist 50 items in a single write, got writes=" .. tostring(setWrites))
	local uniq = {}
	for _, id in ipairs(batchIDs) do
		assert(not uniq[id], "AE.SaveItems produced duplicate ID in same frame: " .. tostring(id))
		uniq[id] = true
	end

	-- DeleteGroup with deleteItems=true removes group + all its items while keeping other items intact
	local tmpGrp = AE.SaveGroup({ id = "grp_bulk_del", name = "Bulk Del" })
	local keepIt = AE.SaveItem({ id = "keep_other_it", name = "Keep Me", query = "1459", group = "grp_buffs" })
	local soloIt = AE.SaveItem({ id = "solo_del_it", name = "Solo Del", query = "1459", group = "" })
	local delIds = AE.SaveItems({
		{ id = "bulk_del_1", name = "Del1", query = "1459", group = tmpGrp.id },
		{ id = "bulk_del_2", name = "Del2", query = "1459", group = tmpGrp.id },
	})
	assert(#delIds == 2 and AE.DeleteGroup(tmpGrp.id, true) == true)
	assert(AE.GetGroup(tmpGrp.id) == nil and AE.GetItem("bulk_del_1") == nil and AE.GetItem("bulk_del_2") == nil,
		"DeleteGroup(id, true) must remove group AND all its items")
	assert(AE.GetItem(keepIt.id) ~= nil and AE.GetItem(soloIt.id) ~= nil,
		"DeleteGroup(id, true) must preserve items in other groups and Standalone")
	assert(AE.DeleteGroup("", true) == true and AE.GetItem(soloIt.id) == nil and AE.GetItem(keepIt.id) ~= nil,
		"DeleteGroup('', true) must clear only Standalone items")
end

-- Repeated rebuilds must teardown cleanly without forbidden SetParent calls
assert(AE._rebuildAll() == true and AE._rebuildAll() == true, "rebuildAll teardown must stay clean without SetParent")

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_v2_engine_check: 11 triggers (incl. PLAYER_SWING), 5 displays, double border, z-order, stack clip gate, STATIC layout & !AR1: passed")
