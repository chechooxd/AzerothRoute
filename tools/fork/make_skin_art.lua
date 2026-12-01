-- AzerothRoute: draws the skins' art. The Marble skin's (Theme/SkinMarble.lua): a 512x512 warm white marble that
-- tiles, soft beige veins with fine grey cores and thin gold threads, as an uncompressed 32-bit TGA.
--   luajit tools/fork/make_skin_art.lua [OUTDIR]   (default tools/fork/assets/AzerothRoute/Media/UI)
-- Prints the texture's mean brightness, the GRAIN Theme/SkinMarble.lua lifts its colours by.
-- Original AzerothRoute art (GPL-3.0-only).

local bit = require("bit")
local OUT = arg[1] or "tools/fork/assets/AzerothRoute/Media/UI"
local N = 512
local floor, abs, sin, pi, min, max = math.floor, math.abs, math.sin, math.pi, math.min, math.max

-- Value noise on a lattice that wraps every `period` cells, so the picture tiles.
local function hash(x, y, seed)
	local h = bit.bxor(x * 73856093, y * 19349663, seed * 83492791)
	h = bit.bxor(h, bit.rshift(h, 13))
	h = bit.tobit(h * 1274126177)
	h = bit.bxor(h, bit.rshift(h, 16))
	return bit.band(h, 0xffff) / 65535
end
local function smooth(t) return t * t * (3 - 2 * t) end
local function noise(u, v, period, seed)
	local x, y = u * period, v * period
	local ix, iy = floor(x), floor(y)
	local fx, fy = smooth(x - ix), smooth(y - iy)
	local x0, y0, x1, y1 = ix % period, iy % period, (ix + 1) % period, (iy + 1) % period
	local a, b = hash(x0, y0, seed), hash(x1, y0, seed)
	local c, d = hash(x0, y1, seed), hash(x1, y1, seed)
	local top, bottom = a + (b - a) * fx, c + (d - c) * fx
	return top + (bottom - top) * fy
end
local function fbm(u, v, period, seed, octaves)
	local sum, amp, total = 0, 1, 0
	for o = 0, octaves - 1 do
		sum = sum + noise(u, v, period * 2 ^ o, seed + o * 7) * amp
		total = total + amp
		amp = amp * 0.5
	end
	return sum / total
end
local function mix(a, b, t) return a + (b - a) * t end

-- A vein: a band of the stone (integer turns across the tile keep it tiling), bent by the noise.
local function vein(u, v, du, dv, warp, period, seed)
	local w = fbm(u, v, period, seed, 6)
	return 1 - abs(sin(pi * (u * du + v * dv) + warp * w))
end

local pixels, total = {}, 0
for y = 0, N - 1 do
	for x = 0, N - 1 do
		local u, v = x / N, y / N
		local cloud = fbm(u, v, 2, 11, 5)
		-- Broad soft beige veins with a fine grey core.
		local a = vein(u, v, 1, 2, 11, 3, 23)
		local soft, core = a ^ 7, a ^ 60
		-- A second, fainter family across them.
		local b2 = vein(u, v, 2, -1, 9, 3, 41)
		local faint = b2 ^ 40 * 0.6
		-- Thin gold threads where a third band peaks, in patches.
		local g = vein(u, v, 3, 1, 13, 4, 57)
		local gold = g ^ 120 * (fbm(u, v, 2, 71, 3) > 0.45 and 1 or 0.2)
		local r, gg, bb = 245 - 9 * cloud, 241 - 10 * cloud, 234 - 12 * cloud
		r, gg, bb = mix(r, 214, 0.5 * soft), mix(gg, 202, 0.5 * soft), mix(bb, 186, 0.5 * soft)
		local grey = min(1, core * 0.8 + faint)
		r, gg, bb = mix(r, 150, 0.6 * grey), mix(gg, 146, 0.6 * grey), mix(bb, 142, 0.6 * grey)
		gold = min(1, gold)
		r, gg, bb = mix(r, 200, 0.85 * gold), mix(gg, 158, 0.85 * gold), mix(bb, 80, 0.85 * gold)
		local i = (y * N + x) * 4
		pixels[i + 1], pixels[i + 2], pixels[i + 3], pixels[i + 4] = floor(bb + 0.5), floor(gg + 0.5), floor(r + 0.5), 255
		total = total + (0.2126 * r + 0.7152 * gg + 0.0722 * bb) / 255
	end
end

local function u16(n) return string.char(n % 256, floor(n / 256)) end
local header = string.char(0, 0, 2) .. string.rep("\0", 5) .. u16(0) .. u16(0) .. u16(N) .. u16(N) .. string.char(32, 40)
local chars = {}
for i = 1, #pixels do chars[i] = string.char(pixels[i]) end
local f = assert(io.open(OUT .. "/marble.tga", "wb"))
f:write(header, table.concat(chars))
f:close()
print(string.format("marble.tga: mean brightness %.3f", total / (N * N)))

-- The Terminal skin's scanlines (Theme/SkinTerminal.lua): a 64x64 tile, one dark line every 3 rows
-- over clear, laid over its grounds like a CRT's.
do
	local S = 64
	local px = {}
	for y = 0, S - 1 do
		local a = (y % 3 == 0) and 110 or 0
		for _ = 0, S - 1 do px[#px + 1] = string.char(0, 0, 0, a) end
	end
	local out = assert(io.open(OUT .. "/scanlines.tga", "wb"))
	out:write(string.char(0, 0, 2) .. string.rep("\0", 5) .. u16(0) .. u16(0) .. u16(S) .. u16(S) .. string.char(32, 40), table.concat(px))
	out:close()
	print("scanlines.tga: written")
end

-- Helper to write an uncompressed 32-bit BGRA top-left TGA from a per-pixel fn(x, y, w, h) -> r, g, b, a (0-255).
local function writeTGA(filename, w, h, fn)
	local px = {}
	local clamp = function(v)
		v = floor(v + 0.5)
		if v < 0 then return 0 elseif v > 255 then return 255 end
		return v
	end
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local r, g, b, a = fn(x, y, w, h)
			px[#px + 1] = string.char(clamp(b), clamp(g), clamp(r), clamp(a))
		end
	end
	local hdr = string.char(0, 0, 2) .. string.rep("\0", 5) .. u16(0) .. u16(0) .. u16(w) .. u16(h) .. string.char(32, 40)
	local f = assert(io.open(OUT .. "/" .. filename, "wb"))
	f:write(hdr, table.concat(px))
	f:close()
	print(filename .. ": written")
end

-- Classic (WoW Forever Settings) sculpted cylindrical dark-bronze 9-slice outer window frame (48x48, margin 12).
-- Features a 1px cast-iron shadow, curved directional antique-bronze molding peak, dark inner groove, and thin inner bevel.
writeTGA("classic-frame.tga", 48, 48, function(x, y, w, h)
	local d = min(x, y, w - 1 - x, h - 1 - y)
	if d >= 7 then return 0, 0, 0, 0 end
	local grain = (hash(x % 48, y % 48, 19) - 0.5) * 6
	local topLeft = (x == d or y == d)
	local lit = topLeft and 1.14 or 0.84
	if d == 0 then
		return 14, 10, 7, 255
	elseif d == 1 then
		-- Rising outer bevel into cylindrical bronze ridge
		return 98 * lit + grain, 74 * lit + grain, 42 * lit + grain, 255
	elseif d == 2 then
		-- Cylindrical metallic bronze ridge peak
		return 144 * lit + grain, 112 * lit + grain, 66 * lit + grain, 255
	elseif d == 3 then
		-- Rounding shoulder of bronze molding
		return 112 * lit + grain, 85 * lit + grain, 48 * lit + grain, 255
	elseif d == 4 then
		-- Dark recessed inner groove
		return 34 + grain * 0.4, 24 + grain * 0.4, 14 + grain * 0.4, 255
	elseif d == 5 then
		-- Secondary thin bronze inner trim
		return 82 * lit + grain * 0.4, 62 * lit + grain * 0.4, 34 * lit + grain * 0.4, 245
	else -- d == 6
		-- Crisp dark interior contour shadow
		return 18, 14, 10, 220
	end
end)

-- Classic sleek 3D pewter-bronze beveled 9-slice frame (32x32, margin 6) for panels, dropdowns, editboxes, cards, tooltips.
writeTGA("classic-panel.tga", 32, 32, function(x, y, w, h)
	local d = min(x, y, w - 1 - x, h - 1 - y)
	if d >= 3 then return 0, 0, 0, 0 end
	local grain = (hash(x % 32, y % 32, 31) - 0.5) * 4
	local topLeft = (x == d or y == d)
	if d == 0 then
		return 18, 14, 10, 255
	elseif d == 1 then
		local k = topLeft and 1.12 or 0.80
		return 124 * k + grain, 106 * k + grain, 82 * k + grain, 255
	else -- d == 2
		return 31 + grain * 0.4, 25 + grain * 0.4, 19 + grain * 0.4, 235
	end
end)

-- Classic sunken dark obsidian checkbox square with clearly visible 2px metallic pewter-bronze bevel rim (24x24).
writeTGA("classic-check-box.tga", 24, 24, function(x, y, w, h)
	local d = min(x, y, w - 1 - x, h - 1 - y)
	local topLeft = (x + y < w)
	if d == 0 then
		return 20, 16, 12, 255
	elseif d == 1 then
		local k = topLeft and 1.14 or 0.84
		return 132 * k, 114 * k, 88 * k, 255
	elseif d == 2 then
		local k = topLeft and 1.05 or 0.78
		return 88 * k, 74 * k, 56 * k, 255
	elseif d == 3 then
		return 16, 13, 10, 255
	else
		local t = y / h
		return 9 + t * 10, 7 + t * 9, 6 + t * 7, 248
	end
end)

-- Distance from point (px, py) to segment (ax, ay)-(bx, by).
local function segDist(px, py, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local len2 = dx * dx + dy * dy
	if len2 == 0 then return math.sqrt((px - ax)^2 + (py - ay)^2) end
	local t = ((px - ax) * dx + (py - ay) * dy) / len2
	if t < 0 then t = 0 elseif t > 1 then t = 1 end
	local qx, qy = ax + t * dx, ay + t * dy
	return math.sqrt((px - qx)^2 + (py - qy)^2)
end

-- Classic bold crisp WoW gold checkmark with subtle dark outline (32x32).
writeTGA("classic-check-mark.tga", 32, 32, function(x, y, w, h)
	local u, v = (x + 0.5) / w, (y + 0.5) / h
	local d1 = segDist(u, v, 0.21, 0.53, 0.42, 0.75)
	local d2 = segDist(u, v, 0.42, 0.75, 0.80, 0.24)
	local d = min(d1, d2)
	if d <= 0.088 then
		-- Bright gold top fading slightly to warm amber at base
		local t = min(1, max(0, (v - 0.24) / 0.52))
		local core = d < 0.045 and 1.0 or 0.9
		return 255 * core, (224 - 54 * t) * core, (40 - 30 * t) * core, 255
	elseif d <= 0.135 then
		local a = (1 - (d - 0.088) / 0.047) * 235
		return 16, 10, 4, a
	end
	return 0, 0, 0, 0
end)

-- Classic faceted metallic bronze-gold diamond slider thumb (32x32).
writeTGA("classic-diamond.tga", 32, 32, function(x, y, w, h)
	local cx, cy = (w - 1) / 2, (h - 1) / 2
	local dx, dy = x - cx, y - cy
	local manhattan = (abs(dx) + abs(dy)) / (w * 0.44)
	if manhattan > 1.06 then
		return 0, 0, 0, 0
	elseif manhattan > 0.90 then
		local a = (1.06 - manhattan) / 0.16 * 255
		return 18, 12, 6, a
	elseif manhattan > 0.76 then
		-- Outer dark bronze bevel rim
		return 64, 45, 22, 255
	else
		-- 4 sculpted diamond facets
		if dx <= 0 and dy <= 0 then
			return 236, 198, 138, 255 -- top-left specular brass
		elseif dx > 0 and dy <= 0 then
			return 188, 146, 86, 255  -- top-right warm bronze
		elseif dx <= 0 and dy > 0 then
			return 154, 114, 60, 255  -- bottom-left mid bronze
		else
			return 98, 68, 32, 255    -- bottom-right shadow bronze
		end
	end
end)

-- Classic crisp right-pointing gold triangle arrow (32x32), reusable via texcoords for L/R/U/D.
writeTGA("classic-arrow.tga", 32, 32, function(x, y, w, h)
	local u, v = (x + 0.5) / w, (y + 0.5) / h
	-- Triangle: (0.24, 0.16) -> (0.80, 0.50) -> (0.24, 0.84)
	local d1 = segDist(u, v, 0.25, 0.17, 0.80, 0.50)
	local d2 = segDist(u, v, 0.80, 0.50, 0.25, 0.83)
	local d3 = segDist(u, v, 0.25, 0.83, 0.25, 0.17)
	local edge = min(d1, d2, d3)
	local halfH = (0.80 - u) * (0.33 / 0.55)
	local inside = (u >= 0.25 and u <= 0.80 and abs(v - 0.50) <= halfH)
	if inside then
		local shade = 1 - abs(v - 0.50) * 0.45
		return 255 * shade, (212 - (v * 40)) * shade, 18 * shade, 255
	elseif edge <= 0.055 then
		local a = (1 - edge / 0.055) * 235
		return 14, 10, 4, a
	end
	return 0, 0, 0, 0
end)
