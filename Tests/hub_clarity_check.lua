-- The guide menu says what is where: every section named in the top bar, one count for a list, a
-- guide's steps counted as the player counts them, Home without repeats, one search hint, no "new"
-- badges on a fresh install, and an honest line about skipping the install.
package.path = "./?.lua;" .. package.path
local root = arg and arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "esES"
_G.C_AddOns = _G.C_AddOns or {}
local meta = C_AddOns.GetAddOnMetadata
C_AddOns.GetAddOnMetadata = function(name, field) if field == "Version" then return "1.0.0" end return meta and meta(name, field) end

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
loadPack("AzerothRoute_Options", {})
local W, L, B = ns.Widgets, ns.L, ns.Theme.Battlenet

-- 1. The top bar ------------------------------------------------------------
do
	local hub = W.Shell("AzerothRouteClarityHub", { title = "Hub", rail = true, headerSearch = true, scalePath = "ui.menuScale" })
	assert(rawget(hub, "psTopBar"), "the hub has its top bar")
	local items = {}
	for _, x in ipairs({ { "Guides", "Guías" }, { "Dungeons", "Mazmorras" }, { "Talents", "Talentos" }, { "Rares", "Mundo" }, { "Characters", "Personajes" } }) do
		items[#items + 1] = { key = x[1], label = x[2], icon = "guides" }
	end
	local foot = { { key = "Options", label = "Opciones", icon = "sliders" } }
	local width = 1120
	hub.GetWidth = function() return width end
	W.ShellRail(hub, items, foot, "Guides", function() end)
	hub.psTabProbe.GetStringWidth = function(self) return #(self:GetText() or "") * 8 end
	hub.psToolsW = 330
	local function draw(w, active)
		width = w
		W.ShellRail(hub, items, foot, active, function() end)
		local named, icons = 0, 0
		for i = 1, #items do
			local b = hub.railButtons[i]
			if (b.Label:GetText() or "") ~= "" and b.Label:IsShown() then named = named + 1 end
			if b.Icon:IsShown() then icons = icons + 1 end
		end
		return named, icons
	end
	local named, icons = draw(1600, "Guides")
	assert(named == 5 and icons == 5, "a wide bar shows names and icons")
	named, icons = draw(1120, "Guides")
	assert(named == 5 and icons == 0, "where both do not fit, the names stay: " .. named .. "/" .. icons)
	assert(draw(1120, "Rares") == 5, "whatever section is open")
	assert(hub.Wordmark:IsShown(), "the name stays while the tabs fit beside it")
	assert(draw(940, "Guides") == 5 and not hub.Wordmark:IsShown(), "then the addon's name gives its room")
	named, icons = draw(500, "Guides")
	assert(named == 1 and icons == 5 and hub.Wordmark:IsShown(), "in a tiny bar, the open section's name and icons")
	assert(hub.railButtons[#items + 1].Icon:IsShown(), "the foot's icon always shows")
end

-- 2. No "new" badges on a fresh install -------------------------------------
assert(ns.IsNewAccount(), "a fresh install in this check")
assert(ns.DB().optionsSince == "1.0.0", "the release a fresh install starts from is kept")
ns.UI.ShowOptions()
local O = ns.UI.Options
local function badges() local n = 0 for _, p in ipairs(O.Pages()) do n = n + O.PageNew(p.key) end return n end
assert(badges() == 0, "nothing is new to a new player: " .. badges())
ns.DB().optionsSince = nil
assert(badges() > 0, "a player from before still sees what is new")
ns.DB().optionsSince = "1.0.0"

-- 3. Counts -----------------------------------------------------------------
do
	local R, RV = ns.Rares, ns.UI.RaresSection
	local recs = { rare = { [1] = 1, [2] = 1, [3] = 0 }, treasure = { [7] = 1, [8] = 0 } }
	local codex, list, info = R.Codex, R.ListOf, R.Info
	R.Codex = function() return { Each = function(kind, fn) for id in pairs(recs[kind]) do fn(id) end end } end
	R.Info = function(kind, id) return { id = id, name = "R" .. id, spawns = recs[kind][id] > 0 and { { map = 1424 } } or {} } end
	local cache = {}
	R.ListOf = function(kind)
		if not cache[kind] then
			cache[kind] = {}
			for id, n in pairs(recs[kind]) do if n > 0 then table.insert(cache[kind], R.Info(kind, id)) end end
		end
		return cache[kind]
	end
	local nav = RV.Nav()
	assert(nav[1].count == 3, "rares: the ones in the list, those with no place on a map too: " .. tostring(nav[1].count))
	assert(nav[2].count == 1, "treasures: only the ones the list shows: " .. tostring(nav[2].count))
	local sub = RV.Subtitle()
	assert(sub:find(L["%d rares"]:format(3), 1, true) and sub:find(L["1 treasure"], 1, true), "the title says the same: " .. sub)
	R.Codex, R.ListOf, R.Info = codex, list, info
end

-- 4. A guide's steps, and Home ------------------------------------------------
do
	local G, E, P = ns.Guides, ns.Engine, ns.UI.Picker
	local getG, total = G.Get, E.StepTotalOf
	G.Get = function() return { steps = { {}, {}, {} } } end
	E.StepTotalOf = function() return 2 end
	assert(P.StepCount({ id = "x", stepCount = 3 }) == 2, "steps as the player counts them")
	G.Get = function() return nil end
	assert(P.StepCount({ id = "x", stepCount = 3 }) == 3, "the guide's own count when it can't be read")
	G.Get, E.StepTotalOf = getG, total

	local sugg = G.Suggestions
	G.Suggestions = function() return { "a", "b" } end
	local byId = { a = { id = "a" }, b = { id = "b" } }
	local out = P.SuggestionsFor(byId, { { guideId = "a" } }, { a = 1 })
	assert(#out == 1 and out[1].id == "b", "a guide under Continue is not suggested again")
	G.Suggestions = sugg
end

-- 5. Texts --------------------------------------------------------------------
for _, key in ipairs({ "Your choices apply at once. Skip install keeps what you have picked so far.",
	"What you pick shows here: where to get it, best for you first." }) do
	for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local f = assert(io.open(root .. "/AzerothRoute_" .. loc .. "/Interface.lua", "rb")); local src = f:read("*a"); f:close()
		assert(src:find('L["' .. key .. '"] = "', 1, true), loc .. " lacks: " .. key)
	end
end

-- 6. The search box in Lookup: big, over its results; in the bar everywhere else --------
do
	local P = ns.UI.Picker
	ns.UI.ShowPicker()
	local win, box = P.frame, P.search
	local width, height, rel
	local setW, setH, setP = box.SetWidth, box.SetHeight, box.SetPoint
	box.SetWidth = function(self, w) width = w return setW(self, w) end
	box.SetHeight = function(self, h) height = h return setH(self, h) end
	box.SetPoint = function(self, point, to, ...) rel = to return setP(self, point, to, ...) end
	-- The mock keeps no frame levels.
	local start = box:GetFrameLevel()
	local level = start
	box.SetFrameLevel = function(_, n) level = n end
	box.GetFrameLevel = function() return level end
	-- The section at the width the client gives it (the mock measures no layout).
	local host = CreateFrame("Frame", nil, win)
	host.GetWidth = function() return 878 end
	ns.UI.Lookup.Build(host, win)
	P.ShowSection("Talents")
	P.ShowSection("Lookup")
	local root = ns.UI.Lookup.root
	assert(rel == root and width >= 400 and height >= 36, "a big box over the results: " .. tostring(width) .. "x" .. tostring(height))
	assert(level > root:GetFrameLevel(), "above the section it sits on")
	win.HeaderTools.Place()
	assert(rel == root and width >= 400, "placing the bar's tools again leaves it there")
	P.ShowSection("Talents")
	assert(rel ~= root and width == 160 and height == 30, "back in the bar in another section: " .. tostring(width))
	assert(level == start, "at its own level")
	P.ShowSection("Lookup")
	P.ShowSection(nil)
	assert(rel ~= root and width == 160, "and in the guide list")
	win:Hide()
end

assert(#mock.errors == 0, table.concat(mock.errors, " | "))
print("hub_clarity_check: named sections, one count per list, Home without repeats, no badges on a fresh install")
