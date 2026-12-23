-- AuraSpellIndex.lua: Safe OOC spellbook, Forever DB2 catalog, and aura-learned multi-rank spell resolver.
-- Resolves spell names into all known/learned/Forever spell IDs for auras without touching secret values in combat.

local _, ns = ...

local SI = {}
ns.AuraSpellIndex = SI

local function CC() return ns.CombatCore end

-- Session indexes built out-of-combat from spellbook, AuraGameData, and SavedVariables learned cache
local bookByName = {}     -- [lowerName] = { [spellID] = true }
local bookNames = {}      -- [lowerName] = canonicalName
local bookIDToName = {}   -- [spellID] = canonicalName
local bookFuture = {}     -- [spellID] = true: a rank the book shows before it is learned
local gameByName = {}     -- [lowerName] = { [spellID] = true }
local gameNames = {}      -- [lowerName] = canonicalName
local gameIDToName = {}   -- [spellID] = canonicalName
local gameReady = false

local function cleanKey(name)
	if type(name) ~= "string" then return nil end
	local s = name:gsub("%s*%b()", "")
	s = s:match("^%s*(.-)%s*$")
	if not s or s == "" then return nil end
	return s:lower(), s
end

local function isSecret(val)
	local cc = CC()
	if cc and cc.IsSecret then return cc.IsSecret(val) end
	if _G.issecretvalue then return _G.issecretvalue(val) end
	return false
end

local function playerClassToken()
	if type(UnitClass) == "function" then
		local _, token = UnitClass("player")
		if type(token) == "string" and token ~= "" then return token end
	end
	return nil
end

local function ensureGameHydrated()
	if gameReady then return end
	local gd = ns.AuraGameData
	if type(gd) ~= "table" or type(gd.byClass) ~= "table" then return end
	gameReady = true

	for _, list in pairs(gd.byClass) do
		if type(list) == "table" then
			for _, entry in ipairs(list) do
				local flags = tonumber(entry.flags) or 0
				local allPassive = (flags % 2) == 1
				if not allPassive and type(entry.name) == "string" and type(entry.ranks) == "table" then
					local lk, canon = cleanKey(entry.name)
					if lk then
						gameNames[lk] = gameNames[lk] or canon
						gameByName[lk] = gameByName[lk] or {}
						for _, sid in ipairs(entry.ranks) do
							if type(sid) == "number" and sid > 0 then
								gameByName[lk][sid] = true
								gameIDToName[sid] = gameIDToName[sid] or canon
							end
						end
					end
				end
			end
		end
	end

	if type(gd.spells) == "table" then
		for sid, row in pairs(gd.spells) do
			if type(sid) == "number" and sid > 0 and type(row) == "table" then
				local flags = tonumber(row[10]) or 0
				if (flags % 2) == 0 and type(row[2]) == "string" then
					local lk, canon = cleanKey(row[2])
					if lk then
						gameNames[lk] = gameNames[lk] or canon
						gameByName[lk] = gameByName[lk] or {}
						gameByName[lk][sid] = true
						gameIDToName[sid] = gameIDToName[sid] or canon
					end
				end
			end
		end
	end
end

function SI.LearnedStore()
	if ns.Get then
		local tbl = ns.Get("auraStudio.learned")
		if type(tbl) == "table" then return tbl end
	end
	SI._fallbackLearned = SI._fallbackLearned or {}
	return SI._fallbackLearned
end

function SI.NameForID(spellID)
	local id = tonumber(spellID)
	if not id or id <= 0 or isSecret(id) then return nil end
	ensureGameHydrated()

	if C_Spell and C_Spell.GetSpellName then
		local n = C_Spell.GetSpellName(id)
		if not isSecret(n) and type(n) == "string" and n ~= "" then return n end
	end
	if C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(id)
		if type(info) == "table" and not isSecret(info.name) and type(info.name) == "string" and info.name ~= "" then
			return info.name
		end
	end
	if type(GetSpellInfo) == "function" then
		local n = GetSpellInfo(id)
		if not isSecret(n) and type(n) == "string" and n ~= "" then return n end
	end
	if bookIDToName[id] then return bookIDToName[id] end
	if gameIDToName[id] then return gameIDToName[id] end
	local gd = ns.AuraGameData
	local row = gd and gd.spells and gd.spells[id]
	return row and row[2] or nil
end

-- The client's own name, in its language, for a spell the Forever catalogue names in English; else nil.
function SI.LocalName(englishName)
	if type(englishName) ~= "string" then return nil end
	ensureGameHydrated()
	local set = gameByName[englishName:lower()]
	if not set then return nil end
	local first
	for id in pairs(set) do
		if not first or id < first then first = id end
	end
	return first and SI.NameForID(first)
end

function SI.TextureFor(spellID)
	local id = tonumber(spellID)
	if not id or id <= 0 or isSecret(id) then return 134400 end
	if C_Spell and C_Spell.GetSpellTexture then
		local tex = C_Spell.GetSpellTexture(id)
		if not isSecret(tex) and tex and tex ~= 0 then return tex end
	end
	if type(GetSpellTexture) == "function" then
		local tex = GetSpellTexture(id)
		if not isSecret(tex) and tex and tex ~= 0 then return tex end
	end
	if type(GetSpellInfo) == "function" then
		local _, _, icon = GetSpellInfo(id)
		if not isSecret(icon) and icon and icon ~= 0 then return icon end
	end
	local gd = ns.AuraGameData
	local row = gd and gd.spells and gd.spells[id]
	if row and row[3] and row[3] ~= 0 then return row[3] end
	return 134400
end

-- Returns Forever DB2 metadata table for a spellID, or nil when absent.
function SI.MetaFor(spellID)
	local id = tonumber(spellID)
	if not id or id <= 0 or isSecret(id) then return nil end
	local gd = ns.AuraGameData
	local row = gd and gd.spells and gd.spells[id]
	if type(row) ~= "table" then return nil end
	local flags = tonumber(row[10]) or 0
	local isPassive = (flags % 2) == 1
	local isTalent = (math.floor(flags / 2) % 2) == 1
	local isProc = (math.floor(flags / 4) % 2) == 1
	return {
		class = row[1],
		name = row[2],
		icon = row[3],
		cat = row[4],
		dur = row[5],
		cd = row[6],
		stacks = row[7],
		dispel = row[8],
		spec = row[9],
		flags = flags,
		isPassive = isPassive,
		isTalent = isTalent,
		isProc = isProc,
	}
end

local function isSpellPassive(spellID)
	if not spellID or spellID <= 0 then return false end
	if C_Spell and C_Spell.IsSpellPassive then
		local ok, res = pcall(C_Spell.IsSpellPassive, spellID)
		if ok and not isSecret(res) and res then return true end
	end
	if type(IsPassiveSpell) == "function" then
		local ok, res = pcall(IsPassiveSpell, spellID)
		if ok and not isSecret(res) and res then return true end
	end
	return false
end

local function addBookSpell(spellID, rawName, isFuture)
	if not spellID or spellID <= 0 or isSecret(spellID) then return end
	if isSpellPassive(spellID) then return end
	local name = (not isSecret(rawName) and type(rawName) == "string" and rawName ~= "") and rawName or SI.NameForID(spellID)
	local lk, canon = cleanKey(name)
	if not lk then return end
	bookByName[lk] = bookByName[lk] or {}
	bookByName[lk][spellID] = true
	bookNames[lk] = bookNames[lk] or canon
	bookIDToName[spellID] = canon
	bookFuture[spellID] = isFuture and true or nil
end

local function directKnown(id)
	if not id or id <= 0 then return false end
	if type(IsPlayerSpell) == "function" then
		local ok, res = pcall(IsPlayerSpell, id)
		if ok and not isSecret(res) and res == true then return true end
	end
	if type(IsSpellKnown) == "function" then
		local ok, res = pcall(IsSpellKnown, id)
		if ok and not isSecret(res) and res == true then return true end
		local okPet, resPet = pcall(IsSpellKnown, id, true)
		if okPet and not isSecret(resPet) and resPet == true then return true end
	end
	if C_SpellBook and type(C_SpellBook.IsSpellKnown) == "function" then
		local ok, res = pcall(C_SpellBook.IsSpellKnown, id)
		if ok and not isSecret(res) and res == true then return true end
	end
	if not bookFuture[id] and C_SpellBook and type(C_SpellBook.IsSpellInSpellBook) == "function" then
		local ok, res = pcall(C_SpellBook.IsSpellInSpellBook, id)
		if ok and not isSecret(res) and res == true then return true end
	end
	return false
end

function SI.RefreshSpellbook(silent)
	if InCombatLockdown and InCombatLockdown() then return false end
	ensureGameHydrated()
	bookByName = {}
	bookNames = {}
	bookIDToName = {}
	bookFuture = {}

	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookItemInfo then
		local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
		local nLines = C_SpellBook.GetNumSpellBookSkillLines() or 0
		for line = 1, nLines do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
			if info and not info.shouldHide and (not info.offSpecID or info.offSpecID == 0) then
				local startIdx = (info.itemIndexOffset or 0) + 1
				local stopIdx = startIdx + (info.numSpellBookItems or 0) - 1
				for slot = startIdx, stopIdx do
					local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
					if item and item.spellID and not item.isOffSpec then
						local itemType = item.itemType
						local isSpell = not Enum or not Enum.SpellBookItemType or itemType == nil
							or itemType == Enum.SpellBookItemType.Spell
							or itemType == Enum.SpellBookItemType.FutureSpell
						if isSpell then
							addBookSpell(item.spellID, item.name, itemType ~= nil and Enum and Enum.SpellBookItemType
								and itemType == Enum.SpellBookItemType.FutureSpell)
						end
					end
				end
			end
		end
		if type(C_SpellBook.HasPetSpells) == "function" then
			local petBank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet) or 1
			local okP, numPet = pcall(C_SpellBook.HasPetSpells)
			if okP and type(numPet) == "number" and numPet > 0 then
				for slot = 1, numPet do
					local okI, item = pcall(C_SpellBook.GetSpellBookItemInfo, slot, petBank)
					if okI and type(item) == "table" and item.spellID then
						local itemType = item.itemType
						local isSpell = not Enum or not Enum.SpellBookItemType or itemType == nil
							or itemType == Enum.SpellBookItemType.Spell
							or itemType == Enum.SpellBookItemType.PetAction
						if isSpell then
							addBookSpell(item.spellID, item.name)
						end
					end
				end
			end
		end
	elseif type(GetNumSpellTabs) == "function" and type(GetSpellTabInfo) == "function" and type(GetSpellBookItemInfo) == "function" then
		local numTabs = GetNumSpellTabs() or 0
		for tab = 1, numTabs do
			local _, _, offset, numSlots, _, offspecID = GetSpellTabInfo(tab)
			if (not offspecID or offspecID == 0) and offset and numSlots then
				for slot = offset + 1, offset + numSlots do
					local stype, sid = GetSpellBookItemInfo(slot, "spell")
					if (stype == "SPELL" or stype == "FUTURESPELL") and sid then
						local sname = type(GetSpellBookItemName) == "function" and GetSpellBookItemName(slot, "spell") or nil
						addBookSpell(sid, sname, stype == "FUTURESPELL")
					end
				end
			end
		end
		if type(HasPetSpells) == "function" then
			local okP, numPet = pcall(HasPetSpells)
			if okP and type(numPet) == "number" and numPet > 0 then
				for slot = 1, numPet do
					local okI, stype, sid = pcall(GetSpellBookItemInfo, slot, "pet")
					if okI and (stype == "SPELL" or stype == "PETACTION") and sid then
						local sname = type(GetSpellBookItemName) == "function" and GetSpellBookItemName(slot, "pet") or nil
						addBookSpell(sid, sname)
					end
				end
			end
		end
	end

	if not silent and ns.Fire then ns.Fire("AURASPELLINDEX_UPDATED") end
	return true
end

function SI.LearnFromUnit(unit)
	if InCombatLockdown and InCombatLockdown() then return false end
	if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return false end
	local store = SI.LearnedStore()
	local changed = false
	for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
		for idx = 1, 40 do
			local aura = C_UnitAuras.GetAuraDataByIndex(unit, idx, filter)
			if not aura then break end
			local sid = aura.spellId
			local sname = aura.name
			if sid and sname and not isSecret(sid) and not isSecret(sname)
				and type(sid) == "number" and sid > 0 and type(sname) == "string" then
				local lk = cleanKey(sname)
				if lk then
					store[lk] = store[lk] or {}
					if not store[lk][sid] then
						store[lk][sid] = true
						changed = true
					end
				end
			end
		end
	end
	if changed and ns.Fire then ns.Fire("AURASPELLINDEX_UPDATED") end
	return changed
end

local function resolveSingle(q, exactIDOnly, idSet, state)
	local asNum = tonumber(q)
	if asNum and asNum > 0 and asNum < math.huge then
		if exactIDOnly then
			idSet[asNum] = true
			if not state.primaryID then
				state.primaryID = asNum
				state.name = state.name or SI.NameForID(asNum) or tostring(asNum)
				state.icon = state.icon or SI.TextureFor(asNum)
			end
			return
		end
		local name = SI.NameForID(asNum)
		local lk = name and cleanKey(name)
		idSet[asNum] = true
		if lk then
			local b = bookByName[lk]
			if b then for id in pairs(b) do idSet[id] = true end end
			local g = gameByName[lk]
			if g then for id in pairs(g) do idSet[id] = true end end
			local l = SI.LearnedStore()[lk]
			if l then for id in pairs(l) do if type(id) == "number" and not isSecret(id) then idSet[id] = true end end end
		end
		if not state.primaryID then
			state.primaryID = asNum
			state.name = state.name or name or tostring(asNum)
			state.icon = state.icon or SI.TextureFor(asNum)
		end
		return
	end

	local lk, canon = cleanKey(tostring(q))
	if not lk then return end
	local b = bookByName[lk]
	if b then for id in pairs(b) do idSet[id] = true end end
	local g = gameByName[lk]
	if g then for id in pairs(g) do idSet[id] = true end end
	local l = SI.LearnedStore()[lk]
	if l then for id in pairs(l) do if type(id) == "number" and not isSecret(id) then idSet[id] = true end end end

	local matchedName = bookNames[lk] or gameNames[lk]
	if matchedName and not state.name then
		state.name = matchedName
	elseif not state.fallbackName then
		state.fallbackName = canon
	end
end

function SI.Resolve(query, exactIDOnly)
	ensureGameHydrated()
	local out = { ids = {}, idSet = {}, name = nil, primaryID = nil, icon = 134400 }
	if query == nil or isSecret(query) then return out end

	local state = {}
	if type(query) == "string" and query:find(";", 1, true) then
		for part in query:gmatch("[^;]+") do
			local seg = part:match("^%s*(.-)%s*$")
			if seg and seg ~= "" then
				resolveSingle(seg, exactIDOnly, out.idSet, state)
			end
		end
	else
		resolveSingle(query, exactIDOnly, out.idSet, state)
	end

	for id in pairs(out.idSet) do out.ids[#out.ids + 1] = id end
	table.sort(out.ids)
	out.name = state.name or state.fallbackName
	out.primaryID = state.primaryID or out.ids[#out.ids] or out.ids[1]
	out.icon = state.icon or (out.primaryID and SI.TextureFor(out.primaryID) or 134400)
	return out
end

function SI.SearchKnown(filterText, maxResults, classToken)
	ensureGameHydrated()
	local q = type(filterText) == "string" and filterText:lower():match("^%s*(.-)%s*$") or ""
	local limit = maxResults or 20
	local results = {}
	local seen = {}

	local function addMatch(lk, canon, set, fromBook)
		if seen[lk] then return end
		local idList = {}
		for id in pairs(set) do
			if type(id) == "number" and not isSecret(id) then
				idList[#idList + 1] = id
			end
		end
		if #idList == 0 then return end
		table.sort(idList)
		local primary = idList[#idList]
		local meta = SI.MetaFor(primary)
		seen[lk] = true
		results[#results + 1] = {
			name = canon,
			spellID = primary,
			icon = SI.TextureFor(primary),
			ranks = #idList,
			startsWith = (q == "" or lk:sub(1, #q) == q),
			fromBook = fromBook and true or false,
			cat = meta and meta.cat or nil,
			spec = meta and meta.spec or nil,
			isProc = meta and meta.isProc or false,
			class = meta and meta.class or nil,
		}
	end

	for lk, set in pairs(bookByName) do
		if q == "" or lk:find(q, 1, true) then
			addMatch(lk, bookNames[lk] or lk, set, true)
		end
	end

	local store = SI.LearnedStore()
	for lk, set in pairs(store) do
		if not seen[lk] and (q == "" or lk:find(q, 1, true)) then
			addMatch(lk, bookNames[lk] or gameNames[lk] or lk, set, false)
		end
	end

	-- Merge Forever DB2 catalog entries for requested class (defaulting to player's class, or "ALL")
	local gd = ns.AuraGameData
	if type(gd) == "table" and type(gd.byClass) == "table" then
		local clsFilter = classToken or playerClassToken()
		local function scanClassList(list)
			if type(list) ~= "table" then return end
			for _, entry in ipairs(list) do
				local flags = tonumber(entry.flags) or 0
				if (flags % 2) == 0 and type(entry.name) == "string" and type(entry.ranks) == "table" then
					local lk, canon = cleanKey(entry.name)
					if lk and not seen[lk] and (q == "" or lk:find(q, 1, true)) then
						local primary = entry.primaryID or entry.ranks[#entry.ranks]
						if primary and primary > 0 then
							seen[lk] = true
							results[#results + 1] = {
								name = canon,
								spellID = primary,
								icon = entry.icon or SI.TextureFor(primary),
								ranks = #entry.ranks,
								startsWith = (q == "" or lk:sub(1, #q) == q),
								fromBook = false,
								cat = entry.cat,
								spec = entry.spec,
								isProc = (math.floor(flags / 4) % 2) == 1,
								class = clsFilter ~= "ALL" and clsFilter or nil,
							}
						end
					end
				end
			end
		end
		if clsFilter == "ALL" then
			for _, list in pairs(gd.byClass) do scanClassList(list) end
		elseif clsFilter and gd.byClass[clsFilter] then
			scanClassList(gd.byClass[clsFilter])
		end
	end

	table.sort(results, function(a, b)
		if a.startsWith ~= b.startsWith then return a.startsWith end
		if a.fromBook ~= b.fromBook then return a.fromBook end
		if a.isProc ~= b.isProc then return a.isProc end
		return a.name < b.name
	end)
	while #results > limit do table.remove(results) end
	return results
end

function SI.IsSpellKnownAnyRank(spellID, exactOnly)
	local id = tonumber(spellID)
	if not id or id <= 0 then return true end
	ensureGameHydrated()
	if directKnown(id) then return true end
	if exactOnly == true then return false end

	local name = SI.NameForID(id)
	local lk = name and cleanKey(name)
	for bookID in pairs(lk and bookByName[lk] or {}) do
		if not bookFuture[bookID] then return true end
	end

	local res = SI.Resolve(id, false)
	for _, rid in ipairs(res.ids or {}) do
		if rid ~= id and directKnown(rid) then
			return true
		end
	end
	return false
end

function SI.HighestKnownID(resolved)
	if type(resolved) ~= "table" then return nil end
	local ids = resolved.ids
	if type(ids) == "table" and #ids > 0 then
		for i = #ids, 1, -1 do
			local rid = ids[i]
			if directKnown(rid) or (bookIDToName[rid] ~= nil and not bookFuture[rid]) then
				return rid
			end
		end
	end
	return resolved.primaryID
end

local ev = CreateFrame("Frame")
for _, eventName in ipairs({
	"PLAYER_LOGIN",
	"PLAYER_ENTERING_WORLD",
	"SPELLS_CHANGED",
	"LEARNED_SPELL_IN_SKILL_LINE",
	"ACTIVE_TALENT_GROUP_CHANGED",
	"TRAIT_CONFIG_UPDATED",
	"UNIT_PET",
	"UNIT_AURA",
}) do
	pcall(ev.RegisterEvent, ev, eventName)
end
ev:SetScript("OnEvent", function(_, event, arg1)
	if event == "UNIT_AURA" then
		if InCombatLockdown and InCombatLockdown() then return end
		if arg1 == "player" or arg1 == "target" then
			SI.LearnFromUnit(arg1)
		end
		return
	end
	if event == "UNIT_PET" and arg1 ~= "player" then return end
	SI.RefreshSpellbook()
	if not (InCombatLockdown and InCombatLockdown()) then
		SI.LearnFromUnit("player")
	end
end)
