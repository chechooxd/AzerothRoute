-- Native tooltip visibility, fade parking, and input restoration while Pretty panels own size & placement.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local ui = ns.ui
if not ui then return end

local util = ns.util
local isSecret = util.isSecret
local panels, probe = ui.panels, ui.probe
local native = {}
ns.Native = native

local function suppressChildMouse(tooltip, panel)
	if tooltip ~= rawget(_G, "ItemRefTooltip") or not (panel.nativeAlpha and panel:IsShown()) then return end
	if not util.canModify(tooltip) then return end
	local ok, children = pcall(function() return { tooltip:GetChildren() } end)
	if not ok or type(children) ~= "table" then return end
	local close = util.readable(tooltip.CloseButton) or util.readable(rawget(_G, "ItemRefCloseButton"))
	for _, child in ipairs(children) do
		if child ~= close and util.canModify(child) and util.call(child.IsMouseEnabled, child) == true
			and child.EnableMouse and pcall(child.EnableMouse, child, false) then
			panel.nativeMouse = panel.nativeMouse or {}
			panel.nativeMouse[child] = true
		end
	end
end

local function restoreChildMouse(panel)
	local saved = panel.nativeMouse
	panel.nativeMouse = nil
	for child in pairs(saved or {}) do
		if util.canModify(child) and child.EnableMouse then pcall(child.EnableMouse, child, true) end
	end
end

local function showsDataType(tooltip, panel)
	if not util.canModify(tooltip) then return false end
	if not panel.dataType then return false end
	if panel.data and panel.data.fromLines then return true end
	local tooltipType = ns.TooltipTypes[panel.dataType]
	local dataType = tooltipType and tooltipType.claims or panel.dataType
	return util.call(tooltip.IsTooltipType, tooltip, dataType) == true
end

local function followParent(tooltip, panel)
	local parent = util.readable(util.call(tooltip.GetParent, tooltip))
	if panel.host and panel.host.SetShown then
		panel.host:SetShown(not (parent and util.call(parent.IsVisible, parent) == false))
	end
end

local function hiddenByParent(tooltip)
	return util.call(tooltip.IsShown, tooltip) == true
end

local PARKED = -10000

local function park(tooltip, panel)
	if panel.parked then return true end
	local clamped = util.call(tooltip.IsClampedToScreen, tooltip)
	local points = util.framePoints(tooltip)
	if type(clamped) ~= "boolean" or not points or #points == 0 then return false end
	panel.parked = { clamped = clamped, points = points }
	return pcall(function()
		if clamped and tooltip.SetClampedToScreen then tooltip:SetClampedToScreen(false) end
		tooltip:ClearAllPoints()
		tooltip:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", PARKED, PARKED)
	end)
end

local function isParkedPoint(point)
	return point[1] == "TOPRIGHT" and point[3] == "BOTTOMLEFT"
		and point[4] < PARKED / 2 and point[5] < PARKED / 2
end

local function cancelFade(panel)
	panel.fade = nil
	panel:SetAlpha(1)
end

local function unpark(tooltip)
	local panel = panels[tooltip]
	local parked = panel and panel.parked
	if panel then cancelFade(panel) end
	if not parked or not util.canModify(tooltip) then return end
	local points = util.framePoints(tooltip)
	if not points then return end
	local kept = {}
	for _, point in ipairs(points) do
		if not isParkedPoint(point) then kept[#kept + 1] = point end
	end
	if #kept < #points then
		if #kept == 0 then kept = parked.points end
		local restored = pcall(function()
			tooltip:ClearAllPoints()
			for _, anchor in ipairs(kept) do tooltip:SetPoint(unpack(anchor)) end
		end)
		if not restored then return end
	end
	panel.parked = nil
	if parked.clamped and tooltip.SetClampedToScreen then pcall(tooltip.SetClampedToScreen, tooltip, true) end
	pcall(ui.alignPanel, panel, tooltip)
end

local function fadeOut(tooltip)
	if not util.canModify(tooltip) then return end
	local panel = panels[tooltip]
	if not (panel and panel:IsShown() and panel.nativeAlpha and util.call(tooltip.IsShown, tooltip)) then return end
	if panel.fade then return end
	local delay, duration = ns.fadeTiming()
	if tooltip ~= rawget(_G, "GameTooltip") or ui.isComparison(tooltip) or not ns.option("fadeTooltips") or delay + duration == 0
		or not ui.pinPanel(panel) or not park(tooltip, panel) then
		panel:Hide()
		park(tooltip, panel)
		return
	end
	panel.fade = { elapsed = 0, delay = delay, duration = duration }
	panel.refreshToken = (panel.refreshToken or 0) + 1
	panel.restorePending, panel.contentPending = false, nil
	panel.comparisonPending, panel.comparisonFitPending = nil, nil
end
fadeOut = probe("fade out", fadeOut)

local function restoreNative(tooltip)
	if isSecret(tooltip) or not tooltip then return end
	local panel = panels[tooltip]
	if not panel then return end
	cancelFade(panel)
	if ns.Placement and ns.Placement.release then ns.Placement.release(tooltip, panel) end
	panel.contentPending = nil
	panel.comparisonPending, panel.comparisonAnchorPending = nil, nil
	panel.comparisonFitPending = nil
	panel.restorePending = false
	panel:Hide()
	if ns.Placement and ns.Placement.hidden then ns.Placement.hidden(tooltip) end
	if panel.nativeAlpha and util.canModify(tooltip) then
		tooltip:SetAlpha(panel.nativeAlpha)
		panel.nativeAlpha = nil
	end
	restoreChildMouse(panel)
end

local function updateFade(tooltip, panel, elapsed)
	local fade = panel.fade
	if not fade then return false end
	followParent(tooltip, panel)
	if panel.host and not panel.host:IsShown() then
		restoreNative(tooltip)
		return true
	end
	fade.elapsed = fade.elapsed + elapsed
	if fade.elapsed >= fade.delay + fade.duration then
		restoreNative(tooltip)
		return true
	end
	if fade.elapsed > fade.delay then
		panel:SetAlpha(1 - (fade.elapsed - fade.delay) / fade.duration)
	end
	return true
end

native.cancelFade = cancelFade
native.updateFade = updateFade
native.suppressChildMouse = suppressChildMouse
native.restoreNative = restoreNative
native.fadeOut = fadeOut
native.unpark = unpark
native.followParent = followParent
native.hiddenByParent = hiddenByParent
native.isParked = function(tooltip)
	local panel = panels[tooltip]
	return panel ~= nil and panel.parked ~= nil
end
native.showsDataType = showsDataType
