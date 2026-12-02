-- AzerothRoute opt-in Cooldown Tracker: 9-class curated presets + custom Spell IDs,
-- DurationObject cooldown/charge swipes, and secret-safe range/usability tinting (GPL-3.0-only).
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local CC = ns.CombatCore

local CT = {}
ns.CooldownTracker = CT

local PREFIX = "combat."
local floor, max, min = math.floor, math.max, math.min
local readable = (CC and CC.Readable) or (Compat and Compat.Readable) or function(v) return v end

CT.CLASS_PRESETS = {
	WARRIOR = { 1719, 871, 20230, 12292, 6552 },
	PALADIN = { 642, 633, 853, 31884, 1022 },
	HUNTER = { 3045, 5384, 19574, 19577, 19263 },
	ROGUE = { 1856, 5277, 2983, 2094, 13877, 13750 },
	PRIEST = { 8122, 586, 10060, 14751, 15487 },
	SHAMAN = { 16188, 16166, 8177, 8143, 8042 },
	MAGE = { 11958, 1953, 2139, 12042, 12043, 12472 },
	WARLOCK = { 6789, 5484, 18288, 18708, 17877 },
	DRUID = { 22812, 29166, 22842, 17116, 5211 },
}

local rootFrame
local buttons = {}
local pendingRefresh = false

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function isEnabled()
	return ns.Get and ns.Get(PREFIX .. "cooldownsEnabled") and true or false
end

local function getSetting(k, def)
	local v = ns.Get and ns.Get(PREFIX .. k)
	if v == nil then return def end
	return v
end

local function playerClass()
	if UnitClass then
		local _, cls = UnitClass("player")
		cls = readable(cls)
		if type(cls) == "string" and CT.CLASS_PRESETS[cls] then return cls end
	end
	return "WARRIOR"
end

function CT.GetClassPreset(classFile)
	return CT.CLASS_PRESETS[classFile or playerClass()] or CT.CLASS_PRESETS.WARRIOR
end

local function mergedSpellList()
	local out, seen = {}, {}
	for _, id in ipairs(CT.GetClassPreset()) do
		if not seen[id] then
			seen[id] = true
			out[#out + 1] = id
		end
	end
	local custom = getSetting("customCooldowns", {})
	if type(custom) == "table" then
		for _, id in ipairs(custom) do
			id = tonumber(id)
			if id and not seen[id] then
				seen[id] = true
				out[#out + 1] = id
			end
		end
	end
	return out
end

local function posFor()
	local saved = ns.Get and ns.Get(PREFIX .. "pos.cooldowns")
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	local def = ns.CombatAlerts and ns.CombatAlerts.DEFAULT_POS and ns.CombatAlerts.DEFAULT_POS.cooldowns
		or { "CENTER", "CENTER", 0, -135 }
	return def[1], def[2], def[3], def[4]
end

local function applyPos()
	if not rootFrame or inCombat() then return end
	local p, rp, x, y = posFor()
	rootFrame:ClearAllPoints()
	rootFrame:SetPoint(p, UIParent, rp, x, y)
end

local function iconSize()
	return max(20, min(64, floor(tonumber(getSetting("cooldownIconSize", 34)) or 34)))
end

local function spellTexture(spellID)
	local cs = rawget(_G, "C_Spell")
	if cs and type(cs.GetSpellTexture) == "function" then
		local ok, tex = pcall(cs.GetSpellTexture, spellID)
		if ok and tex ~= nil then return tex end
	end
	return 134400
end

local function ensureFrame()
	if rootFrame then return rootFrame end
	local sz = iconSize()
	rootFrame = CreateFrame("Frame", "AzerothRouteCooldowns", UIParent)
	rootFrame:SetSize(sz * 6 + 20, sz + 6)
	rootFrame:Hide()
	return rootFrame
end

local function updateButton(btn)
	local id = btn and btn._spellID
	if not id then return end
	local cs = rawget(_G, "C_Spell")

	-- Cooldown / Charge swipe via DurationObject
	local durObj = nil
	if cs then
		if type(cs.GetSpellChargeDuration) == "function" then
			local ok, d = pcall(cs.GetSpellChargeDuration, id)
			if ok and d ~= nil then durObj = d end
		end
		if durObj == nil and type(cs.GetSpellCooldownDuration) == "function" then
			local ok, d = pcall(cs.GetSpellCooldownDuration, id)
			if ok and d ~= nil then durObj = d end
		end
	end
	if durObj ~= nil and btn._arCooldown and type(btn._arCooldown.SetCooldownFromDurationObject) == "function" then
		pcall(btn._arCooldown.SetCooldownFromDurationObject, btn._arCooldown, durObj, true)
	elseif cs and type(cs.GetSpellCooldown) == "function" and btn._arCooldown and btn._arCooldown.SetCooldown then
		local ok, info = pcall(cs.GetSpellCooldown, id)
		if ok and type(info) == "table" then
			local st, dur = readable(info.startTime), readable(info.duration)
			if type(st) == "number" and type(dur) == "number" and dur > 0 then
				btn._arCooldown:SetCooldown(st, dur)
			elseif btn._arCooldown.Clear then
				btn._arCooldown:Clear()
			end
		end
	end

	-- Charge / display count
	local countText = ""
	if cs and type(cs.GetSpellDisplayCount) == "function" then
		local ok, disp = pcall(cs.GetSpellDisplayCount, id)
		if ok and disp ~= nil then countText = disp end
	end
	if btn._arCount then
		pcall(btn._arCount.SetText, btn._arCount, countText)
		btn._arCount:SetShown(countText ~= "")
	end

	-- Range & usability tint (secret-safe)
	local targetAtk = UnitExists and readable(UnitExists("target")) ~= false
		and UnitCanAttack and readable(UnitCanAttack("player", "target")) == true
	if targetAtk and cs and type(cs.IsSpellInRange) == "function" then
		local ok, inRange = pcall(cs.IsSpellInRange, id, "target")
		if ok and inRange ~= nil then
			if CC and CC.SetVertexColorFromBool then
				CC.SetVertexColorFromBool(btn._arIcon, inRange, { 1, 1, 1, 1 }, { 0.90, 0.25, 0.25, 1 })
			elseif not (CC and CC.IsSecret and CC.IsSecret(inRange)) then
				local r, g, b = inRange and 1 or 0.90, inRange and 1 or 0.25, inRange and 1 or 0.25
				btn._arIcon:SetVertexColor(r, g, b, 1)
			end
			return
		end
	end
	if cs and type(cs.IsSpellUsable) == "function" then
		local ok, usable, noMana = pcall(cs.IsSpellUsable, id)
		if ok then
			local rNoMana = readable(noMana)
			local rUsable = readable(usable)
			if rNoMana == true then
				btn._arIcon:SetVertexColor(0.45, 0.55, 1.0, 1)
			elseif rUsable == false then
				btn._arIcon:SetVertexColor(0.55, 0.55, 0.58, 1)
			else
				btn._arIcon:SetVertexColor(1, 1, 1, 1)
			end
			return
		end
	end
	btn._arIcon:SetVertexColor(1, 1, 1, 1)
end

local function updateAllButtons()
	if not isEnabled() then return end
	for _, btn in ipairs(buttons) do
		if btn:IsShown() then updateButton(btn) end
	end
end

local function refreshAll()
	pendingRefresh = false
	local on = isEnabled()
	if on and not rootFrame then ensureFrame() end
	if not rootFrame then return end

	local list = mergedSpellList()
	local sz = iconSize()
	local gap = 4
	local scale = max(0.5, min(2, tonumber(ns.Get and ns.Get("unitFrames.scale")) or 1))

	if not inCombat() then
		rootFrame:SetSize(max(sz, #list * sz + max(0, #list - 1) * gap), sz + 4)
		rootFrame:SetScale(scale)
		applyPos()
	end
	rootFrame:SetShown(on)

	if not on then
		for _, btn in ipairs(buttons) do btn:Hide() end
		return
	end

	for i, id in ipairs(list) do
		local btn = buttons[i]
		if not btn then
			btn = CreateFrame("Button", nil, rootFrame)
			local bg = btn:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(0.05, 0.05, 0.06, 0.94)
			local icon = btn:CreateTexture(nil, "ARTWORK")
			icon:SetPoint("TOPLEFT", 1, -1)
			icon:SetPoint("BOTTOMRIGHT", -1, 1)
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
			cd:SetAllPoints(icon)
			cd:SetReverse(true)
			cd:SetDrawEdge(false)
			cd:SetDrawBling(false)
			local count = btn:CreateFontString(nil, "OVERLAY")
			count:SetPoint("BOTTOMRIGHT", -1, 1)
			count:SetJustifyH("RIGHT")
			btn._arBg = bg
			btn._arIcon = icon
			btn._arCooldown = cd
			btn._arCount = count
			buttons[i] = btn
		end
		btn:SetSize(sz, sz)
		local totalW = #list * sz + (#list - 1) * gap
		btn:ClearAllPoints()
		btn:SetPoint("LEFT", rootFrame, "CENTER", -totalW / 2 + (i - 1) * (sz + gap), 0)
		btn._spellID = id
		btn._arIcon:SetTexture(spellTexture(id))
		local ar, ag, ab = 0.85, 0.72, 0.35
		if CC and CC.Accent then ar, ag, ab = CC.Accent() end
		if CC and CC.Border then CC.Border(btn, ar, ag, ab, 0.85, 1) end
		if CC and CC.ApplyFont then CC.ApplyFont(btn._arCount, "number", max(0.75, sz / 32), "OUTLINE") end
		btn:Show()
		updateButton(btn)
	end
	for i = #list + 1, #buttons do
		buttons[i]._spellID = nil
		buttons[i]:Hide()
	end
end

function CT.AddCustomCooldown(spellID)
	local id = tonumber(spellID)
	if not id then return false end
	id = floor(id)
	local list = {}
	local cur = getSetting("customCooldowns", {})
	if type(cur) == "table" then
		for _, v in ipairs(cur) do
			if tonumber(v) ~= id then list[#list + 1] = v end
		end
	end
	list[#list + 1] = id
	if ns.Set then ns.Set(PREFIX .. "customCooldowns", list) end
	refreshAll()
	return true
end

function CT.RemoveCustomCooldown(spellID)
	local id = tonumber(spellID)
	if not id then return false end
	id = floor(id)
	local list = {}
	local cur = getSetting("customCooldowns", {})
	if type(cur) == "table" then
		for _, v in ipairs(cur) do
			if tonumber(v) ~= id then list[#list + 1] = v end
		end
	end
	if ns.Set then ns.Set(PREFIX .. "customCooldowns", list) end
	refreshAll()
	return true
end

local moversRegistered = false
local previewing = false

function CT.IsPreview()
	return previewing
end

function CT.SetPreview(on)
	if inCombat() then return false end
	if not on then
		previewing = false
		refreshAll()
		return true
	end
	if not isEnabled() then return false end
	previewing = true
	ensureFrame()
	if not rootFrame then return false end
	local sz = iconSize()
	local gap = 4
	local scale = max(0.5, min(2, tonumber(ns.Get and ns.Get("unitFrames.scale")) or 1))
	local samples = {
		"Interface\\Icons\\Spell_Holy_AvengingWrath",
		"Interface\\Icons\\Spell_Holy_SealOfMight",
		"Interface\\Icons\\Spell_Holy_LayOnHands",
	}
	rootFrame:SetSize(#samples * sz + (#samples - 1) * gap, sz + 4)
	rootFrame:SetScale(scale)
	applyPos()
	rootFrame:Show()
	for i, tex in ipairs(samples) do
		local btn = buttons[i]
		if not btn then
			btn = CreateFrame("Button", nil, rootFrame)
			local bg = btn:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(0.05, 0.05, 0.06, 0.94)
			local icon = btn:CreateTexture(nil, "ARTWORK")
			icon:SetPoint("TOPLEFT", 1, -1)
			icon:SetPoint("BOTTOMRIGHT", -1, 1)
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
			cd:SetAllPoints(icon)
			cd:SetReverse(true)
			local count = btn:CreateFontString(nil, "OVERLAY")
			count:SetPoint("BOTTOMRIGHT", -1, 1)
			count:SetJustifyH("RIGHT")
			btn._arBg = bg
			btn._arIcon = icon
			btn._arCooldown = cd
			btn._arCount = count
			buttons[i] = btn
		end
		btn:SetSize(sz, sz)
		local totalW = #samples * sz + (#samples - 1) * gap
		btn:ClearAllPoints()
		btn:SetPoint("LEFT", rootFrame, "CENTER", -totalW / 2 + (i - 1) * (sz + gap), 0)
		btn._arIcon:SetTexture(tex)
		btn._arIcon:SetVertexColor(1, 1, 1, 1)
		local ar, ag, ab = 0.85, 0.72, 0.35
		if CC and CC.Accent then ar, ag, ab = CC.Accent() end
		if CC and CC.Border then CC.Border(btn, ar, ag, ab, 0.85, 1) end
		if CC and CC.ApplyFont then CC.ApplyFont(btn._arCount, "number", max(0.75, sz / 32), "OUTLINE") end
		if btn._arCount then btn._arCount:Hide() end
		btn:Show()
	end
	return true
end

local function registerMover()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	ns.Movers.Register({
		key = "combat_cooldowns",
		label = L["Cooldown tracker"],
		frame = ensureFrame,
		size = function()
			if rootFrame and rootFrame.GetSize then return rootFrame:GetSize() end
			return 220, 38
		end,
		get = posFor,
		set = function(p, rp, x, y)
			if ns.Set then ns.Set(PREFIX .. "pos.cooldowns", { p, rp, x, y }) end
			applyPos()
		end,
		reset = function()
			if ns.Set then ns.Set(PREFIX .. "pos.cooldowns", nil) end
			applyPos()
		end,
		enabled = isEnabled,
		keys = { PREFIX .. "pos.cooldowns" },
		settings = "combat.cooldownsEnabled",
	})
end

local function onEvent(event)
	if event == "PLAYER_ENTERING_WORLD" then
		registerMover()
		refreshAll()
	elseif event == "PLAYER_REGEN_ENABLED" and pendingRefresh then
		refreshAll()
	elseif event == "SPELLS_CHANGED" then
		refreshAll()
	elseif event == "SPELL_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_CHARGES"
		or event == "SPELL_UPDATE_USABLE" or event == "PLAYER_TARGET_CHANGED" then
		updateAllButtons()
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED",
		"SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELL_UPDATE_USABLE", "PLAYER_TARGET_CHANGED",
	}) do
		ns.RegisterEvent(ev, onEvent)
	end
end

if Theme and Theme.OnChanged then
	Theme.OnChanged(function()
		if isEnabled() then refreshAll() end
	end)
end
if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "combat" or path:match("^combat%.")) then
			refreshAll()
		end
	end)
	ns.On("MOVERS_UNLOCKED", function() CT.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() CT.SetPreview(false) end)
end
registerMover()

CT._frame = function() return rootFrame end
CT._buttons = function() return buttons end
CT._refreshAll = refreshAll
