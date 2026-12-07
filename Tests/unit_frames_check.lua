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
assert(ns.Get("unitFrames.targetAuras") == true)
assert(ns.Get("unitFrames.style") == "forever")
assert(ns.Get("unitFrames.healthText") == "percent")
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

-- Secret-value handling across numeric, both, and none healthText modes.
local seenHealthFormats = {}
tf.view.HealthText.SetFormattedText = function(self, fmt, val)
	seenHealthFormats[#seenHealthFormats + 1] = fmt
	self._text = val
end
ns.Set("unitFrames.healthText", "numeric")
mock:Fire("PLAYER_TARGET_CHANGED")
assert(seenHealthFormats[#seenHealthFormats] == "%d / %d", "numeric mode formats secret hp/hpMax via %d / %d")
assert(tf.view.HealthText:GetText() == secret)
ns.Set("unitFrames.healthText", "both")
mock:Fire("PLAYER_TARGET_CHANGED")
assert(seenHealthFormats[#seenHealthFormats] == "%d / %d (%.0f%%)", "both mode formats secret hp/hpMax/pct via %d / %d (%.0f%%)")
assert(tf.view.HealthText:GetText() == secret)
ns.Set("unitFrames.healthText", "none")
mock:Fire("PLAYER_TARGET_CHANGED")
assert(not tf.view.HealthText:IsShown() and tf.view.HealthText:GetText() == "", "none mode hides secret health text")
ns.Set("unitFrames.healthText", "percent")

ns.Set("ui.skin", "classicwow")
ns.Theme.Refresh()
do
	-- Classic is the modern Blizzard look: neutral grey-metal rims, not the old warm gold.
	local r, g, b = pf.view.PortraitRing:GetVertexColor()
	assert(math.abs(r - b) < 0.1 and math.abs(r - g) < 0.1 and r < 0.8, "Classic unit frame rim is neutral metal, got " .. r .. "," .. g .. "," .. b)
end
ns.Set("ui.skin", "polestar")
UnitHealthPercent, CurveConstants = origPct, origCurves
-- Restore readable target values.
unitState.target.hp, unitState.target.hpMax = 750, 1000
unitState.target.pw, unitState.target.pwMax = 0, 100
unitState.target.name, unitState.target.level, unitState.target.reaction = "Duskbat", 27, 4
mock:Fire("PLAYER_TARGET_CHANGED")

-- 5b. Health text modes (percent, numeric, both, none) and abbreviation thresholds.
assert(UFS.FormatHealthText("numeric", 150000, 200000) == "150K / 200K")
assert(UFS.FormatHealthText("numeric", 1500000, 2000000) == "1.5M / 2.0M")
assert(UFS.FormatHealthText("both", 3000, 4000) == "3000 / 4000 (75%)")
assert(UFS.FormatHealthText("none", 3000, 4000) == "")
ns.Set("unitFrames.healthText", "numeric")
assert(pf.view.HealthText:IsShown() and pf.view.HealthText:GetText() == "3000 / 4000")
ns.Set("unitFrames.healthText", "both")
assert(pf.view.HealthText:IsShown() and pf.view.HealthText:GetText() == "3000 / 4000 (75%)")
ns.Set("unitFrames.healthText", "none")
assert(not pf.view.HealthText:IsShown() and pf.view.HealthText:GetText() == "")
ns.Set("unitFrames.healthText", "percent")
assert(pf.view.HealthText:IsShown() and pf.view.HealthText:GetText() == "75%")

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
local styleCtrl = assert(options.ControlByKey("unitFrames.style"))
assert(styleCtrl.choices[2].value == "flare" and styleCtrl.choices[2].label == ns.L["Modern"] and styleCtrl.choices[2].label ~= "FlareUI")
local previewHost = assert(options.view and options.view.PreviewHost and options.view.PreviewHost.Frame)
assert(previewHost.pView.HealthText:IsShown() and previewHost.pView.HealthText:GetText() == "75%")
assert(previewHost.tView.AuraBox and previewHost.tView.AuraButtons[1] and previewHost.tView.AuraButtons[1]:IsShown(), "preview target shows sample auras by default")
assert(previewHost.tView.AuraButtons[4] and previewHost.tView.AuraButtons[4]:IsShown() and previewHost.tView.AuraButtons[4]._isHarmful == true, "preview target includes sample debuff")
ns.Set("unitFrames.targetAuras", false)
assert(not previewHost.tView.AuraButtons[1]:IsShown(), "disabling targetAuras hides preview sample auras")
ns.Set("unitFrames.targetAuras", true)
assert(previewHost.tView.AuraButtons[1]:IsShown(), "re-enabling targetAuras restores preview sample auras")
ns.Set("unitFrames.healthText", "numeric")
assert(previewHost.pView.HealthText:IsShown() and previewHost.pView.HealthText:GetText() == "3000 / 4000")
ns.Set("unitFrames.healthText", "both")
assert(previewHost.pView.HealthText:IsShown() and previewHost.pView.HealthText:GetText() == "3000 / 4000 (75%)")
ns.Set("unitFrames.healthText", "none")
assert(not previewHost.pView.HealthText:IsShown() and previewHost.pView.HealthText:GetText() == "")
ns.Set("unitFrames.healthText", "percent")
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

-- 9b. Target buffs & debuffs (native ordering, borders, cooldowns, stacks, UNIT_AURA, and Midnight secrets).
do
	local origCUnitAuras = C_UnitAuras
	local origUnitIsFriend = UnitIsFriend
	local auraData = { HELPFUL = {}, HARMFUL = {} }
	local isFriendTarget = true
	local durObjects = {}
	local appDisplays = {}
	local ttCalls = {}

	C_UnitAuras = {
		GetAuraDataByIndex = function(u, idx, filter)
			if u ~= "target" then return nil end
			return auraData[filter] and auraData[filter][idx] or nil
		end,
		GetAuraDuration = function(u, instanceId)
			return durObjects[instanceId]
		end,
		GetAuraApplicationDisplayCount = function(u, instanceId)
			return appDisplays[instanceId]
		end,
	}
	UnitIsFriend = function(_, u)
		if u == "target" then return isFriendTarget end
		return false
	end
	GameTooltip.SetOwner = function(self, owner, anchor) self._owner = owner; self._anchor = anchor end
	GameTooltip.IsOwned = function(self, owner) return self._owner == owner end
	GameTooltip.SetUnitBuffByAuraInstanceID = function(_, u, id) ttCalls[#ttCalls + 1] = { "buff", u, id } end
	GameTooltip.SetUnitDebuffByAuraInstanceID = function(_, u, id) ttCalls[#ttCalls + 1] = { "debuff", u, id } end

	assert(tf.view.AuraBox and tf.view.AuraBox:GetParent() == tf.frame, "AuraBox must parent to root frame, not BarBox")

	-- Friendly target: buffs first, debuffs on a separate row below.
	isFriendTarget = true
	auraData.HELPFUL = {
		{ icon = "Interface\\Icons\\Buff1", applications = 1, duration = 60, expirationTime = 1050, isStealable = false, auraInstanceID = 101 },
		{ icon = "Interface\\Icons\\Buff2", applications = 3, duration = 0, expirationTime = 0, isStealable = true, auraInstanceID = 102 },
	}
	auraData.HARMFUL = {
		{ icon = "Interface\\Icons\\Debuff1", applications = 2, dispelName = "Magic", duration = 12, expirationTime = 1010, auraInstanceID = 201 },
		{ icon = "Interface\\Icons\\Debuff2", applications = 0, dispelName = "Curse", duration = 0, expirationTime = 0, auraInstanceID = 202 },
	}
	local origCreateFrame = CreateFrame
	CreateFrame = function(kind, name, parent, template)
		local f = origCreateFrame(kind, name, parent, template)
		if kind == "Cooldown" then
			f.SetHideCountdownNumbers = function(self, hide) self._hideCountdownNumbers = hide end
		end
		return f
	end
	mock:Fire("UNIT_AURA", "target")
	CreateFrame = origCreateFrame

	local b1, b2, b3, b4 = tf.view.AuraButtons[1], tf.view.AuraButtons[2], tf.view.AuraButtons[3], tf.view.AuraButtons[4]
	assert(b1:IsShown() and b2:IsShown() and b3:IsShown() and b4:IsShown(), "all 4 target auras shown")
	assert(b1.Icon:GetTexture() == "Interface\\Icons\\Buff1" and b1._isHarmful == false)
	assert(not b1.Count:IsShown(), "single stack buff hides count text")
	assert(b1.Cooldown:IsShown(), "timed buff shows cooldown swipe")
	assert(b1.Cooldown._hideCountdownNumbers == true and b1.Cooldown.noCooldownCount == true, "aura cooldown hides countdown numbers")
	assert(b2.Count:IsShown() and b2.Count:GetText() == "3", "stacked buff shows stack count")
	assert(not b2.Cooldown:IsShown(), "permanent buff hides cooldown swipe")
	local sr, sg, sb = b2.Overlay.psBorder[1]:GetVertexColor()
	assert(sr == 1 and math.abs(sg - 0.85) < 0.01, "stealable buff gets gold border")
	assert(b3._isHarmful == true and b3.Count:GetText() == "2", "debuff comes after buffs on friendly target")
	local mr, mg, mb = b3.Overlay.psBorder[1]:GetVertexColor()
	assert(math.abs(mr - 0.20) < 0.01 and math.abs(mb - 1.0) < 0.01, "Magic debuff gets blue border")
	local cr, cg, cbCol = b4.Overlay.psBorder[1]:GetVertexColor()
	assert(math.abs(cr - 0.60) < 0.01 and cg == 0 and math.abs(cbCol - 1.0) < 0.01, "Curse debuff gets purple border")

	-- Verify layout puts group 2 on a separate row below group 1.
	for i = 1, 4 do
		tf.view.AuraButtons[i].SetPoint = function(self, p, rel, rp, x, y) self._pt = { p, rel, rp, x, y } end
	end
	mock:Fire("UNIT_AURA", "target")
	assert(b1._pt[4] == 0 and b1._pt[5] == 0, "first buff starts at AuraBox origin")
	assert(b2._pt[4] == (UFS.AURA_SIZE + UFS.AURA_GAP) and b2._pt[5] == 0, "second buff sits to the right of first")
	assert(b3._pt[4] == 0 and b3._pt[5] < -(UFS.AURA_SIZE), "debuff group starts on new row below buffs")

	-- Hostile target: debuffs first, buffs second.
	isFriendTarget = false
	mock:Fire("UNIT_AURA", "target")
	assert(tf.view.AuraButtons[1].Icon:GetTexture() == "Interface\\Icons\\Debuff1" and tf.view.AuraButtons[1]._isHarmful == true, "hostile target places debuffs first")
	assert(tf.view.AuraButtons[3].Icon:GetTexture() == "Interface\\Icons\\Buff1" and tf.view.AuraButtons[3]._isHarmful == false, "hostile target places buffs on second row")

	-- Midnight secret values on aura fields + combat update safety.
	local secretDurObj = {}
	local cdObjUsed, cdSecretCount = nil, nil
	b1.Cooldown.SetCooldownFromDurationObject = function(_, obj) cdObjUsed = obj; return true end
	b1.Count.SetText = function(self, val) self._text = val; cdSecretCount = val end
	durObjects[secret] = secretDurObj
	appDisplays[secret] = secret
	auraData.HARMFUL = {
		{ icon = secret, applications = secret, dispelName = secret, duration = secret, expirationTime = secret, auraInstanceID = secret },
	}
	auraData.HELPFUL = {}
	inCombat = true
	mock:Fire("UNIT_AURA", "target")
	inCombat = false
	assert(b1:IsShown(), "secret aura renders safely in combat")
	assert(b1.Icon:GetTexture() == secret, "secret aura icon passes straight to SetTexture")
	assert(cdObjUsed == secretDurObj and b1.Cooldown:IsShown(), "secret duration uses GetAuraDuration + SetCooldownFromDurationObject")
	assert(cdSecretCount == secret and b1.Count:IsShown(), "secret stack count uses GetAuraApplicationDisplayCount")
	local dr, dg, dbCol = b1.Overlay.psBorder[1]:GetVertexColor()
	assert(math.abs(dr - 0.80) < 0.01 and dg == 0 and dbCol == 0, "secret dispelName falls back to default debuff red")
	b1:GetScript("OnEnter")(b1)
	assert(ttCalls[#ttCalls][1] == "debuff" and ttCalls[#ttCalls][3] == secret, "tooltip passes auraInstanceID directly")

	-- Secret aura table itself stops scan cleanly.
	auraData.HARMFUL = { secret }
	mock:Fire("UNIT_AURA", "target")
	assert(not b1:IsShown(), "secret aura table hides remaining aura buttons safely")

	-- Toggling targetAuras off hides AuraBox and buttons; missing target clears them.
	auraData.HARMFUL = {
		{ icon = "Interface\\Icons\\Debuff1", applications = 1, duration = 0, expirationTime = 0, auraInstanceID = 201 },
	}
	mock:Fire("UNIT_AURA", "target")
	assert(b1:IsShown())
	ns.Set("unitFrames.targetAuras", false)
	assert(not tf.view.AuraBox:IsShown() and not b1:IsShown(), "targetAuras=false hides AuraBox and aura buttons")
	ns.Set("unitFrames.targetAuras", true)
	assert(tf.view.AuraBox:IsShown() and b1:IsShown())
	unitState.target.exists = false
	mock:Fire("PLAYER_TARGET_CHANGED")
	assert(not tf.view.AuraBox:IsShown() and not b1:IsShown(), "clearing target hides target auras")
	unitState.target.exists = true
	mock:Fire("PLAYER_TARGET_CHANGED")

	C_UnitAuras = origCUnitAuras
	UnitIsFriend = origUnitIsFriend
end

-- 9c. WoW 12.0 aura API fallbacks (GetUnitAuras, GetAuraSlots+GetAuraDataBySlot, UnitCanAttack) & Focus auras.
do
	local origCUnitAuras = C_UnitAuras
	local origUnitIsFriend = UnitIsFriend
	local origUnitCanAttack = UnitCanAttack
	local attackableTarget = true
	UnitCanAttack = function(_, u) return u == "target" and attackableTarget end
	UnitIsFriend = function() return secret end

	-- Path 1: C_UnitAuras.GetUnitAuras
	C_UnitAuras = {
		GetUnitAuras = function(u, filter)
			if u == "target" and filter == "HARMFUL" then
				return {
					{ icon = "Interface\\Icons\\DebuffA", applications = 2, dispelName = "Poison", duration = 10, expirationTime = 2000, auraInstanceID = 301 },
				}
			elseif u == "target" and filter == "HELPFUL" then
				return {
					{ icon = "Interface\\Icons\\BuffA", applications = 1, duration = 0, expirationTime = 0, auraInstanceID = 302 },
				}
			elseif u == "focus" and filter == "HARMFUL" then
				return {
					{ icon = "Interface\\Icons\\FocusDebuff", applications = 1, dispelName = "Magic", duration = 8, expirationTime = 2000, auraInstanceID = 303 },
				}
			end
			return {}
		end,
	}
	mock:Fire("UNIT_AURA", "target")
	mock:Fire("UNIT_AURA", "focus")
	assert(tf.view.AuraButtons[1]:IsShown() and tf.view.AuraButtons[1]._isHarmful == true,
		"UnitCanAttack=true orders enemy debuffs first even when UnitIsFriend is secret")
	assert(tf.view.AuraButtons[1].Icon:GetTexture() == "Interface\\Icons\\DebuffA")
	assert(tf.view._auraUsedHeight > UFS.AURA_SIZE, "two aura rows update _auraUsedHeight accurately")
	local ff = assert(UF._frames.focus, "focus frame missing")
	assert(ff.view.AuraBox and ff.view.AuraBox:IsShown() and ff.view.AuraButtons[1]:IsShown(), "focus frame shows auras")

	-- Path 2: C_UnitAuras.GetAuraSlots + GetAuraDataBySlot
	C_UnitAuras = {
		GetAuraSlots = function(u, filter)
			if u == "target" and filter == "HARMFUL" then
				return nil, 10, 20
			end
			return nil
		end,
		GetAuraDataBySlot = function(u, slot)
			if u == "target" and slot == 10 then
				return { icon = "Interface\\Icons\\SlotDebuff1", applications = 1, duration = 0, expirationTime = 0, auraInstanceID = 401 }
			elseif u == "target" and slot == 20 then
				return { icon = "Interface\\Icons\\SlotDebuff2", applications = 4, duration = 0, expirationTime = 0, auraInstanceID = 402 }
			end
			return nil
		end,
	}
	mock:Fire("UNIT_AURA", "target")
	assert(tf.view.AuraButtons[1]:IsShown() and tf.view.AuraButtons[1].Icon:GetTexture() == "Interface\\Icons\\SlotDebuff1")
	assert(tf.view.AuraButtons[2]:IsShown() and tf.view.AuraButtons[2].Count:GetText() == "4")

	-- Path 3: HARMFUL|INCLUDE_NAME_PLATE_ONLY fallback when plain HARMFUL returns empty.
	C_UnitAuras = {
		GetUnitAuras = function(u, filter)
			if u == "target" and filter == "HARMFUL|INCLUDE_NAME_PLATE_ONLY" then
				return {
					{ icon = "Interface\\Icons\\NameplateDebuff", applications = 1, dispelName = "Magic", duration = 8, expirationTime = 2000, auraInstanceID = 450 },
				}
			end
			return {}
		end,
	}
	mock:Fire("UNIT_AURA", "target")
	assert(tf.view.AuraButtons[1]:IsShown() and tf.view.AuraButtons[1].Icon:GetTexture() == "Interface\\Icons\\NameplateDebuff",
		"HARMFUL falls back to HARMFUL|INCLUDE_NAME_PLATE_ONLY when plain HARMFUL is empty")

	-- Path 4: AuraUtil.ForEachAura with usePackedAura=true.
	local origAuraUtil = rawget(_G, "AuraUtil")
	local forEachPacked = nil
	_G.AuraUtil = {
		ForEachAura = function(u, filter, limit, fn, usePacked)
			forEachPacked = usePacked
			if u == "target" and filter == "HARMFUL" then
				fn({ icon = "Interface\\Icons\\ForEachDebuff", applications = 2, duration = 6, expirationTime = 2000, auraInstanceID = 460 })
			end
		end,
	}
	mock:Fire("UNIT_AURA", "target")
	assert(forEachPacked == true, "AuraUtil.ForEachAura requests packed aura tables")
	assert(tf.view.AuraButtons[1]:IsShown() and tf.view.AuraButtons[1].Icon:GetTexture() == "Interface\\Icons\\ForEachDebuff")
	_G.AuraUtil = origAuraUtil

	C_UnitAuras = origCUnitAuras
	UnitIsFriend = origUnitIsFriend
	UnitCanAttack = origUnitCanAttack
end

-- 9d. Target & Focus Cast Bars (normal, channel, uninterruptible, secret DurationObject, dynamic anchoring, toggle).
do
	assert(ns.Get("unitFrames.targetCastBarEnabled") == true, "targetCastBarEnabled defaults to true")
	local tcb = assert(UF._targetCastEntry(), "targetCastEntry should exist when mainEnabled=true")
	local fcb = assert(UF._focusCastEntry(), "focusCastEntry should exist when focusEnabled=true")
	assert(registeredMovers["uf_target_castbar"] and registeredMovers["uf_focus_castbar"], "target & focus castbar movers registered")

	local targetCast, targetChannel, focusCast
	local origCastFn, origChanFn = UnitCastingInfo, UnitChannelInfo
	local origUnitCastDur, origEnum = rawget(_G, "UnitCastingDuration"), rawget(_G, "Enum")
	local timerDurSet = nil
	tcb.view.Bar.SetTimerDuration = function(_, durObj, interp, dir) timerDurSet = { durObj, interp, dir } end
	local barColor = nil
	local origSetBarCol = tcb.view.Bar.SetStatusBarColor
	tcb.view.Bar.SetStatusBarColor = function(self, r, g, b, a)
		barColor = { r, g, b, a }
		if origSetBarCol then return origSetBarCol(self, r, g, b, a) end
	end
	local tcbPoints = {}
	tcb.frame.SetPoint = function(_, p, rel, rp, x, y) tcbPoints = { p, rel, rp, x, y } end

	UnitCastingInfo = function(u)
		if u == "target" and targetCast then return unpack(targetCast) end
		if u == "focus" and focusCast then return unpack(focusCast) end
		return origCastFn(u)
	end
	UnitChannelInfo = function(u)
		if u == "target" and targetChannel then return unpack(targetChannel) end
		return origChanFn(u)
	end

	-- Target cast + dynamic anchoring below auras + empty text falling back to name.
	tf.view._auraUsedHeight = 45
	targetCast = { "Wrath", "", "Interface\\Icons\\Spell_Nature_AbolishMagic", 1000, 2500, false, nil, false }
	mock:Fire("UNIT_SPELLCAST_START", "target")
	assert(tcb.frame:IsShown() and tcb.view.SpellText:GetText() == "Wrath")
	assert(tcbPoints[2] == tf.view.BarBox and tcbPoints[5] == -(45 + 12), "target cast bar anchors below aura rows")

	-- Uninterruptible event repaints steel colour.
	mock:Fire("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
	assert(tcb.view.notInterruptible == true)
	assert(barColor and math.abs(barColor[1] - 0.52) < 0.02 and math.abs(barColor[3] - 0.58) < 0.02, "uninterruptible castbar uses steel colour")
	mock:Fire("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
	assert(tcb.view.notInterruptible == false)

	-- Stop cast clears frame.
	targetCast = nil
	mock:Fire("UNIT_SPELLCAST_STOP", "target")
	assert(not tcb.frame:IsShown(), "UNIT_SPELLCAST_STOP hides target cast bar")

	-- Mid-cast PLAYER_TARGET_CHANGED sync + WoW 12.0 secret timing with UnitCastingDuration.
	local secretCastDur = { GetRemainingDuration = function() return 1.4 end }
	_G.Enum = { StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 }, StatusBarInterpolation = { Immediate = 0 } }
	_G.UnitCastingDuration = function(u) if u == "target" then return secretCastDur end end
	targetCast = { secret, secret, secret, secret, secret, false, nil, false }
	mock:Fire("PLAYER_TARGET_CHANGED")
	assert(tcb.frame:IsShown() and timerDurSet and timerDurSet[1] == secretCastDur, "secret cast timing routes through UnitCastingDuration + SetTimerDuration")
	tcb.frame:GetScript("OnUpdate")(tcb.frame, 0.05)
	assert(tcb.frame:IsShown(), "DurationObject cast bar stays shown during OnUpdate")

	-- Channel cast on target + focus cast.
	targetCast = nil
	targetChannel = { "Drain Life", "Drain Life", "Interface\\Icons\\Spell_Shadow_LifeDrain02", 1000, 3000, false, false }
	mock:Fire("UNIT_SPELLCAST_CHANNEL_START", "target")
	assert(tcb.frame:IsShown() and tcb.view.kind == "channel" and tcb.view.SpellText:GetText() == "Drain Life")
	focusCast = { "Polymorph", "Polymorph", "Interface\\Icons\\Spell_Nature_Polymorph", 1000, 2500, false, nil, false }
	mock:Fire("UNIT_SPELLCAST_START", "focus")
	assert(fcb.frame:IsShown() and fcb.view.SpellText:GetText() == "Polymorph")

	-- Disabling targetCastBarEnabled hides both.
	ns.Set("unitFrames.targetCastBarEnabled", false)
	assert(not tcb.frame:IsShown() and not fcb.frame:IsShown(), "targetCastBarEnabled=false hides target & focus cast bars")
	ns.Set("unitFrames.targetCastBarEnabled", true)
	targetChannel, focusCast = nil, nil
	mock:Fire("UNIT_SPELLCAST_CHANNEL_STOP", "target")
	mock:Fire("UNIT_SPELLCAST_STOP", "focus")

	UnitCastingInfo, UnitChannelInfo = origCastFn, origChanFn
	_G.UnitCastingDuration = origUnitCastDur
	_G.Enum = origEnum
end

-- Layer the threat border above the bars, but below either portrait.
do
	local create, oldSkinId, oldBackdrop = CreateFrame, ns.Theme.SkinId, BackdropTemplateMixin
	ns.Theme.SkinId = function() return "classicwow" end
	BackdropTemplateMixin = BackdropTemplateMixin or {}
	CreateFrame = function(kind, name, parent, template)
		local f = create(kind, name, parent, template)
		f._drawLevel = parent and parent:GetFrameLevel() + 1 or 1
		f.GetFrameLevel = function(self) return self._drawLevel end
		f.SetFrameLevel = function(self, level) self._drawLevel = level end
		return f
	end
	local playerView = UFS.BuildUnitFrame(CreateFrame("Frame", nil, UIParent), { kind = "player", style = "forever" })
	local targetView = UFS.BuildUnitFrame(CreateFrame("Frame", nil, UIParent), { kind = "target", style = "flare", mirrored = true })
	CreateFrame = create
	ns.Theme.SkinId, BackdropTemplateMixin = oldSkinId, oldBackdrop
	for _, view in ipairs({ playerView, targetView }) do
		local borderLevel = view.ThreatBorder:GetFrameLevel()
		assert(borderLevel < view.PortraitBox:GetFrameLevel(), "the threat border must not cover the portrait")
		assert(borderLevel > view.HealthBar:GetFrameLevel(), "the threat border must remain above the bars")
		assert(borderLevel > view.ClassicEdge:GetFrameLevel(), "Classic skin chrome must not cover the threat border")
		assert(view.ThreatText:GetParent():GetFrameLevel() > borderLevel, "threat text stays on the foreground overlay")
	end
end

-- 9e. Native Blizzard indicators: Raid Target Icon, Elite/Rare level badge, Combat/Resting state, Leader crown.
do
	local origClass, origRaid, origCombat, origResting, origLeader =
		UnitClassification, GetRaidTargetIndex, UnitAffectingCombat, IsResting, UnitIsGroupLeader
	local origThreat = UnitThreatSituation
	local clsMap = { target = "elite" }
	local raidMap = { target = 8 }
	local combatState, restingState, leaderState = true, false, true

	UnitClassification = function(u) return clsMap[u] or "normal" end
	GetRaidTargetIndex = function(u) return raidMap[u] end
	UnitAffectingCombat = function(u) return u == "player" and combatState end
	IsResting = function() return restingState end
	UnitIsGroupLeader = function(u) return u == "player" and leaderState end
	UnitThreatSituation = function() return combatState and 3 or 0 end

	mock:Fire("PLAYER_TARGET_CHANGED")
	mock:Fire("RAID_TARGET_UPDATE")
	mock:Fire("PLAYER_REGEN_DISABLED")
	mock:Fire("UNIT_THREAT_SITUATION_UPDATE", "player")
	mock:Fire("PARTY_LEADER_CHANGED")

	assert(tf.view.LevelText:GetText() == "27+", "elite target level shows '+' tag")
	assert(tf.view.RaidIcon and tf.view.RaidIcon:IsShown(), "skull raid target icon shown on target")
	assert(pf.view.StateIcon and pf.view.StateIcon:IsShown(), "combat state icon shown on player")
	assert(pf.view.ThreatBorder:IsShown(), "high threat must still show the border")
	assert(pf.view.LeaderIcon and pf.view.LeaderIcon:IsShown(), "leader crown shown on player")

	clsMap.target = "rareelite"
	raidMap.target = nil
	combatState, restingState, leaderState = false, true, false
	mock:Fire("PLAYER_TARGET_CHANGED")
	mock:Fire("RAID_TARGET_UPDATE")
	mock:Fire("PLAYER_REGEN_ENABLED")
	mock:Fire("UNIT_THREAT_SITUATION_UPDATE", "player")
	mock:Fire("PLAYER_UPDATE_RESTING")
	mock:Fire("PARTY_LEADER_CHANGED")
	assert(tf.view.LevelText:GetText() == "27R+", "rareelite target level shows 'R+' tag")
	assert(not tf.view.RaidIcon:IsShown(), "clearing raid target hides icon")
	assert(pf.view.StateIcon:IsShown(), "resting state icon shown out of combat when resting")
	assert(not pf.view.ThreatBorder:IsShown(), "the threat border hides when threat clears")
	assert(not pf.view.LeaderIcon:IsShown(), "leader crown hides when not leader")

	UnitClassification, GetRaidTargetIndex, UnitAffectingCombat, IsResting, UnitIsGroupLeader =
		origClass, origRaid, origCombat, origResting, origLeader
	UnitThreatSituation = origThreat
end

-- 9f. Ally debuffs on Party frames, Pet, and Friendly Target.
do
	local origCUnitAuras = C_UnitAuras
	local origUnitIsFriend = UnitIsFriend
	local origUnitCanAttack = UnitCanAttack
	UnitCanAttack = function() return false end
	UnitIsFriend = function() return true end

	C_UnitAuras = {
		GetUnitAuras = function(u, filter)
			if u == "party1" and filter == "HARMFUL" then
				return {
					{ icon = "Interface\\Icons\\PartyPoison", applications = 1, dispelName = "Poison", duration = 12, expirationTime = 3000, auraInstanceID = 501 },
				}
			elseif u == "party1" and filter == "HELPFUL" then
				return {
					{ icon = "Interface\\Icons\\PartyBuff", applications = 1, duration = 0, expirationTime = 0, auraInstanceID = 502 },
				}
			elseif u == "pet" and filter == "HARMFUL" then
				return {
					{ icon = "Interface\\Icons\\PetCurse", applications = 2, dispelName = "Curse", duration = 10, expirationTime = 3000, auraInstanceID = 503 },
				}
			elseif u == "target" and filter == "HELPFUL" then
				return {
					{ icon = "Interface\\Icons\\AllyBuff", applications = 1, duration = 0, expirationTime = 0, auraInstanceID = 504 },
				}
			elseif u == "target" and filter == "HARMFUL" then
				return {
					{ icon = "Interface\\Icons\\AllyMagicDebuff", applications = 1, dispelName = "Magic", duration = 15, expirationTime = 3000, auraInstanceID = 505 },
				}
			end
			return {}
		end,
	}

	local p1 = assert(UF._frames.party1, "party1 frame missing")
	local petf = assert(UF._frames.pet, "pet frame missing")
	local p1AuraPt
	local origSetPt = p1.view.AuraBox.SetPoint
	p1.view.AuraBox.SetPoint = function(self, p, rel, rp, x, y)
		p1AuraPt = { p, rel, rp, x, y }
		if origSetPt then return origSetPt(self, p, rel, rp, x, y) end
	end
	UFS.ApplyStyle(p1.view, "forever", { mirrored = false })
	assert(p1AuraPt and p1AuraPt[2] == p1.frame and p1AuraPt[3] == "TOPRIGHT", "party AuraBox anchors to TOPRIGHT of party frame")

	mock:Fire("UNIT_AURA", "party1")
	mock:Fire("UNIT_AURA", "pet")
	mock:Fire("UNIT_AURA", "target")

	assert(p1.view.AuraBox:IsShown() and p1.view.AuraButtons[1]:IsShown() and p1.view.AuraButtons[1]._isHarmful == true,
		"party1 shows HARMFUL debuff")
	assert(p1.view.AuraButtons[1].Icon:GetTexture() == "Interface\\Icons\\PartyPoison")
	local p1r, p1g, p1b = p1.view.AuraButtons[1].Overlay.psBorder[1]:GetVertexColor()
	assert(p1r == 0 and math.abs(p1g - 0.60) < 0.01 and p1b == 0, "party1 Poison debuff uses green dispel border")
	assert(not (p1.view.AuraButtons[2] and p1.view.AuraButtons[2]:IsShown()), "party1 ignores HELPFUL buffs")

	assert(petf.view.AuraBox:IsShown() and petf.view.AuraButtons[1]:IsShown() and petf.view.AuraButtons[1]._isHarmful == true,
		"pet shows HARMFUL debuff")
	assert(petf.view.AuraButtons[1].Icon:GetTexture() == "Interface\\Icons\\PetCurse")

	assert(tf.view.AuraButtons[1]._isHarmful == false and tf.view.AuraButtons[1].Icon:GetTexture() == "Interface\\Icons\\AllyBuff",
		"friendly target shows HELPFUL buff on Row 1")
	assert(tf.view.AuraButtons[2]:IsShown() and tf.view.AuraButtons[2]._isHarmful == true and tf.view.AuraButtons[2].Icon:GetTexture() == "Interface\\Icons\\AllyMagicDebuff",
		"friendly target shows HARMFUL debuff on Row 2")
	local tmr, tmg, tmb = tf.view.AuraButtons[2].Overlay.psBorder[1]:GetVertexColor()
	assert(math.abs(tmr - 0.20) < 0.01 and math.abs(tmg - 0.60) < 0.01 and math.abs(tmb - 1.00) < 0.01, "friendly target Magic debuff uses blue border")

	C_UnitAuras = origCUnitAuras
	UnitIsFriend = origUnitIsFriend
	UnitCanAttack = origUnitCanAttack
end

-- 9g. Native Blizzard aura & castbar host mode (TargetFrame / FocusFrame).
do
	local tf = UF._frames.target
	local tcb = UF._targetCastEntry()
	local origContainer = blizzTarget.TargetFrameContainer
	local origContent = blizzTarget.TargetFrameContent
	local origSB = _G.TargetFrameSpellBar
	local origSetPoint = blizzTarget.SetPoint
	local origGetPoint = blizzTarget.GetPoint
	local origClear = blizzTarget.ClearAllPoints
	local origNumPts = blizzTarget.GetNumPoints
	local origEnableMouse = blizzTarget.EnableMouse
	local origTfSetLvl = tf.frame.SetFrameLevel
	local origTfGetLvl = tf.frame.GetFrameLevel
	tf.frame._flvl = 1
	tf.frame.SetFrameLevel = function(self, lvl) self._flvl = lvl end
	tf.frame.GetFrameLevel = function(self) return self._flvl end

	blizzTarget._pts = {}
	blizzTarget.SetPoint = function(self, p, rel, rp, x, y)
		self._pts = { { p, rel, rp, x or 0, y or 0 } }
	end
	blizzTarget.GetPoint = function(self, i)
		local pt = self._pts[i or 1]
		if pt then return pt[1], pt[2], pt[3], pt[4], pt[5] end
	end
	blizzTarget.ClearAllPoints = function(self) self._pts = {} end
	blizzTarget.GetNumPoints = function(self) return #self._pts end
	blizzTarget._mouseEnabled = true
	blizzTarget.EnableMouse = function(self, v) self._mouseEnabled = v and true or false end
	blizzTarget:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 250, -4)

	local container = CreateFrame("Frame", nil, blizzTarget)
	local content = CreateFrame("Frame", nil, blizzTarget)
	blizzTarget.TargetFrameContainer = container
	blizzTarget.TargetFrameContent = content
	local spellBar = CreateFrame("Frame", "TargetFrameSpellBar", blizzTarget)
	_G.TargetFrameSpellBar = spellBar

	ns.Set("unitFrames.mainEnabled", true)
	ns.Set("unitFrames.targetAuras", true)
	ns.Set("unitFrames.targetCastBarEnabled", true)
	UF._refreshAll()

	assert(UF._nativeHosted.target == true, "Target native host enabled when TargetFrameContainer present")
	assert(blizzTarget:GetParent() == UIParent, "hosted TargetFrame stays parented to UIParent")
	assert(blizzTarget:GetAlpha() == 1, "hosted TargetFrame parent alpha remains 1 for aura/cast children")
	assert(container:GetAlpha() == 0, "hosted TargetFrameContainer chrome hidden via alpha 0")
	assert(content:GetAlpha() == 0, "hosted TargetFrameContent chrome hidden via alpha 0")
	container:SetAlpha(1)
	assert(container:GetAlpha() == 0, "anti-reset hook keeps hosted TargetFrameContainer at alpha 0")
	local p, rel, rp, x, y = blizzTarget:GetPoint(1)
	assert(p == "TOPLEFT" and rel == tf.view.BarBox and rp == "BOTTOMLEFT" and x == -5 and y == 66,
		"hosted TargetFrame anchors directly below AzerothRoute Target BarBox")
	assert(blizzTarget._mouseEnabled == false, "hosted TargetFrame body ignores mouse clicks")
	assert(tf.frame:GetFrameLevel() > blizzTarget:GetFrameLevel(), "custom Target frame layers above hosted TargetFrame")
	assert(spellBar:GetParent() == blizzTarget, "TargetFrameSpellBar stays on hosted TargetFrame when castbar enabled")
	assert(not tf.view.AuraBox:IsShown(), "custom target AuraBox hidden in native host mode")
	assert(not tcb.frame:IsShown(), "custom targetCastEntry hidden in native host mode")

	-- Toggling castbar off hides TargetFrameSpellBar into UF_Hider while keeping host mode for auras.
	ns.Set("unitFrames.targetCastBarEnabled", false)
	UF._refreshAll()
	assert(UF._nativeHosted.target == true, "native host stays active while targetAuras enabled")
	assert(spellBar:GetParent() == AzerothRouteUnitFrameHider, "TargetFrameSpellBar moved to AzerothRouteUnitFrameHider when targetCastBarEnabled=false")

	-- Disabling main unit frames restores TargetFrame chrome, anchor, mouse, and TargetFrameSpellBar.
	ns.Set("unitFrames.mainEnabled", false)
	UF._refreshAll()
	assert(not UF._nativeHosted.target, "native host clears when mainEnabled=false")
	assert(container:GetAlpha() == 1, "TargetFrameContainer alpha restored on unhost")
	assert(content:GetAlpha() == 1, "TargetFrameContent alpha restored on unhost")
	assert(spellBar:GetParent() == blizzTarget, "TargetFrameSpellBar restored to TargetFrame on unhost")
	assert(blizzTarget._mouseEnabled == true, "TargetFrame mouse restored on unhost")
	local rp1, rrel, _, rx, ry = blizzTarget:GetPoint(1)
	assert(rp1 == "TOPLEFT" and rrel == UIParent and rx == 250 and ry == -4,
		"TargetFrame original anchor restored on unhost")

	-- Clean up mocked sub-chrome so subsequent tests see standard mock TargetFrame.
	blizzTarget.TargetFrameContainer = origContainer
	blizzTarget.TargetFrameContent = origContent
	_G.TargetFrameSpellBar = origSB
	blizzTarget.SetPoint = origSetPoint
	blizzTarget.GetPoint = origGetPoint
	blizzTarget.ClearAllPoints = origClear
	blizzTarget.GetNumPoints = origNumPts
	blizzTarget.EnableMouse = origEnableMouse
	tf.frame.SetFrameLevel = origTfSetLvl
	tf.frame.GetFrameLevel = origTfGetLvl
	tf.frame._flvl = nil
	blizzTarget._pts = nil
	blizzTarget._mouseEnabled = nil
	ns.Set("unitFrames.mainEnabled", true)
	ns.Set("unitFrames.targetCastBarEnabled", true)
	UF._refreshAll()

	-- 9g-2. Dragonflight/Midnight TargetFrameContentMain + Contextual + auraPools + UpdateAuras visibility.
	local origAuraPools = blizzTarget.auraPools
	local origUpdateAuras = blizzTarget.UpdateAuras
	local dfContainer = CreateFrame("Frame", nil, blizzTarget)
	local dfContent = CreateFrame("Frame", "TargetFrameContent", blizzTarget)
	local dfMain = CreateFrame("Frame", nil, dfContent)
	local dfCtx = CreateFrame("Frame", nil, dfContent)
	dfCtx.QuestIcon = CreateFrame("Frame", nil, dfCtx)
	dfCtx.PvpBackgroundIcon = CreateFrame("Frame", nil, dfCtx)
	dfCtx.PingIconFrame = CreateFrame("Frame", nil, dfCtx)
	dfCtx.Auras = CreateFrame("Frame", nil, dfCtx)
	dfCtx.Auras._ignoreParentAlpha = false
	dfCtx.Auras.SetIgnoreParentAlpha = function(self, v) self._ignoreParentAlpha = v and true or false end
	dfCtx.Auras:SetAlpha(0)
	dfContent.TargetFrameContentMain = dfMain
	dfContent.TargetFrameContentContextual = dfCtx
	blizzTarget.TargetFrameContainer = dfContainer
	blizzTarget.TargetFrameContent = dfContent

	local sb2 = CreateFrame("Frame", "TargetFrameSpellBar", blizzTarget)
	sb2._ignoreParentAlpha = false
	sb2.SetIgnoreParentAlpha = function(self, v) self._ignoreParentAlpha = v and true or false end
	_G.TargetFrameSpellBar = sb2

	local activeBtns = {}
	local aura1 = CreateFrame("Button", nil, dfContent)
	aura1.auraInstanceID = 101
	aura1._ignoreParentAlpha = false
	aura1.SetIgnoreParentAlpha = function(self, v) self._ignoreParentAlpha = v and true or false end
	aura1:SetAlpha(0)
	activeBtns[1] = aura1

	blizzTarget.auraPools = {
		EnumerateActive = function()
			local idx = 0
			return function()
				idx = idx + 1
				return activeBtns[idx]
			end
		end,
	}
	blizzTarget.UpdateAuras = function()
		if not activeBtns[2] then
			local aura2 = CreateFrame("Button", nil, dfCtx)
			aura2.auraInstanceID = 102
			aura2._ignoreParentAlpha = false
			aura2.SetIgnoreParentAlpha = function(self, v) self._ignoreParentAlpha = v and true or false end
			aura2:SetAlpha(0)
			activeBtns[2] = aura2
		end
	end

	ns.Set("unitFrames.mainEnabled", true)
	ns.Set("unitFrames.targetAuras", true)
	ns.Set("unitFrames.targetCastBarEnabled", true)
	UF._refreshAll()

	assert(dfContainer:GetAlpha() == 0, "TargetFrameContainer hidden")
	assert(dfContent:GetAlpha() == 1, "TargetFrameContent container stays alpha 1 so aura children stay visible")
	assert(dfCtx:GetAlpha() == 1, "TargetFrameContentContextual stays alpha 1")
	assert(dfMain:GetAlpha() == 0, "TargetFrameContentMain body hidden via alpha 0")
	assert(dfCtx.QuestIcon:GetAlpha() == 0, "Contextual QuestIcon chrome hidden via alpha 0")
	assert(dfCtx.PvpBackgroundIcon:GetAlpha() == 0, "Contextual PvpBackgroundIcon chrome hidden via alpha 0")
	assert(dfCtx.PingIconFrame:GetAlpha() == 0, "Contextual PingIconFrame chrome hidden via alpha 0")
	assert(dfCtx.Auras._ignoreParentAlpha == true and dfCtx.Auras:GetAlpha() == 1,
		"hosted TargetFrameContentContextual.Auras stays visible")
	assert(aura1._ignoreParentAlpha == true and aura1:GetAlpha() == 1, "hosted aura button keeps full alpha")
	assert(sb2._ignoreParentAlpha == true and sb2:GetAlpha() == 1, "hosted TargetFrameSpellBar keeps full alpha")

	blizzTarget:UpdateAuras()
	assert(activeBtns[2] and activeBtns[2]._ignoreParentAlpha == true and activeBtns[2]:GetAlpha() == 1,
		"UpdateAuras hook keeps newly pooled aura buttons visible")

	ns.Set("unitFrames.targetAuras", false)
	UF._refreshAll()
	assert(dfCtx.Auras:GetAlpha() == 0 and dfCtx.Auras._ignoreParentAlpha == false,
		"TargetFrameContentContextual.Auras hidden when targetAuras=false")
	ns.Set("unitFrames.targetAuras", true)

	ns.Set("unitFrames.mainEnabled", false)
	UF._refreshAll()
	assert(dfMain:GetAlpha() == 1, "TargetFrameContentMain restored on unhost")
	assert(dfCtx.QuestIcon:GetAlpha() == 1, "QuestIcon restored on unhost")
	assert(dfCtx.PvpBackgroundIcon:GetAlpha() == 1, "PvpBackgroundIcon restored on unhost")
	assert(dfCtx.PingIconFrame:GetAlpha() == 1, "PingIconFrame restored on unhost")
	assert(dfCtx.Auras:GetAlpha() == 1 and dfCtx.Auras._ignoreParentAlpha == false,
		"TargetFrameContentContextual.Auras restored on unhost")
	assert(aura1._ignoreParentAlpha == false, "aura button SetIgnoreParentAlpha restored on unhost")
	assert(activeBtns[2]._ignoreParentAlpha == false, "second aura button SetIgnoreParentAlpha restored on unhost")
	assert(sb2._ignoreParentAlpha == false, "TargetFrameSpellBar SetIgnoreParentAlpha restored on unhost")

	blizzTarget.TargetFrameContainer = origContainer
	blizzTarget.TargetFrameContent = origContent
	blizzTarget.auraPools = origAuraPools
	blizzTarget.UpdateAuras = origUpdateAuras
	_G.TargetFrameSpellBar = origSB
	ns.Set("unitFrames.mainEnabled", true)
	ns.Set("unitFrames.targetCastBarEnabled", true)
	UF._refreshAll()
end

-- 9h. Player-cast auras render larger than other auras without overlapping.
do
	local tf = UF._frames.target
	local origCUnitAuras = C_UnitAuras
	local origUnitIsFriend = UnitIsFriend
	local origUnitCanAttack = UnitCanAttack
	local origSetSize, origSetPoint = {}, {}
	for i = 1, 3 do
		local b = assert(UFS.AcquireAuraButton(tf.view, i))
		origSetSize[i] = b.SetSize
		origSetPoint[i] = b.SetPoint
		b.SetSize = function(self, w, h)
			self._sz = { w, h }
			if origSetSize[i] then return origSetSize[i](self, w, h) end
		end
		b.SetPoint = function(self, p, rel, rp, x, y)
			self._pt = { p, rel, rp, x, y }
			if origSetPoint[i] then return origSetPoint[i](self, p, rel, rp, x, y) end
		end
	end

	UnitIsFriend = function() return true end
	UnitCanAttack = function() return false end
	C_UnitAuras = {
		GetUnitAuras = function(_, filter)
			if filter == "HELPFUL" then
				return {
					{ icon = "Interface\\Icons\\MyBuff", isFromPlayerOrPlayerPet = true, auraInstanceID = 901 },
					{ icon = "Interface\\Icons\\OtherBuff", sourceUnit = "party1", auraInstanceID = 902 },
				}
			elseif filter == "HARMFUL" then
				return {
					{ icon = "Interface\\Icons\\TargetDebuff", sourceUnit = "target", auraInstanceID = 903 },
				}
			end
			return {}
		end,
	}
	mock:Fire("UNIT_AURA", "target")

	local b1, b2, b3 = tf.view.AuraButtons[1], tf.view.AuraButtons[2], tf.view.AuraButtons[3]
	assert(b1._isMine == true and b1._auraSize == UFS.AURA_SIZE_MINE, "player-cast buff marked larger")
	assert(b1._sz[1] == 25 and b1._sz[2] == 25, "player-cast buff sized 25x25")
	assert(b2._isMine == false and b2._auraSize == UFS.AURA_SIZE, "other buff keeps base aura size")
	assert(b2._sz[1] == 21 and b2._sz[2] == 21, "other buff sized 21x21")
	assert(b2._pt[4] == (UFS.AURA_SIZE_MINE + UFS.AURA_GAP) and b2._pt[5] == 0,
		"second buff shifts right past larger 25x25 buff without overlap")
	assert(b3._pt[4] == 0 and b3._pt[5] == -(UFS.AURA_SIZE_MINE + UFS.AURA_GROUP_GAP),
		"debuff row clears taller player-cast buff height + group gap")

	-- Secret isFromPlayerOrPlayerPet / sourceUnit safely defaults to base size.
	C_UnitAuras = {
		GetUnitAuras = function(_, filter)
			if filter == "HELPFUL" then
				return {
					{ icon = "Interface\\Icons\\SecretSrc", isFromPlayerOrPlayerPet = secret, sourceUnit = secret, auraInstanceID = 904 },
				}
			end
			return {}
		end,
	}
	mock:Fire("UNIT_AURA", "target")
	assert(b1._isMine == false and b1._auraSize == UFS.AURA_SIZE and b1._sz[1] == UFS.AURA_SIZE,
		"secret aura ownership safely falls back to base aura size")

	for i = 1, 3 do
		local b = tf.view.AuraButtons[i]
		b.SetSize = origSetSize[i]
		b.SetPoint = origSetPoint[i]
		b._sz = nil
		b._pt = nil
	end
	C_UnitAuras = origCUnitAuras
	UnitIsFriend = origUnitIsFriend
	UnitCanAttack = origUnitCanAttack
end

-- 9i. Heal prediction, damage/heal absorbs, over-absorb glows, and WoW 12.0 calculator path.
do
	local function spyBars(view)
		local origMM, origVal = {}, {}
		for _, k in ipairs({ "MyHealBar", "OtherHealBar", "AbsorbBar", "HealAbsorbBar" }) do
			local b = assert(view[k], "missing prediction bar: " .. k)
			origMM[k] = b.SetMinMaxValues
			origVal[k] = b.SetValue
			b.SetMinMaxValues = function(self, lo, hi)
				self._min, self._max = lo, hi
				if origMM[k] then return origMM[k](self, lo, hi) end
			end
			b.SetValue = function(self, v)
				self._val = v
				if origVal[k] then return origVal[k](self, v) end
			end
		end
		return function()
			for _, k in ipairs({ "MyHealBar", "OtherHealBar", "AbsorbBar", "HealAbsorbBar" }) do
				view[k].SetMinMaxValues = origMM[k]
				view[k].SetValue = origVal[k]
			end
		end
	end

	-- Structural checks & width sync across style changes.
	assert(pf.view.HealthClip and pf.view.OverAbsorbGlow and pf.view.OverHealAbsorbGlow,
		"player frame must build HealthClip and over-absorb glow textures")
	local origCreateFrame = CreateFrame
	local reverseCalled = false
	CreateFrame = function(kind, name, parent, template)
		local f = origCreateFrame(kind, name, parent, template)
		if kind == "StatusBar" then
			f.SetReverseFill = function(self, v) if v == true then reverseCalled = true end end
		end
		return f
	end
	local scratchFrame = origCreateFrame("Frame", nil, UIParent)
	UFS.BuildUnitFrame(scratchFrame, { kind = "player" })
	CreateFrame = origCreateFrame
	assert(reverseCalled, "HealAbsorbBar configures SetReverseFill(true)")

	local seenW = nil
	local origSetW = pf.view.MyHealBar.SetWidth
	pf.view.MyHealBar.SetWidth = function(self, w)
		seenW = w
		if origSetW then return origSetW(self, w) end
	end
	ns.Set("unitFrames.style", "addon")
	assert(seenW == UFS.SIZES.player.addon.w - 2, "addon style syncs prediction bar width to full inner width")
	ns.Set("unitFrames.style", "forever")
	pf.view.MyHealBar.SetWidth = origSetW

	local restorePf = spyBars(pf.view)
	local restoreTf = spyBars(tf.view)

	-- Legacy API path (UnitGetIncomingHeals / UnitGetTotalAbsorbs / UnitGetTotalHealAbsorbs).
	local origInc, origAbs, origHAbs =
		rawget(_G, "UnitGetIncomingHeals"), rawget(_G, "UnitGetTotalAbsorbs"), rawget(_G, "UnitGetTotalHealAbsorbs")
	local mockIncMy, mockIncAll, mockAbs, mockHAbs = 600, 900, 500, 200
	_G.UnitGetIncomingHeals = function(u, caster)
		if u ~= "player" then return 0 end
		return caster == "player" and mockIncMy or mockIncAll
	end
	_G.UnitGetTotalAbsorbs = function(u) return u == "player" and mockAbs or 0 end
	_G.UnitGetTotalHealAbsorbs = function(u) return u == "player" and mockHAbs or 0 end

	mock:Fire("UNIT_HEAL_PREDICTION", "player")
	mock:Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
	mock:Fire("UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "player")
	assert(pf.view.MyHealBar._max == 4000 and pf.view.MyHealBar._val == 600, "MyHealBar receives player incoming heals")
	assert(pf.view.OtherHealBar._val == 300, "OtherHealBar receives remaining incoming heals (all - player)")
	assert(pf.view.AbsorbBar._val == 500, "AbsorbBar receives total damage absorbs")
	assert(pf.view.HealAbsorbBar._val == 200, "HealAbsorbBar receives total heal absorbs")
	assert(pf.view.OverAbsorbGlow:GetAlpha() == 1, "OverAbsorbGlow shows when hp + heals + absorbs exceeds max")
	assert(pf.view.OverHealAbsorbGlow:GetAlpha() == 0, "OverHealAbsorbGlow stays hidden when heal absorb <= hp")

	-- Over-heal-absorb threshold.
	mockHAbs = 3500
	mock:Fire("UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "player")
	assert(pf.view.OverHealAbsorbGlow:GetAlpha() == 1, "OverHealAbsorbGlow shows when heal absorb exceeds current hp")

	-- Dead unit clears prediction bars and glows.
	unitState.player.dead = true
	mock:Fire("PLAYER_DEAD")
	assert(pf.view.MyHealBar._val == 0 and pf.view.OtherHealBar._val == 0
		and pf.view.AbsorbBar._val == 0 and pf.view.HealAbsorbBar._val == 0,
		"dead unit clears all heal prediction and absorb bars")
	assert(pf.view.OverAbsorbGlow:GetAlpha() == 0 and pf.view.OverHealAbsorbGlow:GetAlpha() == 0,
		"dead unit clears over-absorb glows")
	unitState.player.dead = nil
	mock:Fire("PLAYER_ALIVE")

	-- Secret values on legacy prediction API must not throw.
	mockIncMy, mockIncAll, mockAbs, mockHAbs = secret, secret, secret, secret
	mock:Fire("UNIT_HEAL_PREDICTION", "player")
	assert(pf.view.MyHealBar._val == secret and pf.view.OtherHealBar._val == 0
		and pf.view.AbsorbBar._val == secret and pf.view.HealAbsorbBar._val == secret,
		"secret legacy prediction values pass safely without arithmetic")

	-- WoW 12.0 / Forever native calculator path (CreateUnitHealPredictionCalculator + UnitGetDetailedHealPrediction).
	local origCreateCalc = rawget(_G, "CreateUnitHealPredictionCalculator")
	local origGetDetailed = rawget(_G, "UnitGetDetailedHealPrediction")
	local origEnum = rawget(_G, "Enum")
	local origIsSecret = issecretvalue
	local secretDmgBool, secretHealAbsBool = {}, {}
	issecretvalue = function(v) return v == secret or v == secretDmgBool or v == secretHealAbsBool end

	local clampSeen = {}
	local detailCalls = {}
	local calcObj = {
		SetIncomingHealClampMode = function(_, m) clampSeen.inc = m end,
		SetDamageAbsorbClampMode = function(_, m) clampSeen.dmg = m end,
		SetHealAbsorbClampMode = function(_, m) clampSeen.heal = m end,
		GetMaximumHealth = function() return secret end,
		GetIncomingHeals = function() return secret, secret, secret, secret end,
		GetDamageAbsorbs = function() return secret, secretDmgBool end,
		GetHealAbsorbs = function() return secret, secretHealAbsBool end,
	}
	_G.Enum = {
		UnitIncomingHealClampMode = { MissingHealth = 1 },
		UnitDamageAbsorbClampMode = { MissingHealth = 2 },
		UnitHealAbsorbClampMode = { CurrentHealth = 3 },
	}
	_G.CreateUnitHealPredictionCalculator = function() return calcObj end
	_G.UnitGetDetailedHealPrediction = function(u, healer, calc)
		detailCalls[#detailCalls + 1] = { u, healer, calc }
	end

	local glowCalls = {}
	for _, pair in ipairs({
		{ pf.view.OverAbsorbGlow, "player_dmg" },
		{ pf.view.OverHealAbsorbGlow, "player_heal" },
		{ tf.view.OverAbsorbGlow, "target_dmg" },
		{ tf.view.OverHealAbsorbGlow, "target_heal" },
	}) do
		local tex, tag = pair[1], pair[2]
		tex._origSetAlphaFromBoolean = tex.SetAlphaFromBoolean
		tex.SetAlphaFromBoolean = function(_, flag, aTrue, aFalse)
			glowCalls[tag] = { flag, aTrue, aFalse }
		end
	end

	UF._resetHealCalc()
	inCombat = true
	mock:Fire("UNIT_HEAL_PREDICTION", "player")
	mock:Fire("UNIT_HEAL_PREDICTION", "target")
	inCombat = false

	assert(#detailCalls == 2 and detailCalls[1][1] == "player" and detailCalls[1][2] == "player" and detailCalls[1][3] == calcObj,
		"UnitGetDetailedHealPrediction invoked with unit, player, and calculator")
	assert(clampSeen.inc == 1 and clampSeen.dmg == 2 and clampSeen.heal == 3,
		"heal prediction calculator configures MissingHealth/CurrentHealth clamp modes")
	assert(pf.view.MyHealBar._max == secret and pf.view.MyHealBar._val == secret
		and pf.view.OtherHealBar._val == secret and pf.view.AbsorbBar._val == secret
		and pf.view.HealAbsorbBar._val == secret,
		"calculator secret health/heal/absorb values route straight to StatusBars")
	assert(tf.view.MyHealBar._val == secret and tf.view.AbsorbBar._val == secret,
		"target frame also receives native calculator prediction values")
	assert(glowCalls.player_dmg and glowCalls.player_dmg[1] == secretDmgBool and glowCalls.player_dmg[2] == 1 and glowCalls.player_dmg[3] == 0,
		"OverAbsorbGlow routes secret clamped boolean through SetAlphaFromBoolean")
	assert(glowCalls.player_heal and glowCalls.player_heal[1] == secretHealAbsBool and glowCalls.player_heal[2] == 1 and glowCalls.player_heal[3] == 0,
		"OverHealAbsorbGlow routes secret clamped boolean through SetAlphaFromBoolean")

	for _, tex in ipairs({ pf.view.OverAbsorbGlow, pf.view.OverHealAbsorbGlow, tf.view.OverAbsorbGlow, tf.view.OverHealAbsorbGlow }) do
		tex.SetAlphaFromBoolean = tex._origSetAlphaFromBoolean
		tex._origSetAlphaFromBoolean = nil
	end
	issecretvalue = origIsSecret
	_G.CreateUnitHealPredictionCalculator = origCreateCalc
	_G.UnitGetDetailedHealPrediction = origGetDetailed
	_G.Enum = origEnum
	UF._resetHealCalc()
	_G.UnitGetIncomingHeals, _G.UnitGetTotalAbsorbs, _G.UnitGetTotalHealAbsorbs = origInc, origAbs, origHAbs
	restorePf()
	restoreTf()
	mock:Fire("PLAYER_ENTERING_WORLD")
end

-- 9b. Phase 0 regression tests: granular events, power dedup, zero-idle castbar, debug commands.
do
	ns.Set("unitFrames.mainEnabled", true)
	ns.Set("unitFrames.castBarEnabled", true)
	ns.Set("unitFrames.healthText", "numeric")
	mock:RunTimers(2)

	local pf = assert(UF._frames.player)
	local tf = assert(UF._frames.target)
	local cb = assert(UF._castEntry())

	-- Zero-idle castbar when not casting
	assert(cb.frame:GetScript("OnUpdate") == nil, "idle castbar must have no OnUpdate script")

	-- Granular event dispatch: UNIT_HEALTH and UNIT_POWER_UPDATE must NOT trigger SetPortraitTexture or aura rebuilds
	local portraitCalls, auraLayoutCalls = 0, 0
	local origPortrait = _G.SetPortraitTexture
	_G.SetPortraitTexture = function(tex, unit)
		portraitCalls = portraitCalls + 1
		if origPortrait then origPortrait(tex, unit) end
	end
	local origLayoutAura = UFS.LayoutAuraButtons
	UFS.LayoutAuraButtons = function(...)
		auraLayoutCalls = auraLayoutCalls + 1
		return origLayoutAura(...)
	end

	unitState.player.hp = 2500
	mock:Fire("UNIT_HEALTH", "player")
	assert(pf.view.HealthText:GetText() == "2500 / 4000", "UNIT_HEALTH updates health text")
	assert(portraitCalls == 0, "UNIT_HEALTH must not re-run SetPortraitTexture (was " .. portraitCalls .. ")")
	assert(auraLayoutCalls == 0, "UNIT_HEALTH must not rebuild auras")

	unitState.target.hp = 500
	mock:Fire("UNIT_HEALTH", "target")
	assert(tf.view.HealthText:GetText() == "500 / 1000", "UNIT_HEALTH updates target health text")
	assert(portraitCalls == 0, "target UNIT_HEALTH must not re-run SetPortraitTexture")
	assert(auraLayoutCalls == 0, "target UNIT_HEALTH must not rebuild target auras")

	unitState.player.pw = 1234
	mock:Fire("UNIT_POWER_UPDATE", "player")
	assert(pf.view.PowerText:GetText() == "1234", "UNIT_POWER_UPDATE updates power text")
	assert(portraitCalls == 0 and auraLayoutCalls == 0, "UNIT_POWER_UPDATE must not touch portrait or auras")

	mock:Fire("UNIT_PORTRAIT_UPDATE", "player")
	assert(portraitCalls == 1, "UNIT_PORTRAIT_UPDATE updates portrait")
	assert(auraLayoutCalls == 0, "UNIT_PORTRAIT_UPDATE must not rebuild auras")

	mock:Fire("UNIT_AURA", "target")
	assert(auraLayoutCalls == 1 and portraitCalls == 1, "UNIT_AURA updates only auras")

	-- Same-frame UNIT_POWER_FREQUENT + UNIT_POWER_UPDATE deduplication
	local origGetTime = _G.GetTime
	local fakeNow = 2000.0
	_G.GetTime = function() return fakeNow end
	local powerBarSets = 0
	local origPowerSetValue = pf.view.PowerBar.SetValue
	pf.view.PowerBar.SetValue = function(self, v, ...)
		powerBarSets = powerBarSets + 1
		if origPowerSetValue then return origPowerSetValue(self, v, ...) end
	end

	unitState.player.pw = 1500
	mock:Fire("UNIT_POWER_FREQUENT", "player")
	mock:Fire("UNIT_POWER_UPDATE", "player")
	assert(powerBarSets == 1, "same-frame UNIT_POWER_UPDATE after UNIT_POWER_FREQUENT must be deduplicated (got " .. powerBarSets .. ")")

	fakeNow = 2000.1
	unitState.player.pw = 1600
	mock:Fire("UNIT_POWER_UPDATE", "player")
	assert(powerBarSets == 2, "UNIT_POWER_UPDATE on later frame updates power bar")

	pf.view.PowerBar.SetValue = origPowerSetValue

	-- Zero-idle castbar lifecycle (numeric timestamps -> OnUpdate attached, stop -> detached)
	castInfo = { "Holy Light", "Holy Light", 135920, 2000000, 2002500, false, nil, false }
	mock:Fire("UNIT_SPELLCAST_START", "player")
	assert(cb.active == true and type(cb.frame:GetScript("OnUpdate")) == "function",
		"numeric cast attaches OnUpdate while active")
	castInfo = nil
	mock:Fire("UNIT_SPELLCAST_STOP", "player")
	assert(cb.active == false and cb.frame:GetScript("OnUpdate") == nil,
		"stopCast detaches castbar OnUpdate")

	-- DurationObject + C_DurationUtil.CreateDurationTextBinding (zero OnUpdate!)
	local origCastDur = _G.UnitCastingDuration
	local origDurUtil = _G.C_DurationUtil
	local bindCount, unbindCount = 0, 0
	local fakeDurObj = { GetRemainingDuration = function() return 1.8 end }
	_G.UnitCastingDuration = function(u) return u == "player" and fakeDurObj or nil end
	_G.C_DurationUtil = {
		CreateDurationTextBinding = function()
			bindCount = bindCount + 1
			return { Unbind = function() unbindCount = unbindCount + 1 end }
		end,
	}
	castInfo = { "Flash of Light", "Flash of Light", 135907, secret, secret, false, nil, false }
	mock:Fire("UNIT_SPELLCAST_START", "player")
	assert(bindCount == 1, "secret cast duration binds via C_DurationUtil.CreateDurationTextBinding")
	assert(cb.frame:GetScript("OnUpdate") == nil, "bound DurationObject castbar runs with ZERO OnUpdate")
	castInfo = nil
	mock:Fire("UNIT_SPELLCAST_STOP", "player")
	assert(unbindCount == 1, "stopCast unbinds C_DurationUtil text binding")

	-- Debug commands remain registered and runnable
	local origPrint = ns.Print
	local debugLines = {}
	ns.Print = function(msg) debugLines[#debugLines + 1] = tostring(msg) end
	ns.RunCommand("ufdebug")
	assert(#debugLines >= 3, "/ar ufdebug prints diagnostic summary")
	debugLines = {}
	ns.RunCommand("ufdump")
	assert(#debugLines >= 1, "/ar ufdump prints frame dump")
	ns.Print = origPrint

	_G.UnitCastingDuration = origCastDur
	_G.C_DurationUtil = origDurUtil
	_G.GetTime = origGetTime
	_G.SetPortraitTexture = origPortrait
	UFS.LayoutAuraButtons = origLayoutAura

	ns.Set("unitFrames.mainEnabled", false)
	ns.Set("unitFrames.castBarEnabled", false)
	ns.Set("unitFrames.healthText", "percent")
	mock:RunTimers(2)
end

-- 10. Multi-language coverage across all 9 non-English locales.
local REQUIRED_TRANSLATED = {
	"Unit frames", "Frames", "Colours", "Enable frames", "Frame style", "Look",
	"Health", "Class colours", "Reaction", "Power", "Main frames", "Party frames",
	"Player cast bar", "Pet frame", "Target of Target", "Focus frame",
	"Target buffs & debuffs", "Target & focus cast bars", "Target cast bar", "Focus cast bar",
	"Full player names", "Simple pet frame", "Simple Target of Target", "Frame scale",
	"Modern", "Health text", "Percentage", "Numeric value", "Both", "None",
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

-- 11. Mirror consistency check with tools/fork/files.
local function readAll(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end
for _, pair in ipairs({
	{ "addon/AzerothRoute/UI/CombatCore.lua", "tools/fork/files/UI/CombatCore.lua" },
	{ "addon/AzerothRoute/UI/UnitFrames.lua", "tools/fork/files/UI/UnitFrames.lua" },
	{ "addon/AzerothRoute/UI/UnitFramesDebug.lua", "tools/fork/files/UI/UnitFramesDebug.lua" },
	{ "addon/AzerothRoute/UI/UnitFrameSkin.lua", "tools/fork/files/UI/UnitFrameSkin.lua" },
	{ "addon/AzerothRoute_Options/UI/Looks/UnitFrames.lua", "tools/fork/files/UI/UnitFrameOptions.lua" },
	{ "addon/AzerothRoute/Core/Identity.lua", "tools/fork/files/Core/Identity.lua" },
}) do
	assert(readAll(pair[1]) == readAll(pair[2]), pair[1] .. " must match " .. pair[2] .. " byte-for-byte")
end

print("unit frames: custom secure frames, 3 styles, 4 skins, target/focus auras & castbars, indicators, combat/secret safety, movers, colours, and 10 locales checked")
