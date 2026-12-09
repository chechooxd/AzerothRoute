-- The class trainer (QoL/Trainer.lua, UI/TrainerPanel.lua; odd/tasks/zygor-rest.md S1a): at a class trainer of
-- the character's class, a panel lists what the trainer can teach now, with each cost and the total; it learns
-- only on a click ("Learn all" or one spell), skipping what the money does not cover and saying so. Away from
-- it, "new spells, a trainer is near" comes once per level per trainer town, never in combat.
-- Run with luajit Tests/trainer_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.level = 18

-- The client's spell table: every listed spell exists, none is known.
C_Spell.DoesSpellExist = function() return true end
C_Spell.GetSpellName = function(id) return "Spell " .. id end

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
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
local L = ns.L
local T = assert(ns.QoL.Trainer, "QoL/Trainer.lua must set ns.QoL.Trainer")
local TP = assert(ns.UI.TrainerPanel, "UI/TrainerPanel.lua must set ns.UI.TrainerPanel")

local printed = {}
ns.Print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local function saidAny(text)
	for _, line in ipairs(printed) do if line:find(text, 1, true) then return true end end
	return false
end

---------------------------------------------------------------------------
-- 1. The panel at a class trainer
---------------------------------------------------------------------------

-- The trainer's list as the client gives it: name, rank, kind, expanded.
local services = {
	{ "Holy", "", "header" },
	{ "Seal of Light", "Rank 2", "available", 300 },
	{ "Blessing of Might", "Rank 1", "available", 1000 },
	{ "Devotion Aura", "Rank 1", "used", 0 },
	{ "Hammer of Justice", "Rank 3", "unavailable", 5000 },
	{ "Retribution Aura", "Rank 2", "available", 2000 },
}
local money, bought, npcGuid = 1500, {}, nil
_G.GetMoney = function() return money end
_G.GetNumTrainerServices = function() return #services end
_G.GetTrainerServiceInfo = function(i)
	local s = services[i]
	if not s then return nil end
	return s[1], s[2], s[3], true
end
_G.GetTrainerServiceCost = function(i) return services[i] and services[i][4] or 0, 0, 0 end
_G.GetTrainerServiceIcon = function(i) return 1000 + i end
_G.GetTrainerServiceTypeFilter = function() return true end
_G.BuyTrainerService = function(i) bought[#bought + 1] = i end
_G.UnitGUID = function(unit)
	if unit == "npc" then return npcGuid end
	return "Player-1-0000001"
end
local combat = false
_G.InCombatLockdown = function() return combat end
local function openAt(npc)
	npcGuid = npc and ("Creature-0-1-0-1-" .. npc .. "-0000000001") or nil
	mock:Fire("TRAINER_SHOW")
	mock:RunTimers(1)
end

-- What the trainer can teach now: the "available" ones, with their cost, and the total.
local list, total, have = T.Services()
assert(#list == 3, "three spells to learn now: " .. #list)
assert(list[1].name == "Seal of Light" and list[1].rank == "Rank 2" and list[1].cost == 300 and list[1].index == 2,
	"each with its name, rank, cost and place in the list")
assert(list[3].name == "Retribution Aura" and list[3].index == 6)
assert(total == 3300 and have == 1500, "the total and the money: " .. tostring(total) .. " " .. tostring(have))

-- Another class's trainer: no panel.
openAt(198) -- a mage trainer
assert(not (TP.Frame() and TP.Frame():IsShown()), "no panel at another class's trainer")
mock:Fire("TRAINER_CLOSED")

-- The paladin trainer: the panel lists the three, their total and the money, and nothing is bought by opening it.
openAt(260093)
local F = assert(TP.Frame(), "the panel at a class trainer of the character's class")
assert(F:IsShown(), "the panel shows")
assert(#bought == 0, "opening the trainer buys nothing")
local rows = TP.Rows()
assert(TP.Count() == 3, "three rows: " .. tostring(TP.Count()))
assert(rows[1].Name:GetText():find("Seal of Light", 1, true) and rows[1].Name:GetText():find("Rank 2", 1, true), "a row names the spell and rank")
assert(rows[1].Cost:GetText():find(ns.MoneyText(300), 1, true), "a row shows its cost")
assert(F.Totals:GetText():find(ns.MoneyText(3300), 1, true) and F.Totals:GetText():find(ns.MoneyText(1500), 1, true),
	"the totals: what all cost and the money: " .. F.Totals:GetText())
assert(rows[3].Cost:GetText():find(L["Can't afford"], 1, true), "what the money does not cover is marked: " .. rows[3].Cost:GetText())
assert(not rows[1].Cost:GetText():find(L["Can't afford"], 1, true))

-- A row's Learn: that one spell only.
rows[1].Learn:Click()
assert(#bought == 1 and bought[1] == 2, "a row's Learn buys its spell: " .. table.concat(bought, ","))
-- A row the money does not cover: nothing bought, and it says so.
bought, printed = {}, {}
rows[3].Learn:Click()
assert(#bought == 0, "an unaffordable spell is not bought")
assert(F.Status:GetText():find("Retribution Aura", 1, true) and saidAny("Retribution Aura"), "and the panel and chat say so")

-- Learn all: what the money covers in the list's order, from the bottom of the list up (the places stay put),
-- skipping what it does not cover and saying so.
bought, printed = {}, {}
F.LearnAll:Click()
assert(table.concat(bought, ",") == "3,2", "Learn all buys what fits, bottom up: " .. table.concat(bought, ","))
assert(saidAny("Retribution Aura") and F.Status:GetText():find("Retribution Aura", 1, true), "the skipped one is named")
-- A cheaper spell after an unaffordable one is still learned.
services[6][4], services[3][4] = 200, 1400
money, bought = 1600, {}
F.LearnAll:Click()
assert(table.concat(bought, ",") == "6,2", "an unaffordable spell does not stop a cheaper one: " .. table.concat(bought, ","))
services[6][4], services[3][4], money = 2000, 1000, 1500

-- In combat: nothing.
combat, bought, printed = true, {}, {}
F.LearnAll:Click()
rows[1].Learn:Click()
assert(#bought == 0, "nothing is trained in combat")
assert(saidAny(L["You cannot train in combat."]), "and it says so")
combat = false

-- The list changes (a spell learned): the panel follows it.
services[2][3] = "used"
mock:Fire("TRAINER_UPDATE")
mock:RunTimers(1)
assert(TP.Count() == 2, "the learned spell leaves the panel: " .. TP.Count())
services[2][3] = "available"

-- The trainer's filter hides the learnable spells: the panel says how to see them.
_G.GetTrainerServiceTypeFilter = function(kind) return kind ~= "available" end
mock:Fire("TRAINER_UPDATE")
mock:RunTimers(1)
assert(F.Status:GetText() == L["The trainer's list hides the spells you can learn: tick \"Available\" in its filter."], "the filter hint: " .. tostring(F.Status:GetText()))
_G.GetTrainerServiceTypeFilter = function() return true end

-- Closing the trainer closes the panel; nothing can be bought with it closed.
mock:Fire("TRAINER_CLOSED")
assert(not F:IsShown(), "the panel goes with the trainer")
bought = {}
assert(T.LearnAll() == nil and T.Learn(2) == false and #bought == 0, "no training with the trainer closed")

-- The panel off: nothing at the trainer.
ns.Set("qol.trainerPanel", false)
openAt(260093)
assert(not F:IsShown(), "qol.trainerPanel off: no panel")
mock:Fire("TRAINER_CLOSED")
ns.Set("qol.trainerPanel", true)

-- A client without the trainer API: an empty list, no error.
local realNum, realBuy = _G.GetNumTrainerServices, _G.BuyTrainerService
_G.GetNumTrainerServices, _G.BuyTrainerService = nil, nil
assert(#(T.Services()) == 0, "no trainer API: nothing listed")
openAt(260093)
assert(T.Learn(2) == false, "no trainer API: nothing bought")
mock:Fire("TRAINER_CLOSED")
_G.GetNumTrainerServices, _G.BuyTrainerService = realNum, realBuy
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

---------------------------------------------------------------------------
-- 2. New spells, a trainer is near
---------------------------------------------------------------------------

local C = ns.Compat
local garen -- the Horde paladin trainer in Undercity
for _, t in ipairs(ns.Engine.ClassTrainerPlaces()) do
	if t.npc == 260093 then garen = t end
end
assert(garen, "the registered class trainers")
local gc, gx, gy = C.MapToWorld(garen.map, garen.x, garen.y, garen.f)
assert(gc, "the trainer's world position")
local pos = { gc, gx + 20, gy }
C.GetPlayerWorldPosition = function() return pos[1], pos[2], pos[3] end

local near = {}
ns.On("TRAINER_NEAR", function(n) near[#near + 1] = n end)
local cards = {}
local CT = ns.UI.ClassToast
local shows = true
CT.ShowCard = function(m)
	cards[#cards + 1] = m
	return shows
end
ns.CharState().classTrainLevel = 16 -- last trained at 16; now 18

-- Near, new spells at 18: once.
assert(T.CheckNear() == true, "a trainer near with new spells: the reminder")
assert(#near == 1, "TRAINER_NEAR once")
local n = near[1]
assert(n.level == 18 and n.trainer.npc == 260093, "for this level and this trainer")
assert(#n.spells == 4 and n.cost == 14000, "the spells new since the last training: " .. #n.spells .. " " .. tostring(n.cost))
assert(n.yards and n.yards > 19 and n.yards < 21, "how far: " .. tostring(n.yards))
local m = assert(cards[1], "a heads-up card")
assert(m.kind == "trainerNear" and #m.spells == 4, "the card lists the spells")
assert(m.giver:find("Garen Largo", 1, true), "the card names the trainer: " .. tostring(m.giver))
-- Its "Show me" points the arrow there (a trip to the trainer), and nothing is bought.
local target
local N = ns.Nav
local realSet, realTrip = N.SetTarget, N.StartTrip
N.SetTarget = function(map, x, y, name) target = { map = map, x = x, y = y, name = name } return target end
N.StartTrip = function() end
bought = {}
m.act.run()
N.SetTarget, N.StartTrip = realSet, realTrip
assert(target and target.map == garen.map and target.x == garen.x, "Show me points at the trainer")
assert(#bought == 0, "the reminder buys nothing")

-- Once per level per town.
assert(T.CheckNear() == false and #near == 1, "the same level and town: not again")

-- In combat: never; when it ends, it comes.
mock.player.level = 20
combat = true
assert(T.CheckNear() == false and #near == 1, "never in combat")
combat = false
mock:Fire("PLAYER_REGEN_ENABLED")
mock:RunTimers(2)
assert(#near == 2 and near[2].level == 20, "after combat, the new level's reminder")

-- Far from any trainer: nothing.
mock.player.level = 22
pos = { gc, gx + 500, gy }
assert(T.CheckNear() == false and #near == 2, "no trainer near: nothing")
pos = { gc + 1, gx + 20, gy }
assert(T.CheckNear() == false and #near == 2, "another continent: nothing")
pos = { gc, gx + 20, gy }

-- Nothing new since the last training: nothing.
ns.CharState().classTrainLevel = 22
assert(T.CheckNear() == false and #near == 2, "nothing new: nothing")
ns.CharState().classTrainLevel = 20

-- At the trainer's window already: nothing.
openAt(260093)
assert(T.CheckNear() == false and #near == 2, "the trainer's window open: nothing")
mock:Fire("TRAINER_CLOSED")
-- The visit counts as training at this level (the Engine's classTrainLevel): nothing new after it.
assert(tonumber(ns.CharState().classTrainLevel) == 22, "the visit is remembered")
ns.CharState().classTrainLevel = 20

-- Another class's trainer near: nothing.
local mage
for _, t in ipairs(ns.Engine.ClassTrainerPlaces()) do
	if t.npc == 198 then mage = t end -- an Alliance mage trainer in Elwynn
end
local mc, mx, my = C.MapToWorld(mage.map, mage.x, mage.y, mage.f)
local distGaren = mc == gc and math.sqrt((mx - gx) ^ 2 + (my - gy) ^ 2) or math.huge
assert(distGaren > T.NEAR + 30, "the mage trainer is away from the paladin's")
pos = { mc, mx + 5, my }
assert(T.CheckNear() == false and #near == 2, "another class's trainer: nothing")
pos = { gc, gx + 20, gy }

-- The switch off: nothing.
ns.Set("qol.trainerNear", false)
assert(T.CheckNear() == false and #near == 2, "qol.trainerNear off: nothing")
ns.Set("qol.trainerNear", true)

-- A new level in the same town: once again; the card busy or hidden, chat says it.
shows, printed = false, {}
assert(T.CheckNear() == true and #near == 3 and near[3].level == 22, "a new level: again")
assert(saidAny("Garen Largo"), "without the card, a chat line names the trainer")

-- Opening the trainer hides the reminder card.
local hidden = 0
local realHide = CT.Hide
CT.Hide = function() hidden = hidden + 1 end
CT.current = cards[#cards]
openAt(260093)
CT.Hide = realHide
CT.current = nil
assert(hidden == 1, "the trainer open: the reminder card goes")
mock:Fire("TRAINER_CLOSED")

---------------------------------------------------------------------------
-- 3. Translations: the unit's own LOCALES table, applied to ns.L at load.
---------------------------------------------------------------------------

local KEYS = {
	"New spells", "Learn", "Learn all", "Total %s  \194\183  You have %s", "Can't afford",
	"Nothing left to learn here.", "Learning %d spells for %s.", "Learning 1 spell for %s.",
	"Not enough money for: %s.", "You cannot train in combat.",
	"The trainer's list hides the spells you can learn: tick \"Available\" in its filter.",
	"%s, your class trainer, is %d yards away.", "New spells to train: %s, your class trainer, is %d yards away.",
	"Trainer reminders are off.",
}
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local realGetLocale = _G.GetLocale
	_G.GetLocale = function() return loc end
	local fresh = { L = setmetatable({}, { __index = function(_, k) return k end }) }
	assert(loadfile(root .. "/AzerothRoute/QoL/TrainerText.lua"))("AzerothRoute", fresh)
	_G.GetLocale = realGetLocale
	for _, key in ipairs(KEYS) do
		local v = rawget(fresh.L, key)
		assert(type(v) == "string" and v ~= key, loc .. " translation missing: " .. key)
		local want, got = select(2, key:gsub("%%[sd]", "")), select(2, v:gsub("%%[sd]", ""))
		assert(want == got, loc .. " keeps the placeholders: " .. key)
	end
end
-- English: the keys themselves.
local fresh = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(root .. "/AzerothRoute/QoL/TrainerText.lua"))("AzerothRoute", fresh)
assert(rawget(fresh.L, "Learn all") == nil, "English needs no table")

-- The settings window offers both switches, right after the craft button, translated.
loadPack("AzerothRoute_Options", {})
local O = assert(ns.UI.Options, "ns.UI.Options missing")
local at = {}
for i, c in ipairs(O.AllControls()) do
	if c.key and not at[c.key] then at[c.key] = { i = i, c = c } end
end
for _, key in ipairs({ "qol.trainerPanel", "qol.trainerNear" }) do
	local e = assert(at[key], "the settings offer a toggle for " .. key)
	assert(e.c.kind == "toggle" and type(e.c.help) == "string" and e.c.help ~= "" and type(e.c.search) == "string"
		and e.c.search:find("trainer", 1, true), key .. ": kind, help and search keywords")
end
assert(at["qol.craftButton"] and at["qol.trainerPanel"].i == at["qol.craftButton"].i + 1
	and at["qol.trainerNear"].i == at["qol.trainerPanel"].i + 1, "the trainer switches follow the craft button")
local es = { L = setmetatable({}, { __index = function(_, k) return k end }) }
_G.GetLocale = function() return "esMX" end
assert(loadfile(root .. "/AzerothRoute/QoL/TrainerText.lua"))("AzerothRoute", es)
_G.GetLocale = function() return "enUS" end
for _, key in ipairs({ "qol.trainerPanel", "qol.trainerNear" }) do
	local c = at[key].c
	assert(rawget(es.L, c.label) and rawget(es.L, c.help), key .. ": label and help translated (esMX)")
end

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("trainer: checked")
print("OK")
os.exit(0)
