-- AzerothRoute shared Forever 16001 combat, secret-value, curve, animation, and theme primitives (GPL-3.0-only).
local _, ns = ...
local Theme = ns.Theme

local CC = {}
ns.CombatCore = CC

local floor, ceil, max, min, abs, sqrt = math.floor, math.ceil, math.max, math.min, math.abs, math.sqrt
local pairs, ipairs, type, pcall = pairs, ipairs, type, pcall

local function bitOr(a, b)
	local lib = rawget(_G, "bit")
	if lib and lib.bor then return lib.bor(a, b) end
	local res, p = 0, 1
	while a > 0 or b > 0 do
		local ra, rb = a % 2, b % 2
		if ra == 1 or rb == 1 then res = res + p end
		a, b, p = (a - ra) / 2, (b - rb) / 2, p * 2
	end
	return res
end

---------------------------------------------------------------------------
-- 1. Secret & Access Guards
---------------------------------------------------------------------------

function CC.IsSecret(v)
	local fn = rawget(_G, "issecretvalue")
	if fn then return fn(v) == true end
	return false
end

function CC.CanAccess(v)
	local fn = rawget(_G, "canaccessvalue")
	if fn then return fn(v) == true end
	return not CC.IsSecret(v)
end

function CC.Readable(v)
	if v == nil or CC.IsSecret(v) then return nil end
	return v
end

local function checkSecret(method)
	local cs = rawget(_G, "C_Secrets")
	local fn = cs and cs[method]
	if type(fn) ~= "function" then return false end
	local ok, res = pcall(fn)
	return ok and res == true
end

function CC.ShouldAurasBeSecret()
	return checkSecret("ShouldAurasBeSecret")
end

function CC.ShouldCooldownsBeSecret()
	return checkSecret("ShouldCooldownsBeSecret")
end

function CC.ShouldUnitStatsBeSecret()
	return checkSecret("ShouldUnitStatsBeSecret")
end

---------------------------------------------------------------------------
-- 2. Curves (C_CurveUtil)
---------------------------------------------------------------------------

local function curveTypeEnum(name, fallback)
	local en = rawget(_G, "Enum")
	local ct = en and en.LuaCurveType
	local val = ct and ct[name]
	if type(val) == "number" then return val end
	return fallback
end

local function buildCurve(curveType, points)
	local cu = rawget(_G, "C_CurveUtil")
	if not (cu and type(cu.CreateCurve) == "function") then return nil end
	local ok, curve = pcall(cu.CreateCurve)
	if not ok or curve == nil then return nil end
	if curve.SetType then pcall(curve.SetType, curve, curveType) end
	if type(points) == "table" and curve.AddPoint then
		for _, pt in ipairs(points) do
			pcall(curve.AddPoint, curve, pt[1], pt[2])
		end
	end
	return curve
end

function CC.CreateStepCurve(points)
	return buildCurve(curveTypeEnum("Step", 0), points)
end

function CC.CreateLinearCurve(points)
	return buildCurve(curveTypeEnum("Linear", 1), points)
end

local function makeColor(c)
	if type(c) ~= "table" then return c end
	local fn = rawget(_G, "CreateColor")
	if type(fn) == "function" then
		local ok, obj = pcall(fn, c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1)
		if ok and obj ~= nil then return obj end
	end
	return c
end

function CC.CreateColorCurve(curveType, points)
	local cu = rawget(_G, "C_CurveUtil")
	if not (cu and type(cu.CreateColorCurve) == "function") then return nil end
	local ok, curve = pcall(cu.CreateColorCurve)
	if not ok or curve == nil then return nil end
	local ct = type(curveType) == "number" and curveType or curveTypeEnum("Step", 0)
	if curve.SetType then pcall(curve.SetType, curve, ct) end
	if type(points) == "table" and curve.AddPoint then
		for _, pt in ipairs(points) do
			pcall(curve.AddPoint, curve, pt[1], makeColor(pt[2]))
		end
	end
	return curve
end

local lostCurve
function CC.LostCurve()
	if not lostCurve then
		lostCurve = CC.CreateStepCurve({ { 0, 1 }, { 1, 0 } })
	end
	return lostCurve
end

---------------------------------------------------------------------------
-- 3. Secret Booleans
---------------------------------------------------------------------------

function CC.EvalBool(b, trueVal, falseVal)
	if not CC.IsSecret(b) then
		return b and trueVal or falseVal
	end
	local cu = rawget(_G, "C_CurveUtil")
	if cu and type(cu.EvaluateColorValueFromBoolean) == "function" then
		local ok, res = pcall(cu.EvaluateColorValueFromBoolean, b, trueVal, falseVal)
		if ok and res ~= nil then return res end
	end
	return falseVal
end

local function isRawTexture(obj)
	if type(obj) ~= "table" or type(obj.IsObjectType) ~= "function" then return false end
	local ok, res = pcall(obj.IsObjectType, obj, "Texture")
	return ok and res == true
end

function CC.SetAlphaFromBool(frame, b, trueAlpha, falseAlpha)
	if not frame then return false end
	local tA = trueAlpha ~= nil and trueAlpha or 1
	local fA = falseAlpha ~= nil and falseAlpha or 0
	if not CC.IsSecret(b) and frame.SetAlpha then
		frame:SetAlpha(b and tA or fA)
		return true
	end
	-- Forever 16001 bug: calling SetAlphaFromBoolean directly on a Texture renders nothing;
	-- callers must target a holder Frame when passing secret booleans.
	if isRawTexture(frame) then
		return false
	end
	if type(frame.SetAlphaFromBoolean) == "function" then
		local ok = pcall(frame.SetAlphaFromBoolean, frame, b, tA, fA)
		if ok then return true end
	end
	return false
end

function CC.SetVertexColorFromBool(tex, b, trueRGB, falseRGB)
	if not tex then return false end
	if not CC.IsSecret(b) and tex.SetVertexColor then
		local c = b and trueRGB or falseRGB
		if type(c) == "table" then
			tex:SetVertexColor(c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1)
			return true
		end
	end
	if type(tex.SetVertexColorFromBoolean) == "function" then
		local cT, cF = makeColor(trueRGB), makeColor(falseRGB)
		if cT ~= nil and cF ~= nil then
			local ok = pcall(tex.SetVertexColorFromBoolean, tex, b, cT, cF)
			if ok then return true end
		end
	end
	return false
end

---------------------------------------------------------------------------
-- 4. Smooth Bars & Duration Bindings
---------------------------------------------------------------------------

local function interpEnum(smooth)
	local en = rawget(_G, "Enum")
	local si = en and en.StatusBarInterpolation
	if not si then return nil end
	local v = smooth and si.ExponentialEaseOut or si.Immediate
	return type(v) == "number" and v or nil
end

function CC.SetBarMinMax(bar, lo, hi)
	if not (bar and bar.SetMinMaxValues) then return false end
	if lo == nil or hi == nil then return false end
	return pcall(bar.SetMinMaxValues, bar, lo, hi)
end

function CC.SetBarValue(bar, val, smooth)
	if not (bar and bar.SetValue) or val == nil then return false end
	local interp = interpEnum(smooth)
	if interp ~= nil then
		return pcall(bar.SetValue, bar, val, interp)
	end
	return pcall(bar.SetValue, bar, val)
end

-- Marks on a bar: a thin line at each of the given points, which are { value, share = value is a percentage of
-- the bar }. A line hangs from the end of the fill of an unseen gauge over the bar, so the client places it
-- also where the bar's length is secret. total: the bar's length in the marks' unit, nil when unknown (only
-- shares are drawn then). reverse: they count from the right, or from the top.
function CC.PlaceMarks(bar, marks, total, vertical, reverse)
	local lines = bar._arMarks
	if not lines then
		lines = {}
		bar._arMarks = lines
	end
	local known = CC.Readable(total)
	for i = 1, math.max(#marks, #lines) do
		local mark, m = marks[i], lines[i]
		local drawn = mark ~= nil and (mark.share or (total ~= nil and not (known and mark.value >= known)))
		if drawn and not m then
			local gauge = CreateFrame("StatusBar", nil, bar)
			gauge:SetAllPoints(bar)
			gauge:SetStatusBarTexture(CC.Media("white"))
			gauge:SetAlpha(0)
			local holder = CreateFrame("Frame", nil, bar)
			holder:SetAllPoints(bar)
			holder:SetFrameLevel(bar:GetFrameLevel() + 1)
			local edge = holder:CreateTexture(nil, "ARTWORK", nil, 1)
			edge:SetColorTexture(0, 0, 0, 0.7)
			local line = holder:CreateTexture(nil, "ARTWORK", nil, 2)
			line:SetColorTexture(1, 1, 1, 0.95)
			edge:SetPoint("TOPLEFT", line, "TOPLEFT", -1, 1)
			edge:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 1, -1)
			m = { gauge = gauge, line = line, edge = edge }
			lines[i] = m
		end
		if m then
			m.line:SetShown(drawn)
			m.edge:SetShown(drawn)
		end
		if drawn then
			local gauge, line = m.gauge, m.line
			gauge:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
			gauge:SetReverseFill(reverse == true)
			CC.SetBarMinMax(gauge, 0, mark.share and 100 or total)
			CC.SetBarValue(gauge, mark.value)
			local fill = gauge:GetStatusBarTexture()
			line:ClearAllPoints()
			if vertical then
				local side = reverse and "BOTTOM" or "TOP"
				line:SetHeight(2)
				line:SetPoint("LEFT", fill, side .. "LEFT")
				line:SetPoint("RIGHT", fill, side .. "RIGHT")
			else
				local side = reverse and "LEFT" or "RIGHT"
				line:SetWidth(2)
				line:SetPoint("TOP", fill, "TOP" .. side)
				line:SetPoint("BOTTOM", fill, "BOTTOM" .. side)
			end
		end
	end
end

function CC.SetTimerDuration(bar, durObj, isRemaining, smooth)
	if not (bar and bar.SetTimerDuration) or durObj == nil then return false end
	local en = rawget(_G, "Enum")
	local td = en and en.StatusBarTimerDirection
	local dir
	if isRemaining then
		dir = (td and type(td.RemainingTime) == "number") and td.RemainingTime or 1
	else
		dir = (td and type(td.ElapsedTime) == "number") and td.ElapsedTime or 0
	end
	local interp = interpEnum(smooth)
	if interp == nil then interp = 0 end
	return pcall(bar.SetTimerDuration, bar, durObj, interp, dir)
end

function CC.CreateCountdownFormatter(decimals)
	local su = rawget(_G, "C_StringUtil")
	if not (su and type(su.CreateNumericRuleFormatter) == "function") then return nil end
	local ok, fmt = pcall(su.CreateNumericRuleFormatter)
	if not ok or fmt == nil then return nil end
	if type(decimals) == "number" and decimals > 0 and fmt.SetBreakpoints then
		local en = rawget(_G, "Enum")
		local roundDown = en and en.NumericRuleFormatRounding and en.NumericRuleFormatRounding.Down or 2
		pcall(fmt.SetBreakpoints, fmt, {
			{ threshold = 0, step = 10 ^ (-floor(decimals)), rounding = roundDown, format = "%." .. floor(decimals) .. "f" },
			{ threshold = 10, step = 1, rounding = roundDown, format = "%d" },
		})
	end
	return fmt
end

-- Time left as people read it: tenths under so many seconds, whole seconds, then minutes, hours and days.
-- up: seconds round up, as on an action button; a buff's round down, as in the game's buff frame.
local timerFormatters = {}

function CC.CreateTimerFormatter(tenths, up)
	tenths = max(0, tonumber(tenths) or 0)
	local key = tenths .. (up and "up" or "down")
	if timerFormatters[key] then return timerFormatters[key] end
	local fmt = CC.CreateCountdownFormatter(0)
	if not (fmt and fmt.SetBreakpoints) then return fmt end
	local en = rawget(_G, "Enum")
	local rounding = en and en.NumericRuleFormatRounding
	local roundUp = rounding and rounding.Up or 1
	local roundDown = rounding and rounding.Down or 2
	local rules = {}
	if tenths > 0 then
		rules[1] = { threshold = 0, step = 0.1, rounding = roundDown, format = "%.1f" }
	end
	rules[#rules + 1] = { threshold = tenths, step = 1, rounding = up and roundUp or roundDown, format = "%d" }
	rules[#rules + 1] = { threshold = 90.5, format = "%dm", components = { { div = 60, step = 1, rounding = roundUp } } }
	rules[#rules + 1] = { threshold = 5400.5, format = "%dh", components = { { div = 3600, step = 1, rounding = roundUp } } }
	rules[#rules + 1] = { threshold = 129600.5, format = "%dd", components = { { div = 86400, step = 1, rounding = roundUp } } }
	if not pcall(fmt.SetBreakpoints, fmt, rules) then return nil end
	timerFormatters[key] = fmt
	return fmt
end

-- The same reading of a time the addon can read, rounding up.
function CC.FormatTimeLeft(seconds, tenths)
	if seconds < (tonumber(tenths) or 0) then return ("%.1f"):format(seconds) end
	if seconds < 90.5 then return ("%d"):format(ceil(seconds)) end
	if seconds < 5400.5 then return ("%dm"):format(ceil(seconds / 60)) end
	if seconds < 129600.5 then return ("%dh"):format(ceil(seconds / 3600)) end
	return ("%dd"):format(ceil(seconds / 86400))
end

-- One binding per font string, made once and used again: the client keeps every one it makes.
local durationBindings = setmetatable({}, { __mode = "k" })

local function durationBinding(fs)
	if durationBindings[fs] then return durationBindings[fs] end
	local du = rawget(_G, "C_DurationUtil")
	if not (du and type(du.CreateDurationTextBinding) == "function") then return nil end
	-- It takes no arguments: everything is set on the binding it gives.
	local ok, binding = pcall(du.CreateDurationTextBinding)
	if not ok or binding == nil then return nil end
	if not pcall(function() binding:SetFontString(fs) end) then return nil end
	pcall(function() binding:SetZeroDurationText("") end)
	durationBindings[fs] = binding
	return binding
end

-- The client itself writes a duration object's time left on a font string, also when it is secret.
-- opts: interval, and decimals or a formatter (CC.CreateTimerFormatter). Gives the binding, or nil where
-- the client has none.
function CC.BindDurationText(fs, durObj, opts)
	if not (fs and durObj ~= nil and rawget(_G, "C_DurationUtil")) then return nil end
	local binding = durationBinding(fs)
	if not binding then return nil end
	opts = opts or {}
	local formatter = opts.formatter or CC.CreateCountdownFormatter(opts.decimals or 1)
	if formatter then pcall(function() binding:SetFormatter(formatter) end) end
	-- Without an interval, and until enabled, it writes once and stops.
	pcall(function() binding:SetUpdateInterval(opts.interval or 0.05) end)
	if pcall(function() binding:SetDuration(durObj); binding:Enable() end) then return binding end
	return nil
end

-- Stops the writing; the font string keeps what it last said.
function CC.UnbindDurationText(binding)
	if binding == nil then return end
	if not pcall(function() binding:SetEnabled(false) end) then
		pcall(function() binding:Disable() end)
	end
end

---------------------------------------------------------------------------
-- 5. Base Methods & Event Silencing
---------------------------------------------------------------------------

local function hasRealMethod(frame, name)
	if not frame then return false end
	local fn = frame[name]
	return type(fn) == "function" and fn == frame[name]
end

function CC.HideBase(frame)
	if not frame then return end
	if hasRealMethod(frame, "HideBase") then frame:HideBase() elseif frame.Hide then frame:Hide() end
end

function CC.ShowBase(frame)
	if not frame then return end
	if hasRealMethod(frame, "ShowBase") then frame:ShowBase() elseif frame.Show then frame:Show() end
end

function CC.ClearAllPointsBase(frame)
	if not frame then return end
	if hasRealMethod(frame, "ClearAllPointsBase") then frame:ClearAllPointsBase() elseif frame.ClearAllPoints then frame:ClearAllPoints() end
end

function CC.SetPointBase(frame, ...)
	if not frame then return end
	if hasRealMethod(frame, "SetPointBase") then frame:SetPointBase(...) elseif frame.SetPoint then frame:SetPoint(...) end
end

local SILENCE_CHILDREN = { "healthbar", "manabar", "spellbar", "HealthBar", "PowerBar", "CastBar" }
function CC.SilenceEvents(frame)
	if not frame then return end
	if frame.UnregisterAllEvents then pcall(frame.UnregisterAllEvents, frame) end
	for _, key in ipairs(SILENCE_CHILDREN) do
		local child = frame[key]
		if type(child) == "table" and child.UnregisterAllEvents then
			pcall(child.UnregisterAllEvents, child)
		end
	end
end

-- Hardened Blizzard-frame hiding: hide through the base method and re-hide on
-- any Show while the intent stands (Edit Mode previews, unit events or other
-- addons re-showing a frame this addon replaced). The Show hook only calls
-- HideBase, so it stays untainted and combat-safe.
local hiddenIntent = {} -- frame -> true while it must stay hidden
local hookedShowIntent = {} -- frame -> true once its Show hook is installed

function CC.HideHardened(frame, hide)
	if not frame then return end
	if hide then
		hiddenIntent[frame] = true
		CC.HideBase(frame)
		if hooksecurefunc and frame.Show and not hookedShowIntent[frame] then
			hookedShowIntent[frame] = true
			hooksecurefunc(frame, "Show", function(self)
				if hiddenIntent[self] then CC.HideBase(self) end
			end)
		end
	elseif hiddenIntent[frame] then
		hiddenIntent[frame] = nil
	end
end

function CC.IsHiddenHardened(frame)
	return hiddenIntent[frame] and true or false
end

---------------------------------------------------------------------------
-- 6. Zero-Idle DirtyQueue
---------------------------------------------------------------------------

function CC.NewDirtyQueue(flushFn)
	local q = { _pending = {}, _active = false }
	local driver = CreateFrame("Frame")
	driver:Hide()
	q._driver = driver

	local function onUpdate()
		local batch = q._pending
		q._pending = {}
		q._active = false
		driver:SetScript("OnUpdate", nil)
		driver:Hide()
		for k, mask in pairs(batch) do
			if flushFn then flushFn(k, mask) end
		end
	end
	local safeOnUpdate = (ns.Safe and ns.Safe(onUpdate)) or onUpdate

	function q:Mark(key, mask)
		if key == nil then return end
		local m = mask or 1
		self._pending[key] = bitOr(self._pending[key] or 0, m)
		if not self._active then
			self._active = true
			driver:SetScript("OnUpdate", safeOnUpdate)
			driver:Show()
		end
	end

	function q:FlushNow()
		if not self._active then return end
		onUpdate()
	end

	function q:IsActive()
		return self._active
	end

	return q
end

---------------------------------------------------------------------------
-- 7. 0-CPU Client-Side Glow (Weak-Keyed, AnimationGroup Only)
---------------------------------------------------------------------------

CC.Glow = {}
local glowOverlays = setmetatable({}, { __mode = "k" })

local function ensureGlowAnim(ag, aMin, aMax, dur)
	if not (ag and ag.CreateAnimation) then return end
	if ag._arConfigured then return end
	ag._arConfigured = true
	if ag.SetLooping then ag:SetLooping("REPEAT") end
	local a1 = ag:CreateAnimation("Alpha")
	if a1 then
		if a1.SetFromAlpha then a1:SetFromAlpha(aMin) end
		if a1.SetToAlpha then a1:SetToAlpha(aMax) end
		if a1.SetDuration then a1:SetDuration(dur) end
		if a1.SetOrder then a1:SetOrder(1) end
	end
	local a2 = ag:CreateAnimation("Alpha")
	if a2 then
		if a2.SetFromAlpha then a2:SetFromAlpha(aMax) end
		if a2.SetToAlpha then a2:SetToAlpha(aMin) end
		if a2.SetDuration then a2:SetDuration(dur) end
		if a2.SetOrder then a2:SetOrder(2) end
	end
end

local function buildGlowOverlay(host)
	local f = CreateFrame("Frame", nil, host)
	if f.SetAllPoints then f:SetAllPoints(host) end
	if f.SetFrameLevel and host.GetFrameLevel then
		f:SetFrameLevel((host:GetFrameLevel() or 1) + 4)
	end
	local white = CC.Media("white")
	local tex = f:CreateTexture(nil, "OVERLAY")
	if tex.SetTexture then tex:SetTexture(white) end
	if tex.SetBlendMode then tex:SetBlendMode("ADD") end
	if tex.SetAllPoints then tex:SetAllPoints(f) end
	f._tex = tex

	-- Crisp 4-edge pixel/border strips
	local edges = {}
	for _, side in ipairs({ "top", "bottom", "left", "right" }) do
		local e = f:CreateTexture(nil, "OVERLAY", nil, 2)
		if e.SetTexture then e:SetTexture(white) end
		if e.SetBlendMode then e:SetBlendMode("ADD") end
		if e.SetPoint then
			if side == "top" then
				e:SetPoint("TOPLEFT", 0, 0); e:SetPoint("TOPRIGHT", 0, 0); if e.SetHeight then e:SetHeight(2) end
			elseif side == "bottom" then
				e:SetPoint("BOTTOMLEFT", 0, 0); e:SetPoint("BOTTOMRIGHT", 0, 0); if e.SetHeight then e:SetHeight(2) end
			elseif side == "left" then
				e:SetPoint("TOPLEFT", 0, -2); e:SetPoint("BOTTOMLEFT", 0, 2); if e.SetWidth then e:SetWidth(2) end
			else
				e:SetPoint("TOPRIGHT", 0, -2); e:SetPoint("BOTTOMRIGHT", 0, 2); if e.SetWidth then e:SetWidth(2) end
			end
		end
		edges[side] = e
	end
	f._edges = edges

	-- 4 corner shine orbs for autocast style
	local orbs = {}
	local orbPts = { "TOPLEFT", "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMLEFT" }
	for idx, pt in ipairs(orbPts) do
		local o = f:CreateTexture(nil, "OVERLAY", nil, 3)
		if o.SetTexture then o:SetTexture(white) end
		if o.SetBlendMode then o:SetBlendMode("ADD") end
		if o.SetSize then o:SetSize(4, 4) end
		if o.SetPoint then o:SetPoint(pt, f, pt, 0, 0) end
		if o.Hide then o:Hide() end
		orbs[idx] = o
	end
	f._orbs = orbs

	-- Outer proc bloom texture
	local bloom = f:CreateTexture(nil, "OVERLAY", nil, 1)
	if bloom.SetTexture then bloom:SetTexture(white) end
	if bloom.SetBlendMode then bloom:SetBlendMode("ADD") end
	if bloom.SetPoint then
		bloom:SetPoint("TOPLEFT", -4, 4)
		bloom:SetPoint("BOTTOMRIGHT", 4, -4)
	end
	if bloom.Hide then bloom:Hide() end
	f._bloom = bloom

	if f.CreateAnimationGroup then
		local ag = f:CreateAnimationGroup()
		ensureGlowAnim(ag, 0.15, 0.65, 0.55)
		f._animGroup = ag
	end
	f:Hide()
	glowOverlays[host] = f
	return f
end

local PIXEL_EMPTY_MASK = "Interface\\AdventureMap\\BrokenIsles\\AM_29"
local SQRT2 = sqrt(2)

local function clampGlow(v, lo, hi)
	v = tonumber(v) or lo
	return max(lo, min(hi, v))
end

local function setupPixelPath(ag, w, h, th, dur)
	if not (ag and ag.CreateAnimation) then return false end
	local path = ag:CreateAnimation("Path")
	if not (path and path.CreateControlPoint) then return false end
	if path.SetDuration then path:SetDuration(dur) end
	if path.SetCurveType then pcall(path.SetCurveType, path, "NONE") end
	if path.SetSmoothing then pcall(path.SetSmoothing, path, "NONE") end
	local corners = { { 0, max(1, h - th) }, { max(1, w - th), max(1, h - th) }, { max(1, w - th), 0 }, { 0, 0 } }
	local px, py = 0, 0
	local total = 2 * (max(1, w - th) + max(1, h - th))
	local unit = max(4, total / 32)
	local order, created = 0, 0
	for _, c in ipairs(corners) do
		local dist = abs(c[1] - px) + abs(c[2] - py)
		local steps = max(1, floor(dist / unit + 0.5))
		for s = 1, steps do
			order = order + 1
			local cp = path:CreateControlPoint(nil, nil, order)
			if cp and cp.SetOffset then
				cp:SetOffset(px + (c[1] - px) * s / steps, py + (c[2] - py) * s / steps)
				created = created + 1
			end
		end
		px, py = c[1], c[2]
	end
	return created > 0
end

local function stopPixelRing(f)
	local ring = f and f._pixelRing
	if not ring then return end
	for _, seg in ipairs(ring._segs or {}) do
		if seg._loop and seg._loop.Stop then seg._loop:Stop() end
		if seg.Hide then seg:Hide() end
	end
	if ring._bg and ring._bg.Hide then ring._bg:Hide() end
	if ring.Hide then ring:Hide() end
end

local function showAnimatedPixelRing(f, host, r, g, b, a, opts)
	if not (f.CreateMaskTexture and f.SetClipsChildren and f.CreateAnimationGroup) then return false end
	local w, h = opts and tonumber(opts.width), opts and tonumber(opts.height)
	if (not w or not h) and host and host.GetSize then
		local okS, hw, hh = pcall(host.GetSize, host)
		if okS then w = w or hw; h = h or hh end
	end
	if type(w) ~= "number" or type(h) ~= "number" or w < 4 or h < 4 then return false end

	local ring = f._pixelRing
	if not ring then
		ring = CreateFrame("Frame", nil, f)
		if ring.SetPoint then
			ring:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
			ring:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
		end
		pcall(ring.SetClipsChildren, ring, true)
		local okM, mask = pcall(ring.CreateMaskTexture, ring)
		if not (okM and mask) then return false end
		if mask.SetTexture then
			pcall(mask.SetTexture, mask, PIXEL_EMPTY_MASK, "CLAMPTOWHITE", "CLAMPTOWHITE")
		end
		ring._mask = mask
		ring._segs = {}
		f._pixelRing = ring
	end
	if ring.SetFrameLevel and f.GetFrameLevel then
		ring:SetFrameLevel((f:GetFrameLevel() or 1) + 1)
	end

	local n = floor(clampGlow((opts and opts.lines) or 8, 4, 24))
	local th = clampGlow((opts and opts.thickness) or 1.5, 1, 6)
	local wantBorder = opts and opts.glowBorder == true
	local period = 4
	local W, H = w + 2, h + 2
	local sig = W .. ":" .. H .. ":" .. n .. ":" .. th
	local relayout = ring._sig ~= sig

	if relayout then
		if ring._mask and ring._mask.ClearAllPoints and ring._mask.SetPoint then
			ring._mask:ClearAllPoints()
			ring._mask:SetPoint("TOPLEFT", ring, "TOPLEFT", th, -th)
			ring._mask:SetPoint("BOTTOMRIGHT", ring, "BOTTOMRIGHT", -th, th)
		end
		local segLen = max(4, min(min(w, h), floor(((w + h) * 1.4) / n + 0.5)))
		local side = max(3, segLen / SQRT2)
		local white = CC.Media("white")
		for i = 1, max(n, #ring._segs) do
			local seg = ring._segs[i]
			if i <= n then
				if not seg then
					seg = ring:CreateTexture(nil, "OVERLAY", nil, 3)
					if seg.SetTexture then seg:SetTexture(white) end
					if seg.SetRotation then pcall(seg.SetRotation, seg, math.pi / 4) end
					if seg.AddMaskTexture and ring._mask then pcall(seg.AddMaskTexture, seg, ring._mask) end
					if seg.CreateAnimationGroup then
						local ag = seg:CreateAnimationGroup()
						if ag and ag.SetLooping then ag:SetLooping("REPEAT") end
						seg._loop = ag
					end
					ring._segs[i] = seg
				end
				if seg.ClearAllPoints and seg.SetPoint then
					seg:ClearAllPoints()
					seg:SetPoint("CENTER", ring, "BOTTOMLEFT", th / 2, th / 2)
				end
				if seg.SetSize then seg:SetSize(side, side) end
				if seg._loop then
					if seg._loop.Stop then seg._loop:Stop() end
					if seg._loop.RemoveAnimations then pcall(seg._loop.RemoveAnimations, seg._loop) end
					if not setupPixelPath(seg._loop, W, H, th, period) then
						stopPixelRing(f)
						ring._sig = nil
						return false
					end
				else
					stopPixelRing(f)
					ring._sig = nil
					return false
				end
			elseif seg then
				if seg._loop and seg._loop.Stop then seg._loop:Stop() end
				if seg.Hide then seg:Hide() end
			end
		end
		ring._sig = sig
	end

	if wantBorder then
		if not ring._bg and ring.CreateMaskTexture then
			local okBM, bgMask = pcall(ring.CreateMaskTexture, ring)
			if okBM and bgMask then
				if bgMask.SetTexture then
					pcall(bgMask.SetTexture, bgMask, PIXEL_EMPTY_MASK, "CLAMPTOWHITE", "CLAMPTOWHITE")
				end
				local bg = ring:CreateTexture(nil, "OVERLAY", nil, 2)
				if bg.SetColorTexture then bg:SetColorTexture(0.1, 0.1, 0.1, 0.8) end
				if bg.SetAllPoints then bg:SetAllPoints(ring) end
				if bg.AddMaskTexture then pcall(bg.AddMaskTexture, bg, bgMask) end
				ring._bgMask = bgMask
				ring._bg = bg
			end
		end
		if ring._bgMask and ring._bgMask.ClearAllPoints and ring._bgMask.SetPoint then
			ring._bgMask:ClearAllPoints()
			ring._bgMask:SetPoint("TOPLEFT", ring, "TOPLEFT", th + 1, -th - 1)
			ring._bgMask:SetPoint("BOTTOMRIGHT", ring, "BOTTOMRIGHT", -th - 1, th + 1)
		end
		if ring._bg and ring._bg.Show then ring._bg:Show() end
	elseif ring._bg and ring._bg.Hide then
		ring._bg:Hide()
	end

	ring:Show()
	for i = 1, n do
		local seg = ring._segs[i]
		if seg then
			if seg.SetVertexColor then seg:SetVertexColor(r, g, b, a) end
			if seg.Show then seg:Show() end
			if seg._loop and seg._loop.Play then
				seg._loop:Stop()
				pcall(seg._loop.Play, seg._loop, false, period * (i - 1) / n)
			end
		end
	end
	return true
end

function CC.Glow.Show(host, opts)
	if not host then return end
	local f = glowOverlays[host] or buildGlowOverlay(host)
	if f.SetFrameLevel and host.GetFrameLevel then
		f:SetFrameLevel((host:GetFrameLevel() or 1) + 4)
	end
	opts = opts or {}
	local style = opts.style or "border"
	f._style = style
	local c = opts.color
	local r, g, b, a
	if type(c) == "table" then
		r, g, b, a = c[1] or 1, c[2] or 0.8, c[3] or 0.2, c[4] or 0.75
	else
		r, g, b = CC.Accent()
		a = 0.75
	end

	local usingPixelRing = false
	if style == "pixel" then
		-- Hide interior fill for pixel glow so hollow frames never wash underlying bars
		if f._tex and f._tex.Hide then f._tex:Hide() end
		usingPixelRing = showAnimatedPixelRing(f, host, r, g, b, a, opts)
	else
		stopPixelRing(f)
		if f._tex and f._tex.SetVertexColor then
			local fillA = style == "border" and a or (style == "proc" and a * 0.45 or a * 0.12)
			f._tex:SetVertexColor(r, g, b, fillA)
			if f._tex.Show then f._tex:Show() end
		end
	end

	if f._edges then
		for _, e in pairs(f._edges) do
			if e.SetVertexColor then e:SetVertexColor(r, g, b, a) end
			if e.SetShown then e:SetShown(style == "border" or (style == "pixel" and not usingPixelRing)) end
		end
	end
	if f._orbs then
		for _, o in ipairs(f._orbs) do
			if o.SetVertexColor then o:SetVertexColor(r, g, b, min(1, a + 0.2)) end
			if o.SetShown then o:SetShown(style == "autocast") end
		end
	end
	if f._bloom then
		if f._bloom.SetVertexColor then f._bloom:SetVertexColor(r, g, b, a * 0.55) end
		if f._bloom.SetShown then f._bloom:SetShown(style == "proc") end
	end
	f:Show()
	if usingPixelRing then
		if f._animGroup and f._animGroup.Stop then f._animGroup:Stop() end
	elseif f._animGroup and f._animGroup.Play then
		f._animGroup:Play()
	end
end

function CC.Glow.Hide(host)
	local f = host and glowOverlays[host]
	if not f then return end
	stopPixelRing(f)
	if f._animGroup and f._animGroup.Stop then f._animGroup:Stop() end
	f:Hide()
end

function CC.Glow.IsShown(host)
	local f = host and glowOverlays[host]
	return (f and f:IsShown()) and true or false
end

function CC.Glow._getOverlay(host)
	return host and glowOverlays[host] or nil
end

---------------------------------------------------------------------------
-- 8. Shared Theme Helpers
---------------------------------------------------------------------------

function CC.Media(name)
	if Theme and Theme.Media then
		local m = Theme.Media(name)
		if m then return m end
	end
	return "Interface\\Buttons\\WHITE8x8"
end

function CC.Color(token, fr, fg, fb, fa)
	if Theme and Theme.Color then
		local r, g, b, a = Theme.Color(token)
		if type(r) == "number" then return r, g, b, a or 1 end
	end
	return fr or 0.1, fg or 0.1, fb or 0.12, fa or 1
end

function CC.Accent()
	if Theme and Theme.Accent then
		local r, g, b = Theme.Accent()
		if type(r) == "number" then return r, g, b end
	end
	return 0.95, 0.76, 0.30
end

function CC.Border(frame, r, g, b, a, size, layer)
	if Theme and Theme.Border then
		Theme.Border(frame, r, g, b, a or 1, layer, size or 1)
	end
end

function CC.ApplyFont(fs, role, scale, outline)
	if not fs then return end
	if Theme and Theme.Font then Theme.Font(fs, role or "label") end
	if fs.GetFont and fs.SetFont then
		local path, sz = fs:GetFont()
		if path and sz then
			fs:SetFont(path, max(8, floor(sz * (scale or 1) + 0.5)), outline or "OUTLINE")
		else
			local fallback = rawget(_G, "STANDARD_TEXT_FONT") or "Fonts\\FRIZQT__.TTF"
			fs:SetFont(fallback, max(8, floor(12 * (scale or 1) + 0.5)), outline or "OUTLINE")
		end
	end
	if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
	if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0.9) end
end

---------------------------------------------------------------------------
-- 9. Native CustomAuraContainerTemplate & Dispel Highlight (Forever 16001)
---------------------------------------------------------------------------

local AURA_CONTAINER_TEMPLATE = "CustomAuraContainerTemplate"
local auraSupport, probeParent

function CC.HasAuraContainerSupport(forceReprobe)
	if not forceReprobe and auraSupport ~= nil then return auraSupport end
	auraSupport = false
	local ca = rawget(_G, "C_AddOns")
	if ca and type(ca.DoesAddOnExist) == "function" then
		local okE, exists = pcall(ca.DoesAddOnExist, "Blizzard_AuraContainer")
		if okE and exists == true and type(ca.IsAddOnLoaded) == "function" and type(ca.LoadAddOn) == "function" then
			local okL, loaded = pcall(ca.IsAddOnLoaded, "Blizzard_AuraContainer")
			if okL and loaded ~= true then
				pcall(ca.LoadAddOn, "Blizzard_AuraContainer")
			end
		end
	end
	local cf = rawget(_G, "CreateFrame")
	if type(cf) == "function" then
		if not probeParent then
			probeParent = cf("Frame", nil, rawget(_G, "UIParent"))
			if probeParent and probeParent.Hide then probeParent:Hide() end
		end
		local ok, probe = pcall(cf, "AuraContainer", nil, probeParent, AURA_CONTAINER_TEMPLATE)
		if ok and probe ~= nil and hasRealMethod(probe, "AddAuraGroup") and hasRealMethod(probe, "SetFlowLayoutAxis") then
			auraSupport = true
		end
	end
	return auraSupport
end

function CC.CreateAuraContainer(parent, unit, frameLevel)
	if not (parent and CC.HasAuraContainerSupport()) then return nil end
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, parent, AURA_CONTAINER_TEMPLATE)
	if not ok or not container then return nil end
	if container.SetUnit and unit then pcall(container.SetUnit, container, unit) end
	if container.SetFrameLevel and frameLevel then pcall(container.SetFrameLevel, container, frameLevel) end
	if container.Hide then container:Hide() end
	return container
end

function CC.ConfigureAuraGroup(container, store, lane, filter, opts)
	if not (container and store and lane) then return nil end
	opts = opts or {}
	store.lanes = store.lanes or {}
	store.all = store.all or {}
	local group = store.lanes[lane]
	local defaults = rawget(_G, "CustomAuraContainerGroupDefaultOptions") or {}
	local maxCount = opts.maxFrameCount or defaults.maxFrameCount or 16
	local sortMethod = opts.sortMethod or defaults.sortMethod
	local sortDir = opts.sortDirection or defaults.sortDirection

	if group then
		local key = group.key
		if group.look ~= opts.look and opts.initializeFrame then
			group.init = opts.initializeFrame
			group.look = opts.look
			for btn in pairs(group.buttons) do
				pcall(group.init, btn)
			end
		end
		pcall(function()
			if container.SetAuraGroupFilterString then container:SetAuraGroupFilterString(key, filter) end
			if container.SetAuraGroupMaxFrameCount then container:SetAuraGroupMaxFrameCount(key, maxCount) end
			if container.SetAuraGroupCandidateFilters and opts.candidateFilters ~= nil then
				container:SetAuraGroupCandidateFilters(key, opts.candidateFilters)
			end
			if container.SetAuraGroupSortMethod and sortMethod ~= nil then
				container:SetAuraGroupSortMethod(key, sortMethod, sortDir)
			end
			if container.SetAuraGroupLayout and opts.layout ~= nil then
				container:SetAuraGroupLayout(key, opts.layout)
			end
			if container.SetAuraGroupEnabled then container:SetAuraGroupEnabled(key, true) end
		end)
		return key
	end

	store.count = (store.count or 0) + 1
	local key = lane .. "#" .. store.count
	group = { key = key, look = opts.look, init = opts.initializeFrame, buttons = setmetatable({}, { __mode = "k" }) }
	local wrapped = {}
	for k, v in pairs(opts) do wrapped[k] = v end
	wrapped.maxFrameCount = maxCount
	wrapped.initializeFrame = function(button)
		group.buttons[button] = true
		if group.init then group.init(button) end
	end
	local ok, err = pcall(container.AddAuraGroup, container, key, filter, wrapped)
	if not ok then return nil, err end
	store.all[#store.all + 1] = key
	store.lanes[lane] = group
	return key
end

function CC.DisableUnusedAuraGroups(container, store, usedKeys)
	if not (container and store and store.all) then return end
	for _, key in ipairs(store.all) do
		if not (usedKeys and usedKeys[key]) then
			if container.SetAuraGroupEnabled then pcall(container.SetAuraGroupEnabled, container, key, false) end
			if container.SetAuraGroupMaxFrameCount then pcall(container.SetAuraGroupMaxFrameCount, container, key, 0) end
		end
	end
end

function CC.InitNativeAuraButton(button, size, isDebuff, showTimer)
	if not button then return end
	local sz = size or 21
	if button.SetSize then button:SetSize(sz, sz) end
	if not button._arIcon then
		local bg = button:CreateTexture(nil, "BACKGROUND")
		if bg.SetAllPoints then bg:SetAllPoints() end
		if bg.SetColorTexture then bg:SetColorTexture(0.05, 0.05, 0.06, 0.95) end
		button._arBg = bg

		local icon = button:CreateTexture(nil, "ARTWORK")
		if icon.SetPoint then
			icon:SetPoint("TOPLEFT", 1, -1)
			icon:SetPoint("BOTTOMRIGHT", -1, 1)
		end
		if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		button._arIcon = icon

		local cd = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
		if cd.SetAllPoints then cd:SetAllPoints(icon) end
		if cd.SetReverse then cd:SetReverse(true) end
		if cd.SetDrawEdge then cd:SetDrawEdge(false) end
		if cd.SetDrawBling then cd:SetDrawBling(false) end
		if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
		cd.noCooldownCount = true
		button._arCooldown = cd

		local overlay = CreateFrame("Frame", nil, button)
		if overlay.SetAllPoints then overlay:SetAllPoints() end
		if overlay.SetFrameLevel and cd.GetFrameLevel then
			overlay:SetFrameLevel((cd:GetFrameLevel() or 1) + 4)
		end
		button._arOverlay = overlay

		local dispel = overlay:CreateTexture(nil, "OVERLAY", nil, 1)
		if dispel.SetPoint then
			dispel:SetPoint("TOPLEFT", -1, 1)
			dispel:SetPoint("BOTTOMRIGHT", 1, -1)
		end
		button._arDispel = dispel

		local count = overlay:CreateFontString(nil, "OVERLAY")
		if count.SetPoint then count:SetPoint("BOTTOMRIGHT", -1, 1) end
		if count.SetJustifyH then count:SetJustifyH("RIGHT") end
		button._arCount = count

		local dur = overlay:CreateFontString(nil, "OVERLAY")
		if dur.SetPoint then dur:SetPoint("CENTER", 0, 0) end
		if dur.SetJustifyH then dur:SetJustifyH("CENTER") end
		button._arDuration = dur
	end

	CC.ApplyFont(button._arCount, "number", max(0.75, sz / 28), "OUTLINE")
	CC.ApplyFont(button._arDuration, "number", max(0.7, (sz - 2) / 28), "OUTLINE")
	if button._arDuration and button._arDuration.SetAlpha then
		button._arDuration:SetAlpha(showTimer and 1 or 0)
	end

	if button.SetIcon then pcall(button.SetIcon, button, button._arIcon) end
	if button.SetDurationCooldown then pcall(button.SetDurationCooldown, button, button._arCooldown) end
	if button.SetApplicationCount then pcall(button.SetApplicationCount, button, button._arCount, {}) end
	if button.SetDurationText then
		local fmt = CC.CreateCountdownFormatter(0)
		pcall(button.SetDurationText, button, button._arDuration, fmt)
	end
	if button.ClearDispelTypeTextures then pcall(button.ClearDispelTypeTextures, button) end
	local en = rawget(_G, "Enum")
	local dStyle = en and en.CustomAuraButtonDispelTypeTextureStyle
	local borderStyle = dStyle and type(dStyle.Border) == "number" and dStyle.Border or nil
	if isDebuff and borderStyle ~= nil and button.AddDispelTypeTexture then
		if button._arDispel.Show then button._arDispel:Show() end
		pcall(button.AddDispelTypeTexture, button, button._arDispel, {
			style = borderStyle,
			showWhenHarmful = true,
			showWhenHelpful = false,
		})
	elseif button._arDispel and button._arDispel.Hide then
		button._arDispel:Hide()
	end
end

function CC.CreateDispelHighlight(parent, unit, frameLevel)
	local container = CC.CreateAuraContainer(parent, unit, frameLevel)
	if not container then return nil end
	if container.SetAllPoints then container:SetAllPoints(parent) end
	if container.SetFlowLayoutAxis then pcall(container.SetFlowLayoutAxis, container, 1) end

	local en = rawget(_G, "Enum")
	local dStyle = en and en.CustomAuraButtonDispelTypeTextureStyle
	local preserveStyle = dStyle and type(dStyle.PreserveAsset) == "number" and dStyle.PreserveAsset
		or (dStyle and type(dStyle.Border) == "number" and dStyle.Border) or nil

	if hasRealMethod(container, "AddAuraSlot") or type(container.AddAuraSlot) == "function" then
		pcall(container.AddAuraSlot, container, "dispel", "HARMFUL|RAID_PLAYER_DISPELLABLE", {
			initializeFrame = function(btn)
				if btn.SetAllPoints then btn:SetAllPoints(container) end
				if not btn._arDispelEdge then
					local tex = btn:CreateTexture(nil, "OVERLAY", nil, 5)
					if tex.SetTexture then tex:SetTexture(CC.Media("white")) end
					if tex.SetBlendMode then tex:SetBlendMode("ADD") end
					if tex.SetAllPoints then tex:SetAllPoints(btn) end
					if btn.CreateAnimationGroup then
						local ag = btn:CreateAnimationGroup()
						if ag and ag.SetLooping then ag:SetLooping("REPEAT") end
						if ag and ag.CreateAnimation then
							local a1 = ag:CreateAnimation("Alpha")
							if a1 then
								if a1.SetFromAlpha then a1:SetFromAlpha(0.15) end
								if a1.SetToAlpha then a1:SetToAlpha(0.55) end
								if a1.SetDuration then a1:SetDuration(0.45) end
								if a1.SetOrder then a1:SetOrder(1) end
							end
							local a2 = ag:CreateAnimation("Alpha")
							if a2 then
								if a2.SetFromAlpha then a2:SetFromAlpha(0.55) end
								if a2.SetToAlpha then a2:SetToAlpha(0.15) end
								if a2.SetDuration then a2:SetDuration(0.45) end
								if a2.SetOrder then a2:SetOrder(2) end
							end
						end
						if ag and ag.Play then ag:Play() end
					end
					btn._arDispelEdge = tex
				end
				if btn.ClearDispelTypeTextures then pcall(btn.ClearDispelTypeTextures, btn) end
				if preserveStyle ~= nil and btn.AddDispelTypeTexture then
					pcall(btn.AddDispelTypeTexture, btn, btn._arDispelEdge, {
						style = preserveStyle,
						showWhenHarmful = true,
						showWhenHelpful = false,
					})
				end
			end,
		})
	end

	local hl = { container = container, enabled = false }
	function hl:SetUnit(u)
		if self.container.SetUnit and u then pcall(self.container.SetUnit, self.container, u) end
	end
	function hl:SetEnabled(on)
		self.enabled = on and true or false
		if self.container.SetAuraSlotEnabled then
			pcall(self.container.SetAuraSlotEnabled, self.container, "dispel", self.enabled)
		end
		if self.container.SetShown then self.container:SetShown(self.enabled) end
	end
	return hl
end

---------------------------------------------------------------------------
-- 10. Non-Mutating Blizzard Group Frame Silencing (GroupQuiet)
---------------------------------------------------------------------------

CC.GroupQuiet = { roots = {}, rootOf = setmetatable({}, { __mode = "k" }), hooked = false }
do
	local Q = CC.GroupQuiet
	local function rootOf(frame)
		local r = Q.rootOf[frame]
		if r ~= nil then return r end
		r = false
		local forbidden = frame.IsForbidden and frame:IsForbidden()
		if not forbidden and frame.GetParent then
			local parent = frame:GetParent()
			local pf, cr = rawget(_G, "PartyFrame"), rawget(_G, "CompactRaidFrameContainer")
			for _ = 1, 5 do
				if not parent or (parent.IsForbidden and parent:IsForbidden()) then break end
				if (pf and parent == pf) or (cr and parent == cr) then
					r = parent
					break
				end
				parent = parent.GetParent and parent:GetParent() or nil
			end
		end
		Q.rootOf[frame] = r
		return r
	end

	function Q.Quiet(frame)
		if type(frame) ~= "table" or not frame.UnregisterAllEvents then return end
		local r = rootOf(frame)
		if r and Q.roots[r] then pcall(frame.UnregisterAllEvents, frame) end
	end

	function Q.QuietUpdates(frame)
		if type(frame) ~= "table" then return end
		local r = rootOf(frame)
		if r and Q.roots[r] and type(frame.onUpdateFrame) == "table" and frame.onUpdateFrame.SetScript then
			pcall(frame.onUpdateFrame.SetScript, frame.onUpdateFrame, "OnUpdate", nil)
		end
	end

	function Q.QuietAll()
		local party = rawget(_G, "CompactPartyFrame")
		if type(party) == "table" and Q.roots[rawget(_G, "PartyFrame")] then
			if party.UnregisterAllEvents then pcall(party.UnregisterAllEvents, party) end
			for _, list in ipairs({ party.memberUnitFrames or {}, party.petUnitFrames or {} }) do
				for _, frame in ipairs(list) do Q.Quiet(frame) end
			end
		end
		if Q.roots[rawget(_G, "CompactRaidFrameContainer")] then
			for group = 1, 8 do
				Q.Quiet(rawget(_G, "CompactRaidGroup" .. group))
				for i = 1, 5 do Q.Quiet(rawget(_G, "CompactRaidGroup" .. group .. "Member" .. i)) end
			end
			for i = 1, 80 do
				local frame = rawget(_G, "CompactRaidFrame" .. i)
				if not frame then break end
				Q.Quiet(frame)
				Q.QuietUpdates(frame)
			end
		end
	end

	function Q.Park(globalName)
		local root = rawget(_G, globalName)
		if not root or Q.roots[root] then return end
		Q.roots[root] = true
		if not Q.hooked then
			Q.hooked = true
			local hsf = rawget(_G, "hooksecurefunc")
			if type(hsf) == "function" then
				if type(rawget(_G, "CompactUnitFrame_UpdateUnitEvents")) == "function" then
					hsf("CompactUnitFrame_UpdateUnitEvents", Q.Quiet)
				end
				if type(rawget(_G, "CompactUnitFrame_SetUpdateAllOnUpdate")) == "function" then
					hsf("CompactUnitFrame_SetUpdateAllOnUpdate", Q.QuietUpdates)
				end
				if type(rawget(_G, "CompactRaidGroup_InitializeForGroup")) == "function" then
					hsf("CompactRaidGroup_InitializeForGroup", Q.Quiet)
				end
			end
		end
		Q.QuietAll()
	end
end

---------------------------------------------------------------------------
-- 11. Aura Studio v2 Secret-Safe Curves, Gates & Overlay Animations
---------------------------------------------------------------------------

function CC.AttachPulseAnimation(frame, minAlpha, maxAlpha, dur)
	if not (frame and frame.CreateAnimationGroup) then return nil end
	local ag = frame._arPulseAG
	if not ag then
		ag = frame:CreateAnimationGroup()
		frame._arPulseAG = ag
	end
	if ag and not ag._arConfigured then
		ensureGlowAnim(ag, minAlpha or 0.45, maxAlpha or 1.0, dur or 0.65)
	end
	return ag
end

function CC.CreatePandemicDurationOptions(baseColor, pandemicSec, pandemicColor, tenthsThreshold)
	local fmt = CC.CreateTimerFormatter(tonumber(tenthsThreshold) or 3)

	local curve
	local pan = tonumber(pandemicSec) or 0
	if pan > 0 and C_CurveUtil and C_CurveUtil.CreateColorCurve and type(CreateColor) == "function" then
		local bc = type(baseColor) == "table" and baseColor or { 1, 1, 1, 1 }
		local pc = type(pandemicColor) == "table" and pandemicColor or { 1, 0.22, 0.18, 1 }
		curve = CC.CreateColorCurve(nil, {
			{ 0, { pc[1] or 1, pc[2] or 0.22, pc[3] or 0.18, pc[4] or 1 } },
			{ pan, { pc[1] or 1, pc[2] or 0.22, pc[3] or 0.18, pc[4] or 1 } },
			{ pan + 0.01, { bc[1] or 1, bc[2] or 1, bc[3] or 1, bc[4] or 1 } },
			{ 9999, { bc[1] or 1, bc[2] or 1, bc[3] or 1, bc[4] or 1 } },
		})
	end

	local en = rawget(_G, "Enum")
	local prop = en and en.DurationTextBindingProperty and en.DurationTextBindingProperty.RemainingDuration or nil
	return {
		textFormatter = fmt,
		textColor = (curve and prop ~= nil) and { curve = curve, property = prop } or nil,
		pandemicCurve = curve,
	}
end

function CC.ApplyPowerGate(frame, unit, powerType, op, pct)
	if not frame then return true end
	if not op or op == "" or not pct then
		if frame.SetAlpha then frame:SetAlpha(1) end
		return true
	end
	local t = (tonumber(pct) or 50) / 100
	local u = unit or "player"
	local pt = tonumber(powerType) or 0
	if UnitPowerPercent then
		local curve = CC.CreateStepCurve(
			op == "<=" and { { 0, 1 }, { t, 1 }, { t + 0.001, 0 }, { 1, 0 } }
			or { { 0, 0 }, { t - 0.001, 0 }, { t, 1 }, { 1, 1 } }
		)
		if curve then
			local ok, val = pcall(UnitPowerPercent, u, pt, false, curve)
			if ok and val ~= nil and frame.SetAlpha then
				pcall(frame.SetAlpha, frame, val)
				return true
			end
		end
	end
	if type(UnitPower) == "function" and type(UnitPowerMax) == "function" then
		local cur, mx = CC.Readable(UnitPower(u, pt)), CC.Readable(UnitPowerMax(u, pt))
		if type(cur) == "number" and type(mx) == "number" and mx > 0 then
			local ratio = cur / mx
			local pass
			if op == "<=" then pass = (ratio <= t) else pass = (ratio >= t) end
			if frame.SetAlpha then frame:SetAlpha(pass and 1 or 0) end
			return pass
		end
	end
	if frame.SetAlpha then frame:SetAlpha(1) end
	return true
end

function CC.ApplyHealthGate(frame, unit, op, pct)
	if not frame then return true end
	if not op or op == "" or not pct then
		if frame.SetAlpha then frame:SetAlpha(1) end
		return true
	end
	local t = (tonumber(pct) or 50) / 100
	local u = unit or "player"
	if UnitHealthPercent then
		local curve = CC.CreateStepCurve(
			op == "<=" and { { 0, 1 }, { t, 1 }, { t + 0.001, 0 }, { 1, 0 } }
			or { { 0, 0 }, { t - 0.001, 0 }, { t, 1 }, { 1, 1 } }
		)
		if curve then
			local ok, val = pcall(UnitHealthPercent, u, false, curve)
			if ok and val ~= nil and frame.SetAlpha then
				pcall(frame.SetAlpha, frame, val)
				return true
			end
		end
	end
	if type(UnitHealth) == "function" and type(UnitHealthMax) == "function" then
		local cur, mx = CC.Readable(UnitHealth(u)), CC.Readable(UnitHealthMax(u))
		if type(cur) == "number" and type(mx) == "number" and mx > 0 then
			local ratio = cur / mx
			local pass
			if op == "<=" then pass = (ratio <= t) else pass = (ratio >= t) end
			if frame.SetAlpha then frame:SetAlpha(pass and 1 or 0) end
			return pass
		end
	end
	if frame.SetAlpha then frame:SetAlpha(1) end
	return true
end
