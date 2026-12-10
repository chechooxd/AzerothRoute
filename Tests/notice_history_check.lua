-- The notice history (UI/Notices.lua; odd/tasks/zygor-more.md S2, S7): every notice the addon shows the player
-- (the toasts, the heads-up cards on the guide window, the rare and treasure alerts, the level-up spell cards and the
-- addon's own chat notices) is also kept, per character, in a list the player opens again: newest first, grouped by
-- day, at most MAX, the same notice within WINDOW seconds kept once, nothing kept while qol.noticeHistory is off.
-- Opened by the guide window's menu (with the unread count) and /ar notices; Clear asks first.
-- Run with luajit Tests/notice_history_check.lua [generated addon directory].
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

-- The server's clock, moved by the checks.
local clock = 1763600000
_G.GetServerTime = function() return clock end
-- The game's confirmation popups: the last one asked for.
local asked
_G.StaticPopup_Show = function(name, ...) asked = { name = name, ... } end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
local L = ns.L
local UI = ns.UI
local N = assert(UI.Notices, "UI/Notices.lua must set UI.Notices")
assert(ns.Get("qol.noticeHistory") == true, "the notice history is on by default")
assert(type(N.MAX) == "number" and N.MAX >= 50 and type(N.WINDOW) == "number" and N.WINDOW > 0, "MAX and WINDOW")

local function list() return N.List() end
local function newest() return list()[1] end
N.Clear()
assert(#list() == 0, "an empty history to start")

-- 1. Each kind, shown, is kept once with its fields.
-- A toast: one of the addon's notices on the alert banner (Nav/Alerts.lua).
ns.Nav.alerts.ShowNotice("Boat to Menethil", "It leaves in a minute.", 8)
assert(#list() == 1, "the banner's notice is kept: " .. #list())
local e = newest()
assert(e.kind == "toast" and e.title == "Boat to Menethil" and e.text == "It leaves in a minute.", "the toast's kind, title and text")
assert(e.t == clock and type(e.icon) == "string" and e.icon ~= "", "the toast's time and icon")
-- The banner placed again (a setting changed) while it still says the same: not kept twice.
UI.Toasts.Place("transport", ns.Nav.alerts.banner, function() end)
assert(#list() == 1, "a placement that changes nothing keeps nothing new")

-- A toast: "While you're here", with a place to point at again.
clock = clock + 1
UI.WhileHereToast.Show({ t = "kill", hereText = "Kill 3 Boars", map = 1411, x = 0.4, y = 0.5 })
assert(#list() == 2, "the While you're here toast is kept")
e = newest()
assert(e.kind == "toast" and e.title == L["While you're here"] and e.text == "Kill 3 Boars", "its title and text: " .. tostring(e.text))
assert(e.act and e.act.map == 1411 and e.act.x == 0.4 and e.act.y == 0.5, "the place to point at again")

-- A rare and a treasure alert (Rares/Toast.lua), with where they were.
clock = clock + 1
ns.Rares.Toast.Show({ key = "r1", id = 61, kind = "rare", name = "Thuros Lightfingers", level = 11, zone = "Elwynn Forest", map = 1429, x = 0.3, y = 0.6 })
assert(#list() == 3, "the rare alert is kept")
e = newest()
assert(e.kind == "rare" and e.title == "Thuros Lightfingers" and e.text:find("Elwynn Forest", 1, true), "the rare's title and facts: " .. tostring(e.text))
assert(e.act and e.act.map == 1429 and e.act.x == 0.3 and e.act.name == "Thuros Lightfingers", "the rare's place")
local rareIcon = e.icon
clock = clock + 1
ns.Rares.Toast.Show({ key = "t1", kind = "treasure", name = "Buried Chest", zone = "Westfall", map = 1436, x = 0.5, y = 0.5 })
assert(#list() == 4 and newest().kind == "rare" and newest().title == "Buried Chest", "the treasure alert is kept")
assert(newest().icon ~= rareIcon, "a treasure has its own icon")
-- The same alert getting its name (RARE_NAMED): the one entry says the name.
clock = clock + 1
ns.Rares.Toast.Show({ key = "t1", kind = "treasure", name = "Buried Chest of Gold", zone = "Westfall", map = 1436, x = 0.5, y = 0.5 })
assert(#list() == 4 and newest().title == "Buried Chest of Gold", "the same alert again is one entry, updated")
ns.Rares.Toast.Hide()

-- A heads-up card on the guide window (UI/ClassToast.lua), with its guide to open again.
local CT = UI.ClassToast
clock = clock + 1
local shown = CT.ShowCard({ title = "Voidwalker ready", facts = "Level 10 · Warlock", giver = "Get it from Ophek, Durotar.",
	route = "Your route takes you there at Step 4.", icon = "Interface\\Icons\\Spell_Shadow_SummonVoidWalker", guideId = "class-warlock-10" })
assert(shown, "the card shows")
assert(#list() == 5, "the heads-up card is kept")
e = newest()
assert(e.kind == "card" and e.title == "Voidwalker ready", "the card's kind and title")
assert(e.text:find("Get it from Ophek, Durotar.", 1, true) and e.text:find("Step 4", 1, true), "the card's lines: " .. tostring(e.text))
assert(e.icon == "Interface\\Icons\\Spell_Shadow_SummonVoidWalker" and e.act and e.act.guide == "class-warlock-10", "the card's icon and guide")
CT.Hide()

-- A level-up spell card (UI/SpellCards.lua).
clock = clock + 1
ns.Fire("LEVELUP_SPELLS", { level = 12, spells = { { id = 589, cost = 100 }, { id = 17, cost = 200 } }, cost = 300, money = 1000 })
assert(#list() == 6, "the level-up card is kept: " .. #list())
e = newest()
assert(e.kind == "spells" and e.title == string.format(L["%d new spells to train"], 2), "the spell card's kind and title: " .. tostring(e.title))
CT.Hide()

-- The addon's own chat notices (ns.Print), not its replies to a command nor debug lines.
clock = clock + 1
ns.Print("Guide window hidden. Type /ar to bring it back.")
assert(#list() == 7, "a chat notice is kept")
e = newest()
assert(e.kind == "chat" and e.title == "Guide window hidden. Type /ar to bring it back.", "the chat notice's text")
SlashCmdList.AZEROTHROUTE("help")
assert(#list() == 7, "a command's own reply is not a notice")
ns.debug = true
ns.Debug("a debug line")
ns.debug = false
assert(#list() == 7, "a debug line is not a notice")
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

-- 2. The same notice again within WINDOW seconds: kept once; after it, kept again.
ns.Print("Same thing")
clock = clock + N.WINDOW - 1
ns.Print("Same thing")
assert(#list() == 8, "within the window: once")
clock = clock + 2
ns.Print("Same thing")
assert(#list() == 9, "after the window: again")

-- 3. At most MAX: the oldest go.
for i = 1, N.MAX + 5 do
	clock = clock + 1
	ns.Print("Message " .. i)
end
local all = list()
assert(#all == N.MAX, "capped at MAX: " .. #all)
assert(all[1].title == "Message " .. (N.MAX + 5), "the newest first")
assert(all[#all].title == "Message 6", "the oldest dropped: " .. tostring(all[#all].title))

-- 4. Per character: another character's history is its own.
local first = AzerothRouteCharData
assert(type(first.notices) == "table", "kept in the character's saved data")
_G.AzerothRouteCharData = {}
assert(#list() == 0, "another character starts with none")
clock = clock + 1
ns.Print("Second character")
assert(#list() == 1 and newest().title == "Second character")
_G.AzerothRouteCharData = first
assert(#list() == N.MAX and newest().title == "Message " .. (N.MAX + 5), "the first character's list is back as it was")

-- 5. Off: nothing is kept; on again, kept again.
ns.Set("qol.noticeHistory", false)
clock = clock + 1
ns.Print("While off")
ns.Rares.Toast.Show({ key = "r9", kind = "rare", name = "Off Rare", zone = "Duskwood" })
ns.Rares.Toast.Hide()
assert(newest().title == "Message " .. (N.MAX + 5) and #list() == N.MAX, "off: nothing kept")
ns.Set("qol.noticeHistory", true)
ns.Print("On again")
assert(newest().title == "On again", "on: kept")

-- 6. The window: newest first, grouped by day, time ago, title and text; the unread count; the kind filter.
N.Clear()
local today = os.date("*t", clock)
local noon = os.time({ year = today.year, month = today.month, day = today.day, hour = 12, min = 0, sec = 0 })
clock = noon - 86400
N.Record({ kind = "rare", title = "Yesterday's rare", text = "Level 30 Rare" })
clock = noon
N.Record({ kind = "toast", title = "Older today", text = "First of today" })
clock = noon + 300
N.Record({ kind = "chat", title = "Newest today" })
assert(N.Unread() == 3, "three unread: " .. N.Unread())
N.Show()
local F = assert(N.Frame(), "the window")
assert(F:IsShown(), "shown")
assert(N.Unread() == 0, "opening the window reads them")
local lines = N.Lines()
assert(#lines == 5, "two days and three notices: " .. #lines)
assert(lines[1].header == L["Today"] and lines[4].header == L["Yesterday"], "the days, today first")
assert(lines[2].entry.title == "Newest today" and lines[3].entry.title == "Older today" and lines[5].entry.title == "Yesterday's rare", "newest first")
local rows = N.Rows()
assert(rows[1].Title:GetText() == L["Today"], "the day's header row")
assert(rows[2].Title:GetText() == "Newest today" and rows[2].Ago:GetText() == L["just now"], "a row's title and time ago")
assert(rows[3].Title:GetText() == "Older today" and rows[3].Text:GetText() == "First of today", "a row's text")
assert(rows[3].Ago:GetText() == string.format(L["%d min ago"], 5), "five minutes ago: " .. tostring(rows[3].Ago:GetText()))
assert(rows[5].Text:GetText() == "Level 30 Rare" and rows[5].Icon:GetTexture() ~= nil, "a row's text and kind icon")
N.SetFilter("rare")
lines = N.Lines()
assert(#lines == 2 and lines[2].entry.title == "Yesterday's rare", "the rare filter: only rares")
N.SetFilter(nil)
assert(#N.Lines() == 5, "all kinds again")
-- A row with a place points the arrow there again.
N.Record({ kind = "rare", title = "Pointable", text = "", act = { map = 1429, x = 0.1, y = 0.2, name = "Pointable" } })
local target
local realTarget = ns.Nav.SetTarget
ns.Nav.SetTarget = function(map, x, y, name) target = { map, x, y, name } end
N.Rows()[2]:Click()
ns.Nav.SetTarget = realTarget
assert(target and target[1] == 1429 and target[2] == 0.1 and target[4] == "Pointable", "a click points at it again")
assert(not F:IsShown(), "and the window steps aside")
N.Show()

-- 7. Clear: asks first, then empties.
local before = #list()
asked = nil
F.Clear:Click()
assert(asked and StaticPopupDialogs[asked.name], "Clear asks first")
assert(#list() == before, "nothing cleared before the answer")
StaticPopupDialogs[asked.name].OnAccept()
assert(#list() == 0, "cleared after confirming")
assert(F.Empty:IsShown() and F.Empty:GetText() == L["No notices yet."], "the empty window says so")

-- 8. /ar notices opens it.
F:Hide()
SlashCmdList.AZEROTHROUTE("notices")
assert(F:IsShown(), "/ar notices opens the window")
F:Hide()

-- 9. The guide window's menu: the entry with the unread count; its click opens the window.
ns.Print("Unread one")
clock = clock + 1
ns.Print("Unread two")
local shownItems
local W = ns.Widgets
local realShow, realShown = W.ShowMenu, W.MenuShown
W.ShowMenu = function(_, items) shownItems = items end
W.MenuShown = function() return false end
UI.GuideFrame.OpenMenu(CreateFrame("Button", nil, UIParent))
W.ShowMenu, W.MenuShown = realShow, realShown
local found
for _, it in ipairs(shownItems or {}) do
	if type(it.text) == "string" and it.text:find(L["Notices"], 1, true) == 1 then found = it end
end
assert(found, "the guide window's menu lists Notices")
assert(found.text == string.format(L["Notices (%d new)"], 2), "with the unread count: " .. tostring(found.text))
found.onClick()
assert(F:IsShown() and N.Unread() == 0, "the menu entry opens the window")
assert(N.MenuItem().text == L["Notices"], "nothing unread: no count")

-- 10. The switch in Options (Quality of Life > Notices).
local registered = {}
local realRegister = ns.RegisterOptions
ns.RegisterOptions = function(spec)
	for _, c in ipairs(spec.controls or {}) do if c.key then registered[c.key] = c end end
	if spec.toggle then registered[spec.toggle.key] = spec.toggle end
	return realRegister(spec)
end
assert(loadfile(root .. "/AzerothRoute_Options/QoL/Options.lua"))("AzerothRoute_Options", {})
ns.RegisterOptions = realRegister
local switch = registered["qol.noticeHistory"]
assert(switch and switch.kind == "toggle" and switch.label == L["Notice history"], "the Options switch")
assert(switch.help and switch.help:find("/ar notices", 1, true), "its help says where to open it")

-- 11. Translations: every string in each of the 8 languages, as each client loads them.
local realLocale = _G.GetLocale
for _, locale in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	_G.GetLocale = function() return locale end
	local words = {}
	assert(loadfile(root .. "/AzerothRoute/UI/Notices.lua"))("AzerothRoute", { L = words })
	for _, key in ipairs(N.STRINGS) do
		assert(type(words[key]) == "string" and words[key] ~= "" and words[key] ~= key, locale .. " lacks: " .. key)
	end
end
_G.GetLocale = realLocale
assert(#N.STRINGS >= 15, "the strings list")

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("notice history: checked")
print("OK")
os.exit(0)
