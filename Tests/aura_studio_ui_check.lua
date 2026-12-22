-- Exercise Aura Studio Phase B (S2/S4): visual editor (/ar auras),
-- spellbook search & multi-rank preview, Icon/Bar preview & editing, groups,
-- duplicate/delete and 10 locales.
-- Run with luajit Tests/aura_studio_ui_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.class = "MAGE"

local inCombat = false
_G.InCombatLockdown = function() return inCombat end
_G.UnitAffectingCombat = function() return inCombat end
_G.UnitClass = function() return "Mage", "MAGE" end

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
			fs.GetFont = function(s)
				if s._font then return unpack(s._font) end
				return nil
			end
			fs.SetFont = function(s, p, sz, fl)
				if p then s._font = { p, sz, fl }; s._fontSet = true end
				return true
			end
			fs.SetFontObject = function(s, obj)
				if obj then s._font = { "Fonts\\FRIZQT__.TTF", 12, "" }; s._fontSet = true end
			end
			fs.SetText = function(s, txt)
				if txt ~= nil and txt ~= "" then
					assert(s._fontSet, "FontString:SetText() called before SetFont()")
				end
				return origSetText(s, txt)
			end
			fs.GetStringWidth = function(s)
				if type(s._text) == "string" and s._text ~= "" then return #s._text * 7 end
				return 40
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
	SpellBookItemType = { Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 },
}

_G.CreateColor = function(r, g, b, a)
	return { r = r, g = g, b = b, a = a or 1, GetRGB = function(self) return self.r, self.g, self.b end }
end

local spellNames = {
	[1459] = "Arcane Intellect",
	[1460] = "Arcane Intellect",
	[10157] = "Arcane Intellect",
	[133] = "Fireball",
	[168] = "Frost Armor",
	[12042] = "Arcane Power",
}
local spellbookItems = {
	{ itemType = 1, spellID = 1459, name = "Arcane Intellect", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 1460, name = "Arcane Intellect", isPassive = false, isOffSpec = false },
	{ itemType = 2, spellID = 10157, name = "Arcane Intellect", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 133, name = "Fireball", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 168, name = "Frost Armor", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 12042, name = "Arcane Power", isPassive = false, isOffSpec = false },
}

_G.C_SpellBook = {
	GetNumSpellBookSkillLines = function() return 1 end,
	GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #spellbookItems } end,
	GetSpellBookItemInfo = function(idx) return spellbookItems[idx] end,
}

_G.C_Spell = {
	GetSpellName = function(id) return spellNames[id] end,
	GetSpellInfo = function(q)
		if type(q) == "number" and spellNames[q] then
			return { spellID = q, name = spellNames[q], iconID = 135932 }
		end
		for id, nm in pairs(spellNames) do
			if type(q) == "string" and nm:lower() == q:lower() then
				return { spellID = id, name = nm, iconID = 135932 }
			end
		end
		return nil
	end,
	GetSpellTexture = function(id) return 135000 + (tonumber(id) or 0) end,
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

ns.UI.LoadOptions = function()
	if not ns.UI.Options then loadPack("AzerothRoute_Options", {}) end
	return true
end
loadPack("AzerothRoute_Options", {})

local O = assert(ns.UI and ns.UI.Options, "UI.Options required")
local AE = assert(ns.AuraEngine, "ns.AuraEngine required")
local AS = assert(ns.UI and ns.UI.AuraStudio, "ns.UI.AuraStudio required")

-- 1. Slash command /ar auras opens the Studio page, one of the Game interface (advanced) group's pages: the
-- group's sidebar lists it with the other game-interface pages (settings cleanup, S2).
assert(O.GroupOf("aurastudio") == "interface", "aurastudio must belong to the Game interface (advanced) group")
ns.RunCommand("auras")
assert(O.page and O.page.key == "aurastudio", "/ar auras must open aurastudio page")
local v = assert(AS.view, "AS.view must be built when page opens")
assert(O.frame.Sidebar and O.frame.Sidebar:IsShown() and O.frame.psSidebar > 0, "the group's sidebar must show on Aura Studio")
ns.UI.ShowOptions("combatauras")
assert(O.frame.Sidebar:IsShown() == true and O.frame.psSidebar > 0, "Sidebar must show on the group's other pages")
ns.RunCommand("auras")
v = assert(AS.view, "AS.view must still be active")

-- 1b. Responsive GroupBar: Search sits in GroupBar at 1300, docks cleanly into Header when tight, and restores at 1300
local origWinW = O.frame:GetWidth()
O.frame:SetWidth(1300)
ns.Widgets.ShellLayout(O.frame)
assert(O.frame.Search:GetParent() == O.frame.GroupBar, "Search must sit in GroupBar at 1300 width")
assert(O.frame.Wordmark:IsShown(), "Wordmark must show at 1300 width")
O.frame:SetWidth(680)
ns.Widgets.ShellLayout(O.frame)
assert(O.frame.Search:GetParent() == O.frame.Header, "Search must dock into Header when top bar is tight so it never overlaps tabs")
assert(not O.frame.Wordmark:IsShown(), "Wordmark must hide when top bar is tight")
O.frame:SetWidth(origWinW)
ns.Widgets.ShellLayout(O.frame)
assert(O.frame.Search:GetParent() == O.frame.GroupBar, "Search must return to GroupBar when widened back")
assert(O.frame.Wordmark:IsShown(), "Wordmark must restore when widened back")

-- 1c. Minimap / Launcher context menu exposes Aura Studio shortcut
do
	ns.UI.ShowOptions("combatauras")
	assert(O.page.key == "combatauras")
	local origShowMenu, origMenuShown = ns.Widgets.ShowMenu, ns.Widgets.MenuShown
	local capturedItems
	ns.Widgets.MenuShown = function() return false end
	ns.Widgets.ShowMenu = function(_, items) capturedItems = items end
	ns.Maps.ShowMenu(O.frame)
	ns.Widgets.ShowMenu, ns.Widgets.MenuShown = origShowMenu, origMenuShown
	assert(type(capturedItems) == "table", "Maps.ShowMenu must build context items")
	local studioEntry
	for _, it in ipairs(capturedItems) do
		if it.text == ns.L["Aura Studio"] then studioEntry = it; break end
	end
	assert(studioEntry and type(studioEntry.onClick) == "function", "Minimap/Launcher menu must include Aura Studio entry")
	studioEntry.onClick()
	assert(O.page and O.page.key == "aurastudio", "Clicking Aura Studio menu entry must open aurastudio")
end

-- 2. Enable toggle & Class template load
assert(not AE.IsEnabled(), "Aura Studio must start disabled")
v.EnableBtn:Click("LeftButton")
assert(AE.IsEnabled() == true, "EnableBtn must enable AuraStudio")

v.LoadKitBtn:Click("LeftButton")
assert(#AE.GetItems() >= 4, "LoadKitBtn must seed MAGE starter auras")
local shownTree = 0
for _, row in ipairs(v.TreeRows or {}) do
	if row:IsShown() then shownTree = shownTree + 1 end
end
assert(shownTree >= 4, "TreeRows must render seeded auras")

-- 3. Create new aura & pick spell via spellbook search
local countBefore = #AE.GetItems()
v.NewBtn:Click("LeftButton")
assert(#AE.GetItems() == countBefore + 1, "NewBtn must create a new aura")
local selID = assert(AS.SelectedID(), "NewBtn must select the newly created aura")

v.SpellBox:SetText("arcane")
local onChange = v.SpellBox:GetScript("OnTextChanged")
if onChange then onChange(v.SpellBox, true) end
assert(v.SuggestRows and v.SuggestRows[1] and v.SuggestRows[1]:IsShown(), "SpellBox must show matching spellbook suggestions")
v.SuggestRows[1]:Click("LeftButton")
local item = AE.GetItem(selID)
assert(item and item.query == "Arcane Intellect", "clicking suggestion must assign spell name query, got " .. tostring(item and item.query))
assert((tonumber((v.ResolvedText:GetText() or ""):match("(%d+)")) or 0) >= 3, "ResolvedText must show all resolved ranks")

-- 4. Display Icon vs Bar, Trigger, Unit, Checkboxes, Color Swatches, Group & Growth
assert(v.PreviewBox and v.PreviewBox.IconFrame and v.PreviewBox.Bar, "PreviewBox must include IconFrame and Bar")
assert(v.PreviewBox.IconFrame:IsShown() and not v.PreviewBox.Bar:IsShown(), "icon display must show IconFrame preview")

v.DisplayBtns.bar:Click("LeftButton")
item = AE.GetItem(selID)
assert(item.display == "bar", "DisplayBtns.bar must switch aura to Progress Bar")
assert(v.PreviewBox.Bar:IsShown() and not v.PreviewBox.IconFrame:IsShown(), "bar display must show Bar preview")

local wBefore = item.width
v.WidthPlusBtn:Click("LeftButton")
item = AE.GetItem(selID)
assert(item.width > wBefore, "WidthPlusBtn must increase bar width")

v.TriggerBtns.debuff:Click("LeftButton")
v.UnitBtns.target:Click("LeftButton")
v.OnlyMineCheck:Click("LeftButton")
v.CombatOnlyCheck:Click("LeftButton")
v.GlowCheck:Click("LeftButton")
v.SoundCheck:Click("LeftButton")
v.SwatchBtns[2]:Click("LeftButton")
v.GroupBtns.grp_dots:Click("LeftButton")
v.GrowBtns.UP:Click("LeftButton")

item = AE.GetItem(selID)
assert(item.trigger == "debuff", "TriggerBtns.debuff must persist")
assert(item.unit == "target", "UnitBtns.target must persist")
assert(item.onlyMine == true, "OnlyMineCheck must persist")
assert(item.combatOnly == true, "CombatOnlyCheck must persist")
assert(item.glow == true, "GlowCheck must persist")
assert(item.sound == true, "SoundCheck must persist")
assert(item.group == "grp_dots", "GroupBtns.grp_dots must assign group")
local grp = AE.GetGroup("grp_dots")
assert(grp and grp.grow == "UP", "GrowBtns.UP must update group growth direction")

-- 4b. Sticky button color regression: switching Grow pills resets previous pill fill back to base control
do
	v.GrowBtns.RIGHT:Click("LeftButton")
	local prevBG = v.GrowBtns.UP.psSkin and v.GrowBtns.UP.psSkin.bg
	local curBG = v.GrowBtns.RIGHT.psSkin and v.GrowBtns.RIGHT.psSkin.bg
	assert(v.GrowBtns.UP.psPrimary == false and v.GrowBtns.RIGHT.psPrimary == true, "Grow pill psPrimary state must flip cleanly")
	local cr, cg, cb = ns.Theme.Color("control")
	local pr, pg, pb = prevBG:GetVertexColor()
	assert(math.abs(pr - cr) < 0.02 and math.abs(pg - cg) < 0.02 and math.abs(pb - cb) < 0.02,
		("unselected Grow pill must reset fill back to control (got %.2f,%.2f,%.2f vs %.2f,%.2f,%.2f)"):format(pr, pg, pb, cr, cg, cb))
	local ar, ag, ab = (ns.Theme.PrimaryFill or ns.Theme.Accent)()
	local nr, ng, nb = curBG:GetVertexColor()
	assert(math.abs(nr - ar) < 0.02 and math.abs(ng - ag) < 0.02 and math.abs(nb - ab) < 0.02,
		"selected Grow pill must carry primary/accent fill")
	-- Pressing and releasing a primary button must preserve its primary fill
	local md = v.GrowBtns.RIGHT:GetScript("OnMouseDown")
	local mu = v.GrowBtns.RIGHT:GetScript("OnMouseUp")
	if md then md(v.GrowBtns.RIGHT) end
	if mu then mu(v.GrowBtns.RIGHT) end
	local r2, g2, b2 = curBG:GetVertexColor()
	assert(math.abs(r2 - ar) < 0.02 and math.abs(g2 - ag) < 0.02 and math.abs(b2 - ab) < 0.02,
		"OnMouseDown/Up must preserve psPrimary fill")
end

-- 5. Duplicate & Delete
local beforeDup = #AE.GetItems()
v.DupBtn:Click("LeftButton")
assert(#AE.GetItems() == beforeDup + 1, "DupBtn must duplicate selected aura")
local dupID = AS.SelectedID()
assert(dupID ~= selID, "duplicate must become selected")
v.DelBtn:Click("LeftButton")
assert(#AE.GetItems() == beforeDup + 1 and AE.GetItem(dupID), "one click on Delete must not delete the aura")
-- Armed for one aura, it never deletes another picked meanwhile.
AS.Select(selID)
v.DelBtn:Click("LeftButton")
assert(#AE.GetItems() == beforeDup + 1, "picking another aura must cancel the pending delete")
AS.Select(dupID)
v.DelBtn:Click("LeftButton")
v.DelBtn:Click("LeftButton")
assert(#AE.GetItems() == beforeDup and not AE.GetItem(dupID), "DelBtn must delete selected duplicate on the second click")

-- Loading the class kit again replaces it, so it asks first; the first load (above) does not.
do
	local kitItem
	for _, it in ipairs(AE.GetItems()) do if it.id:match("^kit_") then kitItem = it break end end
	assert(kitItem, "the class kit has auras")
	kitItem.name = "My tweak"
	AE.SaveItem(kitItem)
	v.LoadKitBtn:Click("LeftButton")
	assert(AE.GetItem(kitItem.id).name == "My tweak", "one click must not replace an edited class kit")
	v.LoadKitBtn:Click("LeftButton")
	assert(AE.GetItem(kitItem.id).name ~= "My tweak", "the second click replaces the class kit")
end
for _, k in ipairs({ "EnableBtn", "BrowserBtn", "PreviewBtn", "MoveBtn", "ShareBtn", "LoadKitBtn", "DelBtn", "DeleteGroupBtn", "DeleteGroupAllBtn" }) do
	assert(v[k].psTip and v[k].psTip ~= "", k .. " must explain itself on hover")
end

-- 6. Responsive Refresh layout at wide & narrow widths
O.frame.BodyWidth = 780
local hWide = v.Refresh()
assert(type(hWide) == "number" and hWide > 200, "wide layout must return positive height")
O.frame.BodyWidth = 480
local hNarrow = v.Refresh()
assert(type(hNarrow) == "number" and hNarrow > hWide, "narrow stacked layout must expand height cleanly")

-- 7. Localization check across all 9 non-English locales
local phaseBLocaleKeys = {
	"Open the Aura Studio editor",
	"Aura Studio",
	"Build custom buffs, debuffs, missing-buff warnings, cooldowns and procs with multi-rank detection, icons and progress bars.",
	"Aura Studio: On",
	"Aura Studio: Off",
	"+ New aura",
	"+ Class template",
	"Load class starter auras",
	"Standalone",
	"No auras configured yet. Create one or load your class starter pack.",
	"Search spell name or Spell ID...",
	"Exact Spell ID only",
	"Trigger",
	"Unit",
	"Buff",
	"Debuff",
	"Missing buff",
	"Cooldown",
	"Proc glow",
	"Display",
	"Icon",
	"Progress bar",
	"Width",
	"Height",
	"Show icon",
	"Pandemic alert",
	"Only mine",
	"Combat only",
	"Border glow",
	"Sound alert",
	"Color",
	"Group",
	"Growth",
	"+ New group",
	"Duplicate",
	"Delete",
	"Move",
	"Grow right",
	"Grow left",
	"Grow up",
	"Grow down",
	"Center horizontal",
}
local origGetLocale = _G.GetLocale
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local tempL = {}
	_G.GetLocale = function() return loc end
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = tempL })
	for _, k in ipairs(phaseBLocaleKeys) do
		assert(type(tempL[k]) == "string" and tempL[k] ~= "", ("missing %s translation for %q"):format(loc, k))
	end
end
_G.GetLocale = origGetLocale

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_studio_ui_check (Fase B): /ar auras Studio editor, spellbook picker, Icon/Bar preview, groups and 10 locales passed")
