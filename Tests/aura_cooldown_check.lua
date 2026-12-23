-- Aura Studio cooldowns as the Forever client reports them: in a fight a cooldown's start and length are
-- secret (only isActive and isOnGCD can be read), the timer comes as a duration object, and no event says
-- that a cooldown ended. Also sound alerts, item cooldowns, number formats and known ranks.
-- Run with luajit Tests/aura_cooldown_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.class = "PALADIN"
mock.player.locale = "enUS"

local combat = false
_G.InCombatLockdown = function() return combat end
_G.UnitAffectingCombat = function() return combat end
_G.UnitExists = function(u) return u == "player" or u == "target" end

-- A secret value cannot be compared, added or tested: any of it throws, as in the client.
local secret = newproxy(true)
_G.issecretvalue = function(v) return v == secret end
_G.canaccessvalue = function(v) return v ~= secret end

_G.Enum = setmetatable({
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	SpellBookSpellBank = { Player = 0, Pet = 1 },
	SpellBookItemType = { None = 0, Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 },
	UnitAuraSoundTrigger = { Added = 0, Removed = 1, ApplicationsIncreased = 2 },
	NumericRuleFormatRounding = { Nearest = 0, Up = 1, Down = 2 },
}, { __index = function() return nil end })

-- Cooldowns ----------------------------------------------------------------------------------
local JUDGEMENT, HOLY_SHOCK, GCD = 20271, 20473, 29515
local names = { [JUDGEMENT] = "Judgement", [HOLY_SHOCK] = "Holy Shock", [20929] = "Holy Shock", [GCD] = "Global Cooldown",
	[19750] = "Flash of Light", [642] = "Divine Shield" }
local cooldowns, overrides, durations = {}, {}, {}

local function durationObject(id, kind, remaining)
	local d = durations[id .. kind] or { id = id, kind = kind }
	durations[id .. kind] = d
	d.remaining = remaining
	return d
end

local book = {
	{ itemType = 1, spellID = JUDGEMENT, name = "Judgement" },
	{ itemType = 1, spellID = HOLY_SHOCK, name = "Holy Shock" },
	{ itemType = 2, spellID = 20929, name = "Holy Shock" },
	{ itemType = 2, spellID = 642, name = "Divine Shield" },
}
local learned = { [JUDGEMENT] = true, [HOLY_SHOCK] = true }
_G.C_SpellBook = {
	GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #book } end,
	GetSpellBookItemInfo = function(slot) return book[slot] end,
	IsSpellKnown = function(id) return learned[id] == true end,
	-- An unlearned rank has its place in the book too.
	IsSpellInSpellBook = function(id)
		for _, b in ipairs(book) do if b.spellID == id then return true end end
		return false
	end,
}
_G.IsPlayerSpell = function(id) return learned[id] == true end
_G.IsSpellKnown = function(id) return learned[id] == true end

_G.C_Spell = {
	GetSpellName = function(id) return names[id] end,
	GetSpellTexture = function(id) return 135000 + id % 1000 end,
	IsSpellPassive = function() return false end,
	IsSpellUsable = function() return true, false end,
	IsSpellInRange = function() return true end,
	GetOverrideSpell = function(id) return overrides[id] or id end,
	-- cooldowns[id] = { start, length, gcd = only the global cooldown }
	GetSpellCooldown = function(id)
		local c = cooldowns[id]
		local active = c ~= nil and mock.now < c[1] + c[2]
		if combat then
			return { startTime = secret, duration = secret, modRate = secret, isEnabled = true, isActive = active,
				isOnGCD = active and (c.gcd == true) or nil }
		end
		return { startTime = active and c[1] or 0, duration = active and c[2] or 0, modRate = 1, isEnabled = true,
			isActive = active, isOnGCD = active and (c.gcd == true) or nil }
	end,
	GetSpellCooldownDuration = function(id, ignoreGCD)
		local c = cooldowns[id]
		local left = c and max(0, c[1] + c[2] - mock.now) or 0
		if ignoreGCD and c and c.gcd then left = 0 end
		return durationObject(id, ignoreGCD and "own" or "any", left)
	end,
	GetSpellCharges = function() return nil end,
}

local itemCooldown = { 0, 0, 1 }
_G.C_Container = { GetItemCooldown = function(id) if id == 5512 then return unpack(itemCooldown) end return 0, 0, 1 end }

-- Duration text: a binding takes no arguments, is set up call by call, and is userdata.
local bindings = {}
_G.C_StringUtil = {
	CreateNumericRuleFormatter = function(...)
		assert(select("#", ...) == 0, "CreateNumericRuleFormatter takes no arguments")
		return { SetBreakpoints = function(self, rules)
			for i = 2, #rules do assert(rules[i].threshold > rules[i - 1].threshold, "breakpoints must rise") end
			self.rules = rules
		end }
	end,
}
_G.C_DurationUtil = {
	CreateDurationTextBinding = function(...)
		assert(select("#", ...) == 0, "CreateDurationTextBinding takes no arguments")
		local state = { enabled = false }
		local proxy = newproxy(true)
		getmetatable(proxy).__index = {
			SetFontString = function(_, fs) state.fs = fs end,
			SetFormatter = function(_, f) state.formatter = f end,
			SetZeroDurationText = function(_, t) state.zero = t end,
			SetUpdateInterval = function(_, s) state.interval = s end,
			SetDuration = function(_, d) state.duration = d end,
			SetEnabled = function(_, on) state.enabled = on and true or false end,
			Enable = function() state.enabled = true end,
			Disable = function() state.enabled = false end,
		}
		bindings[#bindings + 1] = state
		return proxy
	end,
}
local function boundTo(fs)
	for _, b in ipairs(bindings) do if b.fs == fs and b.enabled then return b end end
end

-- Sounds: one call per spell, the file itself (no Sound Kit).
local sounds, played, nextSound = {}, {}, 0
_G.PlaySound = function(kit) played[#played + 1] = kit end
_G.C_UnitAuras = {
	GetAuraDataByIndex = function() return nil end,
	GetPlayerAuraBySpellID = function() return nil end,
	AddAuraSound = function(trigger, info)
		assert(trigger == 0 or trigger == 1, "AddAuraSound needs an Enum.UnitAuraSoundTrigger")
		assert(type(info.unitToken) == "string" and type(info.spellID) == "number", "AddAuraSound needs unitToken and spellID")
		assert(type(info.soundFileID) == "number" or type(info.soundFileName) == "string", "AddAuraSound needs a sound file")
		assert(info.soundKitID == nil and info.candidateFilters == nil, "AddAuraSound knows no Sound Kits nor filters")
		nextSound = nextSound + 1
		sounds[nextSound] = { trigger = trigger, info = CopyTable(info) }
		return nextSound
	end,
	RemoveAuraSound = function(id) sounds[id] = nil end,
}

-- Frames that remember what the engine gives them.
local createFrame = CreateFrame
_G.CreateFrame = function(kind, name, parent, template)
	local f = createFrame(kind, name, parent, template)
	f.SetPoint = function(self, ...) self._points[#self._points + 1] = { ... } end
	f.ClearAllPoints = function(self) self._points = {} end
	f.SetAllPoints = function(self, to) self._points = { { "ALL", to } } end
	f.GetNumPoints = function(self) return #self._points end
	f.SetSize = function(self, w, h) self._w, self._h = w, h end
	if kind == "Cooldown" then
		f.SetReverse = function(self, on) self._reverse = on end
		f.SetHideCountdownNumbers = function(self, on) self._hideNumbers = on end
		f.SetCooldown = function(self, start, dur) self._numbers, self._object = { start, dur }, nil end
		f.SetCooldownFromDurationObject = function(self, d) self._object, self._numbers = d, nil end
		f.Clear = function(self) self._object, self._numbers = nil, nil end
	elseif kind == "StatusBar" then
		f.SetTimerDuration = function(self, d) self._object, self._value = d, nil end
		f.SetValue = function(self, v) self._value, self._object = v, nil end
	end
	local createTexture = f.CreateTexture
	f.CreateTexture = function(self, ...)
		local t = createTexture(self, ...)
		t.SetDesaturated = function(tex, on) tex._gray = on and true or false end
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

local AE, SI, CC = ns.AuraEngine, ns.AuraSpellIndex, ns.CombatCore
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

AE.SetEnabled(true)
AE.SaveGroup({ id = "grp_row", name = "Row", grow = "RIGHT", spacing = 6, collapse = true })
ns.Set("auraStudio.items", {
	{ id = "judge", name = "Judgement", query = "20271", trigger = "cooldown", display = "icon", group = "grp_row", rangeCheck = true },
	{ id = "judge_bar", name = "Judgement bar", query = "20271", trigger = "cooldown", display = "bar", group = "grp_row" },
	{ id = "judge_oncd", name = "Judgement down", query = "20271", trigger = "cooldown", display = "icon", group = "grp_row", showOnCooldown = true },
	{ id = "judge_ready", name = "Judgement up", query = "20271", trigger = "cooldown", display = "icon", group = "grp_row", showOnReady = true },
	{ id = "judge_avail", name = "Judgement available", query = "20271", trigger = "available", display = "icon", group = "grp_row" },
	{ id = "gcd", name = "GCD", query = "29515", exactID = true, trigger = "cooldown", display = "bar", group = "grp_row", showOnCooldown = true },
	{ id = "stone", name = "Healthstone", query = "", itemID = 5512, trigger = "item_cd", display = "icon", group = "grp_row" },
	{ id = "both", name = "Judgement and its debuff", query = "20271", trigger = "cooldown_aura", auraQuery = "20271", auraUnit = "target",
		auraDebuff = true, group = "grp_row", showOnCooldown = true, sound = true, soundKit = "ping" },
	{ id = "wrath", name = "Buff", query = "19750", trigger = "buff", unit = "player", display = "icon", group = "grp_row" },
})

-- 1. Judgement in a fight: the sweep, the numbers and the gray icon, though its length is secret --------
local judge = node("judge")
check(judge._visual._cd._reverse == false, "a cooldown's sweep uncovers the icon as it runs, as on an action button")
enterCombat()
cooldowns[JUDGEMENT] = { mock.now, 10 }
cooldowns[GCD] = { mock.now, 1.5 }
mock:Fire("SPELL_UPDATE_COOLDOWN")
local own = durations[JUDGEMENT .. "own"]
check(own and judge._visual._cd._object == own, "the sweep runs on the spell's own cooldown, without the global one")
local text = boundTo(judge._visual._dur)
check(text and text.duration == own, "the numbers are bound to the same cooldown")
check(text and text.formatter and text.formatter.rules, "the numbers have a format")
check(text and text.zero == "", "nothing is written at zero")
check(judge._visual._icon._gray == true, "the icon goes gray while Judgement cannot be used")
check(node("judge_bar")._visual._bar._object == own, "a cooldown bar runs on the same cooldown")

-- 2. Auras that come and go with the cooldown do so during the fight, with a place in their group -----------
check(node("judge_oncd").frame:IsShown(), "'on cooldown' appears when the spell is used in a fight")
check(node("both").frame:IsShown() and node("both")._visual:IsShown(), "cooldown + aura shows its cooldown half")
check(node("judge_oncd").frame:GetNumPoints() > 0, "an aura that appears in a fight takes its place in the group")
check(not node("judge_ready").frame:IsShown(), "'ready' hides while the spell is on cooldown")
check(not node("judge_avail").frame:IsShown(), "'available' hides while the spell is on cooldown")
check(node("gcd").frame:IsShown() and node("gcd").frame:GetNumPoints() > 0, "the global cooldown bar shows in a fight")
check(durations[GCD .. "any"] and node("gcd")._visual._bar._object == durations[GCD .. "any"], "the global cooldown's bar runs on the global cooldown")

-- another event in between keeps what is known (isOnGCD is only right in the cooldown's own event)
mock:Fire("SPELL_UPDATE_USABLE")
check(judge._visual._icon._gray == true and boundTo(judge._visual._dur) ~= nil, "other events keep the cooldown on screen")

-- 3. No event says a cooldown ended ----------------------------------------------------------------------
finishCooldowns(10.01)
check(judge._visual._icon._gray == false, "the icon has its colour back when the cooldown ends")
check(boundTo(judge._visual._dur) == nil and (judge._visual._dur:GetText() or "") == "", "the numbers go when the cooldown ends")
check(not node("judge_oncd").frame:IsShown(), "'on cooldown' hides when the cooldown ends")
check(node("judge_ready").frame:IsShown() and node("judge_ready").frame:GetNumPoints() > 0, "'ready' returns when the cooldown ends")
check(node("judge_avail").frame:IsShown(), "'available' returns when the cooldown ends")
check(node("judge_bar")._visual._bar._value == 1, "a bar that stays on screen is full when the spell is ready")
check(not node("gcd").frame:IsShown(), "the global cooldown bar hides")
check(node("both").frame:IsShown() and not node("both")._visual:IsShown(), "cooldown + aura hides only its cooldown half: the aura may be up")

-- 4. The global cooldown is not the spell's ---------------------------------------------------------------
cooldowns[JUDGEMENT] = { mock.now, 1.5, gcd = true }
cooldowns[GCD] = { mock.now, 1.5 }
mock:Fire("SPELL_UPDATE_USABLE")
mock:Fire("SPELL_UPDATE_COOLDOWN")
check(judge._visual._icon._gray == false, "casting something else does not gray Judgement")
check(not node("judge_oncd").frame:IsShown(), "casting something else does not show 'on cooldown'")
check(node("judge_ready").frame:IsShown(), "casting something else does not hide 'ready'")
check(node("gcd").frame:IsShown(), "the global cooldown bar follows every cast")
finishCooldowns(1.51)

-- 5. The same out of a fight, where the numbers can be read -----------------------------------------------
cooldowns[JUDGEMENT] = { mock.now, 10 }
cooldowns[GCD] = nil
mock:Fire("SPELL_UPDATE_COOLDOWN")
leaveCombat()
check(boundTo(judge._visual._dur) == nil, "the client's own numbers stop once the addon can write them")
check(judge._visual._dur:GetText() == "10", "out of a fight the seconds left are written, not " .. tostring(judge._visual._dur:GetText()))
tick(4)
check(judge._visual._dur:GetText() == "6", "and count down, not " .. tostring(judge._visual._dur:GetText()))
tick(6.1)
check(judge._visual._icon._gray == false and (judge._visual._dur:GetText() or "") == "", "and go at the end")
check(node("judge_avail").frame:IsShown(), "'available' returns out of a fight too")

-- 6. An override that takes a spell's place brings its own cooldown ----------------------------------------
overrides[JUDGEMENT] = 19750
cooldowns[19750] = { mock.now, 20 }
mock:Fire("SPELL_UPDATE_COOLDOWN")
check(judge._visual._dur:GetText() == "20", "the spell in Judgement's place gives the cooldown")
overrides[JUDGEMENT], cooldowns[19750] = nil, nil
mock:Fire("SPELL_UPDATE_COOLDOWN")

-- 7. Items ------------------------------------------------------------------------------------------------
itemCooldown = { mock.now, 1800, 1 }
mock:Fire("BAG_UPDATE_COOLDOWN")
local stone = node("stone")
check(stone._visual._cd._numbers and stone._visual._cd._numbers[2] == 1800, "an item's cooldown has its sweep")
check(stone._visual._dur:GetText() == "30m", "an item's cooldown has its time left, not " .. tostring(stone._visual._dur:GetText()))
check(stone._visual._icon._gray == true, "an item on cooldown is gray")
itemCooldown = { 0, 0, 1 }
mock:Fire("BAG_UPDATE_COOLDOWN")
check((stone._visual._dur:GetText() or "") == "" and stone._visual._icon._gray == false, "and is clean when ready")

-- 8. Numbers: tenths, seconds, minutes, hours --------------------------------------------------------------
local rules = CC.CreatePandemicDurationOptions(nil, 0, nil, 3).textFormatter.rules
local function ruleFor(value)
	local hit
	for _, r in ipairs(rules) do if value >= r.threshold then hit = r end end
	return hit
end
check(ruleFor(1).format == "%.1f", "tenths under the threshold")
check(ruleFor(45).format == "%d", "whole seconds")
check(ruleFor(1800).format == "%dm" and ruleFor(1800).components[1].div == 60, "a 30 minute blessing reads 30m, not 1800")
check(ruleFor(7200).format == "%dh" and ruleFor(7200).components[1].div == 3600, "hours")
check(CC.CreatePandemicDurationOptions(nil, 0, nil, 0).textFormatter.rules[1].format == "%d", "no tenths when they are off")

-- 9. If the client gives no text binding, its own cooldown numbers take over -------------------------------
local savedUtil = _G.C_DurationUtil
_G.C_DurationUtil = nil
AE._rebuildAll()
enterCombat()
cooldowns[JUDGEMENT] = { mock.now, 10 }
mock:Fire("SPELL_UPDATE_COOLDOWN")
check(node("judge")._visual._cd._hideNumbers == false, "without a text binding the client's numbers show")
finishCooldowns(10.01)
check(node("judge")._visual._cd._hideNumbers == true, "and hide again")
_G.C_DurationUtil = savedUtil
leaveCombat()

-- 10. Sound alerts -----------------------------------------------------------------------------------------
ns.Set("auraStudio.items", {
	{ id = "snd_buff", query = "20271; 19750", exactID = true, trigger = "buff", unit = "player", sound = true, soundKit = "readycheck" },
	{ id = "snd_miss", query = "19750", exactID = true, trigger = "missing", unit = "player", sound = true },
	{ id = "snd_none", query = "19750", exactID = true, trigger = "buff", sound = true, soundKit = "none" },
	{ id = "snd_proc", query = "19750", exactID = true, trigger = "proc", sound = true, soundKit = "alarm" },
	{ id = "snd_ready", query = "20271", trigger = "cooldown", showOnReady = true, sound = true, soundKit = "ping" },
})
local count, bySpell = 0, {}
for _, s in pairs(sounds) do
	count = count + 1
	bySpell[s.info.spellID .. ":" .. s.trigger] = s.info
end
check(count == 3, "one sound per spell of the auras that have one, not " .. count)
check(bySpell["20271:0"] and bySpell["20271:0"].soundFileID == 567409 and bySpell["20271:0"].unitToken == "player", "a buff's sound plays when it is gained")
check(bySpell["19750:1"] and bySpell["19750:1"].soundFileID == 567397, "a missing buff's sound plays when it is lost")
played = {}
mock:Fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 19750)
check(played[1] == 12889, "a proc's sound plays when it lights up")
mock:Fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 19750)
check(#played == 1, "and not again while it is lit")
enterCombat()
cooldowns[JUDGEMENT] = { mock.now, 10 }
mock:Fire("SPELL_UPDATE_COOLDOWN")
played = {}
finishCooldowns(10.01)
check(played[1] == 3175, "'ready' sounds when the cooldown ends")
leaveCombat()

-- One that began in a fight goes on counting after it, though nothing else on screen needs the addon's timer.
ns.Set("auraStudio.items", { { id = "alone", query = "20271", trigger = "cooldown", display = "icon" } })
enterCombat()
cooldowns[JUDGEMENT] = { mock.now, 10 }
mock:Fire("SPELL_UPDATE_COOLDOWN")
leaveCombat()
tick(4)
check(node("alone")._visual._dur:GetText() == "6", "a cooldown begun in a fight counts on after it, not " .. tostring(node("alone")._visual._dur:GetText()))
ns.Set("auraStudio.items", { { id = "snd_ready", query = "20271", trigger = "cooldown", display = "icon", showOnReady = true } })

local decoded, shared = ns.AuraStrings.Decode((ns.AuraStrings.ExportItem("snd_ready")))
check(decoded and shared.item.showOnReady == true, "a shared aura keeps when its cooldown shows")

-- 11. A rank not learned yet is in the book, and is not known ----------------------------------------------
check(SI.HighestKnownID(SI.Resolve("Holy Shock")) == HOLY_SHOCK, "the cooldown is read from the highest rank the player has")
check(SI.IsSpellKnownAnyRank(HOLY_SHOCK) == true and SI.IsSpellKnownAnyRank(20929) == true, "a spell with a learned rank is known")
check(SI.IsSpellKnownAnyRank(642) == false, "a spell with no learned rank is not")

check(#mock.errors == 0, "errors: " .. table.concat(mock.errors, " | "))
if #failures > 0 then
	error(#failures .. " failure(s):\n- " .. table.concat(failures, "\n- "), 0)
end
print("aura_cooldown_check: cooldowns in a fight, end of cooldown, group places, items, number formats, sounds and known ranks passed")
