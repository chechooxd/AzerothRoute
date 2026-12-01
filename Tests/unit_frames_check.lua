-- Exercise AzerothRoute's custom unit frames, cast bar, 3 styles, 4 skins,
-- Midnight combat/secret-value safety, Movers registration, and 10-locale translations.
-- Run with luajit Tests/unit_frames_check.lua [generated addon directory].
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

-- Mock Blizzard frames and unit APIs before loading the addon.
local watchCount, unwatched = {}, {}
RegisterUnitWatch = function(f) watchCount[f] = (watchCount[f] or 0) + 1; f:Show() end
UnregisterUnitWatch = function(f) unwatched[f] = (unwatched[f] or 0) + 1 end

local function makeBlizzFrame(name)
	local f = CreateFrame("Frame", name, UIParent)
	_G[name] = f
	return f
end
local blizzPlayer = makeBlizzFrame("PlayerFrame")
local blizzTarget = makeBlizzFrame("TargetFrame")
local blizzPet = makeBlizzFrame("PetFrame")
local blizzToT = makeBlizzFrame("TargetFrameToT")
local blizzFocus = makeBlizzFrame("FocusFrame")
local blizzParty = makeBlizzFrame("PartyFrame")
local blizzCompactParty = makeBlizzFrame("CompactPartyFrame")
local blizzCast = makeBlizzFrame("PlayerCastingBarFrame")

local inCombat = false
InCombatLockdown = function() return inCombat end

local secret = {}
issecretvalue = function(v) return v == secret end

local unitState = {
	player = { exists = true, isPlayer = true, name = "Garrus", surname = "Solliden", class = "PALADIN", level = 60, hp = 3000, hpMax = 4000, pw = 1800, pwMax = 2400, pwType = 0, connected = true },
	target = { exists = true, isPlayer = false, name = "Duskbat", level = 27, reaction = 4, hp = 750, hpMax = 1000, pw = 0, pwMax = 100, pwType = 1, connected = true },
	pet = { exists = true, isPlayer = false, name = "Wolf", level = 60, reaction = 5, hp = 900, hpMax = 1000, pw = 80, pwMax = 100, pwType = 2, connected = true },
	targettarget = { exists = true, isPlayer = true, name = "Arthas", surname = "Menethil", class = "WARRIOR", level = 60, hp = 4000, hpMax = 4000, pw = 100, pwMax = 100, pwType = 1, connected = true },
	focus = { exists = true, isPlayer = true, name = "Jaina", surname = "Proudmoore", class = "MAGE", level = 60, hp = 2200, hpMax = 2500, pw = 3000, pwMax = 3000, pwType = 0, connected = true },
	party1 = { exists = true, isPlayer = true, name = "Thrall", surname = "", class = "SHAMAN", level = 60, hp = 2800, hpMax = 3500, pw = 2100, pwMax = 2800, pwType = 0, connected = true },
}

UnitExists = function(u) return unitState[u] and unitState[u].exists or false end
UnitIsPlayer = function(u) return unitState[u] and unitState[u].isPlayer or false end
UnitName = function(u)
	local s = unitState[u]
	if not s then return nil end
	return s.name, s.surname
end
UnitClass = function(u)
	local s = unitState[u]
	if not s then return nil end
	return s.class, s.class
end
UnitLevel = function(u) return unitState[u] and unitState[u].level or 0 end
UnitHealth = function(u) return unitState[u] and unitState[u].hp or 0 end
UnitHealthMax = function(u) return unitState[u] and unitState[u].hpMax or 100 end
UnitPower = function(u) return unitState[u] and unitState[u].pw or 0 end
UnitPowerMax = function(u) return unitState[u] and unitState[u].pwMax or 100 end
UnitPowerType = function(u) return unitState[u] and unitState[u].pwType or 0 end
UnitReaction = function(u) return unitState[u] and unitState[u].reaction end
UnitIsConnected = function(u) return not (unitState[u] and unitState[u].connected == false) end
UnitIsDead = function(u) return unitState[u] and unitState[u].dead or false end
UnitIsGhost = function(u) return unitState[u] and unitState[u].ghost or false end
UnitIsDeadOrGhost = function(u) return UnitIsDead(u) or UnitIsGhost(u) end
UnitIsTapDenied = function(u) return unitState[u] and unitState[u].tapped or false end
SetPortraitTexture = function(tex) tex._portraitSet = true end

local castInfo, channelInfo
UnitCastingInfo = function(u)
	if u == "player" and castInfo then return unpack(castInfo) end
end
UnitChannelInfo = function(u)
	if u == "player" and channelInfo then return unpack(channelInfo) end
end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

local UF = assert(ns.UnitFrames)
local UFS = assert(ns.UnitFrameSkin)

-- 1. Opt-in defaults: Blizzard frames stay untouched while disabled.
assert(ns.Get("unitFrames.mainEnabled") == false)
assert(ns.Get("unitFrames.partyEnabled") == false)
assert(ns.Get("unitFrames.castBarEnabled") == false)
assert(ns.Get("unitFrames.style") == "forever")
assert(blizzPlayer:GetParent() == UIParent, "Blizzard PlayerFrame must stay on UIParent when opt-in is off")
assert(blizzParty:GetParent() == UIParent, "Blizzard PartyFrame must stay on UIParent when opt-in is off")

-- 2. Enable Main, Party, and CastBar outside combat.
ns.Set("unitFrames.mainEnabled", true)
ns.Set("unitFrames.partyEnabled", true)
ns.Set("unitFrames.castBarEnabled", true)

assert(blizzPlayer:GetParent() == AzerothRouteUnitFrameHider, "PlayerFrame must reparent to hider when mainEnabled is on")
assert(blizzTarget:GetParent() == AzerothRouteUnitFrameHider, "TargetFrame must reparent to hider")
assert(blizzPet:GetParent() == AzerothRouteUnitFrameHider, "PetFrame must reparent to hider")
assert(blizzToT:GetParent() == AzerothRouteUnitFrameHider, "TargetFrameToT must reparent to hider")
assert(blizzFocus:GetParent() == AzerothRouteUnitFrameHider, "FocusFrame must reparent to hider")
assert(blizzParty:GetParent() == AzerothRouteUnitFrameHider, "PartyFrame must reparent to hider")
assert(blizzCompactParty:GetParent() == AzerothRouteUnitFrameHider, "CompactPartyFrame must reparent to hider")
assert(blizzCast:GetParent() == AzerothRouteUnitFrameHider, "PlayerCastingBarFrame must reparent to hider")

local pf = assert(UF._frames.player)
local tf = assert(UF._frames.target)
assert(pf.frame:GetAttribute("unit") == "player" and pf.frame:GetAttribute("type1") == "target" and pf.frame:GetAttribute("type2") == "togglemenu")
assert(tf.frame:GetAttribute("unit") == "target" and tf.view.mirrored == true)
assert(pf.view.NameText:GetText() == "Garrus Solliden", "fullNames=true shows surname")
assert(pf.view.HealthText:GetText() == "75%", "player health text shows 75%")
assert(pf.view.PowerText:GetText() == "1800", "player power text shows 1800")
assert(pf.view.LevelText:GetText() == "60")
assert(watchCount[tf.frame] and watchCount[tf.frame] >= 1, "target frame registered with RegisterUnitWatch")

-- 3. Disabling restores exact original Blizzard parents.
ns.Set("unitFrames.mainEnabled", false)
assert(blizzPlayer:GetParent() == UIParent and blizzTarget:GetParent() == UIParent, "disabling must restore Blizzard parents")
assert(unwatched[tf.frame] and unwatched[tf.frame] >= 1, "disabling must unregister unit watch")

-- 4. Combat lockdown deferral: toggling in combat must defer until PLAYER_REGEN_ENABLED.
inCombat = true
ns.Set("unitFrames.mainEnabled", true)
assert(blizzPlayer:GetParent() == UIParent, "must not reparent Blizzard frames during combat lockdown")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(blizzPlayer:GetParent() == AzerothRouteUnitFrameHider, "PLAYER_REGEN_ENABLED flushes pending unit frame updates")

-- 5. Midnight secret values safety: secret unit stats must not throw and raw values pass to StatusBar.
unitState.target.hp = secret
unitState.target.hpMax = secret
unitState.target.pw = secret
unitState.target.pwMax = secret
unitState.target.name = secret
unitState.target.level = secret
unitState.target.reaction = secret
mock:Fire("PLAYER_TARGET_CHANGED")
assert(tf.view.HealthText:GetText() == "" and tf.view.PowerText:GetText() == "", "secret values without C-side formatter fall back cleanly")
assert(ns.Theme.ScriptFont(secret) == nil, "Theme.ScriptFont must ignore secret strings without indexing")
local origPct, origCurves = UnitHealthPercent, CurveConstants
local pctCurveSeen
CurveConstants = { ScaleTo100 = {} }
UnitHealthPercent = function(_, _, curve) pctCurveSeen = curve; return secret end
tf.view.HealthText.SetFormattedText = function(self, _, val)
	self._text = val
end
tf.view.PowerText.SetFormattedText = function(self, _, val)
	self._text = val
end
mock:Fire("PLAYER_TARGET_CHANGED")
assert(pctCurveSeen == CurveConstants.ScaleTo100, "UnitHealthPercent uses CurveConstants.ScaleTo100 when present")
assert(tf.view.HealthText:GetText() == secret and tf.view.PowerText:GetText() == secret, "secret formatted health/power pass through without throwing")
ns.Set("ui.skin", "classicwow")
ns.Theme.Refresh()
ns.Set("ui.skin", "polestar")
UnitHealthPercent, CurveConstants = origPct, origCurves
-- Restore readable target values.
unitState.target.hp, unitState.target.hpMax = 750, 1000
unitState.target.pw, unitState.target.pwMax = 0, 100
unitState.target.name, unitState.target.level, unitState.target.reaction = "Duskbat", 27, 4
mock:Fire("PLAYER_TARGET_CHANGED")

-- 6. Style switching (forever -> flare -> addon), fullNames, simplePet, and 4 skins.
ns.Set("unitFrames.fullNames", false)
assert(pf.view.NameText:GetText() == "Garrus", "fullNames=false hides surname")
ns.Set("unitFrames.style", "flare")
assert(pf.view.style == "flare" and not pf.view.NameBar:IsShown() and pf.view.PortraitBox:IsShown())
ns.Set("unitFrames.style", "addon")
assert(pf.view.style == "addon" and not pf.view.PortraitBox:IsShown())
assert(pf.view.NameText:GetText() == "60 Garrus", "addon style prepends level to name")
ns.Set("unitFrames.style", "forever")
assert(pf.view.style == "forever" and pf.view.NameBar:IsShown() and pf.view.PortraitBox:IsShown())

ns.Set("unitFrames.simplePet", true)
assert(UF._frames.pet.view.simple == true and not UF._frames.pet.view.PortraitBox:IsShown())

-- Style changes during combat must defer SetSize/ApplyStyle until PLAYER_REGEN_ENABLED.
inCombat = true
ns.Set("unitFrames.style", "flare")
assert(pf.view.style == "forever", "must not resize secure unit frame style during combat")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(pf.view.style == "flare", "deferred style change must apply on PLAYER_REGEN_ENABLED")
ns.Set("unitFrames.style", "forever")

for _, skin in ipairs({ "classicwow", "marble", "terminal", "polestar" }) do
	ns.Set("ui.skin", skin)
	assert(ns.Theme.SkinId() == skin)
end

-- 7. Cast bar lifecycle (cast + channel).
local cb = UF._castEntry()
assert(cb and not cb.frame:IsShown())
castInfo = { "Holy Light", nil, 135920, 1000, 3500 }
mock:Fire("UNIT_SPELLCAST_START", "player")
assert(cb.frame:IsShown() and cb.view.SpellText:GetText() == "Holy Light" and cb.view.kind == "cast")
mock:Fire("UNIT_SPELLCAST_STOP", "player")
assert(not cb.frame:IsShown())
channelInfo = { "Arcane Missiles", nil, 136096, 1000, 4000 }
mock:Fire("UNIT_SPELLCAST_CHANNEL_START", "player")
assert(cb.frame:IsShown() and cb.view.SpellText:GetText() == "Arcane Missiles" and cb.view.kind == "channel")
mock:Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player")
assert(not cb.frame:IsShown())

-- 8. Movers registration: 7 unit frame movers registered.
local registeredMovers = {}
for _, spec in ipairs(ns.Movers.pending) do registeredMovers[spec.key] = spec end
for _, mKey in ipairs({ "uf_player", "uf_target", "uf_pet", "uf_tot", "uf_focus", "uf_party", "uf_castbar" }) do
	assert(registeredMovers[mKey], "missing mover registration: " .. mKey)
end

-- 9. Categorized colour overrides & Reset all via Options.
ns.Set("unitFrames.colors.PALADIN", { 0.9, 0.2, 0.4 })
local pr, pg, pb = UFS.Color("PALADIN")
assert(math.abs(pr - 0.9) < 0.01 and math.abs(pg - 0.2) < 0.01 and math.abs(pb - 0.4) < 0.01)
ns.Set("unitFrames.colors.hostile", { 0.8, 0.1, 0.1 })
local rr = UFS.ReactionColor(2)
assert(math.abs(rr - 0.8) < 0.01)
ns.Set("unitFrames.colors.mana", { 0.1, 0.2, 0.95 })
local _, _, mb = UFS.PowerColor(0)
assert(math.abs(mb - 0.95) < 0.01)

loadPack("AzerothRoute_Options", {})
local options = ns.UI.Options
ns.UI.ShowOptions("unitframes")
assert(options.page.key == "unitframes")
options.Select("unitframes", ns.L["Colours"])
local resetBtn = assert(options.ControlByKey(nil, ns.L["Reset all colours"]) or (function()
	for _, c in ipairs(options.page.tabs[2].sections[4].controls) do
		if c.kind == "button" then return c end
	end
end)(), "Reset all colours button must exist")
resetBtn.onClick()
assert(ns.Get("unitFrames.colors.PALADIN") == false, "Reset all colours restores class colour default")
assert(ns.Get("unitFrames.colors.hostile") == false, "Reset all colours restores reaction default")
assert(ns.Get("unitFrames.colors.mana") == false, "Reset all colours restores power default")

-- 10. Multi-language coverage across all 9 non-English locales.
local REQUIRED_TRANSLATED = {
	"Unit frames", "Frames", "Colours", "Enable frames", "Frame style", "Look",
	"Health", "Class colours", "Reaction", "Power", "Main frames", "Party frames",
	"Player cast bar", "Pet frame", "Target of Target", "Focus frame",
	"Full player names", "Simple pet frame", "Simple Target of Target", "Frame scale",
	"Default health", "Tapped / Offline", "Hostile", "Neutral", "Friendly",
	"Mana", "Rage", "Energy", "Focus", "Cast bar", "Channel bar",
	"Reset all colours", "Target", "Sample Channel", "Sample Cast",
	"Offline", "Dead", "Ghost", "Target cards",
}
local EXPECTED_UNIT_FRAMES = {
	esES = "Marcos de unidad",
	esMX = "Marcos de unidad",
	deDE = "Einheitenfenster",
	frFR = "Cadres d'unité",
	ptBR = "Quadros de unidade",
	ruRU = "Рамки юнитов",
	koKR = "유닛 프레임",
	zhCN = "单位框体",
	zhTW = "單位框架",
}
local origGetLocale = GetLocale
for locale, expectedPageTitle in pairs(EXPECTED_UNIT_FRAMES) do
	local Lloc = setmetatable({}, { __index = function(_, k) return k end })
	GetLocale = function() return locale end
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = Lloc })
	assert(Lloc["Unit frames"] == expectedPageTitle, locale .. " Unit frames mismatch: " .. tostring(Lloc["Unit frames"]))
	for _, key in ipairs(REQUIRED_TRANSLATED) do
		assert(rawget(Lloc, key) ~= nil, string.format("Locale %s missing explicit entry for '%s'", locale, key))
	end
end
GetLocale = origGetLocale

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("unit frames: custom secure frames, 3 styles, 4 skins, combat/secret safety, movers, colours, and 10 locales checked")
