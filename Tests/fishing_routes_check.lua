-- Fishing routes (Core/Routes.lua, Core/RoutesText.lua, UI/Routes.lua, Core/GoldGuide.lua, UI/GoldGuide.lua,
-- Options; odd/tasks/zygor-more.md S6, S7): closed loops of fishing pool spawn spots, zones picked by zone level,
-- with an Options switch (professions.fishingRoutes). Skinning is left out per S6/L3.
-- Run with luajit Tests/fishing_routes_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.level = 50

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
assert(loadfile(root .. "/AzerothRoute_Guides/MapFrames.lua"))("AzerothRoute_Guides", {})
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

local R = assert(ns.Routes, "ns.Routes missing")
local G = assert(ns.Gather, "ns.Gather missing")
local RV = assert(ns.UI and ns.UI.Routes, "ns.UI.Routes missing")
local GG = assert(ns.GoldGuide, "ns.GoldGuide missing")
local GV = assert(ns.UI and ns.UI.GoldGuide, "ns.UI.GoldGuide missing")
local L = ns.L

-- 1. R.LINES includes Fishing (356), R.KindsFor returns 0 kinds at skill 0 and all 12 pool kinds at skill >= 1.
local hasFishing = false
for _, line in ipairs(R.LINES) do if line == 356 then hasFishing = true end end
assert(hasFishing, "Routes.LINES must include 356 (Fishing)")
assert(ns.Get("professions.fishingRoutes") == true, "professions.fishingRoutes is on by default")
assert(#R.KindsFor(356, 0) == 0, "Fishing skill 0 yields 0 kinds")
local k1, k250 = R.KindsFor(356, 1), R.KindsFor(356, 250)
assert(#k1 == 12 and #k250 == 12, "all 12 fishing pool kinds match regardless of rank: " .. #k1 .. " / " .. #k250)

-- 2. Zone-level selection for Fishing candidates:
-- Level 15: low-level zones (lo <= 20), not high-level STV/Tanaris.
local c15 = R.Candidates(356, 150, 15)
assert(#c15 > 0, "level 15 has fishing zones")
for _, c in ipairs(c15) do
	assert(c.minLevel and c.minLevel <= 15 + R.LEVEL_SLACK, "level 15 zone too high: " .. c.map .. " min=" .. tostring(c.minLevel))
	assert(c.map ~= 1446 and c.map ~= 1434, "level 15 must not suggest Tanaris or STV: " .. c.map)
end

-- Level 50: picks Tanaris (1446), Feralas (1444), Azshara (1447) — not Darkshore (1439).
local c50 = R.Candidates(356, 250, 50)
local has50 = {}
for _, c in ipairs(c50) do has50[c.map] = c end
assert(has50[1446] and has50[1444] and has50[1447], "level 50 selects Tanaris, Feralas and Azshara")
assert(not has50[1439], "level 50 must not suggest Darkshore")

-- Level 60: picks highest-level fishing zones (Azshara 1447, Feralas 1444, Tanaris 1446).
local c60 = R.Candidates(356, 300, 60)
local has60 = {}
for _, c in ipairs(c60) do has60[c.map] = c end
assert(has60[1447] and has60[1444] and has60[1446], "level 60 selects Azshara, Feralas and Tanaris")

-- 3. Deduplication of coincident (x, y) spots in Candidates and Build (Tanaris 1446 has 28 unique spots, not 112).
local tanaris = assert(has50[1446], "Tanaris in level 50 candidates")
assert(tanaris.count == 28, "Tanaris unique pool spots == 28, got " .. tostring(tanaris.count))
local route = assert(R.Build(tanaris.map, tanaris.kinds, 356), "R.Build builds Tanaris fishing route")
assert(#route.points == tanaris.count and route.length > 0, "built route has deduplicated points: " .. #route.points)
local seenXY = {}
for _, p in ipairs(route.points) do
	local key = p.x .. ":" .. p.y
	assert(not seenXY[key], "duplicate fishing spot coordinate in route: " .. key)
	seenXY[key] = true
end

-- 4. Herbalism (182) and Mining (186) remain unchanged.
local ores = R.KindsFor(186, 120)
assert(#ores > 0, "Mining 120 still finds ores")
for _, k in ipairs(ores) do
	local kind = G.Kind(k)
	assert(kind.line == 186 and kind.skill <= 120 and kind.skill > 20, "Mining 120 keeps R.SPAN filter")
end
local mCands = R.Candidates(186, 120, 25)
for i = 2, #mCands do assert(mCands[i].count <= mCands[i - 1].count, "Mining keeps spot-count sort") end

-- 5. UI.Routes and UI.GoldGuide render Fishing routes and respect professions.fishingRoutes.
local realRank = ns.Compat.GetSkillRank
local realHold, realUnhold = ns.Nav.Hold, ns.Nav.Unhold
ns.Nav.Hold, ns.Nav.Unhold = function() end, function() end
ns.Compat.GetSkillRank = function(line) if line == 356 then return 150, 225 end return nil end

RV.Build(CreateFrame("Frame"), nil)
RV.Render()
local sh = RV.Shown()
assert(sh.skills == 1 and sh.rows and sh.rows > 0, "Routes page shows Fishing skill & rows")
RV.StartRow(1)
assert(R.Active() and R.Active().line == 356, "Start begins Fishing route")
RV.StopActive()
assert(not R.Active(), "Stop ends Fishing route")

-- GoldGuide page also includes Fishing routes and tracks fishing spell casts.
GV.Build(CreateFrame("Frame"), nil)
GV.Render()
assert(GV.Shown().gatherSkills == 1 and GV.Shown().routes > 0, "GoldGuide shows Fishing routes")
local poolLoot = { { 6358, 2 } } -- Oily Blackmouth
_G.GetLootSourceInfo = nil
_G.GetNumLootItems = function() return #poolLoot end
_G.GetLootSlotLink = function(i) return "|Hitem:" .. poolLoot[i][1] .. "::|h[x]|h" end
_G.GetLootSlotInfo = function(i) return nil, "x", poolLoot[i][2] end
local fRoute = { map = 1446, line = 356, points = { {}, {} } }
mock.now = 2000
ns.Fire("ROUTE_CHANGED", fRoute, 1)
mock:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 7731) -- Fishing Journeyman
mock:Fire("LOOT_OPENED")
local _, fInfo = GG.PerHour("1446:356")
assert(fInfo and fInfo.nodes == 1, "Fishing cast + loot counted in GoldGuide")
ns.Fire("ROUTE_CHANGED", nil, nil)

-- Disabling professions.fishingRoutes hides Fishing routes on both pages.
ns.Set("professions.fishingRoutes", false)
RV.Render()
assert(RV.Shown().skills == 0 and RV.Shown().none, "Routes hides Fishing when professions.fishingRoutes is off")
GV.Render()
assert(GV.Shown().gatherSkills == 0 and GV.Shown().routes == 0, "GoldGuide hides Fishing when off")
ns.Set("professions.fishingRoutes", true)

ns.Compat.GetSkillRank = realRank
ns.Nav.Hold, ns.Nav.Unhold = realHold, realUnhold

-- 6. Options toggle professions.fishingRoutes under Guide > Professions > Materials.
loadPack("AzerothRoute_Options", {})
local O = assert(ns.UI.Options, "ns.UI.Options missing")
local optCtrl
for _, c in ipairs(O.AllControls()) do
	if c.key == "professions.fishingRoutes" then optCtrl = c break end
end
assert(optCtrl and optCtrl.kind == "toggle" and optCtrl.page.name == L["Guide"]
	and optCtrl.tab == L["Professions"] and optCtrl.section == L["Materials"],
	"professions.fishingRoutes is in Guide > Professions > Materials")

-- 7. Translations: Core/RoutesText.lua has all 8 locales + esES/esMX, preserving placeholders.
local RT = assert(ns.RoutesText, "Core/RoutesText.lua must set ns.RoutesText")
local locales = RT.Locales()
local keys = {}
for k in pairs(locales.es) do keys[#keys + 1] = k end
assert(#keys >= 7, "RoutesText translates its strings: " .. #keys)
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local realGetLocale = _G.GetLocale
	_G.GetLocale = function() return loc end
	local fresh = { L = setmetatable({}, { __index = function(_, k) return k end }) }
	assert(loadfile(root .. "/AzerothRoute/Core/RoutesText.lua"))("AzerothRoute", fresh)
	_G.GetLocale = realGetLocale
	for _, key in ipairs(keys) do
		local v = rawget(fresh.L, key)
		assert(type(v) == "string" and v ~= "" and v ~= key, loc .. " translation missing: " .. key)
		local want, got = select(2, key:gsub("%%[sd]", "")), select(2, v:gsub("%%[sd]", ""))
		assert(want == got, loc .. " keeps placeholders: " .. key)
	end
end

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("fishing_routes_check: OK")
os.exit(0)
