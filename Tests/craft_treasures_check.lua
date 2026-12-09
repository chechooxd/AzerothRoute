-- The craft button and the looted treasures (QoL/Craft.lua, UI/CraftButton.lua, Rares/Looted.lua;
-- odd/tasks/zygor-rest.md S3a, S3b). S3a: on a profession guide's craft step, a button below the guide window
-- crafts what the step still asks for, as many as the materials in the bags allow, only on the player's click,
-- never in combat; with the profession window closed it opens it when the client can (else no button). S3b: the
-- treasure pins mark the treasures this character looted (or whose quest is done), dim, or hide them by a switch.
-- Run with luajit Tests/craft_treasures_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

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

-- The client's crafting: every call recorded.
local crafted, opened, did = {}, {}, {}
local combat = false
_G.InCombatLockdown = function() return combat end
_G.UnitAffectingCombat = function() return combat end
local profession = nil -- the open profession's skill line (C_TradeSkillUI.GetBaseProfessionInfo)
_G.C_TradeSkillUI = {
	CraftRecipe = function(id, count) crafted[#crafted + 1] = { id = id, count = count } end,
	OpenTradeSkill = function(line) opened[#opened + 1] = line end,
	GetBaseProfessionInfo = function() return profession and { professionID = profession } or nil end,
	GetRecipeInfo = function() return nil end,
}

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

local QoL, UI, Rares = ns.QoL, ns.UI, ns.Rares
local Craft = assert(QoL.Craft, "QoL/Craft.lua must set ns.QoL.Craft")
local CB = assert(UI.CraftButton, "UI/CraftButton.lua must set ns.UI.CraftButton")
assert(type(ns.Engine.CraftsLeft) == "function", "Engine.CraftsLeft")
assert(#crafted == 0 and #opened == 0, "nothing crafts or opens at load")

local printed = {}
ns.Print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local function said(text)
	for _, line in ipairs(printed) do if line:find(text, 1, true) then return true end end
	return false
end

-- Bags, skills.
local bags, ranks = {}, {}
ns.Compat.GetItemCount = function(id) return bags[id] or 0 end
ns.Compat.GetSkillRank = function(line) return ranks[line] end
ns.Compat.Supports = function(feature) return feature == "skill" end
ns.Compat.GetSkillLineName = function(line) return line == 171 and "Alchemy" or nil end

---------------------------------------------------------------------------
-- 1. What the step still asks for (Engine.CraftsLeft)
---------------------------------------------------------------------------

local E = ns.Engine
local counted = { t = "craft", spell = 2331, spellName = "Minor Mana Potion", item = 2455, count = 5, skillLine = 171,
	reagents = { { item = 785, count = 1 }, { item = 2447, count = 2 } } }
bags[2455] = 1
assert(E.CraftsLeft(counted) == 4, "count: 5 asked, 1 in bags: 4, got " .. tostring(E.CraftsLeft(counted)))
bags[2455] = 5
assert(E.CraftsLeft(counted) == 0, "count met: none")
bags[2455] = 9
assert(E.CraftsLeft(counted) == 0, "more than asked: none")
bags[2455] = 0

local skilled = { t = "craft", spell = 7183, spellName = "Elixir of Minor Defense", item = 5997, skillLine = 171,
	untilSkill = 90, yellow = 65, grey = 105, reagents = { { item = 765, count = 1 } } }
ranks[171] = 60
local expect = 0
for x = 60, 89 do expect = expect + (x < 65 and 1 or 1 / ((105 - x) / 40)) end
expect = math.ceil(expect - 0.001)
assert(E.CraftsLeft(skilled) == expect, "skill: expected crafts to 90 " .. expect .. ", got " .. tostring(E.CraftsLeft(skilled)))
ranks[171] = 90
assert(E.CraftsLeft(skilled) == 0, "skill reached: none")
ranks[171] = 80
local plain = { t = "craft", spell = 7183, item = 5997, skillLine = 171, untilSkill = 90 }
assert(E.CraftsLeft(plain) == 10, "no colours: one per skill point")
assert(E.CraftsLeft({ t = "craft", spell = 1 }) == 1, "a manual craft: one")
assert(E.CraftsLeft({ t = "collect", item = 1 }) == 0 and E.CraftsLeft(nil) == 0, "not a craft: none")

---------------------------------------------------------------------------
-- 2. The plan: the step's craft, limited by the materials in the bags
---------------------------------------------------------------------------

local step
QoL.CurrentStep = function()
	if not step then return nil end
	return step.view, step.raw
end
local function craftStep(goal, status)
	step = { view = { goals = { { t = "goto", status = "active" }, { t = "craft", status = status or "active" } } },
		raw = { { t = "goto" }, goal } }
end

step = nil
assert(Craft.Plan() == nil, "no step: no plan")
step = { view = { goals = { { t = "collect", status = "active" } } }, raw = { { t = "collect", item = 1 } } }
assert(Craft.Plan() == nil, "no craft goal: no plan")
craftStep(counted, "done")
assert(Craft.Plan() == nil, "a done craft: no plan")
craftStep({ t = "craft", spellName = "x" })
assert(Craft.Plan() == nil, "a craft without a spell id: no plan")

craftStep(counted)
bags = { [2455] = 1, [785] = 10, [2447] = 6 }
local p = Craft.Plan()
assert(p and p.spell == 2331 and p.needed == 4 and p.makeable == 3 and p.count == 3,
	"4 still asked, materials for 3: 3")
bags[2447] = 20
p = Craft.Plan()
assert(p.count == 4 and p.makeable == 10, "materials for more than asked: what is asked")
bags[785], bags[2447] = 0, 20
p = Craft.Plan()
assert(p.count == 0 and p.makeable == 0, "no materials: 0")
craftStep({ t = "craft", spell = 9, item = 99, count = 3 })
bags = {}
p = Craft.Plan()
assert(p.count == 3 and p.makeable == nil, "no reagents known: what is asked")

---------------------------------------------------------------------------
-- 3. Crafting: only on the click, never in combat; the window opened first
---------------------------------------------------------------------------

craftStep(counted)
bags = { [2455] = 1, [785] = 10, [2447] = 6 }
profession = nil

-- Window closed: the click opens it (the client can), crafts nothing.
local ok, why = Craft.Do()
assert(ok == false and why == "opened", "closed: opened " .. tostring(why))
assert(#opened == 1 and opened[1] == 171 and #crafted == 0, "opens Alchemy, crafts nothing")
assert(said("Opening Alchemy: click again to craft."), "says so")

-- Open (the client says so): crafts 3 on the click.
mock:Fire("TRADE_SKILL_SHOW")
profession = 171
ok, why = Craft.Do()
assert(ok == true and why == 3, "crafted 3: " .. tostring(why))
assert(#crafted == 1 and crafted[1].id == 2331 and crafted[1].count == 3, "CraftRecipe(2331, 3)")
assert(said("Crafting 3: Minor Mana Potion."), "says what it crafts")

-- Another profession open: opens this one instead.
profession = 164
ok, why = Craft.Do()
assert(ok == false and why == "opened" and #opened == 2 and #crafted == 1, "another profession: opened, nothing crafted")
profession = 171

-- In combat: nothing.
combat = true
printed = {}
ok, why = Craft.Do()
assert(ok == false and why == "combat" and #crafted == 1 and #opened == 2, "combat: nothing")
assert(said("You can't craft in combat."), "says so")
combat = false

-- No materials: nothing.
bags[785] = 0
printed = {}
ok, why = Craft.Do()
assert(ok == false and why == "materials" and #crafted == 1, "no materials: nothing")
assert(said("No materials in your bags for Minor Mana Potion."), "says so")
bags[785] = 10

-- Nothing left to make: nothing.
bags[2455] = 5
ok, why = Craft.Do()
assert(ok == false and why == "none" and #crafted == 1, "count met: nothing")
bags[2455] = 1

-- An unknown recipe (the client says it is not learned): nothing.
_G.C_TradeSkillUI.GetRecipeInfo = function() return { learned = false } end
printed = {}
ok, why = Craft.Do()
assert(ok == false and why == "unknown" and #crafted == 1, "not learned: nothing")
assert(said("You don't know Minor Mana Potion yet."), "says so")
_G.C_TradeSkillUI.GetRecipeInfo = function() return { learned = true, numAvailable = 2 } end
p = Craft.Plan()
assert(p.count == 2, "the open window's craftable count limits it too")
_G.C_TradeSkillUI.GetRecipeInfo = function() return nil end

-- Window closed again: TRADE_SKILL_CLOSE.
mock:Fire("TRADE_SKILL_CLOSE")
profession = nil
ok, why = Craft.Do()
assert(ok == false and why == "opened" and #crafted == 1, "closed again: opened, nothing crafted")

-- A client with only the classic calls: DoTradeSkill by the recipe's line in the open window.
local modern = _G.C_TradeSkillUI
_G.C_TradeSkillUI = nil
local lines = { "Elixir of Lion's Strength", "Minor Mana Potion", "Minor Healing Potion" }
local line = "Alchemy"
_G.GetNumTradeSkills = function() return #lines end
_G.GetTradeSkillInfo = function(i) return lines[i], "optimal", 3 end
_G.GetTradeSkillLine = function() return line, 60, 300 end
_G.DoTradeSkill = function(i, n) did[#did + 1] = { index = i, count = n } end
ok, why = Craft.Do()
assert(ok == false and why == "closed" and #did == 0, "classic, closed: cannot open it, nothing: " .. tostring(why))
assert(Craft.Plan().canOpen == false, "classic cannot open it")
mock:Fire("TRADE_SKILL_SHOW")
ok, why = Craft.Do()
assert(ok == true and why == 3 and #did == 1 and did[1].index == 2 and did[1].count == 3, "DoTradeSkill(2, 3)")
line = "Blacksmithing"
ok, why = Craft.Do()
assert(ok == false and why == "closed" and #did == 1, "classic, another profession open: nothing")
line = "Alchemy"
lines = { "Elixir of Lion's Strength" }
printed = {}
ok, why = Craft.Do()
assert(ok == false and why == "recipe" and #did == 1, "recipe not listed: nothing")
assert(said("Minor Mana Potion isn't in the open profession window."), "says so")
lines = { "Elixir of Lion's Strength", "Minor Mana Potion", "Minor Healing Potion" }
mock:Fire("TRADE_SKILL_CLOSE")
-- No crafting call at all: nothing, no error.
_G.DoTradeSkill = nil
mock:Fire("TRADE_SKILL_SHOW")
ok, why = Craft.Do()
assert(ok == false and why == "api", "no crafting call: api")
mock:Fire("TRADE_SKILL_CLOSE")
_G.C_TradeSkillUI = modern
_G.GetNumTradeSkills, _G.GetTradeSkillInfo, _G.GetTradeSkillLine = nil, nil, nil

---------------------------------------------------------------------------
-- 4. The button below the guide window
---------------------------------------------------------------------------

local GF = UI.GuideFrame
GF.frame = GF.frame or CreateFrame("Frame", nil, UIParent)
GF.frame:Show()
local function settle()
	ns.Fire("STEP_CHANGED")
	mock:RunTimers(3)
end

assert(ns.Get("qol.craftButton") == true, "the button is on by default")
craftStep(counted)
bags = { [2455] = 1, [785] = 10, [2447] = 6 }
settle()
local s = CB.State()
assert(s and s.shown and s.enabled and s.text == "Open Alchemy to craft", "closed: Open Alchemy, got " .. tostring(s and s.text))
assert(#crafted == 1 and #opened == 3, "showing the button crafts and opens nothing")
mock:Fire("TRADE_SKILL_SHOW")
profession = 171
mock:RunTimers(3)
s = CB.State()
assert(s.shown and s.enabled and s.text == "Craft 3: Minor Mana Potion", "open: Craft 3, got " .. tostring(s.text))
assert(#crafted == 1, "still nothing crafted before the click")
local button = CB.Frame()
button:GetScript("OnClick")(button, "LeftButton")
assert(#crafted == 2 and crafted[2].count == 3, "the click crafts 3")

bags[785] = 0
settle()
s = CB.State()
assert(s.shown and not s.enabled and s.text == "No materials for Minor Mana Potion", "no materials: disabled")
button:GetScript("OnClick")(button, "LeftButton")
assert(#crafted == 2, "a disabled click crafts nothing")
bags[785] = 10

combat = true
mock:Fire("PLAYER_REGEN_DISABLED")
s = CB.State()
assert(s.shown and not s.enabled, "disabled in combat")
button:GetScript("OnClick")(button, "LeftButton")
assert(#crafted == 2, "no craft in combat")
combat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(CB.State().enabled, "enabled after combat")

ns.Set("qol.craftButton", false)
mock:RunTimers(3)
assert(not CB.State().shown, "setting off: hidden")
ns.Set("qol.craftButton", true)
mock:RunTimers(3)
assert(CB.State().shown, "setting on: shown")

step = { view = { goals = { { t = "collect", status = "active" } } }, raw = { { t = "collect", item = 1 } } }
settle()
assert(not CB.State().shown, "no craft step: hidden")
craftStep(counted)
settle()
GF.frame:Hide()
CB.Refresh()
assert(not CB.State().shown, "guide window hidden: hidden")
GF.frame:Show()
CB.Refresh()

-- Closed and the client cannot open it: no button.
mock:Fire("TRADE_SKILL_CLOSE")
profession = nil
_G.C_TradeSkillUI.OpenTradeSkill = nil
CB.Refresh()
assert(not CB.State().shown, "closed and cannot open: hidden")
assert(#crafted == 2, "nothing crafted without a click")

---------------------------------------------------------------------------
-- 5. Looted treasures on the map
---------------------------------------------------------------------------

assert(type(Rares.TreasureLooted) == "function", "Rares/Looted.lua must set Rares.TreasureLooted")
assert(ns.Get("rares.markLooted") == true and ns.Get("rares.hideLooted") == false, "mark on, hide off by default")

local chest = { kind = "treasure", id = 2843, name = "Battered Chest", spawns = { { map = 1413, x = 50, y = 50 } }, loot = {} }
local box = { kind = "treasure", id = 3714, name = "Small Box", spawns = { { map = 1413, x = 20, y = 20 } }, loot = {} }
local questChest = { kind = "treasure", id = 9999, name = "Quest Chest", quest = 777, spawns = { { map = 1413, x = 70, y = 70 } }, loot = {} }
assert(Rares.TreasureLooted(chest) == nil, "not looted yet")

-- Looting: the loot window's source is a game object.
local sources = { [1] = "GameObject-0-4170-0-12-2843-0000ABCD", [2] = "Creature-0-4170-0-12-3100-0000ABCE" }
_G.GetNumLootItems = function() return 2 end
_G.GetLootSourceInfo = function(slot) return sources[slot], 1 end
mock:Fire("LOOT_OPENED")
local t = Rares.TreasureLooted(chest)
assert(type(t) == "number" and t > 0, "the chest looted: when")
assert(Rares.TreasureLooted(3100) == nil, "a creature's loot is no treasure")
assert(Rares.TreasureLooted(box) == nil, "another treasure not looted")
assert(Rares.TreasureLooted(2843) == t, "by id too")

-- A quest-flagged treasure: its quest done.
local doneQuests = { [777] = true }
ns.Compat.IsQuestCompleted = function(q) return doneQuests[q] == true end
assert(Rares.TreasureLooted(questChest), "its quest done: collected")
doneQuests[777] = nil
assert(not Rares.TreasureLooted(questChest), "its quest not done: not collected")

-- No loot-source call: nothing recorded, no error.
_G.GetLootSourceInfo = nil
sources[1] = "GameObject-0-4170-0-12-3714-0000ABCD"
mock:Fire("LOOT_OPENED")
assert(Rares.TreasureLooted(box) == nil, "no source call: nothing")
_G.GetLootSourceInfo = function(slot) return sources[slot], 1 end

-- The pins: looted dimmed with a line saying so; hidden by the switch; rares untouched.
local function pinsOf(o)
	local byId = {}
	for _, pin in ipairs(Rares.BuildPins(o)) do byId[pin.id] = pin end
	return byId
end
local o = { kind = "treasure", list = { chest, box }, level = 20, now = t + 60, looted = Rares.TreasureLooted,
	markLooted = true, hideLooted = false }
local pins = pinsOf(o)
assert(pins[2843] and pins[2843].state == "dim" and pins[2843].looted, "looted: dim")
assert(pins[3714] and pins[3714].state == nil and not pins[3714].looted, "not looted: as before")
assert(pins[2843].priority < pins[3714].priority, "looted below the others")
local tipLines = {}
local tip = { SetText = function(_, x) tipLines[#tipLines + 1] = x end, AddLine = function(_, x) tipLines[#tipLines + 1] = x end }
pins[2843].tooltip(tip)
local looted = false
for _, x in ipairs(tipLines) do if tostring(x):find("Looted", 1, true) then looted = true end end
assert(looted, "the tooltip says it was looted")
o.hideLooted = true
pins = pinsOf(o)
assert(pins[2843] == nil and pins[3714], "hidden by the switch")
o.hideLooted, o.markLooted = false, false
pins = pinsOf(o)
assert(pins[2843] and pins[2843].state == nil, "marking off: as before")
local rare = { kind = "rare", id = 2843, name = "Rare", level = 20, spawns = { { map = 1413, x = 10, y = 10 } }, loot = {} }
pins = pinsOf({ kind = "rare", list = { rare }, level = 20, looted = Rares.TreasureLooted, markLooted = true })
assert(pins[2843] and pins[2843].state == nil, "a rare with the same id is not a looted treasure")

-- The layer end to end: a loaded Codex, the minimap layer on.
local records = { [2843] = { name = "Battered Chest", treasure = true, spawns = chest.spawns },
	[3714] = { name = "Small Box", treasure = true, spawns = box.spawns } }
ns.Codex = {
	IsLoaded = function() return true end,
	Load = function() return true end,
	Each = function(kind, fn) if kind == "treasure" then fn(2843) fn(3714) end end,
	Object = function(id) return records[id] end,
	Loot = function() return {} end,
	Name = function(_, id) return records[id] and records[id].name end,
	Npc = function() return nil end,
}
local layers = {}
ns.Pins.SetLayer = function(name, list) layers[name] = list end
ns.Pins.ClearLayer = function(name) layers[name] = false end
ns.Set("rares.minimapTreasures", true)
ns.Fire("CODEX_LOADED")
mock:RunTimers(6)
local function layerPin(id)
	for _, pin in ipairs(layers["rares.treasure"] or {}) do if pin.id == id then return pin end end
end
assert(layerPin(2843) and layerPin(2843).state == "dim", "the layer dims the looted chest")
assert(layerPin(3714) and layerPin(3714).state == nil, "the layer keeps the other")
sources[1] = "GameObject-0-4170-0-12-3714-0000ABCD"
mock:Fire("LOOT_OPENED")
mock:RunTimers(6)
assert(layerPin(3714) and layerPin(3714).state == "dim", "a new loot redraws the layer")
ns.Set("rares.hideLooted", true)
mock:RunTimers(6)
assert(not layerPin(2843) and not layerPin(3714), "the switch hides them on the layer")
-- An object the Codex knows is no treasure (a herb): not recorded.
records[1617] = { name = "Silverleaf", treasure = false, spawns = {} }
sources[1] = "GameObject-0-4170-0-12-1617-0000ABCD"
mock:Fire("LOOT_OPENED")
assert(Rares.TreasureLooted(1617) == nil, "a herb is not a treasure")

-- Translations: English keys.
assert(ns.L["Craft %d: %s"] == "Craft %d: %s" and ns.L["Mark looted treasures"] == "Mark looted treasures")

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("craft_treasures_check: OK")
