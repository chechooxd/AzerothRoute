-- Off-spec gear upgrade tooltip line (Gear/OffSpec.lua, Gear/Tooltip.lua, Gear/Options.lua; odd/tasks/zygor-more.md
-- S5, S7): a setting picks an off-spec for the player's class; item tooltips show "Off-spec (<spec>)" with the
-- comparison alongside the main spec on usable non-equipped items. No bag arrows, and no Forever Leveling BiS or
-- talent stat weights applied to the off-spec.
-- Run with luajit Tests/offspec_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.class = "WARRIOR"
mock.player.className = "Warrior"
mock.player.level = 30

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

-- Slot names in globals as the client exposes them.
_G.CHESTSLOT = "Chest"
_G.HEADSLOT = "Head"
_G.NECKSLOT = "Neck"
_G.MAINHANDSLOT = "Main Hand"
_G.SECONDARYHANDSLOT = "Off Hand"
_G.FINGER0SLOT = "Finger"

-- Synthetic items outside ItemDB so stats come strictly from C_Item.GetItemStats / GetItemInfo.
local function linkOf(id) return "|cff0070dd|Hitem:" .. id .. "::::::::30:::::|h[Test Item " .. id .. "]|h|r" end
local items = {
	-- 990001: Worn Arms chest (Mail, Str +15, Agi +5, Sta +5, Armor 200)
	[990001] = {
		loc = "INVTYPE_CHEST", class = 4, sub = 3, req = 25, q = 3,
		stats = { ITEM_MOD_STRENGTH_SHORT = 15, ITEM_MOD_AGILITY_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 5, RESISTANCE0_NAME = 200 },
	},
	-- 990002: Tank chest (Mail, Sta +14, Defense +8, Armor 250) -> downgrade for Arms, ~31% upgrade for Protection!
	[990002] = {
		loc = "INVTYPE_CHEST", class = 4, sub = 3, req = 25, q = 3,
		stats = { ITEM_MOD_STAMINA_SHORT = 14, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 8, RESISTANCE0_NAME = 250 },
	},
	-- 990003: Huge Arms + Prot chest (Str +30, Sta +25, Armor 300) -> upgrades BOTH Arms and Protection!
	[990003] = {
		loc = "INVTYPE_CHEST", class = 4, sub = 3, req = 25, q = 3,
		stats = { ITEM_MOD_STRENGTH_SHORT = 30, ITEM_MOD_STAMINA_SHORT = 25, RESISTANCE0_NAME = 300 },
	},
	-- 990004: Tiny chest (Sta +1, Armor 50) -> downgrade for both
	[990004] = {
		loc = "INVTYPE_CHEST", class = 4, sub = 3, req = 25, q = 2,
		stats = { ITEM_MOD_STAMINA_SHORT = 1, RESISTANCE0_NAME = 50 },
	},
	-- 990005: Future-level Tank chest (req 38, same tank stats)
	[990005] = {
		loc = "INVTYPE_CHEST", class = 4, sub = 3, req = 38, q = 3,
		stats = { ITEM_MOD_STAMINA_SHORT = 14, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 8, RESISTANCE0_NAME = 250 },
	},
	-- 990006: Neck for empty neck slot (only Defense +10; Arms weighs Defense 0.2 -> still >0! Wait: test empty slot with off-spec vs unusable)
	-- Let's make 990006 a Plate tank helm (sub = 4, usable at 40) when warrior is level 30? Wait: plate becomes usable at 40 (`at level 40`!).
	-- What about a cloth healer piece? Cloth is usable by warrior, e.g. Ring with Spirit=0 vs nothing -> for an item that does NOT upgrade main spec:
	-- Main spec is Arms with worn chest 990001; if main spec wears neck 990007 (Str +10) and candidate 990008 has Int +10 (Prot has 0 Int weight) -> no.
	-- Let's also test empty slot when slot is empty vs FLB! If FLB is active for main spec and says 990009 (a tank neck in empty neck slot) has gain = nil / negative?
	[990006] = {
		loc = "INVTYPE_NECK", class = 4, sub = 0, req = 25, q = 2,
		stats = { ITEM_MOD_STAMINA_SHORT = 15, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 10 },
	},
	-- 990007: Worn main-spec Arms neck (Str +20)
	[990007] = {
		loc = "INVTYPE_NECK", class = 4, sub = 0, req = 25, q = 3,
		stats = { ITEM_MOD_STRENGTH_SHORT = 20 },
	},
	-- 990008: Unusable wand (weapon sub 19)
	[990008] = {
		loc = "INVTYPE_RANGEDRIGHT", class = 2, sub = 19, req = 25, q = 2,
		stats = { ITEM_MOD_INTELLECT_SHORT = 5, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 20 },
	},
	-- 990009: Same as equipped (< 0.05% diff for Prot) -> Str +15, Agi +5, Sta +5, Defense +0.01, Armor 200
	[990009] = {
		loc = "INVTYPE_CHEST", class = 4, sub = 3, req = 25, q = 3,
		stats = { ITEM_MOD_STRENGTH_SHORT = 15, ITEM_MOD_AGILITY_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 5, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 0.01, RESISTANCE0_NAME = 200 },
	},
	-- 990010: Neck with pure Intellect (scores 0 for Warrior Protection) -> tests off.old == 0
	[990010] = {
		loc = "INVTYPE_NECK", class = 4, sub = 0, req = 25, q = 2,
		stats = { ITEM_MOD_INTELLECT_SHORT = 10 },
	},
	-- 990011: Neck with pure Intellect 12 (scores 0 for Protection too) -> same as equipped vs 990010
	[990011] = {
		loc = "INVTYPE_NECK", class = 4, sub = 0, req = 25, q = 2,
		stats = { ITEM_MOD_INTELLECT_SHORT = 12 },
	},
	-- 990012: Future-level downgrade chest (req 38 at level 30, tiny stats)
	[990012] = {
		loc = "INVTYPE_CHEST", class = 4, sub = 3, req = 38, q = 2,
		stats = { ITEM_MOD_STAMINA_SHORT = 1, RESISTANCE0_NAME = 50 },
	},
}

local worn = { [5] = linkOf(990001), [2] = linkOf(990007) }
_G.GetInventoryItemLink = function(unit, slot) return unit == "player" and worn[slot] or nil end
_G.C_Item = _G.C_Item or {}
C_Item.GetItemInfo = function(item)
	local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
	local d = id and items[id]
	if not d then return nil end
	return "Test Item " .. id, linkOf(id), d.q, d.req, d.req, "Armor", "", 1, d.loc, 130000, 0, d.class, d.sub
end
C_Item.GetItemInfoInstant = function(item)
	local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
	local d = id and items[id]
	if not d then return nil end
	return id, "Armor", "", d.loc, 130000, d.class, d.sub
end
C_Item.GetItemStats = function(item)
	local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
	local d = id and items[id]
	return d and d.stats or nil
end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

local L = ns.L
local Gear = assert(ns.Gear, "ns.Gear missing")
assert(type(Gear.OffSpecSpec) == "function" and type(Gear.CompareOffSpec) == "function" and type(Gear.OffSpecLine) == "function",
	"Gear/OffSpec.lua must expose OffSpecSpec, CompareOffSpec, OffSpecLine")

local function findOffSpecLine(link)
	for _, line in ipairs(Gear.TooltipLines(link)) do
		if type(line[1]) == "string" and line[1]:find("Off-spec", 1, true) then
			return line
		end
	end
	return nil
end

-- 1. Default off-spec is "none" -> no off-spec tooltip line.
assert(ns.Get("gear.offSpec.WARRIOR") == "none", "default off-spec is none")
assert(Gear.OffSpecSpec() == nil, "OffSpecSpec nil when none")
assert(findOffSpecLine(linkOf(990002)) == nil, "no off-spec line when off-spec is none")

-- 2. Off-spec equal to main spec -> no off-spec tooltip line.
ns.Set("gear.spec.WARRIOR", "protection")
ns.Set("gear.offSpec.WARRIOR", "protection")
assert(Gear.OffSpecSpec() == nil, "OffSpecSpec nil when equal to main spec")
assert(findOffSpecLine(linkOf(990002)) == nil, "no off-spec line when off-spec equals main spec")

-- 3. Off-spec = protection, main spec = arms:
--    990002 downgrades Arms and upgrades Protection -> Off-spec line appears, while Gear.IsUpgrade remains false!
ns.Set("gear.spec.WARRIOR", "arms")
ns.Set("gear.offSpec.WARRIOR", "protection")
local key, label = Gear.OffSpecSpec()
assert(key == "protection" and label == "Protection (tank)", "OffSpecSpec returns protection")
local line = assert(findOffSpecLine(linkOf(990002)), "off-spec upgrade line added for 990002")
assert(line[1] == string.format(L["Off-spec (%s)"], L["Protection (tank)"]), "left label: " .. tostring(line[1]))
assert(line[2]:find("%+%d+%% " .. L["upgrade"]) and line[2]:find("Chest", 1, true), "right gain + slot: " .. tostring(line[2]))
assert(Gear.IsUpgrade(linkOf(990002)) == false, "no bag mark / IsUpgrade stays false for off-spec-only item")
assert(Gear.FillsEmptySlot(linkOf(990002)) == false, "FillsEmptySlot stays false")

-- 4. Item that ALREADY upgrades main spec (990003) -> off-spec line STILL shown alongside main spec.
assert(Gear.IsUpgrade(linkOf(990003)) == true, "990003 upgrades main spec")
local bothLine = assert(findOffSpecLine(linkOf(990003)), "off-spec line shown even when item upgrades main spec")
assert((bothLine[2]:find(L["upgrade"], 1, true) or bothLine[2]:find(L["big upgrade"], 1, true))
	and bothLine[2]:find("Chest", 1, true), "both-upgrade right text: " .. tostring(bothLine[2]))

-- 5. Downgrade (990004) and same-as-equipped (990009) ARE shown; unusable (990008) or equipped (990001) -> nil.
local downLine = assert(findOffSpecLine(linkOf(990004)), "downgrade shows off-spec line")
assert(downLine[2]:find(L["downgrade"], 1, true) and downLine[2]:find("Chest", 1, true),
	"downgrade text: " .. tostring(downLine[2]))
assert(downLine[6] > downLine[7], "downgrade uses danger red-dominant color")
local sameLine = assert(findOffSpecLine(linkOf(990009)), "same-as-equipped shows off-spec line")
assert(sameLine[2]:find(L["same as equipped"], 1, true) and sameLine[2]:find("Chest", 1, true),
	"same text: " .. tostring(sameLine[2]))
assert(findOffSpecLine(linkOf(990008)) == nil, "unusable item: no off-spec line")
assert(findOffSpecLine(linkOf(990001)) == nil, "equipped item: no off-spec line")

-- 6. Future-level upgrade (990005, req 38 at level 30) shows "at level 38"; future-level downgrade (990012) does not.
local futureLine = assert(findOffSpecLine(linkOf(990005)), "future-level off-spec upgrade line added")
assert(futureLine[2]:find(L["at level"] .. " 38", 1, true), "future level text: " .. tostring(futureLine[2]))
local futureDownLine = assert(findOffSpecLine(linkOf(990012)), "future-level off-spec downgrade line added")
assert(futureDownLine[2]:find(L["downgrade"], 1, true) and not futureDownLine[2]:find(L["at level"], 1, true),
	"future downgrade omits 'at level': " .. tostring(futureDownLine[2]))

-- 6b. Worn main-spec piece scoring 0 in off-spec (off.old == 0 and not off.empty):
--     Hovering a positive off-spec item (990006) shows "big upgrade" rather than returning nil;
--     hovering another 0-score item (990011) shows "same as equipped".
worn[2] = linkOf(990010)
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 2, true)
local zeroOff = assert(Gear.CompareOffSpec(linkOf(990006)), "CompareOffSpec result for 990006 against 0-score worn")
assert(not zeroOff.empty and zeroOff.old == 0 and zeroOff.delta > 0, "precondition: worn scores 0 for Prot and candidate > 0")
local zeroOldLine = assert(findOffSpecLine(linkOf(990006)), "off-spec line shown when worn scores 0 and candidate upgrades")
assert(zeroOldLine[2]:find(L["big upgrade"], 1, true) and zeroOldLine[2]:find("Neck", 1, true),
	"0-old upgrade text: " .. tostring(zeroOldLine[2]))
assert(zeroOldLine[7] > zeroOldLine[6], "0-old upgrade uses success green-dominant color")
local zeroSameLine = assert(findOffSpecLine(linkOf(990011)), "off-spec line shown when both worn and candidate score 0")
assert(zeroSameLine[2]:find(L["same as equipped"], 1, true) and zeroSameLine[2]:find("Neck", 1, true),
	"0-old same text: " .. tostring(zeroSameLine[2]))
worn[2] = linkOf(990007)
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 2, true)

-- 7. Empty slot: if neck slot is empty and FLB is active on main spec saying 990006 gives no gain (nil),
--    off-spec still compares against empty slot -> "upgrade (empty slot)".
worn[2] = nil
ns.Set("gear.spec.WARRIOR", "auto")
_G.ForeverLevelingBiS_API = {
	version = 2,
	GetSpec = function() return "arms", "twohand", "WARRIOR" end,
	GetWeights = function() return { str = 1, sta = 0.5 }, { source = "flbis" } end,
	ScoreItem = function(l) return l == linkOf(990006) and 0 or 100, false end,
	GetGain = function() return nil, false end, -- main FLB says not an upgrade
	OnChanged = function() end,
}
Gear.Invalidate("flbis")
local emptyLine = assert(findOffSpecLine(linkOf(990006)), "empty slot off-spec line shown when FLB gives no gain")
assert(emptyLine[2]:find(L["upgrade (empty slot)"], 1, true), "empty slot wording: " .. tostring(emptyLine[2]))
-- Also verify FLB and talent stats do NOT alter CompareOffSpec:
local offRes = Gear.CompareOffSpec(linkOf(990002))
local protW = Gear.WeightsFor("WARRIOR", "protection", 30)
local expectedNew = Gear.ScoreWith(Gear.GetItemInfo(linkOf(990002)), protW, false)
assert(offRes and math.abs(offRes.score - expectedNew) < 1e-6, "CompareOffSpec uses WeightsFor directly, never FLB")
_G.ForeverLevelingBiS_API = nil
worn[2] = linkOf(990007)
ns.Set("gear.spec.WARRIOR", "arms")
Gear.Invalidate("flbis")

-- 8. Cache invalidation on SETTING_CHANGED and PLAYER_EQUIPMENT_CHANGED.
ns.Set("gear.offSpec.WARRIOR", "fury")
local furyLine = assert(findOffSpecLine(linkOf(990002)), "changing off-spec to fury updates tooltip lines immediately")
assert(furyLine[1] == string.format(L["Off-spec (%s)"], L["Fury"]) and furyLine[2]:find(L["downgrade"], 1, true),
	"fury line: " .. tostring(furyLine[1]) .. " / " .. tostring(furyLine[2]))
ns.Set("gear.offSpec.WARRIOR", "none")
assert(findOffSpecLine(linkOf(990002)) == nil, "changing off-spec to none hides tooltip line immediately")
ns.Set("gear.offSpec.WARRIOR", "protection")
local protLine = assert(findOffSpecLine(linkOf(990002)), "restoring off-spec to protection updates tooltip lines")
assert(protLine[2]:find(L["upgrade"], 1, true), "restored protection line: " .. tostring(protLine[2]))
worn[5] = linkOf(990002) -- equip the tank chest
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 5, true)
assert(findOffSpecLine(linkOf(990002)) == nil, "equipping item clears cache and removes off-spec line")
worn[5] = linkOf(990001)
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 5, true)

-- 9. Options dropdown gear.offSpec.WARRIOR under Questing > Rewards & gear > Gear advice.
loadPack("AzerothRoute_Options", {})
local O = assert(ns.UI.Options, "ns.UI.Options missing")
local optCtrl
for _, c in ipairs(O.AllControls()) do
	if c.key == "gear.offSpec.WARRIOR" then optCtrl = c break end
end
assert(optCtrl and optCtrl.kind == "dropdown" and optCtrl.page.name == L["Questing"]
	and optCtrl.tab == L["Rewards & gear"] and optCtrl.section == L["Gear advice"],
	"gear.offSpec.WARRIOR dropdown is in Questing > Rewards & gear > Gear advice")
local vals = {}
for _, ch in ipairs(type(optCtrl.choices) == "function" and optCtrl.choices() or optCtrl.choices) do
	vals[ch.value] = ch.label
end
assert(vals.none and vals.arms and vals.fury and vals.protection, "choices include none and all warrior specs")

-- 10. Translations: all 9 locale tags in Gear/OffSpec.lua, %s preserved.
local locales = Gear.OffSpecLocales()
local keys = {}
for k in pairs(locales.es) do keys[#keys + 1] = k end
assert(#keys >= 3, "OffSpec translates its strings")
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local realGetLocale = _G.GetLocale
	_G.GetLocale = function() return loc end
	local fresh = { L = setmetatable({}, { __index = function(_, k) return k end }), Gear = { CLASSES = Gear.CLASSES },
		RegisterDefaults = function() end, On = function() end }
	assert(loadfile(root .. "/AzerothRoute/Gear/OffSpec.lua"))("AzerothRoute", fresh)
	_G.GetLocale = realGetLocale
	for _, key in ipairs(keys) do
		local v = rawget(fresh.L, key)
		assert(type(v) == "string" and v ~= "" and v ~= key, loc .. " missing translation: " .. key)
		local want, got = select(2, key:gsub("%%[sd]", "")), select(2, v:gsub("%%[sd]", ""))
		assert(want == got, loc .. " keeps placeholders: " .. key)
	end
end

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("offspec_check: OK")
os.exit(0)
