-- Off-spec gear upgrade tooltip line (Gear/OffSpec.lua, Gear/Tooltip.lua, Gear/Options.lua; odd/tasks/zygor-more.md
-- S5, S7): a setting picks an off-spec for the player's class; item tooltips show "Off-spec (<spec>)" with the
-- upgrade gain ONLY when the item upgrades the off-spec and NOT the main spec. No bag arrows, and no Forever
-- Leveling BiS or talent stat weights applied to the off-spec.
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
	-- 990009: Tiny Prot upgrade (< 1% minUpgrade when minUpgrade is high) -> Sta +6, Str +15 vs worn 990001
	[990009] = {
		loc = "INVTYPE_CHEST", class = 4, sub = 3, req = 25, q = 3,
		stats = { ITEM_MOD_STRENGTH_SHORT = 15, ITEM_MOD_AGILITY_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 5, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 0.01, RESISTANCE0_NAME = 200 },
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

-- 4. Item that ALREADY upgrades main spec (990003) -> NO off-spec line added.
assert(Gear.IsUpgrade(linkOf(990003)) == true, "990003 upgrades main spec")
assert(findOffSpecLine(linkOf(990003)) == nil, "no off-spec line when item upgrades main spec")

-- 5. Item worse/same for off-spec (990004), unusable (990008), below minUpgrade (990009), or equipped (990001) -> NO off-spec line.
assert(findOffSpecLine(linkOf(990004)) == nil, "worse item: no off-spec line")
assert(findOffSpecLine(linkOf(990008)) == nil, "unusable item: no off-spec line")
assert(findOffSpecLine(linkOf(990009)) == nil, "below threshold item: no off-spec line")
assert(findOffSpecLine(linkOf(990001)) == nil, "equipped item: no off-spec line")

-- 6. Future-level item (990005, req 38 at level 30) -> shows "at level 38".
local futureLine = assert(findOffSpecLine(linkOf(990005)), "future-level off-spec upgrade line added")
assert(futureLine[2]:find(L["at level"] .. " 38", 1, true), "future level text: " .. tostring(futureLine[2]))

-- 7. Empty slot: if neck slot is empty and FLB is active on main spec saying 990006 gives no gain (nil),
--    main does not treat 990006 as an upgrade, while off-spec compares against empty slot -> "upgrade (empty slot)".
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
assert(findOffSpecLine(linkOf(990002)) == nil, "changing off-spec to fury updates tooltip lines immediately")
ns.Set("gear.offSpec.WARRIOR", "protection")
assert(findOffSpecLine(linkOf(990002)) ~= nil, "restoring off-spec to protection updates tooltip lines")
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
