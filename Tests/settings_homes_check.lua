-- Each setting has one home in the options window (odd/tasks/settings-cleanup.md, S1): a setting shown on
-- several pages stays on one, and the Essentials tabs and the extras beside a look row still reach it.
-- Run with luajit Tests/settings_homes_check.lua [generated addon directory].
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
local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
loadPack("AzerothRoute_Options", {})
local O = assert(ns.UI.Options, "ns.UI.Options missing")
local L = ns.L

-- 1. No setting is a row on two pages (an extra beside another row, a cog's control and the Essentials
-- references aside). Route lines shows its walk and route colours on two of its own cards, one per line style.
local where = {}
for _, c in ipairs(O.AllControls()) do
	if c.key and not rawget(c, "psOwner") then
		local list = where[c.key] or {}
		where[c.key] = list
		list[#list + 1] = c
	end
end
for key, list in pairs(where) do
	for i = 2, #list do
		assert(list[i].page == list[1].page, ("%s is on %s and on %s"):format(key, list[1].page.name, list[i].page.name))
	end
end

-- 2. Its home: behaviour on the page of what it is for.
local function home(key, page, tab, section)
	local list = assert(where[key], key .. " has no row")
	local c = list[1]
	assert(#list == 1, key .. " has " .. #list .. " rows")
	assert(c.page.name == L[page] and c.tab == L[tab] and c.section == L[section],
		("%s is at %s > %s > %s"):format(key, c.page.name, tostring(c.tab), tostring(c.section)))
end
home("behavior.autoAccept", "Questing", "Quests", "Faster questing")
home("qol.hideErrors", "Questing", "Quests", "Faster questing")
home("qol.hideQuestTracker", "Questing", "Quests", "Quest log and tooltips")
home("qol.hearthButton", "Questing", "Buttons", "Action buttons")
home("nav.castPrompt", "Questing", "Buttons", "Action buttons")
home("nav.alerts", "Guide", "Arrow & routes", "Along the route")
home("nav.nearbyMenu", "Guide", "Arrow & routes", "Getting around")
home("maps.coords", "Map", "Rares, travel & zones", "Zones and coordinates")
home("rares.alerts", "Discovery", "Rares", "When a rare shows up")
home("dungeons.headsUp", "Discovery", "Lookup", "Dungeons and characters")
home("maps.instances", "Quality of Life", "Trackers & map", "Instances")
home("maps.flightTimer", "Quality of Life", "Travel", "Flights")

-- 3. A tab whose every row lived elsewhere is gone: Quality of Life's Quests.
for _, p in ipairs(O.Pages()) do
	if p.name == L["Quality of Life"] then
		for _, t in ipairs(p.tabs) do assert(t ~= L["Quests"], "Quality of Life still has a Quests tab") end
	end
end

-- 4. The Essentials rows of a look page still reach a setting whose row moved to another page.
local reached = {}
local function reach(r)
	if rawget(r, "key") and O.HomeOf(r) then reached[r.key] = true end
	for _, e in ipairs(rawget(r, "extras") or {}) do reach(e) end
end
for _, r in ipairs(O.References()) do reach(r) end
assert(reached["maps.flightTimer"] and reached["nav.journeySteps"] and reached["nav.alerts"],
	"the Essentials rows must still reach the settings' homes")

-- 5. The game-interface pages sit in one group, Game interface (advanced), after Setup (S2).
for _, key in ipairs({ "aurastudio" }) do
	assert(O.GroupOf(key) == "interface", key .. " is not in the Game interface group")
end
local groups = {}
local realNav = ns.Widgets.ShellNav
ns.Widgets.ShellNav = function(win, items, ...)
	groups = {}
	for _, it in ipairs(items) do if it.group then groups[#groups + 1] = it end end
	return realNav(win, items, ...)
end
ns.UI.ShowOptions()
ns.Widgets.ShellNav = realNav
local at = {}
for i, g in ipairs(groups) do at[g.key] = i end
assert(at["group:interface"] and at["group:setup"] and at["group:interface"] > at["group:setup"],
	"the Game interface group must come after Setup")
assert(not at["group:auras"], "Aura Studio must not have a top-bar group of its own")
assert(groups[at["group:interface"]].label == L["Game interface (advanced)"], "the group is not named Game interface (advanced)")

print("settings homes: checked")
print("OK")
os.exit(0)
