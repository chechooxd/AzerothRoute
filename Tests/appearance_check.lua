-- Run with luajit Tests/appearance_check.lua [generated addon directory].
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

local options = ns.UI.Options
ns.UI.ShowOptions()
local win = assert(options.frame)
local width = 1280
win.GetWidth = function() return width end
win.GetHeight = function() return 750 end
local bodyWidth
win.Body.SetWidth = function(_, value) bodyWidth = value end
local scrollRight
win.Scroll.SetPoint = function(_, point, _, _, x)
    if point == "BOTTOMRIGHT" then scrollRight = x end
end
local L = ns.L
options.Select("theme", L["Colour"])
options.Relayout()

local host = assert(options.view.PreviewHost)
assert(host:IsShown(), "the colour preview must be visible")
assert(scrollRight < -4 and win.psPreviewH == 0, "wide colour settings must reserve a column beside the rows")
assert(bodyWidth == win.psMainW + scrollRight + 4, "the scrolling body must exclude the preview column")

ns.Set("ui.skin", "classicwow")
local classicR, classicG, classicB = host.Frame.Stage.Fill:GetVertexColor()
ns.Set("ui.skin", "marble")
local marbleR, marbleG, marbleB = host.Frame.Stage.Fill:GetVertexColor()
assert(classicR ~= marbleR or classicG ~= marbleG or classicB ~= marbleB, "the visible preview must repaint for the new skin")
ns.Set("ui.skin", "polestar")
local defaultR, defaultG, defaultB = host.Frame.Stage.Fill:GetVertexColor()
ns.Set("ui.panelColor", { 0.3, 0.1, 0.25, 1 })
local r, g, b = host.Frame.Stage.Fill:GetVertexColor()
assert(math.abs(r - 0.3) < 0.01 and math.abs(g - 0.1) < 0.01 and math.abs(b - 0.25) < 0.01,
    "the live preview must show the selected custom background")
ns.Set("ui.panelColor", nil)
r, g, b = host.Frame.Stage.Fill:GetVertexColor()
assert(math.abs(r - defaultR) < 0.01 and math.abs(g - defaultG) < 0.01 and math.abs(b - defaultB) < 0.01,
    "reset must restore the active skin's background")

width = 870
options.Relayout()
assert(options.view.PreviewHost == host and host:IsShown(), "resizing must reuse the live preview")
assert(scrollRight == -4 and win.psPreviewH > 0 and bodyWidth == win.psMainW,
    "narrow colour settings must pin the preview above full-width rows")

width = 1280
options.Relayout()
assert(scrollRight < -4 and win.psPreviewH == 0, "widening must restore the side preview")
options.Select("theme", L["Text"])
assert(not host:IsShown() and scrollRight == -4 and win.psPreviewH > 0 and bodyWidth == win.psMainW,
    "text settings must keep their existing full-width pinned preview")
options.Select("theme", L["Colour"])
options.SetQuery("panel")
assert(scrollRight == -4 and win.psPreviewH == 0 and bodyWidth == win.psMainW,
    "search results must reclaim the full column and hide the side preview")
local buttons = ns.QoL.Buttons
local target = CreateFrame("Button", nil, UIParent)
local preview = buttons.NewListFaces(UIParent, 1, true)
local row = preview.rows[1]
local rowWidth, rowHeight
row.SetSize = function(_, w, h) rowWidth, rowHeight = w, h end
local progress
local entries = { { name = "Kobold Worker", verb = "kill", cur = 3, max = 8 } }
local function paintTarget() buttons.PaintListFaces(preview, target, entries, "right") end
ns.Set("qol.targetListStyle", "full")
paintTarget()
local fullHeight = rowHeight
assert(row.Name:GetText() == "Kobold Worker" and row.Count:GetText() == "3/8", "the full row must retain the same goal")
ns.Set("qol.targetListStyle", "card")
paintTarget()
assert(rowHeight > fullHeight and rowWidth > 208, "the target card must use its larger layout")
assert(row.Name:GetText() == "Kobold Worker" and row.Count:GetText() == "3/8", "the target card must retain the same goal")
assert(row.PortraitRing:IsShown() and row.CardProgress:IsShown() and not row.Model:IsShown(),
    "the card must show the round 2D portrait and guide progress, not a 3D model")
row.CardProgress.SetWidth = function(_, value) progress = value end
paintTarget()
assert(progress and progress > 0, "partial progress must draw a non-empty bar")
entries[1].cur = 8
paintTarget()
local complete = progress
entries[1].cur = 3
paintTarget()
assert(math.abs(progress / complete - 3 / 8) < 0.01, "the bar must show the current fraction of the guide goal")
ns.Set("ui.skin", "classicwow")
paintTarget()
local first = { row.PortraitRing:GetVertexColor() }
ns.Set("ui.skin", "marble")
paintTarget()
local second = { row.PortraitRing:GetVertexColor() }
local ar, ag, ab = ns.Theme.Accent()
assert(first[1] ~= second[1] or first[2] ~= second[2] or first[3] ~= second[3], "the portrait ring must follow the active skin")
assert(second[1] == ar and second[2] == ag and second[3] == ab, "the ring must use the active accent")
ns.Set("qol.targetListStyle", "names")
paintTarget()
assert(not row.PortraitRing:IsShown() and not row.CardProgress:IsShown() and not row.Face:IsShown(),
    "switching to names must remove the card decoration")
local choices = assert(options.HomeControl("qol.targetListStyle")).choices
local found
for _, choice in ipairs(choices) do if choice.value == "card" then found = true end end
assert(found, "the card must be selectable in the target-list settings")
-- Exercise the real settings registry and slash route: a spec alone is not visible
-- unless all its settings have registered defaults. Unit frames moved out of Look
-- into the dedicated Game interface group (S2).
ns.UI.ShowOptions("theme")
for _, item in ipairs(options.frame.navButtons) do
    assert(not (item:IsShown() and item.psKey == "unitframes"),
        "Unit frames must no longer appear in the Look sidebar after the Game interface split")
end
ns.UI.ShowOptions("unitframes")
local foundUFPage
for _, item in ipairs(options.frame.navButtons) do
    if item:IsShown() and item.psKey == "unitframes" then foundUFPage = true end
end
assert(foundUFPage, "Unit frames must be visible in the Game interface sidebar before any value is saved")
SlashCmdList.AZEROTHROUTE("options unitframes")
assert(options.page.key == "unitframes" and not options.view.empty, "the direct slash route must open a populated unit frames page")
width = 1280
options.Relayout()
local ufPreview = rawget(options.view, "PreviewHost")
assert(ufPreview and ufPreview:IsShown(), "the unit frames page must show its preview")
assert(scrollRight < -4 and win.psPreviewH == 0, "wide unit frames settings must dock the preview on the right")
width = 870
options.Relayout()
assert(scrollRight == -4 and win.psPreviewH > 0, "narrow unit frames settings must pin the preview above controls")
width = 1280
options.Relayout()

assert(ns.GetDefault("unitFrames.mainEnabled") == false and options.ControlByKey("unitFrames.mainEnabled"), "mainEnabled opt-in toggle visible and default off")
assert(ns.GetDefault("unitFrames.partyEnabled") == false and options.ControlByKey("unitFrames.partyEnabled"), "partyEnabled opt-in toggle visible and default off")
assert(ns.GetDefault("unitFrames.castBarEnabled") == false and options.ControlByKey("unitFrames.castBarEnabled"), "castBarEnabled opt-in toggle visible and default off")
local styleCtrl = assert(options.ControlByKey("unitFrames.style"), "frame style selector must be visible")
assert(styleCtrl.kind == "dropdown" and #styleCtrl.choices == 3, "Appearance keeps three style-only choices in a dropdown")
assert(styleCtrl.choices[2].value == "flare" and styleCtrl.choices[2].label == L["Modern"], "second frame style choice must be labeled Modern")
local cardGroups, styleInLook = 0, false
for _, section in ipairs(options.page.tabs[1].sections) do
    for _, control in ipairs(section.controls) do
        if control.kind == "cards" then
            cardGroups = cardGroups + 1
            assert(section.name == L["Frame styles"] and control.presets and #control.presets == 4,
                "Frame styles must contain the four preset cards")
        elseif control == styleCtrl then
            styleInLook = section.name == L["Look"]
        end
    end
end
assert(cardGroups == 1 and styleInLook, "frame options must keep one card group and the style dropdown under Appearance")
assert(ns.GetDefault("unitFrames.healthText") == "percent", "healthText default must be percent")
local healthTextCtrl = assert(options.ControlByKey("unitFrames.healthText"), "healthText dropdown must be visible")
assert(#healthTextCtrl.choices == 4, "healthText must offer 4 choices (percent, numeric, both, none)")

options.Select("unitframes", L["Colours"])
options.Relayout()
local colourPreview = rawget(options.view, "PreviewHost")
assert(colourPreview and colourPreview:IsShown(), "the colours tab must also show the live preview")
for _, key in ipairs({ "defaultHealth", "tappedOffline", "hostile", "neutral", "friendly", "mana", "rage", "energy", "focus", "cast", "channel",
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    local path = "unitFrames.colors." .. key
    assert(ns.GetDefault(path) == false and options.ControlByKey(path), "resettable default and visible color control for " .. key)
end

-- Exercise Chat and Meters options pages, side preview docking, and defaults.
SlashCmdList.AZEROTHROUTE("options chat")
assert(options.page.key == "chat" and not options.view.empty, "/ar options chat opens populated Chat page")
options.Relayout()
assert(rawget(options.view, "PreviewHost") and options.view.PreviewHost:IsShown(), "Chat page must show its live preview")
assert(scrollRight < -4 and win.psPreviewH == 0, "wide Chat settings must dock preview on the right")
assert(ns.GetDefault("chat.enabled") == false and options.ControlByKey("chat.enabled"))
assert(options.ControlByKey("chat.timestamps") and options.ControlByKey("chat.shortChannels") and options.ControlByKey("chat.classIcons"))

SlashCmdList.AZEROTHROUTE("options meters")
assert(options.page.key == "meters" and not options.view.empty, "/ar options meters opens populated Meters page")
options.Relayout()
assert(rawget(options.view, "PreviewHost") and options.view.PreviewHost:IsShown(), "Meters page must show its live preview")
assert(scrollRight < -4 and win.psPreviewH == 0, "wide Meters settings must dock preview on the right")
assert(ns.GetDefault("meters.enabled") == false and options.ControlByKey("meters.enabled"))
assert(options.ControlByKey("meters.bgAlpha") and options.ControlByKey("meters.cleanHeader") and options.ControlByKey("meters.satinBars") and options.ControlByKey("meters.showBorders") and options.ControlByKey("meters.barHeight"))

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("appearance: responsive colour preview, unit frames, chat, meters, target card and skin changes checked")
