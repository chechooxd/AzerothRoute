-- AzerothRoute custom Raid Frames (raid1..raid40) with SecureGroupHeaderTemplate (GPL-3.0-only).
local _, ns = ...
local Theme, L = ns.Theme, ns.L
local UFS = ns.UnitFrameSkin
local CC = ns.CombatCore
local Tile = ns.UnitFrameTile
local UF = ns.UnitFrames
if not (UFS and Tile and UF) then return end

local RF = {}
ns.RaidFrames = RF

local MAX_GROUPS, GROUP_SIZE = 8, 5
local ROW_GAP, GROUP_GAP = 4, 8
local PREFIX = "unitFrames."
local RANGE_BATCHES = 5
local SAMPLE_CLASSES = { "WARRIOR", "PALADIN", "PRIEST", "MAGE", "ROGUE", "HUNTER", "WARLOCK", "DRUID", "SHAMAN", "PALADIN" }

local holder
local previewHolder
local previewViews = {}
local headers = {}
local tiles = {}
local byUnit = {}
local savedBlizzParents = {}
local pendingRefresh = false
local previewing = false
local rosterTimer = nil
local rangeTicker = nil
local rangeBatchIndex = 0
local dirty = Tile.NewDirtyDispatcher()

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

-- Classic is the game's own UI (Theme.NativeUI): the module stands down, its toggles kept.
local function nativeUI()
	return ns.Theme and ns.Theme.NativeUI and ns.Theme.NativeUI() or false
end

local function isEnabled()
	return not nativeUI() and ns.Get and ns.Get(PREFIX .. "raidEnabled") and true or false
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

local function setBlizzRaidHidden(hide)
	if inCombat() then
		pendingRefresh = true
		return
	end
	for _, gname in ipairs({ "CompactRaidFrameContainer", "CompactRaidFrameManager" }) do
		local f = rawget(_G, gname)
		if type(f) == "table" and f.SetParent then
			if hide then
				if not savedBlizzParents[f] then
					savedBlizzParents[f] = (f.GetParent and f:GetParent()) or UIParent
				end
				local h = getHider()
				-- Park the UI without removing Blizzard's events or update scripts.
				if h and f:GetParent() ~= h then f:SetParent(h) end
			elseif savedBlizzParents[f] then
				f:SetParent(savedBlizzParents[f])
				savedBlizzParents[f] = nil
			end
		end
	end
end

local function posFor()
	local saved = ns.Get and ns.Get(PREFIX .. "pos.raid")
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	local def = UF.DEFAULT_POS and UF.DEFAULT_POS.raid or { "LEFT", "LEFT", 18, 0 }
	return def[1], def[2], def[3], def[4]
end

local function anchorGrid(frame)
	local p, rp, x, y = posFor()
	frame:ClearAllPoints()
	frame:SetPoint(p, UIParent, rp, x, y)
end

local function applyPositions()
	if inCombat() then
		pendingRefresh = true
		return
	end
	if holder then anchorGrid(holder) end
	if previewing then anchorGrid(previewHolder) end
end

local function gridSize(sz)
	return MAX_GROUPS * sz.w + (MAX_GROUPS - 1) * GROUP_GAP, GROUP_SIZE * sz.h + (GROUP_SIZE - 1) * ROW_GAP
end

local function layoutGrid(frame, sz)
	frame:SetSize(gridSize(sz))
	frame:SetScale(activeScale())
	anchorGrid(frame)
end

local function registerTile(tile)
	tiles[#tiles + 1] = tile
	if tile.unit then byUnit[tile.unit] = tile end
end

local function syncUnitMap()
	wipe(byUnit)
	for _, tile in ipairs(tiles) do
		local u = (tile.frame and tile.frame.GetAttribute and tile.frame:GetAttribute("unit")) or tile.unit
		if type(u) == "string" and u ~= "" then
			if tile.unit ~= u then Tile.SetUnit(tile, u) end
			byUnit[u] = tile
		end
	end
end

local function ensureRaidFrames()
	if holder then return holder end
	if inCombat() then
		pendingRefresh = true
		return nil
	end
	holder = CreateFrame("Frame", "AzerothRouteRaidHolder", UIParent)
	holder:Hide()

	local style = activeStyle()
	local sz = UFS.SizeFor("raid", style)
	local _, groupHeight = gridSize(sz)
	layoutGrid(holder, sz)

	for g = 1, MAX_GROUPS do
		local hdr = CreateFrame("Frame", "AzerothRouteRaidGroup" .. g, holder, "SecureGroupHeaderTemplate")
		if hdr.SetAttribute then
			hdr:SetAttribute("template", "SecureUnitButtonTemplate")
			hdr:SetAttribute("showRaid", true)
			hdr:SetAttribute("showParty", false)
			hdr:SetAttribute("showSolo", false)
			hdr:SetAttribute("groupFilter", tostring(g))
			hdr:SetAttribute("point", "TOP")
			hdr:SetAttribute("yOffset", -ROW_GAP)
			hdr:SetAttribute("startingIndex", -(GROUP_SIZE - 1))
			hdr:SetAttribute("initialConfigFunction", [[
				self:SetWidth(96)
				self:SetHeight(42)
				self:SetAttribute("*type1", "target")
				self:SetAttribute("*type2", "togglemenu")
			]])
		end
		hdr:ClearAllPoints()
		hdr:SetPoint("TOPLEFT", holder, "TOPLEFT", (g - 1) * (sz.w + GROUP_GAP), 0)
		hdr:SetSize(sz.w, groupHeight)

		-- Initialize precreated children or create clean fallback tiles when header doesn't auto-spawn children (e.g. headless mocks).
		local spawned = 0
		if hdr.GetChildren then
			local children = { hdr:GetChildren() }
			for idx, child in ipairs(children) do
				if idx <= GROUP_SIZE then
					local unit = (child.GetAttribute and child:GetAttribute("unit")) or ("raid" .. ((g - 1) * GROUP_SIZE + idx))
					local tile = Tile.InitButton(child, unit, { kind = "raid", style = style, auras = true })
					registerTile(tile)
					spawned = spawned + 1
				end
			end
		end
		for idx = spawned + 1, GROUP_SIZE do
			local raidIdx = (g - 1) * GROUP_SIZE + idx
			local unit = "raid" .. raidIdx
			local tile = Tile.Create("AzerothRouteUF_Raid" .. raidIdx, hdr, unit, { kind = "raid", style = style, auras = true })
			tile.frame:ClearAllPoints()
			tile.frame:SetPoint("TOPLEFT", hdr, "TOPLEFT", 0, -((idx - 1) * (sz.h + ROW_GAP)))
			registerTile(tile)
		end

		headers[g] = hdr
	end
	return holder
end

local function layoutRaidFrames()
	if not holder or inCombat() then return end
	local style = activeStyle()
	local sz = UFS.SizeFor("raid", style)
	local _, groupHeight = gridSize(sz)
	layoutGrid(holder, sz)
	for g, hdr in ipairs(headers) do
		hdr:ClearAllPoints()
		hdr:SetPoint("TOPLEFT", holder, "TOPLEFT", (g - 1) * (sz.w + GROUP_GAP), 0)
		hdr:SetSize(sz.w, groupHeight)
	end
	for _, tile in ipairs(tiles) do
		UFS.ApplyStyle(tile.view, style, { mirrored = false })
	end
end

local function runNextRangeBatch()
	if #tiles == 0 then return end
	rangeBatchIndex = (rangeBatchIndex % RANGE_BATCHES) + 1
	for i = rangeBatchIndex, #tiles, RANGE_BATCHES do
		local tile = tiles[i]
		if tile and tile.enabled then Tile.UpdateRange(tile) end
	end
end

local function syncRangeTicker(want)
	if want and not rangeTicker then
		local fn = runNextRangeBatch
		if ns.NewTicker then
			rangeTicker = ns.NewTicker(0.2, fn)
		elseif C_Timer and C_Timer.NewTicker then
			rangeTicker = C_Timer.NewTicker(0.2, fn)
		end
	elseif not want and rangeTicker then
		if rangeTicker.Cancel then rangeTicker:Cancel() end
		rangeTicker = nil
	end
end

local function hidePreview()
	previewing = false
	if previewHolder then previewHolder:Hide() end
end

local function layoutPreview()
	if not previewing or inCombat() then return end
	local style = activeStyle()
	local sz = UFS.SizeFor("raid", style)
	local healthTextMode = UFS.NormalizeHealthText(ns.Get and ns.Get(PREFIX .. "healthText"))
	layoutGrid(previewHolder, sz)
	for i = 1, MAX_GROUPS * GROUP_SIZE do
		local view = previewViews[i]
		if not view then
			local frame = CreateFrame("Frame", nil, previewHolder)
			local backdrop = frame:CreateTexture(nil, "BACKGROUND")
			backdrop:SetAllPoints()
			backdrop:SetColorTexture(0, 0, 0, 1)
			view = UFS.BuildUnitFrame(frame, { kind = "raid", style = style })
			previewViews[i] = view
		else
			UFS.ApplyStyle(view, style)
		end
		local col, row = math.floor((i - 1) / GROUP_SIZE), (i - 1) % GROUP_SIZE
		view.root:ClearAllPoints()
		view.root:SetPoint("TOPLEFT", previewHolder, "TOPLEFT", col * (sz.w + GROUP_GAP), -row * (sz.h + ROW_GAP))
		local cls = SAMPLE_CLASSES[(i - 1) % #SAMPLE_CLASSES + 1]
		UFS.ApplySample(view, {
			style = style,
			healthTextMode = healthTextMode,
			name = "Raid " .. i,
			level = 60,
			hp = 85,
			hpMax = 100,
			hpPct = 85,
			pwPct = 70,
			healthKey = cls,
			powerKey = "mana",
			classToken = cls,
		})
	end
end

local function refreshAll()
	pendingRefresh = false
	local on = isEnabled()
	if not on then hidePreview() end
	setBlizzRaidHidden(on)
	if on and not holder then ensureRaidFrames() end
	if not holder then
		syncRangeTicker(false)
		return
	end
	if inCombat() then
		pendingRefresh = true
		return
	end
	holder:SetShown(on)
	syncUnitMap()
	for _, tile in ipairs(tiles) do
		tile.enabled = on
		if on then
			if RegisterUnitWatch then RegisterUnitWatch(tile.frame) else tile.frame:Show() end
			Tile.UpdateAll(tile)
		else
			if UnregisterUnitWatch then pcall(UnregisterUnitWatch, tile.frame) end
			tile.frame:Hide()
		end
	end
	layoutRaidFrames()
	local inRaid = IsInRaid and IsInRaid() and true or false
	syncRangeTicker(on and inRaid)
end

local moversRegistered = false

function RF.IsPreview()
	return previewing
end

function RF.SetPreview(on)
	if not on then
		hidePreview()
		return true
	end
	if inCombat() or not isEnabled() then return false end
	-- An independent unprotected grid can disappear in combat without
	-- touching the live holder, its unit watches, or its roster updates.
	if not previewHolder then
		previewHolder = CreateFrame("Frame", "AzerothRouteRaidPreview", UIParent)
		previewHolder:SetFrameStrata("HIGH")
		previewHolder:Hide()
	end
	previewing = true
	layoutPreview()
	previewHolder:Show()
	return true
end

local function registerMover()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	ns.Movers.Register({
		key = "uf_raid",
		label = L["Raid frames"],
		frame = function() return previewing and previewHolder or ensureRaidFrames() end,
		size = function()
			local w, h = gridSize(UFS.SizeFor("raid", activeStyle()))
			local scale = activeScale()
			return w * scale, h * scale
		end,
		get = posFor,
		set = function(p, rp, x, y)
			if ns.Set then ns.Set(PREFIX .. "pos.raid", { p, rp, x, y }) end
			applyPositions()
		end,
		reset = function()
			if ns.Set then ns.Set(PREFIX .. "pos.raid", nil) end
			applyPositions()
		end,
		enabled = isEnabled,
		keys = { PREFIX .. "pos.raid" },
		settings = "unitFrames.raidEnabled",
	})
end

local function onEvent(event, unit)
	if event == "PLAYER_ENTERING_WORLD" then
		registerMover()
		refreshAll()
		return
	elseif event == "PLAYER_REGEN_DISABLED" then
		hidePreview()
		return
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingRefresh then refreshAll() end
		return
	elseif event == "GROUP_ROSTER_UPDATE" then
		if not isEnabled() then return end
		if rosterTimer and rosterTimer.Cancel then rosterTimer:Cancel() end
		local fn = function()
			rosterTimer = nil
			refreshAll()
		end
		if ns.NewTimer then
			rosterTimer = ns.NewTimer(0.15, fn)
		elseif C_Timer and C_Timer.NewTimer then
			rosterTimer = C_Timer.NewTimer(0.15, fn)
		else
			fn()
		end
		return
	elseif event == "PLAYER_ROLES_ASSIGNED" or event == "READY_CHECK" or event == "READY_CHECK_CONFIRM" then
		for _, tile in ipairs(tiles) do
			if tile.enabled then dirty:Mark(tile, Tile.DIRTY.INDICATORS) end
		end
		return
	end
	local tile = type(unit) == "string" and byUnit[unit] or nil
	if not (tile and tile.enabled) then return end
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		dirty:Mark(tile, Tile.DIRTY.HEALTH)
	elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
		dirty:Mark(tile, Tile.DIRTY.POWER)
	elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_LEVEL" or event == "UNIT_CONNECTION" then
		dirty:Mark(tile, Tile.DIRTY.IDENTITY)
		dirty:Mark(tile, Tile.DIRTY.HEALTH)
	elseif event == "UNIT_AURA" then
		dirty:Mark(tile, Tile.DIRTY.AURAS)
	elseif event == "UNIT_THREAT_SITUATION_UPDATE" or event == "RAID_TARGET_UPDATE" or event == "INCOMING_RESURRECT_CHANGED" then
		dirty:Mark(tile, Tile.DIRTY.INDICATORS)
	elseif event == "UNIT_IN_RANGE_UPDATE" then
		dirty:Mark(tile, Tile.DIRTY.RANGE)
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE",
		"PLAYER_ROLES_ASSIGNED", "READY_CHECK", "READY_CHECK_CONFIRM",
		"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER",
		"UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CONNECTION", "UNIT_AURA",
		"UNIT_THREAT_SITUATION_UPDATE", "RAID_TARGET_UPDATE", "INCOMING_RESURRECT_CHANGED", "UNIT_IN_RANGE_UPDATE",
	}) do
		ns.RegisterEvent(ev, onEvent)
	end
end

if Theme and Theme.OnChanged then
	Theme.OnChanged(function()
		layoutRaidFrames()
		layoutPreview()
	end)
end
if ns.On then
	ns.On("NATIVE_UI_CHANGED", refreshAll)
	ns.On("SETTING_CHANGED", function(path)
		if path == PREFIX .. "pos.raid" then
			applyPositions()
		elseif type(path) == "string" and (path == "" or path == "unitFrames" or path:match("^unitFrames%.")) then
			refreshAll()
			layoutPreview()
		end
	end)
	ns.On("MOVERS_UNLOCKED", function() RF.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() RF.SetPreview(false) end)
end
registerMover()

RF._headers = function() return headers end
RF._tiles = function() return tiles end
RF._runNextRangeBatch = runNextRangeBatch
RF._refreshAll = refreshAll
