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

local backdrop, textWell, headerTools, headerRule, resizeHandle, copyFrame, copyBox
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
local authorClass = {}
local hookedTabFuncs = false

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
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
	hint:SetText(L["Press Ctrl+C to copy the recent chat lines."])
	f.Hint = hint

	local close = CreateFrame("Button", nil, f)
	close:SetSize(22, 22)
	close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
	local ct = close:CreateTexture(nil, "ARTWORK")
	ct:SetTexture(media("close"))
	ct:SetAllPoints(close)
	close.Icon = ct
	close:SetScript("OnClick", function() f:Hide() end)
	f.Close = close

	local box = CreateFrame("EditBox", nil, f)
	box:SetMultiLine(true)
	box:SetAutoFocus(true)
	box:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -38)
	box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 34)
	if Theme and Theme.Font then Theme.Font(box, "body") end
	box:SetScript("OnEscapePressed", function() f:Hide() end)
	f.Box = box
	copyBox = box
	copyFrame = f
	paintCopyDialogColors(f)
	f:Hide()
	return f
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
				lines[#lines + 1] = text
			end
		end
	end
	dlg.psEdgeNow = true
	if Theme and Theme.Repaint then
		Theme.Repaint(dlg)
	elseif Theme and Theme.Border then
		local ar, ag, ab = accentRGB()
		Theme.Border(dlg, ar, ag, ab, 0.85, nil, 1)
	end
	paintCopyDialogColors(dlg)
	copyBox:SetText(table.concat(lines, "\n"))
	if copyBox.HighlightText then copyBox:HighlightText() end
	dlg:Show()
end

local function makeHeaderBtn(parent, iconName, tipText, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(18, 18)
	local tex = b:CreateTexture(nil, "ARTWORK")
	tex:SetTexture(media(iconName))
	tex:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
	tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
	b.Icon = tex
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		local ar, ag, ab = accentRGB()
		local ir, ig, ib = themeColor("iconHover", ar, ag, ab, 1)
		self.Icon:SetVertexColor(ir, ig, ib, 1)
		if GameTooltip and GameTooltip.SetOwner then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tipText)
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function(self)
		local r, g, bCol = themeColor("icon", 0.82, 0.80, 0.75, 0.62)
		self.Icon:SetVertexColor(r, g, bCol, 0.62)
		if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
	end)
	local r, g, bCol = themeColor("icon", 0.82, 0.80, 0.75, 0.62)
	tex:SetVertexColor(r, g, bCol, 0.62)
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
	well:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -25)
	well:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
	well:SetVertexColor(0.08, 0.07, 0.06, 0.78)
	well:Hide()
	f.TextWell = well
	textWell = well

	local rule = f:CreateTexture(nil, "OVERLAY", nil, 1)
	rule:SetTexture(media("white"))
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -24)
	rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -24)
	headerRule = rule

	local tools = CreateFrame("Frame", nil, UIParent)
	if tools.SetFrameStrata then tools:SetFrameStrata("LOW") end
	tools:SetSize(70, 22)
	tools:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -1)

	local bSettings = makeHeaderBtn(tools, "gear", L["Chat"], function()
		if ns.UI and ns.UI.ShowOptions then ns.UI.ShowOptions("chat") end
	end)
	bSettings:SetPoint("RIGHT", tools, "RIGHT", -2, 0)

	local bBottom = makeHeaderBtn(tools, "chevron-down", L["Scroll to bottom"], function()
		local sel = rawget(_G, "SELECTED_CHAT_FRAME") or rawget(_G, "ChatFrame1")
		if sel and sel.ScrollToBottom then sel:ScrollToBottom() end
	end)
	bBottom:SetPoint("RIGHT", bSettings, "LEFT", -4, 0)

	local bCopy = makeHeaderBtn(tools, "guides", L["Copy chat"], function()
		CH.OpenCopy()
	end)
	bCopy:SetPoint("RIGHT", bBottom, "LEFT", -4, 0)

	headerTools = tools

	local grip = CreateFrame("Button", nil, UIParent)
	if grip.SetFrameStrata then grip:SetFrameStrata("LOW") end
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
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
	local skinId = Theme and Theme.SkinId and Theme.SkinId() or "polestar"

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
			if skinId == "classicwow" then
				ind.cap:SetVertexColor(0.36, 0.25, 0.10, 0.28)
				ind.cap:Show()
				ind.line:SetHeight(1)
				ind.line:SetVertexColor(ar, ag, ab, 0.85)
				ind.line:Show()
			else
				ind.cap:Hide()
				ind.line:SetHeight(2)
				ind.line:SetVertexColor(ar, ag, ab, 0.90)
				ind.line:Show()
			end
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

local function styleAllTabs(enable)
	local count = rawget(_G, "NUM_CHAT_WINDOWS") or 10
	for i = 1, count do paintTab(i, enable) end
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
					return origAdd(self, CH.TransformMessage(text), ...)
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
				if get("enabled") then styleAllTabs(true) end
			end)
		end
	end
end

local function refreshChatUI()
	installTabHooks()
	local enable = get("enabled") and true or false
	local cf1 = rawget(_G, "ChatFrame1")
	if enable and cf1 then
		local bd = ensureBackdrop(cf1)
		bd:ClearAllPoints()
		bd:SetPoint("TOPLEFT", cf1, "TOPLEFT", -8, 30)
		bd:SetPoint("BOTTOMRIGHT", cf1, "BOTTOMRIGHT", 8, -8)
		local alpha = tonumber(get("bgAlpha")) or 0.88
		local isClassic = Theme and Theme.SkinId and Theme.SkinId() == "classicwow"
		bd.psBgAlpha = isClassic and math.min(alpha, 0.72) or alpha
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
		local dr, dg, db, da = themeColor("divider", ar, ag, ab, 0.45)
		headerRule:SetVertexColor(dr, dg, db, isClassic and 0.55 or (da or 0.45))
		local icR, icG, icB = themeColor("icon", 0.82, 0.80, 0.75, 0.62)
		for _, btn in ipairs(headerButtons) do
			if btn.Icon then btn.Icon:SetVertexColor(icR, icG, icB, 0.62) end
		end
		if resizeHandle and resizeHandle.Icon then
			resizeHandle.Icon:SetVertexColor(icR, icG, icB, 0.72)
		end
		bd:Show()
		if headerTools then headerTools:Show() end
		if resizeHandle then resizeHandle:Show() end
	else
		if backdrop then backdrop:Hide() end
		if headerTools then headerTools:Hide() end
		if resizeHandle then resizeHandle:Hide() end
	end

	if copyFrame then
		if Theme and Theme.Repaint then Theme.Repaint(copyFrame) end
		paintCopyDialogColors(copyFrame)
	end

	for _, globalName in ipairs({ "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton" }) do
		hideChromeObj(rawget(_G, globalName), enable)
	end

	local count = rawget(_G, "NUM_CHAT_WINDOWS") or 10
	for i = 1, count do styleChatWindow(i, enable) end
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
for _, ev in ipairs(CHAT_EVENTS) do
	pcall(events.RegisterEvent, events, ev)
end
events:SetScript("OnEvent", function(_, event, _, author, ...)
	if event == "PLAYER_ENTERING_WORLD" then
		refreshChatUI()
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
CH._editSkins = skinnedEditBoxes
CH._refresh = refreshChatUI
