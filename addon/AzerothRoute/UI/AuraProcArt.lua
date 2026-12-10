-- AuraProcArt.lua: Registry and asset metadata for procedural Aura Studio v2 Proc Overlays & Stack Pips.

local _, ns = ...

local Art = {}
ns.AuraProcArt = Art

Art.BASE_PATH = "Interface\\AddOns\\AzerothRoute\\Media\\Procs\\"

Art.OVERLAYS = {
	{ key = "arc_flame",      file = "arc_flame",      w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
	{ key = "arc_frost",      file = "arc_frost",      w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
	{ key = "arc_arcane",     file = "arc_arcane",     w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
	{ key = "arc_holy",       file = "arc_holy",       w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
	{ key = "arc_nature",     file = "arc_nature",     w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
	{ key = "arc_shadow",     file = "arc_shadow",     w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
	{ key = "crescent_left",  file = "crescent_left",  w = 128, h = 256, defaultPos = "SIDES", mirrorH = true  },
	{ key = "lightning_bolt", file = "lightning_bolt", w = 128, h = 256, defaultPos = "SIDES", mirrorH = true  },
	{ key = "blade_slash",    file = "blade_slash",    w = 128, h = 256, defaultPos = "SIDES", mirrorH = true  },
	{ key = "eye_alert",      file = "eye_alert",      w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
	{ key = "crosshair_arc",  file = "crosshair_arc",  w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
	{ key = "starburst_top",  file = "starburst_top",  w = 256, h = 128, defaultPos = "TOP",   mirrorH = false },
}

Art.PIPS = {
	{ key = "pip_dot",     file = "pip_dot" },
	{ key = "pip_diamond", file = "pip_diamond" },
	{ key = "pip_star",    file = "pip_star" },
	{ key = "pip_hex",     file = "pip_hex" },
	{ key = "pip_ring",    file = "pip_ring" },
	{ key = "pip_flame",   file = "pip_flame" },
	{ key = "pip_shard",   file = "pip_shard" },
	{ key = "pip_bar",     file = "pip_bar" },
}

local overlayByKey = {}
for _, info in ipairs(Art.OVERLAYS) do overlayByKey[info.key] = info end

local pipByKey = {}
for _, info in ipairs(Art.PIPS) do pipByKey[info.key] = info end

function Art.GetOverlay(key)
	return overlayByKey[key] or Art.OVERLAYS[1]
end

function Art.GetOverlayPath(key)
	local info = Art.GetOverlay(key)
	return Art.BASE_PATH .. info.file
end

function Art.GetPip(key)
	return pipByKey[key] or Art.PIPS[1]
end

function Art.GetPipPath(key)
	local info = Art.GetPip(key)
	return Art.BASE_PATH .. info.file
end
