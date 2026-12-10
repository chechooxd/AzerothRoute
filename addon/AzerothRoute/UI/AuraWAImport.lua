-- AuraWAImport.lua: Forever-safe WeakAuras / EverAuras / ForeverAuras (!WA:2! & legacy !) importer.
-- Uses vendored LibStub, LibDeflate, LibSerialize, AceSerializer-3.0, and prefers WoW Forever's
-- native C_EncodingUtil.DecompressString when available. Strictly declarative: never uses loadstring/load.

local _, ns = ...
local L = ns.L or {}
local function LA(k) return (ns.L_Aura and ns.L_Aura(k)) or L[k] or k end

local WAI = {}
ns.AuraWAImport = WAI

local floor, max, min = math.floor, math.max, math.min

local MAX_WA_LEN = 262144
local MAX_DECOMPRESSED = 1048576
local MAX_ITEMS = 120
local MAX_GROUPS = 24
local MAX_DEPTH = 8

local FOREVER_SPEC_CLASS = {
	[1482] = "MAGE",
	[1484] = "DRUID",
	[1485] = "HUNTER",
	[1486] = "PALADIN",
	[1487] = "PRIEST",
	[1488] = "ROGUE",
	[1489] = "SHAMAN",
	[1490] = "WARLOCK",
	[1491] = "WARRIOR",
}

local SOUND_ID_TO_KIT = {
	[8959] = "raidwarning",
	[8960] = "readycheck",
	[12889] = "alarm",
	[3175] = "ping",
}

local GLOW_MAP = {
	Pixel = "pixel",
	ACShine = "autocast",
	Proc = "proc",
	buttonOverlay = "border",
}

local GROW_MAP = {
	RIGHT = "RIGHT",
	LEFT = "LEFT",
	UP = "UP",
	DOWN = "DOWN",
	HORIZONTAL = "CENTER_H",
	VERTICAL = "CENTER_V",
	GRID = "GRID",
}

local DISPEL_ORDER = {
	{ "magic", "Magic" },
	{ "curse", "Curse" },
	{ "disease", "Disease" },
	{ "poison", "Poison" },
}

local SUPPORTED_UNITS = { player = true, target = true, focus = true, pet = true }
local POWER_OPS = { ["<"] = "<=", ["<="] = "<=", [">"] = ">=", [">="] = ">=" }

local function getLib(name)
	local ls = _G.LibStub
	if type(ls) ~= "table" and type(ls) ~= "function" then return nil end
	local ok, lib = pcall(ls, name, true)
	return ok and lib or nil
end

local function trimCompact(str)
	if type(str) ~= "string" then return "" end
	return (str:gsub("%s+", ""))
end

local function clamp(v, lo, hi)
	v = tonumber(v) or lo
	return max(lo, min(hi, v))
end

local function copyColor(c)
	if type(c) ~= "table" then return nil end
	local r, g, b = tonumber(c[1]), tonumber(c[2]), tonumber(c[3])
	if not (r and g and b) then return nil end
	local a = tonumber(c[4]) or 1
	return { clamp(r, 0, 1), clamp(g, 0, 1), clamp(b, 0, 1), clamp(a, 0, 1) }
end

local function slugify(s)
	s = tostring(s or ""):lower():gsub("[^a-z0-9]+", "_"):gsub("^_+", ""):gsub("_+$", "")
	if s == "" then s = "group" end
	return s:sub(1, 32)
end

local function firstFromList(tbl)
	if type(tbl) ~= "table" then return nil, false end
	local keys = {}
	for k in pairs(tbl) do
		if type(k) == "number" then keys[#keys + 1] = k end
	end
	table.sort(keys)
	for _, k in ipairs(keys) do
		local v = tbl[k]
		local s = type(v) == "number" and tostring(v) or (type(v) == "string" and v:match("^%s*(.-)%s*$") or nil)
		if s and s ~= "" then
			return s, (tonumber(s) ~= nil)
		end
	end
	return nil, false
end

local function extractSpellQuery(q)
	if type(q) == "number" then
		return tostring(q), true
	elseif type(q) == "string" then
		local trimmed = q:match("^%s*(.-)%s*$") or ""
		if trimmed ~= "" then
			return trimmed, (tonumber(trimmed) ~= nil)
		end
	end
	return nil, false
end

local function sanitizeText(txt, warnings)
	if type(txt) ~= "string" or txt == "" then return "%p" end
	if txt:find("%c", 1, true) then
		warnings.customLua = warnings.customLua + 1
		return "%p"
	end
	return txt:sub(1, 64)
end

local function mapUnit(unit, warnings)
	if type(unit) ~= "string" or unit == "" then return "player" end
	local u = unit:lower()
	if SUPPORTED_UNITS[u] then return u end
	warnings.unsupportedUnits = warnings.unsupportedUnits + 1
	return "player"
end

local function decompressPayload(decoded)
	if type(C_EncodingUtil) == "table"
		and type(C_EncodingUtil.DecompressString) == "function"
		and type(Enum) == "table"
		and type(Enum.CompressionMethod) == "table"
		and type(Enum.CompressionMethod.Deflate) == "number" then
		local ok, res = pcall(C_EncodingUtil.DecompressString, decoded, Enum.CompressionMethod.Deflate)
		if ok and type(res) == "string" and res ~= "" then
			return res
		end
	end
	local ld = getLib("LibDeflate")
	if ld and type(ld.DecompressDeflate) == "function" then
		local ok, res = pcall(ld.DecompressDeflate, ld, decoded)
		if ok and type(res) == "string" and res ~= "" then
			return res
		end
	end
	return nil
end

--- Check whether a string looks like a WeakAuras/EverAuras/ForeverAuras export.
function WAI.IsWAString(str)
	local s = trimCompact(str)
	if s == "" or s:sub(1, 5) == "!AR1:" then return false end
	if s:match("^!WA:%d+!") then return true end
	if s:sub(1, 4) ~= "!WA:" and s:match("^![A-Za-z0-9%(%)]+$") then return true end
	return false
end

--- Decode and deserialize a WeakAuras (!WA:2! or legacy !) string without evaluating Lua code.
function WAI.DecodeString(str)
	local s = trimCompact(str)
	local errInvalid = LA("Unsupported or damaged WeakAuras / EverAuras string.")
	if s == "" or #s > MAX_WA_LEN then
		return false, nil, nil, errInvalid
	end

	local encodeVersion, encoded
	local verStr, rest = s:match("^!WA:(%d+)!(.+)$")
	if verStr then
		encodeVersion = tonumber(verStr)
		encoded = rest
	elseif s:sub(1, 1) == "!" and s:sub(1, 5) ~= "!AR1:" and s:sub(1, 4) ~= "!WA:" then
		encodeVersion = 1
		encoded = s:sub(2)
	else
		return false, nil, nil, errInvalid
	end

	if not encodeVersion or encodeVersion < 1 or not encoded or encoded == "" then
		return false, nil, nil, errInvalid
	end

	local ld = getLib("LibDeflate")
	if not (ld and type(ld.DecodeForPrint) == "function") then
		return false, nil, nil, errInvalid
	end
	local okDec, decoded = pcall(ld.DecodeForPrint, ld, encoded)
	if not okDec or type(decoded) ~= "string" or decoded == "" then
		return false, nil, nil, errInvalid
	end

	local decompressed = decompressPayload(decoded)
	if type(decompressed) ~= "string" or decompressed == "" or #decompressed > MAX_DECOMPRESSED then
		return false, nil, nil, errInvalid
	end

	local okDes, tbl
	if encodeVersion >= 2 then
		local ls = getLib("LibSerialize")
		if not (ls and type(ls.Deserialize) == "function") then
			return false, nil, nil, errInvalid
		end
		okDes, tbl = ls:Deserialize(decompressed)
	else
		local as3 = getLib("AceSerializer-3.0")
		if not (as3 and type(as3.Deserialize) == "function") then
			return false, nil, nil, errInvalid
		end
		okDes, tbl = as3:Deserialize(decompressed)
	end

	if not okDes or type(tbl) ~= "table" or tbl.m ~= "d" or type(tbl.d) ~= "table" then
		return false, nil, nil, errInvalid
	end
	return true, tbl, encodeVersion
end

local function isForeverNode(node)
	if type(node) ~= "table" then return false end
	if type(node.internalVersion) == "number" and node.internalVersion >= 91
		and node.internalVersionM33kAuras ~= node.internalVersion then
		return true
	end
	if type(node.triggers) == "table" and type(node.triggers[1]) == "table"
		and type(node.triggers[1].trigger) == "table"
		and node.triggers[1].trigger.type == "secretAura" then
		return true
	end
	return false
end

local function detectSource(payload)
	if payload.isM33kAuras == true then return "EverAuras" end
	if isForeverNode(payload.d) then return "ForeverAuras" end
	if type(payload.c) == "table" then
		for _, child in ipairs(payload.c) do
			if isForeverNode(child) then return "ForeverAuras" end
		end
	end
	return "WeakAuras"
end

local function applyAuraTrigger(t, out, warnings)
	local trigType = t.type
	if trigType == "secretAura" then
		local showOn = t.secretShowOn
		if showOn == "showOnMissing" then
			out.trigger = "missing"
		elseif t.debuffType == "HARMFUL" then
			out.trigger = "debuff"
		else
			out.trigger = "buff"
		end
		if showOn == "showAlways" then out.mode = "always" end
		out.unit = mapUnit(t.unit, warnings)
		local filters = type(t.nativeFilters) == "table" and t.nativeFilters or {}
		out.onlyMine = (filters.PLAYER == true)
		if t.secretUseRankSpellIDs == true then
			local q = firstFromList(t.auraRankSpellIDs)
			if q then out.query = q; out.exactID = false end
		end
		if (not out.query or out.query == "") and t.secretUseSpellIDs == true then
			local q = firstFromList(t.auraspellids)
			if q then out.query = q; out.exactID = true end
		end
		if not out.query or out.query == "" then
			local q, isNum = firstFromList(t.auraRankSpellIDs)
			if not q then q, isNum = firstFromList(t.auraspellids) end
			if not q then q = firstFromList(t.auranames); isNum = false end
			out.query = q or ""
			out.exactID = isNum and (t.secretUseRankSpellIDs ~= true) or false
		end
		if t.secretUseStacks == true and tonumber(t.secretStacks) then
			out.minStacks = floor(clamp(t.secretStacks, 0, 20))
		end
		return
	end

	if trigType == "aura2" then
		local showOn = t.matchesShowOn
		if showOn == "showOnMissing" then
			out.trigger = "missing"
		elseif t.debuffType == "HARMFUL" then
			out.trigger = "debuff"
		else
			out.trigger = "buff"
		end
		if showOn == "showAlways" then out.mode = "always" end
		out.unit = mapUnit(t.unit, warnings)
		out.onlyMine = (t.ownOnly == true)
		if t.useExactSpellId and firstFromList(t.auraspellids) then
			out.query = firstFromList(t.auraspellids)
			out.exactID = true
		elseif t.useName and firstFromList(t.auranames) then
			out.query = firstFromList(t.auranames)
			out.exactID = false
		else
			local nm = firstFromList(t.auranames)
			local id = firstFromList(t.auraspellids)
			if nm then
				out.query = nm; out.exactID = false
			elseif id then
				out.query = id; out.exactID = true
			end
		end
		if t.useStacks and tonumber(t.stacks) then
			out.minStacks = floor(clamp(t.stacks, 0, 20))
		end
		if t.use_debuffClass and type(t.debuffClass) == "table" then
			local single = type(t.debuffClass.single) == "string" and t.debuffClass.single:lower() or nil
			for _, pair in ipairs(DISPEL_ORDER) do
				if t.debuffClass[pair[1]] == true or single == pair[1] then
					out.dispelType = pair[2]
					break
				end
			end
		end
		out.stealable = (t.isStealable == true)
		out.bossOnly = (t.isBossDebuff == true)
		return
	end

	-- Legacy WA1 "aura" trigger
	if t.showOnMissing or t.matchesShowOn == "showOnMissing" then
		out.trigger = "missing"
	elseif t.debuffType == "HARMFUL" then
		out.trigger = "debuff"
	else
		out.trigger = "buff"
	end
	out.unit = mapUnit(t.unit, warnings)
	out.onlyMine = (t.ownOnly == true)
	local q, ex = extractSpellQuery(t.spellName or t.name)
	if not q then q = firstFromList(t.names); ex = false end
	if not q then q = firstFromList(t.spellIds); ex = true end
	out.query = q or ""
	out.exactID = (t.use_exact_spellName == true) or ex
end

local function applyStatusTrigger(t, rawName, out, warnings)
	local ev = tostring(t.event or "")
	if ev == "Cooldown Progress (Spell)" or ev == "Cooldown Ready (Spell)" or ev == "Charges Changed" then
		out.trigger = (ev == "Cooldown Ready (Spell)" or t.genericShowOn == "showOnReady") and "available" or "cooldown"
		local q, isNum = extractSpellQuery(t.spellName)
		out.query = q or ""
		out.exactID = (t.use_exact_spellName == true) or isNum
	elseif ev == "Cooldown Progress (Item)" or ev == "Cooldown Ready (Item)" then
		out.trigger = "item_cd"
		local itemNum = tonumber(t.itemName) or tonumber(t.itemId) or 0
		out.itemID = floor(max(0, itemNum))
		out.query = tostring(t.itemName or t.itemId or "")
	elseif ev == "Action Usable" then
		out.trigger = "usable"
		local q, isNum = extractSpellQuery(t.spellName)
		out.query = q or ""
		out.exactID = (t.use_exact_spellName == true) or isNum
		out.rangeCheck = (t.use_range == true or t.use_targetRequired == true)
	elseif ev == "Spell Activation Overlay" then
		out.trigger = "proc"
		local q, isNum = extractSpellQuery(t.spellName)
		out.query = q or ""
		out.exactID = (t.use_exact_spellName == true) or isNum
	elseif ev == "Power" then
		out.trigger = "power"
		out.unit = mapUnit(t.unit, warnings)
		out.powerType = floor(clamp(t.use_powertype and tonumber(t.powertype) or tonumber(t.powertype) or 0, 0, 3))
		if t.use_percentpower and tonumber(t.percentpower) then
			out.powerGate = POWER_OPS[t.percentpower_operator] or "<="
			out.powerThreshold = clamp(t.percentpower, 1, 100)
		else
			out.powerGate = ">="
			out.powerThreshold = 1
		end
	elseif ev == "Health" then
		out.trigger = "health"
		out.unit = mapUnit(t.unit, warnings)
		if t.use_percenthealth and tonumber(t.percenthealth) then
			out.healthGate = POWER_OPS[t.percenthealth_operator] or "<="
			out.healthThreshold = clamp(t.percenthealth, 1, 100)
		else
			out.healthGate = "<="
			out.healthThreshold = 35
		end
	elseif ev == "Stance/Form/Aura" then
		out.trigger = "buff"
		local formIdx = type(t.form) == "table" and tonumber(t.form.single) or 0
		if formIdx and formIdx > 0 then out.stanceOnly = floor(clamp(formIdx, 0, 6)) end
		out.query = rawName or ""
	else
		warnings.unsupportedTriggers = warnings.unsupportedTriggers + 1
		out.trigger = "buff"
		local q = extractSpellQuery(t.spellName or t.itemName)
		out.query = q or rawName or ""
	end
end

local function applyTriggers(raw, out, warnings)
	local list = {}
	if type(raw.triggers) == "table" then
		for idx, entry in ipairs(raw.triggers) do
			if type(entry) == "table" and type(entry.trigger) == "table" then
				list[#list + 1] = { idx = idx, t = entry.trigger }
			end
		end
	elseif type(raw.trigger) == "table" then
		list[1] = { idx = 1, t = raw.trigger }
	end

	local primary = list[1] and list[1].t
	for i = 2, #list do
		if list[i].t.type == "custom" then
			warnings.customLua = warnings.customLua + 1
		end
	end

	if not primary then
		warnings.unsupportedTriggers = warnings.unsupportedTriggers + 1
		out.trigger = "buff"
		out.query = out.name
		return
	end

	local tt = primary.type
	if tt == "secretAura" or tt == "aura2" or tt == "aura" then
		applyAuraTrigger(primary, out, warnings)
	elseif tt == "status" or tt == "event" then
		applyStatusTrigger(primary, out.name, out, warnings)
	elseif tt == "custom" then
		warnings.customLua = warnings.customLua + 1
		warnings.unsupportedTriggers = warnings.unsupportedTriggers + 1
		out.trigger = "buff"
		out.query = out.name
	else
		warnings.unsupportedTriggers = warnings.unsupportedTriggers + 1
		out.trigger = "buff"
		out.query = out.name
	end
end

local function applySubRegionsAndActions(raw, out, warnings)
	if type(raw.subRegions) == "table" then
		for _, sr in ipairs(raw.subRegions) do
			if type(sr) == "table" then
				if sr.type == "subglow" and sr.glow == true then
					out.glow = true
					out.glowStyle = GLOW_MAP[sr.glowType] or out.glowStyle or "border"
					if sr.useGlowColor then
						local gc = copyColor(sr.glowColor)
						if gc then out.glowColor = gc end
					end
				elseif sr.type == "subtext" and type(sr.text_text) == "string" then
					local clean = sanitizeText(sr.text_text, warnings)
					if out.display == "text" and (not out.textFormat or out.textFormat == "%p") then
						out.textFormat = clean
						if tonumber(sr.text_fontSize) then
							out.fontSize = floor(clamp(sr.text_fontSize, 9, 36))
						end
					end
				end
			end
		end
	end

	local actions = type(raw.actions) == "table" and raw.actions or nil
	if not actions then return end
	for _, key in ipairs({ "init", "start", "finish" }) do
		local phase = actions[key]
		if type(phase) == "table" then
			if phase.do_custom == true then
				warnings.customLua = warnings.customLua + 1
			end
			if phase.do_message == true and phase.message_type == "CUSTOM" then
				warnings.customLua = warnings.customLua + 1
			end
		end
	end
	local st = type(actions.start) == "table" and actions.start or nil
	if not st then return end
	if st.do_glow == true then
		out.glow = true
		out.glowStyle = GLOW_MAP[st.glow_type] or out.glowStyle or "border"
	end
	if st.do_sound == true then
		out.sound = true
		local sid = tonumber(st.sound) or tonumber(st.sound_kit_id)
		out.soundKit = (sid and SOUND_ID_TO_KIT[sid]) or "default"
	end
end

local function checkHasCustom(chk)
	if type(chk) ~= "table" then return false end
	if chk.variable == "customcheck" then return true end
	if type(chk.checks) == "table" then
		for _, sub in ipairs(chk.checks) do
			if checkHasCustom(sub) then return true end
		end
	end
	return false
end

local function applyConditions(raw, out, warnings)
	if type(raw.conditions) ~= "table" then return end
	for _, cond in ipairs(raw.conditions) do
		if type(cond) == "table" then
			local chk = cond.check
			if checkHasCustom(chk) then
				warnings.customLua = warnings.customLua + 1
			end
			if type(chk) == "table" and (chk.variable == "expirationTime" or chk.variable == "remaining"
				or chk.variable == "faAuraRemaining") and (chk.op == "<=" or chk.op == "<") then
				local val = tonumber(chk.value)
				if val and val > 0 then
					out.pandemic = clamp(val, 0, 30)
				end
			end
			if type(cond.changes) == "table" then
				for _, chg in ipairs(cond.changes) do
					if type(chg) == "table" then
						if chg.property == "customcode" then
							warnings.customLua = warnings.customLua + 1
						elseif (chg.property == "color" or chg.property == "barColor" or chg.property == "foregroundColor")
							and out.pandemic and out.pandemic > 0 then
							local pc = copyColor(chg.value)
							if pc then out.pandemicColor = pc end
						elseif chg.property == "glow" and chg.value == true then
							out.glow = true
						end
					end
				end
			end
		end
	end
end

local INSTANCE_RAID = { ten = true, twenty = true, twentyfive = true, fortyman = true, flexible = true, raid = true }
local INSTANCE_PVP = { pvp = true, arena = true, ratedpvp = true, ratedarena = true }

local function mapInstanceBucket(key)
	if key == "party" then return "party" end
	if INSTANCE_RAID[key] then return "raid" end
	if INSTANCE_PVP[key] then return "pvp" end
	return nil
end

local function applyLoad(raw, out)
	local load = type(raw.load) == "table" and raw.load or nil
	if not load then return end
	if load.use_never == true then out.enabled = false end
	if load.use_combat == true then
		out.combatOnly = true
	elseif load.use_combat == false then
		out.outOfCombatOnly = true
	end

	if load.use_class == true and type(load.class) == "table" and type(load.class.single) == "string" then
		out.classOnly = load.class.single:upper()
	elseif load.use_class == false and type(load.class) == "table" and type(load.class.multi) == "table" then
		for cls, on in pairs(load.class.multi) do
			if on == true and type(cls) == "string" then
				out.classOnly = cls:upper()
				break
			end
		end
	end

	if not out.classOnly and load.use_class_and_spec ~= nil and type(load.class_and_spec) == "table" then
		local cas = load.class_and_spec
		local specNum = tonumber(cas.single)
		if specNum and FOREVER_SPEC_CLASS[specNum] then
			out.classOnly = FOREVER_SPEC_CLASS[specNum]
		elseif type(cas.multi) == "table" then
			for id, on in pairs(cas.multi) do
				local cls = on == true and FOREVER_SPEC_CLASS[tonumber(id) or -1]
				if cls then out.classOnly = cls; break end
			end
		end
	end

	local instTbl = (load.use_size ~= nil and type(load.size) == "table" and load.size)
		or (load.use_instance_type ~= nil and type(load.instance_type) == "table" and load.instance_type)
	if instTbl then
		if type(instTbl.single) == "string" then
			out.instanceOnly = mapInstanceBucket(instTbl.single:lower()) or "any"
		elseif type(instTbl.multi) == "table" then
			local picked
			for k, on in pairs(instTbl.multi) do
				if on == true and type(k) == "string" then
					local b = mapInstanceBucket(k:lower())
					if b then
						if not picked then picked = b
						elseif picked ~= b then picked = "any"; break end
					end
				end
			end
			if picked then out.instanceOnly = picked end
		end
	end

	local stanceTbl = (load.use_stance ~= nil and type(load.stance) == "table" and load.stance)
		or (load.use_form ~= nil and type(load.form) == "table" and load.form)
	if stanceTbl then
		local idx = tonumber(stanceTbl.single)
		if idx and idx > 0 then out.stanceOnly = floor(clamp(idx, 0, 6)) end
	end

	if load.use_talent ~= nil and type(load.talent) == "table" then
		local tid = tonumber(load.talent.single)
		if tid and tid > 100 then out.talentSpellID = floor(tid) end
	end
end

local function translateLeaf(raw, groupID, warnings)
	local rt = tostring(raw.regionType or "icon")
	local name = type(raw.id) == "string" and raw.id ~= "" and raw.id or LA("New Aura")
	local out = {
		name = name,
		enabled = true,
		query = "",
		exactID = false,
		trigger = "buff",
		unit = "player",
		onlyMine = false,
		display = "icon",
		size = clamp(tonumber(raw.width) or tonumber(raw.height) or 36, 16, 96),
		width = clamp(tonumber(raw.width) or 170, 60, 420),
		height = clamp(tonumber(raw.height) or 20, 10, 60),
		showIcon = true,
		glow = false,
		sound = false,
		group = groupID or "",
	}

	if rt == "icon" then
		out.display = "icon"
		out.color = copyColor(raw.color)
	elseif rt == "aurabar" then
		out.display = "bar"
		out.showIcon = (raw.icon ~= false)
		out.barReverse = (raw.inverse == true)
		out.color = copyColor(raw.barColor) or copyColor(raw.color)
		out.bgColor = copyColor(raw.backgroundColor)
	elseif rt == "text" then
		out.display = "text"
		out.textFormat = sanitizeText(raw.displayText, warnings)
		out.fontSize = floor(clamp(raw.fontSize or 14, 9, 36))
		out.color = copyColor(raw.color)
	elseif rt == "progresstexture" then
		out.display = "progresstexture"
		out.color = copyColor(raw.foregroundColor) or copyColor(raw.color)
	elseif rt == "texture" then
		out.display = "overlay"
		out.color = copyColor(raw.color)
	else
		warnings.unsupportedRegions = warnings.unsupportedRegions + 1
		out.display = "icon"
		out.color = copyColor(raw.color)
	end

	applyTriggers(raw, out, warnings)
	applySubRegionsAndActions(raw, out, warnings)
	applyConditions(raw, out, warnings)
	applyLoad(raw, out)

	if (not out.query or out.query == "") and (not out.itemID or out.itemID == 0) then
		out.query = out.name
	end
	return out
end

local function translateGroup(raw)
	local name = type(raw.id) == "string" and raw.id ~= "" and raw.id or "Imported Group"
	local isDyn = (raw.regionType == "dynamicgroup")
	return {
		id = "grp_wa_" .. slugify(name),
		name = name,
		grow = GROW_MAP[raw.grow] or "RIGHT",
		spacing = clamp(tonumber(raw.space or raw.rowSpace) or 6, 0, 48),
		gridCols = floor(clamp(tonumber(raw.gridWidth) or 4, 1, 12)),
		collapse = isDyn,
		pos = {
			type(raw.selfPoint) == "string" and raw.selfPoint or "CENTER",
			type(raw.anchorPoint) == "string" and raw.anchorPoint or "CENTER",
			tonumber(raw.xOffset) or 0,
			tonumber(raw.yOffset) or 0,
		},
	}
end

--- Translate a decoded WeakAuras/EverAuras/ForeverAuras payload into normalized groups + items.
function WAI.Translate(payload)
	if type(payload) ~= "table" or type(payload.d) ~= "table" then
		return nil, LA("Unsupported or damaged WeakAuras / EverAuras string.")
	end

	local warnings = {
		customLua = 0,
		unsupportedTriggers = 0,
		unsupportedUnits = 0,
		unsupportedRegions = 0,
		truncated = 0,
	}
	local groups = {}
	local items = {}
	local source = detectSource(payload)
	local d = payload.d

	if d.regionType == "group" or d.regionType == "dynamicgroup" then
		local rootGrp = translateGroup(d)
		groups[#groups + 1] = rootGrp

		local byId = {}
		local ordered = {}
		if type(payload.c) == "table" then
			for _, child in ipairs(payload.c) do
				if type(child) == "table" then
					if type(child.id) == "string" and child.id ~= "" then
						byId[child.id] = child
					end
					ordered[#ordered + 1] = child
				end
			end
		end

		local visited = {}
		local function walk(node, targetGroupID, depth)
			if depth > MAX_DEPTH or not node or visited[node] then return end
			visited[node] = true
			if #items >= MAX_ITEMS then
				warnings.truncated = warnings.truncated + 1
				return
			end
			if node.regionType == "group" or node.regionType == "dynamicgroup" then
				local grpID = targetGroupID
				if node ~= d and #groups < MAX_GROUPS then
					local sub = translateGroup(node)
					groups[#groups + 1] = sub
					grpID = sub.id
				end
				if type(node.controlledChildren) == "table" then
					for _, cid in ipairs(node.controlledChildren) do
						local child = byId[cid]
						if child then walk(child, grpID, depth + 1) end
					end
				end
			else
				items[#items + 1] = translateLeaf(node, targetGroupID, warnings)
			end
		end

		if type(d.controlledChildren) == "table" and #d.controlledChildren > 0 then
			walk(d, rootGrp.id, 0)
		end
		-- Fallback: pick up any orphan children present in c not listed in controlledChildren
		for _, child in ipairs(ordered) do
			if not visited[child] then
				walk(child, rootGrp.id, 1)
			end
		end
	else
		items[1] = translateLeaf(d, "", warnings)
	end

	if #items == 0 then
		return nil, LA("No importable auras found in string.")
	end

	return {
		groups = groups,
		items = items,
		source = source,
		warnings = warnings,
	}
end

--- Resolve or allocate an imported group without overwriting a differently named local group.
function WAI.ResolveGroup(AE, rawGrp, groupMap, createdGroups, defaults)
	if not (AE and type(rawGrp) == "table" and type(rawGrp.id) == "string" and rawGrp.id ~= "") then
		return
	end
	local norm = AE.NormalizeGroup(rawGrp)
	local existing = AE.GetGroup(norm.id)
	if not existing then
		local saved = AE.SaveGroup(norm)
		groupMap[rawGrp.id] = saved.id
		createdGroups[#createdGroups + 1] = saved.id
	elseif (defaults and defaults[norm.id]) or existing.name == norm.name then
		groupMap[rawGrp.id] = existing.id
	else
		norm.id = nil
		local saved = AE.SaveGroup(norm)
		groupMap[rawGrp.id] = saved.id
		createdGroups[#createdGroups + 1] = saved.id
	end
end

--- Decode, translate, and persist a WeakAuras/EverAuras/ForeverAuras import string into AuraEngine.
function WAI.Import(str)
	local AE = ns.AuraEngine
	if not AE then return false, nil, "engine_missing" end

	local okDec, payload, encodeVersion, decErr = WAI.DecodeString(str)
	if not okDec then
		return false, nil, decErr
	end

	local plan, transErr = WAI.Translate(payload)
	if not plan then
		return false, nil, transErr
	end

	local defaults = {}
	for _, g in ipairs(AE.DEFAULT_GROUPS or {}) do defaults[g.id] = true end

	local groupMap = {}
	local createdGroups = {}
	for _, g in ipairs(plan.groups) do
		WAI.ResolveGroup(AE, g, groupMap, createdGroups, defaults)
	end

	local itemIDs = {}
	for _, it in ipairs(plan.items) do
		if it.group ~= "" then
			it.group = groupMap[it.group] or it.group
			if not AE.GetGroup(it.group) then it.group = "" end
		end
		local saved = AE.SaveItem(it)
		if saved and saved.id then
			itemIDs[#itemIDs + 1] = saved.id
		end
	end

	return true, {
		count = #itemIDs,
		itemIDs = itemIDs,
		groupIDs = createdGroups,
		format = (encodeVersion >= 2) and "wa2" or "wa1",
		source = plan.source,
		warnings = plan.warnings,
	}
end
