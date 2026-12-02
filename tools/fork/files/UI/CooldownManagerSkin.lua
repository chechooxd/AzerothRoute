-- AzerothRoute opt-in in-place skinning of Blizzard's CooldownManager viewers
-- (Essential, Utility, BuffIcon, BuffBar) using weak tables for zero taint (GPL-3.0-only).
local _, ns = ...
local Theme = ns.Theme
local CC = ns.CombatCore

local CMS = {}
ns.CooldownManagerSkin = CMS

local PREFIX = "combat."
local max = math.max

ns.RegisterDefaults("combat", {
	cdmSkinEnabled = false,
	resourcesEnabled = false,
	resourcesShowCombo = true,
	resourcesShowShiftMana = true,
	resourcesShowFSR = true,
	resourcesShowManaCost = true,
	pos = {
		resources = false,
	},
})

local pieces = setmetatable({}, { __mode = "k" })
local hookedViewers = setmetatable({}, { __mode = "k" })
local styleRun = 0

local function getPieces(frame)
	local p = pieces[frame]
	if not p then
		p = {}
		pieces[frame] = p
	end
	return p
end

local function isStyled(item)
	local p = getPieces(item)
	if p.styled == styleRun then return true end
	p.styled = styleRun
	return false
end

local function isGamepad()
	return ns.GamepadUI and ns.GamepadUI() and true or false
end

function CMS.IsActive()
	if not (ns.Get and ns.Get(PREFIX .. "cdmSkinEnabled")) then return false end
	if isGamepad() then return false end
	local cv = rawget(_G, "C_CooldownViewer")
	local gb = rawget(_G, "GetCVarBool")
	if not (cv and type(gb) == "function" and gb("cooldownViewerEnabled") == true) then
		return false
	end
	return true
end

local function styleIcon(item)
	if not item or isStyled(item) then return end
	local p = getPieces(item)
	local ar, ag, ab = 0.85, 0.72, 0.35
	if CC and CC.Accent then ar, ag, ab = CC.Accent() end

	local icon = item.Icon or (item.GetIconTexture and item:GetIconTexture())
	if type(icon) == "table" and icon.SetTexCoord then
		pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
	end
	if not p.border then
		local b = CreateFrame("Frame", nil, item)
		b:SetAllPoints(item)
		if b.SetFrameLevel and item.GetFrameLevel then
			b:SetFrameLevel((item:GetFrameLevel() or 1) + 2)
		end
		p.border = b
	end
	if CC and CC.Border then CC.Border(p.border, ar, ag, ab, 0.85, 1) end

	local apps = item.Applications and item.Applications.Applications or item.Count
	if type(apps) == "table" and CC and CC.ApplyFont then
		CC.ApplyFont(apps, "number", 0.88, "OUTLINE")
	end
end

local function styleBar(item)
	if not item or isStyled(item) then return end
	local bar = item.Bar
	if not bar then return end
	local p = getPieces(item)
	local ar, ag, ab = 0.85, 0.72, 0.35
	if CC and CC.Accent then ar, ag, ab = CC.Accent() end
	local tex = (CC and CC.Media and CC.Media("white")) or "Interface\\Buttons\\WHITE8x8"

	if bar.SetStatusBarTexture then pcall(bar.SetStatusBarTexture, bar, tex) end
	if bar.SetStatusBarColor then pcall(bar.SetStatusBarColor, bar, ar, ag, ab, 1) end
	if bar.BarBG and bar.BarBG.SetAlpha then bar.BarBG:SetAlpha(0) end
	if bar.Pip and bar.Pip.SetAlpha then bar.Pip:SetAlpha(0) end

	if not p.bg then
		p.bg = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
		p.bg:SetAllPoints(bar)
		p.barBorder = CreateFrame("Frame", nil, bar)
		p.barBorder:SetAllPoints(bar)
		p.barBorder:SetFrameLevel(max(1, (bar.GetFrameLevel and bar:GetFrameLevel() or 1) + 2))
	end
	p.bg:SetTexture(tex)
	p.bg:SetVertexColor(0.08, 0.08, 0.10, 0.88)
	if CC and CC.Border then CC.Border(p.barBorder, ar, ag, ab, 0.85, 1) end

	if item.Icon and item.Icon.Icon and item.Icon.Icon.SetTexCoord then
		pcall(item.Icon.Icon.SetTexCoord, item.Icon.Icon, 0.08, 0.92, 0.08, 0.92)
	end
	if CC and CC.ApplyFont then
		if bar.Name then CC.ApplyFont(bar.Name, "small", 0.90, "OUTLINE") end
		if bar.Duration then CC.ApplyFont(bar.Duration, "number", 0.88, "OUTLINE") end
	end
end

local VIEWERS = {
	EssentialCooldownViewer = styleIcon,
	UtilityCooldownViewer = styleIcon,
	BuffIconCooldownViewer = styleIcon,
	BuffBarCooldownViewer = styleBar,
}

local function applyViewer(name, styler)
	local viewer = rawget(_G, name)
	if type(viewer) ~= "table" then return end
	if not hookedViewers[viewer] then
		hookedViewers[viewer] = true
		local hsf = rawget(_G, "hooksecurefunc")
		if type(hsf) == "function" then
			if type(viewer.RefreshLayout) == "function" then
				hsf(viewer, "RefreshLayout", function()
					if CMS.IsActive() then CMS.SkinViewer(name) end
				end)
			end
			if type(viewer.RefreshData) == "function" then
				hsf(viewer, "RefreshData", function()
					if CMS.IsActive() then CMS.SkinViewer(name) end
				end)
			end
		end
	end
	local pool = viewer.itemFramePool
	if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
		for item in pool:EnumerateActive() do
			pcall(styler, item)
		end
	end
end

function CMS.SkinViewer(name)
	local styler = VIEWERS[name]
	if styler and CMS.IsActive() then
		applyViewer(name, styler)
	end
end

function CMS.Refresh()
	if not CMS.IsActive() then return end
	styleRun = styleRun + 1
	for name, styler in pairs(VIEWERS) do
		applyViewer(name, styler)
	end
end

local function onEvent(event)
	if event == "PLAYER_ENTERING_WORLD" or event == "CVAR_UPDATE" then
		CMS.Refresh()
	end
end

if ns.RegisterEvent then
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", onEvent)
	ns.RegisterEvent("CVAR_UPDATE", onEvent)
end

local registry = rawget(_G, "EventRegistry")
if registry and registry.RegisterCallback then
	registry:RegisterCallback("EditMode.Enter", CMS.Refresh, CMS)
	registry:RegisterCallback("EditMode.Exit", CMS.Refresh, CMS)
end

if Theme and Theme.OnChanged then Theme.OnChanged(CMS.Refresh) end
if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "combat" or path:match("^combat%.")) then
			CMS.Refresh()
		end
	end)
end

CMS._pieces = function(item) return item and pieces[item] or nil end
