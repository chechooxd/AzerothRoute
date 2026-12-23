-- Exercise S6: WeakAuras / EverAuras / ForeverAuras (!WA:2! and legacy v1 !) import
-- via vendored LibStub, LibDeflate, LibSerialize, AceSerializer-3.0, plus C_EncodingUtil
-- native Forever path, zero loadstring/custom Lua safety, SharePanel paste buffer & 9 locales.
-- Run with luajit Tests/aura_wa_import_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"
mock.player.class = "MAGE"

_G.InCombatLockdown = function() return false end
_G.UnitAffectingCombat = function() return false end
_G.UnitClass = function() return "Mage", "MAGE", 8 end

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
		f.SetMaxLetters = function(s, n) s._maxLetters = n end
		f.SetMaxBytes = function(s, n) s._maxBytes = n end
		local origFS = f.CreateFontString
		f.CreateFontString = function(self, ...)
			local fs = origFS(self, ...)
			local origSetText = fs.SetText
			fs.GetFont = function(s) if s._font then return unpack(s._font) end return nil end
			fs.SetFont = function(s, p, sz, fl) if p then s._font = { p, sz, fl }; s._fontSet = true end return true end
			fs.SetFontObject = function(s, obj) if obj then s._font = { "Fonts\\FRIZQT__.TTF", 12, "" }; s._fontSet = true end end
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
	CompressionMethod = { Deflate = 0, Zlib = 1, Gzip = 2 },
}
_G.CreateColor = function(r, g, b, a)
	return { r = r, g = g, b = b, a = a or 1, GetRGB = function(self) return self.r, self.g, self.b end }
end

local spellNames = {
	[1459] = "Arcane Intellect",
	[133] = "Fireball",
	[12042] = "Arcane Power",
	[172] = "Corruption",
	[5512] = "Healthstone",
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
		local f = assert(io.open(path, "rb"))
		local c = f:read("*a")
		f:close()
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
			if p:sub(-4) == ".lua" then
				assert(loadfile(p))(name, namespace)
			elseif p:sub(-4) == ".xml" then
				loadManifest(p)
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
local WAI = assert(ns.AuraWAImport, "ns.AuraWAImport must be loaded")

-- 1. Static security check: zero loadstring / load() in AuraStrings, AuraWAImport & Libs/
local function readAll(path)
	local f = assert(io.open(path, "rb"))
	local s = f:read("*a")
	f:close()
	return s
end

for _, path in ipairs({
	root .. "/AzerothRoute/UI/AuraStrings.lua",
	root .. "/AzerothRoute/UI/AuraWAImport.lua",
	root .. "/AzerothRoute/Libs/LibStub/LibStub.lua",
	root .. "/AzerothRoute/Libs/LibDeflate/LibDeflate.lua",
	root .. "/AzerothRoute/Libs/LibSerialize/LibSerialize.lua",
	root .. "/AzerothRoute/Libs/AceSerializer-3.0/AceSerializer-3.0.lua",
}) do
	local src = readAll(path)
	assert(not src:match("loadstring%s*%("), path .. " must never call loadstring")
	assert(not src:match("[^%w_]load%s*%("), path .. " must never call load()")
end

-- 2. Helpers to generate authentic !WA:2! and legacy v1 ! strings via vendored libs
local LS = assert(_G.LibStub("LibSerialize"), "LibSerialize must register in LibStub")
local LD = assert(_G.LibStub("LibDeflate"), "LibDeflate must register in LibStub")
local AS3 = assert(_G.LibStub("AceSerializer-3.0"), "AceSerializer-3.0 must register in LibStub")

local function encodeWA2(payload)
	local serialized = LS:SerializeEx({ errorOnUnserializableType = false }, payload)
	local compressed = LD:CompressDeflate(serialized, { level = 9 })
	return "!WA:2!" .. LD:EncodeForPrint(compressed)
end

local function encodeWA1(payload)
	local serialized = AS3:Serialize(payload)
	local compressed = LD:CompressDeflate(serialized, { level = 9 })
	return "!" .. LD:EncodeForPrint(compressed)
end

-- 3. Decompression path verification: LibDeflate fallback AND native C_EncodingUtil preference
local simplePayload = {
	m = "d",
	v = 2000,
	s = "5.0.0",
	d = {
		id = "Native Decompress Check",
		regionType = "icon",
		triggers = {
			{ trigger = { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true, auranames = { "Arcane Intellect" } } },
		},
	},
}
local simpleWA2 = encodeWA2(simplePayload)
assert(WAI.IsWAString(simpleWA2), "IsWAString must recognize !WA:2! string")

-- 3a. Fallback when C_EncodingUtil has no DecompressString function
_G.C_EncodingUtil = {}
local okFall, decFall = WAI.DecodeString(simpleWA2)
assert(okFall and type(decFall) == "table" and decFall.d.id == "Native Decompress Check",
	"LibDeflate fallback decompression must decode !WA:2!")

-- 3b. Native C_EncodingUtil.DecompressString preferred when available
local nativeCalls = 0
_G.C_EncodingUtil = {
	DecompressString = function(raw, method)
		assert(method == Enum.CompressionMethod.Deflate, "must pass Enum.CompressionMethod.Deflate")
		nativeCalls = nativeCalls + 1
		return LD:DecompressDeflate(raw)
	end,
}
local okNat, decNat = WAI.DecodeString(simpleWA2)
assert(okNat and nativeCalls == 1 and decNat.d.id == "Native Decompress Check",
	"native C_EncodingUtil.DecompressString must be preferred when available")
_G.C_EncodingUtil = {}

-- 4. WeakAuras single aura (!WA:2!)
local waSingle = encodeWA2({
	m = "d",
	v = 2000,
	s = "5.14.0",
	d = {
		id = "Corruption Tracker",
		regionType = "icon",
		width = 44,
		height = 44,
		color = { 0.72, 0.34, 0.96, 1 },
		triggers = {
			{
				trigger = {
					type = "aura2",
					debuffType = "HARMFUL",
					unit = "target",
					ownOnly = true,
					useName = true,
					auranames = { "Corruption" },
					useStacks = true,
					stacks = "2",
					use_debuffClass = true,
					debuffClass = { magic = true },
					isStealable = true,
				},
			},
		},
		subRegions = {
			{
				type = "subglow",
				glow = true,
				glowType = "Pixel",
				useGlowColor = true,
				glowColor = { 1, 0.4, 0.2, 1 },
			},
		},
		actions = {
			start = {
				do_sound = true,
				sound = 8960,
			},
		},
		conditions = {
			{
				check = { trigger = 1, variable = "expirationTime", op = "<=", value = "4" },
				changes = { { property = "glow", value = true }, { property = "color", value = { 1, 0.2, 0.1, 1 } } },
			},
		},
		load = {
			combat = true,
			use_combat = true,
			use_class = true,
			class = { single = "WARLOCK" },
			use_size = true,
			size = { single = "raid" },
			use_stance = true,
			stance = { single = 2 },
		},
	},
})

local ok1, res1 = AStr.Import(waSingle)
assert(ok1 and res1 and res1.count == 1 and res1.format == "wa2" and res1.source == "WeakAuras",
	"WeakAuras single aura import must succeed with format=wa2, source=WeakAuras")
local it1 = assert(AE.GetItem(res1.itemIDs[1]), "imported WA item must exist in AuraEngine")
assert(it1.name == "Corruption Tracker" and it1.display == "icon" and it1.size == 44, "icon size and name must translate")
assert(it1.trigger == "debuff" and it1.unit == "target" and it1.onlyMine == true and it1.query == "Corruption",
	"aura2 trigger fields must map to debuff/target/onlyMine/query")
assert(it1.minStacks == 2 and it1.dispelType == "Magic" and it1.stealable == true,
	"stacks, dispelType, and stealable must translate")
assert(it1.glow == true and it1.glowStyle == "pixel" and math.abs(it1.glowColor[1] - 1) < 0.01,
	"subglow Pixel and glowColor must translate")
assert(it1.sound == true and it1.soundKit == "readycheck", "sound ID 8960 must map to readycheck")
assert(it1.pandemic == 4, "expirationTime <= 4 condition must set pandemic=4")
assert(it1.combatOnly == true and it1.classOnly == "WARLOCK" and it1.instanceOnly == "raid" and it1.stanceOnly == 2,
	"load conditions combat/class/instance/stance must translate")

-- 5. EverAuras dynamic group (!WA:2!, isM33kAuras = true) with 6 diverse children + collision remap
local eaGroupStr = encodeWA2({
	m = "d",
	v = 2000,
	s = "1.60.1-everauras",
	isM33kAuras = true,
	d = {
		id = "Burn Pack",
		regionType = "dynamicgroup",
		grow = "HORIZONTAL",
		space = 8,
		xOffset = 10,
		yOffset = -20,
		controlledChildren = { "Arcane Power CD", "Mana Gate", "Execute HP", "Healthstone CD", "Fireball Usable", "Hot Streak Overlay" },
	},
	c = {
		{
			id = "Arcane Power CD",
			regionType = "aurabar",
			width = 220,
			height = 24,
			inverse = true,
			barColor = { 0.4, 0.6, 1, 1 },
			backgroundColor = { 0.1, 0.1, 0.2, 0.8 },
			triggers = {
				{ trigger = { type = "status", event = "Cooldown Progress (Spell)", spellName = "Arcane Power", genericShowOn = "showOnCooldown" } },
			},
		},
		{
			id = "Mana Gate",
			regionType = "text",
			displayText = "%p",
			fontSize = 18,
			color = { 0.2, 0.7, 1, 1 },
			triggers = {
				{
					trigger = {
						type = "status",
						event = "Power",
						unit = "player",
						use_powertype = true,
						powertype = 0,
						use_percentpower = true,
						percentpower = "30",
						percentpower_operator = "<=",
					},
				},
			},
		},
		{
			id = "Execute HP",
			regionType = "progresstexture",
			width = 64,
			height = 64,
			foregroundColor = { 0.9, 0.2, 0.2, 1 },
			triggers = {
				{
					trigger = {
						type = "status",
						event = "Health",
						unit = "target",
						use_percenthealth = true,
						percenthealth = "35",
						percenthealth_operator = "<=",
					},
				},
			},
		},
		{
			id = "Healthstone CD",
			regionType = "icon",
			width = 38,
			height = 38,
			triggers = {
				{ trigger = { type = "status", event = "Cooldown Progress (Item)", itemName = 5512, genericShowOn = "showOnReady" } },
			},
		},
		{
			id = "Fireball Usable",
			regionType = "icon",
			width = 40,
			height = 40,
			triggers = {
				{ trigger = { type = "status", event = "Action Usable", spellName = 133, use_range = true } },
			},
		},
		{
			id = "Hot Streak Overlay",
			regionType = "texture",
			width = 80,
			height = 80,
			triggers = {
				{ trigger = { type = "event", event = "Spell Activation Overlay", spellName = "Fireball" } },
			},
		},
	},
})

local ok2, res2 = AStr.Import(eaGroupStr)
assert(ok2 and res2.count == 6 and res2.source == "EverAuras" and res2.format == "wa2",
	"EverAuras dynamic group import must import 6 children with source=EverAuras")
assert(res2.groupIDs and res2.groupIDs[1], "group must be created and returned in groupIDs")
local burnGrp = assert(AE.GetGroup(res2.groupIDs[1]), "Burn Pack group must exist")
assert(burnGrp.name == "Burn Pack" and burnGrp.grow == "CENTER_H" and burnGrp.spacing == 8 and burnGrp.collapse == true,
	"dynamicgroup HORIZONTAL spacing=8 must map cleanly")

local byName = {}
for _, id in ipairs(res2.itemIDs) do
	local it = AE.GetItem(id)
	assert(it and it.group == burnGrp.id, "each child must belong to Burn Pack group")
	byName[it.name] = it
end

local cdBar = assert(byName["Arcane Power CD"])
assert(cdBar.display == "bar" and cdBar.trigger == "cooldown" and cdBar.width == 220 and cdBar.height == 24
	and cdBar.barElapsed == true and cdBar.barReverse == false and cdBar.showOnCooldown == true and cdBar.showOnReady == false,
	"aurabar + Cooldown Progress (Spell) with inverse=true must set barElapsed without reversing bar anchors")
assert(cdBar.color and math.abs(cdBar.color[3] - 1) < 0.01 and cdBar.bgColor and math.abs(cdBar.bgColor[4] - 0.8) < 0.01,
	"barColor and backgroundColor must map")

local pwrTxt = assert(byName["Mana Gate"])
assert(pwrTxt.display == "text" and pwrTxt.trigger == "power" and pwrTxt.powerType == 0
	and pwrTxt.powerGate == "<=" and pwrTxt.powerThreshold == 30 and pwrTxt.textFormat == "%p" and pwrTxt.fontSize == 18,
	"Power trigger and text display must map")

local hpPT = assert(byName["Execute HP"])
assert(hpPT.display == "progresstexture" and hpPT.trigger == "health" and hpPT.unit == "target"
	and hpPT.healthGate == "<=" and hpPT.healthThreshold == 35,
	"Health trigger and progresstexture display must map")

local itemCD = assert(byName["Healthstone CD"])
assert(itemCD.display == "icon" and itemCD.trigger == "item_cd" and itemCD.itemID == 5512 and itemCD.showOnReady == true,
	"Cooldown Progress (Item) must map to item_cd + itemID")

local usable = assert(byName["Fireball Usable"])
assert(usable.trigger == "usable" and usable.rangeCheck == true and usable.query == "133" and usable.exactID == true,
	"Action Usable + use_range must map to usable + rangeCheck")

local procTex = assert(byName["Hot Streak Overlay"])
assert(procTex.display == "overlay" and procTex.trigger == "proc",
	"texture + Spell Activation Overlay must map to overlay + proc")

-- Collision remap test: rename local group, re-import same string -> must allocate new group ID instead of clobbering
burnGrp.name = "Renamed Local Burn Pack"
AE.SaveGroup(burnGrp)
local groupsBeforeRemap = #AE.GetGroups()
local ok2b, res2b = AStr.Import(eaGroupStr)
assert(ok2b and #AE.GetGroups() == groupsBeforeRemap + 1 and res2b.groupIDs[1] ~= burnGrp.id,
	"re-importing renamed colliding group must allocate a new remapped group ID")
assert(AE.GetGroup(burnGrp.id).name == "Renamed Local Burn Pack", "existing renamed local group must not be overwritten")

-- 6. ForeverAuras secretAura (!WA:2!, internalVersion = 91)
local faStr = encodeWA2({
	m = "d",
	v = 2000,
	s = "ForeverAuras-1.0",
	d = {
		id = "Forever Missing AI",
		regionType = "icon",
		internalVersion = 91,
		triggers = {
			{
				trigger = {
					type = "secretAura",
					unit = "player",
					debuffType = "HELPFUL",
					secretUseRankSpellIDs = true,
					auraRankSpellIDs = { "1459" },
					secretShowOn = "showOnMissing",
					nativeFilters = { PLAYER = true },
				},
			},
		},
		load = {
			use_class_and_spec = true,
			class_and_spec = { single = 1482 },
		},
	},
})
local ok3, res3 = AStr.Import(faStr)
assert(ok3 and res3.count == 1 and res3.source == "ForeverAuras", "ForeverAuras secretAura must be identified")
local it3 = AE.GetItem(res3.itemIDs[1])
assert(it3.trigger == "missing" and it3.query == "1459" and it3.exactID == false and it3.onlyMine == true and it3.classOnly == "MAGE",
	"secretAura rank IDs, showOnMissing, PLAYER filter, and spec 1482->MAGE must translate")

-- 7. Custom Lua safety: must NEVER execute custom code, must sanitize %c -> %p and report customLua warning
local customRan = false
_G.__WA_TEST_SENTINEL = function() customRan = true end
local customStr = encodeWA2({
	m = "d",
	v = 2000,
	d = {
		id = "Custom Lua Test",
		regionType = "text",
		displayText = "%c",
		triggers = {
			{
				trigger = {
					type = "custom",
					custom = "_G.__WA_TEST_SENTINEL(); error('must never run')",
				},
			},
		},
		actions = {
			start = {
				do_custom = true,
				custom = "_G.__WA_TEST_SENTINEL(); error('must never run')",
			},
		},
	},
})
local ok4, res4 = AStr.Import(customStr)
assert(not customRan, "custom Lua code must never execute")
assert(ok4 and res4.count == 1 and res4.warnings and res4.warnings.customLua >= 1,
	"custom Lua aura must still import safe visual shell and count warnings.customLua")
local it4 = AE.GetItem(res4.itemIDs[1])
assert(it4.textFormat == "%p", "%c dynamic custom text must sanitize to %p")
_G.__WA_TEST_SENTINEL = nil

-- Finish-only custom action (actions.start == nil) must still count customLua
local finishCustomStr = encodeWA2({
	m = "d",
	v = 2000,
	d = {
		id = "Finish Custom Only",
		regionType = "icon",
		triggers = { { trigger = { type = "aura2", unit = "player", debuffType = "HELPFUL", useName = true, auranames = { "Arcane Intellect" } } } },
		actions = { finish = { do_custom = true, custom = "error('never')" } },
	},
})
local okFinishCustom, resFinishCustom = AStr.Import(finishCustomStr)
assert(okFinishCustom and resFinishCustom.warnings and resFinishCustom.warnings.customLua >= 1,
	"actions.finish.do_custom without actions.start must still increment warnings.customLua")

-- 8. Legacy WeakAuras v1 (! + Deflate + AceSerializer-3.0)
local wa1Str = encodeWA1({
	m = "d",
	v = 1421,
	d = {
		id = "Legacy V1 Frostbolt",
		regionType = "icon",
		triggers = {
			{ trigger = { type = "aura", spellName = "Frostbolt", unit = "target", debuffType = "HARMFUL", ownOnly = true } },
		},
	},
})
local ok5, res5 = AStr.Import(wa1Str)
assert(ok5 and res5.count == 1 and res5.format == "wa1", "legacy v1 ! string must decode and import")
local it5 = AE.GetItem(res5.itemIDs[1])
assert(it5.name == "Legacy V1 Frostbolt" and it5.trigger == "debuff" and it5.query == "Frostbolt" and it5.onlyMine == true)

-- 9. Rejection & !AR1: preservation
local bad1 = AStr.Import("!WA:2!definitelynotvalid")
local bad2 = AStr.Import(encodeWA2({ m = "dR", d = { id = "not-display" } }))
local bad3 = AStr.Import("!WA:2!")
local bad4 = AStr.Import("!WA:2!" .. string.rep("A", 270000))
assert(not bad1 and not bad2 and not bad3 and not bad4, "corrupted/wrong-message/empty/oversized WA strings must fail cleanly")
local okBadAr = AStr.Decode("!WA:2:abc")
assert(not okBadAr, "AStr.Decode must remain strict for !AR1: only")

-- !AR1: round-trip must return format=ar1 and work identically
local arStr, arCnt = AStr.ExportItem(it1.id)
assert(arStr and arStr:match("^!AR1:") and arCnt == 1)
local okArImp, resArImp = AStr.Import(arStr)
assert(okArImp and resArImp.count == 1 and resArImp.format == "ar1")

-- 10. Studio UI SharePanel: direct SetText, OnChar bulk paste buffer, Export clearing, and 9 locales
ns.RunCommand("auras")
assert(O.page and O.page.key == "aurastudio")
local v = assert(AS.view, "AS.view required")
v.ShareBtn:Click("LeftButton")
assert(v.SharePanel:IsShown())

-- 10a. Direct SetText import shows source/warning in ShareStatus
local beforeDirect = #AE.GetItems()
v.ShareBox:SetText(customStr)
v.ImportBtn:Click("LeftButton")
assert(#AE.GetItems() == beforeDirect + 1, "ShareBox direct WA import must append aura")
assert(v.ShareStatus:GetText():find("WeakAuras", 1, true), "ShareStatus must display source name")

-- 10b. Bulk OnChar paste capture (>20 chars in same frame -> preview in ShareBox, full import on ImportBtn)
local beforePaste = #AE.GetItems()
v.ShareBox:SetText("")
local onChar = assert(v.ShareBox:GetScript("OnChar"), "ShareBox must attach OnChar anti-freeze handler")
for i = 1, #eaGroupStr do
	onChar(v.ShareBox, eaGroupStr:sub(i, i))
end
local onUpd = assert(v.ShareBox:GetScript("OnUpdate"), "OnChar burst must schedule OnUpdate flush")
onUpd(v.ShareBox, 0.016)
assert((v.ShareBox:GetText() or ""):find("KB)", 1, true) or #v.ShareBox:GetText() < #eaGroupStr,
	"ShareBox must show compact preview instead of full huge pasted string")
v.ImportBtn:Click("LeftButton")
assert(#AE.GetItems() == beforePaste + 6, "ImportBtn must import full buffered paste string")
assert(v.ShareStatus:GetText():find("EverAuras", 1, true), "ShareStatus must display EverAuras source")

-- 10c. Exporting after paste must clear paste buffer and put fresh !AR1: string into ShareBox
v.ExportAllBtn:Click("LeftButton")
local exportedNow = v.ShareBox:GetText()
assert(exportedNow and exportedNow:match("^!AR1:%x+:"), "ExportAllBtn must clear paste buffer and emit !AR1:")
local beforeExpImp = #AE.GetItems()
v.ImportBtn:Click("LeftButton")
assert(#AE.GetItems() > beforeExpImp, "ImportBtn after ExportAllBtn must import the !AR1 export, not stale paste buffer")

-- 10d. Localization check across all 9 non-English locales for S6 strings
local s6Keys = {
	"Paste an !AR1:... or WeakAuras / EverAuras !WA:2!... string, or export above.",
	"Imported %d aura(s) from %s.",
	"Skipped %d custom Lua script(s) for Forever safety.",
	"%d trigger(s) converted with defaults — review Trigger tab.",
	"Unsupported or damaged WeakAuras / EverAuras string.",
	"No importable auras found in string.",
}
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	for _, k in ipairs(s6Keys) do
		local val = ns.L_Aura(k, loc)
		assert(type(val) == "string" and val ~= "", ("missing S6 %s translation for %q"):format(loc, k))
	end
	local formatted = assert(pcall(string.format, ns.L_Aura("Imported %d aura(s) from %s.", loc), 2, "EverAuras"),
		"Imported %d aura(s) from %s. must format without POSIX extensions in " .. loc)
	assert(formatted, loc)
	assert(pcall(string.format, ns.L_Aura("Skipped %d custom Lua script(s) for Forever safety.", loc), 1), loc)
	assert(pcall(string.format, ns.L_Aura("%d trigger(s) converted with defaults — review Trigger tab.", loc), 1), loc)
end

-- 11. Derived S6 boundary/negative/interaction regression probes (from independent verifier)
do
	local function canonicalDump(val)
		if type(val) ~= "table" then
			return type(val) == "string" and string.format("%q", val) or tostring(val)
		end
		local keys = {}
		for k in pairs(val) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b)
			local ta, tb = type(a), type(b)
			if ta ~= tb then return ta < tb end
			return tostring(a) < tostring(b)
		end)
		local p = { "{" }
		for _, k in ipairs(keys) do
			p[#p + 1] = canonicalDump(k) .. "=" .. canonicalDump(val[k]) .. ","
		end
		p[#p + 1] = "}"
		return table.concat(p)
	end

	local dbBefore = canonicalDump(_G.AzerothRouteDB)
	local okEmpty, _, errEmpty = AStr.Import(encodeWA2({
		m = "d",
		d = { id = "EmptyGrp", regionType = "group", controlledChildren = {} },
		c = {},
	}))
	assert(not okEmpty and errEmpty, "empty group must fail")
	assert(canonicalDump(_G.AzerothRouteDB) == dbBefore, "empty group must not mutate saved groups/items")

	local bombStr = encodeWA2({ m = "d", d = { id = "Bomb", regionType = "icon", blob = string.rep("A", 1100000) } })
	assert(#bombStr < 16384 and not AStr.Import(bombStr), "decompressed >1MB payload must be rejected")
	assert(canonicalDump(_G.AzerothRouteDB) == dbBefore, "rejected zip-bomb must not mutate AzerothRouteDB")

	_G.C_EncodingUtil = { DecompressString = function() error("native error") end }
	local okFallback = WAI.DecodeString(simpleWA2)
	assert(okFallback, "must fall back to LibDeflate when C_EncodingUtil errors")
	_G.C_EncodingUtil = {}

	local disabledGlowStr = encodeWA2({
		m = "d",
		d = {
			id = "Disabled Subglow",
			regionType = "icon",
			triggers = { { trigger = { type = "aura2", auranames = { "Arcane Intellect" } } } },
			subRegions = {
				{ type = "subglow", glow = false, glowType = "Pixel", useGlowColor = true, glowColor = { 1, 0, 0, 1 } },
				{ type = "subtext", text_text = "%c", text_fontSize = 18 },
			},
			actions = { init = { do_custom = true, custom = "error('must never run')" } },
		},
	})
	local okDG, resDG = AStr.Import(disabledGlowStr)
	assert(okDG and resDG.warnings.customLua == 2)
	assert(AE.GetItem(resDG.itemIDs[1]).glow == false, "subglow glow=false must keep glow disabled")

	local b2 = encodeWA2({
		m = "d",
		d = { id = "Second Burst Item", regionType = "icon", triggers = { { trigger = { type = "aura2", auranames = { "Fireball" } } } } },
	})
	v.ShareBox:SetText("")
	for i = 1, #simpleWA2 do onChar(v.ShareBox, simpleWA2:sub(i, i)) end
	v.ShareBox:GetScript("OnUpdate")(v.ShareBox, 0.016)
	for i = 1, #b2 do onChar(v.ShareBox, b2:sub(i, i)) end
	v.ShareBox:GetScript("OnUpdate")(v.ShareBox, 0.016)
	v.ImportBtn:Click("LeftButton")
	assert(AE.GetItem(AS.SelectedID()).name == "Second Burst Item", "second OnChar paste burst must supersede first")
end

-- 12. S7 regression: real-world composite static HUD (Holy Power Seal Twisting pattern) & all 9 locales Free / Static
do
	AE.SetEnabled(true)
	ns.Set("auraStudio.items", {})
	local paladinPack = encodeWA2({
		m = "d",
		v = 2000,
		s = "1.4.20",
		d = {
			id = "Holy Power Seal Twisting",
			regionType = "group",
			internalVersion = 93,
			selfPoint = "CENTER",
			anchorPoint = "CENTER",
			xOffset = 0,
			yOffset = -150,
			controlledChildren = { "Seal Group", "Seal Bars", "Echo HP Bar", "Swing Timer", "Missing Seal 2", "GCD Bar" },
		},
		c = {
			{
				id = "Seal Group",
				regionType = "group",
				selfPoint = "CENTER",
				anchorPoint = "BOTTOM",
				xOffset = 0,
				yOffset = -32,
				controlledChildren = { "SoF Icon" },
			},
			{
				id = "SoF Icon",
				regionType = "icon",
				width = 36,
				height = 17,
				selfPoint = "CENTER",
				anchorPoint = "CENTER",
				xOffset = 0,
				yOffset = 0,
				iconSource = 0,
				displayIcon = 135957,
				frameStrata = 2,
				cooldown = true,
				cooldownTextDisabled = true,
				triggers = {
					{
						trigger = {
							type = "secretAura",
							unit = "player",
							debuffType = "HELPFUL",
							ownOnly = true,
							secretUseRankSpellIDs = true,
							auraRankSpellIDs = { "Seal of Fury" },
						},
					},
				},
				subRegions = {
					{ type = "subbackground" },
					{ type = "subtext", text_text = "%p", text_visible = false },
					{ type = "subborder", border_visible = true, border_offset = 0, border_color = { 1, 0, 0.11, 1 } },
					{ type = "subborder", border_visible = true, border_offset = 1, border_color = { 0, 0, 0, 1 } },
				},
			},
			{
				id = "Seal Bars",
				regionType = "group",
				xOffset = 0,
				yOffset = 0,
				controlledChildren = { "SoF Bar 2" },
			},
			{
				id = "SoF Bar 2",
				regionType = "aurabar",
				width = 75,
				height = 5.5,
				xOffset = -55.5,
				yOffset = -32.5,
				inverse = false,
				orientation = "HORIZONTAL_INVERSE",
				icon = false,
				barColor = { 1, 0.2, 0.2, 1 },
				backgroundColor = { 0, 0, 0, 0.5 },
				triggers = {
					{
						trigger = {
							type = "secretAura",
							unit = "player",
							debuffType = "HELPFUL",
							secretUseRankSpellIDs = true,
							auraRankSpellIDs = { "Seal of Fury" },
						},
					},
				},
				subRegions = {
					{ type = "subforeground" },
					{ type = "subbackground" },
					{ type = "subborder", border_visible = true, border_color = { 0.1, 0.1, 0.1, 1 } },
				},
			},
			{
				id = "Echo HP Bar",
				regionType = "group",
				xOffset = 0,
				yOffset = -18,
				controlledChildren = { "EoF HP" },
			},
			{
				id = "EoF HP",
				regionType = "group",
				xOffset = 0,
				yOffset = 0,
				controlledChildren = { "Echo 8", "Echo 9" },
			},
			{
				id = "Echo 8",
				regionType = "aurabar",
				width = 59,
				height = 7,
				xOffset = -1,
				yOffset = 3,
				barColor = { 0, 0, 0, 0 },
				backgroundColor = { 0, 0, 0, 0 },
				triggers = {
					{
						trigger = {
							type = "secretAura",
							unit = "player",
							debuffType = "HELPFUL",
							secretUseRankSpellIDs = true,
							secretUseStacks = true,
							secretStacks = "2",
							auraRankSpellIDs = { "Echo of Fury" },
						},
					},
				},
				subRegions = {
					{ type = "subforeground" },
					{ type = "subbackground" },
					{ type = "subglow", glow = true, glowType = "Pixel", glowLines = 11, glowThickness = 1 },
				},
			},
			{
				id = "Echo 9",
				regionType = "aurabar",
				width = 59,
				height = 7,
				xOffset = 62,
				yOffset = 3,
				barColor = { 1, 0, 0.11, 1 },
				backgroundColor = { 0, 0, 0, 1 },
				triggers = {
					{
						trigger = {
							type = "secretAura",
							unit = "player",
							debuffType = "HELPFUL",
							secretUseRankSpellIDs = true,
							secretUseStacks = true,
							secretStacksOperator = "==",
							secretStacks = "3",
							auraRankSpellIDs = { "Echo of Fury" },
						},
					},
				},
				subRegions = {
					{ type = "subforeground" },
					{ type = "subbackground" },
				},
			},
			{
				id = "Twist Group",
				regionType = "group",
				xOffset = 0,
				yOffset = 0,
				controlledChildren = { "TWIST Icon" },
			},
			{
				id = "TWIST Icon",
				regionType = "icon",
				width = 40,
				height = 25,
				xOffset = 0,
				yOffset = 80,
				zoom = 0.3,
				iconSource = 0,
				displayIcon = 132325,
				frameStrata = 2,
				triggers = {
					disjunctive = "all",
					{
						trigger = {
							type = "secretAura",
							unit = "player",
							debuffType = "HELPFUL",
							secretUseRankSpellIDs = true,
							secretUseStacks = true,
							secretStacksOperator = ">=",
							secretStacks = "3",
							auraRankSpellIDs = { "Echo of Command" },
						},
					},
					{
						trigger = {
							type = "secretAura",
							unit = "player",
							debuffType = "HELPFUL",
							secretShowOn = "showOnMissing",
							secretUseRankSpellIDs = true,
							auraRankSpellIDs = { "Seal of Righteousness" },
						},
					},
				},
				subRegions = {
					{ type = "subbackground" },
					{ type = "subglow", glow = true, glowType = "Pixel", glowBorder = true, glowLines = 11, glowThickness = 1 },
					{ type = "subborder", border_visible = true, border_color = { 0, 0, 0, 1 } },
				},
			},
			{
				id = "Swing Timer",
				regionType = "group",
				xOffset = 0,
				yOffset = -23,
				controlledChildren = { "Swing Left" },
			},
			{
				id = "Swing Left",
				regionType = "aurabar",
				width = 93,
				height = 5,
				selfPoint = "RIGHT",
				anchorPoint = "BOTTOM",
				xOffset = 0,
				yOffset = -22,
				orientation = "HORIZONTAL_INVERSE",
				triggers = { { trigger = { type = "unit", event = "Swing Timer" } } },
				subRegions = { { type = "subforeground" } },
			},
			{
				id = "Missing Seal 2",
				regionType = "text",
				displayText = "No Seal!\n",
				xOffset = 0,
				yOffset = 108,
				triggers = {
					{
						trigger = {
							type = "secretAura",
							secretShowOn = "showOnMissing",
							secretUseRankSpellIDs = true,
							auraRankSpellIDs = { "Seal of Fury", "Seal of Justice", "Seal of Command" },
						},
					},
				},
			},
			{
				id = "GCD Bar",
				regionType = "aurabar",
				width = 180,
				height = 6,
				xOffset = 0,
				yOffset = -40,
				orientation = "VERTICAL",
				triggers = { { trigger = { type = "spell", event = "Global Cooldown", genericShowOn = "showOnCooldown" } } },
				subRegions = { { type = "subforeground" } },
			},
		},
	})

	local itemWrites = 0
	local origSet = ns.Set
	ns.Set = function(path, val)
		if path == "auraStudio.items" then itemWrites = itemWrites + 1 end
		return origSet(path, val)
	end
	local okPack, resPack = AStr.Import(paladinPack)
	ns.Set = origSet
	assert(okPack and resPack.count == 8 and resPack.source == "ForeverAuras", "composite WA2 pack must import all 8 leaves")
	assert(itemWrites == 1, "WA2 multi-item import must batch auraStudio.items in 1 write, got " .. tostring(itemWrites))
	assert(#resPack.groupIDs == 1, "nested static groups must flatten into ONE STATIC root group, got " .. tostring(#resPack.groupIDs))
	local rootGrp = AE.GetGroup(resPack.groupIDs[1])
	assert(rootGrp and rootGrp.grow == "STATIC" and rootGrp.collapse == false and rootGrp.pos[4] == -150,
		"flattened static group must use STATIC layout, collapse=false, and y=-150")
	assert(resPack.warnings.customLua == 0, "trailing newline on displayText must not count as customLua")
	assert(resPack.warnings.unsupportedTriggers == 0, "native Forever Swing Timer must convert cleanly with zero unsupported warnings")

	local byN = {}
	for _, id in ipairs(resPack.itemIDs) do local it = AE.GetItem(id); byN[it.name] = it end

	local sof = assert(byN["SoF Icon"])
	assert(sof.size == 36 and sof.iconHeight == 17 and sof.customIcon == 135957 and sof.onlyMine == true
		and sof.showTimer == false and sof.showStacks == false and sof.layerOffset == 8
		and sof.innerBorderColor and sof.innerBorderColor[1] == 1 and sof.borderColor and sof.borderColor[1] == 0
		and sof.offsetX == 0 and sof.offsetY == -32,
		"SoF Icon dimensions, customIcon, ownOnly, subtext hiding, layerOffset=8, double borderColor, and offset (0,-32) must match")

	local wing = assert(byN["SoF Bar 2"])
	assert(wing.width == 75 and wing.height == 5.5 and wing.barReverse == true and wing.showIcon == false
		and wing.showName == false and wing.showTimer == false and wing.offsetX == -55.5 and wing.offsetY == -32.5,
		"HORIZONTAL_INVERSE textless wing bar must preserve exact geometry and barReverse")

	local echo8 = assert(byN["Echo 8"])
	assert(echo8.minStacks == 2 and echo8.glow == true and echo8.glowStyle == "pixel"
		and echo8.glowLines == 11 and echo8.glowThickness == 1
		and echo8.offsetX == -1 and echo8.offsetY == -15 and echo8.color[4] == 0,
		"Echo 8 must accumulate y=-15 (-18+3), minStacks=2, Pixel glow lines/thickness, and preserve 0 alpha")

	local echo9 = assert(byN["Echo 9"])
	assert(echo9.minStacks == 3 and echo9.maxStacks == 3 and echo9.offsetX == 62 and echo9.offsetY == -15,
		"Echo 9 with secretStacksOperator == '==' must set minStacks=3 and maxStacks=3")

	local twistIco = assert(byN["TWIST Icon"])
	assert(twistIco.minStacks == 3 and twistIco.missingQuery == "Seal of Righteousness"
		and twistIco.showSwipe == false and twistIco.showTimer == false and twistIco.showStacks == false
		and math.abs(twistIco.iconZoom - 0.3) < 0.001 and twistIco.glowBorder == true,
		"TWIST Icon must map disjunctive='all' missing trigger, glowBorder, zoom=0.3, and hide swipe/text")

	local swing = assert(byN["Swing Left"])
	assert(swing.enabled == true and swing.trigger == "swing" and swing.swingHand == "main" and swing.barReverse == true
		and swing.offsetX == 0 and swing.offsetY == -45 and swing.selfPoint == "RIGHT",
		"Swing Timer must import enabled as native swing trigger with accumulated (-45) RIGHT offset")

	local miss = assert(byN["Missing Seal 2"])
	assert(miss.trigger == "missing" and miss.textFormat == "No Seal!" and miss.offsetY == 108
		and miss.query:find("Seal of Fury; Seal of Justice; Seal of Command", 1, true),
		"literal displayText and 3-seal multi-query must translate accurately")

	local gcd = assert(byN["GCD Bar"])
	assert(gcd.trigger == "cooldown" and gcd.query == "29515" and gcd.exactID == true and gcd.enabled == true
		and gcd.barVertical == true and gcd.showOnCooldown == true,
		"type=spell Global Cooldown must map to Forever cooldown spell 29515 with vertical bar & showOnCooldown")

	for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		for _, k in ipairs({ "Free / Static", "Swing timer" }) do
			local val = ns.L_Aura(k, loc)
			assert(type(val) == "string" and val ~= "" and val ~= k, "missing localized " .. k .. " for " .. loc)
		end
	end
end

-- 13. Verifier S6/S7 regression probes: mixed static/dynamic nesting, orphan children, invalid points, %c after 64 chars
do
	local mixedDynRoot = encodeWA2({
		m = "d", v = 2000,
		d = { id = "Root Dyn", regionType = "dynamicgroup", grow = "VERTICAL", controlledChildren = { "Nested Static" } },
		c = {
			{ id = "Nested Static", regionType = "group", xOffset = 10, yOffset = -5, controlledChildren = { "Leaf A" } },
			{ id = "Leaf A", regionType = "icon", xOffset = -12.5, yOffset = 7.5, selfPoint = "INVALID_PT", anchorPoint = "BAD_ANCHOR",
				triggers = { { trigger = { type = "secretAura", ownOnly = true, auraspellids = { 1459 } } } } },
		},
	})
	local okMix1, resMix1 = AStr.Import(mixedDynRoot)
	assert(okMix1 and #resMix1.groupIDs == 2, "dynamic root + nested static group must preserve 2 groups")
	local gStat = AE.GetGroup(resMix1.groupIDs[2])
	local lA = AE.GetItem(resMix1.itemIDs[1])
	assert(gStat.grow == "STATIC" and lA.group == gStat.id and lA.offsetX == -12.5 and lA.offsetY == 7.5
		and lA.selfPoint == "CENTER" and lA.anchorPoint == "CENTER" and lA.onlyMine == true,
		"nested static inside dynamicgroup must preserve offsets, fallback invalid points to CENTER, and map secretAura.ownOnly")

	local mixedStatRoot = encodeWA2({
		m = "d", v = 2000,
		d = { id = "Root Stat", regionType = "group", controlledChildren = { "Nested Dyn", "OrphanCheck" } },
		c = {
			{ id = "Nested Dyn", regionType = "dynamicgroup", grow = "GRID", gridWidth = 3, controlledChildren = { "Dyn Child" } },
			{ id = "Dyn Child", regionType = "icon", triggers = { { trigger = { type = "item", event = "Cooldown Progress (Item)", itemId = 5512 } } } },
		},
	})
	local okMix2, resMix2 = AStr.Import(mixedStatRoot)
	assert(okMix2 and #resMix2.groupIDs == 2 and resMix2.count == 1)
	assert(AE.GetGroup(resMix2.groupIDs[2]).grow == "GRID" and AE.GetGroup(resMix2.groupIDs[2]).gridCols == 3,
		"nested dynamicgroup inside static group must remain a separate GRID group")
	assert(AE.GetItem(resMix2.itemIDs[1]).trigger == "item_cd" and AE.GetItem(resMix2.itemIDs[1]).itemID == 5512,
		"modern type=item trigger must map to item_cd")

	local orphanPack = encodeWA2({
		m = "d", v = 2000,
		d = { id = "Orphan Root", regionType = "group", controlledChildren = {} },
		c = {
			{ id = "Orphan Leaf", regionType = "text", displayText = "Line 1\nLine 2", xOffset = 5, yOffset = -9,
				triggers = { { trigger = { type = "unit", event = "Health", unit = "target", use_percenthealth = true, percenthealth = 25, percenthealth_operator = "<" } } } },
		},
	})
	local okOrph, resOrph = AStr.Import(orphanPack)
	assert(okOrph and resOrph.count == 1 and resOrph.warnings.customLua == 0)
	local orphIt = AE.GetItem(resOrph.itemIDs[1])
	assert(orphIt.textFormat == "Line 1 Line 2" and orphIt.healthGate == "<=" and orphIt.healthThreshold == 25 and orphIt.offsetY == -9,
		"orphan child with empty controlledChildren must import with sanitized multiline literal text and unit Health trigger")

	local longCustom = encodeWA2({
		m = "d", v = 2000,
		d = {
			id = "Long Custom Text", regionType = "text",
			displayText = string.rep("X", 70) .. "%c",
			triggers = { { trigger = { type = "custom", custom = "error('must never execute')" } } },
			subRegions = {
				{ type = "subtext", text_text = "Stacks: %c", text_visible = true },
				{ type = "subborder", border_visible = false, border_color = { 1, 0, 0, 1 } },
			},
		},
	})
	local okLC, resLC = AStr.Import(longCustom)
	assert(okLC and resLC.warnings.customLua >= 3 and resLC.warnings.unsupportedTriggers == 1)
	local lcIt = AE.GetItem(resLC.itemIDs[1])
	assert(lcIt.enabled == false and lcIt.textFormat == "%p" and not lcIt.textFormat:find("%c", 1, true),
		"%c after 64 chars and in subtext must sanitize to %p and never leak")
	assert(lcIt.borderColor == nil, "border_visible=false must not set borderColor")
end

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_wa_import_check (S6/S7): !WA:2!, EverAuras, ForeverAuras, STATIC flattening, Swing Timer, double borders, z-order & 9 locales passed")
