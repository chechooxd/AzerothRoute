-- Tooltip lifecycle hooks: handover, 0.25s refresh, Alt/Shift modifier switching, comparison sync, enabled gate.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local ui = ns.ui
if not ui then return end
local placement = ns.Placement

local util = ns.util
local isSecret = util.isSecret
local TooltipTypes = ns.TooltipTypes
local panels, getPanel, isComparison = ui.panels, ui.getPanel, ui.isComparison
local probe, tally = ui.probe, ui.tally
local native = ns.Native
local restoreNative, showsDataType = native.restoreNative, native.showsDataType
local hooks = {}
ns.Hooks = hooks
local batchComparisons = false

local function showsOriginal(panel)
	local tooltipType = TooltipTypes[panel.dataType]
	return not ns.option("enabled") or ns.suspended or ns.originalKeyDown()
		or not (tooltipType and ns.restyles(tooltipType.option))
end

local function fingerprint(tooltip, data)
	if isSecret(data) or type(data) ~= "table" or isSecret(data.lines) then return end
	local parts = { ns.settingsVersion or 0, isComparison(tooltip) and 1 or 0,
		ns.detailsKeyDown() and 1 or 0 }
	local name = tooltip.GetName and tooltip:GetName()
	local n = tooltip.NumLines and tooltip:NumLines() or 0
	for index = 1, n do
		local left = tooltip.GetLeftLine and tooltip:GetLeftLine(index)
		local right = (tooltip.GetRightLine and tooltip:GetRightLine(index))
			or (name and rawget(_G, name .. "TextRight" .. index))
		for _, font in ipairs({ left, right }) do
			if font and font:IsShown() then
				local text = font:GetText()
				local r, g, b = font:GetTextColor()
				if isSecret(text) or isSecret(r) or isSecret(g) or isSecret(b)
					or (text ~= nil and type(text) ~= "string") or type(r) ~= "number"
					or type(g) ~= "number" or type(b) ~= "number" then return end
				parts[#parts + 1] = text or ""
				parts[#parts + 1] = r
				parts[#parts + 1] = g
				parts[#parts + 1] = b
			end
		end
	end
	for _, line in ipairs(data.lines or {}) do
		if isSecret(line) or type(line) ~= "table" or isSecret(line.price) then return end
		if line.price ~= nil and type(line.price) ~= "number" then return end
		if line.price then parts[#parts + 1] = line.price end
	end
	return table.concat(parts, "\031")
end
fingerprint = probe("fingerprint", fingerprint)

local function keyOf(tooltipType, tooltip, data)
	local ok, key = pcall(tooltipType.key, tooltip, data)
	if ok and not isSecret(key) then return key, true end
end

local function claimantOf(dataType, tooltip, data)
	for claimant, tooltipType in pairs(TooltipTypes) do
		if tooltipType.claims == dataType and ns.restyles(tooltipType.option) then
			local ok, claimed = pcall(tooltipType.claim, tooltip, data)
			if ok and claimed then return claimant end
		end
	end
	return dataType
end

local function update(tooltip, data, model)
	if not util.canModify(tooltip) or native.isParked(tooltip) then return end
	local panel = getPanel(tooltip)
	local tooltipType = TooltipTypes[panel.dataType]
	if showsOriginal(panel) or not tooltipType then restoreNative(tooltip); return end
	panel.nativeOnly = nil
	local ok = true
	if not model then ok, model = pcall(tooltipType.read, tooltip, data, ns.Game) end
	if not ok or not model then restoreNative(tooltip); return end
	if not panel.nativeAlpha then panel.nativeAlpha = util.number((util.call(tooltip.GetAlpha, tooltip))) or 1 end
	native.followParent(tooltip, panel)
	local rendered = pcall(tooltipType.render, panel, tooltip, model)
	if not rendered then restoreNative(tooltip); return end
	tally("placement from render")
	if placement and placement.refresh then placement.refresh(tooltip) end
	panel.data = data
	local key, valid = keyOf(tooltipType, tooltip, data)
	if not valid then restoreNative(tooltip); return end
	panel.key = key
	if Enum and Enum.TooltipDataType and panel.dataType == Enum.TooltipDataType.Item then
		panel.model, panel.modelDataType = model, panel.dataType
		panel.modelVersion, panel.modelDetailsShown = ns.settingsVersion or 0, ns.detailsKeyDown()
	else
		panel.model = nil
	end
	panel.renderedDataType = panel.dataType
	panel.lineCount = tooltip.NumLines and tooltip:NumLines() or 0
	panel.fingerprint = not tooltipType.alwaysRedraw and fingerprint(tooltip, data) or nil
	panel.elapsed = 0
	tooltip:SetAlpha(0)
	native.suppressChildMouse(tooltip, panel)
end
update = probe("update", update)

local function finishTooltip(tooltip, panel, data, token)
	if panel.fade then return end
	if not util.canModify(tooltip) or panel.refreshToken ~= token or not util.call(tooltip.IsShown, tooltip)
		or not showsDataType(tooltip, panel) then return end
	local pending = panel.contentPending
	panel.contentPending = nil
	local key, valid = keyOf(TooltipTypes[panel.dataType], tooltip, data)
	if valid and key == panel.key and panel.renderedDataType == panel.dataType and panel:IsShown()
		and panel.fingerprint and panel.fingerprint == fingerprint(tooltip, data) then
		panel.elapsed = 0
		tally("render skipped")
		if pending and placement and placement.owns(tooltip) then placement.shown(tooltip) end
		return
	end
	update(tooltip, data)
end
finishTooltip = probe("finish tooltip", finishTooltip)

local auctionHouseHooked, auctionLoadFrame
local function installAuctionHouseHook()
	if auctionHouseHooked then return true end
	local auction = util.readable(rawget(_G, "AuctionHouseUtil"))
	if type(auction) ~= "table" or type(auction.SetAuctionHouseTooltip) ~= "function" then return false end
	auctionHouseHooked = true
	hooksecurefunc(auction, "SetAuctionHouseTooltip", probe("auction content ready", function(owner)
		local tooltip = rawget(_G, "GameTooltip")
		if not util.canModify(tooltip) or not util.canModify(owner) then return end
		local panel = panels[tooltip]
		if not panel or panel.nativeOnly or panel.restorePending or not panel.data
			or not (Enum and Enum.TooltipDataType and panel.dataType == Enum.TooltipDataType.Item)
			or util.readable(util.call(tooltip.GetOwner, tooltip)) ~= owner then return end
		if not pcall(finishTooltip, tooltip, panel, panel.data, panel.refreshToken) then restoreNative(tooltip) end
	end))
	if auctionLoadFrame then
		auctionLoadFrame:UnregisterEvent("ADDON_LOADED")
		auctionLoadFrame:SetScript("OnEvent", nil)
	end
	return true
end

local function hasAuctionCompletion(tooltip)
	if not auctionHouseHooked or tooltip ~= rawget(_G, "GameTooltip") then return false end
	local owner = util.readable(util.call(tooltip.GetOwner, tooltip))
	local row = util.readable(rawget(_G, "AuctionHouseItemListLineMixin"))
	return util.canModify(owner) and type(row) == "table" and type(row.GetRowData) == "function"
		and util.readable(owner.GetRowData) == row.GetRowData
end

local function finishComparison(tooltip, panel, deferFit)
	if not panel.comparisonPending then return end
	if not util.canModify(tooltip) or native.isParked(tooltip) or panel.restorePending or not tooltip:IsShown()
		or not showsDataType(tooltip, panel) or showsOriginal(panel) then
		panel.comparisonPending = nil
		panel.comparisonFitPending = nil
		return
	end
	local key, valid = keyOf(TooltipTypes[panel.dataType], tooltip, panel.data)
	if valid and panel:IsShown() and panel.renderedDataType == panel.dataType and key == panel.key
		and panel.fingerprint and panel.fingerprint == util.call(fingerprint, tooltip, panel.data) then
		tally("render skipped")
	else
		if not pcall(update, tooltip, panel.data) then restoreNative(tooltip); return end
	end
	panel.comparisonPending = nil
	if panel:IsShown() then
		panel.elapsed = 0
		panel.comparisonFitPending = true
		if not deferFit and placement and placement.refresh then
			panel.comparisonFitPending = nil
			placement.refresh(tooltip)
		end
	end
end

local function finishComparisonAnchors()
	for tooltip, panel in pairs(panels) do
		if panel.comparisonAnchorPending and panel:IsShown() and util.canModify(tooltip) and isComparison(tooltip) then
			if placement and placement.finish then placement.finish(tooltip) end
		end
	end
end

local function installComparisonHooks()
	if batchComparisons or not ns.restyles("itemPanels") then return end
	local manager = rawget(_G, "TooltipComparisonManager")
	if isSecret(manager) or type(manager) ~= "table" or type(manager.SetItemTooltip) ~= "function"
		or type(manager.AnchorShoppingTooltips) ~= "function" then return end
	batchComparisons = true
	hooksecurefunc(manager, "SetItemTooltip", probe("comparison content ready", function(self, isPrimary)
		if not ns.option("enabled") or ns.suspended or not ns.restyles("itemPanels") then return end
		if isSecret(isPrimary) or type(isPrimary) ~= "boolean" then return end
		local owner = self.tooltip
		if not util.canModify(owner) then return end
		local tooltips = owner.shoppingTooltips
		if isSecret(tooltips) or type(tooltips) ~= "table" then return end
		local tooltip = tooltips[isPrimary and 1 or 2]
		if not util.canModify(tooltip) then return end
		local panel = panels[tooltip]
		if placement and placement.beginComparisons then placement.beginComparisons(owner) end
		if panel then finishComparison(tooltip, panel, true) end
	end))
	hooksecurefunc(manager, "AnchorShoppingTooltips", probe("comparison anchors ready", function(self)
		if not ns.option("enabled") or ns.suspended or not ns.restyles("itemPanels") then return end
		if placement and placement.finishComparisons then placement.finishComparisons(self.tooltip) end
	end))
end

function hooks.comparisonsBatched() return batchComparisons end

local restoreLater = probe("timer restore", function(tooltip, panel, token)
	if panel.refreshToken == token and panel.restorePending then
		restoreNative(tooltip)
	end
end)

local function scheduleRestore(tooltip)
	local panel = panels[tooltip]
	if not panel or panel.nativeOnly then return end
	if panel.fade then
		native.cancelFade(panel)
		panel:Hide()
	end
	if panel.data and panel.data.fromLines then panel.data = nil end
	panel.restorePending = true
	panel.contentPending = nil
	panel.refreshToken = (panel.refreshToken or 0) + 1
	local token = panel.refreshToken
	if C_Timer and C_Timer.After then
		C_Timer.After(0, function() restoreLater(tooltip, panel, token) end)
	end
end

local checkComparison = probe("timer comparison check", function(tooltip, panel)
	panel.comparisonCheckQueued = nil
	if panel.comparisonPending or panel.comparisonFitPending or (util.canModify(tooltip) and panel:IsShown()
		and panel.fingerprint and panel.fingerprint ~= util.call(fingerprint, tooltip, panel.data)) then
		panel.comparisonPending = true
		finishComparison(tooltip, panel)
		panel.comparisonAnchorPending = true
		if placement and placement.owns(tooltip) then
			placement.finish(tooltip)
		else
			finishComparisonAnchors()
		end
	end
end)

local displayTooltips = setmetatable({}, { __mode = "k" })
local probing = setmetatable({}, { __mode = "k" })
ns.skippedTooltips = {}

local function isDisplayTooltip(tooltip)
	return displayTooltips[tooltip] or panels[tooltip] or tooltip == rawget(_G, "GameTooltip")
		or tooltip == rawget(_G, "ItemRefTooltip") or isComparison(tooltip)
end

local onTooltipData
local function onTooltipDataUnknown(dataType, tooltip, data)
	local queued = probing[tooltip]
	probing[tooltip] = { dataType, data }
	if queued or not (C_Timer and C_Timer.After) then return end
	C_Timer.After(0, function()
		local fill = probing[tooltip]
		probing[tooltip] = nil
		if util.canModify(tooltip) and util.call(tooltip.IsShown, tooltip) == true
			and (util.number(util.call(tooltip.GetNumPoints, tooltip)) or 0) > 0 then
			displayTooltips[tooltip] = true
			onTooltipData(fill[1], tooltip, fill[2])
		else
			local name = util.call(tooltip.GetName, tooltip)
			name = type(name) == "string" and name or "<unnamed>"
			ns.skippedTooltips[name] = (ns.skippedTooltips[name] or 0) + 1
		end
	end)
end

function onTooltipData(dataType, tooltip, data)
	if not util.canModify(tooltip) then return end
	if not ns.option("enabled") or ns.suspended then
		restoreNative(tooltip)
		return
	end
	if not isDisplayTooltip(tooltip) then return onTooltipDataUnknown(dataType, tooltip, data) end
	if isSecret(data) or type(data) ~= "table" or isSecret(data.lines) or type(data.lines) ~= "table" then
		restoreNative(tooltip)
		return
	end
	if tooltip.prettyTooltipScanner then return end
	dataType = claimantOf(dataType, tooltip, data)
	local desc = TooltipTypes[dataType]
	if not desc then restoreNative(tooltip); return end
	if not ns.restyles(desc.option) then
		local panel = panels[tooltip]
		if panel then
			if not panel.nativeOnly then
				panel.nativeOnly = true
				native.unpark(tooltip)
				restoreNative(tooltip)
			end
			panel.dataType, panel.data = dataType, data
			panel.refreshToken = (panel.refreshToken or 0) + 1
		end
		return
	end
	installComparisonHooks()
	installAuctionHouseHook()
	native.unpark(tooltip)
	local panel = getPanel(tooltip)
	panel.nativeOnly = nil
	if placement and placement.observe then placement.observe(tooltip, dataType) end
	local previousKey, previousDataType = panel.key, panel.dataType
	local key, valid = keyOf(desc, tooltip, data)
	if not valid then restoreNative(tooltip); return end
	local refill = panel.restorePending and panel.hiddenToken == panel.refreshToken
		and Enum and Enum.TooltipDataType and dataType == Enum.TooltipDataType.Item and dataType == previousDataType
		and key ~= nil and key == previousKey and panel.renderedDataType == dataType
		and panel.fingerprint ~= nil
	panel.dataType = dataType
	panel.data = data
	panel.refreshToken = (panel.refreshToken or 0) + 1
	local token = panel.refreshToken
	panel.restorePending = false
	panel.contentPending = nil
	if not panel.hooked and tooltip.HookScript then
		if placement and placement.hookInput then placement.hookInput(tooltip) end
		tooltip:HookScript("OnHide", probe("hook OnHide", function(hidden)
			if panel.nativeOnly then return end
			if native.hiddenByParent(hidden) then
				if panel.fade then restoreNative(hidden) else native.followParent(hidden, panel) end
				return
			end
			if panel.fade then native.cancelFade(panel) end
			local wasShown = panel:IsShown()
			panel:Hide()
			scheduleRestore(hidden)
			panel.hiddenToken = wasShown and panel.refreshToken or nil
			if placement and placement.hidden then placement.hidden(hidden) end
		end))
		tooltip:HookScript("OnTooltipCleared", probe("hook OnTooltipCleared", scheduleRestore))
		tooltip:HookScript("OnSizeChanged", probe("hook OnSizeChanged", function(resized)
			local tooltipType = TooltipTypes[panel.dataType]
			if panel.nativeOnly or not (tooltipType and tooltipType.followsNativeSize) or not panel:IsShown()
				or not panel.data or not util.canModify(resized) or not showsDataType(resized, panel) then return end
			update(resized, panel.data)
		end))
		local function onNativeShown(shown)
			if panel.nativeOnly then return end
			if not util.canModify(shown) then return end
			if panel.fade then native.unpark(shown) end
			native.followParent(shown, panel)
			if panel.restorePending or panel.comparisonPending or panel.contentPending then
				if panel.nativeAlpha then shown:SetAlpha(0) end
				return
			end
			if placement and placement.owns(shown) then
				panel.comparisonFitPending = nil
				placement.shown(shown)
				if panel.nativeAlpha then shown:SetAlpha(0) end
				native.suppressChildMouse(shown, panel)
			end
		end
		if hooksecurefunc then
			hooksecurefunc(tooltip, "Show", probe("hook Show", onNativeShown))
			if tooltip.SetShown then
				hooksecurefunc(tooltip, "SetShown", probe("hook SetShown", function(shown, visible)
					if not isSecret(visible) and visible then onNativeShown(shown) end
				end))
			end
			hooksecurefunc(tooltip, "SetPoint", probe("hook SetPoint", function(moved)
				if panel.nativeOnly or not util.canModify(moved) then return end
				if placement and placement.owns(moved) then placement.moved(moved) end
			end))
			if tooltip.SetAnchorType then
				hooksecurefunc(tooltip, "SetAnchorType", probe("hook SetAnchorType", function(moved)
					if placement and placement.owns(moved) then placement.moved(moved) end
				end))
			end
			hooksecurefunc(tooltip, "SetAlpha", probe("hook SetAlpha", function(faded, alpha)
				if panel.nativeOnly or panel.settingAlpha then return end
				if not isSecret(alpha) and alpha == 0 then return end
				if not util.canModify(faded) then return end
				if isSecret(alpha) or type(alpha) ~= "number" then
					panel.nativeAlpha = nil
					restoreNative(faded)
					return
				end
				if not (panel.nativeAlpha and panel:IsShown()) then return end
				panel.nativeAlpha = alpha
				panel.settingAlpha = true
				pcall(faded.SetAlpha, faded, 0)
				panel.settingAlpha = false
			end))
			if tooltip.FadeOut then
				hooksecurefunc(tooltip, "FadeOut", probe("hook FadeOut", function(faded)
					if not panel.nativeOnly then native.fadeOut(faded) end
				end))
			end
			hooksecurefunc(tooltip, "SetOwner", probe("hook SetOwner", function(owned)
				if panel.nativeOnly then return end
				native.unpark(owned)
				if placement and placement.ownerChanged then placement.ownerChanged(owned) end
			end))
		end
		tooltip:HookScript("OnShow", probe("hook OnShow", onNativeShown))
		tooltip:HookScript("OnHide", probe("hook OnHide unpark", function(hidden)
			if not panel.fade and not native.hiddenByParent(hidden) then native.unpark(hidden) end
		end))
		panel.hooked = true
		panel:SetScript("OnUpdate", probe("panel update", function(self, elapsed)
			if not util.canModify(tooltip) then native.cancelFade(self); self:Hide(); return end
			if native.updateFade(tooltip, self, elapsed) then return end
			local alpha = util.number((util.call(tooltip.GetAlpha, tooltip)))
			if self.nativeAlpha and not alpha then
				self.nativeAlpha = nil
				restoreNative(tooltip)
				return
			end
			if self.nativeAlpha and alpha ~= 0 then tooltip:SetAlpha(0) end
			self.elapsed = (self.elapsed or 0) + elapsed
			if self.elapsed < .25 then return end
			self.elapsed = 0
			local function changed()
				return not self.comparisonPending and not self.restorePending and not self.contentPending
					and tooltip:IsShown() and self.data and ((tooltip.NumLines and tooltip:NumLines() or 0) ~= self.lineCount
					or (self.fingerprint and self.fingerprint ~= fingerprint(tooltip, self.data)))
			end
			if changed() and C_Timer and C_Timer.After then
				C_Timer.After(0, probe("timer content check", function()
					if showsDataType(tooltip, self) and changed() then update(tooltip, self.data) end
				end))
			end
		end))
	end
	if showsOriginal(panel) then
		panel.comparisonPending = nil
		restoreNative(tooltip)
		return
	end
	if batchComparisons and isComparison(tooltip) and Enum and Enum.TooltipDataType and dataType == Enum.TooltipDataType.Item then
		if not panel.nativeAlpha then panel.nativeAlpha = util.number((util.call(tooltip.GetAlpha, tooltip))) or 1 end
		tooltip:SetAlpha(0)
		panel.comparisonFitPending = nil
		panel.comparisonPending = true
		if not panel.comparisonCheckQueued and C_Timer and C_Timer.After then
			panel.comparisonCheckQueued = true
			C_Timer.After(0, function() checkComparison(tooltip, panel) end)
		end
		return
	end
	if Enum and Enum.TooltipDataType and dataType == Enum.TooltipDataType.Item and hasAuctionCompletion(tooltip) then
		if not panel.nativeAlpha then panel.nativeAlpha = util.number((util.call(tooltip.GetAlpha, tooltip))) or 1 end
		tooltip:SetAlpha(0)
		panel.contentPending = true
		tally("partial render deferred")
	elseif (not panel:IsShown() and not refill) or dataType ~= previousDataType or (key and key ~= previousKey) then
		update(tooltip, data)
	else
		if refill then
			native.followParent(tooltip, panel)
			panel:Show()
		end
		if not panel.nativeAlpha then panel.nativeAlpha = util.number((util.call(tooltip.GetAlpha, tooltip))) or 1 end
		tooltip:SetAlpha(0)
		tally("unchanged item handover")
		if placement and placement.refresh then placement.refresh(tooltip) end
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0, function() finishTooltip(tooltip, panel, data, token) end)
	end
end
onTooltipData = probe("tooltip data", onTooltipData)

local installed = false
function hooks.install()
	if installed then return end
	installed = true
	installComparisonHooks()
	if not installAuctionHouseHook() then
		auctionLoadFrame = CreateFrame("Frame")
		auctionLoadFrame:RegisterEvent("ADDON_LOADED")
		auctionLoadFrame:SetScript("OnEvent", function(_, _, name)
			if name == "Blizzard_AuctionHouseUI" then installAuctionHouseHook() end
		end)
	end
	for dataType, tooltipType in pairs(TooltipTypes) do
		if not tooltipType.linesOnly then
			ns.Processor.onData("panel", dataType, function(tooltip, data)
				onTooltipData(dataType, tooltip, data)
			end)
		end
	end
	for _, tooltipType in pairs(TooltipTypes) do
		local extension = tooltipType.extension
		if extension and extension.install then extension.install() end
	end
	ns.Processor.onKey("panel", function(key)
		if not (ns.isOriginalKey(key) or ns.isDetailsKey(key)) then return end
		for tooltip, panel in pairs(panels) do
			if util.canModify(tooltip) and tooltip:IsShown() and showsDataType(tooltip, panel) then
				if showsOriginal(panel) then
					restoreNative(tooltip)
				elseif panel.data then
					local model
					if ns.isOriginalKey(key) and Enum and Enum.TooltipDataType
						and panel.dataType == Enum.TooltipDataType.Item
						and panel.model and panel.modelDataType == panel.dataType
						and panel.modelVersion == (ns.settingsVersion or 0)
						and panel.modelDetailsShown == ns.detailsKeyDown() then
						local currentKey, valid = keyOf(TooltipTypes[panel.dataType], tooltip, panel.data)
						if valid and currentKey and currentKey == panel.key
							and util.call(fingerprint, tooltip, panel.data) then
							model = panel.model
						end
					end
					update(tooltip, panel.data, model)
				end
			end
		end
		if ns.isOriginalKey(key) and not ns.originalKeyDown() then
			for tooltip, panel in pairs(panels) do
				if util.canModify(tooltip) and tooltip:IsShown() and panel:IsShown() and isComparison(tooltip) then
					panel.comparisonAnchorPending = true
				end
			end
			finishComparisonAnchors()
		end
	end)
end

function hooks.renderLines(tooltip, dataType, id)
	onTooltipData(dataType, tooltip, { type = dataType, id = id, lines = {}, fromLines = true })
end

function hooks.setSuspended(suspended)
	suspended = suspended and true or nil
	if ns.suspended == suspended then return end
	ns.suspended = suspended
	for tooltip, panel in pairs(panels) do
		if util.canModify(tooltip) then
			if suspended then
				if not panel.nativeOnly then
					panel.nativeOnly = true
					native.unpark(tooltip)
					restoreNative(tooltip)
				end
			elseif util.call(tooltip.IsShown, tooltip) then
				local data = util.call(tooltip.GetTooltipData, tooltip)
				local dataType = type(data) == "table" and util.readable(data.type)
				if dataType ~= nil and TooltipTypes[dataType] and not TooltipTypes[dataType].linesOnly then
					onTooltipData(dataType, tooltip, data)
				end
			end
		end
	end
end
