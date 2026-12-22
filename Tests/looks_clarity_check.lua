-- The Chat page dims what does nothing while its master switch is off and says which switch to turn
-- on; the Tooltips page speaks the client's language in its part names, notes and auction sample.
package.path = "./?.lua;" .. package.path
local root = arg and arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "esES"

local function loadPack(name, namespace)
	local function loadManifest(path)
		local f = assert(io.open(path, "rb")); local c = f:read("*a"); f:close()
		local dir, entries = path:match("^(.*/)"), {}
		if path:sub(-4) == ".toc" then
			for list in c:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for v in list:gmatch("[%w_]+") do mock.saved[v] = true end
			end
			for line in c:gmatch("[^\r\n]+") do
				local e = not line:match("^%s*#") and line:match("^%s*(%S.-)%s*$")
				if e then entries[#entries + 1] = e end
			end
		else
			for tag, e in c:gmatch('<(%a+) file="([^"]+)"') do
				if tag == "Script" or tag == "Include" then entries[#entries + 1] = e end
			end
		end
		for _, e in ipairs(entries) do
			local p = dir .. e:gsub("\\", "/")
			if p:sub(-4) == ".lua" then assert(loadfile(p))(name, namespace)
			elseif p:sub(-4) == ".xml" then loadManifest(p) end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end

local ns = {}
loadPack("AzerothRoute", ns)
loadPack("AzerothRoute_esES", {})
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
ns.UI.LoadOptions = function() return true end
-- The specs, as the pages register them.
local specs, register = {}, ns.RegisterOptions
ns.RegisterOptions = function(spec, ...)
	specs[#specs + 1] = spec
	return register(spec, ...)
end
loadPack("AzerothRoute_Options", {})

-- Chat ----------------------------------------------------------------------
local seen = 0
for _, on in ipairs({ false, true }) do
	ns.Set("chat.enabled", on)
	for _, spec in ipairs(specs) do
		for _, c in ipairs(spec.key == "chat" and spec.controls or {}) do
			if c.key ~= "chat.enabled" then
				seen = seen + 1
				assert(c.disabled, c.key .. " depends on the chat's switch")
				assert(c.disabled() == not on, c.key .. " is off exactly while the chat's switch is")
				local why = ns.UI.Options.WhyOff(c)
				if on then assert(why == nil)
				else assert(why and why:find(ns.L["Style chat window"], 1, true), c.key .. " says what to turn on") end
			end
		end
	end
end
assert(seen == 14, "every chat setting but the switch is checked, got " .. seen)

-- Tooltips ------------------------------------------------------------------
ns.RunCommand("tooltips")
local TS = assert(ns.UI.TooltipStudio)
local v = assert(TS.view)
TS.SelectCategory("item")
TS.SelectPart("title")
v.Refresh()
assert(v.HintText:GetText():find("Nombre del objeto", 1, true), "the part's name is translated: " .. v.HintText:GetText())
assert(v.PartRows.PartNote:GetText() == "Color de calidad, salvo que se elija otro.", tostring(v.PartRows.PartNote:GetText()))
local model = ns.UI.TooltipSamples.byKey.item.samples[1].build()
for _, r in ipairs(model.arAuction) do
	assert(r.left ~= "Min Buyout" and r.left ~= "Market Value (14d)", "the auction sample shows the real rows: " .. r.left)
end
assert(v.EnableBtn.Track, "the page's on/off is a switch, not one more tab")

-- Resetting tooltip styles asks first ----------------------------------------
do
	local TT = ns.TT
	local calls = {}
	local all, part, kind = TT.resetStyles, TT.resetElement, TT.resetTooltipStyles
	TT.resetStyles = function() calls[#calls + 1] = "all" end
	TT.resetElement = function(k) calls[#calls + 1] = "part " .. k end
	TT.resetTooltipStyles = function(k) calls[#calls + 1] = "type " .. k end
	TS.SelectCategory("item")
	TS.SelectPart("title")
	v.Refresh()
	for _, x in ipairs({ { v.ResetAllBtn, "all" }, { v.ResetPartBtn, "part title" }, { v.ResetTypeBtn, "type item" } }) do
		local b, before = x[1], x[1].Label:GetText()
		b:Click()
		assert(#calls == 0, "one click resets nothing: " .. tostring(calls[1]))
		assert(b.Label:GetText() == ns.L["Click again to confirm"], "the button asks: " .. tostring(b.Label:GetText()))
		b:Click()
		assert(#calls == 1 and calls[1] == x[2], "the second click resets: " .. tostring(calls[1]))
		assert(b.Label:GetText() == before, "and the button reads as before")
		calls = {}
	end
	v.ResetTypeBtn:Click()
	TS.SelectCategory("unit")
	v.ResetTypeBtn:Click()
	assert(#calls == 0, "picking another type meanwhile cancels: " .. tostring(calls[1]))
	mock:RunTimers(5)
	TT.resetStyles, TT.resetElement, TT.resetTooltipStyles = all, part, kind
end

-- The samples speak the client's language ------------------------------------
do
	local Samples = ns.UI.TooltipSamples
	local gear = Samples.model("item", 1)
	assert(gear.name == ns.Names.Item(19019), "the game's own name: " .. gear.name)
	assert(gear.primary[1].left == "+14 Agilidad" and gear.weaponSpeed == "Velocidad 1.90", "stats: " .. gear.primary[1].left)
	assert(gear.equipEffects[1].left:find("300", 1, true) and not gear.equipEffects[1].left:find("Chance", 1, true), "effects")
	local set = Samples.model("item", 3)
	assert(set.id == 22425 and set.name == ns.Names.Item(22425), "the set piece has its own id")
	-- No English left but proper names, in every language.
	local PROPER = { Afrasiabi = 1, Jaina = 1, Uther = 1, Krakthok = 1, ["Gul'dan"] = 1, Rexxar = 1, ["Kel'Thuzad"] = 1,
		["Silver Hand"] = 1, ["Knights of the Silver Hand"] = 1, Naxxramas = 1, Orgrimmar = 1, GearScore = 1, BiS = 1, PvP = 1, ["2 min"] = 1 }
	local missing = {}
	for _, text in ipairs(Samples.Untranslated()) do if not PROPER[text] then missing[#missing + 1] = text end end
	assert(#missing == 0, "still English: " .. table.concat(missing, " | "))
	for key, row in pairs(Samples.Words) do
		local n = select(2, key:gsub("#", ""))
		for _, loc in ipairs({ "deDE", "esES", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
			assert(row[loc] and row[loc] ~= "", loc .. " lacks " .. key)
			assert(select(2, row[loc]:gsub("#", "")) == n, loc .. " loses a number in " .. key)
			assert(select(2, row[loc]:gsub("%%s", "")) == select(2, key:gsub("%%s", "")), loc .. " loses a name in " .. key)
		end
	end
end

-- Small words ------------------------------------------------------------------
for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
	local f = assert(io.open(root .. "/AzerothRoute_" .. loc .. "/Interface.lua", "rb")); local src = f:read("*a"); f:close()
	for _, key in ipairs({ "1 done", "Just now", "The game's own frames", "Turns AzerothRoute's frames off: the game shows its own." }) do
		assert(src:find('L["' .. key .. '"] = "', 1, true), loc .. " lacks: " .. key)
	end
end
assert(ns.L["1 done"] == "1 hecho")

-- Unit frames: the default look is no AzerothRoute frame at all, and says so ----
do
	local cards
	for _, spec in ipairs(specs) do
		for _, c in ipairs(spec.key == "unitframes" and spec.controls or {}) do
			if c.presets and c.presets[1].value == "default" then cards = c end
		end
	end
	assert(cards, "the frame styles")
	local default, clean = cards.presets[1], cards.presets[2]
	ns.UI.Options.ApplyPreset(cards.presets, "default")
	for _, k in ipairs({ "main", "party", "boss", "raid", "castBar" }) do
		assert(not ns.Get("unitFrames." .. k .. "Enabled"), k .. " is off by default")
	end
	assert(ns.UI.Options.PresetSummary(default) == ns.L["Turns AzerothRoute's frames off: the game shows its own."], "its tip says so")
	local function texts(p)
		local art = CreateFrame("Frame")
		local make, found = art.CreateFontString, nil
		art.CreateFontString = function(self, ...)
			local t = make(self, ...)
			local set = t.SetText
			t.SetText = function(me, text) found = text return set(me, text) end
			return t
		end
		p.draw(art)
		return found
	end
	assert(texts(default) == ns.L["The game's own frames"], "its picture is not AzerothRoute's frame")
	assert(texts(clean) == nil, "Forever Clean keeps its picture")
	-- The samples are the player's own frame and a target named in the client's language.
	local UFS = ns.UnitFrameSkin
	local apply, samples = UFS.ApplySample, {}
	UFS.ApplySample = function(view, sample) samples[#samples + 1] = sample return apply(view, sample) end
	texts(clean)
	local me = ns.Compat.UnitFullName("player")
	assert(samples[1].name and me:find(samples[1].name, 1, true) and samples[1].level == 60,
		"a card shows the player: " .. tostring(samples[1].name) .. " " .. tostring(samples[1].level))
	samples = {}
	ns.Set("unitFrames.fullNames", true)
	for _, spec in ipairs(specs) do
		if spec.key == "unitframes" and spec.preview then spec.preview(CreateFrame("Frame")) end
	end
	assert(samples[2].name == ns.Names.Npc(240), "the target's name is translated: " .. tostring(samples[2].name))
	UFS.ApplySample = apply
end

assert(#mock.errors == 0, table.concat(mock.errors, " | "))
print("looks_clarity_check: Chat dependents dimmed with a reason, Tooltips page in the client's language")
