-- Exercise Aura Studio Phase C (S3/S4): safe pure-Lua !AR1: export/import codec
-- (no loadstring), Studio Share panel UI, 10 locales, and tools/fork parity.
-- Run with luajit Tests/aura_studio_share_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.class = "MAGE"

_G.InCombatLockdown = function() return false end
_G.UnitAffectingCombat = function() return false end
_G.UnitClass = function() return "Mage", "MAGE" end

do
	local origCreateFrame = CreateFrame
	CreateFrame = function(...)
		local f = origCreateFrame(...)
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
			return fs
		end
		return f
	end
end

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
	[133] = "Fireball",
	[12042] = "Arcane Power",
}
local spellbookItems = {
	{ itemType = 1, spellID = 1459, name = "Arcane Intellect", isPassive = false, isOffSpec = false },
	{ itemType = 1, spellID = 133, name = "Fireball", isPassive = false, isOffSpec = false },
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

local AStr = assert(ns.AuraStrings, "ns.AuraStrings required")
local AE = assert(ns.AuraEngine, "ns.AuraEngine required")
local AS = assert(ns.UI and ns.UI.AuraStudio, "ns.UI.AuraStudio required")
local O = assert(ns.UI and ns.UI.Options, "ns.UI.Options required")

local function readAll(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end

-- 1. Security: AuraStrings must never use loadstring or load()
local codecSrc = readAll(root .. "/AzerothRoute/UI/AuraStrings.lua")
assert(not codecSrc:match("loadstring%s*%("), "AuraStrings must never call loadstring")
assert(not codecSrc:match("[^%w_]load%s*%("), "AuraStrings must never call load()")

-- 2. Codec round-trip: Encode / Decode primitives & nested tables
local sample = {
	v = 1,
	kind = "item",
	item = {
		name = "Fireball (Test!)",
		query = "133",
		exactID = false,
		trigger = "debuff",
		unit = "target",
		onlyMine = true,
		display = "bar",
		width = 185,
		height = 22,
		pandemic = 3.5,
		color = { 0.92, 0.35, 0.21, 1 },
		glow = true,
		sound = false,
	},
}
local encoded = assert(AStr.Encode(sample), "Encode must produce string")
assert(encoded:match("^!AR1:%x%x%x%x:[A-Za-z0-9%-_]+$"), "encoded string must match !AR1:<4HEX>:<B64>: " .. tostring(encoded))

local okDec, decoded = AStr.Decode(encoded)
assert(okDec and type(decoded) == "table", "Decode must succeed on valid string")
assert(decoded.kind == "item" and decoded.item.name == "Fireball (Test!)")
assert(decoded.item.onlyMine == true and decoded.item.exactID == false)
assert(math.abs(decoded.item.pandemic - 3.5) < 0.001)
assert(math.abs(decoded.item.color[1] - 0.92) < 0.001)

-- 3. Codec rejection on corrupted / malicious inputs
local okBad1 = AStr.Decode("")
local okBad2 = AStr.Decode("!WA:2:abc")
local okBad3 = AStr.Decode("!AR1:0000:" .. encoded:match("^!AR1:%x+:(.+)$"))
local okBad4 = AStr.Decode(encoded:sub(1, #encoded - 3))
local okBad5 = AStr.Decode("!AR1:FFFF:" .. string.rep("A", 70000))
assert(not okBad1 and not okBad2 and not okBad3 and not okBad4 and not okBad5, "Decode must reject invalid/tampered/oversized strings")

-- Reject deep nesting (> 8 levels)
local deep = { a = 1 }
local cur = deep
for _ = 1, 12 do cur.child = {}; cur = cur.child end
local okDeep = AStr.Encode(deep)
assert(not okDeep, "Encode must reject excessive nesting depth")

-- 4. Engine export & import: Item, Group (with remapping on collision), and All
local customGroup = AE.SaveGroup({ id = "grp_custom_share", name = "Raid Burn", grow = "DOWN", spacing = 8, pos = { "CENTER", "CENTER", 12, -40 } })
local customItem = AE.SaveItem({
	query = "12042",
	name = "Arcane Power",
	trigger = "buff",
	unit = "player",
	display = "bar",
	width = 210,
	height = 24,
	pandemic = 4,
	color = { 0.35, 0.72, 0.98, 1 },
	group = customGroup.id,
	glow = true,
	sound = true,
})
local item2 = AE.SaveItem({
	query = "1459",
	name = "Arcane Intellect",
	trigger = "missing",
	unit = "player",
	display = "icon",
	size = 40,
	group = customGroup.id,
})

local strItem, countItem = AStr.ExportItem(customItem.id)
assert(strItem and countItem == 1, "ExportItem must export 1 item")
local beforeCount = #AE.GetItems()
local okImp1, resImp1 = AStr.Import(strItem)
assert(okImp1 and resImp1.count == 1, "Import item must succeed with count 1")
assert(#AE.GetItems() == beforeCount + 1, "Import item must append a new aura")
local newItemID = resImp1.itemIDs[1]
assert(newItemID ~= customItem.id, "imported item must receive a fresh unique ID")
local cloned = AE.GetItem(newItemID)
assert(cloned and cloned.display == "bar" and cloned.width == 210 and cloned.sound == true and cloned.glow == true)

local strGrp, countGrp = AStr.ExportGroup(customGroup.id)
assert(strGrp and countGrp == 3, "ExportGroup must export all 3 items in the group")
-- Simulate colliding custom group having different name: import must remap to a new group ID cleanly
AE.SaveGroup({ id = "grp_custom_share", name = "Renamed Local Group", grow = "RIGHT", spacing = 4, pos = { "CENTER", "CENTER", 0, 0 } })
local beforeGroups = #AE.GetGroups()
local okImp2, resImp2 = AStr.Import(strGrp)
assert(okImp2 and resImp2.count == 3, "Import group must import 3 items")
assert(#AE.GetGroups() == beforeGroups + 1, "Import group on conflicting custom group must allocate a new group")
local importedGrpID = resImp2.groupIDs[1]
assert(importedGrpID and importedGrpID ~= "grp_custom_share", "conflicting custom group must get fresh remapped ID")
local grpItem1 = AE.GetItem(resImp2.itemIDs[1])
assert(grpItem1 and grpItem1.group == importedGrpID, "imported group items must point to remapped group ID")

local strAll, countAll = AStr.ExportAll()
assert(strAll and countAll >= 5, "ExportAll must export all configured auras")
local okImp3, resImp3 = AStr.Import(strAll)
assert(okImp3 and resImp3.count == countAll, "Import all must recreate all exported auras")

-- 5. Studio UI Share panel integration
ns.RunCommand("auras")
assert(O.page and O.page.key == "aurastudio", "/ar auras must open aurastudio")
local v = assert(AS.view, "AS.view required")
assert(v.ShareBtn and v.SharePanel and v.ExportItemBtn and v.ExportGroupBtn and v.ExportAllBtn and v.ImportBtn and v.ShareBox and v.ShareStatus,
	"Studio Share controls must exist on AS.view")
assert(not v.SharePanel:IsShown(), "SharePanel must start collapsed")

local hClosed = v.Refresh()
v.ShareBtn:Click("LeftButton")
assert(v.SharePanel:IsShown(), "ShareBtn must toggle SharePanel open")
local hOpen = v.Refresh()
assert(hOpen > hClosed, "Refresh height must grow to accommodate open SharePanel")

v.ExportAllBtn:Click("LeftButton")
local boxText = v.ShareBox:GetText()
assert(boxText and boxText:match("^!AR1:%x+:"), "ExportAllBtn must populate ShareBox with !AR1 string")

local countBeforeUIImport = #AE.GetItems()
v.ImportBtn:Click("LeftButton")
assert(#AE.GetItems() == countBeforeUIImport * 2, "ImportBtn must import string from ShareBox")
assert(v.ShareStatus:GetText():find(tostring(countBeforeUIImport), 1, true), "ShareStatus must report imported count")

local countBeforeBadUI = #AE.GetItems()
v.ShareBox:SetText("not-a-valid-string")
v.ImportBtn:Click("LeftButton")
assert(#AE.GetItems() == countBeforeBadUI, "Invalid string must not add items")
assert(v.ShareStatus:GetText() ~= "", "ShareStatus must display error message")

-- 6. Localization check for Phase C strings across all 9 non-English locales
local phaseCLocaleKeys = {
	"Import / Export",
	"Export aura",
	"Export group",
	"Export all",
	"Import",
	"Paste an !AR1:... string to import, or export above.",
	"Invalid or damaged Aura Studio string.",
	"Exported %d aura(s).",
	"Imported %d aura(s).",
	"Enable Aura Studio",
	"Open Aura Studio",
	"Custom multi-rank buffs, debuffs, missing buffs, cooldowns and procs with icons and progress bars.",
	"Aura Studio + Player Auras",
	"Resources Only",
	"Cooldowns & resources",
}
local origGetLocale = _G.GetLocale
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local tempL = {}
	_G.GetLocale = function() return loc end
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = tempL })
	for _, k in ipairs(phaseCLocaleKeys) do
		assert(type(tempL[k]) == "string" and tempL[k] ~= "", ("missing %s translation for %q"):format(loc, k))
	end
end
_G.GetLocale = origGetLocale

-- 7. Fork parity for T4 files
local mirrors = {
	{ "addon/AzerothRoute/Core/Identity.lua", "tools/fork/files/Core/Identity.lua" },
	{ "addon/AzerothRoute/UI/AuraStrings.lua", "tools/fork/files/UI/AuraStrings.lua" },
	{ "addon/AzerothRoute_Options/UI/Looks/AuraStudio.lua", "tools/fork/files/UI/AuraStudioOptions.lua" },
}
for _, pair in ipairs(mirrors) do
	assert(readAll(pair[1]) == readAll(pair[2]), pair[1] .. " must match " .. pair[2] .. " byte-for-byte")
end
local patchesSrc = readAll("tools/fork/patches.lua")
assert(patchesSrc:find("AuraStrings.lua", 1, true), "tools/fork/patches.lua must include AuraStrings.lua in UI.xml")
assert(loadfile("tools/fork/patches.lua"), "tools/fork/patches.lua failed to compile")

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_studio_share_check (Fase C T4): !AR1 codec, Studio Share UI, 10 locales, and fork parity passed")
