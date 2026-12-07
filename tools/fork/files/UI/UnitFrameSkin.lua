-- AzerothRoute shared unit-frame & cast-bar visual engine (GPL-3.0-only).
-- Used by live secure unit frames (UI/UnitFrames.lua) and Settings previews
-- (AzerothRoute_Options/UI/Looks/UnitFrames.lua) so both render identically
-- across all 3 frame styles (forever, flare, addon) and all 4 active skins.
local _, ns = ...
local Theme = ns.Theme
local CC = ns.CombatCore

local UFS = {}
ns.UnitFrameSkin = UFS

local floor, max, min = math.floor, math.max, math.min

UFS.CLASSES = {
	{ "WARRIOR", "Warrior" },
	{ "PALADIN", "Paladin" },
	{ "HUNTER", "Hunter" },
	{ "ROGUE", "Rogue" },
	{ "PRIEST", "Priest" },
	{ "SHAMAN", "Shaman" },
	{ "MAGE", "Mage" },
	{ "WARLOCK", "Warlock" },
	{ "DRUID", "Druid" },
}

UFS.CLASS_SET = {}
for _, c in ipairs(UFS.CLASSES) do UFS.CLASS_SET[c[1]] = true end

UFS.DEFAULT_COLORS = {
	defaultHealth = { 0.15, 0.68, 0.35 },
	tappedOffline = { 0.55, 0.55, 0.55 },
	hostile = { 0.87, 0.27, 0.27 },
	neutral = { 0.93, 0.78, 0.25 },
	friendly = { 0.30, 0.78, 0.30 },
	mana = { 0.14, 0.39, 0.82 },
	rage = { 0.78, 0.20, 0.20 },
	energy = { 0.92, 0.80, 0.24 },
	focus = { 0.90, 0.48, 0.20 },
	cast = { 0.86, 0.62, 0.18 },
	channel = { 0.24, 0.66, 0.88 },
}

UFS.AURA_SIZE = 21
UFS.AURA_SIZE_MINE = 25
UFS.AURA_GAP = 3
UFS.AURA_GROUP_GAP = 4
UFS.MAX_AURAS = 32

UFS.DEBUFF_COLORS = {
	Magic = { 0.20, 0.60, 1.00 },
	Curse = { 0.60, 0.00, 1.00 },
	Disease = { 0.60, 0.40, 0.00 },
	Poison = { 0.00, 0.60, 0.00 },
	default = { 0.80, 0.00, 0.00 },
	stealable = { 1.00, 0.85, 0.20 },
}

-- Canonical dimensions per frame kind and style.
UFS.SIZES = {
	player = {
		forever = { w = 246, h = 62, portrait = 56, badge = 22 },
		flare = { w = 240, h = 54, portrait = 50, badge = 20 },
		addon = { w = 216, h = 44, portrait = 0, badge = 0 },
	},
	target = {
		forever = { w = 246, h = 62, portrait = 56, badge = 22 },
		flare = { w = 240, h = 54, portrait = 50, badge = 20 },
		addon = { w = 216, h = 44, portrait = 0, badge = 0 },
	},
	focus = {
		forever = { w = 212, h = 52, portrait = 46, badge = 19 },
		flare = { w = 206, h = 46, portrait = 42, badge = 18 },
		addon = { w = 186, h = 38, portrait = 0, badge = 0 },
	},
	party = {
		forever = { w = 198, h = 48, portrait = 42, badge = 18 },
		flare = { w = 192, h = 42, portrait = 38, badge = 17 },
		addon = { w = 176, h = 36, portrait = 0, badge = 0 },
	},
	pet = {
		forever = { w = 172, h = 44, portrait = 38, badge = 16 },
		flare = { w = 168, h = 40, portrait = 34, badge = 15 },
		addon = { w = 152, h = 34, portrait = 0, badge = 0 },
		simple = { w = 148, h = 30, portrait = 0, badge = 0 },
	},
	targettarget = {
		forever = { w = 172, h = 44, portrait = 38, badge = 16 },
		flare = { w = 168, h = 40, portrait = 34, badge = 15 },
		addon = { w = 152, h = 34, portrait = 0, badge = 0 },
		simple = { w = 148, h = 30, portrait = 0, badge = 0 },
	},
	boss = {
		forever = { w = 216, h = 52, portrait = 46, badge = 19 },
		flare = { w = 210, h = 46, portrait = 42, badge = 18 },
		addon = { w = 192, h = 38, portrait = 0, badge = 0 },
	},
	raid = {
		forever = { w = 96, h = 42, portrait = 0, badge = 0 },
		flare = { w = 96, h = 42, portrait = 0, badge = 0 },
		addon = { w = 96, h = 42, portrait = 0, badge = 0 },
	},
	castbar = { w = 236, h = 24, icon = 24 },
	targetCastbar = { w = 202, h = 20, icon = 20 },
	focusCastbar = { w = 178, h = 18, icon = 18 },
}

local function media(name)
	if CC and CC.Media then return CC.Media(name) end
	if Theme and Theme.Media then
		local m = Theme.Media(name)
		if m then return m end
	end
	return "Interface\\Buttons\\WHITE8x8"
end

local function themeColor(token, fr, fg, fb, fa)
	if CC and CC.Color then return CC.Color(token, fr, fg, fb, fa) end
	if Theme and Theme.Color then
		local r, g, b, a = Theme.Color(token)
		if type(r) == "number" then return r, g, b, a or 1 end
	end
	return fr or 0.1, fg or 0.1, fb or 0.12, fa or 1
end

local function themeAccent()
	if CC and CC.Accent then return CC.Accent() end
	if Theme and Theme.Accent then
		local r, g, b = Theme.Accent()
		if type(r) == "number" then return r, g, b end
	end
	return 0.95, 0.76, 0.30
end

local function skinBorder(frame, r, g, b, a, size, layer)
	if CC and CC.Border then CC.Border(frame, r, g, b, a, size, layer) return end
	if Theme and Theme.Border then
		Theme.Border(frame, r, g, b, a or 1, layer, size or 1)
	end
end

local function applyFont(fs, role, scale, outline)
	if CC and CC.ApplyFont then CC.ApplyFont(fs, role, scale, outline) return end
	if not fs then return end
	if Theme and Theme.Font then Theme.Font(fs, role or "label") end
	if fs.GetFont and fs.SetFont then
		local path, sz = fs:GetFont()
		if path and sz then
			fs:SetFont(path, max(8, floor(sz * (scale or 1) + 0.5)), outline or "OUTLINE")
		end
	end
	if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
	if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0.9) end
end

local function validRGB(c)
	return type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number"
end

function UFS.Color(key)
	if type(key) ~= "string" then return unpack(UFS.DEFAULT_COLORS.defaultHealth) end
	local c = ns.Get and ns.Get("unitFrames.colors." .. key)
	if validRGB(c) then return c[1], c[2], c[3] end
	if UFS.CLASS_SET[key] and Theme and Theme.ClassColor then
		local r, g, b = Theme.ClassColor(key)
		if type(r) == "number" then return r, g, b end
	end
	local def = UFS.DEFAULT_COLORS[key] or UFS.DEFAULT_COLORS.defaultHealth
	return def[1], def[2], def[3]
end

local POWER_KEYS = {
	[0] = "mana",
	[1] = "rage",
	[2] = "focus",
	[3] = "energy",
	[6] = "mana",
}

function UFS.PowerColor(powerType)
	local key = POWER_KEYS[powerType] or "mana"
	return UFS.Color(key)
end

function UFS.ReactionColor(reaction)
	if type(reaction) ~= "number" then return UFS.Color("defaultHealth") end
	if reaction <= 3 then return UFS.Color("hostile") end
	if reaction == 4 then return UFS.Color("neutral") end
	return UFS.Color("friendly")
end

function UFS.NormalizeStyle(style)
	if style == "flare" or style == "addon" then return style end
	return "forever"
end

function UFS.NormalizeHealthText(mode)
	if mode == "numeric" or mode == "both" or mode == "none" then return mode end
	return "percent"
end

local function formatHealthNum(n)
	if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
	if n >= 100000 then return string.format("%.0fK", n / 1000) end
	return tostring(floor(n + 0.5))
end

function UFS.FormatHealthText(mode, hp, hpMax, hpPct)
	mode = UFS.NormalizeHealthText(mode)
	if mode == "none" then return "" end
	local pct = type(hpPct) == "number" and hpPct
		or (type(hp) == "number" and type(hpMax) == "number" and hpMax > 0 and (hp / hpMax * 100))
		or 0
	if mode == "percent" then return floor(pct + 0.5) .. "%" end
	if type(hp) == "number" and type(hpMax) == "number" and hpMax > 0 then
		local numStr = formatHealthNum(hp) .. " / " .. formatHealthNum(hpMax)
		if mode == "numeric" then return numStr end
		if mode == "both" then return numStr .. " (" .. floor(pct + 0.5) .. "%)" end
	end
	return floor(pct + 0.5) .. "%"
end

function UFS.SizeFor(kind, style, simple)
	local group = UFS.SIZES[kind] or UFS.SIZES.player
	if simple and group.simple then return group.simple end
	return group[UFS.NormalizeStyle(style)] or group.forever
end

local function setGradient(tex, r1, g1, b1, a1, r2, g2, b2, a2)
	if not tex then return end
	if tex.SetGradient and CreateColor then
		tex:SetGradient("VERTICAL", CreateColor(r2, g2, b2, a2), CreateColor(r1, g1, b1, a1))
	else
		tex:SetVertexColor(r1, g1, b1, a1)
	end
end

local function newBar(parent, layerLevel)
	local sb = CreateFrame("StatusBar", nil, parent)
	if sb.SetFrameLevel and parent.GetFrameLevel then
		sb:SetFrameLevel(parent:GetFrameLevel() + (layerLevel or 1))
	end
	local white = media("white")
	if sb.SetStatusBarTexture then sb:SetStatusBarTexture(white) end
	if sb.SetMinMaxValues then sb:SetMinMaxValues(0, 100) end
	if sb.SetValue then sb:SetValue(100) end
	return sb
end

local function syncPredictionWidths(view, width)
	if not view then return end
	local w = type(width) == "number" and width > 0 and width
		or (view.HealthBar and view.HealthBar.GetWidth and view.HealthBar:GetWidth())
	if type(w) ~= "number" or w <= 0 then return end
	for _, bar in ipairs({ view.MyHealBar, view.OtherHealBar, view.AbsorbBar, view.HealAbsorbBar }) do
		if bar and bar.SetWidth then bar:SetWidth(w) end
	end
end

function UFS.ClearHealthPrediction(view)
	if not view then return end
	for _, bar in ipairs({ view.MyHealBar, view.OtherHealBar, view.AbsorbBar, view.HealAbsorbBar }) do
		if bar then
			if bar.SetMinMaxValues then bar:SetMinMaxValues(0, 1) end
			if bar.SetValue then bar:SetValue(0) end
		end
	end
	if view.OverAbsorbGlow and view.OverAbsorbGlow.SetAlpha then view.OverAbsorbGlow:SetAlpha(0) end
	if view.OverHealAbsorbGlow and view.OverHealAbsorbGlow.SetAlpha then view.OverHealAbsorbGlow:SetAlpha(0) end
end

-- Build all child regions once; ApplyStyle and PaintTheme reposition/recolor cleanly.
function UFS.BuildUnitFrame(frame, opts)
	opts = opts or {}
	local view = {
		root = frame,
		kind = opts.kind or "player",
		mirrored = opts.mirrored and true or false,
		simple = opts.simple and true or false,
		textScale = opts.textScale or 1,
		style = UFS.NormalizeStyle(opts.style),
	}

	local barBox = CreateFrame("Frame", nil, frame)
	if barBox.SetClipsChildren then barBox:SetClipsChildren(true) end
	view.BarBox = barBox

	local bg = barBox:CreateTexture(nil, "BACKGROUND", nil, 0)
	bg:SetTexture(media("white"))
	bg:SetAllPoints(barBox)
	view.Bg = bg

	local skinTex = barBox:CreateTexture(nil, "BACKGROUND", nil, 2)
	skinTex:SetAllPoints(barBox)
	skinTex:Hide()
	view.SkinTex = skinTex

	local nameBar = CreateFrame("Frame", nil, barBox)
	local nameBg = nameBar:CreateTexture(nil, "BACKGROUND", nil, 1)
	nameBg:SetTexture(media("white"))
	nameBg:SetAllPoints(nameBar)
	local nameStone = nameBar:CreateTexture(nil, "BACKGROUND", nil, 2)
	nameStone:SetAllPoints(nameBar)
	nameStone:Hide()
	local nameDiv = nameBar:CreateTexture(nil, "OVERLAY", nil, 1)
	nameDiv:SetTexture(media("white"))
	nameDiv:SetHeight(1)
	nameDiv:SetPoint("BOTTOMLEFT", nameBar, "BOTTOMLEFT", 0, 0)
	nameDiv:SetPoint("BOTTOMRIGHT", nameBar, "BOTTOMRIGHT", 0, 0)
	view.NameBar = nameBar
	view.NameBg = nameBg
	view.NameStone = nameStone
	view.NameDiv = nameDiv

	local healthTrack = barBox:CreateTexture(nil, "BACKGROUND", nil, 1)
	healthTrack:SetTexture(media("white"))
	view.HealthTrack = healthTrack

	local damageTrailBar = newBar(barBox, 1)
	damageTrailBar:SetStatusBarColor(0.92, 0.35, 0.25, 0.65)
	damageTrailBar:SetValue(0)
	damageTrailBar:Hide()
	view.DamageTrailBar = damageTrailBar

	local healthBar = newBar(barBox, 2)
	local healthShade = healthBar:CreateTexture(nil, "ARTWORK", nil, 1)
	healthShade:SetTexture(media("white"))
	healthShade:SetAllPoints(healthBar)
	view.HealthBar = healthBar
	view.HealthShade = healthShade

	local healthClip = CreateFrame("Frame", nil, barBox)
	if healthClip.SetClipsChildren then healthClip:SetClipsChildren(true) end
	if healthClip.SetFrameLevel and healthBar.GetFrameLevel then
		healthClip:SetFrameLevel(healthBar:GetFrameLevel() + 1)
	end
	healthClip:SetAllPoints(healthBar)
	view.HealthClip = healthClip
	damageTrailBar:SetAllPoints(healthBar)

	local healthTex = healthBar.GetStatusBarTexture and healthBar:GetStatusBarTexture()
	local myHealBar = newBar(healthClip, 0)
	myHealBar:SetValue(0)
	myHealBar:SetStatusBarColor(0.00, 0.82, 0.72, 0.78)
	if healthTex then
		myHealBar:SetPoint("TOPLEFT", healthTex, "TOPRIGHT", 0, 0)
		myHealBar:SetPoint("BOTTOMLEFT", healthTex, "BOTTOMRIGHT", 0, 0)
	end

	local myHealTex = myHealBar.GetStatusBarTexture and myHealBar:GetStatusBarTexture()
	local otherHealBar = newBar(healthClip, 0)
	otherHealBar:SetValue(0)
	otherHealBar:SetStatusBarColor(0.18, 0.85, 0.38, 0.72)
	if myHealTex then
		otherHealBar:SetPoint("TOPLEFT", myHealTex, "TOPRIGHT", 0, 0)
		otherHealBar:SetPoint("BOTTOMLEFT", myHealTex, "BOTTOMRIGHT", 0, 0)
	end

	local otherHealTex = otherHealBar.GetStatusBarTexture and otherHealBar:GetStatusBarTexture()
	local absorbBar = newBar(healthClip, 0)
	absorbBar:SetValue(0)
	absorbBar:SetStatusBarColor(0.72, 0.88, 1.00, 0.65)
	if otherHealTex then
		absorbBar:SetPoint("TOPLEFT", otherHealTex, "TOPRIGHT", 0, 0)
		absorbBar:SetPoint("BOTTOMLEFT", otherHealTex, "BOTTOMRIGHT", 0, 0)
	end
	local absorbOverlay = absorbBar:CreateTexture(nil, "OVERLAY", nil, 1)
	absorbOverlay:SetTexture("Interface\\RaidFrame\\Shield-Overlay", "REPEAT", "REPEAT")
	if absorbOverlay.SetHorizTile then absorbOverlay:SetHorizTile(true); absorbOverlay:SetVertTile(true) end
	local absorbTex = absorbBar.GetStatusBarTexture and absorbBar:GetStatusBarTexture()
	if absorbTex then absorbOverlay:SetAllPoints(absorbTex) end
	absorbOverlay:SetAlpha(0.55)

	local healAbsorbBar = newBar(healthClip, 1)
	if healAbsorbBar.SetReverseFill then healAbsorbBar:SetReverseFill(true) end
	healAbsorbBar:SetValue(0)
	healAbsorbBar:SetStatusBarColor(0.55, 0.10, 0.42, 0.78)
	if healthTex then
		healAbsorbBar:SetPoint("TOPRIGHT", healthTex, "TOPRIGHT", 0, 0)
		healAbsorbBar:SetPoint("BOTTOMRIGHT", healthTex, "BOTTOMRIGHT", 0, 0)
	end

	view.MyHealBar = myHealBar
	view.OtherHealBar = otherHealBar
	view.AbsorbBar = absorbBar
	view.AbsorbOverlay = absorbOverlay
	view.HealAbsorbBar = healAbsorbBar

	if healthBar.SetScript then
		healthBar:SetScript("OnSizeChanged", function(_, w) syncPredictionWidths(view, w) end)
	end

	local powerTrack = barBox:CreateTexture(nil, "BACKGROUND", nil, 1)
	powerTrack:SetTexture(media("white"))
	view.PowerTrack = powerTrack

	local powerDiv = barBox:CreateTexture(nil, "OVERLAY", nil, 1)
	powerDiv:SetTexture(media("white"))
	powerDiv:SetHeight(1)
	view.PowerDiv = powerDiv

	local powerBar = newBar(barBox, 1)
	local powerShade = powerBar:CreateTexture(nil, "ARTWORK", nil, 1)
	powerShade:SetTexture(media("white"))
	powerShade:SetAllPoints(powerBar)
	view.PowerBar = powerBar
	view.PowerShade = powerShade

	local textOverlay = CreateFrame("Frame", nil, barBox)
	if textOverlay.SetFrameLevel then textOverlay:SetFrameLevel(barBox:GetFrameLevel() + 4) end
	textOverlay:SetAllPoints(barBox)
	view.TextOverlay = textOverlay

	local nameText = textOverlay:CreateFontString(nil, "OVERLAY")
	nameText:SetWordWrap(false)
	view.NameText = nameText

	local healthText = textOverlay:CreateFontString(nil, "OVERLAY")
	healthText:SetWordWrap(false)
	view.HealthText = healthText

	local powerText = textOverlay:CreateFontString(nil, "OVERLAY")
	powerText:SetWordWrap(false)
	view.PowerText = powerText

	local statusText = textOverlay:CreateFontString(nil, "OVERLAY")
	statusText:SetWordWrap(false)
	statusText:Hide()
	view.StatusText = statusText

	local rim = textOverlay:CreateTexture(nil, "OVERLAY", nil, 2)
	rim:SetTexture(media("white"))
	rim:SetHeight(1)
	rim:SetPoint("TOPLEFT", barBox, "TOPLEFT", 1, -1)
	rim:SetPoint("TOPRIGHT", barBox, "TOPRIGHT", -1, -1)
	view.Rim = rim

	local overAbsorbGlow = CreateFrame("Frame", nil, textOverlay)
	overAbsorbGlow:SetWidth(8)
	overAbsorbGlow:SetPoint("TOPRIGHT", healthBar, "TOPRIGHT", 3, 0)
	overAbsorbGlow:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", 3, 0)
	overAbsorbGlow:SetAlpha(0)
	local overAbsorbTex = overAbsorbGlow:CreateTexture(nil, "ARTWORK", nil, 2)
	overAbsorbTex:SetTexture("Interface\\RaidFrame\\Shield-Overshield")
	if overAbsorbTex.SetBlendMode then overAbsorbTex:SetBlendMode("ADD") end
	overAbsorbTex:SetAllPoints(overAbsorbGlow)
	view.OverAbsorbGlow = overAbsorbGlow
	view.OverAbsorbGlowTex = overAbsorbTex

	local overHealAbsorbGlow = CreateFrame("Frame", nil, textOverlay)
	overHealAbsorbGlow:SetWidth(8)
	overHealAbsorbGlow:SetPoint("TOPLEFT", healthBar, "TOPLEFT", -3, 0)
	overHealAbsorbGlow:SetPoint("BOTTOMLEFT", healthBar, "BOTTOMLEFT", -3, 0)
	overHealAbsorbGlow:SetAlpha(0)
	local overHealAbsorbTex = overHealAbsorbGlow:CreateTexture(nil, "ARTWORK", nil, 2)
	overHealAbsorbTex:SetTexture("Interface\\RaidFrame\\Absorb-Overabsorb")
	if overHealAbsorbTex.SetBlendMode then overHealAbsorbTex:SetBlendMode("ADD") end
	overHealAbsorbTex:SetAllPoints(overHealAbsorbGlow)
	view.OverHealAbsorbGlow = overHealAbsorbGlow
	view.OverHealAbsorbGlowTex = overHealAbsorbTex

	-- Circular portrait + overlapping level badge.
	local pBox = CreateFrame("Frame", nil, frame)
	if pBox.SetFrameLevel then pBox:SetFrameLevel(barBox:GetFrameLevel() + 6) end
	view.PortraitBox = pBox

	local pBg = pBox:CreateTexture(nil, "BACKGROUND", nil, 0)
	pBg:SetTexture(media("circle"))
	pBg:SetAllPoints(pBox)
	view.PortraitBg = pBg

	local portrait = pBox:CreateTexture(nil, "ARTWORK", nil, 0)
	portrait:SetPoint("TOPLEFT", pBox, "TOPLEFT", 3, -3)
	portrait:SetPoint("BOTTOMRIGHT", pBox, "BOTTOMRIGHT", -3, 3)
	if pBox.CreateMaskTexture and portrait.AddMaskTexture then
		local mask = pBox:CreateMaskTexture()
		mask:SetTexture(media("circle"), "CLAMPTOBLACKADDITIONAL", "CLAMPTOBLACKADDITIONAL")
		mask:SetAllPoints(portrait)
		portrait:AddMaskTexture(mask)
		view.PortraitMask = mask
	end
	view.Portrait = portrait

	local ring = pBox:CreateTexture(nil, "OVERLAY", nil, 1)
	ring:SetTexture(media("skin-ring") ~= "Interface\\Buttons\\WHITE8x8" and media("skin-ring") or media("qol-ring"))
	ring:SetPoint("TOPLEFT", pBox, "TOPLEFT", -2, 2)
	ring:SetPoint("BOTTOMRIGHT", pBox, "BOTTOMRIGHT", 2, -2)
	view.PortraitRing = ring

	local badge = CreateFrame("Frame", nil, pBox)
	if badge.SetFrameLevel then badge:SetFrameLevel(pBox:GetFrameLevel() + 3) end
	local bBg = badge:CreateTexture(nil, "BACKGROUND", nil, 0)
	bBg:SetTexture(media("circle"))
	bBg:SetAllPoints(badge)
	local bRing = badge:CreateTexture(nil, "OVERLAY", nil, 1)
	bRing:SetTexture(media("skin-ring") ~= "Interface\\Buttons\\WHITE8x8" and media("skin-ring") or media("qol-ring"))
	bRing:SetPoint("TOPLEFT", badge, "TOPLEFT", -1, 1)
	bRing:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", 1, -1)
	local levelText = badge:CreateFontString(nil, "OVERLAY")
	levelText:SetPoint("CENTER", badge, "CENTER", 0, 0)
	view.LevelBadge = badge
	view.BadgeBg = bBg
	view.BadgeRing = bRing
	view.LevelText = levelText

	local iconOverlay = CreateFrame("Frame", nil, frame)
	if iconOverlay.SetFrameLevel then iconOverlay:SetFrameLevel(barBox:GetFrameLevel() + 8) end
	iconOverlay:SetAllPoints(frame)

	local raidIcon = iconOverlay:CreateTexture(nil, "OVERLAY", nil, 3)
	raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	raidIcon:SetSize(16, 16)
	raidIcon:SetPoint("CENTER", barBox, "TOP", 0, 2)
	raidIcon:Hide()
	view.RaidIcon = raidIcon

	if view.kind == "player" then
		local stateIcon = iconOverlay:CreateTexture(nil, "OVERLAY", nil, 3)
		stateIcon:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
		stateIcon:SetSize(16, 16)
		stateIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", -4, 4)
		stateIcon:Hide()
		view.StateIcon = stateIcon
	end

	if view.kind == "player" or view.kind == "party" or view.kind == "raid" then
		local leaderIcon = iconOverlay:CreateTexture(nil, "OVERLAY", nil, 3)
		leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
		leaderIcon:SetSize(14, 14)
		leaderIcon:SetPoint("TOPLEFT", barBox, "TOPLEFT", 2, 7)
		leaderIcon:Hide()
		view.LeaderIcon = leaderIcon
	end

	local roleIcon = iconOverlay:CreateTexture(nil, "OVERLAY", nil, 3)
	roleIcon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
	roleIcon:SetSize(14, 14)
	roleIcon:SetPoint("BOTTOMLEFT", barBox, "BOTTOMLEFT", 2, 2)
	roleIcon:Hide()
	view.RoleIcon = roleIcon

	local pvpHolder = CreateFrame("Frame", nil, iconOverlay)
	pvpHolder:SetSize(18, 18)
	pvpHolder:SetPoint("TOPRIGHT", barBox, "TOPRIGHT", 4, 4)
	pvpHolder:SetAlpha(0)
	local pvpIcon = pvpHolder:CreateTexture(nil, "OVERLAY", nil, 3)
	pvpIcon:SetAllPoints(pvpHolder)
	view.PvpHolder = pvpHolder
	view.PvpIcon = pvpIcon

	local readyCheckIcon = iconOverlay:CreateTexture(nil, "OVERLAY", nil, 4)
	readyCheckIcon:SetSize(16, 16)
	readyCheckIcon:SetPoint("CENTER", barBox, "CENTER", 0, 0)
	readyCheckIcon:Hide()
	view.ReadyCheckIcon = readyCheckIcon

	local centerStatusIcon = iconOverlay:CreateTexture(nil, "OVERLAY", nil, 4)
	centerStatusIcon:SetSize(18, 18)
	centerStatusIcon:SetPoint("CENTER", barBox, "CENTER", 0, 0)
	centerStatusIcon:Hide()
	view.CenterStatusIcon = centerStatusIcon

	-- Keep the danger outline above the bars but let the circular portrait
	-- cover its overlapping edge. Threat text stays on the icon overlay.
	local threatBorder = CreateFrame("Frame", nil, frame)
	if threatBorder.SetFrameLevel then threatBorder:SetFrameLevel(pBox:GetFrameLevel() - 1) end
	threatBorder:SetPoint("TOPLEFT", barBox, "TOPLEFT", -1, 1)
	threatBorder:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", 1, -1)
	skinBorder(threatBorder, 0.95, 0.22, 0.18, 0.95, 2)
	threatBorder:Hide()
	view.ThreatBorder = threatBorder

	local threatText = iconOverlay:CreateFontString(nil, "OVERLAY")
	threatText:SetWordWrap(false)
	threatText:SetPoint("BOTTOMRIGHT", barBox, "TOPRIGHT", -2, 2)
	threatText:Hide()
	view.ThreatText = threatText

	if opts.auras then
		local auraBox = CreateFrame("Frame", nil, frame)
		if auraBox.SetFrameLevel and barBox.GetFrameLevel then
			auraBox:SetFrameLevel(barBox:GetFrameLevel() + 5)
		end
		view.AuraBox = auraBox
		view.AuraButtons = {}
		view._auraWidth = 200
		view._auraUsedHeight = 0
	end

	frame.psUFView = view
	UFS.ApplyStyle(view, view.style, opts)
	UFS.PaintTheme(view)
	return view
end

function UFS.ApplyStyle(view, style, opts)
	if not view then return end
	opts = opts or {}
	if opts.mirrored ~= nil then view.mirrored = opts.mirrored and true or false end
	if opts.simple ~= nil then view.simple = opts.simple and true or false end
	if opts.textScale ~= nil then view.textScale = opts.textScale end
	style = UFS.NormalizeStyle(style)
	view.style = style

	local sz = opts.size or UFS.SizeFor(view.kind, style, view.simple)
	local w, h = sz.w, sz.h
	view.width, view.height = w, h
	view.root:SetSize(w, h)

	local mirrored = view.mirrored
	local showPortrait = (style ~= "addon") and (not view.simple) and (sz.portrait > 0)
	local pSize = showPortrait and sz.portrait or 0
	local overlap = (style == "flare") and floor(pSize * 0.24) or floor(pSize * 0.22)
	local barInset = showPortrait and max(0, pSize - overlap) or 0

	local pBox = view.PortraitBox
	local badge = view.LevelBadge
	pBox:SetShown(showPortrait)
	badge:SetShown(showPortrait)
	if showPortrait then
		pBox:SetSize(pSize, pSize)
		pBox:ClearAllPoints()
		badge:SetSize(sz.badge, sz.badge)
		badge:ClearAllPoints()
		if mirrored then
			pBox:SetPoint("RIGHT", view.root, "RIGHT", 0, 0)
			badge:SetPoint("BOTTOMRIGHT", pBox, "BOTTOMRIGHT", 2, -2)
		else
			pBox:SetPoint("LEFT", view.root, "LEFT", 0, 0)
			badge:SetPoint("BOTTOMLEFT", pBox, "BOTTOMLEFT", -2, -2)
		end
	end

	local barBox = view.BarBox
	barBox:ClearAllPoints()
	if mirrored then
		barBox:SetPoint("TOPLEFT", view.root, "TOPLEFT", 0, -2)
		barBox:SetPoint("BOTTOMRIGHT", view.root, "BOTTOMRIGHT", -barInset, 2)
	else
		barBox:SetPoint("TOPLEFT", view.root, "TOPLEFT", barInset, -2)
		barBox:SetPoint("BOTTOMRIGHT", view.root, "BOTTOMRIGHT", 0, 2)
	end

	if view.AuraBox then
		view.AuraBox:ClearAllPoints()
		if view.kind == "party" then
			local step = UFS.AURA_SIZE + UFS.AURA_GAP
			local auraW = step * 6 - UFS.AURA_GAP
			view._auraWidth = auraW
			view.AuraBox:SetPoint("TOPLEFT", view.root, "TOPRIGHT", 6, -4)
			view.AuraBox:SetSize(auraW, UFS.AURA_SIZE)
		else
			local barW = max(120, w - barInset)
			view._auraWidth = barW
			view.AuraBox:SetPoint("TOPLEFT", barBox, "BOTTOMLEFT", 0, -6)
			view.AuraBox:SetSize(barW, UFS.AURA_SIZE * 2 + UFS.AURA_GAP)
		end
	end

	local innerH = max(20, h - 4)
	local pad = 1
	local nameBar = view.NameBar
	local healthBar = view.HealthBar
	local powerBar = view.PowerBar
	local nameText = view.NameText
	local healthText = view.HealthText
	local powerText = view.PowerText
	local statusText = view.StatusText

	nameText:ClearAllPoints()
	healthText:ClearAllPoints()
	powerText:ClearAllPoints()
	statusText:ClearAllPoints()
	healthBar:ClearAllPoints()
	powerBar:ClearAllPoints()
	view.HealthTrack:ClearAllPoints()
	view.PowerTrack:ClearAllPoints()
	view.PowerDiv:ClearAllPoints()

	local padSide = showPortrait and (overlap + 6) or 7

	if style == "forever" and not view.simple then
		local nameH = max(12, floor(innerH * 0.30))
		local powerH = max(10, floor(innerH * 0.24))
		nameBar:Show()
		nameBar:ClearAllPoints()
		nameBar:SetPoint("TOPLEFT", barBox, "TOPLEFT", pad, -pad)
		nameBar:SetPoint("TOPRIGHT", barBox, "TOPRIGHT", -pad, -pad)
		nameBar:SetHeight(nameH)

		healthBar:SetPoint("TOPLEFT", nameBar, "BOTTOMLEFT", 0, 0)
		healthBar:SetPoint("TOPRIGHT", nameBar, "BOTTOMRIGHT", 0, 0)
		healthBar:SetPoint("BOTTOMLEFT", barBox, "BOTTOMLEFT", pad, pad + powerH)
		healthBar:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -pad, pad + powerH)

		powerBar:SetPoint("TOPLEFT", healthBar, "BOTTOMLEFT", 0, -1)
		powerBar:SetPoint("TOPRIGHT", healthBar, "BOTTOMRIGHT", 0, -1)
		powerBar:SetPoint("BOTTOMLEFT", barBox, "BOTTOMLEFT", pad, pad)
		powerBar:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -pad, pad)

		nameText:SetPoint("LEFT", nameBar, "LEFT", mirrored and 6 or (overlap + 4), 0)
		nameText:SetPoint("RIGHT", nameBar, "RIGHT", mirrored and -(overlap + 4) or -6, 0)
		nameText:SetJustifyH("CENTER")

		healthText:SetPoint("CENTER", healthBar, "CENTER", mirrored and -floor(overlap * 0.25) or floor(overlap * 0.25), 0)
		healthText:SetJustifyH("CENTER")

		powerText:SetPoint("CENTER", powerBar, "CENTER", mirrored and -floor(overlap * 0.25) or floor(overlap * 0.25), 0)
		powerText:SetJustifyH("CENTER")
	else
		local powerH = view.simple and max(6, floor(innerH * 0.24)) or max(8, floor(innerH * 0.26))
		nameBar:Hide()

		healthBar:SetPoint("TOPLEFT", barBox, "TOPLEFT", pad, -pad)
		healthBar:SetPoint("TOPRIGHT", barBox, "TOPRIGHT", -pad, -pad)
		healthBar:SetPoint("BOTTOMLEFT", barBox, "BOTTOMLEFT", pad, pad + powerH)
		healthBar:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -pad, pad + powerH)

		powerBar:SetPoint("TOPLEFT", healthBar, "BOTTOMLEFT", 0, -1)
		powerBar:SetPoint("TOPRIGHT", healthBar, "BOTTOMRIGHT", 0, -1)
		powerBar:SetPoint("BOTTOMLEFT", barBox, "BOTTOMLEFT", pad, pad)
		powerBar:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -pad, pad)

		if mirrored then
			healthText:SetPoint("LEFT", healthBar, "LEFT", 6, 0)
			healthText:SetJustifyH("LEFT")
			nameText:SetPoint("LEFT", healthText, "RIGHT", 4, 0)
			nameText:SetPoint("RIGHT", healthBar, "RIGHT", -padSide, 0)
			nameText:SetJustifyH("RIGHT")
			powerText:SetPoint("LEFT", powerBar, "LEFT", 6, 0)
			powerText:SetJustifyH("LEFT")
		else
			healthText:SetPoint("RIGHT", healthBar, "RIGHT", -6, 0)
			healthText:SetJustifyH("RIGHT")
			nameText:SetPoint("LEFT", healthBar, "LEFT", padSide, 0)
			nameText:SetPoint("RIGHT", healthText, "LEFT", -4, 0)
			nameText:SetJustifyH("LEFT")
			powerText:SetPoint("RIGHT", powerBar, "RIGHT", -6, 0)
			powerText:SetJustifyH("RIGHT")
		end
	end

	view.HealthTrack:SetAllPoints(healthBar)
	if view.HealthClip then
		view.HealthClip:ClearAllPoints()
		view.HealthClip:SetAllPoints(healthBar)
	end
	syncPredictionWidths(view, max(1, w - barInset - pad * 2))
	view.PowerTrack:SetAllPoints(powerBar)
	view.PowerDiv:SetPoint("BOTTOMLEFT", powerBar, "TOPLEFT", 0, 0)
	view.PowerDiv:SetPoint("BOTTOMRIGHT", powerBar, "TOPRIGHT", 0, 0)
	statusText:SetPoint("CENTER", healthBar, "CENTER", 0, 0)
	statusText:SetJustifyH("CENTER")

	UFS.PaintTheme(view)
end

function UFS.PaintTheme(view)
	if not view then return end
	local skin = Theme and Theme.SkinId and Theme.SkinId() or ""
	local ar, ag, ab = themeAccent()
	local br, bg, bb = themeColor("bg", 0.04, 0.10, 0.20, 1)
	local pr, pg, pb = themeColor("panel", 0.06, 0.14, 0.28, 1)
	local wbR, wbG, wbB, wbA = themeColor("windowBorder", ar, ag, ab, 0.85)
	local tr, tg, tb = themeColor("text", 0.96, 0.94, 0.88, 1)

	local plateR, plateG, plateB = max(0.03, br), max(0.04, bg), max(0.06, bb)
	local nameR, nameG, nameB = max(0.04, pr), max(0.05, pg), max(0.08, pb)
	local borderR, borderG, borderB = ar, ag, ab
	if wbA and wbA > 0 then borderR, borderG, borderB = wbR, wbG, wbB end
	local borderAlpha = 0.82
	local borderSize = 1
	local nameOutline = "OUTLINE"
	local nameTextR, nameTextG, nameTextB = tr, tg, tb

	if view.SkinTex then view.SkinTex:Hide() end
	if view.NameStone then view.NameStone:Hide() end
	if view.ClassicEdge then view.ClassicEdge:Hide() end

	if skin == "classicwow" then
		-- Modern Blizzard unit frames: dark slate plates, grey-metal rims, white names.
		plateR, plateG, plateB = 0.05, 0.055, 0.065
		nameR, nameG, nameB = 0.09, 0.10, 0.12
		borderR, borderG, borderB = 0.46, 0.48, 0.52
		borderAlpha = 0.95
		nameTextR, nameTextG, nameTextB = 1, 1, 1
		if not view.ClassicEdge and BackdropTemplateMixin and view.BarBox then
			local ce = CreateFrame("Frame", nil, view.BarBox, "BackdropTemplate")
			if ce.EnableMouse then ce:EnableMouse(false) end
			ce:SetPoint("TOPLEFT", view.BarBox, "TOPLEFT", -3, 3)
			ce:SetPoint("BOTTOMRIGHT", view.BarBox, "BOTTOMRIGHT", 3, -3)
			if ce.SetFrameLevel then
				ce:SetFrameLevel(view.ThreatBorder:GetFrameLevel() - 1)
			end
			if ce.SetBackdrop then
				ce:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
			end
			view.ClassicEdge = ce
		end
		if view.ClassicEdge then
			if view.ClassicEdge.SetBackdropBorderColor then
				view.ClassicEdge:SetBackdropBorderColor(0.62, 0.64, 0.68, 1)
			end
			view.ClassicEdge:Show()
		end
	elseif skin == "marble" then
		plateR, plateG, plateB = 0.14, 0.12, 0.10
		nameR, nameG, nameB = 0.93, 0.90, 0.85
		borderR, borderG, borderB = 0.72, 0.55, 0.24
		borderAlpha = 0.95
		borderSize = 2
		if view.NameStone then
			view.NameStone:SetTexture(media("marble"), "REPEAT", "REPEAT")
			if view.NameStone.SetHorizTile then view.NameStone:SetHorizTile(true); view.NameStone:SetVertTile(true) end
			local nw = (view.NameBar and view.NameBar.GetWidth and view.NameBar:GetWidth()) or 180
			local nh = (view.NameBar and view.NameBar.GetHeight and view.NameBar:GetHeight()) or 18
			if view.NameStone.SetTexCoord then view.NameStone:SetTexCoord(0, nw / 512, 0, nh / 512) end
			view.NameStone:SetVertexColor(1, 0.97, 0.91, 0.96)
			view.NameStone:Show()
		end
		if view.style == "forever" then
			nameTextR, nameTextG, nameTextB = 0.13, 0.11, 0.09
			nameOutline = ""
		else
			nameTextR, nameTextG, nameTextB = 0.96, 0.94, 0.88
		end
	elseif skin == "terminal" then
		plateR, plateG, plateB = 0.02, 0.03, 0.04
		nameR, nameG, nameB = 0.03, 0.05, 0.07
		borderR, borderG, borderB = 0, 0.9, 1
		borderAlpha = 0.90
		nameTextR, nameTextG, nameTextB = 0.55, 1.0, 0.68
		if view.SkinTex then
			view.SkinTex:SetTexture(media("scanlines"), "REPEAT", "REPEAT")
			if view.SkinTex.SetHorizTile then view.SkinTex:SetHorizTile(true); view.SkinTex:SetVertTile(true) end
			local w = (view.BarBox and view.BarBox.GetWidth and view.BarBox:GetWidth()) or 220
			local h = (view.BarBox and view.BarBox.GetHeight and view.BarBox:GetHeight()) or 54
			if view.SkinTex.SetTexCoord then view.SkinTex:SetTexCoord(0, w / 64, 0, h / 64) end
			view.SkinTex:SetVertexColor(1, 1, 1, 0.65)
			view.SkinTex:Show()
		end
	end

	view.Bg:SetVertexColor(plateR, plateG, plateB, 0.95)
	view.NameBg:SetVertexColor(nameR, nameG, nameB, 0.96)
	view.NameDiv:SetVertexColor(borderR, borderG, borderB, skin == "terminal" and 0.45 or 0.35)
	view.HealthTrack:SetVertexColor(plateR, plateG, plateB, 0.95)
	view.PowerTrack:SetVertexColor(plateR * 0.85, plateG * 0.85, plateB * 0.95, 0.95)
	view.PowerDiv:SetVertexColor(0, 0, 0, 0.9)
	view.Rim:SetVertexColor(borderR, borderG, borderB, view.style == "flare" and 0.65 or 0.35)
	skinBorder(view.BarBox, borderR, borderG, borderB, borderAlpha, borderSize)

	view.PortraitBg:SetVertexColor(0.03, 0.03, 0.04, 1)
	view.PortraitRing:SetVertexColor(borderR, borderG, borderB, 1)
	view.BadgeBg:SetVertexColor(0.06, 0.05, 0.04, 0.98)
	view.BadgeRing:SetVertexColor(borderR, borderG, borderB, 1)

	setGradient(view.HealthShade, 1, 1, 1, 0.16, 0, 0, 0, 0.26)
	setGradient(view.PowerShade, 1, 1, 1, 0.10, 0, 0, 0, 0.25)

	local ts = view.textScale or 1
	applyFont(view.NameText, "label", 0.92 * ts, nameOutline)
	applyFont(view.HealthText, "number", 0.92 * ts)
	applyFont(view.PowerText, "small", 0.90 * ts)
	applyFont(view.LevelText, "small", 0.88 * ts)
	applyFont(view.StatusText, "small", 0.95 * ts)
	if view.ThreatText then applyFont(view.ThreatText, "small", 0.78 * ts) end

	view.NameText:SetTextColor(nameTextR, nameTextG, nameTextB, 1)
	if nameOutline == "" then
		if view.NameText.SetShadowOffset then view.NameText:SetShadowOffset(0, 0) end
		if view.NameText.SetShadowColor then view.NameText:SetShadowColor(0, 0, 0, 0) end
	end
	view.HealthText:SetTextColor(1, 1, 1, 1)
	view.PowerText:SetTextColor(0.92, 0.94, 0.98, 1)
	view.LevelText:SetTextColor(1, 0.92, 0.72, 1)
	view.StatusText:SetTextColor(0.85, 0.85, 0.85, 1)

	view._auraBorderR = borderR
	view._auraBorderG = borderG
	view._auraBorderB = borderB
	view._auraBorderA = borderAlpha
	if view.AuraButtons then
		for _, btn in ipairs(view.AuraButtons) do
			if btn.Count then applyFont(btn.Count, "small", 0.78 * ts) end
			if not btn._isHarmful and not btn._isStealable then
				UFS.PaintAuraBorder(btn, borderR, borderG, borderB, borderAlpha)
			end
		end
	end
end

-- Aura border colour: debuff type colour, gold for stealable buffs, or active skin border.
function UFS.AuraBorderColor(isHarmful, dispelName, isStealable, view)
	if isHarmful then
		local dtc = rawget(_G, "DebuffTypeColor")
		local c = (type(dispelName) == "string" and dtc and dtc[dispelName])
			or (type(dispelName) == "string" and UFS.DEBUFF_COLORS[dispelName])
			or UFS.DEBUFF_COLORS.default
		return c.r or c[1], c.g or c[2], c.b or c[3], 1
	end
	if isStealable == true then
		local c = UFS.DEBUFF_COLORS.stealable
		return c[1], c[2], c[3], 1
	end
	if view and view._auraBorderR then
		return view._auraBorderR, view._auraBorderG, view._auraBorderB, view._auraBorderA or 0.9
	end
	return 0.35, 0.38, 0.44, 0.9
end

function UFS.PaintAuraBorder(btn, r, g, b, a)
	if btn and btn.Overlay then
		skinBorder(btn.Overlay, r, g, b, a or 1, 1, "OVERLAY")
	end
end

function UFS.AcquireAuraButton(view, index)
	if not (view and view.AuraBox) then return nil end
	local existing = view.AuraButtons[index]
	if existing then return existing end

	local btn = CreateFrame("Button", nil, view.AuraBox)
	btn:SetSize(UFS.AURA_SIZE, UFS.AURA_SIZE)
	if btn.EnableMouse then btn:EnableMouse(true) end

	local bg = btn:CreateTexture(nil, "BACKGROUND", nil, 0)
	bg:SetTexture(media("white"))
	bg:SetAllPoints(btn)
	bg:SetVertexColor(0.04, 0.04, 0.05, 0.92)

	local icon = btn:CreateTexture(nil, "ARTWORK", nil, 0)
	icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
	icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
	if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end

	local okCd, cd = pcall(CreateFrame, "Cooldown", nil, btn, "CooldownFrameTemplate")
	if not okCd or not cd then
		cd = CreateFrame("Cooldown", nil, btn)
	end
	cd:SetAllPoints(icon)
	if cd.SetReverse then cd:SetReverse(true) end
	if cd.SetDrawEdge then cd:SetDrawEdge(false) end
	if cd.SetDrawBling then cd:SetDrawBling(false) end
	if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
	cd.noCooldownCount = true
	cd:Hide()

	local overlay = CreateFrame("Frame", nil, btn)
	overlay:SetAllPoints(btn)
	if overlay.SetFrameLevel and cd.GetFrameLevel and btn.GetFrameLevel then
		overlay:SetFrameLevel(max(cd:GetFrameLevel(), btn:GetFrameLevel()) + 2)
	end

	local count = overlay:CreateFontString(nil, "OVERLAY")
	count:SetPoint("BOTTOMRIGHT", overlay, "BOTTOMRIGHT", -1, 1)
	count:SetJustifyH("RIGHT")
	applyFont(count, "small", 0.78 * (view.textScale or 1))
	count:SetTextColor(1, 1, 1, 1)
	count:Hide()

	btn.Bg = bg
	btn.Icon = icon
	btn.Cooldown = cd
	btn.Overlay = overlay
	btn.Count = count
	btn._isHarmful = false
	btn._isStealable = false
	btn._isMine = false
	btn._auraSize = UFS.AURA_SIZE

	UFS.PaintAuraBorder(btn, UFS.AuraBorderColor(false, nil, false, view))
	view.AuraButtons[index] = btn
	return btn
end

function UFS.LayoutAuraButtons(view, firstCount, secondCount)
	if not (view and view.AuraBox and view.AuraButtons) then return end
	local gap, ggap = UFS.AURA_GAP, UFS.AURA_GROUP_GAP
	local maxW = max(UFS.AURA_SIZE_MINE, view._auraWidth or 202)

	local function layoutGroup(startIdx, count, startY)
		if count <= 0 then return startY, false end
		local x, y, rowH = 0, startY, 0
		for i = 0, count - 1 do
			local btn = view.AuraButtons[startIdx + i]
			if btn then
				local sz = btn._auraSize or (btn._isMine and UFS.AURA_SIZE_MINE or UFS.AURA_SIZE)
				if x > 0 and (x + sz) > maxW then
					y = y + rowH + gap
					x = 0
					rowH = 0
				end
				btn:ClearAllPoints()
				btn:SetPoint("TOPLEFT", view.AuraBox, "TOPLEFT", x, -y)
				btn:Show()
				x = x + sz + gap
				rowH = max(rowH, sz)
			end
		end
		return y + rowH, true
	end

	local firstEndY, hasFirst = layoutGroup(1, firstCount, 0)
	local secondStartY = hasFirst and (firstEndY + ggap) or 0
	local secondEndY, hasSecond = layoutGroup(firstCount + 1, secondCount, secondStartY)

	local total = firstCount + secondCount
	for i = total + 1, #view.AuraButtons do
		view.AuraButtons[i]:Hide()
	end

	local usedH = hasSecond and secondEndY or (hasFirst and firstEndY or 0)
	view._auraUsedHeight = usedH
	if view.AuraBox.SetHeight then
		view.AuraBox:SetHeight(max(1, usedH))
	end
end

function UFS.ClearAuras(view)
	if not (view and view.AuraButtons) then return end
	local tt = rawget(_G, "GameTooltip")
	for _, btn in ipairs(view.AuraButtons) do
		if tt and tt.IsOwned and tt:IsOwned(btn) and tt.Hide then tt:Hide() end
		btn:Hide()
	end
	view._auraUsedHeight = 0
	if view.AuraBox and view.AuraBox.SetHeight then
		view.AuraBox:SetHeight(1)
	end
end

function UFS.ApplySampleAuras(view, samples)
	if not (view and view.AuraBox) then return end
	if type(samples) ~= "table" or #samples == 0 then
		UFS.ClearAuras(view)
		return
	end
	local buffs, debuffs = {}, {}
	for _, s in ipairs(samples) do
		if s.isHarmful then debuffs[#debuffs + 1] = s else buffs[#buffs + 1] = s end
	end
	local idx = 0
	local function placeGroup(list, isHarmful)
		for _, s in ipairs(list) do
			if idx >= UFS.MAX_AURAS then break end
			idx = idx + 1
			local btn = UFS.AcquireAuraButton(view, idx)
			btn._isHarmful = isHarmful
			btn._isStealable = s.isStealable and true or false
			btn._isMine = s.mine and true or false
			local sz = btn._isMine and UFS.AURA_SIZE_MINE or UFS.AURA_SIZE
			btn._auraSize = sz
			if btn.SetSize then btn:SetSize(sz, sz) end
			if s.icon and btn.Icon.SetTexture then btn.Icon:SetTexture(s.icon) end
			UFS.PaintAuraBorder(btn, UFS.AuraBorderColor(isHarmful, s.dispelName, s.isStealable, view))
			if btn.Cooldown then
				if btn.Cooldown.Clear then btn.Cooldown:Clear() end
				btn.Cooldown:Hide()
			end
			if type(s.applications) == "number" and s.applications > 1 then
				btn.Count:SetText(tostring(floor(s.applications)))
				btn.Count:Show()
			else
				btn.Count:SetText("")
				btn.Count:Hide()
			end
		end
	end
	placeGroup(buffs, false)
	local firstCount = idx
	placeGroup(debuffs, true)
	UFS.LayoutAuraButtons(view, firstCount, idx - firstCount)
end

function UFS.ApplySample(view, sample)
	if not (view and sample) then return end
	local style = UFS.NormalizeStyle(sample.style or view.style)
	if style ~= view.style then UFS.ApplyStyle(view, style) end

	local name = sample.name or ""
	if style == "addon" and sample.level and tostring(sample.level) ~= "" then
		name = tostring(sample.level) .. " " .. name
	end
	view.NameText:SetText(name)
	view.LevelText:SetText(tostring(sample.level or ""))

	local hpPct = sample.hpPct or 75
	view.HealthBar:SetMinMaxValues(0, 100)
	view.HealthBar:SetValue(hpPct)
	UFS.ClearHealthPrediction(view)
	if sample.myHealPct and view.MyHealBar then
		view.MyHealBar:SetMinMaxValues(0, 100)
		view.MyHealBar:SetValue(sample.myHealPct)
	end
	if sample.otherHealPct and view.OtherHealBar then
		view.OtherHealBar:SetMinMaxValues(0, 100)
		view.OtherHealBar:SetValue(sample.otherHealPct)
	end
	if sample.absorbPct and view.AbsorbBar then
		view.AbsorbBar:SetMinMaxValues(0, 100)
		view.AbsorbBar:SetValue(sample.absorbPct)
	end
	if sample.healAbsorbPct and view.HealAbsorbBar then
		view.HealAbsorbBar:SetMinMaxValues(0, 100)
		view.HealAbsorbBar:SetValue(sample.healAbsorbPct)
	end
	local hr, hg, hb = UFS.Color(sample.healthKey or "PALADIN")
	view.HealthBar:SetStatusBarColor(hr, hg, hb, 1)
	local hpText
	if sample.hpText ~= nil then
		hpText = sample.hpText
	elseif sample.healthTextMode ~= nil then
		hpText = UFS.FormatHealthText(sample.healthTextMode, sample.hp or 3000, sample.hpMax or 4000, hpPct)
	else
		hpText = floor(hpPct + 0.5) .. "%"
	end
	view.HealthText:SetText(hpText)

	local pwPct = sample.pwPct or 65
	view.PowerBar:SetMinMaxValues(0, 100)
	view.PowerBar:SetValue(pwPct)
	local pr, pg, pb = UFS.Color(sample.powerKey or "mana")
	view.PowerBar:SetStatusBarColor(pr, pg, pb, 1)
	view.PowerText:SetText(tostring(sample.powerText or "1800"))

	if sample.status and sample.status ~= "" then
		view.StatusText:SetText(sample.status)
		view.StatusText:Show()
		view.HealthText:Hide()
	else
		view.StatusText:Hide()
		view.HealthText:SetShown(hpText ~= "")
	end

	if view.Portrait and view.Portrait.SetTexture then
		if sample.classToken and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[sample.classToken] then
			view.Portrait:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
			local l, r, t, b = unpack(CLASS_ICON_TCOORDS[sample.classToken])
			view.Portrait:SetTexCoord(l + 0.02, r - 0.02, t + 0.02, b - 0.02)
		elseif sample.portrait then
			view.Portrait:SetTexture(sample.portrait)
			view.Portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		else
			view.Portrait:SetTexture("Interface\\Icons\\INV_Misc_Head_Undead_01")
			view.Portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
	end
end

-- Cast / Channel bar builder shared between live player castbar and previews.
function UFS.BuildCastBar(frame, opts)
	opts = opts or {}
	local w = opts.width or UFS.SIZES.castbar.w
	local h = opts.height or UFS.SIZES.castbar.h
	frame:SetSize(w, h)

	local iconBox = CreateFrame("Frame", nil, frame)
	iconBox:SetSize(h, h)
	iconBox:SetPoint("LEFT", frame, "LEFT", 0, 0)
	local iconBg = iconBox:CreateTexture(nil, "BACKGROUND", nil, 0)
	iconBg:SetTexture(media("white"))
	iconBg:SetAllPoints(iconBox)
	local icon = iconBox:CreateTexture(nil, "ARTWORK", nil, 0)
	icon:SetPoint("TOPLEFT", iconBox, "TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", iconBox, "BOTTOMRIGHT", -2, 2)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	local barBox = CreateFrame("Frame", nil, frame)
	barBox:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 3, 0)
	barBox:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	local bg = barBox:CreateTexture(nil, "BACKGROUND", nil, 0)
	bg:SetTexture(media("white"))
	bg:SetAllPoints(barBox)

	local scan = barBox:CreateTexture(nil, "BACKGROUND", nil, 1)
	scan:SetAllPoints(barBox)
	scan:Hide()

	local bar = newBar(barBox, 1)
	bar:SetPoint("TOPLEFT", barBox, "TOPLEFT", 1, -1)
	bar:SetPoint("BOTTOMRIGHT", barBox, "BOTTOMRIGHT", -1, 1)

	local shade = bar:CreateTexture(nil, "ARTWORK", nil, 1)
	shade:SetTexture(media("white"))
	shade:SetAllPoints(bar)

	local textHost = CreateFrame("Frame", nil, barBox)
	if textHost.SetFrameLevel then textHost:SetFrameLevel(barBox:GetFrameLevel() + 4) end
	textHost:SetAllPoints(bar)

	local spellText = textHost:CreateFontString(nil, "OVERLAY")
	spellText:SetWordWrap(false)
	spellText:SetJustifyH("LEFT")
	spellText:SetPoint("LEFT", textHost, "LEFT", 6, 0)

	local timeText = textHost:CreateFontString(nil, "OVERLAY")
	timeText:SetWordWrap(false)
	timeText:SetJustifyH("RIGHT")
	timeText:SetPoint("RIGHT", textHost, "RIGHT", -6, 0)
	spellText:SetPoint("RIGHT", timeText, "LEFT", -6, 0)

	local cb = {
		root = frame,
		IconBox = iconBox,
		IconBg = iconBg,
		Icon = icon,
		BarBox = barBox,
		Bg = bg,
		Scan = scan,
		Bar = bar,
		Shade = shade,
		SpellText = spellText,
		TimeText = timeText,
		kind = "cast",
	}
	frame.psCastView = cb
	UFS.PaintCastTheme(cb)
	return cb
end

function UFS.PaintCastTheme(cb)
	if not cb then return end
	local skin = Theme and Theme.SkinId and Theme.SkinId() or ""
	local ar, ag, ab = themeAccent()
	local bgr, bgg, bgb = themeColor("bg", 0.04, 0.10, 0.20, 1)
	local brR, brG, brB, brA = themeColor("border", ar, ag, ab, 0.85)
	if (brA or 0) <= 0 then brR, brG, brB = ar, ag, ab end

	local bgR, bgG, bgB = max(0.03, bgr), max(0.04, bgg), max(0.06, bgb)
	local edgeR, edgeG, edgeB = brR, brG, brB
	local edgeSize = 1
	if cb.Scan then cb.Scan:Hide() end

	if skin == "marble" then
		bgR, bgG, bgB = 0.14, 0.12, 0.10
		edgeR, edgeG, edgeB = 0.72, 0.55, 0.24
		edgeSize = 2
	elseif skin == "terminal" then
		bgR, bgG, bgB = 0.02, 0.03, 0.04
		edgeR, edgeG, edgeB = 0, 0.9, 1
		if cb.Scan then
			cb.Scan:SetTexture(media("scanlines"), "REPEAT", "REPEAT")
			if cb.Scan.SetHorizTile then cb.Scan:SetHorizTile(true); cb.Scan:SetVertTile(true) end
			local w = (cb.BarBox and cb.BarBox.GetWidth and cb.BarBox:GetWidth()) or 208
			local h = (cb.BarBox and cb.BarBox.GetHeight and cb.BarBox:GetHeight()) or 24
			if cb.Scan.SetTexCoord then cb.Scan:SetTexCoord(0, w / 64, 0, h / 64) end
			cb.Scan:SetVertexColor(1, 1, 1, 0.55)
			cb.Scan:Show()
		end
	elseif skin == "classicwow" then
		bgR, bgG, bgB = 0.05, 0.055, 0.065
		edgeR, edgeG, edgeB = 0.46, 0.48, 0.52
	end

	cb.IconBg:SetVertexColor(bgR, bgG, bgB, 0.95)
	cb.Bg:SetVertexColor(bgR, bgG, bgB, 0.95)
	local unintRGB = { 0.52, 0.54, 0.58, 1 }
	local cr, cg, cbCol
	if cb.kickReady then
		cr, cg, cbCol = 0.30, 0.72, 0.36
	else
		cr, cg, cbCol = UFS.Color(cb.kind == "channel" and "channel" or "cast")
	end

	setGradient(cb.Shade, 1, 1, 1, 0.14, 0, 0, 0, 0.24)
	applyFont(cb.SpellText, "small", 0.92)
	applyFont(cb.TimeText, "number", 0.88)
	cb.SpellText:SetTextColor(1, 1, 1, 1)
	cb.TimeText:SetTextColor(1, 1, 1, 1)

	if cb.notInterruptibleSecret ~= nil and CC and CC.SetVertexColorFromBool then
		local barTex = cb.Bar.GetStatusBarTexture and cb.Bar:GetStatusBarTexture()
		cb.Bar:SetStatusBarColor(1, 1, 1, 1)
		if barTex then
			CC.SetVertexColorFromBool(barTex, cb.notInterruptibleSecret, unintRGB, { cr, cg, cbCol, 1 })
		end
		skinBorder(cb.IconBox, edgeR, edgeG, edgeB, 0.85, edgeSize)
		skinBorder(cb.BarBox, edgeR, edgeG, edgeB, 0.85, edgeSize)
	elseif cb.notInterruptible == true then
		skinBorder(cb.IconBox, 0.68, 0.70, 0.74, 0.95, edgeSize)
		skinBorder(cb.BarBox, 0.68, 0.70, 0.74, 0.95, edgeSize)
		cb.Bar:SetStatusBarColor(0.52, 0.54, 0.58, 1)
	else
		skinBorder(cb.IconBox, edgeR, edgeG, edgeB, 0.85, edgeSize)
		skinBorder(cb.BarBox, edgeR, edgeG, edgeB, 0.85, edgeSize)
		cb.Bar:SetStatusBarColor(cr, cg, cbCol, 1)
	end
end

function UFS.ApplyCastSample(cb, sample)
	if not (cb and sample) then return end
	cb.kind = sample.kind == "channel" and "channel" or "cast"
	cb.Bar:SetMinMaxValues(0, 100)
	cb.Bar:SetValue(sample.pct or 55)
	cb.SpellText:SetText(sample.label or "")
	cb.TimeText:SetText(sample.timeText or "0.3")
	cb.Icon:SetTexture(sample.icon or "Interface\\Icons\\Spell_Holy_HolyBolt")
	UFS.PaintCastTheme(cb)
end
