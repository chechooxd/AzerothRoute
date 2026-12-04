-- Exercise the live cooldown skin toggle and class resource previews.
local mock = require("Tests.mock_wow")
local settings, events, messages, themeChanged, specs = {}, {}, {}, {}, {}
local failures = {}
local function check(ok, why)
	if not ok then failures[#failures + 1] = why end
end
local function subscribe(store, key, fn)
	store[key] = store[key] or {}
	table.insert(store[key], fn)
end
local function emit(store, key, ...)
	for _, fn in ipairs(store[key] or {}) do fn(...) end
end
local function fire(event, ...)
	emit(events, event, event, ...)
end
local function set(key, value)
	settings[key] = value
	emit(messages, "SETTING_CHANGED", key)
end

local noop = function() end
local tooltip, class, powerType, inCombat = nil, "DRUID", 3, false
local viewerEnabled, casting, accent = true, false, 0.4
local ns = {
	Get = function(key) return settings[key] end,
	RegisterDefaults = function(group, defaults)
		for key, value in pairs(defaults) do settings[group .. "." .. key] = value end
	end,
	RegisterEvent = function(event, fn) subscribe(events, event, fn) end,
	On = function(message, fn) subscribe(messages, message, fn) end,
	Theme = {
		Skin = noop, Font = noop,
		FontSpec = function() return "theme", 14 end,
		OnChanged = function(fn) table.insert(themeChanged, fn) end,
	},
	CombatCore = {
		Accent = function() return accent, 0.5, 0.6 end,
		Border = function(frame, r) frame.accent = r end,
		Media = function() return "white" end,
		ApplyFont = function(fs) fs:SetFont("theme", 12, "OUTLINE") end,
	},
	L = setmetatable({}, { __index = function(_, key) return key end }),
	UI = { Options = { PresetCards = function(spec) return spec end } },
	Widgets = {
		Painter = noop,
		Tooltip = function(_, _, _, lines) tooltip = lines[1] end,
		HideTooltip = function() tooltip = nil end,
	},
	RegisterOptions = function(spec) specs[spec.tab] = spec; return true end,
}
local create = CreateFrame
CreateFrame = function(...)
	local f = create(...)
	function f:SetScale(scale) self.scale = scale end
	function f:SetValue(value) self.value = value end
	return f
end
hooksecurefunc = function(frame, method, hook)
	local original = frame[method]
	frame[method] = function(self, ...) original(self, ...); hook(self, ...) end
end
InCombatLockdown = function() return inCombat end
UnitClass = function() return nil, class end
UnitPowerType = function() return powerType end
UnitPowerMax = function(_, power) return power == 0 and 100 or 5 end
UnitPower = function(_, power) return power == 0 and 85 or 2 end
UnitCastingInfo = function()
	if casting then return "Spell", nil, nil, nil, nil, nil, nil, nil, 12 end
end
C_Spell = { GetSpellPowerCost = function() return { { type = 0, cost = 14 } } end }
C_CooldownViewer = {}
GetCVarBool = function(key) return key == "cooldownViewerEnabled" and viewerEnabled end

local function icon()
	local t = CreateFrame("Texture")
	t.coords = { 0.2, 0.8, 0.1, 0.9 }
	function t:GetTexCoord() return unpack(self.coords) end
	function t:SetTexCoord(...) self.coords = { ... } end
	return t
end
local function font()
	local f = CreateFrame("FontString")
	f.font = { "stock", 10, "" }
	function f:GetFont() return unpack(self.font) end
	function f:SetFont(...) self.font = { ... } end
	return f
end
local item = CreateFrame("Frame")
item.Icon, item.Count = icon(), font()
item.Applications = false
local buff = CreateFrame("Frame")
local bar = CreateFrame("StatusBar")
local fill = bar:CreateTexture()
bar.BarBG, bar.Pip, bar.Name, bar.Duration = bar:CreateTexture(), bar:CreateTexture(), font(), font()
bar.BarBG:SetAlpha(0.45)
bar.Pip:SetAlpha(0.85)
fill:SetTexture("stock-texture")
fill.atlas = "stock-atlas"
function fill:GetAtlas() return self.atlas end
function bar:GetStatusBarTexture() return fill end
function bar:SetStatusBarTexture(texture) fill.atlas = nil; fill:SetTexture(texture) end
function bar:SetStatusBarAtlas(atlas) fill.atlas = atlas end
bar.color = { 0.1, 0.2, 0.3, 0.9 }
function bar:GetStatusBarColor() return unpack(self.color) end
function bar:SetStatusBarColor(...) self.color = { ... } end
buff.Bar, buff.Icon = bar, { Icon = icon() }
local function viewer(entry)
	return {
		itemFramePool = { EnumerateActive = function(pool)
			local active = false
			return function()
				if not active and not pool.released then active = true; return entry end
			end
		end },
		RefreshData = noop,
		RefreshLayout = noop,
	}
end
EssentialCooldownViewer = viewer(item)
BuffBarCooldownViewer = viewer(buff)

assert(loadfile("addon/AzerothRoute/UI/CooldownManagerSkin.lua"))("AzerothRoute", ns)
local cms = ns.CooldownManagerSkin
check(not cms.IsActive() and item.Icon.coords[1] == 0.2, "Cooldown skin must remain opt-in")
set("combat.cdmSkinEnabled", true)
check(cms.IsActive() and item.Icon.coords[1] == 0.08 and item.Count.font[1] == "theme", "enabled icon skin")
local border = cms._pieces(item).border
local p = cms._pieces(buff)
check(p.bg:IsShown() and p.barBorder:IsShown() and fill:GetTexture() == "white"
	and bar.BarBG:GetAlpha() == 0 and bar.Pip:GetAlpha() == 0 and bar.color[1] == accent
	and bar.Name.font[1] == "theme" and buff.Icon.Icon.coords[1] == 0.08, "enabled bar skin")

-- The restore walks all touched items, not just items still visible in the pool.
EssentialCooldownViewer.itemFramePool.released = true
set("combat.cdmSkinEnabled", false)
check(item.Icon.coords[1] == 0.2 and item.Count.font[1] == "stock" and not border:IsShown(), "disabled icon skin restores released item")
check(not p.bg:IsShown() and not p.barBorder:IsShown() and fill:GetAtlas() == "stock-atlas"
	and bar.BarBG:GetAlpha() == 0.45 and bar.Pip:GetAlpha() == 0.85 and bar.color[1] == 0.1
	and bar.Name.font[1] == "stock" and bar.Duration.font[1] == "stock" and buff.Icon.Icon.coords[1] == 0.2,
	"disabled bar skin restores all stock properties")
EssentialCooldownViewer.itemFramePool.released = false
EssentialCooldownViewer:RefreshData()
check(not border:IsShown() and item.Icon.coords[1] == 0.2, "secure hook cannot restyle an inactive skin")
set("combat.cdmSkinEnabled", true)
check(cms._pieces(item).border == border and border:IsShown(), "re-enabling reuses decorations")
bar:SetStatusBarColor(0.7, 0.6, 0.5, 1) -- A native refresh can repaint the bar first.
viewerEnabled = false
fire("CVAR_UPDATE", "cooldownViewerEnabled")
check(not cms.IsActive() and not p.bg:IsShown() and bar.color[1] == 0.7, "CVar disable unskins without overwriting a native repaint")

AzerothRoute = ns
assert(loadfile("addon/AzerothRoute_Options/UI/Looks/Combat.lua"))()
local preview = specs["Cooldowns & resources"].preview(UIParent)
local badge = preview.cdmBadge
local function hover()
	tooltip = nil
	local enter = badge:GetScript("OnEnter")
	if enter then enter(badge) end
end
hover()
check(badge:GetAlpha() < 1 and tooltip == "Requires Blizzard's Cooldown Manager enabled in Game Menu > Options.",
	"unavailable cooldown preview shows the CVar prerequisite")
viewerEnabled = true
fire("CVAR_UPDATE", "cooldownViewerEnabled")
hover()
check(badge:GetAlpha() == 1 and tooltip == nil and border:IsShown(), "CVar enable reapplies the skin and clears the hint")

assert(loadfile("addon/AzerothRoute/UI/ClassResources.lua"))("AzerothRoute", ns)
local cr = ns.ClassResources
check(not cr.SetPreview(true) and not cr.IsPreview(), "disabled class resources reject preview")
set("combat.resourcesEnabled", true)
local root, shift, cost, fsr = cr._frame(), cr._shiftManaBar(), cr._manaCostBar(), cr._fsrBar()
check(shift:IsShown() and shift.value == 85 and not cost:IsShown(), "live Druid shapeshift mana is unchanged")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 12)
check(fsr:GetScript("OnUpdate") ~= nil and fsr:IsShown(), "real mana cast still starts the FSR")
set("unitFrames.scale", 1.4)
check(root.scale == 1.4, "resource frame watches unitFrames.scale")

check(cr.SetPreview(true) and cr.IsPreview() and shift:IsShown() and cost:IsShown()
	and shift.value > cost.value and cost.value > 0, "preview shows sample shift mana and spell cost")
local sampleMana, sampleCost = shift.value, cost.value
powerType = 0
fire("UNIT_DISPLAYPOWER", "player")
fire("UNIT_SPELLCAST_STOP", "player")
accent = 0.8
for _, fn in ipairs(themeChanged) do fn() end
check(shift.accent == accent and cr._comboPips()[1].accent == accent and fsr.accent == accent,
	"existing resource borders repaint with the theme")
check(shift:IsShown() and cost:IsShown() and shift.value == sampleMana and cost.value == sampleCost
	and fsr:GetScript("OnUpdate") == nil, "live events and theme changes leave the preview sample intact")
set("combat.resourcesShowManaCost", false)
check(shift:IsShown() and not cost:IsShown(), "preview reacts to the spell cost setting")
set("combat.resourcesShowShiftMana", false)
check(not shift:IsShown(), "preview reacts to the shift mana setting")
set("combat.resourcesShowShiftMana", true)
set("combat.resourcesShowManaCost", true)
casting = true
cr.SetPreview(false)
check(not cr.IsPreview() and not shift:IsShown() and cost:IsShown() and cost.value == 14
	and fsr:GetScript("OnUpdate") ~= nil, "preview exit restores native resource and cast state")
casting = false
fire("UNIT_SPELLCAST_STOP", "player")
check(not cost:IsShown(), "live cast stop still hides the cost overlay")

cr.SetPreview(true)
inCombat = true
fire("PLAYER_REGEN_DISABLED")
check(not cr.IsPreview() and not shift:IsShown() and not cost:IsShown(), "combat entry clears synthetic bars")
set("unitFrames.scale", 1.6)
check(root.scale == 1.4 and not cr.SetPreview(true), "combat defers scale and refuses new previews")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
check(root.scale == 1.6, "deferred class resource scale applies after combat")

assert(#failures == 0, table.concat(failures, "\n"))
print("Cooldown and class resource polish checks passed")
