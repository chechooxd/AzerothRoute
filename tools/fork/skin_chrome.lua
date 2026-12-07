-- The full-UI skin chrome (odd/tasks/full-ui-skins.md): the hooks in Polestar's widgets, settings
-- controls, theme and guide window that let a registered skin (Theme/SkinChrome.lua and AzerothRoute's
-- own skins, Theme/SkinClassic.lua, SkinMarble.lua, SkinTerminal.lua) paint its own chrome over the
-- house look. Theme.PaintChrome(kind, ...) returns true when a skin drew that control; without a skin
-- each control paints as Polestar's does. Loaded by tools/fork/patches.lua after its own list.
return {
    -- AzerothRoute/Theme/Widgets.lua
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	tip:Hide()
	tip.Ground = tip:CreateTexture(nil, "BACKGROUND")
	tip.Ground:SetTexture(WHITE)
	tip.Ground:SetAllPoints(tip)
	-- Over other frames, as a menu: never see-through (Theme's menuBg).
	W.Painter(tip.Ground, function(t) t:SetVertexColor(Theme.Color("menuBg")) end)
	W.Painter(tip, function(f)
		local r, g, b = Theme.Color("text")
		Theme.Border(f, r, g, b, 0.15)
	end)
	tip.Title = W.Text(tip, "label", "text")
]=],
        replace = [=[
	tip:Hide()
	tip.psMenu = true
	Theme.Skin(tip, "panel")
	tip.Title = W.Text(tip, "label", "text")
]=],
        why = "tooltips are a skinned menu panel, so a skin paints their ground and edge",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	c.Text:SetPoint("CENTER", c, "CENTER", 0, 0)
	return c
end

function W.SetChip(c, text, kind)
	c.Text:SetText(text)
]=],
        replace = [=[
	c.Text:SetPoint("CENTER", c, "CENTER", 0, 0)
	W.Painter(c, function(self)
		if Theme.PaintChrome and Theme.PaintChrome("chip", self, self.psChipKind) then
			self.Bg:Hide()
		else
			self.Bg:Show()
		end
	end)
	return c
end

function W.SetChip(c, text, kind)
	c.psChipKind = kind
	c.Text:SetText(text)
]=],
        why = "chips: a skin's chip chrome on every repaint, the kind remembered for it",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	end
	c:Show()
]=],
        replace = [=[
	end
	if Theme.PaintChrome and Theme.PaintChrome("chip", c, kind) then
		c.Bg:Hide()
	else
		c.Bg:Show()
	end
	c:Show()
]=],
        why = "chips: a skin's chip chrome when the chip is set",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	f.psFrac = 0
	return f
]=],
        replace = [=[
	f.psFrac = 0
	W.Painter(f, function(bar)
		if Theme.PaintChrome then Theme.PaintChrome("progress", bar) end
	end, true)
	return f
]=],
        why = "progress bars: a skin's progress chrome on repaint",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	control.psDepends = depends
	if path then track(bound, path, control) end
	if depends then track(dependents, depends, control) end
	control:Refresh()
	return control
]=],
        replace = [=[
	control.psDepends = depends
	if path then
		track(bound, path, control)
		control:Refresh()
	else
		W.Painter(control, function(c) if c.Refresh then c:Refresh() end end, true)
	end
	if depends then track(dependents, depends, control) end
	return control
]=],
        why = "unbound controls refresh on repaint, so a skin change reaches them",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	row.psModified = mod
	W.Color(row.Label, row.psOff and "textMuted" or mod and "text" or "textDim")
	local b = rawget(row, "ResetB")
]=],
        replace = [=[
	row.psModified = mod
	W.Color(row.Label, row.psOff and "textMuted" or mod and "text" or (Theme.ChromeRowLabel and Theme.ChromeRowLabel() or "textDim"))
	local b = rawget(row, "ResetB")
]=],
        why = "a setting row's resting label takes the skin's row label role",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	-- The game's looks' check box in place of the switch (their kit's art,
	-- Theme.KitCheck): true when one was drawn.
	local function gameCheck(self, on)
		local game, kit = Theme.GameSkin(), Theme.Kit()
		local t = self.Track
		t.Fill:SetShown(not game)
		t.Edge:SetShown(not game)
		t.Shadow:SetShown(not game)
		self.Knob:SetShown(not game)
		local ring = rawget(t, "Focus") or (not game and self.psPadFocus and SwitchOn.ring(t))
		if ring then ring:SetShown(not game and self.psPadFocus or false) end
		if kit then
			Theme.KitCheck(self, t:GetParent(), t, on)
		else
			Theme.KitHide(self, "toggle")
			Theme.KitHide(self, "toggleCheck")
		end
		return game
	end

	local function toggleRefresh(self)
		local on = toggleValue(self)
		local enabled = W.Enabled(self)
		if self.SetHeight and self.psRow then self:SetHeight(keptHeight(self)) end
		dimRow(self, enabled)
		if gameCheck(self, on) then
			self.psOn = on
			self.checked = on
			return
		end
		local hover = (self.psSwitchHover or self.psPadFocus) and enabled or false
		self.psToneOff, self.psToneOn = Theme.SwitchColors(false, hover, enabled), Theme.SwitchColors(true, hover, enabled)
]=],
        replace = [=[
	-- The game's looks' check box in place of the switch (their kit's art,
	-- Theme.KitCheck) or a registered skin's toggle chrome: true when one was drawn.
	local function gameCheck(self, on, enabled, hover)
		local chrome = Theme.PaintChrome and Theme.PaintChrome("toggle", self, on, enabled, hover) or false
		local game, kit = Theme.GameSkin(), Theme.Kit()
		local custom = chrome or game
		local t = self.Track
		t.Fill:SetShown(not custom)
		t.Edge:SetShown(not custom)
		t.Shadow:SetShown(not custom)
		self.Knob:SetShown(not custom)
		local ring = rawget(t, "Focus") or (not custom and self.psPadFocus and SwitchOn.ring(t))
		if ring then ring:SetShown(not custom and self.psPadFocus or false) end
		if kit and not chrome then
			Theme.KitCheck(self, t:GetParent(), t, on)
		else
			Theme.KitHide(self, "toggle")
			Theme.KitHide(self, "toggleCheck")
		end
		return custom
	end

	local function toggleRefresh(self)
		local on = toggleValue(self)
		local enabled = W.Enabled(self)
		if self.SetHeight and self.psRow then self:SetHeight(keptHeight(self)) end
		dimRow(self, enabled)
		local hover = (self.psSwitchHover or self.psPadFocus) and enabled or false
		if gameCheck(self, on, enabled, hover) then
			self.psOn = on
			self.checked = on
			return
		end
		self.psToneOff, self.psToneOn = Theme.SwitchColors(false, hover, enabled), Theme.SwitchColors(true, hover, enabled)
]=],
        why = "toggles: a skin's toggle chrome in place of the switch, with enabled and hover states",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
		if not on and self.psPress and self.psPress > 0 then Anim.To(self.psSquish, "value", self.psPress, 0, PRESS, "out") end
		if not self.psToneOn or Theme.GameSkin() then return end
		local enabled = W.Enabled(self)
		local hover = (on or self.psPadFocus) and enabled or false
		self.psToneOff, self.psToneOn = Theme.SwitchColors(false, hover, enabled), Theme.SwitchColors(true, hover, enabled)
		W.SwitchPaint(self)
	end
	local function switchPress(self, down)
		if down and not W.Enabled(self) then return end
		Anim.To(self.psSquish, "value", self.psPress or 0, down and 1 or 0, PRESS, "out")
	end
	local function switchFocus(self, on)
		self.psPadFocus = on or nil
		if self.psToneOn then toggleRefresh(self) end
	end
]=],
        replace = [=[
		if not on and self.psPress and self.psPress > 0 then Anim.To(self.psSquish, "value", self.psPress, 0, PRESS, "out") end
		local enabled = W.Enabled(self)
		local hover = (on or self.psPadFocus) and enabled or false
		if Theme.PaintChrome and Theme.PaintChrome("toggle", self, self.psOn, enabled, hover) then return end
		if not self.psToneOn or Theme.GameSkin() then return end
		self.psToneOff, self.psToneOn = Theme.SwitchColors(false, hover, enabled), Theme.SwitchColors(true, hover, enabled)
		W.SwitchPaint(self)
	end
	local function switchPress(self, down)
		if down and not W.Enabled(self) then return end
		Anim.To(self.psSquish, "value", self.psPress or 0, down and 1 or 0, PRESS, "out")
	end
	local function switchFocus(self, on)
		self.psPadFocus = on or nil
		if self.psToneOn or (Theme.PaintChrome and self.psOn ~= nil) then toggleRefresh(self) end
	end
]=],
        why = "toggles: hover asks the skin's chrome first; pad focus refreshes chrome toggles",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	self.Fill:SetWidth(max(0.01, w * frac))
	self.Value:SetText(sliderText(self, v))
]=],
        replace = [=[
	self.Fill:SetWidth(max(0.01, w * frac))
	if rawget(self, "psChromeFill") then self.psChromeFill(self, frac) end
	self.Value:SetText(sliderText(self, v))
]=],
        why = "sliders: a skin's chrome fills its own track as the value moves",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	self.Thumb:SetTexCoord(0, 1, 0, 1)
	-- A row's label ends short of the slider: further in the game's looks,
	-- where the back stepper stands left of the track.
	local kitDrawn, back, forward = Theme.KitSlider(self, s, self.Thumb)
	self.psKitGap = kitDrawn and 10 or 0
	if self.psRow then
		self.psStepBack, self.psStepForward = kitDrawn and back or 0, kitDrawn and forward or 0
		placeTrack(self)
	end
	if self.psRow and self.Label and not self.psDetails then self.Label:SetPoint("RIGHT", s, "LEFT", kitDrawn and -20 or -10, 0) end
	if kitDrawn then
]=],
        replace = [=[
	self.Thumb:SetTexCoord(0, 1, 0, 1)
	-- A registered skin's slider chrome, else the game look's kit, else the house slider.
	local chromeDrawn, cBack, cForward = false, 0, 0
	if Theme.PaintChrome then
		chromeDrawn, cBack, cForward = Theme.PaintChrome("slider", self, s, self.Thumb, rawget(self, "ValueHit"))
	end
	local kitDrawn, back, forward
	if chromeDrawn then
		kitDrawn, back, forward = true, cBack or 0, cForward or 0
	else
		self.psChromeFill = nil
		if rawget(self, "ValueHit") then Theme.Repaint(self.ValueHit) end
		kitDrawn, back, forward = Theme.KitSlider(self, s, self.Thumb)
	end
	self.psKitGap = kitDrawn and 10 or 0
	if self.psRow then
		self.psStepBack, self.psStepForward = kitDrawn and back or 0, kitDrawn and forward or 0
		placeTrack(self)
	end
	if self.psRow and self.Label and not self.psDetails then self.Label:SetPoint("RIGHT", s, "LEFT", kitDrawn and -20 or -10, 0) end
	if chromeDrawn then
		self.Track:Hide()
		self.Fill:Hide()
		if s.psBorder then for i = 1, 4 do s.psBorder[i]:Hide() end end
		return
	end
	if kitDrawn then
]=],
        why = "sliders: a skin's slider chrome, else the game look's kit, else the house slider (which drops a skin's fill hook)",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	local b = self.Button
	b:SetSize(self.psBoxW or Theme.Metric("dropdownW", DROPDOWN_W), Theme.Metric("dropdownH", 28))
	local bliz = Theme.GameSkin()
	local size = bliz and 22 or Theme.Metric("chevron", 12)
	b.Arrow:SetTexture(bliz and DROPDOWN_ARROW or Theme.Media("chevron-down"))
	b.Arrow:SetTexCoord(0, 1, 0, 1)
	b.Arrow:SetAlpha(1)
	-- The Settings panel's dropdown centres its value.
	b.Label:SetJustifyH((Theme.Kit() and Theme.Kit().dropdown) and "CENTER" or "LEFT")
	b.Arrow:SetSize(size, size)
	-- The game's looks: their own arrow button.
	Theme.KitDropArrow(b.Arrow)
	b.Arrow:ClearAllPoints()
	b.Arrow:SetPoint("RIGHT", b, "RIGHT", bliz and (Theme.Kit() and -3 or 0) or -Theme.Metric("chevronInset", 9), 0)
	if bliz then W.Uncolor(b.Arrow); b.Arrow:SetVertexColor(1, 1, 1, 1) else W.Color(b.Arrow, "textDim") end
	-- A font list (opts.faces) shows the choice in its own face.
]=],
        replace = [=[
	local b = self.Button
	if Theme.PaintChrome and Theme.PaintChrome("dropdown", self, b, b.Arrow) then
		b.Arrow:SetAlpha(1)
	else
		b.psSteppedPad = nil
		b:ClearAllPoints()
		b:SetPoint("RIGHT", self, "RIGHT", self.psCompact and -16 or -12, 0)
		b:SetSize(self.psBoxW or Theme.Metric("dropdownW", DROPDOWN_W), Theme.Metric("dropdownH", 28))
		b.Label:ClearAllPoints()
		b.Label:SetPoint("LEFT", b, "LEFT", 10, 0)
		b.Label:SetPoint("RIGHT", b, "RIGHT", -26, 0)
		b.Arrow:Show()
		W.Color(b.Label, "text")
		local bliz = Theme.GameSkin()
		local size = bliz and 22 or Theme.Metric("chevron", 12)
		b.Arrow:SetTexture(bliz and DROPDOWN_ARROW or Theme.Media("chevron-down"))
		b.Arrow:SetTexCoord(0, 1, 0, 1)
		b.Arrow:SetAlpha(1)
		-- The Settings panel's dropdown centres its value.
		b.Label:SetJustifyH((Theme.Kit() and Theme.Kit().dropdown) and "CENTER" or "LEFT")
		b.Arrow:SetSize(size, size)
		-- The game's looks: their own arrow button.
		Theme.KitDropArrow(b.Arrow)
		b.Arrow:ClearAllPoints()
		b.Arrow:SetPoint("RIGHT", b, "RIGHT", bliz and (Theme.Kit() and -3 or 0) or -Theme.Metric("chevronInset", 9), 0)
		if bliz then W.Uncolor(b.Arrow); b.Arrow:SetVertexColor(1, 1, 1, 1) else W.Color(b.Arrow, "textDim") end
	end
	-- A font list (opts.faces) shows the choice in its own face.
]=],
        why = "dropdowns: a skin's dropdown chrome, else the house dropdown with its box, label and arrow placed again",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	local bw = max(DROPDOWN_MIN, min(desired, room))
	b:SetWidth(bw)
	row.psBoxW = bw
]=],
        replace = [=[
	local bw = max(DROPDOWN_MIN, min(desired, room))
	b:SetWidth(bw - (rawget(b, "psSteppedPad") or 0))
	row.psBoxW = bw
]=],
        why = "dropdowns: a skin's stepped chrome keeps its padding out of the box width",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	bar:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	-- The house thumb widens under the cursor; a game look's keeps its art.
	bar:SetScript("OnEnter", function(self) if not Theme.Kit() then self.Thumb:SetWidth(4) end end)
	bar:SetScript("OnLeave", function(self) if not Theme.Kit() then self.Thumb:SetWidth(2) end end)
	bar:Hide()
]=],
        replace = [=[
	bar:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	-- The house thumb widens under the cursor; a game look's or custom skin's keeps its art.
	bar:SetScript("OnEnter", function(self) if not Theme.Kit() and not rawget(self, "psCustomThumb") then self.Thumb:SetWidth(4) end end)
	bar:SetScript("OnLeave", function(self) if not Theme.Kit() and not rawget(self, "psCustomThumb") then self.Thumb:SetWidth(2) end end)
	bar:Hide()
]=],
        why = "scroll bars: a skin's custom thumb keeps its width under the cursor",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	b.psShell = f
	f.navButtons[i] = b
]=],
        replace = [=[
	b.psShell = f
	W.Painter(b.Label, function()
		if b:IsShown() and b.psItem then
			if not (Theme.PaintChrome and Theme.PaintChrome("navRow", b, b.psItem, b.psOn)) then
				b.Selected:SetShown(b.psOn and not Theme.KitRowLit(b, b.psOn, "navLit", 10))
				W.Color(b.Label, (b.psItem.heading or b.psItem.group) and "textMuted" or (b.psOn and "text" or (b.psItem.count == 0 and "textMuted" or "navRest")))
			end
		end
	end, true)
	f.navButtons[i] = b
]=],
        why = "navigation rows repaint with a skin's chrome or the house selection on a skin change",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
		b:Enable()
	end
end

]=],
        replace = [=[
		b:Enable()
	end
	if Theme.PaintChrome then Theme.PaintChrome("navRow", b, item, on) end
end

]=],
        why = "navigation rows: a skin's chrome when a row is set",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
		W.Color(t.Label, on and "text" or (kit and "tabRest" or "textDim"))
		labels = labels + t.Label:GetStringWidth()
]=],
        replace = [=[
		W.Color(t.Label, on and "text" or (kit and "tabRest" or "textDim"))
		if Theme.PaintChrome then Theme.PaintChrome("tab", t, on, false) end
		labels = labels + t.Label:GetStringWidth()
]=],
        why = "tab strips: a skin's tab chrome on each tab",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	end
	W.Painter(t.Track, function(tex) tex:SetHeight(3); tex:SetVertexColor(Theme.Wash("track")) end)
	W.Painter(t.Fill, function(tex) tex:SetHeight(3); tex:SetVertexColor(Theme.Accent()) end)
	W.Painter(t.Thumb, function(tex) tex:SetVertexColor(Theme.Color("text")) end)
	s:SetScript("OnValueChanged", function(_, v, userInput)
]=],
        replace = [=[
	end
	W.Painter(t, function(sc)
		if not (Theme.PaintChrome and Theme.PaintChrome("headerScale", sc)) then
			sc.Thumb:SetTexture(Theme.SharpMedia("disc", s, 9))
			sc.Thumb:SetSize(9, 9)
			sc.Thumb:SetVertexColor(Theme.Color("text"))
			sc.Track:SetHeight(3)
			sc.Track:SetVertexColor(Theme.Wash("track"))
			sc.Fill:SetHeight(3)
			sc.Fill:SetVertexColor(Theme.Accent())
			W.Color(sc.Value, "textDim")
		end
	end, true)
	s:SetScript("OnValueChanged", function(_, v, userInput)
]=],
        why = "the header scale: a skin's chrome, else the house track, fill and thumb, repainted on a skin change",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[
	f.Close = W.IconButton(head, "close", 28, L["Close"], function() f:Hide() end, 14)
	f.Close:SetPoint("TOPRIGHT", head, "TOPRIGHT", -12, -12)
	W.FrameClose(f, f.Close)
	Theme.OnChanged(function()
]=],
        replace = [=[
	f.Close = W.IconButton(head, "close", 28, L["Close"], function() f:Hide() end, 14)
	f.Close.psWindowClose = true
	f.Close:SetPoint("TOPRIGHT", head, "TOPRIGHT", -12, -12)
	W.FrameClose(f, f.Close)
	W.Painter(f, function(win)
		if Theme.PaintChrome then Theme.PaintChrome("shell", win) end
	end, true)
	Theme.OnChanged(function()
]=],
        why = "window shells: the close is marked for skins, and a skin's shell chrome is painted",
    },
    -- AzerothRoute_Options/UI/Controls.lua
    {
        file = "AzerothRoute_Options/UI/Controls.lua",
        find = [=[
local function chipEdge(f)
	local r, g, b = Theme.Color("textDim")
]=],
        replace = [=[
local function chipEdge(f)
	if Theme.PaintChrome and Theme.PaintChrome("swatch", f) then return end
	local r, g, b = Theme.Color("textDim")
]=],
        why = "colour chips: a skin's swatch chrome in place of the hairline edge",
    },
    {
        file = "AzerothRoute_Options/UI/Controls.lua",
        find = [=[
	local on = valueOf(row) == card.psValue
	if on then
]=],
        replace = [=[
	local on = valueOf(row) == card.psValue
	if Theme.PaintChrome and Theme.PaintChrome("card", card, on, card.psHover) then
		card.Check:SetShown(on)
		card:SetAlpha(card.psOff and 0.45 or 1)
		return
	end
	if on then
]=],
        why = "choice cards: a skin's card chrome, with the check and the dimmed state kept",
    },
    {
        file = "AzerothRoute_Options/UI/Controls.lua",
        find = [=[
	card.RowsTop = W.CARD_HEADER + 1
	function card:SetTitle(text) self.Title:SetText(text or "") end
]=],
        replace = [=[
	card.RowsTop = W.CARD_HEADER + 1
	W.Painter(card, function(c)
		if not (Theme.PaintChrome and Theme.PaintChrome("sectionCard", c)) then
			W.Color(c.Title, "text")
		end
	end, true)
	function card:SetTitle(text) self.Title:SetText(text or "") end
]=],
        why = "section cards: a skin's chrome, else the title in the text colour, on repaint",
    },
    -- AzerothRoute/Theme/Theme.lua
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[
		if frame.psSkin.skin then clearSkin(frame) end
		frame.psSkin.skin = look
]=],
        replace = [=[
		if frame.psSkin.skin then clearSkin(frame) end
		if Theme.HideChrome then Theme.HideChrome(frame, kind) end
		frame.psSkin.skin = look
]=],
        why = "a skin hides its chrome on a frame when that frame's skin changes",
    },
    -- AzerothRoute/Theme/House.lua
    {
        file = "AzerothRoute/Theme/House.lua",
        find = [=[
		local thumb = f.thumb or f.psThumb
		if f.psInset then
			f.psInset, f.psReach = nil, nil
			f:SetWidth(6)
]=],
        replace = [=[
		local thumb = f.thumb or f.psThumb
		if f.psInset or f.psCustomThumb then
			f.psInset, f.psReach, f.psCustomThumb = nil, nil, nil
			f:SetWidth(6)
]=],
        why = "scroll bars: back from a skin's custom thumb as from a game look's",
    },
    -- AzerothRoute/UI/GuideFrame.lua
    {
        file = "AzerothRoute/UI/GuideFrame.lua",
        find = [=[
		end, 12)
		hoverable(strip.Add)
]=],
        replace = [=[
		end, 12)
		strip.Add.psToolbar = true
		hoverable(strip.Add)
]=],
        why = "the guide's strip add button is a toolbar button for skins",
    },
    {
        file = "AzerothRoute/UI/GuideFrame.lua",
        find = [=[
		end)
		nav.Prev.psTipLines = { L["A look back: nothing changes."] }
		nav.Prev:SetPoint("LEFT", nav.Steps, "LEFT", 0, 0)
		nav.Steps.Count = GF.SizeAs(T(nav.Steps, "number", "text"), "bar")
		nav.Steps.Count:SetJustifyH("CENTER")
		nav.Steps.Count:SetPoint("LEFT", nav.Prev, "RIGHT", 0, 0)
		nav.Next = W.IconButton(nav.Steps, "chevron-right", 24, L["Next step"], function()
			local E = Engine()
			if E and E.Next then E.Next() end
		end)
		nav.Next.psTipLines = { L["A look ahead: nothing is skipped. Skip moves on for good."] }
		nav.Next:SetPoint("LEFT", nav.Steps.Count, "RIGHT", 0, 0)
		nav.Menu = W.IconButton(nav, "menu", 24, L["Menu"], GF.OpenMenu)
		nav.Menu:SetPoint("RIGHT", nav, "RIGHT", -8, 0)
		GF.menuButton = nav.Menu
		-- Lookup opens the existing search section without changing the guide.
		nav.Lookup = W.IconButton(nav, "search", 24, L["Lookup"], function() UI.ShowLookup() end)
		nav.Lookup.psTipLines = { L["Search quests, NPCs, items, mounts and guides."] }
		nav.Lookup:SetPoint("RIGHT", nav.Menu, "LEFT", 0, 0)
		-- Report a problem with the step on screen (UI/Report.lua): the bug, left
		-- of Lookup.
		nav.Report = W.IconButton(nav, "bug", 24, L["Report a problem"], function() UI.ShowReport() end)
		nav.Report.psTipLines = { L["Write what went wrong and copy the report for the AzerothRoute developer."] }
		nav.Report:SetPoint("RIGHT", nav.Lookup, "LEFT", 0, 0)
		nav.Report:Hide()
		-- Nearby services: left of the bug, right of Skip.
		nav.Nearby = W.IconButton(nav, "icon-goto", 24, L["Nearby services"], GF.OpenNearby)
		nav.Nearby.psTipLines = { L["Points the arrow at the nearest vendor, repair, inn, flight master or trainer."] }
]=],
        replace = [=[
		end)
		nav.Prev.psToolbar = true
		nav.Prev.psTipLines = { L["A look back: nothing changes."] }
		nav.Prev:SetPoint("LEFT", nav.Steps, "LEFT", 0, 0)
		nav.Steps.Count = GF.SizeAs(T(nav.Steps, "number", "text"), "bar")
		nav.Steps.Count:SetJustifyH("CENTER")
		nav.Steps.Count:SetPoint("LEFT", nav.Prev, "RIGHT", 0, 0)
		nav.Next = W.IconButton(nav.Steps, "chevron-right", 24, L["Next step"], function()
			local E = Engine()
			if E and E.Next then E.Next() end
		end)
		nav.Next.psToolbar = true
		nav.Next.psTipLines = { L["A look ahead: nothing is skipped. Skip moves on for good."] }
		nav.Next:SetPoint("LEFT", nav.Steps.Count, "RIGHT", 0, 0)
		nav.Menu = W.IconButton(nav, "menu", 24, L["Menu"], GF.OpenMenu)
		nav.Menu.psToolbar = true
		nav.Menu:SetPoint("RIGHT", nav, "RIGHT", -8, 0)
		GF.menuButton = nav.Menu
		-- Lookup opens the existing search section without changing the guide.
		nav.Lookup = W.IconButton(nav, "search", 24, L["Lookup"], function() UI.ShowLookup() end)
		nav.Lookup.psToolbar = true
		nav.Lookup.psTipLines = { L["Search quests, NPCs, items, mounts and guides."] }
		nav.Lookup:SetPoint("RIGHT", nav.Menu, "LEFT", 0, 0)
		-- Report a problem with the step on screen (UI/Report.lua): the bug, left
		-- of Lookup.
		nav.Report = W.IconButton(nav, "bug", 24, L["Report a problem"], function() UI.ShowReport() end)
		nav.Report.psToolbar = true
		nav.Report.psTipLines = { L["Write what went wrong and copy the report for the AzerothRoute developer."] }
		nav.Report:SetPoint("RIGHT", nav.Lookup, "LEFT", 0, 0)
		nav.Report:Hide()
		-- Nearby services: left of the bug, right of Skip.
		nav.Nearby = W.IconButton(nav, "icon-goto", 24, L["Nearby services"], GF.OpenNearby)
		nav.Nearby.psToolbar = true
		nav.Nearby.psTipLines = { L["Points the arrow at the nearest vendor, repair, inn, flight master or trainer."] }
]=],
        why = "the guide's nav buttons are toolbar buttons for skins",
    },
    -- AzerothRoute/UI/GuideFrameLook.lua
    {
        file = "AzerothRoute/UI/GuideFrameLook.lua",
        find = [=[
		local skin = Theme.SkinKey()
		band:SetShown(not clear and skin == "polestar")
		local backing = GF.Backing() and true or false
]=],
        replace = [=[
		local skin = Theme.SkinKey()
		band:SetShown(not clear and Theme.SkinId() == "polestar")
		local backing = GF.Backing() and true or false
]=],
        why = "the guide band shows in AzerothRoute's own look only, not under a registered skin on it",
    },
    {
        file = "AzerothRoute/UI/GuideFrameLook.lua",
        find = [=[
		end
		-- The progress bar: the game's status bar in Hearth and the game's looks.
		local bliz = Theme.GameSkin()
		foot.Line:SetHeight(GF.Num("progressHeight"))
]=],
        replace = [=[
		end
		-- The progress bar: the game's status bar in Hearth, the game's looks and a skin whose guide
		-- look asks for it (Theme.ChromeLook "guide".gameProgress: Classic).
		local bliz = Theme.GameSkin() or (Theme.ChromeLook and Theme.ChromeLook("guide").gameProgress) or false
		foot.Line:SetHeight(GF.Num("progressHeight"))
]=],
        why = "the guide's progress bar uses the game's status bar where the skin's guide look asks for it (Classic)",
    },
    -- AzerothRoute/QoL/Buttons.lua
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[
	else
		local glyph, tone, face = Buttons.TargetLook(b.aVerbs[cycle], name, b.aIds[cycle], b.aMarks[cycle])
		local tex = face and b.psLive and portraits[name]
		if tex then
			tex:ClearAllPoints()
			tex:SetAllPoints(b.Icon)
			tex:Show()
			b.Icon:Hide()
			b.Badge:SetTexture(media(glyph))
			color(b.Badge, tone)
			b.Badge:Show()
		else
			b.Icon:SetTexture(media(glyph))
			color(b.Icon, tone)
			b.Icon:Show()
			b.Badge:Hide()
		end
		-- On the game world: the label size, outlined like the transparent window.
		font(b.Label, "label")
		color(b.Label, tone)
		outlineLabel(b, true)
		for k = 1, math.min(n - 1, #b.Minis) do
			local j = (cycle - 1 + k) % n + 1
			local m = b.Minis[k]
			local g2, t2, face2 = Buttons.TargetLook(b.aVerbs[j], list[j], b.aIds[j], b.aMarks[j])
			local tex2 = face2 and b.psLive and portraits[list[j]]
			m:SetTexture(media(g2))
			color(m, t2)
			if tex2 then
]=],
        replace = [=[
	else
		local T = Theme()
		-- The skin's target list look (Theme.ChromeLook): success = the tone a finished target shows.
		local tl = T and T.ChromeLook and T.ChromeLook("targetList") or {}
		local glyph, tone, face = Buttons.TargetLook(b.aVerbs[cycle], name, b.aIds[cycle], b.aMarks[cycle])
		local showTone = (tone == "success" and tl.success) or tone
		local tex = face and b.psLive and portraits[name]
		if tex then
			tex:ClearAllPoints()
			tex:SetAllPoints(b.Icon)
			tex:Show()
			b.Icon:Hide()
			b.Badge:SetTexture(media(glyph))
			color(b.Badge, showTone)
			b.Badge:Show()
		else
			b.Icon:SetTexture(media(glyph))
			color(b.Icon, showTone)
			b.Icon:Show()
			b.Badge:Hide()
		end
		-- On the game world: the label size, outlined like the transparent window.
		font(b.Label, "label")
		color(b.Label, showTone)
		outlineLabel(b, true)
		for k = 1, math.min(n - 1, #b.Minis) do
			local j = (cycle - 1 + k) % n + 1
			local m = b.Minis[k]
			local g2, t2, face2 = Buttons.TargetLook(b.aVerbs[j], list[j], b.aIds[j], b.aMarks[j])
			local showT2 = (t2 == "success" and tl.success) or t2
			local tex2 = face2 and b.psLive and portraits[list[j]]
			m:SetTexture(media(g2))
			color(m, showT2)
			if tex2 then
]=],
        why = "Marble shows success targets on the target button in its accent",
    },
}
