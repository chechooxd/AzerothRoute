-- Exercise AzerothRoute's native WoW Forever loot sparkles (QoL/ObjectGlow.lua),
-- options registration (QoL/ObjectGlowOptions.lua), and Spanish locale (Core/Identity.lua).
-- Run with luajit Tests/loot_sparkles_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local cv = {
	SoftTargetInteract = "1",
	SoftTargetIconGameObject = "0",
	SoftTargetNameplateInteract = "0",
	SoftTargetInteractRange = "10",
	graphicsOutlineMode = "2",
	outlineModeShowLootEffectWhenDisabled = "0",
	-- The outline settings RXPGuides also turns off; AzerothRoute leaves them as the player set them.
	OutlineEngineMode = "2",
	raidGraphicsOutlineMode = "2",
	RAIDOutlineEngineMode = "2",
}
local setCalls = 0
local fireCvarUpdateOnSet = false
_G.C_CVar = {
	GetCVar = function(name) return cv[name] end,
	SetCVar = function(name, value)
		setCalls = setCalls + 1
		assert(setCalls < 100, "re-entrant SetCVar loop detected")
		cv[name] = tostring(value)
		if fireCvarUpdateOnSet then
			mock:Fire("CVAR_UPDATE", name, cv[name])
		end
		return true
	end,
}

local inCombat = false
_G.InCombatLockdown = function() return inCombat end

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
loadPack("AzerothRoute_Options", {})

local Glow = assert(ns.ObjectGlow, "ns.ObjectGlow missing")
local db = assert(_G.AzerothRouteDB, "AzerothRouteDB missing")

-- The outline settings stay as the player set them (as Forever Loot Sparkles leaves them). The sparkle also
-- lands on NPCs with a quest for the player, outline on or off: the client offers no way to leave them out.
local OUTLINES = { "graphicsOutlineMode", "OutlineEngineMode", "raidGraphicsOutlineMode", "RAIDOutlineEngineMode" }
local function outlinesAre(v)
	for _, name in ipairs(OUTLINES) do if cv[name] ~= v then return false, name end end
	return true
end

-- 1. Default setting is ON and login turns the loot sparkle on, the outline left alone.
assert(ns.GetDefault("qol.lootSparkles") == true, "qol.lootSparkles should default to true")
assert(ns.Get("qol.lootSparkles") == true, "qol.lootSparkles should be true initially")
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "outlineModeShowLootEffectWhenDisabled should be set to 1")
assert(outlinesAre("2"), "the outline settings must be left as the player set them")
assert(db.lootSparklesCVars and db.lootSparklesCVars.outlineModeShowLootEffectWhenDisabled == "0", "original outlineModeShowLootEffectWhenDisabled should be saved")
for _, name in ipairs(OUTLINES) do assert(db.lootSparklesCVars[name] == nil, name .. " must not be saved: it is not changed") end

-- 2. A graphics preset that turns the sparkle off has it turned on again (CVAR_UPDATE, GX_RESTARTED), once,
-- and the outline it set stays.
fireCvarUpdateOnSet = true
cv.graphicsOutlineMode = "3"
cv.outlineModeShowLootEffectWhenDisabled = "0"
setCalls = 0
mock:Fire("CVAR_UPDATE", "graphicsOutlineMode", "3")
mock:Fire("CVAR_UPDATE", "outlineModeShowLootEffectWhenDisabled", "0")
mock:Fire("CVAR_UPDATE", "graphicsQuality", "5")
mock:RunTimers(2)
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "CVAR_UPDATE should re-enforce outlineModeShowLootEffectWhenDisabled=1")
assert(cv.graphicsOutlineMode == "3", "the preset's outline must stay")
assert(setCalls == 1, "expected exactly 1 SetCVar call without loop, got " .. tostring(setCalls))

cv.outlineModeShowLootEffectWhenDisabled = "0"
mock:Fire("GX_RESTARTED")
mock:RunTimers(2)
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "GX_RESTARTED should re-enforce outlineModeShowLootEffectWhenDisabled=1")
assert(cv.graphicsOutlineMode == "3", "GX_RESTARTED must not touch the outline")
fireCvarUpdateOnSet = false
cv.graphicsOutlineMode = "2"

-- 3. PLAYER_ENTERING_WORLD re-enforces when ON.
cv.outlineModeShowLootEffectWhenDisabled = "0"
mock:Fire("PLAYER_ENTERING_WORLD", false, true)
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "PLAYER_ENTERING_WORLD should enforce sparkles when ON")

-- 4. Combat lockdown defers OFF and ON transitions until PLAYER_REGEN_ENABLED.
inCombat = true
ns.Set("qol.lootSparkles", false)
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "must not mutate CVar during combat lockdown")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(cv.outlineModeShowLootEffectWhenDisabled == "0", "PLAYER_REGEN_ENABLED should turn sparkles off")
assert(outlinesAre("2"), "turning sparkles off must not touch the outline")
assert(db.lootSparklesCVars == nil, "lootSparklesCVars should be cleared when disabled")

-- 5. Subsequent CVAR_UPDATE resets are ignored when OFF.
cv.graphicsOutlineMode = "1"
cv.outlineModeShowLootEffectWhenDisabled = "0"
mock:Fire("CVAR_UPDATE", "graphicsOutlineMode", "1")
mock:Fire("GX_RESTARTED")
mock:RunTimers(2)
assert(cv.outlineModeShowLootEffectWhenDisabled == "0", "must stay off when qol.lootSparkles is false")
assert(cv.graphicsOutlineMode == "1", "must not override graphicsOutlineMode when OFF")

-- 6. An install where an earlier AzerothRoute turned the outline off (and kept the player's values) gets
-- its outline back; the sparkle stays on.
for _, name in ipairs(OUTLINES) do cv[name] = "0" end
cv.outlineModeShowLootEffectWhenDisabled = "1"
db.lootSparklesCVars = { graphicsOutlineMode = "2", OutlineEngineMode = "2", raidGraphicsOutlineMode = "2",
	RAIDOutlineEngineMode = "2", outlineModeShowLootEffectWhenDisabled = "0" }
ns.Set("qol.lootSparkles", true)
local back, which = outlinesAre("2")
assert(back, "the outline an earlier version turned off must be put back: " .. tostring(which))
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "the sparkle stays on")
for _, name in ipairs(OUTLINES) do assert(db.lootSparklesCVars[name] == nil, name .. " must be forgotten once put back") end
assert(db.lootSparklesCVars.outlineModeShowLootEffectWhenDisabled == "0", "the sparkle's own original value is kept")
ns.Set("qol.lootSparkles", false)
assert(cv.outlineModeShowLootEffectWhenDisabled == "0", "disabling must explicitly set outlineModeShowLootEffectWhenDisabled=0")
assert(outlinesAre("2"), "disabling must leave the outline as it is")

-- 7. Independence from qol.objectGlow.
ns.Set("qol.lootSparkles", true)
ns.Set("qol.objectGlow", false)
assert(cv.SoftTargetInteract == "1", "disabling objectGlow restores SoftTargetInteract")
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "disabling objectGlow must keep lootSparkles active")

ns.Set("qol.objectGlow", true)
ns.Set("qol.lootSparkles", false)
assert(cv.SoftTargetInteract == "3", "disabling lootSparkles must keep objectGlow active")
assert(cv.outlineModeShowLootEffectWhenDisabled == "0", "disabling lootSparkles sets CVar to 0")

-- 7b. The client keeps the sparkles it shows until its graphics restart (seen in game: /console gxRestart
-- clears them; /reload does not). Switching them off in AzerothRoute's settings restarts the graphics, once,
-- and says nothing; switching them on restarts nothing.
local said, restarts = {}, {}
local realPrint = ns.Print
ns.Print = function(...) said[#said + 1] = table.concat({ ... }, " ") end
_G.ConsoleExec = function(cmd) restarts[#restarts + 1] = cmd end
ns.Set("qol.lootSparkles", true)
assert(#said == 0 and #restarts == 0, "switching sparkles on must say and restart nothing")
ns.Set("qol.lootSparkles", false)
assert(#restarts == 1 and restarts[1] == "gxRestart", "switching sparkles off must restart the graphics once")
assert(#said == 0, "with the graphics restarted there is nothing to tell")
-- Already off (a preset turned the sparkle off): nothing to restart.
ns.Set("qol.lootSparkles", true)
cv.outlineModeShowLootEffectWhenDisabled = "0"
restarts = {}
_G.ConsoleExec = function(cmd) restarts[#restarts + 1] = cmd end
ns.Set("qol.lootSparkles", false)
assert(#restarts == 0, "a sparkle already off needs no graphics restart")
-- A client with no way to restart its graphics from an addon: the chat says to restart the game.
_G.ConsoleExec = nil
ns.Set("qol.lootSparkles", true)
ns.Set("qol.lootSparkles", false)
ns.Print = realPrint
assert(#said == 1 and said[1]:lower():find("restart", 1, true), "without a graphics restart the chat must say to restart the game")

-- 8. Options registration under Questing > Quests > World objects.
local foundSection
ns.Widgets.OnOptionsRegistered(function(spec)
	if spec.page == ns.L["Questing"] and spec.tab == ns.L["Quests"] and spec.section == ns.L["World objects"] then
		foundSection = spec
	end
end)
assert(foundSection, "World objects options section not registered")
local sparkleControl
for _, ctrl in ipairs(foundSection.controls) do
	if ctrl.key == "qol.lootSparkles" then sparkleControl = ctrl break end
end
assert(sparkleControl and sparkleControl.kind == "toggle", "qol.lootSparkles toggle missing in World objects")
assert(foundSection.controls[1].key == "qol.lootSparkles", "qol.lootSparkles should be the first control in World objects")
assert(sparkleControl.help:find("takes effect at once", 1, true) and not sparkleControl.help:find("restarting the game", 1, true),
	"the sparkle help must say switching it off takes effect at once")
-- The object glow starts off and its help says why: the interact targeting it turns on has side effects.
local glowControl
for _, ctrl in ipairs(foundSection.controls) do
	if ctrl.key == "qol.objectGlow" then glowControl = ctrl break end
end
assert(ns.GetDefault("qol.objectGlow") == false, "qol.objectGlow should default to false")
assert(glowControl and glowControl.help:find("Off by default", 1, true) and glowControl.help:find("spell", 1, true),
	"the object glow's help must say it starts off and why")

-- 9. Spanish localization in Core/Identity.lua.
local realGetLocale = _G.GetLocale
_G.GetLocale = function() return "esMX" end
local esNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", esNs)
_G.GetLocale = realGetLocale
assert(esNs.L[sparkleControl.label] ~= sparkleControl.label, "esMX translation missing for sparkle label")
assert(esNs.L[sparkleControl.help] ~= sparkleControl.help, "esMX translation missing for sparkle help")
assert(esNs.L[glowControl.help] ~= glowControl.help, "esMX translation missing for the object glow help")

print("loot sparkles: checked")
print("OK")
os.exit(0)
