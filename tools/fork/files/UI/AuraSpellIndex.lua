-- AzerothRoute Multi-Rank Spell Index & Passive Out-of-Combat Aura Learner for WoW Forever 16001 (GPL-3.0-only).
-- Indexes player C_SpellBook ranks and passively records readable spellIDs from out-of-combat UNIT_AURA
-- so queries by name or single Spell ID cover all ranks across localized clients.
local _, ns = ...

local SI = {}
ns.AuraSpellIndex = SI

local floor, sort = math.floor, table.sort
local MAX_LEARNED_NAMES = 250
local MAX_IDS_PER_NAME = 24
local spellbookMap -- [lowerName] = { name = displayName, ids = { [id]=true }, primaryID = id }

local function isSecret(v)
	return issecretvalue and issecretvalue(v) and true or false
end

local function plainStr(v)
	if isSecret(v) or type(v) ~= "string" or v == "" then return nil end
	return v
end

local function plainNum(v)
	if isSecret(v) or type(v) ~= "number" then return nil end
	return v
end

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

function SI.LearnedStore()
	local db = ns.DB and ns.DB()
	if type(db) ~= "table" then return nil end
	if type(db.auraLearned) ~= "table" then db.auraLearned = {} end
	return db.auraLearned
end

function SI.NameForID(spellID)
	local id = plainNum(tonumber(spellID))
	if not id then return nil end
	id = floor(id)
	local cs = rawget(_G, "C_Spell")
	if cs and type(cs.GetSpellName) == "function" then
		local ok, nm = pcall(cs.GetSpellName, id)
		if ok then
			local s = plainStr(nm)
			if s then return s end
		end
	end
	if cs and type(cs.GetSpellInfo) == "function" then
		local ok, info = pcall(cs.GetSpellInfo, id)
		if ok and type(info) == "table" then
			local s = plainStr(info.name)
			if s then return s end
		end
	end
	return nil
end

function SI.TextureFor(spellID)
	local id = plainNum(tonumber(spellID))
	if id then
		id = floor(id)
		local cs = rawget(_G, "C_Spell")
		if cs and type(cs.GetSpellTexture) == "function" then
			local ok, tex = pcall(cs.GetSpellTexture, id)
			if ok and plainNum(tex) then return tex end
			if ok and plainStr(tex) then return tex end
		end
		if cs and type(cs.GetSpellInfo) == "function" then
			local ok, info = pcall(cs.GetSpellInfo, id)
			if ok and type(info) == "table" and info.iconID and not isSecret(info.iconID) then
				return info.iconID
			end
		end
	end
	return 134400
end

function SI.RefreshSpellbook()
	local csb = rawget(_G, "C_SpellBook")
	if not (csb and type(csb.GetNumSpellBookSkillLines) == "function"
		and type(csb.GetSpellBookSkillLineInfo) == "function"
		and type(csb.GetSpellBookItemInfo) == "function") then
		spellbookMap = spellbookMap or {}
		return spellbookMap
	end

	local map = {}
	local en = rawget(_G, "Enum")
	local bank = (en and en.SpellBookSpellBank and type(en.SpellBookSpellBank.Player) == "number")
		and en.SpellBookSpellBank.Player or 0
	local it = en and en.SpellBookItemType
	local spellEnum = (it and type(it.Spell) == "number") and it.Spell or 1
	local futureEnum = (it and type(it.FutureSpell) == "number") and it.FutureSpell or 2

	local okLines, numLines = pcall(csb.GetNumSpellBookSkillLines)
	numLines = okLines and plainNum(numLines) or 0
	for i = 1, numLines do
		local okLine, line = pcall(csb.GetSpellBookSkillLineInfo, i)
		if okLine and type(line) == "table" then
			local offset = plainNum(line.itemIndexOffset) or 0
			local count = plainNum(line.numSpellBookItems) or 0
			for j = offset + 1, offset + count do
				local okInfo, info = pcall(csb.GetSpellBookItemInfo, j, bank)
				if okInfo and type(info) == "table" then
					local passive = info.isPassive == true
					local offspec = info.isOffSpec == true
					local itemType = plainNum(info.itemType)
					if not passive and not offspec and (itemType == spellEnum or itemType == futureEnum) then
						local id = plainNum(info.spellID)
						local name = plainStr(info.name)
						if id and name then
							id = floor(id)
							local key = name:lower()
							local entry = map[key]
							if not entry then
								entry = { name = name, ids = {}, primaryID = id }
								map[key] = entry
							end
							entry.ids[id] = true
							if id > entry.primaryID then entry.primaryID = id end
						end
					end
				end
			end
		end
	end

	spellbookMap = map
	return spellbookMap
end

local function countMap(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

function SI.LearnFromUnit(unit)
	if inCombat() or type(unit) ~= "string" or unit == "" then return false end
	local ca = rawget(_G, "C_UnitAuras")
	if not (ca and type(ca.GetAuraDataByIndex) == "function") then return false end
	local learned = SI.LearnedStore()
	if not learned then return false end

	local changed = false
	for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
		for idx = 1, 40 do
			local ok, data = pcall(ca.GetAuraDataByIndex, unit, idx, filter)
			if not ok or type(data) ~= "table" then break end
			local id = plainNum(data.spellId)
			local name = plainStr(data.name)
			if id and name then
				id = floor(id)
				local key = name:lower()
				local bucket = learned[key]
				if type(bucket) ~= "table" then
					if countMap(learned) < MAX_LEARNED_NAMES then
						bucket = { name = name, ids = {} }
						learned[key] = bucket
					end
				end
				if bucket and type(bucket.ids) == "table" and not bucket.ids[id] and countMap(bucket.ids) < MAX_IDS_PER_NAME then
					bucket.ids[id] = true
					if not bucket.name then bucket.name = name end
					changed = true
				end
			end
		end
	end
	return changed
end

-- Resolves a spell name or numeric Spell ID into all known ranks unless exactIDOnly is true.
function SI.Resolve(query, exactIDOnly)
	if not spellbookMap then SI.RefreshSpellbook() end

	local idSet = {}
	local displayName
	local primaryID
	local trimmed = type(query) == "string" and query:match("^%s*(.-)%s*$") or query
	local numID = plainNum(tonumber(trimmed))

	if numID then
		numID = floor(numID)
		idSet[numID] = true
		primaryID = numID
		displayName = SI.NameForID(numID)
		if not exactIDOnly and displayName then
			local sub = SI.Resolve(displayName, false)
			for k in pairs(sub.idSet) do idSet[k] = true end
			if sub.primaryID and sub.primaryID > primaryID then primaryID = sub.primaryID end
		end
	elseif type(trimmed) == "string" and trimmed ~= "" then
		local key = trimmed:lower()
		local sb = spellbookMap and spellbookMap[key]
		if sb then
			displayName = sb.name
			primaryID = sb.primaryID
			for id in pairs(sb.ids) do idSet[id] = true end
		end

		local learned = SI.LearnedStore()
		local lb = learned and learned[key]
		if type(lb) == "table" and type(lb.ids) == "table" then
			displayName = displayName or plainStr(lb.name)
			for id in pairs(lb.ids) do
				local pid = plainNum(id)
				if pid then
					idSet[floor(pid)] = true
					if not primaryID or pid > primaryID then primaryID = floor(pid) end
				end
			end
		end

		local cs = rawget(_G, "C_Spell")
		if cs and type(cs.GetSpellInfo) == "function" then
			local ok, info = pcall(cs.GetSpellInfo, trimmed)
			if ok and type(info) == "table" then
				local id = plainNum(info.spellID)
				if id then
					id = floor(id)
					local isPassive = type(cs.IsSpellPassive) == "function" and cs.IsSpellPassive(id) == true
					if not isPassive then
						idSet[id] = true
						displayName = displayName or plainStr(info.name)
						primaryID = primaryID or id
					end
				end
			end
		end
	end

	local ids = {}
	for id in pairs(idSet) do ids[#ids + 1] = id end
	sort(ids)
	if not primaryID and #ids > 0 then primaryID = ids[#ids] end

	return {
		ids = ids,
		idSet = idSet,
		name = displayName or (type(trimmed) == "string" and trimmed ~= "" and trimmed) or (primaryID and tostring(primaryID)) or "",
		primaryID = primaryID,
		icon = SI.TextureFor(primaryID),
	}
end

function SI.SearchKnown(filterText, maxResults)
	if not spellbookMap then SI.RefreshSpellbook() end
	local q = type(filterText) == "string" and filterText:match("^%s*(.-)%s*$"):lower() or ""
	local limit = maxResults or 30
	local byKey = {}

	local function addBucket(key, displayName, idTbl, prefID)
		if q ~= "" and not key:find(q, 1, true) then return end
		local rec = byKey[key]
		if not rec then
			rec = { key = key, name = displayName or key, ids = {}, primaryID = prefID }
			byKey[key] = rec
		end
		for id in pairs(idTbl or {}) do
			local pid = plainNum(id)
			if pid then
				pid = floor(pid)
				rec.ids[pid] = true
				if not rec.primaryID or pid > rec.primaryID then rec.primaryID = pid end
			end
		end
	end

	for key, sb in pairs(spellbookMap or {}) do
		addBucket(key, sb.name, sb.ids, sb.primaryID)
	end
	local learned = SI.LearnedStore()
	if learned then
		for key, lb in pairs(learned) do
			if type(lb) == "table" then
				addBucket(key, plainStr(lb.name) or key, lb.ids, nil)
			end
		end
	end

	local list = {}
	for _, rec in pairs(byKey) do
		local ranks = countMap(rec.ids)
		if ranks > 0 and rec.primaryID then
			list[#list + 1] = {
				name = rec.name,
				spellID = rec.primaryID,
				icon = SI.TextureFor(rec.primaryID),
				ranks = ranks,
				startsWith = q ~= "" and rec.key:sub(1, #q) == q or false,
			}
		end
	end
	sort(list, function(a, b)
		if a.startsWith ~= b.startsWith then return a.startsWith end
		return a.name < b.name
	end)
	while #list > limit do list[#list] = nil end
	return list
end

local function onEvent(event, arg1)
	if event == "PLAYER_ENTERING_WORLD" or event == "SPELLS_CHANGED" or event == "PLAYER_TALENT_UPDATE" then
		SI.RefreshSpellbook()
		if ns.Fire then ns.Fire("AURASPELLINDEX_UPDATED") end
	elseif event == "UNIT_AURA" then
		if arg1 == "player" or arg1 == "target" then
			if SI.LearnFromUnit(arg1) and ns.Fire then
				ns.Fire("AURASPELLINDEX_UPDATED")
			end
		end
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "UNIT_AURA" }) do
		ns.RegisterEvent(ev, onEvent)
	end
end
