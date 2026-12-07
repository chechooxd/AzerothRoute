-- AzerothRoute opt-in in-place skinning of Blizzard's CooldownManager viewers
-- (Essential, Utility, BuffIcon, BuffBar) using weak tables for zero taint (GPL-3.0-only).
local _, ns = ...
local Theme = ns.Theme
local CC = ns.CombatCore

local CMS = {}
ns.CooldownManagerSkin = CMS

local PREFIX = "combat."
local floor, max = math.floor, math.max
local readable = (CC and CC.Readable) or function(v) return v end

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

function CMS.IsViewerEnabled()
	local cv = rawget(_G, "C_CooldownViewer")
	local cvar = rawget(_G, "C_CVar")
	local gb = cvar and cvar.GetCVarBool
	if type(gb) ~= "function" then gb = rawget(_G, "GetCVarBool") end
	return cv ~= nil and type(gb) == "function" and gb("cooldownViewerEnabled") == true
end

-- Classic is the game's own UI (Theme.NativeUI): the module stands down, its toggles kept.
local function nativeUI()
	return ns.Theme and ns.Theme.NativeUI and ns.Theme.NativeUI() or false
end

function CMS.IsActive()
	return not nativeUI() and ns.Get and ns.Get(PREFIX .. "cdmSkinEnabled") and not isGamepad() and CMS.IsViewerEnabled() or false
end

local function snapshot(read, object)
	local values = { read(object) }
	if #values == 0 then return nil end
	for i = 1, #values do
		values[i] = readable(values[i])
		if values[i] == nil then return nil end
	end
	return values
end

local function same(a, b)
	if not (a and b and #a == #b) then return false end
	for i = 1, #a do if a[i] ~= b[i] then return false end end
	return true
end

-- Keep stock values off Blizzard frames. If Blizzard changes a property while
-- the skin is active, keep its newer value instead of restoring over it.
local function style(p, object, getter, setter, ...)
	if type(object) ~= "table" then return end
	local read = type(getter) == "function" and getter or object[getter]
	local write = type(setter) == "function" and setter or object[setter]
	if type(read) ~= "function" or type(write) ~= "function" then return end
	local old = snapshot(read, object)
	if not old then return end
	p.stock = p.stock or {}
	local property
	for _, saved in ipairs(p.stock) do
		if saved.object == object and saved.setter == setter then
			property = saved
			break
		end
	end
	if not property then
		property = { object = object, setter = setter, read = read, write = write }
		p.stock[#p.stock + 1] = property
	end
	if not same(property.styled, old) then property.original = old end
	write(object, ...)
	property.styled = snapshot(read, object)
end

local function restore(property)
	local current = snapshot(property.read, property.object)
	if same(current, property.styled) then property.write(property.object, unpack(property.original)) end
end

local function unstyle(p)
	if p.border then p.border:Hide() end
	if p.bg then p.bg:Hide() end
	if p.barBorder then p.barBorder:Hide() end
	for _, property in ipairs(p.stock or {}) do pcall(restore, property) end
	p.stock, p.styled = nil, nil
end

local function styleFont(p, fs, role, scale)
	-- Theme.Font registers permanent repaint hooks; use the font spec only
	-- so no theme pass touches these Blizzard strings after disabling the skin.
	if not (fs and Theme and Theme.FontSpec) then return end
	local path, size = Theme.FontSpec(role)
	local script = Theme.ScriptFont and fs.GetText and Theme.ScriptFont(fs:GetText())
	path = script or path
	if path and size then
		style(p, fs, "GetFont", "SetFont", path, max(8, floor(size * scale + 0.5)), "OUTLINE")
		style(p, fs, "GetShadowOffset", "SetShadowOffset", 1, -1)
		style(p, fs, "GetShadowColor", "SetShadowColor", 0, 0, 0, 0.9)
	end
end

local function getFill(bar)
	local t = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	if not t then return end
	local atlas = t.GetAtlas and readable(t:GetAtlas())
	if atlas and (bar.SetStatusBarAtlas or t.SetAtlas) then return "atlas", atlas end
	if not atlas and t.GetTexture then
		local texture = readable(t:GetTexture())
		if texture then return "texture", texture end
	end
end

local function setFill(bar, kind, value)
	if kind == "texture" then
		bar:SetStatusBarTexture(value)
	elseif bar.SetStatusBarAtlas then
		bar:SetStatusBarAtlas(value)
	else
		bar:GetStatusBarTexture():SetAtlas(value)
	end
end

local function styleIcon(item)
	if not item or isStyled(item) then return end
	local p = getPieces(item)
	local ar, ag, ab = 0.85, 0.72, 0.35
	if CC and CC.Accent then ar, ag, ab = CC.Accent() end

	local icon = item.Icon or (item.GetIconTexture and item:GetIconTexture())
	style(p, icon, "GetTexCoord", "SetTexCoord", 0.08, 0.92, 0.08, 0.92)
	if not p.border then
		local b = CreateFrame("Frame", nil, item)
		b:SetAllPoints(item)
		if b.SetFrameLevel and item.GetFrameLevel then
			b:SetFrameLevel((item:GetFrameLevel() or 1) + 2)
		end
		p.border = b
	end
	if CC and CC.Border then CC.Border(p.border, ar, ag, ab, 0.85, 1) end
	p.border:Show()

	local apps = item.Applications and item.Applications.Applications or item.Count
	styleFont(p, apps, "number", 0.88)
end

local function styleBar(item)
	if not item or isStyled(item) then return end
	local bar = item.Bar
	if not bar then return end
	local p = getPieces(item)
	local ar, ag, ab = 0.85, 0.72, 0.35
	if CC and CC.Accent then ar, ag, ab = CC.Accent() end
	local tex = (CC and CC.Media and CC.Media("white")) or "Interface\\Buttons\\WHITE8x8"

	if bar.SetStatusBarTexture then style(p, bar, getFill, setFill, "texture", tex) end
	style(p, bar, "GetStatusBarColor", "SetStatusBarColor", ar, ag, ab, 1)
	style(p, bar.BarBG, "GetAlpha", "SetAlpha", 0)
	style(p, bar.Pip, "GetAlpha", "SetAlpha", 0)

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
	p.bg:Show()
	p.barBorder:Show()

	style(p, item.Icon and item.Icon.Icon, "GetTexCoord", "SetTexCoord", 0.08, 0.92, 0.08, 0.92)
	styleFont(p, bar.Name, "small", 0.90)
	styleFont(p, bar.Duration, "number", 0.88)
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
	if not CMS.IsActive() then
		for _, p in pairs(pieces) do
			if p.styled then unstyle(p) end
		end
		return
	end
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
	ns.On("NATIVE_UI_CHANGED", function() CMS.Refresh() end)
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "combat" or path:match("^combat%.")) then
			CMS.Refresh()
		end
	end)
end

CMS._pieces = function(item) return item and pieces[item] or nil end
