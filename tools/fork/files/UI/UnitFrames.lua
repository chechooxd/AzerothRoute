-- AzerothRoute custom unit frames & player cast bar (GPL-3.0-only).
-- Opt-in replacements for Blizzard's player, target, pet, target-of-target,
-- focus, party frames, and player cast bar, built for WoW: Forever (16001)
-- combat lockdown and secret-value rules.
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local UFS = ns.UnitFrameSkin
if not UFS then return end

local readable = Compat and Compat.Readable or function(v) return v end
local isSecret = Compat and Compat.IsSecret or function(v)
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
	castbar = { "CENTER", "CENTER", 0, -235 },
	targetCastbar = { "CENTER", "CENTER", 230, -230 },
	focusCastbar = { "CENTER", "CENTER", -230, -135 },
}

local defaultPos = {}
for k in pairs(UF.DEFAULT_POS) do defaultPos[k] = false end

ns.RegisterDefaults("unitFrames", {
	mainEnabled = false,
	partyEnabled = false,
	castBarEnabled = false,
	targetCastBarEnabled = true,
	petEnabled = true,
	targetOfTargetEnabled = true,
	focusEnabled = true,
	targetAuras = true,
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

local function isEnabled(key)
	return ns.Get and ns.Get(PREFIX .. key) and true or false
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
local pendingRefresh = false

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
	if hide then
		if not savedParents[blizz] then
			savedParents[blizz] = (blizz.GetParent and blizz:GetParent()) or UIParent
		end
		local h = getHider()
		if h and blizz:GetParent() ~= h then blizz:SetParent(h) end
	elseif savedParents[blizz] then
		blizz:SetParent(savedParents[blizz])
		savedParents[blizz] = nil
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
	if blizz.ClearAllPoints then blizz:ClearAllPoints() end
	if blizz.SetPoint then blizz:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -5, 66) end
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
			blizz:ClearAllPoints()
			blizz:SetPoint(pt[1], pt[2], pt[3], pt[4], pt[5])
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

local function updateAuras(entry)
	if not (entry and entry.view and entry.view.AuraBox) then return end
	local unit, view = entry.unit, entry.view
	local debuffsOnly = (view.kind == "party" or view.kind == "pet")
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

local function updateUnit(entry)
	if not (entry and entry.enabled and entry.view) then return end
	local unit, view = entry.unit, entry.view
	if UnitExists and readable(UnitExists(unit)) == false then
		if view.AuraBox then
			UFS.ClearAuras(view)
			view.AuraBox:Hide()
		end
		UFS.ClearHealthPrediction(view)
		return
	end

	local lvl = unitLevelText(unit)
	view.LevelText:SetText(lvl)

	local name = unitDisplayName(unit)
	if view.style == "addon" and lvl ~= "" and name ~= "" then
		name = lvl .. " " .. name
	end
	view.NameText:SetText(name)

	-- Health bar: pass raw values directly to StatusBar (secret-value safe).
	local hp = UnitHealth and UnitHealth(unit)
	local hpMax = UnitHealthMax and UnitHealthMax(unit)
	if hp ~= nil and hpMax ~= nil then
		pcall(view.HealthBar.SetMinMaxValues, view.HealthBar, 0, hpMax)
		pcall(view.HealthBar.SetValue, view.HealthBar, hp)
	end

	local status = unitStatus(unit)
	local hr, hg, hb = unitHealthColor(unit, status)
	view.HealthBar:SetStatusBarColor(hr, hg, hb, 1)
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

	-- Power bar: pass raw values directly to StatusBar.
	local pw = UnitPower and UnitPower(unit)
	local pwMax = UnitPowerMax and UnitPowerMax(unit)
	local pwType = UnitPowerType and readable(UnitPowerType(unit))
	local pr, pg, pb = UFS.PowerColor(pwType)
	view.PowerBar:SetStatusBarColor(pr, pg, pb, 1)
	if pw ~= nil and pwMax ~= nil then
		pcall(view.PowerBar.SetMinMaxValues, view.PowerBar, 0, pwMax)
		pcall(view.PowerBar.SetValue, view.PowerBar, pw)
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

	if view.Portrait and view.Portrait:IsShown() and SetPortraitTexture then
		if view.Portrait.SetTexCoord then view.Portrait:SetTexCoord(0, 1, 0, 1) end
		pcall(SetPortraitTexture, view.Portrait, unit)
	end

	if view.AuraBox then updateAuras(entry) end
	updateRaidIcon(entry)
	updatePlayerState(entry)
	updateLeaderIcon(entry)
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
	local view = UFS.BuildUnitFrame(btn, {
		kind = kind,
		mirrored = mirrored,
		style = activeStyle(),
		auras = (kind == "target" or kind == "focus" or kind == "party" or kind == "pet"),
	})
	return btn, view
end

local function ensureUnitEntry(spec)
	local entry = frames[spec.id]
	if entry then return entry end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	local btn, view = createUnitButton("AzerothRouteUF_" .. spec.id, UIParent, spec.unit, spec.kind, spec.mirrored)
	btn:Hide()
	entry = {
		id = spec.id,
		unit = spec.unit,
		spec = spec,
		frame = btn,
		view = view,
		enabled = false,
	}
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
	cbEntry.view.notInterruptible = false
	cbEntry.frame:Hide()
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
	cb.notInterruptible = (readable(notInterruptible) == true)

	local rText = readable(text)
	local label = (text ~= nil and rText ~= "") and text or name
	if cb.SpellText and cb.SpellText.SetText then
		pcall(cb.SpellText.SetText, cb.SpellText, label)
	end
	if texture ~= nil and cb.Icon and cb.Icon.SetTexture then
		pcall(cb.Icon.SetTexture, cb.Icon, texture)
	end

	local rStart, rEnd = readable(startTime), readable(endTime)
	if type(rStart) == "number" and type(rEnd) == "number" and rEnd > rStart then
		cbEntry.usingDurationObj = false
		cbEntry.durationObj = nil
		cbEntry.startSec = rStart / 1000
		cbEntry.endSec = rEnd / 1000
	else
		local durFn = isChannel and rawget(_G, "UnitChannelDuration") or rawget(_G, "UnitCastingDuration")
		local okD, durObj = false, nil
		if durFn then
			okD, durObj = pcall(durFn, cbEntry.unit)
		end
		if okD and durObj ~= nil and cb.Bar and cb.Bar.SetTimerDuration then
			local enumDir = Enum and Enum.StatusBarTimerDirection
			local dir = isChannel and (enumDir and enumDir.RemainingTime or 1) or (enumDir and enumDir.ElapsedTime or 0)
			local interp = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0
			pcall(cb.Bar.SetTimerDuration, cb.Bar, durObj, interp, dir)
			cbEntry.usingDurationObj = true
			cbEntry.durationObj = durObj
		else
			cbEntry.usingDurationObj = true
			cbEntry.durationObj = nil
			if cb.Bar then
				cb.Bar:SetMinMaxValues(0, 1)
				cb.Bar:SetValue(1)
			end
		end
		if cb.TimeText then cb.TimeText:SetText("") end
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
		startSec = 0,
		endSec = 0,
	}
	f:SetScript("OnUpdate", function()
		if not (entry.enabled and entry.active) then return end
		if entry.usingDurationObj then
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
	end)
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
	local mainOn = isEnabled("mainEnabled")
	local partyOn = isEnabled("partyEnabled")
	local castOn = isEnabled("castBarEnabled")
	local targetAurasOn = isEnabled("targetAuras")
	local targetCastConfigOn = isEnabled("targetCastBarEnabled")
	local blizzTarget = rawget(_G, "TargetFrame")
	local targetNative = mainOn and (targetAurasOn or targetCastConfigOn) and nativeExtrasSupported(blizzTarget)
	local blizzFocus = rawget(_G, "FocusFrame")
	local focusNative = mainOn and isEnabled("focusEnabled") and (targetAurasOn or targetCastConfigOn) and nativeExtrasSupported(blizzFocus)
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

local WATCHED_UNITS = { player = true, target = true, pet = true, targettarget = true, focus = true,
	party1 = true, party2 = true, party3 = true, party4 = true }

local events = CreateFrame("Frame")
for _, event in ipairs({
	"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_UPDATE_RESTING",
	"PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED",
	"GROUP_ROSTER_UPDATE", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER",
	"UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_PORTRAIT_UPDATE", "UNIT_CONNECTION",
	"UNIT_FLAGS", "UNIT_FACTION", "UNIT_PET", "UNIT_TARGET", "UNIT_AURA", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
}) do
	events:RegisterEvent(event)
end
for _, event in ipairs({
	"UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED",
	"UNIT_HEAL_ABSORB_AMOUNT_CHANGED", "UNIT_MAX_HEALTH_MODIFIERS_CHANGED",
}) do
	pcall(events.RegisterEvent, events, event)
end

local moversRegistered = false
local function registerMovers()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	local function regMover(id, moverKey, labelKey, kind, ensureFn, enabledFn, sizeFn, applyFn)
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
			settings = "unitframes",
		})
	end

	regMover("player", "uf_player", "Player frame", "player",
		function() return ensureUnitEntry(UNIT_SPECS[1]) end,
		function() return isEnabled("mainEnabled") end)
	regMover("target", "uf_target", "Target frame", "target",
		function() return ensureUnitEntry(UNIT_SPECS[2]) end,
		function() return isEnabled("mainEnabled") end,
		nil,
		function(obj)
			applyPos(obj.frame, "target")
			positionNativeHost("target")
		end)
	regMover("pet", "uf_pet", "Pet frame", "pet",
		function() return ensureUnitEntry(UNIT_SPECS[3]) end,
		function() return isEnabled("mainEnabled") and isEnabled("petEnabled") end,
		function()
			local sz = UFS.SizeFor("pet", activeStyle(), isEnabled("simplePet"))
			return sz.w, sz.h
		end)
	regMover("targettarget", "uf_tot", "Target of Target frame", "targettarget",
		function() return ensureUnitEntry(UNIT_SPECS[4]) end,
		function() return isEnabled("mainEnabled") and isEnabled("targetOfTargetEnabled") end,
		function()
			local sz = UFS.SizeFor("targettarget", activeStyle(), isEnabled("simpleToT"))
			return sz.w, sz.h
		end)
	regMover("focus", "uf_focus", "Focus frame", "focus",
		function() return ensureUnitEntry(UNIT_SPECS[5]) end,
		function() return isEnabled("mainEnabled") and isEnabled("focusEnabled") end,
		nil,
		function(obj)
			applyPos(obj.frame, "focus")
			positionNativeHost("focus")
		end)
	regMover("party", "uf_party", "Party frames", "party",
		ensurePartyFrames,
		function() return isEnabled("partyEnabled") end,
		function()
			local sz = UFS.SizeFor("party", activeStyle())
			return sz.w, sz.h * 4 + 24
		end)
	regMover("castbar", "uf_castbar", "Player cast bar", "castbar",
		ensureCastBar,
		function() return isEnabled("castBarEnabled") end,
		function()
			local sz = UFS.SIZES.castbar
			return sz.w, sz.h
		end)
	regMover("targetCastbar", "uf_target_castbar", "Target cast bar", "targetCastbar",
		ensureTargetCastBar,
		function() return isEnabled("mainEnabled") and isEnabled("targetCastBarEnabled") end,
		function()
			local sz = UFS.SIZES.targetCastbar
			return sz.w, sz.h
		end,
		positionAttachedCastBar)
	regMover("focusCastbar", "uf_focus_castbar", "Focus cast bar", "focusCastbar",
		ensureFocusCastBar,
		function() return isEnabled("mainEnabled") and isEnabled("focusEnabled") and isEnabled("targetCastBarEnabled") end,
		function()
			local sz = UFS.SIZES.focusCastbar
			return sz.w, sz.h
		end,
		positionAttachedCastBar)
end

local function castEntryForUnit(u)
	if u == "player" then return castEntry
	elseif u == "target" then return targetCastEntry
	elseif u == "focus" then return focusCastEntry end
end

events:SetScript("OnEvent", function(_, event, unit)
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
		if entry and entry.view and entry.view.AuraBox then updateAuras(entry) end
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
		updateUnit(frames.player)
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
			cbEntry.view.notInterruptible = (event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE")
			UFS.PaintCastTheme(cbEntry.view)
		end
		return
	end

	if type(unit) == "string" and WATCHED_UNITS[unit] then
		updateUnit(frames[unit])
		if unit == "target" then updateUnit(frames.targettarget) end
	end
end)

local registry = rawget(_G, "EventRegistry")
if registry and registry.RegisterCallback then
	registry:RegisterCallback("EditMode.Exit", scheduleRefresh, UF)
end

if Theme and Theme.OnChanged then Theme.OnChanged(refreshLayoutAndVisuals) end
if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "unitFrames" or path:match("^unitFrames%.")) then
			refreshAll()
		end
	end)
end

-- Register frames with AzerothRoute's Mover / Edit Mode (UI/Movers.lua).
registerMovers()

if ns.RegisterCommand then
	local function out(msg)
		if ns.Print then ns.Print(msg) else print(msg) end
	end
	local function countSlots(aurasAPI, unit, filter)
		if not (aurasAPI and aurasAPI.GetAuraSlots) then return -1 end
		local function cnt(ok, _, ...)
			if not ok then return -2 end
			return select("#", ...)
		end
		return cnt(pcall(aurasAPI.GetAuraSlots, unit, filter))
	end
	ns.RegisterCommand("ufdebug", function()
		local tf = frames.target
		local shownBtns = 0
		if tf and tf.view and tf.view.AuraButtons then
			for _, b in ipairs(tf.view.AuraButtons) do
				if b:IsShown() then shownBtns = shownBtns + 1 end
			end
		end
		local ex = UnitExists and tostring(readable(UnitExists("target"))) or "nil"
		local atk = UnitCanAttack and tostring(readable(UnitCanAttack("player", "target"))) or "nil"
		local fr = UnitIsFriend and tostring(readable(UnitIsFriend("player", "target"))) or "nil"
		local reac = UnitReaction and tostring(readable(UnitReaction("target", "player"))) or "nil"
		out(string.format("UF target: ex=%s atk=%s fr=%s reac=%s auras=%s cast=%s nativeHost=%s en=%s box=%s btns=%d err=%s",
			ex, atk, fr, reac, tostring(isEnabled("targetAuras")), tostring(isEnabled("targetCastBarEnabled")),
			tostring(nativeHosted.target), tostring(tf and tf.enabled), tostring(tf and tf.view and tf.view.AuraBox and tf.view.AuraBox:IsShown()),
			shownBtns, tostring(lastAuraError)))

		local au = rawget(_G, "AuraUtil")
		local ca = rawget(_G, "C_UnitAuras")
		local nAU = 0
		if au and au.ForEachAura then
			pcall(au.ForEachAura, "target", "HARMFUL", 16, function() nAU = nAU + 1 end, true)
		end
		local nGU = -1
		if ca and ca.GetUnitAuras then
			local ok, l = pcall(ca.GetUnitAuras, "target", "HARMFUL", 16)
			nGU = ok and (type(l) == "table" and #l or -3) or -2
		end
		local nIdx = 0
		if ca and ca.GetAuraDataByIndex then
			for i = 1, 16 do
				local ok, a = pcall(ca.GetAuraDataByIndex, "target", i, "HARMFUL")
				if not ok or not a then break end
				nIdx = nIdx + 1
			end
		end
		local nNP = #collectWithFilter("target", "HARMFUL|INCLUDE_NAME_PLATE_ONLY", 16)
		local nHelp = #collectWithFilter("target", "HELPFUL", 16)
		out(string.format("UF auras(target): AU=%d GU=%d Slots=%d Idx=%d NP=%d HELPFUL=%d",
			nAU, nGU, countSlots(ca, "target", "HARMFUL"), nIdx, nNP, nHelp))

		local cName = UnitCastingInfo and UnitCastingInfo("target")
		local chName = UnitChannelInfo and UnitChannelInfo("target")
		out(string.format("UF cast(target): cast=%s chan=%s cbShown=%s cbActive=%s",
			tostring(cName ~= nil), tostring(chName ~= nil),
			tostring(targetCastEntry and targetCastEntry.frame and targetCastEntry.frame:IsShown()),
			tostring(targetCastEntry and targetCastEntry.active)))

		local blizzTarget = rawget(_G, "TargetFrame")
		if type(blizzTarget) == "table" then
			local auraCnt, firstBtn = 0, nil
			forEachNativeAuraButton(blizzTarget, "TargetFrame", function(b)
				auraCnt = auraCnt + 1
				if not firstBtn or (b.IsShown and b:IsShown() and not (firstBtn.IsShown and firstBtn:IsShown())) then
					firstBtn = b
				end
			end)
			local firstPar = firstBtn and firstBtn.GetParent and firstBtn:GetParent()
			local firstParName = firstPar and firstPar.GetName and firstPar:GetName() or tostring(firstPar)
			out(string.format("UF native(target): host=%s tfAlpha=%s tfEff=%s shown=%s auraCnt=%d firstParent=%s firstAlpha=%s firstEff=%s",
				tostring(nativeHosted.target),
				tostring(blizzTarget.GetAlpha and blizzTarget:GetAlpha()),
				tostring(blizzTarget.GetEffectiveAlpha and blizzTarget:GetEffectiveAlpha()),
				tostring(blizzTarget.IsShown and blizzTarget:IsShown()),
				auraCnt,
				tostring(firstParName),
				tostring(firstBtn and firstBtn.GetAlpha and firstBtn:GetAlpha()),
				tostring(firstBtn and firstBtn.GetEffectiveAlpha and firstBtn:GetEffectiveAlpha())))
		end
	end, "Print unit frame aura and cast debug info for target")

	-- /ar ufdump: lists what Blizzard's TargetFrame holds, to find its aura buttons.
	ns.RegisterCommand("ufdump", function()
		local tf = rawget(_G, "TargetFrame")
		if type(tf) ~= "table" then out("UF dump: no TargetFrame") return end
		local lines = 0
		local function emit(msg)
			if lines < 60 then
				lines = lines + 1
				out(msg)
			end
		end
		local function safeName(o)
			if type(o) ~= "table" or type(o.GetName) ~= "function" then return "nil" end
			local okN, n = pcall(o.GetName, o)
			return okN and tostring(n) or "?"
		end
		local function describe(o)
			local function try(fn, ...)
				if type(fn) ~= "function" then return "?" end
				local ok, v = pcall(fn, ...)
				if not ok then return "err" end
				return tostring(readable(v))
			end
			local hid = nativeChromeHidden[o] ~= nil and " hidden=true" or ""
			return string.format("%s shown=%s a=%s eff=%s w=%s%s",
				try(o.GetObjectType, o), try(o.IsShown, o), try(o.GetAlpha, o),
				try(o.GetEffectiveAlpha, o), try(o.GetWidth, o), hid)
		end
		local function dumpChain(label, obj)
			local cur, depth = obj, 0
			while type(cur) == "table" and depth < 6 do
				emit(string.format("%s[%d] %s %s", label, depth, safeName(cur), describe(cur)))
				local okP, p = pcall(cur.GetParent, cur)
				cur = okP and p or nil
				depth = depth + 1
			end
		end
		local tt = rawget(_G, "GameTooltip")
		if type(tt) == "table" and tt.IsShown and tt:IsShown() and tt.GetOwner then
			local okO, owner = pcall(tt.GetOwner, tt)
			if okO and type(owner) == "table" then dumpChain("ttOwner", owner) end
		end
		local fociFn = rawget(_G, "GetMouseFoci")
		if type(fociFn) == "function" then
			local okF, foci = pcall(fociFn)
			if okF and type(foci) == "table" then
				local wf = rawget(_G, "WorldFrame")
				for _, f in ipairs(foci) do
					if type(f) == "table" and f ~= wf then
						dumpChain("mouse", f)
						break
					end
				end
			end
		end
		local function dumpSubtree(label, frame)
			if type(frame) ~= "table" then emit("UF dump: " .. label .. "=nil") return end
			local fk = {}
			for k, v in pairs(frame) do
				if type(k) == "string" and type(v) == "table" then fk[#fk + 1] = k end
			end
			table.sort(fk)
			emit(string.format("UF dump: %s %s keys=%s", label, describe(frame), table.concat(fk, ",")))
			if type(frame.GetChildren) ~= "function" then return end
			local okC, kids = pcall(function() return { frame:GetChildren() } end)
			if not okC or type(kids) ~= "table" then return end
			emit(string.format("  %s children=%d", label, #kids))
			for i, c in ipairs(kids) do
				local extra = ""
				if type(c.GetChildren) == "function" then
					local okG, gc = pcall(function() return { c:GetChildren() } end)
					if okG and type(gc) == "table" and #gc > 0 then
						local gs = {}
						for j = 1, math.min(3, #gc) do gs[#gs + 1] = describe(gc[j]) end
						extra = string.format(" kids=%d [%s]", #gc, table.concat(gs, "; "))
					end
				end
				emit(string.format("  %s[%d] %s %s%s", label, i, safeName(c), describe(c), extra))
			end
		end
		local content = tf.TargetFrameContent
		dumpSubtree("Container", tf.TargetFrameContainer)
		local main = type(content) == "table" and content.TargetFrameContentMain or nil
		local ctx = type(content) == "table" and content.TargetFrameContentContextual or nil
		if main or ctx then
			dumpSubtree("Main", main)
			dumpSubtree("Contextual", ctx)
		elseif type(content) == "table" and content.GetChildren then
			local ok2, kids2 = pcall(function() return { content:GetChildren() } end)
			if ok2 and type(kids2) == "table" then
				for i, c in ipairs(kids2) do dumpSubtree("Content[" .. i .. "]", c) end
			end
		end
		local gHits = {}
		for k, v in pairs(_G) do
			if type(k) == "string" and k:match("^Target") and (k:find("Buff", 1, true) or k:find("Debuff", 1, true) or k:find("Aura", 1, true)) then
				if type(v) == "table" and type(v.GetObjectType) == "function" then
					gHits[#gHits + 1] = k
				end
			end
		end
		table.sort(gHits)
		for i = 1, math.min(10, #gHits) do
			local k = gHits[i]
			local v = _G[k]
			local pName = type(v.GetParent) == "function" and safeName(select(2, pcall(v.GetParent, v))) or "?"
			emit(string.format("UF dump: _G.%s %s parent=%s", k, describe(v), pName))
		end
	end, "Dump Blizzard TargetFrame structure to locate its aura buttons")
end

UF._frames = frames
UF._nativeHosted = nativeHosted
UF._castEntry = function() return castEntry end
UF._targetCastEntry = function() return targetCastEntry end
UF._focusCastEntry = function() return focusCastEntry end
UF._partyGroup = function() return partyGroup end
UF._refreshAll = refreshAll
UF._updateUnit = updateUnit
UF._updateAuras = updateAuras
UF._updateHealthPrediction = updateHealthPrediction
UF._resetHealCalc = function() healCalc = nil end
