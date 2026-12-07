-- The Talents section of the hub (the guide menu's shell): the talent plans
-- for the player's class, one per spec (Builds.lua), and where the player
-- stands on the one being followed (Talents.lua).
--
-- Tabs: one per plan (the sidebar index). Under them, the talent trees come
-- first:
--   * the steps: the plan's picks in order, numbered, in bands of ten (learned
--     picks muted, the next one marked), in a sidebar that collapses to a narrow
--     rail (its toggle, the progress, the next pick's icon). Collapsed by
--     default, so the trees get the width; the player's choice is remembered.
--   * the plan's header, fixed above the page: its name and split, where you
--     stand (the next pick), a progress bar, and every action in one place
--     (Follow this plan / Keep this plan, Follow my spec, Apply talents, Remove
--     plan, Import a plan).
--   * the page: the import card when open, the plan as the class's talent trees,
--     and one About this plan section (summary, notes at approximate levels,
--     source). Talent names are the client's on every tab.
--
-- Registered with UI.RegisterSection; opened by SHOW_TALENTS.
--
-- AzerothRoute: tabs are keyed by plan, not spec, so plans imported from a talent calculator link
-- (Talents/Import.lua) get tabs of their own beside the class's three. Import a plan opens a card
-- over the plan shown (not a page of its own); an imported plan's header can remove it.

local ADDON, ns = ...
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local T = ns.Talents
local L = ns.L
local max, min, floor, ipairs, pairs, format, tostring = math.max, math.min, math.floor, ipairs, pairs, string.format, tostring

if not (UI and W and W.SHELL and T) then return end

local SH = W.SHELL
local LIST_W = 272   -- the steps sidebar, open
local RAIL_W = 52    -- the steps sidebar, collapsed
local STEPS_HEAD = 44
local ROW_X = 12
local TEXT_X = SH.pad - ROW_X
local ROW_H = 26
local HEAD_H = 34
local HEADER_H = 108 -- the plan's header
local DPAD = SH.side
local DOT = "  \194\183  "
local BAND = 10 -- picks per list heading
local ICON = 18
local NEXT_ICON = 28

local TV = {}
UI.TalentsSection = TV

local tab -- the plan key shown; nil: the followed plan's
local IMPORT_TAB = "import" -- an old saved tab: opens the import card on the followed plan
local importOpen = false
local root, shellRef, steps, list, detail, soon, importer
local rows, bands, heads, notes = {}, {}, {}, {}
local shown = {}

-- AzerothRoute: each pick shows its talent's icon, and the talent's tooltip on hover.
local function spellIcon(spell)
	if not spell then return nil end
	if C_Spell and C_Spell.GetSpellTexture then
		local ok, t = pcall(C_Spell.GetSpellTexture, spell)
		if ok and t then return t end
	end
	if GetSpellTexture then
		local ok, t = pcall(GetSpellTexture, spell)
		if ok and t then return t end
	end
	return table.concat({ "Interface", "Icons", "INV_Misc_QuestionMark" }, string.char(92))
end
TV.SpellIcon = spellIcon

local function showPickTip(r)
	local p, GT = r.psPick, GameTooltip
	if not (p and GT) then return end
	GT:SetOwner(r, "ANCHOR_RIGHT")
	local ok = r.psSpell and GT.SetSpellByID and pcall(GT.SetSpellByID, GT, r.psSpell)
	if not ok then GT:SetText(r.psName or (r.Title and r.Title:GetText()) or "") end
	local n = r.psNode
	GT:AddLine(" ")
	GT:AddLine(format(L["Pick %d of the plan, rank %d of %d"], p.order, p.rank, n and n.max or p.rank), 0.6, 0.8, 1)
	GT:Show()
end

local function hideTip() if GameTooltip then GameTooltip:Hide() end end

---------------------------------------------------------------------------
-- The steps sidebar
---------------------------------------------------------------------------

local function stepsOpen()
	local db = ns.DB and ns.DB()
	return db and db.talentSteps == true or false
end

local function row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, list.Scroll.Child)
	r:SetHeight(ROW_H)
	r.Selected = r:CreateTexture(nil, "BACKGROUND")
	r.Selected:SetTexture(Theme.Media("white"))
	r.Selected:SetAllPoints(r)
	W.Painter(r.Selected, function(t) t:SetVertexColor(Theme.Wash("selected")) end)
	r.Bar = r:CreateTexture(nil, "ARTWORK")
	r.Bar:SetTexture(Theme.Media("white"))
	r.Bar:SetWidth(2)
	r.Bar:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
	r.Bar:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
	W.Color(r.Bar, "accent")
	r.Level = W.Text(r, "number", "textMuted")
	r.Level:SetPoint("RIGHT", r, "LEFT", TEXT_X - 8, 0)
	r.Icon = r:CreateTexture(nil, "ARTWORK")
	r.Icon:SetSize(ICON, ICON)
	r.Icon:SetPoint("LEFT", r, "LEFT", TEXT_X, 0)
	r.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.Title = W.Text(r, "body", "text")
	r.Title:SetPoint("LEFT", r.Icon, "RIGHT", 6, 0)
	r:EnableMouse(true)
	r:SetScript("OnEnter", showPickTip)
	r:SetScript("OnLeave", hideTip)
	r.Sub = W.Text(r, "small", "textMuted")
	r.Sub:SetJustifyH("RIGHT")
	r.Sub:SetPoint("RIGHT", r, "RIGHT", -10, 0)
	rows[i] = r
	return r
end

local function band(i)
	local h = bands[i]
	if h then return h end
	h = CreateFrame("Frame", nil, list.Scroll.Child)
	h:SetHeight(HEAD_H)
	h.Text = W.Text(h, "label", "textMuted")
	h.Text:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", TEXT_X, 8)
	bands[i] = h
	return h
end

local function buildSteps()
	steps = CreateFrame("Frame", nil, root)
	steps:SetPoint("TOPLEFT", root, "TOPLEFT", 0, 0)
	steps:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 0, 0)
	steps:SetWidth(RAIL_W)
	W.Fill(steps, "sidebar")

	-- The head: the toggle, and (open) the list's name and count.
	steps.Toggle = W.IconButton(steps, "menu", 30, nil, function() TV.SetSteps(not stepsOpen()) end, 16)
	steps.Toggle:SetPoint("TOP", steps, "TOPLEFT", RAIL_W / 2, -10)
	steps.Title = W.Text(steps, "label", "text")
	steps.Title:SetPoint("LEFT", steps.Toggle, "RIGHT", 6, 0)
	steps.Title:SetText(L["Plan steps"])
	steps.Count = W.Text(steps, "small", "textMuted")
	steps.Count:SetJustifyH("RIGHT")
	steps.HeadRule = W.Divider(steps)
	steps.HeadRule:SetPoint("TOPLEFT", steps, "TOPLEFT", 0, -STEPS_HEAD)
	steps.HeadRule:SetPoint("TOPRIGHT", steps, "TOPRIGHT", 0, -STEPS_HEAD)

	-- Collapsed: the progress and the next pick under the toggle.
	steps.RailCount = W.Text(steps, "small", "textDim")
	steps.RailCount:SetJustifyH("CENTER")
	steps.RailCount:SetPoint("TOP", steps, "TOPLEFT", RAIL_W / 2, -STEPS_HEAD - 12)
	steps.Next = CreateFrame("Frame", nil, steps)
	steps.Next:SetSize(NEXT_ICON, NEXT_ICON)
	steps.Next:SetPoint("TOP", steps.RailCount, "BOTTOM", 0, -10)
	steps.Next.Icon = steps.Next:CreateTexture(nil, "ARTWORK")
	steps.Next.Icon:SetAllPoints(steps.Next)
	steps.Next.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	steps.Next.Ring = W.Tex(steps.Next, "OVERLAY", "white")
	steps.Next.Ring:SetPoint("TOPLEFT", steps.Next, "BOTTOMLEFT", 0, -2)
	steps.Next.Ring:SetPoint("TOPRIGHT", steps.Next, "BOTTOMRIGHT", 0, -2)
	steps.Next.Ring:SetHeight(2)
	W.Color(steps.Next.Ring, "accent")
	steps.Next:EnableMouse(true)
	steps.Next:SetScript("OnEnter", showPickTip)
	steps.Next:SetScript("OnLeave", hideTip)

	list = CreateFrame("Frame", nil, steps)
	list:SetPoint("TOPLEFT", steps, "TOPLEFT", 0, -STEPS_HEAD - 1)
	list:SetPoint("BOTTOMRIGHT", steps, "BOTTOMRIGHT", 0, 0)
	list.Scroll = W.Scroll(list)
	list.Scroll:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -4)
	list.Scroll:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, 8)
	list.Scroll.Child:SetWidth(LIST_W)
	list.Empty = W.Text(list.Scroll.Child, "note", "textMuted")
	list.Empty:SetWordWrap(true)
	list.Empty:SetWidth(LIST_W - TEXT_X * 2)
	list.Empty:SetJustifyH("LEFT")
	list.Empty:SetPoint("TOPLEFT", list.Scroll.Child, "TOPLEFT", SH.pad, -8)
end

-- Lays the sidebar out open or collapsed; its rail shows `count` and the next pick.
local function layoutSteps(count, nextPick, nextNode)
	local open = stepsOpen()
	steps:SetWidth(open and LIST_W or RAIL_W)
	list:SetShown(open)
	steps.Title:SetShown(open)
	steps.Count:SetShown(open)
	steps.RailCount:SetShown(not open)
	steps.Toggle:ClearAllPoints()
	if open then
		steps.Toggle:SetPoint("LEFT", steps, "TOPLEFT", 12, -STEPS_HEAD / 2)
		steps.Count:ClearAllPoints()
		steps.Count:SetPoint("RIGHT", steps, "TOPRIGHT", -16, -STEPS_HEAD / 2)
	else
		steps.Toggle:SetPoint("CENTER", steps, "TOPLEFT", RAIL_W / 2, -STEPS_HEAD / 2)
	end
	W.SetIcon(steps.Toggle, open and "chevron-left" or "menu")
	steps.Toggle.psTip = open and L["Hide the plan's steps"] or L["Show the plan's steps"]
	steps.Count:SetText(count or "")
	steps.RailCount:SetText(count or "")
	local nx = steps.Next
	nx.psPick, nx.psNode, nx.psSpell = nextPick, nextNode, nextNode and nextNode.spell
	nx.psName = nextPick and nextNode and nextNode.name or nil
	nx:SetShown(not open and nextPick ~= nil)
	if nextPick then nx.Icon:SetTexture(spellIcon(nextNode and nextNode.spell)) end
	shown.stepsOpen = open
	return open
end

---------------------------------------------------------------------------
-- The plan's header and page
---------------------------------------------------------------------------

function TV.Build(parent, shell)
	if root then return root end
	shellRef = shell
	root = CreateFrame("Frame", nil, parent)
	root:SetAllPoints(parent)
	buildSteps()

	local d = CreateFrame("Frame", nil, root)
	detail = d
	d:SetPoint("TOPLEFT", steps, "TOPRIGHT", 0, 0)
	d:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", 0, 0)
	W.Fill(d, "panel")
	local rule = W.Divider(d, true)
	rule:SetPoint("TOPLEFT", d, "TOPLEFT", 0, 0)
	rule:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 0, 0)

	-- The header: fixed above the page.
	local h = CreateFrame("Frame", nil, d)
	d.Head = h
	h:SetPoint("TOPLEFT", d, "TOPLEFT", 1, 0)
	h:SetPoint("TOPRIGHT", d, "TOPRIGHT", 0, 0)
	h:SetHeight(HEADER_H)
	h.Rule = W.Divider(h)
	h.Rule:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
	h.Rule:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 0)
	d.Title = W.Text(h, "heading", "text")
	d.Title:SetWordWrap(false)
	d.Title:SetJustifyH("LEFT")
	d.Title:SetPoint("TOPLEFT", h, "TOPLEFT", DPAD, -18)
	d.Sub = W.Text(h, "small", "textDim")
	d.Sub:SetWordWrap(false)
	d.Sub:SetJustifyH("LEFT")
	d.Sub:SetPoint("TOPLEFT", d.Title, "BOTTOMLEFT", 0, -6)
	d.NextIcon = h:CreateTexture(nil, "ARTWORK")
	d.NextIcon:SetSize(ICON, ICON)
	d.NextIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	d.NextIcon:SetPoint("TOPLEFT", h, "TOPLEFT", DPAD, -66)
	d.Status = W.Text(h, "note", "text")
	d.Status:SetWordWrap(false)
	d.Status:SetJustifyH("LEFT")
	d.Progress = W.ProgressLine(h, 4)
	d.Progress:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", DPAD, 14)
	d.Progress:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -DPAD - 64, 14)
	d.ProgressText = W.Text(h, "small", "textDim")
	d.ProgressText:SetJustifyH("RIGHT")
	d.ProgressText:SetPoint("RIGHT", h, "BOTTOMRIGHT", -DPAD, 16)

	-- The actions, right-aligned on the title's line (laid out by actions()).
	d.Follow = W.Button(h, L["Follow this plan"], function() TV.Follow() end, { primary = true, height = 28, icon = "icon-learn" })
	d.Follow.psTip = L["Follow this plan whatever spec gear advice uses."]
	d.Auto = W.Button(h, L["Follow my spec"], function() TV.FollowSpec() end, { height = 28 })
	d.Auto.psTip = L["Pick the plan for the spec AzerothRoute's gear advice uses."]
	-- AzerothRoute: Apply talents, on the followed plan while a point waits (Talents/Apply.lua).
	d.Apply = W.Button(h, L["Apply talents"], function() if T.Apply then T.Apply.Run() end end, { primary = true, height = 28 })
	d.Apply.psTip = L["Spend your unspent points on this plan's next picks, in order."]
	-- AzerothRoute: Remove, on an imported plan (a second click within three seconds confirms).
	d.Remove = W.Button(h, L["Remove plan"], nil, { ghost = true, height = 28 })
	d.Remove.psSetText = W.SetButtonText
	W.Confirm(d.Remove, L["Remove plan"], function() TV.RemoveShown() end)
	d.Import = W.IconButton(h, "plus", 28, L["Import a plan"], function() TV.SetImport(not importOpen) end, 14)
	for _, b in ipairs({ d.Follow, d.Auto, d.Apply, d.Remove }) do b:Hide() end

	d.Scroll = W.Scroll(d)
	d.Scroll:SetPoint("TOPLEFT", h, "BOTTOMLEFT", -1, -1)
	d.Scroll:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -4, 4)
	d.Body = d.Scroll.Child

	-- Coming soon (T.SOON): the AzerothRoute emblem in colour, in its soft glow (as on the
	-- options' About page), the heading, why, and what still follows the
	-- player's own talents, centred on the panel.
	soon = CreateFrame("Frame", nil, root)
	soon:SetAllPoints(root)
	W.Fill(soon, "panel")
	soon.Glyph = W.Tex(soon, "ARTWORK", "emblem-color")
	soon.Glyph:SetSize(72, 72)
	soon.Glyph:SetPoint("CENTER", soon, "CENTER", 0, 92)
	soon.Glow = W.Tex(soon, "BACKGROUND", "glow")
	soon.Glow:SetSize(200, 200)
	soon.Glow:SetPoint("CENTER", soon.Glyph, "CENTER", 0, 0)
	W.Painter(soon.Glow, function(t) local r, g, b = Theme.Accent(); t:SetVertexColor(r, g, b, 0.14) end)
	soon.Title = W.Text(soon, "hero", "text")
	soon.Title:SetJustifyH("CENTER")
	soon.Title:SetPoint("TOP", soon.Glyph, "BOTTOM", 0, -26)
	soon.Title:SetText(L["Coming soon"])
	soon.Text = W.Text(soon, "note", "textDim")
	soon.Text:SetJustifyH("CENTER")
	soon.Text:SetWordWrap(true)
	soon.Text:SetSpacing(3)
	soon.Text:SetWidth(420)
	soon.Text:SetPoint("TOP", soon.Title, "BOTTOM", 0, -12)
	soon.Text:SetText(L["Talent plans for every class are on their way. We're taking the time to get every pick right before AzerothRoute suggests one."])
	soon.Foot = W.Text(soon, "small", "textMuted")
	soon.Foot:SetJustifyH("CENTER")
	soon.Foot:SetWidth(420)
	soon.Foot:SetPoint("TOP", soon.Text, "BOTTOM", 0, -18)
	soon.Foot:SetText(L["Gear advice still follows the talents you choose."])
	soon:Hide()
	return root
end

local function detailWidth()
	local full = shellRef and (shellRef:GetWidth() - (shellRef.psRail or 0) - (shellRef.psSidebar or SH.sidebar) - 2) or 0
	if full <= 0 then full = 878 end
	return full - (stepsOpen() and LIST_W or RAIL_W)
end

-- The header's actions, right to left: the primary one last on the right. Returns their width.
local function actions(follow, auto, apply, remove)
	local d = detail
	local x = -DPAD
	local width = 0
	local function place(b, on)
		b:SetShown(on and true or false)
		if not on then return end
		b:ClearAllPoints()
		b:SetPoint("TOPRIGHT", d.Head, "TOPRIGHT", x, -16)
		local bw = b:GetWidth() or 0
		x = x - bw - 8
		width = width + bw + 8
	end
	place(d.Apply, apply)
	place(d.Follow, follow)
	place(d.Auto, auto)
	place(d.Remove, remove)
	place(d.Import, true)
	return width
end

-- The header's text: title, sub, status (with the next pick's icon) and progress.
local function header(title, sub, status, color, nextNode, done, total, buttonsW)
	local d = detail
	local width = detailWidth() - 1
	d.Title:SetText(title or "")
	d.Title:SetWidth(max(80, width - DPAD * 2 - (buttonsW or 0) - 12))
	d.Sub:SetText(sub or "")
	d.Sub:SetWidth(max(80, width - DPAD * 2 - (buttonsW or 0) - 12))
	d.NextIcon:SetShown(nextNode ~= nil)
	if nextNode then d.NextIcon:SetTexture(spellIcon(nextNode.spell)) end
	d.Status:ClearAllPoints()
	if nextNode then
		d.Status:SetPoint("LEFT", d.NextIcon, "RIGHT", 8, 0)
	else
		d.Status:SetPoint("TOPLEFT", d.Head, "TOPLEFT", DPAD, -68)
	end
	d.Status:SetWidth(max(80, width - DPAD * 2 - (nextNode and ICON + 8 or 0)))
	d.Status:SetText(status or "")
	W.Color(d.Status, color or "textDim")
	local hasProgress = total and total > 0 and done ~= nil
	d.Progress:SetShown(hasProgress and true or false)
	d.ProgressText:SetShown(hasProgress and true or false)
	if hasProgress then
		W.SetProgress(d.Progress, done / total, max(1, width - DPAD * 2 - 64))
		d.ProgressText:SetText(format("%d / %d", done, total))
	end
	shown.header = { title = title, status = status }
end

local function writer()
	local d = detail
	local width = detailWidth()
	d.Body:SetWidth(width)
	shown.bodyWidth = width
	local w = { y = -18, h = 0, n = 0, width = width - DPAD * 2 - 8 }
	function w.head(text, count)
		w.h = w.h + 1
		local h = heads[w.h] or W.SectionHeader(d.Body)
		heads[w.h] = h
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", d.Body, "TOPLEFT", DPAD, w.y)
		h:SetWidth(w.width)
		W.SetSection(h, text, count)
		h:Show()
		w.y = w.y - 44 - 2
		shown.heads[text] = true
	end
	function w.note(text, color)
		w.n = w.n + 1
		local n = notes[w.n]
		if not n then
			n = W.Text(d.Body, "note", "textDim")
			n:SetWordWrap(true)
			n:SetJustifyH("LEFT")
			n:SetJustifyV("TOP")
			notes[w.n] = n
		end
		W.Color(n, color or "textDim")
		n:ClearAllPoints()
		n:SetPoint("TOPLEFT", d.Body, "TOPLEFT", DPAD, w.y - 6)
		n:SetWidth(min(640, w.width))
		n:SetText(text)
		n:Show()
		w.y = w.y - 6 - n:GetStringHeight() - 10
		shown.notes[#shown.notes + 1] = text
	end
	return w
end

local function hideAll()
	for _, t in ipairs({ rows, bands, heads, notes }) do
		for _, r in ipairs(t) do r:Hide() end
	end
	if TV.HideTree then TV.HideTree() end
	if importer then importer:Hide() end
end

---------------------------------------------------------------------------
-- AzerothRoute: the import card (opened from the header)
---------------------------------------------------------------------------

local function inputBox(parent, hint, onEnter)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetAutoFocus(false)
	e:SetMaxLetters(400)
	Theme.Font(e, "label")
	W.Color(e, "text")
	e:SetHeight(30)
	e:SetTextInsets(10, 10, 0, 0)
	Theme.Skin(e, "editbox")
	e.Hint = W.Text(e, "label", "textMuted")
	e.Hint:SetWordWrap(false)
	e.Hint:SetJustifyH("LEFT")
	e.Hint:SetPoint("LEFT", e, "LEFT", 10, 0)
	e.Hint:SetPoint("RIGHT", e, "RIGHT", -10, 0)
	e.Hint:SetText(hint)
	e:SetScript("OnEditFocusGained", function(self) Theme.SetFocused(self, true) end)
	e:SetScript("OnEditFocusLost", function(self) Theme.SetFocused(self, false) end)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus() onEnter() end)
	e:SetScript("OnTextChanged", function(self) self.Hint:SetShown(self:GetText() == "") end)
	return e
end

local lastImport -- { text, color }: the line in the card after the last try

-- Imports what the boxes hold; on success closes the card and shows the new plan's tab.
function TV.ImportFromBoxes(link, name)
	local I = T.Import
	if not I then return end
	if importer then
		link = link or importer.Link:GetText()
		name = name or importer.Name:GetText()
	end
	local b, reason, a, c = I.Add(link, name)
	if not b then
		lastImport = { I.Message(reason, a, c), "warning" }
		importOpen = true
		TV.Render()
		return nil, reason
	end
	lastImport = nil
	importOpen = false
	if importer then
		importer.Link:SetText("")
		importer.Name:SetText("")
	end
	TV.SetTab(b.key)
	return b
end

local CARD_PAD = 16

local function buildImporter()
	if importer then return importer end
	local f = CreateFrame("Frame", nil, detail.Body)
	importer = f
	Theme.Skin(f, "inset")
	f.Title = W.Text(f, "label", "text")
	f.Title:SetPoint("TOPLEFT", f, "TOPLEFT", CARD_PAD, -CARD_PAD)
	f.Title:SetText(L["Import a plan"])
	f.Close = W.IconButton(f, "close", 22, L["Close"], function() TV.SetImport(false) end, 12)
	f.Close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
	f.Help = W.Text(f, "note", "textDim")
	f.Help:SetWordWrap(true)
	f.Help:SetJustifyH("LEFT")
	f.Help:SetPoint("TOPLEFT", f.Title, "BOTTOMLEFT", 0, -8)
	f.Help:SetText(L["Build a plan in the Icy Veins WoW Forever talent calculator, or open a guide's \"Open in Calculator\", and copy the page's address. Its points keep the order you spent them in."])
	f.Link = inputBox(f, L["Paste the calculator link here (Ctrl+V)"], function() TV.ImportFromBoxes() end)
	f.Name = inputBox(f, L["A name for the plan (optional)"], function() TV.ImportFromBoxes() end)
	f.Go = W.Button(f, L["Import plan"], function() TV.ImportFromBoxes() end, { primary = true, height = 28, icon = "plus" })
	f.Error = W.Text(f, "note", "warning")
	f.Error:SetWordWrap(true)
	f.Error:SetJustifyH("LEFT")
	f:Hide()
	return f
end

-- The card at the page's top; returns its height.
local function renderImport(w)
	local f = buildImporter()
	local width = min(640, w.width)
	local inner = width - CARD_PAD * 2
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", detail.Body, "TOPLEFT", DPAD, w.y)
	f.Help:SetWidth(inner - 24)
	local helpH = f.Help:GetStringHeight()
	local y = CARD_PAD + 16 + 8 + helpH + 12
	f.Link:ClearAllPoints()
	f.Link:SetPoint("TOPLEFT", f, "TOPLEFT", CARD_PAD, -y)
	f.Link:SetWidth(inner)
	y = y + 30 + 8
	f.Name:ClearAllPoints()
	f.Name:SetPoint("TOPLEFT", f, "TOPLEFT", CARD_PAD, -y)
	f.Name:SetWidth(inner)
	y = y + 30 + 12
	f.Go:ClearAllPoints()
	f.Go:SetPoint("TOPLEFT", f, "TOPLEFT", CARD_PAD, -y)
	y = y + 28
	f.Error:SetShown(lastImport ~= nil)
	if lastImport then
		f.Error:ClearAllPoints()
		f.Error:SetPoint("TOPLEFT", f, "TOPLEFT", CARD_PAD, -(y + 10))
		f.Error:SetWidth(inner)
		f.Error:SetText(lastImport[1])
		W.Color(f.Error, lastImport[2])
		y = y + 10 + f.Error:GetStringHeight()
		shown.importError = lastImport[1]
	end
	y = y + CARD_PAD
	f:SetSize(width, y)
	f:Show()
	w.y = w.y - y - 18
	shown.importOpen = true
end

---------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------

-- Where the player stands on the plan they follow.
local function statusText(c)
	local s = c.state
	local data, nxt = c.data, s.next
	if s.status == "early" then return L["No talent points yet. The first pick is marked once the game gives you one."], "textDim" end
	if s.status == "complete" then return L["Every pick in this plan is learned."], "success" end
	if s.status == "offplan" then
		local n = 0
		for _, r in pairs(s.offPlan) do n = n + r end
		return format(n == 1 and L["1 point is spent outside this plan. Its marks on the talent frame show where; a respec puts you back on it."] or L["%d points are spent outside this plan. Its marks on the talent frame show where; a respec puts you back on it."], n), "warning"
	end
	if s.status == "behind" then
		if s.unspent == 1 then return format(L["1 point to spend. Next: %s."], T.PickText(data, nxt, c.valid)), "accent" end
		return format(L["%d points to spend. Next: %s."], s.unspent, T.PickText(data, nxt, c.valid)), "accent"
	end
	return format(L["On plan. Next point: %s."], T.PickText(data, nxt, c.valid)), "text"
end

local REASONS = {
	off = L["Talent plans are turned off. Turn them on under Options > Questing > Talents."],
	class = L["There is no talent plan for your class yet."],
	noconfig = L["The talent tree is not loaded yet. It will be once you are in the world."],
	notree = L["The talent tree is not loaded yet. It will be once you are in the world."],
}

-- c: the current state when this is the followed plan (progress marks);
-- valid: the live tree's names, for every plan. Fills the list only while the sidebar is open.
local function renderList(build, c, valid, open)
	local s = c and c.state
	local y, nr, nb = 0, 0, 0
	local lastBand
	for _, p in ipairs(open and build.picks or {}) do
		local b = floor((p.order - 1) / BAND) * BAND + 1
		if b ~= lastBand then
			lastBand = b
			nb = nb + 1
			local h = band(nb)
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", list.Scroll.Child, "TOPLEFT", ROW_X, -y)
			h:SetWidth(LIST_W - ROW_X * 2)
			h.Text:SetText(format(L["Picks %d-%d"], b, min(b + BAND - 1, #build.picks)))
			h:Show()
			y = y + HEAD_H
		end
		nr = nr + 1
		local r = row(nr)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", list.Scroll.Child, "TOPLEFT", ROW_X, -y)
		r:SetWidth(LIST_W - ROW_X * 2)
		local n = build.data.nodes[p.node]
		local done = s and (p.order < (s.next and s.next.order or math.huge))
		local isNext = s and s.next == p
		r.Selected:SetShown(isNext or false)
		r.Bar:SetShown(isNext or false)
		r.Level:SetText(tostring(p.order))
		r.Title:SetText(T.NodeName(build.data, p.node, valid))
		W.Color(r.Title, isNext and "accent" or (done and "textMuted" or "text"))
		r.Sub:SetText(format("%d/%d", p.rank, n.max))
		r.Title:SetWidth(max(40, min(LIST_W - ROW_X * 2 - TEXT_X - 50 - ICON - 6, floor(r.Title:GetStringWidth() + 1))))
		r.psPick = p
		r.psNode, r.psSpell = n, n and n.spell
		r.Icon:SetTexture(spellIcon(n and n.spell))
		r.Icon:SetDesaturated(done and true or false)
		r.Icon:SetAlpha(done and 0.6 or 1)
		r:Show()
		y = y + ROW_H
	end
	for i = nr + 1, #rows do rows[i]:Hide() end
	for i = nb + 1, #bands do bands[i]:Hide() end
	list.Empty:SetShown(open and #build.picks == 0)
	W.SetScrollContent(list.Scroll, y + 16)
	shown.rows = nr
	shown.titles = {}
	for i = 1, nr do shown.titles[i] = rows[i].Title:GetText() end
end

function TV.Render()
	if not root then return end
	hideAll()
	for k in pairs(shown) do shown[k] = nil end
	shown.notes, shown.heads = {}, {}
	local data = T.Data()
	local c, reason = T.Current()
	-- Coming soon (T.SOON): one page over the whole section, no plan panes.
	local paused = reason == "soon"
	soon:SetShown(paused)
	steps:SetShown(not paused)
	detail:SetShown(not paused)
	if paused then
		if shellRef then W.ShellTitle(shellRef, L["Talents"], L["A talent plan, pick by pick"]) end
		shown.empty = reason
		return
	end
	if not data or reason == "off" then
		reason = reason or "class"
		if shellRef then W.ShellTitle(shellRef, L["Talents"], L["A talent plan, pick by pick"]) end
		local open = layoutSteps(nil, nil, nil)
		renderList({ picks = {} }, nil, nil, open)
		list.Empty:SetText(L["No plan for this character."])
		list.Empty:SetShown(open)
		local w = writer()
		local bw = actions(false, false, false, false)
		detail.Import:Hide()
		header(L["Talents"], nil, REASONS[reason] or REASONS.class, "textDim", nil, nil, nil, bw)
		shown.empty = reason
		W.SetScrollContent(detail.Scroll, -w.y + 24)
		return
	end
	local followed = c and c.build or T.ActiveBuild(data)
	-- Tabs are keyed by plan; a key that is gone (a removed import) shows the followed plan.
	local build = (tab and T.BuildByKey(data, tab)) or followed
	local mine = build == followed
	local state = mine and c and c.state or nil
	if shellRef then
		W.ShellTitle(shellRef, L["Talents"], format(L["%s plan for %s"], followed.specName, UnitClass("player") or "")
			.. (c and c.state and (DOT .. format(L["%d of %d picks"], c.state.done, c.state.total)) or ""))
	end

	-- The steps.
	local nextPick = state and state.next or nil
	local nextNode = nextPick and build.data.nodes[nextPick.node] or nil
	if nextNode and nextPick then nextNode = setmetatable({ name = T.NodeName(build.data, nextPick.node, c and c.valid) }, { __index = nextNode }) end
	local count = state and format("%d/%d", state.done, state.total) or tostring(#build.picks)
	local open = layoutSteps(count, nextPick, nextNode)
	renderList(build, state and c or nil, c and c.valid, open)

	-- The header.
	local status, color
	if reason == "stale" then
		status, color = format(L["This plan no longer matches the game's talent tree (missing: %s). It is shown as written, without marks on the talent frame, until AzerothRoute is updated."], table.concat(c.valid.missing, ", ")), "warning"
		shown.status = "stale"
	elseif not mine then
		status, color = format(L["You are following the %s plan."], followed.specName), "textDim"
		shown.status = "other"
	elseif state then
		status, color = statusText(c)
		shown.status = state.status
	elseif reason then
		status, color = REASONS[reason] or tostring(reason), "textDim"
		shown.status = reason
	end
	local choice = T.Choice()
	local follow, auto = not mine or choice == "auto", choice ~= "auto"
	local canApply = mine and c and c.staged and c.staged.status == "behind" and (c.staged.unspent or 0) > 0 or false
	local removable = build.imported and true or false
	if mine and choice == "auto" then W.SetButtonText(detail.Follow, L["Keep this plan"]) else W.SetButtonText(detail.Follow, L["Follow this plan"]) end
	local bw = actions(follow, auto, canApply, removable)
	-- The next pick's icon beside the status while there is a next point to take.
	local st = state and state.status
	local showNext = nextNode and not (st == "early" or st == "complete" or st == "offplan") and nextNode or nil
	header(format(L["%s plan"], build.specName), build.split .. DOT .. format(L["%d picks, in order"], #build.picks),
		status, color, showNext, state and state.done, state and state.total, bw)
	shown.spec, shown.followed, shown.mine = build.specName, followed.specName, mine
	shown.apply, shown.removable = canApply, removable
	shown.follow, shown.auto = detail.Follow:IsShown(), detail.Auto:IsShown()
	TV.shownKey = build.key

	-- The page: the import card, the trees, About this plan.
	local w = writer()
	if importOpen then renderImport(w) end
	if TV.DrawTree then
		local th = TV.DrawTree(detail.Body, DPAD, w.y, w.width, build, c, mine)
		w.y = w.y - th - 24
	end
	w.head(L["About this plan"])
	shown.about = true
	if data.summary and mine then w.note(data.summary, "text") end
	-- Keyed by the level the source plan reaches them at; shown as a rough
	-- guide only, since points can come sooner.
	local lvs = {}
	for lv in pairs(build.notes or {}) do lvs[#lvs + 1] = lv end
	table.sort(lvs)
	for _, lv in ipairs(lvs) do w.note(format(L["Around level %d: %s"], lv, build.notes[lv]), "text") end
	if build.imported then
		w.note(format(L["Imported from %s, in the order of its points."], build.link or "?"), "textMuted")
	elseif build.updated then
		w.note(format(L["Picks from %s (%s, updated %s), one point a level, checked against the game's talent tree."], data.source, build.link or data.url, build.updated), "textMuted")
	else
		w.note(format(L["Picks from %s (%s), checked against the game's talent tree; notes in AzerothRoute's words."], data.source, data.url), "textMuted")
	end
	W.SetScrollContent(detail.Scroll, -w.y + 24)
end

local function repaint()
	local P = UI.Picker
	if root and root:IsVisible() and P and P.Render then P.Render() else TV.Render() end
end

function TV.SetTab(key)
	key = key and tostring(key) or nil
	-- The old Import tab (a saved choice): the import card on the followed plan.
	if key == IMPORT_TAB then
		key = nil
		importOpen = true
	end
	tab = key
	if list then W.ScrollTo(list.Scroll, 0) end
	if detail then W.ScrollTo(detail.Scroll, 0) end
	repaint()
end

-- Opens or closes the import card over the plan shown.
function TV.SetImport(open)
	importOpen = open and true or false
	if not importOpen then lastImport = nil end
	if importOpen and detail then W.ScrollTo(detail.Scroll, 0) end
	repaint()
end

-- Opens or collapses the steps sidebar; remembered for the next time.
function TV.SetSteps(open)
	local db = ns.DB and ns.DB()
	if db then db.talentSteps = open and true or false end
	repaint()
end

-- The sidebar index: one tab per plan (the class's, then imported ones).
function TV.Nav()
	local data = T.Data()
	if not data or T.SOON then return {}, nil end
	local c = T.Current()
	local followed = c and c.build or T.ActiveBuild(data)
	local out = {}
	for _, b in ipairs(data.builds) do
		out[#out + 1] = { key = b.key, label = b.specName, icon = b == followed and "icon-learn" or nil, count = b.split }
	end
	local current = tab
	if not (current and T.BuildByKey(data, current)) then current = followed.key end
	return out, current
end

function TV.Follow()
	local data = T.Data()
	if not data then return end
	local c = T.Current()
	local b = (tab and T.BuildByKey(data, tab)) or (c and c.build) or T.ActiveBuild(data)
	if b then return T.Choose(b.key) end
end

-- Removes the imported plan on show, then shows the followed plan.
function TV.RemoveShown()
	local key = TV.shownKey
	if not (key and T.Import and T.Import.Remove(key)) then return end
	tab = nil
	repaint()
end

function TV.FollowSpec()
	tab = nil
	T.Choose("auto")
end

function TV.Shown() return shown end
TV.rows = rows

function TV.Show()
	local P = UI.Picker
	if UI.ShowPicker then UI.ShowPicker() end
	if P and P.ShowSection then P.ShowSection("Talents") end
	TV.Render()
end

ns.On("SHOW_TALENTS", TV.Show)
ns.On("TALENTS_UPDATED", function() if root and root:IsVisible() then repaint() end end)

if UI.RegisterSection then
	UI.RegisterSection({
		key = "Talents", label = L["Talents"], icon = "icon-learn", order = 40,
		build = TV.Build, render = TV.Render,
		nav = TV.Nav, onNav = TV.SetTab,
	})
end
