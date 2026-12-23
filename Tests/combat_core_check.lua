-- Exercise AzerothRoute's UI/CombatCore.lua primitives for WoW Forever (16001).
-- Run with luajit Tests/combat_core_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local secretVal = {}
local secretTrue = {}
local secretFalse = {}
_G.issecretvalue = function(v)
	return v == secretVal or v == secretTrue or v == secretFalse
end
_G.canaccessvalue = function(v)
	return not _G.issecretvalue(v)
end

local secretsState = { auras = false, cooldowns = false, unitStats = false }
_G.C_Secrets = {
	ShouldAurasBeSecret = function() return secretsState.auras end,
	ShouldCooldownsBeSecret = function() return secretsState.cooldowns end,
	ShouldUnitStatsBeSecret = function() return secretsState.unitStats end,
}

_G.Enum = {
	LuaCurveType = { Step = 0, Linear = 1 },
	StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
	StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
}

_G.CreateColor = function(r, g, b, a)
	return {
		r = r, g = g, b = b, a = a or 1,
		GetRGB = function(self) return self.r, self.g, self.b end,
		GetRGBA = function(self) return self.r, self.g, self.b, self.a end,
	}
end

local createdCurves = {}
local createdColorCurves = {}
local evalCalls = {}
_G.C_CurveUtil = {
	CreateCurve = function()
		local c = { _points = {}, _type = nil }
		function c:SetType(t) self._type = t end
		function c:AddPoint(x, y) self._points[#self._points + 1] = { x, y } end
		function c:ClearPoints() self._points = {} end
		createdCurves[#createdCurves + 1] = c
		return c
	end,
	CreateColorCurve = function()
		local c = { _points = {}, _type = nil }
		function c:SetType(t) self._type = t end
		function c:AddPoint(x, col) self._points[#self._points + 1] = { x, col } end
		function c:ClearPoints() self._points = {} end
		createdColorCurves[#createdColorCurves + 1] = c
		return c
	end,
	EvaluateColorValueFromBoolean = function(b, tVal, fVal)
		evalCalls[#evalCalls + 1] = { b = b, t = tVal, f = fVal }
		if b == secretTrue or b == true then return tVal end
		return fVal
	end,
}

local textBindings = {}
local formatters = {}
_G.C_StringUtil = {
	CreateNumericRuleFormatter = function(...)
		assert(select("#", ...) == 0, "Forever 16001 CreateNumericRuleFormatter expects 0 arguments")
		local fmt = {
			SetBreakpoints = function(self, bp) self._breakpoints = bp end,
		}
		formatters[#formatters + 1] = fmt
		return fmt
	end,
}
_G.C_DurationUtil = {
	-- As in the client: no arguments; the binding is set up call by call and is userdata.
	CreateDurationTextBinding = function(...)
		assert(select("#", ...) == 0, "CreateDurationTextBinding takes no arguments")
		local state = { enabled = false }
		local binding = newproxy(true)
		getmetatable(binding).__index = {
			SetFontString = function(_, fs) state.fs = fs end,
			SetFormatter = function(_, formatter) state.formatter = formatter end,
			SetZeroDurationText = function(_, text) state.zero = text end,
			SetUpdateInterval = function(_, interval) state.interval = interval end,
			SetDuration = function(_, durObj) state.durObj = durObj end,
			SetEnabled = function(_, on) state.enabled = on end,
			Enable = function() state.enabled = true end,
		}
		textBindings[#textBindings + 1] = state
		return binding
	end,
}

local function loadPack(name, namespace)
	local function loadManifest(path)
		local file = assert(io.open(path, "rb"))
		local content = file:read("*a")
		file:close()
		local directory = path:match("^(.*/)")
		local entries = {}
		if path:sub(-4) == ".toc" then
			for list in content:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for variable in list:gmatch("[%w_]+") do mock.saved[variable] = true end
			end
			for line in content:gmatch("[^\r\n]+") do
				if not line:match("^%s*#") then
					local entry = line:match("^%s*(%S.-)%s*$")
					if entry then entries[#entries + 1] = entry end
				end
			end
		else
			for tag, entry in content:gmatch('<(%a+) file="([^"]+)"') do
				if tag == "Script" or tag == "Include" then entries[#entries + 1] = entry end
			end
		end
		for _, entry in ipairs(entries) do
			local child = directory .. entry:gsub("\\", "/")
			if child:sub(-4) == ".lua" then
				assert(loadfile(child))(name, namespace)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)

local CC = assert(ns.CombatCore, "ns.CombatCore must be defined")

-- 1. Secret / Access guards
assert(CC.IsSecret(secretVal) == true, "IsSecret true on secret")
assert(CC.IsSecret(42) == false, "IsSecret false on number")
assert(CC.CanAccess(secretVal) == false, "CanAccess false on secret")
assert(CC.CanAccess(42) == true, "CanAccess true on number")
assert(CC.Readable(secretVal) == nil, "Readable returns nil on secret")
assert(CC.Readable(nil) == nil, "Readable returns nil on nil")
assert(CC.Readable(false) == false, "Readable preserves false")
assert(CC.Readable(0) == 0, "Readable preserves 0")

secretsState.auras = true
assert(CC.ShouldAurasBeSecret() == true, "ShouldAurasBeSecret reflects C_Secrets")
assert(CC.ShouldCooldownsBeSecret() == false, "ShouldCooldownsBeSecret false")
secretsState.unitStats = true
assert(CC.ShouldUnitStatsBeSecret() == true, "ShouldUnitStatsBeSecret true")

-- 2. Curves
local stepCurve = assert(CC.CreateStepCurve({ { 0, 1 }, { 1, 0 } }), "CreateStepCurve returns curve")
assert(stepCurve._type == Enum.LuaCurveType.Step, "Step curve type set")
assert(#stepCurve._points == 2, "Step curve points added")

local linCurve = assert(CC.CreateLinearCurve({ { 0.2, 0 }, { 0.21, 1 } }), "CreateLinearCurve returns curve")
assert(linCurve._type == Enum.LuaCurveType.Linear, "Linear curve type set")

local colCurve = assert(CC.CreateColorCurve(Enum.LuaCurveType.Step, { { 0, { 1, 0, 0, 1 } }, { 0.3, { 0, 1, 0, 1 } } }))
assert(colCurve and #colCurve._points == 2, "ColorCurve created with 2 color points")

local lost1 = assert(CC.LostCurve(), "LostCurve memoized")
local lost2 = CC.LostCurve()
assert(lost1 == lost2, "LostCurve returns memoized instance")

-- Graceful nil when C_CurveUtil is absent
local savedCurveUtil = _G.C_CurveUtil
_G.C_CurveUtil = nil
assert(CC.CreateStepCurve({ { 0, 1 } }) == nil, "CreateStepCurve nil when C_CurveUtil absent")
assert(CC.CreateColorCurve(0, { { 0, { 1, 1, 1 } } }) == nil, "CreateColorCurve nil when C_CurveUtil absent")
_G.C_CurveUtil = savedCurveUtil

-- 3. Secret Booleans (EvalBool, SetAlphaFromBool, SetVertexColorFromBool)
assert(CC.EvalBool(secretTrue, 1, 0.3) == 1, "EvalBool secretTrue -> trueVal")
assert(CC.EvalBool(secretFalse, 1, 0.3) == 0.3, "EvalBool secretFalse -> falseVal")
assert(#evalCalls == 2, "EvalBool used C_CurveUtil.EvaluateColorValueFromBoolean for secret bools")
assert(CC.EvalBool(true, 1, 0.3) == 1, "EvalBool plain true")
assert(CC.EvalBool(false, 1, 0.3) == 0.3, "EvalBool plain false")

local holderFrame = CreateFrame("Frame", nil, UIParent)
local alphaFromBoolCalls = {}
holderFrame.SetAlphaFromBoolean = function(self, b, tA, fA)
	alphaFromBoolCalls[#alphaFromBoolCalls + 1] = { b = b, t = tA, f = fA }
end
assert(CC.SetAlphaFromBool(holderFrame, secretTrue, 1, 0.35) == true, "SetAlphaFromBool works on Frame")
assert(#alphaFromBoolCalls == 1, "Frame:SetAlphaFromBoolean called")

-- Texture guard (Forever 16001 bug: Texture:SetAlphaFromBoolean draws nothing)
local rawTex = holderFrame:CreateTexture()
local texAlphaFromBoolCalled = false
rawTex.SetAlphaFromBoolean = function() texAlphaFromBoolCalled = true end
local okTexSecret = CC.SetAlphaFromBool(rawTex, secretTrue, 1, 0.35)
assert(texAlphaFromBoolCalled == false, "Never call SetAlphaFromBoolean on raw Texture")
assert(okTexSecret == false, "Secret boolean on raw Texture returns false without calling Texture:SetAlphaFromBoolean")
assert(CC.SetAlphaFromBool(rawTex, false, 1, 0.35) == true and rawTex:GetAlpha() == 0.35, "Readable bool on Texture falls back to SetAlpha")

local tintTex = holderFrame:CreateTexture()
local vcCalls = {}
tintTex.SetVertexColorFromBoolean = function(self, b, cTrue, cFalse)
	vcCalls[#vcCalls + 1] = { b = b, cTrue = cTrue, cFalse = cFalse }
end
CC.SetVertexColorFromBool(tintTex, secretTrue, { 0.5, 0.5, 0.5 }, { 1, 0.7, 0 })
assert(#vcCalls == 1 and vcCalls[1].cTrue.r == 0.5, "SetVertexColorFromBool uses native API with CreateColor")

local plainTex = holderFrame:CreateTexture()
CC.SetVertexColorFromBool(plainTex, false, { 0.5, 0.5, 0.5 }, { 0.2, 0.4, 0.8 })
local vr, vg, vb = plainTex:GetVertexColor()
assert(vr == 0.2 and vg == 0.4 and vb == 0.8, "SetVertexColorFromBool plain fallback sets vertex color")

-- 4. Smooth Bars & Duration Bindings
local sb = CreateFrame("StatusBar", nil, UIParent)
local minMaxArg, valArgs, timerArgs = nil, nil, nil
sb.SetMinMaxValues = function(_, lo, hi) minMaxArg = { lo, hi } end
sb.SetValue = function(_, v, interp) valArgs = { v, interp } end
sb.SetTimerDuration = function(_, d, interp, dir) timerArgs = { d, interp, dir } end

CC.SetBarMinMax(sb, 0, 100)
assert(minMaxArg[1] == 0 and minMaxArg[2] == 100, "SetBarMinMax forwards bounds")
CC.SetBarValue(sb, 55, true)
assert(valArgs[1] == 55 and valArgs[2] == Enum.StatusBarInterpolation.ExponentialEaseOut, "SetBarValue smooth uses ExponentialEaseOut")
CC.SetBarValue(sb, 60, false)
assert(valArgs[1] == 60 and valArgs[2] == Enum.StatusBarInterpolation.Immediate, "SetBarValue non-smooth uses Immediate")

local fakeDur = { GetRemainingDuration = function() return 1.5 end }
CC.SetTimerDuration(sb, fakeDur, true, false)
assert(timerArgs[1] == fakeDur and timerArgs[3] == Enum.StatusBarTimerDirection.RemainingTime, "SetTimerDuration forwards RemainingTime")

local fs = holderFrame:CreateFontString()
local handle = assert(CC.BindDurationText(fs, fakeDur, { interval = 0.05, decimals = 1 }), "BindDurationText returns handle")
local bound = textBindings[1]
assert(#textBindings == 1 and bound.fs == fs and bound.durObj == fakeDur and bound.enabled and bound.interval == 0.05
	and bound.formatter and bound.formatter._breakpoints[1].format == "%.1f",
	"BindDurationText sets the font string, duration, interval and formatter, and turns the binding on")
CC.UnbindDurationText(handle)
assert(bound.enabled == false, "UnbindDurationText turns the binding off")
local again = { GetRemainingDuration = function() return 3 end }
assert(CC.BindDurationText(fs, again, { interval = 0.05, decimals = 1 }) == handle and #textBindings == 1
	and bound.durObj == again and bound.enabled, "a font string keeps its one binding for the next duration")
CC.UnbindDurationText(handle)

local savedDurUtil = _G.C_DurationUtil
_G.C_DurationUtil = nil
assert(CC.BindDurationText(fs, fakeDur) == nil, "BindDurationText nil when C_DurationUtil absent")
_G.C_DurationUtil = savedDurUtil

-- 5. Base Methods & Event Silencing
local baseFrame = CreateFrame("Frame", nil, UIParent)
local baseCalls = {}
baseFrame.HideBase = function() baseCalls.hideBase = true end
baseFrame.ShowBase = function() baseCalls.showBase = true end
baseFrame.ClearAllPointsBase = function() baseCalls.clearBase = true end
baseFrame.SetPointBase = function(_, p) baseCalls.setPointBase = p end
CC.HideBase(baseFrame)
CC.ShowBase(baseFrame)
CC.ClearAllPointsBase(baseFrame)
CC.SetPointBase(baseFrame, "CENTER")
assert(baseCalls.hideBase and baseCalls.showBase and baseCalls.clearBase and baseCalls.setPointBase == "CENTER", "Base methods preferred when present")

local blizzF = CreateFrame("Frame", nil, UIParent)
blizzF:RegisterEvent("UNIT_HEALTH")
blizzF.healthbar = CreateFrame("StatusBar", nil, blizzF)
blizzF.healthbar:RegisterEvent("UNIT_HEALTH")
blizzF.manabar = CreateFrame("StatusBar", nil, blizzF)
blizzF.manabar:RegisterEvent("UNIT_POWER_UPDATE")
CC.SilenceEvents(blizzF)
assert(not blizzF:IsEventRegistered("UNIT_HEALTH"), "SilenceEvents unregisters parent frame")
assert(not blizzF.healthbar:IsEventRegistered("UNIT_HEALTH"), "SilenceEvents unregisters healthbar")
assert(not blizzF.manabar:IsEventRegistered("UNIT_POWER_UPDATE"), "SilenceEvents unregisters manabar")

-- 6. Zero-Idle DirtyQueue
local flushed = {}
local q = CC.NewDirtyQueue(function(key, mask)
	flushed[#flushed + 1] = { key = key, mask = mask }
end)
assert(q:IsActive() == false, "DirtyQueue starts inactive")
local driver = assert(q._driver, "DirtyQueue exposes internal driver for verification")
assert(driver:GetScript("OnUpdate") == nil and driver:IsShown() == false, "DirtyQueue driver starts idle with no OnUpdate")

q:Mark("player", 1)
q:Mark("player", 2)
assert(q:IsActive() == true, "DirtyQueue activates on Mark")
assert(type(driver:GetScript("OnUpdate")) == "function" and driver:IsShown() == true, "DirtyQueue attaches OnUpdate when dirty")

driver:GetScript("OnUpdate")(driver, 0.016)
assert(#flushed == 1 and flushed[1].key == "player" and flushed[1].mask == 3, "DirtyQueue coalesces bitmasks per key")
assert(q:IsActive() == false and driver:GetScript("OnUpdate") == nil and driver:IsShown() == false, "DirtyQueue detaches OnUpdate immediately after flush")

-- 7. 0-CPU Client-Side Glow (CC.Glow)
local glowHost = CreateFrame("Frame", nil, UIParent)
local keysBefore = 0
for _ in pairs(glowHost) do keysBefore = keysBefore + 1 end
CC.Glow.Show(glowHost, { color = { 1, 0.8, 0.2, 1 }, style = "pulse" })
local keysAfter = 0
for _ in pairs(glowHost) do keysAfter = keysAfter + 1 end
assert(keysAfter == keysBefore, "CC.Glow must not write custom keys onto host frame (weak-table storage)")
assert(CC.Glow.IsShown(glowHost) == true, "CC.Glow.IsShown true after Show")

local overlay = CC.Glow._getOverlay(glowHost)
assert(overlay and overlay:GetScript("OnUpdate") == nil, "CC.Glow overlay uses zero OnUpdate scripts")
assert(overlay._animGroup ~= nil, "CC.Glow uses AnimationGroup")
CC.Glow.Show(glowHost, { color = { 0, 0.94, 1, 1 }, style = "pixel", width = 40, height = 25, lines = 11, thickness = 1 })
assert(overlay._tex:IsShown() == false, "CC.Glow pixel style must hide interior fill texture (zero wash)")
assert(overlay._edges.top:IsShown() == true, "CC.Glow pixel style must fall back to perimeter edges when Path control points are absent")
CC.Glow.Hide(glowHost)
assert(CC.Glow.IsShown(glowHost) == false, "CC.Glow.IsShown false after Hide")

-- Pixel ring with Path control points (WoW Forever native path animation mode)
do
	local origCF = _G.CreateFrame
	local pathCPCount = 0
	_G.CreateFrame = function(...)
		local f = origCF(...)
		local origCT = f.CreateTexture
		f.CreateTexture = function(self, ...)
			local t = origCT(self, ...)
			local origCAG = t.CreateAnimationGroup
			t.CreateAnimationGroup = function(s2, ...)
				local ag = origCAG(s2, ...)
				ag.SetLooping = function() end
				ag.Play = function(a) a._playing = true end
				ag.Stop = function(a) a._playing = false end
				ag.CreateAnimation = function(a)
					local p = origCF("Animation", nil, a)
					p.SetDuration = function() end
					p.CreateControlPoint = function()
						pathCPCount = pathCPCount + 1
						return { SetOffset = function() end }
					end
					return p
				end
				return ag
			end
			return t
		end
		return f
	end
	local pixelHost = CreateFrame("Frame", nil, UIParent)
	CC.Glow.Show(pixelHost, { color = { 0, 0.94, 1, 1 }, style = "pixel", width = 40, height = 25, lines = 11, thickness = 1 })
	local pOv = CC.Glow._getOverlay(pixelHost)
	assert(pOv._tex:IsShown() == false and pOv._pixelRing and pOv._pixelRing:IsShown() and #pOv._pixelRing._segs == 11,
		"CC.Glow pixel ring must build 11 Path-animated segments when CreateControlPoint is supported")
	assert(pathCPCount > 0 and pOv._edges.top:IsShown() == false, "CC.Glow pixel ring must hide static edges while ring is active")
	CC.Glow.Hide(pixelHost)
	assert(pOv._pixelRing:IsShown() == false, "CC.Glow.Hide must hide animated pixel ring")
	_G.CreateFrame = origCF
end

-- 8. Shared Theme Helpers
local texPath = CC.Media("bar")
assert(type(texPath) == "string" and texPath ~= "", "CC.Media returns texture path")
local cr, cg, cb = CC.Accent()
assert(type(cr) == "number" and type(cg) == "number" and type(cb) == "number", "CC.Accent returns RGB")
CC.ApplyFont(fs, "label", 1.0, "OUTLINE")

print("combat_core_check: secret guards, curves, duration bindings, base methods, DirtyQueue, 0-CPU Glow, and Theme helpers passed")
