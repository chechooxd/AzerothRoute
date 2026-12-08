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
	f.SetScale = function(self, s) self._scale = s end
	f.GetScale = function(self) return self._scale or 1 end
	f.ClearAllPoints = function(self) self._points = {} end
	f.SetPoint = function(self, ...)
		self._points = self._points or {}
		self._points[#self._points + 1] = { ... }
	end
	f.GetNumPoints = function(self) return self._points and #self._points or 0 end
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
		t.SetSize = function(tex, w, h) tex._w = w; tex._h = h end
		t.GetWidth = function(tex) return tex._w or 16 end
		t.GetHeight = function(tex) return tex._h or 16 end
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
		fs.ClearAllPoints = function(s) s._points = {} end
		fs.SetPoint = function(s, ...)
			s._points = s._points or {}
			s._points[#s._points + 1] = { ... }
		end
		fs.GetNumPoints = function(s) return s._points and #s._points or 0 end
		fs.GetPoint = function(s, idx)
			local pt = s._points and s._points[idx or 1]
			if pt then return unpack(pt) end
			return nil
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
ChatFrame1.ScrollToBottom = function(self) self._scrolledBottom = true; self._scrollOff = 0 end
ChatFrame1._scrollMax = 20
ChatFrame1._scrollOff = 10
ChatFrame1.GetMaxScrollRange = function(self) return self._scrollMax or 0 end
ChatFrame1.GetScrollOffset = function(self) return self._scrollOff or 0 end
ChatFrame1.AddMessage = function(_, text) addedMessages[#addedMessages + 1] = text end
ChatFrame1.StartSizing = function(self, edge) self._sizing = edge end
ChatFrame1.StopMovingOrSizing = function(self) self._stoppedSizing = true end
ChatFrame1.ScrollBar = CreateFrame("Slider", nil, ChatFrame1)
ChatFrame1.ScrollToBottomButton = CreateFrame("Button", nil, ChatFrame1)
ChatFrame1.ResizeButton = CreateFrame("Button", nil, ChatFrame1)
ChatFrame1.Selection = CreateFrame("Frame", nil, ChatFrame1)
ChatFrame1.Selection:SetPoint("TOPLEFT", ChatFrame1, "TOPLEFT", -34, 62)
ChatFrame1.Selection:SetPoint("BOTTOMRIGHT", ChatFrame1, "BOTTOMRIGHT", 26, -32)
GeneralDockManager = CreateFrame("Frame", "GeneralDockManager", UIParent)
GeneralDockManager:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPLEFT", 0, 3)
GeneralDockManager:SetPoint("BOTTOMRIGHT", ChatFrame1, "TOPRIGHT", 0, 3)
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
local function attachMockBtnArt(b)
	local nt = b:CreateTexture(nil, "ARTWORK")
	nt:SetAlpha(1)
	b._normalTex = nt
	b.GetNormalTexture = function(s) return s._normalTex end
end
ChatFrameMenuButton = CreateFrame("Button", "ChatFrameMenuButton", ChatFrame1ButtonFrame)
ChatFrameMenuButton:SetSize(26, 26)
ChatFrameMenuButton:SetScale(1)
ChatFrameMenuButton:SetAlpha(1)
ChatFrameMenuButton:SetPoint("BOTTOM", ChatFrame1ButtonFrame, "BOTTOM", 0, 2)
attachMockBtnArt(ChatFrameMenuButton)
ChatFrameChannelButton = CreateFrame("Button", "ChatFrameChannelButton", ChatFrame1ButtonFrame)
ChatFrameChannelButton:SetSize(26, 26)
ChatFrameChannelButton:SetScale(1)
ChatFrameChannelButton:SetAlpha(1)
ChatFrameChannelButton:SetPoint("BOTTOM", ChatFrameMenuButton, "TOP", 0, 2)
attachMockBtnArt(ChatFrameChannelButton)
QuickJoinToastButton = CreateFrame("Button", "QuickJoinToastButton", UIParent)
QuickJoinToastButton:SetSize(26, 30)
QuickJoinToastButton:SetScale(1)
QuickJoinToastButton:SetAlpha(1)
QuickJoinToastButton:SetPoint("BOTTOMLEFT", ChatFrame1ButtonFrame, "TOPLEFT", 0, 4)
attachMockBtnArt(QuickJoinToastButton)
QuickJoinToastButton.FriendCount = QuickJoinToastButton:CreateFontString(nil, "OVERLAY")
QuickJoinToastButton.FriendCount:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
QuickJoinToastButton.FriendCount:SetText("19")
QuickJoinToastButton.FriendCount:SetTextColor(1, 0.82, 0, 1)
QuickJoinToastButton.FriendCount:SetPoint("BOTTOM", QuickJoinToastButton, "BOTTOM", 0, 2)

CombatLogQuickButtonFrame_Custom = CreateFrame("Frame", "CombatLogQuickButtonFrame_Custom", UIParent)
CombatLogQuickButtonFrame_Custom:SetHeight(24)
CombatLogQuickButtonFrame_Custom:SetPoint("BOTTOMLEFT", UIParent, "TOPLEFT", 0, 0)
CombatLogQuickButtonFrame_CustomTexture = CombatLogQuickButtonFrame_Custom:CreateTexture(nil, "BACKGROUND")
CombatLogQuickButtonFrame_CustomTexture:SetAlpha(1)
CombatLogQuickButtonFrame_Custom.GetRegions = function() return CombatLogQuickButtonFrame_CustomTexture end
local function makeCombatLogBtn(label, checked)
	local b = CreateFrame("Button", nil, CombatLogQuickButtonFrame_Custom)
	attachMockBtnArt(b)
	local fs = b:CreateFontString(nil, "OVERLAY")
	fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	fs:SetText(label)
	fs:SetTextColor(checked and 1 or 0.6, checked and 1 or 0.6, checked and 1 or 0.6, 1)
	b._fs = fs
	b.GetFontString = function(s) return s._fs end
	b.GetChecked = function() return checked end
	return b
end
local clBtn1 = makeCombatLogBtn("Mis acciones", false)
local clBtn2 = makeCombatLogBtn("Me afecta", true)
CombatLogQuickButtonFrame_Custom.GetChildren = function() return clBtn1, clBtn2 end
SELECTED_CHAT_FRAME = ChatFrame1
NUM_CHAT_WINDOWS = 1
FCFTab_UpdateAlpha = function(tab) if tab and tab.SetAlpha then tab:SetAlpha(0.2) end end
-- A whisper opens a temporary window past NUM_CHAT_WINDOWS (ChatFrame11), listed in CHAT_FRAMES.
CHAT_FRAMES = { "ChatFrame1" }
FCF_OpenTemporaryWindow = function()
	ChatFrame11 = CreateFrame("Frame", "ChatFrame11", UIParent)
	ChatFrame11.GetFont = function() return "Fonts\\FRIZQT__.TTF", 13, "" end
	ChatFrame11.SetFont = function(self, p, sz) self._fontSz = sz end
	ChatFrame11Tab = CreateFrame("Button", "ChatFrame11Tab", UIParent)
	ChatFrame11Tab.Left, ChatFrame11Tab.Middle, ChatFrame11Tab.Right = makeTabTex(), makeTabTex(), makeTabTex()
	ChatFrame11Tab.Text = ChatFrame11Tab:CreateFontString(nil, "OVERLAY")
	ChatFrame11EditBox = CreateFrame("EditBox", "ChatFrame11EditBox", UIParent)
	ChatFrame11EditBox.Left = makeTabTex()
	CHAT_FRAMES[#CHAT_FRAMES + 1] = "ChatFrame11"
	return ChatFrame11
end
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
	local fillTexObj = {
		GetTexture = function() return curTex end,
		SetTexture = function(_, t) curTex = t; bar._lastTex = t end,
		SetAtlas = function(_, a) curTex = a; bar._lastTex = a end,
	}
	bar.GetStatusBarTexture = function() return fillTexObj end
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
scrollBox.Layout = function() end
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

-- Mock Blizzard_Menu (Menu.GetManager) with pooled root menu + nested submenu.
local rootMenu = CreateFrame("Frame", "BlizzPooledMenu1", UIParent)
rootMenu:Hide()
rootMenu.NineSlice = rootMenu:CreateTexture(nil, "BACKGROUND")
rootMenu.NineSlice:SetAlpha(1)
local function wrapCompositorFontString(fs)
	fs.SetFont = nil
	local prevMeta = getmetatable(fs)
	setmetatable(fs, {
		__index = function(t, k)
			if k == "SetFont" then
				error("Use of function 'SetFont' is disallowed. (Index)")
			end
			if prevMeta and prevMeta.__index then
				if type(prevMeta.__index) == "function" then
					return prevMeta.__index(t, k)
				end
				return prevMeta.__index[k]
			end
			return nil
		end,
	})
end

local activeItemFS = rootMenu:CreateFontString(nil, "OVERLAY")
activeItemFS:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
activeItemFS:SetText("DPS")
activeItemFS:SetTextColor(1, 1, 1, 1)
wrapCompositorFontString(activeItemFS)
local disabledItemFS = rootMenu:CreateFontString(nil, "OVERLAY")
disabledItemFS:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
disabledItemFS:SetText("Eliminar ventana")
disabledItemFS:SetTextColor(0.5, 0.5, 0.5, 1)
wrapCompositorFontString(disabledItemFS)
local goldItemFS = rootMenu:CreateFontString(nil, "OVERLAY")
goldItemFS:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
goldItemFS:SetText("Sanación")
goldItemFS:SetTextColor(1, 0.82, 0, 1)
wrapCompositorFontString(goldItemFS)
rootMenu.GetRegions = function() return rootMenu.NineSlice, activeItemFS, disabledItemFS, goldItemFS end

local subMenu = CreateFrame("Frame", "BlizzPooledSubMenu1", rootMenu)
subMenu:Hide()
subMenu.Background = subMenu:CreateTexture(nil, "BACKGROUND")
subMenu.Background:SetAlpha(1)
local subItemFS = subMenu:CreateFontString(nil, "OVERLAY")
subItemFS:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
subItemFS:SetText("Daño infligido")
subItemFS:SetTextColor(1, 1, 1, 1)
subMenu.GetRegions = function() return subMenu.Background, subItemFS end
rootMenu.GetChildren = function() return subMenu end

local unrelatedBtn = CreateFrame("Button", "UnrelatedPlayerBtn", UIParent)
local menuMgr = {
	_open = nil,
	GetOpenMenu = function(self) return self._open end,
	OpenMenu = function(self, owner)
		self._open = rootMenu
		rootMenu:Show()
		if owner == win.DamageMeterTypeDropdown then
			subMenu:Show()
		else
			subMenu:Hide()
		end
		return rootMenu
	end,
	CloseMenu = function(self)
		self._open = nil
		subMenu:Hide()
		rootMenu:Hide()
		if rootMenu._scripts and rootMenu._scripts.OnHide then
			rootMenu._scripts.OnHide(rootMenu)
		end
	end,
}
Menu = { GetManager = function() return menuMgr end }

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

-- 2. Enable Chat: backdrop strata, non-fading tabs, focus-only EditBox skin, chrome hiding, skinned utility dock & combat log bar, slim scrollbar, secret safety, and clean restore.
local utilKeysBefore = {}
for _, b in ipairs({ QuickJoinToastButton, ChatFrameChannelButton, ChatFrameMenuButton, ChatFrame1.Selection, CombatLogQuickButtonFrame_Custom }) do
	utilKeysBefore[b] = {}
	for k in pairs(b) do utilKeysBefore[b][k] = true end
end

ns.Set("chat.enabled", true)
assert(CH._backdrop() and CH._backdrop():IsShown(), "Chat backdrop shown when enabled")
assert(CH._backdrop().psSkin ~= nil, "Chat backdrop uses Theme.Skin window engine")
assert(CH._backdrop().psLight == true, "Chat backdrop uses lightweight psLight panel framing")
assert(CH._backdrop():GetFrameStrata() == "BACKGROUND" and CH._backdrop():GetFrameLevel() == 2, "Chat backdrop sits in BACKGROUND strata behind tabs")
local bdP1, bdR1, bdRP1, bdX1, bdY1 = CH._backdrop():GetPoint(1)
local bdP2, bdR2, bdRP2, bdX2, bdY2 = CH._backdrop():GetPoint(2)
assert(bdP1 == "TOPLEFT" and bdR1 == ChatFrame1 and bdRP1 == "TOPLEFT" and bdX1 == -10 and bdY1 == 32, "Chat backdrop wraps tightly on ChatFrame1 TOPLEFT")
assert(bdP2 == "BOTTOMRIGHT" and bdR2 == ChatFrame1 and bdRP2 == "BOTTOMRIGHT" and bdX2 == 14 and bdY2 == -10, "Chat backdrop wraps tightly on ChatFrame1 BOTTOMRIGHT")
for k in pairs(ChatFrame1.Selection) do
	assert(utilKeysBefore[ChatFrame1.Selection][k], "must NOT write custom fields onto ChatFrame1.Selection: " .. tostring(k))
end
local gdmP1, gdmR1, gdmRP1, gdmX1, gdmY1 = GeneralDockManager:GetPoint(1)
local gdmP2, gdmR2, gdmRP2, gdmX2, gdmY2 = GeneralDockManager:GetPoint(2)
assert(gdmP1 == "BOTTOMLEFT" and gdmR1 == CH._backdrop() and gdmRP1 == "TOPLEFT" and gdmX1 == 6 and gdmY1 == -27, "GeneralDockManager left anchors inside backdrop header")
assert(gdmP2 == "BOTTOMRIGHT" and gdmR2 == CH._backdrop() and gdmRP2 == "TOPRIGHT" and gdmX2 == -76 and gdmY2 == -27, "GeneralDockManager right stops before header tools")
assert(ChatFrame1Tab.Left.alpha == 0 and ChatFrame1ButtonFrame:GetAlpha() == 0, "Blizzard noisy tab/button-rail chrome hidden")
assert(ChatFrame1.ScrollBar:GetAlpha() == 0 and ChatFrame1.ScrollToBottomButton:GetAlpha() == 0, "Mainline ScrollBar and ScrollToBottomButton hidden cleanly")
ChatFrame1.ScrollBar:Show()
ChatFrame1.ScrollBar:SetAlpha(1)
ChatFrame1.ScrollBar:SetShown(true)
ChatFrame1.ResizeButton:SetShown(true)
assert(not ChatFrame1.ScrollBar:IsShown() and not ChatFrame1.ResizeButton:IsShown() and ChatFrame1.ScrollBar:GetAlpha() == 0, "ScrollBar/ResizeButton Show/SetShown/SetAlpha hooks prevent Blizzard chrome from reappearing while enabled")
assert(ChatFrame1._fontSz == 13)

-- Slim built-in scroll indicator displays when scroll history > 0 and hides when maxRange == 0.
local sTrack, sThumb = CH._scrollIndicator()
assert(sTrack and sThumb and sTrack:IsShown() and sThumb:IsShown(), "slim scroll indicator shown when chat has scroll range")
ChatFrame1._scrollMax = 0
CH._refresh()
assert(not sTrack:IsShown() and not sThumb:IsShown(), "slim scroll indicator hides when chat has no scroll range")
ChatFrame1._scrollMax = 20
CH._refresh()
assert(sTrack:IsShown() and sThumb:IsShown(), "slim scroll indicator reappears when scroll range > 0")

-- Compact top-left utility dock skins Blizzard's 3 chat utility buttons with flat vector icons without taint.
local utilDock = assert(CH._utilityDock(), "Chat utility dock must exist when enabled")
assert(utilDock:IsShown(), "utility dock shown when Chat is enabled")
assert(utilDock.psSkin ~= nil and utilDock.psLight == true, "utility dock uses lightweight Theme.Skin window framing")
assert(utilDock:GetFrameStrata() == "LOW", "utility dock sits on LOW strata")
local dockPt, dockRel, dockRelPt, dockX, dockY = utilDock:GetPoint(1)
assert(dockPt == "BOTTOMLEFT" and dockRel == CH._backdrop() and dockRelPt == "TOPLEFT" and dockX == 0 and dockY == 4, "utility dock anchors 4px above top-left of Chat backdrop")
for _, b in ipairs({ QuickJoinToastButton, ChatFrameChannelButton, ChatFrameMenuButton }) do
	assert(b:GetParent() == utilDock, "utility button reparented to dock")
	assert(b:IsShown() and b:GetAlpha() == 1, "utility button remains visible and full alpha")
	assert(math.abs(b:GetScale() - 1) < 0.001, "skinned utility button runs at clean 1.0 scale")
	assert(b:GetHeight() == 22, "skinned utility button uses uniform 22px height")
	assert(b._normalTex:GetAlpha() == 0, "Blizzard raw metallic normal texture dimmed cleanly")
	local uSkin = CH._utilitySkinState[b]
	assert(uSkin and uSkin.icon and uSkin.icon:IsShown(), "utility button displays themed flat vector icon overlay")
	for k in pairs(b) do
		assert(utilKeysBefore[b][k], "must NOT write custom fields onto Blizzard utility button: " .. tostring(k))
	end
end
assert(QuickJoinToastButton:GetWidth() == 36 and ChatFrameChannelButton:GetWidth() == 22 and ChatFrameMenuButton:GetWidth() == 22, "QuickJoinToastButton accommodates FriendCount while Channel/Menu are 22x22")
local fcPt, fcRel, fcRP = QuickJoinToastButton.FriendCount:GetPoint(1)
assert(fcPt == "LEFT" and fcRel == CH._utilitySkinState[QuickJoinToastButton].icon and fcRP == "RIGHT", "FriendCount repositions cleanly beside flat friends icon")

local qPt, qRel, qRelPt = QuickJoinToastButton:GetPoint(1)
local cPt, cRel, cRelPt = ChatFrameChannelButton:GetPoint(1)
local mPt, mRel, mRelPt = ChatFrameMenuButton:GetPoint(1)
assert(qPt == "LEFT" and qRel == utilDock and qRelPt == "LEFT", "QuickJoinToastButton anchors to dock left")
assert(cPt == "LEFT" and cRel == QuickJoinToastButton and cRelPt == "RIGHT", "ChatFrameChannelButton chains right of QuickJoinToastButton")
assert(mPt == "LEFT" and mRel == ChatFrameChannelButton and mRelPt == "RIGHT", "ChatFrameMenuButton chains right of ChatFrameChannelButton")

-- Anti-reset SetPoint / SetSize / SetParent / FriendCount hooks snap utility buttons back cleanly.
do
	QuickJoinToastButton:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
	local snapPt, snapRel = QuickJoinToastButton:GetPoint(1)
	assert(snapPt == "LEFT" and snapRel == utilDock, "SetPoint hook prevents Blizzard from moving docked utility buttons away")
	QuickJoinToastButton:SetSize(44, 44)
	assert(QuickJoinToastButton:GetWidth() == 36 and QuickJoinToastButton:GetHeight() == 22, "SetSize hook preserves docked button dimensions")
	QuickJoinToastButton:SetParent(UIParent)
	local onUtilShow = QuickJoinToastButton:GetScript("OnShow")
	if onUtilShow then onUtilShow(QuickJoinToastButton) end
	assert(QuickJoinToastButton:GetParent() == utilDock, "OnShow hook keeps utility button reparented in dock")
	QuickJoinToastButton.FriendCount:ClearAllPoints()
	QuickJoinToastButton.FriendCount:SetPoint("BOTTOM", QuickJoinToastButton, "BOTTOM", 0, -10)
	local fcSnapPt, fcSnapRel = QuickJoinToastButton.FriendCount:GetPoint(1)
	assert(fcSnapPt == "LEFT" and fcSnapRel == CH._utilitySkinState[QuickJoinToastButton].icon, "FriendCount SetPoint hook keeps counter anchored beside icon")
end

-- Hover background on chat header & utility buttons clears cleanly on OnMouseDown / OnHide.
do
	local gear
	for _, button in ipairs(mock.frames) do
		local icon = rawget(button, "Icon")
		if rawget(button, "HoverBg") and icon and icon:GetTexture() == ns.Theme.Media("gear") then
			gear = button
			break
		end
	end
	assert(gear, "chat settings gear is present")
	gear:GetScript("OnEnter")(gear)
	assert(GameTooltip:IsShown() and GameTooltip:GetText() == "Chat settings", "gear tooltip identifies chat settings")
	gear:GetScript("OnLeave")(gear)
	assert(not GameTooltip:IsShown(), "gear tooltip closes on leave")

	local utilSt = CH._utilitySkinState[QuickJoinToastButton]
	local onEnter = QuickJoinToastButton:GetScript("OnEnter")
	local onDown = QuickJoinToastButton:GetScript("OnMouseDown")
	local onHide = QuickJoinToastButton:GetScript("OnHide")
	if onEnter then onEnter(QuickJoinToastButton) end
	assert(utilSt.hoverBg:IsShown(), "Chat utility button shows hoverBg on OnEnter")
	if onDown then onDown(QuickJoinToastButton) end
	assert(not utilSt.hoverBg:IsShown(), "Chat utility button clears hoverBg on OnMouseDown")
	if onEnter then onEnter(QuickJoinToastButton) end
	if onHide then onHide(QuickJoinToastButton) end
	assert(not utilSt.hoverBg:IsShown(), "Chat utility button clears hoverBg on OnHide")
end

-- Combat log sub-bar (Mis acciones | Me afecta) is skinned edge-to-edge without taint.
local clState = CH._combatLogState[CombatLogQuickButtonFrame_Custom]
assert(clState and clState.bg:IsShown() and clState.rule:IsShown(), "CombatLog bar skinned with themed backdrop and bottom rule")
assert(CombatLogQuickButtonFrame_CustomTexture:GetAlpha() == 0, "Blizzard pitch-black CombatLog bar texture dimmed")
assert(clBtn1._normalTex:GetAlpha() == 0 and clBtn2._normalTex:GetAlpha() == 0, "CombatLog child button chrome dimmed")
local clP1, clR1, clRP1, clX1, clY1 = CombatLogQuickButtonFrame_Custom:GetPoint(1)
local clP2, clR2, clRP2, clX2, clY2 = CombatLogQuickButtonFrame_Custom:GetPoint(2)
assert(clP1 == "TOPLEFT" and clR1 == CH._backdrop() and clRP1 == "TOPLEFT" and clX1 == 4 and clY1 == -29, "CombatLog bar left edge aligns inside Chat backdrop")
assert(clP2 == "TOPRIGHT" and clR2 == CH._backdrop() and clRP2 == "TOPRIGHT" and clX2 == -4 and clY2 == -29, "CombatLog bar right edge aligns inside Chat backdrop")
assert(CombatLogQuickButtonFrame_Custom:GetHeight() == 22, "CombatLog bar uses clean 22px height")
for k in pairs(CombatLogQuickButtonFrame_Custom) do
	assert(utilKeysBefore[CombatLogQuickButtonFrame_Custom][k], "must NOT write custom fields onto CombatLogQuickButtonFrame_Custom: " .. tostring(k))
end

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

-- A whisper window opened later (ChatFrame11, past NUM_CHAT_WINDOWS) gets the same edit box and tab as the
-- others: Blizzard's art hidden, the skin's in its place.
FCF_OpenTemporaryWindow()
assert(CH._editSkins[ChatFrame11EditBox], "a temporary whisper window's edit box is skinned like the others")
assert(ChatFrame11EditBox.Left.alpha == 0, "a temporary whisper window's edit box hides Blizzard's art")
assert(ChatFrame11Tab.Left.alpha == 0, "a temporary whisper window's tab hides Blizzard's art")
assert(ChatFrame11._fontSz == ns.Get("chat.fontSize"), "a temporary whisper window takes the chat's font size")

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

local createCopyFrame = CreateFrame
CreateFrame = function(kind, ...)
	local frame = createCopyFrame(kind, ...)
	if kind == "EditBox" then
		frame.EnableMouse = function(self, enabled) self._mouseEnabled = enabled end
		frame.SetFocus = function(self) self._focused = true end
		frame.SetTextInsets = function(self, left, right, top, bottom)
			self._textInsets = { left, right, top, bottom }
		end
		frame.HighlightText = function(self, first, last)
			self._selection = { first or 0, last or #self:GetText() }
		end
	end
	return frame
end
CH.OpenCopy(ChatFrame1)
CreateFrame = createCopyFrame
assert(AzerothRouteChatCopyFrame and AzerothRouteChatCopyFrame:IsShown())
assert(AzerothRouteChatCopyFrame.Well and AzerothRouteChatCopyFrame.Scroll and AzerothRouteChatCopyFrame.Box, "copy dialog has clipped Well, Scroll, and Box")
assert(AzerothRouteChatCopyFrame.Scroll.Child == AzerothRouteChatCopyFrame.Box or AzerothRouteChatCopyFrame.Box:GetParent() == AzerothRouteChatCopyFrame.Scroll,
	"copy Box is the scroll child of Scroll")
assert(AzerothRouteChatCopyFrame.Box:GetText() == "First readable line\nSecond readable line")
local copyText = AzerothRouteChatCopyFrame.Box
local function hasSelection(box)
	return box._selection ~= nil and box._selection[1] ~= box._selection[2]
end
assert(not hasSelection(copyText), "opening Copy Chat must not highlight the entire transcript")
assert(copyText._focused and copyText._mouseEnabled, "copy text accepts manual selection with keyboard and mouse")
assert(copyText._textInsets[3] == 0 and copyText._textInsets[4] == 0,
	"Copy Chat keeps vertical padding outside the multiline editor so it retains the caret and selection")
assert(AzerothRouteChatCopyFrame.Hint:GetText() == "Select text to copy, then press Ctrl+C.")
assert(AzerothRouteChatCopyFrame.Close.psIconName == "close", "Copy Chat closes with the standard close icon button the skins paint")
local origGetNum, origGetMsg = ChatFrame1.GetNumMessages, ChatFrame1.GetMessageInfo
local lastScroll = 0
local origSetScroll = AzerothRouteChatCopyFrame.Scroll.SetVerticalScroll
AzerothRouteChatCopyFrame.Scroll.SetVerticalScroll = function(self, v)
	lastScroll = v or 0
	if origSetScroll then return origSetScroll(self, v) end
end
ChatFrame1.GetNumMessages = function() return 60 end
ChatFrame1.GetMessageInfo = function(_, idx) return "Line " .. idx end
copyText:HighlightText(0, 5) -- A range left selected on the previous open.
CH.OpenCopy(ChatFrame1)
assert(not hasSelection(copyText), "reopening Copy Chat clears the previous selection")
assert(AzerothRouteChatCopyFrame.Box:GetHeight() >= 60 * 18, "copy Box height grows inside ScrollFrame for 60 lines")
assert(lastScroll > 0, "copy ScrollFrame scrolls to most recent lines at bottom")
-- The box is laid out with the window on screen, on every open, the same text height or not (#1753: a scroll
-- child sized while its window was hidden is neither drawn nor clicked in game).
do
	local dlg = AzerothRouteChatCopyFrame
	local rects = {}
	local origRect = dlg.Scroll.UpdateScrollChildRect
	dlg.Scroll.UpdateScrollChildRect = function() rects[#rects + 1] = dlg:IsShown() and true or false end
	dlg:Hide()
	CH.OpenCopy(ChatFrame1)
	dlg:Hide()
	CH.OpenCopy(ChatFrame1)
	dlg.Scroll.UpdateScrollChildRect = origRect
	local shown = 0
	for _, s in ipairs(rects) do if s then shown = shown + 1 end end
	assert(shown >= 2, "each Copy Chat open lays out its box with the window shown")
end
-- The text copies plain: no colour, link, texture or atlas codes.
ChatFrame1.GetNumMessages = function() return 1 end
ChatFrame1.GetMessageInfo = function()
	return "|cff00ff00Green|r |Hitem:123|h[Sword]|h |TInterface\\Icons\\X:0|t|A:atlas:0:0|aok || bar"
end
CH.OpenCopy(ChatFrame1)
assert(AzerothRouteChatCopyFrame.Box:GetText() == "Green [Sword] ok | bar",
	"Copy Chat holds plain text: " .. AzerothRouteChatCopyFrame.Box:GetText())
ChatFrame1.GetNumMessages, ChatFrame1.GetMessageInfo = origGetNum, origGetMsg
AzerothRouteChatCopyFrame:Hide()
do
	local copyButton
	for _, button in ipairs(mock.frames) do
		local icon = rawget(button, "Icon")
		if rawget(button, "HoverBg") and icon and icon:GetTexture() == ns.Theme.Media("guides") then
			copyButton = button
			break
		end
	end
	assert(copyButton, "chat header copy button is present")
	local onClick = copyButton:GetScript("OnClick")
	local secondary = {
		GetNumMessages = function() return 2 end,
		GetMessageInfo = function(_, index) return "Secondary line " .. index end,
	}
	local selected, dock = secondary, {}
	local oldDock, oldGetSelected = GENERAL_CHAT_DOCK, FCFDock_GetSelectedWindow
	GENERAL_CHAT_DOCK = dock
	FCFDock_GetSelectedWindow = function(candidate)
		assert(candidate == dock, "copy uses the general chat dock")
		return selected
	end
	onClick(copyButton)
	assert(AzerothRouteChatCopyFrame:IsShown() and AzerothRouteChatCopyFrame.Box:GetText() == "Secondary line 1\nSecondary line 2",
		"copy button reads the chosen dock tab, not the stale SELECTED_CHAT_FRAME")
	CH.OpenCopy(ChatFrame1)
	assert(AzerothRouteChatCopyFrame.Box:GetText() == "First readable line\nSecond readable line", "an explicit copy target overrides the dock")
	selected = ChatFrame1
	onClick(copyButton)
	assert(AzerothRouteChatCopyFrame.Box:GetText() == "First readable line\nSecond readable line", "copy button follows tab changes on each click")
	GENERAL_CHAT_DOCK, FCFDock_GetSelectedWindow = oldDock, oldGetSelected
	onClick(copyButton)
	assert(AzerothRouteChatCopyFrame.Box:GetText() == "First readable line\nSecond readable line", "copy still uses SELECTED_CHAT_FRAME without the dock API")
	AzerothRouteChatCopyFrame:Hide()
end
do
	local function readAll(path)
		local f = assert(io.open(path, "rb"))
		local s = f:read("*a")
		f:close()
		return s
	end
	assert(readAll("addon/AzerothRoute/UI/Chat.lua") == readAll("tools/fork/files/UI/Chat.lua"),
		"addon/AzerothRoute/UI/Chat.lua and tools/fork/files/UI/Chat.lua must match byte-for-byte")
end

ns.Set("chat.enabled", false)
assert(not CH._backdrop():IsShown() and not utilDock:IsShown() and not resizeGrip:IsShown() and not sTrack:IsShown() and not sThumb:IsShown() and ChatFrame1Tab.Left.alpha == 1, "disabling Chat restores Blizzard tabs and hides utility dock, scrollbar indicator, and resize grip")
assert(ChatFrame1.ScrollBar:GetAlpha() == 1 and ChatFrame1.ScrollToBottomButton:GetAlpha() == 1, "disabling Chat restores ScrollBar and ScrollToBottomButton")
assert(QuickJoinToastButton:GetParent() == UIParent and ChatFrameChannelButton:GetParent() == ChatFrame1ButtonFrame and ChatFrameMenuButton:GetParent() == ChatFrame1ButtonFrame, "disabling Chat restores utility button parents")
assert(math.abs(QuickJoinToastButton:GetScale() - 1) < 0.001 and math.abs(ChatFrameChannelButton:GetScale() - 1) < 0.001 and math.abs(ChatFrameMenuButton:GetScale() - 1) < 0.001, "disabling Chat restores utility button scale")
assert(QuickJoinToastButton:GetWidth() == 26 and QuickJoinToastButton:GetHeight() == 30 and ChatFrameChannelButton:GetWidth() == 26 and ChatFrameMenuButton:GetWidth() == 26, "disabling Chat restores utility button original dimensions")
for _, b in ipairs({ QuickJoinToastButton, ChatFrameChannelButton, ChatFrameMenuButton }) do
	assert(b._normalTex:GetAlpha() == 1, "disabling Chat restores Blizzard utility button normal texture")
	assert(not CH._utilitySkinState[b].icon:IsShown(), "disabling Chat hides themed utility icon overlay")
end
local fcRestPt, fcRestRel, fcRestRP = QuickJoinToastButton.FriendCount:GetPoint(1)
assert(fcRestPt == "BOTTOM" and fcRestRel == QuickJoinToastButton and fcRestRP == "BOTTOM", "disabling Chat restores FriendCount anchor")
assert(not clState.bg:IsShown() and not clState.rule:IsShown() and CombatLogQuickButtonFrame_CustomTexture:GetAlpha() == 1 and clBtn1._normalTex:GetAlpha() == 1, "disabling Chat restores CombatLog bar chrome")
local clRestPt, clRestRel = CombatLogQuickButtonFrame_Custom:GetPoint(1)
assert(clRestPt == "BOTTOMLEFT" and clRestRel == UIParent, "disabling Chat restores CombatLog bar anchor")
local rPt, rRel, rRelPt, rX, rY = ChatFrameMenuButton:GetPoint(1)
assert(rPt == "BOTTOM" and rRel == ChatFrame1ButtonFrame and rRelPt == "BOTTOM" and rX == 0 and rY == 2, "disabling Chat restores utility button anchor")
local grP1, grR1, grRP1, grX1, grY1 = GeneralDockManager:GetPoint(1)
local grP2, grR2, grRP2, grX2, grY2 = GeneralDockManager:GetPoint(2)
assert(grP1 == "BOTTOMLEFT" and grR1 == ChatFrame1 and grRP1 == "TOPLEFT" and grX1 == 0 and grY1 == 3, "disabling Chat restores GeneralDockManager left anchor")
assert(grP2 == "BOTTOMRIGHT" and grR2 == ChatFrame1 and grRP2 == "TOPRIGHT" and grX2 == 0 and grY2 == 3, "disabling Chat restores GeneralDockManager right anchor")

-- Combat deferral for utility button docking.
inCombat = true
ns.Set("chat.enabled", true)
assert(QuickJoinToastButton:GetParent() == UIParent and not utilDock:IsShown(), "must NOT reparent or dock Blizzard utility buttons during combat")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(utilDock:IsShown() and QuickJoinToastButton:GetParent() == utilDock, "PLAYER_REGEN_ENABLED docks deferred utility buttons")
ns.Set("chat.enabled", false)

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

-- Minimizing/collapsing collapses the backdrop to the header bar, updates minimize icon (- -> +), and hides the divider rule, even in combat.
local minIcon = winState.btnIcons[win.CloseButton]
assert(minIcon and minIcon:GetTexture():find("white", 1, true) and minIcon:GetWidth() == 10 and minIcon:GetHeight() == 2, "expanded minimize button shows minus bar instead of close X")
assert(winState.minimized == false and winState.rule:IsShown(), "expanded DamageMeter shows rule and full backdrop")
local expP1, expR1, expRP1, expX1, expY1 = winState.bd:GetPoint(1)
local expP2, expR2, expRP2, expX2, expY2 = winState.bd:GetPoint(2)
assert(expP1 == "TOPLEFT" and expR1 == win and expRP1 == "TOPLEFT" and expX1 == -2 and expY1 == 2)
assert(expP2 == "BOTTOMRIGHT" and expR2 == win and expRP2 == "BOTTOMRIGHT" and expX2 == 2 and expY2 == -2)
scrollBox:Hide()
assert(winState.minimized == true and not winState.rule:IsShown(), "minimizing DamageMeter via ScrollBox:Hide collapses state and hides rule")
assert(minIcon:GetTexture():find("plus", 1, true) and minIcon:GetWidth() == 11 and minIcon:GetHeight() == 11, "minimized button flips icon to +")
local colP1, colR1, colRP1, colX1, colY1 = winState.bd:GetPoint(1)
local colP2, colR2, colRP2, colX2, colY2 = winState.bd:GetPoint(2)
local colP3, colR3, colRP3, colX3, colY3 = winState.bd:GetPoint(3)
local colP4, colR4, colRP4, colX4, colY4 = winState.bd:GetPoint(4)
assert(colP1 == "LEFT" and colR1 == win and colRP1 == "LEFT" and colX1 == -2 and colY1 == 0)
assert(colP2 == "RIGHT" and colR2 == win and colRP2 == "RIGHT" and colX2 == 2 and colY2 == 0)
assert(colP3 == "TOP" and colR3 == win and colRP3 == "TOP" and colX3 == 0 and colY3 == 2)
assert(colP4 == "BOTTOM" and colR4 == hdr and colRP4 == "BOTTOM" and colX4 == 0 and colY4 == -2, "collapsed backdrop stops cleanly at header bottom")
scrollBox:Show()
assert(winState.minimized == false and winState.rule:IsShown(), "expanding DamageMeter via ScrollBox:Show restores full backdrop and rule")
assert(minIcon:GetTexture():find("white", 1, true) and minIcon:GetWidth() == 10 and minIcon:GetHeight() == 2, "expanding flips icon back to -")
inCombat = true
scrollBox:SetShown(false)
assert(winState.minimized == true and not winState.rule:IsShown(), "minimizing works immediately during combat via addon-owned backdrop")
scrollBox:SetShown(true)
assert(winState.minimized == false and winState.rule:IsShown(), "expanding works immediately during combat via addon-owned backdrop")
inCombat = false

-- Blizzard_Menu dropdown & nested submenu skinning + pooled menu restoration.
local menuKeysBefore, subMenuKeysBefore = {}, {}
for k in pairs(rootMenu) do menuKeysBefore[k] = true end
for k in pairs(subMenu) do subMenuKeysBefore[k] = true end

menuMgr:OpenMenu(win.DamageMeterTypeDropdown)
local mState = MT._skinnedMenus[rootMenu]
local smState = MT._skinnedMenus[subMenu]
assert(mState and mState.bd:IsShown() and mState.bd.psMenu == true and mState.bd.psSkin ~= nil, "DamageMeter dropdown menu receives Theme.Skin panel with psMenu")
assert(rootMenu.NineSlice:GetAlpha() == 0, "Blizzard NineSlice on DamageMeter menu dimmed")
assert(smState and smState.bd:IsShown() and subMenu.Background:GetAlpha() == 0, "nested DamageMeter submenu also skinned cleanly")
do
	local actR, actG, actB = activeItemFS:GetTextColor()
	local dr, dg, db = disabledItemFS:GetTextColor()
	local gr, gg, gb = goldItemFS:GetTextColor()
	assert(dr < actR and dg < actG and db < actB, string.format("disabled menu item keeps dimmed color (disabled=%.2f,%.2f,%.2f active=%.2f,%.2f,%.2f)", dr, dg, db, actR, actG, actB))
	assert(math.abs(gr - actR) > 0.05 or math.abs(gg - actG) > 0.05 or math.abs(gb - actB) > 0.05,
		"DamageMeter menu preserves gold/accent color distinctly from normal menu items")
end

-- Hovering menu items or clicking/opening dropdowns does not overwrite colors or leave stuck btnHovers.
do
	local sd = win.SettingsDropdown
	local sHover = winState.btnHovers[sd]
	assert(sHover ~= nil, "SettingsDropdown must have hoverBg texture")
	local onEnter = sd:GetScript("OnEnter")
	local onDown = sd:GetScript("OnMouseDown")
	if onEnter then onEnter(sd) end
	assert(sHover:IsShown(), "Meter button shows hoverBg on OnEnter")
	if onDown then onDown(sd) end
	assert(not sHover:IsShown(), "Meter button clears hoverBg on OnMouseDown so popup does not leave stuck glow")

	-- A truthy sentinel models a secret boolean: it must never decide hover state.
	local origMouseOver = sd.IsMouseOver
	local refresh, close = {}, {}
	for i, value in ipairs({ true, false, secret }) do
		sd.IsMouseOver = function() return value end
		onEnter(sd)
		mock:Fire("DAMAGE_METER_CURRENT_SESSION_UPDATED")
		refresh[i] = sHover:IsShown()

		menuMgr:OpenMenu(sd)
		onEnter(sd)
		menuMgr:CloseMenu()
		close[i] = sHover:IsShown()
	end
	sd.IsMouseOver = origMouseOver
	assert(refresh[1] and close[1] and not refresh[2] and not close[2], "readable mouseover keeps normal hover behavior")
	assert(not refresh[3] and not close[3], ("secret mouseover must not preserve hover (refresh=%s, menu close=%s)")
		:format(tostring(refresh[3]), tostring(close[3])))
end
for k in pairs(rootMenu) do
	assert(menuKeysBefore[k], "must NOT write custom fields onto Blizzard pooled menu frame: " .. tostring(k))
end
for k in pairs(subMenu) do
	assert(subMenuKeysBefore[k], "must NOT write custom fields onto Blizzard pooled submenu frame: " .. tostring(k))
end

-- Pooled menu opened by non-DamageMeter owner restores Blizzard chrome cleanly.
menuMgr:OpenMenu(unrelatedBtn)
assert(not mState.bd:IsShown() and rootMenu.NineSlice:GetAlpha() == 1, "pooled menu opened by unrelated UI restores Blizzard chrome")

-- Opening again from DamageMeter skins it, and disabling meters.enabled restores it.
menuMgr:OpenMenu(win.SettingsDropdown)
assert(mState.bd:IsShown() and rootMenu.NineSlice:GetAlpha() == 0, "SettingsDropdown opens themed menu")
ns.Set("meters.enabled", false)
assert(not mState.bd:IsShown() and rootMenu.NineSlice:GetAlpha() == 1, "disabling Meters restores open DamageMeter menu")
menuMgr:CloseMenu()
ns.Set("meters.enabled", true)
winState = MT._skinnedWindows[win]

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

-- Bar height updates via pure C-side sizing, anti-reset hooks (SetHeight/SetSize/SetAtlas/Layout), and combat deferral.
ns.Set("meters.barHeight", 30)
assert(entry1:GetHeight() == 30 and entry1._bar._setHeight == 30 and entry1.Icon:GetWidth() == 30, "barHeight slider updates live entry, bar, and icon C-side sizes")
scrollBox:Update()
assert(entry1:GetHeight() == 30 and select(2, entrySecret:GetPoint(1)) == entry1, "ScrollBox:Update preserves C-side bar height and row chaining")

entry1:SetHeight(16)
assert(entry1:GetHeight() == 30 and entry1._bar._setHeight == 30, "entry SetHeight anti-reset hook keeps configured barHeight")
entry1:SetSize(260, 16)
assert(entry1:GetHeight() == 30 and entry1.Icon:GetWidth() == 30, "entry SetSize anti-reset hook keeps configured barHeight")
entry1._bar:SetHeight(16)
assert(entry1._bar._setHeight == 30, "bar SetHeight anti-reset hook keeps configured barHeight")
entry1._bar:GetStatusBarTexture():SetAtlas("DamageMeter-Bar-Fill")
assert(entry1._bar._lastTex:find("white", 1, true), "fill texture SetAtlas hook preserves flat satin white texture")
entrySecret:ClearAllPoints()
entrySecret:SetPoint("TOPLEFT", scrollBox, "TOPLEFT", 0, -24)
scrollBox:Layout()
assert(select(2, entrySecret:GetPoint(1)) == entry1, "ScrollBox:Layout hook re-chains row spacing immediately")

inCombat = true
ns.Set("meters.barHeight", 28)
assert(entry1:GetHeight() == 30, "must NOT resize Blizzard DamageMeter bars during combat")
entry1:SetHeight(16)
assert(entry1:GetHeight() == 16, "entry SetHeight hook defers cleanly during combat lockdown")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
assert(entry1:GetHeight() == 28 and entry1._bar._setHeight == 28, "PLAYER_REGEN_ENABLED applies deferred barHeight")

-- Combat deferral for new unskinned window + headerless minimize fallback.
local win2 = CreateFrame("Frame", "DamageMeterSessionWindow2", UIParent)
win2.ScrollBox = CreateFrame("Frame", nil, win2)
DamageMeterSessionWindow2 = win2
inCombat = true
ns.Set("meters.bgAlpha", 0.75)
assert(MT._skinnedWindows[win2] == nil, "must NOT create new skin frames on unskinned Blizzard windows during combat")
inCombat = false
mock:Fire("PLAYER_REGEN_ENABLED")
local win2State = MT._skinnedWindows[win2]
assert(win2State and win2State.bd:IsShown(), "PLAYER_REGEN_ENABLED skins deferred window")
win2.ScrollBox:Hide()
assert(win2State.minimized == true and not win2State.rule:IsShown() and win2State.bd:GetHeight() == 30, "headerless window falls back to 30px header height when minimized")
win2.ScrollBox:Show()
assert(win2State.minimized == false and win2State.rule:IsShown(), "headerless window restores full backdrop when expanded")

-- 4 active skins across Chat and DamageMeter.
ns.Set("chat.enabled", true)
for _, skin in ipairs({ "classicwow", "marble", "terminal", "polestar" }) do
	ns.Set("ui.skin", skin)
	assert(ns.Theme.SkinId() == skin)
	local chatBd = CH._backdrop()
	local chatDock = CH._utilityDock()
	assert(chatBd.TextWell:IsShown() == (skin == "marble"), "Marble shows readable dark TextWell for bright chat colors, dark skins keep native ground")
	assert(chatDock and chatDock.psSkin and chatDock.psSkin.skin == (skin == "polestar" and "polestar" or (skin .. "/polestar")), "Chat utility dock repaints for skin " .. skin)
	assert(winState.bd.psSkin and winState.bd.psSkin.skin == (skin == "polestar" and "polestar" or (skin .. "/polestar")), "DamageMeter backdrop repaints for skin " .. skin)
	-- Clean header is the player's option and works the same in every skin.
	assert(win.SettingsDropdown._bg:GetAlpha() == 0, "Clean header dims Blizzard header buttons in skin " .. skin)
	ns.Set("meters.cleanHeader", false)
	assert(win.SettingsDropdown._bg:GetAlpha() == 0.85, "Clean header off keeps Blizzard header buttons in skin " .. skin)
	ns.Set("meters.cleanHeader", true)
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
	"Chat", "Chat settings", "Meters", "Combat meter", "Chat window", "Message formatting",
	"Combat & threat meter", "Layout & bars", "Style chat window", "Timestamps",
	"Short channel names", "Class icons & colours", "Hover link tooltips", "Whisper markers",
	"Backdrop opacity", "Chat font size", "Copy chat", "Scroll to bottom",
	"Select text to copy, then press Ctrl+C.",
	"Style Blizzard damage meter", "Clean header backdrop", "Header divider",
	"Satin flat bars", "Bar borders", "Bar height", "Text size", "Damage Done", "Show Blizzard damage meter",
	"Turns the game's own damage meter on or off, the same switch as in the game's settings. The styling below applies to it.",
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
