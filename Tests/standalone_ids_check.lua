-- Renamed ids (odd/tasks/standalone.md, T3a, S4): the house skin, the icon pack and the presets are "azeroth",
-- the experimental pack "azerothroute-experimental". What a player saved under the old ids loads under the new
-- ones (settings in use, every stored profile, guide progress and the guide in use), a profile string carrying
-- an old id imports, a lookup by an old id finds the thing, the migration run twice changes nothing and a value
-- it does not know is left as it is.
-- Run with luajit Tests/standalone_ids_check.lua [addon directory].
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

local failures = 0
local function check(ok, what)
	if not ok then
		failures = failures + 1
		print("FAIL: " .. what)
	end
end

local function copy(v)
	if type(v) ~= "table" then return v end
	local t = {}
	for k, x in pairs(v) do t[k] = copy(x) end
	return t
end
local function same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

local OLD_SKIN, NEW_SKIN = "pole" .. "star", "azeroth"
local OLD_PACK, NEW_PACK = "pole" .. "star-experimental", "azerothroute-experimental"
local OLD_GUIDE, NEW_GUIDE = OLD_PACK .. "/hyjal-1", NEW_PACK .. "/hyjal-1"
local OLD_DONE, NEW_DONE = OLD_PACK .. "/shendralas", NEW_PACK .. "/shendralas"

-- The files load, then the client hands over the saved variables, then ADDON_LOADED (as in the game).
local ns = {}
loadPack("AzerothRoute", ns)
_G.AzerothRouteDB = {
	schema = 1, welcomeSeen = 1, profileActive = "Default",
	settings = {
		ui = { skin = OLD_SKIN, skinVariants = { [OLD_SKIN] = "deep", marble = "veined" } },
		nav = { mapIcons = OLD_SKIN },
	},
	profiles = {
		Raid = { ui = { skin = OLD_SKIN }, nav = { mapIcons = OLD_SKIN } },
		Other = { ui = { skin = "mystery" }, nav = { mapIcons = "halo" } },
	},
	packs = { [OLD_PACK] = { on = true }, ["someone-else"] = { off = true } },
	recent = { [OLD_GUIDE] = { at = 12 }, [OLD_PACK] = 2 },
	notes = { "a star called " .. OLD_SKIN .. " stays as written" },
}
_G.AzerothRouteCharData = {
	schema = 1,
	tabs = { OLD_GUIDE, "forever/horde/orc-troll/01-durotar" }, activeTab = 1, guide = OLD_GUIDE,
	absentAt = { [OLD_GUIDE] = 2 },
	manual = { [OLD_GUIDE] = { ["1:1"] = true, ["2:1"] = true, ["3:2"] = true } },
	skipped = { [OLD_GUIDE] = { ["4:1"] = true } },
	pins = { [OLD_GUIDE] = { step = 4, done = 3 } },
	guideDone = { [OLD_DONE] = true },
	mystery = { ["mystery-pack/a"] = 1, text = "kept" },
}
mock:Fire("ADDON_LOADED", "AzerothRoute")

local db, char = _G.AzerothRouteDB, _G.AzerothRouteCharData

-- 1. The settings in use and every stored profile: the old skin id and icon pack are the new ones.
check(db.settings.ui.skin == NEW_SKIN, "saved skin in use migrated: " .. tostring(db.settings.ui.skin))
check(db.settings.nav.mapIcons == NEW_SKIN, "saved icon pack in use migrated: " .. tostring(db.settings.nav.mapIcons))
check(db.settings.ui.skinVariants[NEW_SKIN] == "deep" and db.settings.ui.skinVariants[OLD_SKIN] == nil,
	"the skin's variant pick follows it")
check(db.settings.ui.skinVariants.marble == "veined", "another skin's variant pick stays")
check(db.profiles.Raid.ui.skin == NEW_SKIN and db.profiles.Raid.nav.mapIcons == NEW_SKIN, "stored profile Raid migrated")
-- Unknown values are left alone.
check(db.profiles.Other.ui.skin == "mystery", "an unknown skin id is left alone: " .. tostring(db.profiles.Other.ui.skin))
check(db.profiles.Other.nav.mapIcons == "halo", "another icon pack is left alone")
check(db.notes[1] == "a star called " .. OLD_SKIN .. " stays as written", "free text is left alone")
check(db.packs["someone-else"] and db.packs["someone-else"].off == true, "another pack's state stays")

-- 2. Guide progress and the guide in use: under the new ids, with the same progress.
check(db.packs[OLD_PACK] == nil and db.packs[NEW_PACK] == nil and ns.Get("behavior.experimentalGuides") == true,
	"the pack's old switch, under its new id, folds into its setting (on)")
check(same(db.recent[NEW_GUIDE], { at = 12 }) and db.recent[NEW_PACK] == 2 and db.recent[OLD_GUIDE] == nil and db.recent[OLD_PACK] == nil,
	"an account table keyed by guide and pack ids is re-keyed")
check(char.guide == NEW_GUIDE, "the guide in use migrated: " .. tostring(char.guide))
check(char.tabs[1] == NEW_GUIDE and char.tabs[2] == "forever/horde/orc-troll/01-durotar", "the open tabs migrated")
check(char.absentAt[NEW_GUIDE] == 2 and char.absentAt[OLD_GUIDE] == nil, "an absent tab's place migrated")
check(same(char.manual[NEW_GUIDE], { ["1:1"] = true, ["2:1"] = true, ["3:2"] = true }) and char.manual[OLD_GUIDE] == nil,
	"the guide's check-offs are under the new id")
check(same(char.skipped[NEW_GUIDE], { ["4:1"] = true }), "the guide's skips are under the new id")
check(same(char.pins[NEW_GUIDE], { step = 4, done = 3 }), "the step the player looked at is under the new id")
check(char.guideDone[NEW_DONE] == true and char.guideDone[OLD_DONE] == nil, "a finished guide stays finished")
check(char.mystery["mystery-pack/a"] == 1 and char.mystery.text == "kept", "an unknown table is left alone")

-- 3. Twice is once: running the migration again changes nothing.
local Ids = ns.Ids
check(type(Ids) == "table" and type(Ids.MigrateSaved) == "function" and type(Ids.MigrateSettings) == "function",
	"ns.Ids.MigrateSaved / MigrateSettings exist")
if type(Ids) == "table" and Ids.MigrateSaved and Ids.MigrateSettings then
	local before, beforeChar = copy(db), copy(char)
	Ids.MigrateSaved(db, char)
	for _, t in pairs(db.profiles) do Ids.MigrateSettings(t) end
	Ids.MigrateSettings(db.settings)
	check(same(before, db), "the account's saved variables are the same after a second run")
	check(same(beforeChar, char), "the character's saved variables are the same after a second run")
	check(db.renamedIds == 1 and char.renamedIds == 1, "the saved variables are marked as walked")
	Ids.MigrateOnce(db, char)
	check(same(before, db) and same(beforeChar, char), "a second load changes nothing")
	-- Unknown values through the settings migration.
	local s = { ui = { skin = "mystery" }, nav = { mapIcons = "bare" }, other = { x = OLD_SKIN } }
	Ids.MigrateSettings(s)
	check(s.ui.skin == "mystery" and s.nav.mapIcons == "bare" and s.other.x == OLD_SKIN, "unknown settings left alone")
end

mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

-- 4. The skin draws: the house look under its new id, and the old id names it.
local Theme = ns.Theme
check(ns.Get("ui.skin") == NEW_SKIN, "ui.skin reads " .. NEW_SKIN)
check(Theme.SkinId() == NEW_SKIN, "the house skin is drawn: " .. tostring(Theme.SkinId()))
check(Theme.SkinKey() == NEW_SKIN, "its key is " .. NEW_SKIN .. ": " .. tostring(Theme.SkinKey()))
check(ns.GetDefault("ui.skin") == NEW_SKIN, "the default skin is " .. NEW_SKIN)
local offered = {}
for _, c in ipairs(Theme.SkinChoices()) do offered[c.value] = true end
check(offered[NEW_SKIN] and not offered[OLD_SKIN], "the picker offers " .. NEW_SKIN)
local info = Theme.SkinInfo(OLD_SKIN)
check(info and info.id == NEW_SKIN, "Theme.SkinInfo takes the old id as an alias")
check(Theme.PaletteFor(OLD_SKIN) ~= nil, "Theme.PaletteFor takes the old id as an alias")
local Pins = ns.Nav and ns.Nav.Pins or ns.Pins
if Pins and Pins.MedalPath then
	local path = Pins.MedalPath(NEW_SKIN)
	check(type(path) == "string" and path:find("medallion%-azeroth$") ~= nil, "the house medallion: " .. tostring(path))
	check(Pins.IconPack(OLD_SKIN) == NEW_SKIN, "the old icon pack id is an alias")
else
	check(false, "Pins.MedalPath reachable")
end
local media = io.open(root .. "/AzerothRoute/Media/Map/medallion-azeroth.tga", "rb")
check(media ~= nil, "Media/Map/medallion-azeroth.tga is shipped")
if media then media:close() end

-- 5. The guides: the experimental pack under its new id, found by the old one too, and the progress with it.
loadPack("AzerothRoute_Experimental", {})
mock:Fire("ADDON_LOADED", "AzerothRoute_Experimental")
mock:RunTimers(3)
local Guides = ns.Guides
check(Guides.Pack(NEW_PACK) ~= nil, "the experimental pack registers as " .. NEW_PACK)
local g = Guides.Get(NEW_GUIDE)
check(g ~= nil and g.id == NEW_GUIDE, "the experimental guide is " .. NEW_GUIDE)
check(g ~= nil and Guides.Get(OLD_GUIDE) == g, "Guides.Get takes the old guide id as an alias")
check(Guides.Pack(OLD_PACK) ~= nil and Guides.Pack(OLD_PACK) == Guides.Pack(NEW_PACK), "Guides.Pack takes the old pack id as an alias")
check(g ~= nil and Guides.IsExperimental(g), "the guide is still experimental")
check(same(ns.CharState().manual[NEW_GUIDE], { ["1:1"] = true, ["2:1"] = true, ["3:2"] = true }),
	"the guide's progress is there once it registers")

-- 6. A profile string from before, carrying the old ids, imports with the new ones. The client's encoder: base64
-- over a payload kept as it is (the mock has no zlib).
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
_G.C_EncodingUtil = {
	CompressString = function(s) return s end,
	DecompressString = function(s) return s end,
	EncodeBase64 = function(s)
		return ((s:gsub(".", function(c)
			local b, out = c:byte(), ""
			for i = 8, 1, -1 do out = out .. (b % 2 ^ i - b % 2 ^ (i - 1) > 0 and "1" or "0") end
			return out
		end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
			if #x < 6 then return "" end
			local c = 0
			for i = 1, 6 do c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0) end
			return B64:sub(c + 1, c + 1)
		end) .. ({ "", "==", "=" })[#s % 3 + 1])
	end,
	DecodeBase64 = function(s)
		s = s:gsub("[^" .. B64 .. "=]", "")
		return (s:gsub(".", function(x)
			if x == "=" then return "" end
			local r, f = "", (B64:find(x, 1, true) - 1)
			for i = 6, 1, -1 do r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0") end
			return r
		end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
			if #x ~= 8 then return "" end
			local c = 0
			for i = 1, 8 do c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0) end
			return string.char(c)
		end))
	end,
}
ns.UI.LoadOptions = function()
	if not ns.UI.Options then loadPack("AzerothRoute_Options", {}) end
	return true
end
local specs = {}
ns.Widgets.OnOptionsRegistered(function(spec) specs[#specs + 1] = spec end)
loadPack("AzerothRoute_Options", {})
local P = ns.Profiles
local text = P.Pack('{"format":1,"name":"Old","categories":["skin"],"migrations":["guideTextSize"],"settings":{"ui.skin":"'
	.. OLD_SKIN .. '","nav.mapIcons":"' .. OLD_SKIN .. '"}}')
check(type(text) == "string", "a profile string is packed")
local preview, why = P.Import(text)
check(preview ~= nil, "the old profile string imports: " .. tostring(why))
if preview then
	check(preview.settings["ui.skin"] == NEW_SKIN, "its skin reads " .. NEW_SKIN .. ": " .. tostring(preview.settings["ui.skin"]))
	check(preview.settings["nav.mapIcons"] == NEW_SKIN, "its icon pack reads " .. NEW_SKIN .. ": " .. tostring(preview.settings["nav.mapIcons"]))
	check(#preview.dropped == 0, "nothing of it dropped: " .. table.concat(preview.dropped, ", "))
	ns.Set("ui.skin", "marble")
	local ok = P.Apply(preview, P.Active())
	check(ok and ns.Get("ui.skin") == NEW_SKIN and Theme.SkinId() == NEW_SKIN, "applied, the house skin is drawn")
end

-- 7. The presets: each page's first preset (its defaults) is "azeroth", none is the old id.
local presetLists, firsts, stale = 0, 0, 0
for _, spec in ipairs(specs) do
	for _, c in ipairs(spec.controls or {}) do
		if type(c.presets) == "table" then
			presetLists = presetLists + 1
			if c.presets[1] and c.presets[1].value == NEW_SKIN then firsts = firsts + 1 end
			for _, p in ipairs(c.presets) do if p.value == OLD_SKIN then stale = stale + 1 end end
		end
	end
end
check(firsts >= 4, ("the Pins, Buttons, Toasts and Trackers presets lead with %s (%d of %d)"):format(NEW_SKIN, firsts, presetLists))
check(stale == 0, "no preset keeps the old id: " .. stale)

-- 8. The code: the old ids are named only where the aliases live (Core/Ids.lua).
local stray = {}
local list = io.popen('find "' .. root .. '" -name "*.lua" -o -name "*.toc" -o -name "*.xml"')
for path in list:lines() do
	if not path:find("/Core/Ids%.lua$") then
		local f = io.open(path, "rb")
		local n = 0
		for line in f:lines() do
			n = n + 1
			local code = line:gsub("%-%-.*$", "")
			if code:find(OLD_SKIN, 1, true) then stray[#stray + 1] = path .. ":" .. n end
		end
		f:close()
	end
end
list:close()
for i = 1, math.min(#stray, 15) do print("  stray old id: " .. stray[i]) end
check(#stray == 0, "no code names the old ids outside Core/Ids.lua: " .. #stray)

for _, e in ipairs(mock.errors) do print("  error: " .. e) end
check(#mock.errors == 0, "no errors: " .. #mock.errors)

if failures > 0 then
	print(("standalone_ids_check: %d failures"):format(failures))
	os.exit(1)
end
print("standalone_ids_check: OK")
