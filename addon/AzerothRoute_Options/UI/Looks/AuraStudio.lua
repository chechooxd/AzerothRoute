-- AuraStudio.lua: Visual editor for AzerothRoute Aura Studio v2 (/ar auras).
-- 5-tab inspector (Trigger, Display, Conditions, Load, Actions), Forever Spec & Proc Template Browser,
-- Proc Overlay + Stack Pip controls with Test Stacks, Color Picker, Sound preview, Group management,
-- 5-display live Preview, and !AR1: / WeakAuras / EverAuras Share drawer. Zero skin-name branching.

local ns = AzerothRoute
if not (ns and ns.RegisterOptions) then return end

local L = ns.L or setmetatable({}, { __index = function(_, k) return k end })
local function LA(k) return (ns.L_Aura and ns.L_Aura(k)) or L[k] or k end
local W = ns.Widgets
local Theme = ns.Theme
local AE = ns.AuraEngine
local SI = ns.AuraSpellIndex
local AStr = ns.AuraStrings
local Art = ns.AuraProcArt
local CC = ns.CombatCore
local floor, max, min = math.floor, math.max, math.min

local function O() return ns.UI and ns.UI.Options end

local AS = {}
ns.UI = ns.UI or {}
ns.UI.AuraStudio = AS

local WHITE = (Theme and Theme.Media and Theme.Media("white")) or "Interface\\Buttons\\WHITE8x8"

local CFG = {
	swatches = {
		{ 0.28, 0.68, 0.96, 1 }, { 0.88, 0.25, 0.22, 1 },
		{ 0.95, 0.76, 0.24, 1 }, { 0.28, 0.80, 0.42, 1 },
		{ 0.68, 0.35, 0.92, 1 }, { 0.96, 0.48, 0.16, 1 },
		{ 0.52, 0.86, 0.98, 1 }, { 0.92, 0.92, 0.95, 1 },
	},
	tabs = {
		{ key = "trigger",    label = LA("Trigger") },
		{ key = "display",    label = LA("Display") },
		{ key = "conditions", label = LA("Conditions") },
		{ key = "load",       label = LA("Load") },
		{ key = "actions",    label = LA("Actions") },
	},
	triggers = {
		{ key = "buff",          label = L["Buff"] },
		{ key = "debuff",        label = L["Debuff"] },
		{ key = "missing",       label = L["Missing buff"] },
		{ key = "cooldown",      label = L["Cooldown"] },
		{ key = "cooldown_aura", label = LA("Cooldown + Aura") },
		{ key = "proc",          label = L["Proc glow"] },
		{ key = "usable",        label = LA("Usable") },
		{ key = "available",     label = LA("Available") },
		{ key = "item_cd",       label = LA("Item CD") },
		{ key = "power",         label = LA("Power") },
		{ key = "health",        label = LA("Health") },
		{ key = "swing",         label = LA("Swing timer") },
	},
	units = {
		{ key = "player", label = LA("Player") },
		{ key = "target", label = LA("Target") },
		{ key = "focus",  label = LA("Focus") },
		{ key = "pet",    label = LA("Pet") },
	},
	modes = {
		{ key = "normal",              label = LA("Normal") },
		{ key = "missing_or_expiring", label = LA("Missing / Expiring") },
		{ key = "always",              label = LA("Always") },
	},
	dispels = {
		{ key = "",        label = LA("All") },
		{ key = "Magic",   label = LA("Magic") },
		{ key = "Curse",   label = LA("Curse") },
		{ key = "Disease", label = LA("Disease") },
		{ key = "Poison",  label = LA("Poison") },
	},
	displays = {
		{ key = "icon",            label = L["Icon"] },
		{ key = "bar",             label = L["Progress bar"] },
		{ key = "text",            label = LA("Text") },
		{ key = "progresstexture", label = LA("Progress texture") },
		{ key = "overlay",         label = LA("Proc overlay") },
	},
	glowStyles = {
		{ key = "border",   label = LA("Border") },
		{ key = "pixel",    label = LA("Pixel") },
		{ key = "autocast", label = LA("Autocast") },
		{ key = "proc",     label = LA("Proc") },
	},
	textFormats = {
		{ key = "%p",      label = "%p" },
		{ key = "%n",      label = "%n" },
		{ key = "%s",      label = "%s" },
		{ key = "%p (%s)", label = "%p (%s)" },
	},
	overlayPos = {
		{ key = "TOP",    label = LA("Top") },
		{ key = "BOTTOM", label = LA("Bottom") },
		{ key = "LEFT",   label = LA("Left") },
		{ key = "RIGHT",  label = LA("Right") },
		{ key = "SIDES",  label = LA("Sides") },
	},
	pipPos = {
		{ key = "BOTTOM", label = LA("Bottom") },
		{ key = "TOP",    label = LA("Top") },
		{ key = "LEFT",   label = LA("Left") },
		{ key = "RIGHT",  label = LA("Right") },
	},
	gateOps = {
		{ key = "",   label = LA("Off") },
		{ key = ">=", label = ">=" },
		{ key = "<=", label = "<=" },
	},
	classes = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" },
	instances = {
		{ key = "",      label = LA("Off") },
		{ key = "any",   label = LA("Any") },
		{ key = "party", label = LA("Party") },
		{ key = "raid",  label = LA("Raid") },
		{ key = "pvp",   label = LA("PvP") },
	},
	soundKits = {
		{ key = "default",     label = LA("Default") },
		{ key = "raidwarning", label = LA("Raid Warning") },
		{ key = "readycheck",  label = LA("Ready Check") },
		{ key = "alarm",       label = LA("Alarm") },
		{ key = "ping",        label = LA("Ping") },
		{ key = "none",        label = LA("Off") },
	},
	grows = {
		{ key = "RIGHT",    label = L["Grow right"] },
		{ key = "LEFT",     label = L["Grow left"] },
		{ key = "UP",       label = L["Grow up"] },
		{ key = "DOWN",     label = L["Grow down"] },
		{ key = "CENTER_H", label = L["Center horizontal"] },
		{ key = "CENTER_V", label = LA("Center vertical") },
		{ key = "GRID",     label = LA("Grid") },
		{ key = "STATIC",   label = LA("Free / Static") },
	},
	catKeys = { "general", "procs", "spec1", "spec2", "spec3" },
}

local S = {
	selectedID = nil,
	builtView = nil,
	searchFilter = "",
	showSuggestions = false,
	settingSpellBox = false,
	settingRenameBox = false,
	settingItemIDBox = false,
	settingTalentIDBox = false,
	settingKnownIDBox = false,
	shareOpen = false,
	browserOpen = false,
	activeTab = "trigger",
	browserClass = nil,
	browserCat = "procs",
	testStackPreview = nil,
	treeExpanded = {},
}

local function safeVisible(f)
	if not f then return false end
	if f.IsShown then return f:IsShown() end
	return true
end

local function playerClass()
	if type(UnitClass) == "function" then
		local _, tok = UnitClass("player")
		if type(tok) == "string" and tok ~= "" then return tok end
	end
	return "WARRIOR"
end

local function currentItem()
	local items = AE.GetItems()
	if S.selectedID then
		for _, it in ipairs(items) do
			if it.id == S.selectedID then return it, items end
		end
	end
	local cls = playerClass()
	for _, it in ipairs(items) do
		if not it.classOnly or it.classOnly == cls then
			S.selectedID = it.id
			return it, items
		end
	end
	if #items > 0 then
		S.selectedID = items[1].id
		return items[1], items
	end
	S.selectedID = nil
	return nil, items
end

function AS.SelectedID()
	local it = currentItem()
	return it and it.id or nil
end

function AS.ActiveTab()
	return S.activeTab
end

local function relayout()
	local v = S.builtView
	if not v then return end
	local h = v.Refresh()
	v:SetHeight(h)
	local win = O() and O().frame
	if win and W.ShellBody then W.ShellBody(win, h) end
	v.psDirty = true
end

-- Buttons that delete or replace auras act on a second click (W.Confirm), only on what the first one
-- was for: target(b) names it, and picking something else meanwhile cancels it (settle, on every
-- layout). needs(target), when given, says whether there is anything to lose; if not, one click does it.
local guarded = {}
local function settle(b)
	if b.psArmed and b.armedFor ~= b.target(b) then
		b.psArmed, b.armedFor = nil, nil
		b.paintArmed(b, b.psConfirmText)
	end
end
local function confirmOn(b, target, fn, needs)
	b.target = target
	b.paintArmed = function(self, text)
		W.SetButtonText(self, text)
		if not self.psPrimary then W.Color(self.Label, (self.psArmed or self.psDanger) and "danger" or "buttonText") end
	end
	b.psSetText = function(self, text)
		self.armedFor = self.psArmed and target(self) or nil
		self.paintArmed(self, text)
		-- The label's width changed: what sits beside it moves.
		if S.builtView and safeVisible(S.builtView) then relayout() end
	end
	W.Confirm(b, b.Label:GetText() or "", function() fn(target(b)) end)
	local confirm = b:GetScript("OnClick")
	b:SetScript("OnClick", function(self, ...)
		if needs and not needs(target(self)) then return fn(target(self)) end
		return confirm(self, ...)
	end)
	guarded[#guarded + 1] = b
	return b
end

local function tip(b, title, line)
	b.psTip, b.psTipLines = title, { line }
	return b
end

function AS.SelectTab(tab)
	S.activeTab = tab or "trigger"
	if S.builtView and safeVisible(S.builtView) then relayout() end
end

function AS.Select(id)
	S.selectedID = id
	S.showSuggestions = false
	S.testStackPreview = nil
	local it = id and AE.GetItem and AE.GetItem(id)
	if it and it.group and it.group ~= "" then
		S.treeExpanded[it.group] = true
		local grp = AE.GetGroup and AE.GetGroup(it.group)
		if grp and grp.parent and grp.parent ~= "" then
			S.treeExpanded[grp.parent] = true
		end
	end
	if S.builtView and safeVisible(S.builtView) then relayout() end
end

local function labelOf(list, key)
	for _, e in ipairs(list) do
		if e.key == key then return e.label end
	end
	return key
end

local function metaText(display, trigger)
	return labelOf(CFG.displays, display or "icon") .. " · " .. labelOf(CFG.triggers, trigger or "buff")
end

local function specLabel(key)
	if key == "beastmastery" then return LA("Beast Mastery") end
	return LA(key:sub(1, 1):upper() .. key:sub(2))
end

local function groupLabel(g) return ns.AuraClassKits.GroupLabel(g) end
local function auraLabel(name, query) return ns.AuraClassKits.AuraLabel(name, query) end

local function stylePanelCard(f)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetTexture(WHITE)
	W.Painter(bg, function(t) t:SetVertexColor(Theme.Color("panel")) end)
	if CC and CC.Border then CC.Border(f, 0.25, 0.28, 0.35, 0.65, 1) end
	return bg
end

local function makePill(parent, text, onClick)
	return W.Button(parent, text, onClick, { height = 24 })
end

local function stylePill(b, active)
	if not b then return end
	b.psPrimary = active and true or false
	W.RepaintButton(b)
end

local function makeStepper(parent, labelText, onDelta)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(24)
	row.Label = W.Text(row, "small", "textDim")
	row.Label:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.Label:SetText(labelText)
	row.Minus = W.Button(row, "-", function() onDelta(-1) end, { width = 24, height = 22 })
	row.Val = W.Text(row, "small", "text")
	row.Val:SetJustifyH("CENTER")
	row.Plus = W.Button(row, "+", function() onDelta(1) end, { width = 24, height = 22 })
	row.Plus:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.Val:SetPoint("RIGHT", row.Plus, "LEFT", -4, 0)
	row.Val:SetWidth(54)
	row.Minus:SetPoint("RIGHT", row.Val, "LEFT", -4, 0)
	row.Val:SetText("0")
	return row
end

local function makeCheckRow(parent, labelText, onClick)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(22)
	local cb = W.Checkbox(row, onClick)
	cb:SetPoint("LEFT", row, "LEFT", 0, 0)
	local lbl = W.Text(row, "small", "textDim")
	lbl:SetPoint("LEFT", cb, "RIGHT", 8, 0)
	lbl:SetText(labelText)
	row.Check = cb
	row.Label = lbl
	return cb, row
end

local function makeHeader(parent, text)
	local h = W.Text(parent, "small", "textMuted")
	h:SetText(text)
	return h
end

local function openColorPicker(initialColor, onPick)
	local c = initialColor or { 0.28, 0.68, 0.96, 1 }
	local cpf = rawget(_G, "ColorPickerFrame")
	if type(cpf) == "table" and cpf.SetupColorPickerAndShow then
		cpf:SetupColorPickerAndShow({
			r = c[1] or 1, g = c[2] or 1, b = c[3] or 1, opacity = c[4] or 1,
			hasOpacity = true,
			swatchFunc = function()
				local r, g, b = cpf:GetColorRGB()
				local a = cpf.GetColorAlpha and cpf:GetColorAlpha() or 1
				onPick({ r, g, b, a })
			end,
			cancelFunc = function() onPick({ c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1 }) end,
		})
	else
		onPick({ c[1] or 0.95, c[2] or 0.76, c[3] or 0.24, c[4] or 1 })
	end
end

local function layoutPills(panel, btns, keys, x0, y0, maxW)
	local x, y, lineH = x0, y0, 26
	for _, k in ipairs(keys) do
		local b = btns[k]
		if b and b:IsShown() then
			local bw = max(52, b:GetWidth() or 68)
			if x > x0 and x + bw > maxW then
				x = x0
				y = y + lineH + 4
			end
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
			x = x + bw + 6
		end
	end
	return y + lineH + 8
end

local function paintPreview(view, cur, res, innerW)
	local pb = view.PreviewBox
	local pIcon, pBar, pText, pProg, pOv = pb.IconFrame, pb.Bar, pb.TextPreview, pb.ProgressTexPreview, pb.OverlayPreview
	pIcon:Hide(); pBar:Hide(); pText:Hide(); pProg:Hide(); pOv:Hide()
	if not cur then return end
	local c = cur.color or { 0.28, 0.68, 0.96, 1 }

	if cur.display == "bar" then
		pBar:Show()
		pBar:SetSize(min(innerW - 36, cur.width), max(6, min(36, cur.height)))
		pBar:SetStatusBarColor(c[1] or 0.28, c[2] or 0.68, c[3] or 0.96, c[4] or 1)
		pBar._icon:SetTexture(cur.customIcon or res.icon)
		pBar._icon:SetShown(cur.showIcon)
		pBar._name:SetText((cur.showName ~= false) and auraLabel((res.name and res.name ~= "") and res.name or cur.name, cur.query) or "")
		pBar._name:SetShown(cur.showName ~= false)
		if pBar._dur then pBar._dur:SetShown(cur.showTimer ~= false) end
	elseif cur.display == "text" then
		pText:Show()
		pText.Val:SetTextColor(c[1] or 1, c[2] or 1, c[3] or 1, 1)
		local isLit = type(cur.textFormat) == "string" and cur.textFormat ~= "" and not cur.textFormat:find("%%[pns]")
		pText.Val:SetText((isLit and cur.textFormat) or (cur.textFormat == "%n" and auraLabel(res.name or cur.name, cur.query)) or (cur.textFormat == "%s" and "3") or "12.4 (3)")
	elseif cur.display == "progresstexture" then
		pProg:Show()
		pProg.Tex:SetTexture(cur.customIcon or res.icon)
		pProg.Fill:SetStatusBarColor(c[1] or 0.35, c[2] or 0.8, c[3] or 1, 0.55)
	elseif cur.display == "overlay" then
		pOv:Show()
		local artPath = Art and Art.GetOverlayPath(cur.overlayArt)
		if artPath then
			pOv.Main:SetTexture(artPath)
			pOv.Mirror:SetTexture(artPath)
		end
		pOv.Main:SetVertexColor(c[1] or 1, c[2] or 0.85, c[3] or 0.3, c[4] or 0.92)
		if cur.overlayPos == "SIDES" then
			pOv.Main:ClearAllPoints()
			pOv.Main:SetPoint("LEFT", pOv, "LEFT", 0, 0)
			pOv.Main:SetSize(64, 72)
			pOv.Main:SetTexCoord(0, 1, 0, 1)
			pOv.Mirror:SetVertexColor(c[1] or 1, c[2] or 0.85, c[3] or 0.3, c[4] or 0.92)
			pOv.Mirror:SetTexCoord(1, 0, 0, 1)
			pOv.Mirror:Show()
		else
			pOv.Main:ClearAllPoints()
			pOv.Main:SetAllPoints(pOv)
			pOv.Mirror:Hide()
		end
		pOv.Timer:SetShown(cur.overlayTimer)
		local pCount = cur.pipCount or 0
		local litN = S.testStackPreview or min(pCount, 3)
		local pPath = Art and Art.GetPipPath(cur.pipStyle)
		for i = 1, 5 do
			local pt = pOv.Pips[i]
			if i <= pCount then
				if pPath then pt:SetTexture(pPath) end
				if i <= litN then pt:SetVertexColor(c[1] or 1, c[2] or 0.85, c[3] or 0.3, 1)
				else pt:SetVertexColor(0.35, 0.35, 0.4, 0.35) end
				pt:Show()
			else
				pt:Hide()
			end
		end
	else
		pIcon:Show()
		local pw = max(16, min(72, cur.size or 36))
		local ph = (cur.iconHeight and cur.iconHeight > 0) and max(12, min(72, cur.iconHeight)) or pw
		pIcon:SetSize(pw, ph)
		pIcon._tex:SetTexture(cur.customIcon or res.icon)
		if pIcon._dur then pIcon._dur:SetShown(cur.showTimer ~= false) end
		if pIcon._cnt then pIcon._cnt:SetShown(cur.showStacks ~= false) end
		if pIcon._tex.SetTexCoord then
			if pw > ph then
				local hs = 0.42 * (ph / pw)
				pIcon._tex:SetTexCoord(0.08, 0.92, 0.5 - hs, 0.5 + hs)
			elseif ph > pw then
				local hs = 0.42 * (pw / ph)
				pIcon._tex:SetTexCoord(0.5 - hs, 0.5 + hs, 0.08, 0.92)
			else
				pIcon._tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			end
		end
		if CC and CC.Border then
			CC.Border(pIcon, c[1] or 1, c[2] or 1, c[3] or 1, 0.95, cur.glow and 2 or 1)
		end
	end
end

local function syncInspectorControls(view, cur, groups, activeGrp)
	local rp = view.RightPanel
	for _, sp2 in ipairs(CFG.triggers) do stylePill(view.TriggerBtns[sp2.key], cur.trigger == sp2.key) end
	for _, sp2 in ipairs(CFG.units) do stylePill(view.UnitBtns[sp2.key], cur.unit == sp2.key) end
	for _, sp2 in ipairs(CFG.displays) do stylePill(view.DisplayBtns[sp2.key], cur.display == sp2.key) end
	for _, sp2 in ipairs(CFG.modes) do stylePill(view.ModeBtns[sp2.key], cur.mode == sp2.key) end
	for _, sp2 in ipairs(CFG.dispels) do stylePill(view.DispelBtns[sp2.key], (cur.dispelType or "") == sp2.key) end
	for _, sp2 in ipairs(CFG.glowStyles) do stylePill(view.GlowStyleBtns[sp2.key], cur.glowStyle == sp2.key) end
	for _, sp2 in ipairs(CFG.textFormats) do stylePill(view.TextFormatBtns[sp2.key], cur.textFormat == sp2.key) end
	for _, sp2 in ipairs(CFG.overlayPos) do stylePill(view.OverlayPosBtns[sp2.key], cur.overlayPos == sp2.key) end
	for _, sp2 in ipairs(CFG.pipPos) do stylePill(view.PipPosBtns[sp2.key], cur.pipPos == sp2.key) end
	for _, sp2 in ipairs(CFG.gateOps) do
		stylePill(view.PowerGateBtns[sp2.key], (cur.powerGate or "") == sp2.key)
		stylePill(view.HealthGateBtns[sp2.key], (cur.healthGate or "") == sp2.key)
	end
	stylePill(view.LoadClassBtns[""], not cur.classOnly)
	for _, cls in ipairs(CFG.classes) do stylePill(view.LoadClassBtns[cls], cur.classOnly == cls) end
	for _, sp2 in ipairs(CFG.instances) do stylePill(view.InstanceBtns[sp2.key], (cur.instanceOnly or "") == sp2.key) end
	for _, sp2 in ipairs(CFG.soundKits) do stylePill(view.SoundKitBtns[sp2.key], (cur.soundKit or "default") == sp2.key) end

	for _, g in ipairs(groups) do
		local gb = view.GroupBtns[g.id]
		if not gb then
			gb = makePill(rp, groupLabel(g), function()
				local c2 = currentItem()
				if c2 then c2.group = g.id; AE.SaveItem(c2); relayout() end
			end)
			view.GroupBtns[g.id] = gb
		else
			W.SetButtonText(gb, groupLabel(g))
		end
		stylePill(gb, cur.group == g.id)
	end
	if not view.GroupBtns[""] then
		view.GroupBtns[""] = makePill(rp, L["Standalone"], function()
			local c2 = currentItem()
			if c2 then c2.group = ""; AE.SaveItem(c2); relayout() end
		end)
	end
	stylePill(view.GroupBtns[""], cur.group == "")

	for _, sp2 in ipairs(CFG.grows) do
		stylePill(view.GrowBtns[sp2.key], activeGrp and activeGrp.grow == sp2.key or false)
	end

	view.ExactIDCheck:SetChecked(cur.exactID)
	view.OnlyMineCheck:SetChecked(cur.onlyMine)
	view.StealableCheck:SetChecked(cur.stealable)
	view.BossOnlyCheck:SetChecked(cur.bossOnly)
	view.MultiSlotCheck:SetChecked(cur.multiSlot == true)
	view.QueuedCheck:SetChecked(cur.queuedCheck == true)
	view.ShowIconCheck:SetChecked(cur.showIcon)
	view.BarReverseCheck:SetChecked(cur.barReverse)
	view.GlowCheck:SetChecked(cur.glow)
	view.OverlayPulseCheck:SetChecked(cur.overlayPulse)
	view.OverlayTimerCheck:SetChecked(cur.overlayTimer)
	view.RangeCheck:SetChecked(cur.rangeCheck)
	view.DesatCheck:SetChecked(cur.desaturateInactive)
	view.CombatOnlyCheck:SetChecked(cur.combatOnly)
	view.OocOnlyCheck:SetChecked(cur.outOfCombatOnly)
	view.SoundCheck:SetChecked(cur.sound)
	view.CollapseGroupCheck:SetChecked(activeGrp and activeGrp.collapse or false)

	view.WidthRow.Val:SetText(tostring(cur.width))
	view.HeightRow.Val:SetText(tostring(cur.height))
	view.SizeRow.Val:SetText(tostring(cur.size))
	view.PanRow.Val:SetText(tostring(cur.pandemic) .. "s")
	view.TenthsRow.Val:SetText(tostring(cur.tenthsThreshold) .. "s")
	view.MinStacksRow.Val:SetText(tostring(cur.minStacks or 0))
	view.FontSizeRow.Val:SetText(tostring(cur.fontSize or 14))
	view.OverlayArtVal:SetText(tostring(cur.overlayArt or "arc_flame"))
	view.OverlayScaleRow.Val:SetText(string.format("%.1fx", cur.overlayScale or 1))
	W.SetButtonText(view.OverlayRotateBtn, LA("Rotation") .. ": " .. tostring(cur.overlayRotate or 0))
	view.PipStyleVal:SetText(tostring(cur.pipStyle or "pip_dot"))
	view.PipCountRow.Val:SetText(tostring(cur.pipCount or 0))
	view.PowerPctRow.Val:SetText(tostring(cur.powerThreshold or 50) .. "%")
	view.HealthPctRow.Val:SetText(tostring(cur.healthThreshold or 35) .. "%")
	view.StanceRow.Val:SetText(cur.stanceOnly > 0 and tostring(cur.stanceOnly) or LA("Off"))
	view.GridColsRow.Val:SetText(tostring(activeGrp and activeGrp.gridCols or 4))
end

local function layoutActiveTab(view, cur, res, groups, activeGrp, ry, pad, innerW, rightW)
	local rp = view.RightPanel
	local tab = S.activeTab

	if tab == "trigger" then
		view.SpellBox:Show(); view.SpellBox:ClearAllPoints(); view.SpellBox:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.SpellBox:SetWidth(innerW)
		S.settingSpellBox = true
		view.SpellBox:SetText(S.showSuggestions and S.searchFilter or (cur.query or ""))
		S.settingSpellBox = false
		ry = ry + 34

		local suggs = (S.showSuggestions and SI and SI.SearchKnown) and SI.SearchKnown(S.searchFilter, 6, S.browserClass or playerClass()) or {}
		for i = 1, 6 do
			local sr, hit = view.SuggestRows[i], suggs[i]
			if hit then
				sr._spellName = hit.name
				sr.Icon:SetTexture(hit.icon)
				local tag = hit.isProc and " [Proc]" or (hit.cat and (" [" .. hit.cat .. "]") or "")
				sr.Label:SetText(auraLabel(hit.name, hit.spellID) .. " (" .. hit.ranks .. ")" .. tag)
				sr:ClearAllPoints(); sr:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); sr:SetWidth(innerW); sr:Show()
				ry = ry + 24
			end
		end
		if #suggs > 0 then ry = ry + 6 end

		view.ResolvedText:Show(); view.ResolvedText:ClearAllPoints(); view.ResolvedText:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.ResolvedText:SetWidth(innerW)
		view.ResolvedText:SetText((#res.ids > 0) and (tostring(#res.ids) .. " IDs: " .. table.concat(res.ids, ", ")) or L["Type a spell name or Spell ID"])
		ry = ry + 18

		view.ExactIDRow:Show(); view.ExactIDRow:ClearAllPoints(); view.ExactIDRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.ExactIDRow:SetWidth(innerW); ry = ry + 26
		view.TriggerHeader:Show(); view.TriggerHeader:ClearAllPoints(); view.TriggerHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local tKeys = {}
		for _, sp2 in ipairs(CFG.triggers) do view.TriggerBtns[sp2.key]:Show(); tKeys[#tKeys + 1] = sp2.key end
		ry = layoutPills(rp, view.TriggerBtns, tKeys, pad, ry, rightW - pad)

		if cur.trigger == "buff" or cur.trigger == "debuff" or cur.trigger == "missing" or cur.trigger == "health" then
			view.UnitHeader:Show(); view.UnitHeader:ClearAllPoints(); view.UnitHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
			local uKeys = {}
			for _, sp2 in ipairs(CFG.units) do view.UnitBtns[sp2.key]:Show(); uKeys[#uKeys + 1] = sp2.key end
			ry = layoutPills(rp, view.UnitBtns, uKeys, pad, ry, rightW - pad)
		end

		view.ModeHeader:Show(); view.ModeHeader:ClearAllPoints(); view.ModeHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local mKeys = {}
		for _, sp2 in ipairs(CFG.modes) do view.ModeBtns[sp2.key]:Show(); mKeys[#mKeys + 1] = sp2.key end
		ry = layoutPills(rp, view.ModeBtns, mKeys, pad, ry, rightW - pad)

		if cur.trigger == "item_cd" then
			view.ItemIDHeader:Show(); view.ItemIDHeader:ClearAllPoints(); view.ItemIDHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
			S.settingItemIDBox = true; view.ItemIDBox:SetText(tostring(cur.itemID or 0)); S.settingItemIDBox = false
			view.ItemIDBox:Show(); view.ItemIDBox:ClearAllPoints(); view.ItemIDBox:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.ItemIDBox:SetWidth(min(180, innerW)); ry = ry + 30
		end
		view.OnlyMineRow:Show(); view.OnlyMineRow:ClearAllPoints(); view.OnlyMineRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.OnlyMineRow:SetWidth(innerW); ry = ry + 24

		if cur.trigger == "buff" or cur.trigger == "debuff" then
			view.DispelHeader:Show(); view.DispelHeader:ClearAllPoints(); view.DispelHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
			local dKeys = {}
			for _, sp2 in ipairs(CFG.dispels) do view.DispelBtns[sp2.key]:Show(); dKeys[#dKeys + 1] = sp2.key end
			ry = layoutPills(rp, view.DispelBtns, dKeys, pad, ry, rightW - pad)
			for _, row in ipairs({ view.StealableRow, view.BossOnlyRow, view.MinStacksRow, view.MultiSlotRow }) do
				row:Show(); row:ClearAllPoints(); row:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); row:SetWidth(innerW); ry = ry + 26
			end
		end
		if cur.trigger == "cooldown" or cur.trigger == "cooldown_aura" then
			view.QueuedRow:Show(); view.QueuedRow:ClearAllPoints(); view.QueuedRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.QueuedRow:SetWidth(innerW); ry = ry + 26
		end

	elseif tab == "display" then
		view.DisplayHeader:Show(); view.DisplayHeader:ClearAllPoints(); view.DisplayHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local dKeys = {}
		for _, sp2 in ipairs(CFG.displays) do view.DisplayBtns[sp2.key]:Show(); dKeys[#dKeys + 1] = sp2.key end
		ry = layoutPills(rp, view.DisplayBtns, dKeys, pad, ry, rightW - pad)

		if cur.display == "bar" then
			for _, row in ipairs({ view.WidthRow, view.HeightRow, view.ShowIconRow, view.BarReverseRow }) do
				row:Show(); row:ClearAllPoints(); row:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); row:SetWidth(innerW); ry = ry + 26
			end
		elseif cur.display == "text" then
			view.TextFmtHeader:Show(); view.TextFmtHeader:ClearAllPoints(); view.TextFmtHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
			local fKeys = {}
			for _, sp2 in ipairs(CFG.textFormats) do view.TextFormatBtns[sp2.key]:Show(); fKeys[#fKeys + 1] = sp2.key end
			ry = layoutPills(rp, view.TextFormatBtns, fKeys, pad, ry, rightW - pad)
			view.FontSizeRow:Show(); view.FontSizeRow:ClearAllPoints(); view.FontSizeRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.FontSizeRow:SetWidth(innerW); ry = ry + 28
		elseif cur.display == "overlay" then
			view.OverlayArtRow:Show(); view.OverlayArtRow:ClearAllPoints(); view.OverlayArtRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.OverlayArtRow:SetWidth(innerW); ry = ry + 28
			view.OverlayPosHeader:Show(); view.OverlayPosHeader:ClearAllPoints(); view.OverlayPosHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
			local opKeys = {}
			for _, sp2 in ipairs(CFG.overlayPos) do view.OverlayPosBtns[sp2.key]:Show(); opKeys[#opKeys + 1] = sp2.key end
			ry = layoutPills(rp, view.OverlayPosBtns, opKeys, pad, ry, rightW - pad)
			view.OverlayScaleRow:Show(); view.OverlayScaleRow:ClearAllPoints(); view.OverlayScaleRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.OverlayScaleRow:SetWidth(innerW); ry = ry + 28
			view.OverlayRotateBtn:Show(); view.OverlayRotateBtn:ClearAllPoints(); view.OverlayRotateBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 28
			view.OverlayPulseRow:Show(); view.OverlayPulseRow:ClearAllPoints(); view.OverlayPulseRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.OverlayPulseRow:SetWidth(innerW); ry = ry + 24
			view.OverlayTimerRow:Show(); view.OverlayTimerRow:ClearAllPoints(); view.OverlayTimerRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.OverlayTimerRow:SetWidth(innerW); ry = ry + 26
			view.PipStyleRow:Show(); view.PipStyleRow:ClearAllPoints(); view.PipStyleRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.PipStyleRow:SetWidth(innerW); ry = ry + 28
			view.PipCountRow:Show(); view.PipCountRow:ClearAllPoints(); view.PipCountRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.PipCountRow:SetWidth(innerW); ry = ry + 28
			view.PipPosHeader:Show(); view.PipPosHeader:ClearAllPoints(); view.PipPosHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
			local ppKeys = {}
			for _, sp2 in ipairs(CFG.pipPos) do view.PipPosBtns[sp2.key]:Show(); ppKeys[#ppKeys + 1] = sp2.key end
			ry = layoutPills(rp, view.PipPosBtns, ppKeys, pad, ry, rightW - pad)
			view.TestStacksBtn:Show(); view.TestStacksBtn:ClearAllPoints(); view.TestStacksBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 30
		else
			view.SizeRow:Show(); view.SizeRow:ClearAllPoints(); view.SizeRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.SizeRow:SetWidth(innerW); ry = ry + 28
		end

		for _, row in ipairs({ view.PanRow, view.TenthsRow }) do
			row:Show(); row:ClearAllPoints(); row:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); row:SetWidth(innerW); ry = ry + 28
		end
		view.ColorHeader:Show(); view.ColorHeader:ClearAllPoints(); view.ColorHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		for i, sb in ipairs(view.SwatchBtns) do
			sb:Show(); sb:ClearAllPoints(); sb:SetPoint("TOPLEFT", rp, "TOPLEFT", pad + (i - 1) * 26, -ry)
		end
		view.PickerBtn:Show(); view.PickerBtn:ClearAllPoints(); view.PickerBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -(ry + 26)); ry = ry + 54
		view.GlowRow:Show(); view.GlowRow:ClearAllPoints(); view.GlowRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.GlowRow:SetWidth(innerW); ry = ry + 24
		view.GlowStyleHeader:Show(); view.GlowStyleHeader:ClearAllPoints(); view.GlowStyleHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local gsKeys = {}
		for _, sp2 in ipairs(CFG.glowStyles) do view.GlowStyleBtns[sp2.key]:Show(); gsKeys[#gsKeys + 1] = sp2.key end
		ry = layoutPills(rp, view.GlowStyleBtns, gsKeys, pad, ry, rightW - pad)

	elseif tab == "conditions" then
		for _, row in ipairs({ view.RangeRow, view.DesatRow }) do
			row:Show(); row:ClearAllPoints(); row:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); row:SetWidth(innerW); ry = ry + 26
		end
		view.PowerGateHeader:Show(); view.PowerGateHeader:ClearAllPoints(); view.PowerGateHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local pgKeys = {}
		for _, sp2 in ipairs(CFG.gateOps) do view.PowerGateBtns[sp2.key]:Show(); pgKeys[#pgKeys + 1] = sp2.key end
		ry = layoutPills(rp, view.PowerGateBtns, pgKeys, pad, ry, rightW - pad)
		view.PowerPctRow:Show(); view.PowerPctRow:ClearAllPoints(); view.PowerPctRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.PowerPctRow:SetWidth(innerW); ry = ry + 28
		view.HealthGateHeader:Show(); view.HealthGateHeader:ClearAllPoints(); view.HealthGateHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local hgKeys = {}
		for _, sp2 in ipairs(CFG.gateOps) do view.HealthGateBtns[sp2.key]:Show(); hgKeys[#hgKeys + 1] = sp2.key end
		ry = layoutPills(rp, view.HealthGateBtns, hgKeys, pad, ry, rightW - pad)
		view.HealthPctRow:Show(); view.HealthPctRow:ClearAllPoints(); view.HealthPctRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.HealthPctRow:SetWidth(innerW); ry = ry + 28

	elseif tab == "load" then
		view.LoadClassHeader:Show(); view.LoadClassHeader:ClearAllPoints(); view.LoadClassHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local lcKeys = { "" }
		view.LoadClassBtns[""]:Show()
		for _, cls in ipairs(CFG.classes) do view.LoadClassBtns[cls]:Show(); lcKeys[#lcKeys + 1] = cls end
		ry = layoutPills(rp, view.LoadClassBtns, lcKeys, pad, ry, rightW - pad)

		local targetCls = cur.classOnly or playerClass()
		local specList = (AE.CLASS_SPECS and AE.CLASS_SPECS[targetCls]) or {}
		view.LoadSpecHeader:Show(); view.LoadSpecHeader:ClearAllPoints(); view.LoadSpecHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		for _, b in pairs(view.LoadSpecBtns) do b:Hide() end
		local lsKeys = { "" }
		if not view.LoadSpecBtns[""] then
			view.LoadSpecBtns[""] = makePill(rp, LA("Any"), function()
				local c2 = currentItem(); if c2 then c2.specOnly = ""; AE.SaveItem(c2); relayout() end
			end)
		end
		view.LoadSpecBtns[""]:Show(); stylePill(view.LoadSpecBtns[""], (cur.specOnly or "") == "")
		for _, sk in ipairs(specList) do
			local sb = view.LoadSpecBtns[sk]
			if not sb then
				sb = makePill(rp, specLabel(sk), function()
					local c2 = currentItem(); if c2 then c2.specOnly = sk; AE.SaveItem(c2); relayout() end
				end)
				view.LoadSpecBtns[sk] = sb
			end
			sb:Show(); stylePill(sb, cur.specOnly == sk)
			lsKeys[#lsKeys + 1] = sk
		end
		ry = layoutPills(rp, view.LoadSpecBtns, lsKeys, pad, ry, rightW - pad)

		view.TalentHeader:Show(); view.TalentHeader:ClearAllPoints(); view.TalentHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		S.settingTalentIDBox = true; view.TalentIDBox:SetText(tostring(cur.talentSpellID or 0)); S.settingTalentIDBox = false
		view.TalentIDBox:Show(); view.TalentIDBox:ClearAllPoints(); view.TalentIDBox:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.TalentIDBox:SetWidth(min(180, innerW)); ry = ry + 30
		view.KnownHeader:Show(); view.KnownHeader:ClearAllPoints(); view.KnownHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		S.settingKnownIDBox = true; view.KnownIDBox:SetText(tostring(cur.knownSpellID or 0)); S.settingKnownIDBox = false
		view.KnownIDBox:Show(); view.KnownIDBox:ClearAllPoints(); view.KnownIDBox:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.KnownIDBox:SetWidth(min(180, innerW)); ry = ry + 30
		view.InstanceHeader:Show(); view.InstanceHeader:ClearAllPoints(); view.InstanceHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local iKeys = {}
		for _, sp2 in ipairs(CFG.instances) do view.InstanceBtns[sp2.key]:Show(); iKeys[#iKeys + 1] = sp2.key end
		ry = layoutPills(rp, view.InstanceBtns, iKeys, pad, ry, rightW - pad)
		for _, row in ipairs({ view.StanceRow, view.CombatOnlyRow, view.OocOnlyRow }) do
			row:Show(); row:ClearAllPoints(); row:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); row:SetWidth(innerW); ry = ry + 26
		end

	elseif tab == "actions" then
		view.SoundRow:Show(); view.SoundRow:ClearAllPoints(); view.SoundRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.SoundRow:SetWidth(innerW); ry = ry + 24
		view.SoundKitHeader:Show(); view.SoundKitHeader:ClearAllPoints(); view.SoundKitHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local skKeys = {}
		for _, sp2 in ipairs(CFG.soundKits) do view.SoundKitBtns[sp2.key]:Show(); skKeys[#skKeys + 1] = sp2.key end
		ry = layoutPills(rp, view.SoundKitBtns, skKeys, pad, ry, rightW - pad)
		view.TestSoundBtn:Show(); view.TestSoundBtn:ClearAllPoints(); view.TestSoundBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 30

		view.GroupHeader:Show(); view.GroupHeader:ClearAllPoints(); view.GroupHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
		local hasChildren = {}
		for _, g in ipairs(groups) do
			if g.parent and g.parent ~= "" then hasChildren[g.parent] = true end
		end
		local curCls = playerClass()
		local gKeys = {}
		for _, g in ipairs(groups) do
			local allow = (not hasChildren[g.id] and (not g.classOnly or g.classOnly == curCls)) or (cur.group == g.id)
			if allow then
				view.GroupBtns[g.id]:Show(); gKeys[#gKeys + 1] = g.id
			end
		end
		view.GroupBtns[""]:Show(); gKeys[#gKeys + 1] = ""
		ry = layoutPills(rp, view.GroupBtns, gKeys, pad, ry, rightW - pad)

		view.NewGroupBtn:Show(); view.NewGroupBtn:ClearAllPoints(); view.NewGroupBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry)
		if activeGrp then
			view.DeleteGroupBtn:Show(); view.DeleteGroupBtn:ClearAllPoints(); view.DeleteGroupBtn:SetPoint("LEFT", view.NewGroupBtn, "RIGHT", 6, 0)
			ry = ry + 30
			view.DeleteGroupAllBtn:Show(); view.DeleteGroupAllBtn:ClearAllPoints(); view.DeleteGroupAllBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry)
			ry = ry + 30
			S.settingRenameBox = true; view.RenameGroupBox:SetText(groupLabel(activeGrp)); S.settingRenameBox = false
			view.RenameGroupBox:Show(); view.RenameGroupBox:ClearAllPoints(); view.RenameGroupBox:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.RenameGroupBox:SetWidth(max(100, innerW - 120))
			view.RenameGroupBtn:Show(); view.RenameGroupBtn:ClearAllPoints(); view.RenameGroupBtn:SetPoint("LEFT", view.RenameGroupBox, "RIGHT", 6, 0)
			ry = ry + 30
			view.CollapseGroupRow:Show(); view.CollapseGroupRow:ClearAllPoints(); view.CollapseGroupRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.CollapseGroupRow:SetWidth(innerW); ry = ry + 26
			view.GrowHeader:Show(); view.GrowHeader:ClearAllPoints(); view.GrowHeader:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); ry = ry + 16
			local grKeys = {}
			for _, sp2 in ipairs(CFG.grows) do view.GrowBtns[sp2.key]:Show(); grKeys[#grKeys + 1] = sp2.key end
			ry = layoutPills(rp, view.GrowBtns, grKeys, pad, ry, rightW - pad)
			if activeGrp.grow == "GRID" then
				view.GridColsRow:Show(); view.GridColsRow:ClearAllPoints(); view.GridColsRow:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry); view.GridColsRow:SetWidth(innerW); ry = ry + 28
			end
		else
			ry = ry + 30
		end
	end

	return ry
end

local function layoutBrowserDrawer(view, padX, topY, w)
	local tb = view.TemplateBrowser
	if not S.browserOpen then
		tb:Hide()
		return topY
	end
	tb:Show()
	tb:ClearAllPoints()
	tb:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -topY)
	view.BrowserTitle:ClearAllPoints()
	view.BrowserTitle:SetPoint("TOPLEFT", tb, "TOPLEFT", 10, -8)
	view.LoadKitBtn:ClearAllPoints()
	view.LoadKitBtn:SetPoint("TOPRIGHT", tb, "TOPRIGHT", -10, -4)

	local cx, cy = 10, 30
	for _, cls in ipairs(CFG.classes) do
		local b = view.ClassBtns[cls]
		stylePill(b, S.browserClass == cls)
		local bw = max(58, b:GetWidth() or 68)
		if cx > 10 and cx + bw > w - 10 then cx = 10; cy = cy + 26 end
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", tb, "TOPLEFT", cx, -cy)
		cx = cx + bw + 4
	end
	cy = cy + 30

	local catalog = AE.GetTemplateCatalog and AE.GetTemplateCatalog(S.browserClass) or { specs = {}, buckets = {} }
	local specs = catalog.specs or {}
	local catLabels = {
		general = LA("General"),
		procs   = LA("Procs"),
		spec1   = specs[1] and specLabel(specs[1]) or "Spec 1",
		spec2   = specs[2] and specLabel(specs[2]) or "Spec 2",
		spec3   = specs[3] and specLabel(specs[3]) or "Spec 3",
	}
	local kx = 10
	for _, ck in ipairs(CFG.catKeys) do
		local b = view.CatBtns[ck]
		W.SetButtonText(b, catLabels[ck])
		stylePill(b, S.browserCat == ck)
		local bw = max(62, b:GetWidth() or 74)
		if kx > 10 and kx + bw > w - 110 then kx = 10; cy = cy + 26 end
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", tb, "TOPLEFT", kx, -cy)
		kx = kx + bw + 4
	end
	view.LoadSetBtn:ClearAllPoints()
	view.LoadSetBtn:SetPoint("TOPRIGHT", tb, "TOPRIGHT", -10, -cy)
	cy = cy + 32

	local activeKey = S.browserCat
	if S.browserCat == "spec1" then activeKey = specs[1] or "general"
	elseif S.browserCat == "spec2" then activeKey = specs[2] or "general"
	elseif S.browserCat == "spec3" then activeKey = specs[3] or "general" end
	local entries = (catalog.buckets and catalog.buckets[activeKey]) or {}
	for i = 1, 8 do
		local row, entry = view.TemplateRows[i], entries[i]
		if entry then
			row._entry = entry
			local res = SI and SI.Resolve and SI.Resolve(entry.query, false)
			row.Icon:SetTexture((res and res.icon) or 134400)
			row.Name:SetText(auraLabel(entry.name or entry.query, entry.query))
			row.Meta:SetText(metaText(entry.display, entry.trigger))
			row:ClearAllPoints(); row:SetPoint("TOPLEFT", tb, "TOPLEFT", 10, -cy); row:SetWidth(max(120, w - 20)); row:Show()
			cy = cy + 26
		else
			row._entry = nil; row:Hide()
		end
	end
	local tbH = max(120, cy + 8)
	tb:SetSize(w, tbH)
	return topY + tbH + 8
end

local function layoutLeftTree(view, groups, items, cur, leftW, topY, padX)
	local lp = view.LeftPanel
	local emptyPanel = view.EmptyPanel
	for _, hb in ipairs(view.TreeHeaderBtns or {}) do hb:Hide() end
	for _, h in ipairs(view.TreeHeaders) do h:Hide() end
	for _, b in ipairs(view.TreeHeaderDelBtns or {}) do b:Hide() end
	for _, r in ipairs(view.TreeRows) do r:Hide() end

	local function getHeaderBtn(idx)
		local hb = view.TreeHeaderBtns[idx]
		if hb then return hb end
		hb = CreateFrame("Button", nil, lp)
		hb:SetHeight(22)
		if W.Hover then W.Hover(hb) end
		hb.Text = W.Text(hb, "small", "accent")
		hb.Text:SetJustifyH("LEFT")
		if hb.Text.SetWordWrap then hb.Text:SetWordWrap(false) end
		hb.Text:SetPoint("LEFT", hb, "LEFT", 0, 0)
		hb.Text:SetPoint("RIGHT", hb, "RIGHT", -2, 0)
		hb:SetScript("OnClick", function(self)
			if self._groupID and self._groupID ~= "" then
				S.treeExpanded[self._groupID] = not self._isExpanded
				relayout()
			end
		end)
		view.TreeHeaderBtns[idx] = hb
		view.TreeHeaders[idx] = hb.Text
		return hb
	end
	local function getHeaderDelBtn(idx)
		local b = view.TreeHeaderDelBtns[idx]
		if b then return b end
		-- A quiet cross: a red button on every header outweighed the auras.
		local btn = W.Button(lp, "", nil, { height = 18, ghost = true, icon = "close" })
		btn.psTight = true
		W.SetButtonText(btn, "")
		confirmOn(btn, function(self) return self._groupID end, function(gid)
			if gid == nil then return end
			AE.DeleteGroup(gid, true)
			S.selectedID = nil
			currentItem()
			relayout()
		end)
		tip(btn, LA("Delete all"), LA("Deletes this group and every aura in it. This can't be undone."))
		view.TreeHeaderDelBtns[idx] = btn
		return btn
	end
	local function getRow(idx)
		local r = view.TreeRows[idx]
		if r then return r end
		r = CreateFrame("Button", nil, lp)
		r:SetHeight(36); W.Hover(r)
		r.SelBg = r:CreateTexture(nil, "BACKGROUND"); r.SelBg:SetAllPoints(); r.SelBg:SetTexture(WHITE)
		W.Painter(r.SelBg, function(t) t:SetVertexColor(Theme.Wash("selected")) end); r.SelBg:Hide()
		r.SelBar = r:CreateTexture(nil, "ARTWORK"); r.SelBar:SetPoint("TOPLEFT", 0, 0); r.SelBar:SetPoint("BOTTOMLEFT", 0, 0); r.SelBar:SetWidth(3); r.SelBar:SetTexture(WHITE)
		W.Painter(r.SelBar, function(t) t:SetVertexColor(Theme.Accent()) end); r.SelBar:Hide()
		r.Check = W.Checkbox(r, function() if r._itemID then local it = AE.GetItem(r._itemID); if it then AE.ToggleItem(r._itemID, not it.enabled); relayout() end end end)
		r.Check:SetPoint("LEFT", 4, 0)
		r.Icon = r:CreateTexture(nil, "ARTWORK"); r.Icon:SetSize(22, 22); r.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); r.Icon:SetPoint("LEFT", r.Check, "RIGHT", 6, 0)
		r.Name = W.Text(r, "small", "text"); r.Name:SetJustifyH("LEFT"); if r.Name.SetWordWrap then r.Name:SetWordWrap(false) end
		r.Name:SetPoint("TOPLEFT", r.Icon, "TOPRIGHT", 6, 3); r.Name:SetPoint("TOPRIGHT", r, "TOPRIGHT", -6, -4)
		r.Meta = W.Text(r, "small", "textMuted"); r.Meta:SetJustifyH("LEFT"); if r.Meta.SetWordWrap then r.Meta:SetWordWrap(false) end
		r.Meta:SetPoint("TOPLEFT", r.Name, "BOTTOMLEFT", 0, -2); r.Meta:SetPoint("TOPRIGHT", r.Name, "BOTTOMRIGHT", 0, -2)
		r:SetScript("OnClick", function() if r._itemID then AS.Select(r._itemID) end end)
		view.TreeRows[idx] = r
		return r
	end

	local ty, hIdx, rIdx = 10, 0, 0
	if #items == 0 then
		emptyPanel:Show(); emptyPanel:ClearAllPoints(); emptyPanel:SetPoint("TOPLEFT", lp, "TOPLEFT", 10, -14); emptyPanel:SetWidth(leftW - 20)
		emptyPanel.Text:ClearAllPoints(); emptyPanel.Text:SetPoint("TOPLEFT", emptyPanel, "TOPLEFT", 6, 0); emptyPanel.Text:SetPoint("TOPRIGHT", emptyPanel, "TOPRIGHT", -6, 0)
		emptyPanel.LoadBtn:ClearAllPoints(); emptyPanel.LoadBtn:SetPoint("TOP", emptyPanel.Text, "BOTTOM", 0, -12)
		emptyPanel:SetHeight(90); ty = 120
	else
		emptyPanel:Hide()
		local curCls = playerClass()
		local byGroup = { [""] = {} }
		local childGroups = {}
		local groupByID = {}
		for _, g in ipairs(groups) do
			byGroup[g.id] = {}
			childGroups[g.id] = {}
			groupByID[g.id] = g
		end
		for _, g in ipairs(groups) do
			if g.parent ~= "" and childGroups[g.parent] and g.parent ~= g.id then
				childGroups[g.parent][#childGroups[g.parent] + 1] = g
			end
		end
		for _, it in ipairs(items) do
			local bucket = byGroup[it.group] or byGroup[""]
			bucket[#bucket + 1] = it
		end

		local function countSubtree(gid, seen)
			seen = seen or {}
			if seen[gid] then return 0 end
			seen[gid] = true
			local n = #(byGroup[gid] or {})
			for _, cg in ipairs(childGroups[gid] or {}) do
				n = n + countSubtree(cg.id, seen)
			end
			return n
		end

		local function defaultExpanded(gid, grpObj, isChild, hasKids)
			if gid == "" then return true end
			if S.treeExpanded[gid] ~= nil then return S.treeExpanded[gid] end
			if grpObj and grpObj.classOnly and grpObj.classOnly ~= curCls then return false end
			if isChild then return (cur ~= nil and cur.group == gid) end
			return true
		end

		local function renderRowList(list, indentX)
			for _, it in ipairs(list) do
				rIdx = rIdx + 1
				local row = getRow(rIdx)
				row._itemID = it.id
				row:ClearAllPoints(); row:SetPoint("TOPLEFT", lp, "TOPLEFT", indentX, -ty); row:SetWidth(leftW - indentX - 6)
				local sel = cur and cur.id == it.id
				row.SelBg:SetShown(sel); row.SelBar:SetShown(sel); row.Check:SetChecked(it.enabled)
				local res = SI and SI.Resolve and SI.Resolve(it.query, it.exactID)
				row.Icon:SetTexture(it.customIcon or (res and res.icon) or 134400)
				row.Name:SetText(it.name ~= "" and auraLabel(it.name, it.query) or L["New aura"])
				row.Meta:SetText(metaText(it.display, it.trigger))
				row:Show(); ty = ty + 38
			end
		end

		local function renderGroup(gid, grpObj, isChild, depth, visited)
			if depth > 4 then return end
			visited = visited or {}
			if gid ~= "" and visited[gid] then return end
			if gid ~= "" then visited[gid] = true end

			local totalCnt = (gid == "") and #byGroup[""] or countSubtree(gid)
			if totalCnt == 0 then return end

			local kids = (gid ~= "" and childGroups[gid]) or {}
			local exp = defaultExpanded(gid, grpObj, isChild, #kids > 0)
			local otherCls = grpObj and grpObj.classOnly and grpObj.classOnly ~= curCls

			hIdx = hIdx + 1
			local hb = getHeaderBtn(hIdx)
			local delB = getHeaderDelBtn(hIdx)
			hb._groupID = gid
			hb._isExpanded = exp
			delB._groupID = gid
			settle(delB)
			delB:ClearAllPoints(); delB:SetPoint("TOPRIGHT", lp, "TOPRIGHT", -8, -ty - 2); delB:Show()

			local xLeft = isChild and 16 or 8
			local arrow = (gid ~= "") and (exp and "[-] " or "[+] ") or ""
			local label = arrow .. (grpObj and groupLabel(grpObj) or L["Standalone"]) .. " (" .. totalCnt .. ")"
			if otherCls and not isChild then
				label = label .. " · " .. LA("Other class")
			end
			if W.Color then W.Color(hb.Text, otherCls and "textMuted" or "accent") end
			hb.Text:SetText(label)
			hb.Text:SetShown(not delB.psArmed) -- its question takes the header's room
			hb:ClearAllPoints()
			hb:SetPoint("TOPLEFT", lp, "TOPLEFT", xLeft, -ty)
			hb:SetPoint("TOPRIGHT", delB, "TOPLEFT", -6, 2)
			hb:Show()
			ty = ty + 23

			if exp then
				renderRowList(byGroup[gid] or {}, isChild and 16 or 6)
				for _, cg in ipairs(kids) do
					renderGroup(cg.id, cg, true, depth + 1, visited)
				end
			end
			ty = ty + (isChild and 3 or 6)
		end

		local primaryRoots, otherRoots = {}, {}
		for _, g in ipairs(groups) do
			local hasParent = g.parent ~= "" and groupByID[g.parent] ~= nil and g.parent ~= g.id
			if not hasParent and countSubtree(g.id) > 0 then
				if g.classOnly and g.classOnly ~= curCls then
					otherRoots[#otherRoots + 1] = g
				else
					primaryRoots[#primaryRoots + 1] = g
				end
			end
		end
		for _, g in ipairs(primaryRoots) do renderGroup(g.id, g, false, 0) end
		if #byGroup[""] > 0 then renderGroup("", nil, false, 0) end
		for _, g in ipairs(otherRoots) do renderGroup(g.id, g, false, 0) end
	end

	local leftH = max(240, ty + 8)
	lp:ClearAllPoints(); lp:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -topY); lp:SetSize(leftW, leftH)
	return leftH
end

local function attachSharePasteBuffer(box)
	if box.SetMaxLetters then box:SetMaxLetters(0) end
	if box.SetMaxBytes then box:SetMaxBytes(2500) end
	local parts, count, frameTime = {}, 0, nil
	box:SetScript("OnChar", function(self, c)
		local now = (type(GetTime) == "function" and GetTime()) or 0
		if now ~= frameTime then
			frameTime, parts, count = now, {}, 0
			local flush = function(b)
				b:SetScript("OnUpdate", nil)
				if count < 20 then
					parts, count, frameTime = {}, 0, nil
					return
				end
				local pasted = table.concat(parts, "", 1, count)
				parts, count, frameTime = {}, 0, nil
				S.pastedShareText = pasted
				S.settingSharePreview = true
				if b.SetMaxBytes then b:SetMaxBytes(2500) end
				b:SetText(string.format("%s\226\128\166 (%d KB)", pasted:gsub("%s", ""):sub(1, 36), math.ceil(#pasted / 1024)))
				S.settingSharePreview = false
				if b.ClearFocus then b:ClearFocus() end
			end
			self:SetScript("OnUpdate", ns.Safe and ns.Safe(flush) or flush)
		end
		count = count + 1
		parts[count] = c
	end)
end

local function formatImportStatus(res)
	if res.format == "wa2" or res.format == "wa1" then
		local msg = LA("Imported %d aura(s) from %s."):format(res.count or 0, res.source or "WeakAuras")
		local w = res.warnings
		local extra = {}
		if w and (w.customLua or 0) > 0 then
			extra[#extra + 1] = LA("Skipped %d custom Lua script(s) for Forever safety."):format(w.customLua)
		end
		if w and (w.unsupportedTriggers or 0) > 0 then
			extra[#extra + 1] = LA("%d trigger(s) converted with defaults — review Trigger tab."):format(w.unsupportedTriggers)
		end
		if #extra > 0 then
			msg = msg .. " " .. table.concat(extra, " ")
		end
		return msg
	end
	return (L["Imported %d aura(s)."] or "Imported %d aura(s)."):format(res.count or 0)
end

local function selectPrimaryAfterKit(cls)
	local p = "grp_kit_" .. tostring(cls or playerClass()):lower()
	local pri = p .. "_primary"
	for _, g in ipairs(AE.GetGroups()) do
		if g.id == p or g.id == pri then
			S.treeExpanded[g.id] = true
		elseif g.parent == p or (g.classOnly and g.classOnly ~= playerClass()) then
			S.treeExpanded[g.id] = false
		end
	end
	S.selectedID = nil
	for _, it in ipairs(AE.GetItems()) do
		if it.group == pri then S.selectedID = it.id break end
	end
	currentItem()
end

local function openAuraMovers(targetKey, pulseTarget)
	local M = ns.Movers
	if not (M and M.Unlock) then return end
	local win = O() and O().frame
	local back
	if win and win.IsShown and win:IsShown() then
		win:Hide()
		back = function()
			local o = O()
			if o and o.frame and o.frame.Show then o.frame:Show() end
		end
	end
	M.Unlock(targetKey, { category = "auras", pulse = pulseTarget == true, back = back })
end

local function loadKit(cls)
	AE.LoadClassKit(cls, true)
	selectPrimaryAfterKit(cls)
	relayout()
end

local function buildToolbarAndDrawers(view)
	local bar = CreateFrame("Frame", nil, view)
	view.Toolbar = bar
	view.EnableLabel = W.Text(bar, "label", "text")
	view.EnableLabel:SetText(L["Enable Aura Studio"])
	view.EnableBtn = W.Switch(bar, AE.IsEnabled, function(on) AE.SetEnabled(on); relayout() end, L["Enable Aura Studio"])
	tip(view.EnableBtn, L["Enable Aura Studio"], LA("Turns every aura you made here on or off."))
	view.NewBtn = W.Button(bar, L["+ New aura"], function()
		local groups = AE.GetGroups()
		local created = AE.SaveItem({
			name = L["New aura"], query = "", trigger = "buff", unit = "player", display = "icon",
			group = groups[1] and groups[1].id or "", color = { 0.28, 0.68, 0.96, 1 },
		})
		if created then S.selectedID = created.id; S.showSuggestions = false; S.activeTab = "trigger"; relayout() end
	end, { height = 28, primary = true })
	view.BrowserBtn = W.Button(bar, LA("Templates"), function() S.browserOpen = not S.browserOpen; relayout() end, { height = 28 })
	view.PreviewBtn = W.Button(bar, LA("Preview"), function() AE.SetPreview(not AE.IsPreview()); relayout() end, { height = 28 })
	view.MoveBtn = W.Button(bar, L["Move frames"], function() openAuraMovers(nil, false) end, { height = 28 })
	view.ShareBtn = W.Button(bar, L["Import / Export"], function() S.shareOpen = not S.shareOpen; relayout() end, { height = 28 })
	tip(view.BrowserBtn, LA("Templates"), LA("Ready-made auras for each class, and the full class kit."))
	tip(view.PreviewBtn, LA("Preview"), LA("Shows your auras on screen as if they were active."))
	tip(view.MoveBtn, L["Move frames"], LA("Drag your auras to where you want them."))
	tip(view.ShareBtn, L["Import / Export"], LA("Copy your auras to share them, or paste a code from someone else (WeakAuras too)."))

	local sp = CreateFrame("Frame", nil, view)
	sp:Hide(); stylePanelCard(sp); view.SharePanel = sp
	local function showExport(fn)
		local str, count = fn()
		S.pastedShareText = nil
		if view.ShareBox.SetMaxBytes then view.ShareBox:SetMaxBytes(0) end
		if str then
			view.ShareBox:SetText(str)
			if view.ShareBox.HighlightText then view.ShareBox:HighlightText() end
			view.ShareStatus:SetText((L["Exported %d aura(s)."] or "Exported %d aura(s)."):format(count or 0))
		else
			view.ShareStatus:SetText(L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string.")
		end
	end
	view.ExportItemBtn = W.Button(sp, L["Export aura"], function()
		local cur = currentItem()
		if not cur then view.ShareStatus:SetText(L["No auras configured yet. Create one or load your class starter pack."]); return end
		showExport(function() return AStr and AStr.ExportItem(cur.id) end)
	end, { height = 24 })
	view.ExportGroupBtn = W.Button(sp, L["Export group"], function()
		local cur = currentItem()
		local gID = cur and cur.group ~= "" and cur.group or (AE.GetGroups()[1] and AE.GetGroups()[1].id)
		if gID then showExport(function() return AStr and AStr.ExportGroup(gID) end) end
	end, { height = 24 })
	view.ExportAllBtn = W.Button(sp, L["Export all"], function() showExport(function() return AStr and AStr.ExportAll() end) end, { height = 24 })
	view.ShareBox = W.SearchBox(sp, LA("Paste an !AR1:... or WeakAuras / EverAuras !WA:2!... string, or export above."), function(text, typing)
		if not S.settingSharePreview and (typing or text == "") then
			S.pastedShareText = nil
			if text == "" and view.ShareBox and view.ShareBox.SetMaxBytes then
				view.ShareBox:SetMaxBytes(2500)
			end
		end
	end)
	view.ShareBox:SetHeight(24)
	attachSharePasteBuffer(view.ShareBox)
	view.ImportBtn = W.Button(sp, L["Import"], function()
		if not AStr then return end
		local raw = S.pastedShareText or (view.ShareBox:GetText() or "")
		local ok, res, err = AStr.Import(raw)
		if ok and res then
			S.pastedShareText = nil
			if res.itemIDs and res.itemIDs[1] then S.selectedID = res.itemIDs[1] end
			view.ShareStatus:SetText(formatImportStatus(res)); relayout()
		else
			view.ShareStatus:SetText(err or L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string.")
		end
	end, { height = 24, primary = true })
	view.ShareStatus = W.Text(sp, "small", "textDim")
	view.ShareStatus:SetJustifyH("LEFT")
	if view.ShareStatus.SetWordWrap then view.ShareStatus:SetWordWrap(true) end
	view.ShareStatus:SetText(LA("Paste an !AR1:... or WeakAuras / EverAuras !WA:2!... string, or export above."))

	local tb = CreateFrame("Frame", nil, view)
	tb:Hide(); stylePanelCard(tb); view.TemplateBrowser = tb
	view.BrowserTitle = W.Text(tb, "small", "accent"); view.BrowserTitle:SetText(LA("Forever Template Browser"))
	view.LoadKitBtn = W.Button(tb, LA("Load Adaptive Class Kit"), nil, { height = 22, primary = true })
	confirmOn(view.LoadKitBtn, function() return S.browserClass or playerClass() end, loadKit, AE.HasClassKit)
	tip(view.LoadKitBtn, LA("Load Adaptive Class Kit"), LA("Adds ready-made auras for the class. If you already have its kit, this replaces it and your changes to it are lost."))
	view.ClassBtns = {}
	for _, cls in ipairs(CFG.classes) do
		view.ClassBtns[cls] = makePill(tb, ns.UI.ClassName(cls), function()
			S.browserClass = cls; S.browserCat = "procs"; relayout()
		end)
	end
	view.CatBtns = {}
	for _, ck in ipairs(CFG.catKeys) do
		view.CatBtns[ck] = makePill(tb, ck, function() S.browserCat = ck; relayout() end)
	end
	view.LoadSetBtn = W.Button(tb, LA("Load full set"), function()
		local cat = AE.GetTemplateCatalog and AE.GetTemplateCatalog(S.browserClass)
		local specs = cat and cat.specs or {}
		local realKey = S.browserCat
		if S.browserCat == "spec1" then realKey = specs[1] or "general"
		elseif S.browserCat == "spec2" then realKey = specs[2] or "general"
		elseif S.browserCat == "spec3" then realKey = specs[3] or "general" end
		AE.LoadSpecTemplate(S.browserClass, realKey, false)
		local _, list = currentItem()
		if #list > 0 then S.selectedID = list[#list].id end
		relayout()
	end, { height = 24, primary = true })
	view.TemplateRows = {}
	for i = 1, 8 do
		local row = CreateFrame("Frame", nil, tb); row:SetHeight(24); row:Hide()
		row.Icon = row:CreateTexture(nil, "ARTWORK"); row.Icon:SetSize(18, 18); row.Icon:SetPoint("LEFT", 4, 0)
		row.Name = W.Text(row, "small", "text"); row.Name:SetPoint("LEFT", row.Icon, "RIGHT", 6, 0)
		row.Meta = W.Text(row, "small", "textMuted")
		row.AddBtn = W.Button(row, LA("+ Add"), function()
			if row._entry and AE.AddTemplateAura then
				local created = AE.AddTemplateAura(row._entry)
				if created then S.selectedID = created.id; relayout() end
			end
		end, { width = 76, height = 22 })
		row.AddBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0); row.Meta:SetPoint("RIGHT", row.AddBtn, "LEFT", -8, 0)
		view.TemplateRows[i] = row
	end
end

local function buildPreviewWidgets(view, rightPanel)
	local pbox = CreateFrame("Frame", nil, rightPanel)
	pbox:SetHeight(84); stylePanelCard(pbox); view.PreviewBox = pbox

	local pIcon = CreateFrame("Frame", nil, pbox); pIcon:SetSize(42, 42); pIcon:SetPoint("CENTER", 0, 0)
	pIcon._tex = pIcon:CreateTexture(nil, "ARTWORK"); pIcon._tex:SetAllPoints(); pIcon._tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local pDur = W.Text(pIcon, "number", "text"); pDur:SetPoint("CENTER", 0, 0); pDur:SetText("12.4")
	local pCnt = W.Text(pIcon, "small", "text"); pCnt:SetPoint("BOTTOMRIGHT", -2, 2); pCnt:SetText("3")
	pIcon._dur = pDur; pIcon._cnt = pCnt
	pbox.IconFrame = pIcon

	local pBar = CreateFrame("StatusBar", nil, pbox); pBar:SetSize(180, 20); pBar:SetPoint("CENTER", 0, 0)
	pBar:SetStatusBarTexture(WHITE); pBar:SetMinMaxValues(0, 1); pBar:SetValue(0.68)
	pBar._icon = pBar:CreateTexture(nil, "ARTWORK"); pBar._icon:SetSize(20, 20); pBar._icon:SetPoint("RIGHT", pBar, "LEFT", -4, 0); pBar._icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	pBar._name = W.Text(pBar, "small", "text"); pBar._name:SetPoint("LEFT", pBar, "LEFT", 6, 0); pBar._name:SetText("Aura")
	local pBarDur = W.Text(pBar, "number", "text"); pBarDur:SetPoint("RIGHT", pBar, "RIGHT", -6, 0); pBarDur:SetText("8.2")
	pBar._dur = pBarDur
	pbox.Bar = pBar

	local pText = CreateFrame("Frame", nil, pbox); pText:SetSize(220, 36); pText:SetPoint("CENTER", 0, 0)
	pText.Val = W.Text(pText, "number", "text"); pText.Val:SetPoint("CENTER", 0, 0); pText.Val:SetText("12.4 (3)")
	pText:Hide(); pbox.TextPreview = pText

	local pProg = CreateFrame("Frame", nil, pbox); pProg:SetSize(44, 44); pProg:SetPoint("CENTER", 0, 0)
	pProg.Tex = pProg:CreateTexture(nil, "ARTWORK"); pProg.Tex:SetAllPoints(); pProg.Tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	pProg.Fill = CreateFrame("StatusBar", nil, pProg); pProg.Fill:SetAllPoints(); pProg.Fill:SetStatusBarTexture(WHITE); pProg.Fill:SetMinMaxValues(0, 1); pProg.Fill:SetValue(0.55)
	pProg.Val = W.Text(pProg.Fill, "number", "text"); pProg.Val:SetPoint("CENTER", 0, 0); pProg.Val:SetText("5.4")
	pProg:Hide(); pbox.ProgressTexPreview = pProg

	local pOv = CreateFrame("Frame", nil, pbox); pOv:SetSize(160, 72); pOv:SetPoint("CENTER", 0, 0)
	pOv.Main = pOv:CreateTexture(nil, "OVERLAY"); pOv.Main:SetAllPoints()
	pOv.Mirror = pOv:CreateTexture(nil, "OVERLAY"); pOv.Mirror:SetSize(64, 72); pOv.Mirror:SetPoint("RIGHT", pOv, "RIGHT", 0, 0); pOv.Mirror:Hide()
	pOv.Timer = W.Text(pOv, "number", "text"); pOv.Timer:SetPoint("CENTER", 0, 0); pOv.Timer:SetText("14.2")
	pOv.Pips = {}
	for i = 1, 5 do
		local pt = pOv:CreateTexture(nil, "OVERLAY", nil, 2); pt:SetSize(10, 10); pt:SetPoint("BOTTOM", pOv, "BOTTOM", (i - 3) * 14, -2); pt:Hide()
		pOv.Pips[i] = pt
	end
	pOv:Hide(); pbox.OverlayPreview = pOv
end

local function buildInspectorWidgets(view, rp)
	view.TabBtns = {}
	for _, td in ipairs(CFG.tabs) do view.TabBtns[td.key] = makePill(rp, td.label, function() AS.SelectTab(td.key) end) end

	-- Trigger controls
	view.SpellBox = W.SearchBox(rp, L["Search spell name or Spell ID..."], function(text, typing)
		if S.settingSpellBox then return end
		local cur = currentItem(); if not cur then return end
		if typing then S.searchFilter = text or ""; S.showSuggestions = (#S.searchFilter > 0)
		else
			cur.query = text or ""
			local res = SI and SI.Resolve and SI.Resolve(cur.query, cur.exactID)
			if res and res.name and res.name ~= "" then cur.name = res.name end
			S.showSuggestions = false; AE.SaveItem(cur)
		end
		relayout()
	end)
	view.SpellBox:SetHeight(26)
	view.SpellBox:SetScript("OnEnterPressed", function(self)
		local cur = currentItem(); if not cur then return end
		cur.query = self:GetText() or ""
		local res = SI and SI.Resolve and SI.Resolve(cur.query, cur.exactID)
		if res and res.name and res.name ~= "" then cur.name = res.name end
		S.showSuggestions = false; AE.SaveItem(cur); self:ClearFocus(); relayout()
	end)

	view.SuggestRows = {}
	for i = 1, 6 do
		local sr = CreateFrame("Button", nil, rp); sr:SetHeight(22); W.Hover(sr)
		local sbg = sr:CreateTexture(nil, "BACKGROUND"); sbg:SetAllPoints(); sbg:SetTexture(WHITE); sbg:SetVertexColor(0.14, 0.17, 0.22, 0.92)
		sr.Icon = sr:CreateTexture(nil, "ARTWORK"); sr.Icon:SetSize(16, 16); sr.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); sr.Icon:SetPoint("LEFT", 4, 0)
		sr.Label = W.Text(sr, "small", "text"); sr.Label:SetPoint("LEFT", sr.Icon, "RIGHT", 6, 0); sr.Label:SetPoint("RIGHT", sr, "RIGHT", -6, 0); sr.Label:SetJustifyH("LEFT")
		sr:SetScript("OnClick", function()
			local cur = currentItem()
			if cur and sr._spellName then cur.query = sr._spellName; cur.name = sr._spellName; S.showSuggestions = false; AE.SaveItem(cur); relayout() end
		end)
		sr:Hide(); view.SuggestRows[i] = sr
	end

	view.ResolvedText = W.Text(rp, "small", "textMuted"); view.ResolvedText:SetJustifyH("LEFT"); view.ResolvedText:SetText("")
	view.ExactIDCheck, view.ExactIDRow = makeCheckRow(rp, L["Exact Spell ID only"], function()
		local cur = currentItem(); if cur then cur.exactID = not cur.exactID; AE.SaveItem(cur); relayout() end
	end)
	view.TriggerHeader = makeHeader(rp, L["Trigger"]); view.TriggerBtns = {}
	for _, sp2 in ipairs(CFG.triggers) do view.TriggerBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.trigger = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.UnitHeader = makeHeader(rp, L["Unit"]); view.UnitBtns = {}
	for _, sp2 in ipairs(CFG.units) do view.UnitBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.unit = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.ModeHeader = makeHeader(rp, LA("Trigger mode")); view.ModeBtns = {}
	for _, sp2 in ipairs(CFG.modes) do view.ModeBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.mode = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.OnlyMineCheck, view.OnlyMineRow = makeCheckRow(rp, L["Only mine"], function() local c = currentItem(); if c then c.onlyMine = not c.onlyMine; AE.SaveItem(c); relayout() end end)
	view.DispelHeader = makeHeader(rp, LA("Dispel type")); view.DispelBtns = {}
	for _, sp2 in ipairs(CFG.dispels) do view.DispelBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.dispelType = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.StealableCheck, view.StealableRow = makeCheckRow(rp, LA("Stealable"), function() local c = currentItem(); if c then c.stealable = not c.stealable; AE.SaveItem(c); relayout() end end)
	view.BossOnlyCheck, view.BossOnlyRow = makeCheckRow(rp, LA("Boss aura"), function() local c = currentItem(); if c then c.bossOnly = not c.bossOnly; AE.SaveItem(c); relayout() end end)
	view.MinStacksRow = makeStepper(rp, LA("Min stacks"), function(d) local c = currentItem(); if c then c.minStacks = max(0, min(20, (c.minStacks or 0) + d)); AE.SaveItem(c); relayout() end end)
	view.MultiSlotCheck, view.MultiSlotRow = makeCheckRow(rp, LA("Multi-aura strip"), function() local c = currentItem(); if c then c.multiSlot = not c.multiSlot; if c.multiSlot and (c.maxSlots or 1) < 2 then c.maxSlots = 6 end; AE.SaveItem(c); relayout() end end)
	view.QueuedCheck, view.QueuedRow = makeCheckRow(rp, LA("Queued highlight"), function() local c = currentItem(); if c then c.queuedCheck = not c.queuedCheck; AE.SaveItem(c); relayout() end end)
	view.ItemIDHeader = makeHeader(rp, LA("Item ID"))
	view.ItemIDBox = W.SearchBox(rp, "5512", function(txt, typing) if not S.settingItemIDBox and not typing then local c = currentItem(); if c then c.itemID = tonumber(txt) or 0; AE.SaveItem(c); relayout() end end end)
	view.ItemIDBox:SetHeight(24)

	-- Display controls
	view.DisplayHeader = makeHeader(rp, L["Display"]); view.DisplayBtns = {}
	for _, sp2 in ipairs(CFG.displays) do view.DisplayBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.display = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.SizeRow = makeStepper(rp, L["Size"], function(d) local c = currentItem(); if c then c.size = max(8, min(200, (c.size or 36) + d * 4)); AE.SaveItem(c); relayout() end end)
	view.SizeMinusBtn, view.SizePlusBtn = view.SizeRow.Minus, view.SizeRow.Plus
	view.WidthRow = makeStepper(rp, L["Width"], function(d) local c = currentItem(); if c then c.width = max(8, min(600, (c.width or 170) + d * 10)); AE.SaveItem(c); relayout() end end)
	view.WidthMinusBtn, view.WidthPlusBtn = view.WidthRow.Minus, view.WidthRow.Plus
	view.HeightRow = makeStepper(rp, L["Height"], function(d) local c = currentItem(); if c then c.height = max(2, min(120, (c.height or 20) + d * 2)); AE.SaveItem(c); relayout() end end)
	view.HeightMinusBtn, view.HeightPlusBtn = view.HeightRow.Minus, view.HeightRow.Plus
	view.ShowIconCheck, view.ShowIconRow = makeCheckRow(rp, L["Show icon"], function() local c = currentItem(); if c then c.showIcon = not c.showIcon; AE.SaveItem(c); relayout() end end)
	view.BarReverseCheck, view.BarReverseRow = makeCheckRow(rp, LA("Reverse fill"), function() local c = currentItem(); if c then c.barReverse = not c.barReverse; AE.SaveItem(c); relayout() end end)
	view.PanRow = makeStepper(rp, L["Pandemic alert"], function(d) local c = currentItem(); if c then c.pandemic = max(0, min(30, (c.pandemic or 0) + d)); AE.SaveItem(c); relayout() end end)
	view.TenthsRow = makeStepper(rp, LA("Tenths under"), function(d) local c = currentItem(); if c then c.tenthsThreshold = max(0, min(15, (c.tenthsThreshold or 3) + d)); AE.SaveItem(c); relayout() end end)

	view.ColorHeader = makeHeader(rp, L["Color"]); view.SwatchBtns = {}
	for i, sw in ipairs(CFG.swatches) do
		local sb = CreateFrame("Button", nil, rp); sb:SetSize(20, 20)
		local tex = sb:CreateTexture(nil, "ARTWORK"); tex:SetAllPoints(); tex:SetTexture(WHITE); tex:SetVertexColor(sw[1], sw[2], sw[3], 1)
		sb:SetScript("OnClick", function() local c = currentItem(); if c then c.color = { sw[1], sw[2], sw[3], 1 }; AE.SaveItem(c); relayout() end end)
		view.SwatchBtns[i] = sb
	end
	view.PickerBtn = W.Button(rp, LA("Color picker"), function() local c = currentItem(); if c then openColorPicker(c.color, function(p) c.color = p; AE.SaveItem(c); relayout() end) end end, { height = 22 })
	view.GlowCheck, view.GlowRow = makeCheckRow(rp, L["Border glow"], function() local c = currentItem(); if c then c.glow = not c.glow; AE.SaveItem(c); relayout() end end)
	view.GlowStyleHeader = makeHeader(rp, LA("Glow style")); view.GlowStyleBtns = {}
	for _, sp2 in ipairs(CFG.glowStyles) do view.GlowStyleBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.glowStyle = sp2.key; c.glow = true; AE.SaveItem(c); relayout() end end) end
	view.TextFmtHeader = makeHeader(rp, LA("Text format")); view.TextFormatBtns = {}
	for _, sp2 in ipairs(CFG.textFormats) do view.TextFormatBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.textFormat = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.FontSizeRow = makeStepper(rp, LA("Font size"), function(d) local c = currentItem(); if c then c.fontSize = max(9, min(36, (c.fontSize or 14) + d)); AE.SaveItem(c); relayout() end end)

	view.OverlayArtRow = makeStepper(rp, LA("Overlay art"), function(d)
		local c, list = currentItem(), Art and Art.OVERLAYS or {}
		if not (c and #list > 0) then return end
		local idx = 1
		for i, ov in ipairs(list) do if ov.key == c.overlayArt then idx = i break end end
		c.overlayArt = list[((idx - 1 + d) % #list) + 1].key; AE.SaveItem(c); relayout()
	end)
	view.OverlayArtPrevBtn, view.OverlayArtNextBtn, view.OverlayArtVal = view.OverlayArtRow.Minus, view.OverlayArtRow.Plus, view.OverlayArtRow.Val
	view.OverlayPosHeader = makeHeader(rp, LA("Overlay position")); view.OverlayPosBtns = {}
	for _, sp2 in ipairs(CFG.overlayPos) do view.OverlayPosBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.overlayPos = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.OverlayScaleRow = makeStepper(rp, LA("Scale"), function(d) local c = currentItem(); if c then c.overlayScale = max(0.4, min(2.0, floor(((c.overlayScale or 1) + d * 0.1) * 10 + 0.5) / 10)); AE.SaveItem(c); relayout() end end)
	view.OverlayRotateBtn = W.Button(rp, LA("Rotation") .. ": 0", function() local c = currentItem(); if c then c.overlayRotate = ((c.overlayRotate or 0) + 90) % 360; AE.SaveItem(c); relayout() end end, { height = 22 })
	view.OverlayPulseCheck, view.OverlayPulseRow = makeCheckRow(rp, LA("Pulse animation"), function() local c = currentItem(); if c then c.overlayPulse = not c.overlayPulse; AE.SaveItem(c); relayout() end end)
	view.OverlayTimerCheck, view.OverlayTimerRow = makeCheckRow(rp, LA("Show timer"), function() local c = currentItem(); if c then c.overlayTimer = not c.overlayTimer; AE.SaveItem(c); relayout() end end)
	view.PipStyleRow = makeStepper(rp, LA("Pip style"), function(d)
		local c, list = currentItem(), Art and Art.PIPS or {}
		if not (c and #list > 0) then return end
		local idx = 1
		for i, p in ipairs(list) do if p.key == c.pipStyle then idx = i break end end
		c.pipStyle = list[((idx - 1 + d) % #list) + 1].key; AE.SaveItem(c); relayout()
	end)
	view.PipStylePrevBtn, view.PipStyleNextBtn, view.PipStyleVal = view.PipStyleRow.Minus, view.PipStyleRow.Plus, view.PipStyleRow.Val
	view.PipCountRow = makeStepper(rp, LA("Pip count"), function(d) local c = currentItem(); if c then c.pipCount = max(0, min(5, (c.pipCount or 0) + d)); AE.SaveItem(c); relayout() end end)
	view.PipPosHeader = makeHeader(rp, LA("Pip position")); view.PipPosBtns = {}
	for _, sp2 in ipairs(CFG.pipPos) do view.PipPosBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.pipPos = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.TestStacksBtn = W.Button(rp, LA("Test stacks"), function() local c = currentItem(); if c and AE.StartStackTest then S.testStackPreview = AE.StartStackTest(c.id); relayout() end end, { height = 24 })

	-- Conditions & Load
	view.RangeCheck, view.RangeRow = makeCheckRow(rp, LA("Range check"), function() local c = currentItem(); if c then c.rangeCheck = not c.rangeCheck; AE.SaveItem(c); relayout() end end)
	view.DesatCheck, view.DesatRow = makeCheckRow(rp, LA("Desaturate inactive"), function() local c = currentItem(); if c then c.desaturateInactive = not c.desaturateInactive; AE.SaveItem(c); relayout() end end)
	view.PowerGateHeader = makeHeader(rp, LA("Power gate")); view.PowerGateBtns = {}
	for _, sp2 in ipairs(CFG.gateOps) do view.PowerGateBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.powerGate = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.PowerPctRow = makeStepper(rp, LA("Power %"), function(d) local c = currentItem(); if c then c.powerThreshold = max(5, min(100, (c.powerThreshold or 50) + d * 5)); AE.SaveItem(c); relayout() end end)
	view.HealthGateHeader = makeHeader(rp, LA("Health gate")); view.HealthGateBtns = {}
	for _, sp2 in ipairs(CFG.gateOps) do view.HealthGateBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.healthGate = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.HealthPctRow = makeStepper(rp, LA("Health %"), function(d) local c = currentItem(); if c then c.healthThreshold = max(5, min(100, (c.healthThreshold or 35) + d * 5)); AE.SaveItem(c); relayout() end end)

	view.LoadClassHeader = makeHeader(rp, LA("Class")); view.LoadClassBtns = {}
	view.LoadClassBtns[""] = makePill(rp, LA("Any"), function() local c = currentItem(); if c then c.classOnly = nil; c.specOnly = ""; AE.SaveItem(c); relayout() end end)
	for _, cls in ipairs(CFG.classes) do view.LoadClassBtns[cls] = makePill(rp, ns.UI.ClassName(cls), function() local c = currentItem(); if c then c.classOnly = cls; AE.SaveItem(c); relayout() end end) end
	view.LoadSpecHeader = makeHeader(rp, LA("Specialization")); view.LoadSpecBtns = {}
	view.TalentHeader = makeHeader(rp, LA("Talent Spell ID"))
	view.TalentIDBox = W.SearchBox(rp, "0", function(txt, typing) if not S.settingTalentIDBox and not typing then local c = currentItem(); if c then c.talentSpellID = tonumber(txt) or 0; AE.SaveItem(c); relayout() end end end)
	view.TalentIDBox:SetHeight(24)
	view.KnownHeader = makeHeader(rp, LA("Known Spell ID"))
	view.KnownIDBox = W.SearchBox(rp, "0", function(txt, typing) if not S.settingKnownIDBox and not typing then local c = currentItem(); if c then c.knownSpellID = tonumber(txt) or 0; AE.SaveItem(c); relayout() end end end)
	view.KnownIDBox:SetHeight(24)
	view.InstanceHeader = makeHeader(rp, LA("Instance")); view.InstanceBtns = {}
	for _, sp2 in ipairs(CFG.instances) do view.InstanceBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.instanceOnly = sp2.key; AE.SaveItem(c); relayout() end end) end
	view.StanceRow = makeStepper(rp, LA("Stance / Form"), function(d) local c = currentItem(); if c then c.stanceOnly = max(0, min(6, (c.stanceOnly or 0) + d)); AE.SaveItem(c); relayout() end end)
	view.CombatOnlyCheck, view.CombatOnlyRow = makeCheckRow(rp, L["Combat only"], function() local c = currentItem(); if c then c.combatOnly = not c.combatOnly; AE.SaveItem(c); relayout() end end)
	view.OocOnlyCheck, view.OocOnlyRow = makeCheckRow(rp, LA("Out of combat only"), function() local c = currentItem(); if c then c.outOfCombatOnly = not c.outOfCombatOnly; AE.SaveItem(c); relayout() end end)

	-- Actions & Groups
	view.SoundCheck, view.SoundRow = makeCheckRow(rp, L["Sound alert"], function() local c = currentItem(); if c then c.sound = not c.sound; AE.SaveItem(c); relayout() end end)
	view.SoundKitHeader = makeHeader(rp, LA("Sound preset")); view.SoundKitBtns = {}
	for _, sp2 in ipairs(CFG.soundKits) do view.SoundKitBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c then c.soundKit = sp2.key; c.sound = (sp2.key ~= "none"); AE.SaveItem(c); relayout() end end) end
	view.TestSoundBtn = W.Button(rp, LA("Preview sound"), function() local c = currentItem(); if c and AE.PreviewSound then AE.PreviewSound(c.soundKit or "default") end end, { height = 22 })
	view.GroupHeader = makeHeader(rp, L["Group"]); view.GroupBtns = {}
	view.NewGroupBtn = W.Button(rp, L["+ New group"], function()
		local groups = AE.GetGroups()
		local g = AE.SaveGroup({ name = L["Group"] .. " " .. (#groups + 1), grow = "RIGHT", spacing = 6 })
		local c = currentItem(); if c and g then c.group = g.id; AE.SaveItem(c) end; relayout()
	end, { height = 24 })
	view.RenameGroupBox = W.SearchBox(rp, LA("Rename group"), function() end); view.RenameGroupBox:SetHeight(24)
	view.RenameGroupBtn = W.Button(rp, LA("Rename group"), function()
		local c = currentItem(); local grp = c and c.group ~= "" and AE.GetGroup(c.group); local txt = view.RenameGroupBox:GetText()
		if grp and type(txt) == "string" and txt ~= "" and txt ~= groupLabel(grp) then grp.name = txt; AE.SaveGroup(grp); relayout() end
	end, { height = 24 })
	view.DeleteGroupBtn = W.Button(rp, LA("Delete group"), function() local c = currentItem(); if c and c.group ~= "" then AE.DeleteGroup(c.group); relayout() end end, { height = 24 })
	view.DeleteGroupAllBtn = W.Button(rp, LA("Delete group + auras"), nil, { height = 24, danger = true })
	confirmOn(view.DeleteGroupAllBtn, function() local c = currentItem(); return c and c.group end, function(gid)
		if gid and gid ~= "" then AE.DeleteGroup(gid, true); S.selectedID = nil; currentItem(); relayout() end
	end)
	tip(view.DeleteGroupBtn, LA("Delete group"), LA("Deletes only the group: its auras stay, on their own."))
	tip(view.DeleteGroupAllBtn, LA("Delete group + auras"), LA("Deletes this group and every aura in it. This can't be undone."))
	view.CollapseGroupCheck, view.CollapseGroupRow = makeCheckRow(rp, LA("Collapse empty"), function() local c = currentItem(); local grp = c and c.group ~= "" and AE.GetGroup(c.group); if grp then grp.collapse = not grp.collapse; AE.SaveGroup(grp); relayout() end end)
	view.GrowHeader = makeHeader(rp, L["Growth"]); view.GrowBtns = {}
	for _, sp2 in ipairs(CFG.grows) do view.GrowBtns[sp2.key] = makePill(rp, sp2.label, function() local c = currentItem(); if c and c.group ~= "" then local grp = AE.GetGroup(c.group); if grp then grp.grow = sp2.key; AE.SaveGroup(grp); relayout() end end end) end
	view.GridColsRow = makeStepper(rp, LA("Grid columns"), function(d) local c = currentItem(); local grp = c and c.group ~= "" and AE.GetGroup(c.group); if grp then grp.gridCols = max(1, min(12, (grp.gridCols or 4) + d)); AE.SaveGroup(grp); relayout() end end)
	view.DupBtn = W.Button(rp, L["Duplicate"], function() local c = currentItem(); local copy = c and AE.DuplicateItem(c.id); if copy then S.selectedID = copy.id; relayout() end end, { height = 26 })
	view.DelBtn = W.Button(rp, L["Delete"], nil, { height = 26 })
	confirmOn(view.DelBtn, function() local c = currentItem(); return c and c.id end, function(id)
		if id and AE.DeleteItem(id) then S.selectedID = nil; currentItem(); relayout() end
	end)
	tip(view.DelBtn, L["Delete"], LA("Deletes this aura. This can't be undone."))
	view.MoveItemBtn = W.Button(rp, L["Move"], function()
		local c = currentItem()
		if c then
			openAuraMovers(c.group ~= "" and ("aura_grp_" .. c.group) or ("aura_item_" .. c.id), true)
		end
	end, { height = 26 })
end

function AS.Build(view)
	AS.view = view
	S.builtView = view
	S.browserClass = S.browserClass or playerClass()
	guarded = {}

	buildToolbarAndDrawers(view)

	local leftPanel = CreateFrame("Frame", nil, view); stylePanelCard(leftPanel); view.LeftPanel = leftPanel
	local emptyPanel = CreateFrame("Frame", nil, leftPanel)
	emptyPanel.Text = W.Text(emptyPanel, "small", "textMuted"); emptyPanel.Text:SetText(L["No auras configured yet. Create one or load your class starter pack."]); emptyPanel.Text:SetJustifyH("CENTER")
	emptyPanel.LoadBtn = W.Button(emptyPanel, LA("Load Adaptive Class Kit"), function() loadKit(playerClass()) end, { height = 28, primary = true })
	view.EmptyPanel = emptyPanel; view.TreeHeaderBtns = {}; view.TreeHeaders = {}; view.TreeHeaderDelBtns = {}; view.TreeRows = {}

	local rightPanel = CreateFrame("Frame", nil, view); stylePanelCard(rightPanel); view.RightPanel = rightPanel
	buildPreviewWidgets(view, rightPanel)
	buildInspectorWidgets(view, rightPanel)

	local allControls = {
		view.SpellBox, view.ResolvedText, view.ExactIDRow, view.TriggerHeader, view.UnitHeader,
		view.ModeHeader, view.OnlyMineRow, view.DispelHeader, view.StealableRow, view.BossOnlyRow,
		view.MinStacksRow, view.MultiSlotRow, view.QueuedRow, view.ItemIDHeader, view.ItemIDBox,
		view.DisplayHeader, view.SizeRow, view.WidthRow, view.HeightRow, view.ShowIconRow,
		view.BarReverseRow, view.PanRow, view.TenthsRow, view.ColorHeader, view.PickerBtn,
		view.GlowRow, view.GlowStyleHeader, view.TextFmtHeader, view.FontSizeRow,
		view.OverlayArtRow, view.OverlayPosHeader, view.OverlayScaleRow, view.OverlayRotateBtn,
		view.OverlayPulseRow, view.OverlayTimerRow, view.PipStyleRow, view.PipCountRow,
		view.PipPosHeader, view.TestStacksBtn,
		view.RangeRow, view.DesatRow, view.PowerGateHeader, view.PowerPctRow,
		view.HealthGateHeader, view.HealthPctRow,
		view.LoadClassHeader, view.LoadSpecHeader, view.TalentHeader, view.TalentIDBox,
		view.KnownHeader, view.KnownIDBox,
		view.InstanceHeader, view.StanceRow, view.CombatOnlyRow, view.OocOnlyRow,
		view.SoundRow, view.SoundKitHeader, view.TestSoundBtn,
		view.GroupHeader, view.NewGroupBtn, view.RenameGroupBox, view.RenameGroupBtn,
		view.DeleteGroupBtn, view.DeleteGroupAllBtn, view.CollapseGroupRow, view.GrowHeader, view.GridColsRow,
		view.DupBtn, view.DelBtn, view.MoveItemBtn,
	}
	local allMaps = {
		view.TabBtns, view.TriggerBtns, view.UnitBtns, view.ModeBtns, view.DispelBtns,
		view.DisplayBtns, view.GlowStyleBtns, view.TextFormatBtns, view.OverlayPosBtns, view.PipPosBtns,
		view.PowerGateBtns, view.HealthGateBtns, view.LoadClassBtns, view.LoadSpecBtns,
		view.InstanceBtns, view.SoundKitBtns, view.GroupBtns, view.GrowBtns,
	}

	view.Refresh = function()
		local win = O() and O().frame
		local padX = (W.SHELL and W.SHELL.pad) or 32
		local w = max(360, (win and win.BodyWidth) or 640)

		for _, b in ipairs(guarded) do settle(b) end
		-- First its on/off, a switch; under it, what to do. Only New aura wears the accent fill: what is
		-- open or running has its name in the accent.
		view.EnableBtn:Refresh()
		view.EnableBtn:ClearAllPoints(); view.EnableBtn:SetPoint("TOPLEFT", view.Toolbar, "TOPLEFT", -4, -2)
		view.EnableLabel:ClearAllPoints(); view.EnableLabel:SetPoint("LEFT", view.EnableBtn, "RIGHT", 6, 0)
		W.Color(view.PreviewBtn.Label, AE.IsPreview() and "accent" or "buttonText")
		W.Color(view.BrowserBtn.Label, S.browserOpen and "accent" or "buttonText")
		W.Color(view.ShareBtn.Label, S.shareOpen and "accent" or "buttonText")
		local bx, by = 0, 34
		for _, b in ipairs({ view.NewBtn, view.BrowserBtn, view.PreviewBtn, view.MoveBtn, view.ShareBtn }) do
			local bw = max(78, b:GetWidth() or 92)
			if bx > 0 and bx + bw > w then bx = 0; by = by + 32 end
			-- Making auras | seeing and placing them | sharing them.
			if bx > 0 and (b == view.PreviewBtn or b == view.ShareBtn) then bx = bx + 14 end
			b:ClearAllPoints(); b:SetPoint("TOPLEFT", view.Toolbar, "TOPLEFT", bx, -by); bx = bx + bw + 6
		end
		local barH = by + 30
		view.Toolbar:ClearAllPoints(); view.Toolbar:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -8); view.Toolbar:SetSize(w, barH)

		local topY = 8 + barH + 8
		if S.shareOpen then
			view.SharePanel:Show(); view.SharePanel:ClearAllPoints(); view.SharePanel:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -topY); view.SharePanel:SetSize(w, 108)
			local sx = 10
			for _, b in ipairs({ view.ExportItemBtn, view.ExportGroupBtn, view.ExportAllBtn, view.ImportBtn }) do
				b:ClearAllPoints(); b:SetPoint("TOPLEFT", view.SharePanel, "TOPLEFT", sx, -10); sx = sx + max(72, b:GetWidth() or 86) + 6
			end
			view.ShareBox:ClearAllPoints(); view.ShareBox:SetPoint("TOPLEFT", view.SharePanel, "TOPLEFT", 10, -40); view.ShareBox:SetWidth(max(120, w - 20))
			view.ShareStatus:ClearAllPoints(); view.ShareStatus:SetPoint("TOPLEFT", view.SharePanel, "TOPLEFT", 10, -70); view.ShareStatus:SetPoint("TOPRIGHT", view.SharePanel, "TOPRIGHT", -10, -70)
			topY = topY + 108 + 8
		else
			view.SharePanel:Hide()
		end
		topY = layoutBrowserDrawer(view, padX, topY, w)

		local stacked = w < 620
		local leftW = stacked and w or 240
		local rightW = stacked and w or max(260, w - leftW - 14)
		local groups, items = AE.GetGroups(), AE.GetItems()
		local cur = currentItem()
		local leftH = layoutLeftTree(view, groups, items, cur, leftW, topY, padX)

		local pad, innerW, ry = 12, rightW - 24, 12
		view.PreviewBox:ClearAllPoints(); view.PreviewBox:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry); view.PreviewBox:SetWidth(innerW); ry = ry + 92

		for _, ctrl in ipairs(allControls) do ctrl:Hide() end
		for _, map in ipairs(allMaps) do for _, b in pairs(map) do b:Hide() end end
		for _, sr in ipairs(view.SuggestRows) do sr:Hide() end
		for _, sb in ipairs(view.SwatchBtns) do sb:Hide() end

		if not cur then
			paintPreview(view, nil, nil, innerW)
		else
			local res = SI and SI.Resolve and SI.Resolve(cur.query, cur.exactID) or { ids = {}, name = cur.name, icon = 134400 }
			local activeGrp = cur.group ~= "" and AE.GetGroup(cur.group) or nil
			paintPreview(view, cur, res, innerW)
			syncInspectorControls(view, cur, groups, activeGrp)

			local tabKeys = {}
			for _, td in ipairs(CFG.tabs) do
				local tbBtn = view.TabBtns[td.key]; tbBtn:Show(); stylePill(tbBtn, S.activeTab == td.key); tabKeys[#tabKeys + 1] = td.key
			end
			ry = layoutPills(rightPanel, view.TabBtns, tabKeys, pad, ry, rightW - pad)
			ry = layoutActiveTab(view, cur, res, groups, activeGrp, ry, pad, innerW, rightW)

			ry = ry + 6
			local fx = pad
			for _, b in ipairs({ view.DupBtn, view.DelBtn, view.MoveItemBtn }) do
				b:Show(); b:ClearAllPoints(); b:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", fx, -ry); fx = fx + max(72, b:GetWidth() or 80) + 8
			end
			ry = ry + 36
		end

		local rightH = max(240, ry)
		rightPanel:ClearAllPoints()
		if stacked then
			rightPanel:SetPoint("TOPLEFT", leftPanel, "BOTTOMLEFT", 0, -14); rightPanel:SetSize(rightW, rightH)
			return topY + leftH + 14 + rightH + 16
		else
			rightPanel:SetPoint("TOPLEFT", leftPanel, "TOPRIGHT", 14, 0)
			local colH = max(leftH, rightH)
			leftPanel:SetHeight(colH); rightPanel:SetSize(rightW, colH)
			return topY + colH + 16
		end
	end

	return view.Refresh()
end

ns.RegisterOptions({
	page = L["Aura Studio"],
	key = "aurastudio",
	icon = "bolt",
	order = 39,
	group = "interface",
	subtitle = L["Build custom buffs, debuffs, missing-buff warnings, cooldowns and procs with multi-rank detection, icons and progress bars."],
	search = "aura studio buff debuff bar icon tracker cooldown proc overlay pips pandemic multi rank templates",
	custom = AS.Build,
	controls = {
		{ kind = "toggle", key = "auraStudio.enabled", label = L["Enable Aura Studio"],
			search = "aura studio buff debuff bar icon tracker cooldown proc overlay pips pandemic multi rank templates" },
	},
})
