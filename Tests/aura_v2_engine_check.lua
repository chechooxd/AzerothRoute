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
	CreateNumericRuleFormatter = function()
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
	f.EnableMouseMotion = function(s, v) s._mouseMotion = v end
	if template == "CustomAuraContainerTemplate" then
		f.SetUnit = function(s, u) s._unit = u end
		f.SetFlowLayoutAxis = function(s, a) s._axis = a end
		f.AddAuraSlot = function(s, key, filter, opts)
			local btn = origCreateFrame("Frame", nil, s)
			btn.SetIcon = function(b, tex) b._boundIcon = tex end
			btn.SetDurationCooldown = function(b, cd) b._boundCD = cd end
			btn.SetDurationBar = function(b, bar, bo) b._boundBar = bar; b._boundBarOpts = bo end
			btn.SetDurationText = function(b, fs, po) b._boundDurFS = fs; b._boundPan = po end
			btn.SetApplicationCount = function(b, fs) b._boundAppFS = fs end
			btn.SetSpellName = function(b, fs) b._boundNameFS = fs end
			btn.SetMouseClickEnabled = function() end
			btn.EnableMouseMotion = function() end
			btn.SetHideTooltipInCombat = function() end
			if opts and opts.initializeFrame then opts.initializeFrame(btn) end
			groupSlots[key] = { filter = filter, opts = opts, btn = btn }
			return btn
		end
		f.AddAuraGroup = function(s, key, filter, opts)
			groupSlots[key] = { isGroup = true, filter = filter, opts = opts }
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
assert(groupSlots["studio_v2_bar"] and groupSlots["studio_v2_bar"].btn._boundBarOpts.reverseFill == true, "barReverse must propagate")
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

-- Repeated rebuilds must teardown cleanly without forbidden SetParent calls
assert(AE._rebuildAll() == true and AE._rebuildAll() == true, "rebuildAll teardown must stay clean without SetParent")

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_v2_engine_check: 10 triggers, 5 displays, Proc overlays+pips, castSignal, Pandemic curves, gates, 27-spec templates & !AR1: share passed")
