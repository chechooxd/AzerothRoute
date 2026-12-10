-- Verifies procedural Proc Overlay & Stack Pip TGA art files + UI/AuraProcArt.lua parity (T2).
local mock = assert(loadfile("Tests/mock_wow.lua"))()

local ns = {}
assert(loadfile("addon/AzerothRoute/UI/AuraProcArt.lua"))("AzerothRoute", ns)

local Art = assert(ns.AuraProcArt, "ns.AuraProcArt missing")
assert(#Art.OVERLAYS == 12, "expected 12 proc overlays, got " .. tostring(#Art.OVERLAYS))
assert(#Art.PIPS == 8, "expected 8 stack pips, got " .. tostring(#Art.PIPS))

local function readTGAHeaderAndAudit(path, expectW, expectH)
	local f = assert(io.open(path, "rb"), "missing TGA file: " .. path)
	local data = f:read("*a")
	f:close()
	assert(#data >= 18 + expectW * expectH * 4, "truncated TGA file: " .. path)
	local b = { data:byte(1, 18) }
	assert(b[3] == 2, path .. " must be uncompressed true-color TGA (type 2)")
	local w = b[13] + b[14] * 256
	local h = b[15] + b[16] * 256
	local bpp = b[17]
	local desc = b[18]
	assert(w == expectW and h == expectH, string.format("%s expected %dx%d got %dx%d", path, expectW, expectH, w, h))
	assert(bpp == 32, path .. " must be 32-bit RGBA")
	assert((desc % 64) >= 32, path .. " must use top-left origin")

	-- Confirm non-zero glowing alpha coverage and pure white tintable RGB
	local opaqueCount = 0
	for i = 19, 18 + w * h * 4, 4 do
		local cr, cg, cb, ca = data:byte(i + 2), data:byte(i + 1), data:byte(i), data:byte(i + 3)
		if ca > 20 then
			opaqueCount = opaqueCount + 1
			assert(cr == 255 and cg == 255 and cb == 255, path .. " proc art pixels must be pure white tintable")
		end
	end
	assert(opaqueCount >= 40, string.format("%s has too few visible pixels (%d)", path, opaqueCount))
end

for _, ov in ipairs(Art.OVERLAYS) do
	local diskPath = "addon/AzerothRoute/Media/Procs/" .. ov.file .. ".tga"
	readTGAHeaderAndAudit(diskPath, ov.w, ov.h)
	assert(Art.GetOverlay(ov.key) == ov, "GetOverlay failed for " .. tostring(ov.key))
	assert(Art.GetOverlayPath(ov.key) == Art.BASE_PATH .. ov.file, "GetOverlayPath failed for " .. tostring(ov.key))
end

for _, pip in ipairs(Art.PIPS) do
	local diskPath = "addon/AzerothRoute/Media/Procs/" .. pip.file .. ".tga"
	readTGAHeaderAndAudit(diskPath, 32, 32)
	assert(Art.GetPip(pip.key) == pip, "GetPip failed for " .. tostring(pip.key))
	assert(Art.GetPipPath(pip.key) == Art.BASE_PATH .. pip.file, "GetPipPath failed for " .. tostring(pip.key))
end

-- Fallback checks
assert(Art.GetOverlay("unknown_overlay_key") == Art.OVERLAYS[1], "GetOverlay fallback failed")
assert(Art.GetPip("unknown_pip_key") == Art.PIPS[1], "GetPip fallback failed")

print("aura_proc_art_check: 12 proc overlays + 8 stack pips (32-bit top-left TGA, white tintable) passed")
