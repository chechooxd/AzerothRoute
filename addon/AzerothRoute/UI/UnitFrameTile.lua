-- AzerothRoute shared secure unit tile kit for Boss, Raid, and group frames (GPL-3.0-only).
local _, ns = ...
local Compat, L = ns.Compat, ns.L
local UFS = ns.UnitFrameSkin
local CC = ns.CombatCore
if not UFS then return end

local Tile = {}
ns.UnitFrameTile = Tile

Tile.DIRTY = {
	HEALTH = 1,
	POWER = 2,
	IDENTITY = 4,
	INDICATORS = 8,
	RANGE = 16,
	AURAS = 32,
	FULL = 63,
}

local readable = (CC and CC.Readable) or (Compat and Compat.Readable) or function(v) return v end
local floor, max = math.floor, math.max

local function bitHas(mask, flag)
	local lib = rawget(_G, "bit")
	if lib and lib.band then return lib.band(mask, flag) ~= 0 end
	return floor(mask / flag) % 2 == 1
end

local function unitExists(unit)
	return type(unit) == "string" and unit ~= "" and not (UnitExists and readable(UnitExists(unit)) == false)
end

local function unitStatus(unit)
	if UnitIsConnected and readable(UnitIsConnected(unit)) == false then return L["Offline"] end
	if UnitIsGhost and readable(UnitIsGhost(unit)) == true then return L["Ghost"] end
	if UnitIsDead and readable(UnitIsDead(unit)) == true then return L["Dead"] end
	if UnitIsDeadOrGhost and readable(UnitIsDeadOrGhost(unit)) == true then return L["Dead"] end
	return nil
end

local function unitHealthColor(unit, status)
	if status or (UnitIsTapDenied and readable(UnitIsTapDenied(unit)) == true) then
		return UFS.Color("tappedOffline")
	end
	if UnitIsPlayer and readable(UnitIsPlayer(unit)) == true and UnitClass then
		local _, class = UnitClass(unit)
		class = readable(class)
		if type(class) == "string" and UFS.CLASS_SET[class] then
			return UFS.Color(class)
		end
	end
	if UnitReaction then
		local reaction = readable(UnitReaction(unit, "player"))
		if type(reaction) == "number" then return UFS.ReactionColor(reaction) end
	end
	return UFS.Color("defaultHealth")
end

local function secretHealthPercent(unit)
	if not UnitHealthPercent then return nil end
	local curve = CurveConstants and CurveConstants.ScaleTo100 or nil
	if curve then
		local ok, val = pcall(UnitHealthPercent, unit, true, curve)
		if ok and val ~= nil then return val end
	end
	local ok, val = pcall(UnitHealthPercent, unit, true)
	if ok and val ~= nil then return val end
	return nil
end

function Tile.InitButton(btn, unit, opts)
	opts = opts or {}
	if btn.SetAttribute then
		if unit then btn:SetAttribute("unit", unit) end
		btn:SetAttribute("*type1", "target")
		btn:SetAttribute("type1", "target")
		btn:SetAttribute("*type2", "togglemenu")
		btn:SetAttribute("type2", "togglemenu")
	end
	if btn.RegisterForClicks then btn:RegisterForClicks("AnyUp") end
	btn:SetScript("OnEnter", function(self)
		local u = (self.GetAttribute and self:GetAttribute("unit")) or self._arUnit or unit
		if u and GameTooltip and GameTooltip_SetDefaultAnchor then
			GameTooltip_SetDefaultAnchor(GameTooltip, self)
			if GameTooltip.SetUnit then GameTooltip:SetUnit(u) end
		end
	end)
	btn:SetScript("OnLeave", function()
		if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
	end)
	_G.ClickCastFrames = _G.ClickCastFrames or {}
	_G.ClickCastFrames[btn] = true

	local view = btn.psUFView or UFS.BuildUnitFrame(btn, {
		kind = opts.kind or "raid",
		mirrored = opts.mirrored and true or false,
		style = opts.style or "forever",
		auras = opts.auras and true or false,
	})
	if ns.UnitFrames then ns.UnitFrames.AttachHoverHighlight(view) end

	local tile = {
		unit = unit,
		kind = opts.kind or "raid",
		mirrored = opts.mirrored and true or false,
		frame = btn,
		view = view,
		enabled = false,
	}
	btn._arUnit = unit
	btn._arTile = tile

	if CC and CC.HasAuraContainerSupport and CC.HasAuraContainerSupport() then
		local lvl = (btn.GetFrameLevel and btn:GetFrameLevel() or 1) + 5
		if opts.auras then
			local ac = CC.CreateAuraContainer(btn, unit, lvl)
			if ac then
				local anchorBox = (view and view.BarBox) or btn
				if tile.kind == "boss" then
					ac:SetPoint("TOPRIGHT", anchorBox, "TOPLEFT", -6, 0)
				else
					ac:SetPoint("BOTTOMLEFT", anchorBox, "BOTTOMLEFT", 2, 2)
				end
				if ac.SetFlowLayoutAxis then pcall(ac.SetFlowLayoutAxis, ac, 0) end
				if ac.SetFlowLayoutSpacing then pcall(ac.SetFlowLayoutSpacing, ac, UFS.AURA_GAP, UFS.AURA_GAP) end
				tile.nativeAuraContainer = ac
				tile.nativeAuraStore = {}
			end
		end
		if opts.dispelHighlight ~= false then
			tile.dispelHighlight = CC.CreateDispelHighlight(view.BarBox or btn, unit, lvl + 2)
		end
	end

	return tile
end

function Tile.Create(name, parent, unit, opts)
	local btn = CreateFrame("Button", name, parent, "SecureUnitButtonTemplate")
	btn:Hide()
	return Tile.InitButton(btn, unit, opts)
end

function Tile.SetUnit(tile, unit)
	if not tile then return end
	tile.unit = unit
	if tile.frame then tile.frame._arUnit = unit end
	if tile.nativeAuraContainer and tile.nativeAuraContainer.SetUnit and unit then
		pcall(tile.nativeAuraContainer.SetUnit, tile.nativeAuraContainer, unit)
	end
	if tile.dispelHighlight then tile.dispelHighlight:SetUnit(unit) end
end

function Tile.UpdateIdentity(tile)
	if not (tile and tile.enabled and tile.view and unitExists(tile.unit)) then return end
	local unit, view = tile.unit, tile.view
	local lvl = ""
	if UnitLevel then
		local v = readable(UnitLevel(unit))
		if type(v) == "number" then lvl = v < 0 and "??" or (v > 0 and tostring(v) or "") end
	end
	view.LevelText:SetText(lvl)
	local name = UnitName and readable(UnitName(unit)) or ""
	if type(name) ~= "string" then name = "" end
	if view.style == "addon" and lvl ~= "" and name ~= "" then
		name = lvl .. " " .. name
	end
	view.NameText:SetText(name)
end

function Tile.UpdateHealth(tile, smooth)
	if not (tile and tile.enabled and tile.view) then return end
	local unit, view = tile.unit, tile.view
	if not unitExists(unit) then
		UFS.ClearHealthPrediction(view)
		return
	end
	local hp = UnitHealth and UnitHealth(unit)
	local hpMax = UnitHealthMax and UnitHealthMax(unit)
	if hp ~= nil and hpMax ~= nil then
		if CC and CC.SetBarMinMax then
			CC.SetBarMinMax(view.HealthBar, 0, hpMax)
			CC.SetBarValue(view.HealthBar, hp, smooth)
		else
			pcall(view.HealthBar.SetMinMaxValues, view.HealthBar, 0, hpMax)
			pcall(view.HealthBar.SetValue, view.HealthBar, hp)
		end
	end
	local status = unitStatus(unit)
	local hr, hg, hb = unitHealthColor(unit, status)
	view.HealthBar:SetStatusBarColor(hr, hg, hb, 1)
	if status then
		view.StatusText:SetText(status)
		view.StatusText:Show()
		view.HealthText:Hide()
	else
		view.StatusText:Hide()
		local mode = UFS.NormalizeHealthText(ns.Get and ns.Get("unitFrames.healthText"))
		if mode == "none" then
			view.HealthText:SetText("")
			view.HealthText:Hide()
		else
			view.HealthText:Show()
			local rHp, rMax = readable(hp), readable(hpMax)
			if type(rHp) == "number" and type(rMax) == "number" and rMax > 0 then
				view.HealthText:SetText(UFS.FormatHealthText(mode, rHp, rMax))
			elseif mode == "percent" then
				local pct = secretHealthPercent(unit)
				if not (pct ~= nil and view.HealthText.SetFormattedText and pcall(view.HealthText.SetFormattedText, view.HealthText, "%.0f%%", pct)) then
					view.HealthText:SetText("")
				end
			else
				view.HealthText:SetText("")
			end
		end
	end
end

function Tile.UpdatePower(tile, smooth)
	if not (tile and tile.enabled and tile.view and unitExists(tile.unit)) then return end
	local unit, view = tile.unit, tile.view
	local pw = UnitPower and UnitPower(unit)
	local pwMax = UnitPowerMax and UnitPowerMax(unit)
	local pwType = UnitPowerType and readable(UnitPowerType(unit))
	local pr, pg, pb = UFS.PowerColor(pwType)
	view.PowerBar:SetStatusBarColor(pr, pg, pb, 1)
	if pw ~= nil and pwMax ~= nil then
		if CC and CC.SetBarMinMax then
			CC.SetBarMinMax(view.PowerBar, 0, pwMax)
			CC.SetBarValue(view.PowerBar, pw, smooth)
		else
			pcall(view.PowerBar.SetMinMaxValues, view.PowerBar, 0, pwMax)
			pcall(view.PowerBar.SetValue, view.PowerBar, pw)
		end
	end
	local rPw = readable(pw)
	if type(rPw) == "number" then
		view.PowerText:SetText(tostring(floor(rPw)))
	elseif pw ~= nil and view.PowerText.SetFormattedText then
		if not pcall(view.PowerText.SetFormattedText, view.PowerText, "%d", pw) then
			view.PowerText:SetText("")
		end
	else
		view.PowerText:SetText("")
	end
end

function Tile.UpdateRange(tile)
	if not (tile and tile.frame) then return end
	if not tile.enabled or not unitExists(tile.unit) or tile.kind == "boss" then
		tile.frame:SetAlpha(1)
		return
	end
	local uir = rawget(_G, "UnitInRange")
	if type(uir) == "function" then
		local ok, inRange, checked = pcall(uir, tile.unit)
		if ok and inRange ~= nil then
			local isSec = (CC and CC.IsSecret) or function() return false end
			if checked == nil or (not isSec(checked) and checked == false) then
				tile.frame:SetAlpha(1)
			elseif not isSec(inRange) and isSec(checked) and CC and CC.SetAlphaFromBool then
				CC.SetAlphaFromBool(tile.frame, checked, inRange and 1 or 0.42, 1)
			elseif CC and CC.SetAlphaFromBool then
				CC.SetAlphaFromBool(tile.frame, inRange, 1, 0.42)
			else
				tile.frame:SetAlpha(inRange and 1 or 0.42)
			end
			return
		end
	end
	tile.frame:SetAlpha(1)
end

function Tile.UpdateIndicators(tile)
	if not (tile and tile.view) then return end
	local view, unit = tile.view, tile.unit
	local exists = tile.enabled and unitExists(unit)
	if view.RaidIcon then
		local idx = exists and GetRaidTargetIndex and readable(GetRaidTargetIndex(unit))
		if type(idx) == "number" and idx >= 1 and idx <= 8 then
			if SetRaidTargetIconTexture then pcall(SetRaidTargetIconTexture, view.RaidIcon, idx) end
			view.RaidIcon:Show()
		else
			view.RaidIcon:Hide()
		end
	end
	if view.RoleIcon then
		local fn = rawget(_G, "UnitGroupRolesAssigned")
		local role = exists and fn and readable(fn(unit))
		if role == "TANK" or role == "HEALER" or role == "DAMAGER" then
			if view.RoleIcon.SetTexCoord then
				if role == "TANK" then view.RoleIcon:SetTexCoord(0, 19 / 64, 22 / 64, 41 / 64)
				elseif role == "HEALER" then view.RoleIcon:SetTexCoord(20 / 64, 39 / 64, 1 / 64, 20 / 64)
				else view.RoleIcon:SetTexCoord(20 / 64, 39 / 64, 22 / 64, 41 / 64) end
			end
			view.RoleIcon:Show()
		else
			view.RoleIcon:Hide()
		end
	end
	if view.LeaderIcon then
		local isL = exists and UnitIsGroupLeader and readable(UnitIsGroupLeader(unit)) == true
		view.LeaderIcon:SetShown(isL and true or false)
	end
	if view.ThreatBorder then
		local sitFn = rawget(_G, "UnitThreatSituation")
		local sit = exists and type(sitFn) == "function" and readable(sitFn("player", unit))
		if type(sit) == "number" and sit >= 2 then
			if CC and CC.Border then
				CC.Border(view.ThreatBorder, 0.95, sit >= 3 and 0.22 or 0.58, sit >= 3 and 0.18 or 0.15, 0.95, 2)
			end
			view.ThreatBorder:Show()
		else
			view.ThreatBorder:Hide()
		end
	end
	if tile.dispelHighlight then
		tile.dispelHighlight:SetEnabled(exists and tile.kind ~= "boss")
	end
end

function Tile.UpdateAuras(tile)
	if not (tile and tile.nativeAuraContainer and CC and CC.ConfigureAuraGroup) then return end
	local ac, store = tile.nativeAuraContainer, tile.nativeAuraStore
	if not (tile.enabled and unitExists(tile.unit)) then
		if ac.Hide then ac:Hide() end
		return
	end
	if ac.Show then ac:Show() end
	local used = {}
	if tile.kind == "boss" then
		local kDebuff = CC.ConfigureAuraGroup(ac, store, "debuffs", "HARMFUL|PLAYER", {
			maxFrameCount = 5,
			look = "debuff",
			initializeFrame = function(btn) CC.InitNativeAuraButton(btn, 18, true, true) end,
		})
		local kBuff = CC.ConfigureAuraGroup(ac, store, "buffs", "HELPFUL", {
			maxFrameCount = 3,
			look = "buff",
			initializeFrame = function(btn) CC.InitNativeAuraButton(btn, 18, false, true) end,
		})
		if kDebuff then used[kDebuff] = true end
		if kBuff then used[kBuff] = true end
	else
		local kDebuff = CC.ConfigureAuraGroup(ac, store, "debuffs", "HARMFUL|RAID", {
			maxFrameCount = 3,
			look = "debuff",
			initializeFrame = function(btn) CC.InitNativeAuraButton(btn, 15, true, true) end,
		})
		if kDebuff then used[kDebuff] = true end
	end
	CC.DisableUnusedAuraGroups(ac, store, used)
end

function Tile.UpdateAll(tile)
	if not (tile and tile.enabled) then return end
	Tile.UpdateIdentity(tile)
	Tile.UpdateHealth(tile, false)
	Tile.UpdatePower(tile, false)
	Tile.UpdateIndicators(tile)
	Tile.UpdateRange(tile)
	Tile.UpdateAuras(tile)
end

function Tile.NewDirtyDispatcher()
	if not (CC and CC.NewDirtyQueue) then
		return {
			Mark = function(_, tile, mask)
				if not tile then return end
				if bitHas(mask or Tile.DIRTY.FULL, Tile.DIRTY.IDENTITY) then Tile.UpdateIdentity(tile) end
				if bitHas(mask or Tile.DIRTY.FULL, Tile.DIRTY.HEALTH) then Tile.UpdateHealth(tile, true) end
				if bitHas(mask or Tile.DIRTY.FULL, Tile.DIRTY.POWER) then Tile.UpdatePower(tile, true) end
				if bitHas(mask or Tile.DIRTY.FULL, Tile.DIRTY.INDICATORS) then Tile.UpdateIndicators(tile) end
				if bitHas(mask or Tile.DIRTY.FULL, Tile.DIRTY.RANGE) then Tile.UpdateRange(tile) end
				if bitHas(mask or Tile.DIRTY.FULL, Tile.DIRTY.AURAS) then Tile.UpdateAuras(tile) end
			end,
			FlushNow = function() end,
		}
	end
	local q = CC.NewDirtyQueue(function(tile, mask)
		if not (tile and tile.enabled) then return end
		if bitHas(mask, Tile.DIRTY.IDENTITY) then Tile.UpdateIdentity(tile) end
		if bitHas(mask, Tile.DIRTY.HEALTH) then Tile.UpdateHealth(tile, true) end
		if bitHas(mask, Tile.DIRTY.POWER) then Tile.UpdatePower(tile, true) end
		if bitHas(mask, Tile.DIRTY.INDICATORS) then Tile.UpdateIndicators(tile) end
		if bitHas(mask, Tile.DIRTY.RANGE) then Tile.UpdateRange(tile) end
		if bitHas(mask, Tile.DIRTY.AURAS) then Tile.UpdateAuras(tile) end
	end)
	return {
		Mark = function(_, tile, mask) q:Mark(tile, mask or Tile.DIRTY.FULL) end,
		FlushNow = function() q:FlushNow() end,
	}
end
