-- Every text of the flight games (Games/*.lua, Maps/Arcade.lua) has its translation in all the client
-- languages. The games read their names, summaries and keys while the core loads, before a language pack
-- does, so those words must come from the core (Core/Identity.lua, Games/Locales.lua).
-- Run with luajit Tests/games_locale_check.lua
local function read(path)
	local f = assert(io.open(path, "rb"), path)
	local s = f:read("*a")
	f:close()
	return s
end

local CORE = "addon/AzerothRoute/"
local NAMES = { ["Rune Fall"] = true, ["Sky Patrol"] = true, ["Gem Bazaar"] = true } -- the same in every language
local keys = {}
for _, file in ipairs({ "Games/Host", "Games/RuneFall", "Games/SkyPatrol", "Games/GemBazaar", "Maps/Arcade" }) do
	for key in read(CORE .. file .. ".lua"):gmatch('L%["([^"]+)"%]') do keys[key] = file end
end
local offer
for key in read("addon/AzerothRoute_Options/Maps/Options.lua"):gmatch('L%["([^"]+)"%]') do
	if key:find("light games", 1, true) then offer = key end
end
keys[assert(offer, "the setting's help is gone")] = "Options"
keys["Offer a game on long flights"] = "Options"

local function count(s, what) return select(2, s:gsub(what, "")) end
local function formats(s)
	local out = {}
	for f in s:gmatch("%%[ds]") do out[#out + 1] = f end
	return table.concat(out)
end

local missing = {}
for _, locale in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	_G.GetLocale = function() return locale end
	local words = {}
	assert(loadfile(CORE .. "Core/Identity.lua"))("AzerothRoute", { L = words })
	assert(loadfile(CORE .. "Games/Locales.lua"))("AzerothRoute", { L = words })
	local pack = read("addon/AzerothRoute_" .. locale .. "/Interface.lua")
	for key, file in pairs(keys) do
		local text = rawget(words, key)
		if not NAMES[key] and not text and not pack:find('\nL["' .. key .. '"] = "', 1, true) then
			missing[#missing + 1] = locale .. " " .. file .. ": " .. key
		elseif text then
			assert(text ~= "" and formats(text) == formats(key), locale .. ": the numbers changed in: " .. text)
			assert(count(text, "   ") == count(key, "   "), locale .. ": the actions are not split alike: " .. text)
		end
	end
	for _, key in ipairs({ "Space or click to start", "Arrows or A/D: fly   Space: throw" }) do
		if not rawget(words, key) then missing[#missing + 1] = locale .. " not in the core: " .. key end
	end
end
table.sort(missing)
assert(#missing == 0, #missing .. " missing, first: " .. table.concat(missing, "; ", 1, math.min(3, #missing)))
print("games locale: every text in nine languages")
