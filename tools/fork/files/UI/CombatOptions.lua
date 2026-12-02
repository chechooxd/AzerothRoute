-- AzerothRoute Combat & Auras settings page: live multi-lane preview,
-- one-click combat presets, and controls for Player Auras, Combat Auras,
-- Combat Alerts, Cooldown Tracker, Blizzard CooldownManager Skin, and Class Resources (GPL-3.0-only).
local ns = AzerothRoute
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local UI = ns.UI
local O = UI and UI.Options
if not ns.RegisterOptions then return end

local floor, max, min = math.floor, math.max, math.min
local PAGE = L["Combat & auras"]
local KEY = "combatauras"

local function px(v) return string.format(L["%d px"], floor((tonumber(v) or 0) + 0.5)) end

local function buildCombatPreview(host)
	local panel = CreateFrame("Frame", nil, host)
	Theme.Skin(panel, "panel")

	local box = CreateFrame("Frame", nil, panel)
	box.psEdgeNow = true
	Theme.Skin(box, "window")

	local alertBadge = CreateFrame("Frame", nil, box)
	alertBadge:SetSize(44, 44)
	local abBg = alertBadge:CreateTexture(nil, "BACKGROUND")
	abBg:SetAllPoints()
	abBg:SetColorTexture(0.16, 0.04, 0.04, 0.92)
	local abIcon = alertBadge:CreateTexture(nil, "ARTWORK")
	abIcon:SetPoint("TOPLEFT", 2, -2)
	abIcon:SetPoint("BOTTOMRIGHT", -2, 2)
	abIcon:SetTexture("Interface\\Icons\\Spell_Holy_AvengingWrath")
	abIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local abText = alertBadge:CreateFontString(nil, "OVERLAY")
	abText:SetPoint("BOTTOM", alertBadge, "BOTTOM", 0, 2)
	Theme.Font(abText, "small")
	abText:SetText("PROC")

	local tiles = {}
	local tileSpecs = {
		{ icon = "Interface\\Icons\\Spell_Holy_PowerInfusion", label = "BUFF", r = 0.85, g = 0.72, b = 0.35 },
		{ icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain", label = "4.2", r = 0.95, g = 0.30, b = 0.25 },
		{ icon = "Interface\\Icons\\Spell_Holy_WordFortitude", label = "MISS", r = 0.95, g = 0.78, b = 0.22 },
	}
	for i, sp in ipairs(tileSpecs) do
		local t = CreateFrame("Frame", nil, box)
		t:SetSize(32, 32)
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
		fs:SetPoint("CENTER", t, "CENTER", 0, 0)
		Theme.Font(fs, "small")
		fs:SetText(sp.label)
		tiles[i] = t
	end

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
		local alertsOn = ns.Get("combat.alertsEnabled") and true or false
		local combatOn = ns.Get("auras.combatEnabled") and true or false
		local resOn = ns.Get("combat.resourcesEnabled") and true or false
		local cdOn = (ns.Get("combat.cooldownsEnabled") or ns.Get("combat.cdmSkinEnabled")) and true or false

		local iconSz = max(24, min(44, floor((tonumber(ns.Get("auras.combatIconSize")) or 34) * 0.90 + 0.5)))
		local aSz = max(28, min(48, floor((tonumber(ns.Get("combat.alertsIconSize")) or 40) * 0.92 + 0.5)))
		alertBadge:SetSize(aSz, aSz)
		alertBadge:SetAlpha((alertsOn or cdOn) and 1 or 0.35)

		tiles[1]:SetSize(iconSz, iconSz)
		tiles[2]:SetSize(iconSz, iconSz)
		tiles[3]:SetSize(iconSz, iconSz)
		tiles[1]:SetAlpha((combatOn and ns.Get("auras.combatShowBuffs") ~= false) and 1 or 0.30)
		tiles[2]:SetAlpha((combatOn and ns.Get("auras.combatShowDots") ~= false) and 1 or 0.30)
		tiles[3]:SetAlpha((combatOn and ns.Get("auras.combatShowMissing") ~= false) and 1 or 0.30)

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

		alertBadge:ClearAllPoints()
		alertBadge:SetPoint("LEFT", box, "LEFT", 14, 14)

		local prev = alertBadge
		for i, t in ipairs(tiles) do
			t:ClearAllPoints()
			t:SetPoint("LEFT", prev, "RIGHT", i == 1 and 14 or 6, 0)
			prev = t
		end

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
		if type(path) == "string" and (path == "" or path == "auras" or path == "combat" or path:match("^auras%.") or path:match("^combat%.")) then
			paint()
		end
	end)

	panel.box = box
	panel.alertBadge = alertBadge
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

local function playerAurasOff() return not ns.Get("auras.playerEnabled") end
local function combatAurasOff() return not ns.Get("auras.combatEnabled") end
local function alertsOff() return not ns.Get("combat.alertsEnabled") end
local function cooldownsOff() return not ns.Get("combat.cooldownsEnabled") end
local function resourcesOff() return not ns.Get("combat.resourcesEnabled") end

local aurasTab = L["Auras"]
local combatTab = L["Combat & cooldowns"]
local resourcesTab = L["Class resources"]

local specs = {
	-- Tab 1: Auras
	(O and O.PresetCards) and {
		key = KEY, page = PAGE, group = "look", order = 27, icon = "bolt",
		tab = aurasTab, lead = true, section = L["Presets"],
		preview = buildCombatPreview, previewBeside = true,
		controls = {
			O.PresetCards({
				search = "combat auras preset default classic blizzard cooldowns minimal alerts",
				presets = {
					{ value = "default", label = L["Default"], set = {},
						draw = drawPresetCard({ { 0.45, 0.45, 0.50 }, { 0.45, 0.45, 0.50 }, { 0.45, 0.45, 0.50 } }) },
					{ value = "classic_combat", label = L["Classic Combat"],
						set = {
							["auras.playerEnabled"] = true,
							["auras.combatEnabled"] = true,
							["combat.alertsEnabled"] = true,
							["combat.cooldownsEnabled"] = true,
							["combat.cdmSkinEnabled"] = false,
							["combat.resourcesEnabled"] = true,
						},
						draw = drawPresetCard({ { 0.95, 0.78, 0.20 }, { 0.92, 0.30, 0.25 }, { 0.35, 0.75, 0.98 } }) },
					{ value = "blizzard_cdm", label = L["Blizzard Cooldowns"],
						set = {
							["auras.playerEnabled"] = true,
							["auras.combatEnabled"] = true,
							["combat.alertsEnabled"] = true,
							["combat.cooldownsEnabled"] = false,
							["combat.cdmSkinEnabled"] = true,
							["combat.resourcesEnabled"] = true,
						},
						draw = drawPresetCard({ { 0.32, 0.68, 0.98 }, { 0.95, 0.78, 0.20 }, { 0.40, 0.85, 0.55 } }) },
					{ value = "minimal_alerts", label = L["Minimal Alerts"],
						set = {
							["auras.playerEnabled"] = false,
							["auras.combatEnabled"] = true,
							["auras.combatShowBuffs"] = false,
							["auras.combatShowDots"] = true,
							["auras.combatShowMissing"] = true,
							["combat.alertsEnabled"] = true,
							["combat.cooldownsEnabled"] = false,
							["combat.cdmSkinEnabled"] = false,
							["combat.resourcesEnabled"] = false,
						},
						draw = drawPresetCard({ { 0.92, 0.30, 0.25 }, { 0.95, 0.78, 0.20 }, { 0.55, 0.55, 0.60 } }) },
				},
			}),
		},
	} or nil,
	{
		key = KEY, page = PAGE, group = "look", order = 27, icon = "bolt",
		tab = aurasTab, lead = not (O and O.PresetCards), section = L["Player buffs & debuffs"], move = "auras_buffs",
		preview = (not (O and O.PresetCards)) and buildCombatPreview or nil,
		previewBeside = not (O and O.PresetCards),
		controls = {
			{ kind = "toggle", key = "auras.playerEnabled", label = L["Replace player auras"],
				search = "player buffs debuffs weapon enchants private aura anchors",
				help = L["Replaces Blizzard's default buff and debuff frames with AzerothRoute's styled containers, weapon enchants and private aura anchors."] },
			{ kind = "slider", key = "auras.iconSize", label = L["Icon size"], disabled = playerAurasOff,
				min = 22, max = 44, step = 2, format = px,
				search = "player aura icon size",
				help = L["Size of player buff and debuff icons."] },
			{ kind = "slider", key = "auras.perRow", label = L["Icons per row"], disabled = playerAurasOff,
				min = 6, max = 18, step = 1, format = "%d",
				search = "player aura icons per row wrap",
				help = L["Number of icons before wrapping to a new row."] },
			{ kind = "slider", key = "auras.spacing", label = L["Spacing"], disabled = playerAurasOff,
				min = 0, max = 10, step = 1, format = px,
				search = "player aura spacing gap",
				help = L["Space between player aura icons."] },
			{ kind = "toggle", key = "auras.showTimers", label = L["Duration timers"], disabled = playerAurasOff,
				search = "player aura timer text remaining duration",
				help = L["Display remaining duration text beneath player auras."] },
			{ kind = "toggle", key = "auras.showEnchants", label = L["Weapon enchants"], disabled = playerAurasOff,
				search = "weapon enchant poison oil stone timer",
				help = L["Show timed main-hand and off-hand weapon enchants."] },
		},
	},
	{
		key = KEY, page = PAGE, group = "look", order = 27, icon = "bolt",
		tab = aurasTab, section = L["Combat aura lanes"], move = "auras_combat_buffs",
		controls = {
			{ kind = "toggle", key = "auras.combatEnabled", label = L["Combat aura monitor"],
				search = "combat aura monitor buffs dots pandemic missing buff",
				help = L["Three dynamic aura lanes for active procs/buffs, target DoTs with Pandemic timers, and missing raid/class buffs."] },
			{ kind = "toggle", key = "auras.combatShowBuffs", label = L["Show active buffs"], disabled = combatAurasOff,
				search = "combat active buffs procs lane",
				help = L["Show active rotational buffs and procs lane."] },
			{ kind = "toggle", key = "auras.combatShowDots", label = L["Show target DoTs"], disabled = combatAurasOff,
				search = "target dots pandemic timer curve",
				help = L["Show your active DoTs on the current target with Pandemic coloring."] },
			{ kind = "toggle", key = "auras.combatShowMissing", label = L["Show missing buffs"], disabled = combatAurasOff,
				search = "missing buffs raid shout fortitude aura alert",
				help = L["Alert when required class buffs are missing."] },
			{ kind = "toggle", key = "auras.combatSounds", label = L["Aura alert sounds"], disabled = combatAurasOff,
				search = "aura sound cue audio trigger",
				help = L["Play Blizzard-native aura audio cues when tracked buffs apply."] },
			{ kind = "slider", key = "auras.combatIconSize", label = L["Icon size"], disabled = combatAurasOff,
				min = 24, max = 48, step = 2, format = px,
				search = "combat aura icon size",
				help = L["Size of tracked icons across combat aura lanes."] },
		},
	},

	-- Tab 2: Combat & cooldowns
	{
		key = KEY, page = PAGE, group = "look", order = 27, icon = "bolt",
		tab = combatTab, section = L["Combat alerts"], move = "combat_alerts",
		preview = buildCombatPreview, previewBeside = true,
		controls = {
			{ kind = "toggle", key = "combat.alertsEnabled", label = L["Enable combat alerts"],
				search = "combat alerts procs execute low mana banner",
				help = L["Display spell procs, target execute warnings, low-mana alerts and combat state banners."] },
			{ kind = "toggle", key = "combat.alertsProcs", label = L["Proc highlights"], disabled = alertsOff,
				search = "spell activation overlay proc glow",
				help = L["Show reactive spell proc icons with animated border glow."] },
			{ kind = "toggle", key = "combat.alertsExecute", label = L["Execute range warning"], disabled = alertsOff,
				search = "execute threshold target below 20 percent",
				help = L["Warn when your attackable target drops below 20% health."] },
			{ kind = "toggle", key = "combat.alertsLowMana", label = L["Low-mana warning"], disabled = alertsOff,
				search = "low mana warning caster threshold",
				help = L["Warn when your mana drops below 20%."] },
			{ kind = "toggle", key = "combat.alertsCombatState", label = L["Combat enter/leave banner"], disabled = alertsOff,
				search = "in combat out of combat banner",
				help = L["Flash a short banner when entering or leaving combat."] },
			{ kind = "slider", key = "combat.alertsIconSize", label = L["Icon size"], disabled = alertsOff,
				min = 28, max = 56, step = 2, format = px,
				search = "combat alerts icon size",
				help = L["Size of proc and warning icons."] },
		},
	},
	{
		key = KEY, page = PAGE, group = "look", order = 27, icon = "bolt",
		tab = combatTab, section = L["Cooldowns"], move = "combat_cooldowns",
		controls = {
			{ kind = "toggle", key = "combat.cooldownsEnabled", label = L["Enable cooldown tracker"],
				search = "cooldown tracker class spells charges range usability",
				help = L["Track key class cooldowns and charges with secret-safe range and usability tinting."] },
			{ kind = "slider", key = "combat.cooldownIconSize", label = L["Icon size"], disabled = cooldownsOff,
				min = 24, max = 48, step = 2, format = px,
				search = "cooldown tracker icon size",
				help = L["Size of cooldown tracker icons."] },
			{ kind = "toggle", key = "combat.cdmSkinEnabled", label = L["Cooldown Manager skin"],
				search = "blizzard cooldown manager viewer skin essential utility buff bar",
				help = L["Skin Blizzard's built-in Cooldown Manager viewers with AzerothRoute's active look without altering secure state."] },
		},
	},

	-- Tab 3: Class resources
	{
		key = KEY, page = PAGE, group = "look", order = 27, icon = "bolt",
		tab = resourcesTab, section = L["Class resources"], move = "combat_resources",
		preview = buildCombatPreview, previewBeside = true,
		controls = {
			{ kind = "toggle", key = "combat.resourcesEnabled", label = L["Show class resources"],
				search = "class resources combo points druid shift mana five second rule",
				help = L["Show segmented Combo Points, Druid shapeshift mana, spell cost preview and the Five-Second Rule bar."] },
			{ kind = "toggle", key = "combat.resourcesShowCombo", label = L["Combo points"], disabled = resourcesOff,
				search = "combo points rogue druid pips",
				help = L["Show five segmented Combo Point pips."] },
			{ kind = "toggle", key = "combat.resourcesShowShiftMana", label = L["Druid shift mana"], disabled = resourcesOff,
				search = "druid shapeshift mana cat bear bar",
				help = L["Show your underlying mana bar while in Cat or Bear form."] },
			{ kind = "toggle", key = "combat.resourcesShowFSR", label = L["Five-Second Rule timer"], disabled = resourcesOff,
				search = "five second rule fsr spirit mana regen timer",
				help = L["Show the 5-second mana regeneration timer triggered after spending mana on a cast."] },
			{ kind = "toggle", key = "combat.resourcesShowManaCost", label = L["Spell mana cost preview"], disabled = resourcesOff,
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
