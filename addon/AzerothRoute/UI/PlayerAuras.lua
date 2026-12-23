-- AzerothRoute opt-in Player Buffs & Debuffs replacement (BuffFrame/DebuffFrame),
-- Weapon Enchants, and Private Aura Anchors for WoW Forever 16001 (GPL-3.0-only).
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local CC = ns.CombatCore

local PA = {}
ns.PlayerAuras = PA

local PREFIX = "auras."
local PRIVATE_COUNT = 4
local WEAPON_SLOTS = { { slot = 0, inv = 16 }, { slot = 1, inv = 17 }, { slot = 2, inv = 18 } }

PA.DEFAULT_POS = {
	buffs = { "TOPRIGHT", "TOPRIGHT", -260, -14 },
	debuffs = { "TOPRIGHT", "TOPRIGHT", -260, -150 },
}

ns.RegisterDefaults("auras", {
	playerEnabled = false,
	iconSize = 30,
	perRow = 12,
	spacing = 4,
	showTimers = true,
	showEnchants = true,
	pos = {
		buffs = false,
		debuffs = false,
	},
})

local floor, max, min = math.floor, math.max, math.min
local readable = (CC and CC.Readable) or (Compat and Compat.Readable) or function(v) return v end

local hider
local savedBlizzParents = {}
local restoreBuffShown = false
local pendingRefresh = false
local pendingScale = false
local previewing = false
local buffHolder, debuffHolder
local enchantButtons = {}
local fallbackBuffButtons, fallbackDebuffButtons = {}, {}
local privateSlotFrames = {}
local privateAnchorIDs = {}

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function isGamepad()
	return ns.GamepadUI and ns.GamepadUI() and true or false
end

local function isPlayerEnabled()
	return (ns.Get and ns.Get(PREFIX .. "playerEnabled") and not isGamepad()) and true or false
end

local function getSetting(k, def)
	local v = ns.Get and ns.Get(PREFIX .. k)
	if v == nil then return def end
	return v
end

local function getHider()
	if not hider and CreateFrame then
		hider = CreateFrame("Frame", "AzerothRouteAuraHider", UIParent)
		if hider.Hide then hider:Hide() end
	end
	return hider
end

local function setBlizzAurasHidden(hide)
	if inCombat() then
		pendingRefresh = true
		return
	end
	for _, gname in ipairs({ "BuffFrame", "DebuffFrame" }) do
		local f = rawget(_G, gname)
		if type(f) == "table" and f.SetParent then
			-- Edit Mode can show BuffFrame explicitly; leave conditional DebuffFrame state to Blizzard.
			local harden = gname == "BuffFrame" and CC and CC.HideHardened
			if hide then
				if not savedBlizzParents[f] then
					savedBlizzParents[f] = (f.GetParent and f:GetParent()) or UIParent
					if harden then restoreBuffShown = not f.IsShown or readable(f:IsShown()) == true end
				end
				local h = getHider()
				if h and f:GetParent() ~= h then f:SetParent(h) end
				if harden then harden(f, true) end
			elseif savedBlizzParents[f] then
				if harden then harden(f, false) end
				f:SetParent(savedBlizzParents[f])
				savedBlizzParents[f] = nil
				if harden and restoreBuffShown then
					restoreBuffShown = false
					CC.ShowBase(f)
				end
			end
		end
	end
end

local function posFor(id)
	local saved = ns.Get and ns.Get(PREFIX .. "pos." .. id)
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	local def = PA.DEFAULT_POS[id] or PA.DEFAULT_POS.buffs
	return def[1], def[2], def[3], def[4]
end

local function applyPos(frame, id)
	if not frame or inCombat() then return end
	local p, rp, x, y = posFor(id)
	frame:ClearAllPoints()
	frame:SetPoint(p, UIParent, rp, x, y)
end

local function refreshScale()
	if not (buffHolder and debuffHolder and isPlayerEnabled()) then
		pendingScale = false
		return
	end
	pendingScale = inCombat()
	if pendingScale then return end
	local scale = max(0.5, min(2, tonumber(ns.Get and ns.Get("unitFrames.scale")) or 1))
	buffHolder:SetScale(scale)
	debuffHolder:SetScale(scale)
end

local function holderDimensions()
	local sz = max(18, min(64, tonumber(getSetting("iconSize", 30)) or 30))
	local perRow = max(4, min(24, floor(tonumber(getSetting("perRow", 12)) or 12)))
	local gap = max(0, min(16, floor(tonumber(getSetting("spacing", 4)) or 4)))
	local w = perRow * sz + (perRow - 1) * gap
	local h = sz * 2 + gap + 14
	return sz, perRow, gap, w, h
end

local function styleIconFrame(btn, sz)
	if btn.SetSize then btn:SetSize(sz, sz) end
	if not btn._arBg then
		local bg = btn:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.05, 0.05, 0.06, 0.95)
		btn._arBg = bg

		local icon = btn:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", -1, 1)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		btn._arIcon = icon

		local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
		cd:SetAllPoints(icon)
		cd:SetReverse(true)
		cd:SetDrawEdge(false)
		cd:SetDrawBling(false)
		cd:SetHideCountdownNumbers(true)
		cd.noCooldownCount = true
		btn._arCooldown = cd

		local count = btn:CreateFontString(nil, "OVERLAY")
		count:SetPoint("BOTTOMRIGHT", -1, 1)
		count:SetJustifyH("RIGHT")
		btn._arCount = count
	end
	local brR, brG, brB = 0.85, 0.72, 0.35
	if CC and CC.Accent then brR, brG, brB = CC.Accent() end
	if CC and CC.Border then CC.Border(btn, brR, brG, brB, 0.85, 1) end
	if CC and CC.ApplyFont then CC.ApplyFont(btn._arCount, "number", max(0.75, sz / 30), "OUTLINE") end
end

local function collectWeaponEnchants()
	local list = {}
	local function addTimedEnchant(inv, milliseconds, charges, id, icon)
		local left = readable(milliseconds)
		if type(left) ~= "number" or left <= 0 then return end
		local tex = readable(icon)
		if not tex or tex == 0 then tex = GetInventoryItemTexture and GetInventoryItemTexture("player", inv) end
		list[#list + 1] = { inv = inv, remaining = left / 1000, charges = readable(charges), id = readable(id), tex = tex }
	end
	local ci = rawget(_G, "C_Item")
	if ci and type(ci.GetWeaponEnchantInfo) == "function" then
		for _, w in ipairs(WEAPON_SLOTS) do
			local ok, enchants = pcall(ci.GetWeaponEnchantInfo, w.slot)
			if ok and type(enchants) == "table" then
				for _, e in ipairs(enchants) do
					if readable(e.hasEnchant) == true then
						addTimedEnchant(w.inv, e.timeLeft, e.charges, e.enchantID, e.enchantIconID)
					end
				end
			end
		end
		return list
	end
	local legacy = rawget(_G, "GetWeaponEnchantInfo")
	if type(legacy) == "function" then
		local ok, hasMH, mhExp, mhChg, mhID, hasOH, ohExp, ohChg, ohID = pcall(legacy)
		if ok then
			if readable(hasMH) then addTimedEnchant(16, mhExp, mhChg, mhID) end
			if readable(hasOH) then addTimedEnchant(17, ohExp, ohChg, ohID) end
		end
	end
	return list
end

-- { inv (16 main hand, 17 off hand, 18 ranged), remaining (seconds), charges, id, tex } of each timed one.
PA.WeaponEnchants = collectWeaponEnchants

local function showEnchantTooltip(btn)
	if not (btn._enchantSlot and GameTooltip and GameTooltip.SetInventoryItem) then return end
	GameTooltip:SetOwner(btn, "ANCHOR_BOTTOMLEFT")
	GameTooltip:SetInventoryItem("player", btn._enchantSlot)
	GameTooltip:Show()
end

local function hideEnchantTooltip(btn)
	if GameTooltip and GameTooltip:IsOwned(btn) then GameTooltip:Hide() end
end

local function hideEnchant(btn)
	hideEnchantTooltip(btn)
	btn._enchantSlot = nil
	btn:Hide()
end

local function updateWeaponEnchants()
	if not buffHolder then return 0 end
	local sz, _, gap = holderDimensions()
	local showTimers = getSetting("showTimers", true) and true or false
	local enchants = isPlayerEnabled() and getSetting("showEnchants", true) and collectWeaponEnchants() or {}
	local now = GetTime()
	for i, e in ipairs(enchants) do
		local btn = enchantButtons[i]
		if not btn then
			btn = CreateFrame("Button", nil, buffHolder)
			btn:SetScript("OnEnter", showEnchantTooltip)
			btn:SetScript("OnLeave", hideEnchantTooltip)
			btn:SetScript("OnHide", hideEnchantTooltip)
			-- After the scripts, which may turn the mouse on: a hover shows the tooltip, a click goes to the camera.
			if btn.EnableMouseMotion then btn:EnableMouseMotion(true) else btn:EnableMouse(true) end
			if btn.SetMouseClickEnabled then btn:SetMouseClickEnabled(false) end
			styleIconFrame(btn, sz)
			btn._arCooldown:SetDrawSwipe(true)
			enchantButtons[i] = btn
		else
			styleIconFrame(btn, sz)
		end
		local expiry = now + e.remaining
		-- Charge/appearance updates must not refill a progressing swipe.
		if btn._enchantSlot ~= e.inv or btn._enchantID ~= e.id or expiry > btn._enchantExpiry + 1 then
			hideEnchantTooltip(btn)
			btn._enchantStart = now
		end
		btn._enchantSlot, btn._enchantID, btn._enchantExpiry = e.inv, e.id, expiry
		local cooldown = btn._arCooldown
		cooldown:SetHideCountdownNumbers(not showTimers)
		if showTimers then cooldown:SetCooldown(btn._enchantStart, expiry - btn._enchantStart) end
		cooldown:SetShown(showTimers)
		if btn._arIcon and btn._arIcon.SetTexture then
			btn._arIcon:SetTexture(e.tex or 134400)
		end
		if btn._arCount then
			if type(e.charges) == "number" and e.charges > 1 then
				btn._arCount:SetText(tostring(e.charges))
				btn._arCount:Show()
			else
				btn._arCount:SetText("")
				btn._arCount:Hide()
			end
		end
		btn:ClearAllPoints()
		btn:SetPoint("TOPRIGHT", buffHolder, "TOPRIGHT", -((i - 1) * (sz + gap)), 0)
		btn:Show()
	end
	for i = #enchants + 1, #enchantButtons do
		hideEnchant(enchantButtons[i])
	end
	local leadOffset = #enchants * (sz + gap)
	if buffHolder._auraContainer then
		buffHolder._auraContainer:ClearAllPoints()
		buffHolder._auraContainer:SetPoint("TOPRIGHT", buffHolder, "TOPRIGHT", -leadOffset, 0)
	end
	return #enchants
end

local function clearPrivateAnchors()
	local ca = rawget(_G, "C_UnitAuras")
	if ca and type(ca.RemovePrivateAuraAnchor) == "function" then
		for _, id in ipairs(privateAnchorIDs) do
			pcall(ca.RemovePrivateAuraAnchor, id)
		end
	end
	privateAnchorIDs = {}
	for _, slot in ipairs(privateSlotFrames) do
		slot:Hide()
	end
end

local function layoutPrivateAnchors()
	clearPrivateAnchors()
	if not (debuffHolder and isPlayerEnabled()) then return end
	local ca = rawget(_G, "C_UnitAuras")
	if not (ca and type(ca.AddPrivateAuraAnchor) == "function") then return end
	local sz, _, gap = holderDimensions()
	for i = 1, PRIVATE_COUNT do
		local slot = privateSlotFrames[i]
		if not slot then
			slot = CreateFrame("Frame", nil, debuffHolder)
			privateSlotFrames[i] = slot
		end
		slot:SetSize(sz, sz)
		slot:ClearAllPoints()
		slot:SetPoint("TOPLEFT", debuffHolder, "BOTTOMLEFT", (i - 1) * (sz + gap), -gap)
		slot:Show()
		local ok, id = pcall(ca.AddPrivateAuraAnchor, {
			unitToken = "player",
			auraIndex = i,
			parent = slot,
			showCooldownFrame = true,
			showCooldownEdge = false,
			showCountdownNumbers = false,
			showDispelIcon = false,
			isContainer = false,
		})
		if ok and type(id) == "number" then
			privateAnchorIDs[#privateAnchorIDs + 1] = id
		end
	end
end

local function ensureHolders()
	if buffHolder and debuffHolder then return buffHolder, debuffHolder end
	if inCombat() then
		pendingRefresh = true
		return nil, nil
	end
	local sz, _, gap, w, h = holderDimensions()

	buffHolder = CreateFrame("Frame", "AzerothRoutePlayerBuffs", UIParent)
	buffHolder:SetSize(w, h)
	buffHolder:Hide()

	debuffHolder = CreateFrame("Frame", "AzerothRoutePlayerDebuffs", UIParent)
	debuffHolder:SetSize(w, h)
	debuffHolder:Hide()

	if CC and CC.HasAuraContainerSupport and CC.HasAuraContainerSupport() then
		local bCont = CC.CreateAuraContainer(buffHolder, "player", (buffHolder:GetFrameLevel() or 1) + 2)
		if bCont then
			bCont:SetPoint("TOPRIGHT", buffHolder, "TOPRIGHT", 0, 0)
			if bCont.SetFlowLayoutAxis then pcall(bCont.SetFlowLayoutAxis, bCont, 0) end
			if bCont.SetFlowLayoutSpacing then pcall(bCont.SetFlowLayoutSpacing, bCont, gap, gap) end
			buffHolder._auraContainer = bCont
			buffHolder._auraStore = {}
		end
		local dCont = CC.CreateAuraContainer(debuffHolder, "player", (debuffHolder:GetFrameLevel() or 1) + 2)
		if dCont then
			dCont:SetPoint("TOPRIGHT", debuffHolder, "TOPRIGHT", 0, 0)
			if dCont.SetFlowLayoutAxis then pcall(dCont.SetFlowLayoutAxis, dCont, 0) end
			if dCont.SetFlowLayoutSpacing then pcall(dCont.SetFlowLayoutSpacing, dCont, gap, gap) end
			debuffHolder._auraContainer = dCont
			debuffHolder._auraStore = {}
		end
	end

	return buffHolder, debuffHolder
end

local function updateFallbackList(holder, pool, filter, leading)
	local sz, perRow, gap = holderDimensions()
	local list = {}
	local ca = rawget(_G, "C_UnitAuras")
	if ca and type(ca.GetUnitAuras) == "function" then
		local ok, res = pcall(ca.GetUnitAuras, "player", filter, 32)
		if ok and type(res) == "table" then list = res end
	end
	for i, aura in ipairs(list) do
		local btn = pool[i]
		if not btn then
			btn = CreateFrame("Button", nil, holder)
			pool[i] = btn
		end
		styleIconFrame(btn, sz)
		if btn._arIcon and aura.icon then btn._arIcon:SetTexture(aura.icon) end
		local index = i - 1 + (leading or 0)
		local row = floor(index / perRow)
		local col = index % perRow
		btn:ClearAllPoints()
		btn:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -(col * (sz + gap)), -(row * (sz + gap)))
		btn:Show()
	end
	for i = #list + 1, #pool do pool[i]:Hide() end
end

local function refreshContainers()
	if not (buffHolder and debuffHolder) then return end
	local sz, _, gap, w, h = holderDimensions()
	local showTimers = getSetting("showTimers", true) and true or false

	refreshScale()
	if not inCombat() then
		buffHolder:SetSize(w, h)
		debuffHolder:SetSize(w, h)
		applyPos(buffHolder, "buffs")
		applyPos(debuffHolder, "debuffs")
	end

	local enchantCount = updateWeaponEnchants()
	if buffHolder._auraContainer and CC and CC.ConfigureAuraGroup then
		local bCont = buffHolder._auraContainer
		if bCont.SetFlowLayoutSpacing then pcall(bCont.SetFlowLayoutSpacing, bCont, gap, gap) end
		bCont:Show()
		CC.ConfigureAuraGroup(bCont, buffHolder._auraStore, "player_buffs", "HELPFUL", {
			maxFrameCount = 32,
			look = sz .. ":" .. tostring(showTimers),
			initializeFrame = function(btn)
				if CC.InitNativeAuraButton then CC.InitNativeAuraButton(btn, sz, false, showTimers) end
				if btn.SetCancelAuraButtons then pcall(btn.SetCancelAuraButtons, btn, "RightButtonUp") end
			end,
		})
	else
		updateFallbackList(buffHolder, fallbackBuffButtons, "HELPFUL", enchantCount)
	end

	if debuffHolder._auraContainer and CC and CC.ConfigureAuraGroup then
		local dCont = debuffHolder._auraContainer
		if dCont.SetFlowLayoutSpacing then pcall(dCont.SetFlowLayoutSpacing, dCont, gap, gap) end
		dCont:Show()
		CC.ConfigureAuraGroup(dCont, debuffHolder._auraStore, "player_debuffs", "HARMFUL", {
			maxFrameCount = 16,
			look = sz .. ":" .. tostring(showTimers),
			initializeFrame = function(btn)
				if CC.InitNativeAuraButton then CC.InitNativeAuraButton(btn, sz, true, showTimers) end
			end,
		})
	else
		updateFallbackList(debuffHolder, fallbackDebuffButtons, "HARMFUL")
	end
end

local function refreshAll()
	pendingRefresh = false
	if previewing then
		refreshScale()
		return
	end
	local on = isPlayerEnabled()
	setBlizzAurasHidden(on)
	if on and not buffHolder then ensureHolders() end
	if not (buffHolder and debuffHolder) then return end

	if inCombat() then
		pendingRefresh = true
	else
		buffHolder:SetShown(on)
		debuffHolder:SetShown(on)
	end

	if on then
		refreshContainers()
		layoutPrivateAnchors()
	else
		clearPrivateAnchors()
		for _, btn in ipairs(enchantButtons) do hideEnchant(btn) end
	end
end

---------------------------------------------------------------------------
-- Mover / Edit Mode live preview: the holders on screen at their real place
-- and scale, with the player's live auras (PA.SetPreview, S6).
---------------------------------------------------------------------------

function PA.IsPreview()
	return previewing
end

function PA.SetPreview(on)
	if inCombat() then return false end
	if not on then
		if not previewing then return true end
		previewing = false
		refreshAll()
		return true
	end
	if not isPlayerEnabled() then return false end
	previewing = true
	ensureHolders()
	if not (buffHolder and debuffHolder) then
		previewing = false
		return false
	end
	buffHolder:Show()
	debuffHolder:Show()
	refreshContainers()
	layoutPrivateAnchors()
	return true
end

local moversRegistered = false
local function registerMovers()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	local function reg(id, key, labelKey, getHolder)
		ns.Movers.Register({
			key = key,
			label = L[labelKey],
			frame = function()
				ensureHolders()
				return getHolder()
			end,
			size = function()
				local _, _, _, w, h = holderDimensions()
				return w, h
			end,
			get = function() return posFor(id) end,
			set = function(p, rp, x, y)
				if ns.Set then ns.Set(PREFIX .. "pos." .. id, { p, rp, x, y }) end
				local f = getHolder()
				if f then applyPos(f, id) end
			end,
			reset = function()
				if ns.Set then ns.Set(PREFIX .. "pos." .. id, nil) end
				local f = getHolder()
				if f then applyPos(f, id) end
			end,
			enabled = isPlayerEnabled,
			keys = { PREFIX .. "pos." .. id },
			settings = "auras.playerEnabled",
		})
	end
	reg("buffs", "auras_buffs", "Player buffs", function() return buffHolder end)
	reg("debuffs", "auras_debuffs", "Player debuffs", function() return debuffHolder end)
end

local function onEvent(event, unit)
	if event == "PLAYER_ENTERING_WORLD" then
		registerMovers()
		refreshAll()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingRefresh then refreshAll() end
		if pendingScale then refreshScale() end
	elseif event == "UNIT_INVENTORY_CHANGED" and unit == "player"
		or event == "PLAYER_EQUIPMENT_CHANGED"
		or event == "WEAPON_ENCHANT_CHANGED" then
		if isPlayerEnabled() and buffHolder then
			if buffHolder._auraContainer then updateWeaponEnchants() else refreshContainers() end
		end
	elseif event == "UNIT_AURA" and unit == "player" then
		if isPlayerEnabled() and buffHolder and not buffHolder._auraContainer then
			refreshContainers()
		end
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
		"UNIT_INVENTORY_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "WEAPON_ENCHANT_CHANGED", "UNIT_AURA",
	}) do
		ns.RegisterEvent(ev, onEvent)
	end
end

if Theme and Theme.OnChanged then
	Theme.OnChanged(function()
		if isPlayerEnabled() then refreshContainers() end
	end)
end
if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if path == "unitFrames.scale" or path == "unitFrames" then
			refreshScale()
		elseif type(path) == "string" and (path == "" or path == "auras" or path:match("^auras%.")) then
			refreshAll()
		end
	end)
	ns.On("MOVERS_UNLOCKED", function() PA.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() PA.SetPreview(false) end)
end
registerMovers()

PA._buffHolder = function() return buffHolder end
PA._debuffHolder = function() return debuffHolder end
PA._enchantButtons = function() return enchantButtons end
PA._refreshAll = refreshAll
