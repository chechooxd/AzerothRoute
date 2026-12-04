-- Player aura layout, live scale, enchant cooldowns, and native hover tooltips.
local mock = require("Tests.mock_wow")
local root = arg[1] or "addon"
local settings = { ["auras.playerEnabled"] = true }
local events, watchers = {}, {}
local inCombat = false
local errors = {}
local function check(ok, message)
	if not ok then errors[#errors + 1] = message end
end

local origCreateFrame = CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
	local frame = origCreateFrame(kind, name, parent, template)
	frame.SetPoint = function(self, ...) self._point = { ... } end
	frame.SetSize = function(self, w, h) self._width, self._height = w, h end
	frame.SetScale = function(self, scale) self._scale = scale end
	frame.SetFlowLayoutSpacing = function(self, x, y) self._gap = { x, y } end
	if kind == "Cooldown" then
		frame.SetCooldown = function(self, start, duration) self._timing = { start, duration } end
		frame.SetHideCountdownNumbers = function(self, hide) self._hideNumbers = hide end
	end
	return frame
end

local tip = GameTooltip
tip.SetOwner = function(self, owner) self._owner = owner end
tip.IsOwned = function(self, owner) return self._owner == owner end
tip.SetInventoryItem = function(self, unit, slot) self._unit, self._slot = unit, slot end
tip:Hide()

local enchants = {
	[0] = { { hasEnchant = true, timeLeft = 12000, charges = 3, enchantID = 42, enchantIconID = 135225 } },
	[1] = { { hasEnchant = true, timeLeft = 0 }, { hasEnchant = false, timeLeft = 1000 } },
	[2] = { { hasEnchant = true }, { hasEnchant = true, timeLeft = 18000, enchantID = 84, enchantIconID = 0 } },
}
_G.C_Item = { GetWeaponEnchantInfo = function(slot) return enchants[slot] end }
_G.GetInventoryItemTexture = function(_, slot) return 140000 + slot end
_G.InCombatLockdown = function() return inCombat end

local ns = {
	RegisterDefaults = function() end,
	Get = function(key) return settings[key] end,
	RegisterEvent = function(event, fn) events[event] = fn end,
	On = function(event, fn) watchers[event] = fn end,
	L = setmetatable({}, { __index = function(_, k) return k end }),
	CombatCore = {
		HasAuraContainerSupport = function() return true end,
		CreateAuraContainer = function(parent) return CreateFrame("Frame", nil, parent) end,
		ConfigureAuraGroup = function() end,
	},
}
local function set(key, value)
	settings[key] = value
	watchers.SETTING_CHANGED(key)
end
local function fire(event, ...)
	events[event](event, ...)
end

assert(loadfile(root .. "/AzerothRoute/UI/PlayerAuras.lua"))("AzerothRoute", ns)
fire("PLAYER_ENTERING_WORLD")
local PA = ns.PlayerAuras
local buffs, debuffs = PA._buffHolder(), PA._debuffHolder()
local buttons = PA._enchantButtons()
local oldSpacing = buffs._auraContainer._gap[1]
set("auras.spacing", 0)
check(oldSpacing == 4 and buffs._width == 360 and buffs._auraContainer._gap[1] == 0
	and debuffs._auraContainer._gap[2] == 0, "default spacing stays 4; configured spacing 0 must remove both gaps")

local main, ranged = buttons[1], buttons[2]
check(main and ranged and #buttons == 2, "use positive timeLeft in milliseconds; ignore nil, zero, and inactive entries")
if main and ranged then
	local cd = main._arCooldown
	check(main._arIcon:GetTexture() == 135225 and ranged._arIcon:GetTexture() == 140018
		and main._arCount:GetText() == "3", "use the enchant icon or weapon icon fallback and preserve charges")
	check(cd._timing and cd._timing[1] == mock.now and cd._timing[2] == 12 and not cd._hideNumbers and cd:IsShown(),
		"enchant cooldown uses seconds on the game clock and shows countdown numbers")
	mock.now = mock.now + 2
	enchants[0][1].timeLeft = 10000
	enchants[2][2].timeLeft = 16000
	fire("WEAPON_ENCHANT_CHANGED")
	check(cd._timing and cd._timing[1] == mock.now - 2 and cd._timing[2] == 12, "refreshing charges must not restart a running swipe")
	set("auras.showTimers", false)
	check(not cd:IsShown() and main:IsShown(), "turning off duration timers must preserve the enchant icon")
	set("auras.showTimers", true)
	check(cd:IsShown(), "re-enabling timers restores the active cooldown")

	local enter, leave = ranged:GetScript("OnEnter"), ranged:GetScript("OnLeave")
	check(enter and leave, "enchant button has tooltip handlers")
	if enter and leave then
		enter(ranged)
		check(tip:IsOwned(ranged) and tip:IsShown() and tip._unit == "player" and tip._slot == 18,
			"ranged enchant shows the tooltip for inventory slot 18")
		leave(ranged)
		check(not tip:IsShown(), "the owning enchant hides its tooltip when the mouse leaves")
		tip:SetOwner(main)
		tip:Show()
		leave(ranged)
		check(tip:IsShown(), "leaving an enchant must not hide another frame's tooltip")
		enter(ranged)
		set("auras.showEnchants", false)
		check(not tip:IsShown() and not main:IsShown() and not ranged:IsShown() and buffs._auraContainer._point[4] == 0,
			"disabling enchants clears their tooltip and restores the buff anchor")
		set("auras.showEnchants", true)
	end
end

set("unitFrames.scale", 1.25)
check(buffs._scale == 1.25 and debuffs._scale == 1.25, "both holders follow the live unit-frame scale setting")
assert(PA.SetPreview(true))
set("unitFrames.scale", 0.8)
check(buffs._scale == 0.8 and debuffs._scale == 0.8, "the watched scale also applies in the mover preview")
inCombat = true
set("unitFrames.scale", 1.5)
check(buffs._scale == 0.8 and debuffs._scale == 0.8, "do not change the scale in combat")
inCombat = false
fire("PLAYER_REGEN_ENABLED")
check(buffs._scale == 1.5 and debuffs._scale == 1.5, "apply the deferred scale after combat")
assert(PA.SetPreview(false))

_G.C_Item = nil
_G.GetWeaponEnchantInfo = function() return false, nil, nil, nil, true, 9000, 2, 88 end
fire("WEAPON_ENCHANT_CHANGED")
local legacy = buttons[1]
local legacyEnter = legacy and legacy:GetScript("OnEnter")
if legacyEnter then legacyEnter(legacy) end
check(legacy and legacy._arCooldown._timing and legacy._arCooldown._timing[1] == mock.now
	and legacy._arCooldown._timing[2] == 9 and tip._slot == 17 and not buttons[2]:IsShown(),
	"the legacy API still displays only the active off-hand enchant and its timer")

-- The non-native buff list must not compete for the enchant's hover target.
ns.CombatCore.HasAuraContainerSupport = function() return false end
_G.C_UnitAuras = { GetUnitAuras = function(_, filter) return filter == "HELPFUL" and { { icon = 140000 } } or {} end }
assert(loadfile(root .. "/AzerothRoute/UI/PlayerAuras.lua"))("AzerothRoute", ns)
fire("PLAYER_ENTERING_WORLD")
local fallbackBuff
for _, frame in ipairs(mock.frames) do
	if frame:GetParent() == ns.PlayerAuras._buffHolder() and frame._arIcon and frame._arIcon:GetTexture() == 140000 then
		fallbackBuff = frame
	end
end
check(fallbackBuff and fallbackBuff._point[4] == -30, "fallback buffs start after the enchant icon")
_G.GetWeaponEnchantInfo = function() return false, nil, nil, nil, false end
fire("WEAPON_ENCHANT_CHANGED")
check(fallbackBuff and fallbackBuff._point[4] == 0, "fallback buffs reclaim the leading slot when the enchant ends")

assert(#errors == 0, table.concat(errors, "\n"))
print("player_aura_polish_check: spacing, enchant timers/tooltip, legacy data, and scale passed")
