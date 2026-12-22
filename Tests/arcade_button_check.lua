-- Exercise AzerothRoute's joystick Arcade launcher button beside the flight timer
-- (Maps/Arcade.lua), its 10-second landing lock, combat lock, and Spanish locale.
-- Run with luajit Tests/arcade_button_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "esMX"

local inCombat = false
_G.InCombatLockdown = function() return inCombat end
_G.UnitAffectingCombat = function() return inCombat end

-- Track SetPoint calls so we can verify anchoring beside AzerothRouteFlightTimer.
local origCreateFrame = _G.CreateFrame
local framePoints = setmetatable({}, { __mode = "k" })
local takesMouse = setmetatable({}, { __mode = "k" })
_G.CreateFrame = function(kind, name, parent, ...)
	local f = origCreateFrame(kind, name, parent, ...)
	local origSetPoint = f.SetPoint
	f.SetPoint = function(self, ...)
		framePoints[self] = framePoints[self] or {}
		local pts = framePoints[self]
		pts[#pts + 1] = { ... }
		if origSetPoint then return origSetPoint(self, ...) end
	end
	local origMouse = f.EnableMouse
	f.EnableMouse = function(self, on, ...) takesMouse[self] = on and true or false if origMouse then return origMouse(self, on, ...) end end
	local origClear = f.ClearAllPoints
	f.ClearAllPoints = function(self, ...)
		framePoints[self] = {}
		if origClear then return origClear(self, ...) end
	end
	return f
end

local function loadPack(name)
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
				assert(loadfile(child))(name, _G.__AR_TEST_NS)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end

local ns = {}
_G.__AR_TEST_NS = ns
loadPack("AzerothRoute")
_G.__AR_TEST_NS = nil

mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

local Maps = assert(ns.Maps, "ns.Maps missing")
local Arcade = assert(ns.Arcade, "ns.Arcade missing")
local Games = assert(ns.Games, "ns.Games missing")
local L = assert(ns.L, "ns.L missing")
local timer = assert(_G.AzerothRouteFlightTimer, "AzerothRouteFlightTimer missing")

local flightName, flightLeft = nil, nil
Maps.GetFlight = function()
	if not flightName then return nil end
	return flightName, flightLeft, "learned"
end

local function startFlight(name, left)
	flightName, flightLeft = name, left
	timer:Show()
	ns.Fire("FLIGHT_STARTED", name, left)
	Arcade.Tick()
end

local function endFlight()
	flightName, flightLeft = nil, nil
	timer:Hide()
	ns.Fire("FLIGHT_ENDED", "Cima del Trueno", 175)
end

-- 1. Long flight (175s): joystick button is shown beside the flight timer and unlocked.
startFlight("Cima del Trueno", 175)
local launcher = assert(Arcade.Launcher(), "Arcade.Launcher() should exist during flight")
assert(launcher:GetName() == "AzerothRouteArcadeButton", "unexpected launcher frame name")
assert(launcher:IsShown(), "launcher should be shown during flight")
assert(launcher.Button and launcher.Button.psIconName == "gamepad", "launcher icon must be gamepad")
assert(launcher.locked == false and launcher.lockReason == nil, "launcher should be unlocked at 175s")
assert(not launcher.Lock:IsShown(), "lock badge must be hidden when unlocked")
assert(launcher.Button.psTip == L["Play a game"], "unexpected unlocked tooltip: " .. tostring(launcher.Button.psTip))

local pts = framePoints[launcher] or {}
local anchoredRight = false
for _, p in ipairs(pts) do
	if p[1] == "LEFT" and p[2] == timer and p[3] == "RIGHT" then
		anchoredRight = true
		break
	end
end
assert(anchoredRight, "launcher must anchor LEFT to AzerothRouteFlightTimer RIGHT")

-- 2. Clicking the button hides the offer card, opens Arcade, and clicking again pauses/closes it.
local card = Arcade.Card()
assert(card and card:IsShown(), "offer card should show on long flight")
launcher.Button:Click()
assert(not card:IsShown(), "clicking launcher should hide offer card")
assert(Games.IsOpen(), "clicking unlocked launcher should open Arcade")
launcher.Button:Click()
assert(not Games.IsOpen(), "clicking launcher again should close/pause Arcade")

-- 3. Short flight (45s < MIN_LEFT): offer card stays hidden, joystick button stays shown & unlocked.
endFlight()
startFlight("Cima del Trueno", 45)
assert(not (Arcade.Card() and Arcade.Card():IsShown()), "offer card must not show on short flight")
assert(launcher:IsShown(), "launcher must still show on short flight")
assert(launcher.locked == false, "launcher must be unlocked at 45s")
launcher.Button:Click()
assert(Games.IsOpen(), "launcher should open Arcade on short flight")
Games.Close()

-- 4. maps.flightArcade = false: offer card stays hidden, joystick button still works.
endFlight()
ns.Set("maps.flightArcade", false)
startFlight("Cima del Trueno", 120)
assert(not (Arcade.Card() and Arcade.Card():IsShown()), "offer card must stay hidden when flightArcade is false")
assert(launcher:IsShown(), "launcher must still show when flightArcade is false")
assert(launcher.locked == false, "launcher must be unlocked at 120s")
launcher.Button:Click()
assert(Games.IsOpen(), "launcher should still open Arcade when flightArcade is false")
ns.Set("maps.flightArcade", true)

-- 5. Landing lock (<= 10s): button locks, shows lock badge, closes open game, ignores clicks.
for _, left in ipairs({ 10, 5, 0 }) do
	if left == 10 and not Games.IsOpen() then Arcade.Open() end
	flightLeft = left
	Arcade.Tick()
	assert(launcher:IsShown(), "launcher should remain visible while timer is shown at " .. left .. "s")
	assert(launcher.locked == true, "launcher must lock at " .. left .. "s")
	assert(launcher.lockReason == "landing", "lockReason must be 'landing' at " .. left .. "s")
	assert(launcher.Lock:IsShown(), "lock badge must show at " .. left .. "s")
	assert(launcher.Button.psTip == L["Locked: landing in 10 seconds"],
		"unexpected landing lock tooltip: " .. tostring(launcher.Button.psTip))
	assert(not Games.IsOpen(), "Arcade must be closed/paused at " .. left .. "s")
	launcher.Button:Click()
	assert(not Games.IsOpen(), "clicking locked launcher must not open Arcade at " .. left .. "s")
end

-- 6. Combat lock (left = 120s, InCombatLockdown = true -> locked; leaving combat -> unlocked).
endFlight()
startFlight("Cima del Trueno", 120)
assert(launcher.locked == false, "launcher should start unlocked")
inCombat = true
mock:Fire("PLAYER_REGEN_DISABLED")
Arcade.Tick()
assert(launcher.locked == true, "launcher must lock in combat")
assert(launcher.lockReason == "combat", "lockReason must be 'combat'")
assert(launcher.Lock:IsShown(), "lock badge must show in combat")
assert(launcher.Button.psTip == L["The games open after the fight."],
	"unexpected combat tooltip: " .. tostring(launcher.Button.psTip))
launcher.Button:Click()
assert(not Games.IsOpen(), "clicking combat-locked launcher must not open Arcade")

inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
Arcade.Tick()
assert(launcher.locked == false and launcher.lockReason == nil, "launcher must unlock after combat")
assert(not launcher.Lock:IsShown(), "lock badge must hide after combat")

-- 7. Flight ends: launcher hides.
endFlight()
assert(not launcher:IsShown(), "launcher must hide when flight ends")

-- 8. The game window. A fight on the ground closes it too, and says how to go on.
local win = assert(Games.Window(), "no game window")
local function key(k, down) win:GetScript(down and "OnKeyDown" or "OnKeyUp")(win, k) end
local function tap(k) key(k, true) key(k, false) end
local function step(seconds) for _ = 1, math.ceil(seconds / 0.05) do Games.Step(0.05) end end
local said = {}
local origPrint = ns.Print
ns.Print = function(text, ...) said[#said + 1] = tostring(text) return origPrint(text, ...) end
assert(Arcade.Open("skypatrol") and not Arcade.Trip(), "the games open on the ground")
if Games.State() ~= "run" then tap("SPACE") end
assert(Games.State() == "run", "Space starts the game")
inCombat = true
mock:Fire("PLAYER_REGEN_DISABLED")
assert(not Games.IsOpen(), "a fight on the ground must give the keyboard back")
assert(Games.State() == "pause", "the game waits, paused")
assert(#said == 1 and said[1]:find("/ar arcade", 1, true), "it says once how to go on: " .. #said)
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
ns.Print = origPrint

-- 9. Game over: the key that was firing does not skip the result.
Arcade.Open("skypatrol")
local function click(button) win.Over:GetScript("OnMouseUp")(win.Over, button or "LeftButton") end
click()
assert(Games.State() == "run", "a click goes on after a pause")
local sky = Games.Game("skypatrol")
sky:Points(5000)
key("SPACE", true)
while Games.State() == "run" do sky:Hurt() end
key("SPACE", false)
tap("SPACE")
click()
assert(Games.State() == "over", "the result stays up when Space is tapped right after it")
key("SPACE", true) -- held down from before the wait ends
step(2)
key("SPACE", true) -- the client repeats a held key
assert(Games.State() == "over", "a held Space does not start a new game")
key("SPACE", false)
tap("SPACE")
assert(Games.State() == "run", "a new press plays again")

-- 10. The paused board is covered: a click goes to the card, which starts or goes on.
Arcade.Open("gembazaar")
assert(win.Over:IsShown() and takesMouse[win.Over], "the card must take the clicks over the gems")
click("RightButton")
assert(Games.State() == "ready", "only the left button starts a game")
click()
assert(Games.State() == "run" and not win.Over:IsShown(), "a click starts the game")

-- 11. The window opens where it was left.
win.GetPoint = function() return "TOPLEFT", UIParent, "TOPLEFT", 120, -80 end
win.Bar:GetScript("OnDragStop")(win.Bar)
Games.Close()
Arcade.Open()
local at = framePoints[win][1]
assert(at and at[1] == "TOPLEFT" and at[4] == 120 and at[5] == -80, "the window must reopen where it was left")

-- 12. The keys: one line per action, the common ones last.
for _, def in ipairs(Games.List()) do
	Arcade.Open(def.id)
	local text = win.Keys:GetText()
	assert(not text:find("   ", 1, true) or text:match("\n([^\n]*)$") == L["P: pause   Esc: close"], "keys run together: " .. text)
	assert(select(2, text:gsub("\n", "")) == 2, "keys must take three lines: " .. text)
end
-- 13. Rune Fall's well is clear: the level and the next piece have a column beside it.
assert(Games.defs.runefall.width > 9 * 22 + 60, "Rune Fall needs a side column")
Games.Close()

-- 14. Hygiene checks.
local function readAll(path)
	local f = assert(io.open(path, "rb"))
	local data = f:read("*a")
	f:close()
	return data
end

local arcadeSrc = readAll("addon/AzerothRoute/Maps/Arcade.lua")
assert(not arcadeSrc:find("Freedoom", 1, true) and not arcadeSrc:find("Doom", 1, true),
	"Maps/Arcade.lua must not mention Doom")
assert(L["Locked: landing in 10 seconds"] == "Bloqueado: aterrizaje en 10 segundos",
	"missing or wrong Spanish translation for locked tooltip: " .. tostring(L["Locked: landing in 10 seconds"]))

print("arcade button: checked")
print("OK")
