-- Native item wording when Pretty panel isn't shown for items.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local util = ns.util
local isSecret = util.isSecret
local probe = ns.Profiler.probe
local itemWording = ns.TooltipData.itemWording
ns.ItemLite = {}
local registered = false

local activeLinesByTooltip = setmetatable({}, { __mode = "k" })
local hookedTooltips = setmetatable({}, { __mode = "k" })

local function wordingShown()
	if not ns.option("enabled") or ns.originalKeyDown() then return "original" end
	return ns.option("liteWording") and "lite" or "original"
end

local function showWording(tooltip, wording, relayout)
	if not util.canModify(tooltip) then return end
	local rows = activeLinesByTooltip[tooltip]
	if not rows then return end
	for _, row in ipairs(rows) do
		if not util.canModify(row.fontString) then return end
		local ok = pcall(row.fontString.SetText, row.fontString, row[wording] or row.original)
		if not ok then return end
		if row.lines > 1 and row.fontString.SetWordWrap then pcall(row.fontString.SetWordWrap, row.fontString, true) end
	end
	if relayout and tooltip.Show then tooltip:Show() end
end

local function onItemShown(tooltip, data)
	if not ns.option("enabled") or not util.canModify(tooltip) then return end
	if isSecret(data) or type(data) ~= "table" then return end
	local lines = data.lines
	if isSecret(lines) or type(lines) ~= "table" then return end

	if not hookedTooltips[tooltip] and tooltip.HookScript then
		local function forget(cleared) activeLinesByTooltip[cleared] = nil end
		tooltip:HookScript("OnHide", probe("wording OnHide", forget))
		tooltip:HookScript("OnTooltipCleared", probe("wording OnTooltipCleared", forget))
		hookedTooltips[tooltip] = true
	end

	local info = util.call(tooltip.GetProcessingTooltipInfo, tooltip)
	local append = type(info) == "table" and util.readable(info.append)
	local rows = (append and activeLinesByTooltip[tooltip]) or {}
	for _, line in ipairs(lines) do
		if isSecret(line) or type(line) ~= "table" or isSecret(line.lineIndex) then return end
		if line.lineIndex ~= nil and type(line.lineIndex) ~= "number" then return end
		local wording = line.lineIndex and itemWording(line)
		local fontString = wording and tooltip.GetLeftLine and tooltip:GetLeftLine(line.lineIndex)
		if fontString then
			rows[#rows + 1] = { fontString = fontString, original = line.leftText,
				lite = wording.lite, lines = wording.lines }
		end
	end
	activeLinesByTooltip[tooltip] = #rows > 0 and rows or nil
	showWording(tooltip, wordingShown(), false)
end

function ns.ItemLite.register()
	if registered then return end
	if not ns.Locale.supported or not (ns.Processor.available()
		and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item) then return end
	registered = true
	ns.Processor.onData("wording", Enum.TooltipDataType.Item, function(tooltip, data)
		if not ns.option("enabled") or ns.restyles("itemPanels") then
			if not isSecret(tooltip) and (type(tooltip) == "table" or type(tooltip) == "userdata") then
				activeLinesByTooltip[tooltip] = nil
			end
			return
		end
		onItemShown(tooltip, data)
	end)
	ns.Processor.onKey("wording", function(key)
		if not ns.option("enabled") or ns.restyles("itemPanels") or not ns.isOriginalKey(key) then return end
		local wording = wordingShown()
		for tooltip in pairs(activeLinesByTooltip) do
			if util.canModify(tooltip) and tooltip:IsShown()
				and util.call(tooltip.IsTooltipType, tooltip, Enum.TooltipDataType.Item) then
				showWording(tooltip, wording, true)
			end
		end
	end)
end
