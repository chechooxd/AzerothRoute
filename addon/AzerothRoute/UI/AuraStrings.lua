-- AzerothRoute Aura Studio Import/Export codec (GPL-3.0-only).
-- Pure-Lua tagged serializer + URL-safe Base64 + Fletcher-16 checksum (!AR1:<4HEX>:<B64>).
-- Never invokes dynamic code compilation or chunk loading on untrusted input.
local _, ns = ...
local L = ns.L or {}
local AE = ns.AuraEngine

local AStr = {}
ns.AuraStrings = AStr

local byte, char, sub, format = string.byte, string.char, string.sub, string.format
local floor, concat, sort = math.floor, table.concat, table.sort

local PREFIX = "!AR1:"
local MAX_DEPTH = 8
local MAX_STRING_LEN = 65536
local MAX_TOKENS = 4096

local B64_ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local B64_REV = {}
for i = 1, 64 do
	B64_REV[byte(B64_ALPHA, i)] = i - 1
end

local function isSecret(v)
	return issecretvalue and issecretvalue(v) and true or false
end

local function trim(s)
	if type(s) ~= "string" then return "" end
	return s:match("^%s*(.-)%s*$") or ""
end

local function fletcher16(raw)
	local s1, s2 = 0, 0
	for i = 1, #raw do
		s1 = (s1 + byte(raw, i)) % 255
		s2 = (s2 + s1) % 255
	end
	return s2 * 256 + s1
end

local function b64Encode(raw)
	local out = {}
	local n = #raw
	local i = 1
	while i <= n do
		local b0 = byte(raw, i)
		local b1 = byte(raw, i + 1)
		local b2 = byte(raw, i + 2)
		local rem = n - i + 1
		if rem >= 3 then
			local v = b0 * 65536 + b1 * 256 + b2
			local c0 = floor(v / 262144) % 64 + 1
			local c1 = floor(v / 4096) % 64 + 1
			local c2 = floor(v / 64) % 64 + 1
			local c3 = v % 64 + 1
			out[#out + 1] = sub(B64_ALPHA, c0, c0)
				.. sub(B64_ALPHA, c1, c1)
				.. sub(B64_ALPHA, c2, c2)
				.. sub(B64_ALPHA, c3, c3)
		elseif rem == 2 then
			local v = b0 * 65536 + b1 * 256
			local c0 = floor(v / 262144) % 64 + 1
			local c1 = floor(v / 4096) % 64 + 1
			local c2 = floor(v / 64) % 64 + 1
			out[#out + 1] = sub(B64_ALPHA, c0, c0)
				.. sub(B64_ALPHA, c1, c1)
				.. sub(B64_ALPHA, c2, c2)
		else
			local v = b0 * 65536
			local c0 = floor(v / 262144) % 64 + 1
			local c1 = floor(v / 4096) % 64 + 1
			out[#out + 1] = sub(B64_ALPHA, c0, c0) .. sub(B64_ALPHA, c1, c1)
		end
		i = i + 3
	end
	return concat(out)
end

local function b64Decode(str)
	local n = #str
	if n == 0 or (n % 4) == 1 then return nil end
	local out = {}
	local i = 1
	while i <= n do
		local c0 = B64_REV[byte(str, i)]
		local c1 = B64_REV[byte(str, i + 1)]
		if not c0 or not c1 then return nil end
		local rem = n - i + 1
		if rem >= 4 then
			local c2 = B64_REV[byte(str, i + 2)]
			local c3 = B64_REV[byte(str, i + 3)]
			if not c2 or not c3 then return nil end
			local v = c0 * 262144 + c1 * 4096 + c2 * 64 + c3
			local b0 = floor(v / 65536) % 256
			local b1 = floor(v / 256) % 256
			local b2 = v % 256
			out[#out + 1] = char(b0, b1, b2)
		elseif rem == 3 then
			local c2 = B64_REV[byte(str, i + 2)]
			if not c2 then return nil end
			local v = c0 * 262144 + c1 * 4096 + c2 * 64
			local b0 = floor(v / 65536) % 256
			local b1 = floor(v / 256) % 256
			out[#out + 1] = char(b0, b1)
		else
			local v = c0 * 262144 + c1 * 4096
			local b0 = floor(v / 65536) % 256
			out[#out + 1] = char(b0)
		end
		i = i + 4
	end
	return concat(out)
end

local function serializeValue(v, depth, active, state)
	if isSecret(v) then return false, "secret" end
	state.tokens = state.tokens + 1
	if state.tokens > MAX_TOKENS then return false, "tokens" end
	local tv = type(v)
	if tv == "boolean" then
		state.out[#state.out + 1] = v and "T" or "F"
		return true
	elseif tv == "number" then
		if v ~= v or v == math.huge or v == -math.huge then return false, "nan" end
		state.out[#state.out + 1] = "D" .. format("%.12g", v) .. ";"
		return true
	elseif tv == "string" then
		if #v > 2048 then return false, "stringlen" end
		state.out[#state.out + 1] = "S" .. #v .. ":" .. v
		return true
	elseif tv == "table" then
		if depth >= MAX_DEPTH then return false, "depth" end
		if active[v] then return false, "cycle" end
		active[v] = true
		state.out[#state.out + 1] = "{"
		local keys = {}
		for k in pairs(v) do
			local tk = type(k)
			if tk == "number" or tk == "string" then
				keys[#keys + 1] = k
			end
		end
		sort(keys, function(a, b)
			local ta, tb = type(a), type(b)
			if ta ~= tb then return ta < tb end
			return a < b
		end)
		for _, k in ipairs(keys) do
			local val = v[k]
			if val ~= nil then
				local ok, err = serializeValue(k, depth + 1, active, state)
				if not ok then active[v] = nil; return false, err end
				ok, err = serializeValue(val, depth + 1, active, state)
				if not ok then active[v] = nil; return false, err end
			end
		end
		state.out[#state.out + 1] = "}"
		active[v] = nil
		return true
	end
	return false, "type"
end

local function parseValue(raw, pos, n, depth, state)
	if pos > n then return nil, pos, "eof" end
	state.tokens = state.tokens + 1
	if state.tokens > MAX_TOKENS then return nil, pos, "tokens" end
	local tag = sub(raw, pos, pos)
	if tag == "T" then
		return true, pos + 1
	elseif tag == "F" then
		return false, pos + 1
	elseif tag == "D" then
		local semi = raw:find(";", pos + 1, true)
		if not semi or semi > pos + 40 then return nil, pos, "num" end
		local num = tonumber(sub(raw, pos + 1, semi - 1))
		if not num or num ~= num or num == math.huge or num == -math.huge then
			return nil, pos, "numval"
		end
		return num, semi + 1
	elseif tag == "S" then
		local colon = raw:find(":", pos + 1, true)
		if not colon or colon > pos + 10 then return nil, pos, "strlen" end
		local len = tonumber(sub(raw, pos + 1, colon - 1))
		if not len or len < 0 or len > 2048 or floor(len) ~= len then return nil, pos, "strbounds" end
		local finish = colon + len
		if finish > n then return nil, pos, "streof" end
		return sub(raw, colon + 1, finish), finish + 1
	elseif tag == "{" then
		if depth >= MAX_DEPTH then return nil, pos, "depth" end
		local tbl = {}
		local p = pos + 1
		while p <= n do
			if sub(raw, p, p) == "}" then
				return tbl, p + 1
			end
			local k, v, err
			k, p, err = parseValue(raw, p, n, depth + 1, state)
			if err or (type(k) ~= "number" and type(k) ~= "string") then
				return nil, p, err or "key"
			end
			v, p, err = parseValue(raw, p, n, depth + 1, state)
			if err then return nil, p, err end
			tbl[k] = v
		end
		return nil, pos, "unclosed"
	end
	return nil, pos, "tag"
end

function AStr.Encode(tbl)
	if type(tbl) ~= "table" then return nil, "not_table" end
	local state = { out = {}, tokens = 0 }
	local ok, err = serializeValue(tbl, 0, {}, state)
	if not ok then return nil, err end
	local raw = concat(state.out)
	if #raw > MAX_STRING_LEN then return nil, "oversize" end
	local csum = format("%04X", fletcher16(raw))
	local encoded = PREFIX .. csum .. ":" .. b64Encode(raw)
	if #encoded > MAX_STRING_LEN then return nil, "oversize" end
	return encoded
end

function AStr.Decode(str)
	local s = trim(str)
	if s == "" or #s > MAX_STRING_LEN then
		return false, nil, L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string."
	end
	local hex, b64 = s:match("^!AR1:(%x%x%x%x):([A-Za-z0-9%-_]+)$")
	if not hex or not b64 then
		return false, nil, L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string."
	end
	local raw = b64Decode(b64)
	if not raw or raw == "" or #raw > MAX_STRING_LEN then
		return false, nil, L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string."
	end
	local expected = format("%04X", fletcher16(raw))
	if expected ~= hex:upper() then
		return false, nil, L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string."
	end
	local state = { tokens = 0 }
	local val, nextPos, err = parseValue(raw, 1, #raw, 0, state)
	if err or nextPos ~= (#raw + 1) or type(val) ~= "table" then
		return false, nil, L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string."
	end
	return true, val
end

local function copyColor(c)
	if type(c) ~= "table" then return nil end
	if type(c[1]) ~= "number" or type(c[2]) ~= "number" or type(c[3]) ~= "number" then return nil end
	return { c[1], c[2], c[3], type(c[4]) == "number" and c[4] or 1 }
end

local VALID_TRIGGERS = {
	buff = true, debuff = true, missing = true, cooldown = true, cooldown_aura = true, proc = true,
	usable = true, available = true, item_cd = true, power = true, health = true, swing = true,
	enchant = true, cast = true, totem = true,
}
local VALID_DISPLAYS = {
	icon = true, bar = true, text = true, progresstexture = true, overlay = true,
}

local function sanitizeGroup(raw)
	if type(raw) ~= "table" then return nil end
	local pos = type(raw.pos) == "table" and type(raw.pos[1]) == "string" and {
		raw.pos[1],
		type(raw.pos[2]) == "string" and raw.pos[2] or raw.pos[1],
		tonumber(raw.pos[3]) or 0,
		tonumber(raw.pos[4]) or 0,
	} or { "CENTER", "CENTER", 0, 0 }
	local out = {
		id = type(raw.id) == "string" and raw.id or "",
		name = type(raw.name) == "string" and raw.name or "",
		grow = type(raw.grow) == "string" and raw.grow or "RIGHT",
		spacing = tonumber(raw.spacing) or 6,
		pos = pos,
	}
	if type(raw.parent) == "string" and raw.parent ~= "" then out.parent = raw.parent end
	if type(raw.classOnly) == "string" and raw.classOnly ~= "" then out.classOnly = raw.classOnly end
	local cols = tonumber(raw.gridCols)
	if cols and cols ~= 4 then out.gridCols = cols end
	if raw.collapse == false then out.collapse = false end
	if type(raw.sortBy) == "string" and raw.sortBy ~= "" and raw.sortBy ~= "none" then
		out.sortBy = raw.sortBy
	end
	return out
end

local function sanitizeItem(raw)
	if type(raw) ~= "table" then return nil end
	local trig = type(raw.trigger) == "string" and VALID_TRIGGERS[raw.trigger] and raw.trigger or "buff"
	local disp = type(raw.display) == "string" and VALID_DISPLAYS[raw.display] and raw.display or "icon"
	local out = {
		name = type(raw.name) == "string" and raw.name or "",
		enabled = raw.enabled ~= false,
		query = raw.query ~= nil and tostring(raw.query) or "",
		exactID = raw.exactID == true,
		trigger = trig,
		unit = type(raw.unit) == "string" and raw.unit or "player",
		onlyMine = raw.onlyMine == true,
		display = disp,
		size = tonumber(raw.size) or 36,
		width = tonumber(raw.width) or 170,
		height = tonumber(raw.height) or 20,
		showIcon = raw.showIcon ~= false,
		color = copyColor(raw.color),
		bgColor = copyColor(raw.bgColor),
		pandemic = tonumber(raw.pandemic) or 0,
		pandemicColor = copyColor(raw.pandemicColor),
		glow = raw.glow == true,
		sound = raw.sound == true,
		combatOnly = raw.combatOnly == true,
		classOnly = type(raw.classOnly) == "string" and raw.classOnly ~= "" and raw.classOnly or nil,
		group = type(raw.group) == "string" and raw.group or "",
	}
	-- Append optional v2 fields only when non-default to keep !AR1: token counts compact
	if type(raw.mode) == "string" and raw.mode ~= "" and raw.mode ~= "normal" then out.mode = raw.mode end
	if type(raw.dispelType) == "string" and raw.dispelType ~= "" then out.dispelType = raw.dispelType end
	if raw.stealable == true then out.stealable = true end
	if raw.bossOnly == true then out.bossOnly = true end
	if tonumber(raw.minStacks) and tonumber(raw.minStacks) > 0 then out.minStacks = tonumber(raw.minStacks) end
	if raw.rangeCheck == true then out.rangeCheck = true end
	if type(raw.powerGate) == "string" and raw.powerGate ~= "" then
		out.powerGate = raw.powerGate
		out.powerThreshold = tonumber(raw.powerThreshold) or 50
		out.powerType = tonumber(raw.powerType) or 0
	end
	if type(raw.healthGate) == "string" and raw.healthGate ~= "" then
		out.healthGate = raw.healthGate
		out.healthThreshold = tonumber(raw.healthThreshold) or 35
	end
	if raw.desaturateInactive == true then out.desaturateInactive = true end
	if tonumber(raw.itemID) and tonumber(raw.itemID) > 0 then out.itemID = tonumber(raw.itemID) end
	if type(raw.castSignal) == "table" and tonumber(raw.castSignal.spell) then
		out.castSignal = {
			spell = tonumber(raw.castSignal.spell),
			perStack = tonumber(raw.castSignal.perStack) or 0.2,
			maxStacks = tonumber(raw.castSignal.maxStacks) or 5,
		}
	end
	if type(raw.glowStyle) == "string" and raw.glowStyle ~= "" and raw.glowStyle ~= "border" then
		out.glowStyle = raw.glowStyle
	end
	local gc = copyColor(raw.glowColor)
	if gc then out.glowColor = gc end
	if tonumber(raw.tenthsThreshold) and tonumber(raw.tenthsThreshold) ~= 3 then
		out.tenthsThreshold = tonumber(raw.tenthsThreshold)
	end
	if type(raw.textFormat) == "string" and raw.textFormat ~= "" and raw.textFormat ~= "%p" then
		out.textFormat = raw.textFormat
	end
	if tonumber(raw.fontSize) and tonumber(raw.fontSize) ~= 14 then out.fontSize = tonumber(raw.fontSize) end
	if raw.barReverse == true then out.barReverse = true end
	if type(raw.overlayArt) == "string" and raw.overlayArt ~= "" then out.overlayArt = raw.overlayArt end
	if type(raw.overlayPos) == "string" and raw.overlayPos ~= "" and raw.overlayPos ~= "TOP" then
		out.overlayPos = raw.overlayPos
	end
	if tonumber(raw.overlayScale) and tonumber(raw.overlayScale) ~= 1 then
		out.overlayScale = tonumber(raw.overlayScale)
	end
	if tonumber(raw.overlayRotate) and tonumber(raw.overlayRotate) ~= 0 then
		out.overlayRotate = tonumber(raw.overlayRotate)
	end
	if raw.overlayPulse == false then out.overlayPulse = false end
	if raw.overlayTimer == false then out.overlayTimer = false end
	if type(raw.pipStyle) == "string" and raw.pipStyle ~= "" then out.pipStyle = raw.pipStyle end
	if tonumber(raw.pipCount) and tonumber(raw.pipCount) > 0 then out.pipCount = tonumber(raw.pipCount) end
	if type(raw.pipPos) == "string" and raw.pipPos ~= "" and raw.pipPos ~= "BOTTOM" then out.pipPos = raw.pipPos end
	if type(raw.soundKit) == "string" and raw.soundKit ~= "" and raw.soundKit ~= "default" then
		out.soundKit = raw.soundKit
	end
	if type(raw.specOnly) == "string" and raw.specOnly ~= "" then out.specOnly = raw.specOnly end
	if tonumber(raw.talentSpellID) and tonumber(raw.talentSpellID) > 0 then
		out.talentSpellID = tonumber(raw.talentSpellID)
	end
	if type(raw.instanceOnly) == "string" and raw.instanceOnly ~= "" then out.instanceOnly = raw.instanceOnly end
	if tonumber(raw.stanceOnly) and tonumber(raw.stanceOnly) > 0 then out.stanceOnly = tonumber(raw.stanceOnly) end
	if raw.outOfCombatOnly == true then out.outOfCombatOnly = true end
	if tonumber(raw.iconHeight) and tonumber(raw.iconHeight) > 0 then out.iconHeight = tonumber(raw.iconHeight) end
	if tonumber(raw.offsetX) and tonumber(raw.offsetX) ~= 0 then out.offsetX = tonumber(raw.offsetX) end
	if tonumber(raw.offsetY) and tonumber(raw.offsetY) ~= 0 then out.offsetY = tonumber(raw.offsetY) end
	if type(raw.selfPoint) == "string" and raw.selfPoint ~= "" and raw.selfPoint ~= "CENTER" then
		out.selfPoint = raw.selfPoint
	end
	if type(raw.anchorPoint) == "string" and raw.anchorPoint ~= "" and raw.anchorPoint ~= "CENTER" then
		out.anchorPoint = raw.anchorPoint
	end
	if raw.showName == false then out.showName = false end
	if raw.showTimer == false then out.showTimer = false end
	if raw.showStacks == false then out.showStacks = false end
	if raw.showSwipe == false then out.showSwipe = false end
	if (type(raw.customIcon) == "number" and raw.customIcon > 0) or (type(raw.customIcon) == "string" and raw.customIcon ~= "") then
		out.customIcon = raw.customIcon
	end
	local bc = copyColor(raw.borderColor)
	if bc then out.borderColor = bc end
	local ibc = copyColor(raw.innerBorderColor)
	if ibc then out.innerBorderColor = ibc end
	if raw.swingHand == "off" or raw.swingHand == "ranged" then out.swingHand = raw.swingHand end
	if tonumber(raw.layerOffset) and tonumber(raw.layerOffset) > 0 then out.layerOffset = tonumber(raw.layerOffset) end
	if tonumber(raw.glowLines) and tonumber(raw.glowLines) > 0 then out.glowLines = tonumber(raw.glowLines) end
	if tonumber(raw.glowThickness) and tonumber(raw.glowThickness) > 0 then out.glowThickness = tonumber(raw.glowThickness) end
	if tonumber(raw.maxStacks) and tonumber(raw.maxStacks) > 0 then out.maxStacks = tonumber(raw.maxStacks) end
	if type(raw.missingQuery) == "string" and raw.missingQuery ~= "" then
		out.missingQuery = raw.missingQuery
		if raw.missingExactID == true then out.missingExactID = true end
	end
	if raw.interruptOnly == true then out.interruptOnly = true end
	if tonumber(raw.totemSlot) and tonumber(raw.totemSlot) > 0 then out.totemSlot = tonumber(raw.totemSlot) end
	if type(raw.marks) == "string" and raw.marks ~= "" then out.marks = raw.marks end
	if raw.barElapsed == true then out.barElapsed = true end
	if raw.barVertical == true then out.barVertical = true end
	if raw.showOnCooldown == true then out.showOnCooldown = true end
	if raw.showOnReady == true then out.showOnReady = true end
	if tonumber(raw.iconZoom) and tonumber(raw.iconZoom) > 0 then out.iconZoom = tonumber(raw.iconZoom) end
	if raw.glowBorder == true then out.glowBorder = true end
	if tonumber(raw.knownSpellID) and tonumber(raw.knownSpellID) > 0 then
		out.knownSpellID = tonumber(raw.knownSpellID)
	end
	if tonumber(raw.notKnownSpellID) and tonumber(raw.notKnownSpellID) > 0 then
		out.notKnownSpellID = tonumber(raw.notKnownSpellID)
	end
	if raw.exactKnown == true then out.exactKnown = true end
	if type(raw.raceOnly) == "string" and raw.raceOnly ~= "" then out.raceOnly = raw.raceOnly end
	if type(raw.stances) == "string" and raw.stances ~= "" then out.stances = raw.stances end
	if raw.queuedCheck == true then out.queuedCheck = true end
	if type(raw.auraQuery) == "string" and raw.auraQuery ~= "" then out.auraQuery = raw.auraQuery end
	if type(raw.auraUnit) == "string" and raw.auraUnit ~= "" and raw.auraUnit ~= "player" then
		out.auraUnit = raw.auraUnit
	end
	if raw.auraOnlyMine == true then out.auraOnlyMine = true end
	if raw.auraDebuff == true then out.auraDebuff = true end
	local abc = copyColor(raw.activeBorderColor)
	if abc then out.activeBorderColor = abc end
	if raw.multiSlot == true then
		out.multiSlot = true
		if tonumber(raw.maxSlots) and tonumber(raw.maxSlots) ~= 6 then
			out.maxSlots = tonumber(raw.maxSlots)
		end
	end
	if trig == "power" and not out.powerGate and tonumber(raw.powerType) and tonumber(raw.powerType) ~= 0 then
		out.powerType = tonumber(raw.powerType)
	end
	return out
end

local function defaultGroupLookup()
	local map = {}
	for _, g in ipairs(AE and AE.DEFAULT_GROUPS or {}) do
		map[g.id] = true
	end
	return map
end

function AStr.ExportItem(itemID)
	if not AE then return nil, 0 end
	local item = AE.GetItem(itemID)
	if not item then return nil, 0 end
	local defaults = defaultGroupLookup()
	local grpMeta = (item.group ~= "" and not defaults[item.group]) and sanitizeGroup(AE.GetGroup(item.group)) or nil
	local encoded, err = AStr.Encode({
		v = 1,
		kind = "item",
		item = sanitizeItem(item),
		group = grpMeta,
	})
	if not encoded then return nil, 0, err end
	return encoded, 1
end

function AStr.ExportGroup(groupID)
	if not AE then return nil, 0 end
	local grp = AE.GetGroup(groupID)
	if not grp then return nil, 0 end
	local items = {}
	for _, it in ipairs(AE.GetItems()) do
		if it.group == groupID then
			items[#items + 1] = sanitizeItem(it)
		end
	end
	local encoded, err = AStr.Encode({
		v = 1,
		kind = "group",
		group = sanitizeGroup(grp),
		items = items,
	})
	if not encoded then return nil, 0, err end
	return encoded, #items
end

function AStr.ExportAll()
	if not AE then return nil, 0 end
	local groups = {}
	for _, g in ipairs(AE.GetGroups()) do
		groups[#groups + 1] = sanitizeGroup(g)
	end
	local items = {}
	for _, it in ipairs(AE.GetItems()) do
		items[#items + 1] = sanitizeItem(it)
	end
	local encoded, err = AStr.Encode({
		v = 1,
		kind = "all",
		groups = groups,
		items = items,
	})
	if not encoded then return nil, 0, err end
	return encoded, #items
end

local function resolveImportedGroup(rawGrp, groupMap, createdGroups, defaults)
	local clean = sanitizeGroup(rawGrp)
	if not clean or clean.id == "" then return end
	if ns.AuraWAImport and ns.AuraWAImport.ResolveGroup then
		return ns.AuraWAImport.ResolveGroup(AE, clean, groupMap, createdGroups, defaults)
	end
	local norm = AE.NormalizeGroup(clean)
	local existing = AE.GetGroup(norm.id)
	if not existing then
		local saved = AE.SaveGroup(norm)
		groupMap[clean.id] = saved.id
		createdGroups[#createdGroups + 1] = saved.id
	elseif defaults[norm.id] or existing.name == norm.name then
		groupMap[clean.id] = existing.id
	else
		norm.id = nil
		local saved = AE.SaveGroup(norm)
		groupMap[clean.id] = saved.id
		createdGroups[#createdGroups + 1] = saved.id
	end
end

function AStr.Import(str)
	if not AE then return false, nil, "engine_missing" end
	local WAI = ns.AuraWAImport
	if WAI and WAI.IsWAString and WAI.IsWAString(str) then
		return WAI.Import(str)
	end
	local ok, payload, err = AStr.Decode(str)
	if not ok or type(payload) ~= "table" or payload.v ~= 1 then
		return false, nil, err or L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string."
	end
	local kind = payload.kind
	if kind ~= "item" and kind ~= "group" and kind ~= "all" then
		return false, nil, L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string."
	end

	local defaults = defaultGroupLookup()
	local groupMap = {}
	local createdGroups = {}
	local pending = {}

	if type(payload.group) == "table" then
		resolveImportedGroup(payload.group, groupMap, createdGroups, defaults)
	end
	if type(payload.groups) == "table" then
		for _, g in ipairs(payload.groups) do
			if type(g) == "table" then
				resolveImportedGroup(g, groupMap, createdGroups, defaults)
			end
		end
	end

	local function collectOne(rawItem)
		local clean = sanitizeItem(rawItem)
		if not clean then return end
		if clean.group ~= "" then
			clean.group = groupMap[clean.group] or clean.group
			if not AE.GetGroup(clean.group) then
				clean.group = ""
			end
		end
		pending[#pending + 1] = clean
	end

	if kind == "item" and type(payload.item) == "table" then
		collectOne(payload.item)
	elseif (kind == "group" or kind == "all") and type(payload.items) == "table" then
		for _, it in ipairs(payload.items) do
			if type(it) == "table" then
				collectOne(it)
			end
		end
	else
		return false, nil, L["Invalid or damaged Aura Studio string."] or "Invalid or damaged Aura Studio string."
	end

	local itemIDs
	if AE.SaveItems then
		itemIDs = AE.SaveItems(pending)
	else
		itemIDs = {}
		for _, clean in ipairs(pending) do
			local saved = AE.SaveItem(clean)
			if saved and saved.id then itemIDs[#itemIDs + 1] = saved.id end
		end
	end

	return true, {
		count = #itemIDs,
		itemIDs = itemIDs,
		groupIDs = createdGroups,
		format = "ar1",
		source = "AzerothRoute",
	}
end
