-- AzerothRoute custom unit frames & player cast bar (GPL-3.0-only).
-- Opt-in replacements for Blizzard's player, target, pet, target-of-target,
-- focus, party frames, and player cast bar, built for WoW: Forever (16001)
-- combat lockdown and secret-value rules.
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local UFS = ns.UnitFrameSkin
if not UFS then return end

local readable = Compat and Compat.Readable or function(v) return v end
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
	targettarget = { "CENTER", "CENTER", 230, -218 },
	focus = { "CENTER", "CENTER", -230, -68 },
	party = { "LEFT", "LEFT", 24, 90 },
	castbar = { "CENTER", "CENTER", 0, -235 },
}

local defaultPos = {}
for k in pairs(UF.DEFAULT_POS) do defaultPos[k] = false end

ns.RegisterDefaults("unitFrames", {
	mainEnabled = false,
	partyEnabled = false,
	castBarEnabled = false,
	petEnabled = true,
	targetOfTargetEnabled = true,
	focusEnabled = true,
	style = "forever",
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
local partyGroup -- container for party1..party4
local castEntry -- player cast bar entry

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
	if not UnitLevel then return "" end
	local lvl = readable(UnitLevel(unit))
	if type(lvl) ~= "number" then return "" end
	if lvl < 0 then return "??" end
	if lvl == 0 then return "" end
	return tostring(lvl)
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

local function updateUnit(entry)
	if not (entry and entry.enabled and entry.view) then return end
	local unit, view = entry.unit, entry.view
	if UnitExists and readable(UnitExists(unit)) == false then return end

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

	if status then
		view.StatusText:SetText(status)
		view.StatusText:Show()
		view.HealthText:Hide()
	else
		view.StatusText:Hide()
		view.HealthText:Show()
		local rHp, rMax = readable(hp), readable(hpMax)
		if type(rHp) == "number" and type(rMax) == "number" and rMax > 0 then
			view.HealthText:SetText(floor(rHp / rMax * 100 + 0.5) .. "%")
		elseif UnitHealthPercent then
			local curve = CurveConstants and CurveConstants.ScaleTo100 or nil
			local ok = curve and pcall(view.HealthText.SetFormattedText, view.HealthText, "%.0f%%", UnitHealthPercent(unit, true, curve))
				or pcall(view.HealthText.SetFormattedText, view.HealthText, "%.0f%%", UnitHealthPercent(unit, true))
			if not ok then view.HealthText:SetText("") end
		else
			view.HealthText:SetText("")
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

-- Player Cast Bar
local function stopCast(cbEntry)
	if not cbEntry then return end
	cbEntry.active = false
	cbEntry.channel = false
	cbEntry.frame:Hide()
end

local function startOrUpdateCast(cbEntry, isChannel)
	if not (cbEntry and cbEntry.enabled) then return end
	local fn = isChannel and UnitChannelInfo or UnitCastingInfo
	if not fn then return stopCast(cbEntry) end
	local name, _, texture, startTime, endTime = fn("player")
	name = readable(name)
	startTime, endTime = readable(startTime), readable(endTime)
	if type(name) ~= "string" or name == "" or type(startTime) ~= "number" or type(endTime) ~= "number" or endTime <= startTime then
		return stopCast(cbEntry)
	end
	cbEntry.active = true
	cbEntry.channel = isChannel and true or false
	cbEntry.startSec = startTime / 1000
	cbEntry.endSec = endTime / 1000
	local cb = cbEntry.view
	cb.kind = cbEntry.channel and "channel" or "cast"
	cb.SpellText:SetText(name)
	if texture and cb.Icon.SetTexture then cb.Icon:SetTexture(texture) end
	UFS.PaintCastTheme(cb)
	cbEntry.frame:Show()
end

local function ensureCastBar()
	if castEntry then return castEntry end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	local f = CreateFrame("Frame", "AzerothRouteUF_PlayerCastBar", UIParent)
	f:Hide()
	local view = UFS.BuildCastBar(f)
	castEntry = { frame = f, view = view, enabled = false, active = false, startSec = 0, endSec = 0 }
	f:SetScript("OnUpdate", function()
		if not (castEntry.enabled and castEntry.active) then return end
		local now = GetTime and GetTime() or 0
		local dur = max(0.01, castEntry.endSec - castEntry.startSec)
		local rem = castEntry.endSec - now
		if rem <= 0 then return stopCast(castEntry) end
		local val = castEntry.channel and rem or (now - castEntry.startSec)
		castEntry.view.Bar:SetMinMaxValues(0, dur)
		castEntry.view.Bar:SetValue(max(0, min(dur, val)))
		castEntry.view.TimeText:SetText(string.format("%.1f", rem))
	end)
	return castEntry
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
end

local function refreshAll()
	pendingRefresh = false
	local mainOn = isEnabled("mainEnabled")
	local partyOn = isEnabled("partyEnabled")
	local castOn = isEnabled("castBarEnabled")

	-- Blizzard frame hiding/restoration (skipped in combat).
	setBlizzHidden("PlayerFrame", mainOn)
	setBlizzHidden("TargetFrame", mainOn)
	setBlizzHidden("PetFrame", mainOn and isEnabled("petEnabled"))
	setBlizzHidden("TargetFrameToT", mainOn and isEnabled("targetOfTargetEnabled"))
	setBlizzHidden("FocusFrame", mainOn and isEnabled("focusEnabled"))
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

	refreshLayoutAndVisuals()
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
	"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
	"GROUP_ROSTER_UPDATE", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER",
	"UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_PORTRAIT_UPDATE", "UNIT_CONNECTION",
	"UNIT_FLAGS", "UNIT_FACTION", "UNIT_PET", "UNIT_TARGET", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP",
}) do
	events:RegisterEvent(event)
end

local moversRegistered = false
local function registerMovers()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	local function regMover(id, moverKey, labelKey, kind, ensureFn, enabledFn, sizeFn)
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
				if obj and obj.frame then applyPos(obj.frame, id) end
			end,
			reset = function()
				if ns.Set then ns.Set(PREFIX .. "pos." .. id, nil) end
				local obj = ensureFn()
				if obj and obj.frame then applyPos(obj.frame, id) end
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
		function() return isEnabled("mainEnabled") end)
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
		function() return isEnabled("mainEnabled") and isEnabled("focusEnabled") end)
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
end

events:SetScript("OnEvent", function(_, event, unit)
	unit = readable(unit)
	if event == "PLAYER_REGEN_ENABLED" then
		if pendingRefresh then refreshAll() end
		return
	elseif event == "PLAYER_ENTERING_WORLD" or event == "GROUP_ROSTER_UPDATE" then
		registerMovers()
		scheduleRefresh()
		return
	elseif event == "PLAYER_TARGET_CHANGED" then
		updateUnit(frames.target)
		updateUnit(frames.targettarget)
		return
	elseif event == "PLAYER_FOCUS_CHANGED" then
		updateUnit(frames.focus)
		return
	elseif event == "UNIT_PET" and unit == "player" then
		updateUnit(frames.pet)
		return
	elseif event == "UNIT_TARGET" and unit == "target" then
		updateUnit(frames.targettarget)
		return
	elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
		updateUnit(frames.player)
		return
	elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
		if unit == "player" then startOrUpdateCast(castEntry, false) end
		return
	elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
		if unit == "player" then startOrUpdateCast(castEntry, true) end
		return
	elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_FAILED"
		or event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		if unit == "player" then stopCast(castEntry) end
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

UF._frames = frames
UF._castEntry = function() return castEntry end
UF._partyGroup = function() return partyGroup end
UF._refreshAll = refreshAll
UF._updateUnit = updateUnit
