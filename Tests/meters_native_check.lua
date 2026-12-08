-- The Meters page turns the game's own damage meter on and off (CVar damageMeterEnabled), the same switch as in
-- the game's settings, above the rows that style it.
-- Run with luajit Tests/meters_native_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
local cv = { damageMeterEnabled = "0" }
local writes = 0
_G.C_CVar = {
	GetCVar = function(n) return cv[n] end,
	SetCVar = function(n, v) cv[n] = tostring(v) writes = writes + 1 return true end,
}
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

-- 1. The row stands first on the Meters page, before the styling.
local row, first
for _, c in ipairs(O.AllControls()) do
	if c.page.name == L["Meters"] and not rawget(c, "psOwner") then
		first = first or c
		if c.label == L["Show Blizzard damage meter"] then row = c end
	end
end
assert(row and row.kind == "toggle", "the Meters page has no Show Blizzard damage meter row")
assert(first == row, "the native meter's switch must come first on the Meters page")
assert(row.help and row.help:find("game's settings", 1, true), "its help must say it is the game's own switch")

-- 2. It reads and writes the game's CVar.
assert(row.get() == false, "the native meter reads off while damageMeterEnabled is 0")
row.set(true)
assert(cv.damageMeterEnabled == "1" and row.get() == true, "switching it on sets damageMeterEnabled to 1")
row.set(false)
assert(cv.damageMeterEnabled == "0" and row.get() == false, "switching it off sets damageMeterEnabled to 0")

-- 3. A reset of the page (set(nil)) leaves the game's own setting as it is.
cv.damageMeterEnabled = "1"
writes = 0
row.set(nil)
assert(writes == 0 and cv.damageMeterEnabled == "1", "a reset must not change the game's damage meter")

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("meters native: checked")
print("OK")
os.exit(0)
