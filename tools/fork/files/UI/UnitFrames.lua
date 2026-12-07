-- AzerothRoute custom unit frames & player cast bar (GPL-3.0-only).
-- Opt-in replacements for Blizzard's player, target, pet, target-of-target,
-- focus, party frames, and player cast bar, built for WoW: Forever (16001)
-- combat lockdown and secret-value rules.
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local UFS = ns.UnitFrameSkin
local CC = ns.CombatCore
if not UFS then return end

local readable = (CC and CC.Readable) or (Compat and Compat.Readable) or function(v) return v end
local isSecret = (CC and CC.IsSecret) or (Compat and Compat.IsSecret) or function(v)
	return v ~= nil and issecretvalue ~= nil and issecretvalue(v) and true or false
end
local floor, max = math.floor, math.max

local UF = {}
ns.UnitFrames = UF

local PREFIX = "unitFrames."

local defaultColors = {
	defaultHealth = false,
	tappedOffline = false,
	hostile = false,
	neutral = false,
	friendly = false,
	mana = false,
	rage = false,
	energy = false,
	focus = false,
	cast = false,
	channel = false,
}
for _, c in ipairs(UFS.CLASSES) do defaultColors[c[1]] = false end

UF.DEFAULT_POS = {
	player = { "CENTER", "CENTER", -230, -155 },
	target = { "CENTER", "CENTER", 230, -155 },
	pet = { "CENTER", "CENTER", -230, -218 },
	targettarget = { "CENTER", "CENTER", 267, -246 },
	focus = { "CENTER", "CENTER", -230, -68 },
	party = { "LEFT", "LEFT", 24, 90 },
	boss = { "RIGHT", "RIGHT", -36, 40 },
	raid = { "LEFT", "LEFT", 18, 0 },
	castbar = { "CENTER", "CENTER", 0, -235 },
	targetCastbar = { "CENTER", "CENTER", 230, -230 },
	focusCastbar = { "CENTER", "CENTER", -230, -135 },
}

local defaultPos = {}
for k in pairs(UF.DEFAULT_POS) do defaultPos[k] = false end

ns.RegisterDefaults("unitFrames", {
	mainEnabled = false,
	partyEnabled = false,
	bossEnabled = false,
	raidEnabled = false,
	castBarEnabled = false,
	targetCastBarEnabled = true,
	petEnabled = true,
	targetOfTargetEnabled = true,
	focusEnabled = true,
	targetAuras = true,
	onlyMyDebuffs = false,
	lowHealthTint = false,
	damageTrail = true,
	style = "forever",
	healthText = "percent",
	fullNames = true,
	simplePet = false,
	simpleToT = false,
	scale = 1,
	colors = defaultColors,
	pos = defaultPos,
})

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

-- Classic is the game's own UI (Theme.NativeUI): the module stands down, its toggles kept.
local function nativeUI()
	return ns.Theme and ns.Theme.NativeUI and ns.Theme.NativeUI() or false
end

local function isEnabled(key)
	return not nativeUI() and ns.Get and ns.Get(PREFIX .. key) and true or false
end

local function activeStyle()
	return UFS.NormalizeStyle(ns.Get and ns.Get(PREFIX .. "style"))
end

local function activeHealthText()
	return UFS.NormalizeHealthText(ns.Get and ns.Get(PREFIX .. "healthText"))
end

local function activeScale()
	local s = tonumber(ns.Get and ns.Get(PREFIX .. "scale")) or 1
	return max(0.5, math.min(2, s))
end

local function posFor(id)
	local saved = ns.Get and ns.Get(PREFIX .. "pos." .. id)
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	local def = UF.DEFAULT_POS[id] or UF.DEFAULT_POS.player
	return def[1], def[2], def[3], def[4]
end

local function applyPos(frame, id)
	if not frame or inCombat() then return end
	local p, rp, x, y = posFor(id)
	frame:ClearAllPoints()
	frame:SetPoint(p, UIParent, rp, x, y)
end

-- Non-destructive Blizzard frame hiding via a hidden parent frame.
local hider
local savedParents = {}
local restorePlayerShown = false
local pendingRefresh = false
local previewing = false

local function getHider()
	if not hider and CreateFrame then
		hider = CreateFrame("Frame", "AzerothRouteUnitFrameHider", UIParent)
		if hider.Hide then hider:Hide() end
	end
	return hider
end

local function setBlizzHidden(globalName, hide)
	local blizz = rawget(_G, globalName)
	if not blizz or not blizz.SetParent then return end
	if inCombat() then
		pendingRefresh = true
		return
	end
	-- Parking under the hidden parent lets Blizzard keep updating conditional
	-- visibility (target, pet, party, casts) without drawing those frames.
	-- The always-present player frame also needs the Edit Mode Show guard.
	local harden = globalName == "PlayerFrame" and CC and CC.HideHardened
	if hide then
		if not savedParents[blizz] then
			savedParents[blizz] = (blizz.GetParent and blizz:GetParent()) or UIParent
			if harden then
				restorePlayerShown = not blizz.IsShown or readable(blizz:IsShown()) ~= false
			end
		end
		local h = getHider()
		if h and blizz:GetParent() ~= h then blizz:SetParent(h) end
		if harden then harden(blizz, true) end
	elseif savedParents[blizz] then
		if harden then harden(blizz, false) end
		blizz:SetParent(savedParents[blizz])
		savedParents[blizz] = nil
		if harden and restorePlayerShown then
			restorePlayerShown = false
			CC.ShowBase(blizz)
		end
	end
end

local frames = {} -- id -> entry
local nativeHosted = {} -- id -> true when hosting Blizzard auras/castbar
local nativeChromeHidden = {} -- obj -> orig alpha when sub-chrome hidden
local hookedAlpha = {} -- obj -> true
local savedBlizzPoints = {} -- blizz -> { point, rel, relPoint, x, y }
local savedBlizzScales = {} -- blizz -> orig scale
local hookedBlizzSetPoint = {} -- blizz -> true
local hookedBlizzAuras = {} -- blizz -> true
local repositioningBlizz = {} -- blizz -> true
local nativeWantAuras = {} -- id -> bool

local BLIZZ_CHROME_FIELDS = {
	"TargetFrameContainer", "threatIndicator", "threatNumericIndicator",
	"nameBackground", "Background", "Border", "TextureFrame",
	"textureFrame", "borderTexture", "healthbar", "manabar", "portrait",
	"pvpIcon", "leaderIcon", "raidTargetIcon", "questIcon", "petBattleIcon",
	"highLevelTexture", "levelText",
}

local BLIZZ_CONTEXTUAL_CHROME_FIELDS = {
	"QuestIcon", "LeaderIcon", "GuideIcon", "RaidTargetIcon", "PetBattleIcon",
	"PrestigeBadge", "PrestigePortrait", "PvpIcon", "PvpBackgroundIcon",
	"PingIconFrame", "HighLevelTexture", "NumericalThreat", "BossIcon",
	"ThreatIndicator", "HitIndicator", "RoleIcon",
}

local function isFrameObj(obj)
	return type(obj) == "table" and type(obj.SetAlpha) == "function"
end

local function nativeExtrasSupported(blizz)
	if type(blizz) ~= "table" then return false end
	return isFrameObj(blizz.TargetFrameContainer)
		or isFrameObj(blizz.TargetFrameContent)
		or isFrameObj(blizz.textureFrame)
		or isFrameObj(blizz.borderTexture)
end

local function setChromeObjHidden(obj, hide)
	if not isFrameObj(obj) then return end
	if hide then
		if nativeChromeHidden[obj] == nil then
			nativeChromeHidden[obj] = (obj.GetAlpha and obj:GetAlpha()) or 1
		end
		obj:SetAlpha(0)
		if hooksecurefunc and not hookedAlpha[obj] then
			hookedAlpha[obj] = true
			hooksecurefunc(obj, "SetAlpha", function(self, a)
				local ra = readable(a)
				if nativeChromeHidden[self] ~= nil and (ra == nil or ra > 0) then
					self:SetAlpha(0)
				end
			end)
		end
	elseif nativeChromeHidden[obj] ~= nil then
		local orig = nativeChromeHidden[obj]
		nativeChromeHidden[obj] = nil
		obj:SetAlpha(orig or 1)
	end
end

local function hideDirectTextRegions(frame, hide)
	if type(frame) ~= "table" or not frame.GetRegions then return end
	local regions = { frame:GetRegions() }
	for _, r in ipairs(regions) do
		if r and r.GetObjectType then
			local ot = r:GetObjectType()
			if ot == "Texture" or ot == "FontString" then
				setChromeObjHidden(r, hide)
			end
		end
	end
end

local function setSubChromeHidden(blizz, hide)
	if not blizz then return end
	for _, key in ipairs(BLIZZ_CHROME_FIELDS) do
		setChromeObjHidden(blizz[key], hide)
	end
	hideDirectTextRegions(blizz, hide)

	local content = blizz.TargetFrameContent
	if isFrameObj(content) then
		local main = content.TargetFrameContentMain
		local ctx = content.TargetFrameContentContextual
		if isFrameObj(main) or isFrameObj(ctx) then
			if isFrameObj(main) then
				setChromeObjHidden(main, hide)
			end
			if isFrameObj(ctx) then
				for _, key in ipairs(BLIZZ_CONTEXTUAL_CHROME_FIELDS) do
					setChromeObjHidden(ctx[key], hide)
				end
				hideDirectTextRegions(ctx, hide)
			end
		else
			setChromeObjHidden(content, hide)
		end
	end
end

local function forEachNativeAuraButton(blizz, blizzName, fn)
	if type(blizz) ~= "table" then return end
	local seen = {}
	local function visit(btn)
		if type(btn) == "table" and not seen[btn] then
			seen[btn] = true
			fn(btn)
		end
	end

	if type(blizz.auraPools) == "table" then
		local function scanPool(pool)
			if type(pool) == "table" and pool.EnumerateActive then
				pcall(function()
					for btn in pool:EnumerateActive() do
						visit(btn)
					end
				end)
			end
		end
		scanPool(blizz.auraPools)
		if type(blizz.auraPools.pools) == "table" then
			for _, subPool in pairs(blizz.auraPools.pools) do
				scanPool(subPool)
			end
		end
	end

	if type(blizzName) == "string" then
		for i = 1, 32 do
			visit(rawget(_G, blizzName .. "Buff" .. i))
			visit(rawget(_G, blizzName .. "Debuff" .. i))
		end
	end

	local function scanChildren(parent)
		if type(parent) ~= "table" or not parent.GetChildren then return end
		local ok, children = pcall(function() return { parent:GetChildren() } end)
		if not ok or type(children) ~= "table" then return end
		for _, c in ipairs(children) do
			if type(c) == "table" and not seen[c] then
				local hasIcon = type(c.Icon) == "table" or type(c.icon) == "table"
				local hasCd = type(c.Cooldown) == "table" or type(c.cooldown) == "table"
				local isAura = c.auraInstanceID ~= nil or (hasIcon and hasCd)
				if not isAura and type(c.GetName) == "function" then
					local okN, n = pcall(c.GetName, c)
					if okN and type(n) == "string" and (n:find("Buff", 1, true) or n:find("Debuff", 1, true) or n:find("Aura", 1, true)) then
						isAura = true
					end
				end
				if isAura then visit(c) end
			end
		end
	end
	scanChildren(blizz)
	if type(blizz.TargetFrameContent) == "table" then
		scanChildren(blizz.TargetFrameContent)
		local ctx = blizz.TargetFrameContent.TargetFrameContentContextual
		if type(ctx) == "table" then
			scanChildren(ctx)
			if type(ctx.Auras) == "table" then
				visit(ctx.Auras)
				scanChildren(ctx.Auras)
			end
		end
	end
end

local function syncNativeAuraVisibility(blizz, blizzName, wantAuras, unhosting)
	forEachNativeAuraButton(blizz, blizzName, function(btn)
		if unhosting then
			if btn.SetIgnoreParentAlpha then btn:SetIgnoreParentAlpha(false) end
			if btn.SetAlpha then btn:SetAlpha(1) end
		elseif wantAuras then
			if btn.SetIgnoreParentAlpha then btn:SetIgnoreParentAlpha(true) end
			if btn.SetAlpha then btn:SetAlpha(1) end
		else
			if btn.SetIgnoreParentAlpha then btn:SetIgnoreParentAlpha(false) end
			if btn.SetAlpha then btn:SetAlpha(0) end
		end
	end)
end

local function positionNativeHost(id)
	if not nativeHosted[id] then return end
	local blizzName = (id == "target") and "TargetFrame" or ((id == "focus") and "FocusFrame" or nil)
	local blizz = blizzName and rawget(_G, blizzName)
	local entry = frames[id]
	if not blizz or not entry or not entry.frame then return end
	if inCombat() then
		pendingRefresh = true
		return
	end
	if savedBlizzPoints[blizz] == nil and blizz.GetPoint then
		local okP, p, rel, rp, x, y = pcall(blizz.GetPoint, blizz, 1)
		if okP and p then
			savedBlizzPoints[blizz] = { p, rel or UIParent, rp or p, x or 0, y or 0 }
		end
	end
	if savedBlizzScales[blizz] == nil and blizz.GetScale then
		savedBlizzScales[blizz] = blizz:GetScale() or 1
	end
	if blizz.SetScale then blizz:SetScale(activeScale()) end
	local anchor = (entry.view and entry.view.BarBox) or entry.frame
	repositioningBlizz[blizz] = true
	if CC and CC.ClearAllPointsBase then CC.ClearAllPointsBase(blizz) elseif blizz.ClearAllPoints then blizz:ClearAllPoints() end
	if CC and CC.SetPointBase then CC.SetPointBase(blizz, "TOPLEFT", anchor, "BOTTOMLEFT", -5, 66) elseif blizz.SetPoint then blizz:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -5, 66) end
	repositioningBlizz[blizz] = false
	if blizz.GetFrameLevel and entry.frame.SetFrameLevel then
		entry.frame:SetFrameLevel((blizz:GetFrameLevel() or 1) + 4)
	end
	if hooksecurefunc and not hookedBlizzSetPoint[blizz] and blizz.SetPoint then
		hookedBlizzSetPoint[blizz] = true
		hooksecurefunc(blizz, "SetPoint", function(self)
			if nativeHosted[id] and not repositioningBlizz[self] and not inCombat() then
				positionNativeHost(id)
			end
		end)
	end
end

local function setNativeHost(id, blizzName, spellBarName, enableHost, wantAuras, wantCastBar)
	local blizz = rawget(_G, blizzName)
	if not blizz then
		nativeHosted[id] = nil
		nativeWantAuras[id] = nil
		return
	end
	local sb = (type(blizz.spellbar) == "table" and blizz.spellbar) or rawget(_G, spellBarName)
	if enableHost then
		if inCombat() then
			pendingRefresh = true
			return
		end
		nativeHosted[id] = true
		nativeWantAuras[id] = wantAuras and true or false
		if savedParents[blizz] then
			blizz:SetParent(savedParents[blizz])
			savedParents[blizz] = nil
		elseif blizz.GetParent and blizz:GetParent() ~= UIParent then
			blizz:SetParent(UIParent)
		end
		if blizz.SetAlpha then blizz:SetAlpha(1) end
		if blizz.EnableMouse then blizz:EnableMouse(false) end
		setSubChromeHidden(blizz, true)
		positionNativeHost(id)
		syncNativeAuraVisibility(blizz, blizzName, wantAuras, false)
		if hooksecurefunc and type(blizz.UpdateAuras) == "function" and hookedBlizzAuras[blizz] ~= blizz.UpdateAuras then
			hooksecurefunc(blizz, "UpdateAuras", function(self)
				if nativeHosted[id] then
					syncNativeAuraVisibility(self, blizzName, nativeWantAuras[id], false)
				end
			end)
			hookedBlizzAuras[blizz] = blizz.UpdateAuras
		end
		if type(sb) == "table" and sb.SetParent then
			if wantCastBar then
				if savedParents[sb] then
					sb:SetParent(savedParents[sb])
					savedParents[sb] = nil
				end
				if sb.SetIgnoreParentAlpha then sb:SetIgnoreParentAlpha(true) end
				if sb.SetAlpha then sb:SetAlpha(1) end
			else
				if sb.SetIgnoreParentAlpha then sb:SetIgnoreParentAlpha(false) end
				if not savedParents[sb] then
					savedParents[sb] = (sb.GetParent and sb:GetParent()) or blizz
				end
				local h = getHider()
				if h and sb:GetParent() ~= h then sb:SetParent(h) end
			end
		end
	elseif nativeHosted[id] then
		if inCombat() then
			pendingRefresh = true
			return
		end
		nativeHosted[id] = nil
		nativeWantAuras[id] = nil
		setSubChromeHidden(blizz, false)
		syncNativeAuraVisibility(blizz, blizzName, true, true)
		if blizz.EnableMouse then blizz:EnableMouse(true) end
		if savedBlizzScales[blizz] and blizz.SetScale then
			blizz:SetScale(savedBlizzScales[blizz])
			savedBlizzScales[blizz] = nil
		end
		if savedBlizzPoints[blizz] and blizz.ClearAllPoints and blizz.SetPoint then
			local pt = savedBlizzPoints[blizz]
			savedBlizzPoints[blizz] = nil
			repositioningBlizz[blizz] = true
			if CC and CC.ClearAllPointsBase then CC.ClearAllPointsBase(blizz) else blizz:ClearAllPoints() end
			if CC and CC.SetPointBase then CC.SetPointBase(blizz, pt[1], pt[2], pt[3], pt[4], pt[5]) else blizz:SetPoint(pt[1], pt[2], pt[3], pt[4], pt[5]) end
			repositioningBlizz[blizz] = false
		end
		if type(sb) == "table" then
			if sb.SetIgnoreParentAlpha then sb:SetIgnoreParentAlpha(false) end
			if savedParents[sb] and sb.SetParent then
				sb:SetParent(savedParents[sb])
				savedParents[sb] = nil
			end
		end
	end
end

local partyGroup -- container for party1..party4
local castEntry -- player cast bar entry
local targetCastEntry -- target cast bar entry
local focusCastEntry -- focus cast bar entry
local positionAttachedCastBar -- forward
local syncRangeTicker -- forward

local UNIT_SPECS = {
	{ id = "player", unit = "player", kind = "player", mirrored = false, group = "main" },
	{ id = "target", unit = "target", kind = "target", mirrored = true, group = "main" },
	{ id = "pet", unit = "pet", kind = "pet", mirrored = false, group = "pet" },
	{ id = "targettarget", unit = "targettarget", kind = "targettarget", mirrored = true, group = "tot" },
	{ id = "focus", unit = "focus", kind = "focus", mirrored = false, group = "focus" },
}

local function wantUnit(spec)
	if not isEnabled("mainEnabled") then return false end
	if spec.group == "pet" then return isEnabled("petEnabled") end
	if spec.group == "tot" then return isEnabled("targetOfTargetEnabled") end
	if spec.group == "focus" then return isEnabled("focusEnabled") end
	return true
end

local function simpleFor(spec)
	if spec.id == "pet" then return isEnabled("simplePet") end
	if spec.id == "targettarget" then return isEnabled("simpleToT") end
	return false
end

local function unitDisplayName(unit)
	local isPlayer = UnitIsPlayer and readable(UnitIsPlayer(unit)) == true
	if isPlayer and Compat and Compat.UnitFullName then
		local full, first = Compat.UnitFullName(unit)
		if type(full) == "string" and full ~= "" then
			return isEnabled("fullNames") and full or (first or full)
		end
	end
	if UnitName then
		local name = readable(UnitName(unit))
		if type(name) == "string" and name ~= "" then return name end
	end
	return ""
end

local function unitLevelText(unit)
	local text = ""
	if UnitLevel then
		local lvl = readable(UnitLevel(unit))
		if type(lvl) == "number" then
			if lvl < 0 then
				text = "??"
			elseif lvl > 0 then
				text = tostring(lvl)
			end
		end
	end
	if UnitClassification then
		local cls = readable(UnitClassification(unit))
		if cls == "worldboss" then
			return "??"
		elseif cls == "elite" and text ~= "" then
			text = text .. "+"
		elseif cls == "rareelite" and text ~= "" then
			text = text .. "R+"
		elseif cls == "rare" and text ~= "" then
			text = text .. "R"
		end
	end
	return text
end

local function updateRaidIcon(entry)
	local icon = entry and entry.view and entry.view.RaidIcon
	if not icon then return end
	if not entry.enabled or (UnitExists and readable(UnitExists(entry.unit)) == false) then
		icon:Hide()
		return
	end
	local idx = GetRaidTargetIndex and readable(GetRaidTargetIndex(entry.unit))
	if type(idx) == "number" and idx >= 1 and idx <= 8 then
		if SetRaidTargetIconTexture then
			pcall(SetRaidTargetIconTexture, icon, idx)
		elseif icon.SetTexCoord then
			local col = (idx - 1) % 4
			local row = floor((idx - 1) / 4)
			icon:SetTexCoord(col * 0.25, (col + 1) * 0.25, row * 0.25, (row + 1) * 0.25)
		end
		icon:Show()
	else
		icon:Hide()
	end
end

local function updatePlayerState(entry)
	local icon = entry and entry.id == "player" and entry.view and entry.view.StateIcon
	if not icon then return end
	if not entry.enabled then
		icon:Hide()
		return
	end
	local inFight = UnitAffectingCombat and readable(UnitAffectingCombat("player")) == true
	if inFight then
		if icon.SetTexCoord then icon:SetTexCoord(0.5, 1, 0, 0.49) end
		icon:Show()
	elseif IsResting and readable(IsResting()) == true then
		if icon.SetTexCoord then icon:SetTexCoord(0, 0.5, 0, 0.421875) end
		icon:Show()
	else
		icon:Hide()
	end
end

local function isSpellKnownSafe(spellID)
	local csb = rawget(_G, "C_SpellBook")
	if csb and type(csb.IsSpellKnown) == "function" then
		local ok, known = pcall(csb.IsSpellKnown, spellID)
		if ok and readable(known) ~= nil then return readable(known) == true end
	end
	local fn = rawget(_G, "IsSpellKnown")
	if type(fn) == "function" then
		local ok, known = pcall(fn, spellID)
		if ok then return readable(known) == true end
	end
	return false
end

local function updateRoleIcon(entry)
	local icon = entry and entry.view and entry.view.RoleIcon
	if not icon then return end
	if not entry.enabled or not UnitExists or readable(UnitExists(entry.unit)) == false then
		icon:Hide()
		return
	end
	local fn = rawget(_G, "UnitGroupRolesAssigned")
	local role = fn and readable(fn(entry.unit))
	if role == "TANK" or role == "HEALER" or role == "DAMAGER" then
		local tcFn = rawget(_G, "GetTexCoordsForRoleSmallCircle")
		if type(tcFn) == "function" then
			local l, r, t, b = tcFn(role)
			if l then icon:SetTexCoord(l, r, t, b) end
		elseif icon.SetTexCoord then
			if role == "TANK" then icon:SetTexCoord(0, 19 / 64, 22 / 64, 41 / 64)
			elseif role == "HEALER" then icon:SetTexCoord(20 / 64, 39 / 64, 1 / 64, 20 / 64)
			else icon:SetTexCoord(20 / 64, 39 / 64, 22 / 64, 41 / 64) end
		end
		icon:Show()
	else
		icon:Hide()
	end
end

local function updatePvpIcon(entry)
	local view = entry and entry.view
	local holder, icon = view and view.PvpHolder, view and view.PvpIcon
	if not (holder and icon) then return end
	if not entry.enabled or (UnitExists and readable(UnitExists(entry.unit)) == false) then
		holder:SetAlpha(0)
		return
	end
	local pvpFn = rawget(_G, "UnitIsPVP")
	local isPvp = pvpFn and pvpFn(entry.unit) or false
	local facFn = rawget(_G, "UnitFactionGroup")
	local fac = facFn and readable(facFn(entry.unit))
	if fac == "Alliance" then
		icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-Alliance")
	elseif fac == "Horde" then
		icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-Horde")
	else
		icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-FFA")
	end
	if CC and CC.SetAlphaFromBool then
		CC.SetAlphaFromBool(holder, isPvp, 1, 0)
	elseif not isSecret(isPvp) then
		holder:SetAlpha(isPvp and 1 or 0)
	end
end

local readyCheckTimer = nil
local function updateReadyCheck(entry)
	local icon = entry and entry.view and entry.view.ReadyCheckIcon
	if not icon then return end
	if not entry.enabled or (UnitExists and readable(UnitExists(entry.unit)) == false) then
		icon:Hide()
		return
	end
	local fn = rawget(_G, "GetReadyCheckStatus")
	local st = fn and readable(fn(entry.unit))
	if st == "ready" then
		icon:SetTexture(rawget(_G, "READY_CHECK_READY_TEXTURE") or "Interface\\RaidFrame\\ReadyCheck-Ready")
		icon:Show()
	elseif st == "notready" then
		icon:SetTexture(rawget(_G, "READY_CHECK_NOT_READY_TEXTURE") or "Interface\\RaidFrame\\ReadyCheck-NotReady")
		icon:Show()
	elseif st == "waiting" then
		icon:SetTexture(rawget(_G, "READY_CHECK_WAITING_TEXTURE") or "Interface\\RaidFrame\\ReadyCheck-Waiting")
		icon:Show()
	else
		icon:Hide()
	end
end

local function updateCenterStatus(entry)
	local icon = entry and entry.view and entry.view.CenterStatusIcon
	if not icon then return end
	if not entry.enabled or (UnitExists and readable(UnitExists(entry.unit)) == false) then
		icon:Hide()
		return
	end
	local resFn = rawget(_G, "UnitHasIncomingResurrection")
	if resFn and readable(resFn(entry.unit)) == true then
		icon:SetTexture("Interface\\RaidFrame\\Raid-Icon-Rez")
		icon:Show()
		return
	end
	local cs = rawget(_G, "C_IncomingSummon")
	if cs and cs.HasIncomingSummon and readable(cs.HasIncomingSummon(entry.unit)) == true then
		icon:SetTexture("Interface\\RaidFrame\\Raid-Icon-SummonPending")
		icon:Show()
		return
	end
	local phFn = rawget(_G, "UnitPhaseReason")
	if phFn and readable(phFn(entry.unit)) ~= nil then
		icon:SetTexture("Interface\\TargetingFrame\\UI-PhasingIcon")
		icon:Show()
		return
	end
	icon:Hide()
end

local function updateThreat(entry)
	local view = entry and entry.view
	if not view then return end
	local border, text = view.ThreatBorder, view.ThreatText
	if not entry.enabled or (UnitExists and readable(UnitExists(entry.unit)) == false) then
		if border then border:Hide() end
		if text then text:Hide() end
		return
	end
	local sitFn = rawget(_G, "UnitThreatSituation")
	local sit = nil
	if type(sitFn) == "function" then
		if entry.unit == "player" then
			sit = readable(sitFn("player"))
		else
			sit = readable(sitFn("player", entry.unit))
		end
	end
	if border then
		if type(sit) == "number" and sit >= 2 then
			if sit >= 3 then
				if CC and CC.Border then CC.Border(border, 0.95, 0.22, 0.18, 0.95, 2) end
			else
				if CC and CC.Border then CC.Border(border, 0.95, 0.58, 0.15, 0.95, 2) end
			end
			border:Show()
		else
			border:Hide()
		end
	end
	if text then
		local detFn = rawget(_G, "UnitDetailedThreatSituation")
		if entry.unit ~= "player" and type(detFn) == "function" then
			local ok, _, _, scaledPct = pcall(detFn, "player", entry.unit)
			local rPct = ok and readable(scaledPct)
			if type(rPct) == "number" and rPct > 0 then
				text:SetText(tostring(floor(rPct + 0.5)) .. "%")
				text:Show()
				return
			end
		end
		text:Hide()
	end
end

local RANGE_SPELLS = { 116, 133, 585, 686, 403, 5176, 172, 20271, 75, 100, 1752 }
local cachedRangeSpell = nil
local function findRangeSpell()
	if cachedRangeSpell then return cachedRangeSpell end
	for _, id in ipairs(RANGE_SPELLS) do
		if isSpellKnownSafe(id) then
			cachedRangeSpell = id
			return id
		end
	end
	return nil
end

local function updateRange(entry)
	if not (entry and entry.frame) then return end
	local unit = entry.unit
	if not entry.enabled or unit == "player" or (UnitExists and readable(UnitExists(unit)) == false) then
		entry.frame:SetAlpha(1)
		return
	end
	if entry.id and entry.id:match("^party") then
		local uir = rawget(_G, "UnitInRange")
		if type(uir) == "function" then
			local ok, inRange, checked = pcall(uir, unit)
			if ok and inRange ~= nil then
				if checked == nil or (not isSecret(checked) and checked == false) then
					entry.frame:SetAlpha(1)
				elseif not isSecret(inRange) and isSecret(checked) then
					if CC and CC.SetAlphaFromBool then
						CC.SetAlphaFromBool(entry.frame, checked, inRange and 1 or 0.42, 1)
					end
				elseif CC and CC.SetAlphaFromBool then
					CC.SetAlphaFromBool(entry.frame, inRange, 1, 0.42)
				else
					entry.frame:SetAlpha(inRange and 1 or 0.42)
				end
				return
			end
		end
		entry.frame:SetAlpha(1)
		return
	end
	local spellID = findRangeSpell()
	local cs = rawget(_G, "C_Spell")
	if spellID and cs and type(cs.IsSpellInRange) == "function" then
		local ok, inRange = pcall(cs.IsSpellInRange, spellID, unit)
		if ok and inRange ~= nil then
			if CC and CC.SetAlphaFromBool then
				CC.SetAlphaFromBool(entry.frame, inRange, 1, 0.45)
			elseif not isSecret(inRange) then
				entry.frame:SetAlpha(inRange and 1 or 0.45)
			end
			return
		end
	end
	entry.frame:SetAlpha(1)
end

local function updateLeaderIcon(entry)
	local icon = entry and entry.view and entry.view.LeaderIcon
	if not icon then return end
	if not entry.enabled or (UnitExists and readable(UnitExists(entry.unit)) == false) then
		icon:Hide()
		return
	end
	local isLeader = UnitIsGroupLeader and readable(UnitIsGroupLeader(entry.unit)) == true
	icon:SetShown(isLeader and true or false)
end

local function unitStatus(unit)
	if UnitIsConnected and readable(UnitIsConnected(unit)) == false then
		return L["Offline"]
	end
	if UnitIsGhost and readable(UnitIsGhost(unit)) == true then
		return L["Ghost"]
	end
	if UnitIsDead and readable(UnitIsDead(unit)) == true then
		return L["Dead"]
	end
	if UnitIsDeadOrGhost and readable(UnitIsDeadOrGhost(unit)) == true then
		return L["Dead"]
	end
	return nil
end

local function unitHealthColor(unit, status)
	if status or (UnitIsTapDenied and readable(UnitIsTapDenied(unit)) == true) then
		return UFS.Color("tappedOffline")
	end
	if UnitIsPlayer and readable(UnitIsPlayer(unit)) == true and UnitClass then
		local _, class = UnitClass(unit)
		class = readable(class)
		if type(class) == "string" and UFS.CLASS_SET[class] then
			return UFS.Color(class)
		end
	end
	if UnitReaction then
		local reaction = readable(UnitReaction(unit, "player"))
		if type(reaction) == "number" then return UFS.ReactionColor(reaction) end
	end
	return UFS.Color("defaultHealth")
end

local function secretHealthPercent(unit)
	if not UnitHealthPercent then return nil end
	local curve = CurveConstants and CurveConstants.ScaleTo100 or nil
	if curve then
		local ok, val = pcall(UnitHealthPercent, unit, true, curve)
		if ok and val ~= nil then return val end
	end
	local ok, val = pcall(UnitHealthPercent, unit, true)
	if ok and val ~= nil then return val end
	return nil
end

local MAX_BUFFS, MAX_DEBUFFS = 16, 16

local function isUnitFriendly(unit)
	if UnitCanAttack then
		local ok, attackable = pcall(UnitCanAttack, "player", unit)
		if ok and readable(attackable) == true then return false end
	end
	if UnitIsFriend then
		local ok, friend = pcall(UnitIsFriend, "player", unit)
		if ok then
			local rf = readable(friend)
			if type(rf) == "boolean" then return rf end
		end
	end
	if UnitReaction then
		local ok, reaction = pcall(UnitReaction, unit, "player")
		if ok then
			local rr = readable(reaction)
			if type(rr) == "number" then return rr >= 5 end
		end
	end
	return true
end

local function readField(tbl, key)
	local ok, val = pcall(function() return tbl[key] end)
	if ok then return val end
	return nil
end

local lastAuraError = nil

local function collectWithFilter(unit, filter, limit)
	local out = {}
	local auraUtil = rawget(_G, "AuraUtil")
	if auraUtil and auraUtil.ForEachAura then
		pcall(auraUtil.ForEachAura, unit, filter, limit, function(aura)
			if #out >= limit then return true end
			if aura ~= nil and not isSecret(aura) and type(aura) == "table" then
				out[#out + 1] = aura
			end
		end, true)
		if #out > 0 then return out end
	end
	local aurasAPI = rawget(_G, "C_UnitAuras")
	if aurasAPI then
		if aurasAPI.GetUnitAuras then
			pcall(function()
				local list = aurasAPI.GetUnitAuras(unit, filter, limit)
				if type(list) == "table" then
					for i = 1, #list do
						if #out >= limit then break end
						local a = list[i]
						if a ~= nil and not isSecret(a) and type(a) == "table" then
							out[#out + 1] = a
						end
					end
				end
			end)
			if #out > 0 then return out end
		end
		if aurasAPI.GetAuraSlots and aurasAPI.GetAuraDataBySlot then
			local function handleSlots(ok, _, ...)
				if not ok then return end
				local n = select("#", ...)
				for i = 1, n do
					if #out >= limit then break end
					local slot = select(i, ...)
					if slot ~= nil then
						local okA, a = pcall(aurasAPI.GetAuraDataBySlot, unit, slot)
						if okA and a ~= nil and not isSecret(a) and type(a) == "table" then
							out[#out + 1] = a
						end
					end
				end
			end
			handleSlots(pcall(aurasAPI.GetAuraSlots, unit, filter))
			if #out > 0 then return out end
		end
		if aurasAPI.GetAuraDataByIndex then
			for i = 1, limit do
				local ok, a = pcall(aurasAPI.GetAuraDataByIndex, unit, i, filter)
				if not ok or a == nil or isSecret(a) or type(a) ~= "table" then break end
				out[#out + 1] = a
			end
			if #out > 0 then return out end
		end
	end
	local fn = rawget(_G, "UnitAura") or (filter == "HARMFUL" and rawget(_G, "UnitDebuff") or rawget(_G, "UnitBuff"))
	if not fn then return out end
	for i = 1, limit do
		local ok, name, icon, applications, dispelName, duration, expirationTime, source, isStealable = pcall(fn, unit, i, filter)
		if not ok or name == nil then break end
		out[#out + 1] = {
			icon = icon,
			applications = applications,
			dispelName = dispelName,
			duration = duration,
			expirationTime = expirationTime,
			sourceUnit = source,
			isStealable = isStealable,
		}
	end
	return out
end

local function collectAuras(unit, filter, limit)
	local out = collectWithFilter(unit, filter, limit)
	if #out == 0 and filter == "HARMFUL" then
		out = collectWithFilter(unit, "HARMFUL|INCLUDE_NAME_PLATE_ONLY", limit)
	end
	return out
end

local function showAuraTooltip(btn)
	local tt = rawget(_G, "GameTooltip")
	if not (tt and btn._unit) then return end
	if tt.SetOwner then tt:SetOwner(btn, "ANCHOR_BOTTOMRIGHT") end
	local unit, id = btn._unit, btn._auraInstanceID
	if id ~= nil then
		if btn._isHarmful and tt.SetUnitDebuffByAuraInstanceID then
			pcall(tt.SetUnitDebuffByAuraInstanceID, tt, unit, id)
		elseif (not btn._isHarmful) and tt.SetUnitBuffByAuraInstanceID then
			pcall(tt.SetUnitBuffByAuraInstanceID, tt, unit, id)
		elseif tt.SetUnitAuraByAuraInstanceID then
			pcall(tt.SetUnitAuraByAuraInstanceID, tt, unit, id)
		end
	elseif btn._auraIndex then
		if tt.SetUnitAura then
			pcall(tt.SetUnitAura, tt, unit, btn._auraIndex, btn._auraFilter)
		elseif btn._isHarmful and tt.SetUnitDebuff then
			pcall(tt.SetUnitDebuff, tt, unit, btn._auraIndex)
		elseif (not btn._isHarmful) and tt.SetUnitBuff then
			pcall(tt.SetUnitBuff, tt, unit, btn._auraIndex)
		end
	end
	if tt.Show then pcall(tt.Show, tt) end
end

local function bindAuraTooltip(btn)
	btn:SetScript("OnEnter", showAuraTooltip)
	btn:SetScript("OnLeave", function()
		local tt = rawget(_G, "GameTooltip")
		if tt and tt.Hide then tt:Hide() end
	end)
end

local function clearCooldown(cd)
	if not cd then return end
	if cd.Clear then pcall(cd.Clear, cd) end
	cd:Hide()
end

local function isPlayerAura(aura)
	local fromMine = readable(readField(aura, "isFromPlayerOrPlayerPet"))
	if fromMine == true then return true end
	local src = readable(readField(aura, "sourceUnit"))
	return src == "player" or src == "pet" or src == "vehicle"
end

local function applyAuraButton(btn, unit, aura, index, filter, isHarmful, view)
	local auraInstanceID = readField(aura, "auraInstanceID")
	local icon = readField(aura, "icon")
	local dispelName = readField(aura, "dispelName")
	local isStealable = readField(aura, "isStealable")
	local duration = readField(aura, "duration")
	local expirationTime = readField(aura, "expirationTime")
	local applications = readField(aura, "applications")

	local mine = isPlayerAura(aura)
	local sz = mine and UFS.AURA_SIZE_MINE or UFS.AURA_SIZE
	btn._isMine = mine
	btn._auraSize = sz
	if btn.SetSize then btn:SetSize(sz, sz) end

	btn._unit = unit
	btn._auraIndex = index
	btn._auraFilter = filter
	btn._isHarmful = isHarmful
	btn._auraInstanceID = auraInstanceID

	if icon ~= nil and btn.Icon and btn.Icon.SetTexture then
		pcall(btn.Icon.SetTexture, btn.Icon, icon)
	end

	pcall(function()
		local rDispel = readable(dispelName)
		if type(rDispel) ~= "string" then rDispel = nil end
		local rSteal = (not isHarmful) and (readable(isStealable) == true) or false
		btn._isStealable = rSteal
		UFS.PaintAuraBorder(btn, UFS.AuraBorderColor(isHarmful, rDispel, rSteal, view))
	end)

	pcall(function()
		local cd = btn.Cooldown
		if not cd then return end
		local rDur, rExp = readable(duration), readable(expirationTime)
		if type(rDur) == "number" and type(rExp) == "number" then
			if rDur > 0 and rExp > 0 and cd.SetCooldown then
				pcall(cd.SetCooldown, cd, rExp - rDur, rDur)
				cd:Show()
			else
				clearCooldown(cd)
			end
		else
			local aurasAPI = rawget(_G, "C_UnitAuras")
			if aurasAPI and aurasAPI.GetAuraDuration and cd.SetCooldownFromDurationObject and auraInstanceID ~= nil then
				local okDur, durObj = pcall(aurasAPI.GetAuraDuration, unit, auraInstanceID)
				if okDur and durObj ~= nil and pcall(cd.SetCooldownFromDurationObject, cd, durObj) then
					cd:Show()
				else
					clearCooldown(cd)
				end
			else
				clearCooldown(cd)
			end
		end
	end)

	pcall(function()
		if not btn.Count then return end
		local rApps = readable(applications)
		if type(rApps) == "number" then
			if rApps > 1 then
				btn.Count:SetText(tostring(floor(rApps)))
				btn.Count:Show()
			else
				btn.Count:SetText("")
				btn.Count:Hide()
			end
		else
			local aurasAPI = rawget(_G, "C_UnitAuras")
			if aurasAPI and aurasAPI.GetAuraApplicationDisplayCount and auraInstanceID ~= nil then
				local okCnt, disp = pcall(aurasAPI.GetAuraApplicationDisplayCount, unit, auraInstanceID, 2, 99)
				if okCnt and disp ~= nil and pcall(btn.Count.SetText, btn.Count, disp) then
					btn.Count:Show()
				else
					btn.Count:SetText("")
					btn.Count:Hide()
				end
			else
				btn.Count:SetText("")
				btn.Count:Hide()
			end
		end
	end)

	local tt = rawget(_G, "GameTooltip")
	if tt and tt.IsOwned and tt:IsOwned(btn) then
		pcall(showAuraTooltip, btn)
	end
end

local function isAttackableUnit(unit)
	if UnitCanAttack then
		local ok, attackable = pcall(UnitCanAttack, "player", unit)
		if ok and readable(attackable) == true then return true end
	end
	if UnitReaction then
		local ok, reaction = pcall(UnitReaction, unit, "player")
		if ok then
			local rr = readable(reaction)
			if type(rr) == "number" then return rr <= 4 end
		end
	end
	return false
end

local KICK_SPELLS = { 1766, 6552, 72, 2139, 8042, 15487 } -- Kick, Pummel, Shield Bash, Counterspell, Earth Shock, Silence
local KICK_STANCE = { [6552] = true, [72] = true }

local function isKickSpellUsable(spellID)
	if not KICK_STANCE[spellID] then return true end
	local cs = rawget(_G, "C_Spell")
	if cs and type(cs.IsSpellUsable) == "function" then
		local ok, usable, noPower = pcall(cs.IsSpellUsable, spellID)
		if ok then
			local ru, rn = readable(usable), readable(noPower)
			if ru ~= nil or rn ~= nil then return (ru == true or rn == true) end
		end
	end
	return true
end

local function isKickSpellReady(spellID)
	local cs = rawget(_G, "C_Spell")
	if cs and type(cs.GetSpellCooldown) == "function" then
		local ok, info = pcall(cs.GetSpellCooldown, spellID)
		if ok and type(info) == "table" then
			local active = readable(info.isActive)
			local gcd = readable(info.isOnGCD)
			if active ~= nil then
				return (active == false) or (gcd == true)
			end
			local dur = readable(info.duration)
			if type(dur) == "number" then return dur <= 0 or gcd == true end
		end
	end
	local legacy = rawget(_G, "GetSpellCooldown")
	if type(legacy) == "function" then
		local ok, _, dur = pcall(legacy, spellID)
		local rDur = ok and readable(dur) or nil
		if type(rDur) == "number" then return rDur <= 0 end
	end
	return false
end

function UF.IsKickReady()
	for _, spellID in ipairs(KICK_SPELLS) do
		if isSpellKnownSafe(spellID) and isKickSpellUsable(spellID) and isKickSpellReady(spellID) then
			return true
		end
	end
	return false
end

local function updateAuras(entry)
	if not entry then return end
	local unit, view = entry.unit, entry.view
	if not view then return end
	local debuffsOnly = (view.kind == "party" or view.kind == "pet")

	if entry.nativeAuraContainer and CC and CC.ConfigureAuraGroup then
		local ac = entry.nativeAuraContainer
		local store = entry.nativeAuraStore
		if not entry.enabled
			or (not debuffsOnly and not isEnabled("targetAuras"))
			or (UnitExists and readable(UnitExists(unit)) == false) then
			if ac.Hide then ac:Hide() end
			if entry.dispelHighlight then entry.dispelHighlight:SetEnabled(false) end
			view._auraUsedHeight = 0
			if entry.id == "target" and targetCastEntry then positionAttachedCastBar(targetCastEntry) end
			if entry.id == "focus" and focusCastEntry then positionAttachedCastBar(focusCastEntry) end
			return
		end
		if view.AuraBox then view.AuraBox:Hide() end
		if ac.Show then ac:Show() end
		local used = {}
		local showTimer = true
		local optsBase = {
			maxFrameCount = debuffsOnly and 6 or 12,
			initializeFrame = function(btn) CC.InitNativeAuraButton(btn, UFS.AURA_SIZE, false, showTimer) end,
			look = "buff",
		}
		if debuffsOnly then
			local key = CC.ConfigureAuraGroup(ac, store, "debuffs", "HARMFUL", {
				maxFrameCount = 6,
				look = "debuff",
				initializeFrame = function(btn) CC.InitNativeAuraButton(btn, UFS.AURA_SIZE, true, showTimer) end,
			})
			if key then used[key] = true end
			if entry.dispelHighlight then entry.dispelHighlight:SetEnabled(view.kind == "party") end
		elseif isUnitFriendly(unit) then
			local kBuff = CC.ConfigureAuraGroup(ac, store, "buffs", "HELPFUL", optsBase)
			local kDebuff = CC.ConfigureAuraGroup(ac, store, "debuffs", "HARMFUL", {
				maxFrameCount = 12,
				look = "debuff",
				initializeFrame = function(btn) CC.InitNativeAuraButton(btn, UFS.AURA_SIZE, true, showTimer) end,
			})
			if kBuff then used[kBuff] = true end
			if kDebuff then used[kDebuff] = true end
			if entry.dispelHighlight then entry.dispelHighlight:SetEnabled(true) end
		else
			local kPurge = CC.ConfigureAuraGroup(ac, store, "purge", "HELPFUL|RAID_PLAYER_DISPELLABLE", {
				maxFrameCount = 6,
				look = "purge",
				initializeFrame = function(btn) CC.InitNativeAuraButton(btn, UFS.AURA_SIZE, false, showTimer) end,
			})
			local kOtherBuff = CC.ConfigureAuraGroup(ac, store, "buffs", "HELPFUL|!RAID_PLAYER_DISPELLABLE", optsBase)
			local debuffFilter = isEnabled("onlyMyDebuffs") and "HARMFUL|PLAYER" or "HARMFUL"
			local kDebuff = CC.ConfigureAuraGroup(ac, store, "debuffs", debuffFilter, {
				maxFrameCount = 12,
				look = "debuff",
				initializeFrame = function(btn) CC.InitNativeAuraButton(btn, UFS.AURA_SIZE, true, showTimer) end,
			})
			if kPurge then used[kPurge] = true end
			if kOtherBuff then used[kOtherBuff] = true end
			if kDebuff then used[kDebuff] = true end
			if entry.dispelHighlight then entry.dispelHighlight:SetEnabled(false) end
		end
		CC.DisableUnusedAuraGroups(ac, store, used)
		view._auraUsedHeight = UFS.AURA_SIZE + 4
		if entry.id == "target" and targetCastEntry then positionAttachedCastBar(targetCastEntry) end
		if entry.id == "focus" and focusCastEntry then positionAttachedCastBar(focusCastEntry) end
		return
	end

	if not view.AuraBox then return end
	if ((entry.id == "target" or entry.id == "focus") and nativeHosted[entry.id])
		or not entry.enabled
		or (not debuffsOnly and not isEnabled("targetAuras"))
		or (UnitExists and readable(UnitExists(unit)) == false) then
		UFS.ClearAuras(view)
		view.AuraBox:Hide()
		if entry.id == "target" and targetCastEntry then positionAttachedCastBar(targetCastEntry) end
		if entry.id == "focus" and focusCastEntry then positionAttachedCastBar(focusCastEntry) end
		return
	end
	view.AuraBox:Show()

	local btnIndex = 0
	local function fillGroup(filter, isHarmful, limit)
		local list = collectAuras(unit, filter, limit)
		local count = 0
		for i = 1, #list do
			if btnIndex >= UFS.MAX_AURAS then break end
			local aura = list[i]
			local okBtn, btn = pcall(UFS.AcquireAuraButton, view, btnIndex + 1)
			if okBtn and btn then
				if not btn._tooltipBound then
					bindAuraTooltip(btn)
					btn._tooltipBound = true
				end
				local okApply, errApply = pcall(applyAuraButton, btn, unit, aura, i, filter, isHarmful, view)
				if okApply then
					btnIndex = btnIndex + 1
					count = count + 1
				else
					lastAuraError = tostring(errApply)
				end
			elseif not okBtn then
				lastAuraError = tostring(btn)
			end
		end
		return count
	end

	if debuffsOnly then
		local debuffCount = fillGroup("HARMFUL", true, 6)
		UFS.LayoutAuraButtons(view, debuffCount, 0)
		return
	end

	local friendly = isUnitFriendly(unit)
	local firstFilter = friendly and "HELPFUL" or "HARMFUL"
	local firstHarmful = not friendly
	local firstMax = friendly and MAX_BUFFS or MAX_DEBUFFS
	local secondFilter = friendly and "HARMFUL" or "HELPFUL"
	local secondHarmful = friendly
	local secondMax = friendly and MAX_DEBUFFS or MAX_BUFFS

	local firstCount = fillGroup(firstFilter, firstHarmful, firstMax)
	local secondCount = fillGroup(secondFilter, secondHarmful, secondMax)
	UFS.LayoutAuraButtons(view, firstCount, secondCount)
	if entry.id == "target" and targetCastEntry then positionAttachedCastBar(targetCastEntry) end
	if entry.id == "focus" and focusCastEntry then positionAttachedCastBar(focusCastEntry) end
end

local healCalc = nil

local function getHealCalculator()
	local createFn = rawget(_G, "CreateUnitHealPredictionCalculator")
	local detailFn = rawget(_G, "UnitGetDetailedHealPrediction")
	if type(createFn) ~= "function" or type(detailFn) ~= "function" then
		return nil
	end
	if healCalc then return healCalc end
	local ok, calc = pcall(createFn)
	if not ok or not calc then return nil end
	local enumTbl = rawget(_G, "Enum")
	if type(enumTbl) == "table" then
		local incMode = enumTbl.UnitIncomingHealClampMode
		if type(incMode) == "table" and incMode.MissingHealth ~= nil and calc.SetIncomingHealClampMode then
			pcall(calc.SetIncomingHealClampMode, calc, incMode.MissingHealth)
		end
		local dmgMode = enumTbl.UnitDamageAbsorbClampMode
		if type(dmgMode) == "table" and dmgMode.MissingHealth ~= nil and calc.SetDamageAbsorbClampMode then
			pcall(calc.SetDamageAbsorbClampMode, calc, dmgMode.MissingHealth)
		end
		local healMode = enumTbl.UnitHealAbsorbClampMode
		if type(healMode) == "table" and healMode.CurrentHealth ~= nil and calc.SetHealAbsorbClampMode then
			pcall(calc.SetHealAbsorbClampMode, calc, healMode.CurrentHealth)
		end
	end
	healCalc = calc
	return healCalc
end

local function setBarPrediction(bar, maxVal, val)
	if not bar then return end
	pcall(bar.SetMinMaxValues, bar, 0, maxVal)
	pcall(bar.SetValue, bar, val ~= nil and val or 0)
end

local function setGlowFromBool(tex, flag)
	if not tex then return end
	if flag == nil then
		if tex.SetAlpha then tex:SetAlpha(0) end
		return
	end
	if isSecret(flag) then
		if tex.SetAlphaFromBoolean then
			pcall(tex.SetAlphaFromBoolean, tex, flag, 1, 0)
		elseif tex.SetAlpha then
			tex:SetAlpha(0)
		end
		return
	end
	if tex.SetAlpha then tex:SetAlpha(flag == true and 1 or 0) end
end

local function updateHealthPrediction(entry, hp, hpMax, status)
	if not (entry and entry.enabled and entry.view and entry.view.MyHealBar) then return end
	local unit, view = entry.unit, entry.view
	if UnitExists and readable(UnitExists(unit)) == false then
		UFS.ClearHealthPrediction(view)
		return
	end
	if status == nil then status = unitStatus(unit) end
	if status then
		UFS.ClearHealthPrediction(view)
		return
	end

	local maxVal = hpMax or (UnitHealthMax and UnitHealthMax(unit))
	local myHeal, otherHeals, damageAbsorb, healAbsorb = 0, 0, 0, 0
	local overAbsorb, overHealAbsorb = false, false
	local usedCalc = false

	local calc = getHealCalculator()
	local detailFn = rawget(_G, "UnitGetDetailedHealPrediction")
	if calc and type(detailFn) == "function" then
		local ok = pcall(detailFn, unit, "player", calc)
		if ok then
			usedCalc = true
			if calc.GetMaximumHealth then
				local okM, cm = pcall(calc.GetMaximumHealth, calc)
				if okM and cm ~= nil then maxVal = cm end
			end
			if calc.GetIncomingHeals then
				local okH, allHeal, playerHeal, otherHeal = pcall(calc.GetIncomingHeals, calc)
				if okH then
					myHeal = playerHeal
					otherHeals = otherHeal
					if myHeal == nil and otherHeals == nil and allHeal ~= nil then
						otherHeals = allHeal
					end
				end
			end
			if calc.GetDamageAbsorbs then
				local okA, dmgAbs, dmgClamped = pcall(calc.GetDamageAbsorbs, calc)
				if okA then
					damageAbsorb = dmgAbs
					overAbsorb = dmgClamped
				end
			end
			if calc.GetHealAbsorbs then
				local okHA, hAbs, hAbsClamped = pcall(calc.GetHealAbsorbs, calc)
				if okHA then
					healAbsorb = hAbs
					overHealAbsorb = hAbsClamped
				end
			end
		end
	end

	if not usedCalc then
		local incFn = rawget(_G, "UnitGetIncomingHeals")
		local absFn = rawget(_G, "UnitGetTotalAbsorbs")
		local healAbsFn = rawget(_G, "UnitGetTotalHealAbsorbs")
		local incMy = incFn and incFn(unit, "player") or 0
		local incAll = incFn and incFn(unit) or 0
		local rMy, rAll = readable(incMy), readable(incAll)
		if type(rMy) == "number" and type(rAll) == "number" then
			myHeal = max(0, rMy)
			otherHeals = max(0, rAll - myHeal)
		else
			myHeal = incMy or 0
			otherHeals = 0
		end
		damageAbsorb = (absFn and absFn(unit)) or 0
		healAbsorb = (healAbsFn and healAbsFn(unit)) or 0

		local curHp = hp ~= nil and hp or (UnitHealth and UnitHealth(unit))
		local rHp, rMax = readable(curHp), readable(maxVal)
		local rAbs, rHAbs = readable(damageAbsorb), readable(healAbsorb)
		if type(rHp) == "number" and type(rMax) == "number" and rMax > 0 then
			if type(rAbs) == "number" then
				local incNum = type(rAll) == "number" and max(0, rAll) or 0
				overAbsorb = (rAbs > 0) and ((rHp + incNum + rAbs) > rMax) or false
			end
			if type(rHAbs) == "number" then
				overHealAbsorb = (rHAbs > 0) and (rHAbs > rHp) or false
			end
		end
	end

	if maxVal == nil then
		UFS.ClearHealthPrediction(view)
		return
	end
	setBarPrediction(view.MyHealBar, maxVal, myHeal)
	setBarPrediction(view.OtherHealBar, maxVal, otherHeals)
	setBarPrediction(view.AbsorbBar, maxVal, damageAbsorb)
	setBarPrediction(view.HealAbsorbBar, maxVal, healAbsorb)
	setGlowFromBool(view.OverAbsorbGlow, overAbsorb)
	setGlowFromBool(view.OverHealAbsorbGlow, overHealAbsorb)
end

local function unitExists(unit)
	return not (UnitExists and readable(UnitExists(unit)) == false)
end

local function updateIdentity(entry)
	if not (entry and entry.enabled and entry.view) then return end
	local unit, view = entry.unit, entry.view
	if not unitExists(unit) then return end
	local lvl = unitLevelText(unit)
	view.LevelText:SetText(lvl)

	local name = unitDisplayName(unit)
	if view.style == "addon" and lvl ~= "" and name ~= "" then
		name = lvl .. " " .. name
	end
	view.NameText:SetText(name)
end

local lowHealthCurves = {}
local function lowHealthCurveFor(r, g, b)
	if not (CC and CC.CreateColorCurve) then return nil end
	local key = string.format("%.2f:%.2f:%.2f", r, g, b)
	if not lowHealthCurves[key] then
		local ct = Enum and Enum.LuaCurveType and type(Enum.LuaCurveType.Step) == "number" and Enum.LuaCurveType.Step or 0
		lowHealthCurves[key] = CC.CreateColorCurve(ct, {
			{ 0, { 0.90, 0.18, 0.18, 1 } },
			{ 0.30, { r, g, b, 1 } },
		})
	end
	return lowHealthCurves[key]
end

local activeTrails = {}
local trailDriver = CreateFrame("Frame")
trailDriver:Hide()
local trailDriverRunning = false

local function onTrailUpdate(_, dt)
	local stepDt = dt or 0.016
	for entry in pairs(activeTrails) do
		local bar = entry.view and entry.view.DamageTrailBar
		if not (entry.enabled and bar) then
			activeTrails[entry] = nil
		elseif (entry._trailHold or 0) > 0 then
			entry._trailHold = entry._trailHold - stepDt
		else
			local cur = entry._trailHp or 0
			local tgt = entry._trailTarget or 0
			local span = max(1, (entry._trailMax or 1) * 0.65)
			local delta = max(span * stepDt, (cur - tgt) * stepDt * 6)
			local nextVal = cur - delta
			if nextVal <= tgt + 0.5 then
				entry._trailHp = tgt
				bar:Hide()
				activeTrails[entry] = nil
			else
				entry._trailHp = nextVal
				if CC and CC.SetBarValue then CC.SetBarValue(bar, nextVal, false) else pcall(bar.SetValue, bar, nextVal) end
			end
		end
	end
	if not next(activeTrails) then
		trailDriverRunning = false
		trailDriver:SetScript("OnUpdate", nil)
		trailDriver:Hide()
	end
end
local safeTrailUpdate = (ns.Safe and ns.Safe(onTrailUpdate)) or onTrailUpdate

local function startTrailDriver()
	if trailDriverRunning then return end
	trailDriverRunning = true
	trailDriver:SetScript("OnUpdate", safeTrailUpdate)
	trailDriver:Show()
end

local function updateDamageTrail(entry, rHp, rMax, status, smooth)
	local bar = entry.view and entry.view.DamageTrailBar
	if not bar then return end
	if status or not isEnabled("damageTrail") or type(rHp) ~= "number" or type(rMax) ~= "number" or rMax <= 0 then
		entry._trailHp = (type(rHp) == "number") and rHp or nil
		activeTrails[entry] = nil
		bar:Hide()
		return
	end
	if entry._trailHp == nil or entry._trailHp < rHp then
		entry._trailHp = rHp
		entry._trailMax = rMax
		activeTrails[entry] = nil
		bar:Hide()
	elseif rHp < entry._trailHp then
		if smooth then
			entry._trailTarget = rHp
			entry._trailMax = rMax
			entry._trailHold = 0.25
			if CC and CC.SetBarMinMax then
				CC.SetBarMinMax(bar, 0, rMax)
				CC.SetBarValue(bar, entry._trailHp, false)
			else
				pcall(bar.SetMinMaxValues, bar, 0, rMax)
				pcall(bar.SetValue, bar, entry._trailHp)
			end
			bar:Show()
			startTrailDriver()
			activeTrails[entry] = true
		else
			entry._trailHp = rHp
			entry._trailMax = rMax
			activeTrails[entry] = nil
			bar:Hide()
		end
	end
end

local function updateHealth(entry, smooth)
	if previewing then return end
	if not (entry and entry.enabled and entry.view) then return end
	local unit, view = entry.unit, entry.view
	if not unitExists(unit) then
		activeTrails[entry] = nil
		if view.DamageTrailBar then view.DamageTrailBar:Hide() end
		UFS.ClearHealthPrediction(view)
		return
	end

	-- Health bar: pass raw values directly to StatusBar (secret-value safe).
	local hp = UnitHealth and UnitHealth(unit)
	local hpMax = UnitHealthMax and UnitHealthMax(unit)
	if hp ~= nil and hpMax ~= nil then
		if CC and CC.SetBarMinMax then
			CC.SetBarMinMax(view.HealthBar, 0, hpMax)
			CC.SetBarValue(view.HealthBar, hp, smooth)
		else
			pcall(view.HealthBar.SetMinMaxValues, view.HealthBar, 0, hpMax)
			pcall(view.HealthBar.SetValue, view.HealthBar, hp)
		end
	end

	local status = unitStatus(unit)
	local hr, hg, hb = unitHealthColor(unit, status)
	if not status and isEnabled("lowHealthTint") and UnitHealthPercent then
		local curve = lowHealthCurveFor(hr, hg, hb)
		if curve then
			local okC, col = pcall(UnitHealthPercent, unit, true, curve)
			if okC and type(col) == "table" and col.GetRGB then
				local cr, cg, cb = col:GetRGB()
				if type(cr) == "number" then hr, hg, hb = cr, cg, cb end
			end
		end
	end
	view.HealthBar:SetStatusBarColor(hr, hg, hb, 1)
	updateDamageTrail(entry, readable(hp), readable(hpMax), status, smooth)
	updateHealthPrediction(entry, hp, hpMax, status)

	if status then
		view.StatusText:SetText(status)
		view.StatusText:Show()
		view.HealthText:Hide()
	else
		view.StatusText:Hide()
		local mode = activeHealthText()
		if mode == "none" then
			view.HealthText:SetText("")
			view.HealthText:Hide()
		else
			view.HealthText:Show()
			local rHp, rMax = readable(hp), readable(hpMax)
			if type(rHp) == "number" and type(rMax) == "number" and rMax > 0 then
				view.HealthText:SetText(UFS.FormatHealthText(mode, rHp, rMax))
			elseif mode == "percent" then
				local pctVal = secretHealthPercent(unit)
				local ok = pctVal ~= nil and view.HealthText.SetFormattedText
					and pcall(view.HealthText.SetFormattedText, view.HealthText, "%.0f%%", pctVal)
				if not ok then view.HealthText:SetText("") end
			elseif mode == "numeric" then
				local ok = hp ~= nil and hpMax ~= nil and view.HealthText.SetFormattedText
					and pcall(view.HealthText.SetFormattedText, view.HealthText, "%d / %d", hp, hpMax)
				if not ok and hp ~= nil and view.HealthText.SetFormattedText then
					ok = pcall(view.HealthText.SetFormattedText, view.HealthText, "%d", hp)
				end
				if not ok then view.HealthText:SetText("") end
			else -- "both"
				local pctVal = secretHealthPercent(unit)
				local ok = false
				if hp ~= nil and hpMax ~= nil and pctVal ~= nil and view.HealthText.SetFormattedText then
					ok = pcall(view.HealthText.SetFormattedText, view.HealthText, "%d / %d (%.0f%%)", hp, hpMax, pctVal)
				end
				if not ok and hp ~= nil and hpMax ~= nil and view.HealthText.SetFormattedText then
					ok = pcall(view.HealthText.SetFormattedText, view.HealthText, "%d / %d", hp, hpMax)
				end
				if not ok and pctVal ~= nil and view.HealthText.SetFormattedText then
					ok = pcall(view.HealthText.SetFormattedText, view.HealthText, "%.0f%%", pctVal)
				end
				if not ok then view.HealthText:SetText("") end
			end
		end
	end
end

local function updatePower(entry, smooth)
	if previewing then return end
	if not (entry and entry.enabled and entry.view) then return end
	local unit, view = entry.unit, entry.view
	if not unitExists(unit) then return end

	-- Power bar: pass raw values directly to StatusBar.
	local pw = UnitPower and UnitPower(unit)
	local pwMax = UnitPowerMax and UnitPowerMax(unit)
	local pwType = UnitPowerType and readable(UnitPowerType(unit))
	local pr, pg, pb = UFS.PowerColor(pwType)
	view.PowerBar:SetStatusBarColor(pr, pg, pb, 1)
	if pw ~= nil and pwMax ~= nil then
		if CC and CC.SetBarMinMax then
			CC.SetBarMinMax(view.PowerBar, 0, pwMax)
			CC.SetBarValue(view.PowerBar, pw, smooth)
		else
			pcall(view.PowerBar.SetMinMaxValues, view.PowerBar, 0, pwMax)
			pcall(view.PowerBar.SetValue, view.PowerBar, pw)
		end
	end
	local rPw = readable(pw)
	if type(rPw) == "number" then
		view.PowerText:SetText(tostring(floor(rPw)))
	elseif pw ~= nil and view.PowerText.SetFormattedText then
		local ok = pcall(view.PowerText.SetFormattedText, view.PowerText, "%d", pw)
		if not ok then view.PowerText:SetText("") end
	else
		view.PowerText:SetText("")
	end
end

local function updatePortrait(entry)
	if not (entry and entry.enabled and entry.view) then return end
	local unit, view = entry.unit, entry.view
	if not unitExists(unit) then return end
	if view.Portrait and view.Portrait:IsShown() and SetPortraitTexture then
		if view.Portrait.SetTexCoord then view.Portrait:SetTexCoord(0, 1, 0, 1) end
		pcall(SetPortraitTexture, view.Portrait, unit)
	end
end

local function updateIndicators(entry)
	updateRaidIcon(entry)
	updatePlayerState(entry)
	updateLeaderIcon(entry)
	updateRoleIcon(entry)
	updatePvpIcon(entry)
	updateReadyCheck(entry)
	updateCenterStatus(entry)
	updateThreat(entry)
	updateRange(entry)
end

local function updateUnit(entry)
	if previewing then return end
	if not (entry and entry.enabled and entry.view) then return end
	if not unitExists(entry.unit) then
		if entry.view.AuraBox then
			UFS.ClearAuras(entry.view)
			entry.view.AuraBox:Hide()
		end
		UFS.ClearHealthPrediction(entry.view)
		return
	end
	updateIdentity(entry)
	updateHealth(entry, false)
	updatePower(entry, false)
	updatePortrait(entry)
	if entry.view.AuraBox or entry.nativeAuraContainer then updateAuras(entry) end
	if entry.id == "player" and entry.dispelHighlight then
		entry.dispelHighlight:SetEnabled(entry.enabled)
	end
	updateIndicators(entry)
end

-- Use the text overlay's frame level to stay above the bars and below labels.
-- Only the cosmetic texture changes on hover, never the secure button.
function UF.AttachHoverHighlight(view)
	if view.HoverHighlight then return end
	local button = view.root
	local highlight = view.TextOverlay:CreateTexture(nil, "ARTWORK")
	highlight:SetAllPoints(view.BarBox)
	highlight:SetColorTexture(1, 1, 1, 0.12)
	highlight:Hide()
	view.HoverHighlight = highlight
	local function clearHover() highlight:Hide() end
	button:HookScript("OnEnter", function() highlight:Show() end)
	button:HookScript("OnLeave", clearHover)
	button:HookScript("OnHide", clearHover)
end

local function createUnitButton(name, parent, unit, kind, mirrored)
	local btn = CreateFrame("Button", name, parent, "SecureUnitButtonTemplate")
	btn:SetAttribute("unit", unit)
	btn:SetAttribute("type1", "target")
	btn:SetAttribute("type2", "togglemenu")
	if btn.RegisterForClicks then btn:RegisterForClicks("AnyUp") end
	btn:SetScript("OnEnter", function(self)
		if GameTooltip and GameTooltip_SetDefaultAnchor then
			GameTooltip_SetDefaultAnchor(GameTooltip, self)
			if GameTooltip.SetUnit then GameTooltip:SetUnit(unit) end
		end
	end)
	btn:SetScript("OnLeave", function()
		if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
	end)
	_G.ClickCastFrames = _G.ClickCastFrames or {}
	_G.ClickCastFrames[btn] = true
	local view = UFS.BuildUnitFrame(btn, {
		kind = kind,
		mirrored = mirrored,
		style = activeStyle(),
		auras = (kind == "target" or kind == "focus" or kind == "party" or kind == "pet"),
	})
	UF.AttachHoverHighlight(view)
	return btn, view
end

local function attachNativeExtras(entry)
	if not (entry and CC and CC.HasAuraContainerSupport and CC.HasAuraContainerSupport()) then return end
	local kind = entry.view and entry.view.kind
	local btn, view = entry.frame, entry.view
	local anchorBox = (view and view.BarBox) or btn
	local lvl = (btn.GetFrameLevel and btn:GetFrameLevel() or 1) + 5
	if kind == "target" or kind == "focus" or kind == "pet" or kind == "party" then
		local ac = CC.CreateAuraContainer(btn, entry.unit, lvl)
		if ac then
			if kind == "party" then
				ac:SetPoint("TOPLEFT", anchorBox, "TOPRIGHT", 6, 0)
			else
				ac:SetPoint("TOPLEFT", anchorBox, "BOTTOMLEFT", 0, -4)
			end
			if ac.SetFlowLayoutAxis then pcall(ac.SetFlowLayoutAxis, ac, 0) end
			if ac.SetFlowLayoutSpacing then pcall(ac.SetFlowLayoutSpacing, ac, UFS.AURA_GAP, UFS.AURA_GAP) end
			entry.nativeAuraContainer = ac
			entry.nativeAuraStore = {}
			if view and view.AuraBox then view.AuraBox:Hide() end
		end
	end
	if kind == "player" or kind == "target" or kind == "focus" or kind == "party" then
		entry.dispelHighlight = CC.CreateDispelHighlight(anchorBox, entry.unit, lvl + 2)
	end
end

local function ensureUnitEntry(spec)
	local entry = frames[spec.id]
	if entry then return entry end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	local fadeHolder = CreateFrame("Frame", "AzerothRouteUF_Holder_" .. spec.id, UIParent)
	fadeHolder:SetAllPoints(UIParent)
	local btn, view = createUnitButton("AzerothRouteUF_" .. spec.id, fadeHolder, spec.unit, spec.kind, spec.mirrored)
	btn:Hide()
	entry = {
		id = spec.id,
		unit = spec.unit,
		spec = spec,
		fadeHolder = fadeHolder,
		frame = btn,
		view = view,
		enabled = false,
	}
	attachNativeExtras(entry)
	if spec.id == "targettarget" then
		local elapsedAcc = 0
		btn:SetScript("OnUpdate", function(_, elapsed)
			elapsedAcc = elapsedAcc + (elapsed or 0)
			if elapsedAcc >= 0.2 then
				elapsedAcc = 0
				updateUnit(entry)
			end
		end)
	end
	frames[spec.id] = entry
	return entry
end

local function ensurePartyFrames()
	if partyGroup then return partyGroup end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	local container = CreateFrame("Frame", "AzerothRouteUF_Party", UIParent)
	container:Hide()
	local members = {}
	for i = 1, 4 do
		local unit = "party" .. i
		local btn, view = createUnitButton("AzerothRouteUF_party" .. i, container, unit, "party", false)
		btn:Hide()
		members[i] = {
			id = unit,
			unit = unit,
			frame = btn,
			view = view,
			enabled = false,
		}
		attachNativeExtras(members[i])
		frames[unit] = members[i]
	end
	partyGroup = { frame = container, members = members }
	return partyGroup
end

local function layoutPartyGroup()
	if not partyGroup or inCombat() then return end
	local sz = UFS.SizeFor("party", activeStyle())
	local gap = 8
	partyGroup.frame:SetSize(sz.w, sz.h * 4 + gap * 3)
	partyGroup.frame:SetScale(activeScale())
	applyPos(partyGroup.frame, "party")
	for i, m in ipairs(partyGroup.members) do
		UFS.ApplyStyle(m.view, activeStyle(), { mirrored = false })
		m.frame:ClearAllPoints()
		m.frame:SetPoint("TOPLEFT", partyGroup.frame, "TOPLEFT", 0, -((i - 1) * (sz.h + gap)))
	end
end

-- Cast Bars (Player, Target, Focus)
local function stopCast(cbEntry)
	if not cbEntry then return end
	cbEntry.active = false
	cbEntry.channel = false
	cbEntry.usingDurationObj = false
	cbEntry.durationObj = nil
	if CC and CC.UnbindDurationText and cbEntry.durationBinding then
		CC.UnbindDurationText(cbEntry.durationBinding)
	end
	cbEntry.durationBinding = nil
	cbEntry.view.notInterruptible = false
	cbEntry.view.notInterruptibleSecret = nil
	cbEntry.view.kickReady = false
	if cbEntry.frame then
		cbEntry.frame:SetScript("OnUpdate", nil)
		cbEntry.frame:Hide()
	end
end

positionAttachedCastBar = function(cbEntry)
	if not (cbEntry and cbEntry.frame) then return end
	local saved = ns.Get and ns.Get(PREFIX .. "pos." .. cbEntry.posId)
	if type(saved) == "table" and type(saved[1]) == "string" then
		if not inCombat() then applyPos(cbEntry.frame, cbEntry.posId) end
		return
	end
	local host = cbEntry.hostId and frames[cbEntry.hostId]
	if host and host.view and host.view.BarBox then
		local usedH = host.view._auraUsedHeight or 0
		local offset = usedH > 0 and (usedH + 12) or 6
		cbEntry.frame:ClearAllPoints()
		cbEntry.frame:SetPoint("TOPLEFT", host.view.BarBox, "BOTTOMLEFT", 0, -offset)
	elseif not inCombat() then
		applyPos(cbEntry.frame, cbEntry.posId)
	end
end

local function startOrUpdateCast(cbEntry, isChannel)
	if not (cbEntry and cbEntry.enabled) then return end
	local fn = isChannel and UnitChannelInfo or UnitCastingInfo
	if not fn then return stopCast(cbEntry) end
	local name, text, texture, startTime, endTime, _, _, notInterruptible = fn(cbEntry.unit)
	if name == nil then return stopCast(cbEntry) end
	local rName = readable(name)
	if type(rName) == "string" and rName == "" then
		return stopCast(cbEntry)
	end
	local cb = cbEntry.view
	cbEntry.active = true
	cbEntry.channel = isChannel and true or false
	cb.kind = cbEntry.channel and "channel" or "cast"
	if isSecret(notInterruptible) then
		cb.notInterruptible = false
		cb.notInterruptibleSecret = notInterruptible
	else
		cb.notInterruptible = (notInterruptible == true)
		cb.notInterruptibleSecret = nil
	end
	cb.kickReady = (cbEntry.unit ~= "player") and UF.IsKickReady() and isAttackableUnit(cbEntry.unit) and (cb.notInterruptible ~= true)

	local rText = readable(text)
	local label = (text ~= nil and rText ~= "") and text or name
	if cb.SpellText and cb.SpellText.SetText then
		pcall(cb.SpellText.SetText, cb.SpellText, label)
	end
	if texture ~= nil and cb.Icon and cb.Icon.SetTexture then
		pcall(cb.Icon.SetTexture, cb.Icon, texture)
	end

	if CC and CC.UnbindDurationText and cbEntry.durationBinding then
		CC.UnbindDurationText(cbEntry.durationBinding)
		cbEntry.durationBinding = nil
	end
	local rStart, rEnd = readable(startTime), readable(endTime)
	if type(rStart) == "number" and type(rEnd) == "number" and rEnd > rStart then
		cbEntry.usingDurationObj = false
		cbEntry.durationObj = nil
		cbEntry.startSec = rStart / 1000
		cbEntry.endSec = rEnd / 1000
		if cbEntry.frame and cbEntry._onUpdateFn then
			cbEntry.frame:SetScript("OnUpdate", cbEntry._onUpdateFn)
		end
	else
		local durFn = isChannel and rawget(_G, "UnitChannelDuration") or rawget(_G, "UnitCastingDuration")
		local okD, durObj = false, nil
		if durFn then
			okD, durObj = pcall(durFn, cbEntry.unit)
		end
		if okD and durObj ~= nil and cb.Bar and cb.Bar.SetTimerDuration then
			if CC and CC.SetTimerDuration then
				CC.SetTimerDuration(cb.Bar, durObj, isChannel, false)
			else
				local enumDir = Enum and Enum.StatusBarTimerDirection
				local dir = isChannel and (enumDir and enumDir.RemainingTime or 1) or (enumDir and enumDir.ElapsedTime or 0)
				local interp = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0
				pcall(cb.Bar.SetTimerDuration, cb.Bar, durObj, interp, dir)
			end
			cbEntry.usingDurationObj = true
			cbEntry.durationObj = durObj
			if cb.TimeText then cb.TimeText:SetText("") end
			local bound = CC and CC.BindDurationText and CC.BindDurationText(cb.TimeText, durObj, { interval = 0.05, decimals = 1 }) or nil
			if bound then
				cbEntry.durationBinding = bound
				if cbEntry.frame then cbEntry.frame:SetScript("OnUpdate", nil) end
			elseif cbEntry.frame and cbEntry._onUpdateFn then
				cbEntry._textAcc = 0.05
				cbEntry.frame:SetScript("OnUpdate", cbEntry._onUpdateFn)
			end
		else
			cbEntry.usingDurationObj = true
			cbEntry.durationObj = nil
			if cb.Bar then
				cb.Bar:SetMinMaxValues(0, 1)
				cb.Bar:SetValue(1)
			end
			if cb.TimeText then cb.TimeText:SetText("") end
			if cbEntry.frame then cbEntry.frame:SetScript("OnUpdate", nil) end
		end
	end

	UFS.PaintCastTheme(cb)
	positionAttachedCastBar(cbEntry)
	cbEntry.frame:Show()
end

local function syncUnitCast(cbEntry)
	if not (cbEntry and cbEntry.enabled) then return end
	if UnitExists and readable(UnitExists(cbEntry.unit)) == false then
		return stopCast(cbEntry)
	end
	if UnitCastingInfo and UnitCastingInfo(cbEntry.unit) ~= nil then
		return startOrUpdateCast(cbEntry, false)
	elseif UnitChannelInfo and UnitChannelInfo(cbEntry.unit) ~= nil then
		return startOrUpdateCast(cbEntry, true)
	end
	stopCast(cbEntry)
end

local function ensureUnitCastBar(unit, frameName, posId, sizeKey, hostId)
	local sz = UFS.SIZES[sizeKey] or UFS.SIZES.castbar
	local f = CreateFrame("Frame", frameName, UIParent)
	f:Hide()
	local view = UFS.BuildCastBar(f, { width = sz.w, height = sz.h })
	local entry = {
		unit = unit,
		posId = posId,
		hostId = hostId,
		frame = f,
		view = view,
		enabled = false,
		active = false,
		usingDurationObj = false,
		durationObj = nil,
		durationBinding = nil,
		startSec = 0,
		endSec = 0,
		_textAcc = 0,
	}
	local function onCastUpdate(_, elapsed)
		if not (entry.enabled and entry.active) then
			f:SetScript("OnUpdate", nil)
			return
		end
		if entry.usingDurationObj then
			entry._textAcc = entry._textAcc + (elapsed or 0)
			if entry._textAcc < 0.05 then return end
			entry._textAcc = 0
			if entry.durationObj and entry.durationObj.GetRemainingDuration and entry.view.TimeText and entry.view.TimeText.SetFormattedText then
				local okRem, rem = pcall(entry.durationObj.GetRemainingDuration, entry.durationObj)
				if okRem and rem ~= nil then
					pcall(entry.view.TimeText.SetFormattedText, entry.view.TimeText, "%.1f", rem)
				end
			end
			return
		end
		local now = GetTime and GetTime() or 0
		local dur = max(0.01, entry.endSec - entry.startSec)
		local rem = entry.endSec - now
		if rem <= 0 then return stopCast(entry) end
		local val = entry.channel and rem or (now - entry.startSec)
		entry.view.Bar:SetMinMaxValues(0, dur)
		entry.view.Bar:SetValue(max(0, math.min(dur, val)))
		entry.view.TimeText:SetText(string.format("%.1f", rem))
	end
	entry._onUpdateFn = (ns.Safe and ns.Safe(onCastUpdate)) or onCastUpdate
	return entry
end

local function ensureCastBar()
	if castEntry then return castEntry end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	castEntry = ensureUnitCastBar("player", "AzerothRouteUF_PlayerCastBar", "castbar", "castbar", nil)
	return castEntry
end

local function ensureTargetCastBar()
	if targetCastEntry then return targetCastEntry end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	targetCastEntry = ensureUnitCastBar("target", "AzerothRouteUF_TargetCastBar", "targetCastbar", "targetCastbar", "target")
	return targetCastEntry
end

local function ensureFocusCastBar()
	if focusCastEntry then return focusCastEntry end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	focusCastEntry = ensureUnitCastBar("focus", "AzerothRouteUF_FocusCastBar", "focusCastbar", "focusCastbar", "focus")
	return focusCastEntry
end

local function setUnitWatch(btn, unit, enabled)
	if not btn or inCombat() then return end
	if enabled then
		if unit == "player" then
			if UnregisterUnitWatch then pcall(UnregisterUnitWatch, btn) end
			btn:Show()
		elseif RegisterUnitWatch then
			RegisterUnitWatch(btn)
		else
			btn:Show()
		end
	else
		if UnregisterUnitWatch then pcall(UnregisterUnitWatch, btn) end
		btn:Hide()
	end
end

local function refreshLayoutAndVisuals()
	local style = activeStyle()
	local scale = activeScale()
	local locked = inCombat()
	for _, spec in ipairs(UNIT_SPECS) do
		local entry = frames[spec.id]
		if entry then
			if locked then
				pendingRefresh = true
				UFS.PaintTheme(entry.view)
			else
				UFS.ApplyStyle(entry.view, style, { mirrored = spec.mirrored, simple = simpleFor(spec) })
				entry.frame:SetScale(scale)
				applyPos(entry.frame, spec.id)
			end
			if entry.enabled then updateUnit(entry) end
		end
	end
	if nativeHosted.target then positionNativeHost("target") end
	if nativeHosted.focus then positionNativeHost("focus") end
	if partyGroup then
		if locked then
			pendingRefresh = true
		else
			layoutPartyGroup()
		end
		for _, m in ipairs(partyGroup.members) do
			UFS.PaintTheme(m.view)
			if m.enabled then updateUnit(m) end
		end
	end
	if castEntry then
		if locked then
			pendingRefresh = true
		else
			castEntry.frame:SetScale(scale)
			applyPos(castEntry.frame, "castbar")
		end
		UFS.PaintCastTheme(castEntry.view)
	end
	for _, cbEntry in ipairs({ targetCastEntry, focusCastEntry }) do
		if cbEntry then
			if not locked then cbEntry.frame:SetScale(scale) end
			positionAttachedCastBar(cbEntry)
			UFS.PaintCastTheme(cbEntry.view)
		end
	end
end

local function refreshAll()
	pendingRefresh = false
	if previewing then return end
	local mainOn = isEnabled("mainEnabled")
	local partyOn = isEnabled("partyEnabled")
	local castOn = isEnabled("castBarEnabled")
	local targetAurasOn = isEnabled("targetAuras")
	local targetCastConfigOn = isEnabled("targetCastBarEnabled")
	local useNativeAuras = CC and CC.HasAuraContainerSupport and CC.HasAuraContainerSupport()
	local blizzTarget = rawget(_G, "TargetFrame")
	local targetNative = (not useNativeAuras) and mainOn and (targetAurasOn or targetCastConfigOn) and nativeExtrasSupported(blizzTarget)
	local blizzFocus = rawget(_G, "FocusFrame")
	local focusNative = (not useNativeAuras) and mainOn and isEnabled("focusEnabled") and (targetAurasOn or targetCastConfigOn) and nativeExtrasSupported(blizzFocus)
	local targetCastOn = mainOn and targetCastConfigOn and not targetNative
	local focusCastOn = mainOn and isEnabled("focusEnabled") and targetCastConfigOn and not focusNative

	if not targetNative and nativeHosted.target then
		setNativeHost("target", "TargetFrame", "TargetFrameSpellBar", false, false, false)
	end
	if not focusNative and nativeHosted.focus then
		setNativeHost("focus", "FocusFrame", "FocusFrameSpellBar", false, false, false)
	end

	-- Blizzard frame hiding/restoration (skipped in combat).
	setBlizzHidden("PlayerFrame", mainOn)
	setBlizzHidden("TargetFrame", mainOn and not targetNative)
	setBlizzHidden("PetFrame", mainOn and isEnabled("petEnabled"))
	setBlizzHidden("TargetFrameToT", mainOn and isEnabled("targetOfTargetEnabled"))
	setBlizzHidden("FocusFrame", mainOn and isEnabled("focusEnabled") and not focusNative)
	setBlizzHidden("PartyFrame", partyOn)
	setBlizzHidden("CompactPartyFrame", partyOn)
	setBlizzHidden("PlayerCastingBarFrame", castOn)
	setBlizzHidden("CastingBarFrame", castOn)

	for _, spec in ipairs(UNIT_SPECS) do
		local want = wantUnit(spec)
		local entry = frames[spec.id]
		if want and not entry then entry = ensureUnitEntry(spec) end
		if entry then
			entry.enabled = want
			if inCombat() then
				pendingRefresh = true
			else
				setUnitWatch(entry.frame, spec.unit, want)
			end
		end
	end

	if targetNative then
		setNativeHost("target", "TargetFrame", "TargetFrameSpellBar", true, targetAurasOn, targetCastConfigOn)
	end
	if focusNative then
		setNativeHost("focus", "FocusFrame", "FocusFrameSpellBar", true, targetAurasOn, targetCastConfigOn)
	end

	if partyOn and not partyGroup then ensurePartyFrames() end
	if partyGroup then
		if inCombat() then
			pendingRefresh = true
		else
			partyGroup.frame:SetShown(partyOn)
			for _, m in ipairs(partyGroup.members) do
				m.enabled = partyOn
				setUnitWatch(m.frame, m.unit, partyOn)
			end
		end
	end

	if castOn and not castEntry then ensureCastBar() end
	if castEntry then
		castEntry.enabled = castOn
		if not castOn then stopCast(castEntry) end
	end

	if targetCastOn and not targetCastEntry then ensureTargetCastBar() end
	if targetCastEntry then
		targetCastEntry.enabled = targetCastOn
		if not targetCastOn then stopCast(targetCastEntry) end
	end

	if focusCastOn and not focusCastEntry then ensureFocusCastBar() end
	if focusCastEntry then
		focusCastEntry.enabled = focusCastOn
		if not focusCastOn then stopCast(focusCastEntry) end
	end

	refreshLayoutAndVisuals()

	if targetCastEntry and targetCastEntry.enabled then syncUnitCast(targetCastEntry) end
	if focusCastEntry and focusCastEntry.enabled then syncUnitCast(focusCastEntry) end
	syncRangeTicker(mainOn or partyOn)
end

local rangeTicker = nil
syncRangeTicker = function(want)
	if want and not rangeTicker then
		local fn = function()
			for _, entry in pairs(frames) do
				if entry.enabled and entry.unit ~= "player" then updateRange(entry) end
			end
		end
		if ns.NewTicker then
			rangeTicker = ns.NewTicker(0.25, fn)
		elseif C_Timer and C_Timer.NewTicker then
			rangeTicker = C_Timer.NewTicker(0.25, fn)
		end
	elseif not want and rangeTicker then
		if rangeTicker.Cancel then rangeTicker:Cancel() end
		rangeTicker = nil
	end
end

local scheduled = false
local function scheduleRefresh()
	if scheduled then return end
	scheduled = true
	if ns.After then
		ns.After(0, function()
			scheduled = false
			refreshAll()
		end)
	else
		scheduled = false
		refreshAll()
	end
end

---------------------------------------------------------------------------
-- Mover / Edit Mode live preview: the real frames on screen with sample
-- data, so a move shows what is being moved (UF.SetPreview, S6).
---------------------------------------------------------------------------

local function sampleFor(spec)
	local class = "PALADIN"
	if UnitClass then
		local _, token = UnitClass("player")
		token = readable(token)
		if type(token) == "string" and token ~= "" then class = token end
	end
	local name = unitDisplayName(spec.unit)
	if name == "" then name = spec.id:gsub("^%a", string.upper) end
	return {
		style = activeStyle(),
		healthTextMode = UFS.NormalizeHealthText(ns.Get and ns.Get(PREFIX .. "healthText")),
		name = name,
		level = unitLevelText(spec.unit),
		hp = 3000,
		hpMax = 4000,
		hpPct = 75,
		pwPct = 65,
		powerText = "2600",
		healthKey = spec.id == "target" and "hostile" or class,
		powerKey = "mana",
	}
end

function UF.IsPreview()
	return previewing
end

function UF.SetPreview(on)
	if inCombat() then return false end
	if not on then
		if not previewing then return true end
		previewing = false
		refreshAll()
		return true
	end
	if not isEnabled("mainEnabled") then return false end
	previewing = true
	refreshLayoutAndVisuals()
	for _, spec in ipairs(UNIT_SPECS) do
		local entry = ensureUnitEntry(spec)
		if entry then
			setUnitWatch(entry.frame, spec.unit, false)
			applyPos(entry.frame, spec.id)
			UFS.ApplySample(entry.view, sampleFor(spec))
			entry.frame:Show()
		end
	end
	return true
end

local WATCHED_UNITS = { player = true, target = true, pet = true, targettarget = true, focus = true,
	party1 = true, party2 = true, party3 = true, party4 = true }

local UNIT_EVENTS = {
	"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_UPDATE_RESTING",
	"PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED",
	"GROUP_ROSTER_UPDATE", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT",
	"UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_PORTRAIT_UPDATE",
	"UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_FACTION", "UNIT_PET", "UNIT_TARGET", "UNIT_AURA",
	"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
	"UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
	"UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_MAX_HEALTH_MODIFIERS_CHANGED",
	"SPELLS_CHANGED", "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE", "UPDATE_SHAPESHIFT_FORM",
	"UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE", "PLAYER_ROLES_ASSIGNED",
	"READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED",
	"INCOMING_RESURRECT_CHANGED", "INCOMING_SUMMON_CHANGED", "UNIT_PHASE", "UNIT_IN_RANGE_UPDATE",
}

local moversRegistered = false
local function registerMovers()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	local function regMover(id, moverKey, labelKey, kind, ensureFn, enabledFn, sizeFn, applyFn, settingsKey)
		ns.Movers.Register({
			key = moverKey,
			label = L[labelKey],
			frame = function()
				local obj = ensureFn()
				return obj and obj.frame or nil
			end,
			size = sizeFn or function()
				local sz = UFS.SizeFor(kind, activeStyle(), false)
				return sz.w, sz.h
			end,
			get = function() return posFor(id) end,
			set = function(p, rp, x, y)
				if ns.Set then ns.Set(PREFIX .. "pos." .. id, { p, rp, x, y }) end
				local obj = ensureFn()
				if obj and obj.frame then
					if applyFn then applyFn(obj) else applyPos(obj.frame, id) end
				end
			end,
			reset = function()
				if ns.Set then ns.Set(PREFIX .. "pos." .. id, nil) end
				local obj = ensureFn()
				if obj and obj.frame then
					if applyFn then applyFn(obj) else applyPos(obj.frame, id) end
				end
			end,
			enabled = enabledFn,
			keys = { PREFIX .. "pos." .. id },
			settings = settingsKey or "unitFrames.mainEnabled",
		})
	end

	regMover("player", "uf_player", "Player frame", "player",
		function() return ensureUnitEntry(UNIT_SPECS[1]) end,
		function() return isEnabled("mainEnabled") end,
		nil, nil, "unitFrames.mainEnabled")
	regMover("target", "uf_target", "Target frame", "target",
		function() return ensureUnitEntry(UNIT_SPECS[2]) end,
		function() return isEnabled("mainEnabled") end,
		nil,
		function(obj)
			applyPos(obj.frame, "target")
			positionNativeHost("target")
		end, "unitFrames.mainEnabled")
	regMover("pet", "uf_pet", "Pet frame", "pet",
		function() return ensureUnitEntry(UNIT_SPECS[3]) end,
		function() return isEnabled("mainEnabled") and isEnabled("petEnabled") end,
		function()
			local sz = UFS.SizeFor("pet", activeStyle(), isEnabled("simplePet"))
			return sz.w, sz.h
		end, nil, "unitFrames.petEnabled")
	regMover("targettarget", "uf_tot", "Target of Target frame", "targettarget",
		function() return ensureUnitEntry(UNIT_SPECS[4]) end,
		function() return isEnabled("mainEnabled") and isEnabled("targetOfTargetEnabled") end,
		function()
			local sz = UFS.SizeFor("targettarget", activeStyle(), isEnabled("simpleToT"))
			return sz.w, sz.h
		end, nil, "unitFrames.targetOfTargetEnabled")
	regMover("focus", "uf_focus", "Focus frame", "focus",
		function() return ensureUnitEntry(UNIT_SPECS[5]) end,
		function() return isEnabled("mainEnabled") and isEnabled("focusEnabled") end,
		nil,
		function(obj)
			applyPos(obj.frame, "focus")
			positionNativeHost("focus")
		end, "unitFrames.focusEnabled")
	regMover("party", "uf_party", "Party frames", "party",
		ensurePartyFrames,
		function() return isEnabled("partyEnabled") end,
		function()
			local sz = UFS.SizeFor("party", activeStyle())
			return sz.w, sz.h * 4 + 24
		end, nil, "unitFrames.partyEnabled")
	regMover("castbar", "uf_castbar", "Player cast bar", "castbar",
		ensureCastBar,
		function() return isEnabled("castBarEnabled") end,
		function()
			local sz = UFS.SIZES.castbar
			return sz.w, sz.h
		end, nil, "unitFrames.castBarEnabled")
	regMover("targetCastbar", "uf_target_castbar", "Target cast bar", "targetCastbar",
		ensureTargetCastBar,
		function() return isEnabled("mainEnabled") and isEnabled("targetCastBarEnabled") end,
		function()
			local sz = UFS.SIZES.targetCastbar
			return sz.w, sz.h
		end,
		positionAttachedCastBar, "unitFrames.targetCastBarEnabled")
	regMover("focusCastbar", "uf_focus_castbar", "Focus cast bar", "focusCastbar",
		ensureFocusCastBar,
		function() return isEnabled("mainEnabled") and isEnabled("focusEnabled") and isEnabled("targetCastBarEnabled") end,
		function()
			local sz = UFS.SIZES.focusCastbar
			return sz.w, sz.h
		end,
		positionAttachedCastBar, "unitFrames.targetCastBarEnabled")
end

local function castEntryForUnit(u)
	if u == "player" then return castEntry
	elseif u == "target" then return targetCastEntry
	elseif u == "focus" then return focusCastEntry end
end

local function onEvent(event, unit)
	unit = readable(unit)
	if event == "PLAYER_REGEN_ENABLED" then
		if pendingRefresh then refreshAll() end
		updatePlayerState(frames.player)
		return
	elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_UPDATE_RESTING" then
		updatePlayerState(frames.player)
		return
	elseif event == "RAID_TARGET_UPDATE" then
		for _, entry in pairs(frames) do updateRaidIcon(entry) end
		return
	elseif event == "PARTY_LEADER_CHANGED" then
		updateLeaderIcon(frames.player)
		for i = 1, 4 do updateLeaderIcon(frames["party" .. i]) end
		return
	elseif event == "PLAYER_ENTERING_WORLD" or event == "GROUP_ROSTER_UPDATE" then
		registerMovers()
		scheduleRefresh()
		return
	elseif event == "PLAYER_TARGET_CHANGED" then
		updateUnit(frames.target)
		updateUnit(frames.targettarget)
		syncUnitCast(targetCastEntry)
		return
	elseif event == "PLAYER_FOCUS_CHANGED" then
		updateUnit(frames.focus)
		syncUnitCast(focusCastEntry)
		return
	elseif event == "UNIT_PET" and unit == "player" then
		updateUnit(frames.pet)
		return
	elseif event == "UNIT_TARGET" and unit == "target" then
		updateUnit(frames.targettarget)
		return
	elseif event == "UNIT_AURA" then
		local entry = unit and frames[unit]
		if entry and entry.view and (entry.view.AuraBox or entry.nativeAuraContainer) then updateAuras(entry) end
		return
	elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_MAX_HEALTH_MODIFIERS_CHANGED" then
		if type(unit) == "string" then
			if WATCHED_UNITS[unit] then updateHealth(frames[unit], true) end
			if unit == "target" then updateHealth(frames.targettarget, true) end
		end
		return
	elseif event == "UNIT_POWER_FREQUENT" then
		if type(unit) == "string" and WATCHED_UNITS[unit] then
			local entry = frames[unit]
			if entry then
				entry._lastFrequentPowerAt = GetTime and GetTime() or nil
				updatePower(entry, true)
			end
		end
		return
	elseif event == "UNIT_POWER_UPDATE" then
		if type(unit) == "string" and WATCHED_UNITS[unit] then
			local entry = frames[unit]
			if entry then
				local now = GetTime and GetTime() or nil
				if entry._lastFrequentPowerAt and now ~= nil and entry._lastFrequentPowerAt == now then
					return
				end
				updatePower(entry, true)
			end
		end
		return
	elseif event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
		if type(unit) == "string" and WATCHED_UNITS[unit] then
			updatePower(frames[unit], false)
		end
		return
	elseif event == "UNIT_PORTRAIT_UPDATE" then
		if type(unit) == "string" and WATCHED_UNITS[unit] then
			updatePortrait(frames[unit])
		end
		return
	elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_LEVEL"
		or event == "UNIT_CONNECTION" or event == "UNIT_FLAGS" or event == "UNIT_FACTION" then
		if type(unit) == "string" and WATCHED_UNITS[unit] then
			updateIdentity(frames[unit])
			updateHealth(frames[unit], false)
			if event == "UNIT_FACTION" then
				updatePvpIcon(frames[unit])
				if frames[unit] and frames[unit].nativeAuraContainer then
					updateAuras(frames[unit])
				end
			end
			if unit == "target" then
				updateIdentity(frames.targettarget)
				updateHealth(frames.targettarget, false)
			end
		end
		return
	elseif event == "UNIT_HEAL_PREDICTION" or event == "UNIT_ABSORB_AMOUNT_CHANGED"
		or event == "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" then
		if type(unit) == "string" then
			if WATCHED_UNITS[unit] then updateHealthPrediction(frames[unit]) end
			local tot = frames.targettarget
			if tot and tot.enabled and UnitIsUnit then
				local okSame, same = pcall(UnitIsUnit, unit, "targettarget")
				if okSame and readable(same) == true then updateHealthPrediction(tot) end
			end
		end
		return
	elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
		updateHealth(frames.player, false)
		updatePower(frames.player, false)
		return
	elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
		local cbEntry = castEntryForUnit(unit)
		if cbEntry then startOrUpdateCast(cbEntry, false) end
		return
	elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
		local cbEntry = castEntryForUnit(unit)
		if cbEntry then startOrUpdateCast(cbEntry, true) end
		return
	elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_FAILED"
		or event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		local cbEntry = castEntryForUnit(unit)
		if cbEntry then stopCast(cbEntry) end
		return
	elseif event == "UNIT_SPELLCAST_INTERRUPTIBLE" or event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" then
		local cbEntry = castEntryForUnit(unit)
		if cbEntry and cbEntry.enabled and cbEntry.active then
			cbEntry.view.notInterruptibleSecret = nil
			cbEntry.view.notInterruptible = (event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE")
			cbEntry.view.kickReady = (cbEntry.unit ~= "player") and UF.IsKickReady() and isAttackableUnit(cbEntry.unit) and (cbEntry.view.notInterruptible ~= true)
			UFS.PaintCastTheme(cbEntry.view)
		end
		return
	elseif event == "SPELLS_CHANGED" or event == "SPELL_UPDATE_COOLDOWN"
		or event == "ACTIONBAR_UPDATE_USABLE" or event == "UPDATE_SHAPESHIFT_FORM" then
		if event == "SPELLS_CHANGED" then cachedRangeSpell = nil end
		for _, cbEntry in ipairs({ targetCastEntry, focusCastEntry }) do
			if cbEntry and cbEntry.enabled and cbEntry.active then
				cbEntry.view.kickReady = UF.IsKickReady() and isAttackableUnit(cbEntry.unit) and (cbEntry.view.notInterruptible ~= true)
				UFS.PaintCastTheme(cbEntry.view)
			end
		end
		return
	elseif event == "UNIT_THREAT_SITUATION_UPDATE" or event == "UNIT_THREAT_LIST_UPDATE" then
		if type(unit) == "string" and WATCHED_UNITS[unit] then
			updateThreat(frames[unit])
		else
			for _, entry in pairs(frames) do updateThreat(entry) end
		end
		return
	elseif event == "PLAYER_ROLES_ASSIGNED" then
		for _, entry in pairs(frames) do updateRoleIcon(entry) end
		return
	elseif event == "READY_CHECK" or event == "READY_CHECK_CONFIRM" then
		if readyCheckTimer and readyCheckTimer.Cancel then readyCheckTimer:Cancel(); readyCheckTimer = nil end
		for _, entry in pairs(frames) do updateReadyCheck(entry) end
		return
	elseif event == "READY_CHECK_FINISHED" then
		if readyCheckTimer and readyCheckTimer.Cancel then readyCheckTimer:Cancel() end
		local clearFn = function()
			readyCheckTimer = nil
			for _, entry in pairs(frames) do
				if entry.view and entry.view.ReadyCheckIcon then entry.view.ReadyCheckIcon:Hide() end
			end
		end
		if ns.NewTimer then
			readyCheckTimer = ns.NewTimer(6, clearFn)
		elseif C_Timer and C_Timer.NewTimer then
			readyCheckTimer = C_Timer.NewTimer(6, clearFn)
		else
			clearFn()
		end
		return
	elseif event == "INCOMING_RESURRECT_CHANGED" or event == "INCOMING_SUMMON_CHANGED" or event == "UNIT_PHASE" then
		if type(unit) == "string" and WATCHED_UNITS[unit] then
			updateCenterStatus(frames[unit])
		else
			for _, entry in pairs(frames) do updateCenterStatus(entry) end
		end
		return
	elseif event == "UNIT_IN_RANGE_UPDATE" then
		if type(unit) == "string" and WATCHED_UNITS[unit] then
			updateRange(frames[unit])
		end
		return
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs(UNIT_EVENTS) do
		ns.RegisterEvent(ev, onEvent)
	end
else
	local events = CreateFrame("Frame")
	for _, ev in ipairs(UNIT_EVENTS) do
		pcall(events.RegisterEvent, events, ev)
	end
	events:SetScript("OnEvent", function(_, ev, ...) onEvent(ev, ...) end)
end

local registry = rawget(_G, "EventRegistry")
if registry and registry.RegisterCallback then
	registry:RegisterCallback("EditMode.Exit", scheduleRefresh, UF)
end

if Theme and Theme.OnChanged then Theme.OnChanged(refreshLayoutAndVisuals) end
if ns.On then
	ns.On("NATIVE_UI_CHANGED", refreshAll)
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "unitFrames" or path:match("^unitFrames%.")) then
			refreshAll()
		end
	end)
	ns.On("MOVERS_UNLOCKED", function() UF.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() UF.SetPreview(false) end)
end

-- Register frames with AzerothRoute's Mover / Edit Mode (UI/Movers.lua).
registerMovers()

UF._frames = frames
UF._nativeHosted = nativeHosted
UF._castEntry = function() return castEntry end
UF._targetCastEntry = function() return targetCastEntry end
UF._focusCastEntry = function() return focusCastEntry end
UF._partyGroup = function() return partyGroup end
UF._refreshAll = refreshAll
UF._updateUnit = updateUnit
UF._updateHealth = updateHealth
UF._updatePower = updatePower
UF._updatePortrait = updatePortrait
UF._updateAuras = updateAuras
UF._updateRange = updateRange
UF._trailDriver = function() return trailDriver end
UF._updateHealthPrediction = updateHealthPrediction
UF._resetHealCalc = function() healCalc = nil end
UF._debug = {
	frames = frames,
	nativeHosted = nativeHosted,
	nativeChromeHidden = nativeChromeHidden,
	isEnabled = isEnabled,
	getLastAuraError = function() return lastAuraError end,
	collectWithFilter = collectWithFilter,
	forEachNativeAuraButton = forEachNativeAuraButton,
	getTargetCastEntry = function() return targetCastEntry end,
	readable = readable,
}
