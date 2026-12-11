-- AzerothRoute Pretty Tooltips — panel chrome, pixel-snapping, font/texture pools, and backdrop modes.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
if not ns.Locale.supported then return end

local util = ns.util
local colors = ns.Palette.roles
local isSecret = util.isSecret
local uncolored = util.uncolored
local ITEM = (Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item) or 0
local ART = "Interface\\AddOns\\AzerothRoute\\Media\\Tooltips\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function fontOf(object)
	local path = object and object.GetFont and object:GetFont()
	return (type(path) == "string" and path ~= "" and path) or (type(STANDARD_TEXT_FONT) == "string" and STANDARD_TEXT_FONT) or "Fonts\\FRIZQT__.TTF"
end
local function bodyFont(tooltipType) return ns.fontPath(ns.option("bodyFont", tooltipType)) or fontOf(GameTooltipText) end

local function setFont(object, path, size, flags)
	flags = flags or ""
	if object.prettyTooltipFont == path and object.prettyTooltipSize == size
		and object.prettyTooltipFlags == flags then return end
	local ok, loaded = pcall(object.SetFont, object, path, size, flags)
	if not (ok and loaded) and object.SetFont then
		pcall(object.SetFont, object, (type(STANDARD_TEXT_FONT) == "string" and STANDARD_TEXT_FONT) or "Fonts\\FRIZQT__.TTF", size, flags)
	end
	object.prettyTooltipFont, object.prettyTooltipSize, object.prettyTooltipFlags = path, size, flags
end

local ELLESMERE_BOLD = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway Bold.ttf"
local MAX_WIDTH = 408
local PROSE_WIDTH = 270
local COLUMN_GAP = 12
local ICON_SIZE = 43

local function pad(panel) return ns.option("padding", panel and panel.tooltipType) end
local function titleTop(panel) return pad(panel) + 2 end
local function minWidth(panel) return ns.option("minWidth", panel and panel.tooltipType) end
local function rowGap(gap, panel) return math.floor(gap * ns.spacing("rowSpacing", panel and panel.tooltipType) + .5) end
local function sectionSpace(space, panel) return math.floor(space * ns.spacing("sectionSpacing", panel and panel.tooltipType) + .5) end

local function pixelFactor()
	if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
		local v = util.call(PixelUtil.GetPixelToUIUnitFactor)
		if type(v) == "number" and v > 0 then return v end
	end
	if not GetPhysicalScreenSize then return end
	local _, height = GetPhysicalScreenSize()
	if not isSecret(height) and type(height) == "number" and height > 0 then return 768 / height end
end

local function scaleOf(region)
	local scale = region and region.GetEffectiveScale and region:GetEffectiveScale()
	if not isSecret(scale) and type(scale) == "number" and scale > 0 then return scale end
end

local function pixel(region)
	local factor, scale = pixelFactor(), scaleOf(region)
	if not (factor and scale) then return 1 end
	return factor / scale
end

local function snap(region, value)
	local scale = scaleOf(region)
	if scale and PixelUtil and PixelUtil.GetNearestPixelSize then
		local snapped = util.call(PixelUtil.GetNearestPixelSize, value, scale)
		if type(snapped) == "number" then return snapped end
	end
	local px = pixel(region)
	return math.floor(value / px + .5) * px
end

local function rgba(r, g, b, a)
	return CreateColor and CreateColor(r, g, b, a)
end

local BADGE_GAP = 5
local BADGE_HEIGHT = 16
local EXTRA_COLOR = colors.extras
local GOLD_RULE = { .78, .59, .32 }
local FLAVOR_GOLD = colors.flavor
local HEADER_ALPHA_TEXTURED, HEADER_ALPHA_PLAIN = .72, .96
local HALO_SPREAD = 16
local HALO_MARGIN = 24
local BAND_MARGIN = 16
local DIALOGUE_BACKDROP = "Interface\\AddOns\\DialogueUI\\Art\\Theme_Dark\\TooltipBackground-Temp.png"
local QUEST_PARCHMENT = "Interface\\AddOns\\DialogueUI\\Art\\Theme_Brown\\GenericFrame-Tiled-Large.png"
local panels = setmetatable({}, { __mode = "k" })

local probe, tally = ns.Profiler.probe, ns.Profiler.tally

local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
local function formatMoney(copper)
	local format = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString or GetCoinTextureString
	if format then
		local ok, text = pcall(format, copper)
		if ok and not isSecret(text) and type(text) == "string" then return text end
	end
	local parts = {}
	local gold, silver = math.floor(copper / 10000), math.floor(copper / 100) % 100
	if gold > 0 then parts[#parts + 1] = gold .. COIN:format("Gold") end
	if silver > 0 then parts[#parts + 1] = silver .. COIN:format("Silver") end
	if copper % 100 > 0 or #parts == 0 then
		parts[#parts + 1] = copper % 100 .. COIN:format("Copper")
	end
	return table.concat(parts, " ")
end

local ENCHANT_VALUE, ENCHANT_LABEL = "4CE64C", "A6EBA6"
local function enchantRows(text)
	local list = text
	for _, renamed in ipairs(ns.Locale.enchantStats) do
		local name = ns.Stats and ns.Stats.name(renamed[2])
		if name then list = list:gsub((renamed[1]:gsub("%p", "%%%0")), (name:gsub("%%", "%%%%"))) end
	end
	for _, separator in ipairs(ns.Locale.listSeparators) do
		local following = type(separator) == "table" and separator[2] or ""
		separator = type(separator) == "table" and separator[1] or separator
		list = list:gsub(((separator .. following):gsub("%p", "%%%0")), "\031" .. following)
	end
	local statFmt = type(_G.TOOLTIP_ITEM_STAT_FORMAT) == "string" and _G.TOOLTIP_ITEM_STAT_FORMAT or "%c%s %s"
	local rows = {}
	for piece in (list .. "\031"):gmatch("(.-)\031") do
		local name, amount = piece:match("^(.-) %+(%d+%%?)$")
		if not name then amount, name = piece:match("^%+(%d+%%?) (.+)$") end
		if not name and ns.Locale.formats.enchantBonus then
			name, amount = util.unformat(piece, ns.Locale.formats.enchantBonus)
			name = name and util.trim(name)
		end
		if not name or name == "" or not (amount and amount:match("^%d+%%?$")) then
			return { "|cff" .. ENCHANT_VALUE .. text .. "|r" }
		end
		rows[#rows + 1] = util.fill(statFmt, "|cff" .. ENCHANT_VALUE .. "+", amount .. "|r",
			"|cff" .. ENCHANT_LABEL .. name .. "|r")
	end
	return rows
end

local function isComparison(tooltip)
	local name = tooltip and tooltip.GetName and tooltip:GetName()
	return type(name) == "string" and name:find("ShoppingTooltip%d$") ~= nil
end

local function hasDialogueBackdrop()
	return ns.Game and ns.Game.addonInstalled("DialogueUI")
end

local hasEllesmere
local function ellesmereInstalled()
	if hasEllesmere == nil then hasEllesmere = ns.Game and ns.Game.addonInstalled("EllesmereUI") or false end
	return hasEllesmere
end

local function titleFont(tooltipType)
	local chosen = ns.fontPath(ns.option("titleFont", tooltipType))
	if chosen then return chosen end
	local locale = GetLocale and GetLocale() or "enUS"
	if locale == "koKR" or locale == "zhCN" or locale == "zhTW" then return fontOf(GameTooltipHeaderText) end
	return ellesmereInstalled() and ELLESMERE_BOLD or fontOf(GameTooltipHeaderText)
end

local function backdropStyle(tooltipType)
	local chosen = ns.option("backdropStyle", tooltipType)
	if chosen == "azeroth" then
		return (_ar and _ar.Theme and _ar.Theme.Color) and "azeroth" or "flat"
	end
	if chosen == "automatic" then chosen = nil end
	if (chosen == "dialogue" or (chosen == nil and ns.option("dialogueBackdrop"))) and hasDialogueBackdrop() then
		return "dialogue"
	end
	if chosen == "flat" or chosen == "native" then return chosen end
	return ellesmereInstalled() and "flat" or "native"
end

local function styleOf(key, tooltipType)
	local element = ns.ELEMENT_BY_KEY[key]
	tooltipType = tooltipType or (element.tooltipType or "item")
	local style = ns.style(key, tooltipType)
	style.customFont = style.font ~= nil
	style.font = style.font or (style.title and titleFont(tooltipType) or bodyFont(tooltipType))
	return style
end

local ESCAPE_ENDS = { T = "|t", A = "|a", H = "|h", K = "|k", ["4"] = ";" }

local function capitalize(text)
	local out, pos = {}, 1
	while true do
		local bar = text:find("|", pos, true)
		if not bar then break end
		out[#out + 1] = util.upper(text:sub(pos, bar - 1))
		local code, stop = text:sub(bar + 1, bar + 1), bar + 1
		if code == "c" then
			stop = bar + 9
		elseif ESCAPE_ENDS[code] then
			local _, found = text:find(ESCAPE_ENDS[code], bar + 2, true)
			stop = found or #text
		end
		out[#out + 1] = text:sub(bar, stop)
		pos = stop + 1
	end
	out[#out + 1] = util.upper(text:sub(pos))
	return table.concat(out)
end

local function asStyle(style, panel)
	if type(style) == "table" then return style end
	return { size = style, font = bodyFont(panel and panel.tooltipType), flags = "" }
end

local function roundLayout(region)
	if region and region.SetRoundLayoutToNearestPixel then
		region:SetRoundLayoutToNearestPixel(true)
	end
	return region
end

local function makeTexture(parent, layer, path)
	local tex = roundLayout(parent:CreateTexture(nil, layer))
	tex:SetTexture(path or WHITE)
	return tex
end

local function createPanel(parent)
	local panel = roundLayout(CreateFrame("Frame", nil, parent))
	panel:SetFrameStrata("TOOLTIP")
	panel.width = MAX_WIDTH
	panel:SetWidth(MAX_WIDTH)
	panel.measure = roundLayout(panel:CreateFontString(nil, "OVERLAY"))
	panel.measure:SetPoint("TOPLEFT", panel, "TOPLEFT")
	panel.measure:SetAlpha(0)
	if panel.SetClampedToScreen then panel:SetClampedToScreen(true) end
	panel:Hide()
	panel.pool, panel.used = {}, 0
	panel.texturePool, panel.texturesUsed = {}, 0
	if panel.SetIgnoreParentAlpha then panel:SetIgnoreParentAlpha(true) end
	panel.halo = roundLayout(panel:CreateTexture(nil, "BACKGROUND", nil, -8))
	panel.halo:SetPoint("TOPLEFT", panel, "TOPLEFT", -HALO_SPREAD, HALO_SPREAD)
	panel.halo:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", HALO_SPREAD, -HALO_SPREAD)
	panel.halo:SetTexture(ART .. "glow")
	if panel.halo.SetTextureSliceMargins then
		panel.halo:SetTextureSliceMargins(HALO_MARGIN, HALO_MARGIN, HALO_MARGIN, HALO_MARGIN)
	end
	if panel.halo.SetBlendMode then panel.halo:SetBlendMode("ADD") end
	panel.background = roundLayout(panel:CreateTexture(nil, "BACKGROUND", nil, -7))
	panel.background:SetAllPoints()
	if panel.background.SetTextureSliceMargins then
		panel.glow = roundLayout(panel:CreateTexture(nil, "BACKGROUND", nil, -6))
		panel.glow:SetAllPoints()
		panel.glow:SetTexture(DIALOGUE_BACKDROP)
		panel.glow:SetTextureSliceMargins(32, 32, 32, 32)
		if panel.glow.SetTextureSliceMode then panel.glow:SetTextureSliceMode(1) end
		if panel.glow.SetBlendMode then panel.glow:SetBlendMode("ADD") end
	end
	local function shade(orientation, from, to, a1, a2)
		local tex = roundLayout(panel:CreateTexture(nil, "BORDER", nil, 2))
		if tex.SetColorTexture then tex:SetColorTexture(1, 1, 1, 1) else tex:SetTexture(WHITE) end
		tex:SetPoint(from, panel, from)
		tex:SetPoint(to, panel, to)
		if tex.SetGradient then tex:SetGradient(orientation, rgba(0, 0, 0, a1), rgba(0, 0, 0, a2)) end
		return tex
	end
	panel.shades = {
		shade("VERTICAL", "TOPLEFT", "TOPRIGHT", 0, .30),
		shade("VERTICAL", "BOTTOMLEFT", "BOTTOMRIGHT", .45, 0),
		shade("HORIZONTAL", "TOPLEFT", "BOTTOMLEFT", .35, 0),
		shade("HORIZONTAL", "TOPRIGHT", "BOTTOMRIGHT", 0, .35),
	}
	panel.shades[1]:SetHeight(10)
	panel.shades[2]:SetHeight(10)
	panel.shades[3]:SetWidth(8)
	panel.shades[4]:SetWidth(8)
	panel.header = makeTexture(panel, "BORDER")
	panel.icon = makeTexture(panel, "OVERLAY")
	panel.icon:SetSize(ICON_SIZE, ICON_SIZE)
	panel.iconBorder = makeTexture(panel, "OVERLAY")
	panel.iconBorder:SetSize(45, 45)
	panel.iconBorder:SetPoint("CENTER", panel.icon, "CENTER")
	panel.iconBorder:SetVertexColor(.55, .45, .37, .9)
	if panel.iconBorder.SetDrawLayer then panel.iconBorder:SetDrawLayer("OVERLAY", 1) end
	if panel.icon.SetDrawLayer then panel.icon:SetDrawLayer("OVERLAY", 2) end
	panel.badge = makeTexture(panel, "OVERLAY")
	if panel.badge.SetDrawLayer then panel.badge:SetDrawLayer("OVERLAY", 1) end
	panel.badge:SetPoint("TOP", panel.icon, "BOTTOM", 0, -BADGE_GAP)
	panel.badgeFill = makeTexture(panel, "OVERLAY")
	if panel.badgeFill.SetDrawLayer then panel.badgeFill:SetDrawLayer("OVERLAY", 2) end
	panel.badgeFill:SetPoint("TOPLEFT", panel.badge, "TOPLEFT", 1, -1)
	panel.badgeFill:SetPoint("BOTTOMRIGHT", panel.badge, "BOTTOMRIGHT", -1, 1)
	panel.badgeText = roundLayout(panel:CreateFontString(nil, "OVERLAY"))
	if panel.badgeText.SetDrawLayer then panel.badgeText:SetDrawLayer("OVERLAY", 3) end
	panel.badgeText:SetPoint("CENTER", panel.badge, "CENTER", 0, 0)
	panel.edges = {}
	for i = 1, 4 do panel.edges[i] = makeTexture(panel, "OVERLAY") end
	panel.edges[1]:SetPoint("TOPLEFT", panel, "TOPLEFT")
	panel.edges[1]:SetPoint("TOPRIGHT", panel, "TOPRIGHT")
	panel.edges[1]:SetHeight(2)
	panel.edges[2]:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT")
	panel.edges[2]:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT")
	panel.edges[2]:SetHeight(1)
	panel.edges[3]:SetPoint("TOPLEFT", panel, "TOPLEFT")
	panel.edges[3]:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT")
	panel.edges[3]:SetWidth(1)
	panel.edges[4]:SetPoint("TOPRIGHT", panel, "TOPRIGHT")
	panel.edges[4]:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT")
	panel.edges[4]:SetWidth(1)
	return panel
end

local function getPanel(tooltip)
	local panel = panels[tooltip]
	if panel then return panel end
	local host = CreateFrame("Frame", nil, UIParent)
	panel = createPanel(host)
	panel.host = host
	panels[tooltip] = panel
	return panel
end

local NATIVE_PIECES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
	"TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }
local NATIVE_INSET = 4

local function nativeBorder(panel)
	if panel.nativeBorder ~= nil then return panel.nativeBorder or nil end
	panel.nativeBorder = false
	if not (NineSliceUtil and type(NineSliceUtil.ApplyLayoutByName) == "function") then return end
	local slice = GameTooltip and GameTooltip.NineSlice
	local layout = slice and type(slice.layoutType) == "string" and slice.layoutType or "TooltipDefaultLayout"
	local frame = roundLayout(CreateFrame("Frame", nil, panel))
	frame:SetAllPoints()
	if not pcall(NineSliceUtil.ApplyLayoutByName, frame, layout) then
		frame:Hide()
		return
	end
	for _, region in ipairs({ frame:GetRegions() }) do roundLayout(region) end
	if frame.Center then frame.Center:Hide() end
	panel.nativeBorder = frame
	return frame
end

local function colorNativeBorder(border, tint, gradient)
	if gradient then
		local left, right = gradient[1], gradient[2]
		for _, name in ipairs({ "TopLeftCorner", "BottomLeftCorner", "LeftEdge" }) do
			if border[name] and border[name].SetVertexColor then border[name]:SetVertexColor(left[1], left[2], left[3], 1) end
		end
		for _, name in ipairs({ "TopRightCorner", "BottomRightCorner", "RightEdge" }) do
			if border[name] and border[name].SetVertexColor then border[name]:SetVertexColor(right[1], right[2], right[3], 1) end
		end
		for _, name in ipairs({ "TopEdge", "BottomEdge" }) do
			if border[name] and border[name].SetGradient then
				border[name]:SetGradient("HORIZONTAL", rgba(left[1], left[2], left[3], 1), rgba(right[1], right[2], right[3], 1))
			end
		end
		return
	end
	local r, g, b, a
	if tint then
		r, g, b, a = tint[1], tint[2], tint[3], 1
	else
		local slice = GameTooltip and GameTooltip.NineSlice
		if slice and slice.GetBorderColor then r, g, b, a = util.call(slice.GetBorderColor, slice) end
	end
	if type(r) ~= "number" then r, g, b, a = 1, 1, 1, 1 end
	for _, name in ipairs(NATIVE_PIECES) do
		local piece = border[name]
		if piece and piece.SetVertexColor then piece:SetVertexColor(r, g, b, a or 1) end
	end
end

local function applyBackdrop(panel, chrome)
	local parchment = chrome.quest and ns.option("questParchment") and hasDialogueBackdrop()
		and panel.background.SetTextureSliceMargins ~= nil
	local style = parchment and "parchment" or backdropStyle(chrome.tooltipType)
	local textured = style == "dialogue" and panel.glow ~= nil
	local border = style == "native" and nativeBorder(panel) or nil
	local mode = parchment and "parchment" or textured and "dialogue" or border and "native" or (style == "azeroth" and "azeroth" or "flat")
	if panel.backdropMode == mode then return end
	panel.backdropMode = mode
	panel.textured = textured
	panel.parchment = parchment and true or false
	panel.halo:SetShown(not parchment)
	if panel.nativeBorder then panel.nativeBorder:SetShown(mode == "native") end
	panel.background:ClearAllPoints()
	if border and border.Center then
		panel.background:SetAllPoints(border.Center)
	else
		panel.background:SetAllPoints()
	end
	if textured or parchment then
		panel.background:SetTexture(parchment and QUEST_PARCHMENT or DIALOGUE_BACKDROP)
		panel.background:SetTextureSliceMargins(32, 32, 32, 32)
		if panel.background.SetTextureSliceMode then panel.background:SetTextureSliceMode(1) end
		if parchment and panel.glow then panel.glow:Hide() end
	else
		if panel.background.SetTextureSliceMargins then
			panel.background:SetTextureSliceMargins(0, 0, 0, 0)
			if panel.background.SetTextureSliceMode then panel.background:SetTextureSliceMode(0) end
		end
		if panel.background.SetColorTexture then
			panel.background:SetColorTexture(1, 1, 1, 1)
		else
			panel.background:SetTexture(WHITE)
		end
		if panel.glow then panel.glow:Hide() end
	end
	local band = panel.header
	band:SetShown(not parchment)
	if textured then
		band:SetTexture(ART .. "band")
		if band.SetTextureSliceMargins then band:SetTextureSliceMargins(BAND_MARGIN, BAND_MARGIN, BAND_MARGIN, BAND_MARGIN) end
	else
		if band.SetTextureSliceMargins then band:SetTextureSliceMargins(0, 0, 0, 0) end
		band:SetTexture(WHITE)
	end
	local showFlatEdges = (mode == "flat" or mode == "azeroth")
	for _, region in ipairs(panel.shades) do region:SetShown(showFlatEdges) end
	for _, region in ipairs(panel.edges) do region:SetShown(showFlatEdges) end
	panel.inset = (textured or parchment) and 6 or border and NATIVE_INSET or 1
	local inset = panel.inset
	panel.header:ClearAllPoints()
	panel.header:SetPoint("TOPLEFT", panel, "TOPLEFT", inset, -inset)
	panel.header:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -inset, -inset)
end

local function clearPool(panel)
	for _, font in ipairs(panel.pool) do font:Hide() end
	for _, tex in ipairs(panel.texturePool) do tex:Hide() end
	for _, font in ipairs(panel.hiddenPool or {}) do font:Hide() end
	panel.used, panel.texturesUsed, panel.hiddenUsed = 0, 0, 0
	if panel.hits then panel.hits = {} end
end

local function textAt(panel, content, x, y, width, size, color, fontPath, align, flags)
	panel.used = panel.used + 1
	local font = panel.pool[panel.used]
	if not font then
		font = roundLayout(panel:CreateFontString(nil, "OVERLAY"))
		if font.SetJustifyV then font:SetJustifyV("TOP") end
		if font.SetShadowColor then font:SetShadowColor(0, 0, 0, 0) end
		if font.SetShadowOffset then font:SetShadowOffset(0, 0) end
		panel.pool[panel.used] = font
	end
	font:ClearAllPoints()
	font:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
	font:SetWidth(width)
	setFont(font, fontPath or bodyFont(panel.tooltipType), size, flags)
	align = align or "LEFT"
	if font.prettyTooltipAlign ~= align then
		if font.SetJustifyH then font:SetJustifyH(align) end
		font.prettyTooltipAlign = align
	end
	local r, g, b = color[1], color[2], color[3]
	if font.prettyTooltipR ~= r or font.prettyTooltipG ~= g or font.prettyTooltipB ~= b then
		font:SetTextColor(r, g, b)
		font.prettyTooltipR, font.prettyTooltipG, font.prettyTooltipB = r, g, b
	end
	font:SetText(content)
	font:Show()
	return math.max(size + 2, (font.GetStringHeight and font:GetStringHeight()) or 0)
end

local function inkColor(color)
	local r, g, b = color[1], color[2], color[3]
	local high, low = math.max(r, g, b), math.min(r, g, b)
	if high - low < .14 then return { .11, .085, .055 } end
	local brightness = .2126 * r + .7152 * g + .0722 * b
	local scale = math.min(1, .19 / math.max(0.001, brightness), .4 / math.max(0.001, high))
	return { r * scale, g * scale, b * scale }
end

local function inkText(content)
	return (content:gsub("|c(%x%x)(%x%x)(%x%x)(%x%x)", function(alpha, r, g, b)
		local color = inkColor({ tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 })
		return "|c" .. alpha .. util.hex(color)
	end))
end

local function styledAt(panel, content, x, y, width, style, color, align)
	if style.caps then content = capitalize(content) end
	if style.color then
		content, color = uncolored(content), style.color
	elseif panel.parchment then
		content, color = inkText(content), inkColor(color)
	end
	local height = textAt(panel, content, x, y, width, style.size, color, style.font, align, style.flags)
	if panel.hits and style.key then
		panel.hits[#panel.hits + 1] = { key = style.key, region = panel.pool[panel.used] }
	end
	return height
end

local function hiddenFont(panel, x, y, width, lines)
	panel.hiddenPool = panel.hiddenPool or {}
	panel.hiddenUsed = (panel.hiddenUsed or 0) + 1
	local font = panel.hiddenPool[panel.hiddenUsed]
	if not font then
		font = roundLayout(panel:CreateFontString(nil, "OVERLAY"))
		if font.SetJustifyV then font:SetJustifyV("TOP") end
		if font.SetJustifyH then font:SetJustifyH("LEFT") end
		if font.SetShadowColor then font:SetShadowColor(0, 0, 0, 0) end
		if font.SetShadowOffset then font:SetShadowOffset(0, 0) end
		panel.hiddenPool[panel.hiddenUsed] = font
	end
	if font.SetWordWrap then font:SetWordWrap(lines ~= 1) end
	if font.SetMaxLines then font:SetMaxLines(lines) end
	font:ClearAllPoints()
	font:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
	font:SetWidth(width)
	return font
end

local function showHidden(font, content, color)
	font:SetTextColor(color[1], color[2], color[3])
	if not pcall(font.SetText, font, content) then
		font:Hide()
		return false
	end
	font:Show()
	return true
end

local function hiddenTextAt(panel, content, x, y, width, style, color)
	style = asStyle(style, panel)
	local font = hiddenFont(panel, x, y, width, 1)
	color = style.color or (panel.parchment and inkColor(color)) or color
	setFont(font, style.font or bodyFont(panel.tooltipType), style.size, style.flags)
	if font.SetSpacing then font:SetSpacing(0) end
	return showHidden(font, content, color) and style.size + 2 or 0
end

local function hiddenBlockAt(panel, content, x, y, width, font, color)
	local block = hiddenFont(panel, x, y, width, 0)
	setFont(block, font.path, font.size, font.flags)
	if block.SetSpacing then block:SetSpacing(font.spacing or 0) end
	return showHidden(block, content, panel.parchment and inkColor(color) or color)
end

local function textWidth(font, text)
	font:SetText(text)
	return (font.GetUnboundedStringWidth and font:GetUnboundedStringWidth()) or (font.GetStringWidth and font:GetStringWidth()) or 0
end

local texturesCounted
local function measure(panel, text, size, fontPath, flags)
	local font = panel.measure
	setFont(font, fontPath or bodyFont(panel.tooltipType), size, flags)
	if texturesCounted == nil then
		texturesCounted = textWidth(font, "|TInterface\\Icons\\INV_Misc_QuestionMark:12|t") > 6
	end
	local width = textWidth(font, text)
	if texturesCounted then return width end
	local _, textures = text:gsub("|T", "")
	return width + textures * (size + 2)
end

local function measureStyled(panel, text, style)
	if style.caps then text = capitalize(text) end
	return measure(panel, text, style.size, style.font, style.flags)
end

local function rowWidth(panel, row, style)
	if row.blank then return 0 end
	style = asStyle(style, panel)
	local width = measureStyled(panel, row.left, style)
	if row.right and row.right ~= "" then
		return width + COLUMN_GAP + measureStyled(panel, row.right, style) + 2
	end
	return width
end

local function headerInsets(indent, panel)
	if ns.option("iconRight", panel and panel.tooltipType) then return 0, indent end
	return indent, 0
end

local function drawRow(panel, row, y, style, color, indent, gap, rightIndent)
	style = asStyle(style, panel)
	local left = row.left
	local right = row.right
	local leftColor = row.color or color
	indent, gap, rightIndent = indent or 0, rowGap(gap or 3, panel), rightIndent or 0
	local lineHeight = math.floor(style.size * 1.15 + .5)
	panel.rowTail = lineHeight - style.size + gap
	if row.blank then return y + lineHeight + gap end
	local w = panel.width - 2 * pad(panel) - indent - rightIndent
	if right and right ~= "" then
		local rightWidth = math.min(measureStyled(panel, right, style) + 2,
			math.max(w * .5, w - measureStyled(panel, left, style) - COLUMN_GAP))
		local leftHeight = styledAt(panel, left, pad(panel) + indent, y,
			w - rightWidth - COLUMN_GAP, style, leftColor)
		local rightHeight = styledAt(panel, right, panel.width - pad(panel) - rightIndent - rightWidth, y,
			rightWidth, style, row.rightColor or leftColor, "RIGHT")
		return y + math.max(leftHeight, rightHeight) + gap
	end
	return y + styledAt(panel, left, pad(panel) + indent, y, w, style, leftColor) + gap
end

local function acquireTexture(panel, path, sublevel)
	panel.texturesUsed = panel.texturesUsed + 1
	local tex = panel.texturePool[panel.texturesUsed]
	if not tex then
		tex = roundLayout(panel:CreateTexture(nil, "OVERLAY"))
		panel.texturePool[panel.texturesUsed] = tex
	end
	if tex.SetDrawLayer then tex:SetDrawLayer("OVERLAY", sublevel or 0) end
	tex:SetTexture(path or WHITE)
	if tex.SetTexCoord then tex:SetTexCoord(0, 1, 0, 1) end
	tex:SetVertexColor(1, 1, 1, 1)
	if tex.SetDesaturated then tex:SetDesaturated(false) end
	tex:ClearAllPoints()
	tex:Show()
	return tex
end

-- Visual durability / progress bar rendered using pooled overlay textures.
local function drawDurabilityBar(panel, x, y, width, height, ratio, r, g, b)
	local track = acquireTexture(panel, nil, 0)
	track:SetPoint("TOPLEFT", panel, "TOPLEFT", snap(panel, x), -snap(panel, y))
	track:SetSize(snap(panel, width), snap(panel, height))
	if panel.parchment then
		track:SetVertexColor(.24, .18, .12, .45)
	else
		track:SetVertexColor(.16, .14, .13, .95)
	end
	local pct = math.max(0, math.min(1, ratio or 0))
	if pct > 0 then
		local fill = acquireTexture(panel, nil, 1)
		fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
		fill:SetSize(snap(panel, math.max(1, width * pct)), snap(panel, height))
		if panel.parchment then
			local c = inkColor({ r, g, b })
			fill:SetVertexColor(c[1], c[2], c[3], 1)
		else
			fill:SetVertexColor(r, g, b, 1)
		end
	end
end

local function rule(panel, y, color, before)
	if not ns.option("separators", panel.tooltipType) then return y end
	if panel.parchment then color = inkColor(color) end
	y = y + (before or 0)
	local line = acquireTexture(panel)
	line:SetPoint("TOPLEFT", panel, "TOPLEFT", pad(panel), -snap(panel, y))
	line:SetSize(panel.width - 2 * pad(panel), pixel(panel))
	line:SetVertexColor(color[1], color[2], color[3], .45)
	return y + sectionSpace(9, panel)
end

local function divider(panel, y, color, before)
	if not ns.option("separators", panel.tooltipType) then return y end
	if panel.parchment then color = inkColor(color) end
	y = y + (before or 0)
	local px, side = pixel(panel), snap(panel, (panel.width - 2 * pad(panel) - 18) / 2)
	local left = acquireTexture(panel)
	left:SetPoint("TOPLEFT", panel, "TOPLEFT", pad(panel), -snap(panel, y + 5))
	left:SetSize(side, px)
	left:SetVertexColor(color[1] * .52, color[2] * .52, color[3] * .52, .8)
	local right = acquireTexture(panel)
	right:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -pad(panel), -snap(panel, y + 5))
	right:SetSize(side, px)
	right:SetVertexColor(color[1] * .52, color[2] * .52, color[3] * .52, .8)
	local center = acquireTexture(panel, ART .. "stat-marker")
	center:SetPoint("TOP", panel, "TOP", 0, -y)
	center:SetSize(10, 10)
	if panel.parchment then
		center:SetVertexColor(.35, .21, .10, .9)
	else
		center:SetVertexColor(.9, .76, .48, .9)
	end
	return y + 5 + sectionSpace(13, panel)
end

local function caption(panel, y, text, style, color)
	y = y + sectionSpace(4, panel)
	local width = measureStyled(panel, text, style) + 2
	styledAt(panel, text, (panel.width - width) / 2, y, width, style, color or colors.caption, "CENTER")
	if ns.option("separators", panel.tooltipType) then
		local side = (panel.width - 2 * pad(panel) - width) / 2 - 8
		local middle = y + math.floor(style.size / 2) + 1
		for _, point in ipairs({ { "TOPLEFT", pad(panel) }, { "TOPRIGHT", -pad(panel) } }) do
			local line = acquireTexture(panel)
			line:SetPoint(point[1], panel, point[1], point[2], -snap(panel, middle))
			line:SetSize(snap(panel, side), pixel(panel))
			line:SetVertexColor(GOLD_RULE[1] * .52, GOLD_RULE[2] * .52, GOLD_RULE[3] * .52, .8)
		end
	end
	return y + style.size + sectionSpace(9, panel)
end

local function drawGroup(panel, list, y, style, color, indent, gap, rightIndent)
	for _, row in ipairs(list) do
		y = drawRow(panel, row, y, style, color, indent, gap, rightIndent)
	end
	return y
end

local function nativeCloseButton(tooltip)
	local button = tooltip and tooltip.CloseButton
	if not button and tooltip == ItemRefTooltip then button = rawget(_G, "ItemRefCloseButton") end
	if type(button) == "table" and button.IsShown then return button end
	return nil
end

local function getCloseButton(panel, tooltip)
	if panel.close then return panel.close end
	local close = roundLayout(CreateFrame("Button", nil, panel))
	close:SetSize(16, 16)
	close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -3, -3)
	local lines = {}
	for index, angle in ipairs({ 45, -45 }) do
		local line = roundLayout(close:CreateTexture(nil, "ARTWORK"))
		line:SetTexture(WHITE)
		line:SetSize(11, 1.5)
		line:SetPoint("CENTER")
		if line.SetRotation then line:SetRotation(math.rad(angle)) end
		lines[index] = line
	end
	local function tint(r, g, b, a)
		for _, line in ipairs(lines) do line:SetVertexColor(r, g, b, a) end
	end
	tint(.78, .72, .63, .8)
	close:SetScript("OnEnter", function() tint(1, .92, .78, 1) end)
	close:SetScript("OnLeave", function() tint(.78, .72, .63, .8) end)
	close:SetScript("OnClick", function()
		local native = nativeCloseButton(tooltip)
		if native and native.Click then native:Click() else tooltip:Hide() end
	end)
	panel.close = close
	return close
end

local EQUIPPED_TAG_GAP = 2
local function getEquippedTag(panel)
	if panel.equipped then return panel.equipped end
	local tag = roundLayout(CreateFrame("Frame", nil, panel))
	tag:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, EQUIPPED_TAG_GAP)
	tag:SetHeight(BADGE_HEIGHT)
	tag.border = roundLayout(tag:CreateTexture(nil, "BACKGROUND"))
	tag.border:SetAllPoints()
	tag.border:SetTexture(WHITE)
	tag.border:SetVertexColor(.55, .45, .30, .9)
	tag.fill = roundLayout(tag:CreateTexture(nil, "BORDER"))
	tag.fill:SetPoint("TOPLEFT", 1, -1)
	tag.fill:SetPoint("BOTTOMRIGHT", -1, 1)
	tag.fill:SetTexture(WHITE)
	tag.fill:SetVertexColor(.07, .055, .05, 1)
	tag.text = roundLayout(tag:CreateFontString(nil, "OVERLAY"))
	tag.text:SetFont(bodyFont(panel.tooltipType), 10)
	tag.text:SetTextColor(.93, .80, .52)
	tag.text:SetPoint("CENTER")
	panel.equipped = tag
	return tag
end

local function clampInsets(panel)
	local tag = panel.equipped
	if not (tag and tag:IsShown()) then return 0, 0, 0, 0 end
	return 0, math.max(0, (tag:GetWidth() or 0) - panel:GetWidth()), (tag:GetHeight() or 0) + EQUIPPED_TAG_GAP, 0
end

local function azerothThemeColors()
	local T = _ar and _ar.Theme
	if not (T and T.Color) then return nil end
	local bgr, bgg, bgb = T.Color("bg")
	local pr, pg, pb = T.Color("panel")
	local wr, wg, wb = T.Color("windowBorder")
	local ar, ag, ab
	if T.Accent then ar, ag, ab = T.Accent() end
	-- Keep a rich dark tooltip surface even when the UI theme uses a light parchment/marble canvas.
	local lum = 0.299 * (bgr or .04) + 0.587 * (bgg or .04) + 0.114 * (bgb or .05)
	local dim = lum > 0.18 and (0.18 / lum) or 1
	return {
		bg = { (bgr or .025) * dim, (bgg or .022) * dim, (bgb or .03) * dim },
		top = { (pr or .05) * dim, (pg or .045) * dim, (pb or .06) * dim },
		border = { wr or ar or .65, wg or ag or .52, wb or ab or .35 },
		accent = (type(ar) == "number" and type(ag) == "number" and type(ab) == "number") and { ar, ag, ab } or nil,
	}
end

local function drawChrome(panel, tooltip, style)
	applyBackdrop(panel, style)
	local px = pixel(panel)
	panel.edges[1]:SetHeight(2 * px)
	panel.edges[2]:SetHeight(px)
	panel.edges[3]:SetWidth(px)
	panel.edges[4]:SetWidth(px)
	panel.badgeFill:ClearAllPoints()
	panel.badgeFill:SetPoint("TOPLEFT", panel.badge, "TOPLEFT", px, -px)
	panel.badgeFill:SetPoint("BOTTOMRIGHT", panel.badge, "BOTTOMRIGHT", -px, px)
	if panel.watermark then panel.watermark:Hide() end
	local arTheme = panel.backdropMode == "azeroth" and azerothThemeColors() or nil
	local color = style.color or (arTheme and arTheme.accent) or colors.neutral
	panel:SetFrameLevel((tooltip.GetFrameLevel and tooltip:GetFrameLevel() or 0) + 5)
	local tinted = style.tint and ns.option("qualityTint", style.tooltipType)
	local tint = tinted and style.tint or (arTheme and arTheme.accent) or { .5, .5, .5 }
	local strength = tinted and (style.strength or 1) or (arTheme and .35 or 0)
	local body = ns.option("backdropAlpha", style.tooltipType)
	local glow = ns.option("glowAlpha", style.tooltipType)
	if panel.parchment then
		panel.background:SetVertexColor(1, 1, 1, body)
	elseif panel.textured then
		panel.background:SetVertexColor(1 - .45 * strength + .45 * strength * tint[1],
			1 - .45 * strength + .45 * strength * tint[2],
			1 - .45 * strength + .45 * strength * tint[3], body)
		panel.glow:SetVertexColor(tint[1], tint[2], tint[3], .35 * strength * body)
		panel.glow:SetShown(strength > 0)
	elseif arTheme and panel.background.SetGradient then
		panel.background:SetGradient("VERTICAL",
			rgba(arTheme.bg[1] * .85 + tint[1] * .02 * strength, arTheme.bg[2] * .85 + tint[2] * .02 * strength,
				arTheme.bg[3] * .85 + tint[3] * .02 * strength, body),
			rgba(arTheme.top[1] * .85 + tint[1] * .06 * strength, arTheme.top[2] * .85 + tint[2] * .06 * strength,
				arTheme.top[3] * .85 + tint[3] * .06 * strength, body))
	elseif panel.background.SetGradient then
		panel.background:SetGradient("VERTICAL",
			rgba(.016 + tint[1] * .02 * strength, .012 + tint[2] * .02 * strength,
				.016 + tint[3] * .02 * strength, body),
			rgba(.052 + tint[1] * .06 * strength, .040 + tint[2] * .06 * strength,
				.050 + tint[3] * .06 * strength, body))
	end
	local gradient = style.gradient
	if strength > 0 and gradient and panel.halo.SetGradient then
		local left, right, alpha = gradient[1], gradient[2], .55 * strength * glow
		panel.halo:SetGradient("HORIZONTAL", rgba(left[1], left[2], left[3], alpha),
			rgba(right[1], right[2], right[3], alpha))
	elseif strength > 0 then
		panel.halo:SetVertexColor(tint[1], tint[2], tint[3], .55 * strength * glow)
	else
		panel.halo:SetVertexColor(.6, .6, .6, .18 * glow)
	end
	local headerAlpha = panel.textured and HEADER_ALPHA_TEXTURED or HEADER_ALPHA_PLAIN
	local bottomAlpha = ns.headerAlpha(style.tooltipType, "Bottom") or headerAlpha
	local topAlpha = ns.headerAlpha(style.tooltipType, "Top") or headerAlpha
	if gradient and panel.header.SetGradient then
		local left, right, alpha = gradient[1], gradient[2], (bottomAlpha + topAlpha) / 2
		panel.header:SetGradient("HORIZONTAL", rgba(left[1] * .25, left[2] * .25, left[3] * .25, alpha),
			rgba(right[1] * .25, right[2] * .25, right[3] * .25, alpha))
	elseif panel.header.SetGradient then
		panel.header:SetGradient("VERTICAL",
			rgba(color[1] * .12, color[2] * .12, color[3] * .12, bottomAlpha),
			rgba(color[1] * .38, color[2] * .38, color[3] * .38, topAlpha))
	end
	local baseEdgeColor = color
	if arTheme and not tinted then
		baseEdgeColor = arTheme.border
	end
	for index, edge in ipairs(panel.edges) do
		local edgeStrength = index == 1 and .8 or .36
		local edgeColor = gradient and (index == 3 and gradient[1] or index == 4 and gradient[2]) or baseEdgeColor
		if gradient and index <= 2 and edge.SetGradient then
			local left, right = gradient[1], gradient[2]
			edge:SetGradient("HORIZONTAL",
				rgba(left[1] * edgeStrength, left[2] * edgeStrength, left[3] * edgeStrength, .95),
				rgba(right[1] * edgeStrength, right[2] * edgeStrength, right[3] * edgeStrength, .95))
		else
			edge:SetVertexColor(edgeColor[1] * edgeStrength, edgeColor[2] * edgeStrength,
				edgeColor[3] * edgeStrength, .95)
		end
	end
	if panel.backdropMode == "native" and panel.nativeBorder then
		panel.nativeBorder:SetFrameLevel(panel:GetFrameLevel() + 1)
		colorNativeBorder(panel.nativeBorder, style.tint, style.tint and gradient)
	end
	local iconColor = gradient and (ns.option("iconRight", style.tooltipType) and gradient[2] or gradient[1]) or color
	panel.iconBorder:SetVertexColor(iconColor[1], iconColor[2], iconColor[3], .85)
	local native = nativeCloseButton(tooltip)
	if native and native:IsShown() then
		getCloseButton(panel, tooltip):Show()
	elseif panel.close then
		panel.close:Hide()
	end
	if style.tag then
		local tag = getEquippedTag(panel)
		tag.text:SetText(style.tag)
		tag:SetWidth((tag.text:GetStringWidth() or 40) + 16)
		tag:Show()
	elseif panel.equipped then
		panel.equipped:Hide()
	end
	local iconSize = snap(panel, style.iconSize or ICON_SIZE)
	panel.icon:SetSize(iconSize, iconSize)
	panel.icon:ClearAllPoints()
	if ns.option("iconRight", style.tooltipType) then
		panel.icon:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -pad(panel), -titleTop(panel))
	else
		panel.icon:SetPoint("TOPLEFT", panel, "TOPLEFT", pad(panel), -titleTop(panel))
	end
	panel.iconBorder:SetSize(iconSize + 2 * px, iconSize + 2 * px)
	if panel.icon.SetTexCoord then panel.icon:SetTexCoord(.08, .92, .08, .92) end
	if style.icon then
		panel.icon:SetTexture(style.icon)
		panel.icon:Show()
		panel.iconBorder:Show()
	else
		panel.icon:Hide()
		panel.iconBorder:Hide()
	end
	local headerMin = style.icon and titleTop(panel) + iconSize + 12 or 0
	if style.badge then
		local badge = panel.badge
		local text = styleOf("badge", style.tooltipType)
		local plate = style.badgeColor or color
		local textColor = text.color or { plate[1] * .45 + .55, plate[2] * .45 + .55, plate[3] * .45 + .55 }
		setFont(panel.badgeText, text.font, text.size, text.flags)
		panel.badgeText:SetTextColor(textColor[1], textColor[2], textColor[3])
		panel.badgeText:SetText(style.badge)
		local height = math.max(BADGE_HEIGHT, text.size + 6)
		badge:SetSize(snap(panel, math.max(iconSize + 2 * px, (panel.badgeText:GetStringWidth() or 30) + 10)), snap(panel, height))
		badge:SetVertexColor(plate[1] * .8, plate[2] * .8, plate[3] * .8, .9)
		panel.badgeFill:SetVertexColor(plate[1] * .14, plate[2] * .14, plate[3] * .14, 1)
		badge:Show()
		panel.badgeFill:Show()
		panel.badgeText:Show()
		if panel.hits then panel.hits[#panel.hits + 1] = { key = "badge", region = badge } end
		headerMin = titleTop(panel) + iconSize + BADGE_GAP + height + 10
	else
		panel.badge:Hide()
		panel.badgeFill:Hide()
		panel.badgeText:Hide()
	end
	return headerMin
end
drawChrome = probe("chrome", drawChrome)

local function alignPanel(panel, tooltip, force)
	if panel.parked then return end
	if panel.isPreview then
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 0, 0)
	elseif ns.Placement and ns.Placement.align then
		return ns.Placement.align(panel, tooltip, force)
	else
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 0, 0)
	end
end
alignPanel = probe("align panel", alignPanel)

local function pinPanel(panel, left, top)
	if not (left and top) then left, top = util.number(panel:GetLeft()), util.number(panel:GetTop()) end
	if not (left and top) then return false end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	return true
end

local function finishPanel(panel, tooltip, y)
	panel:SetHeight(snap(panel, y + pad(panel) - 2))
	alignPanel(panel, tooltip)
	panel:Show()
end

local TooltipTypes = {}

local function defineTooltipType(dataType, tooltipType)
	tooltipType.read = probe("read " .. tostring(dataType), tooltipType.read)
	tooltipType.render = probe("render " .. tostring(dataType), tooltipType.render)
	TooltipTypes[dataType] = tooltipType
end

local function renderPreview(anchor, model, dataType)
	local panel = anchor.prettyTooltipPreview
	if not panel then
		panel = createPanel(anchor)
		if anchor.GetFrameStrata then panel:SetFrameStrata(anchor:GetFrameStrata()) end
		if panel.SetClampedToScreen then panel:SetClampedToScreen(false) end
		panel.isPreview = true
		anchor.prettyTooltipPreview = panel
	end
	panel.hits = {}
	TooltipTypes[dataType or ITEM].render(panel, anchor, model)
	return panel
end

local function defaultHeaderAlpha(tooltipType)
	if backdropStyle(tooltipType) == "dialogue" then return HEADER_ALPHA_TEXTURED end
	return HEADER_ALPHA_PLAIN
end

ns.TooltipTypes = TooltipTypes

ns.ui = {
	ART = ART,
	COLUMN_GAP = COLUMN_GAP,
	rowGap = rowGap,
	sectionSpace = sectionSpace,
	ICON_SIZE = ICON_SIZE,
	probe = probe,
	bodyFont = bodyFont,
	isComparison = isComparison,
	defineTooltipType = defineTooltipType,
	panels = panels,
	getPanel = getPanel,
	tally = tally,
	renderPreview = renderPreview,
	defaultHeaderAlpha = defaultHeaderAlpha,
	styleOf = styleOf,
	alignPanel = alignPanel,
	pinPanel = pinPanel,
	shownPanel = function(tooltip)
		local panel = panels[tooltip]
		if panel and panel:IsShown() then return panel end
	end,
	styledAt = styledAt,
	hiddenTextAt = hiddenTextAt,
	hiddenBlockAt = hiddenBlockAt,
	measureStyled = measureStyled,
	enchantRows = enchantRows,
	formatMoney = formatMoney,
	setFont = setFont,
	FLAVOR_GOLD = FLAVOR_GOLD,
	clearPool = clearPool,
	rowWidth = rowWidth,
	drawRow = drawRow,
	drawGroup = drawGroup,
	drawDurabilityBar = drawDurabilityBar,
	headerInsets = headerInsets,
	acquireTexture = acquireTexture,
	rule = rule,
	divider = divider,
	drawChrome = drawChrome,
	clampInsets = clampInsets,
	finishPanel = finishPanel,
	caption = caption,
	pad = pad,
	pixel = pixel,
	snap = snap,
	titleTop = titleTop,
	minWidth = minWidth,
	MAX_WIDTH = MAX_WIDTH,
	PROSE_WIDTH = PROSE_WIDTH,
	EXTRA_COLOR = EXTRA_COLOR,
	GOLD_RULE = GOLD_RULE,
}
