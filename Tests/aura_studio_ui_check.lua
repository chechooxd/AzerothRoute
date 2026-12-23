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

-- What the client's items look like.
_G.C_Item = {
	GetItemIconByID = function(id) return id == 5512 and 135230 or nil end,
	GetItemNameByID = function(id) return id == 5512 and "Healthstone" or nil end,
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
-- The group comes from a list: the opened menu's items, by the text they show.
local function openGroupList()
	local W, items = ns.Widgets, nil
	local show, shown = W.ShowMenu, W.MenuShown
	W.MenuShown = function() return false end
	W.ShowMenu = function(anchor, list) assert(anchor == v.GroupPick, "the list opens under the group's box"); items = list end
	v.GroupPick:Click("LeftButton")
	W.ShowMenu, W.MenuShown = show, shown
	local byText = {}
	for i, it in ipairs(assert(items, "the group's box must open a list")) do
		it.at = i
		if it.text then byText[(it.text:gsub("^%s+", ""):gsub("%s+%(%d+%)$", ""))] = it end
	end
	return items, byText
end
AS.SelectTab("actions")
assert(v.GroupPick:IsShown() and rawget(v, "GroupBtns") == nil, "the group is one box, not a button per group")
local _, groupsByName = openGroupList()
groupsByName[ns.L["Debuffs / DoTs"]].onClick()
v.GrowBtns.UP:Click("LeftButton")

item = AE.GetItem(selID)
assert(item.trigger == "debuff", "TriggerBtns.debuff must persist")
assert(item.unit == "target", "UnitBtns.target must persist")
assert(item.onlyMine == true, "OnlyMineCheck must persist")
assert(item.combatOnly == true, "CombatOnlyCheck must persist")
assert(item.glow == true, "GlowCheck must persist")
assert(item.sound == true, "SoundCheck must persist")
assert(item.group == "grp_dots", "picking a group in the list must assign it")
assert(v.GroupPick.Label:GetText() == ns.L["Debuffs / DoTs"], "the box says the aura's group")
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

-- 4c. The list: standalone first, the current one ticked, a kit's groups under the kit's name, other classes' left
-- out, and the empty ones last
do
	AE.SaveGroups({
		{ id = "grp_empty", name = "Old import" },
		{ id = "grp_kit_paladin", name = "Paladin kit", classOnly = "PALADIN" },
		{ id = "grp_kit_paladin_x", name = "Seals", parent = "grp_kit_paladin", classOnly = "PALADIN" },
	})
	local items, byName = openGroupList()
	assert(items[1].text == ns.L["Standalone"] or items[1].text:find(ns.L["Standalone"], 1, true), "standalone comes first")
	assert(byName[ns.L["Debuffs / DoTs"]].checked and not items[1].checked, "the aura's group is ticked")
	assert(byName["Debuffs / DoTs"].text:find("%(%d+%)$"), "each group says how many auras it has")
	assert(not byName["Paladin kit"] and not byName.Seals, "another class's groups are not offered")
	local kitGroups, header = 0, nil
	for _, it in ipairs(items) do
		if it.disabled then header = it end
		if header and it.text and it.text:match("^%s") then kitGroups = kitGroups + 1 end
	end
	assert(header and not header.onClick and kitGroups >= 2, "a kit's groups stand under the kit's name, which is no choice")
	assert(byName["Old import"].at > byName[ns.L["Debuffs / DoTs"]].at and byName["Old import"].at > header.at, "groups without auras come last")
	items[1].onClick()
	assert(AE.GetItem(selID).group == "" and v.GroupPick.Label:GetText() == ns.L["Standalone"], "an aura can leave its group")
	byName[ns.L["Debuffs / DoTs"]].onClick()
	AE.DeleteGroup("grp_empty"); AE.DeleteGroup("grp_kit_paladin", true)
end

-- 4d. Each trigger offers what it understands, and it reaches the aura
do
	AS.Select(selID)
	AS.SelectTab("trigger")
	local function pick(trigger) v.TriggerBtns[trigger]:Click("LeftButton") return AE.GetItem(selID) end
	pick("cooldown")
	assert(v.CdShowBtns.always:IsShown() and not v.ModeBtns.normal:IsShown() and not v.OnlyMineRow:IsShown() and not v.UnitBtns.player:IsShown(),
		"a cooldown says when it shows, and has no aura options")
	assert(v.CdShowBtns.always.psPrimary, "a cooldown shows always until told otherwise")
	v.CdShowBtns.ready:Click("LeftButton")
	item = AE.GetItem(selID)
	assert(item.showOnReady and not item.showOnCooldown and v.CdShowBtns.ready.psPrimary, "'ready' must persist")
	v.CdShowBtns.cooldown:Click("LeftButton")
	item = AE.GetItem(selID)
	assert(item.showOnCooldown and not item.showOnReady, "'on cooldown' must replace 'ready'")
	v.CdShowBtns.always:Click("LeftButton")
	item = AE.GetItem(selID)
	assert(not item.showOnCooldown and not item.showOnReady, "'always' must clear both")

	pick("cooldown_aura")
	assert(v.WatchBox:IsShown() and v.UnitBtns.target:IsShown() and v.OnlyMineRow:IsShown(), "cooldown + aura asks which aura, on whom and whose")
	v.UnitBtns.target:Click("LeftButton")
	v.OnlyMineCheck:Click("LeftButton")
	v.WatchDebuffCheck:Click("LeftButton")
	v.WatchBox:SetText("133")
	v.WatchBox:GetScript("OnEnterPressed")(v.WatchBox)
	item = AE.GetItem(selID)
	assert(item.auraUnit == "target" and item.auraOnlyMine and item.auraDebuff and item.auraQuery == "133", "the aura half must persist")

	pick("power")
	v.PowerTypeBtns[3]:Click("LeftButton")
	assert(AE.GetItem(selID).powerType == 3 and v.UnitBtns.target:IsShown(), "power says which one, and whose")
	pick("swing")
	v.SwingBtns.off:Click("LeftButton")
	assert(AE.GetItem(selID).swingHand == "off", "a swing timer says which weapon")

	pick("item_cd")
	assert(v.ItemIDBox:IsShown() and not v.SpellBox:IsShown() and v.CdShowBtns.always:IsShown(), "an item is told by its ID, not by a spell")
	v.ItemIDBox:SetText("5512")
	v.ItemIDBox:GetScript("OnEnterPressed")(v.ItemIDBox)
	item = AE.GetItem(selID)
	assert(item.itemID == 5512 and item.name == "Healthstone", "the item gives the aura its name")
	AS.SelectTab("display")
	v.DisplayBtns.icon:Click("LeftButton")
	assert(v.PreviewBox.IconFrame._tex:GetTexture() == 135230, "and its icon")

	-- the parts of an icon and of a bar
	for _, part in ipairs({ "ShowTimer", "ShowSwipe", "ShowStacks" }) do
		local field = part:sub(1, 1):lower() .. part:sub(2)
		assert(v[part .. "Row"]:IsShown() and AE.GetItem(selID)[field], part .. " starts on")
		v[part .. "Check"]:Click("LeftButton")
		assert(AE.GetItem(selID)[field] == false, part .. " must switch off")
		v[part .. "Check"]:Click("LeftButton")
	end
	local height = v.IconHeightRow
	height.Minus:Click("LeftButton")
	item = AE.GetItem(selID)
	assert(item.iconHeight == item.size - 4 and not v.PanRow:IsShown(), "an icon can be lower than wide; the expiry alert is only for auras")
	height.Plus:Click("LeftButton")
	assert(AE.GetItem(selID).iconHeight == 0, "back to its width it is square again")
	v.DisplayBtns.bar:Click("LeftButton")
	assert(v.ShowNameRow:IsShown() and v.BarElapsedRow:IsShown() and v.BarVerticalRow:IsShown() and not v.ShowSwipeRow:IsShown(), "a bar has a name, a way to fill and no sweep")
	v.BarElapsedCheck:Click("LeftButton"); v.BarVerticalCheck:Click("LeftButton"); v.ShowNameCheck:Click("LeftButton")
	item = AE.GetItem(selID)
	assert(item.barElapsed and item.barVertical and item.showName == false, "the bar's options must persist")

	AS.SelectTab("trigger")
	pick("debuff")
	assert(v.ModeBtns.normal:IsShown() and v.OnlyMineRow:IsShown() and not v.CdShowBtns.always:IsShown() and not v.WatchBox:IsShown(), "a debuff has its own options back")
	v.MaxStacksRow.Plus:Click("LeftButton")
	v.MultiSlotCheck:Click("LeftButton")
	v.MaxSlotsRow.Plus:Click("LeftButton")
	item = AE.GetItem(selID)
	assert(item.maxStacks == 1 and item.multiSlot and item.maxSlots == 7, "stack limit and strip length must persist")
	v.MultiSlotCheck:Click("LeftButton")
	assert(not v.MaxSlotsRow:IsShown(), "the strip's length is only for a strip")
	v.UnitBtns.target:Click("LeftButton")
end

-- 4e. A new aura is on screen and in the list: with the selected one if its group is this class's
do
	AE.SaveGroup({ id = "grp_first", name = "First", classOnly = "WARRIOR" })
	local before = AE.GetItem(selID).group
	v.NewBtn:Click("LeftButton")
	local fresh = AE.GetItem(AS.SelectedID())
	assert(fresh.id ~= selID and fresh.group == before, "a new aura joins the selected one's group")
	local listed = false
	for _, row in ipairs(v.TreeRows) do listed = listed or (row:IsShown() and row._itemID == fresh.id) end
	assert(listed, "a new aura must be in the list on the left")
	AE.DeleteItem(fresh.id)

	local kitGroup
	for _, g in ipairs(AE.GetGroups()) do if g.parent ~= "" and g.grow == "STATIC" then kitGroup = g break end end
	local other = AE.SaveItem({ name = "Warrior's", query = "133", group = "grp_first" })
	AS.Select(other.id)
	v.NewBtn:Click("LeftButton")
	fresh = AE.GetItem(AS.SelectedID())
	local g = fresh.group ~= "" and AE.GetGroup(fresh.group)
	assert(fresh.group ~= "grp_first" and (not g or not g.classOnly or g.classOnly == "MAGE"), "a new aura never lands in another class's group")
	AE.DeleteItem(fresh.id); AE.DeleteItem(other.id); AE.DeleteGroup("grp_first")

	-- A template brings back its group.
	AE.DeleteGroup("grp_missing")
	local tpl = AE.AddTemplateAura({ name = "Fireball", query = "133", trigger = "missing", group = "grp_missing" })
	assert(AE.GetGroup("grp_missing") and AE.GetItem(tpl.id).group == "grp_missing", "a template must bring its group back")
	AE.DeleteItem(tpl.id)
	AS.Select(selID)
end

-- 4f. Weapon enchants, casts and totems, and the marks on a bar
do
	local function enter(box, text) box:SetText(text); box:GetScript("OnEnterPressed")(box) end
	v.NewBtn:Click("LeftButton")
	local id = AS.SelectedID()
	local function pick(trigger) AS.SelectTab("trigger"); v.TriggerBtns[trigger]:Click("LeftButton") return AE.GetItem(id) end
	item = pick("enchant")
	assert(item.trigger == "enchant" and item.name == ns.L_Aura("Weapon enchant"), "a new aura takes its trigger's name, not " .. item.name)
	assert(v.NameBox:IsShown() and not v.SpellBox:IsShown() and v.SwingBtns.off:IsShown() and v.ModeBtns.always:IsShown() and not v.UnitBtns.player:IsShown(),
		"an enchant asks for a name, a weapon and when to show")
	assert(not v.WarnRow:IsShown(), "a warning before the end is only for what is missing")
	v.SwingBtns.off:Click("LeftButton"); v.ModeBtns.missing_or_expiring:Click("LeftButton")
	v.WarnRow.Plus:Click("LeftButton"); v.WarnRow.Plus:Click("LeftButton")
	item = AE.GetItem(id)
	assert(item.swingHand == "off" and item.mode == "missing_or_expiring" and item.pandemic == 60, "weapon, mode and warning must persist: " .. item.pandemic)
	enter(v.NameBox, "Poison!")
	assert(AE.GetItem(id).name == "Poison!", "its name is what the box says")

	pick("cast")
	assert(v.UnitBtns.focus:IsShown() and v.InterruptRow:IsShown() and not v.ModeBtns.normal:IsShown() and not v.SwingBtns.off:IsShown(), "a cast asks whose")
	v.UnitBtns.focus:Click("LeftButton"); v.InterruptCheck:Click("LeftButton")
	item = AE.GetItem(id)
	assert(item.unit == "focus" and item.interruptOnly and item.name == "Poison!", "whose cast, and which, must persist")

	pick("totem")
	v.TotemBtns[2]:Click("LeftButton")
	assert(AE.GetItem(id).totemSlot == 2 and v.ModeBtns.always:IsShown() and not v.InterruptRow:IsShown(), "a totem says which")

	AS.SelectTab("display")
	assert(not v.MarksBox:IsShown(), "marks are for bars")
	v.DisplayBtns.bar:Click("LeftButton")
	assert(v.MarksBox:IsShown() and v.MarksHint:IsShown(), "a bar takes marks")
	enter(v.MarksBox, "0,4 ; 30 %")
	assert(AE.GetItem(id).marks == "0.4, 30%" and v.MarksBox:GetText() == "0.4, 30%", "the box shows what was understood")
	local lines = 0
	for _, m in ipairs(v.PreviewBox.Bar._arMarks or {}) do lines = lines + (m.line:IsShown() and 1 or 0) end
	assert(lines == 2, "and the preview draws them")
	-- Typed and left without Enter: it is kept, on the aura it was typed for. Escape takes it back.
	v.MarksBox:SetText("1.5")
	local leave = v.MarksBox:GetScript("OnEditFocusLost")
	AS.Select(selID)
	v.MarksBox._aura, v.MarksBox._saved = id, "0.4, 30%"
	v.MarksBox:SetText("1.5"); leave(v.MarksBox)
	assert(AE.GetItem(id).marks == "1.5" and AE.GetItem(selID).marks == "", "what is typed is kept when the box is left, on its aura")
	AS.Select(id)
	v.MarksBox:SetText("9"); v.MarksBox:GetScript("OnEscapePressed")(v.MarksBox); leave(v.MarksBox)
	assert(AE.GetItem(id).marks == "1.5" and v.MarksBox:GetText() == "1.5", "Escape changes nothing")
	local timed = v.MarksHint:GetText()
	pick("power"); AS.SelectTab("display")
	assert(v.MarksBox:IsShown() and v.MarksHint:GetText() ~= timed and not v.BarElapsedRow:IsShown(), "power counts in its own unit, and no time passes on it")
	pick("proc"); AS.SelectTab("display")
	assert(not v.MarksBox:IsShown(), "a proc measures nothing")
	AE.DeleteItem(id)
	AS.Select(selID)
end

-- 4g. The list: found by name, moved inside its group, and the empty groups gone
do
	local function rows()
		local out = {}
		for _, r in ipairs(v.TreeRows) do if r:IsShown() then out[#out + 1] = r end end
		return out
	end
	AE.SaveGroup({ id = "grp_list", name = "Lista", grow = "RIGHT" })
	local ids = AE.SaveItems({
		{ id = "l1", name = "Álamo", query = "", trigger = "enchant", group = "grp_list" },
		{ id = "l2", name = "Beta", query = "", trigger = "enchant", group = "grp_list" },
		{ id = "l3", name = "Gamma", query = "", trigger = "enchant", group = "grp_list" },
	})
	AS.Select("l2")
	local all = #rows()
	v.ListBox:SetText("alamo")
	v.ListBox:GetScript("OnTextChanged")(v.ListBox, true)
	local found = rows()
	assert(#found == 1 and found[1]._itemID == "l1", "an aura is found by its name, whatever its accents: " .. #found)
	v.ListBox:SetText("lista"); v.ListBox:GetScript("OnTextChanged")(v.ListBox, true)
	assert(#rows() == 3, "a group's name finds its auras")
	v.ListBox:SetText("zzz"); v.ListBox:GetScript("OnTextChanged")(v.ListBox, true)
	assert(#rows() == 0 and v.ListNone:IsShown(), "and it says when there is none")
	v.ListBox:SetText(""); v.ListBox:GetScript("OnTextChanged")(v.ListBox, true)
	assert(#rows() == all and not v.ListNone:IsShown(), "an empty box shows them all")

	local function order()
		local out = {}
		for _, it in ipairs(AE.GetItems()) do if it.group == "grp_list" then out[#out + 1] = it.id end end
		return table.concat(out, " ")
	end
	local function selectedRow() for _, r in ipairs(rows()) do if r._itemID == AS.SelectedID() then return r end end end
	local r = selectedRow()
	assert(r.Up:IsShown() and r.Down:IsShown(), "the selected aura can go up and down its group")
	r.Up:Click("LeftButton")
	assert(order() == "l2 l1 l3" and not selectedRow().Up:IsShown(), "up it goes; the first can go no further")
	selectedRow().Down:Click("LeftButton"); selectedRow().Down:Click("LeftButton")
	assert(order() == "l1 l3 l2" and not selectedRow().Down:IsShown(), "and down: " .. order())
	local g = AE.GetGroup("grp_list"); g.sortBy = "name"; AE.SaveGroup(g)
	AS.Select("l2")
	local names = {}
	for _, row in ipairs(rows()) do if AE.GetItem(row._itemID).group == "grp_list" then names[#names + 1] = row._itemID end end
	assert(names[1] == "l2" and names[2] == "l3" and names[3] == "l1", "the list follows the order on screen: " .. table.concat(names, " "))
	assert(AE.MoveItem("l2", 1) and AE.GetGroup("grp_list").sortBy == "none", "moving one ends an order by name")

	AS.SelectTab("actions")
	assert(not v.OffsetXRow:IsShown(), "a row places its auras by itself")
	v.GrowBtns.STATIC:Click("LeftButton")
	assert(v.OffsetXRow:IsShown() and not selectedRow().Up:IsShown(), "in a free group each aura has its place")
	v.OffsetXRow.Plus:Click("LeftButton"); v.OffsetYRow.Minus:Click("LeftButton")
	assert(AE.GetItem("l2").offsetX == 2 and AE.GetItem("l2").offsetY == -2, "moved step by step")

	AE.SaveGroup({ id = "grp_void", name = "Void" }); AE.SaveGroup({ id = "grp_void_child", name = "Void child", parent = "grp_void" })
	AE.SaveGroup({ id = "grp_parent", name = "Parent" })
	g = AE.GetGroup("grp_list"); g.parent = "grp_parent"; AE.SaveGroup(g)
	AS.Select("l1")
	local before, empty = #AE.GetItems(), #AE.EmptyGroups()
	assert(empty >= 2 and v.EmptyGroupsBtn:IsShown() and v.EmptyGroupsBtn.Label:GetText():find("(" .. empty .. ")", 1, true), "the button says how many groups are empty")
	v.EmptyGroupsBtn:Click("LeftButton")
	assert(AE.GetGroup("grp_void"), "one click deletes nothing")
	v.EmptyGroupsBtn:Click("LeftButton")
	assert(not AE.GetGroup("grp_void") and not AE.GetGroup("grp_void_child"), "the second one deletes the empty groups")
	assert(AE.GetGroup("grp_parent") and AE.GetGroup("grp_list") and #AE.GetItems() == before, "a group that holds a group with auras stays, and every aura")
	assert(#AE.EmptyGroups() == 0 and not v.EmptyGroupsBtn:IsShown(), "with none left the button goes")
	AE.DeleteGroup("grp_parent", true)
	AE.SaveGroups(AE.DEFAULT_GROUPS)
	AS.Select(selID)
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
