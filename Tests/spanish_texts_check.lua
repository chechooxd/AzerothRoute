-- Every text the core and the settings show has a Spanish translation, in both Spanish clients. Loads the
-- addon as a Spanish client does and looks up each L["..."] of the source. The tooltips module
-- keeps its own tables (Tooltips/Locales), looked up as its files do.
-- Run with luajit Tests/spanish_texts_check.lua
local root = "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "esES"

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

-- The keys, from the files each manifest loads.
local function read(path)
	local f = assert(io.open(path, "rb"), path)
	local s = f:read("*a")
	f:close()
	return s
end
local keys, tipKeys = {}, {}
local function scan(path)
	local dir, content = path:match("^(.*/)"), read(path)
	local function take(entry)
		local child = dir .. entry:gsub("\\", "/")
		if child:find("/Tooltips/Locales/", 1, true) then return end
		local into = child:find("/Tooltips/", 1, true) and tipKeys or keys
		if child:sub(-4) == ".xml" then return scan(child) end
		if child:sub(-4) ~= ".lua" then return end
		for key in read(child):gmatch('%f[%w_]L%["([^"\n]*)"%]%s*[^%s=]') do
			key = key:gsub("\\n", "\n")
			if key:find("%a%a%a") and not key:find("\\", 1, true) then into[key] = into[key] or child end
		end
	end
	if path:sub(-4) == ".toc" then
		for line in content:gmatch("[^\r\n]+") do
			local entry = not line:match("^%s*#") and line:match("^%s*(%S.-)%s*$")
			if entry then take(entry) end
		end
	else
		for _, entry in content:gmatch('<(%a+) file="([^"]+)"') do take(entry) end
	end
end
scan("addon/AzerothRoute/AzerothRoute.toc")
scan("addon/AzerothRoute_Options/AzerothRoute_Options.toc")

local ns = {}
_G.__AR_TEST_NS = ns
loadPack("AzerothRoute")
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
_G.__AR_TEST_NS = {}
loadPack("AzerothRoute_Options")
_G.__AR_TEST_NS = nil

local core = {}
for key in pairs(keys) do core[key] = rawget(ns.L, key) end

local total, missing, tips = 0, {}, 0
for _, locale in ipairs({ "esES", "esMX" }) do
	local words = {}
	local owner = _G.AzerothRoute
	_G.GetLocale = function() return locale end
	_G.AzerothRoute = { L = words }
	assert(loadfile("addon/AzerothRoute_" .. locale .. "/Interface.lua"))("AzerothRoute_" .. locale, {})
	_G.AzerothRoute = owner
	local tip = setmetatable({}, { __index = function(_, key) return words[key] or rawget(ns.L, key) end })
	local module = setmetatable({ L = tip, Locale = setmetatable({}, { __index = function(t, k) t[k] = {} return t[k] end }) }, { __index = ns.TT })
	assert(loadfile("addon/AzerothRoute/Tooltips/Locales/" .. locale .. ".lua"))("AzerothRoute", { TT = module })
	for key, file in pairs(tipKeys) do
		tips = tips + 1
		if not tip[key] then missing[#missing + 1] = locale .. " " .. file:match("[^/]*$") .. ": " .. key end
	end
	for key, file in pairs(keys) do
		total = total + 1
		local text = words[key] or core[key]
		if not text then
			missing[#missing + 1] = locale .. " " .. file:match("[^/]*$") .. ": " .. key
		elseif not key:find("%%%d%$") and not text:find("%%%d%$") then
			local a, b = {}, {}
			for f in key:gsub("%%%%", ""):gmatch("%%[%d%.]*[dsf]") do a[#a + 1] = f end
			for f in text:gsub("%%%%", ""):gmatch("%%[%d%.]*[dsf]") do b[#b + 1] = f end
			assert(table.concat(a) == table.concat(b), locale .. ": the values changed in: " .. text .. " <- " .. key)
		end
	end
end
assert(total > 6000 and tips > 200, "the source was not read: " .. total .. ", tooltips " .. tips)
table.sort(missing)
for i = 1, math.min(150, #missing) do print(missing[i]) end
assert(#missing == 0, #missing .. " texts are not in Spanish")
print("spanish texts: " .. total + tips .. " looked up, all translated")
