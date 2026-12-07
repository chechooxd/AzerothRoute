-- AzerothRoute custom Boss Frames (boss1..boss5) on shared UnitFrameTile (GPL-3.0-only).
local _, ns = ...
local Theme, L = ns.Theme, ns.L
local UFS = ns.UnitFrameSkin
local CC = ns.CombatCore
local Tile = ns.UnitFrameTile
local UF = ns.UnitFrames
if not (UFS and Tile and UF) then return end

local BF = {}
ns.BossFrames = BF

local MAX_BOSSES = 5
local PREFIX = "unitFrames."
local BOSS_GAP = 14

local holder
local tiles = {}
local byUnit = {}
local castBars = {}
local savedBlizzParents = {}
local pendingRefresh = false
local dirty = Tile.NewDirtyDispatcher()

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

-- Classic is the game's own UI (Theme.NativeUI): the module stands down, its toggles kept.
local function nativeUI()
	return ns.Theme and ns.Theme.NativeUI and ns.Theme.NativeUI() or false
end

local function isEnabled()
	return not nativeUI() and ns.Get and ns.Get(PREFIX .. "bossEnabled") and true or false
end

local function activeStyle()
	return UFS.NormalizeStyle(ns.Get and ns.Get(PREFIX .. "style"))
end

local function activeScale()
	local s = tonumber(ns.Get and ns.Get(PREFIX .. "scale")) or 1
	return math.max(0.5, math.min(2, s))
end

local function getHider()
	local h = rawget(_G, "AzerothRouteUnitFrameHider")
	if not h and CreateFrame then
		h = CreateFrame("Frame", "AzerothRouteUnitFrameHider", UIParent)
		if h.Hide then h:Hide() end
	end
	return h
end

local function setBlizzBossHidden(hide)
	if inCombat() then
		pendingRefresh = true
		return
	end
	local names = { "BossTargetFrameContainer" }
	for i = 1, MAX_BOSSES do names[#names + 1] = "Boss" .. i .. "TargetFrame" end
	for _, gname in ipairs(names) do
		local f = rawget(_G, gname)
		if type(f) == "table" and f.SetParent then
			if hide then
				if not savedBlizzParents[f] then
					savedBlizzParents[f] = (f.GetParent and f:GetParent()) or UIParent
				end
				local h = getHider()
				-- Keep native visibility and event registrations so unparking restores the encounter UI.
				if h and f:GetParent() ~= h then f:SetParent(h) end
			elseif savedBlizzParents[f] then
				f:SetParent(savedBlizzParents[f])
				savedBlizzParents[f] = nil
			end
		end
	end
end

local function posFor()
	local saved = ns.Get and ns.Get(PREFIX .. "pos.boss")
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	local def = UF.DEFAULT_POS and UF.DEFAULT_POS.boss or { "RIGHT", "RIGHT", -36, 40 }
	return def[1], def[2], def[3], def[4]
end

local function applyHolderPos()
	if not holder or inCombat() then return end
	local p, rp, x, y = posFor()
	holder:ClearAllPoints()
	holder:SetPoint(p, UIParent, rp, x, y)
end

local function stopBossCast(cbEntry)
	if not cbEntry then return end
	cbEntry.active = false
	cbEntry.channel = false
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

local function startBossCast(cbEntry, isChannel)
	if not (cbEntry and cbEntry.enabled) then return end
	local fn = isChannel and UnitChannelInfo or UnitCastingInfo
	if not fn then return stopBossCast(cbEntry) end
	local name, text, texture, startTime, endTime, _, _, notInterruptible = fn(cbEntry.unit)
	if name == nil then return stopBossCast(cbEntry) end
	local cb = cbEntry.view
	cbEntry.active = true
	cbEntry.channel = isChannel and true or false
	cb.kind = cbEntry.channel and "channel" or "cast"
	if CC and CC.IsSecret and CC.IsSecret(notInterruptible) then
		cb.notInterruptible = false
		cb.notInterruptibleSecret = notInterruptible
	else
		cb.notInterruptible = (notInterruptible == true)
		cb.notInterruptibleSecret = nil
	end
	cb.kickReady = UF.IsKickReady and UF.IsKickReady() and (cb.notInterruptible ~= true) or false
	if cb.SpellText then pcall(cb.SpellText.SetText, cb.SpellText, text or name) end
	if texture ~= nil and cb.Icon then pcall(cb.Icon.SetTexture, cb.Icon, texture) end

	if CC and CC.UnbindDurationText and cbEntry.durationBinding then
		CC.UnbindDurationText(cbEntry.durationBinding)
		cbEntry.durationBinding = nil
	end
	local durFn = isChannel and rawget(_G, "UnitChannelDuration") or rawget(_G, "UnitCastingDuration")
	local okD, durObj = false, nil
	if durFn then okD, durObj = pcall(durFn, cbEntry.unit) end
	if okD and durObj ~= nil and CC and CC.SetTimerDuration then
		CC.SetTimerDuration(cb.Bar, durObj, isChannel, false)
		local bound = CC.BindDurationText and CC.BindDurationText(cb.TimeText, durObj, { interval = 0.05, decimals = 1 }) or nil
		if bound then cbEntry.durationBinding = bound end
	elseif type(startTime) == "number" and type(endTime) == "number" and endTime > startTime then
		cb.Bar:SetMinMaxValues(0, (endTime - startTime) / 1000)
		cb.Bar:SetValue(0)
	end
	UFS.PaintCastTheme(cb)
	cbEntry.frame:Show()
end

local function ensureBossFrames()
	if holder then return holder end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	holder = CreateFrame("Frame", "AzerothRouteBossHolder", UIParent)
	holder:Hide()

	local style = activeStyle()
	local sz = UFS.SizeFor("boss", style)
	for i = 1, MAX_BOSSES do
		local unit = "boss" .. i
		local tile = Tile.Create("AzerothRouteUF_Boss" .. i, holder, unit, {
			kind = "boss",
			mirrored = true,
			style = style,
			auras = true,
			dispelHighlight = false,
		})
		tile._dirtyFlush = function() dirty:FlushNow() end
		local cbFrame = CreateFrame("Frame", "AzerothRouteUF_BossCast" .. i, tile.frame)
		cbFrame:Hide()
		cbFrame:SetPoint("TOPLEFT", tile.view.BarBox, "BOTTOMLEFT", 0, -4)
		local cbView = UFS.BuildCastBar(cbFrame, { width = sz.w, height = 16 })
		castBars[unit] = { unit = unit, frame = cbFrame, view = cbView, enabled = false, active = false }
		tiles[i] = tile
		byUnit[unit] = tile
	end
	return holder
end

local function layoutBossFrames()
	if not holder or inCombat() then return end
	local style = activeStyle()
	local sz = UFS.SizeFor("boss", style)
	local step = sz.h + 22 + BOSS_GAP
	holder:SetSize(sz.w, step * MAX_BOSSES)
	holder:SetScale(activeScale())
	applyHolderPos()
	for i, tile in ipairs(tiles) do
		UFS.ApplyStyle(tile.view, style, { mirrored = true })
		tile.frame:ClearAllPoints()
		tile.frame:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -((i - 1) * step))
		local cbEntry = castBars[tile.unit]
		if cbEntry then
			cbEntry.frame:SetWidth(sz.w)
			UFS.PaintCastTheme(cbEntry.view)
		end
	end
end

local function refreshAll()
	pendingRefresh = false
	local on = isEnabled()
	setBlizzBossHidden(on)
	if on and not holder then ensureBossFrames() end
	if not holder then return end
	if inCombat() then
		pendingRefresh = true
		return
	end
	holder:SetShown(on)
	for _, tile in ipairs(tiles) do
		tile.enabled = on
		if on then
			if RegisterUnitWatch then RegisterUnitWatch(tile.frame) else tile.frame:Show() end
			Tile.UpdateAll(tile)
		else
			if UnregisterUnitWatch then pcall(UnregisterUnitWatch, tile.frame) end
			tile.frame:Hide()
		end
		local cbEntry = castBars[tile.unit]
		if cbEntry then
			cbEntry.enabled = on
			if not on then stopBossCast(cbEntry) end
		end
	end
	layoutBossFrames()
end

local moversRegistered = false
local previewing = false

function BF.IsPreview()
	return previewing
end

function BF.SetPreview(on)
	if inCombat() then return false end
	if not on then
		previewing = false
		refreshAll()
		return true
	end
	if not isEnabled() then return false end
	previewing = true
	ensureBossFrames()
	if not holder then return false end
	holder:Show()
	local style = activeStyle()
	local healthTextMode = UFS.NormalizeHealthText(ns.Get and ns.Get(PREFIX .. "healthText"))
	layoutBossFrames()
	for i, tile in ipairs(tiles) do
		if UnregisterUnitWatch then pcall(UnregisterUnitWatch, tile.frame) end
		tile.frame:Show()
		UFS.ApplySample(tile.view, {
			style = style,
			healthTextMode = healthTextMode,
			name = "Boss " .. i,
			level = "??",
			hp = 75,
			hpMax = 100,
			hpPct = 75,
			pwPct = 55,
			powerText = "550",
			healthKey = "hostile",
			powerKey = "mana",
		})
		local cbEntry = castBars[tile.unit]
		if cbEntry then
			if i == 1 then
				cbEntry.frame:Show()
				UFS.ApplyCastSample(cbEntry.view, {
					kind = "cast",
					pct = 55,
					label = L["Sample Cast"],
					timeText = "1.2",
					icon = "Interface\\Icons\\Spell_Fire_FireBolt02",
				})
			else
				cbEntry.frame:Hide()
			end
		end
	end
	return true
end

local function registerMover()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	ns.Movers.Register({
		key = "uf_boss",
		label = L["Boss frames"],
		frame = function() return ensureBossFrames() end,
		size = function()
			local sz = UFS.SizeFor("boss", activeStyle())
			return sz.w, (sz.h + 36) * MAX_BOSSES
		end,
		get = posFor,
		set = function(p, rp, x, y)
			if ns.Set then ns.Set(PREFIX .. "pos.boss", { p, rp, x, y }) end
			applyHolderPos()
		end,
		reset = function()
			if ns.Set then ns.Set(PREFIX .. "pos.boss", nil) end
			applyHolderPos()
		end,
		enabled = isEnabled,
		keys = { PREFIX .. "pos.boss" },
		settings = "unitFrames.bossEnabled",
	})
end

local function onEvent(event, unit)
	if event == "PLAYER_ENTERING_WORLD" then
		registerMover()
		refreshAll()
		return
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingRefresh then refreshAll() end
		return
	elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
		for _, tile in ipairs(tiles) do
			if tile.enabled then dirty:Mark(tile, Tile.DIRTY.FULL) end
		end
		return
	end
	local tile = type(unit) == "string" and byUnit[unit] or nil
	if not (tile and tile.enabled) then return end
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		dirty:Mark(tile, Tile.DIRTY.HEALTH)
	elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
		dirty:Mark(tile, Tile.DIRTY.POWER)
	elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_LEVEL" then
		dirty:Mark(tile, Tile.DIRTY.IDENTITY)
	elseif event == "UNIT_AURA" then
		dirty:Mark(tile, Tile.DIRTY.AURAS)
	elseif event == "UNIT_THREAT_SITUATION_UPDATE" or event == "UNIT_THREAT_LIST_UPDATE" or event == "RAID_TARGET_UPDATE" then
		dirty:Mark(tile, Tile.DIRTY.INDICATORS)
	elseif event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
		startBossCast(castBars[unit], false)
	elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
		startBossCast(castBars[unit], true)
	elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_FAILED"
		or event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		stopBossCast(castBars[unit])
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "INSTANCE_ENCOUNTER_ENGAGE_UNIT",
		"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER",
		"UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_AURA", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE",
		"RAID_TARGET_UPDATE", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED",
		"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
		"UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_STOP",
	}) do
		ns.RegisterEvent(ev, onEvent)
	end
end

if Theme and Theme.OnChanged then Theme.OnChanged(layoutBossFrames) end
if ns.On then
	ns.On("NATIVE_UI_CHANGED", refreshAll)
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "unitFrames" or path:match("^unitFrames%.")) then
			refreshAll()
		end
	end)
	ns.On("MOVERS_UNLOCKED", function() BF.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() BF.SetPreview(false) end)
end
registerMover()

BF._tiles = function() return tiles end
BF._refreshAll = refreshAll
