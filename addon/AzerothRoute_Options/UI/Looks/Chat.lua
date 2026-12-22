-- AzerothRoute Cleaner Chat settings page with live preview (GPL-3.0-only).
local ns = AzerothRoute
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local CH = ns.Chat
if not (CH and ns.RegisterOptions) then return end

local floor = math.floor
local PAGE = L["Chat"]
local KEY = "chat"

-- Everything on the page works through the styled chat window.
local MASTER = { key = "chat.enabled", label = L["Style chat window"] }
local function chatOff() return not ns.Get(MASTER.key) end

local function buildPreview(host)
	local panel = CreateFrame("Frame", nil, host)
	Theme.Skin(panel, "panel")

	local box = CreateFrame("Frame", nil, panel)
	box.psEdgeNow = true
	Theme.Skin(box, "window")

	local textWell = box:CreateTexture(nil, "BACKGROUND", nil, 1)
	textWell:SetTexture(Theme.Media and Theme.Media("white") or "Interface\\Buttons\\WHITE8x8")
	textWell:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -25)
	textWell:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -4, 4)
	textWell:SetVertexColor(0.08, 0.07, 0.06, 0.78)
	textWell:Hide()
	box.textWell = textWell

	local header = CreateFrame("Frame", nil, box)
	header:SetHeight(24)
	header:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	header:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)

	local rule = header:CreateTexture(nil, "OVERLAY", nil, 1)
	rule:SetTexture(Theme.Media and Theme.Media("white") or "Interface\\Buttons\\WHITE8x8")
	rule:SetHeight(1)
	rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 2, 0)
	rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -2, 0)

	local tabs = {}
	local tabKeys = { "Game", "Guild", "Channels" }
	local prev
	for i, k in ipairs(tabKeys) do
		local fs = header:CreateFontString(nil, "OVERLAY")
		Theme.Font(fs, "small")
		fs:SetText(L[k])
		if prev then
			fs:SetPoint("LEFT", prev, "RIGHT", 12, 0)
		else
			fs:SetPoint("LEFT", header, "LEFT", 10, 0)
		end
		tabs[i] = fs
		prev = fs
	end

	local lines = {}
	for i = 1, 6 do
		local fs = box:CreateFontString(nil, "OVERLAY")
		fs:SetWordWrap(true)
		fs:SetJustifyH("LEFT")
		lines[i] = fs
	end

	local SAMPLES = {
		{ "CHAT_MSG_GUILD", "Anyone up for Scarlet Monastery?", "Arthas", "WARRIOR", nil, "15:46" },
		{ "CHAT_MSG_SAY", "Hello there!", "Garrus Solliden", "PALADIN", nil, "15:47" },
		{ "CHAT_MSG_PARTY", "Pulling the next pack.", "Jaina", "MAGE", nil, "15:48" },
		{ "CHAT_MSG_WHISPER", "Need a portal to Stormwind?", "Medivh", "MAGE", nil, "15:48" },
		{ "CHAT_MSG_WHISPER_INFORM", "Yes please, invite me!", "Garrus Solliden", "PALADIN", nil, "15:49" },
		{ "CHAT_MSG_RAID", "Ready check in 10 seconds.", "Thrall", "SHAMAN", nil, "15:50" },
	}

	local function paint()
		local alpha = tonumber(ns.Get("chat.bgAlpha")) or 0.88
		box.psBgAlpha = alpha
		box.psEdgeNow = true
		if Theme.Repaint then Theme.Repaint(box) end

		local bgr, bgg, bgb = Theme.Color("bg")
		local light = (0.299 * (bgr or 0) + 0.587 * (bgg or 0) + 0.114 * (bgb or 0)) > 0.5
		textWell:SetShown(light)

		local ar, ag, ab = Theme.Accent()
		local dr, dg, db, da = Theme.Color("divider")
		rule:SetVertexColor(dr or ar, dg or ag, db or ab, math.max(da or 0.45, 0.45))

		local tr, tg, tb = Theme.Color("tabRest")
		for i, fs in ipairs(tabs) do
			Theme.Font(fs, "small")
			if i == 1 then
				fs:SetTextColor(ar, ag, ab, 1)
			else
				fs:SetTextColor(tr or 0.76, tg or 0.74, tb or 0.70, 1)
			end
		end

		local fSz = tonumber(ns.Get("chat.fontSize")) or 13
		local previewSz = math.max(9, math.min(14, floor(fSz * 0.86 + 0.5)))
		for i, s in ipairs(SAMPLES) do
			local fs = lines[i]
			Theme.Font(fs, "body")
			if fs.GetFont and fs.SetFont then
				local p = fs:GetFont()
				if p then fs:SetFont(p, previewSz, "") end
			end
			fs:SetText(CH.FormatLine(s[1], s[2], s[3], s[4], s[5], s[6]))
		end
	end

	W.Painter(panel, paint)
	paint()

	function panel:Layout(width)
		local pad = 12
		local boxW = math.max(200, width - pad * 2)
		local boxH = 164
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -pad)
		box:SetSize(boxW, boxH)

		local y = 30
		for i, fs in ipairs(lines) do
			fs:ClearAllPoints()
			fs:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -y)
			fs:SetPoint("TOPRIGHT", box, "TOPRIGHT", -10, -y)
			y = y + 21
		end
		local height = pad * 2 + boxH
		self:SetHeight(height)
		return height
	end

	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "chat" or path:match("^chat%.") or path:match("^unitFrames%.colors%.")) then
			paint()
		end
	end)

	panel.box = box
	panel.lines = lines
	return panel
end

local function percent(v) return floor(v * 100 + 0.5) .. "%" end
local function px(v) return tostring(floor(v + 0.5)) .. " px" end

local specs = {
	{
		key = KEY, page = PAGE, group = "interface", order = 32, icon = "icon-talk",
		subtitle = L["Clean chat frame, tabs, edit box and quick channel bar."],
		tab = PAGE, section = L["Chat window"], preview = buildPreview, previewBeside = true,
		controls = {
			{ kind = "toggle", key = "chat.enabled", label = L["Style chat window"],
				search = "chat window frame tabs scroll hide buttons clean",
				help = L["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] },
			{ kind = "slider", key = "chat.bgAlpha", label = L["Backdrop opacity"], disabled = chatOff, master = MASTER,
				min = 0.2, max = 1.0, step = 0.05, format = percent,
				search = "chat backdrop opacity alpha dark background",
				help = L["Opacity of the dark panel behind the window."] },
			{ kind = "slider", key = "chat.fontSize", label = L["Chat font size"], disabled = chatOff, master = MASTER,
				min = 10, max = 18, step = 1, format = px,
				search = "chat font size text size",
				help = L["Text size inside the chat window."] },
		},
	},
	{
		key = KEY, page = PAGE, group = "interface", order = 32, icon = "icon-talk",
		tab = PAGE, section = L["Message formatting"],
		controls = {
			{ kind = "toggle", key = "chat.timestamps", label = L["Timestamps"], disabled = chatOff, master = MASTER,
				search = "chat timestamps time hh mm",
				help = L["Show <HH:MM> timestamps before chat messages."] },
			{ kind = "toggle", key = "chat.shortChannels", label = L["Short channel names"], disabled = chatOff, master = MASTER,
				search = "chat short channels guild party raid whisper",
				help = L["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] },
			{ kind = "toggle", key = "chat.classIcons", label = L["Class icons & colours"], disabled = chatOff, master = MASTER,
				search = "chat class icons colors colours names",
				help = L["Show class icons and class-coloured names for players in chat."] },
			{ kind = "toggle", key = "chat.linkTooltips", label = L["Hover link tooltips"], disabled = chatOff, master = MASTER,
				search = "chat hover link tooltips item spell quest",
				help = L["Show item, spell, quest and achievement tooltips when hovering chat links."] },
			{ kind = "toggle", key = "chat.whisperMarkers", label = L["Whisper markers"], disabled = chatOff, master = MASTER,
				search = "chat whisper markers incoming outgoing",
				help = L["Highlight incoming and outgoing whispers cleanly."] },
		},
	},
}

for _, spec in ipairs(specs) do
	local ok, err = ns.RegisterOptions(spec)
	if not ok and geterrorhandler then geterrorhandler()(err) end
end
