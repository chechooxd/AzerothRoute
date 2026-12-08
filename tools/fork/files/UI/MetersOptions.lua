-- AzerothRoute Blizzard Damage Meter skinning settings page with live preview (GPL-3.0-only).
local ns = AzerothRoute
local Theme, W, L = ns.Theme, ns.Widgets, ns.L
local MT = ns.Meters
if not (MT and ns.RegisterOptions) then return end

local floor = math.floor
local PAGE = L["Meters"]
local KEY = "meters"

local function buildPreview(host)
	local panel = CreateFrame("Frame", nil, host)
	Theme.Skin(panel, "panel")

	local box = CreateFrame("Frame", nil, panel)
	local preview = MT.BuildPreviewPanel(box)

	local function previewBoxHeight()
		local barH = math.max(18, math.min(36, floor((tonumber(ns.Get("meters.barHeight")) or 26) + 0.5)))
		return 38 + 5 * (barH + 4)
	end

	local function paint()
		local boxH = previewBoxHeight()
		box:SetHeight(boxH)
		panel:SetHeight(12 * 2 + boxH)
		preview.Paint()
	end

	W.Painter(panel, paint)
	paint()

	function panel:Layout(width)
		local pad = 12
		local boxW = math.max(220, width - pad * 2)
		local boxH = previewBoxHeight()
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -pad)
		box:SetSize(boxW, boxH)
		paint()
		local height = pad * 2 + boxH
		self:SetHeight(height)
		return height
	end

	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "meters" or path:match("^meters%.") or path:match("^unitFrames%.colors%.")) then
			paint()
		end
	end)

	panel.preview = preview
	return panel
end

-- The game's own damage meter (CVar damageMeterEnabled): the same switch as in the game's settings.
local NATIVE_CVAR = "damageMeterEnabled"
local function nativeOn()
	local C = C_CVar
	local v = C and C.GetCVar and C.GetCVar(NATIVE_CVAR) or (GetCVar and GetCVar(NATIVE_CVAR))
	return v ~= nil and tostring(v) ~= "0"
end
-- on nil (a reset of the page): the game's setting is left as it is.
local function setNative(on)
	if on == nil or on == nativeOn() then return end
	local C = C_CVar
	local set = C and C.SetCVar or SetCVar
	if set then pcall(set, NATIVE_CVAR, on and "1" or "0") end
end

local function percent(v) return floor(v * 100 + 0.5) .. "%" end
local function pixels(v) return floor(v + 0.5) .. " px" end

local specs = {
	{
		key = KEY, page = PAGE, group = "interface", order = 33, icon = "qol-upgrade",
		subtitle = L["Built-in damage and healing meter styled to match your theme."],
		tab = PAGE, section = L["Combat & threat meter"],
		preview = buildPreview, previewBeside = true,
		controls = {
			{ kind = "toggle", label = L["Show Blizzard damage meter"], get = nativeOn, set = setNative,
				search = "meters blizzard damage meter show enable native game cvar",
				help = L["Turns the game's own damage meter on or off, the same switch as in the game's settings. The styling below applies to it."] },
			{ kind = "toggle", key = "meters.enabled", label = L["Style Blizzard damage meter"],
				search = "meters blizzard damage meter skin healing threat enable",
				help = L["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] },
			{ kind = "slider", key = "meters.bgAlpha", label = L["Backdrop opacity"],
				min = 0.2, max = 1.0, step = 0.05, format = percent,
				search = "meters backdrop opacity alpha background",
				help = L["Opacity of the dark panel behind the window."] },
			{ kind = "toggle", key = "meters.cleanHeader", label = L["Clean header backdrop"],
				search = "meters clean header backdrop flat dark",
				help = L["Replace Blizzard's default header art with a flat dark header matching your active skin."] },
			{ kind = "toggle", key = "meters.headerRule", label = L["Header divider"],
				search = "meters header divider separator line",
				help = L["Show a crisp accent line separating the header from the bars."] },
		},
	},
	{
		key = KEY, page = PAGE, group = "interface", order = 33, icon = "qol-upgrade",
		tab = PAGE, section = L["Layout & bars"],
		controls = {
			{ kind = "toggle", key = "meters.satinBars", label = L["Satin flat bars"],
				search = "meters satin flat bars texture",
				help = L["Replace Blizzard's default bar texture with a crisp satin bar finish."] },
			{ kind = "toggle", key = "meters.showBorders", label = L["Bar borders"],
				search = "meters bar borders frame edge",
				help = L["Draw a subtle skin-accent border around each meter bar."] },
			{ kind = "slider", key = "meters.barHeight", label = L["Bar height"],
				min = 18, max = 36, step = 1, format = pixels,
				search = "meters bar height size tall thick wide rows",
				help = L["Height of each player bar in the damage meter."] },
			{ kind = "slider", key = "meters.fontScale", label = L["Text size"],
				min = 0.8, max = 1.3, step = 0.05, format = percent,
				search = "meters text size font scale",
				help = L["Scale of the text inside the damage meter."] },
		},
	},
}

for _, spec in ipairs(specs) do
	local ok, err = ns.RegisterOptions(spec)
	if not ok and geterrorhandler then geterrorhandler()(err) end
end
