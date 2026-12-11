-- Flight map nodes as a panel: destination name, zone badge, current indicator, and cost.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local ui = ns.ui
if not (ui and ui.renderView) then return end

local util = ns.util
local tooltipData = ns.TooltipData
local colors = ns.Palette.roles
local trim = util.trim
local TAXI = "taxi"
local EXTRAS_RULE = { .50, .50, .54 }
local PRICE_LABEL = { .88, .78, .60 }
local HERE_COLOR = { .45, .85, .45 }
local COPPER = { gold = 10000, silver = 100, copper = 1 }

local function copperOf(text)
	local total, found = 0, false
	for amount, coin in text:gmatch("(%d+)%s*|A:coin%-(%a+)") do
		if COPPER[coin:lower()] then total, found = total + tonumber(amount) * COPPER[coin:lower()], true end
	end
	for amount, coin in text:gmatch("(%d+)%s*|TInterface\\MoneyFrame\\UI%-(%a+)Icon") do
		if COPPER[coin:lower()] then total, found = total + tonumber(amount) * COPPER[coin:lower()], true end
	end
	return found and total or nil
end

local function taxiKey(tooltip)
	local parts = {}
	local n = tooltip.NumLines and tooltip:NumLines() or 0
	for index = 1, n do
		local font = tooltip.GetLeftLine and tooltip:GetLeftLine(index)
		local text = font and util.safeText(font:GetText())
		if not text then return end
		parts[#parts + 1] = text
	end
	return table.concat(parts, "\n")
end

local function readTaxi(tooltip)
	local rows = tooltipData.appendedRows(tooltip, {})
	if not rows or #rows == 0 then return end
	local first = trim(util.plainText(rows[1].left))
	if first == "" then return end
	local name, zone = first:match("^(.-),%s*(.+)$")
	local model = { name = name or first, zone = zone, extras = {} }
	local here = type(TAXINODEYOUAREHERE) == "string" and TAXINODEYOUAREHERE or "You are here"
	local addExtra = tooltipData.extrasAdder(model.extras)
	for index = 2, #rows do
		local row = rows[index]
		local copper = copperOf(row.left)
		if copper and not model.cost then
			model.cost = copper
		elseif trim(util.plainText(row.left)) == here then
			model.current = true
		else
			addExtra(row)
		end
	end
	return model
end

local function taxiView(model)
	local bdg = {}
	if model.zone then bdg[1] = { model.zone, colors.caption } end
	if model.current then bdg[#bdg + 1] = { ns.L["You are here"], HERE_COLOR } end
	local header = { { text = model.name, style = ui.styleOf("objectTitle", "taxi"), color = colors.title, gap = 4 } }
	if #bdg > 0 then header[2] = { badges = bdg, style = ui.styleOf("objectKind", "taxi"), before = 1, gap = 4 } end
	local sections = {}
	if #model.extras > 0 then
		sections[1] = { separator = { rule = EXTRAS_RULE, before = 8 }, kind = "rows", rows = model.extras,
			style = ui.styleOf("extras", "taxi"), color = ui.EXTRA_COLOR, gap = 2, wrap = true }
	end
	local footer = model.cost and { rows = { { left = ns.L["Cost"], right = ui.formatMoney(model.cost) } },
		style = ui.styleOf("objectPrices", "taxi"), color = PRICE_LABEL, gap = 4 }
	return { tooltipType = "object", color = colors.neutral, header = header, sections = sections,
		footer = footer, minWidth = 0 }
end

local function renderTaxi(panel, tooltip, model)
	ui.renderView(panel, tooltip, taxiView(model))
end

ui.taxiModel = function(fields)
	fields.extras = fields.extras or {}
	return fields
end
ui.defineTooltipType(TAXI, { read = readTaxi, render = renderTaxi, key = taxiKey, option = "taxiPanels", linesOnly = true })

local hooked = false
local function hookTaxi()
	if hooked or not hooksecurefunc or type(rawget(_G, "TaxiNodeOnButtonEnter")) ~= "function" then return end
	hooked = true
	hooksecurefunc("TaxiNodeOnButtonEnter", ui.probe("flight path enter", function()
		if not ns.option("enabled") or ns.suspended then return end
		local gt = rawget(_G, "GameTooltip")
		if ns.Hooks and util.canModify(gt) and gt:IsShown() and gt:NumLines() > 0 then
			ns.Hooks.renderLines(gt, TAXI)
		end
	end))
end
hookTaxi()
if not hooked and CreateFrame then
	local waiter = CreateFrame("Frame")
	waiter:RegisterEvent("ADDON_LOADED")
	waiter:SetScript("OnEvent", function(self)
		hookTaxi()
		if hooked then self:UnregisterEvent("ADDON_LOADED") end
	end)
end
