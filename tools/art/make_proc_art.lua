-- make_proc_art.lua: Generates 20 original procedural white+glow TGA textures (32-bit uncompressed,
-- top-left origin) for Aura Studio v2 Proc Overlays (12) and Stack Pips (8).
-- Run from repo root: luajit tools/art/make_proc_art.lua

local abs, atan2, cos, floor, max, min, rad, sin, sqrt =
	math.abs, math.atan2, math.cos, math.floor, math.max, math.min, math.rad, math.sin, math.sqrt
local pi = math.pi

local OUT = "addon/AzerothRoute/Media/Procs/"

local function clamp01(v)
	if v < 0 then return 0 end
	if v > 1 then return 1 end
	return v
end

local function smoothstep(a, b, x)
	local t = clamp01((x - a) / (b - a))
	return t * t * (3 - 2 * t)
end

-- Analytic SDF primitives
local function sdCircle(x, y, cx, cy, r)
	local dx, dy = x - cx, y - cy
	return sqrt(dx * dx + dy * dy) - r
end

local function sdBox(x, y, cx, cy, hw, hh, r)
	local qx = abs(x - cx) - hw + (r or 0)
	local qy = abs(y - cy) - hh + (r or 0)
	local ox, oy = max(qx, 0), max(qy, 0)
	return sqrt(ox * ox + oy * oy) + min(max(qx, qy), 0) - (r or 0)
end

local function sdSegment(x, y, ax, ay, bx, by)
	local pax, pay = x - ax, y - ay
	local bax, bay = bx - ax, by - ay
	local denom = bax * bax + bay * bay
	local h = denom > 0 and clamp01((pax * bax + pay * bay) / denom) or 0
	local dx, dy = pax - bax * h, pay - bay * h
	return sqrt(dx * dx + dy * dy), h
end

local function sdTaperSeg(x, y, ax, ay, bx, by, rA, rB)
	local d, h = sdSegment(x, y, ax, ay, bx, by)
	return d - (rA + (rB - rA) * h)
end

local function sdArcBand(x, y, cx, cy, r, a0Deg, a1Deg, halfThickA, halfThickB)
	local dx, dy = x - cx, y - cy
	local ang = math.deg(atan2(dy, dx))
	-- Wrap relative to midpoint of [a0Deg, a1Deg]
	local mid = 0.5 * (a0Deg + a1Deg)
	local span = 0.5 * abs(a1Deg - a0Deg)
	local rel = ((ang - mid + 180) % 360) - 180
	if abs(rel) <= span then
		local t = span > 0 and (rel + span) / (2 * span) or 0.5
		local thick = halfThickA + (halfThickB - halfThickA) * t
		return abs(sqrt(dx * dx + dy * dy) - r) - thick
	end
	local r0, r1 = rad(a0Deg), rad(a1Deg)
	local d0 = sdCircle(x, y, cx + r * cos(r0), cy + r * sin(r0), halfThickA)
	local d1 = sdCircle(x, y, cx + r * cos(r1), cy + r * sin(r1), halfThickB)
	return min(d0, d1)
end

local function sdCrescentArc(x, y, cx, cy, r, a0Deg, a1Deg, peakHalfThick)
	local dx, dy = x - cx, y - cy
	local ang = math.deg(atan2(dy, dx))
	local mid = 0.5 * (a0Deg + a1Deg)
	local span = 0.5 * abs(a1Deg - a0Deg)
	local rel = ((ang - mid + 180) % 360) - 180
	if abs(rel) <= span then
		local u = abs(rel) / max(span, 1e-4)
		local thick = peakHalfThick * (1 - u * u)
		return abs(sqrt(dx * dx + dy * dy) - r) - thick
	end
	local r0, r1 = rad(a0Deg), rad(a1Deg)
	local d0 = sdCircle(x, y, cx + r * cos(r0), cy + r * sin(r0), 0.5)
	local d1 = sdCircle(x, y, cx + r * cos(r1), cy + r * sin(r1), 0.5)
	return min(d0, d1)
end

local function sdDiamond(x, y, cx, cy, rx, ry)
	local nx = abs(x - cx) / max(rx, 1e-4)
	local ny = abs(y - cy) / max(ry, 1e-4)
	return (nx + ny - 1) * min(rx, ry) * 0.7071
end

local function sdStar(x, y, cx, cy, rOuter, rInner, points)
	local dx, dy = x - cx, y - cy
	local a = atan2(dy, dx)
	local segAngle = (2 * pi) / points
	local localA = ((a % segAngle) + segAngle) % segAngle - segAngle * 0.5
	local r = sqrt(dx * dx + dy * dy)
	local t = abs(localA) / (segAngle * 0.5)
	local bound = rOuter + (rInner - rOuter) * t
	return r - bound
end

local function sdHex(x, y, cx, cy, r)
	local px, py = abs(x - cx), abs(y - cy)
	return max(px * 0.866025 + py * 0.5, py) - r
end

-- Renders an analytic SDF into a luminous white+alpha TGA (pure tintable RGBA)
local function renderGlowSDF(w, h, sdfFn, glowRadius, edgeFadeFn)
	local out = {
		string.char(
			0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			w % 256, floor(w / 256), h % 256, floor(h / 256), 32, 40
		)
	}
	local row = {}
	local gr = glowRadius or 10
	local function q(v) return floor(clamp01(v) * 255 + 0.5) end

	for y = 0, h - 1 do
		local py = y + 0.5
		for x = 0, w - 1 do
			local px = x + 0.5
			local d = sdfFn(px, py)
			local core = 1 - smoothstep(-1.0, 1.0, d)
			local halo = (d < gr) and ((1 - clamp01(d / gr)) ^ 2.2) * 0.65 or 0
			local a = clamp01(max(core, halo))
			if edgeFadeFn then a = a * edgeFadeFn(px, py, w, h) end
			-- Pure white (255,255,255) for clean SetVertexColor tinting, slight core brightness
			local b = q(a)
			row[#row + 1] = string.char(255, 255, 255, b)
			if #row >= 4096 then
				out[#out + 1] = table.concat(row)
				row = {}
			end
		end
	end
	if #row > 0 then out[#out + 1] = table.concat(row) end
	return table.concat(out)
end

local function writeFile(name, bytes)
	local f = assert(io.open(OUT .. name .. ".tga", "wb"))
	f:write(bytes)
	f:close()
end

-- Edge soft-vignette so large proc overlays fade gently into UI borders
local function softBoxFade(px, py, w, h)
	local mx = min(px, w - px) / 14
	local my = min(py, h - py) / 10
	return clamp01(mx) * clamp01(my)
end

-- 12 Procedural Proc Overlays ---------------------------------------------------------------------

local OVERLAY_DEFS = {
	{
		name = "arc_flame",
		w = 256,
		h = 128,
		glow = 12,
		fn = function(x, y)
			local base = sdCrescentArc(x, y, 128, 178, 134, -138, -42, 7.5)
			local t1 = sdTaperSeg(x, y, 76, 62, 66, 26, 4.5, 0.4)
			local t2 = sdTaperSeg(x, y, 108, 46, 104, 16, 4.0, 0.4)
			local t3 = sdTaperSeg(x, y, 148, 46, 152, 16, 4.0, 0.4)
			local t4 = sdTaperSeg(x, y, 180, 62, 190, 26, 4.5, 0.4)
			local crown = sdStar(x, y, 128, 28, 14, 4, 4)
			return min(base, t1, t2, t3, t4, crown)
		end,
	},
	{
		name = "arc_frost",
		w = 256,
		h = 128,
		glow = 11,
		fn = function(x, y)
			local arc = sdCrescentArc(x, y, 128, 182, 136, -135, -45, 5.5)
			local d = arc
			local spikes = {
				{ 72, 66, 56, 30, 3.6 },
				{ 98, 52, 92, 16, 4.2 },
				{ 128, 44, 128, 10, 5.2 },
				{ 158, 52, 164, 16, 4.2 },
				{ 184, 66, 200, 30, 3.6 },
			}
			for _, s in ipairs(spikes) do
				d = min(d, sdTaperSeg(x, y, s[1], s[2], s[3], s[4], s[5], 0.3))
			end
			return d
		end,
	},
	{
		name = "arc_arcane",
		w = 256,
		h = 128,
		glow = 12,
		fn = function(x, y)
			local outer = sdCrescentArc(x, y, 128, 184, 138, -136, -44, 5.2)
			local inner = sdCrescentArc(x, y, 128, 184, 124, -124, -56, 2.4)
			local cGem = sdDiamond(x, y, 128, 36, 13, 18)
			local lGem = sdDiamond(x, y, 82, 54, 7, 10)
			local rGem = sdDiamond(x, y, 174, 54, 7, 10)
			return min(outer, inner, cGem, lGem, rGem)
		end,
	},
	{
		name = "arc_holy",
		w = 256,
		h = 128,
		glow = 12,
		fn = function(x, y)
			local arch = sdCrescentArc(x, y, 128, 186, 138, -134, -46, 5.8)
			local halo = abs(sdCircle(x, y, 128, 36, 16)) - 2.2
			local lWing1 = sdTaperSeg(x, y, 106, 46, 44, 34, 4.5, 0.8)
			local lWing2 = sdTaperSeg(x, y, 102, 58, 52, 56, 3.6, 0.6)
			local rWing1 = sdTaperSeg(x, y, 150, 46, 212, 34, 4.5, 0.8)
			local rWing2 = sdTaperSeg(x, y, 154, 58, 204, 56, 3.6, 0.6)
			return min(arch, halo, lWing1, lWing2, rWing1, rWing2)
		end,
	},
	{
		name = "arc_nature",
		w = 256,
		h = 128,
		glow = 11,
		fn = function(x, y)
			local vine1 = sdCrescentArc(x, y, 128, 182, 134, -136, -44, 4.8)
			local vine2 = sdCrescentArc(x, y, 128, 192, 136, -122, -58, 2.5)
			local cLeaf = sdDiamond(x, y, 128, 32, 11, 17)
			local lLeaf = sdTaperSeg(x, y, 88, 56, 62, 32, 5.5, 0.5)
			local rLeaf = sdTaperSeg(x, y, 168, 56, 194, 32, 5.5, 0.5)
			return min(vine1, vine2, cLeaf, lLeaf, rLeaf)
		end,
	},
	{
		name = "arc_shadow",
		w = 256,
		h = 128,
		glow = 13,
		fn = function(x, y)
			local crest = sdCrescentArc(x, y, 128, 180, 132, -136, -44, 6.2)
			local star = sdStar(x, y, 128, 36, 18, 5, 6)
			local lt = sdTaperSeg(x, y, 108, 42, 60, 26, 3.5, 0.4)
			local rt = sdTaperSeg(x, y, 148, 42, 196, 26, 3.5, 0.4)
			return min(crest, star, lt, rt)
		end,
	},
	{
		name = "crescent_left",
		w = 128,
		h = 256,
		glow = 12,
		fn = function(x, y)
			local main = sdCrescentArc(x, y, 180, 128, 132, 136, 224, 9.5)
			local inner = sdCrescentArc(x, y, 190, 128, 124, 152, 208, 2.8)
			local spark = sdDiamond(x, y, 36, 128, 9, 13)
			return min(main, inner, spark)
		end,
	},
	{
		name = "lightning_bolt",
		w = 128,
		h = 256,
		glow = 12,
		fn = function(x, y)
			local s1 = sdTaperSeg(x, y, 82, 26, 48, 96, 1.0, 6.5)
			local s2 = sdTaperSeg(x, y, 48, 96, 80, 120, 6.5, 5.5)
			local s3 = sdTaperSeg(x, y, 80, 120, 42, 178, 5.5, 4.2)
			local s4 = sdTaperSeg(x, y, 42, 178, 72, 232, 4.2, 0.8)
			local b1 = sdTaperSeg(x, y, 60, 108, 26, 126, 2.8, 0.4)
			local b2 = sdTaperSeg(x, y, 62, 156, 94, 170, 2.8, 0.4)
			return min(s1, s2, s3, s4, b1, b2)
		end,
	},
	{
		name = "blade_slash",
		w = 128,
		h = 256,
		glow = 11,
		fn = function(x, y)
			local main = sdCrescentArc(x, y, 172, 128, 126, 140, 220, 8.5)
			local trail = sdTaperSeg(x, y, 92, 34, 34, 128, 0.8, 5.2)
			local trail2 = sdTaperSeg(x, y, 34, 128, 92, 222, 5.2, 0.8)
			return min(main, trail, trail2)
		end,
	},
	{
		name = "eye_alert",
		w = 256,
		h = 128,
		glow = 11,
		fn = function(x, y)
			local l1 = sdTaperSeg(x, y, 52, 68, 96, 56, 1.5, 6.5)
			local l2 = sdTaperSeg(x, y, 96, 56, 114, 72, 6.5, 2.2)
			local lCore = sdCircle(x, y, 90, 64, 5.5)
			local r1 = sdTaperSeg(x, y, 204, 68, 160, 56, 1.5, 6.5)
			local r2 = sdTaperSeg(x, y, 160, 56, 142, 72, 6.5, 2.2)
			local rCore = sdCircle(x, y, 166, 64, 5.5)
			local crown = sdDiamond(x, y, 128, 44, 8, 12)
			return min(l1, l2, lCore, r1, r2, rCore, crown)
		end,
	},
	{
		name = "crosshair_arc",
		w = 256,
		h = 128,
		glow = 10,
		fn = function(x, y)
			local arc = sdCrescentArc(x, y, 128, 188, 134, -126, -54, 4.0)
			local ret = abs(sdCircle(x, y, 128, 44, 18)) - 2.4
			local dot = sdDiamond(x, y, 128, 44, 5, 5)
			local lTick = sdTaperSeg(x, y, 94, 44, 114, 44, 2.2, 2.2)
			local rTick = sdTaperSeg(x, y, 142, 44, 162, 44, 2.2, 2.2)
			local tTick = sdTaperSeg(x, y, 128, 14, 128, 30, 2.2, 2.2)
			return min(arc, ret, dot, lTick, rTick, tTick)
		end,
	},
	{
		name = "starburst_top",
		w = 256,
		h = 128,
		glow = 13,
		fn = function(x, y)
			local mainStar = sdStar(x, y, 128, 46, 28, 6, 8)
			local halo = sdCrescentArc(x, y, 128, 182, 132, -128, -52, 4.2)
			local lS = sdStar(x, y, 76, 62, 10, 3, 4)
			local rS = sdStar(x, y, 180, 62, 10, 3, 4)
			return min(mainStar, halo, lS, rS)
		end,
	},
}

-- 8 Procedural Stack Pips (32x32) ----------------------------------------------------------------

local PIP_DEFS = {
	{
		name = "pip_dot",
		fn = function(x, y) return sdCircle(x, y, 16, 16, 8.2) end,
	},
	{
		name = "pip_diamond",
		fn = function(x, y) return sdDiamond(x, y, 16, 16, 9.8, 9.8) end,
	},
	{
		name = "pip_star",
		fn = function(x, y) return sdStar(x, y, 16, 16, 11.5, 4.8, 5) end,
	},
	{
		name = "pip_hex",
		fn = function(x, y) return sdHex(x, y, 16, 16, 9.2) end,
	},
	{
		name = "pip_ring",
		fn = function(x, y)
			local outerRing = abs(sdCircle(x, y, 16, 16, 8.6)) - 2.2
			local centerDot = sdCircle(x, y, 16, 16, 3.0)
			return min(outerRing, centerDot)
		end,
	},
	{
		name = "pip_flame",
		fn = function(x, y)
			local base = sdCircle(x, y, 16, 19.5, 6.8)
			local tip = sdTaperSeg(x, y, 16, 20, 16, 5.2, 6.2, 0.5)
			return min(base, tip)
		end,
	},
	{
		name = "pip_shard",
		fn = function(x, y) return sdDiamond(x, y, 16, 16, 6.2, 11.4) end,
	},
	{
		name = "pip_bar",
		fn = function(x, y) return sdBox(x, y, 16, 16, 11.5, 5.2, 3.2) end,
	},
}

for _, def in ipairs(OVERLAY_DEFS) do
	writeFile(def.name, renderGlowSDF(def.w, def.h, def.fn, def.glow, softBoxFade))
end

for _, def in ipairs(PIP_DEFS) do
	writeFile(def.name, renderGlowSDF(32, 32, def.fn, 4.5, softBoxFade))
end

print(string.format("make_proc_art: generated %d overlays + %d pips into %s", #OVERLAY_DEFS, #PIP_DEFS, OUT))
