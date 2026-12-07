-- AzerothRoute Combat HUD settings page: live preview, one-click HUD presets,
-- and controls for Player Auras, Blizzard CooldownManager Skin, and Class Resources (GPL-3.0-only).
local ns = AzerothRoute
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local UI = ns.UI
local O = UI and UI.Options
if not ns.RegisterOptions then return end

local floor, max, min = math.floor, math.max, math.min
local PAGE = L["Combat HUD"]
local KEY = "combatauras"
local CDM_REQUIRED = L["Requires Blizzard's Cooldown Manager enabled in Game Menu > Options."]

local function cooldownViewerEnabled()
	local cms = ns.CooldownManagerSkin
	return cms and cms.IsViewerEnabled and cms.IsViewerEnabled()
end

local function px(v) return string.format(L["%d px"], floor((tonumber(v) or 0) + 0.5)) end

local function buildCombatPreview(host)
	local panel = CreateFrame("Frame", nil, host)
	Theme.Skin(panel, "panel")

	local box = CreateFrame("Frame", nil, panel)
	box.psEdgeNow = true
	Theme.Skin(box, "window")

	local tiles = {}
	local tileSpecs = {
		{ icon = "Interface\\Icons\\Spell_Holy_WordFortitude", label = "28m", r = 0.28, g = 0.68, b = 0.96 },
		{ icon = "Interface\\Icons\\Spell_Holy_MagicalSentry", label = "14m", r = 0.28, g = 0.80, b = 0.42 },
		{ icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain", label = "12s", r = 0.92, g = 0.28, b = 0.24 },
	}
	for i, sp in ipairs(tileSpecs) do
		local t = CreateFrame("Frame", nil, box)
		t:SetSize(30, 30)
		local bg = t:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.06, 0.06, 0.08, 0.92)
		local ic = t:CreateTexture(nil, "ARTWORK")
		ic:SetPoint("TOPLEFT", 1, -1)
		ic:SetPoint("BOTTOMRIGHT", -1, 1)
		ic:SetTexture(sp.icon)
		ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		local bar = t:CreateTexture(nil, "OVERLAY")
		bar:SetColorTexture(sp.r, sp.g, sp.b, 0.95)
		bar:SetHeight(2)
		bar:SetPoint("BOTTOMLEFT", 0, 0)
		bar:SetPoint("BOTTOMRIGHT", 0, 0)
		local fs = t:CreateFontString(nil, "OVERLAY")
		fs:SetPoint("TOP", t, "BOTTOM", 0, -2)
		Theme.Font(fs, "small")
		fs:SetText(sp.label)
		t.Timer = fs
		tiles[i] = t
	end

	local cdmBadge = CreateFrame("Frame", nil, box)
	cdmBadge:SetSize(34, 34)
	local cdBg = cdmBadge:CreateTexture(nil, "BACKGROUND")
	cdBg:SetAllPoints()
	cdBg:SetColorTexture(0.06, 0.09, 0.14, 0.92)
	local cdIcon = cdmBadge:CreateTexture(nil, "ARTWORK")
	cdIcon:SetPoint("TOPLEFT", 2, -2)
	cdIcon:SetPoint("BOTTOMRIGHT", -2, 2)
	cdIcon:SetTexture("Interface\\Icons\\Spell_Holy_AvengingWrath")
	cdIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local cdText = cdmBadge:CreateFontString(nil, "OVERLAY")
	cdText:SetPoint("BOTTOM", cdmBadge, "BOTTOM", 0, 2)
	Theme.Font(cdText, "small")
	cdText:SetText("CDM")
	cdmBadge:EnableMouse(true)
	cdmBadge:SetScript("OnEnter", function(self)
		if not cooldownViewerEnabled() then
			W.Tooltip(self, "ANCHOR_TOP", L["Cooldown Manager skin"], { CDM_REQUIRED })
		end
	end)
	cdmBadge:SetScript("OnLeave", W.HideTooltip)

	local pips = {}
	for i = 1, 5 do
		local pip = CreateFrame("StatusBar", nil, box)
		pip:SetSize(34, 7)
		pip:SetStatusBarTexture(Theme.Media and Theme.Media("white") or "Interface\\Buttons\\WHITE8x8")
		pip:SetStatusBarColor(0.95, 0.78, 0.20, i <= 3 and 1 or 0.25)
		pip:SetMinMaxValues(0, 1)
		pip:SetValue(i <= 3 and 1 or 0)
		pips[i] = pip
	end

	local fsrBar = CreateFrame("StatusBar", nil, box)
	fsrBar:SetSize(182, 6)
	fsrBar:SetStatusBarTexture(Theme.Media and Theme.Media("white") or "Interface\\Buttons\\WHITE8x8")
	fsrBar:SetStatusBarColor(0.35, 0.72, 0.98, 0.95)
	fsrBar:SetMinMaxValues(0, 5)
	fsrBar:SetValue(3.2)

	local function paint()
		if Theme.Repaint then Theme.Repaint(box) end
		local playerOn = ns.Get("auras.playerEnabled") and true or false
		local showTimers = ns.Get("auras.showTimers") ~= false
		local resOn = ns.Get("combat.resourcesEnabled") and true or false
		local cdOn = ns.Get("combat.cdmSkinEnabled") and true or false

		local iconSz = max(22, min(40, floor((tonumber(ns.Get("auras.iconSize")) or 30) + 0.5)))
		for _, t in ipairs(tiles) do
			t:SetSize(iconSz, iconSz)
			t:SetAlpha(playerOn and 1 or 0.30)
			if t.Timer then t.Timer:SetShown(showTimers) end
		end

		cdmBadge:SetSize(34, 34)
		cdmBadge:SetAlpha(cdOn and cooldownViewerEnabled() and 1 or 0.30)

		for i, pip in ipairs(pips) do
			pip:SetAlpha((resOn and ns.Get("combat.resourcesShowCombo") ~= false) and 1 or 0.30)
			pip:SetValue(i <= 3 and 1 or 0)
		end
		fsrBar:SetAlpha((resOn and ns.Get("combat.resourcesShowFSR") ~= false) and 1 or 0.30)
	end

	W.Painter(panel, paint)
	paint()

	function panel:Layout(width)
		local pad = 12
		local boxW = max(220, width - pad * 2)
		local boxH = 114
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -pad)
		box:SetSize(boxW, boxH)

		local prev
		for i, t in ipairs(tiles) do
			t:ClearAllPoints()
			if i == 1 then
				t:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -14)
			else
				t:SetPoint("LEFT", prev, "RIGHT", 6, 0)
			end
			prev = t
		end

		cdmBadge:ClearAllPoints()
		cdmBadge:SetPoint("LEFT", prev, "RIGHT", 16, 0)

		for i, pip in ipairs(pips) do
			pip:ClearAllPoints()
			pip:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 14 + (i - 1) * 37, 22)
		end
		fsrBar:ClearAllPoints()
		fsrBar:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 14, 10)

		paint()
		local height = pad * 2 + boxH
		self:SetHeight(height)
		return height
	end

	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "auras" or path == "combat"
			or path:match("^auras%.") or path:match("^combat%.")) then
			paint()
		end
	end)
	if ns.RegisterEvent then
		ns.RegisterEvent("CVAR_UPDATE", function(_, name)
			if type(name) == "string" and name:lower() == "cooldownviewerenabled" then
				paint()
				W.HideTooltip(cdmBadge)
			end
		end)
	end

	panel.box = box
	panel.cdmBadge = cdmBadge
	panel.tiles = tiles
	panel.pips = pips
	panel.fsrBar = fsrBar
	return panel
end

local function drawPresetCard(colors)
	return function(art)
		local bg = art:CreateTexture(nil, "BACKGROUND", nil, 0)
		bg:SetTexture(Theme.Media and Theme.Media("white") or "Interface\\Buttons\\WHITE8x8")
		bg:SetAllPoints(art)
		local r, g, b = Theme.Color("bg")
		bg:SetVertexColor(r * 0.75, g * 0.75, b * 0.75, 1)

		for i, col in ipairs(colors) do
			local chip = art:CreateTexture(nil, "ARTWORK")
			chip:SetTexture(Theme.Media and Theme.Media("white") or "Interface\\Buttons\\WHITE8x8")
			chip:SetSize(22, 22)
			chip:SetPoint("CENTER", art, "CENTER", (i - 2) * 28, 6)
			chip:SetVertexColor(col[1], col[2], col[3], 0.92)
		end
		local bar = art:CreateTexture(nil, "ARTWORK")
		bar:SetTexture(Theme.Media and Theme.Media("white") or "Interface\\Buttons\\WHITE8x8")
		bar:SetSize(84, 5)
		bar:SetPoint("CENTER", art, "CENTER", 0, -14)
		bar:SetVertexColor(0.35, 0.72, 0.98, 0.85)
	end
end

-- Classic is the game's own UI (Theme.NativeUI): the replacements are unavailable, and say why.
local function nativeUI()
	return Theme and Theme.NativeUI and Theme.NativeUI() or false
end
local function nativeWhy()
	if nativeUI() then return L["Classic uses the game's own frames. Choose another skin to turn this on."] end
end

local function playerAurasOff() return nativeUI() or not ns.Get("auras.playerEnabled") end
local function resourcesOff() return nativeUI() or not ns.Get("combat.resourcesEnabled") end

local aurasTab = L["Player auras"]
local combatTab = L["Cooldowns & resources"]

local ORDER = 34
local ICON = "icon-kill"
local SUBTITLE = L["Player buffs, debuffs, class resources and cooldown styling."]

local specs = {
	-- Tab 1: Player auras (Presets + Player buffs & debuffs)
	(O and O.PresetCards) and {
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		subtitle = SUBTITLE,
		tab = aurasTab, lead = true, section = L["Presets"],
		preview = buildCombatPreview, previewBeside = true,
		controls = {
			O.PresetCards({
				search = "combat hud preset default full player auras blizzard cooldowns resources only",
				presets = {
					{ value = "default", label = L["Default"], set = {},
						draw = drawPresetCard({ { 0.45, 0.45, 0.50 }, { 0.45, 0.45, 0.50 }, { 0.45, 0.45, 0.50 } }) },
					{ value = "full_hud", label = L["Full Combat HUD"],
						set = {
							["auras.playerEnabled"] = true,
							["combat.cdmSkinEnabled"] = true,
							["combat.resourcesEnabled"] = true,
						},
						draw = drawPresetCard({ { 0.32, 0.68, 0.98 }, { 0.95, 0.78, 0.20 }, { 0.40, 0.85, 0.55 } }) },
					{ value = "player_auras", label = L["Player Auras Only"],
						set = {
							["auras.playerEnabled"] = true,
							["combat.cdmSkinEnabled"] = false,
							["combat.resourcesEnabled"] = false,
						},
						draw = drawPresetCard({ { 0.28, 0.68, 0.96 }, { 0.28, 0.80, 0.42 }, { 0.50, 0.50, 0.56 } }) },
					{ value = "resources_only", label = L["Resources Only"],
						set = {
							["auras.playerEnabled"] = false,
							["combat.cdmSkinEnabled"] = false,
							["combat.resourcesEnabled"] = true,
						},
						draw = drawPresetCard({ { 0.92, 0.30, 0.25 }, { 0.95, 0.78, 0.20 }, { 0.55, 0.55, 0.60 } }) },
				},
			}),
		},
	} or nil,
	{
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		subtitle = SUBTITLE,
		tab = aurasTab, lead = not (O and O.PresetCards), section = L["Player buffs & debuffs"], move = "auras_buffs",
		preview = (not (O and O.PresetCards)) and buildCombatPreview or nil,
		previewBeside = not (O and O.PresetCards),
		controls = {
			{ kind = "toggle", key = "auras.playerEnabled", disabled = nativeUI, disabledWhy = nativeWhy, label = L["Replace player auras"],
				search = "player buffs debuffs weapon enchants private aura anchors",
				help = L["Replaces Blizzard's default buff and debuff frames with AzerothRoute's styled containers, weapon enchants and private aura anchors."] },
			{ kind = "slider", key = "auras.iconSize", label = L["Icon size"], disabled = playerAurasOff, disabledWhy = nativeWhy,
				min = 22, max = 44, step = 2, format = px,
				search = "player aura icon size",
				help = L["Size of player buff and debuff icons."] },
			{ kind = "slider", key = "auras.perRow", label = L["Icons per row"], disabled = playerAurasOff, disabledWhy = nativeWhy,
				min = 6, max = 18, step = 1, format = "%d",
				search = "player aura icons per row wrap",
				help = L["Number of icons before wrapping to a new row."] },
			{ kind = "slider", key = "auras.spacing", label = L["Spacing"], disabled = playerAurasOff, disabledWhy = nativeWhy,
				min = 0, max = 10, step = 1, format = px,
				search = "player aura spacing gap",
				help = L["Space between player aura icons."] },
			{ kind = "toggle", key = "auras.showTimers", label = L["Duration timers"], disabled = playerAurasOff, disabledWhy = nativeWhy,
				search = "player aura timer text remaining duration",
				help = L["Display remaining duration text beneath player auras."] },
			{ kind = "toggle", key = "auras.showEnchants", label = L["Weapon enchants"], disabled = playerAurasOff, disabledWhy = nativeWhy,
				search = "weapon enchant poison oil stone timer",
				help = L["Show timed main-hand and off-hand weapon enchants."] },
		},
	},

	-- Tab 2: Cooldowns & resources
	{
		key = KEY, page = PAGE, group = "interface", order = ORDER, icon = ICON,
		tab = combatTab, section = L["Cooldowns & resources"], move = "combat_resources",
		preview = buildCombatPreview, previewBeside = true,
		controls = {
			{ kind = "toggle", key = "combat.cdmSkinEnabled", disabled = nativeUI, disabledWhy = nativeWhy, label = L["Cooldown Manager skin"],
				search = "blizzard cooldown manager viewer skin essential utility buff bar",
				help = L["Skin Blizzard's built-in Cooldown Manager viewers with AzerothRoute's active look without altering secure state."]
					.. "\n\n" .. CDM_REQUIRED },
			{ kind = "toggle", key = "combat.resourcesEnabled", disabled = nativeUI, disabledWhy = nativeWhy, label = L["Show class resources"],
				search = "class resources combo points druid shift mana five second rule",
				help = L["Show segmented Combo Points, Druid shapeshift mana, spell cost preview and the Five-Second Rule bar."] },
			{ kind = "toggle", key = "combat.resourcesShowCombo", label = L["Combo points"], disabled = resourcesOff, disabledWhy = nativeWhy,
				search = "combo points rogue druid pips",
				help = L["Show five segmented Combo Point pips."] },
			{ kind = "toggle", key = "combat.resourcesShowShiftMana", label = L["Druid shift mana"], disabled = resourcesOff, disabledWhy = nativeWhy,
				search = "druid shapeshift mana cat bear bar",
				help = L["Show your underlying mana bar while in Cat or Bear form."] },
			{ kind = "toggle", key = "combat.resourcesShowFSR", label = L["Five-Second Rule timer"], disabled = resourcesOff, disabledWhy = nativeWhy,
				search = "five second rule fsr spirit mana regen timer",
				help = L["Show the 5-second mana regeneration timer triggered after spending mana on a cast."] },
			{ kind = "toggle", key = "combat.resourcesShowManaCost", label = L["Spell mana cost preview"], disabled = resourcesOff, disabledWhy = nativeWhy,
				search = "mana cost castbar preview overlay",
				help = L["Highlight the mana cost of the spell you are currently casting."] },
		},
	},
}

for _, spec in ipairs(specs) do
	if spec then
		local ok, err = ns.RegisterOptions(spec)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end
