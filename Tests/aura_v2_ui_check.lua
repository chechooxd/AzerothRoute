-- Verifies Aura Studio v2 Editor: 5 tabs, Forever Template Browser (9x3 specs+procs + single add),
-- Proc Overlay + Pip controls + Test Stacks, Group rename/grid/delete, Color Picker hook,
-- Sound preset preview, 5-display PreviewBox, and 9 non-English locales.
local root = "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.class = "MAGE"

_G.InCombatLockdown = function() return false end
_G.UnitAffectingCombat = function() return false end
_G.UnitClass = function() return "Mage", "MAGE", 8 end

local playedKits = {}
_G.PlaySound = function(kit) playedKits[#playedKits + 1] = kit end

local pickerCalls = 0
_G.ColorPickerFrame = {
	SetupColorPickerAndShow = function(_, info)
		pickerCalls = pickerCalls + 1
		_G.ColorPickerFrame.GetColorRGB = function() return 0.12, 0.88, 0.44 end
		_G.ColorPickerFrame.GetColorAlpha = function() return 0.9 end
		if info and info.swatchFunc then info.swatchFunc() end
	end,
}

do
	local origCreateFrame = CreateFrame
	CreateFrame = function(...)
		local f = origCreateFrame(...)
		f.SetWidth = function(s, w) s._w = w end
		f.GetWidth = function(s) return s._w or 100 end
		f.SetHeight = function(s, h) s._h = h end
		f.GetHeight = function(s) return s._h or 20 end
		f.SetSize = function(s, w, h) s._w = w; s._h = h end
		f.GetSize = function(s) return s._w or 100, s._h or 20 end
		local origFS = f.CreateFontString
		f.CreateFontString = function(self, ...)
			local fs = origFS(self, ...)
			local origSetText = fs.SetText
			fs.GetFont = function(s) if s._font then return unpack(s._font) end return nil end
			fs.SetFont = function(s, p, sz, fl) if p then s._font = { p, sz, fl }; s._fontSet = true end return true end
			fs.SetFontObject = function(s, obj) if obj then s._font = { "Fonts\\FRIZQT__.TTF", 12, "" }; s._fontSet = true end end
			fs.SetText = function(s, txt)
				if txt ~= nil and txt ~= "" then assert(s._fontSet, "FontString:SetText() called before SetFont()") end
				return origSetText(s, txt)
			end
			return fs
		end
		return f
	end
end
_G.UIParent.SetSize = function(s, w, h) s._w = w; s._h = h end
_G.UIParent.GetWidth = function(s) return s._w or 1920 end
_G.UIParent.GetHeight = function(s) return s._h or 1080 end
_G.UIParent:SetSize(1920, 1080)

_G.Enum = {
	LuaCurveType = { Step = 0, Linear = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
	SpellBookSpellBank = { Player = 0 },
	SpellBookItemType = { Spell = 1, FutureSpell = 2 },
}
_G.CreateColor = function(r, g, b, a)
	return { r = r, g = g, b = b, a = a or 1, GetRGB = function(self) return self.r, self.g, self.b end }
end

local function loadPack(name, namespace)
	local function loadManifest(path)
		local f = assert(io.open(path, "rb")); local c = f:read("*a"); f:close()
		local dir = path:match("^(.*/)")
		local entries = {}
		if path:sub(-4) == ".toc" then
			for list in c:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for v in list:gmatch("[%w_]+") do mock.saved[v] = true end
			end
			for line in c:gmatch("[^\r\n]+") do
				if not line:match("^%s*#") then
					local e = line:match("^%s*(%S.-)%s*$")
					if e then entries[#entries + 1] = e end
				end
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
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
ns.UI.LoadOptions = function()
	if not ns.UI.Options then loadPack("AzerothRoute_Options", {}) end
	return true
end
loadPack("AzerothRoute_Options", {})

ns.RunCommand("auras")
local AE = assert(ns.AuraEngine)
local AS = assert(ns.UI.AuraStudio)
local v = assert(AS.view)

-- 1. Forever Template Browser (switch class + spec + individual +Add + Load full set)
assert(not v.TemplateBrowser:IsShown(), "TemplateBrowser must start hidden")
v.BrowserBtn:Click("LeftButton")
assert(v.TemplateBrowser:IsShown(), "BrowserBtn must open TemplateBrowser")
v.ClassBtns.SHAMAN:Click("LeftButton")
v.CatBtns.procs:Click("LeftButton")
assert(v.TemplateRows[1]:IsShown() and v.TemplateRows[1].AddBtn, "SHAMAN procs must list template rows")
local cntBefore = #AE.GetItems()
v.TemplateRows[1].AddBtn:Click("LeftButton")
do
	-- What suits every class: with its own icon, and loaded whole.
	local had = #AE.GetItems()
	v.CatBtns.common:Click("LeftButton")
	local shown = 0
	for _, row in ipairs(v.TemplateRows) do
		if row:IsShown() then
			shown = shown + 1
			assert(row.Icon:GetTexture() ~= 134400, "a ready-made aura has an icon: " .. row.Name:GetText())
		end
	end
	assert(shown == #AE.COMMON_TEMPLATES and shown > 0, "every common aura has its row: " .. shown)
	v.LoadSetBtn:Click("LeftButton")
	assert(#AE.GetItems() == had + shown, "and all are added")
	ns.Set("auraStudio.items", { unpack(AE.GetItems(), 1, had) })
	v.CatBtns.procs:Click("LeftButton")
end
assert(#AE.GetItems() == cntBefore + 1, "+ Add must add single template aura")
v.CatBtns.spec2:Click("LeftButton")
v.LoadSetBtn:Click("LeftButton")
assert(#AE.GetItems() >= cntBefore + 2, "Load full set must append spec entries")
v.BrowserBtn:Click("LeftButton")
assert(not v.TemplateBrowser:IsShown(), "BrowserBtn must toggle closed")

-- 2. All 5 Inspector Tabs & v2 Controls + PreviewBox (text, progresstexture, overlay + Test Stacks)
local sel = assert(AS.SelectedID())
v.TabBtns.display:Click("LeftButton")
assert(AS.ActiveTab() == "display")

v.DisplayBtns.text:Click("LeftButton")
assert(v.PreviewBox.TextPreview:IsShown(), "TextPreview must show for text display")
v.DisplayBtns.progresstexture:Click("LeftButton")
assert(v.PreviewBox.ProgressTexPreview:IsShown(), "ProgressTexPreview must show for progresstexture display")
v.DisplayBtns.overlay:Click("LeftButton")
assert(v.PreviewBox.OverlayPreview:IsShown(), "OverlayPreview must show for overlay display")

v.OverlayArtNextBtn:Click("LeftButton")
v.OverlayPosBtns.SIDES:Click("LeftButton")
assert(v.PreviewBox.OverlayPreview.Mirror:IsShown(), "SIDES overlayPos must show mirrored preview texture")
v.PipCountRow.Plus:Click("LeftButton")
v.PipStyleNextBtn:Click("LeftButton")
v.TestStacksBtn:Click("LeftButton")
local it = AE.GetItem(sel)
assert(it.display == "overlay" and it.overlayPos == "SIDES" and it.pipCount >= 1)

-- Color Picker hook
v.PickerBtn:Click("LeftButton")
it = AE.GetItem(sel)
assert(pickerCalls == 1 and math.abs(it.color[1] - 0.12) < 0.01, "ColorPickerFrame must persist picked color")

-- Conditions tab
v.TabBtns.conditions:Click("LeftButton")
v.RangeCheck:Click("LeftButton")
v.PowerGateBtns[">="]:Click("LeftButton")
it = AE.GetItem(sel)
assert(it.rangeCheck == true and it.powerGate == ">=")

-- Load tab
v.TabBtns.load:Click("LeftButton")
v.LoadClassBtns.SHAMAN:Click("LeftButton")
v.InstanceBtns.raid:Click("LeftButton")
it = AE.GetItem(sel)
assert(it.classOnly == "SHAMAN" and it.instanceOnly == "raid")

-- Actions tab: sound preset + preview + group rename + GRID + delete group
v.TabBtns.actions:Click("LeftButton")
v.SoundKitBtns.alarm:Click("LeftButton")
v.TestSoundBtn:Click("LeftButton")
assert(playedKits[#playedKits] == 12889, "TestSoundBtn must play alarm SoundKit")

v.NewGroupBtn:Click("LeftButton")
local newGrpID = AE.GetItem(sel).group
v.RenameGroupBox:SetText("Raid Custom")
v.RenameGroupBtn:Click("LeftButton")
assert(AE.GetGroup(newGrpID).name == "Raid Custom", "RenameGroupBtn must rename group")
v.GrowBtns.GRID:Click("LeftButton")
v.GridColsRow.Plus:Click("LeftButton")
assert(AE.GetGroup(newGrpID).grow == "GRID" and AE.GetGroup(newGrpID).gridCols == 5, "GRID + cols must update group")
v.DeleteGroupBtn:Click("LeftButton")
assert(AE.GetGroup(newGrpID) == nil and AE.GetItem(sel).group == "", "DeleteGroupBtn must delete custom group cleanly")

-- Delete whole group + all its auras via Actions button and left-tree header button
v.NewGroupBtn:Click("LeftButton")
local grpAllID = AE.GetItem(sel).group
local extraID = AE.SaveItem({ name = "Extra In Group", query = "1459", group = grpAllID }).id
AS.Select(sel)
v.DeleteGroupAllBtn:Click("LeftButton")
assert(AE.GetGroup(grpAllID) and AE.GetItem(extraID), "one click must not delete a group and its auras")
v.DeleteGroupAllBtn:Click("LeftButton")
assert(AE.GetGroup(grpAllID) == nil and AE.GetItem(sel) == nil and AE.GetItem(extraID) == nil,
	"DeleteGroupAllBtn must delete group AND every aura inside it")

local treeGrp = AE.SaveGroup({ name = "Tree Wipe" })
local t1 = AE.SaveItem({ name = "TW1", query = "1459", group = treeGrp.id }).id
local t2 = AE.SaveItem({ name = "TW2", query = "1459", group = treeGrp.id }).id
local otherKeep = AE.SaveItem({ name = "KeepOther", query = "1459", group = "grp_buffs" }).id
AS.Select(t1)
local headerBtn
for _, b in ipairs(v.TreeHeaderDelBtns or {}) do
	if b:IsShown() and b._groupID == treeGrp.id then headerBtn = b break end
end
assert(headerBtn, "left tree must render per-group Delete all header button")
headerBtn:Click("LeftButton")
assert(AE.GetGroup(treeGrp.id) and AE.GetItem(t1), "one click on a group's delete must not delete it")
headerBtn:Click("LeftButton")
assert(AE.GetGroup(treeGrp.id) == nil and AE.GetItem(t1) == nil and AE.GetItem(t2) == nil and AE.GetItem(otherKeep) ~= nil,
	"left-tree Delete all button must wipe target group and its auras while preserving other groups")

-- 3. AuraStudioText 9 non-English locales check
local txtMod = assert(ns.AuraStudioText)
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	for k in pairs(txtMod.STRINGS.enUS) do
		local val = ns.L_Aura(k, loc)
		assert(type(val) == "string" and val ~= "", ("missing v2 %s localization for %q"):format(loc, k))
	end
end

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_v2_ui_check: 5 tabs, Forever Template Browser, Proc overlays+pips, Group mgmt, Color Picker, Sound preview & 9 locales passed")
