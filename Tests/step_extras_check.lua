-- The step's NPC model and the step macro (QoL/StepExtras.lua, UI/StepModel.lua; odd/tasks/zygor-rest.md S1b,
-- S1c, S7): beside the guide window, a 3D model of the creature the current step sends you to (talk, turn in,
-- kill...), with a setting (on by default), shown while the pointer is on the step (or always, when asked), with a
-- close button for the step, hidden on a step with no NPC and, unless asked, in combat. The step macro: one
-- per-character macro that presses the step key, made only on the player's click, never in combat, never past the
-- character macro limit, and put on the cursor; made once, then kept current with EditMacro.
-- Run with luajit Tests/step_extras_check.lua [generated addon directory].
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

-- The client's macros: account ones at 1..MAX_ACCOUNT_MACROS, the character's after them.
_G.MAX_ACCOUNT_MACROS, _G.MAX_CHARACTER_MACROS = 120, 18
local macros, created, edited, picked = {}, {}, {}, {}
local accountCount, charCount = 3, 0
local function resetMacros()
	macros, created, edited, picked = {}, {}, {}, {}
	accountCount, charCount = 3, 0
end
_G.GetNumMacros = function() return accountCount, charCount end
_G.GetMacroIndexByName = function(name)
	for i, m in pairs(macros) do if m.name == name then return i end end
	return 0
end
_G.GetMacroBody = function(i) return macros[i] and macros[i].body or nil end
_G.CreateMacro = function(name, icon, body, perCharacter)
	created[#created + 1] = { name = name, icon = icon, body = body, perCharacter = perCharacter }
	local i
	if perCharacter then
		charCount = charCount + 1
		i = MAX_ACCOUNT_MACROS + charCount
	else
		accountCount = accountCount + 1
		i = accountCount
	end
	macros[i] = { name = name, icon = icon, body = body }
	return i
end
_G.EditMacro = function(i, name, icon, body)
	edited[#edited + 1] = { index = i, name = name, icon = icon, body = body }
	if macros[i] then macros[i] = { name = name or macros[i].name, icon = icon or macros[i].icon, body = body or macros[i].body } end
	return i
end
_G.PickupMacro = function(i) picked[#picked + 1] = i end
local combat = false
_G.InCombatLockdown = function() return combat end
_G.UnitAffectingCombat = function() return combat end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

local QoL = ns.QoL
local SX = assert(QoL.StepExtras, "QoL/StepExtras.lua must set ns.QoL.StepExtras")
local SM = assert(ns.UI.StepModel, "UI/StepModel.lua must set ns.UI.StepModel")
assert(#created == 0 and #edited == 0 and #picked == 0, "nothing touches the macros on its own at load")

local printed = {}
ns.Print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local function said(text)
	for _, line in ipairs(printed) do if line:find(text, 1, true) then return true end end
	return false
end

---------------------------------------------------------------------------
-- 1. The step's NPC
---------------------------------------------------------------------------

local step
QoL.CurrentStep = function()
	if not step then return nil end
	return step.view, step.raw
end

step = { view = { goals = { { t = "goto", status = "active" }, { t = "talk", status = "active", npc = 3143 } } } }
assert(SX.StepNpc() == 3143, "a talk goal's NPC")
step = { view = { goals = { { t = "turnin", status = "active" } } }, raw = { { t = "turnin", npc = 3144 } } }
assert(SX.StepNpc() == 3144, "a turn-in goal's NPC from the raw goal")
step = { view = { goals = { { t = "kill", status = "active" } } }, raw = { { t = "kill", npc = 3098 } } }
assert(SX.StepNpc() == 3098, "a kill goal's target")
step = { view = { goals = { { t = "accept", status = "complete", npc = 1 }, { t = "kill", status = "active", npc = 2 } } } }
assert(SX.StepNpc() == 2, "a done goal's NPC is passed over")
step = { view = { goals = { { t = "goto", status = "active" }, { t = "collect", status = "active", item = 5 } } } }
assert(SX.StepNpc() == nil, "no NPC on a goto/collect step")
step = { view = { goals = { { t = "talk", status = "active", npc = "x" } } } }
assert(SX.StepNpc() == nil, "an id that is not a number is no NPC")
step = nil
assert(SX.StepNpc() == nil, "no step, no NPC")

---------------------------------------------------------------------------
-- 2. The model beside the guide window
---------------------------------------------------------------------------

local GF = ns.UI.GuideFrame
GF.frame = GF.frame or CreateFrame("Frame", nil, UIParent)
GF.frame:Show()
local cached = true
ns.Compat.CreatureCached = function() return cached end

local function settle()
	ns.Fire("STEP_CHANGED")
	mock:RunTimers(3)
end
local function modelShown()
	local f = SM.Frame()
	return f ~= nil and f:IsShown() and SM.Shown() or nil
end

assert(ns.Get("qol.stepModel") == true, "the model is on by default")
assert(ns.Get("qol.stepModelCombat") == false, "the model hides in combat by default")
assert(ns.Get("qol.stepModelAlways") == false, "by default only while the pointer is on the step (odd/tasks/zygor-rest.md S7)")

-- On hover (S7): the pointer on the guide window's step (its card) shows the model; it hides a moment after the
-- pointer leaves both the step and the model, so the player can reach the model to turn it.
local card = assert(GF.parts and GF.parts.card, "the guide window's step card")
card.IsVisible = function() return true end -- the window shows the step (no guide is loaded here to draw it)
local onStep, onModel = false, false
card.IsMouseOver = function() return onStep end
local function enter(f) local fn = f:GetScript("OnEnter"); if fn then fn(f) end end
local function leave(f) local fn = f:GetScript("OnLeave"); if fn then fn(f) end end
local function hidden() return modelShown() == nil and not (SM.Frame() and SM.Frame():IsShown()) end

step = { view = { goals = { { t = "talk", status = "active", npc = 3143 } } } }
settle()
assert(hidden(), "hidden by default on a step with an NPC")
enter(GF.frame)
assert(hidden(), "the pointer on the window but not on the step: still hidden")
onStep = true
enter(GF.frame)
assert(modelShown() == 3143, "the pointer on the step shows its NPC: " .. tostring(SM.Shown()))
assert(SM.Frame():GetParent() == UIParent or SM.Frame():GetParent() == GF.frame, "a frame of its own by the window")
local box = SM.Frame()
box.IsMouseOver = function() return onModel end
onStep = false
leave(GF.frame)
assert(modelShown() == 3143, "not at once: a moment to reach the model")
mock:RunTimers(3)
assert(hidden(), "hidden shortly after the pointer leaves the step")

-- Onto the model: kept; off it too: hidden.
onStep = true
enter(GF.parts.person)
assert(modelShown() == 3143, "the step's header counts as the step")
onStep, onModel = false, true
leave(GF.parts.person)
enter(box)
mock:RunTimers(3)
assert(modelShown() == 3143, "the pointer on the model keeps it")
onModel = false
leave(box)
mock:RunTimers(3)
assert(hidden(), "off the step and the model: hidden")

-- Hovering across a step change: the next step's NPC.
onStep = true
enter(GF.frame)
step = { view = { goals = { { t = "kill", status = "active", npc = 3098 } } } }
settle()
assert(modelShown() == 3098, "the next step's NPC while hovering")

-- The close button: hidden for this step, even on hover; the next step brings it back.
local close = assert(box.Close, "a close button on the model")
close:Click()
assert(hidden(), "closed: hidden")
enter(GF.frame)
ns.Fire("STEP_UPDATED")
mock:RunTimers(3)
assert(hidden(), "closed: stays hidden on this step, hover or progress")
step = { view = { goals = { { t = "talk", status = "active", npc = 3143 } } } }
settle()
enter(GF.frame)
assert(modelShown() == 3143, "the next step resets the close")

-- Off: hover shows nothing.
ns.Set("qol.stepModel", false)
mock:RunTimers(3)
enter(GF.frame)
assert(hidden(), "off: hover shows nothing")
ns.Set("qol.stepModel", true)
mock:RunTimers(3)

-- Combat on hover: the same rule.
combat = true
mock:Fire("PLAYER_REGEN_DISABLED")
enter(GF.frame)
assert(hidden(), "hover in combat: hidden by default")
ns.Set("qol.stepModelCombat", true)
mock:RunTimers(3)
assert(modelShown() == 3143, "hover in combat: shown when asked")
ns.Set("qol.stepModelCombat", false)
combat = false
mock:Fire("PLAYER_REGEN_ENABLED")
onStep = false
leave(GF.frame)
mock:RunTimers(3)
assert(hidden(), "left after combat: hidden")

-- Always shown (qol.stepModelAlways): no hover needed; the close button still hides it until the next step.
ns.Set("qol.stepModelAlways", true)
mock:RunTimers(3)
assert(modelShown() == 3143, "always: shown without hover")
box.Close:Click()
assert(hidden(), "always: the close button hides it")
ns.Fire("STEP_UPDATED")
mock:RunTimers(3)
assert(hidden(), "always: closed for this step")
step = { view = { goals = { { t = "kill", status = "active", npc = 3098 } } } }
settle()
assert(modelShown() == 3098, "always: back on the next step")

-- The rest of these checks with it always shown (the rules before S7).
step = { view = { goals = { { t = "talk", status = "active", npc = 3143 } } } }
settle()
assert(modelShown() == 3143, "the step's NPC beside the guide window: " .. tostring(SM.Shown()))
assert(SM.Frame():GetParent() == UIParent or SM.Frame():GetParent() == GF.frame, "a frame of its own by the window")

step = { view = { goals = { { t = "kill", status = "active", npc = 3098 } } } }
settle()
assert(modelShown() == 3098, "the next step's NPC")

step = { view = { goals = { { t = "goto", status = "active" } } } }
settle()
assert(modelShown() == nil and not SM.Frame():IsShown(), "hidden on a step with no NPC")
step = nil
settle()
assert(not SM.Frame():IsShown(), "hidden with no step")

-- The setting.
step = { view = { goals = { { t = "talk", status = "active", npc = 3143 } } } }
ns.Set("qol.stepModel", false)
mock:RunTimers(3)
assert(not SM.Frame():IsShown(), "off: hidden")
settle()
assert(not SM.Frame():IsShown(), "off: a new step does not bring it back")
ns.Set("qol.stepModel", true)
mock:RunTimers(3)
assert(modelShown() == 3143, "on again: back")

-- The guide window hidden: so is the model.
GF.frame:Hide()
settle()
assert(not SM.Frame():IsShown(), "hidden with the guide window")
GF.frame:Show()
settle()
assert(modelShown() == 3143, "back with the guide window")

-- Combat.
combat = true
mock:Fire("PLAYER_REGEN_DISABLED")
mock:RunTimers(3)
assert(not SM.Frame():IsShown(), "hidden in combat by default")
settle()
assert(not SM.Frame():IsShown(), "a step change in combat keeps it hidden")
ns.Set("qol.stepModelCombat", true)
mock:RunTimers(3)
assert(modelShown() == 3143, "shown in combat when asked")
ns.Set("qol.stepModelCombat", false)
mock:RunTimers(3)
assert(not SM.Frame():IsShown())
combat = false
mock:Fire("PLAYER_REGEN_ENABLED")
mock:RunTimers(3)
assert(modelShown() == 3143, "back after combat")

-- A creature the client has not cached yet: drawn once it has it.
cached = false
step = { view = { goals = { { t = "talk", status = "active", npc = 4000 } } } }
settle()
assert(not SM.Frame():IsShown(), "waits for an uncached creature")
cached = true
mock:RunTimers(3)
assert(modelShown() == 4000, "drawn once cached: " .. tostring(SM.Shown()))

---------------------------------------------------------------------------
-- 3. The step macro
---------------------------------------------------------------------------

local MK = assert(QoL.StepMacro, "QoL/StepExtras.lua must set ns.QoL.StepMacro")

-- Its body presses the addon's own step key, a named secure button.
local body = MK.Body()
assert(body:find("/click AzerothRouteStepButton", 1, true), "the macro clicks the step key: " .. body)
for name in body:gmatch("/click (%S+)") do
	assert(name:match("^AzerothRoute"), "only the addon's own buttons: " .. name)
end
assert(#body <= 255, "fits a macro")
assert(#MK.NAME <= 16, "a macro name fits")

-- In combat: nothing made, a clear message.
resetMacros()
printed = {}
combat = true
local ok, why = MK.Make()
assert(ok == false and why == "combat", "never in combat: " .. tostring(why))
assert(#created == 0 and #edited == 0 and #picked == 0, "in combat nothing is made or picked up")
assert(said("You can't make the step macro in combat."), "says why")
combat = false

-- The character's macros full: nothing made, a clear message.
resetMacros()
charCount = 18
printed = {}
ok, why = MK.Make()
assert(ok == false and why == "full", "full: " .. tostring(why))
assert(#created == 0 and #edited == 0 and #picked == 0, "full: nothing made")
assert(said("Your character macros are full (18 of 18). Delete one to make room for the step macro."), "says it is full")

-- Made: one per-character macro, on the cursor.
resetMacros()
printed = {}
ok = MK.Make()
assert(ok == true, "made")
assert(#created == 1 and created[1].perCharacter == true and created[1].name == MK.NAME and created[1].body == body,
	"one per-character macro with the step key's body")
assert(#picked == 1 and picked[1] == MAX_ACCOUNT_MACROS + 1, "picked up onto the cursor")
assert(said("Step macro on your cursor: drop it on an action bar."), "says where it is")

-- Again: the same one, edited, not a second one (even with the character's macros full now).
charCount = 18
macros[MAX_ACCOUNT_MACROS + 1].body = "/say old"
ok = MK.Make()
assert(ok == true and #created == 1, "made once")
assert(#edited == 1 and edited[1].index == MAX_ACCOUNT_MACROS + 1 and edited[1].body == body, "kept current with EditMacro")
assert(#picked == 2 and picked[2] == MAX_ACCOUNT_MACROS + 1, "on the cursor again")

-- Kept current at login: a stale body is rewritten, never in combat, never made when missing.
macros[MAX_ACCOUNT_MACROS + 1].body = "/say old"
combat = true
assert(MK.Sync() == false and #edited == 1, "no edit in combat")
combat = false
assert(MK.Sync() == true and #edited == 2 and macros[MAX_ACCOUNT_MACROS + 1].body == body, "a stale body rewritten")
assert(MK.Sync() == false and #edited == 2, "a current body left alone")
resetMacros()
assert(MK.Sync() == false and #created == 0 and #edited == 0, "no macro: none made")

-- A client without macro functions: a message, no error.
resetMacros()
local saved = _G.CreateMacro
_G.CreateMacro = nil
printed = {}
ok, why = MK.Make()
assert(ok == false and why == "api" and #picked == 0, "no client macros: " .. tostring(why))
assert(said("This client can't make macros."), "says so")
_G.CreateMacro = saved

-- The guide window's menu has the entry; disabled in combat.
local item = MK.MenuItem()
assert(item and item.text == "Make step macro" and type(item.onClick) == "function" and not item.disabled, "the menu entry")
combat = true
assert(MK.MenuItem().disabled == true, "off in combat")
combat = false
local shownItems
local W = ns.Widgets
local realShow, realShown = W.ShowMenu, W.MenuShown
W.ShowMenu = function(_, items) shownItems = items end
W.MenuShown = function() return false end
GF.OpenMenu(CreateFrame("Button", nil, UIParent))
W.ShowMenu, W.MenuShown = realShow, realShown
local found
for _, it in ipairs(shownItems or {}) do if it.text == "Make step macro" then found = it end end
assert(found, "the guide window's menu lists Make step macro")
resetMacros()
found.onClick()
assert(#created == 1 and #picked == 1, "the menu entry makes it on the click")

-- Translations.
assert(ns.L["Make step macro"] == "Make step macro")
-- The words S7 added, in each of the 8 languages (QoL/StepExtras.lua's LOCALES), loaded as each client would.
local S7_WORDS = {
	"Always show it",
	"Keeps the step's NPC model beside the guide window, not only while your pointer is on the step. Its close button still hides it until the next step.",
	"While your pointer is on the step in the guide window, a 3D model of the NPC or mob it sends you to shows beside the window. Hidden on steps with none. Drag it to turn it; its close button hides it until the next step.",
	"Hide until the next step",
}
local realLocale = _G.GetLocale
for _, locale in ipairs({ "esES", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	_G.GetLocale = function() return locale end
	local words = {}
	local fake = { L = words, QoL = {}, RegisterDefaults = function() end, OnLogin = function() end }
	assert(loadfile(root .. "/AzerothRoute/QoL/StepExtras.lua"))("AzerothRoute", fake)
	for _, key in ipairs(S7_WORDS) do
		assert(type(words[key]) == "string" and words[key] ~= "" and words[key] ~= key, locale .. " lacks: " .. key)
	end
end
_G.GetLocale = realLocale

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("step_extras_check: OK")
