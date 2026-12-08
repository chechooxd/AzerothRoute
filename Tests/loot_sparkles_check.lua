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
	-- The outline settings RXPGuides also turns off: with them on, Forever's sparkle also lands on quest givers.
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

-- 1. Default setting is ON and login applies both graphicsOutlineMode=0 and outlineModeShowLootEffectWhenDisabled=1.
assert(ns.GetDefault("qol.lootSparkles") == true, "qol.lootSparkles should default to true")
assert(ns.Get("qol.lootSparkles") == true, "qol.lootSparkles should be true initially")
assert(cv.graphicsOutlineMode == "0", "graphicsOutlineMode should be set to 0")
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "outlineModeShowLootEffectWhenDisabled should be set to 1")
assert(db.lootSparklesCVars and db.lootSparklesCVars.graphicsOutlineMode == "2", "original graphicsOutlineMode should be saved")
assert(db.lootSparklesCVars.outlineModeShowLootEffectWhenDisabled == "0", "original outlineModeShowLootEffectWhenDisabled should be saved")
-- Only objects sparkle (as with RXPGuides): every outline engine off, the player's values kept.
for _, name in ipairs({ "OutlineEngineMode", "raidGraphicsOutlineMode", "RAIDOutlineEngineMode" }) do
	assert(cv[name] == "0", name .. " should be set to 0 so quest givers do not sparkle")
	assert(db.lootSparklesCVars[name] == "2", "original " .. name .. " should be saved")
end

-- 2. Graphics preset reset triggers re-enforcement via CVAR_UPDATE and GX_RESTARTED without re-entrant loops.
fireCvarUpdateOnSet = true
cv.graphicsOutlineMode = "2"
cv.outlineModeShowLootEffectWhenDisabled = "0"
setCalls = 0
mock:Fire("CVAR_UPDATE", "graphicsOutlineMode", "2")
mock:Fire("CVAR_UPDATE", "outlineModeShowLootEffectWhenDisabled", "0")
mock:Fire("CVAR_UPDATE", "graphicsQuality", "5")
mock:RunTimers(2)
assert(cv.graphicsOutlineMode == "0", "CVAR_UPDATE should re-enforce graphicsOutlineMode=0")
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "CVAR_UPDATE should re-enforce outlineModeShowLootEffectWhenDisabled=1")
assert(setCalls == 2, "expected exactly 2 SetCVar calls without loop, got " .. tostring(setCalls))

cv.graphicsOutlineMode = "2"
cv.outlineModeShowLootEffectWhenDisabled = "0"
mock:Fire("GX_RESTARTED")
mock:RunTimers(2)
assert(cv.graphicsOutlineMode == "0", "GX_RESTARTED should re-enforce graphicsOutlineMode=0")
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "GX_RESTARTED should re-enforce outlineModeShowLootEffectWhenDisabled=1")
fireCvarUpdateOnSet = false

-- 3. PLAYER_ENTERING_WORLD re-enforces when ON.
cv.outlineModeShowLootEffectWhenDisabled = "0"
mock:Fire("PLAYER_ENTERING_WORLD", false, true)
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "PLAYER_ENTERING_WORLD should enforce sparkles when ON")

-- 4. Combat lockdown defers OFF and ON transitions until PLAYER_REGEN_ENABLED.
inCombat = true
ns.Set("qol.lootSparkles", false)
assert(cv.outlineModeShowLootEffectWhenDisabled == "1", "must not mutate CVar during combat lockdown")
assert(cv.graphicsOutlineMode == "0", "must not restore outline mode during combat lockdown")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(cv.outlineModeShowLootEffectWhenDisabled == "0", "PLAYER_REGEN_ENABLED should turn sparkles off")
assert(cv.graphicsOutlineMode == "2", "PLAYER_REGEN_ENABLED should restore original graphicsOutlineMode")
assert(db.lootSparklesCVars == nil, "lootSparklesCVars should be cleared when disabled")

-- 5. Subsequent CVAR_UPDATE resets are ignored when OFF.
cv.graphicsOutlineMode = "1"
cv.outlineModeShowLootEffectWhenDisabled = "0"
mock:Fire("CVAR_UPDATE", "graphicsOutlineMode", "1")
mock:Fire("GX_RESTARTED")
mock:RunTimers(2)
assert(cv.outlineModeShowLootEffectWhenDisabled == "0", "must stay off when qol.lootSparkles is false")
assert(cv.graphicsOutlineMode == "1", "must not override graphicsOutlineMode when OFF")

-- 6. Even if outlineModeShowLootEffectWhenDisabled was already "1" beforehand (e.g. ForeverLootSparkles
-- leftover), enabling then disabling qol.lootSparkles explicitly sets it to "0".
cv.outlineModeShowLootEffectWhenDisabled = "1"
cv.graphicsOutlineMode = "2"
cv.OutlineEngineMode, cv.raidGraphicsOutlineMode, cv.RAIDOutlineEngineMode = "1", "1", "1"
ns.Set("qol.lootSparkles", true)
assert(cv.graphicsOutlineMode == "0" and cv.outlineModeShowLootEffectWhenDisabled == "1")
ns.Set("qol.lootSparkles", false)
assert(cv.outlineModeShowLootEffectWhenDisabled == "0", "disabling must explicitly set outlineModeShowLootEffectWhenDisabled=0")
assert(cv.graphicsOutlineMode == "2", "disabling must restore graphicsOutlineMode=2")
for _, name in ipairs({ "OutlineEngineMode", "raidGraphicsOutlineMode", "RAIDOutlineEngineMode" }) do
	assert(cv[name] == "1", "disabling must restore " .. name)
end

-- 7. Independence from qol.objectGlow.
ns.Set("qol.lootSparkles", true)
ns.Set("qol.objectGlow", false)
assert(cv.SoftTargetInteract == "1", "disabling objectGlow restores SoftTargetInteract")
assert(cv.outlineModeShowLootEffectWhenDisabled == "1" and cv.graphicsOutlineMode == "0",
	"disabling objectGlow must keep lootSparkles active")

ns.Set("qol.objectGlow", true)
ns.Set("qol.lootSparkles", false)
assert(cv.SoftTargetInteract == "3", "disabling lootSparkles must keep objectGlow active")
assert(cv.outlineModeShowLootEffectWhenDisabled == "0", "disabling lootSparkles sets CVar to 0")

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

-- 9. Spanish localization in Core/Identity.lua.
local realGetLocale = _G.GetLocale
_G.GetLocale = function() return "esMX" end
local esNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", esNs)
_G.GetLocale = realGetLocale
assert(esNs.L[sparkleControl.label] ~= sparkleControl.label, "esMX translation missing for sparkle label")
assert(esNs.L[sparkleControl.help] ~= sparkleControl.help, "esMX translation missing for sparkle help")

print("loot sparkles: checked")
print("OK")
os.exit(0)
