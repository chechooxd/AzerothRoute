-- Exercise AzerothRoute's Cleaner Chat and native Blizzard_DamageMeter skinning,
-- Midnight secret-value safety, combat deferral, 4 skins, and 10-locale coverage.
-- Run with luajit Tests/chat_meters_check.lua [generated addon directory].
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

local secret = {}
issecretvalue = function(v) return v == secret end
local inCombat = false
InCombatLockdown = function() return inCombat end

local origCreateFrame = CreateFrame
CreateFrame = function(...)
	local f = origCreateFrame(...)
	f.SetHeight = function(self, h) self._height = h end
	f.GetHeight = function(self) return self._height or self._h or 20 end
	f.SetSize = function(self, w, h) self._w = w; self._h = h; self._height = h end
	f.GetWidth = function(self) return self._w or 20 end
	f.ClearAllPoints = function(self) self._points = {} end
	f.SetPoint = function(self, ...)
		self._points = self._points or {}
		self._points[#self._points + 1] = { ... }
	end
	f.GetPoint = function(self, idx)
		local pt = self._points and self._points[idx or 1]
		if pt then return unpack(pt) end
		return "TOPLEFT", self._parent, "TOPLEFT", 0, 0
	end
	f.SetFrameStrata = function(self, s) self._strata = s end
	f.GetFrameStrata = function(self) return self._strata end
	f.SetFrameLevel = function(self, l) self._level = l end
	f.GetFrameLevel = function(self) return self._level or 1 end
	local origTex = f.CreateTexture
	f.CreateTexture = function(self, ...)
		local t = origTex(self, ...)
		local origVC = t.SetVertexColor
		t.SetVertexColor = function(tex, r, g, b, a)
			assert(type(r) == "number" and type(g) == "number" and type(b) == "number",
				"SetVertexColor requires numeric r, g, b")
			return origVC(tex, r, g, b, a)
		end
		return t
	end
	local origFS = f.CreateFontString
	f.CreateFontString = function(self, ...)
		local fs = origFS(self, ...)
		local origSetText = fs.SetText
		fs.GetFont = function(s)
			if s._font then return unpack(s._font) end
			return nil
		end
		fs.SetFont = function(s, p, sz, fl)
			s._font = { p, sz, fl }
			s._fontSet = true
			return true
		end
		fs.SetText = function(s, txt)
			assert(s._fontSet, "FontString:SetText() called before SetFont()")
			return origSetText(s, txt)
		end
		return fs
	end
	return f
end

-- Mock Blizzard ChatFrame globals.
local chatMsgs = { "First readable line", secret, "Second readable line" }
local function makeTabTex()
	local t = { alpha = 1 }
	function t:SetAlpha(a) self.alpha = a end
	return t
end
local addedMessages = {}
ChatFrame1 = CreateFrame("Frame", "ChatFrame1", UIParent)
ChatFrame1.GetFont = function() return "Fonts\\FRIZQT__.TTF", 13, "" end
ChatFrame1.SetFont = function(self, p, sz, f) self._fontSz = sz end
ChatFrame1.GetNumMessages = function() return #chatMsgs end
ChatFrame1.GetMessageInfo = function(_, i) return chatMsgs[i] end
ChatFrame1.ScrollToBottom = function(self) self._scrolledBottom = true end
ChatFrame1.AddMessage = function(_, text) addedMessages[#addedMessages + 1] = text end
ChatFrame1.StartSizing = function(self, edge) self._sizing = edge end
ChatFrame1.StopMovingOrSizing = function(self) self._stoppedSizing = true end
ChatFrame1.ScrollBar = CreateFrame("Slider", nil, ChatFrame1)
ChatFrame1.ScrollToBottomButton = CreateFrame("Button", nil, ChatFrame1)
CHAT_WHISPER_GET = "%s susurra: "
CHAT_WHISPER_INFORM_GET = "Para %s: "
ChatFrame1Tab = CreateFrame("Button", "ChatFrame1Tab", UIParent)
ChatFrame1Tab.Left = makeTabTex()
ChatFrame1Tab.Middle = makeTabTex()
ChatFrame1Tab.Right = makeTabTex()
ChatFrame1Tab.Text = ChatFrame1Tab:CreateFontString(nil, "OVERLAY")
ChatFrame1Tab.Text.SetTextColor = function(self, r, g, b, a) self._tc = { r, g, b, a } end
ChatFrame1Tab.Text.GetTextColor = function(self) if self._tc then return unpack(self._tc) end return 1, 1, 1, 1 end
ChatFrame1ButtonFrame = CreateFrame("Frame", "ChatFrame1ButtonFrame", UIParent)
ChatFrame1EditBox = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
ChatFrameMenuButton = CreateFrame("Button", "ChatFrameMenuButton", UIParent)
ChatFrameChannelButton = CreateFrame("Button", "ChatFrameChannelButton", UIParent)
QuickJoinToastButton = CreateFrame("Button", "QuickJoinToastButton", UIParent)
SELECTED_CHAT_FRAME = ChatFrame1
NUM_CHAT_WINDOWS = 1
FCFTab_UpdateAlpha = function(tab) if tab and tab.SetAlpha then tab:SetAlpha(0.2) end end
hooksecurefunc = function(tblOrName, fnName, hook)
	if type(tblOrName) == "string" then
		local orig = rawget(_G, tblOrName)
		if type(orig) == "function" then
			_G[tblOrName] = function(...) local r = orig(...); fnName(...); return r end
		end
	elseif type(tblOrName) == "table" and type(tblOrName[fnName]) == "function" then
		local orig = tblOrName[fnName]
		tblOrName[fnName] = function(...) local r = orig(...); hook(...); return r end
	end
end

local filters = {}
ChatFrame_AddMessageEventFilter = function(ev, fn) filters[ev] = fn end
GetPlayerInfoByGUID = function(guid)
	if guid == "Player-1" then return "Paladin", "PALADIN" end
end
CLASS_ICON_TCOORDS = CLASS_ICON_TCOORDS or {
	WARRIOR = { 0, 0.25, 0, 0.25 },
	PALADIN = { 0, 0.25, 0.5, 0.75 },
	MAGE = { 0.25, 0.5, 0, 0.25 },
}

-- Mock Blizzard_DamageMeter (DamageMeterSessionWindow1 + DamageMeterEntryMixin).
local function makeBlizzEntry(nameText, valText)
	local entry = CreateFrame("Frame", nil, UIParent)
	entry:SetHeight(24)
	local bar = CreateFrame("StatusBar", nil, entry)
	-- Simulate WoW Midnight 12.1.5 secret StatusBar height during DamageMeterEntry:Init.
	bar.GetHeight = function() return secret end
	bar.SetHeight = function(self, h) self._setHeight = h end
	local origTex = "Interface\\TargetingFrame\\UI-StatusBar"
	local curTex = origTex
	bar.GetStatusBarTexture = function() return { GetTexture = function() return curTex end } end
	bar.SetStatusBarTexture = function(_, t) curTex = t; bar._lastTex = t end
	local bgTex = bar:CreateTexture(nil, "BACKGROUND")
	bgTex:SetAlpha(0.75)
	local bgEdge = bar:CreateTexture(nil, "BORDER")
	bgEdge:SetAlpha(0.8)
	local bgReg = bar:CreateTexture(nil, "BACKGROUND")
	bgReg:SetAlpha(0.6)
	bar.Background = bgTex
	bar.BackgroundEdge = bgEdge
	bar.BackgroundRegions = { bgReg }
	local nameFS = bar:CreateFontString(nil, "OVERLAY")
	nameFS:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	nameFS:SetText(nameText)
	local valFS = bar:CreateFontString(nil, "OVERLAY")
	valFS:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	valFS:SetText(valText)
	bar.Name = nameFS
	bar.Value = valFS
	local iconFrame = CreateFrame("Frame", nil, entry)
	iconFrame:SetSize(20, 20)
	local iconTex = iconFrame:CreateTexture(nil, "ARTWORK")
	iconTex.SetTexCoord = function(self, ...) self._coords = { ... } end
	iconFrame.Icon = iconTex
	entry.StatusBar = bar
	entry.Icon = iconFrame
	entry.GetChildren = function() return bar, iconFrame end
	entry._bar = bar
	entry._nameFS = nameFS
	entry._valFS = valFS
	return entry
end

local entry1 = makeBlizzEntry("1. Arthas", "100 (0)")
local entrySecret = makeBlizzEntry(secret, secret)

local win = CreateFrame("Frame", "DamageMeterSessionWindow1", UIParent)
local winBgTex = win:CreateTexture(nil, "BACKGROUND")
winBgTex:SetAlpha(0.65)
local winHdrTex = win:CreateTexture(nil, "ARTWORK")
winHdrTex:SetAlpha(0.9)
local hdr = CreateFrame("Frame", nil, win)
local hdrBgTex = hdr:CreateTexture(nil, "BACKGROUND")
hdrBgTex:SetAlpha(0.85)
local hdrTitle = hdr:CreateFontString(nil, "OVERLAY")
hdrTitle:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
hdrTitle:SetText("Damage Done")
hdr.Background = hdrBgTex
hdr.GetRegions = function() return hdrBgTex, hdrTitle end
win.Background = winBgTex
win.Header = hdr
win.GetRegions = function() return winHdrTex end
local function makeHdrBtn()
	local b = CreateFrame("Button", nil, win)
	local bBg = b:CreateTexture(nil, "BACKGROUND")
	bBg:SetAlpha(0.85)
	b.Background = bBg
	b.GetRegions = function() return bBg end
	b._bg = bBg
	return b
end
win.DamageMeterTypeDropdown = makeHdrBtn()
win.SettingsDropdown = makeHdrBtn()
win.CloseButton = makeHdrBtn()
local scrollBox = CreateFrame("Frame", nil, win)
entry1:SetParent(scrollBox)
entry1:SetPoint("TOPLEFT", scrollBox, "TOPLEFT", 0, 0)
entrySecret:SetParent(scrollBox)
entrySecret:SetPoint("TOPLEFT", scrollBox, "TOPLEFT", 0, -24)
win.GetChildren = function() return hdr, scrollBox, win.DamageMeterTypeDropdown, win.SettingsDropdown, win.CloseButton end
local visibleEntries = { entry1, entrySecret }
scrollBox.ForEachFrame = function(_, fn)
	for _, e in ipairs(visibleEntries) do fn(e) end
end
scrollBox.Update = function() end
scrollBox.GetView = function()
	return {
		SetElementExtent = function() error("must NOT call Blizzard ScrollBox view SetElementExtent (causes EditMode taint)") end,
	}
end
scrollBox.FullUpdate = function() error("must NOT call Blizzard ScrollBox FullUpdate (causes EditMode taint)") end
win.ScrollBox = scrollBox
win.SetBarHeight = function() error("must NOT call Blizzard Lua SetBarHeight (causes EditMode taint)") end
win.SetBarSpacing = function() error("must NOT call Blizzard Lua SetBarSpacing (causes EditMode taint)") end
DamageMeterSessionWindow1 = win

DamageMeterSessionWindowMixin = {
	OnLoad = function() end,
	RefreshLayout = function() end,
	SetBarHeight = function() end,
	SetBarSpacing = function() end,
}
DamageMeterEntryMixin = { Init = function() end }

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

local CH = assert(ns.Chat)
local MT = assert(ns.Meters)

-- 1. Opt-in defaults: neither Chat nor native DamageMeter skinning is active, and no separate window exists.
assert(ns.Get("chat.enabled") == false)
assert(ns.Get("meters.enabled") == false)
assert(ns.Get("meters.barHeight") == 26)
assert(CH._backdrop() == nil, "Chat backdrop must not show while opt-in is off")
assert(rawget(_G, "AzerothRouteMeterFrame") == nil, "must NOT create a separate standalone meter window")
assert(winBgTex:GetAlpha() == 0.65 and hdrBgTex:GetAlpha() == 0.85, "Blizzard DamageMeter remains untouched when opt-in is off")

-- 2. Enable Chat: backdrop strata, non-fading tabs, focus-only EditBox skin, chrome hiding, secret safety, and clean restore.
ns.Set("chat.enabled", true)
assert(CH._backdrop() and CH._backdrop():IsShown(), "Chat backdrop shown when enabled")
assert(CH._backdrop().psSkin ~= nil, "Chat backdrop uses Theme.Skin window engine")
assert(CH._backdrop().psLight == true, "Chat backdrop uses lightweight psLight panel framing")
assert(CH._backdrop():GetFrameStrata() == "BACKGROUND" and CH._backdrop():GetFrameLevel() == 2, "Chat backdrop sits in BACKGROUND strata behind tabs")
assert(ChatFrame1Tab.Left.alpha == 0 and ChatFrameMenuButton:GetAlpha() == 0, "Blizzard noisy tab/menu chrome hidden")
assert(ChatFrame1.ScrollBar:GetAlpha() == 0 and ChatFrame1.ScrollToBottomButton:GetAlpha() == 0, "Mainline ScrollBar and ScrollToBottomButton hidden cleanly")
ChatFrame1.ScrollBar:Show()
ChatFrame1.ScrollBar:SetAlpha(1)
assert(not ChatFrame1.ScrollBar:IsShown() and ChatFrame1.ScrollBar:GetAlpha() == 0, "ScrollBar Show/SetAlpha hooks prevent Blizzard chrome from reappearing while enabled")
assert(ChatFrame1._fontSz == 13)

-- Bottom-right resize handle is shown when enabled and resizes ChatFrame1 cleanly.
local resizeGrip = assert(CH._resizeHandle(), "Chat resize handle must exist")
assert(resizeGrip:IsShown(), "resize handle shown when Chat is enabled")
resizeGrip._scripts.OnMouseDown(resizeGrip)
assert(ChatFrame1._sizing == "BOTTOMRIGHT", "resize handle initiates BOTTOMRIGHT sizing")
resizeGrip._scripts.OnMouseUp(resizeGrip)
assert(ChatFrame1._stoppedSizing == true, "resize handle stops sizing on mouse up")

-- Tabs remain bright/visible even when Blizzard's FCFTab_UpdateAlpha tries to fade them.
FCFTab_UpdateAlpha(ChatFrame1Tab)
assert(ChatFrame1Tab:GetAlpha() == 1, "Chat tab alpha stays 1 after FCFTab_UpdateAlpha")
local tr, tg, tb = ChatFrame1Tab.Text:GetTextColor()
local ar, ag, ab = ns.Theme.Accent()
assert(math.abs(tr - ar) < 0.01 and math.abs(tg - ag) < 0.01 and math.abs(tb - ab) < 0.01, "selected chat tab uses active accent color")

-- EditBox skin is hidden when unfocused and appears only on focus gain.
local ebSkin = CH._editSkins[ChatFrame1EditBox]
assert(ebSkin and not ebSkin:IsShown(), "unfocused EditBox must not draw a stray border box")
ChatFrame1EditBox._scripts.OnEditFocusGained(ChatFrame1EditBox)
assert(ebSkin:IsShown(), "focused EditBox shows its skinned frame")
ChatFrame1EditBox._scripts.OnEditFocusLost(ChatFrame1EditBox)
assert(not ebSkin:IsShown(), "EditBox skin hides again on focus loss")

local formatted = CH.FormatLine("CHAT_MSG_GUILD", "LFM SM", "Arthas", "WARRIOR", nil, "15:46")
assert(formatted:find("<15:46>", 1, true) and formatted:find("[G]", 1, true) and formatted:find("[Arthas]", 1, true))

-- Live AddMessage formatting: cache class from CHAT_MSG_GUILD, then transform Spanish guild message cleanly.
mock:Fire("CHAT_MSG_GUILD", "Hola", "Garrus-Realm", nil, nil, nil, nil, nil, 0, 0, nil, 0, "Player-1")
ChatFrame1:AddMessage("|Hchannel:GUILD|h[Hermandad]|h |Hplayer:Garrus-Realm:1|h[Garrus]|h: Hola")
local liveGuild = addedMessages[#addedMessages]
assert(liveGuild:find("<", 1, true) and liveGuild:find("[G]", 1, true) and liveGuild:find("UI-CHARACTERCREATE-CLASSES", 1, true), "AddMessage adds timestamp, short [G], and class icon")
assert(not liveGuild:find("[Hermandad]", 1, true), "replaces verbose Spanish guild tag with [G]")

ChatFrame1:AddMessage("|Hplayer:Garrus-Realm:1|h[Garrus]|h susurra: Buenas")
local liveWhisper = addedMessages[#addedMessages]
assert(liveWhisper:find("[W]", 1, true) and liveWhisper:find(">>", 1, true), "AddMessage adds [W] >> whisper marker")

ChatFrame1:AddMessage("[TodoWarcra] se ha conectado.")
assert(addedMessages[#addedMessages]:find("<", 1, true), "system line gets timestamp when enabled")
ns.Set("chat.timestamps", false)
ChatFrame1:AddMessage("[TodoWarcra] se ha conectado.")
assert(not addedMessages[#addedMessages]:find("<", 1, true), "disabling timestamps stops prepending timestamps")
ns.Set("chat.timestamps", true)

ChatFrame1:AddMessage(secret)
assert(addedMessages[#addedMessages] == secret, "secret AddMessage line passes through untouched")

CH.OpenCopy(ChatFrame1)
assert(AzerothRouteChatCopyFrame and AzerothRouteChatCopyFrame:IsShown())
assert(AzerothRouteChatCopyFrame.Box:GetText() == "First readable line\nSecond readable line")
AzerothRouteChatCopyFrame:Hide()

ns.Set("chat.enabled", false)
assert(not CH._backdrop():IsShown() and not resizeGrip:IsShown() and ChatFrame1Tab.Left.alpha == 1, "disabling Chat restores Blizzard tabs and hides resize grip")
assert(ChatFrame1.ScrollBar:GetAlpha() == 1 and ChatFrame1.ScrollToBottomButton:GetAlpha() == 1, "disabling Chat restores ScrollBar and ScrollToBottomButton")

-- 3. Enable native DamageMeter skinning: taint-free weak tables, satin bars, borders, secret entries, and clean restore.
local keysBefore = {}
for k in pairs(win) do keysBefore[k] = true end

ns.Set("meters.enabled", true)
local winState = MT._skinnedWindows[win]
assert(winState and winState.bd:IsShown() and winState.rule:IsShown(), "skin backdrop and header divider shown on DamageMeterSessionWindow1")
assert(entry1:GetHeight() == 26 and entry1._bar._setHeight == 26 and entry1.Icon:GetWidth() == 26 and entrySecret:GetHeight() == 26, "enabling Meters applies wider 26px C-side bars and icons without touching Blizzard Lua layout")
local secPt, secRel, secRelPt, secX, secY = entrySecret:GetPoint(1)
assert(secPt == "TOPLEFT" and secRel == entry1 and secRelPt == "BOTTOMLEFT" and secX == 0 and secY == -4, "subsequent visible entry chains 4px below previous entry")
assert(winState.bd.psSkin ~= nil and winState.bd.psLight == true, "live DamageMeter backdrop uses lightweight Theme.Skin window engine")
assert(winBgTex:GetAlpha() == 0 and hdrBgTex:GetAlpha() == 0, "Blizzard fuzzy backgrounds dimmed cleanly")
assert(win.DamageMeterTypeDropdown._bg:GetAlpha() == 0 and win.SettingsDropdown._bg:GetAlpha() == 0 and win.CloseButton._bg:GetAlpha() == 0, "Blizzard header button boxes dimmed cleanly")
assert(winState.btnIcons[win.DamageMeterTypeDropdown]:IsShown() and winState.btnIcons[win.SettingsDropdown]:IsShown() and winState.btnIcons[win.CloseButton]:IsShown(), "header buttons get clean skin-tinted icons")
winBgTex:SetAlpha(0.8)
winHdrTex:SetAlpha(0.9)
assert(winBgTex:GetAlpha() == 0 and winHdrTex:GetAlpha() == 0, "SetAlpha hook prevents Blizzard from restoring dimmed window textures while enabled")
for k in pairs(win) do
	assert(keysBefore[k], "must NOT write custom fields onto Blizzard DamageMeterSessionWindow1: " .. tostring(k))
end

local eState1 = MT._skinnedEntries[entry1]
local eStateSec = MT._skinnedEntries[entrySecret]
assert(eState1 and eState1.track:IsShown() and eState1.shade:IsShown() and eState1.borderFrame:IsShown(), "entry row skinned with track, satin shade, and border")
assert(eState1.iconBorder and eState1.iconBorder:IsShown(), "entry icon frame receives subtle border frame")
assert(eStateSec and eStateSec.borderFrame:IsShown(), "secret entry row skinned without throwing")
assert(entry1._bar._lastTex:find("white", 1, true), "satinBars applies flat white texture")
entry1._bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
assert(entry1._bar._lastTex:find("white", 1, true), "SetStatusBarTexture hook keeps flat satin white texture when Blizzard refreshes")
assert(entry1.Icon.Icon._coords == nil, "must NOT overwrite Blizzard class/spec icon TexCoord UVs")
assert(winHdrTex:GetAlpha() == 0, "direct window header texture dimmed cleanly")
assert(entry1._bar.Background:GetAlpha() == 0 and entry1._bar.BackgroundEdge:GetAlpha() == 0 and entry1._bar.BackgroundRegions[1]:GetAlpha() == 0, "Blizzard bar background subregions dimmed cleanly")
assert(entry1._nameFS._font and entry1._nameFS._font[3] == "OUTLINE", "bar.Name receives clean outlined font")
assert(entry1._valFS._font and entry1._valFS._font[3] == "OUTLINE", "bar.Value receives clean outlined number font")

-- Toggle cleanHeader / satinBars / showBorders.
ns.Set("meters.cleanHeader", false)
assert(hdrBgTex:GetAlpha() == 0.85, "disabling cleanHeader restores Blizzard header backdrop")
assert(win.SettingsDropdown._bg:GetAlpha() == 0.85 and not winState.btnIcons[win.SettingsDropdown]:IsShown(), "disabling cleanHeader restores header buttons")
ns.Set("meters.satinBars", false)
assert(not eState1.shade:IsShown() and entry1._bar._lastTex == "Interface\\TargetingFrame\\UI-StatusBar", "disabling satinBars restores original bar texture")
ns.Set("meters.showBorders", false)
assert(not eState1.borderFrame:IsShown(), "disabling showBorders hides bar borders")
ns.Set("meters.cleanHeader", true)
ns.Set("meters.satinBars", true)
ns.Set("meters.showBorders", true)

-- Bar height updates via pure C-side sizing, ScrollBox:Update preservation, and combat deferral.
ns.Set("meters.barHeight", 30)
assert(entry1:GetHeight() == 30 and entry1._bar._setHeight == 30 and entry1.Icon:GetWidth() == 30, "barHeight slider updates live entry, bar, and icon C-side sizes")
scrollBox:Update()
assert(entry1:GetHeight() == 30 and select(2, entrySecret:GetPoint(1)) == entry1, "ScrollBox:Update preserves C-side bar height and row chaining")
inCombat = true
ns.Set("meters.barHeight", 28)
assert(entry1:GetHeight() == 30, "must NOT resize Blizzard DamageMeter bars during combat")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(entry1:GetHeight() == 28 and entry1._bar._setHeight == 28, "PLAYER_REGEN_ENABLED applies deferred barHeight")

-- Combat deferral for new unskinned window.
local win2 = CreateFrame("Frame", "DamageMeterSessionWindow2", UIParent)
DamageMeterSessionWindow2 = win2
inCombat = true
ns.Set("meters.bgAlpha", 0.75)
assert(MT._skinnedWindows[win2] == nil, "must NOT create new skin frames on unskinned Blizzard windows during combat")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(MT._skinnedWindows[win2] and MT._skinnedWindows[win2].bd:IsShown(), "PLAYER_REGEN_ENABLED skins deferred window")

-- 4 active skins across Chat and DamageMeter.
ns.Set("chat.enabled", true)
for _, skin in ipairs({ "classicwow", "marble", "terminal", "polestar" }) do
	ns.Set("ui.skin", skin)
	assert(ns.Theme.SkinId() == skin)
	local chatBd = CH._backdrop()
	assert(chatBd.TextWell:IsShown() == (skin == "marble"), "Marble shows readable dark TextWell for bright chat colors, dark skins keep native ground")
	assert(winState.bd.psSkin and winState.bd.psSkin.skin == (skin == "polestar" and "polestar" or (skin .. "/polestar")), "DamageMeter backdrop repaints for skin " .. skin)
	if skin == "classicwow" then
		assert(win.SettingsDropdown._bg:GetAlpha() == 0.85, "Classic DamageMeter preserves native Blizzard header buttons")
	elseif skin == "polestar" then
		assert(win.SettingsDropdown._bg:GetAlpha() == 0, "Polestar DamageMeter dims Blizzard header buttons")
	end
end
ns.Set("chat.enabled", false)

-- Preview panel must set Font before SetText on every FontString.
local previewHost = CreateFrame("Frame", nil, UIParent)
local previewPanel = MT.BuildPreviewPanel(previewHost)
assert(#previewPanel.rows == 5, "BuildPreviewPanel builds 5 sample rows with fonts set before SetText")
assert(previewPanel.root.psSkin ~= nil, "BuildPreviewPanel uses Theme.Skin window engine")
assert(previewPanel.barHeight == 28 and previewPanel.rows[1]:GetHeight() == 28, "preview panel applies active barHeight to sample rows")

-- Disabling restores Blizzard's original backdrop, header, buttons, bar subregions, and bar textures.
ns.Set("meters.enabled", false)
assert(not winState.bd:IsShown() and not winState.rule:IsShown())
assert(entry1:GetHeight() == 24 and entry1._bar._setHeight == 24 and entry1.Icon:GetWidth() == 20, "disabling restores entry, bar, and icon sizes")
local restPt, restRel, restRelPt, restX, restY = entrySecret:GetPoint(1)
assert(restPt == "TOPLEFT" and restRel == scrollBox and restRelPt == "TOPLEFT" and restX == 0 and restY == -24, "disabling restores original row anchor")
assert(winBgTex:GetAlpha() == 0.65 and winHdrTex:GetAlpha() == 0.9 and hdrBgTex:GetAlpha() == 0.85, "disabling restores Blizzard window and header alphas")
assert(win.DamageMeterTypeDropdown._bg:GetAlpha() == 0.85 and not winState.btnIcons[win.DamageMeterTypeDropdown]:IsShown(), "disabling restores Blizzard header button art")
assert(not eState1.track:IsShown() and not eState1.borderFrame:IsShown() and not eState1.iconBorder:IsShown())
assert(entry1._bar.Background:GetAlpha() == 0.75 and entry1._bar.BackgroundEdge:GetAlpha() == 0.8 and entry1._bar.BackgroundRegions[1]:GetAlpha() == 0.6, "disabling restores Blizzard bar background alphas")
assert(entry1._bar._lastTex == "Interface\\TargetingFrame\\UI-StatusBar", "disabling restores Blizzard bar texture")

-- 4. 10-locale explicit entry check for all Chat & Meters keys.
local CHAT_METERS_KEYS = {
	"Chat", "Meters", "Combat meter", "Chat window", "Message formatting",
	"Combat & threat meter", "Layout & bars", "Style chat window", "Timestamps",
	"Short channel names", "Class icons & colours", "Hover link tooltips", "Whisper markers",
	"Backdrop opacity", "Chat font size", "Copy chat", "Scroll to bottom",
	"Style Blizzard damage meter", "Clean header backdrop", "Header divider",
	"Satin flat bars", "Bar borders", "Bar height", "Text size", "Damage Done",
}
local origLocale = GetLocale
for _, loc in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	local Lloc = setmetatable({}, { __index = function(_, k) return k end })
	GetLocale = function() return loc end
	assert(loadfile(root .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", { L = Lloc })
	for _, k in ipairs(CHAT_METERS_KEYS) do
		assert(rawget(Lloc, k) ~= nil, string.format("Locale %s missing explicit entry for '%s'", loc, k))
	end
end
GetLocale = origLocale

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("chat & meters: native Blizzard_DamageMeter skinning, Chat formatting, secret safety, combat deferral, 4 skins, and 10 locales checked")
