-- Aura Studio's weapon enchant, cast and totem triggers and the marks on bars, for any class and also in a
-- fight, where the client keeps a cast's times, a totem's and a power's maximum secret.
-- Run with luajit Tests/aura_triggers_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.class = "SHAMAN"
mock.player.locale = "enUS"

local combat = false
_G.InCombatLockdown = function() return combat end
_G.UnitAffectingCombat = function() return combat end
local hasTarget = true
_G.UnitExists = function(u) return u == "player" or (u == "target" and hasTarget) end
local hostile = true
_G.UnitCanAttack = function() return hostile end

-- A secret value cannot be compared, added or tested: any of it throws, as in the client.
local secret, secretYes = newproxy(true), newproxy(true)
_G.issecretvalue = function(v) return v == secret or v == secretYes end
_G.canaccessvalue = function(v) return not issecretvalue(v) end
local function hidden(v) if combat then return secret end return v end

_G.Enum = setmetatable({
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	SpellBookSpellBank = { Player = 0, Pet = 1 },
	SpellBookItemType = { None = 0, Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 },
	NumericRuleFormatRounding = { Nearest = 0, Up = 1, Down = 2 },
	WeaponSlot = { MainHand = 0, OffHand = 1, Ranged = 2 },
	ItemEnchantType = { Permanent = 1, Temporary = 2, Imbue = 3 },
}, { __index = function() return nil end })

local function durationObject(total)
	return { total = total, IsZero = function() return hidden(false) end, GetTotalDuration = function() return hidden(total) end }
end

-- Weapon enchants: a list per hand, in milliseconds. A permanent one is always there.
local weapons = { [16] = 2, [17] = nil, [18] = nil } -- the item class of what each hand holds (2: a weapon)
local enchants = { [0] = {}, [1] = {}, [2] = {} }
local PERMANENT = { hasEnchant = true, enchantType = 1, timeLeft = 0, charges = 0, enchantID = 1 }
_G.GetInventoryItemID = function(_, slot) return weapons[slot] and 9000 + slot or nil end
_G.GetInventoryItemTexture = function(_, slot) return weapons[slot] and 500 + slot or nil end
_G.C_Item = {
	GetWeaponEnchantInfo = function(slot)
		local out = { PERMANENT }
		for _, e in ipairs(enchants[slot]) do
			out[#out + 1] = { hasEnchant = true, enchantType = e.type or 3, timeLeft = (e.ends - mock.now) * 1000, charges = e.charges or 0,
				enchantID = 7, enchantIconID = e.icon }
		end
		return out
	end,
	GetItemInfoInstant = function(id) return id, "", "", "", 1, weapons[id - 9000] or 0, 0 end,
}

-- Casts and channels; in a fight all but their being there is secret.
local casts, channels = {}, {}
_G.UnitCastingInfo = function(unit)
	local c = casts[unit]
	if not c then return nil end
	return hidden(c.name), hidden(c.name), hidden(c.icon), hidden(c.start * 1000), hidden((c.start + c.len) * 1000), false, "id",
		hidden(c.fixed or false), hidden(1)
end
_G.UnitChannelInfo = function(unit)
	local c = channels[unit]
	if not c then return nil end
	return hidden(c.name), hidden(c.name), hidden(c.icon), hidden(c.start * 1000), hidden((c.start + c.len) * 1000), false,
		hidden(c.fixed or false), hidden(1)
end
_G.UnitCastingDuration = function(unit) local c = casts[unit]; if c then c.obj = c.obj or durationObject(c.len) return c.obj end end
_G.UnitChannelDuration = function(unit) local c = channels[unit]; if c then c.obj = c.obj or durationObject(c.len) return c.obj end end

local totems = {}
_G.GetTotemInfo = function(slot)
	local t = totems[slot]
	if not t then return false, "", 0, 0, 0 end
	return hidden(true), hidden(t.name), hidden(t.start), hidden(t.len), hidden(t.icon)
end
_G.GetTotemDuration = function(slot) local t = totems[slot]; if t then t.obj = t.obj or durationObject(t.len) return t.obj end end

local power = { [3] = 40 }
_G.UnitPower = function(_, kind) return hidden(power[kind] or 0) end
_G.UnitPowerMax = function() return hidden(100) end
_G.UnitPowerType = function() return 3 end
_G.UnitHealth = function() return hidden(700) end
_G.UnitHealthMax = function() return hidden(1000) end

_G.C_Spell = {
	GetSpellName = function(id) return ({ [8042] = "Earth Shock", [17364] = "Stormstrike" })[id] end,
	GetSpellTexture = function(id) return 135000 + id % 1000 end,
	IsSpellPassive = function() return false end,
	IsSpellUsable = function() return true, false end,
	GetOverrideSpell = function(id) return id end,
	GetSpellCooldown = function() return { startTime = hidden(0), duration = hidden(0), isEnabled = true, isActive = false } end,
	GetSpellCooldownDuration = function() return durationObject(0) end,
	GetSpellCharges = function() return nil end,
}
_G.C_StringUtil = { CreateNumericRuleFormatter = function() return { SetBreakpoints = function() end } end }
local bindings = {}
_G.C_DurationUtil = {
	CreateDurationTextBinding = function()
		local state, proxy = { enabled = false }, newproxy(true)
		getmetatable(proxy).__index = {
			SetFontString = function(_, fs) state.fs = fs end,
			SetFormatter = function() end, SetZeroDurationText = function() end, SetUpdateInterval = function() end,
			SetDuration = function(_, d) state.duration = d end,
			SetEnabled = function(_, on) state.enabled = on and true or false end,
			Enable = function() state.enabled = true end, Disable = function() state.enabled = false end,
		}
		bindings[#bindings + 1] = state
		return proxy
	end,
}
local function boundTo(fs)
	for _, b in ipairs(bindings) do if b.fs == fs and b.enabled then return b end end
end
local played = 0
_G.PlaySound = function() played = played + 1 end

-- Frames that remember what the engine gives them.
local createFrame = CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
	local f = createFrame(kind, name, parent, template)
	f.SetPoint = function(self, ...) self._points[#self._points + 1] = { ... } end
	f.ClearAllPoints = function(self) self._points = {} end
	f.SetAllPoints = function(self, to) self._points = { { "ALL", to } } end
	f.GetNumPoints = function(self) return #self._points end
	f.SetAlpha = function(self, a) self._alpha = a end
	f.SetAlphaFromBoolean = function(self, b, yes, no) self._alpha = { b, yes, no } end
	if kind == "Cooldown" then
		f.SetCooldown = function(self, start, dur) self._numbers, self._object = { start, dur }, nil end
		f.SetCooldownFromDurationObject = function(self, d) self._object, self._numbers = d, nil end
		f.Clear = function(self) self._object, self._numbers = nil, nil end
	elseif kind == "StatusBar" then
		f.SetTimerDuration = function(self, d, _, dir) self._object, self._dir, self._value = d, dir, nil end
		f.SetValue = function(self, v) self._value, self._object = v, nil end
		f.SetMinMaxValues = function(self, lo, hi) self._lo, self._hi = lo, hi end
		f.SetReverseFill = function(self, on) self._reverse = on end
		f.SetOrientation = function(self, o) self._orientation = o end
		local fill = f:CreateTexture()
		f.GetStatusBarTexture = function() return fill end
	end
	local createTexture = f.CreateTexture
	f.CreateTexture = function(self, ...)
		local t = createTexture(self, ...)
		t.SetDesaturated = function(tex, on) tex._gray = on and true or false end
		t._points = {}
		t.SetPoint = function(tex, ...) tex._points[#tex._points + 1] = { ... } end
		t.ClearAllPoints = function(tex) tex._points = {} end
		return t
	end
	return f
end

local function loadPack(name, namespace)
	local function loadManifest(path)
		local file = assert(io.open(path, "rb"))
		local content = file:read("*a")
		file:close()
		local directory = path:match("^(.*/)")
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
			local child = directory .. entry:gsub("\\", "/")
			if child:sub(-4) == ".lua" then
				assert(loadfile(child))(name, namespace)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)

local AE, CC = ns.AuraEngine, ns.CombatCore
local failures = {}
local function check(ok, message)
	if not ok then failures[#failures + 1] = message end
	return ok
end

local function enterCombat()
	combat = true
	mock:Fire("PLAYER_REGEN_DISABLED")
end
local function leaveCombat()
	combat = false
	mock:Fire("PLAYER_REGEN_ENABLED")
end
local function tick(seconds)
	mock.now = mock.now + seconds
	for _, f in ipairs(mock.frames) do
		local fn = f:GetScript("OnUpdate")
		if fn and f:IsShown() then fn(f, 0.2) end
	end
end
-- The client runs OnCooldownDone only on a shown Cooldown frame whose time ran out.
local function finishCooldowns(seconds)
	mock.now = mock.now + seconds
	for _, f in ipairs(mock.frames) do
		local fn = f._kind == "Cooldown" and f:GetScript("OnCooldownDone")
		if fn and f:IsShown() and (f._object or f._numbers) then fn(f) end
	end
end
local function node(id) return assert(AE._node(id), "no aura node " .. id) end
local function shown(id) return node(id).frame:IsShown() end

AE.SetEnabled(true)
AE.SaveGroup({ id = "grp_row", name = "Row", grow = "RIGHT", spacing = 6, collapse = true })
ns.Set("auraStudio.items", {
	{ id = "mh_on", name = "Main hand", trigger = "enchant", swingHand = "main", display = "bar", group = "grp_row", marks = "300" },
	{ id = "mh_off", name = "Main hand gone", trigger = "enchant", swingHand = "main", mode = "missing_or_expiring", pandemic = 120,
		display = "icon", group = "grp_row", sound = true, soundKit = "ping" },
	{ id = "mh_always", name = "Main hand always", trigger = "enchant", swingHand = "main", mode = "always", display = "icon", group = "grp_row" },
	{ id = "oh_off", name = "Off hand gone", trigger = "enchant", swingHand = "off", mode = "missing_or_expiring", display = "icon", group = "grp_row" },
	{ id = "cast", name = "Target cast", trigger = "cast", unit = "target", display = "bar", group = "grp_row", barElapsed = true, marks = "0.5, 50%" },
	{ id = "kick", name = "Kick", trigger = "cast", unit = "target", interruptOnly = true, display = "icon", group = "grp_row", sound = true, soundKit = "ping" },
	{ id = "mine", name = "My cast", trigger = "cast", unit = "player", display = "bar", group = "grp_row" },
	{ id = "fire", name = "Fire totem", trigger = "totem", totemSlot = 1, display = "bar", group = "grp_row", marks = "10" },
	{ id = "no_fire", name = "No fire totem", trigger = "totem", totemSlot = 1, mode = "missing_or_expiring", pandemic = 5, display = "icon", group = "grp_row" },
	{ id = "any", name = "Any totem", trigger = "totem", totemSlot = 0, display = "icon", group = "grp_row" },
	{ id = "energy", name = "Energy", trigger = "power", powerType = 3, display = "bar", group = "grp_row", marks = "35, 60, 500, junk" },
	{ id = "health", name = "Health", trigger = "health", unit = "target", display = "bar", group = "grp_row", marks = "20" },
	{ id = "swing", name = "Swing", trigger = "swing", display = "bar", group = "grp_row", marks = "0.4", barElapsed = true },
	{ id = "shock", name = "Earth Shock", query = "8042", trigger = "cooldown", mode = "missing_or_expiring", display = "icon", group = "grp_row" },
})

-- 1. Weapon enchants ------------------------------------------------------------------------------------------
check(not shown("mh_on") and shown("mh_off") and shown("mh_always"), "without an enchant: the warning shows and the timer does not (a permanent one is none)")
check(node("mh_always")._visual._icon._gray == true, "an 'always' aura is gray while the weapon has none")
check(not shown("oh_off"), "no warning for a hand that holds no weapon")
check(AE.GetItem("shock").mode == "normal", "a mode means nothing to a cooldown")

enchants[0] = { { ends = mock.now + 1800, charges = 40, icon = 136086 } }
mock:Fire("UNIT_INVENTORY_CHANGED", "player")
check(shown("mh_on") and not shown("mh_off"), "a new enchant shows its timer and takes the warning away")
local v = node("mh_on")._visual
check(v._dur:GetText() == "30m", "its time is written in minutes, not " .. tostring(v._dur:GetText()))
check(v._icon:GetTexture() == 136086, "it has the enchant's own icon")
check(v._bar._hi == 1800 and v._bar._value == 1800, "a fresh enchant fills its bar")
check(node("mh_always")._visual._icon._gray == false, "and gives the 'always' aura its colour")
tick(600)
check(math.abs(v._bar._value - 1200) < 0.01 and v._bar._hi == 1800, "the bar drains against the whole length")
mock:Fire("UNIT_INVENTORY_CHANGED", "player")
check(v._bar._hi == 1800, "and keeps that length when the bags change")

played = 0
finishCooldowns(1081) -- 119 s left
check(shown("mh_off") and shown("mh_on"), "the warning comes the chosen time before the end")
check(played == 1, "and sounds once, not " .. played)
enchants[0] = { { ends = mock.now + 1800 } }
mock:Fire("WEAPON_ENCHANT_CHANGED")
check(not shown("mh_off"), "a renewed enchant takes the warning away")
enchants[0] = {}
finishCooldowns(1801)
check(shown("mh_off") and not shown("mh_on"), "the end of an enchant needs no event")
weapons[17] = 2
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 17)
check(shown("oh_off"), "a weapon in the off hand is missed once it is there")
weapons[17] = 4
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 17)
check(not shown("oh_off"), "a shield takes no enchant of this kind")

-- 2. Casts -------------------------------------------------------------------------------------------------------
check(not shown("cast") and not shown("kick") and not shown("mine"), "nothing shows while nobody casts")
casts.target = { name = "Shadow Bolt", icon = 777, start = mock.now, len = 3 }
mock:Fire("UNIT_SPELLCAST_START", "target")
check(shown("cast") and shown("kick") and not shown("mine"), "a cast shows on the auras of who casts it")
v = node("cast")._visual
check(v._name:GetText() == "Shadow Bolt" and v._icon:GetTexture() == 777, "with its name and icon")
check(v._bar._hi == 3 and v._bar._value == 0, "a bar that fills up starts empty")
tick(1)
check(math.abs(v._bar._value - 1) < 0.01, "and fills as the cast goes on")
casts.target.fixed = true
mock:Fire("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
check(shown("cast") and not shown("kick"), "one that cannot be interrupted leaves the 'interrupt' aura")
casts.target = nil
mock:Fire("UNIT_SPELLCAST_STOP", "target")
check(not shown("cast"), "the end of the cast hides it")
hostile = false
casts.target = { name = "Heal", icon = 1, start = mock.now, len = 3 }
mock:Fire("UNIT_SPELLCAST_START", "target")
check(shown("cast") and not shown("kick"), "a friend's cast is not one to interrupt")
hostile = true
-- UNIT_SPELLCAST_STOP comes while the client may still report the cast.
mock:Fire("UNIT_SPELLCAST_STOP", "target")
check(not shown("cast"), "a stopped cast hides although the client still names it")
casts.target = nil

enterCombat()
played = 0
casts.target = { name = "Frostbolt", icon = 778, start = mock.now, len = 2.5 }
mock:Fire("UNIT_SPELLCAST_START", "target")
check(shown("cast") and v._bar._object == casts.target.obj and v._bar._dir == 0, "in a fight the client's own timer fills the bar")
check(v._name:GetText() == secret and v._icon:GetTexture() == secret, "the secret name and icon go to the screen as they are")
check(boundTo(v._dur) and boundTo(v._dur).duration == casts.target.obj, "and so does the time left")
local a = node("kick")._visual._alpha
check(type(a) == "table" and a[1] == secret and a[2] == 0 and a[3] == 1, "the client hides what cannot be interrupted")
check(played == 0, "no sound for a cast that may not be interruptible")
casts.target = nil
mock:Fire("PLAYER_TARGET_CHANGED")
check(not shown("cast"), "another target, another cast")
channels.target = { name = "Drain Life", icon = 779, start = mock.now, len = 5 }
mock:Fire("UNIT_SPELLCAST_CHANNEL_START", "target")
check(shown("cast") and v._bar._object == channels.target.obj, "channels count too")
channels.target = nil
mock:Fire("UNIT_SPELLCAST_CHANNEL_STOP", "target")
check(not shown("cast"), "and end")

-- 3. Totems --------------------------------------------------------------------------------------------------------
check(not shown("fire") and shown("no_fire") and not shown("any"), "without a totem only the warning shows")
totems[1] = { name = "Searing Totem", start = mock.now, len = 30, icon = 135825 }
mock:Fire("PLAYER_TOTEM_UPDATE", 1)
check(shown("fire") and shown("any") and not shown("no_fire"), "a totem shows in a fight, where its times are secret")
check(node("fire")._visual._bar._object == totems[1].obj, "and runs on the client's timer")
leaveCombat()
check(node("fire")._visual._bar._hi == 30, "out of the fight the addon reads it")
totems[1] = nil
mock:Fire("PLAYER_TOTEM_UPDATE", 1)
check(not shown("fire") and shown("no_fire"), "a totem that falls brings the warning back")
totems[3] = { name = "Healing Stream Totem", start = mock.now, len = 60, icon = 135127 }
mock:Fire("PLAYER_TOTEM_UPDATE", 3)
check(shown("any") and not shown("fire"), "each slot is its own, 'any' takes whichever stands")
check(node("any")._visual._icon:GetTexture() == 135127, "with the totem's icon")

-- 4. Marks on bars ---------------------------------------------------------------------------------------------------
local function marks(id)
	local out = {}
	for _, m in ipairs(node(id)._visual._bar._arMarks or {}) do if m.line:IsShown() then out[#out + 1] = m end end
	return out
end
mock:Fire("UNIT_POWER_UPDATE", "player")
local m = marks("energy")
check(#m == 2, "marks beyond the bar's end and words are left out: " .. #m)
check(m[1] and m[1].gauge._hi == 100 and m[1].gauge._value == 35 and m[2].gauge._value == 60, "a power bar's marks are amounts")
check(m[1] and m[1].line._points[1][2] == m[1].gauge:GetStatusBarTexture(), "each hangs from the end of its own gauge")
m = marks("health")
check(m[1] and m[1].gauge._hi == 100 and m[1].gauge._value == 20, "a health bar's are percentages")
mock:Fire("PLAYER_SWING", 3.4, 0)
m = marks("swing")
check(m[1] and m[1].gauge._hi == 3.4 and m[1].gauge._value == 0.4, "a swing's are seconds before the blow")
check(m[1] and m[1].gauge._reverse == true, "counted from the other end when the bar fills up")
check(node("swing")._visual._bar._value < 0.001, "a swing bar that fills up starts empty")
enterCombat()
casts.target = { name = "Frostbolt", icon = 778, start = mock.now, len = 2.5 }
mock:Fire("UNIT_SPELLCAST_START", "target")
m = marks("cast")
check(#m == 2 and m[1].gauge._hi == secret and m[1].gauge._value == 0.5, "in a fight the mark is placed by the client against the secret length")
check(m[2] and m[2].gauge._hi == 100 and m[2].gauge._value == 50, "a share of the bar needs no length")
mock:Fire("UNIT_POWER_UPDATE", "player")
m = marks("energy")
check(m[1] and m[1].gauge._hi == secret and m[1].gauge._value == 35, "a secret maximum places a power bar's marks too")
casts.target = nil
mock:Fire("UNIT_SPELLCAST_STOP", "target")
leaveCombat()
AE.SaveItem((function() local it = AE.GetItem("energy"); it.marks = ""; return it end)())
mock:Fire("UNIT_POWER_UPDATE", "player")
check(#marks("energy") == 0, "no marks, no lines")

-- 5. What has nothing to say ----------------------------------------------------------------------------------------------
hasTarget = false
mock:Fire("PLAYER_TARGET_CHANGED")
check(not shown("health"), "a target's bar goes with the target")
hasTarget = true
mock:Fire("PLAYER_TARGET_CHANGED")
check(shown("health"), "and comes back with the next")
ns.Set("auraStudio.items", {
	{ id = "said", name = "Oil!", trigger = "enchant", swingHand = "main", mode = "missing_or_expiring", display = "text" },
	{ id = "tick", name = "Drink", trigger = "swing", display = "bar", marks = "0.5" },
	{ id = "mine", name = "Mine", trigger = "cast", unit = "target", display = "bar", marks = "1, 25%", barVertical = true, barReverse = true },
	{ id = "words", name = "Words", trigger = "power", display = "bar", marks = "0,4; 1.5 30 % x 120% 7 8 9" },
})
check(node("said")._visual._dur:GetText() == "Oil!", "a text aura without a time says its name")
check(AE.GetItem("words").marks == "0.4, 1.5, 30%, 7, 8", "marks are read as people write them, five at most: " .. AE.GetItem("words").marks)
AE.SetPreview(true)
check(shown("mine") and shown("tick") and #marks("mine") == 2 and #marks("tick") == 1, "the preview shows the marks")
m = marks("mine")[1]
check(m and m.gauge._reverse == true and m.gauge._orientation == "VERTICAL", "in the bar's own direction")
check(node("mine")._visual._name:GetText() == "Mine", "and the aura's own name")
AE.SetPreview(false)
check(not shown("mine"), "and nothing stays after it")
ns.Set("auraStudio.items", {
	{ id = "mh_off", name = "Gone", trigger = "enchant", swingHand = "main", mode = "missing_or_expiring", pandemic = 120, display = "icon" },
	{ id = "kick", name = "Kick", trigger = "cast", unit = "target", interruptOnly = true, display = "icon" },
	{ id = "fire", name = "Fire", trigger = "totem", totemSlot = 1, display = "bar", marks = "10" },
	{ id = "swing", name = "Swing", trigger = "swing", display = "bar", marks = "0.4", barElapsed = true },
	{ id = "any", name = "Any", trigger = "totem", totemSlot = 0, display = "icon" },
})

-- 6. What is shared and imported ------------------------------------------------------------------------------------------
local AStr = ns.AuraStrings
for _, id in ipairs({ "mh_off", "kick", "fire", "swing", "any" }) do
	local ok, data = AStr.Decode((assert(AStr.ExportItem(id))))
	local copy, it = ok and AE.NormalizeItem(data.item), AE.GetItem(id)
	for _, field in ipairs({ "trigger", "swingHand", "mode", "pandemic", "unit", "interruptOnly", "totemSlot", "marks", "barElapsed" }) do
		check(copy and copy[field] == it[field], "a shared '" .. id .. "' keeps " .. field)
	end
end
local WAI = ns.AuraWAImport
local function import(name, trigger, extra)
	local d = { id = name, uid = name, regionType = "aurabar", triggers = { { trigger = trigger } }, load = {}, subRegions = {} }
	for k, val in pairs(extra or {}) do d[k] = val end
	local res = WAI.Translate({ m = "d", d = d })
	return AE.NormalizeItem(res.items[1]), res.warnings
end
local it, warn = import("Oil", { type = "item", event = "Weapon Enchant", weapon = "off", showOn = "showOnMissing" })
check(it.trigger == "enchant" and it.swingHand == "off" and it.mode == "missing_or_expiring" and it.enabled and warn.unsupportedTriggers == 0, "a weapon enchant is imported")
it = import("Kick it", { type = "unit", event = "Cast", unit = "focus", use_interruptible = true, interruptible = true },
	{ subRegions = { { type = "subtick", tick_visible = true, tick_placement_mode = "AtValue", tick_placements = { "0.5", "1" } },
		{ type = "subtick", tick_visible = true, tick_placement_mode = "AtPercent", tick_placements = { "50" } } } })
check(it.trigger == "cast" and it.unit == "focus" and it.interruptOnly and it.enabled, "a cast is imported")
check(it.marks == "0.5, 1, 50%", "with its ticks, not " .. tostring(it.marks))
it = import("Fire", { type = "spell", event = "Totem", use_totemType = true, totemType = 1, use_inverse = true })
check(it.trigger == "totem" and it.totemSlot == 1 and it.mode == "missing_or_expiring", "a totem is imported")

if #failures > 0 then
	for _, f in ipairs(failures) do print("  - " .. f) end
	error(("aura_triggers_check: %d rule(s) broken"):format(#failures), 0)
end
assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_triggers_check: weapon enchants, casts, totems and marks, also in a fight, passed")
