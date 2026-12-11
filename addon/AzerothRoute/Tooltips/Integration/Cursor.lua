-- Cursor-following anchor and Hide in Combat tooltip behavior.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
ns.Cursor = {}
local util = ns.util
local probe = ns.Profiler.probe
local registered = false

local OFFSET = 16
local placing = false
local wasClamped
local tracker
local trackedX, trackedY, anchoredPoint, anchoredHeight, anchoredX, anchoredY

local function gtFrame()
	return rawget(_G, "GameTooltip")
end

local function inCombatLockdown()
	return InCombatLockdown and InCombatLockdown() == true or false
end

local function unclamp()
	local gt = gtFrame()
	if wasClamped ~= nil or not gt or not gt.IsClampedToScreen then return end
	local clamped = util.call(gt.IsClampedToScreen, gt)
	if type(clamped) ~= "boolean" then return end
	if gt.SetClampedToScreen and pcall(gt.SetClampedToScreen, gt, false) then wasClamped = clamped end
end

local function reclamp()
	local gt = gtFrame()
	if wasClamped == nil or not util.canModify(gt) or not gt.SetClampedToScreen then return end
	if pcall(gt.SetClampedToScreen, gt, wasClamped) then wasClamped = nil end
end

local function snap(region, value)
	return ns.ui and ns.ui.snap and ns.ui.snap(region, value) or value
end

local function moveTracker()
	if not GetCursorPosition then return false end
	local x, y = GetCursorPosition()
	local scale = util.number(UIParent:GetEffectiveScale())
	x, y = util.number(x), util.number(y)
	if not (x and y and scale and scale > 0) then return false end
	if x == trackedX and y == trackedY then return true end
	trackedX, trackedY = x, y
	tracker:ClearAllPoints()
	tracker:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", snap(UIParent, x / scale), snap(UIParent, y / scale))
	return true
end

local function place()
	local gt = gtFrame()
	if not util.canModify(gt) then return false end
	local panel = ns.ui and ns.ui.shownPanel(gt)
	local point, height, scale, panelScale = "BOTTOMLEFT", 0, nil, nil
	if panel then
		scale = util.number(gt:GetEffectiveScale())
		local panelHeight = util.number(panel:GetHeight())
		panelScale = util.number(panel:GetEffectiveScale())
		if not (scale and scale > 0 and panelHeight and panelScale and panelScale > 0) then return false end
		point, height = "TOPLEFT", panelHeight * panelScale / scale
		unclamp()
	else
		reclamp()
	end
	local offsetX, offsetY = ns.cursorOffset()
	local pixel = ns.ui and ns.ui.pixel and ns.ui.pixel(gt) or 1
	local x, y = snap(gt, OFFSET + offsetX * pixel), snap(gt, OFFSET + offsetY * pixel + height)
	if anchoredPoint == point and anchoredHeight and math.abs(height - anchoredHeight) < .01
		and x == anchoredX and y == anchoredY then
		return true
	end
	placing = true
	local ok = pcall(function()
		gt:ClearAllPoints()
		gt:SetPoint(point, tracker, "BOTTOMLEFT", x, y)
	end)
	placing = false
	if not ok then
		anchoredPoint, anchoredHeight = nil, nil
		return false
	end
	anchoredPoint, anchoredHeight, anchoredX, anchoredY = point, height, x, y
	if panel then
		local aligned, moved = pcall(ns.ui.alignPanel, panel, gt, true)
		if not (aligned and moved) and scale and panelScale then
			local ratio = scale / panelScale
			pcall(function()
				panel:ClearAllPoints()
				panel:SetPoint("TOPLEFT", tracker, "BOTTOMLEFT", snap(panel, x * ratio), snap(panel, y * ratio))
			end)
		end
	end
	return true
end

function ns.Cursor.register()
	if registered then return end
	local TYPES = Enum and Enum.TooltipDataType
	local gt = gtFrame()
	if not (ns.Processor.available() and TYPES and ns.TOOLTIP_TYPES and type(gt) == "table") then return end
	registered = true
	tracker = CreateFrame("Frame", nil, UIParent)
	if tracker.SetRoundLayoutToNearestPixel then tracker:SetRoundLayoutToNearestPixel(true) end
	tracker:SetSize(1, 1)
	tracker:Hide()
	local follower = tracker
	local function forgetPlacement()
		trackedX, trackedY, anchoredPoint, anchoredHeight, anchoredX, anchoredY = nil, nil, nil, nil, nil, nil
	end

	local defaultAnchored = false
	local cursorKey, originalPoints
	local function stop()
		follower:Hide()
		forgetPlacement()
		reclamp()
		cursorKey, originalPoints = nil, nil
	end
	local function parked()
		return ns.Native ~= nil and ns.Native.isParked(gt)
	end
	local function restoreAnchor(keepPanel)
		follower:Hide()
		forgetPlacement()
		if not util.canModify(gt) then return end
		if parked() then
			originalPoints = nil
			return
		end
		reclamp()
		if not originalPoints then return end
		local panel = ns.ui and ns.ui.shownPanel(gt)
		local hiding = not util.call(gt.IsShown, gt)
		local pin = panel and (hiding or keepPanel)
		local left, top
		if pin then left, top = util.number(panel:GetLeft()), util.number(panel:GetTop()) end
		local points = originalPoints
		local ok = pcall(function()
			gt:ClearAllPoints()
			for _, point in ipairs(points) do gt:SetPoint(unpack(point)) end
		end)
		if pin then pcall(ns.ui.pinPanel, panel, left, top) end
		if not ok then return end
		originalPoints = nil
		if panel and not hiding and not keepPanel then pcall(ns.ui.alignPanel, panel, gt) end
	end
	local function refresh(allowHidden)
		if not util.canModify(gt) or parked() then follower:Hide(); return end
		local follows = ns.option("enabled") and not ns.suspended
			and (allowHidden or util.call(gt.IsShown, gt))
			and defaultAnchored and cursorKey and ns.option(cursorKey)
			and not (ns.option("cursorDisableInCombat") and inCombatLockdown())
		if follows then
			if not follower:IsShown() and not originalPoints then
				originalPoints = util.framePoints(gt)
				if not originalPoints or #originalPoints == 0 then return end
			end
			follower:Show()
			if not (moveTracker() and place()) then restoreAnchor() end
		elseif follower:IsShown() then
			restoreAnchor()
		end
	end
	follower:SetScript("OnUpdate", probe("cursor follow", function() refresh() end))

	local inCombat = inCombatLockdown()
	local function hideForCombat()
		if not (ns.option("enabled") and inCombat and ns.option("hideInCombat")) or not util.canModify(gt) then return end
		if util.call(gt.IsShown, gt) then pcall(gt.Hide, gt) end
	end
	if gt.HookScript then gt:HookScript("OnShow", probe("combat OnShow", hideForCombat)) end

	follower:RegisterEvent("PLAYER_REGEN_DISABLED")
	follower:RegisterEvent("PLAYER_REGEN_ENABLED")
	follower:SetScript("OnEvent", probe("cursor combat", function(_, event)
		inCombat = event == "PLAYER_REGEN_DISABLED"
		hideForCombat()
		refresh()
	end))

	if hooksecurefunc then
		if gt.SetOwner then
			hooksecurefunc(gt, "SetOwner", probe("cursor SetOwner", function()
				defaultAnchored = false
				stop()
			end))
		end
		if type(rawget(_G, "GameTooltip_SetDefaultAnchor")) == "function" then
			hooksecurefunc("GameTooltip_SetDefaultAnchor", probe("cursor SetDefaultAnchor", function(tooltip)
				if tooltip == gt then defaultAnchored = true end
			end))
		end
		if gt.SetPoint then
			hooksecurefunc(gt, "SetPoint", probe("cursor SetPoint", function()
				if follower:IsShown() and not placing then
					anchoredHeight = nil
					refresh()
				end
			end))
		end
		if gt.FadeOut then
			hooksecurefunc(gt, "FadeOut", probe("cursor FadeOut", function(self)
				if util.canModify(self) and follower:IsShown() then restoreAnchor(true) end
			end))
		end
	end

	if gt.HookScript then
		gt:HookScript("OnTooltipCleared", probe("cursor OnTooltipCleared", function()
			restoreAnchor(true)
			stop()
		end))
		gt:HookScript("OnHide", probe("cursor OnHide", stop))
	end

	for _, tooltipType in ipairs(ns.TOOLTIP_TYPES) do
		for _, typeName in ipairs(tooltipType.types) do
			local dataType = TYPES[typeName]
			if dataType then
				ns.Processor.onData("cursor", dataType, function(tooltip)
					if tooltip == gt then
						cursorKey = tooltipType.cursor
						refresh(true)
					end
				end)
			end
		end
	end
end
