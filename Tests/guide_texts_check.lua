-- Every step text of the guides, and every guide text one language has, is in every language: Texts.lua, then what fills its gaps
-- (TextsFallback.lua, TextsExtra.lua). A translation only
-- names what every guide with that text declares (else the token itself would show). LEFT holds the texts a
-- language still shows in English: it may only go down.
-- Run with luajit Tests/guide_texts_check.lua
local LEFT = {}
local LOCALES = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }

local function toc(locale)
	local f = assert(io.open("addon/AzerothRoute_" .. locale .. "/AzerothRoute_" .. locale .. ".toc", "rb"))
	local s = f:read("*a"):gsub("\r", "")
	f:close()
	return s
end
local function pack(locale)
	local out = { pack = {}, guides = {}, any = {} }
	local seen = false
	_G.AzerothRoute = { RegisterGuideTexts = function(loc, id, t, fill)
		assert(loc == locale and id == "guides", locale .. ": registered as " .. tostring(loc))
		assert(seen == (fill == true), locale .. ": Texts.lua registers first, the rest only fill")
		seen = true
		for k, v in pairs(t.pack or {}) do out.pack[k] = out.pack[k] or v end
		for k, v in pairs(t.any or {}) do out.any[k] = out.any[k] or v end
		for id2, list in pairs(t.guides or {}) do
			out.guides[id2] = out.guides[id2] or {}
			for k, v in pairs(list) do out.guides[id2][k] = out.guides[id2][k] or v end
		end
	end }
	for file in toc(locale):gmatch("\n(Texts%w*%.lua)") do
		assert(loadfile("addon/AzerothRoute_" .. locale .. "/" .. file))()
	end
	return out
end
-- The names each guide declares, and the step texts the player reads (one of tokens alone needs no translation).
local declared, written = {}, {}
local function read(def)
	declared[def.id] = def.names or {}
	local list = {}
	local function add(text)
		if type(text) == "string" and text:gsub("{[^}]*}", ""):find("%a") then list[text] = true end
	end
	for _, step in ipairs(def.steps or {}) do
		add(step.title)
		add(step.note)
		for _, goal in ipairs(step.goals or {}) do
			add(goal.note)
			add(goal.text)
		end
	end
	written[def.id] = list
end
local quiet = setmetatable({ RegisterGuide = function(def) if type(def) == "table" and def.id then read(def) end end },
	{ __index = function() return function() end end })
for _, addon in ipairs({ "AzerothRoute_Guides", "AzerothRoute_Guides_Alliance", "AzerothRoute_Guides_Horde" }) do
	_G.AzerothRoute = quiet
	assert(loadfile("addon/" .. addon .. "/Guides.lua"))(addon, {})
end

local packs, all = {}, { guides = written, pack = {} }
for _, locale in ipairs(LOCALES) do
	local p = pack(locale)
	packs[locale] = p
	for k in pairs(p.pack) do all.pack[k] = true end
	for id, list in pairs(p.guides) do
		all.guides[id] = all.guides[id] or {}
		for k in pairs(list) do all.guides[id][k] = true end
	end
end
local failed = 0
for _, locale in ipairs(LOCALES) do
	local p, left, example, known = packs[locale], {}, nil, {}
	local function look(list, k)
		if not (list and list[k] or p.any[k]) then left[k] = true example = example or k end
	end
	for id, list in pairs(all.guides) do 
		for k in pairs(list) do
			look(p.guides[id], k)
			known[k] = known[k] or {}
			known[k][#known[k] + 1] = id
		end
	end
	for k in pairs(all.pack) do look(p.pack, k) known[k] = known[k] or {} end
	for k, v in pairs(p.any) do
		assert(known[k], locale .. ": no guide has the text: " .. k)
		for token in v:gmatch("{(%l+:%d+)}") do
			for _, id in ipairs(known[k]) do
				assert(declared[id] and declared[id][token], locale .. ": " .. id .. " has no name for " .. token .. " in: " .. v)
			end
		end
	end
	local n = 0
	for _ in pairs(left) do n = n + 1 end
	print(locale .. " guide texts left in English: " .. n)
	if n > (LEFT[locale] or 0) then
		failed = failed + 1
		print("  more than " .. (LEFT[locale] or 0) .. ", such as: " .. example)
	end
end
assert(failed == 0, failed .. " languages lack guide texts")

-- A text for every guide of the pack: read where the guide has none, and it never replaces one.
_G.GetLocale = function() return "koKR" end
_G.AzerothRoute = nil
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile("addon/AzerothRoute/Core/GuideTexts.lua"))("AzerothRoute", ns)
ns.RegisterGuideTexts("koKR", "p", { pack = { P = "pack" }, guides = { g = { T = "own" } } })
ns.RegisterGuideTexts("koKR", "p", { any = { T = "shared", U = "shared", P = "shared", Q = "shared" } }, true)
local def = { id = "g", pack = "p", title = "T", why = "U", steps = {} }
ns.GuideTexts.Prepare(def, false)
assert(def.title == "own" and def.why == "shared", "the guide's own text wins over the shared one")
assert(ns.GuideTexts.PackText("p", "P") == "pack" and ns.GuideTexts.PackText("p", "Q") == "shared", "and so does the pack's")
print("guide_texts_check: OK")
