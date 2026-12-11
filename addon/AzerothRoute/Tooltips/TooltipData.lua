-- AzerothRoute Pretty Tooltips — shared tooltip data parsing and AzerothRoute line owner filtering.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local util = ns.util
local isSecret, safeText = util.isSecret, util.safeText
local EXTRA_COLOR = ns.Palette.roles.extras
local tooltipData = {}
ns.TooltipData = tooltipData

local function add(list, left, right)
	list[#list + 1] = { left = left, right = right }
end

local function quietColor(r, g, b)
	if isSecret(r) or isSecret(g) or isSecret(b)
		or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number"
		or (r > .9 and g > .9 and b > .9) then
		return EXTRA_COLOR
	end
	return { r * .85, g * .85, b * .85 }
end

local function colorOf(color)
	if isSecret(color) or type(color) ~= "table" then return EXTRA_COLOR end
	return quietColor(color.r, color.g, color.b)
end

local function isRed(color)
	if isSecret(color) or type(color) ~= "table" then return nil end
	local r, g = color.r, color.g
	if isSecret(r) or isSecret(g) or type(r) ~= "number" or type(g) ~= "number" then
		return nil
	end
	return r > .9 and g < .3
end

local function isGrey(color)
	local rgb = util.rgb(color)
	if not rgb then return nil end
	local r, g, b = rgb[1], rgb[2], rgb[3]
	return r < .7 and math.abs(r - g) < .06 and math.abs(g - b) < .06
end

local function requirementMet(text, color, game)
	local fmt = type(_G.ITEM_MIN_LEVEL) == "string" and _G.ITEM_MIN_LEVEL or nil
	local level = fmt and tonumber((util.unformat(text, fmt)))
	if level then
		local playerLevel = game.playerLevel()
		if playerLevel then return playerLevel >= tonumber(level) end
	end
	return isRed(color) == false
end

local function appendedRows(tooltip, lineIndices, skipOwners)
	local rows = {}
	local name = tooltip:GetName()
	local n = util.number(tooltip.NumLines and tooltip:NumLines()) or 0
	local lineOwnerFn = skipOwners and _ar and _ar.Hooks and _ar.Hooks.LineOwner
	for index = 1, n do
		local owner = lineOwnerFn and lineOwnerFn(tooltip, index)
		if not lineIndices[index] and not (owner and skipOwners[owner]) then
			local leftFont = (tooltip.GetLeftLine and tooltip:GetLeftLine(index)) or (name and rawget(_G, name .. "TextLeft" .. index))
			local rightFont = (tooltip.GetRightLine and tooltip:GetRightLine(index)) or (name and rawget(_G, name .. "TextRight" .. index))
			if (leftFont and not util.canModify(leftFont)) or (rightFont and not util.canModify(rightFont)) then return end
			local left, right = "", ""
			if leftFont then left = safeText(leftFont:GetText()) end
			if rightFont then right = safeText(rightFont:GetText()) end
			if not left or not right then return end
			local lr, lg, lb = 1, 1, 1
			if leftFont and leftFont.GetTextColor then
				local r, g, b = leftFont:GetTextColor()
				if type(r) == "number" then lr, lg, lb = r, g, b end
			end
			local rcol
			if rightFont and rightFont.GetTextColor then
				local rr, rg, rb = rightFont:GetTextColor()
				if type(rr) == "number" then rcol = quietColor(rr, rg, rb) end
			end
			rows[#rows + 1] = {
				left = left,
				right = right,
				color = leftFont and quietColor(lr, lg, lb) or EXTRA_COLOR,
				textColor = leftFont and { lr, lg, lb },
				rightColor = rcol,
			}
		end
	end
	return rows
end

local function isBlank(row)
	return util.trim(util.plainText(row.left or "")) == "" and util.trim(util.plainText(row.right or "")) == ""
end

local function extrasAdder(extras)
	local gap = false
	return function(row)
		if isBlank(row) then
			gap = #extras > 0
			return
		end
		if gap and not extras[#extras].blank then extras[#extras + 1] = { left = "", right = "", blank = true } end
		gap = false
		extras[#extras + 1] = row
	end
end

local function addExtras(extras, rows)
	local adder = extrasAdder(extras)
	for _, row in ipairs(rows) do adder(row) end
end

local function nested(data)
	local block = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.NestedBlock
	if not block then return end
	local types = Enum and Enum.TooltipDataType
	if not types then return end
	for index, line in ipairs(data.lines) do
		if isSecret(line) or type(line) ~= "table" or isSecret(line.type) then return end
		if line.type == block then
			local id, kind = line.tooltipID, line.tooltipType
			if isSecret(id) or isSecret(kind) or type(id) ~= "number"
				or (kind ~= types.Spell and kind ~= types.Item) then
				return
			end
			local lines = {}
			for after = index + 1, #data.lines do lines[#lines + 1] = data.lines[after] end
			return { type = kind, id = id, lines = lines }
		end
	end
end

tooltipData.add = add
function tooltipData.inactiveColor(_color) end

local wordings, wordingCount, wordingVersion, wordingColors, wordingMarkers = {}, 0
local WORDING_LIMIT = 512
local function itemWording(line)
	if isSecret(line) or type(line) ~= "table" then return end
	local text, right = line.leftText, line.rightText
	if isSecret(text) or type(text) ~= "string" or isSecret(right) or right or isSecret(line.type) then return end
	local procType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemSpellTriggerOnProc
	local proc = procType ~= nil and line.type == procType
	local version, colors, markers = ns.settingsVersion or 0, ns.option("statColors"), ns.option("statMarkers")
	if version ~= wordingVersion or colors ~= wordingColors or markers ~= wordingMarkers then
		wordings, wordingCount = {}, 0
		wordingVersion, wordingColors, wordingMarkers = version, colors, markers
	end
	local inactive = tooltipData.inactiveColor(line.leftColor) ~= nil
	local key = ((proc and 1 or 0) + (inactive and 2 or 0)) .. text
	local cached = wordings[key]
	if cached ~= nil then return cached or nil end
	local wording = ns.Stats and ns.Stats.itemWording(text, proc, colors and not inactive, markers)
	if wordingCount >= WORDING_LIMIT then wordings, wordingCount = {}, 0 end
	wordings[key], wordingCount = wording or false, wordingCount + 1
	return wording
end

tooltipData.colorOf = colorOf
tooltipData.itemWording = itemWording
tooltipData.isRed = isRed
tooltipData.isGrey = isGrey
tooltipData.requirementMet = requirementMet
tooltipData.appendedRows = appendedRows
tooltipData.nested = nested
tooltipData.isBlank = isBlank
tooltipData.extrasAdder = extrasAdder
tooltipData.addExtras = addExtras
