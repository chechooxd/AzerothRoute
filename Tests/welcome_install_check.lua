-- Exercise AzerothRoute's in-game Setup Wizard (UI/Welcome.lua) across all
-- recently integrated features: ObjectGlow, LootSparkles, FlightArcade,
-- built-in Skins grouping (Classic/Marble/Terminal), and the Interface page
-- (UnitFrames, Cleaner Chat, Native Damage Meter).
-- Run with luajit Tests/welcome_install_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "esES"

local cv = {
	SoftTargetInteract = "1",
	SoftTargetIconGameObject = "0",
	SoftTargetNameplateInteract = "0",
	SoftTargetInteractRange = "10",
	graphicsOutlineMode = "2",
	outlineModeShowLootEffectWhenDisabled = "0",
}
_G.C_CVar = {
	GetCVar = function(name) return cv[name] end,
	SetCVar = function(name, value) cv[name] = tostring(value) return true end,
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

_G.AzerothRouteDB = { welcomeSeen = 1 }
local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

local UI = assert(ns.UI, "ns.UI missing")
local WEL = assert(UI.Welcome, "UI.Welcome missing")
local L = assert(ns.L, "ns.L missing")

-- Allow UI.LoadOptions to load AzerothRoute_Options synchronously in headless test.
UI.LoadOptions = function()
	if not UI.Options then loadPack("AzerothRoute_Options", {}) end
	return true
end

-- 0. Alt-character auto-login flow (account welcomeSeen=1, new char -> full=false):
-- hides questing toggles and interface page.
assert(WEL.IsShown(), "alt character with char welcomeSeen=0 should auto-open Welcome")
local F = assert(WEL.frame, "Welcome frame missing")
local altPages = {}
local guard = 0
while true do
	guard = guard + 1
	assert(guard <= 10, "infinite loop on alt Welcome flow")
	local key, at, count = WEL.Page()
	altPages[#altPages + 1] = key
	if key == "questing" then
		assert(not F.ObjectGlow:IsShown(), "ObjectGlow should stay hidden in alt-character short flow")
		assert(not F.LootSparkles:IsShown(), "LootSparkles should stay hidden in alt-character short flow")
	end
	if at >= count then break end
	F.Next:Click("LeftButton")
end
for _, key in ipairs(altPages) do
	assert(key ~= "interface", "interface page should not appear in alt-character short flow")
end
WEL.Hide()

-- 1. Open full installer flow and verify ordered pages.
WEL.Show()
assert(F:IsShown(), "Welcome frame should be shown")

local seenPages = {}
guard = 0
while true do
	guard = guard + 1
	assert(guard <= 20, "infinite loop navigating Welcome pages")
	local key, at, count, title = WEL.Page()
	assert(key, "page key missing")
	assert(type(title) == "string" and title ~= "", "page title missing for " .. tostring(key))
	assert(F:GetHeight() > 0, "Welcome frame height should be positive on " .. key)
	seenPages[#seenPages + 1] = { key = key, at = at, count = count }
	if at >= count then break end
	F.Next:Click("LeftButton")
end

local expectedOrder = { "welcome", "questing", "targeting", "route", "look", "interface", "finish" }
if #seenPages == 8 then
	expectedOrder = { "welcome", "questing", "targeting", "groups", "route", "look", "interface", "finish" }
end
assert(#seenPages == #expectedOrder, "expected " .. #expectedOrder .. " pages, got " .. #seenPages)
for i, exp in ipairs(expectedOrder) do
	assert(seenPages[i].key == exp, ("page %d: expected %s, got %s"):format(i, exp, tostring(seenPages[i].key)))
	assert(seenPages[i].at == i and seenPages[i].count == #expectedOrder, "step counter mismatch on " .. exp)
end

-- 2. Questing page: World Object Glow and Loot Sparkles toggles.
WEL.Show("questing")
assert((WEL.Page()) == "questing", "should be on questing page")
assert(F.ObjectGlow and F.ObjectGlow:IsShown(), "F.ObjectGlow should be shown on questing")
assert(F.LootSparkles and F.LootSparkles:IsShown(), "F.LootSparkles should be shown on questing")
assert(ns.Get("qol.objectGlow") == false, "qol.objectGlow default should be false")
assert(ns.Get("qol.lootSparkles") == true, "qol.lootSparkles default should be true")
F.ObjectGlow:Click("LeftButton")
assert(ns.Get("qol.objectGlow") == true, "clicking F.ObjectGlow should toggle qol.objectGlow to true")
F.ObjectGlow:Click("LeftButton")
assert(ns.Get("qol.objectGlow") == false, "clicking F.ObjectGlow again should restore false")
F.LootSparkles:Click("LeftButton")
assert(ns.Get("qol.lootSparkles") == false, "clicking F.LootSparkles should toggle qol.lootSparkles to false")
F.LootSparkles:Click("LeftButton")
assert(ns.Get("qol.lootSparkles") == true, "clicking F.LootSparkles again should restore true")

-- 3. Route page: Flight Arcade toggle.
WEL.Show("route")
assert((WEL.Page()) == "route", "should be on route page")
assert(F.FlightArcade and F.FlightArcade:IsShown(), "F.FlightArcade should be shown on route")
assert(ns.Get("maps.flightArcade") == true, "maps.flightArcade default should be true")
F.FlightArcade:Click("LeftButton")
assert(ns.Get("maps.flightArcade") == false, "clicking F.FlightArcade should toggle maps.flightArcade to false")
F.FlightArcade:Click("LeftButton")
assert(ns.Get("maps.flightArcade") == true, "clicking F.FlightArcade again should restore true")

-- 4. Look page: AzerothRoute built-in skins grouped under Built in; More looks hidden when no external skin addon exists.
WEL.Show("look")
assert((WEL.Page()) == "look", "should be on look page")
local lookBody = F.pages.look.Body
assert(lookBody.BuiltTitle:IsShown(), "BuiltTitle should be shown")
assert(not lookBody.AddonTitle:IsShown(), "AddonTitle should be hidden when no external skin addons exist")
assert(lookBody.AddonTitle:GetText() == L["More looks"], "AddonTitle should use localized 'More looks'")

local visibleSkins = {}
for _, r in ipairs(F.Skins or {}) do
	if r:IsShown() and r.psLook then visibleSkins[r.psLook] = r end
end
for _, id in ipairs({ "polestar", "classicwow", "marble", "terminal" }) do
	assert(visibleSkins[id], "skin card missing for " .. id)
end
visibleSkins.terminal:Click("LeftButton")
assert(ns.Get("ui.skin") == "terminal", "clicking terminal card should set ui.skin to terminal")
visibleSkins.polestar:Click("LeftButton")
assert(ns.Get("ui.skin") == "polestar", "clicking polestar card should set ui.skin to polestar")

-- 5. Interface page: Unit frames, style cards, Cleaner Chat, Damage Meter skin.
WEL.Show("interface")
assert((WEL.Page()) == "interface", "should be on interface page")
local toggles = {
	{ row = F.UnitFramesMain, key = "unitFrames.mainEnabled" },
	{ row = F.UnitFramesParty, key = "unitFrames.partyEnabled" },
	{ row = F.UnitFramesCastBar, key = "unitFrames.castBarEnabled" },
	{ row = F.ChatStyle, key = "chat.enabled" },
	{ row = F.MetersStyle, key = "meters.enabled" },
}
for _, item in ipairs(toggles) do
	assert(item.row and item.row:IsShown(), item.key .. " toggle row should be shown")
	local before = ns.Get(item.key) and true or false
	item.row:Click("LeftButton")
	assert((ns.Get(item.key) and true or false) == (not before), item.key .. " should toggle live")
	item.row:Click("LeftButton")
	assert((ns.Get(item.key) and true or false) == before, item.key .. " should toggle back live")
end

assert(F.UnitFrameStyle and #F.UnitFrameStyle.cards == 3, "UnitFrameStyle should have 3 cards")
local styleByVal = {}
for _, card in ipairs(F.UnitFrameStyle.cards) do
	assert(card:IsShown(), "style card should be shown")
	styleByVal[card.psValue] = card
end
for _, st in ipairs({ "flare", "addon", "forever" }) do
	assert(styleByVal[st], "missing unit frame style card: " .. st)
	styleByVal[st]:Click("LeftButton")
	assert(ns.Get("unitFrames.style") == st, "unitFrames.style should update live to " .. st)
	assert(styleByVal[st].psSelected == true, "clicked style card should repaint as selected: " .. st)
end

-- 6. Localization check for all 9 non-English locales on new Identity strings.
local expectedKeys = {
	"Interface",
	"Optional AzerothRoute frames and skins for your game interface.",
	"Make world objects glow",
	"Highlights nearby quest objects, herbs and ore veins when you face them.",
	"Quest item loot sparkles",
	"Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off.",
	"Offer a game on long flights",
	"Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade.",
	"More looks",
}
local origGetLocale = _G.GetLocale
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local tempL = {}
	_G.GetLocale = function() return loc end
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = tempL })
	for _, k in ipairs(expectedKeys) do
		assert(type(tempL[k]) == "string" and tempL[k] ~= "", ("missing %s translation for %q"):format(loc, k))
	end
end
_G.GetLocale = origGetLocale

-- 8. Fork mirror & patches consistency check.
local function readAll(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end
assert(readAll("addon/AzerothRoute/Core/Identity.lua") == readAll("tools/fork/files/Core/Identity.lua"),
	"addon/AzerothRoute/Core/Identity.lua and tools/fork/files/Core/Identity.lua must match byte-for-byte")
assert(loadfile("tools/fork/patches.lua"), "tools/fork/patches.lua failed to compile")

-- 9. No Polestar website or Discord URL in UI/WhatsNew or Core/Init.
assert(ns.DiscordURL == "", "ns.DiscordURL should be empty, got " .. tostring(ns.DiscordURL))
local WN = assert(UI.WhatsNew, "UI.WhatsNew missing")
WN.Show()
local wf = assert(WN.frame, "WhatsNew frame missing")
assert(not wf.Site:IsShown(), "WhatsNew Site footer should be hidden")
assert((wf.Site:GetText() or "") == "", "WhatsNew Site text should be empty")
WN.Hide()
for _, rel in ipairs({ "AzerothRoute/UI/WhatsNew.lua", "AzerothRoute/Core/Init.lua" }) do
	local code = {}
	for line in (readAll(root .. "/" .. rel) .. "\n"):gmatch("([^\r\n]*)\r?\n") do
		code[#code + 1] = line:gsub("%-%-.*$", "")
	end
	local src = table.concat(code, "\n"):lower()
	assert(not src:find("polestar.guide", 1, true), rel .. " must not reference polestar.guide")
	assert(not src:find("discord.gg/polestar", 1, true), rel .. " must not reference discord.gg/polestar")
end

print("welcome_install: all pages, live toggles, skins, alt flow, locales, no-Polestar URLs, and fork patches checked")
