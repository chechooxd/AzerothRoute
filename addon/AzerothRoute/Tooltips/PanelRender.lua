-- AzerothRoute Pretty Tooltips — declarative view measurement and section renderer.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local ui = ns.ui
if not ui then return end

local util = ns.util
local pad = ui.pad
local BADGE_SEPARATOR = " |cff" .. util.hex(ns.Palette.roles.caption) .. "\194\183|r "
local TRACK = { .16, .14, .13 }

-- Badges -----------------------------------------------------------------------

local function badgeText(list)
	local words = {}
	for index, badge in ipairs(list) do
		words[index] = "|cff" .. ns.Palette.numberCode(badge[2]) .. badge[1] .. "|r"
	end
	return table.concat(words, BADGE_SEPARATOR)
end

local function badgesWidth(panel, list, style)
	return ui.measureStyled(panel, badgeText(list), style)
end

local AFTER_SPACE = 4

local function pairedWidth(panel, item)
	return ui.measureStyled(panel, item.text, item.style) + AFTER_SPACE
		+ ui.measureStyled(panel, item.after.text, item.after.style)
end

local function drawPaired(panel, item, x, y)
	local after = item.after
	local first = ui.measureStyled(panel, item.text, item.style)
	local tallest = math.max(item.style.size, after.style.size)
	local height = ui.styledAt(panel, item.text, x, y + tallest - item.style.size, first + 2, item.style, item.color)
	local second = ui.measureStyled(panel, after.text, after.style)
	local afterHeight = ui.styledAt(panel, after.text, x + first + AFTER_SPACE, y + tallest - after.style.size,
		second + 2, after.style, after.color)
	return math.max(height + tallest - item.style.size, afterHeight + tallest - after.style.size)
end

local function drawBadges(panel, list, x, y, style)
	local text = badgeText(list)
	return y + ui.styledAt(panel, text, x, y, ui.measureStyled(panel, text, style) + 2, style, ns.Palette.roles.detail)
end

-- Live parts: updated ten times a second while their panel shows ---------------

local live = setmetatable({}, { __mode = "k" })

local ticker = CreateFrame("Frame")
local elapsedSince = 0
local updateLive = ui.probe("live update", function()
	for panel, update in pairs(live) do
		if panel:IsShown() then update() else live[panel] = nil end
	end
end)
ticker:SetScript("OnUpdate", function(_, elapsed)
	elapsedSince = elapsedSince + elapsed
	if elapsedSince < .1 then return end
	elapsedSince = 0
	if next(live) then updateLive() end
end)

local function setLive(panel, update)
	live[panel] = update
end

local function drawTrack(panel, y, height)
	local bar = ui.acquireTexture(panel, nil, 0)
	bar:SetPoint("TOPLEFT", panel, "TOPLEFT", pad(panel), -y)
	bar:SetSize(panel.width - 2 * pad(panel), height)
	bar:SetVertexColor(TRACK[1], TRACK[2], TRACK[3], 1)
	local fill = ui.acquireTexture(panel, nil, 1)
	fill:SetPoint("TOPLEFT", bar, "TOPLEFT")
	fill:SetHeight(height)
	return fill
end

-- Sections ---------------------------------------------------------------------

local FOOTER_TOP = 9

local function indentOf(view)
	return view.icon and view.iconSize + 10 or 0
end

local function fitWidth(panel, view)
	local indent, need = indentOf(view), 0
	local function consider(width) if width > need then need = width end end
	for _, item in ipairs(view.header) do
		if item.text and item.after then
			consider(pairedWidth(panel, item) + indent)
		elseif item.text then
			consider(ui.measureStyled(panel, item.text, item.style) + indent)
		elseif item.badges and #item.badges > 0 then
			consider(badgesWidth(panel, item.badges, item.style) + indent)
		elseif item.rows then
			for _, row in ipairs(item.rows) do consider(ui.rowWidth(panel, row, item.style) + indent) end
		end
	end
	for _, section in ipairs(view.sections) do
		if section.kind == "prose" then
			for _, sentence in ipairs(section.sentences) do
				consider(math.min(ui.measureStyled(panel, sentence, section.style), ui.PROSE_WIDTH))
			end
		elseif section.kind == "custom" then
			if section.measure then consider(section.measure(panel)) end
		elseif section.kind == "rows" then
			for _, row in ipairs(section.rows) do
				local width = ui.rowWidth(panel, row, section.style)
				if section.wrap and (not row.right or row.right == "") then width = math.min(width, ui.PROSE_WIDTH) end
				consider(width + (row.indent or 0))
			end
		end
	end
	local footer = view.footer
	if footer and footer.measure then consider(footer.measure(panel)) end
	for _, row in ipairs(footer and footer.rows or {}) do
		consider(ui.rowWidth(panel, row, footer.style))
	end
	return math.max(view.minWidth or ui.minWidth(panel), math.min(ui.MAX_WIDTH, math.ceil(need + 2 * pad(panel))))
end

local DIVIDER_SPACE, RULE_SPACE = 13, 9

local function drawSeparator(panel, y, separator, after)
	if not separator then return y end
	local before = separator.before and ui.sectionSpace(separator.before, panel)
	if before == nil and after and panel.rowTail then
		before = separator.divider and ui.sectionSpace(DIVIDER_SPACE, panel) - 5 - panel.rowTail
			or ui.sectionSpace(RULE_SPACE, panel) - panel.rowTail
	end
	if separator.divider then return ui.divider(panel, y, separator.divider, before) end
	if separator.rule then return ui.rule(panel, y, separator.rule, before) end
	if separator.caption then
		return ui.caption(panel, y + ui.sectionSpace(separator.before or 0, panel), separator.caption, separator.style,
			separator.color)
	end
	return y + ui.sectionSpace(separator.space or 0, panel)
end

local DRAW = {
	prose = function(panel, y, section)
		for _, sentence in ipairs(section.sentences) do
			local text = section.numbers and util.colorNumbers(sentence, section.numbers) or sentence
			y = ui.drawRow(panel, { left = text }, y, section.style, section.color, 0, section.gap)
		end
		return y
	end,
	rows = function(panel, y, section)
		for _, row in ipairs(section.rows) do
			y = ui.drawRow(panel, row, y, section.style, section.color, row.indent or 0, section.gap)
		end
		return y
	end,
	custom = function(panel, y, section)
		return section.draw(panel, y)
	end,
}

-- The panel ---------------------------------------------------------------------

local function renderView(panel, tooltip, view)
	if panel.release then panel.release(panel) end
	panel.tooltipType = view.tooltipType
	local scale = ns.tooltipScale(view.tooltipType)
	if panel.GetScale and panel:GetScale() ~= scale then panel:SetScale(scale) end
	panel:Show()
	ui.clearPool(panel)
	live[panel] = nil
	panel.width = ui.snap(panel, fitWidth(panel, view))
	panel:SetWidth(panel.width)
	local headerMin = ui.drawChrome(panel, tooltip, {
		tooltipType = view.tooltipType,
		quest = view.tooltipType == "quest" or view.questItem,
		color = view.color,
		tint = view.tint,
		strength = view.strength,
		icon = view.icon,
		iconSize = view.iconSize,
		badge = view.badge,
		badgeColor = view.badgeColor,
		gradient = view.gradient,
		tag = view.tag,
	})
	if view.portrait and SetPortraitTexture then pcall(SetPortraitTexture, panel.icon, view.portrait) end

	local indent = indentOf(view)
	local leftIndent, rightIndent = ui.headerInsets(indent, panel)
	local inner = panel.width - 2 * pad(panel)
	local y = ui.titleTop(panel)
	for _, item in ipairs(view.header) do
		if item.text and item.after then
			y = y + drawPaired(panel, item, pad(panel) + leftIndent, y) + ui.rowGap(item.gap, panel)
		elseif item.text then
			y = y + ui.styledAt(panel, item.text, pad(panel) + leftIndent, y, inner - indent, item.style, item.color)
				+ ui.rowGap(item.gap, panel)
		elseif item.badges and #item.badges > 0 then
			y = drawBadges(panel, item.badges, pad(panel) + leftIndent, y + (item.before or 0), item.style)
				+ ui.rowGap(item.gap, panel)
		elseif item.rows then
			for _, row in ipairs(item.rows) do
				y = ui.drawRow(panel, row, y, item.style, item.color, leftIndent, item.gap, rightIndent)
			end
		end
	end
	local footer = view.footer
	local hasFooter = footer and (footer.draw or (footer.rows and #footer.rows > 0))
	if #view.header > 0 or view.icon then
		local alone = #view.sections == 0 and not hasFooter
		y = math.max(alone and y or y + ui.sectionSpace(6, panel), headerMin)
		panel.header:SetHeight(y - panel.inset)
	else
		y = pad(panel) - 2
		panel.header:SetHeight(0)
	end

	panel.rowTail = nil
	for index, section in ipairs(view.sections) do
		y = drawSeparator(panel, y, section.separator, index > 1)
		y = DRAW[section.kind](panel, y, section)
	end
	if hasFooter then
		y = y + FOOTER_TOP
		if footer.draw then
			y = footer.draw(panel, y)
		else
			for _, row in ipairs(footer.rows) do
				y = ui.drawRow(panel, row, y, footer.style, footer.color, 0, footer.gap)
			end
		end
	end
	ui.finishPanel(panel, tooltip, y)
end

function ui.idRow(panel, format, id, always)
	if id and (always or ns.showsDetail("showIDs", panel)) then return { left = util.fill(format, id), right = "" } end
end

function ui.withID(panel, extras, format, id, always)
	local idRow = ui.idRow(panel, format, id, always)
	if not idRow then return extras end
	local rows = {}
	for index, row in ipairs(extras) do rows[index] = row end
	rows[#rows + 1] = idRow
	return rows
end

ui.renderView = renderView
ui.RULE_SPACE = RULE_SPACE
ui.setLive, ui.drawTrack = setLive, drawTrack
ui.drawBadges, ui.badgesWidth = drawBadges, badgesWidth
