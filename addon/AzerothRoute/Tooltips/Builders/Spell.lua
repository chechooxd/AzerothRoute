-- Spell tooltips as a panel: 4-cell strip, description one sentence per line, school tint & coefficients.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local ui = ns.ui
local SPELL = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Spell
local ITEM = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
if not (ui and SPELL and ui.renderView) then return end

local descriptor = {}
local util = ns.util
local tooltipData = ns.TooltipData
local colors = ns.Palette.roles
local isSecret, safeText, trim = util.isSecret, util.safeText, util.trim
local unformat, startsWith = util.unformat, util.startsWith
local formats = ns.Locale.formats
local L = ns.L
local add = tooltipData.add
local LINE = (Enum and Enum.TooltipDataLineType) or {}
local styledAt, measureStyled = ui.styledAt, ui.measureStyled
local pad = ui.pad
local TITLE_COLOR = colors.title
local DETAIL_COLOR = colors.detail
local CAPTION_OFFSET = 17
local RANK_BADGE = { .60, .56, .50 }
local REMAINING_COLOR = { 1, .60, .25 }
local UNMET_COLOR = colors.unmet
local STRIP_HEIGHT = 34
local MIN_STRIP_SIZE = 8
local ICON_SIZE = 38
local SPELL_TINT = .7
local EXTRAS_RULE = { .50, .50, .54 }

local function strGlobal(val, fallback)
	return type(val) == "string" and val or fallback
end

local function isType(lineType, name)
	return LINE ~= nil and LINE[name] ~= nil and lineType == LINE[name]
end

local POWERS = {
	{ key = "Mana", name = MANA, costs = { MANA_COST, MANA_COST_LARGE }, color = { .25, .55, 1 } },
	{ key = "Rage", name = RAGE, costs = { RAGE_COST }, color = { .90, .22, .20 } },
	{ key = "Energy", name = ENERGY, costs = { ENERGY_COST }, color = { 1, .86, .25 } },
	{ key = "Focus", name = FOCUS, costs = { FOCUS_COST }, color = { 1, .55, .25 } },
	{ key = "Runic Power", name = RUNIC_POWER, costs = { RUNIC_POWER_COST }, color = { 0, .82, 1 } },
}
for _, extra in ipairs(ns.contributions("spellPowers")) do
	for _, power in ipairs(extra) do
		if type(power.name) == "string" then POWERS[#POWERS + 1] = power end
	end
end
local POWER_COLORS = {}
for _, power in ipairs(POWERS) do POWER_COLORS[power.key] = power.color end

local TIMES = {
	{ "cast", L["Cast"], SPELL_CAST_TIME_SEC, SPELL_DURATION_SEC },
	{ "cast", L["Cast"], SPELL_CAST_TIME_MIN, SPELL_DURATION_MIN },
	{ "cooldown", L["Cooldown"], SPELL_RECAST_TIME_SEC, SPELL_DURATION_SEC },
	{ "cooldown", L["Cooldown"], SPELL_RECAST_TIME_MIN, SPELL_DURATION_MIN },
	{ "cooldown", L["Cooldown"], SPELL_RECAST_TIME_HOURS, SPELL_DURATION_HOURS },
	{ "cooldown", L["Cooldown"], SPELL_RECAST_TIME_DAYS, SPELL_DURATION_DAYS },
}
for _, extra in ipairs(ns.contributions("spellTimes")) do
	for _, time in ipairs(extra) do TIMES[#TIMES + 1] = time end
end
local CASTS = { SPELL_CAST_TIME_INSTANT, SPELL_CAST_TIME_INSTANT_NO_MANA, SPELL_CAST_CHANNELED, SPELL_ON_NEXT_SWING }

local REQUIREMENTS = { ITEM_REQ_SKILL, ITEM_MIN_LEVEL, ITEM_MIN_SKILL, SPELL_EQUIPPED_ITEM, SPELL_REQUIRED_FORM,
	TOOLTIP_TALENT_PREREQ, TOOLTIP_TALENT_TIER_POINTS }
local function isRequirement(text)
	for _, fmt in pairs(REQUIREMENTS) do
		if type(fmt) == "string" and unformat(text, fmt) then return true end
	end
	return false
end

local function isAmount(text)
	return util.parseNumber(text, LARGE_NUMBER_SEPERATOR) ~= nil
end

local function spellKey(_, data)
	if not data or isSecret(data.id) then return end
	return data.id
end

local function readStat(model, text)
	for _, power in ipairs(POWERS) do
		for _, cost in pairs(power.costs) do
			if type(cost) == "string" then
				local amount = unformat(text, cost)
				if isAmount(amount) then
					model.cost, model.power = { amount, strGlobal(power.name, power.key) }, power.key
					return true
				end
			end
		end
	end
	if type(formats.baseManaCost) == "string" then
		local percent = unformat(text, formats.baseManaCost)
		if percent then
			model.cost, model.power = { percent .. "%", L["Base Mana"] }, "Mana"
			return true
		end
	end
	for _, time in ipairs(TIMES) do
		if type(time[3]) == "string" and type(time[4]) == "string" then
			local amount = unformat(text, time[3])
			if isAmount(amount) and not model[time[1]] then
				model[time[1]] = { util.fill(time[4], amount), time[2] }
				return true
			end
		end
	end
	for _, cast in pairs(CASTS) do
		if type(cast) == "string" and unformat(text, cast) then
			model.cast = { text, L["Cast"] }
			return true
		end
	end
	if type(SPELL_PASSIVE) == "string" and unformat(text, SPELL_PASSIVE) then
		model.passive = text
		return true
	end
	local extension = descriptor.extension
	if extension and extension.readStat and extension.readStat(model, text) == true then return true end
	if type(SPELL_RANGE) == "string" then
		local range = unformat(text, SPELL_RANGE)
		if range then
			model.range = { util.fill(L["%s yd"], range), L["Range"] }
			return true
		end
	end
	if type(MELEE_RANGE) == "string" and unformat(text, MELEE_RANGE) then
		model.range = { strGlobal(MELEE, "Melee"), L["Range"] }
		return true
	end
end

local function nativeRight(tooltip, lineIndex)
	local font = tooltip.GetRightLine and tooltip:GetRightLine(lineIndex)
	if not font then
		local name = tooltip:GetName()
		font = name and rawget(_G, name .. "TextRight" .. lineIndex)
	end
	local text = font and font.IsShown and font:IsShown() and safeText(font:GetText())
	return text or ""
end

local colorNumbers = util.colorNumbers

local function badges(model, school)
	local list = {}
	local color = ns.Palette.school(school)
	if color then list[#list + 1] = { ns.Palette.schoolName(school), color } end
	if model.rank ~= "" then list[#list + 1] = { model.rank, RANK_BADGE } end
	if model.passive then list[#list + 1] = { model.passive, RANK_BADGE } end
	if model.talent then
		local talentFmt = strGlobal(TOOLTIP_TALENT_RANK, "Rank %d/%d")
		list[#list + 1] = { talentFmt:format(model.talent.rank, model.talent.max), RANK_BADGE }
	end
	for _, tag in ipairs(model.tags or {}) do list[#list + 1] = { tag[1], tag[2] or RANK_BADGE } end
	return list
end

local function isDescription(line, text, right)
	local color = line.leftColor
	if not isSecret(color) and type(color) == "table" then
		local r, g, b = color.r, color.g, color.b
		if not isSecret(r) and not isSecret(g) and not isSecret(b)
			and type(r) == "number" and type(g) == "number" and type(b) == "number" then
			return r > .9 and g > .65 and g < .9 and b < .3
		end
	end
	return right == "" and util.width(text) >= 40
end

local function newModel(icon)
	return { cells = {}, details = {}, requirements = {}, description = {}, extras = {}, rank = "", icon = icon }
end

local function pointedDescription(text, game)
	local id = tonumber(text:match("^%$@%a*(%d+)$"))
	if not id then return end
	local target = game.spellDescription(id)
	if not target or target:find("^%$@") then return "" end
	return target
end

local function readDescription(model, text)
	local rest = {}
	for paragraph in (text:gsub("\r\n", "\n") .. "\n"):gmatch("(.-)\n") do
		local stripped = trim(paragraph)
		if #rest == 0 and isRequirement(stripped) then
			add(model.requirements, stripped, "")
		elseif stripped ~= "" then
			rest[#rest + 1] = stripped
		end
	end
	if #rest > 0 then model.description[#model.description + 1] = table.concat(rest, "\n") end
end

local function readReagents(text)
	if type(SPELL_REAGENTS) ~= "string" then return end
	local label = trim((SPELL_REAGENTS:gsub("|n", "")))
	local at = text:find(label, 1, true)
	if label == "" or not at then return end
	local list = trim((text:sub(at + #label):gsub("^%s*|n", "")))
	for _, separator in ipairs(ns.Locale.listSeparators) do
		local following = type(separator) == "table" and separator[2] or ""
		separator = type(separator) == "table" and separator[1] or separator
		list = list:gsub(((separator .. following):gsub("%p", "%%%0")), "\031" .. following)
	end
	local reagents = {}
	for piece in (list .. "\031"):gmatch("(.-)\031") do
		local plain = trim(util.plainText(piece))
		if plain == "" then return end
		local name, count = plain:match("^(.-)%s*%((%d+)%)$")
		name = name or plain
		reagents[#reagents + 1] = { name = name, count = tonumber(count) or 1,
			missing = piece:find("|cffff2020", 1, true) ~= nil }
	end
	if #reagents > 0 then return reagents end
end

local function readLine(model, line, left, right, game)
	local text, rightText = trim(left), trim(right)
	if text == "" and rightText == "" then return end
	local pointed = rightText == "" and pointedDescription(text, game)
	if pointed then
		if pointed ~= "" then readDescription(model, pointed) end
		return
	end
	if isType(line.type, "UsageRequirement") then
		add(model.requirements, text, rightText)
		local usable = line.usable
		if isSecret(usable) then usable = nil end
		if usable == false or not tooltipData.requirementMet(text, line.leftColor, game) then
			model.requirements[#model.requirements].color = UNMET_COLOR
		end
		return
	end
	if isType(line.type, "SpellPassive") and rightText == "" then
		model.passive = text
		return
	end
	if rightText ~= "" and readStat(model, rightText) then rightText = "" end
	local first, rest = (text:gsub("|n", "\n")):match("^([^\n]*)\n(.+)$")
	if first and readStat(model, trim(first)) then
		for part in rest:gmatch("[^\n]+") do
			if trim(part) ~= "" then add(model.details, util.resolvePlurals(trim(part)), "") end
		end
		if rightText ~= "" then add(model.details, rightText, "") end
		return
	end
	if text ~= "" and readStat(model, text) then
		if rightText ~= "" then add(model.details, rightText, "") end
	elseif (type(ITEM_COOLDOWN_TIME) == "string" and unformat(text, ITEM_COOLDOWN_TIME))
		or (descriptor.extension and descriptor.extension.isCooldown and descriptor.extension.isCooldown(text)) then
		add(model.details, text, rightText)
		model.details[#model.details].color = REMAINING_COLOR
	elseif isRequirement(text) then
		add(model.requirements, text, rightText)
		local row = model.requirements[#model.requirements]
		row.color = not tooltipData.requirementMet(text, line.leftColor, game) and UNMET_COLOR or nil
	elseif (type(SPELL_REAGENTS) == "string" and startsWith(text, SPELL_REAGENTS))
		or (type(SPELL_TOTEMS) == "string" and startsWith(text, SPELL_TOTEMS)) then
		local reagents = not model.reagents and type(SPELL_REAGENTS) == "string" and startsWith(text, SPELL_REAGENTS)
			and readReagents(text)
		if reagents then model.reagents = reagents else add(model.details, text, rightText) end
	elseif text ~= "" and (isType(line.type, "SpellDescription") or isDescription(line, text, rightText)) then
		readDescription(model, text)
	else
		add(model.extras, left, rightText == "" and "" or right)
		local row = model.extras[#model.extras]
		row.color, row.rightColor = tooltipData.colorOf(line.leftColor), tooltipData.colorOf(line.rightColor)
	end
end

local function readTalent(model, rows)
	local talent, extras, block, unlabeled
	local rankFmt = strGlobal(TOOLTIP_TALENT_RANK, "Rank %d/%d")
	local nextFmt = type(NEXT_RANK_COLON) == "string" and NEXT_RANK_COLON
	local nextAltFmt = type(TOOLTIP_TALENT_NEXT_RANK) == "string" and TOOLTIP_TALENT_NEXT_RANK
	for _, row in ipairs(rows) do
		local plain = trim(util.plainText(row.left))
		local rank, max = unformat(plain, rankFmt)
		if tonumber(rank) and tonumber(max) and not talent then
			talent = { rank = tonumber(rank), max = tonumber(max), description = {}, details = {} }
			extras = {}
		elseif not talent then
			return
		elseif (nextFmt and unformat(plain, nextFmt)) or (nextAltFmt and unformat(plain, nextAltFmt)) then
			block = talent
		elseif not block and type(SPELL_PASSIVE) == "string" and unformat(plain, SPELL_PASSIVE) then
			block, unlabeled = talent, true
		elseif (type(formats.talentPoints) == "string" and unformat(plain, formats.talentPoints)) or isRequirement(plain) then
			local color = row.textColor
			local unmet = row.left:find("|cffff2020", 1, true) or (color and color[1] > .9 and color[2] < .3)
			add(model.requirements, plain, "")
			model.requirements[#model.requirements].color = unmet and UNMET_COLOR or nil
		elseif block and row.left:find("^|c%x%x%x%x%x%x%x%x") then
			extras[#extras + 1] = row
		elseif block and type(SPELL_PASSIVE) == "string" and unformat(plain, SPELL_PASSIVE) then
			-- Repeat rank line
		elseif block then
			local color = row.textColor
			local gold = color and color[1] > .9 and color[2] > .7 and color[2] < .9 and color[3] < .2
			if gold then
				block.description[#block.description + 1] = plain
			else
				add(block.details, plain, trim(row.right or ""))
			end
		else
			extras[#extras + 1] = row
		end
	end
	if not talent then return end
	if unlabeled and #talent.description > 0 then
		model.description, talent.description = talent.description, model.description
	end
	model.talent = talent
	return extras
end

local function readSpell(tooltip, data, game)
	if isSecret(data) or not data or isSecret(data.lines) or not data.lines then return end
	local model = newModel(game.spellIcon(data.id))
	model.spellID = not isSecret(data.id) and data.id or nil
	model.lineIndices = {}
	local current = model
	for index, line in ipairs(data.lines) do
		if isSecret(line) or not line or isSecret(line.lineIndex) or isSecret(line.type) then return end
		local repeated = line.lineIndex and model.lineIndices[line.lineIndex]
		if line.lineIndex then model.lineIndices[line.lineIndex] = true end
		local nestsItem = isType(line.type, "NestedBlock") and not isSecret(line.tooltipType) and line.tooltipType == ITEM
		if nestsItem then
			local created = ui.createdItem and ui.createdItem.read(tooltip, tooltipData.nested(data), game)
			if created then
				model.created = created
				for after = index + 1, #data.lines do
					local itemLine = data.lines[after]
					local itemIndex = not isSecret(itemLine) and type(itemLine) == "table" and itemLine.lineIndex
					if itemIndex and not isSecret(itemIndex) then model.lineIndices[itemIndex] = true end
				end
				break
			end
			current = model
		elseif isType(line.type, "NestedBlock") then
			local id = line.tooltipID
			if isSecret(id) then id = nil end
			model.nested = newModel(game.spellIcon(id))
			model.nested.spellID = id
			current = model.nested
		elseif line.lineIndex then
			local left, right = safeText(line.leftText), safeText(line.rightText)
			local isName = isType(line.type, "SpellName") or (current == model and line.lineIndex == 1)
			if not left or not right then
				if isName and not current.name then return end
				if isSecret(line.leftText) then
					current.hidden = current.hidden or {}
					current.hidden[#current.hidden + 1] = line.leftText
				end
			else
				if right == "" and not repeated then right = nativeRight(tooltip, line.lineIndex) end
				if isName and not current.name then
					current.name, current.rank = trim(left), trim(right)
				else
					readLine(current, line, left, right, game)
				end
			end
		end
	end
	if not model.name or model.name == "" then
		local font = tooltip.GetLeftLine and tooltip:GetLeftLine(1)
		model.name = game.spellName(data.id) or trim(font and safeText(font:GetText()) or "")
		model.lineIndices[1] = true
	end
	if model.name == "" then return end

	local appended = tooltipData.appendedRows(tooltip, model.lineIndices) or {}
	local extension = descriptor.extension
	if extension and extension.isDetail then
		local kept = {}
		for _, row in ipairs(appended) do
			if extension.isDetail(row.left, row.right) then
				add(model.details, trim(row.left), trim(row.right or ""))
				model.details[#model.details].color = row.color
			else
				kept[#kept + 1] = row
			end
		end
		appended = kept
	end
	local rows = {}
	for _, row in ipairs(appended) do
		if not tooltipData.isBlank(row) then rows[#rows + 1] = row end
	end
	local talentExtras = readTalent(model, rows)
	tooltipData.addExtras(model.extras, talentExtras or appended)
	for _, part in ipairs({ model, model.nested }) do
		for _, field in ipairs({ "cost", "cast", "cooldown", "range" }) do
			if part[field] then part.cells[#part.cells + 1] = part[field] end
		end
	end
	return model
end

local function sentencesOf(model)
	local list = {}
	for _, text in ipairs(model.description) do
		for _, sentence in ipairs(util.splitSentences(text)) do list[#list + 1] = sentence end
	end
	return list
end

local function nestedTitleStyle(title)
	local style = {}
	for field, value in pairs(title) do style[field] = value end
	style.size = math.max(10, title.size - 4)
	return style
end

local STRIP = {
	{ "cost", L["Free"], L["Cost"] },
	{ "cast", strGlobal(SPELL_CAST_TIME_INSTANT, L["Instant"]), L["Cast"] },
	{ "cooldown", L["None"], L["Cooldown"] },
	{ "range", L["Self"], L["Range"] },
}

local function stripCells(part)
	if #part.cells == 0 then return part.cells end
	local cells = {}
	for index, cell in ipairs(STRIP) do
		cells[index] = part[cell[1]] or { cell[2], cell[3], implied = true }
	end
	return cells
end

local function leadRows(part)
	local extension = descriptor.extension
	return extension and extension.leadRows and extension.leadRows(part) or {}
end

local function bodyWidth(panel, part, body, styles)
	local need = 0
	local function consider(width) if width > need then need = width end end
	local cells = stripCells(part)
	if #cells > 0 then
		local widest = 0
		for _, cell in ipairs(cells) do
			widest = math.max(widest, measureStyled(panel, cell[1], styles.spellValues),
				measureStyled(panel, util.upper(cell[2]), styles.spellCaptions))
		end
		consider((widest + 16) * #cells)
	end
	for _, rows in ipairs({ part.details, part.requirements }) do
		for _, row in ipairs(rows) do consider(ui.rowWidth(panel, row, styles.spellDetails)) end
	end
	for _, row in ipairs(leadRows(part)) do consider(ui.rowWidth(panel, row, styles[row.style])) end
	for _, sentence in ipairs(body.sentences) do
		consider(math.min(measureStyled(panel, sentence, styles.spellText), ui.PROSE_WIDTH))
	end
	for _, row in ipairs(body.powerRows or {}) do
		consider(ui.rowWidth(panel, row, styles.spellDetails))
	end
	local nxt = part.talent
	if nxt then
		for _, row in ipairs(nxt.details) do consider(ui.rowWidth(panel, row, styles.spellDetails)) end
		for _, sentence in ipairs(body.nextSentences) do
			consider(math.min(measureStyled(panel, sentence, styles.spellText), ui.PROSE_WIDTH))
		end
	end
	return need
end

local function fitted(panel, text, style, width)
	if measureStyled(panel, text, style) <= width then return style end
	local fit = {}
	for key, value in pairs(style) do fit[key] = value end
	repeat
		fit.size = fit.size - 1
	until fit.size <= MIN_STRIP_SIZE or measureStyled(panel, text, fit) <= width
	return fit
end

local function drawStrip(panel, model, y, color, styles)
	local values, captions = styles.spellValues, styles.spellCaptions
	local cells = stripCells(model)
	local cellWidth = (panel.width - 2 * pad(panel)) / #cells
	local captionOffset = math.max(CAPTION_OFFSET, values.size + 4)
	local height = math.max(STRIP_HEIGHT, captionOffset + captions.size + 8)
	for index, cell in ipairs(cells) do
		local x = pad(panel) + (index - 1) * cellWidth
		local valueColor = cell.implied and colors.caption or TITLE_COLOR
		local power = cell == model.cost and POWER_COLORS[model.power]
		if power then
			valueColor = { power[1] * .45 + .55, power[2] * .45 + .55, power[3] * .45 + .55 }
		end
		local cap = util.upper(cell[2])
		styledAt(panel, cell[1], x, y, cellWidth, fitted(panel, cell[1], values, cellWidth - 4), valueColor, "CENTER")
		styledAt(panel, cap, x, y + captionOffset, cellWidth, fitted(panel, cap, captions, cellWidth - 4),
			colors.caption, "CENTER")
		if index > 1 then
			local separator = ui.acquireTexture(panel)
			separator:SetPoint("TOPLEFT", panel, "TOPLEFT", ui.snap(panel, x), -ui.snap(panel, y + 2))
			separator:SetSize(ui.pixel(panel), height - 8)
			separator:SetVertexColor(color[1] * .6, color[2] * .6, color[3] * .6, .5)
		end
	end
	panel.rowTail = height - captionOffset - captions.size
	return y + height
end

local function hasBody(part, body)
	return #part.cells > 0 or #part.details > 0 or #part.requirements > 0 or #body.sentences > 0 or #leadRows(part) > 0
		or (part.hidden and #part.hidden > 0)
		or body.powerRows ~= nil or (body.nextSentences and #body.nextSentences > 0)
end

local function ruleAfter(panel, y, color)
	return ui.rule(panel, y, { color[1] * .7, color[2] * .7, color[3] * .7 },
		ui.sectionSpace(ui.RULE_SPACE, panel) - (panel.rowTail or 0))
end

local function drawBody(panel, part, body, y, color, styles, numberCode)
	if #part.cells > 0 then
		y = drawStrip(panel, part, y, color, styles) + 2
		panel.rowTail = panel.rowTail + 2
	end
	local hidden = part.hidden or {}
	local lead = leadRows(part)
	local detailed = #part.details > 0 or #part.requirements > 0 or #hidden > 0 or #lead > 0
	if detailed then
		if #part.cells > 0 then y = y + 2 end
		for _, row in ipairs(lead) do y = ui.drawRow(panel, row, y, styles[row.style], row.color, 0, 2) end
		y = ui.drawGroup(panel, part.requirements, y, styles.spellDetails, DETAIL_COLOR, 0, 2)
		y = ui.drawGroup(panel, part.details, y, styles.spellDetails, DETAIL_COLOR, 0, 2)
		for _, text in ipairs(hidden) do
			local style = styles.spellDetails
			y = y + ui.hiddenTextAt(panel, text, pad(panel), y, panel.width - 2 * pad(panel), style, REMAINING_COLOR) + 2
			panel.rowTail = math.floor(style.size * 1.15 + .5) - style.size + 2
		end
	end
	if #body.sentences > 0 then
		if #part.cells > 0 or detailed then y = ruleAfter(panel, y, color) end
		for _, sentence in ipairs(body.sentences) do
			y = ui.drawRow(panel, { left = colorNumbers(sentence, numberCode) }, y, styles.spellText, colors.description, 0, 5)
		end
	end
	if body.powerRows then
		if #part.cells > 0 or detailed or #body.sentences > 0 then y = ruleAfter(panel, y, color) end
		y = ui.drawGroup(panel, body.powerRows, y, styles.spellDetails, DETAIL_COLOR, 0, 2)
	end
	local talent = part.talent
	if talent and (#body.nextSentences > 0 or #talent.details > 0) then
		y = ui.caption(panel, y + ui.sectionSpace(4, panel), util.upper(L["Next Rank"]), styles.spellCaptions, colors.caption)
		y = ui.drawGroup(panel, talent.details, y, styles.spellDetails, DETAIL_COLOR, 0, 2)
		for _, sentence in ipairs(body.nextSentences) do
			y = ui.drawRow(panel, { left = colorNumbers(sentence, numberCode) }, y, styles.spellText, DETAIL_COLOR, 0, 5)
		end
	end
	return y
end

local function powerRows(part, numberCode, panel)
	local showPower, showRates = ns.showsDetail("spellPower", panel), ns.showsDetail("spellRates", panel)
	if not (showPower or showRates) or not ns.Locale.features.coefficients then return end
	local rows, rates
	if ns.hasData("coefficients") then
		rows, rates = ns.spellPowerRows(part, numberCode, ns.Game)
	elseif showRates and ns.SpellAmounts then
		rates = ns.SpellAmounts.rateRowsOf(part, ns.Game)
	end
	local list = showPower and rows or {}
	for _, row in ipairs(showRates and rates or {}) do list[#list + 1] = row end
	if #list > 0 then return list end
end

local function spellStyles()
	local styles = {}
	for _, element in ipairs(ns.ELEMENTS) do
		if element.tooltipType == "spell" or element.tooltipType == "shared" then
			styles[element.key] = ui.styleOf(element.key, "spell")
		end
	end
	return styles
end

local function spellView(panel, model, more)
	local styles = spellStyles()
	local school = ns.Palette.detectSchool(model.description, model.name, model.spellID)
	local numberCode = ns.Palette.numberCode(ns.Palette.school(school))
	local power = model.power and POWER_COLORS[model.power]
	local accent = ns.Palette.school(school) or power
	local color = accent or colors.neutral
	local function bodyOf(part)
		local nextSentences = {}
		if part.talent then
			for _, text in ipairs(part.talent.description) do
				for _, sentence in ipairs(util.splitSentences(text)) do nextSentences[#nextSentences + 1] = sentence end
			end
		end
		return { sentences = sentencesOf(part), powerRows = powerRows(part, numberCode, panel), nextSentences = nextSentences }
	end

	local sections = {}
	local body = bodyOf(model)
	if hasBody(model, body) then
		sections[#sections + 1] = { separator = { divider = ui.GOLD_RULE }, kind = "custom",
			measure = function(p) return bodyWidth(p, model, body, styles) end,
			draw = function(p, y) return drawBody(p, model, body, y, color, styles, numberCode) end }
	end
	local nested = model.nested
	if nested and nested.name then
		local nestedBody = bodyOf(nested)
		local titleStyle = nestedTitleStyle(styles.spellTitle)
		sections[#sections + 1] = { separator = { divider = ui.GOLD_RULE }, kind = "custom",
			measure = function(p)
				return math.max(measureStyled(p, nested.name, titleStyle), bodyWidth(p, nested, nestedBody, styles))
			end,
			draw = function(p, y)
				y = y + styledAt(p, nested.name, pad(panel), y, p.width - 2 * pad(panel), titleStyle, TITLE_COLOR) + 6
				return drawBody(p, nested, nestedBody, y, color, styles, numberCode)
			end }
	end
	if model.created then sections[#sections + 1] = ui.createdItem.section(model.created, #sections > 0 and 6 or 0) end
	for _, part in ipairs({ model, nested }) do
		if part and part.reagents then
			local rows = {}
			for index, reagent in ipairs(part.reagents) do
				rows[index] = { left = reagent.name, right = reagent.count > 1 and tostring(reagent.count) or "",
					color = reagent.missing and UNMET_COLOR or nil }
			end
			sections[#sections + 1] = { separator = { caption = util.upper(L["Reagents"]), style = styles.spellCaptions,
				before = 4 }, kind = "rows", rows = rows, style = styles.spellDetails, color = DETAIL_COLOR, gap = 2 }
		end
	end
	if more then more(sections, color) end
	local extras = ui.withID(panel, model.extras, L["Spell ID: %s"], model.spellID)
	if #extras > 0 then
		sections[#sections + 1] = { separator = #sections > 0 and { rule = EXTRAS_RULE } or { space = 12 },
			kind = "rows", rows = extras, style = styles.extras, color = ui.EXTRA_COLOR, gap = 2, wrap = true }
	end
	local header = {
		{ text = model.name, style = styles.spellTitle, color = TITLE_COLOR, gap = 4 },
		{ badges = badges(model, school), style = styles.spellBadges, before = 1, gap = 4 },
	}
	return {
		tooltipType = "spell",
		color = color,
		tint = accent,
		gradient = ns.Palette.gradient(school),
		strength = SPELL_TINT,
		icon = ns.option("iconSpells") and model.icon or nil,
		iconSize = ICON_SIZE,
		header = header,
		sections = sections,
	}
end

local function renderSpell(panel, tooltip, model)
	ui.renderView(panel, tooltip, spellView(panel, model))
end
ui.spellView = spellView

ui.spellModel = function(fields)
	local model = newModel(fields.icon)
	for key, value in pairs(fields) do model[key] = value end
	for _, field in ipairs({ "cost", "cast", "cooldown", "range" }) do
		if model[field] then model.cells[#model.cells + 1] = model[field] end
	end
	return model
end

local function details(model, context)
	local school = ns.Palette.detectSchool(model.description, model.name, model.spellID)
	local numberCode = ns.Palette.numberCode(ns.Palette.school(school))
	local rows = {}
	for _, row in ipairs(powerRows(model, numberCode, context) or {}) do rows[#rows + 1] = row end
	local nested = model.nested
	local nestedRows = nested and nested.name and powerRows(nested, numberCode, context)
	if nestedRows then
		rows[#rows + 1] = { left = nested.name, right = "", color = TITLE_COLOR }
		for _, row in ipairs(nestedRows) do rows[#rows + 1] = row end
	end
	rows[#rows + 1] = ui.idRow(context, L["Spell ID: %s"], model.spellID)
	return rows
end

descriptor.read = readSpell
descriptor.render = renderSpell
descriptor.key = spellKey
descriptor.option = "spellPanels"
descriptor.details = details
descriptor.detailKeys = { "spellPower", "spellRates", "showIDs" }
ui.defineTooltipType(SPELL, descriptor)
