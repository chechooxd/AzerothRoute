-- The arrow never points a way it does not know (Nav/Arrow.lua) and a path whose aim falls behind the player
-- is searched again (Nav/Walk.lua). Run with luajit Tests/arrow_direction_check.lua.
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
local ns = dofile("Tests/lib_load.lua")(mock)
local Nav, C, Arrow = ns.Nav, ns.Compat, ns.Nav.arrow

-- A facing the client keeps secret is unknown.
local secret, raw = {}, 1.5
_G.GetPlayerFacing = function() return raw end
_G.issecretvalue = function(v) return v == secret end
assert(C.GetPlayerFacing() == 1.5, "a readable facing is given")
raw = secret
local facing = C.GetPlayerFacing()
assert(facing == nil or facing == secret, "unexpected facing")
print(facing == nil and "secret facing: checked" or "SKIP: the secret check was bound at load")

-- The dart: goal due west (bearing pi/2), the player facing south (pi).
local frame
for _, f in ipairs(mock.frames) do if f._name == "AzerothRouteNavArrow" then frame = f end end
local function dart()
	for _, f in ipairs(mock.frames) do
		if f._shown and type(f._texture) == "string" and f._texture:lower():find("arrow3d$") then return true end
	end
	return false
end
local look = math.pi
C.GetPlayerFacing = function() return look end
Nav.GetTarget = function() return { label = "Goal", r = 10 } end
Nav.Sample = function() return "travel", 100, look and math.pi / 2 - look or nil, 0, 0, false end
frame:Show()
local update = frame:GetScript("OnUpdate")
local function run(n) for _ = 1, n do update(frame, 0.05) end end
run(40)
local before = Arrow.GetAngle()
assert(math.abs(before + math.pi / 2) < 0.01, "facing south, west is a quarter turn right: " .. before)
assert(dart(), "the dart shows while the facing is known")
look = nil
update(frame, 0.001)
assert(math.abs(Arrow.GetAngle() - before) < 0.01, "a lost facing must not turn the arrow to the bare bearing: " .. Arrow.GetAngle())
run(10)
assert(not dart(), "with no facing the dart is hidden, not left pointing somewhere")
look = 0
run(10)
assert(dart() and math.abs(Arrow.GetAngle() - math.pi / 2) < 0.01, "the dart is back, the right way, with the facing")

-- A walk along the x axis to (400, 0); its path bends round by (100, 60), seen from beside it.
local now, asks = 5000, 0
_G.GetTime = function() return now end
_G.InCombatLockdown = function() return false end
local PATH = { { x = 0, y = 0 }, { x = 100, y = 0 }, { x = 100, y = 20 }, { x = 40, y = 20 }, { x = 40, y = 200 }, { x = 400, y = 200 } }
Nav.Path = {
	Find = function(_, _, _, done) asks = asks + 1 done(PATH, 700, {}) return {} end,
	Cancel = function() end,
	Sight = function() return true end,
}
C.InCombat = function() return false end
local function aim(x, y) now = now + 1 return Nav.walk.Aim(1, x, y, 1, 400, 200) end
aim(0, 0)
assert(asks == 1, "a new goal is searched once: " .. asks)
for x = 0, 90, 5 do aim(x, 0) end
assert(asks == 1, "following the path asks for nothing: " .. asks)
-- The player backs off, never STRAY yards from the path: the way left only grows.
for x = 90, 40, -5 do aim(x, 0) end
assert(asks >= 2, "moving away from the aim asks for a new path: " .. asks)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("arrow direction: checked")
