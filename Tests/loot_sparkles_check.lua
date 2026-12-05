-- Regression: the addon must not enable the global sparkle that also affects quest givers.
-- Run with luajit Tests/loot_sparkles_check.lua [addon directory] [legacy|legacy-combat].
local root = arg[1] or "addon"
local legacy = arg[2] == "legacy" or arg[2] == "legacy-combat"
local inCombat = arg[2] == "legacy-combat"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local cv = {
	SoftTargetInteract = "1",
	SoftTargetIconGameObject = "0",
	SoftTargetNameplateInteract = "0",
	SoftTargetInteractRange = "10",
	graphicsOutlineMode = legacy and "0" or "2",
	outlineModeShowLootEffectWhenDisabled = "1",
}
local graphicsWrites = 0
_G.C_CVar = {
	GetCVar = function(name) return cv[name] end,
	SetCVar = function(name, value)
		if name == "graphicsOutlineMode" or name == "outlineModeShowLootEffectWhenDisabled" then
			assert(not inCombat, "must not change graphics settings during combat")
			graphicsWrites = graphicsWrites + 1
		end
		cv[name] = tostring(value)
		return true
	end,
}
_G.InCombatLockdown = function() return inCombat end
if legacy then
	_G.AzerothRouteDB = {
		lootSparklesCVars = { graphicsOutlineMode = "2", outlineModeShowLootEffectWhenDisabled = "0" },
	}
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

local Glow = assert(ns.ObjectGlow, "ns.ObjectGlow missing")
local db = assert(_G.AzerothRouteDB, "AzerothRouteDB missing")
if inCombat then
	assert(graphicsWrites == 0 and db.lootSparklesCVars, "legacy rollback must wait for combat to end")
	inCombat = false
	mock:Fire("PLAYER_REGEN_ENABLED")
end

assert(cv.graphicsOutlineMode == "2", "player's outline mode must be preserved or restored")
assert(cv.outlineModeShowLootEffectWhenDisabled == (legacy and "0" or "1"),
	"disable the legacy global sparkle without touching settings that the addon did not manage")
assert(db.lootSparklesCVars == nil, "legacy graphics backup should be cleared after rollback")
assert(graphicsWrites == (legacy and 2 or 0), "graphics settings should only change once on upgrade")

mock:Fire("CVAR_UPDATE", "graphicsQuality", "5")
mock:Fire("GX_RESTARTED")
mock:Fire("PLAYER_ENTERING_WORLD", false, false)
mock:RunTimers(3)
assert(graphicsWrites == (legacy and 2 or 0), "graphics events must not re-enable global sparkles")

ns.QuestDB.ObjectivesForObject = function(id)
	if id == 900001 then return { { q = 1 } } end
end
mock:Fire("PLAYER_SOFT_INTERACT_CHANGED", nil, "GameObject-0-1-2-3-900001-0000A")
assert(Glow.Frame() and Glow.Frame():IsShown() and select(3, Glow.Current()) == "quest",
	"an object needed by an active quest should still glow")
mock:Fire("PLAYER_SOFT_INTERACT_CHANGED", nil, "Creature-0-1-2-3-900001-0000B")
assert(not Glow.Frame():IsShown() and select(3, Glow.Current()) == nil, "NPCs must not get the quest object glow")

loadPack("AzerothRoute_Options", {})
local foundSection
ns.Widgets.OnOptionsRegistered(function(spec)
	if spec.page == ns.L["Questing"] and spec.tab == ns.L["Quests"] and spec.section == ns.L["World objects"] then
		foundSection = spec
	end
end)
assert(foundSection and foundSection.controls[1].key == "qol.objectGlow", "World objects glow toggle missing")
for _, control in ipairs(foundSection.controls) do
	assert(control.key ~= "qol.lootSparkles", "World objects must not expose the global sparkle")
end

print("object-only quest glow: checked (" .. (arg[2] or "clean") .. ")")
