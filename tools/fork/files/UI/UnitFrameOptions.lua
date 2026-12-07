-- AzerothRoute Unit Frames settings page: live Player/Target/Cast preview,
-- 3 visual frame-style cards, Look options, and categorized colour picker (GPL-3.0-only).
local ns = AzerothRoute
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local UFS, UF, Compat = ns.UnitFrameSkin, ns.UnitFrames, ns.Compat
if not (UFS and UF and ns.RegisterOptions) then return end

local floor, max, min = math.floor, math.max, math.min
local PAGE = L["Unit frames"]
local KEY = "unitframes"

local function className(c)
	return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c[1]]) or L[c[2]]
end

local function samplePlayerIdentity()
	local name = "Garrus Solliden"
	local class = "PALADIN"
	if Compat and Compat.UnitFullName then
		local full, first = Compat.UnitFullName("player")
		if type(full) == "string" and full ~= "" then
			name = ns.Get("unitFrames.fullNames") and full or (first or full)
		end
	elseif UnitName and Compat and Compat.Readable then
		local n = Compat.Readable(UnitName("player"))
		if type(n) == "string" and n ~= "" then name = n end
	end
	if UnitClass and Compat and Compat.Readable then
		local _, c = UnitClass("player")
		c = Compat.Readable(c)
		if type(c) == "string" and UFS.CLASS_SET[c] then class = c end
	end
	return name, class
end

local SAMPLE_TARGET_AURAS = {
	{ icon = "Interface\\Icons\\Spell_Holy_FistOfJustice", isHarmful = false },
	{ icon = "Interface\\Icons\\Spell_Holy_DevotionAura", isHarmful = false },
	{ icon = "Interface\\Icons\\Spell_Holy_SealOfWisdom", isHarmful = false, applications = 3 },
	{ icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain", isHarmful = true, dispelName = "Magic" },
}

local function buildPreview(host)
	local panel = CreateFrame("Frame", nil, host)
	Theme.Skin(panel, "panel")

	local pHolder = CreateFrame("Frame", nil, panel)
	local pView = UFS.BuildUnitFrame(pHolder, { kind = "player", mirrored = false })

	local tHolder = CreateFrame("Frame", nil, panel)
	local tView = UFS.BuildUnitFrame(tHolder, { kind = "target", mirrored = true, auras = true })

	local chHolder = CreateFrame("Frame", nil, panel)
	local chView = UFS.BuildCastBar(chHolder, { width = 200, height = 22 })

	local caHolder = CreateFrame("Frame", nil, panel)
	local caView = UFS.BuildCastBar(caHolder, { width = 200, height = 22 })

	local function paint()
		local style = UFS.NormalizeStyle(ns.Get("unitFrames.style"))
		local healthTextMode = UFS.NormalizeHealthText(ns.Get("unitFrames.healthText"))
		local playerName, playerClass = samplePlayerIdentity()
		local targetName = ns.Get("unitFrames.fullNames") and "Archmage Vargoth" or L["Target"]
		UFS.ApplyStyle(pView, style, { mirrored = false })
		UFS.ApplyStyle(tView, style, { mirrored = true })
		UFS.ApplySample(pView, {
			style = style,
			healthTextMode = healthTextMode,
			name = playerName,
			level = 60,
			hp = 3000,
			hpMax = 4000,
			hpPct = 75,
			pwPct = 70,
			powerText = "1800",
			healthKey = playerClass,
			powerKey = "mana",
			classToken = playerClass,
		})
		UFS.ApplySample(tView, {
			style = style,
			healthTextMode = healthTextMode,
			name = targetName,
			level = 60,
			hp = 3000,
			hpMax = 4000,
			hpPct = 75,
			pwPct = 70,
			powerText = "1800",
			healthKey = "neutral",
			powerKey = "mana",
			classToken = playerClass,
		})
		if ns.Get("unitFrames.targetAuras") then
			UFS.ApplySampleAuras(tView, SAMPLE_TARGET_AURAS)
		else
			UFS.ClearAuras(tView)
		end
		UFS.ApplyCastSample(chView, {
			kind = "channel",
			pct = 62,
			label = L["Sample Channel"],
			timeText = "0.3",
			icon = "Interface\\Icons\\Spell_Frost_FrostBolt02",
		})
		UFS.ApplyCastSample(caView, {
			kind = "cast",
			pct = 48,
			label = L["Sample Cast"],
			timeText = "0.3",
			icon = "Interface\\Icons\\Spell_Fire_FireBolt02",
		})
	end

	W.Painter(panel, paint)
	paint()

	function panel:Layout(width)
		local style = UFS.NormalizeStyle(ns.Get("unitFrames.style"))
		local sz = UFS.SizeFor("player", style)
		local pw, ph = sz.w, sz.h
		local pad = 14
		local gap = 12
		local auraGap = 56
		local cw, ch = 200, 22
		local height

		pHolder:ClearAllPoints()
		tHolder:ClearAllPoints()
		chHolder:ClearAllPoints()
		caHolder:ClearAllPoints()

		if width >= 540 then
			local scale = min(1, max(0.70, (width - pad * 2 - gap) / (pw * 2)))
			pHolder:SetScale(scale)
			tHolder:SetScale(scale)
			chHolder:SetScale(scale)
			caHolder:SetScale(scale)
			pHolder:SetPoint("TOPLEFT", self, "TOPLEFT", pad / scale, -pad / scale)
			tHolder:SetPoint("TOPRIGHT", self, "TOPRIGHT", -pad / scale, -pad / scale)
			chHolder:SetPoint("TOPLEFT", pHolder, "BOTTOMLEFT", 0, -auraGap / scale)
			caHolder:SetPoint("TOPRIGHT", tHolder, "BOTTOMRIGHT", 0, -auraGap / scale)
			height = floor((pad * 2 + ph + auraGap + ch) * scale + 0.5)
		else
			local scale = min(1, max(0.68, (width - pad * 2) / pw))
			pHolder:SetScale(scale)
			tHolder:SetScale(scale)
			chHolder:SetScale(scale)
			caHolder:SetScale(scale)
			pHolder:SetPoint("TOP", self, "TOP", 0, -pad / scale)
			tHolder:SetPoint("TOP", pHolder, "BOTTOM", 0, -gap / scale)
			chHolder:SetPoint("TOP", tHolder, "BOTTOM", 0, -(auraGap + 4) / scale)
			caHolder:SetPoint("TOP", chHolder, "BOTTOM", 0, -8 / scale)
			height = floor(pad * 2 + (ph * 2 + gap + auraGap + 4 + ch * 2 + 8) * scale + 0.5)
		end
		-- Reserve actual frame height so the options shell never renders an empty band.
		self:SetHeight(height)
		return height
	end

	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "unitFrames" or path:match("^unitFrames%.")) then
			paint()
		end
	end)

	panel.pView, panel.tView, panel.chView, panel.caView = pView, tView, chView, caView
	return panel
end

local function styleCardDrawer(styleId)
	return function(art)
		local bg = art:CreateTexture(nil, "BACKGROUND", nil, 0)
		bg:SetTexture(Theme.Media and Theme.Media("white") or "Interface\\Buttons\\WHITE8x8")
		bg:SetAllPoints(art)

		local holder = CreateFrame("Frame", nil, art)
		local view = UFS.BuildUnitFrame(holder, { kind = "player", style = styleId })
		holder:SetScale(0.60)
		holder:SetPoint("CENTER", art, "CENTER", 0, 0)

		local function paintCard()
			local r, g, b = Theme.Color("bg")
			bg:SetVertexColor(r * 0.7, g * 0.7, b * 0.7, 1)
			UFS.ApplyStyle(view, styleId, { mirrored = false })
			UFS.ApplySample(view, {
				style = styleId,
				name = "Garrus",
				level = 1,
				hpPct = 75,
				pwPct = 70,
				powerText = "1800",
				healthKey = "PALADIN",
				powerKey = "mana",
				classToken = "PALADIN",
			})
		end
		W.Painter(art, paintCard)
		paintCard()
	end
end

-- Classic is the game's own UI (Theme.NativeUI): the replacements are unavailable, and say why.
local function nativeUI()
	return Theme and Theme.NativeUI and Theme.NativeUI() or false
end
local function nativeWhy()
	if nativeUI() then return L["Classic uses the game's own frames. Choose another skin to turn this on."] end
end

local function mainOff()
	return nativeUI() or not ns.Get("unitFrames.mainEnabled")
end

local function resetAllColours()
	local keys = {}
	for k in pairs(UFS.DEFAULT_COLORS) do keys[#keys + 1] = "unitFrames.colors." .. k end
	for _, c in ipairs(UFS.CLASSES) do keys[#keys + 1] = "unitFrames.colors." .. c[1] end
	if ns.Batch then
		ns.Batch(function()
			for _, k in ipairs(keys) do ns.Set(k, nil) end
		end)
	else
		for _, k in ipairs(keys) do ns.Set(k, nil) end
	end
end

local function colourControl(key, labelText, searchTags)
	return {
		kind = "color",
		key = "unitFrames.colors." .. key,
		label = labelText,
		search = searchTags,
		help = L["Right-click to reset this colour to its default."],
		shown = function() return UFS.Color(key) end,
	}
end

local framesTab = L["Frames"]
local coloursTab = L["Colours"]

local classControls = {}
for _, c in ipairs(UFS.CLASSES) do
	classControls[#classControls + 1] = colourControl(c[1], className(c), "unit frames class color colour health")
end

local ORDER = 31
local ICON = "layers"
local SUBTITLE = L["Custom player, target, focus, pet, party, boss and raid frames."]

local specs = {
	-- Tab 1: Frames
	{
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		subtitle = SUBTITLE,
		tab = framesTab, lead = true, section = L["Enable frames"], move = "uf_player",
		preview = buildPreview, previewBeside = true,
		controls = {
			{ kind = "toggle", key = "unitFrames.mainEnabled", disabled = nativeUI, disabledWhy = nativeWhy, label = L["Main frames"],
				search = "unit frames player target pet focus enable",
				help = L["Your player, target, pet, target of target and focus frames."] },
			{ kind = "toggle", key = "unitFrames.partyEnabled", disabled = nativeUI, disabledWhy = nativeWhy, label = L["Party frames"],
				search = "party frames group allies unit frames",
				help = L["Custom frames for your party members."] },
			{ kind = "toggle", key = "unitFrames.bossEnabled", disabled = nativeUI, disabledWhy = nativeWhy, label = L["Boss frames"],
				search = "boss frames encounter castbar unit frames",
				help = L["Custom frames for up to 5 boss encounters."] },
			{ kind = "toggle", key = "unitFrames.raidEnabled", disabled = nativeUI, disabledWhy = nativeWhy, label = L["Raid frames"],
				search = "raid frames group health range dispel unit frames",
				help = L["Custom raid group frames with range fade and dispel highlights."] },
			{ kind = "toggle", key = "unitFrames.castBarEnabled", disabled = nativeUI, disabledWhy = nativeWhy, label = L["Player cast bar"],
				search = "cast bar channel spell timer player",
				help = L["Replaces the default player spell cast and channel bar."] },
			{ kind = "toggle", key = "unitFrames.petEnabled", label = L["Pet frame"], disabled = mainOff, disabledWhy = nativeWhy,
				search = "pet frame companion hunter warlock",
				help = L["Show the custom pet frame when Main frames is enabled."] },
			{ kind = "toggle", key = "unitFrames.targetOfTargetEnabled", label = L["Target of Target"], disabled = mainOff, disabledWhy = nativeWhy,
				search = "target of target tot unit frames",
				help = L["Show the Target of Target frame when Main frames is enabled."] },
			{ kind = "toggle", key = "unitFrames.focusEnabled", label = L["Focus frame"], disabled = mainOff, disabledWhy = nativeWhy,
				search = "focus frame unit frames",
				help = L["Show the custom focus frame when Main frames is enabled."] },
		},
	},
	(ns.UI and ns.UI.Options and ns.UI.Options.PresetCards) and {
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		tab = framesTab, section = L["Frame styles"],
		controls = {
			ns.UI.Options.PresetCards({
				search = "unit frames preset default forever clean modern raid compact bars",
				presets = {
					{ value = "default", label = L["Default"], set = {}, draw = styleCardDrawer("forever") },
					{ value = "forever_clean", label = L["Forever Clean"],
						help = L["Clean Forever-styled player, target, party and boss frames."],
						set = {
							["unitFrames.mainEnabled"] = true,
							["unitFrames.partyEnabled"] = true,
							["unitFrames.bossEnabled"] = true,
							["unitFrames.castBarEnabled"] = true,
							["unitFrames.style"] = "forever",
							["unitFrames.damageTrail"] = true,
							["unitFrames.lowHealthTint"] = false,
						},
						draw = styleCardDrawer("forever") },
					{ value = "modern_raid", label = L["Modern Raid"],
						help = L["Modern overlay frames with party, raid, boss and both health formats."],
						set = {
							["unitFrames.mainEnabled"] = true,
							["unitFrames.partyEnabled"] = true,
							["unitFrames.bossEnabled"] = true,
							["unitFrames.raidEnabled"] = true,
							["unitFrames.castBarEnabled"] = true,
							["unitFrames.style"] = "flare",
							["unitFrames.healthText"] = "both",
							["unitFrames.damageTrail"] = true,
							["unitFrames.lowHealthTint"] = true,
						},
						draw = styleCardDrawer("flare") },
					{ value = "compact_addon", label = L["Compact Bars"],
						help = L["Compact bar-only frames suited for raiding."],
						set = {
							["unitFrames.mainEnabled"] = true,
							["unitFrames.partyEnabled"] = true,
							["unitFrames.bossEnabled"] = true,
							["unitFrames.raidEnabled"] = true,
							["unitFrames.castBarEnabled"] = true,
							["unitFrames.style"] = "addon",
							["unitFrames.simplePet"] = true,
							["unitFrames.simpleToT"] = true,
							["unitFrames.onlyMyDebuffs"] = true,
							["unitFrames.scale"] = 0.95,
						},
						draw = styleCardDrawer("addon") },
				},
			}),
		},
	} or nil,
	{
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		tab = framesTab, section = L["Look"],
		controls = {
			{ kind = "dropdown", key = "unitFrames.style", label = L["Frame style"],
				search = "frame style forever modern addon portrait layout",
				choices = {
					{ value = "forever", label = L["Forever"] },
					{ value = "flare", label = L["Modern"] },
					{ value = "addon", label = L["Addon"] },
				} },
			{ kind = "dropdown", key = "unitFrames.healthText", label = L["Health text"],
				choices = {
					{ value = "percent", label = L["Percentage"] },
					{ value = "numeric", label = L["Numeric value"] },
					{ value = "both", label = L["Both"] },
					{ value = "none", label = L["None"] },
				},
				search = "health text status text percentage numeric value both none hp",
				help = L["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] },
			{ kind = "toggle", key = "unitFrames.targetAuras", label = L["Target buffs & debuffs"], disabled = mainOff, disabledWhy = nativeWhy,
				search = "target buffs debuffs auras icons timers tooltips unit frames",
				help = L["Show buffs and debuffs beneath the target frame."] },
			{ kind = "toggle", key = "unitFrames.onlyMyDebuffs", label = L["Only my debuffs on target"], disabled = mainOff, disabledWhy = nativeWhy,
				search = "target debuffs player own mine filter auras",
				help = L["Show only debuffs you applied on the target frame."] },
			{ kind = "toggle", key = "unitFrames.targetCastBarEnabled", label = L["Target & focus cast bars"], disabled = mainOff, disabledWhy = nativeWhy,
				search = "target focus cast bar spell channel interrupt unit frames",
				help = L["Show spell cast and channel bars beneath the target and focus frames."] },
			{ kind = "toggle", key = "unitFrames.damageTrail", label = L["Damage trail"], disabled = mainOff, disabledWhy = nativeWhy,
				search = "damage trail health ease absorb bar",
				help = L["Smooth delayed health trail behind incoming damage."] },
			{ kind = "toggle", key = "unitFrames.lowHealthTint", label = L["Low-health warning tint"], disabled = mainOff, disabledWhy = nativeWhy,
				search = "low health warning tint red vignette",
				help = L["Subtle red warning tint when your health drops low."] },
			{ kind = "toggle", key = "unitFrames.fullNames", label = L["Full player names"],
				search = "full player names surname unit frames",
				help = L["Show surnames alongside character names on unit frames."] },
			{ kind = "toggle", key = "unitFrames.simplePet", label = L["Simple pet frame"],
				search = "simple pet frame compact portrait",
				help = L["Use a compact portrait-less bar for your pet."] },
			{ kind = "toggle", key = "unitFrames.simpleToT", label = L["Simple Target of Target"],
				search = "simple target of target compact portrait",
				help = L["Use a compact portrait-less bar for Target of Target."] },
			{ kind = "slider", key = "unitFrames.scale", label = L["Frame scale"],
				min = 0.7, max = 1.4, step = 0.05, format = "%.2f",
				search = "unit frames scale size",
				help = L["Scale of the custom unit frames."] },
		},
	},

	-- Tab 2: Colours
	{
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		tab = coloursTab, section = L["Health"],
		preview = buildPreview, previewBeside = true,
		controls = {
			colourControl("defaultHealth", L["Default health"], "default health bar color colour"),
			colourControl("tappedOffline", L["Tapped / Offline"], "tapped offline dead ghost color colour"),
		},
	},
	{
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		tab = coloursTab, section = L["Class colours"],
		controls = classControls,
	},
	{
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		tab = coloursTab, section = L["Reaction"],
		controls = {
			colourControl("hostile", L["Hostile"], "hostile enemy reaction red color colour"),
			colourControl("neutral", L["Neutral"], "neutral reaction yellow color colour"),
			colourControl("friendly", L["Friendly"], "friendly ally reaction green color colour"),
		},
	},
	{
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		tab = coloursTab, section = L["Power"],
		controls = {
			colourControl("mana", L["Mana"], "mana power bar color colour"),
			colourControl("rage", L["Rage"], "rage power bar color colour"),
			colourControl("energy", L["Energy"], "energy power bar color colour"),
			colourControl("focus", L["Focus"], "focus power bar color colour"),
			colourControl("cast", L["Cast bar"], "cast bar spell color colour"),
			colourControl("channel", L["Channel bar"], "channel bar spell color colour"),
			{ kind = "button", label = L["Reset all colours"], button = L["Reset"], icon = "reset",
				search = "reset all colours colors unit frames default palette",
				help = L["Reset every unit frame colour back to the default palette."],
				onClick = resetAllColours },
		},
	},
}

for _, spec in ipairs(specs) do
	if spec then
		local ok, err = ns.RegisterOptions(spec)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end
