-- AzerothRoute Visual Aura Studio Editor (/ar auras): master-detail studio page
-- with group/aura tree, live Icon & Progress Bar preview, spellbook search picker,
-- multi-rank resolution inspector, trigger/display/color/sound configuration, and Mover hooks (GPL-3.0-only).
local ns = AzerothRoute
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local L = ns.L
local AE = ns.AuraEngine
local SI = ns.AuraSpellIndex
local AStr = ns.AuraStrings
if not (AE and ns.RegisterOptions) then return end

local AS = {}
UI.AuraStudio = AS

local floor, max, min, ipairs, pairs, tostring = math.floor, math.max, math.min, ipairs, pairs, tostring
local WHITE = (Theme.Media and Theme.Media("white")) or "Interface\\Buttons\\WHITE8x8"
local function O() return UI.Options end

local SWATCHES = {
	{ 0.28, 0.68, 0.96, 1 }, -- Azure
	{ 0.88, 0.25, 0.22, 1 }, -- Crimson
	{ 0.95, 0.76, 0.24, 1 }, -- Gold
	{ 0.28, 0.80, 0.42, 1 }, -- Emerald
	{ 0.68, 0.35, 0.92, 1 }, -- Violet
	{ 0.96, 0.48, 0.16, 1 }, -- Amber
	{ 0.52, 0.86, 0.98, 1 }, -- Frost
	{ 0.92, 0.92, 0.95, 1 }, -- Silver
}

local TRIGGER_CHOICES = {
	{ key = "buff", label = L["Buff"] },
	{ key = "debuff", label = L["Debuff"] },
	{ key = "missing", label = L["Missing buff"] },
	{ key = "cooldown", label = L["Cooldown"] },
	{ key = "proc", label = L["Proc glow"] },
}

local UNIT_CHOICES = {
	{ key = "player", label = L["Player"] },
	{ key = "target", label = L["Target"] },
	{ key = "focus", label = L["Focus"] },
	{ key = "pet", label = L["Pet"] },
}

local DISPLAY_CHOICES = {
	{ key = "icon", label = L["Icon"] },
	{ key = "bar", label = L["Progress bar"] },
}

local GROW_CHOICES = {
	{ key = "RIGHT", label = L["Grow right"] },
	{ key = "LEFT", label = L["Grow left"] },
	{ key = "UP", label = L["Grow up"] },
	{ key = "DOWN", label = L["Grow down"] },
	{ key = "CENTER_H", label = L["Center horizontal"] },
}

local selectedID
local searchFilter = ""
local showSuggestions = false
local settingSpellBox = false
local shareOpen = false
local builtView

local function safeVisible(o)
	if not (o and o.IsVisible) then return false end
	local v = o:IsVisible()
	if issecretvalue and issecretvalue(v) then return false end
	return v and true or false
end

local function currentItem()
	local items = AE.GetItems()
	if selectedID then
		for _, it in ipairs(items) do
			if it.id == selectedID then return it, items end
		end
	end
	if #items > 0 then
		selectedID = items[1].id
		return items[1], items
	end
	selectedID = nil
	return nil, items
end

function AS.SelectedID()
	local it = currentItem()
	return it and it.id or nil
end

function AS.Select(id)
	selectedID = id
	showSuggestions = false
	if builtView and safeVisible(builtView) then
		local h = builtView.Refresh()
		builtView:SetHeight(h)
		local win = O() and O().frame
		if win and W.ShellBody then W.ShellBody(win, h) end
	end
end

local function relayout()
	if not builtView then return end
	if safeVisible(builtView) then
		local h = builtView.Refresh()
		builtView:SetHeight(h)
		local win = O() and O().frame
		if win and W.ShellBody then W.ShellBody(win, h) end
	else
		builtView.psDirty = true
	end
end

local function makePill(parent, text, onClick)
	local b = W.Button(parent, text, onClick, { height = 24 })
	return b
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
	row.Val:SetWidth(42)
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

function AS.Build(view)
	AS.view = view
	builtView = view

	-- Toolbar
	local bar = CreateFrame("Frame", nil, view)
	bar:SetHeight(32)
	view.Toolbar = bar

	view.EnableBtn = W.Button(bar, L["Aura Studio: Off"], function()
		AE.SetEnabled(not AE.IsEnabled())
		relayout()
	end, { height = 28 })

	view.NewBtn = W.Button(bar, L["+ New aura"], function()
		local groups = AE.GetGroups()
		local gID = groups[1] and groups[1].id or ""
		local cur = AE.SaveItem({
			name = L["New aura"],
			query = "",
			trigger = "buff",
			unit = "player",
			display = "icon",
			group = gID,
		})
		selectedID = cur.id
		showSuggestions = false
		relayout()
	end, { height = 28, primary = true })

	view.TemplateBtn = W.Button(bar, L["+ Class template"], function()
		AE.LoadClassTemplate(nil, false)
		local items = AE.GetItems()
		if #items > 0 then selectedID = items[1].id end
		showSuggestions = false
		relayout()
	end, { height = 28 })

	view.PreviewBtn = W.Button(bar, L["Preview"], function()
		if not AE.IsEnabled() then AE.SetEnabled(true) end
		AE.SetPreview(not AE.IsPreview())
		relayout()
	end, { height = 28 })

	view.MoveBtn = W.Button(bar, L["Move frames"], function()
		if ns.Movers and ns.Movers.Unlock then ns.Movers.Unlock() end
	end, { height = 28 })

	view.ShareBtn = W.Button(bar, L["Import / Export"], function()
		shareOpen = not shareOpen
		relayout()
	end, { height = 28 })

	local sp = CreateFrame("Frame", nil, view)
	Theme.Skin(sp, "panel")
	sp:Hide()
	view.SharePanel = sp

	local function showShareText(str, count)
		if str then
			view.ShareBox:SetText(str)
			if view.ShareBox.HighlightText then view.ShareBox:HighlightText() end
			view.ShareStatus:SetText((L["Exported %d aura(s)."] or "Exported %d aura(s)."):format(count or 0))
		else
			view.ShareStatus:SetText(L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string.")
		end
	end

	view.ExportItemBtn = W.Button(sp, L["Export aura"], function()
		if not AStr then return end
		local cur = currentItem()
		if not cur then
			showShareText(nil, 0)
			return
		end
		showShareText(AStr.ExportItem(cur.id))
	end, { height = 24 })

	view.ExportGroupBtn = W.Button(sp, L["Export group"], function()
		if not AStr then return end
		local cur = currentItem()
		if not (cur and cur.group ~= "") then
			showShareText(nil, 0)
			return
		end
		showShareText(AStr.ExportGroup(cur.group))
	end, { height = 24 })

	view.ExportAllBtn = W.Button(sp, L["Export all"], function()
		if not AStr then return end
		showShareText(AStr.ExportAll())
	end, { height = 24 })

	local sbox = CreateFrame("EditBox", nil, sp)
	Theme.Skin(sbox, "editbox")
	Theme.Font(sbox, "small")
	sbox:SetAutoFocus(false)
	sbox:SetHeight(24)
	sbox:SetText("")
	if sbox.SetScript then
		sbox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	end
	view.ShareBox = sbox

	view.ImportBtn = W.Button(sp, L["Import"], function()
		if not AStr then return end
		local ok, res, err = AStr.Import(sbox:GetText() or "")
		if ok and res then
			if res.itemIDs and res.itemIDs[1] then selectedID = res.itemIDs[1] end
			view.ShareStatus:SetText((L["Imported %d aura(s)."] or "Imported %d aura(s)."):format(res.count or 0))
			relayout()
		else
			view.ShareStatus:SetText(err or L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string.")
		end
	end, { height = 24, primary = true })

	view.ShareStatus = W.Text(sp, "small", "textDim")
	view.ShareStatus:SetJustifyH("LEFT")
	view.ShareStatus:SetText(L["Paste an !AR1:... string to import, or export above."])

	-- Left Panel: Groups & Auras Tree
	local leftPanel = CreateFrame("Frame", nil, view)
	Theme.Skin(leftPanel, "panel")
	view.LeftPanel = leftPanel

	local emptyPanel = CreateFrame("Frame", nil, leftPanel)
	emptyPanel.Text = W.Text(emptyPanel, "small", "textMuted")
	emptyPanel.Text:SetWordWrap(true)
	emptyPanel.Text:SetJustifyH("CENTER")
	emptyPanel.Text:SetText(L["No auras configured yet. Create one or load your class starter pack."])
	emptyPanel.LoadBtn = W.Button(emptyPanel, L["Load class starter auras"], function()
		AE.SetEnabled(true)
		AE.LoadClassTemplate(nil, false)
		local items = AE.GetItems()
		if #items > 0 then selectedID = items[1].id end
		relayout()
	end, { height = 28, primary = true })
	view.EmptyPanel = emptyPanel

	local treeHeaders = {}
	local treeRows = {}
	view.TreeHeaders = treeHeaders
	view.TreeRows = treeRows

	local function getTreeHeader(i)
		local h = treeHeaders[i]
		if h then return h end
		h = W.Text(leftPanel, "small", "accent")
		h:SetJustifyH("LEFT")
		treeHeaders[i] = h
		return h
	end

	local function getTreeRow(i)
		local r = treeRows[i]
		if r then return r end
		r = CreateFrame("Button", nil, leftPanel)
		r:SetHeight(30)
		r:RegisterForClicks("LeftButtonUp")
		W.Hover(r)
		r.SelBg = r:CreateTexture(nil, "BACKGROUND")
		r.SelBg:SetAllPoints()
		r.SelBg:SetTexture(WHITE)
		W.Painter(r.SelBg, function(t) t:SetVertexColor(Theme.Wash("selected")) end)
		r.SelBar = r:CreateTexture(nil, "ARTWORK")
		r.SelBar:SetTexture(WHITE)
		r.SelBar:SetWidth(2)
		r.SelBar:SetPoint("TOPLEFT", 0, 0)
		r.SelBar:SetPoint("BOTTOMLEFT", 0, 0)
		W.Painter(r.SelBar, function(t) t:SetVertexColor(Theme.Accent()) end)
		r.Check = W.Checkbox(r, function()
			if r._itemID then
				local it = AE.GetItem(r._itemID)
				if it then
					AE.ToggleItem(it.id, not it.enabled)
					relayout()
				end
			end
		end)
		r.Check:SetPoint("LEFT", r, "LEFT", 6, 0)
		r.Icon = r:CreateTexture(nil, "ARTWORK")
		r.Icon:SetSize(20, 20)
		r.Icon:SetPoint("LEFT", r.Check, "RIGHT", 6, 0)
		r.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		r.Name = W.Text(r, "small", "text")
		r.Name:SetJustifyH("LEFT")
		r.Name:SetWordWrap(false)
		r.Name:SetPoint("LEFT", r.Icon, "RIGHT", 6, 4)
		r.Name:SetPoint("RIGHT", r, "RIGHT", -6, 0)
		r.Meta = W.Text(r, "small", "textMuted")
		r.Meta:SetJustifyH("LEFT")
		r.Meta:SetWordWrap(false)
		r.Meta:SetPoint("LEFT", r.Icon, "RIGHT", 6, -6)
		r.Meta:SetPoint("RIGHT", r, "RIGHT", -6, 0)
		r:SetScript("OnClick", function(self)
			if self._itemID then AS.Select(self._itemID) end
		end)
		treeRows[i] = r
		return r
	end

	-- Right Panel: Live Preview & Inspector
	local rightPanel = CreateFrame("Frame", nil, view)
	Theme.Skin(rightPanel, "panel")
	view.RightPanel = rightPanel

	-- Live Preview Box
	local pbox = CreateFrame("Frame", nil, rightPanel)
	pbox:SetHeight(84)
	Theme.Skin(pbox, "inset")
	view.PreviewBox = pbox

	local pIconFrame = CreateFrame("Frame", nil, pbox)
	pIconFrame:SetSize(42, 42)
	pIconFrame:SetPoint("CENTER", pbox, "CENTER", 0, 0)
	local pIconBg = pIconFrame:CreateTexture(nil, "BACKGROUND")
	pIconBg:SetAllPoints()
	pIconBg:SetColorTexture(0.05, 0.05, 0.07, 0.94)
	local pIconTex = pIconFrame:CreateTexture(nil, "ARTWORK")
	pIconTex:SetPoint("TOPLEFT", 1, -1)
	pIconTex:SetPoint("BOTTOMRIGHT", -1, 1)
	pIconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local pIconDur = W.Text(pIconFrame, "number", "text")
	pIconDur:SetPoint("CENTER", 0, 0)
	pIconDur:SetText("4.2")
	local pIconCnt = W.Text(pIconFrame, "small", "text")
	pIconCnt:SetPoint("BOTTOMRIGHT", -2, 2)
	pIconCnt:SetText("2")
	pIconFrame._tex = pIconTex
	pIconFrame._dur = pIconDur
	pbox.IconFrame = pIconFrame

	local pBar = CreateFrame("StatusBar", nil, pbox)
	pBar:SetSize(180, 20)
	pBar:SetPoint("CENTER", pbox, "CENTER", 0, 0)
	pBar:SetStatusBarTexture(WHITE)
	pBar:SetMinMaxValues(0, 1)
	pBar:SetValue(0.72)
	local pBarBg = pBar:CreateTexture(nil, "BACKGROUND")
	pBarBg:SetAllPoints()
	pBarBg:SetColorTexture(0.05, 0.05, 0.07, 0.92)
	local pBarIcon = pBar:CreateTexture(nil, "ARTWORK")
	pBarIcon:SetSize(20, 20)
	pBarIcon:SetPoint("RIGHT", pBar, "LEFT", -2, 0)
	pBarIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local pBarName = W.Text(pBar, "small", "text")
	pBarName:SetPoint("LEFT", pBar, "LEFT", 6, 0)
	pBarName:SetText("Aura")
	local pBarDur = W.Text(pBar, "number", "text")
	pBarDur:SetPoint("RIGHT", pBar, "RIGHT", -6, 0)
	pBarDur:SetText("4.2s")
	pbox.Bar = pBar
	pbox.BarIcon = pBarIcon
	pbox.BarName = pBarName
	pbox.BarDur = pBarDur

	-- Spell Input & Live Search Suggestions
	view.SpellBox = W.SearchBox(rightPanel, L["Search spell name or Spell ID..."], function(text, typing)
		if settingSpellBox then return end
		searchFilter = text or ""
		showSuggestions = typing and searchFilter ~= ""
		relayout()
	end)
	view.SpellBox:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		local cur = currentItem()
		local txt = (self:GetText() or ""):match("^%s*(.-)%s*$")
		if cur and txt ~= "" then
			cur.query = txt
			local res = SI and SI.Resolve and SI.Resolve(txt, cur.exactID)
			if res and res.name ~= "" then cur.name = res.name end
			AE.SaveItem(cur)
			showSuggestions = false
			relayout()
		end
	end)

	view.SuggestRows = {}
	for i = 1, 6 do
		local sr = CreateFrame("Button", nil, rightPanel)
		sr:SetHeight(24)
		sr:RegisterForClicks("LeftButtonUp")
		W.Hover(sr)
		sr.Bg = sr:CreateTexture(nil, "BACKGROUND")
		sr.Bg:SetAllPoints()
		sr.Bg:SetColorTexture(0.08, 0.09, 0.12, 0.92)
		sr.Icon = sr:CreateTexture(nil, "ARTWORK")
		sr.Icon:SetSize(18, 18)
		sr.Icon:SetPoint("LEFT", sr, "LEFT", 6, 0)
		sr.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		sr.Label = W.Text(sr, "small", "text")
		sr.Label:SetPoint("LEFT", sr.Icon, "RIGHT", 6, 0)
		sr.Label:SetPoint("RIGHT", sr, "RIGHT", -6, 0)
		sr.Label:SetJustifyH("LEFT")
		sr.Label:SetText("")
		sr:SetScript("OnClick", function(self)
			local cur = currentItem()
			if cur and self._spellName then
				cur.query = self._spellName
				cur.name = self._spellName
				AE.SaveItem(cur)
				showSuggestions = false
				searchFilter = ""
				relayout()
			end
		end)
		sr:Hide()
		view.SuggestRows[i] = sr
	end

	view.ResolvedText = W.Text(rightPanel, "small", "textMuted")
	view.ResolvedText:SetJustifyH("LEFT")
	view.ResolvedText:SetText("")

	local exactCheck, exactRow = makeCheckRow(rightPanel, L["Exact Spell ID only"], function()
		local cur = currentItem()
		if cur then
			cur.exactID = not cur.exactID
			AE.SaveItem(cur)
			relayout()
		end
	end)
	view.ExactIDCheck = exactCheck
	view.ExactIDRow = exactRow

	-- Trigger / Unit / Display Pills
	view.TriggerHeader = W.Text(rightPanel, "small", "textMuted")
	view.TriggerHeader:SetText(L["Trigger"])
	view.TriggerBtns = {}
	for _, sp in ipairs(TRIGGER_CHOICES) do
		view.TriggerBtns[sp.key] = makePill(rightPanel, sp.label, function()
			local cur = currentItem()
			if cur then
				cur.trigger = sp.key
				if sp.key == "debuff" and cur.unit == "player" then cur.unit = "target" end
				AE.SaveItem(cur)
				relayout()
			end
		end)
	end

	view.UnitHeader = W.Text(rightPanel, "small", "textMuted")
	view.UnitHeader:SetText(L["Unit"])
	view.UnitBtns = {}
	for _, sp in ipairs(UNIT_CHOICES) do
		view.UnitBtns[sp.key] = makePill(rightPanel, sp.label, function()
			local cur = currentItem()
			if cur then
				cur.unit = sp.key
				AE.SaveItem(cur)
				relayout()
			end
		end)
	end

	view.DisplayHeader = W.Text(rightPanel, "small", "textMuted")
	view.DisplayHeader:SetText(L["Display"])
	view.DisplayBtns = {}
	for _, sp in ipairs(DISPLAY_CHOICES) do
		view.DisplayBtns[sp.key] = makePill(rightPanel, sp.label, function()
			local cur = currentItem()
			if cur then
				cur.display = sp.key
				AE.SaveItem(cur)
				relayout()
			end
		end)
	end

	-- Sizing & Pandemic Steppers
	view.SizeRow = makeStepper(rightPanel, L["Size"], function(dir)
		local cur = currentItem()
		if cur then cur.size = max(16, min(96, cur.size + dir * 4)); AE.SaveItem(cur); relayout() end
	end)
	view.SizeMinusBtn, view.SizePlusBtn = view.SizeRow.Minus, view.SizeRow.Plus

	view.WidthRow = makeStepper(rightPanel, L["Width"], function(dir)
		local cur = currentItem()
		if cur then cur.width = max(60, min(420, cur.width + dir * 10)); AE.SaveItem(cur); relayout() end
	end)
	view.WidthMinusBtn, view.WidthPlusBtn = view.WidthRow.Minus, view.WidthRow.Plus

	view.HeightRow = makeStepper(rightPanel, L["Height"], function(dir)
		local cur = currentItem()
		if cur then cur.height = max(10, min(48, cur.height + dir * 2)); AE.SaveItem(cur); relayout() end
	end)
	view.HeightMinusBtn, view.HeightPlusBtn = view.HeightRow.Minus, view.HeightRow.Plus

	view.PanRow = makeStepper(rightPanel, L["Pandemic alert"], function(dir)
		local cur = currentItem()
		if cur then cur.pandemic = max(0, min(30, floor(cur.pandemic + dir))); AE.SaveItem(cur); relayout() end
	end)
	view.PanMinusBtn, view.PanPlusBtn = view.PanRow.Minus, view.PanRow.Plus

	local siCheck, siRow = makeCheckRow(rightPanel, L["Show icon"], function()
		local cur = currentItem()
		if cur then cur.showIcon = not cur.showIcon; AE.SaveItem(cur); relayout() end
	end)
	view.ShowIconCheck, view.ShowIconRow = siCheck, siRow

	local omCheck, omRow = makeCheckRow(rightPanel, L["Only mine"], function()
		local cur = currentItem()
		if cur then cur.onlyMine = not cur.onlyMine; AE.SaveItem(cur); relayout() end
	end)
	view.OnlyMineCheck, view.OnlyMineRow = omCheck, omRow

	local coCheck, coRow = makeCheckRow(rightPanel, L["Combat only"], function()
		local cur = currentItem()
		if cur then cur.combatOnly = not cur.combatOnly; AE.SaveItem(cur); relayout() end
	end)
	view.CombatOnlyCheck, view.CombatOnlyRow = coCheck, coRow

	local glCheck, glRow = makeCheckRow(rightPanel, L["Border glow"], function()
		local cur = currentItem()
		if cur then cur.glow = not cur.glow; AE.SaveItem(cur); relayout() end
	end)
	view.GlowCheck, view.GlowRow = glCheck, glRow

	local snCheck, snRow = makeCheckRow(rightPanel, L["Sound alert"], function()
		local cur = currentItem()
		if cur then cur.sound = not cur.sound; AE.SaveItem(cur); relayout() end
	end)
	view.SoundCheck, view.SoundRow = snCheck, snRow

	-- Color Swatches
	view.ColorHeader = W.Text(rightPanel, "small", "textMuted")
	view.ColorHeader:SetText(L["Color"])
	view.SwatchBtns = {}
	for i, col in ipairs(SWATCHES) do
		local sb = CreateFrame("Button", nil, rightPanel)
		sb:SetSize(22, 22)
		sb:RegisterForClicks("LeftButtonUp")
		local bg = sb:CreateTexture(nil, "ARTWORK")
		bg:SetPoint("TOPLEFT", 2, -2)
		bg:SetPoint("BOTTOMRIGHT", -2, 2)
		bg:SetColorTexture(col[1], col[2], col[3], 1)
		sb._tex = bg
		sb:SetScript("OnClick", function()
			local cur = currentItem()
			if cur then
				cur.color = { col[1], col[2], col[3], 1 }
				AE.SaveItem(cur)
				relayout()
			end
		end)
		view.SwatchBtns[i] = sb
	end

	-- Group & Growth Assignment
	view.GroupHeader = W.Text(rightPanel, "small", "textMuted")
	view.GroupHeader:SetText(L["Group"])
	view.GroupBtns = {}
	view.NewGroupBtn = makePill(rightPanel, L["+ New group"], function()
		local groups = AE.GetGroups()
		local g = AE.SaveGroup({ name = L["Group"] .. " " .. (#groups + 1), grow = "RIGHT", spacing = 6 })
		local cur = currentItem()
		if cur then cur.group = g.id; AE.SaveItem(cur) end
		relayout()
	end)

	view.GrowHeader = W.Text(rightPanel, "small", "textMuted")
	view.GrowHeader:SetText(L["Growth"])
	view.GrowBtns = {}
	for _, sp in ipairs(GROW_CHOICES) do
		view.GrowBtns[sp.key] = makePill(rightPanel, sp.label, function()
			local cur = currentItem()
			local grp = cur and cur.group ~= "" and AE.GetGroup(cur.group)
			if grp then
				grp.grow = sp.key
				AE.SaveGroup(grp)
				relayout()
			end
		end)
	end

	-- Item Actions
	view.DupBtn = W.Button(rightPanel, L["Duplicate"], function()
		local cur = currentItem()
		if cur then
			local dup = AE.DuplicateItem(cur.id)
			if dup then selectedID = dup.id end
			relayout()
		end
	end, { height = 26 })

	view.DelBtn = W.Button(rightPanel, L["Delete"], function()
		local cur = currentItem()
		if cur then
			AE.DeleteItem(cur.id)
			selectedID = nil
			relayout()
		end
	end, { height = 26, danger = true })

	view.MoveItemBtn = W.Button(rightPanel, L["Move"], function()
		local cur = currentItem()
		local mKey = cur and (cur.group ~= "" and ("aurastudio_grp_" .. cur.group) or ("aurastudio_item_" .. cur.id))
		if ns.Movers and ns.Movers.Unlock then ns.Movers.Unlock(mKey) end
	end, { height = 26 })

	local function layoutPills(btns, keys, x0, y0, maxW)
		local x, y, lineH = x0, y0, 26
		for _, k in ipairs(keys) do
			local b = btns[k]
			if b and b:IsShown() then
				local bw = max(56, b:GetWidth() or 70)
				if x > x0 and x + bw > maxW then
					x = x0
					y = y + lineH + 4
				end
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", x, -y)
				x = x + bw + 6
			end
		end
		return y + lineH + 8
	end

	view.Refresh = function()
		local win = O() and O().frame
		local padX = (W.SHELL and W.SHELL.pad) or 32
		local w = max(360, (win and win.BodyWidth) or 640)

		-- Toolbar
		W.SetButtonText(view.EnableBtn, AE.IsEnabled() and L["Aura Studio: On"] or L["Aura Studio: Off"])
		stylePill(view.EnableBtn, AE.IsEnabled())
		stylePill(view.PreviewBtn, AE.IsPreview())
		stylePill(view.ShareBtn, shareOpen)
		local bx, by = 0, 2
		for _, b in ipairs({ view.EnableBtn, view.NewBtn, view.TemplateBtn, view.PreviewBtn, view.MoveBtn, view.ShareBtn }) do
			local bw = max(80, b:GetWidth() or 95)
			if bx > 0 and bx + bw > w then
				bx = 0
				by = by + 32
			end
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", bar, "TOPLEFT", bx, -by)
			bx = bx + bw + 6
		end
		local barH = by + 30
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -8)
		bar:SetSize(w, barH)

		local topY = 8 + barH + 8
		if shareOpen then
			view.SharePanel:Show()
			view.SharePanel:ClearAllPoints()
			view.SharePanel:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -topY)
			view.SharePanel:SetSize(w, 96)
			local sx = 10
			for _, b in ipairs({ view.ExportItemBtn, view.ExportGroupBtn, view.ExportAllBtn, view.ImportBtn }) do
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", view.SharePanel, "TOPLEFT", sx, -10)
				sx = sx + max(72, b:GetWidth() or 86) + 6
			end
			view.ShareBox:ClearAllPoints()
			view.ShareBox:SetPoint("TOPLEFT", view.SharePanel, "TOPLEFT", 10, -40)
			view.ShareBox:SetWidth(max(120, w - 20))
			view.ShareStatus:ClearAllPoints()
			view.ShareStatus:SetPoint("TOPLEFT", view.SharePanel, "TOPLEFT", 10, -70)
			view.ShareStatus:SetPoint("TOPRIGHT", view.SharePanel, "TOPRIGHT", -10, -70)
			topY = topY + 96 + 8
		else
			view.SharePanel:Hide()
		end

		local stacked = w < 620
		local leftW = stacked and w or 240
		local rightW = stacked and w or max(260, w - leftW - 14)

		-- Populate Left Tree
		local groups = AE.GetGroups()
		local items = AE.GetItems()
		local cur = currentItem()

		for _, h in ipairs(treeHeaders) do h:Hide() end
		for _, r in ipairs(treeRows) do r:Hide() end

		local ty, hIdx, rIdx = 10, 0, 0
		if #items == 0 then
			emptyPanel:Show()
			emptyPanel:ClearAllPoints()
			emptyPanel:SetPoint("TOPLEFT", leftPanel, "TOPLEFT", 10, -14)
			emptyPanel:SetWidth(leftW - 20)
			emptyPanel.Text:ClearAllPoints()
			emptyPanel.Text:SetPoint("TOPLEFT", emptyPanel, "TOPLEFT", 6, 0)
			emptyPanel.Text:SetPoint("TOPRIGHT", emptyPanel, "TOPRIGHT", -6, 0)
			emptyPanel.LoadBtn:ClearAllPoints()
			emptyPanel.LoadBtn:SetPoint("TOP", emptyPanel.Text, "BOTTOM", 0, -12)
			emptyPanel:SetHeight(90)
			ty = 120
		else
			emptyPanel:Hide()
			local byGroup = { [""] = {} }
			for _, g in ipairs(groups) do byGroup[g.id] = {} end
			for _, it in ipairs(items) do
				local bucket = byGroup[it.group] or byGroup[""]
				bucket[#bucket + 1] = it
			end

			local buckets = {}
			for _, g in ipairs(groups) do
				if #byGroup[g.id] > 0 then
					buckets[#buckets + 1] = { label = g.name .. " (" .. #byGroup[g.id] .. ")", list = byGroup[g.id] }
				end
			end
			if #byGroup[""] > 0 then
				buckets[#buckets + 1] = { label = L["Standalone"] .. " (" .. #byGroup[""] .. ")", list = byGroup[""] }
			end

			for _, bk in ipairs(buckets) do
				hIdx = hIdx + 1
				local hdr = getTreeHeader(hIdx)
				hdr:SetText(bk.label)
				hdr:ClearAllPoints()
				hdr:SetPoint("TOPLEFT", leftPanel, "TOPLEFT", 10, -ty)
				hdr:Show()
				ty = ty + 18
				for _, it in ipairs(bk.list) do
					rIdx = rIdx + 1
					local row = getTreeRow(rIdx)
					row._itemID = it.id
					row:ClearAllPoints()
					row:SetPoint("TOPLEFT", leftPanel, "TOPLEFT", 6, -ty)
					row:SetWidth(leftW - 12)
					local sel = cur and cur.id == it.id
					row.SelBg:SetShown(sel)
					row.SelBar:SetShown(sel)
					row.Check:SetChecked(it.enabled)
					local res = SI and SI.Resolve and SI.Resolve(it.query, it.exactID)
					row.Icon:SetTexture((res and res.icon) or 134400)
					row.Name:SetText(it.name ~= "" and it.name or L["New aura"])
					row.Meta:SetText((it.display == "bar" and L["Progress bar"] or L["Icon"]) .. " · " .. it.trigger)
					row:Show()
					ty = ty + 32
				end
				ty = ty + 6
			end
		end
		local leftH = max(220, ty + 8)
		leftPanel:ClearAllPoints()
		leftPanel:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -topY)
		leftPanel:SetSize(leftW, leftH)

		-- Right Panel: Inspector & Live Preview
		local pad = 12
		local innerW = rightW - pad * 2
		local ry = 12

		pbox:ClearAllPoints()
		pbox:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
		pbox:SetWidth(innerW)
		ry = ry + 92

		if not cur then
			rightPanel:SetSize(rightW, max(leftH, ry + 20))
			pIconFrame:Hide()
			pBar:Hide()
			for _, child in ipairs({
				view.SpellBox, view.ResolvedText, view.ExactIDRow, view.TriggerHeader, view.UnitHeader,
				view.DisplayHeader, view.SizeRow, view.WidthRow, view.HeightRow, view.PanRow,
				view.ShowIconRow, view.OnlyMineRow, view.CombatOnlyRow, view.GlowRow, view.SoundRow,
				view.ColorHeader, view.GroupHeader, view.NewGroupBtn, view.GrowHeader,
				view.DupBtn, view.DelBtn, view.MoveItemBtn,
			}) do
				child:Hide()
			end
			for _, sr in ipairs(view.SuggestRows) do sr:Hide() end
			for _, b in pairs(view.TriggerBtns) do b:Hide() end
			for _, b in pairs(view.UnitBtns) do b:Hide() end
			for _, b in pairs(view.DisplayBtns) do b:Hide() end
			for _, sb in ipairs(view.SwatchBtns) do sb:Hide() end
			for _, gb in pairs(view.GroupBtns) do gb:Hide() end
			for _, gb in pairs(view.GrowBtns) do gb:Hide() end
		else
			local res = SI and SI.Resolve and SI.Resolve(cur.query, cur.exactID) or { ids = {}, name = cur.name, icon = 134400 }

			-- Paint Preview
			if cur.display == "bar" then
				pIconFrame:Hide()
				pBar:Show()
				pBar:SetSize(min(innerW - 36, cur.width), max(12, min(32, cur.height)))
				pBar:SetStatusBarColor(cur.color[1], cur.color[2], cur.color[3], 1)
				pBarIcon:SetTexture(res.icon)
				pBarIcon:SetShown(cur.showIcon)
				pBarName:SetText(res.name ~= "" and res.name or cur.name)
			else
				pBar:Hide()
				pIconFrame:Show()
				local psz = max(24, min(56, cur.size))
				pIconFrame:SetSize(psz, psz)
				pIconTex:SetTexture(res.icon)
				if ns.CombatCore and ns.CombatCore.Border then
					ns.CombatCore.Border(pIconFrame, cur.color[1], cur.color[2], cur.color[3], 0.95, cur.glow and 2 or 1)
				end
			end

			-- SpellBox
			view.SpellBox:Show()
			view.SpellBox:ClearAllPoints()
			view.SpellBox:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			view.SpellBox:SetWidth(innerW)
			settingSpellBox = true
			if showSuggestions then
				view.SpellBox:SetText(searchFilter)
			else
				view.SpellBox:SetText(cur.query or "")
			end
			settingSpellBox = false
			ry = ry + 34

			-- Suggestions
			local suggs = (showSuggestions and SI and SI.SearchKnown) and SI.SearchKnown(searchFilter, 6) or {}
			for i = 1, 6 do
				local sr = view.SuggestRows[i]
				local hit = suggs[i]
				if hit then
					sr._spellName = hit.name
					sr.Icon:SetTexture(hit.icon)
					sr.Label:SetText(hit.name .. " (" .. hit.ranks .. ")")
					sr:ClearAllPoints()
					sr:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
					sr:SetWidth(innerW)
					sr:Show()
					ry = ry + 24
				else
					sr:Hide()
				end
			end
			if #suggs > 0 then ry = ry + 6 end

			-- Resolved Rank Text & Exact ID
			view.ResolvedText:Show()
			view.ResolvedText:ClearAllPoints()
			view.ResolvedText:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			view.ResolvedText:SetWidth(innerW)
			view.ResolvedText:SetText((#res.ids > 0) and (tostring(#res.ids) .. " IDs: " .. table.concat(res.ids, ", ")) or L["Type a spell name or Spell ID"])
			ry = ry + 18

			view.ExactIDRow:Show()
			view.ExactIDCheck:SetChecked(cur.exactID)
			view.ExactIDRow:ClearAllPoints()
			view.ExactIDRow:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			view.ExactIDRow:SetWidth(innerW)
			ry = ry + 26

			-- Trigger
			view.TriggerHeader:Show()
			view.TriggerHeader:ClearAllPoints()
			view.TriggerHeader:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			ry = ry + 16
			local tKeys = {}
			for _, sp in ipairs(TRIGGER_CHOICES) do
				view.TriggerBtns[sp.key]:Show()
				stylePill(view.TriggerBtns[sp.key], cur.trigger == sp.key)
				tKeys[#tKeys + 1] = sp.key
			end
			ry = layoutPills(view.TriggerBtns, tKeys, pad, ry, rightW - pad)

			-- Unit
			local showUnit = (cur.trigger == "buff" or cur.trigger == "debuff" or cur.trigger == "missing")
			view.UnitHeader:SetShown(showUnit)
			if showUnit then
				view.UnitHeader:ClearAllPoints()
				view.UnitHeader:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
				ry = ry + 16
				local uKeys = {}
				for _, sp in ipairs(UNIT_CHOICES) do
					view.UnitBtns[sp.key]:Show()
					stylePill(view.UnitBtns[sp.key], cur.unit == sp.key)
					uKeys[#uKeys + 1] = sp.key
				end
				ry = layoutPills(view.UnitBtns, uKeys, pad, ry, rightW - pad)
			else
				for _, b in pairs(view.UnitBtns) do b:Hide() end
			end

			-- Display
			view.DisplayHeader:Show()
			view.DisplayHeader:ClearAllPoints()
			view.DisplayHeader:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			ry = ry + 16
			for _, sp in ipairs(DISPLAY_CHOICES) do
				view.DisplayBtns[sp.key]:Show()
				stylePill(view.DisplayBtns[sp.key], cur.display == sp.key)
			end
			ry = layoutPills(view.DisplayBtns, { "icon", "bar" }, pad, ry, rightW - pad)

			-- Size Steppers
			if cur.display == "bar" then
				view.SizeRow:Hide()
				view.WidthRow:Show()
				view.WidthRow.Val:SetText(tostring(cur.width))
				view.WidthRow:ClearAllPoints()
				view.WidthRow:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
				view.WidthRow:SetWidth(innerW)
				ry = ry + 28
				view.HeightRow:Show()
				view.HeightRow.Val:SetText(tostring(cur.height))
				view.HeightRow:ClearAllPoints()
				view.HeightRow:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
				view.HeightRow:SetWidth(innerW)
				ry = ry + 28
				view.ShowIconRow:Show()
				view.ShowIconCheck:SetChecked(cur.showIcon)
				view.ShowIconRow:ClearAllPoints()
				view.ShowIconRow:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
				view.ShowIconRow:SetWidth(innerW)
				ry = ry + 24
			else
				view.WidthRow:Hide()
				view.HeightRow:Hide()
				view.ShowIconRow:Hide()
				view.SizeRow:Show()
				view.SizeRow.Val:SetText(tostring(cur.size))
				view.SizeRow:ClearAllPoints()
				view.SizeRow:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
				view.SizeRow:SetWidth(innerW)
				ry = ry + 28
			end

			view.PanRow:Show()
			view.PanRow.Val:SetText(tostring(cur.pandemic) .. "s")
			view.PanRow:ClearAllPoints()
			view.PanRow:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			view.PanRow:SetWidth(innerW)
			ry = ry + 28

			-- Checkboxes
			for _, pair in ipairs({
				{ view.OnlyMineRow, view.OnlyMineCheck, cur.onlyMine },
				{ view.CombatOnlyRow, view.CombatOnlyCheck, cur.combatOnly },
				{ view.GlowRow, view.GlowCheck, cur.glow },
				{ view.SoundRow, view.SoundCheck, cur.sound },
			}) do
				pair[1]:Show()
				pair[2]:SetChecked(pair[3])
				pair[1]:ClearAllPoints()
				pair[1]:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
				pair[1]:SetWidth(innerW)
				ry = ry + 24
			end
			ry = ry + 4

			-- Color Swatches
			view.ColorHeader:Show()
			view.ColorHeader:ClearAllPoints()
			view.ColorHeader:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			ry = ry + 16
			for i, sb in ipairs(view.SwatchBtns) do
				sb:Show()
				sb:ClearAllPoints()
				sb:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad + (i - 1) * 26, -ry)
			end
			ry = ry + 30

			-- Groups & Growth
			view.GroupHeader:Show()
			view.GroupHeader:ClearAllPoints()
			view.GroupHeader:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			ry = ry + 16

			for _, b in pairs(view.GroupBtns) do b:Hide() end
			local gKeys = {}
			for _, g in ipairs(groups) do
				local gb = view.GroupBtns[g.id]
				if not gb then
					gb = makePill(rightPanel, g.name, function()
						local c = currentItem()
						if c then c.group = g.id; AE.SaveItem(c); relayout() end
					end)
					view.GroupBtns[g.id] = gb
				else
					W.SetButtonText(gb, g.name)
				end
				gb:Show()
				stylePill(gb, cur.group == g.id)
				gKeys[#gKeys + 1] = g.id
			end
			if not view.GroupBtns[""] then
				view.GroupBtns[""] = makePill(rightPanel, L["Standalone"], function()
					local c = currentItem()
					if c then c.group = ""; AE.SaveItem(c); relayout() end
				end)
			end
			view.GroupBtns[""]:Show()
			stylePill(view.GroupBtns[""], cur.group == "")
			gKeys[#gKeys + 1] = ""
			ry = layoutPills(view.GroupBtns, gKeys, pad, ry, rightW - pad)

			view.NewGroupBtn:Show()
			view.NewGroupBtn:ClearAllPoints()
			view.NewGroupBtn:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
			ry = ry + 30

			local activeGrp = cur.group ~= "" and AE.GetGroup(cur.group)
			view.GrowHeader:SetShown(activeGrp ~= nil)
			if activeGrp then
				view.GrowHeader:ClearAllPoints()
				view.GrowHeader:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", pad, -ry)
				ry = ry + 16
				local grKeys = {}
				for _, sp in ipairs(GROW_CHOICES) do
					view.GrowBtns[sp.key]:Show()
					stylePill(view.GrowBtns[sp.key], activeGrp.grow == sp.key)
					grKeys[#grKeys + 1] = sp.key
				end
				ry = layoutPills(view.GrowBtns, grKeys, pad, ry, rightW - pad)
			else
				for _, b in pairs(view.GrowBtns) do b:Hide() end
			end

			-- Item Footer Buttons
			ry = ry + 6
			local fx = pad
			for _, b in ipairs({ view.DupBtn, view.DelBtn, view.MoveItemBtn }) do
				b:Show()
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", fx, -ry)
				fx = fx + max(72, b:GetWidth() or 80) + 8
			end
			ry = ry + 36
		end

		local rightH = max(240, ry)
		rightPanel:ClearAllPoints()
		if stacked then
			rightPanel:SetPoint("TOPLEFT", leftPanel, "BOTTOMLEFT", 0, -14)
			rightPanel:SetSize(rightW, rightH)
			return topY + leftH + 14 + rightH + 16
		else
			rightPanel:SetPoint("TOPLEFT", leftPanel, "TOPRIGHT", 14, 0)
			local colH = max(leftH, rightH)
			leftPanel:SetHeight(colH)
			rightPanel:SetSize(rightW, colH)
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
	search = "aura studio buff debuff bar icon tracker cooldown proc pandemic multi rank",
	custom = AS.Build,
	controls = {
		{ kind = "toggle", key = "auraStudio.enabled", label = L["Enable Aura Studio"],
			search = "aura studio buff debuff bar icon tracker cooldown proc pandemic multi rank" },
	},
})
