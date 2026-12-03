-- Native Blizzard Edit Mode bridge (WoW Forever, Interface 16001).
--
-- While Edit Mode is open, every movable AzerothRoute frame gets an
-- EditModeSystemSelectionTemplate overlay (the FlareUI / LibEditMode style):
-- click to select it, drag to move it. Snapping reads EditModeMagnetismManager
-- and the mover grid read-only, and the drop lands through the mover's own
-- spec.set, so positions stay in the module's settings exactly like a
-- /ar unlock drag would leave them.
--
-- Per-Edit-Mode-layout positions: every drop is also kept under
-- editModeLayouts.<layout name>.<mover key>, and the stored places are put
-- back whenever the active Edit Mode layout changes (or Edit Mode opens).
--
-- Zero-taint contract: this file NEVER calls C_EditMode.SaveLayouts (it
-- crashes the client from addon code), C_EditMode.SetActiveLayout,
-- EditModeManagerFrame:ClearSelectedSystem, or the magnetism manager's
-- StartSnapping / StopSnapping (they only understand Blizzard's own system
-- frames). Blizzard frames are only watched through HookScript and
-- hooksecurefunc; C_EditMode.GetLayouts and IsSnapEnabled are read-only.
--
-- Combat safety: a drag is committed and dropped on PLAYER_REGEN_DISABLED;
-- overlays are only built out of combat, and every move goes through the
-- movers' own combat-guarded set path.

local ADDON, ns = ...
local L = ns.L

local EM = {}
ns.EditMode = EM

ns.RegisterDefaults("editModeLayouts", {})

local CC = ns.CombatCore
local readable = (CC and CC.Readable) or (ns.Compat and ns.Compat.Readable) or function(v) return v end
local floor, abs, max, min = math.floor, math.abs, math.max, math.min

-- The modules whose live previews Edit Mode shows (each SetPreview guards its
-- own feature flag and combat).
local PREVIEW_MODULES = { "UnitFrames", "PlayerAuras", "BossFrames", "ClassResources", "RaidFrames", "AuraEngine" }

local selections = {} -- mover key -> selection overlay
local selectedKey = nil
local drag = nil -- { key, frame }
local activeIndex = nil
local activeLayout = nil -- resolved layout name (a settings-path-safe string)
local pendingLayout = nil -- a layout to apply once combat ends
local managerHooked = false
local entered = false
local root = nil -- the bridge's event frame

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

---------------------------------------------------------------------------
-- Layout names: the presets by index, custom layouts by their stored name
---------------------------------------------------------------------------

local PRESET_NAMES = { "Modern", "Classic", "Gamepad" }

local function presetCount()
	local e = rawget(_G, "Enum")
	local meta = e and e.EditModePresetLayoutsMeta
	local n = meta and tonumber(readable(meta.NumValues))
	return n or #PRESET_NAMES
end

-- A layout name safe as one settings-path segment (a dot would split it).
local function safeName(name)
	local s = tostring(name or ""):gsub("[^%w_%- ]", "_"):gsub("%s+", " ")
	return s ~= "" and s or "Modern"
end

local function resolveLayoutName(index)
	index = tonumber(index)
	if not index then return nil end
	if index <= presetCount() then return PRESET_NAMES[index] or ("Preset " .. index) end
	local ce = rawget(_G, "C_EditMode")
	if ce and ce.GetLayouts then
		local ok, info = pcall(ce.GetLayouts)
		if ok and type(info) == "table" and type(info.layouts) == "table" then
			local entry = info.layouts[index - presetCount()]
			if type(entry) == "table" and entry.layoutName then
				return tostring(readable(entry.layoutName) or entry.layoutName)
			end
		end
	end
	return "Layout " .. index
end

-- The active layout as it stands (read-only; the event keeps it current).
local function detectActiveLayout()
	local ce = rawget(_G, "C_EditMode")
	if ce and ce.GetLayouts then
		local ok, info = pcall(ce.GetLayouts)
		if ok and type(info) == "table" then
			local i = tonumber(readable(info.activeLayout))
			if i then return i, resolveLayoutName(i) end
		end
	end
	return nil, nil
end

function EM.LayoutName()
	return activeLayout
end

function EM.IsEntered()
	return entered
end

function EM.Selections()
	return selections
end

---------------------------------------------------------------------------
-- Per-layout positions
---------------------------------------------------------------------------

local function layoutPath(layout, key)
	return "editModeLayouts." .. safeName(layout) .. "." .. key
end

local function saveLayoutPosition(key)
	if not (activeLayout and ns.Set) then return end
	local M = ns.Movers
	local spec = M and M.Spec and M.Spec(key)
	if not spec then return end
	local p, rp, x, y = spec.get()
	if type(p) == "string" then
		ns.Set(layoutPath(activeLayout, key), { p, rp or p, tonumber(x) or 0, tonumber(y) or 0 })
	end
end

local function applyLayoutPositions(layout)
	if inCombat() then
		pendingLayout = layout
		return false
	end
	local M = ns.Movers
	if not (M and M.Keys and M.Spec and M.Movable) then return false end
	local moved = false
	for _, key in ipairs(M.Keys() or {}) do
		local spec = M.Spec(key)
		local pos = spec and ns.GetStored and ns.GetStored(layoutPath(layout, key))
		if type(pos) == "table" and type(pos[1]) == "string" and M.Movable(key) then
			pcall(spec.set, pos[1], pos[2] or pos[1], tonumber(pos[3]) or 0, tonumber(pos[4]) or 0)
			moved = true
		end
	end
	return moved
end

---------------------------------------------------------------------------
-- Snapping: read-only from EditModeMagnetismManager, else the mover's grid
---------------------------------------------------------------------------

local function magnetismTargets()
	local mgr = rawget(_G, "EditModeMagnetismManager")
	local xs, ys = {}, {}
	if type(mgr) ~= "table" then return xs, ys end
	local grid = mgr.magneticGridLines
	if type(grid) == "table" then
		for _, v in ipairs(grid.vertical or {}) do
			local n = tonumber(readable(type(v) == "table" and (v.position or v.x) or v))
			if n then xs[#xs + 1] = n end
		end
		for _, hl in ipairs(grid.horizontal or {}) do
			local n = tonumber(readable(type(hl) == "table" and (hl.position or hl.y) or hl))
			if n then ys[#ys + 1] = n end
		end
	end
	return xs, ys
end

local function snapEnabled()
	local m = rawget(_G, "EditModeManagerFrame")
	if m and m.IsSnapEnabled then
		local ok, v = pcall(m.IsSnapEnabled, m)
		if ok and readable(v) == false then return false end
	end
	return true
end

-- The move along one axis that lands the box's near edge, centre or far edge
-- on the nearest target within th (nil when none is that close).
local function nearestAxis(pos, size, targets, th)
	local bestD
	for _, t in ipairs(targets) do
		for k = 0, 2 do
			local d = t - (pos + size * k / 2)
			if abs(d) <= th and (not bestD or abs(d) < abs(bestD)) then bestD = d end
		end
	end
	return bestD
end

-- The mover space's screen: UIParent's own size, exactly what the movers'
-- geometry uses (Movers.lua screen()); a fallback for a UIParent with none.
local function screenUnits()
	local w = tonumber(readable(UIParent.GetWidth and UIParent:GetWidth())) or 0
	local h = tonumber(readable(UIParent.GetHeight and UIParent:GetHeight())) or 0
	if w < 1 or h < 1 then
		local u = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
		if type(u) ~= "number" or u <= 0 then u = 1 end
		w = (GetScreenWidth() or 1920) / u
		h = (GetScreenHeight() or 1080) / u
	end
	return w, h
end

local function snapRect(left, bottom, w, h)
	local sw, sh = screenUnits()
	if snapEnabled() then
		local th = (ns.Movers and ns.Movers.SNAP) or 6
		local xs, ys = magnetismTargets()
		xs[#xs + 1], xs[#xs + 1], xs[#xs + 1] = 0, sw / 2, sw
		ys[#ys + 1], ys[#ys + 1], ys[#ys + 1] = 0, sh / 2, sh
		local dx = nearestAxis(left, w, xs, th)
		local dy = nearestAxis(bottom, h, ys, th)
		if dx then left = left + dx end
		if dy then bottom = bottom + dy end
		-- Where no line took, the mover's own grid still applies.
		if ns.Get and ns.Get("movers.grid") then
			local g = tonumber(ns.Get("movers.gridSize")) or 32
			if g > 0 then
				if not dx then left = sw / 2 + floor((left - sw / 2) / g + 0.5) * g end
				if not dy then bottom = sh / 2 + floor((bottom - sh / 2) / g + 0.5) * g end
			end
		end
	end
	return max(0, min(sw - w, left)), max(0, min(sh - h, bottom))
end

---------------------------------------------------------------------------
-- Dragging: the frame itself moves (StartMoving), the drop lands through the
-- mover's own MoveTo, which saves through the frame's own setting.
---------------------------------------------------------------------------

local function liveFrameRect(frame)
	local M = ns.Movers
	local ratio = (M and M.Ratio and M.Ratio(frame, 1)) or 1
	local l = (frame.GetLeft and frame:GetLeft()) or 0
	local b = (frame.GetBottom and frame:GetBottom()) or 0
	local w = (frame.GetWidth and frame:GetWidth()) or 0
	local h = (frame.GetHeight and frame:GetHeight()) or 0
	return (tonumber(readable(l)) or 0) * ratio, (tonumber(readable(b)) or 0) * ratio,
		(tonumber(readable(w)) or 0) * ratio, (tonumber(readable(h)) or 0) * ratio
end

local function selectOverlay(key)
	if selectedKey == key then return end
	local prev = selectedKey and selections[selectedKey]
	if prev then
		if prev.ShowSelected then pcall(prev.ShowSelected, prev, false) end
		if prev.ShowHighlighted then pcall(prev.ShowHighlighted, prev) end
	end
	selectedKey = key
	local sel = key and selections[key]
	if sel and sel.ShowSelected then pcall(sel.ShowSelected, sel, true) end
end

local function startDrag(key)
	if inCombat() or drag then return end
	local M = ns.Movers
	local spec = M and M.Spec and M.Spec(key)
	local frame = spec and spec.frame and spec.frame()
	if not frame then return end
	selectOverlay(key)
	if frame.SetMovable then frame:SetMovable(true) end
	if frame.StartMoving then frame:StartMoving() end
	drag = { key = key, frame = frame }
end

-- The drop: snap where the frame landed, then commit through the mover (its
-- set saves the module's own setting) and keep the place for this layout.
-- Safe to run when combat just interrupted the drag: the commit is only a
-- setting write, and the modules' own apply is combat-guarded.
local function stopDrag()
	if not drag then return end
	local d = drag
	drag = nil
	if d.frame.StopMovingOrSizing then d.frame:StopMovingOrSizing() end
	if d.frame.SetMovable then d.frame:SetMovable(false) end
	local M = ns.Movers
	if not (M and M.Rect and M.MoveTo) then return end
	local left, bottom, w, h = liveFrameRect(d.frame)
	local _, _, rw, rh = M.Rect(d.key)
	if not w or w < 1 then w = rw or 100 end
	if not h or h < 1 then h = rh or 20 end
	left, bottom = snapRect(left, bottom, w, h)
	if M.MoveTo(d.key, left, bottom) then
		saveLayoutPosition(d.key)
	end
end

---------------------------------------------------------------------------
-- Overlays: one EditModeSystemSelectionTemplate child per movable frame
---------------------------------------------------------------------------

local function buildOverlays()
	local M = ns.Movers
	if not (M and M.Keys and M.Spec and M.Movable) then return end
	for _, key in ipairs(M.Keys() or {}) do
		if not selections[key] and M.Movable(key) then
			local spec = M.Spec(key)
			local frame = spec and spec.frame and spec.frame()
			if frame and frame.SetParent and CreateFrame then
				local sel = CreateFrame("Frame", nil, frame, "EditModeSystemSelectionTemplate")
				sel.arMoverKey = key
				if sel.SetAllPoints then sel:SetAllPoints() end
				-- Required as of 11.2: the selection's system must be nameable.
				sel.system = { GetSystemName = function() return spec.label or key end }
				if sel.EnableMouse then sel:EnableMouse(true) end
				if sel.RegisterForDrag then sel:RegisterForDrag("LeftButton") end
				sel:SetScript("OnMouseDown", function(self) selectOverlay(self.arMoverKey) end)
				sel:SetScript("OnDragStart", function(self) startDrag(self.arMoverKey) end)
				sel:SetScript("OnDragStop", function() stopDrag() end)
				if sel.RegisterEvent then sel:RegisterEvent("PLAYER_REGEN_DISABLED") end
				sel:SetScript("OnEvent", function() if drag then stopDrag() end end)
				if sel.ShowHighlighted then pcall(sel.ShowHighlighted, sel) end
				sel:Show()
				selections[key] = sel
			end
		end
	end
end

local function clearOverlays()
	if drag then
		local d = drag
		drag = nil
		if d.frame.StopMovingOrSizing then d.frame:StopMovingOrSizing() end
		if d.frame.SetMovable then d.frame:SetMovable(false) end
	end
	for key, sel in pairs(selections) do
		sel:SetScript("OnMouseDown", nil)
		sel:SetScript("OnDragStart", nil)
		sel:SetScript("OnDragStop", nil)
		sel:SetScript("OnEvent", nil)
		if sel.UnregisterAllEvents then sel:UnregisterAllEvents() end
		sel:Hide()
		sel:SetParent(nil)
		selections[key] = nil
	end
	selectedKey = nil
end

local function setPreviews(on)
	for _, name in ipairs(PREVIEW_MODULES) do
		local mod = ns[name]
		if mod and mod.SetPreview then pcall(mod.SetPreview, on) end
	end
end

---------------------------------------------------------------------------
-- Enter / exit and the active layout
---------------------------------------------------------------------------

local function onEnter()
	if entered then return end
	entered = true
	-- The unlock mode owns the frames while one of its sessions is open;
	-- Edit Mode stands aside rather than double-managing them.
	if ns.Movers and ns.Movers.IsUnlocked and ns.Movers.IsUnlocked() then return end
	-- Specs register lazily; asking for the keys loads the mode (UI/Movers.lua).
	if ns.Movers and ns.Movers.Keys then pcall(ns.Movers.Keys) end
	local idx, name = detectActiveLayout()
	if idx then
		activeIndex, activeLayout = idx, safeName(name)
	end
	activeLayout = activeLayout or "Modern"
	setPreviews(true)
	buildOverlays()
	applyLayoutPositions(activeLayout)
end

local function onExit()
	if not entered then return end
	entered = false
	clearOverlays()
	setPreviews(false)
end

local function onLayoutsUpdated(layoutInfo)
	local idx = tonumber(layoutInfo and readable(layoutInfo.activeLayout))
	if not idx or idx == activeIndex then return end
	activeIndex = idx
	local name = safeName(resolveLayoutName(idx))
	if name ~= activeLayout then
		activeLayout = name
		applyLayoutPositions(name)
	end
end

EM._onEnter, EM._onExit = onEnter, onExit
EM._stopDrag = stopDrag

---------------------------------------------------------------------------
-- Hooks: EditModeManagerFrame's OnShow/OnHide (the reliable pair: the
-- EditMode.Enter/Exit callbacks miss QuickKeybind toggles), the layout event,
-- and combat's end for a deferred layout apply.
---------------------------------------------------------------------------

local function hookManager()
	local m = rawget(_G, "EditModeManagerFrame")
	if managerHooked or not m or not m.HookScript then return end
	managerHooked = true
	m:HookScript("OnShow", onEnter)
	m:HookScript("OnHide", onExit)
	-- A Blizzard system selected next to ours: ours steps back visually.
	-- (ClearSelectedSystem is never called; see the taint contract.)
	if hooksecurefunc and m.SelectSystem then
		hooksecurefunc(m, "SelectSystem", function() selectOverlay(nil) end)
	end
end

local function ensureRoot()
	if root then return root end
	root = CreateFrame("Frame", "AzerothRouteEditModeBridge")
	if root.RegisterEvent then
		root:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
		root:RegisterEvent("PLAYER_REGEN_ENABLED")
		root:RegisterEvent("PLAYER_ENTERING_WORLD")
	end
	root:SetScript("OnEvent", function(_, event, ...)
		if event == "EDIT_MODE_LAYOUTS_UPDATED" then
			onLayoutsUpdated(...)
		elseif event == "PLAYER_REGEN_ENABLED" then
			if pendingLayout then
				local layout = pendingLayout
				pendingLayout = nil
				applyLayoutPositions(layout)
			end
		elseif event == "PLAYER_ENTERING_WORLD" then
			hookManager()
		end
	end)
	return root
end

ensureRoot()
hookManager()

-- The registry callbacks as a second door (older clients fire these where the
-- frame scripts might not run); onEnter/onExit ignore the repeat.
local registry = rawget(_G, "EventRegistry")
if registry and registry.RegisterCallback then
	pcall(registry.RegisterCallback, registry, "EditMode.Enter", onEnter)
	pcall(registry.RegisterCallback, registry, "EditMode.Exit", onExit)
end
