-- TooltipStudio.lua: Interactive visual Tooltip Studio for AzerothRoute_Options (/ar tooltips).
-- Rebuilds the full PrettyTooltip live-click preview editor with AzerothRoute native showcases,
-- Auction & Gear / Pet & Minion previews, 4-tab inspector, live ID lookup, and zero skin-name branching.
local ns = AzerothRoute
if not (ns and ns.RegisterOptions) then return end

local TT = ns.TT
local Samples = ns.UI and ns.UI.TooltipSamples
local W = ns.Widgets
local Theme = ns.Theme
if not (TT and Samples and W and Theme) then return end
local L = Samples.L

local floor, max, min = math.floor, math.max, math.min
local WHITE = (Theme.Media and Theme.Media("white")) or "Interface\\Buttons\\WHITE8x8"

local function O() return ns.UI and ns.UI.Options end

local TS = {}
ns.UI = ns.UI or {}
ns.UI.TooltipStudio = TS

TT.openEditor = function()
	if ns.Fire then ns.Fire("SHOW_OPTIONS", "tooltips") end
end

local CFG = {
	tabs = {
		{ key = "part",     label = L["Part"] },
		{ key = "style",    label = L["Style"] },
		{ key = "azeroth",  label = "AzerothRoute" },
		{ key = "behavior", label = L["Behavior"] },
	},
	swatches = {
		{ 1.00, 0.82, 0.28 }, { 0.95, 0.92, 0.84 }, { 0.65, 0.92, 0.68 }, { 0.48, 0.80, 0.98 },
		{ 0.78, 0.56, 0.98 }, { 1.00, 0.54, 0.24 }, { 1.00, 0.36, 0.34 }, { 0.62, 0.65, 0.70 },
	},
	backdrops = {
		{ value = "azeroth",   text = L["AzerothRoute Theme"] },
		{ value = "automatic", text = L["Automatic"] },
		{ value = "flat",      text = L["Flat"] },
		{ value = "native",    text = L["Blizzard Border"] },
		{ value = "dialogue",  text = "DialogueUI" },
	},
	durabilities = {
		{ value = "bar",  text = L["Visual Bar"] },
		{ value = "text", text = L["Text"] },
		{ value = "icon", text = L["Icon"] },
	},
	partOutlines = {
		{ value = "__INHERIT__",  text = L["Same as global"] },
		{ value = "NONE",         text = L["None"] },
		{ value = "OUTLINE",      text = L["Outline"] },
		{ value = "THICKOUTLINE", text = L["Thick outline"] },
	},
	globalOutlines = {
		{ value = "NONE",         text = L["None"] },
		{ value = "OUTLINE",      text = L["Outline"] },
		{ value = "THICKOUTLINE", text = L["Thick outline"] },
	},
	originalKeys = {
		{ value = "ALT",   text = "ALT" },
		{ value = "SHIFT", text = "SHIFT" },
		{ value = "CTRL",  text = "CTRL" },
		{ value = "NONE",  text = L["Off"] },
	},
	detailsKeys = {
		{ value = "SHIFT",  text = "SHIFT" },
		{ value = "ALT",    text = "ALT" },
		{ value = "CTRL",   text = "CTRL" },
		{ value = "ALWAYS", text = L["Always"] },
	},
	panelTypes = {
		{ key = "itemPanels",    label = L["Items"] },
		{ key = "unitPanels",    label = L["Players, Pets, and NPCs"] },
		{ key = "spellPanels",   label = L["Spells"] },
		{ key = "objectPanels",  label = L["Herbs, Ore & Objects"] },
		{ key = "auraPanels",    label = L["Buffs and Debuffs"] },
		{ key = "questPanels",   label = L["Quests"] },
		{ key = "imbuePanels",   label = L["Weapon Imbues"] },
		{ key = "macroPanels",   label = L["Macros"] },
		{ key = "petPanels",     label = L["Pet Abilities"] },
		{ key = "minimapPanels", label = L["Minimap"] },
		{ key = "taxiPanels",    label = L["Flight Paths"] },
		{ key = "mailPanels",    label = L["Mail"] },
	},
}

local S = {
	category = "item",
	sampleIndex = 1,
	selectedPart = "title",
	inspectorTab = "part",
	liveModel = nil,
	liveQuery = "",
	liveStatus = nil,
	settingIDBox = false,
	builtView = nil,
}

local function safeVisible(f)
	if not f then return false end
	if f.IsShown then return f:IsShown() == true end
	return true
end

local function styleCard(f)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetTexture(WHITE)
	W.Painter(bg, function(t) t:SetVertexColor(Theme.Color("panel")) end)
	if Theme.Skin then Theme.Skin(f, "panel") end
	return bg
end

local function stylePill(btn, active)
	if not btn then return end
	btn.psPrimary = active and true or false
	if W.RepaintButton then W.RepaintButton(btn) end
end

local function percentText(v)
	return floor((tonumber(v) or 0) * 100 + 0.5) .. "%"
end

local function intText(v)
	return tostring(floor((tonumber(v) or 0) + 0.5))
end

local function firstPartKey(catKey)
	local parts = Samples.partsFor(catKey)
	return parts[1] and parts[1].key or "title"
end

local function ensureValidPart()
	local parts = Samples.partsFor(S.category)
	for _, el in ipairs(parts) do
		if el.key == S.selectedPart then return S.selectedPart, el end
	end
	S.selectedPart = firstPartKey(S.category)
	for _, el in ipairs(parts) do
		if el.key == S.selectedPart then return S.selectedPart, el end
	end
	return S.selectedPart, nil
end

local function partFontChoices()
	local out = { { value = "__AUTO__", text = L["Automatic"] } }
	for _, name in ipairs(TT.fontNames and TT.fontNames() or {}) do
		out[#out + 1] = { value = name, text = name, font = TT.fontPath and TT.fontPath(name) or nil }
	end
	return out
end

local function globalFontChoices()
	local out = { { value = "__DEFAULT__", text = L["Game default"] } }
	for _, name in ipairs(TT.fontNames and TT.fontNames() or {}) do
		out[#out + 1] = { value = name, text = name, font = TT.fontPath and TT.fontPath(name) or nil }
	end
	return out
end

local function layoutPillList(panel, btns, keys, x0, y0, maxW)
	local x, y, h = x0, y0, 26
	for _, k in ipairs(keys) do
		local b = btns[k]
		if b and (not b.IsShown or b:IsShown()) then
			local bw = max(54, b:GetWidth() or 72)
			if x > x0 and x + bw > maxW then
				x = x0
				y = y + h + 6
			end
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
			x = x + bw + 6
		end
	end
	return y + h + 8
end

local function openColorPicker(initialColor, onPick)
	local c = initialColor or { 1, 0.82, 0.28 }
	local cpf = rawget(_G, "ColorPickerFrame")
	if type(cpf) == "table" and cpf.SetupColorPickerAndShow then
		cpf:SetupColorPickerAndShow({
			r = c[1] or 1, g = c[2] or 1, b = c[3] or 1,
			hasOpacity = false,
			swatchFunc = function()
				local r, g, b = cpf:GetColorRGB()
				onPick({ r, g, b })
			end,
			cancelFunc = function() onPick(initialColor) end,
		})
	else
		onPick({ c[1] or 1, c[2] or 0.82, c[3] or 0.28 })
	end
end

local function createSelectionHighlight(stage)
	local box = CreateFrame("Frame", nil, stage)
	box:Hide()
	if box.SetFrameLevel then box:SetFrameLevel((stage:GetFrameLevel() or 1) + 8) end
	box.edges = {}
	for i = 1, 4 do
		local tex = box:CreateTexture(nil, "OVERLAY")
		tex:SetTexture(WHITE)
		box.edges[i] = tex
	end
	box.edges[1]:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	box.edges[1]:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
	box.edges[1]:SetHeight(2)
	box.edges[2]:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
	box.edges[2]:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
	box.edges[2]:SetHeight(2)
	box.edges[3]:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	box.edges[3]:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
	box.edges[3]:SetWidth(2)
	box.edges[4]:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
	box.edges[4]:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
	box.edges[4]:SetWidth(2)
	W.Painter(box, function()
		local r, g, b = Theme.Accent()
		for i = 1, 4 do box.edges[i]:SetVertexColor(r, g, b, 0.95) end
	end, true)
	return box
end

local function paintHighlightAndHits(view, panel)
	local hits = panel and panel.hits or {}
	local hitPool = view.HitButtons
	for _, b in ipairs(hitPool) do b:Hide() end

	local matchedRegion
	local stageLevel = (panel and panel.GetFrameLevel and panel:GetFrameLevel() or 1) + 4
	for index, hit in ipairs(hits) do
		if hit.region then
			local btn = hitPool[index]
			if not btn then
				btn = CreateFrame("Button", nil, view.Stage)
				if W.Hover then W.Hover(btn) end
				btn:SetScript("OnClick", function(self)
					if self._partKey then
						S.selectedPart = self._partKey
						S.inspectorTab = "part"
						TS.Relayout()
					end
				end)
				hitPool[index] = btn
			end
			btn._partKey = hit.key
			if btn.SetFrameLevel then btn:SetFrameLevel(stageLevel) end
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", hit.region, "TOPLEFT", -2, 2)
			btn:SetPoint("BOTTOMRIGHT", hit.region, "BOTTOMRIGHT", 2, -2)
			btn:Show()
			if hit.key == S.selectedPart and not matchedRegion then
				matchedRegion = hit.region
			end
		end
	end

	local hl = view.Highlight
	if matchedRegion then
		hl:ClearAllPoints()
		hl:SetPoint("TOPLEFT", matchedRegion, "TOPLEFT", -3, 3)
		hl:SetPoint("BOTTOMRIGHT", matchedRegion, "BOTTOMRIGHT", 3, -3)
		local r, g, b = Theme.Accent()
		for i = 1, 4 do hl.edges[i]:SetVertexColor(r, g, b, 0.95) end
		hl:Show()
	else
		hl:Hide()
	end
end

local function renderPreviewOnly(view)
	if not (view and view.Stage and view.PreviewAnchor) then return end
	local model, dataType
	if S.liveModel and (S.category == "item" or S.category == "spell") then
		model = S.liveModel
		local cat = Samples.byKey[S.category]
		dataType = cat and cat.dataType
	else
		model, dataType = Samples.model(S.category, S.sampleIndex)
	end
	if not (model and dataType and TT.TooltipTypes and TT.TooltipTypes[dataType]) then return end
	local panel = TT.ui.renderPreview(view.PreviewAnchor, model, dataType)
	view.PreviewPanel = panel
	if panel then
		local pw = max(220, panel.width or (panel.GetWidth and panel:GetWidth()) or 260)
		local ph = max(120, (panel.GetHeight and panel:GetHeight()) or 220)
		local stageW = max(260, (view.Stage.GetWidth and view.Stage:GetWidth()) or 320)
		local scale = min(1, max(0.65, (stageW - 24) / pw))
		if view.PreviewAnchor.SetScale then view.PreviewAnchor:SetScale(scale) end
		view.PreviewAnchor:SetSize(pw, ph)
		view.PreviewAnchor:ClearAllPoints()
		view.PreviewAnchor:SetPoint("TOP", view.Stage, "TOP", 0, -floor(16 / scale))
		local neededH = max(220, floor(ph * scale + 36))
		view.Stage:SetHeight(neededH)
		paintHighlightAndHits(view, panel)
	end
end

local function buildToolbarAndPreview(view)
	local bar = CreateFrame("Frame", nil, view)
	view.Toolbar = bar
	view.EnableLabel = W.Text(bar, "label", "text")
	view.EnableLabel:SetText(L["Enable Pretty Tooltips"])
	view.EnableBtn = W.Switch(bar, function() return TT.option("enabled") end, function(on)
		TT.setOption("enabled", on)
		TS.Relayout()
	end, L["Enable Pretty Tooltips"])
	view.CategoryBtns = {}
	for _, cat in ipairs(Samples.categories) do
		local cKey = cat.key
		view.CategoryBtns[cKey] = W.Button(bar, L[cat.label] or cat.label, function()
			TS.SelectCategory(cKey)
		end, { height = 26 })
	end
	-- Resets ask with a second click: what they put back can't be undone.
	view.ResetAllBtn = W.ConfirmFor(W.Button(bar, L["Reset all styles"], nil, { height = 28 }), function() return "all" end, function()
		if TT.resetStyles then TT.resetStyles() end
		TS.Relayout()
	end)

	local lp = CreateFrame("Frame", nil, view)
	styleCard(lp)
	view.LeftPanel = lp
	view.SampleBtns = {}

	view.IDBox = W.SearchBox(lp, L["Item ID or shift-click link"], function(txt)
		if S.settingIDBox then return end
		S.liveQuery = txt or ""
		if S.liveQuery == "" then
			S.liveModel = nil
			S.liveStatus = nil
			TS.Relayout()
		end
	end)
	view.IDBox:SetHeight(24)
	view.IDBox:SetScript("OnEnterPressed", function(self)
		TS.LookupID(self:GetText())
		if self.ClearFocus then self:ClearFocus() end
	end)
	view.LookupBtn = W.Button(lp, L["Preview ID"], function()
		TS.LookupID(view.IDBox:GetText())
	end, { height = 24 })
	view.IDStatus = W.Text(lp, "small", "textMuted")
	view.IDStatus:SetJustifyH("LEFT")
	view.IDStatus:SetText("")

	local stage = CreateFrame("Frame", nil, lp)
	styleCard(stage)
	view.Stage = stage
	local anchor = CreateFrame("Frame", nil, stage)
	anchor:SetSize(260, 180)
	view.PreviewAnchor = anchor
	view.Highlight = createSelectionHighlight(stage)
	view.HitButtons = {}

	view.HintText = W.Text(lp, "small", "textDim")
	view.HintText:SetJustifyH("CENTER")
	view.HintText:SetWordWrap(true)
	view.HintText:SetText(L["Click any part of the preview to restyle it."])
end

local function partKey()
	local k = ensureValidPart()
	return k
end

local function buildPartTab(rp, view)
	local p = {}
	view.PartRows = p
	p.PartDrop = W.Dropdown(rp, L["Selected element"], nil, function()
		local out = {}
		for _, el in ipairs(Samples.partsFor(S.category)) do
			out[#out + 1] = { value = el.key, text = L[el.label] or el.label }
		end
		return out
	end, nil, nil, {
		get = function() return partKey() end,
		set = function(v) S.selectedPart = v; TS.Relayout() end,
	})
	p.PartNote = W.Text(rp, "small", "textMuted")
	p.PartNote:SetJustifyH("LEFT")
	p.PartNote:SetWordWrap(true)

	p.FontDrop = W.Dropdown(rp, L["Font"], nil, partFontChoices, nil, nil, {
		faces = true, reset = true,
		get = function()
			return TT.elementSetting(partKey(), "font") or "__AUTO__"
		end,
		set = function(v)
			TT.setElementSetting(partKey(), "font", (v == "__AUTO__" or v == nil) and nil or v)
			TS.Relayout()
		end,
	})
	p.SizeSlider = W.Slider(rp, L["Size"], nil, 8, 32, 1, intText, nil, nil, {
		get = function() return TT.elementValue(partKey(), "size", S.category) or 12 end,
		set = function(v)
			TT.setElementSetting(partKey(), "size", v)
			renderPreviewOnly(view)
		end,
	})

	view.PartColorLabel = W.Text(rp, "small", "textMuted")
	view.PartColorLabel:SetText(L["Color"])
	view.PartSwatches = {}
	for i, sw in ipairs(CFG.swatches) do
		local sb = CreateFrame("Button", nil, rp)
		sb:SetSize(20, 20)
		local tex = sb:CreateTexture(nil, "ARTWORK")
		tex:SetAllPoints()
		tex:SetTexture(WHITE)
		tex:SetVertexColor(sw[1], sw[2], sw[3], 1)
		sb:SetScript("OnClick", function()
			TT.setElementSetting(partKey(), "color", { sw[1], sw[2], sw[3] })
			TS.Relayout()
		end)
		view.PartSwatches[i] = sb
	end
	view.PartPickerBtn = W.Button(rp, L["Color picker"], function()
		local cur = TT.elementValue(partKey(), "color", S.category)
		openColorPicker(cur, function(picked)
			TT.setElementSetting(partKey(), "color", picked)
			TS.Relayout()
		end)
	end, { height = 22 })
	view.PartAutoColorBtn = W.Button(rp, L["Automatic"], function()
		TT.setElementSetting(partKey(), "color", nil)
		TS.Relayout()
	end, { height = 22 })

	p.OutlineDrop = W.Dropdown(rp, L["Outline"], nil, CFG.partOutlines, nil, nil, {
		reset = true,
		get = function()
			return TT.elementSetting(partKey(), "outline") or "__INHERIT__"
		end,
		set = function(v)
			TT.setElementSetting(partKey(), "outline", (v == "__INHERIT__" or v == nil) and nil or v)
			TS.Relayout()
		end,
	})
	p.CapsToggle = W.Toggle(rp, L["All caps"], nil, nil, nil, {
		reset = true,
		get = function() return TT.elementValue(partKey(), "caps", S.category) and true or false end,
		set = function(v)
			TT.setElementSetting(partKey(), "caps", v)
			TS.Relayout()
		end,
	})
	view.ResetPartBtn = W.ConfirmFor(W.Button(rp, L["Reset this part"], nil, { height = 24 }), partKey, function(part)
		if TT.resetElement then TT.resetElement(part) end
		TS.Relayout()
	end)
end

local function buildStyleTab(rp, view)
	local s = {}
	view.StyleRows = s
	s.BackdropDrop = W.Dropdown(rp, L["Backdrop style"], "tooltips.backdropStyle", CFG.backdrops)
	s.DurabilityDrop = W.Dropdown(rp, L["Durability style"], "tooltips.durabilityStyle", CFG.durabilities)
	s.ParchmentToggle = W.Toggle(rp, L["Quest parchment"], "tooltips.questParchment")
	s.TitleFontDrop = W.Dropdown(rp, L["Title font"], nil, globalFontChoices, nil, nil, {
		faces = true, reset = true,
		get = function() return TT.option("titleFont") or "__DEFAULT__" end,
		set = function(v)
			TT.setOption("titleFont", (v == "__DEFAULT__" or v == nil) and nil or v)
			TS.Relayout()
		end,
	})
	s.BodyFontDrop = W.Dropdown(rp, L["Body font"], nil, globalFontChoices, nil, nil, {
		faces = true, reset = true,
		get = function() return TT.option("bodyFont") or "__DEFAULT__" end,
		set = function(v)
			TT.setOption("bodyFont", (v == "__DEFAULT__" or v == nil) and nil or v)
			TS.Relayout()
		end,
	})
	s.TitleOutlineDrop = W.Dropdown(rp, L["Title outline"], "tooltips.titleOutline", CFG.globalOutlines)
	s.BodyOutlineDrop = W.Dropdown(rp, L["Body outline"], "tooltips.bodyOutline", CFG.globalOutlines)
	s.ShowIconToggle = W.Toggle(rp, L["Show icon"], nil, nil, nil, {
		reset = true,
		get = function() return TT.option("icon", S.category) ~= false end,
		set = function(v)
			TT.setTooltipSetting(S.category, "icon", v)
			TS.Relayout()
		end,
	})
	s.IconRightToggle = W.Toggle(rp, L["Icon on the right"], "tooltips.iconRight")
	s.ItemLvlBadgeToggle = W.Toggle(rp, L["Item level badge"], "tooltips.itemLevelBadge")
	s.UnitLvlBadgeToggle = W.Toggle(rp, L["Unit level badge"], "tooltips.unitLevelBadge")
	s.StatColorsToggle = W.Toggle(rp, L["Stat colors"], "tooltips.statColors")
	s.StatMarkersToggle = W.Toggle(rp, L["Stat markers"], "tooltips.statMarkers")
	s.QualityTintToggle = W.Toggle(rp, L["Quality tint"], "tooltips.qualityTint")
	s.SeparatorsToggle = W.Toggle(rp, L["Separators"], "tooltips.separators")
	s.BackdropAlpha = W.Slider(rp, L["Backdrop opacity"], "tooltips.backdropAlpha", 0.2, 1.0, 0.05, percentText)
	s.GlowAlpha = W.Slider(rp, L["Glow opacity"], "tooltips.glowAlpha", 0.0, 1.0, 0.05, percentText)
	s.Padding = W.Slider(rp, L["Padding"], "tooltips.padding", 8, 32, 1, intText)
	s.MinWidth = W.Slider(rp, L["Minimum width"], "tooltips.minWidth", 180, 420, 10, intText)
	s.Scale = W.Slider(rp, L["Tooltip scale"], "tooltips.tooltipScale", 0.6, 1.5, 0.05, percentText)
	s.FontScale = W.Slider(rp, L["Font scale"], "tooltips.fontScale", 0.7, 1.4, 0.05, percentText)
	view.ResetTypeBtn = W.ConfirmFor(W.Button(rp, L["Reset this type"], nil, { height = 24 }), function() return S.category end, function(kind)
		if TT.resetTooltipStyles then TT.resetTooltipStyles(kind) end
		TS.Relayout()
	end)
end

local function buildAzerothTab(rp, view)
	view.AzerothRows = {
		W.Toggle(rp, L["Auction House prices section"], "tooltips.arAuctionSection"),
		W.Toggle(rp, L["GearScore, Off-Spec & Marks"], "tooltips.arGearSection"),
		W.Toggle(rp, L["Codex sources & unit mounts"], "tooltips.arSourcesSection"),
		W.Toggle(rp, L["Quest objectives on tooltips"], "tooltips.arQuestsSection"),
		W.Toggle(rp, L["Dedicated Pet & Minion layout"], "tooltips.arPetSection"),
		W.Toggle(rp, L["Disenchant values"], "tooltips.disenchant"),
		W.Toggle(rp, L["Gathering loot tables"], "tooltips.gatheringLoot"),
		W.Toggle(rp, L["Vendor sell price"], "tooltips.sellPrice"),
		W.Toggle(rp, L["Spell power scaling"], "tooltips.spellPower"),
		W.Toggle(rp, L["Unit health bar"], "tooltips.unitHealthBar"),
		W.Toggle(rp, L["Show item & spell IDs"], "tooltips.showIDs"),
	}
end

local function buildBehaviorTab(rp, view)
	local list = {}
	for _, pt in ipairs(CFG.panelTypes) do
		list[#list + 1] = W.Toggle(rp, pt.label, "tooltips." .. pt.key)
	end
	list[#list + 1] = W.Toggle(rp, L["Objects follow cursor"], "tooltips.cursorObjects")
	list[#list + 1] = W.Toggle(rp, L["Disable cursor anchor in combat"], "tooltips.cursorDisableInCombat")
	list[#list + 1] = W.Toggle(rp, L["Hide tooltips in combat"], "tooltips.hideInCombat")
	list[#list + 1] = W.Toggle(rp, L["Fade out after leaving"], "tooltips.fadeTooltips")
	list[#list + 1] = W.Dropdown(rp, L["Original tooltip key"], "tooltips.originalKey", CFG.originalKeys)
	list[#list + 1] = W.Dropdown(rp, L["Extra details key"], "tooltips.detailsKey", CFG.detailsKeys)
	view.BehaviorRows = list
end

local STYLE_ROW_ORDER = {
	"BackdropDrop", "DurabilityDrop", "ParchmentToggle", "TitleFontDrop", "BodyFontDrop",
	"TitleOutlineDrop", "BodyOutlineDrop", "ShowIconToggle", "IconRightToggle",
	"ItemLvlBadgeToggle", "UnitLvlBadgeToggle", "StatColorsToggle", "StatMarkersToggle",
	"QualityTintToggle", "SeparatorsToggle", "BackdropAlpha", "GlowAlpha",
	"Padding", "MinWidth", "Scale", "FontScale",
}

local function placeRow(row, rp, pad, innerW, y)
	row:Show()
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -y)
	local h = W.LayoutRow and W.LayoutRow(row, innerW) or 32
	if row.Refresh then row:Refresh() end
	return y + h + 2
end

local function hideAllInspector(view)
	for _, r in pairs(view.PartRows) do if r and r.Hide then r:Hide() end end
	for _, sb in ipairs(view.PartSwatches) do sb:Hide() end
	view.PartColorLabel:Hide()
	view.PartPickerBtn:Hide()
	view.PartAutoColorBtn:Hide()
	view.ResetPartBtn:Hide()
	for _, r in pairs(view.StyleRows) do r:Hide() end
	view.ResetTypeBtn:Hide()
	for _, r in ipairs(view.AzerothRows) do r:Hide() end
	for _, r in ipairs(view.BehaviorRows) do r:Hide() end
end

local function layoutInspector(view, rightW)
	local rp, pad = view.RightPanel, 12
	local innerW = max(200, rightW - pad * 2)
	local tabKeys = {}
	for _, t in ipairs(CFG.tabs) do
		local b = view.TabBtns[t.key]
		b:Show()
		stylePill(b, S.inspectorTab == t.key)
		tabKeys[#tabKeys + 1] = t.key
	end
	local ry = layoutPillList(rp, view.TabBtns, tabKeys, pad, 10, rightW - pad)
	hideAllInspector(view)

	if S.inspectorTab == "part" then
		local _, el = ensureValidPart()
		local p = view.PartRows
		ry = placeRow(p.PartDrop, rp, pad, innerW, ry)
		if el and el.note and el.note ~= "" then
			p.PartNote:SetText(L[el.note] or el.note)
			p.PartNote:SetWidth(innerW)
			p.PartNote:ClearAllPoints()
			p.PartNote:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry)
			p.PartNote:Show()
			ry = ry + max(16, math.ceil((p.PartNote.GetStringHeight and p.PartNote:GetStringHeight()) or 14)) + 6
		end
		ry = placeRow(p.FontDrop, rp, pad, innerW, ry)
		ry = placeRow(p.SizeSlider, rp, pad, innerW, ry)

		view.PartColorLabel:Show()
		view.PartColorLabel:ClearAllPoints()
		view.PartColorLabel:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry)
		ry = ry + 18
		for i, sb in ipairs(view.PartSwatches) do
			sb:Show()
			sb:ClearAllPoints()
			sb:SetPoint("TOPLEFT", rp, "TOPLEFT", pad + (i - 1) * 26, -ry)
		end
		ry = ry + 26
		view.PartPickerBtn:Show()
		view.PartPickerBtn:ClearAllPoints()
		view.PartPickerBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -ry)
		view.PartAutoColorBtn:Show()
		view.PartAutoColorBtn:ClearAllPoints()
		view.PartAutoColorBtn:SetPoint("LEFT", view.PartPickerBtn, "RIGHT", 8, 0)
		ry = ry + 30

		ry = placeRow(p.OutlineDrop, rp, pad, innerW, ry)
		ry = placeRow(p.CapsToggle, rp, pad, innerW, ry)
		view.ResetPartBtn:Show()
		view.ResetPartBtn:ClearAllPoints()
		view.ResetPartBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -(ry + 4))
		ry = ry + 34
	elseif S.inspectorTab == "style" then
		for _, k in ipairs(STYLE_ROW_ORDER) do
			ry = placeRow(view.StyleRows[k], rp, pad, innerW, ry)
		end
		view.ResetTypeBtn:Show()
		view.ResetTypeBtn:ClearAllPoints()
		view.ResetTypeBtn:SetPoint("TOPLEFT", rp, "TOPLEFT", pad, -(ry + 4))
		ry = ry + 34
	elseif S.inspectorTab == "azeroth" then
		for _, r in ipairs(view.AzerothRows) do
			ry = placeRow(r, rp, pad, innerW, ry)
		end
	elseif S.inspectorTab == "behavior" then
		for _, r in ipairs(view.BehaviorRows) do
			ry = placeRow(r, rp, pad, innerW, ry)
		end
	end
	return max(340, ry + 12)
end

local function layoutLeftStage(view, leftW)
	local lp, pad = view.LeftPanel, 12
	local cat = Samples.byKey[S.category] or Samples.categories[1]
	for _, b in pairs(view.SampleBtns) do b:Hide() end
	local sKeys = {}
	for idx, entry in ipairs(cat.samples) do
		local b = view.SampleBtns[idx]
		if not b then
			b = W.Button(lp, L[entry.label] or entry.label, function()
				TS.SelectSample(b._idx)
			end, { height = 24 })
			view.SampleBtns[idx] = b
		end
		b._idx = idx
		if W.SetButtonText then W.SetButtonText(b, L[entry.label] or entry.label) end
		b:Show()
		stylePill(b, S.sampleIndex == idx and not S.liveModel)
		sKeys[#sKeys + 1] = idx
	end
	local ly = layoutPillList(lp, view.SampleBtns, sKeys, pad, 10, leftW - pad)

	if cat.searchable then
		S.settingIDBox = true
		view.IDBox:SetText(S.liveQuery or "")
		if W.SetSearchPlaceholder and cat.searchPrompt then
			W.SetSearchPlaceholder(view.IDBox, L[cat.searchPrompt] or cat.searchPrompt)
		end
		S.settingIDBox = false
		view.IDBox:Show()
		view.LookupBtn:Show()
		view.IDBox:ClearAllPoints()
		view.IDBox:SetPoint("TOPLEFT", lp, "TOPLEFT", pad, -ly)
		local btnW = max(72, view.LookupBtn:GetWidth() or 86)
		view.IDBox:SetWidth(max(110, leftW - pad * 2 - btnW - 8))
		view.LookupBtn:ClearAllPoints()
		view.LookupBtn:SetPoint("LEFT", view.IDBox, "RIGHT", 8, 0)
		ly = ly + 30
		if S.liveStatus and S.liveStatus ~= "" then
			view.IDStatus:SetText(S.liveStatus)
			view.IDStatus:SetWidth(leftW - pad * 2)
			view.IDStatus:ClearAllPoints()
			view.IDStatus:SetPoint("TOPLEFT", lp, "TOPLEFT", pad, -ly)
			view.IDStatus:Show()
			ly = ly + 18
		else
			view.IDStatus:Hide()
		end
	else
		view.IDBox:Hide()
		view.LookupBtn:Hide()
		view.IDStatus:Hide()
	end

	view.Stage:ClearAllPoints()
	view.Stage:SetPoint("TOPLEFT", lp, "TOPLEFT", pad, -ly)
	view.Stage:SetWidth(max(240, leftW - pad * 2))
	renderPreviewOnly(view)
	local stageH = view.Stage:GetHeight() or 220
	ly = ly + stageH + 10

	local _, el = ensureValidPart()
	local partName = (el and (L[el.label] or el.label)) or S.selectedPart
	view.HintText:SetText(L["Click any part of the preview to restyle it."] .. " (" .. partName .. ")")
	view.HintText:SetWidth(max(180, leftW - pad * 2))
	view.HintText:ClearAllPoints()
	view.HintText:SetPoint("TOPLEFT", lp, "TOPLEFT", pad, -ly)
	return ly + 28
end

function TS.Build(view)
	TS.view = view
	S.builtView = view
	buildToolbarAndPreview(view)

	local rp = CreateFrame("Frame", nil, view)
	styleCard(rp)
	view.RightPanel = rp
	view.TabBtns = {}
	for _, td in ipairs(CFG.tabs) do
		local k = td.key
		view.TabBtns[k] = W.Button(rp, td.label, function() TS.SelectTab(k) end, { height = 24 })
	end
	buildPartTab(rp, view)
	buildStyleTab(rp, view)
	buildAzerothTab(rp, view)
	buildBehaviorTab(rp, view)

	view.Refresh = function()
		for _, b in ipairs({ view.ResetAllBtn, view.ResetPartBtn, view.ResetTypeBtn }) do W.SettleConfirm(b) end
		local win = O() and O().frame
		local padX = (W.SHELL and W.SHELL.pad) or 32
		local w = max(380, (win and win.BodyWidth) or 680)
		-- The page's on/off (a switch) and its reset on one row; the kinds of tooltip, as tabs, under it.
		view.EnableBtn:Refresh()
		view.EnableBtn:ClearAllPoints()
		view.EnableBtn:SetPoint("TOPLEFT", view.Toolbar, "TOPLEFT", -4, -4)
		view.EnableLabel:ClearAllPoints()
		view.EnableLabel:SetPoint("LEFT", view.EnableBtn, "RIGHT", 6, 0)
		local bx, by = 0, 38
		for _, cat in ipairs(Samples.categories) do
			local b = view.CategoryBtns[cat.key]
			stylePill(b, S.category == cat.key)
			local bw = max(62, b:GetWidth() or 74)
			if bx > 0 and bx + bw > w then bx = 0; by = by + 30 end
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", view.Toolbar, "TOPLEFT", bx, -by)
			bx = bx + bw + 6
		end
		view.ResetAllBtn:ClearAllPoints()
		view.ResetAllBtn:SetPoint("TOPRIGHT", view.Toolbar, "TOPRIGHT", 0, -2)
		local barH = by + 34
		view.Toolbar:ClearAllPoints()
		view.Toolbar:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -8)
		view.Toolbar:SetSize(w, barH)

		local topY = 8 + barH + 8
		local stacked = w < 640
		local leftW = stacked and w or max(280, min(390, floor(w * 0.44)))
		local rightW = stacked and w or max(260, w - leftW - 14)

		view.LeftPanel:ClearAllPoints()
		view.LeftPanel:SetPoint("TOPLEFT", view, "TOPLEFT", padX, -topY)
		view.LeftPanel:SetWidth(leftW)
		local leftH = layoutLeftStage(view, leftW)
		view.LeftPanel:SetHeight(leftH)

		view.RightPanel:ClearAllPoints()
		if stacked then
			view.RightPanel:SetPoint("TOPLEFT", view.LeftPanel, "BOTTOMLEFT", 0, -12)
		else
			view.RightPanel:SetPoint("TOPLEFT", view.LeftPanel, "TOPRIGHT", 14, 0)
		end
		view.RightPanel:SetWidth(rightW)
		local rightH = layoutInspector(view, rightW)
		view.RightPanel:SetHeight(rightH)

		if stacked then return topY + leftH + 12 + rightH + 24 end
		return topY + max(leftH, rightH) + 24
	end

	return view
end

function TS.Relayout()
	local v = S.builtView
	if not v or not v.Refresh then return end
	local h = v.Refresh()
	v:SetHeight(h)
	local win = O() and O().frame
	if win and W.ShellBody then W.ShellBody(win, h) end
	v.psDirty = true
	return h
end

function TS.SelectCategory(cat)
	if not Samples.byKey[cat] then return end
	S.category = cat
	S.sampleIndex = 1
	S.liveModel = nil
	S.liveStatus = nil
	S.selectedPart = firstPartKey(cat)
	if safeVisible(S.builtView) then TS.Relayout() end
end

function TS.SelectSample(idx)
	local cat = Samples.byKey[S.category]
	if not cat then return end
	S.sampleIndex = (cat.samples[idx] and idx) or 1
	S.liveModel = nil
	S.liveStatus = nil
	if safeVisible(S.builtView) then TS.Relayout() end
end

function TS.SelectPart(key)
	S.selectedPart = key
	S.inspectorTab = "part"
	if safeVisible(S.builtView) then TS.Relayout() end
end

function TS.SelectTab(tab)
	S.inspectorTab = tab or "part"
	if safeVisible(S.builtView) then TS.Relayout() end
end

function TS.LookupID(text)
	S.liveQuery = text or ""
	if S.liveQuery == "" then
		S.liveModel = nil
		S.liveStatus = nil
	else
		local model, err = Samples.lookup(S.category, S.liveQuery)
		if model then
			S.liveModel = model
			S.liveStatus = nil
		else
			S.liveModel = nil
			S.liveStatus = err
		end
	end
	if safeVisible(S.builtView) then TS.Relayout() end
end

function TS.State()
	return S
end

if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "tooltips" or path:match("^tooltips%.")) then
			if S.builtView and safeVisible(S.builtView) then
				renderPreviewOnly(S.builtView)
			end
		end
	end)
end

ns.RegisterOptions({
	page = L["Tooltips"],
	key = "tooltips",
	icon = "icon-note",
	order = 40,
	group = "interface",
	subtitle = L["Customize game tooltips with structured item, unit, pet, spell, quest and Auction House layouts."],
	search = "tooltip tooltips pretty style font color durability auction gear pet quest parchment cursor backdrop",
	custom = TS.Build,
	controls = {
		{
			kind = "toggle",
			key = "tooltips.enabled",
			label = L["Enable Pretty Tooltips"],
			search = "tooltip tooltips pretty style font color durability auction gear pet quest parchment cursor backdrop",
		},
	},
})
