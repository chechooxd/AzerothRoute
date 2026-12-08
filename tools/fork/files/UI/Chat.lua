-- AzerothRoute Cleaner Chat module (GPL-3.0-only).
-- Opt-in FlareUI-inspired chat skinning, timestamps, short channels, class icons
-- & custom class colours, hover link tooltips, whisper markers, and copy dialog.
-- Built for WoW: Forever (16001) secret-value and protected-action rules.
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local UFS = ns.UnitFrameSkin

local readable = Compat and Compat.Readable or function(v) return v end
local floor, format = math.floor, string.format

local CH = {}
ns.Chat = CH

local PREFIX = "chat."

ns.RegisterDefaults("chat", {
	enabled = false,
	timestamps = true,
	shortChannels = true,
	classIcons = true,
	linkTooltips = true,
	whisperMarkers = true,
	bgAlpha = 0.88,
	fontSize = 13,
})

local function get(key)
	return ns.Get and ns.Get(PREFIX .. key)
end

local function media(name)
	if Theme and Theme.Media then
		local m = Theme.Media(name)
		if m then return m end
	end
	return "Interface\\Buttons\\WHITE8x8"
end

local function accentRGB()
	if Theme and Theme.Accent then
		local r, g, b = Theme.Accent()
		if type(r) == "number" then return r, g, b end
	end
	return 0.95, 0.76, 0.30
end

-- The active skin's chat look (Theme.ChromeLook): tabCap is the selected tab's wash, tabLine
-- its underline alpha, groundMax caps the ground's opacity, headerAlpha and ruleAlpha the header
-- band and rule. Empty: the defaults below.
local function chatLook()
	return Theme and Theme.ChromeLook and Theme.ChromeLook("chat") or {}
end

local function themeColor(token, fr, fg, fb, fa)
	if Theme and Theme.Color then
		local r, g, b, a = Theme.Color(token)
		if type(r) == "number" then return r, g, b, a or 1 end
	end
	return fr or 0.1, fg or 0.1, fb or 0.12, fa or 1
end

local function isLightGround()
	local r, g, b = themeColor("bg", 0.04, 0.10, 0.20, 1)
	return (0.299 * r + 0.587 * g + 0.114 * b) > 0.5
end

local function classRGB(classFile)
	if UFS and UFS.Color and type(classFile) == "string" and classFile ~= "" then
		return UFS.Color(classFile)
	end
	if Theme and Theme.ClassColor and type(classFile) == "string" then
		local r, g, b = Theme.ClassColor(classFile)
		if type(r) == "number" then return r, g, b end
	end
	return 0.9, 0.9, 0.9
end

local function rgbHex(r, g, b)
	return format("%02x%02x%02x", floor((r or 1) * 255 + 0.5), floor((g or 1) * 255 + 0.5), floor((b or 1) * 255 + 0.5))
end

local function classIconTag(classFile)
	local coords = CLASS_ICON_TCOORDS and type(classFile) == "string" and CLASS_ICON_TCOORDS[classFile]
	if not coords then return "" end
	local l, r, t, b = coords[1], coords[2], coords[3], coords[4]
	local px = function(v) return floor(v * 256 + 0.5) end
	return format("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:13:13:0:0:256:256:%d:%d:%d:%d|t",
		px(l), px(r), px(t), px(b))
end

local EVENT_TAGS = {
	CHAT_MSG_SAY = "[S]",
	CHAT_MSG_YELL = "[Y]",
	CHAT_MSG_GUILD = "[G]",
	CHAT_MSG_OFFICER = "[O]",
	CHAT_MSG_PARTY = "[P]",
	CHAT_MSG_PARTY_LEADER = "[PL]",
	CHAT_MSG_RAID = "[R]",
	CHAT_MSG_RAID_LEADER = "[RL]",
	CHAT_MSG_RAID_WARNING = "[RW]",
	CHAT_MSG_INSTANCE_CHAT = "[I]",
	CHAT_MSG_INSTANCE_CHAT_LEADER = "[IL]",
	CHAT_MSG_WHISPER = "[W]",
	CHAT_MSG_WHISPER_INFORM = "[W]",
	CHAT_MSG_BN_WHISPER = "[BN]",
	CHAT_MSG_BN_WHISPER_INFORM = "[BN]",
}

local EVENT_HEX = {
	CHAT_MSG_SAY = "ffffff",
	CHAT_MSG_YELL = "ff4040",
	CHAT_MSG_GUILD = "40ff40",
	CHAT_MSG_OFFICER = "40c040",
	CHAT_MSG_PARTY = "aaaaff",
	CHAT_MSG_PARTY_LEADER = "77c8ff",
	CHAT_MSG_RAID = "ff7f00",
	CHAT_MSG_RAID_LEADER = "ff4800",
	CHAT_MSG_RAID_WARNING = "ff4800",
	CHAT_MSG_INSTANCE_CHAT = "ff7f00",
	CHAT_MSG_INSTANCE_CHAT_LEADER = "ff4800",
	CHAT_MSG_WHISPER = "ff80ff",
	CHAT_MSG_WHISPER_INFORM = "ff80ff",
	CHAT_MSG_BN_WHISPER = "00fff6",
	CHAT_MSG_BN_WHISPER_INFORM = "00fff6",
	CHAT_MSG_CHANNEL = "ffc0c0",
}

local FULL_NAMES = {
	CHAT_MSG_SAY = "Say",
	CHAT_MSG_YELL = "Yell",
	CHAT_MSG_GUILD = "Guild",
	CHAT_MSG_OFFICER = "Officer",
	CHAT_MSG_PARTY = "Party",
	CHAT_MSG_PARTY_LEADER = "Party Leader",
	CHAT_MSG_RAID = "Raid",
	CHAT_MSG_RAID_LEADER = "Raid Leader",
	CHAT_MSG_INSTANCE_CHAT = "Instance",
	CHAT_MSG_WHISPER = "Whisper",
	CHAT_MSG_WHISPER_INFORM = "To",
}

-- Pure message formatter shared between live ChatFrame filters and the Options preview.
function CH.FormatLine(event, msg, author, classFile, channelNum, timeStr, opts)
	opts = opts or {}
	local timestamps = opts.timestamps ~= nil and opts.timestamps or get("timestamps")
	local shortChannels = opts.shortChannels ~= nil and opts.shortChannels or get("shortChannels")
	local classIcons = opts.classIcons ~= nil and opts.classIcons or get("classIcons")
	local whisperMarkers = opts.whisperMarkers ~= nil and opts.whisperMarkers or get("whisperMarkers")

	local parts = {}
	if timestamps then
		local t = timeStr or (date and date("%H:%M")) or "15:48"
		parts[#parts + 1] = "|cff7fb4d8<" .. t .. ">|r"
	end

	local tag
	if event == "CHAT_MSG_CHANNEL" and channelNum and tostring(channelNum) ~= "" then
		tag = "[" .. tostring(channelNum) .. "]"
	elseif shortChannels then
		tag = EVENT_TAGS[event]
	elseif FULL_NAMES[event] then
		tag = "[" .. (L[FULL_NAMES[event]] or FULL_NAMES[event]) .. "]"
	end

	local col = EVENT_HEX[event] or "e8e2d4"
	if tag then
		parts[#parts + 1] = "|cff" .. col .. tag .. "|r"
	end

	if whisperMarkers and (event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_BN_WHISPER") then
		parts[#parts + 1] = "|cffff80ff>>|r"
	elseif whisperMarkers and (event == "CHAT_MSG_WHISPER_INFORM" or event == "CHAT_MSG_BN_WHISPER_INFORM") then
		parts[#parts + 1] = "|cffff80ff<<|r"
	end

	if type(author) == "string" and author ~= "" then
		local displayAuthor = author
		if Compat and Compat.SenderName then
			displayAuthor = Compat.SenderName(author) or author
		end
		local prefixIcon = (classIcons and type(classFile) == "string" and classFile ~= "") and classIconTag(classFile) or ""
		local nameCol = col
		if classIcons and type(classFile) == "string" and classFile ~= "" then
			nameCol = rgbHex(classRGB(classFile))
		end
		parts[#parts + 1] = prefixIcon .. "|cff" .. nameCol .. "[" .. displayAuthor .. "]|r:"
	end

	parts[#parts + 1] = "|cff" .. col .. tostring(msg or "") .. "|r"
	return table.concat(parts, " ")
end

local backdrop, textWell, headerBg, headerTools, headerRule, resizeHandle, utilityDock, scrollTrack, scrollThumb, copyFrame, copyBox
local headerButtons = {}
local hiddenChrome = {}
local styledFrames = {}
local hookedLinks = {}
local hookedWheels = {}
local wrappedAddMessage = setmetatable({}, { __mode = "k" })
local skinnedEditBoxes = setmetatable({}, { __mode = "k" })
local hookedChrome = setmetatable({}, { __mode = "k" })
local guardingChrome = setmetatable({}, { __mode = "k" })
local savedEditBoxPoints = setmetatable({}, { __mode = "k" })
local tabIndicators = setmetatable({}, { __mode = "k" })
local savedUtilityState = setmetatable({}, { __mode = "k" })
local utilitySkinState = setmetatable({}, { __mode = "k" })
local combatLogState = setmetatable({}, { __mode = "k" })
local savedDockManagerPoints = setmetatable({}, { __mode = "k" })
local hookedUtility = setmetatable({}, { __mode = "k" })
local hookedFriendCount = setmetatable({}, { __mode = "k" })
local positioningUtility = setmetatable({}, { __mode = "k" })
local dimmedTex = setmetatable({}, { __mode = "k" })
local hookedDimAlpha = setmetatable({}, { __mode = "k" })
local guardDimAlpha = false
local layingOutUtility = false
local pendingUtilitySync = false
local authorClass = {}
local hookedTabFuncs = false
local hookedCombatLogFuncs = false

local UTILITY_BUTTONS = {
	{ "QuickJoinToastButton", "icon-rep" },
	{ "ChatFrameChannelButton", "speaker" },
	{ "ChatFrameMenuButton", "icon-talk" },
}
local DOCK_PAD_X = 4
local DOCK_PAD_Y = 3
local DOCK_GAP = 2
local DOCK_BTN_H = 22

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function isTexture(obj)
	return type(obj) == "table" and obj.GetObjectType and obj:GetObjectType() == "Texture"
end

local function isFontString(obj)
	return type(obj) == "table" and obj.GetObjectType and obj:GetObjectType() == "FontString"
end

local function saveAndDim(origAlphaMap, tex, hide)
	if not isTexture(tex) then return end
	if hide then
		if origAlphaMap[tex] == nil then
			origAlphaMap[tex] = (tex.GetAlpha and tex:GetAlpha()) or 1
		end
		dimmedTex[tex] = true
		if tex.SetAlpha then
			guardDimAlpha = true
			tex:SetAlpha(0)
			guardDimAlpha = false
		end
		if hooksecurefunc and not hookedDimAlpha[tex] and type(tex.SetAlpha) == "function" then
			hookedDimAlpha[tex] = true
			hooksecurefunc(tex, "SetAlpha", function(self, a)
				if not guardDimAlpha and dimmedTex[self] and a ~= 0 then
					guardDimAlpha = true
					self:SetAlpha(0)
					guardDimAlpha = false
				end
			end)
		end
	else
		dimmedTex[tex] = nil
		if origAlphaMap[tex] ~= nil and tex.SetAlpha then
			guardDimAlpha = true
			tex:SetAlpha(origAlphaMap[tex])
			guardDimAlpha = false
			origAlphaMap[tex] = nil
		end
	end
end

local function restoreAllDimmed(origAlphaMap)
	if not origAlphaMap then return end
	for tex, alpha in pairs(origAlphaMap) do
		dimmedTex[tex] = nil
		if isTexture(tex) and tex.SetAlpha then
			guardDimAlpha = true
			tex:SetAlpha(alpha)
			guardDimAlpha = false
		end
		origAlphaMap[tex] = nil
	end
end

local function dimButtonArt(origAlphaMap, btn, hide, skipSet)
	if type(btn) ~= "table" then return end
	local function handle(tex)
		if isTexture(tex) and not (skipSet and skipSet[tex]) then
			saveAndDim(origAlphaMap, tex, hide)
		end
	end
	for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
		if type(btn[getter]) == "function" then
			handle(btn[getter](btn))
		end
	end
	for _, key in ipairs({ "Background", "Bg", "Border", "NineSlice", "Icon", "FriendsButton", "Flash" }) do
		local val = rawget(btn, key)
		if isTexture(val) then
			handle(val)
		elseif type(val) == "table" and val.GetRegions then
			for _, r in ipairs({ val:GetRegions() }) do handle(r) end
		end
	end
	if btn.GetRegions then
		for _, r in ipairs({ btn:GetRegions() }) do handle(r) end
	end
end

local function firstFontStringRegion(frame)
	if type(frame) ~= "table" or not frame.GetRegions then return nil end
	for _, r in ipairs({ frame:GetRegions() }) do
		if isFontString(r) then return r end
	end
	return nil
end

local function cacheAuthorClass(author, guid)
	author = readable(author)
	guid = readable(guid)
	if type(author) ~= "string" or author == "" then return end
	if type(guid) == "string" and guid ~= "" and GetPlayerInfoByGUID then
		local ok, _, cf = pcall(GetPlayerInfoByGUID, guid)
		cf = ok and readable(cf) or nil
		if type(cf) == "string" and cf ~= "" then
			authorClass[author] = cf
			local short = author:match("^([^%-]+)")
			if short and short ~= "" then authorClass[short] = cf end
		end
	end
end

local function resolveClass(name)
	if type(name) ~= "string" or name == "" then return nil end
	local short = name:match("^([^%-]+)") or name
	if authorClass[name] then return authorClass[name] end
	if authorClass[short] then return authorClass[short] end
	if UnitName and UnitClass then
		local function checkUnit(u)
			local un = readable(UnitName(u))
			if un == name or un == short then
				local _, cf = UnitClass(u)
				cf = readable(cf)
				if type(cf) == "string" and cf ~= "" then
					authorClass[short] = cf
					return cf
				end
			end
		end
		local cf = checkUnit("player")
		if cf then return cf end
		for i = 1, 4 do
			cf = checkUnit("party" .. i)
			if cf then return cf end
		end
	end
	return nil
end

local CHANNEL_LINK_TAGS = {
	GUILD = "[G]",
	OFFICER = "[O]",
	PARTY = "[P]",
	PARTY_LEADER = "[PL]",
	RAID = "[R]",
	RAID_LEADER = "[RL]",
	RAID_WARNING = "[RW]",
	INSTANCE_CHAT = "[I]",
	INSTANCE_CHAT_LEADER = "[IL]",
}

local function escapeLuaPattern(s)
	return (s:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

local function replacePrefixTemplate(text, globalName, replacement)
	local tmpl = rawget(_G, globalName)
	if type(tmpl) ~= "string" or tmpl == "" then return text, false end
	-- Strip trailing punctuation/whitespace variance cleanly while matching "%s <verb>: ".
	local pat = "^" .. escapeLuaPattern(tmpl):gsub("%%%%s", "(.-)")
	local updated, n = text:gsub(pat, replacement, 1)
	return updated, n > 0
end

-- Transform live ChatFrame:AddMessage lines safely (ignores Midnight secret strings).
function CH.TransformMessage(text, timeStr, opts)
	local rText = readable(text)
	if type(rText) ~= "string" or rText == "" then return text end
	opts = opts or {}
	local timestamps = opts.timestamps ~= nil and opts.timestamps or get("timestamps")
	local shortChannels = opts.shortChannels ~= nil and opts.shortChannels or get("shortChannels")
	local classIcons = opts.classIcons ~= nil and opts.classIcons or get("classIcons")
	local whisperMarkers = opts.whisperMarkers ~= nil and opts.whisperMarkers or get("whisperMarkers")

	local out = rText
	if shortChannels then
		out = out:gsub("|Hchannel:([A-Z_]+)|h%[.-%]|h", function(kind)
			local tag = CHANNEL_LINK_TAGS[kind]
			if tag then return "|Hchannel:" .. kind .. "|h" .. tag .. "|h" end
			return nil
		end)
		out = out:gsub("|Hchannel:CHANNEL:(%d+)|h%[.-%]|h", "|Hchannel:CHANNEL:%1|h[%1]|h")
		local changed
		out, changed = replacePrefixTemplate(out, "CHAT_SAY_GET", "[S] %1: ")
		if not changed then
			out = replacePrefixTemplate(out, "CHAT_YELL_GET", "[Y] %1: ")
		end
	end

	if whisperMarkers then
		local changed
		out, changed = replacePrefixTemplate(out, "CHAT_WHISPER_GET", (shortChannels and "[W] " or "") .. "|cffff80ff>>|r %1: ")
		if not changed then
			out, changed = replacePrefixTemplate(out, "CHAT_WHISPER_INFORM_GET", (shortChannels and "[W] " or "") .. "|cffff80ff<<|r %1: ")
		end
		if not changed then
			out, changed = replacePrefixTemplate(out, "CHAT_BN_WHISPER_GET", (shortChannels and "[BN] " or "") .. "|cff00fff6>>|r %1: ")
		end
		if not changed then
			out = replacePrefixTemplate(out, "CHAT_BN_WHISPER_INFORM_GET", (shortChannels and "[BN] " or "") .. "|cff00fff6<<|r %1: ")
		end
	end

	if classIcons then
		out = out:gsub("(|Hplayer:([^:|]+)[^|]*|h)(%[?[^%]]+%]?)(|h)", function(openLink, targetName, disp, closeLink)
			local cf = resolveClass(targetName)
			if not cf then return openLink .. disp .. closeLink end
			local icon = classIconTag(cf)
			local hex = rgbHex(classRGB(cf))
			local colored = "|cff" .. hex .. disp .. "|r"
			return icon .. openLink .. colored .. closeLink
		end)
	end

	if timestamps and not out:match("^%s*[<%[]%d%d:%d%d") and not out:match("^|c%x+[<%[]%d%d:%d%d") then
		local t = timeStr or (date and date("%H:%M")) or "15:48"
		out = "|cff7fb4d8<" .. t .. ">|r " .. out
	end

	return out
end

local SAFE_LINKS = {
	item = true, spell = true, quest = true, enchant = true,
	achievement = true, talent = true, trade = true, instancelock = true,
}

local function onHyperlinkEnter(frame, link)
	if not (get("enabled") and get("linkTooltips")) then return end
	link = readable(link)
	if type(link) ~= "string" then return end
	local kind = link:match("^([^:]+):")
	if not (kind and SAFE_LINKS[kind]) then return end
	if GameTooltip and GameTooltip.SetOwner and GameTooltip.SetHyperlink then
		GameTooltip:SetOwner(frame, "ANCHOR_CURSOR")
		pcall(GameTooltip.SetHyperlink, GameTooltip, link)
		if GameTooltip.Show then GameTooltip:Show() end
	end
end

local function onHyperlinkLeave()
	if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
end

local function updateScrollIndicator(cf)
	if not (get("enabled") and scrollTrack and scrollThumb) then
		if scrollTrack then scrollTrack:Hide() end
		if scrollThumb then scrollThumb:Hide() end
		return
	end
	local target = cf or rawget(_G, "SELECTED_CHAT_FRAME") or rawget(_G, "ChatFrame1")
	local maxRange = target and target.GetMaxScrollRange and readable(target:GetMaxScrollRange())
	local offset = target and target.GetScrollOffset and readable(target:GetScrollOffset())
	if type(maxRange) ~= "number" or maxRange <= 0 or type(offset) ~= "number" then
		scrollTrack:Hide()
		scrollThumb:Hide()
		return
	end
	local trackH = scrollTrack.GetHeight and readable(scrollTrack:GetHeight())
	if type(trackH) ~= "number" or trackH <= 0 then trackH = 120 end
	local thumbH = math.max(18, floor(trackH * 0.25))
	local travel = math.max(0, trackH - thumbH)
	local ratio = math.max(0, math.min(1, offset / maxRange))
	local bottomY = floor(travel * ratio + 0.5)
	scrollThumb:SetHeight(thumbH)
	scrollThumb:ClearAllPoints()
	scrollThumb:SetPoint("BOTTOM", scrollTrack, "BOTTOM", 0, bottomY)
	local ar, ag, ab = accentRGB()
	local dr, dg, db = themeColor("divider", ar, ag, ab, 0.45)
	scrollTrack:SetVertexColor(dr, dg, db, 0.20)
	scrollThumb:SetVertexColor(ar, ag, ab, 0.78)
	scrollTrack:Show()
	scrollThumb:Show()
end

local function onMouseWheel(frame, delta)
	if not get("enabled") then return end
	if IsShiftKeyDown and IsShiftKeyDown() then
		if delta > 0 and frame.ScrollToTop then frame:ScrollToTop()
		elseif delta < 0 and frame.ScrollToBottom then frame:ScrollToBottom() end
	else
		local n = (IsControlKeyDown and IsControlKeyDown()) and 3 or 1
		for _ = 1, n do
			if delta > 0 and frame.ScrollUp then frame:ScrollUp()
			elseif delta < 0 and frame.ScrollDown then frame:ScrollDown() end
		end
	end
	updateScrollIndicator(frame)
end

local function paintCopyDialogColors(dlg)
	if not dlg then return end
	local ar, ag, ab = accentRGB()
	local tr, tg, tb = themeColor("title", ar, ag, ab, 1)
	local dr, dg, db = themeColor("textDim", 0.75, 0.75, 0.75, 1)
	local xr, xg, xb = themeColor("text", 0.95, 0.93, 0.88, 1)
	local ir, ig, ib = themeColor("icon", 0.85, 0.85, 0.85, 1)
	if dlg.Title then dlg.Title:SetTextColor(tr, tg, tb, 1) end
	if dlg.Hint then dlg.Hint:SetTextColor(dr, dg, db, 1) end
	if dlg.Box then dlg.Box:SetTextColor(xr, xg, xb, 1) end
	if dlg.Close and dlg.Close.Icon then dlg.Close.Icon:SetVertexColor(ir, ig, ib, 1) end
end

local function ensureCopyDialog()
	if copyFrame then return copyFrame end
	local f = CreateFrame("Frame", "AzerothRouteChatCopyFrame", UIParent)
	f:SetSize(520, 340)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	f:SetFrameStrata("DIALOG")
	if f.EnableMouse then f:EnableMouse(true) end
	if f.SetMovable then f:SetMovable(true) end
	if f.RegisterForDrag then f:RegisterForDrag("LeftButton") end
	f:SetScript("OnDragStart", function(self) if self.StartMoving then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self) if self.StopMovingOrSizing then self:StopMovingOrSizing() end end)

	f.psEdgeNow = true
	if Theme and Theme.Skin then
		Theme.Skin(f, "window")
	else
		local bg = f:CreateTexture(nil, "BACKGROUND", nil, 0)
		bg:SetTexture(media("white"))
		bg:SetAllPoints(f)
		bg:SetVertexColor(0.04, 0.05, 0.08, 0.94)
		f.Bg = bg
	end

	local title = f:CreateFontString(nil, "OVERLAY")
	if Theme and Theme.Font then Theme.Font(title, "heading") end
	title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
	title:SetText(L["Copy chat"])
	f.Title = title

	local hint = f:CreateFontString(nil, "OVERLAY")
	if Theme and Theme.Font then Theme.Font(hint, "small") end
	hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
	hint:SetText(L["Select text to copy, then press Ctrl+C."])
	f.Hint = hint

	-- The standard window close (each skin paints it: Classic's red RedButton-Exit).
	local close
	if ns.Widgets and ns.Widgets.IconButton then
		close = ns.Widgets.IconButton(f, "close", 22, L["Close"], function() f:Hide() end)
	else
		close = CreateFrame("Button", nil, f)
		close:SetSize(22, 22)
		local ct = close:CreateTexture(nil, "ARTWORK")
		ct:SetTexture(media("close"))
		ct:SetAllPoints(close)
		close.Icon = ct
		close:SetScript("OnClick", function() f:Hide() end)
	end
	close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
	f.Close = close

	local well = CreateFrame("Frame", nil, f)
	well:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -38)
	well:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 34)
	if well.SetClipsChildren then well:SetClipsChildren(true) end
	if Theme and Theme.Skin then Theme.Skin(well, "editbox") end
	f.Well = well

	local W = ns.Widgets
	local sf = (W and W.Scroll) and W.Scroll(well) or CreateFrame("ScrollFrame", nil, well)
	sf:SetPoint("TOPLEFT", well, "TOPLEFT", 0, -6)
	sf:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", 0, 6)
	if sf.SetClipsChildren then sf:SetClipsChildren(true) end
	if not (W and W.Scroll) and sf.EnableMouseWheel then
		sf:EnableMouseWheel(true)
		sf:SetScript("OnMouseWheel", function(self, delta)
			if not (self.GetVerticalScroll and self.SetVerticalScroll) then return end
			local maxS = (self.GetVerticalScrollRange and self:GetVerticalScrollRange()) or 0
			local cur = self:GetVerticalScroll() or 0
			self:SetVerticalScroll(math.max(0, math.min(maxS, cur - delta * 36)))
		end)
	end
	f.Scroll = sf

	local box = CreateFrame("EditBox", nil, sf)
	if W and W.ScrollChild then
		W.ScrollChild(sf, box)
	elseif sf.SetScrollChild then
		sf:SetScrollChild(box)
	end
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	if box.EnableMouse then box:EnableMouse(true) end
	box:SetWidth(520 - 28 - 18)
	-- The scroll frame supplies vertical padding. Insets on a multiline edit box can reset its caret.
	if box.SetTextInsets then box:SetTextInsets(8, 8, 0, 0) end
	if Theme and Theme.Font then Theme.Font(box, "body") end
	box:SetScript("OnEscapePressed", function() f:Hide() end)

	-- The text measured in the box's font at its inner width: long lines wrap.
	local measure = f:CreateFontString(nil, "BACKGROUND")
	if Theme and Theme.Font then Theme.Font(measure, "body") end
	measure:SetWidth(520 - 28 - 18 - 16)
	if measure.SetWordWrap then measure:SetWordWrap(true) end
	if measure.SetJustifyH then measure:SetJustifyH("LEFT") end
	measure:Hide()

	local function syncCopyScroll(lineCount)
		local viewH = 340 - 72 - 12
		local estH
		if lineCount then
			measure:SetText(box:GetText() or "")
			estH = math.max(lineCount * 18, measure:GetStringHeight() or 0) + 20
		else
			estH = box.GetHeight and box:GetHeight() or 0
		end
		local contentH = math.max(viewH, estH)
		if W and W.SetScrollContent then
			W.SetScrollContent(sf, contentH, viewH)
		else
			box:SetHeight(contentH)
		end
		-- Always, with the window shown (#1753): a scroll child sized while hidden is neither drawn nor clicked.
		if lineCount and sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
		return contentH, viewH
	end
	box:SetScript("OnTextChanged", function() syncCopyScroll() end)
	if well.EnableMouse then well:EnableMouse(true) end
	well:SetScript("OnMouseUp", function()
		if box.SetFocus then box:SetFocus() end
	end)

	f.Box = box
	f._syncCopyScroll = syncCopyScroll
	copyBox = box
	copyFrame = f
	paintCopyDialogColors(f)
	f:Hide()
	return f
end

-- A chat line as plain text to copy: colour, link, texture, atlas and Battle.net name codes would paste as
-- codes. A typed "|" is "||" in a line.
local function plainLine(text)
	return (text:gsub("||", "\1")
		:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
		:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "???")
		:gsub("\1", "|"))
end

function CH.OpenCopy(chatFrame)
	local target = chatFrame or rawget(_G, "SELECTED_CHAT_FRAME") or rawget(_G, "ChatFrame1")
	local dlg = ensureCopyDialog()
	local lines = {}
	if target and target.GetNumMessages and target.GetMessageInfo then
		local count = readable(target:GetNumMessages()) or 0
		local start = math.max(1, count - 120)
		for i = start, count do
			local text = readable(target:GetMessageInfo(i))
			if type(text) == "string" and text ~= "" then
				lines[#lines + 1] = plainLine(text)
			end
		end
	end
	dlg.psEdgeNow = true
	if Theme and Theme.Repaint then
		Theme.Repaint(dlg)
		if dlg.Well then Theme.Repaint(dlg.Well) end
	elseif Theme and Theme.Border then
		local ar, ag, ab = accentRGB()
		Theme.Border(dlg, ar, ag, ab, 0.85, nil, 1)
	end
	paintCopyDialogColors(dlg)
	-- Shown first: the box is laid out on screen (#1753), now and again next frame, once the client has sized it.
	dlg:Show()
	copyBox:SetText(table.concat(lines, "\n"))
	local function toBottom()
		local contentH, viewH = dlg._syncCopyScroll(#lines)
		local bottom = math.max(0, contentH - viewH)
		if ns.Widgets and ns.Widgets.ScrollTo then
			ns.Widgets.ScrollTo(dlg.Scroll, bottom)
		elseif dlg.Scroll and dlg.Scroll.SetVerticalScroll then
			dlg.Scroll:SetVerticalScroll(bottom)
		end
	end
	toBottom()
	local timer = rawget(_G, "C_Timer")
	if type(timer) == "table" and type(timer.After) == "function" then
		timer.After(0, function() if dlg:IsShown() then toBottom() end end)
	end
	if copyBox.SetFocus then copyBox:SetFocus() end
	if copyBox.HighlightText then copyBox:HighlightText(0, 0) end
end

local function makeHeaderBtn(parent, iconName, tipText, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(20, 20)
	local hbg = b:CreateTexture(nil, "BACKGROUND", nil, 0)
	hbg:SetTexture(media("white"))
	hbg:SetAllPoints(b)
	hbg:Hide()
	b.HoverBg = hbg
	local tex = b:CreateTexture(nil, "ARTWORK")
	tex:SetTexture(media(iconName))
	tex:SetSize(13, 13)
	tex:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.Icon = tex
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		local ar, ag, ab = accentRGB()
		local ir, ig, ib = themeColor("iconHover", ar, ag, ab, 1)
		if self.HoverBg then
			self.HoverBg:SetVertexColor(ar, ag, ab, 0.18)
			self.HoverBg:Show()
		end
		self.Icon:SetVertexColor(ir, ig, ib, 1)
		if GameTooltip and GameTooltip.SetOwner then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tipText)
			GameTooltip:Show()
		end
	end)
	local function resetHeaderHover(self)
		if self.HoverBg then self.HoverBg:Hide() end
		local r, g, bCol = themeColor("icon", 0.82, 0.80, 0.75, 0.78)
		self.Icon:SetVertexColor(r, g, bCol, 0.78)
		if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
	end
	b:SetScript("OnLeave", resetHeaderHover)
	b:SetScript("OnMouseDown", resetHeaderHover)
	b:HookScript("OnHide", resetHeaderHover)
	local r, g, bCol = themeColor("icon", 0.82, 0.80, 0.75, 0.78)
	tex:SetVertexColor(r, g, bCol, 0.78)
	headerButtons[#headerButtons + 1] = b
	return b
end

local function ensureBackdrop(cf)
	if backdrop then return backdrop end
	local f = CreateFrame("Frame", "AzerothRouteChatBackdrop", UIParent)
	if f.SetFrameStrata then f:SetFrameStrata("BACKGROUND") end
	if f.SetFrameLevel then f:SetFrameLevel(2) end
	f.psLight = true
	f.psBgAlpha = tonumber(get("bgAlpha")) or 0.88
	f.psEdgeNow = true
	if Theme and Theme.Skin then
		Theme.Skin(f, "window")
	else
		local bg = f:CreateTexture(nil, "BACKGROUND", nil, 0)
		bg:SetTexture(media("white"))
		bg:SetAllPoints(f)
		f.Bg = bg
	end

	local well = f:CreateTexture(nil, "BACKGROUND", nil, 1)
	well:SetTexture(media("white"))
	well:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -29)
	well:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
	well:SetVertexColor(0.08, 0.07, 0.06, 0.78)
	well:Hide()
	f.TextWell = well
	textWell = well

	local hbg = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	hbg:SetTexture(media("white"))
	hbg:SetHeight(26)
	hbg:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
	hbg:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
	headerBg = hbg

	local rule = f:CreateTexture(nil, "OVERLAY", nil, 1)
	rule:SetTexture(media("white"))
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -28)
	rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -28)
	headerRule = rule

	local sTrack = f:CreateTexture(nil, "OVERLAY", nil, 1)
	sTrack:SetTexture(media("white"))
	sTrack:SetWidth(3)
	sTrack:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, -34)
	sTrack:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -5, 22)
	sTrack:Hide()
	scrollTrack = sTrack

	local sThumb = f:CreateTexture(nil, "OVERLAY", nil, 2)
	sThumb:SetTexture(media("white"))
	sThumb:SetWidth(3)
	sThumb:SetHeight(24)
	sThumb:SetPoint("BOTTOM", sTrack, "BOTTOM", 0, 0)
	sThumb:Hide()
	scrollThumb = sThumb

	local tools = CreateFrame("Frame", nil, UIParent)
	if tools.SetFrameStrata then tools:SetFrameStrata("LOW") end
	tools:SetSize(68, 24)
	tools:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -3)

	local bSettings = makeHeaderBtn(tools, "gear", L["Chat settings"], function()
		if ns.UI and ns.UI.ShowOptions then ns.UI.ShowOptions("chat") end
	end)
	bSettings:SetPoint("RIGHT", tools, "RIGHT", -2, 0)

	local bBottom = makeHeaderBtn(tools, "chevron-down", L["Scroll to bottom"], function()
		local sel = rawget(_G, "SELECTED_CHAT_FRAME") or rawget(_G, "ChatFrame1")
		if sel and sel.ScrollToBottom then sel:ScrollToBottom() end
		updateScrollIndicator(sel)
	end)
	bBottom:SetPoint("RIGHT", bSettings, "LEFT", -3, 0)

	local bCopy = makeHeaderBtn(tools, "guides", L["Copy chat"], function()
		local dock = rawget(_G, "GENERAL_CHAT_DOCK")
		local getSelectedWindow = rawget(_G, "FCFDock_GetSelectedWindow")
		local selected = dock and type(getSelectedWindow) == "function" and getSelectedWindow(dock)
		CH.OpenCopy(selected)
	end)
	bCopy:SetPoint("RIGHT", bBottom, "LEFT", -3, 0)

	headerTools = tools

	local grip = CreateFrame("Button", nil, UIParent)
	if grip.SetFrameStrata then grip:SetFrameStrata("LOW") end
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
	local gTex = grip:CreateTexture(nil, "OVERLAY")
	gTex:SetTexture(media("resize"))
	gTex:SetAllPoints(grip)
	local ir, ig, ib, ia = themeColor("icon", 0.75, 0.73, 0.68, 0.75)
	gTex:SetVertexColor(ir, ig, ib, ia or 0.75)
	grip.Icon = gTex
	grip:SetScript("OnEnter", function(self)
		local ar, ag, ab = accentRGB()
		local hr, hg, hb = themeColor("iconHover", ar, ag, ab, 1)
		self.Icon:SetVertexColor(hr, hg, hb, 1)
	end)
	grip:SetScript("OnLeave", function(self)
		local lr, lg, lb, la = themeColor("icon", 0.75, 0.73, 0.68, 0.75)
		self.Icon:SetVertexColor(lr, lg, lb, la or 0.75)
	end)
	grip:SetScript("OnMouseDown", function()
		if not get("enabled") or inCombat() then return end
		local target = rawget(_G, "ChatFrame1")
		if target and target.StartSizing then
			if target.SetResizable then target:SetResizable(true) end
			if target.SetResizeBounds then target:SetResizeBounds(260, 110, 720, 500) end
			target:StartSizing("BOTTOMRIGHT")
		end
	end)
	grip:SetScript("OnMouseUp", function()
		local target = rawget(_G, "ChatFrame1")
		if target and target.StopMovingOrSizing then
			target:StopMovingOrSizing()
			local saver = rawget(_G, "FCF_SavePositionAndDimensions")
			if saver then pcall(saver, target) end
		end
	end)
	resizeHandle = grip
	backdrop = f
	return f
end

local function ensureUtilityDock(bd)
	if utilityDock then return utilityDock end
	local dock = CreateFrame("Frame", "AzerothRouteChatUtilityDock", UIParent)
	if dock.SetFrameStrata then dock:SetFrameStrata("LOW") end
	if dock.SetFrameLevel then dock:SetFrameLevel(5) end
	dock.psLight = true
	dock.psBgAlpha = (bd and bd.psBgAlpha) or tonumber(get("bgAlpha")) or 0.88
	dock.psEdgeNow = true
	if Theme and Theme.Skin then
		Theme.Skin(dock, "window")
	else
		local bg = dock:CreateTexture(nil, "BACKGROUND", nil, 0)
		bg:SetTexture(media("white"))
		bg:SetAllPoints(dock)
		dock.Bg = bg
	end
	dock:SetPoint("BOTTOMLEFT", bd, "TOPLEFT", 0, 4)
	utilityDock = dock
	return dock
end

local function getFriendCountFS(btn)
	return rawget(btn, "FriendCount") or firstFontStringRegion(btn)
end

local function saveUtilityState(btn, isQuickJoin)
	if savedUtilityState[btn] then return end
	local parent = btn.GetParent and btn:GetParent() or UIParent
	local scale = btn.GetScale and readable(btn:GetScale())
	if type(scale) ~= "number" or scale <= 0 then scale = 1 end
	local w = btn.GetWidth and readable(btn:GetWidth())
	if type(w) ~= "number" or w <= 0 then w = 26 end
	local h = btn.GetHeight and readable(btn:GetHeight())
	if type(h) ~= "number" or h <= 0 then h = 28 end
	local shown = btn.IsShown and btn:IsShown() or false
	local pts = {}
	if btn.GetNumPoints and btn.GetPoint then
		for p = 1, btn:GetNumPoints() do
			local pt, rel, relPt, x, y = btn:GetPoint(p)
			if pt then pts[#pts + 1] = { pt, rel, relPt, x, y } end
		end
	end
	local countPoints, countColor
	if isQuickJoin then
		local cfs = getFriendCountFS(btn)
		if cfs then
			if cfs.GetNumPoints and cfs.GetPoint then
				countPoints = {}
				for p = 1, cfs:GetNumPoints() do
					local pt, rel, relPt, x, y = cfs:GetPoint(p)
					if pt then countPoints[#countPoints + 1] = { pt, rel, relPt, x, y } end
				end
			end
			if cfs.GetTextColor then
				local r, g, b, a = cfs:GetTextColor()
				if type(r) == "number" then countColor = { r, g, b, a or 1 } end
			end
		end
	end
	savedUtilityState[btn] = {
		parent = parent,
		scale = scale,
		w = w,
		h = h,
		shown = shown,
		points = pts,
		countPoints = countPoints,
		countColor = countColor,
	}
end

local function ensureUtilityButtonSkin(btn, iconName)
	local st = utilitySkinState[btn]
	if st then return st end
	local hoverBg = btn.CreateTexture and btn:CreateTexture(nil, "BACKGROUND", nil, 0)
	if hoverBg then
		hoverBg:SetTexture(media("white"))
		hoverBg:SetAllPoints(btn)
		hoverBg:Hide()
	end
	local icon = btn.CreateTexture and btn:CreateTexture(nil, "OVERLAY", nil, 3)
	if icon then
		icon:SetTexture(media(iconName))
		icon:SetSize(13, 13)
	end
	local skip = {}
	if hoverBg then skip[hoverBg] = true end
	if icon then skip[icon] = true end
	st = {
		hoverBg = hoverBg,
		icon = icon,
		origAlpha = {},
		skip = skip,
	}
	utilitySkinState[btn] = st
	if btn.HookScript then
		pcall(btn.HookScript, btn, "OnEnter", function()
			if not get("enabled") then return end
			local ar, ag, ab = accentRGB()
			if st.hoverBg then
				st.hoverBg:SetVertexColor(ar, ag, ab, 0.18)
				st.hoverBg:Show()
			end
			if st.icon then
				local hr, hg, hb = themeColor("iconHover", ar, ag, ab, 1)
				st.icon:SetVertexColor(hr, hg, hb, 1)
			end
		end)
		local function clearUtilHover()
			if st.hoverBg then st.hoverBg:Hide() end
			if st.icon and get("enabled") then
				local r, g, bCol = themeColor("icon", 0.82, 0.80, 0.75, 0.82)
				st.icon:SetVertexColor(r, g, bCol, 0.82)
			end
		end
		pcall(btn.HookScript, btn, "OnLeave", clearUtilHover)
		pcall(btn.HookScript, btn, "OnMouseDown", clearUtilHover)
		pcall(btn.HookScript, btn, "OnHide", clearUtilHover)
	end
	return st
end

local function layoutUtilityButtons()
	if layingOutUtility then return end
	if not (get("enabled") and backdrop) then return end
	if inCombat() then
		pendingUtilitySync = true
		return
	end
	layingOutUtility = true
	pendingUtilitySync = false

	local dock = ensureUtilityDock(backdrop)
	dock:ClearAllPoints()
	dock:SetPoint("BOTTOMLEFT", backdrop, "TOPLEFT", 0, 4)
	dock.psBgAlpha = backdrop.psBgAlpha
	dock.psEdgeNow = true
	local ar, ag, ab = accentRGB()
	local dockBg = rawget(dock, "Bg")
	if Theme and Theme.Repaint then
		Theme.Repaint(dock)
	elseif type(dockBg) == "table" then
		dockBg:SetVertexColor(0.03, 0.04, 0.06, dock.psBgAlpha)
		if Theme and Theme.Border then Theme.Border(dock, ar, ag, ab, 0.82, nil, 1) end
	end

	local icR, icG, icB = themeColor("icon", 0.82, 0.80, 0.75, 0.82)
	local prevBtn
	local totalW = 0
	local dockedCount = 0

	local function onBlizzUtilityTouch(self)
		if layingOutUtility or positioningUtility[self] or not get("enabled") then return end
		if inCombat() then
			pendingUtilitySync = true
			return
		end
		layoutUtilityButtons()
	end

	for _, entry in ipairs(UTILITY_BUTTONS) do
		local globalName, iconName = entry[1], entry[2]
		local isQuickJoin = (globalName == "QuickJoinToastButton")
		local btn = rawget(_G, globalName)
		if btn then
			saveUtilityState(btn, isQuickJoin)
			if not hookedUtility[btn] then
				hookedUtility[btn] = true
				if hooksecurefunc then
					for _, method in ipairs({ "SetPoint", "SetSize" }) do
						if type(btn[method]) == "function" then
							hooksecurefunc(btn, method, onBlizzUtilityTouch)
						end
					end
				end
				if type(btn.HookScript) == "function" then
					pcall(btn.HookScript, btn, "OnShow", onBlizzUtilityTouch)
				end
			end

			local st = ensureUtilityButtonSkin(btn, iconName)
			dimButtonArt(st.origAlpha, btn, true, st.skip)

			positioningUtility[btn] = true
			if btn.SetParent and (not btn.GetParent or btn:GetParent() ~= dock) then
				btn:SetParent(dock)
			end
			if btn.SetScale then btn:SetScale(1) end
			if btn.SetAlpha then btn:SetAlpha(1) end
			if savedUtilityState[btn].shown and btn.Show then
				btn:Show()
			end

			local countFS = isQuickJoin and getFriendCountFS(btn) or nil
			local bw = countFS and 36 or DOCK_BTN_H
			if btn.SetSize then btn:SetSize(bw, DOCK_BTN_H) end

			if st.icon then
				st.icon:ClearAllPoints()
				if countFS then
					st.icon:SetPoint("LEFT", btn, "LEFT", 4, 0)
				else
					st.icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
				end
				if not (btn.IsMouseOver and btn:IsMouseOver()) then
					if st.hoverBg then st.hoverBg:Hide() end
					st.icon:SetVertexColor(icR, icG, icB, 0.82)
				end
				st.icon:Show()
			end
			if countFS then
				if Theme and Theme.Font then Theme.Font(countFS, "small") end
				if countFS.SetTextColor then countFS:SetTextColor(ar, ag, ab, 1) end
				if st.icon and countFS.ClearAllPoints and countFS.SetPoint then
					countFS:ClearAllPoints()
					countFS:SetPoint("LEFT", st.icon, "RIGHT", 3, 0)
				end
				if not hookedFriendCount[countFS] and hooksecurefunc and type(countFS.SetPoint) == "function" then
					hookedFriendCount[countFS] = true
					hooksecurefunc(countFS, "SetPoint", function()
						onBlizzUtilityTouch(btn)
					end)
				end
			end

			if btn.ClearAllPoints and btn.SetPoint then
				btn:ClearAllPoints()
				if not prevBtn then
					btn:SetPoint("LEFT", dock, "LEFT", DOCK_PAD_X, 0)
				else
					btn:SetPoint("LEFT", prevBtn, "RIGHT", DOCK_GAP, 0)
				end
			end
			positioningUtility[btn] = nil

			if dockedCount > 0 then totalW = totalW + DOCK_GAP end
			totalW = totalW + bw
			prevBtn = btn
			dockedCount = dockedCount + 1
		end
	end

	if dockedCount > 0 then
		dock:SetSize(floor(totalW + DOCK_PAD_X * 2 + 0.5), floor(DOCK_BTN_H + DOCK_PAD_Y * 2 + 0.5))
		dock:Show()
	else
		dock:Hide()
	end
	layingOutUtility = false
end

local function dockUtilityButtons(enable)
	if inCombat() then
		pendingUtilitySync = true
		return
	end
	pendingUtilitySync = false

	if enable and backdrop then
		layoutUtilityButtons()
		return
	end

	if utilityDock then utilityDock:Hide() end
	for _, entry in ipairs(UTILITY_BUTTONS) do
		local globalName = entry[1]
		local btn = rawget(_G, globalName)
		local uSkin = btn and utilitySkinState[btn]
		if uSkin then
			restoreAllDimmed(uSkin.origAlpha)
			if uSkin.hoverBg then uSkin.hoverBg:Hide() end
			if uSkin.icon then uSkin.icon:Hide() end
		end
		local st = btn and savedUtilityState[btn]
		if st then
			if globalName == "QuickJoinToastButton" then
				local cfs = getFriendCountFS(btn)
				if cfs then
					if st.countPoints and #st.countPoints > 0 and cfs.ClearAllPoints and cfs.SetPoint then
						cfs:ClearAllPoints()
						for i = 1, #st.countPoints do
							local rec = st.countPoints[i]
							cfs:SetPoint(rec[1], rec[2], rec[3], rec[4], rec[5])
						end
					end
					if st.countColor and cfs.SetTextColor then
						cfs:SetTextColor(st.countColor[1], st.countColor[2], st.countColor[3], st.countColor[4])
					end
				end
			end
			positioningUtility[btn] = true
			if btn.SetParent and st.parent then btn:SetParent(st.parent) end
			if btn.SetScale and st.scale then btn:SetScale(st.scale) end
			if btn.SetSize and st.w and st.h then btn:SetSize(st.w, st.h) end
			if btn.ClearAllPoints and btn.SetPoint and #st.points > 0 then
				btn:ClearAllPoints()
				for i = 1, #st.points do
					local rec = st.points[i]
					btn:SetPoint(rec[1], rec[2], rec[3], rec[4], rec[5])
				end
			end
			if btn.SetAlpha then btn:SetAlpha(1) end
			if st.shown and btn.Show then
				btn:Show()
			elseif not st.shown and btn.Hide then
				btn:Hide()
			end
			positioningUtility[btn] = nil
			savedUtilityState[btn] = nil
		end
	end
end

local function anchorDockManager(enable)
	local gdm = rawget(_G, "GeneralDockManager")
	if not gdm then return end
	if inCombat() then
		pendingUtilitySync = true
		return
	end
	if enable and backdrop then
		if not savedDockManagerPoints[gdm] and gdm.GetNumPoints and gdm.GetPoint then
			local pts = {}
			for p = 1, gdm:GetNumPoints() do
				local pt, rel, relPt, x, y = gdm:GetPoint(p)
				if pt then pts[#pts + 1] = { pt, rel, relPt, x, y } end
			end
			savedDockManagerPoints[gdm] = pts
		end
		if gdm.ClearAllPoints and gdm.SetPoint then
			gdm:ClearAllPoints()
			gdm:SetPoint("BOTTOMLEFT", backdrop, "TOPLEFT", 6, -27)
			gdm:SetPoint("BOTTOMRIGHT", backdrop, "TOPRIGHT", -76, -27)
		end
	elseif not enable and savedDockManagerPoints[gdm] then
		local pts = savedDockManagerPoints[gdm]
		if gdm.ClearAllPoints and gdm.SetPoint and #pts > 0 then
			gdm:ClearAllPoints()
			for i = 1, #pts do
				local rec = pts[i]
				gdm:SetPoint(rec[1], rec[2], rec[3], rec[4], rec[5])
			end
		end
		savedDockManagerPoints[gdm] = nil
	end
end

local function skinCombatLogBar(enable)
	local bar = rawget(_G, "CombatLogQuickButtonFrame_Custom")
	if not bar then return end
	if inCombat() then
		pendingUtilitySync = true
		return
	end

	local st = combatLogState[bar]
	if enable and backdrop then
		if not hookedCombatLogFuncs then
			hookedCombatLogFuncs = true
			if hooksecurefunc and rawget(_G, "Blizzard_CombatLog_Update_QuickButtons") then
				hooksecurefunc("Blizzard_CombatLog_Update_QuickButtons", function()
					if get("enabled") then skinCombatLogBar(true) end
				end)
			end
			if bar.HookScript then
				pcall(bar.HookScript, bar, "OnShow", function()
					if get("enabled") then skinCombatLogBar(true) end
				end)
			end
		end
		if not st then
			local pts = {}
			if bar.GetNumPoints and bar.GetPoint then
				for p = 1, bar:GetNumPoints() do
					local pt, rel, relPt, x, y = bar:GetPoint(p)
					if pt then pts[#pts + 1] = { pt, rel, relPt, x, y } end
				end
			end
			local origH = bar.GetHeight and readable(bar:GetHeight())
			if type(origH) ~= "number" or origH <= 0 then origH = 22 end
			local bg = bar.CreateTexture and bar:CreateTexture(nil, "BACKGROUND", nil, -1)
			if bg then
				bg:SetTexture(media("white"))
				bg:SetAllPoints(bar)
			end
			local rule = bar.CreateTexture and bar:CreateTexture(nil, "OVERLAY", nil, 1)
			if rule then
				rule:SetTexture(media("white"))
				rule:SetHeight(1)
				rule:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
				rule:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
			end
			local skip = {}
			if bg then skip[bg] = true end
			if rule then skip[rule] = true end
			st = {
				points = pts,
				origH = origH,
				bg = bg,
				rule = rule,
				origAlpha = {},
				origTextColor = {},
				skip = skip,
			}
			combatLogState[bar] = st
		elseif not st.points and bar.GetNumPoints and bar.GetPoint then
			local pts = {}
			for p = 1, bar:GetNumPoints() do
				local pt, rel, relPt, x, y = bar:GetPoint(p)
				if pt then pts[#pts + 1] = { pt, rel, relPt, x, y } end
			end
			st.points = pts
			local origH = bar.GetHeight and readable(bar:GetHeight())
			if type(origH) == "number" and origH > 0 then st.origH = origH end
		end

		if bar.ClearAllPoints and bar.SetPoint then
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", backdrop, "TOPLEFT", 4, -29)
			bar:SetPoint("TOPRIGHT", backdrop, "TOPRIGHT", -4, -29)
			if bar.SetHeight then bar:SetHeight(22) end
		end

		local rawBgTex = rawget(_G, "CombatLogQuickButtonFrame_CustomTexture")
		if rawBgTex then saveAndDim(st.origAlpha, rawBgTex, true) end
		if bar.GetRegions then
			for _, r in ipairs({ bar:GetRegions() }) do
				if isTexture(r) and not st.skip[r] then
					saveAndDim(st.origAlpha, r, true)
				end
			end
		end

		local ar, ag, ab = accentRGB()
		local dr, dg, db = themeColor("divider", ar, ag, ab, 0.45)
		if st.bg then
			if isLightGround() then
				st.bg:SetVertexColor(0.10, 0.09, 0.07, 0.14)
			else
				st.bg:SetVertexColor(0.03, 0.04, 0.07, 0.50)
			end
			st.bg:Show()
		end
		if st.rule then
			st.rule:SetVertexColor(dr, dg, db, 0.35)
			st.rule:Show()
		end

		local children = {}
		local seen = {}
		if bar.GetChildren then
			for _, c in ipairs({ bar:GetChildren() }) do
				if type(c) == "table" and not seen[c] then
					seen[c] = true
					children[#children + 1] = c
				end
			end
		end
		local extraBtn = rawget(_G, "CombatLogQuickButtonFrame_CustomAdditionalFilterButton")
		if type(extraBtn) == "table" and not seen[extraBtn] then
			children[#children + 1] = extraBtn
		end
		local rr, rg, rb = themeColor("tabRest", 0.76, 0.74, 0.70, 1)
		for _, child in ipairs(children) do
			dimButtonArt(st.origAlpha, child, true, st.skip)
			local fs = (child.GetFontString and child:GetFontString()) or firstFontStringRegion(child)
			if isFontString(fs) then
				if not st.origTextColor[fs] and fs.GetTextColor then
					local cr, cg, cb, ca = fs:GetTextColor()
					if type(cr) == "number" then st.origTextColor[fs] = { cr, cg, cb, ca or 1 } end
				end
				if Theme and Theme.Font then Theme.Font(fs, "small") end
				local selected = (child.GetChecked and child:GetChecked()) and true or false
				if not selected and st.origTextColor[fs] then
					local c0 = st.origTextColor[fs]
					if c0[1] > 0.90 and c0[2] > 0.90 and c0[3] > 0.90 then
						selected = true
					end
				end
				if fs.SetTextColor then
					if selected then
						fs:SetTextColor(ar, ag, ab, 1)
					else
						fs:SetTextColor(rr, rg, rb, 1)
					end
				end
			end
		end
	elseif not enable and st then
		if st.bg then st.bg:Hide() end
		if st.rule then st.rule:Hide() end
		restoreAllDimmed(st.origAlpha)
		for fs, col in pairs(st.origTextColor) do
			if isFontString(fs) and fs.SetTextColor then
				fs:SetTextColor(col[1], col[2], col[3], col[4])
			end
			st.origTextColor[fs] = nil
		end
		if st.points and #st.points > 0 and bar.ClearAllPoints and bar.SetPoint then
			bar:ClearAllPoints()
			for i = 1, #st.points do
				local rec = st.points[i]
				bar:SetPoint(rec[1], rec[2], rec[3], rec[4], rec[5])
			end
			st.points = nil
		end
		if st.origH and bar.SetHeight then
			bar:SetHeight(st.origH)
		end
	end
end

local function hideChromeObj(obj, hide)
	if not obj then return end
	if hide then
		if hiddenChrome[obj] == nil then
			hiddenChrome[obj] = obj.IsShown and obj:IsShown() or false
		end
		if obj.Hide then obj:Hide() end
		if obj.SetAlpha then
			guardingChrome[obj] = true
			obj:SetAlpha(0)
			guardingChrome[obj] = nil
		end
		if not hookedChrome[obj] and hooksecurefunc then
			hookedChrome[obj] = true
			if type(obj.Show) == "function" then
				hooksecurefunc(obj, "Show", function(self)
					if hiddenChrome[self] ~= nil and get("enabled") then
						self:Hide()
					end
				end)
			end
			if type(obj.SetShown) == "function" then
				hooksecurefunc(obj, "SetShown", function(self, shown)
					if shown and hiddenChrome[self] ~= nil and get("enabled") then
						self:Hide()
					end
				end)
			end
			if type(obj.HookScript) == "function" then
				pcall(obj.HookScript, obj, "OnShow", function(self)
					if hiddenChrome[self] ~= nil and get("enabled") then
						self:Hide()
					end
				end)
			end
			if type(obj.SetAlpha) == "function" then
				hooksecurefunc(obj, "SetAlpha", function(self, a)
					if guardingChrome[self] then return end
					if hiddenChrome[self] ~= nil and get("enabled") and a ~= 0 then
						guardingChrome[self] = true
						self:SetAlpha(0)
						guardingChrome[self] = nil
					end
				end)
			end
		end
	elseif hiddenChrome[obj] ~= nil then
		local wasShown = hiddenChrome[obj]
		hiddenChrome[obj] = nil
		if obj.SetAlpha then obj:SetAlpha(1) end
		if wasShown and obj.Show then obj:Show() end
	end
end

local TAB_TEXTURES = { "Left", "Middle", "Right", "SelectedLeft", "SelectedMiddle", "SelectedRight",
	"HighlightLeft", "HighlightMiddle", "HighlightRight", "ActiveLeft", "ActiveMiddle", "ActiveRight" }

local function paintTab(index, enable)
	local name = "ChatFrame" .. index
	local cf = rawget(_G, name)
	local tab = rawget(_G, name .. "Tab")
	if not (cf and tab) then return end

	for _, suffix in ipairs(TAB_TEXTURES) do
		local tex = rawget(_G, name .. "Tab" .. suffix) or rawget(tab, suffix)
		if type(tex) == "table" and tex.SetAlpha then tex:SetAlpha(enable and 0 or 1) end
	end

	local ind = tabIndicators[tab]
	if not enable then
		if ind then
			if ind.cap then ind.cap:Hide() end
			if ind.line then ind.line:Hide() end
		end
		return
	end

	if tab.SetAlpha then tab:SetAlpha(1) end
	local sel = rawget(_G, "SELECTED_CHAT_FRAME")
	local selected = (sel == cf) or (sel == nil and index == 1)
	local ar, ag, ab = accentRGB()
	local look = chatLook()

	if not ind and tab.CreateTexture then
		local cap = tab:CreateTexture(nil, "BACKGROUND", nil, -2)
		cap:SetTexture(media("white"))
		cap:SetPoint("TOPLEFT", tab, "TOPLEFT", 2, -2)
		cap:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -2, 1)
		local line = tab:CreateTexture(nil, "ARTWORK", nil, 2)
		line:SetTexture(media("white"))
		line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 3, 1)
		line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -3, 1)
		ind = { cap = cap, line = line }
		tabIndicators[tab] = ind
	end
	if ind then
		if selected then
			local cap = look.tabCap
			if cap then
				ind.cap:SetVertexColor(cap[1], cap[2], cap[3], cap[4] or 1)
			else
				ind.cap:SetVertexColor(ar, ag, ab, 0.14)
			end
			ind.cap:Show()
			ind.line:SetHeight(2)
			ind.line:SetVertexColor(ar, ag, ab, look.tabLine or 0.92)
			ind.line:Show()
		else
			ind.cap:Hide()
			ind.line:Hide()
		end
	end

	local text = rawget(tab, "Text") or rawget(_G, name .. "TabText") or (tab.GetFontString and tab:GetFontString())
	if type(text) == "table" and text.SetTextColor then
		if text.SetAlpha then text:SetAlpha(1) end
		if Theme and Theme.Font then Theme.Font(text, "label") end
		if isLightGround() then
			if text.SetShadowOffset then text:SetShadowOffset(0, 0) end
			if text.SetShadowColor then text:SetShadowColor(0, 0, 0, 0) end
		else
			if text.SetShadowOffset then text:SetShadowOffset(1, -1) end
			if text.SetShadowColor then text:SetShadowColor(0, 0, 0, 0.95) end
		end
		if selected then
			text:SetTextColor(ar, ag, ab, 1)
		else
			local rr, rg, rb = themeColor("tabRest", 0.76, 0.74, 0.70, 1)
			text:SetTextColor(rr, rg, rb, 1)
		end
	end
end

-- Every chat window's number: the docked ones (1..NUM_CHAT_WINDOWS) and the temporary whisper windows the
-- game opens past them (ChatFrame11 on, listed in CHAT_FRAMES).
local function chatIndices()
	local count = rawget(_G, "NUM_CHAT_WINDOWS") or 10
	local list, seen = {}, {}
	for i = 1, count do
		list[#list + 1] = i
		seen[i] = true
	end
	local names = rawget(_G, "CHAT_FRAMES")
	if type(names) == "table" then
		for _, name in ipairs(names) do
			local i = type(name) == "string" and tonumber(name:match("^ChatFrame(%d+)$"))
			if i and not seen[i] then
				list[#list + 1] = i
				seen[i] = true
			end
		end
	end
	return list
end

local function styleAllTabs(enable)
	for _, i in ipairs(chatIndices()) do paintTab(i, enable) end
end

local function anchorEditBox(eb, enable)
	if not eb then return end
	if enable and backdrop then
		if not savedEditBoxPoints[eb] and eb.GetNumPoints and eb.GetPoint then
			local pts = {}
			for p = 1, eb:GetNumPoints() do
				local pt, rel, relPt, x, y = eb:GetPoint(p)
				if pt then pts[#pts + 1] = { pt, rel, relPt, x, y } end
			end
			savedEditBoxPoints[eb] = pts
		end
		if eb.ClearAllPoints and eb.SetPoint then
			eb:ClearAllPoints()
			eb:SetPoint("TOPLEFT", backdrop, "BOTTOMLEFT", 0, -3)
			eb:SetPoint("TOPRIGHT", backdrop, "BOTTOMRIGHT", 0, -3)
			if eb.SetHeight then eb:SetHeight(26) end
		end
	elseif not enable and savedEditBoxPoints[eb] then
		local pts = savedEditBoxPoints[eb]
		if eb.ClearAllPoints and eb.SetPoint and #pts > 0 then
			eb:ClearAllPoints()
			for i = 1, #pts do
				local rec = pts[i]
				eb:SetPoint(rec[1], rec[2], rec[3], rec[4], rec[5])
			end
		end
		savedEditBoxPoints[eb] = nil
	end
end

local function styleChatWindow(index, enable)
	local name = "ChatFrame" .. index
	local cf = rawget(_G, name)
	if not cf then return end

	if enable then
		if cf.SetFading then cf:SetFading(false) end
		if cf.SetClampRectInsets then cf:SetClampRectInsets(0, 0, 0, 0) end
		if cf.SetFont then
			local path, _, flags = cf:GetFont()
			if path then cf:SetFont(path, tonumber(get("fontSize")) or 13, flags or "") end
		end
		if cf.EnableMouseWheel then cf:EnableMouseWheel(true) end
		if not hookedWheels[cf] and cf.HookScript then
			hookedWheels[cf] = true
			cf:HookScript("OnMouseWheel", onMouseWheel)
		end
		if not hookedLinks[cf] and cf.HookScript then
			hookedLinks[cf] = true
			cf:HookScript("OnHyperlinkEnter", onHyperlinkEnter)
			cf:HookScript("OnHyperlinkLeave", onHyperlinkLeave)
		end
		if not wrappedAddMessage[cf] and type(cf.AddMessage) == "function" then
			local origAdd = cf.AddMessage
			wrappedAddMessage[cf] = origAdd
			cf.AddMessage = function(self, text, ...)
				if get("enabled") then
					local ok, res = true, origAdd(self, CH.TransformMessage(text), ...)
					updateScrollIndicator(self)
					return res
				end
				return origAdd(self, text, ...)
			end
		end
		styledFrames[cf] = true
	end

	local bf = rawget(_G, name .. "ButtonFrame")
	hideChromeObj(bf, enable)
	for _, childKey in ipairs({ "ScrollBar", "ScrollToBottomButton", "ResizeButton" }) do
		hideChromeObj(rawget(cf, childKey), enable)
	end

	paintTab(index, enable)

	local eb = rawget(_G, name .. "EditBox")
	if eb then
		for _, suffix in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
			local tex = rawget(_G, name .. "EditBox" .. suffix) or rawget(eb, suffix)
			if type(tex) == "table" and tex.SetAlpha then tex:SetAlpha(enable and 0 or 1) end
		end
		local skin = skinnedEditBoxes[eb]
		if enable then
			if not skin then
				skin = CreateFrame("Frame", nil, eb)
				skin:SetAllPoints(eb)
				if skin.SetFrameLevel and eb.GetFrameLevel then
					skin:SetFrameLevel(math.max(0, eb:GetFrameLevel() - 1))
				end
				skin.psFocused = true
				if Theme and Theme.Skin then
					Theme.Skin(skin, "editbox")
				else
					local bg = skin:CreateTexture(nil, "BACKGROUND", nil, 0)
					bg:SetTexture(media("white"))
					bg:SetAllPoints(skin)
					skin.Bg = bg
				end
				skinnedEditBoxes[eb] = skin
				if eb.HookScript then
					eb:HookScript("OnEditFocusGained", function(self)
						if get("enabled") then
							anchorEditBox(self, true)
							skin:Show()
						end
					end)
					eb:HookScript("OnEditFocusLost", function()
						skin:Hide()
					end)
				end
			end
			anchorEditBox(eb, true)
			if Theme and Theme.Font then Theme.Font(eb, "body") end
			if eb.SetTextInsets then eb:SetTextInsets(8, 8, 0, 0) end
			local ebHdr = rawget(_G, name .. "EditBoxHeader") or rawget(eb, "header")
			if ebHdr and Theme and Theme.Font then Theme.Font(ebHdr, "label") end
			skin.psFocused = true
			local skinBg = rawget(skin, "Bg")
			if Theme and Theme.Repaint then
				Theme.Repaint(skin)
			elseif type(skinBg) == "table" then
				skinBg:SetVertexColor(0.04, 0.04, 0.06, tonumber(get("bgAlpha")) or 0.88)
				if Theme and Theme.Border then
					local ar, ag, ab = accentRGB()
					Theme.Border(skin, ar, ag, ab, 0.85, nil, 1)
				end
			end
			skin:SetShown(eb.HasFocus and eb:HasFocus() or false)
		else
			anchorEditBox(eb, false)
			if skin then skin:Hide() end
		end
	end
end

local function installTabHooks()
	if hookedTabFuncs or not hooksecurefunc then return end
	hookedTabFuncs = true
	for _, fnName in ipairs({ "FCF_Tab_OnClick", "FCFTab_UpdateAlpha", "FCFTab_UpdateColors", "FCFDock_UpdateTabs" }) do
		if rawget(_G, fnName) then
			hooksecurefunc(fnName, function()
				if get("enabled") then
					styleAllTabs(true)
					if fnName == "FCF_Tab_OnClick" or fnName == "FCFDock_UpdateTabs" then
						updateScrollIndicator()
					end
				end
			end)
		end
	end
	-- A whisper window opened now (ChatFrame11 on) gets the same edit box and tab as the others.
	if rawget(_G, "FCF_OpenTemporaryWindow") then
		hooksecurefunc("FCF_OpenTemporaryWindow", function()
			if not get("enabled") then return end
			for _, i in ipairs(chatIndices()) do styleChatWindow(i, true) end
		end)
	end
	if rawget(_G, "FCF_UpdateButtonSide") then
		hooksecurefunc("FCF_UpdateButtonSide", function()
			if get("enabled") then
				dockUtilityButtons(true)
				anchorDockManager(true)
			end
		end)
	end
end

local function refreshChatUI()
	installTabHooks()
	local enable = get("enabled") and true or false
	local cf1 = rawget(_G, "ChatFrame1")
	if enable and cf1 then
		local bd = ensureBackdrop(cf1)
		bd:ClearAllPoints()
		bd:SetPoint("TOPLEFT", cf1, "TOPLEFT", -10, 32)
		bd:SetPoint("BOTTOMRIGHT", cf1, "BOTTOMRIGHT", 14, -10)
		local alpha = tonumber(get("bgAlpha")) or 0.88
		local look = chatLook()
		bd.psBgAlpha = look.groundMax and math.min(alpha, look.groundMax) or alpha
		bd.psEdgeNow = true
		local ar, ag, ab = accentRGB()
		local bdBg = rawget(bd, "Bg")
		if Theme and Theme.Repaint then
			Theme.Repaint(bd)
		elseif type(bdBg) == "table" then
			bdBg:SetVertexColor(0.03, 0.04, 0.06, bd.psBgAlpha)
			if Theme and Theme.Border then Theme.Border(bd, ar, ag, ab, 0.82, nil, 1) end
		end
		if textWell then textWell:SetShown(isLightGround()) end
		if headerBg then
			if isLightGround() then
				headerBg:SetVertexColor(0.12, 0.10, 0.08, 0.12)
			else
				local pr, pg, pb = themeColor("panel", 0.04, 0.06, 0.10, 1)
				headerBg:SetVertexColor(pr, pg, pb, look.headerAlpha or 0.48)
			end
		end
		local dr, dg, db, da = themeColor("divider", ar, ag, ab, 0.45)
		headerRule:SetVertexColor(dr, dg, db, look.ruleAlpha or da or 0.45)
		local icR, icG, icB = themeColor("icon", 0.82, 0.80, 0.75, 0.78)
		for _, btn in ipairs(headerButtons) do
			if btn.Icon then btn.Icon:SetVertexColor(icR, icG, icB, 0.78) end
		end
		if resizeHandle and resizeHandle.Icon then
			resizeHandle.Icon:SetVertexColor(icR, icG, icB, 0.72)
		end
		bd:Show()
		if headerTools then headerTools:Show() end
		if resizeHandle then resizeHandle:Show() end
		dockUtilityButtons(true)
		anchorDockManager(true)
		skinCombatLogBar(true)
		updateScrollIndicator()
	else
		if backdrop then backdrop:Hide() end
		if headerTools then headerTools:Hide() end
		if resizeHandle then resizeHandle:Hide() end
		if scrollTrack then scrollTrack:Hide() end
		if scrollThumb then scrollThumb:Hide() end
	end

	if copyFrame then
		if Theme and Theme.Repaint then Theme.Repaint(copyFrame) end
		paintCopyDialogColors(copyFrame)
	end

	for _, i in ipairs(chatIndices()) do styleChatWindow(i, enable) end

	if not enable then
		dockUtilityButtons(false)
		anchorDockManager(false)
		skinCombatLogBar(false)
	end
end

local CHAT_EVENTS = {
	"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
	"CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
	"CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
	"CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
	"CHAT_MSG_CHANNEL",
}

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
for _, ev in ipairs(CHAT_EVENTS) do
	pcall(events.RegisterEvent, events, ev)
end
events:SetScript("OnEvent", function(_, event, _, author, ...)
	if event == "PLAYER_ENTERING_WORLD" then
		refreshChatUI()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingUtilitySync then
			local en = get("enabled") and true or false
			dockUtilityButtons(en)
			anchorDockManager(en)
			skinCombatLogBar(en)
		end
	else
		local guid = select(10, ...)
		cacheAuthorClass(author, guid)
	end
end)

if Theme and Theme.OnChanged then Theme.OnChanged(refreshChatUI) end
if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "chat" or path:match("^chat%.")) then
			refreshChatUI()
		end
	end)
end

CH._backdrop = function() return backdrop end
CH._resizeHandle = function() return resizeHandle end
CH._utilityDock = function() return utilityDock end
CH._utilitySkinState = utilitySkinState
CH._combatLogState = combatLogState
CH._scrollIndicator = function() return scrollTrack, scrollThumb end
CH._editSkins = skinnedEditBoxes
CH._refresh = refreshChatUI
