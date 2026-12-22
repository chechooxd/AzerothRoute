-- The Spain client reads a guide text of the Latin American pack where its own has none
-- (AzerothRoute_esES/TextsFallback.lua, made by tools/locale/fill_spain.lua), and its own wins.
-- Run with luajit Tests/spanish_guides_check.lua
local function pack(path)
	local got
	_G.AzerothRoute = { RegisterGuideTexts = function(locale, id, t, fill) got = { locale = locale, id = id, t = t, fill = fill } end }
	assert(loadfile(path))()
	return assert(got, path .. " registers nothing")
end
local own = pack("addon/AzerothRoute_esES/Texts.lua")
local latin = pack("addon/AzerothRoute_esMX/Texts.lua")
local extra = pack("addon/AzerothRoute_esES/TextsFallback.lua")
assert(extra.locale == "esES" and extra.id == own.id and extra.fill == true, "the fallback only fills gaps")

local function tokens(s)
	local out = {}
	for token in s:gmatch("{%l+:%d+}") do out[#out + 1] = token end
	table.sort(out)
	return table.concat(out)
end
local texts, gaps = 0, 0
local function compare(where, mine, theirs, fallback)
	for english, words in pairs(theirs) do
		texts = texts + 1
		local filled = fallback and fallback[english]
		if mine and mine[english] then
			assert(not filled, where .. ": the fallback repeats a text the pack has: " .. english)
		else
			gaps = gaps + 1
			assert(filled, where .. " has no Spanish for: " .. english)
			assert(tokens(filled) == tokens(words), where .. ": the names changed in: " .. filled)
			assert(not filled:find("Reverenciad"), where .. ": the Spain client says Venerado: " .. filled)
		end
	end
end
compare("pack", own.t.pack, latin.t.pack, extra.t.pack)
for id, list in pairs(latin.t.guides) do compare(id, own.t.guides[id], list, extra.t.guides[id]) end
assert(texts > 11000 and gaps > 0, "nothing was compared")

-- The addon loads it after the pack's own texts.
local f = assert(io.open("addon/AzerothRoute_esES/AzerothRoute_esES.toc", "rb"))
local toc = f:read("*a")
f:close()
assert((toc:find("\nTexts.lua", 1, true) or 1e9) < (toc:find("\nTextsFallback.lua", 1, true) or 0), "the fallback loads after Texts.lua")

-- Registering with fill keeps what is there.
_G.GetLocale = function() return "esES" end
_G.AzerothRoute = nil
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile("addon/AzerothRoute/Core/GuideTexts.lua"))("AzerothRoute", ns)
assert(ns.RegisterGuideTexts("esES", "p", { pack = { A = "own", E = "same" }, guides = { g = { T = "own" } } }))
assert(ns.RegisterGuideTexts("esES", "p", { pack = { A = "other", B = "filled" }, guides = { g = { T = "other", U = "filled" }, h = { V = "filled" } } }, true))
assert(ns.GuideTexts.PackText("p", "A") == "own" and ns.GuideTexts.PackText("p", "B") == "filled", "fill adds and never replaces")
local def = { id = "g", pack = "p", title = "T", why = "U", steps = {} }
ns.GuideTexts.Prepare(def, false)
assert(def.title == "own" and def.why == "filled", "a guide shows its own text, then the filled one: " .. def.title .. " " .. def.why)
assert(ns.RegisterGuideTexts("esES", "p", { pack = { B = "new" } }))
assert(ns.GuideTexts.PackText("p", "A") == "A", "without fill a pack still replaces its texts")
print("spanish guides: " .. texts .. " texts, " .. gaps .. " filled from the Latin American pack")
