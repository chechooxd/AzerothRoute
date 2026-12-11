-- AzerothRoute Pretty Tooltips — locale parsing rules & UI translation table.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, ns = ...
local TT = ns.TT

TT.Locale = {
	supported = false,
	features = {},
	formats = {},
	listSeparators = {},
	enchantStats = {},
	descriptions = {},
	schoolWords = {},
	schoolBoundaries = true,
	statWordings = {},
	statWords = {},
	skills = {},
	dispels = {},
	questTags = {},
}

function TT.Locale.skillNames(key)
	local names = TT.Locale.skills[key] or key
	return type(names) == "table" and names or { names }
end

function TT.Locale.skillName(key)
	return TT.Locale.skillNames(key)[1]
end

local coreL = ns.L
TT.L = setmetatable({}, {
	__index = function(_, english)
		if type(coreL) == "table" then
			local v = rawget(coreL, english)
			if type(v) == "string" then return v end
		end
		return english
	end,
})
