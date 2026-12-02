-- Exercise Phase 4 (S5/S6): UnitFrames & Combat & Auras Options pages, Presets,
-- Mover unlock/lock live previews & settings jump links, Welcome.lua toggles,
-- 10-locale translations, and tools/fork parity.
-- Run with luajit Tests/phase4_integration_check.lua [generated addon directory].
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

local inCombat = false
_G.InCombatLockdown = function() return inCombat end
_G.UnitClass = function() return "Paladin", "PALADIN" end
_G.GetSpecialization = function() return 1 end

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
}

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

_G.AzerothRouteDB = { welcomeSeen = 1 }
local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)

-- Load Options pack cleanly
ns.UI.LoadOptions = function()
	if not ns.UI.Options then loadPack("AzerothRoute_Options", {}) end
	return true
end
loadPack("AzerothRoute_Options", {})

local O = assert(ns.UI and ns.UI.Options, "UI.Options required")
local M = assert(ns.Movers, "ns.Movers required")

-- 1. UnitFrames Options page: Phase 1-3 controls + Presets + backward-compatible Tab 2 Reset button
ns.UI.ShowOptions("unitframes")
assert(O.page and O.page.key == "unitframes", "unitframes options page missing")
for _, key in ipairs({
	"unitFrames.bossEnabled",
	"unitFrames.raidEnabled",
	"unitFrames.onlyMyDebuffs",
	"unitFrames.damageTrail",
	"unitFrames.lowHealthTint",
}) do
	assert(O.ControlByKey(key), "UnitFrames options missing control for " .. key)
end
assert(O.page.tabs[2] and O.page.tabs[2].sections[4] and O.page.tabs[2].sections[4].controls,
	"UnitFrames Colours tab structure must stay compatible with existing tests")

local ufPresetsCtrl
for _, sec in ipairs(O.page.tabs[1].sections) do
	for _, c in ipairs(sec.controls or {}) do
		if c.kind == "cards" and c.presets then
			ufPresetsCtrl = c
			break
		end
	end
	if ufPresetsCtrl then break end
end
assert(ufPresetsCtrl, "UnitFrames Tab 1 must include a PresetCards control")
assert(O.PresetOf(ufPresetsCtrl.presets) == "default", "initial UnitFrames preset should match default")
O.ApplyPreset(ufPresetsCtrl.presets, "forever_clean")
assert(ns.Get("unitFrames.mainEnabled") == true and ns.Get("unitFrames.bossEnabled") == true and ns.Get("unitFrames.style") == "forever")
assert(O.PresetOf(ufPresetsCtrl.presets) == "forever_clean", "PresetOf should match forever_clean")
O.ApplyPreset(ufPresetsCtrl.presets, "modern_raid")
assert(ns.Get("unitFrames.raidEnabled") == true and ns.Get("unitFrames.style") == "flare" and ns.Get("unitFrames.healthText") == "both")
assert(O.PresetOf(ufPresetsCtrl.presets) == "modern_raid", "PresetOf should match modern_raid")
O.ApplyPreset(ufPresetsCtrl.presets, "compact_addon")
assert(ns.Get("unitFrames.style") == "addon" and ns.Get("unitFrames.onlyMyDebuffs") == true)
assert(O.PresetOf(ufPresetsCtrl.presets) == "compact_addon", "PresetOf should match compact_addon")
O.ApplyPreset(ufPresetsCtrl.presets, "default")
assert(O.PresetOf(ufPresetsCtrl.presets) == "default", "Applying default preset should restore defaults")

-- 2. Combat & Auras Options page: 3 tabs, 23 settings, live preview, 4 presets
ns.UI.ShowOptions("combatauras")
assert(O.page and O.page.key == "combatauras", "combatauras options page missing")
assert(#O.page.tabs == 3, "combatauras should have 3 tabs (Auras, Combat & cooldowns, Class resources)")
for _, key in ipairs({
	"auras.playerEnabled", "auras.iconSize", "auras.perRow", "auras.spacing", "auras.showTimers", "auras.showEnchants",
	"auras.combatEnabled", "auras.combatShowBuffs", "auras.combatShowDots", "auras.combatShowMissing", "auras.combatSounds", "auras.combatIconSize",
	"combat.alertsEnabled", "combat.alertsProcs", "combat.alertsExecute", "combat.alertsLowMana", "combat.alertsCombatState", "combat.alertsIconSize",
	"combat.cooldownsEnabled", "combat.cooldownIconSize", "combat.cdmSkinEnabled",
	"combat.resourcesEnabled", "combat.resourcesShowCombo", "combat.resourcesShowShiftMana", "combat.resourcesShowFSR", "combat.resourcesShowManaCost",
}) do
	assert(O.ControlByKey(key), "Combat & Auras options missing control for " .. key)
end
local combatPreview = assert(O.view and O.view.PreviewHost and O.view.PreviewHost.Frame, "Combat & Auras live preview missing")
assert(type(combatPreview.Layout) == "function", "Combat preview must define Layout(width)")
local ph = combatPreview:Layout(580)
assert(type(ph) == "number" and ph > 0, "Combat preview Layout must return positive height")

local combatPresetsCtrl
for _, sec in ipairs(O.page.tabs[1].sections) do
	for _, c in ipairs(sec.controls or {}) do
		if c.kind == "cards" and c.presets then
			combatPresetsCtrl = c
			break
		end
	end
	if combatPresetsCtrl then break end
end
assert(combatPresetsCtrl, "Combat & Auras Tab 1 must include a PresetCards control")
assert(O.PresetOf(combatPresetsCtrl.presets) == "default", "initial Combat preset should match default")
O.ApplyPreset(combatPresetsCtrl.presets, "classic_combat")
assert(ns.Get("auras.playerEnabled") == true and ns.Get("combat.cooldownsEnabled") == true and ns.Get("combat.cdmSkinEnabled") == false)
assert(O.PresetOf(combatPresetsCtrl.presets) == "classic_combat")
O.ApplyPreset(combatPresetsCtrl.presets, "blizzard_cdm")
assert(ns.Get("combat.cooldownsEnabled") == false and ns.Get("combat.cdmSkinEnabled") == true)
assert(O.PresetOf(combatPresetsCtrl.presets) == "blizzard_cdm")
O.ApplyPreset(combatPresetsCtrl.presets, "minimal_alerts")
assert(ns.Get("auras.combatEnabled") == true and ns.Get("combat.alertsEnabled") == true and ns.Get("combat.resourcesEnabled") == false)
assert(O.PresetOf(combatPresetsCtrl.presets) == "minimal_alerts")
O.ApplyPreset(combatPresetsCtrl.presets, "default")
assert(O.PresetOf(combatPresetsCtrl.presets) == "default")

-- 3. All 19 Phase 1-3 Movers have valid spec.settings control keys resolvable by O.ControlByKey
assert(type(M.Spec) == "function", "Movers.Spec(key) accessor required")
local moverKeys = {
	"uf_player", "uf_target", "uf_pet", "uf_tot", "uf_focus", "uf_party",
	"uf_castbar", "uf_target_castbar", "uf_focus_castbar", "uf_boss", "uf_raid",
	"auras_buffs", "auras_debuffs", "auras_combat_buffs", "auras_combat_dots", "auras_combat_missing",
	"combat_alerts", "combat_cooldowns", "combat_resources",
}
for _, mk in ipairs(moverKeys) do
	local spec = assert(M.Spec(mk), "missing mover spec: " .. mk)
	assert(type(spec.settings) == "string" and spec.settings ~= "", mk .. " missing spec.settings")
	assert(O.ControlByKey(spec.settings), ("mover %s spec.settings %q must resolve in O.ControlByKey"):format(mk, spec.settings))
end

-- 4. Mover unlock/lock preview mode (respects enabled flags and combat lockdown)
local unlockEvents, lockEvents = 0, 0
ns.On("MOVERS_UNLOCKED", function() unlockEvents = unlockEvents + 1 end)
ns.On("MOVERS_LOCKED", function() lockEvents = lockEvents + 1 end)

-- Disabled modules stay out of preview on Unlock
M.Unlock()
assert(unlockEvents >= 1, "Unlock must fire MOVERS_UNLOCKED")
assert(not ns.BossFrames.IsPreview(), "disabled BossFrames must not enter preview")
assert(not ns.RaidFrames.IsPreview(), "disabled RaidFrames must not enter preview")
assert(not ns.CombatAuras.IsPreview(), "disabled CombatAuras must not enter preview")
assert(not ns.CombatAlerts.IsPreview(), "disabled CombatAlerts must not enter preview")
assert(not ns.CooldownTracker.IsPreview(), "disabled CooldownTracker must not enter preview")
assert(not ns.ClassResources.IsPreview(), "disabled ClassResources must not enter preview")
M.Lock()
assert(lockEvents >= 1, "Lock must fire MOVERS_LOCKED")

-- Enable modules and verify live preview on Unlock and cleanup on Lock
for _, key in ipairs({
	"unitFrames.bossEnabled", "unitFrames.raidEnabled",
	"auras.combatEnabled",
	"combat.alertsEnabled", "combat.cooldownsEnabled", "combat.resourcesEnabled",
}) do
	ns.Set(key, true)
end

M.Unlock()
assert(ns.BossFrames.IsPreview() == true, "enabled BossFrames should enter preview on Unlock")
assert(ns.BossFrames._tiles()[1].frame:IsShown(), "Boss tile 1 should be visible in preview")
assert(ns.RaidFrames.IsPreview() == true, "enabled RaidFrames should enter preview on Unlock")
assert(ns.RaidFrames._tiles()[1].frame:IsShown(), "Raid tile 1 should be visible in preview")
assert(ns.CombatAuras.IsPreview() == true, "enabled CombatAuras should enter preview on Unlock")
assert(ns.CombatAuras._buffsLane():IsShown(), "CombatAuras buffs lane should be visible in preview")
assert(ns.CombatAlerts.IsPreview() == true, "enabled CombatAlerts should enter preview on Unlock")
assert(ns.CombatAlerts._frame():IsShown() and ns.CombatAlerts._procSlots()[1]:IsShown(), "CombatAlerts proc preview should show")
assert(ns.CooldownTracker.IsPreview() == true, "enabled CooldownTracker should enter preview on Unlock")
assert(ns.CooldownTracker._buttons()[1]:IsShown(), "CooldownTracker preview slots should show")
assert(ns.ClassResources.IsPreview() == true, "enabled ClassResources should enter preview on Unlock")
assert(ns.ClassResources._comboPips()[1]:IsShown(), "ClassResources preview pips should show")

M.Lock()
assert(ns.BossFrames.IsPreview() == false, "BossFrames should exit preview on Lock")
assert(ns.RaidFrames.IsPreview() == false, "RaidFrames should exit preview on Lock")
assert(ns.CombatAuras.IsPreview() == false, "CombatAuras should exit preview on Lock")
assert(ns.CombatAlerts.IsPreview() == false, "CombatAlerts should exit preview on Lock")
assert(ns.CooldownTracker.IsPreview() == false, "CooldownTracker should exit preview on Lock")
assert(ns.ClassResources.IsPreview() == false, "ClassResources should exit preview on Lock")

-- Combat lockdown safety on SetPreview
inCombat = true
assert(ns.BossFrames.SetPreview(true) == false and not ns.BossFrames.IsPreview(), "BossFrames SetPreview must refuse in combat")
assert(ns.RaidFrames.SetPreview(true) == false and not ns.RaidFrames.IsPreview(), "RaidFrames SetPreview must refuse in combat")
assert(ns.CombatAuras.SetPreview(true) == false and not ns.CombatAuras.IsPreview(), "CombatAuras SetPreview must refuse in combat")
assert(ns.CombatAlerts.SetPreview(true) == false and not ns.CombatAlerts.IsPreview(), "CombatAlerts SetPreview must refuse in combat")
assert(ns.CooldownTracker.SetPreview(true) == false and not ns.CooldownTracker.IsPreview(), "CooldownTracker SetPreview must refuse in combat")
assert(ns.ClassResources.SetPreview(true) == false and not ns.ClassResources.IsPreview(), "ClassResources SetPreview must refuse in combat")
inCombat = false

-- 5. Welcome.lua Interface page includes new Phase 1-3 toggles
local WEL = assert(ns.UI.Welcome, "UI.Welcome required")
WEL.Show("interface")
local WF = assert(WEL.frame, "Welcome frame required")
for _, item in ipairs({
	{ row = WF.UnitFramesRaid, key = "unitFrames.raidEnabled" },
	{ row = WF.CombatAuras, key = "auras.combatEnabled" },
	{ row = WF.CombatAlerts, key = "combat.alertsEnabled" },
}) do
	assert(item.row and item.row:IsShown(), item.key .. " toggle missing on Welcome interface page")
	local before = ns.Get(item.key) and true or false
	item.row:Click("LeftButton")
	assert((ns.Get(item.key) and true or false) == (not before), item.key .. " must toggle live in Welcome")
	item.row:Click("LeftButton")
	assert((ns.Get(item.key) and true or false) == before, item.key .. " must restore in Welcome")
end
WEL.Hide()

-- 6. All 9 non-English locales translate new Phase 4 UI keys
local phase4LocaleKeys = {
	"Combat & auras",
	"Auras",
	"Player buffs & debuffs",
	"Combat aura lanes",
	"Combat & cooldowns",
	"Cooldowns",
	"Forever Clean",
	"Modern Raid",
	"Compact Bars",
	"Classic Combat",
	"Blizzard Cooldowns",
	"Minimal Alerts",
	"Only my debuffs on target",
	"Damage trail",
	"Low-health warning tint",
	"Replace player auras",
	"Combat aura monitor",
	"Enable combat alerts",
	"Enable cooldown tracker",
	"Show class resources",
	"Five-Second Rule timer",
	"Spell mana cost preview",
}
local origGetLocale = _G.GetLocale
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local tempL = {}
	_G.GetLocale = function() return loc end
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = tempL })
	for _, k in ipairs(phase4LocaleKeys) do
		assert(type(tempL[k]) == "string" and tempL[k] ~= "", ("missing %s translation for %q"):format(loc, k))
	end
end
_G.GetLocale = origGetLocale

-- 7. Fork mirror parity & patches.lua compilation
local function readAll(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end
local mirrors = {
	{ "addon/AzerothRoute/Core/Identity.lua", "tools/fork/files/Core/Identity.lua" },
	{ "addon/AzerothRoute/UI/CombatCore.lua", "tools/fork/files/UI/CombatCore.lua" },
	{ "addon/AzerothRoute/UI/UnitFrameSkin.lua", "tools/fork/files/UI/UnitFrameSkin.lua" },
	{ "addon/AzerothRoute/UI/UnitFrames.lua", "tools/fork/files/UI/UnitFrames.lua" },
	{ "addon/AzerothRoute/UI/UnitFramesDebug.lua", "tools/fork/files/UI/UnitFramesDebug.lua" },
	{ "addon/AzerothRoute/UI/UnitFrameTile.lua", "tools/fork/files/UI/UnitFrameTile.lua" },
	{ "addon/AzerothRoute/UI/BossFrames.lua", "tools/fork/files/UI/BossFrames.lua" },
	{ "addon/AzerothRoute/UI/RaidFrames.lua", "tools/fork/files/UI/RaidFrames.lua" },
	{ "addon/AzerothRoute/UI/PlayerAuras.lua", "tools/fork/files/UI/PlayerAuras.lua" },
	{ "addon/AzerothRoute/UI/CombatAuras.lua", "tools/fork/files/UI/CombatAuras.lua" },
	{ "addon/AzerothRoute/UI/CombatAlerts.lua", "tools/fork/files/UI/CombatAlerts.lua" },
	{ "addon/AzerothRoute/UI/CooldownTracker.lua", "tools/fork/files/UI/CooldownTracker.lua" },
	{ "addon/AzerothRoute/UI/CooldownManagerSkin.lua", "tools/fork/files/UI/CooldownManagerSkin.lua" },
	{ "addon/AzerothRoute/UI/ClassResources.lua", "tools/fork/files/UI/ClassResources.lua" },
	{ "addon/AzerothRoute_Options/UI/Looks/UnitFrames.lua", "tools/fork/files/UI/UnitFrameOptions.lua" },
	{ "addon/AzerothRoute_Options/UI/Looks/Combat.lua", "tools/fork/files/UI/CombatOptions.lua" },
}
for _, pair in ipairs(mirrors) do
	assert(readAll(pair[1]) == readAll(pair[2]), pair[1] .. " must match " .. pair[2] .. " byte-for-byte")
end
assert(loadfile("tools/fork/patches.lua"), "tools/fork/patches.lua failed to compile")

-- 8. Theme.lua secret-boolean guard for IsVisible / IsShown (WoW Forever 16001)
do
	local origIsSecret = _G.issecretvalue
	local secretBool = {}
	_G.issecretvalue = function(v)
		if v == secretBool then return true end
		return origIsSecret and origIsSecret(v) or false
	end

	local host = CreateFrame("Frame", "AzerothRouteSecretRetextHost", UIParent)
	host.IsVisible = function() return true end

	local normalFS = host:CreateFontString(nil, "OVERLAY")
	local normalTouches = 0
	normalFS._text = "Normal"
	normalFS.IsVisible = function() return true end
	normalFS.GetText = function(self) return self._text end
	normalFS.SetText = function(self, txt)
		self._text = txt
		normalTouches = normalTouches + 1
	end
	ns.Theme.Font(normalFS, "body")

	local secretHolder = CreateFrame("Frame", nil, host)
	local secretFS = secretHolder:CreateFontString(nil, "OVERLAY")
	local secretTouches = 0
	secretFS._text = "Secret"
	secretFS.IsVisible = function() return secretBool end
	secretFS.GetText = function(self) return self._text end
	secretFS.SetText = function(self, txt)
		self._text = txt
		secretTouches = secretTouches + 1
	end
	ns.Theme.Font(secretFS, "body")

	-- Reset counters after Font() setup
	normalTouches, secretTouches = 0, 0
	ns.Theme.RetextLater(host)
	mock:RunTimers(2)
	assert(normalTouches >= 1, "normal visible FontString must still be retexted")
	assert(secretTouches == 0, "FontString returning secret IsVisible() must be skipped by Theme.RetextLater")

	-- Skinned frame under ancestor returning secret IsShown() must refresh cleanly
	local ancestor = CreateFrame("Frame", nil, UIParent)
	ancestor.IsShown = function() return secretBool end
	local child = CreateFrame("Frame", nil, ancestor)
	ns.Theme.Skin(child, "panel")
	ns.Theme.Refresh()

	_G.issecretvalue = origIsSecret
end

assert(#mock.errors == 0, "unexpected errors logged: " .. table.concat(mock.errors, " | "))
print("phase4_integration_check: options, presets, mover previews, Welcome, 10 locales, secret Theme guards, and fork parity passed")
