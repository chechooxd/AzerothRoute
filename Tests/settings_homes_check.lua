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
home("maps.instances", "Quality of Life", "Experience & instances", "Instances")
home("maps.flightTimer", "Quality of Life", "Travel", "Flights and hearth")
home("qol.xpTargetMark", "Quality of Life", "Experience & instances", "Experience")
home("qol.autoBind", "Quality of Life", "Travel", "Flights and hearth")

-- 3. A tab whose every row lived elsewhere is gone: Quality of Life's Quests.
for _, p in ipairs(O.Pages()) do
	if p.name == L["Quality of Life"] then
		for _, t in ipairs(p.tabs) do assert(t ~= L["Quests"], "Quality of Life still has a Quests tab") end
	end
end

-- 4. No page has an Essentials tab (S4): its rows repeated the page's own. A look page's presets stand first on
-- its first tab; nothing stands for another row any more.
for _, p in ipairs(O.Pages()) do
	for _, t in ipairs(p.tabs) do assert(t ~= L["Essentials"], p.name .. " still has an Essentials tab") end
end
assert(#O.References() == 0, "no reference row is left: " .. #O.References())
local firstOf = {}
for _, c in ipairs(O.AllControls()) do
	if not rawget(c, "psOwner") and not firstOf[c.page.name] then firstOf[c.page.name] = c end
end
for _, page in ipairs({ "Guide window", "Map pins", "Buttons", "Alerts & toasts", "Trackers" }) do
	local c = firstOf[L[page]]
	assert(c and c.kind == "cards" and c.section == L["Presets"], page .. ": the presets are not first")
	local tabs
	for _, p in ipairs(O.Pages()) do if p.name == L[page] then tabs = p.tabs end end
	assert(tabs and c.tab == tabs[1], page .. ": the presets are not on the first tab")
end

-- 4b. Quality of Life (S5): Experience & instances in place of Trackers & map; the hearth's one row joins Flights.
for _, p in ipairs(O.Pages()) do
	if p.name == L["Quality of Life"] then
		local names = table.concat(p.tabs, "|")
		assert(not names:find(L["Trackers & map"], 1, true) and names:find(L["Experience & instances"], 1, true),
			"Quality of Life tabs: " .. names)
	end
end
for _, c in ipairs(O.AllControls()) do
	assert(c.section ~= L["Hearth and travel"] and c.section ~= L["Minimap and coordinates"],
		"an emptied Quality of Life section is still there: " .. tostring(c.section))
end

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

-- 6. The new names read in Spanish (Core/Identity.lua).
local realGetLocale = _G.GetLocale
_G.GetLocale = function() return "esMX" end
local esNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", esNs)
_G.GetLocale = realGetLocale
for _, text in ipairs({ "Game interface (advanced)", "Experience & instances", "Flights and hearth",
	"Small conveniences: travel, invitations, merchants, bags, experience and instances." }) do
	assert(esNs.L[text] ~= text, "esMX translation missing: " .. text)
end

print("settings homes: checked")
print("OK")
os.exit(0)
