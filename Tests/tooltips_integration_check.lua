-- Unit test for Pretty Tooltips T5: remaining 8 builders, Native/Placement/Hooks/Details/ItemLite/Cursor, Bootstrap & /ar tooltips.
-- Run with: luajit Tests/tooltips_integration_check.lua
package.path = "./?.lua;" .. package.path
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

-- Populate required WoW globals before loading builders
_G.DAMAGE_PER_SECOND = "Damage per Second"
_G.ARMOR = "Armor"
_G.SELL_PRICE = "Sell Price"
_G.ROLL_DISENCHANT = "Disenchant"
_G.ITEM_BIND_ON_PICKUP = "Binds when picked up"
_G.ITEM_BIND_ON_EQUIP = "Binds when equipped"
_G.ITEM_MIN_LEVEL = "Requires Level %d"
_G.ITEM_REQ_SKILL = "Requires %s"
_G.ITEM_MIN_SKILL = "Requires %s (%d)"
_G.DURABILITY_TEMPLATE = "Durability %d / %d"
_G.ELITE = "Elite"
_G.BOSS = "Boss"
_G.PLAYER = "Player"
_G.DEAD = "Dead"
_G.PVP_ENABLED = "PvP"
_G.TARGET = "Target"
_G.YOU = "YOU"
_G.TOOLTIP_UNIT_LEVEL = "Level %s"
_G.TOOLTIP_UNIT_LEVEL_RACE = "Level %s %s"
_G.TOOLTIP_UNIT_LEVEL_TYPE = "Level %s (%s)"
_G.TOOLTIP_UNIT_LEVEL_RACE_TYPE = "Level %s %s (%s)"
_G.MANA = "Mana"
_G.MANA_COST = "%d Mana"
_G.SPELL_CAST_TIME_SEC = "%.3g sec cast"
_G.SPELL_CAST_TIME_INSTANT = "Instant"
_G.SPELL_RECAST_TIME_SEC = "%g sec cooldown"
_G.SPELL_DURATION_SEC = "%.3g sec"
_G.SPELL_RANGE = "%s yd range"
_G.SPELL_TIME_REMAINING_MIN = "%d min remaining"
_G.OBJECTIVES_LABEL = "Objectives"
_G.LFG_TYPE_DUNGEON = "Dungeon"
_G.RAID = "Raid"
_G.FAILED = "Failed"
_G.QUEST_CLASSIFICATION_RECURRING = "Repeatable"
_G.INVTYPE_WEAPONMAINHAND = "Main Hand"
_G.ITEM_SPELL_CHARGES = "%s Charges"
_G.TAXINODEYOUAREHERE = "You are here"
_G.LOCKED = "Locked"

local function readFile(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

local ns = {}
local function loadManifest(path)
	local content = assert(readFile(path), "missing manifest " .. path)
	local dir = path:match("^(.*/)")
	local entries = {}
	if path:sub(-4) == ".toc" then
		for list in content:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
			for variable in list:gmatch("[%w_]+") do mock.saved[variable] = true end
		end
		for line in content:gmatch("[^\r\n]+") do
			if not line:match("^%s*#") then
				local entry = line:match("^%s*(%S.-)%s*$")
				if entry then entries[#entries + 1] = entry end
			end
		end
	else
		for tag, entry in content:gmatch('<(%a+) file="([^"]+)"') do
			if tag == "Script" or tag == "Include" then entries[#entries + 1] = entry end
		end
	end
	for _, entry in ipairs(entries) do
		local child = dir .. entry:gsub("\\", "/")
		if child:sub(-4) == ".lua" then
			assert(loadfile(child))("AzerothRoute", ns)
		elseif child:sub(-4) == ".xml" then
			loadManifest(child)
		end
	end
end

-- Prepare a realistic GameTooltip with working Left/Right lines BEFORE loading integration hooks
local gtLines = {}
local gt = CreateFrame("Frame", "GameTooltip")
_G.GameTooltip = gt
gt:SetSize(220, 120)
gt.IsForbidden = function() return false end
gt.IsProtected = function() return false end
gt.GetAlpha = function() return gt._alpha or 1 end
gt.SetAlpha = function(s, a) s._alpha = a end
gt.GetWidth = function() return 220 end
gt.GetHeight = function() return 120 end
gt.GetLeft = function() return 100 end
gt.GetTop = function() return 500 end
gt.GetEffectiveScale = function() return 1 end
gt.GetScaledRect = function() return 100, 380, 220, 120 end
gt.IsClampedToScreen = function() return true end
gt.SetClampedToScreen = function() end
gt.GetOwner = function() return gt._owner end
gt.NumLines = function() return #gtLines end
gt.GetLeftLine = function(_, i) return gtLines[i] and gtLines[i].l end
gt.GetRightLine = function(_, i) return gtLines[i] and gtLines[i].r end
gt.IsTooltipType = function(_, dt) return gt._dataType == dt end
gt.GetTooltipData = function() return gt._data end
local function setGTLines(list)
	gtLines = {}
	for i, row in ipairs(list) do
		local l = gt:CreateFontString("GameTooltipTextLeft" .. i)
		l:SetText(row.left or "")
		l.IsForbidden = function() return false end
		l.IsProtected = function() return false end
		l.GetWidth = function() return 140 end
		l.GetLeft = function() return 110 end
		l.GetTop = function() return 490 - (i - 1) * 16 end
		l.GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end
		l.GetTextColor = function() return 1, 1, 1 end
		local r
		if row.right and row.right ~= "" then
			r = gt:CreateFontString("GameTooltipTextRight" .. i)
			r:SetText(row.right)
			r.IsForbidden = function() return false end
			r.IsProtected = function() return false end
			r.GetWidth = function() return 60 end
			r.GetTextColor = function() return 1, 1, 1 end
		end
		gtLines[i] = { l = l, r = r }
	end
end

UIParent.GetWidth = function() return 1920 end
UIParent.GetHeight = function() return 1080 end
UIParent.GetEffectiveScale = function() return 1 end

loadManifest("addon/AzerothRoute/AzerothRoute.toc")
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")

local TT = assert(ns.TT, "ns.TT missing")
local EnumTypes = Enum.TooltipDataType

-- 1. All 12 TooltipTypes registered
for _, key in ipairs({
	EnumTypes.Item,
	EnumTypes.Unit,
	EnumTypes.Spell,
	EnumTypes.Object,
	EnumTypes.UnitAura,
	EnumTypes.Quest,
	EnumTypes.Macro,
	EnumTypes.PetAction,
	EnumTypes.MinimapMouseover,
	"imbue",
	"taxi",
	"mail",
}) do
	assert(TT.TooltipTypes[key] ~= nil, "Missing TooltipType: " .. tostring(key))
end

-- 2. Render models for all 8 remaining builders
local anchor = CreateFrame("Frame", "ARPreviewAnchor5")
anchor:SetSize(400, 400)

local function renderedStrings(panel)
	local out = {}
	for i = 1, panel.used do
		local fs = panel.pool[i]
		if fs and fs:IsShown() then out[#out + 1] = fs:GetText() end
	end
	return table.concat(out, "\n")
end

-- 2a. Aura
do
	local m = TT.ui.auraModel({
		name = "Power Word: Fortitude",
		icon = "Interface\\Icons\\Spell_Holy_WordFortitude",
		harmful = false,
		dispel = "Magic",
		stacks = 1,
		remaining = "45 min remaining",
		duration = 3600,
		expires = (GetTime and GetTime() or 0) + 2700,
		caster = "Anduin",
		text = "Increases Stamina by 54 for 1 hour.",
	})
	local p = TT.ui.renderPreview(anchor, m, EnumTypes.UnitAura)
	local s = renderedStrings(p)
	assert(s:find("Magic", 1, true) and s:find("45 min remaining", 1, true), "Aura render failed: " .. s)
end

-- 2b. Quest
do
	local m = TT.ui.questModel({
		name = "The Brotherhood of Defias",
		level = 18,
		zone = "Westfall",
		active = true,
		ready = true,
		description = { "Bring Edwin VanCleef's head to Gryan Stoutmantle." },
		objectives = {
			{ left = "Head of VanCleef", right = "1/1", completed = true },
			{ left = "Defias Pillager slain", right = "8/12", completed = false },
		},
	})
	local p = TT.ui.renderPreview(anchor, m, EnumTypes.Quest)
	local s = renderedStrings(p)
	assert(s:find("Head of VanCleef", 1, true) and s:find("1/1", 1, true), "Quest render failed")
	assert(p.texturesUsed >= 5, "Quest checkboxes missing pooled textures")
end

-- 2c. Imbue
do
	local m = TT.ui.imbueModel({
		slot = 16,
		charges = 50,
		remaining = "28 min remaining",
		duration = 1800,
		expires = (GetTime and GetTime() or 0) + 1680,
		spell = {
			name = "Deadly Poison",
			icon = "Interface\\Icons\\Ability_Rogue_DualWeild",
			description = { "Poisons an enemy for 108 Nature damage over 12 sec." },
		},
	})
	local p = TT.ui.renderPreview(anchor, m, "imbue")
	local s = renderedStrings(p)
	assert(s:find("Main Hand", 1, true) and s:find("50 Charges", 1, true), "Imbue render failed: " .. s)
end

-- 2d. Macro
do
	local m = TT.ui.macroModel({
		name = "HealMacro",
		icon = "Interface\\Icons\\Spell_Holy_Heal",
		body = { "#showtooltip", "/cast [@mouseover,help,nodead][] Greater Heal" },
	})
	local p = TT.ui.renderPreview(anchor, m, EnumTypes.Macro)
	local s = renderedStrings(p)
	assert(s:find("#showtooltip", 1, true) and s:find("Greater Heal", 1, true), "Macro render failed")
end

-- 2e. PetAction
do
	local fakeGame = {}
	for k, v in pairs(TT.Game) do fakeGame[k] = v end
	fakeGame.petAction = function(name)
		if name == "Bite" then return { icon = "Interface\\Icons\\Ability_Druid_FerociousBite", autocast = true, active = false } end
	end
	setGTLines({ { left = "Bite", right = "Rank 8" }, { left = "35 Focus" }, { left = "10 sec cooldown" } })
	local data = {
		id = 17261,
		lines = {
			{ lineIndex = 1, leftText = "Bite", rightText = "Rank 8" },
			{ lineIndex = 2, leftText = "35 Focus", rightText = "" },
			{ lineIndex = 3, leftText = "10 sec cooldown", rightText = "" },
		},
	}
	local petDesc = TT.TooltipTypes[EnumTypes.PetAction]
	local m = petDesc.read(gt, data, fakeGame)
	assert(m and m.tags and m.tags[1][1] == "Autocast", "PetAction autocast tag missing")
	local p = TT.ui.renderPreview(anchor, m, EnumTypes.PetAction)
	assert(renderedStrings(p):find("Autocast", 1, true), "PetAction render failed")
end

-- 2f. Minimap (normal & secret hiddenPool)
do
	local miniDesc = TT.TooltipTypes[EnumTypes.MinimapMouseover]
	local realIsSec = _G.issecretvalue
	-- Normal lines
	setGTLines({ { left = "Auctioneer" } })
	local m1 = miniDesc.read(gt, { lines = { { lineIndex = 1, leftText = "Auctioneer", rightText = "" } } })
	assert(m1 and m1.lines[1] == "Auctioneer", "Minimap normal read failed")
	-- Secret unread line
	setGTLines({ { left = "SECRET_BLIP" } })
	local oldUtil = TT.util
	local origSec = _G.issecretvalue
	-- Mock secret value via ns.Compat replacement? TT.util already cached isSecret; swap TT.TooltipTypes test cleanly with local read:
	-- Verify hiddenSection rendering directly on panel:
	local miniPanel = TT.ui.getPanel(gt)
	miniDesc.render(miniPanel, gt, { hidden = "SECRET_BLIP", block = { width = 120, height = 16,
		path = "Fonts\\FRIZQT__.TTF", size = 12, flags = "", spacing = 0 }, color = { 1, .82, 0 }, extras = {} })
	assert(miniPanel.hiddenUsed == 1, "Minimap hiddenBlockAt should populate hiddenPool")
end

-- 2g. FlightPath
do
	local m = TT.ui.taxiModel({ name = "Stormwind", zone = "Elwynn Forest", cost = 2550 })
	local p = TT.ui.renderPreview(anchor, m, "taxi")
	local s = renderedStrings(p)
	assert(s:find("Elwynn Forest", 1, true) and s:find("Cost", 1, true), "FlightPath render failed")
end

-- 2h. Mail
do
	local m = TT.ui.mailModel({
		attachments = {
			{ link = "|cffffffff|Hitem:4306|h[Silk Cloth]|h|r", count = 20, icon = "Interface\\Icons\\INV_Fabric_Silk_01",
				prices = { { left = "Auction", right = "1g 20s" } } },
		},
		totals = { { left = "Total", right = "1g 20s" } },
	})
	local p = TT.ui.renderPreview(anchor, m, "mail")
	local s = renderedStrings(p)
	assert(s:find("Silk Cloth", 1, true) and s:find("1g 20s", 1, true), "Mail render failed")
end

-- 3. Integration lifecycle: SETTING_CHANGED suspend/unsuspend & /ar tooltips command
do
	assert(TT.Hooks ~= nil and TT.Native ~= nil and TT.Placement ~= nil and TT.Details ~= nil
		and TT.ItemLite ~= nil and TT.Cursor ~= nil, "Missing integration modules")

	-- Toggle tooltips.enabled off -> suspends TT hooks & restores native
	ns.Set("tooltips.enabled", false)
	assert(TT.suspended == true, "Disabling tooltips.enabled should set TT.suspended")
	ns.Set("tooltips.enabled", true)
	assert(TT.suspended ~= true, "Enabling tooltips.enabled should clear TT.suspended")

	-- Alt key / Shift key down check
	local origAlt, origShift = _G.IsAltKeyDown, _G.IsShiftKeyDown
	_G.IsAltKeyDown = function() return true end
	assert(TT.originalKeyDown() == true, "originalKeyDown should read ALT")
	_G.IsAltKeyDown = function() return false end
	_G.IsShiftKeyDown = function() return true end
	assert(TT.detailsKeyDown() == true, "detailsKeyDown should read SHIFT")
	_G.IsAltKeyDown, _G.IsShiftKeyDown = origAlt, origShift

	-- /ar tooltips fires SHOW_OPTIONS with "tooltips"
	local firedPage
	ns.On("SHOW_OPTIONS", function(page) firedPage = page end)
	SlashCmdList["AZEROTHROUTE"]("tooltips")
	assert(firedPage == "tooltips", "/ar tooltips did not fire SHOW_OPTIONS 'tooltips': " .. tostring(firedPage))
end

print("OK: tooltips_integration_check passed")
