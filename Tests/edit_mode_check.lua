-- Exercise the native Edit Mode bridge (S5/S6): overlays on movable frames,
-- a drag committed through the mover's own spec, per-layout persistence and
-- re-application, combat safety, the zero-taint contract, the hardened
-- Blizzard-frame hiding, and tools/fork parity.
-- Run with luajit Tests/edit_mode_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local inCombat = false
_G.InCombatLockdown = function() return inCombat end

-- Explicit Edit Mode mocks: the permissive stubs would hide contract breaks.
local forbidden = {}
local cEditMode = { calls = {} }
function cEditMode.GetLayouts()
	cEditMode.calls.GetLayouts = (cEditMode.calls.GetLayouts or 0) + 1
	return { activeLayout = 1, layouts = { { layoutName = "My Custom" } } }
end
function cEditMode.SaveLayouts() cEditMode.calls.SaveLayouts = (cEditMode.calls.SaveLayouts or 0) + 1 end
function cEditMode.SetActiveLayout() cEditMode.calls.SetActiveLayout = (cEditMode.calls.SetActiveLayout or 0) + 1 end
_G.C_EditMode = cEditMode
_G.Enum = { EditModePresetLayoutsMeta = { NumValues = 3 } }
_G.EditModeMagnetismManager = {
	magneticGridLines = { vertical = { { position = 100 } }, horizontal = { { position = 200 } } },
	StartSnapping = function() forbidden[#forbidden + 1] = "StartSnapping" end,
	StopSnapping = function() forbidden[#forbidden + 1] = "StopSnapping" end,
}

local manager = CreateFrame("Frame", "EditModeManagerFrame", UIParent)
manager:Hide()
function manager.SelectSystem(self) self.selectSystemCalls = (self.selectSystemCalls or 0) + 1 end
function manager.ClearSelectedSystem() forbidden[#forbidden + 1] = "ClearSelectedSystem" end
function manager.IsSnapEnabled() return true end
function manager.CanEnterEditMode() return true end

-- Blizzard frames the addon replaces; HideBase/ShowBase so the hardened
-- hiding runs its real path (the generic stubs would fake them).
local function makeBlizzFrame(name)
	local f = CreateFrame("Frame", name, UIParent)
	f.HideBase = function(self) self:Hide() end
	f.ShowBase = function(self) self:Show() end
	_G[name] = f
	return f
end
local blizzPlayer = makeBlizzFrame("PlayerFrame")
makeBlizzFrame("TargetFrame")
makeBlizzFrame("PetFrame")
makeBlizzFrame("TargetFrameToT")
makeBlizzFrame("FocusFrame")
makeBlizzFrame("PartyFrame")
makeBlizzFrame("CompactPartyFrame")
makeBlizzFrame("PlayerCastingBarFrame")
makeBlizzFrame("CastingBarFrame")
local blizzBuffs = makeBlizzFrame("BuffFrame")
makeBlizzFrame("DebuffFrame")
makeBlizzFrame("CompactRaidFrameContainer")
makeBlizzFrame("CompactRaidFrameManager")
makeBlizzFrame("BossTargetFrameContainer")

local watchCount = {}
RegisterUnitWatch = function(f) watchCount[f] = (watchCount[f] or 0) + 1; f:Show() end
UnregisterUnitWatch = function() end

-- The movers' space is UIParent's size (Movers.lua screen()).
_G.UIParent.SetSize = function(s, w, h) s._w = w; s._h = h end
_G.UIParent.GetWidth = function(s) return s._w or 1920 end
_G.UIParent.GetHeight = function(s) return s._h or 1080 end
_G.UIParent:SetSize(1920, 1080)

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
ns.UI.LoadOptions = function()
	if not ns.UI.Options then loadPack("AzerothRoute_Options", {}) end
	return true
end
loadPack("AzerothRoute_Options", {})

local EM = assert(ns.EditMode, "ns.EditMode required (UI/EditMode.lua)")
local M = assert(ns.Movers, "ns.Movers required")

-- 1. The bridge hooks the manager and enters with it.
local onShow = manager:GetScript("OnShow")
local onHide = manager:GetScript("OnHide")
assert(onShow and onHide, "the bridge must hook EditModeManagerFrame OnShow/OnHide")

ns.Set("unitFrames.mainEnabled", true)
ns.Set("auras.playerEnabled", true)

onShow(manager)
assert(EM.IsEntered(), "OnShow must enter the bridge")
assert(EM.LayoutName() == "Modern", "preset layout 1 must resolve to Modern, got " .. tostring(EM.LayoutName()))
assert(ns.UnitFrames.IsPreview(), "unit frames must show their live preview in Edit Mode")
assert(ns.PlayerAuras.IsPreview(), "player auras must show their live preview in Edit Mode")

-- 2. Overlays: one selection per movable frame, parented to it, nameable.
local sel = EM.Selections()["uf_player"]
assert(sel, "uf_player must get an Edit Mode overlay while it is movable")
assert(EM.Selections()["auras_buffs"], "auras_buffs must get an Edit Mode overlay while it is movable")
assert(type(sel.system) == "table" and type(sel.system.GetSystemName) == "function"
	and sel.system:GetSystemName() ~= "", "the overlay's system must be nameable (11.2 contract)")
assert(sel:GetParent() == M.Spec("uf_player").frame(), "the overlay must be parented to the mover's frame")

-- 3. A drag lands through the mover's own spec: snapped, saved to the module
-- setting and kept for the active layout. (300, 200): x has no line within
-- the threshold and falls to the 32 px grid (960 - 21*32 = 288); y sits on
-- the magnetism line at 200.
local ufFrame = M.Spec("uf_player").frame()
ufFrame.GetLeft = function() return 300 end
ufFrame.GetBottom = function() return 200 end
ufFrame.GetWidth = function() return 100 end
ufFrame.GetHeight = function() return 40 end
ufFrame.StartMoving = function(self) self.moving = true end
ufFrame.StopMovingOrSizing = function(self) self.moving = false end
sel:GetScript("OnMouseDown")(sel)
sel:GetScript("OnDragStart")(sel)
assert(ufFrame.moving, "the drag must move the real frame")
sel:GetScript("OnDragStop")(sel)
assert(not ufFrame.moving, "the drop must stop the frame")
assert(type(ns.GetStored("unitFrames.pos.player")) == "table", "the drop must land in the module's own setting")
local stored = ns.GetStored("editModeLayouts.Modern.uf_player")
assert(type(stored) == "table" and type(stored[1]) == "string", "the drop must be kept for the active layout")
local l, b = M.Rect("uf_player")
assert(math.abs(l - 288) < 0.51 and math.abs(b - 200) < 0.51,
	"the drop must snap to grid x=288 and magnetism y=200, got " .. l .. "," .. b)

-- 4. Combat refuses a new drag, and a fight mid-drag commits and drops it.
inCombat = true
sel:GetScript("OnDragStart")(sel)
assert(not ufFrame.moving, "combat must refuse a new drag")
inCombat = false
ufFrame.GetLeft = function() return 500 end
ufFrame.GetBottom = function() return 300 end
sel:GetScript("OnDragStart")(sel)
assert(ufFrame.moving, "the drag must start out of combat")
inCombat = true
mock:Fire("PLAYER_REGEN_DISABLED")
assert(not ufFrame.moving, "PLAYER_REGEN_DISABLED must end the drag")
inCombat = false
local stored2 = ns.GetStored("editModeLayouts.Modern.uf_player")
assert(type(stored2) == "table" and (stored2[3] ~= stored[3] or stored2[4] ~= stored[4]),
	"the combat-interrupted drop must still be committed")
local l2, b2 = M.Rect("uf_player")
assert(math.abs(l2 - 512) < 0.51 and math.abs(b2 - 316) < 0.51,
	"the committed drop must sit on the grid (512, 316), got " .. l2 .. "," .. b2)

-- 5. Layouts: a custom name resolves, a drop is kept per layout, and going
-- back re-applies the stored place of the layout that returns.
mock:Fire("EDIT_MODE_LAYOUTS_UPDATED", { activeLayout = 4 })
assert(EM.LayoutName() == "My Custom", "index 4 must resolve through C_EditMode.GetLayouts, got " .. tostring(EM.LayoutName()))
ufFrame.GetLeft = function() return 700 end
ufFrame.GetBottom = function() return 400 end
sel:GetScript("OnDragStart")(sel)
sel:GetScript("OnDragStop")(sel)
assert(type(ns.GetStored("editModeLayouts.My Custom.uf_player")) == "table",
	"the drop must be kept for the custom layout")
mock:Fire("EDIT_MODE_LAYOUTS_UPDATED", { activeLayout = 1 })
assert(EM.LayoutName() == "Modern", "index 1 must resolve back to Modern")
local l3, b3 = M.Rect("uf_player")
assert(math.abs(l3 - l2) < 0.51 and math.abs(b3 - b2) < 0.51,
	"switching back must re-apply Modern's stored place (" .. l2 .. "," .. b2 .. "), got " .. l3 .. "," .. b3)

-- 6. A Blizzard system selected next to ours must not error (no ClearSelectedSystem).
manager:SelectSystem()

-- 7. Exit: overlays cleared, previews stood down.
onHide(manager)
assert(not EM.IsEntered(), "OnHide must exit the bridge")
assert(next(EM.Selections()) == nil, "exit must clear the overlays")
assert(not ns.UnitFrames.IsPreview(), "exit must stand the unit frame preview down")
assert(not ns.PlayerAuras.IsPreview(), "exit must stand the player auras preview down")

-- 8. SetPreview on its own: the real frames shown with sample data, and live
-- updates do not overwrite the sample while the preview stands.
assert(ns.UnitFrames.SetPreview(true), "SetPreview(true) must succeed out of combat with the frames on")
local entry = ns.UnitFrames._frames["player"]
assert(entry and entry.frame:IsShown(), "the preview must show the real player frame")
local sampleName = entry.view.NameText:GetText()
assert(type(sampleName) == "string" and sampleName ~= "", "the preview must fill sample data")
ns.UnitFrames._updateUnit(entry)
assert(entry.view.NameText:GetText() == sampleName, "live updates must not overwrite the preview sample")
assert(ns.UnitFrames.SetPreview(false))
assert(not ns.UnitFrames.IsPreview())

-- 9. Hardened hiding: a replaced Blizzard frame stays hidden when something
-- shows it again, and the intent clears when the replacement goes off.
ns.Set("unitFrames.mainEnabled", true)
assert(not blizzPlayer:IsShown(), "the replaced Blizzard player frame must be hidden")
blizzPlayer:Show()
assert(not blizzPlayer:IsShown(), "the Show hook must re-hide the replaced Blizzard frame")
assert(not blizzBuffs:IsShown(), "the replaced Blizzard BuffFrame must be hidden")
blizzBuffs:Show()
assert(not blizzBuffs:IsShown(), "the Show hook must re-hide the replaced BuffFrame")
ns.Set("unitFrames.mainEnabled", false)
blizzPlayer:Show()
assert(blizzPlayer:IsShown(), "turning the replacement off must clear the hide intent")
ns.Set("unitFrames.mainEnabled", true)

-- 10. The zero-taint contract: no forbidden call ran, and the source never
-- even names one as a call.
assert(#forbidden == 0, "forbidden tainting call made: " .. table.concat(forbidden, ", "))
assert(not cEditMode.calls.SaveLayouts, "C_EditMode.SaveLayouts must never be called")
assert(not cEditMode.calls.SetActiveLayout, "C_EditMode.SetActiveLayout must never be called")
assert(cEditMode.calls.GetLayouts, "the active layout must be read through C_EditMode.GetLayouts")

local function readAll(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end
local src = readAll(root .. "/AzerothRoute/UI/EditMode.lua")
for _, bad in ipairs({ "SaveLayouts(", "SetActiveLayout(", "ClearSelectedSystem(", "StartSnapping(", "StopSnapping(" }) do
	assert(not src:find(bad, 1, true), "EditMode.lua must never call " .. bad)
end

-- 11. Fork parity: byte-identical mirrors and the patch that ships them.
local mirrors = {
	{ "addon/AzerothRoute/UI/EditMode.lua", "tools/fork/files/UI/EditMode.lua" },
	{ "addon/AzerothRoute/UI/UnitFrames.lua", "tools/fork/files/UI/UnitFrames.lua" },
	{ "addon/AzerothRoute/UI/PlayerAuras.lua", "tools/fork/files/UI/PlayerAuras.lua" },
	{ "addon/AzerothRoute/UI/BossFrames.lua", "tools/fork/files/UI/BossFrames.lua" },
	{ "addon/AzerothRoute/UI/RaidFrames.lua", "tools/fork/files/UI/RaidFrames.lua" },
	{ "addon/AzerothRoute/UI/CombatCore.lua", "tools/fork/files/UI/CombatCore.lua" },
}
for _, pair in ipairs(mirrors) do
	assert(readAll(pair[1]) == readAll(pair[2]), pair[1] .. " must match " .. pair[2] .. " byte-for-byte")
end
assert(loadfile("tools/fork/patches.lua"), "tools/fork/patches.lua failed to compile")
local patchesSrc = readAll("tools/fork/patches.lua")
assert(patchesSrc:find("UI/EditMode.lua", 1, true), "patches.lua must ship EditMode.lua")
assert(patchesSrc:find('<Script file="EditMode.lua"/>', 1, true), "patches.lua must load EditMode.lua in UI.xml")

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("edit_mode_check: native Edit Mode bridge, mover-spec drags, per-layout positions, combat safety, zero taint, previews, hardened hiding, and fork parity passed")
