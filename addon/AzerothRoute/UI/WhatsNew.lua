-- What's new: a window in the welcome's look (UI/Welcome.lua's building
-- blocks), 600 wide and centred, that tells a player who updated what the
-- release changed for them. One page: a compact night hero (the band, the
-- haze, the Dipper and the emblem on the right) with "What's new in
-- AzerothRoute <version>" in Hero; the release's notes under hairlines, each a
-- glyph, a heading and its line, in a list that scrolls once it would make
-- the window taller than MAX_H; a footer with "Full notes: <site>" (text
-- only, and only with a SITE set) on the left, "Open the guide list" and
-- "Got it" on the right.
--
-- NOTES holds the releases' notes, newest first: a release with something to
-- tell adds an entry, and the window shows the newest.
--
-- Per account: AzerothRouteDB.whatsNewSeen, the version of the notes last shown.
-- The notes are about the addon, not one character, so a player with alts
-- reads them once. A fresh install (ns.IsNewAccount) gets Install, and
-- the newest notes are marked seen without showing; an account from before
-- this window (no flag) has updated, so its notes are due. At login they
-- open while the flag differs from the newest notes' version; opening sets
-- it, so a /reload or a logout with it still up does not bring it back.
--
-- It opens a few seconds after login, never in combat, during a cinematic,
-- in an instance or battleground, over the route choice, or while the
-- welcome is up or due: it waits for each to end (WELCOME_CLOSED,
-- PLAYER_REGEN_ENABLED, CINEMATIC_STOP, PLAYER_ENTERING_WORLD, the route
-- choice's close). /azerothroute whatsnew (SHOW_WHATSNEW) and About open it
-- again at any time out of combat.

local ADDON, ns = ...
local UI, Theme, W, Anim = ns.UI, ns.Theme, ns.Widgets, ns.Anim
local L = ns.L
local max = math.max

local WN = {}
UI.WhatsNew = WN

local function cmd(text)
	return "|c" .. Theme.Hex("text") .. text .. "|r"
end

-- A zone by its map ID in the client's language (Forever's new zones have
-- no name of AzerothRoute's own to translate).
local function zone(id, english)
	return ns.Compat.GetMapName(id) or english
end

-- The releases' notes, newest first. Each note: its glyph and colour, its
-- heading and its line (a function, so the commands it names take the
-- theme's colours when shown), and the setting it is about when it has one
-- (`setting`, a settings key: the note opens the settings on it).
-- AzerothRoute's own release notes.
-- The newest release says 0.8.0 (from VERSION); older ones keep their number.
local NOTES = {
	{
		version = "0.8.0",
		notes = {
			{ glyph = "bolt", color = "accent", head = L["Aura Studio"], setting = "auraStudio.enabled", text = function()
				return L["Open the Aura Studio editor"]
			end },
			{ glyph = "sliders", color = "accent", head = L["Combat HUD"], setting = "auras.playerEnabled", text = function()
				return L["Player buffs, debuffs, class resources and cooldown styling."]
			end },
			{ glyph = "check", color = "success", head = L["Copy chat"], text = function()
				return L["Select text to copy, then press Ctrl+C."]
			end },
		},
	},
	{
		version = "0.7.0",
		notes = {
			{ glyph = "qol-target", color = "accent", head = L["Unit frames in combat"], text = function()
				return L["Target and focus buffs, debuffs and cast bars stay visible in combat, and the ones you cast are larger."]
			end },
			{ glyph = "sliders", color = "accent", head = L["More in the installer"], text = function()
				return L["A new Interface page, plus switches for object glow, loot sparkles and flight games."]
			end },
			{ glyph = "check", color = "success", head = L["Copy chat fix"], text = function()
				return L["The copy window keeps long chat inside its frame and scrolls."]
			end },
		},
	},
	{
		version = "0.6.0",
		notes = {
			{ glyph = "palette", color = "accent", head = L["A new look"], text = function()
				return L["Rounded windows and buttons, a flat header, blue buttons and switches, and Continue guide at the foot of the menu, in the style of the Battle.net app."]
			end },
			{ glyph = "icon-collect", color = "accent", head = L["Gathering routes"], text = function()
				return L["A new page in the menu: a loop of herb or ore spots for your Herbalism or Mining in the best zones, and the arrow takes you round it."]
			end },
			{ glyph = "hourglass", color = "accent", head = L["Race your best character"], text = function()
				return L["Leveling pace now compares every level with your fastest other character: a mark on the bar and how much faster or slower you were."]
			end },
			{ glyph = "icon-level", color = "accent", head = L["A card every 10 levels"], text = function()
				return L["At 20, 30, 40, 50 and 60: those ten levels' time, kills, quests and deaths, against your best character. At 60, your whole run."]
			end },
			{ glyph = "check", color = "success", head = L["Self-found, respected"], text = function()
				return L["Self-found characters no longer get auction house buys."]
			end },
		},
	},
	{
		version = "0.5.2",
		notes = {
			{ glyph = "check", color = "success", head = L["Options window fix"], text = function()
				return L["Resizing the Options window no longer shows an error."]
			end },
			{ glyph = "palette", color = "accent", head = L["WoW Forever's blue and gold"], text = function()
				return L["The Azeroth colours now match WoW Forever: night blue grounds, gold, and Forever blue for quests and the route."]
			end },
		},
	},
	{
		version = "0.5.1",
		notes = {
			{ glyph = "palette", color = "accent", head = L["WoW Forever's blue and gold"], text = function()
				return L["The Azeroth colours now match WoW Forever: night blue grounds, gold, and Forever blue for quests and the route."]
			end },
		},
	},
	{
		version = "0.5.0",
		notes = {
			{ glyph = "hourglass", color = "accent", head = L["Leveling pace"], text = function()
				return L["A new page in the menu: your XP per hour, the time to your next level and to 60 at your pace, and every level you played as a bar."]
			end },
		},
	},
	{
		version = "0.4.0",
		notes = {
			{ glyph = "icon-learn", color = "accent", head = L["Talent points, one click"], text = function()
				return L["After a level-up a card names your plan's next talent: Apply talents spends the point without opening anything."]
			end },
		},
	},
	{
		version = "0.3.0",
		notes = {
			{ glyph = "plus", color = "accent", head = L["Import your own talent plan"], text = function()
				return L["Paste an Icy Veins talent calculator link under Talents > Import a plan: it becomes a plan you can follow and apply, in the order of its points."]
			end },
		},
	},
	{
		version = "0.2.0",
		notes = {
			{ glyph = "icon-learn", color = "accent", head = L["Talent plans from Icy Veins"], text = function()
				return L["Every spec's leveling build from Icy Veins' WoW Forever guides, one point a level from 10 to 60."]
			end },
			{ glyph = "check", color = "success", head = L["Today's talent trees"], text = function()
				return L["Talents Forever added or changed, like Shieldsworn or Boot Knife, are in the plans and the trees."]
			end },
		},
	},
	{
		version = "0.1.0",
		notes = {
			{ glyph = "guides", color = "accent", head = L["The first AzerothRoute release"], text = function()
				return L["A new engine: leveling 1 to 60 for every race, class quests, professions, reputations, dungeons and rares."]
			end },
			{ glyph = "icon-goto", color = "accent", head = L["Your route, walked for you"], text = function()
				return L["The arrow takes real roads, the journey lists every flight and boat, and the map draws the way."]
			end },
			{ glyph = "icon-learn", color = "accent", head = L["Talent plans"], text = function()
				return L["A plan for every spec, pick by pick, and Apply talents to spend your points in order."]
			end },
			{ glyph = "palette", color = "accent", head = L["A new look"], text = function()
				return L["The Azeroth colours and the route mark, with every theme still in Options."]
			end },
		},
	},
}
WN.NOTES = NOTES
WN.LATEST = NOTES[1].version

local DELAY = 3 -- seconds after login: after the welcome's own delay, so a due welcome goes first
local MAX_H = 440 -- the window's height at most (its size with five notes); more notes scroll
local SITE = nil -- no website: the footer's "Full notes" line stays hidden

local F
local pending -- nil | "login" | "asked": waiting for the moment it may open
local hookedRC

local function seen()
	return ns.DB().whatsNewSeen == WN.LATEST
end

local function inCinematic()
	return (InCinematic and InCinematic()) or (IsInCinematicScene and IsInCinematicScene()) or false
end

local function welcomeBusy()
	local Wel = UI.Welcome
	return Wel and Wel.Busy and Wel.Busy() or false
end

local function routeChoiceUp()
	local RC = UI.RouteChoice
	return RC and RC.IsShown and RC.IsShown() or false
end

local function close()
	if F then F:Hide() end
end

-- The guide list on its home view: the open tabs, then "Suggested for you".
local function openGuideList()
	close()
	UI.ShowPicker()
	if UI.Picker and UI.Picker.SetView then UI.Picker.SetView("home") end
end

local function build()
	local K = UI.Welcome.Kit
	F = CreateFrame("Frame", "AzerothRouteWhatsNew", ns.UIParent)
	F:SetFrameStrata("DIALOG")
	F:SetToplevel(true)
	F:SetClampedToScreen(true)
	F:EnableMouse(true)
	F:SetMovable(true)
	F:SetWidth(K.WIDTH)
	F:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	F:Hide()
	Theme.Skin(F, "window")
	local function drag(frame)
		ns.DragWindow(frame, F)
	end
	drag(F)

	-- The hero: the night, the Dipper and the emblem on the right, the title
	-- on the 32 edge. It drags the window.
	local h = CreateFrame("Frame", nil, F)
	h:SetWidth(K.INNER)
	Anim.Anchor(h, "TOPLEFT", F, "TOPLEFT", 1, -1)
	if h.SetClipsChildren then h:SetClipsChildren(true) end
	drag(h)
	h.Sky = CreateFrame("Frame", nil, h)
	h.Sky:SetAllPoints(h)
	h.Night = K.night(h, h.Sky, 160, { haze = 0.8, band = 0.6, bottom = "bg" })
	K.dipper(h.Sky, 400, 52, 0.62, -8)
	K.emblem(h.Sky, 40, K.SIDE_X, K.SIDE_Y, 120, 44)
	h.Title = K.para(h.Sky, "hero", "text", K.CHERO_TEXT_W, 2)
	F.Hero = h

	-- The notes on the 32 edge, in a list that scrolls when they don't fit.
	local sf = W.Scroll(F)
	F.Scroll = sf
	local p = sf.Child
	p:SetWidth(K.CW)
	F.Body = p
	p.Notes = {}

	-- The ✕.
	F.Close = W.IconButton(F, "close", 28, L["Close"], close, 12)
	F.Close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -12)
	F.Close:SetFrameLevel(F:GetFrameLevel() + 40)
	W.FrameClose(F, F.Close)

	-- The footer: the notes' site on the left, the buttons on the right.
	local foot = CreateFrame("Frame", nil, F)
	foot:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", 1, 1)
	foot:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -1, 1)
	foot:SetHeight(K.FOOT_H)
	foot:SetFrameLevel(F:GetFrameLevel() + 30)
	W.Fill(foot, "footer")
	local rule = W.Divider(foot)
	rule:SetPoint("TOPLEFT", foot, "TOPLEFT", 0, 0)
	rule:SetPoint("TOPRIGHT", foot, "TOPRIGHT", 0, 0)
	F.Foot = foot
	F.Site = W.Text(foot, "note", "textMuted")
	F.Site:SetPoint("LEFT", foot, "LEFT", K.FOOT_PAD, 0)
	F.GotIt = W.Button(foot, L["Got it"], close, { primary = true })
	F.GotIt:SetPoint("RIGHT", foot, "RIGHT", -K.FOOT_PAD, 0)
	F.GuideList = W.Button(foot, L["Open the guide list"], openGuideList)
	F.GuideList:SetPoint("RIGHT", F.GotIt, "LEFT", -8, 0)

	if W.Rim then F.Rim = W.Rim(F) end
	F:SetScript("OnShow", function(self)
		Anim.To(self, "alpha", 0, 1, Anim.BASE, "out")
		Anim.Anchor(h, "TOPLEFT", F, "TOPLEFT", 1, -1)
		Anim.To(h, "alpha", 0, 1, Anim.BASE, "out")
		Anim.To(h, "offset", -8, 0, Anim.BASE, "out")
	end)
	ns.CloseOnEscape("AzerothRouteWhatsNew")
	WN.frame = F
	if ns.Gamepad and ns.Gamepad.Register then
		ns.Gamepad.Register(F, {
			initial = function(rows)
				for i, w in ipairs(rows) do if w == F.GotIt then return i end end
			end,
		})
	end
end

-- A note about a setting leads to it: the whole note answers the pointer
-- (the hover wash, a chevron on its heading's line) and a click opens the
-- settings on that setting's row (UI.ShowSetting), What's new closing. A
-- note with no setting stays text: no wash, no click.
local function linkNote(p, n, key)
	n.psSetting = key
	if not key then
		if n.Hit then n.Hit:Hide() end
		if n.Chevron then n.Chevron:Hide() end
		n.Link = nil
		return
	end
	if not n.Hit then
		local b = CreateFrame("Button", nil, p)
		W.Hover(b)
		b:SetScript("OnClick", function()
			local k = n.psSetting
			close()
			if k and UI.ShowSetting then UI.ShowSetting(k) end
		end)
		b:SetScript("OnEnter", function(self)
			W.Color(n.Chevron, "text")
			W.Tooltip(self, "ANCHOR_TOP", n.Head:GetText(), { L["Click to open this setting."] })
		end)
		b:SetScript("OnLeave", function(self)
			W.Color(n.Chevron, "textMuted")
			W.HideTooltip(self)
		end)
		n.Hit = b
		n.Chevron = W.Tex(p, "ARTWORK", "chevron-right", "textMuted")
		n.Chevron:SetSize(9, 9)
	end
	n.Link = n.Chevron
end

-- Lays the newest notes out; the window takes their height.
local function render()
	local K = UI.Welcome.Kit
	local entry = NOTES[1]
	local h, p = F.Hero, F.Body
	h.Title:SetText(L["What's new in AzerothRoute %s"]:format(entry.version))
	K.place(h.Title, K.EDGE, 40)
	local heroH = max(112, 40 + h.Title:GetStringHeight() + 28)
	h:SetHeight(heroH)

	for _, n in pairs(p.Notes) do
		K.layNote(p, n, 0, false)
		if n.Hit then n.Hit:Hide() end
	end
	local y = 0
	for i, note in ipairs(entry.notes) do
		local n = p.Notes[i]
		if not n then
			n = K.noteRow(p, note.glyph, note.color, note.head)
			p.Notes[i] = n
		end
		n.Head:SetText(note.head)
		n.Text:SetText(note.text())
		linkNote(p, n, note.setting)
		local top = y
		y = K.layNote(p, n, y, true)
		if note.setting then
			n.Hit:ClearAllPoints()
			n.Hit:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -top)
			n.Hit:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -top)
			n.Hit:SetHeight(max(1, y - top))
			n.Hit:Show()
		end
	end
	local bodyH = max(1, y - 10)
	local fixed = 1 + heroH + K.BOTTOM + K.FOOT_H + 1
	local viewH = math.min(bodyH, MAX_H - fixed)
	local sf = F.Scroll
	sf:ClearAllPoints()
	sf:SetPoint("TOPLEFT", F, "TOPLEFT", 1 + K.EDGE, -(1 + heroH))
	sf:SetPoint("TOPRIGHT", F, "TOPRIGHT", -1, -(1 + heroH))
	sf:SetHeight(viewH)
	W.SetScrollContent(sf, viewH < bodyH and y or bodyH, viewH) -- scrolled to the end, the last note keeps its margin
	W.ScrollTo(sf, 0)
	if SITE and SITE ~= "" then
		F.Site:SetText(L["Full notes: %s"]:format(SITE))
		F.Site:Show()
	else
		F.Site:SetText("")
		F.Site:Hide()
	end
	F:SetHeight(math.ceil(fixed + viewH))
	if F.Rim and W.LayoutRim then W.LayoutRim(F) end
end

local try -- forward

-- Wait for the route choice to close (not for AzerothRoute hiding it with the
-- rest: it stays open then), then try again.
local function afterRouteChoice()
	local RC = UI.RouteChoice
	if not hookedRC and RC and RC.frame then
		hookedRC = true
		RC.frame:HookScript("OnHide", function(self) if not self:IsShown() then try() end end)
	end
end

-- Open now, or once the fight, the cinematic, the instance, the route choice
-- or the welcome allows. A request opens anywhere out of combat.
local function open(why)
	if ns.Compat.InCombat() or inCinematic() then
		pending = pending == "asked" and "asked" or why
		return
	end
	if why == "login" then
		if ns.Compat.IsInInstance() or welcomeBusy() then
			pending = "login"
			return
		end
		if routeChoiceUp() then
			pending = "login"
			afterRouteChoice()
			return
		end
	end
	pending = nil
	ns.DB().whatsNewSeen = WN.LATEST -- shown: a reload or logout from here does not repeat it
	if not F then build() end
	render()
	F:Show()
	F:Raise()
end

function try()
	if pending == "asked" or (pending == "login" and not seen()) then open(pending) end
end

function WN.Show()
	open("asked")
end

function WN.Hide()
	pending = nil
	close()
end

function WN.IsShown()
	return F ~= nil and F:IsShown()
end

-- A fresh install marks the newest notes seen: it gets the welcome instead.
ns.OnInit(function()
	local db = ns.DB()
	if db.whatsNewSeen == nil and ns.IsNewAccount() then db.whatsNewSeen = WN.LATEST end
end)

ns.OnLogin(function()
	if seen() then return end
	pending = "login"
	if C_Timer and C_Timer.After then ns.After(DELAY, try) else try() end
end)

ns.RegisterEvent("PLAYER_REGEN_ENABLED", function() try() end)
ns.RegisterEvent("CINEMATIC_STOP", function()
	if C_Timer and C_Timer.After then ns.After(1, try) else try() end
end)
-- Out of an instance or battleground.
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
	if pending and C_Timer and C_Timer.After then ns.After(DELAY, try) end
end)
ns.On("WELCOME_CLOSED", function() try() end)
ns.On("SHOW_WHATSNEW", function() WN.Show() end)
Theme.OnChanged(function()
	if F and F:IsShown() then render() end
end)
