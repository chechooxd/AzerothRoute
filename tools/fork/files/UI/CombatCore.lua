-- AzerothRoute shared Forever 16001 combat, secret-value, curve, animation, and theme primitives (GPL-3.0-only).
local _, ns = ...
local Theme = ns.Theme

local CC = {}
ns.CombatCore = CC

local floor, max = math.floor, math.max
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
	local ok, fmt = pcall(su.CreateNumericRuleFormatter, decimals or 1)
	if ok and fmt ~= nil then return fmt end
	return nil
end

function CC.BindDurationText(fs, durObj, opts)
	if not (fs and durObj ~= nil) then return nil end
	local du = rawget(_G, "C_DurationUtil")
	if not (du and type(du.CreateDurationTextBinding) == "function") then return nil end
	opts = opts or {}
	local interval = opts.interval or 0.05
	local formatter = opts.formatter or CC.CreateCountdownFormatter(opts.decimals or 1)
	local ok, handle = pcall(du.CreateDurationTextBinding, fs, durObj, interval, formatter)
	if ok and handle ~= nil then return handle end
	return nil
end

function CC.UnbindDurationText(handle)
	if type(handle) ~= "table" then return end
	if type(handle.Unbind) == "function" then
		pcall(handle.Unbind, handle)
	elseif type(handle.Cancel) == "function" then
		pcall(handle.Cancel, handle)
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

local function buildGlowOverlay(host)
	local f = CreateFrame("Frame", nil, host)
	if f.SetAllPoints then f:SetAllPoints(host) end
	if f.SetFrameLevel and host.GetFrameLevel then
		f:SetFrameLevel((host:GetFrameLevel() or 1) + 4)
	end
	local tex = f:CreateTexture(nil, "OVERLAY")
	if tex.SetTexture then tex:SetTexture(CC.Media("white")) end
	if tex.SetBlendMode then tex:SetBlendMode("ADD") end
	if tex.SetAllPoints then tex:SetAllPoints(f) end
	f._tex = tex

	if f.CreateAnimationGroup then
		local ag = f:CreateAnimationGroup()
		if ag then
			if ag.SetLooping then ag:SetLooping("REPEAT") end
			if ag.CreateAnimation then
				local a1 = ag:CreateAnimation("Alpha")
				if a1 then
					if a1.SetFromAlpha then a1:SetFromAlpha(0.15) end
					if a1.SetToAlpha then a1:SetToAlpha(0.65) end
					if a1.SetDuration then a1:SetDuration(0.55) end
					if a1.SetOrder then a1:SetOrder(1) end
				end
				local a2 = ag:CreateAnimation("Alpha")
				if a2 then
					if a2.SetFromAlpha then a2:SetFromAlpha(0.65) end
					if a2.SetToAlpha then a2:SetToAlpha(0.15) end
					if a2.SetDuration then a2:SetDuration(0.55) end
					if a2.SetOrder then a2:SetOrder(2) end
				end
			end
			f._animGroup = ag
		end
	end
	f:Hide()
	glowOverlays[host] = f
	return f
end

function CC.Glow.Show(host, opts)
	if not host then return end
	local f = glowOverlays[host] or buildGlowOverlay(host)
	opts = opts or {}
	local c = opts.color
	local r, g, b, a
	if type(c) == "table" then
		r, g, b, a = c[1] or 1, c[2] or 0.8, c[3] or 0.2, c[4] or 0.75
	else
		r, g, b = CC.Accent()
		a = 0.75
	end
	if f._tex and f._tex.SetVertexColor then
		f._tex:SetVertexColor(r, g, b, a)
	end
	f:Show()
	if f._animGroup and f._animGroup.Play then f._animGroup:Play() end
end

function CC.Glow.Hide(host)
	local f = host and glowOverlays[host]
	if not f then return end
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
		end
	end
	if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
	if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0.9) end
end
