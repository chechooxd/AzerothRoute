-- The quest room's Abandon all (Make room, Not part of your route): one button for every quest the list
-- shows, one confirmation in the game's own dialog naming them all, then each abandoned while still in the log.
-- Run with luajit Tests/quest_room_abandon_all_check.lua [generated addon directory].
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
local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
loadPack("AzerothRoute_Options", {})
local L = ns.L
local C = ns.Compat
local P = ns.RoutePlan

-- The game's quest log and its dialogs.
local inLog, abandoned, selected, marked = {}, {}, nil, nil
_G.C_QuestLog = _G.C_QuestLog or {}
C_QuestLog.SetSelectedQuest = function(q) selected = q end
C_QuestLog.SetAbandonQuest = function() marked = selected end
C_QuestLog.AbandonQuest = function()
	abandoned[#abandoned + 1] = marked
	inLog[marked] = nil
end
local realOn = C.IsOnQuest
C.IsOnQuest = function(q) return inLog[q] == true end
local popups = {}
_G.StaticPopupDialogs = _G.StaticPopupDialogs or {}
_G.StaticPopup_Show = function(which, text, _, data) popups[#popups + 1] = { which = which, text = text, data = data } end

local list = {
	{ quest = 101, title = "Wanted: Hogger", status = "grey" },
	{ quest = 102, title = "The Fargodeep Mine", status = "unplanned" },
	{ quest = 103, title = "Lost Necklace", status = "skipped" },
}
for _, u in ipairs(list) do inLog[u.quest] = true end
P.Unneeded = function() return list end
P.Carried = function() return {} end
P.OffRoute = function() return list end

-- 1. Make room: the button names how many, and shows the game's dialog with every title.
ns.UI.ShowQuestRoom()
local F = assert(_G.AzerothRouteQuestRoom, "no quest room")
local all = assert(rawget(F, "AbandonAll"), "the quest room has no Abandon all button")
assert(all:IsShown(), "Abandon all must show with three quests to abandon")
assert((all.Label and all.Label:GetText() or all:GetText() or ""):find("3", 1, true), "Abandon all must say how many quests")
all:Click()
assert(#popups == 1, "Abandon all must ask once, in the game's dialog")
local ask = popups[1]
for _, u in ipairs(list) do assert(ask.text:find(u.title, 1, true), "the dialog must name " .. u.title) end
assert(#abandoned == 0, "nothing is abandoned before the player accepts")

-- 2. Accept: each still in the log is abandoned, one not in it any more is left alone.
inLog[102] = nil
local dialog = assert(StaticPopupDialogs[ask.which], "the dialog is not registered")
dialog.OnAccept(nil, ask.data)
assert(#abandoned == 2 and abandoned[1] == 101 and abandoned[2] == 103,
	"Accept must abandon the quests still in the log, and only those: " .. table.concat(abandoned, ","))

-- 3. One quest left: its own Abandon is enough.
list = { { quest = 104, title = "Solo", status = "grey" } }
inLog[104] = true
ns.UI.LayoutQuestRoom()
assert(not all:IsShown(), "Abandon all must hide with a single quest")

-- 4. The end of a guide: Not part of your route has it, Carried to later guides (kept) does not.
list = { { quest = 105, title = "A" }, { quest = 106, title = "B" } }
ns.UI.ShowQuestRoom("offroute", "x")
assert(all:IsShown(), "Not part of your route must have Abandon all")
ns.Engine.CarriedQuests = function() return list end
ns.UI.ShowQuestRoom("later", "x")
assert(not all:IsShown(), "Carried to later guides keeps its quests: no Abandon all")

-- 5. The Spanish button and dialog.
local realGetLocale = _G.GetLocale
_G.GetLocale = function() return "esMX" end
local esNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", esNs)
_G.GetLocale = realGetLocale
for _, text in ipairs({ "Abandon all (%d)", "Abandon these %d quests? This can't be undone." }) do
	assert(esNs.L[text] ~= text, "esMX translation missing: " .. text)
end
-- The buttons say it in the infinitive, as Abandon all does; "Abandon" stays the guide step's verb ("Abandona",
-- with "Acepta" and "Entrega").
assert(esNs.L["Abandon quest"] == "Abandonar", "the Abandon buttons read Abandonar in Spanish")
assert(esNs.L["Abandon all (%d)"]:find("^Abandonar"), "Abandon all reads Abandonar too")
local rowButton = F.rows[1] and F.rows[1].Abandon
local rowText = rowButton and ((rowButton.Label and rowButton.Label:GetText()) or rowButton:GetText())
assert(rowText == L["Abandon quest"], "a row's button must use Abandon quest, not the step verb: " .. tostring(rowText))
local guideFrame = assert(io.open(root .. "/AzerothRoute/UI/GuideFrame.lua", "rb"))
local guideSrc = guideFrame:read("*a")
guideFrame:close()
assert(guideSrc:find('{ text = L["Abandon quest"], icon = "close"', 1, true), "the guide's quest menu must use Abandon quest")

C.IsOnQuest = realOn
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("quest room abandon all: checked")
print("OK")
os.exit(0)
