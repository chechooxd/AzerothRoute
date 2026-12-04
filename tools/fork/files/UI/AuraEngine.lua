-- AzerothRoute Aura Studio Engine: declarative multi-rank, multi-display aura runtime
-- supporting Icons, Progress Bars, Native Aura Slots, 1px Missing Clip, DurationObject Cooldowns,
-- Spell Activation Procs, Pandemic Curves, Sounds, Dynamic Groups, and Combat-Safe Previews (GPL-3.0-only).
local _, ns = ...
local Theme, L = ns.Theme, ns.L
local CC = ns.CombatCore
local SI = ns.AuraSpellIndex

local AE = {}
ns.AuraEngine = AE

local PREFIX = "auraStudio."
local floor, max, min, sort = math.floor, math.max, math.min, table.sort
local WHITE = (CC and CC.Media and CC.Media("white")) or "Interface\\Buttons\\WHITE8x8"

AE.DEFAULT_GROUPS = {
	{ id = "grp_buffs", name = "Combat buffs", grow = "RIGHT", spacing = 6, pos = { "CENTER", "CENTER", 0, -90 } },
	{ id = "grp_dots", name = "Target DoTs", grow = "DOWN", spacing = 4, pos = { "CENTER", "CENTER", 0, -42 } },
	{ id = "grp_missing", name = "Missing buffs", grow = "RIGHT", spacing = 6, pos = { "CENTER", "CENTER", 0, 125 } },
	{ id = "grp_cooldowns", name = "Cooldowns", grow = "RIGHT", spacing = 6, pos = { "CENTER", "CENTER", 0, -145 } },
}

local function deepCopy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = deepCopy(x) end
	return out
end

ns.RegisterDefaults("auraStudio", {
	enabled = false,
	groups = deepCopy(AE.DEFAULT_GROUPS),
	items = {},
	pos = {},
})

-- Localized starter templates per class (baseID is translated via C_Spell.GetSpellName at load time).
AE.CLASS_TEMPLATES = {
	WARRIOR = {
		{ baseID = 6673, fallback = "Battle Shout", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 6673, fallback = "Battle Shout", trigger = "buff", unit = "player", group = "grp_buffs", display = "icon", size = 34 },
		{ baseID = 12880, fallback = "Enrage", trigger = "buff", unit = "player", group = "grp_buffs", display = "icon", size = 34 },
		{ baseID = 772, fallback = "Rend", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 4, color = { 0.88, 0.25, 0.22, 1 } },
		{ baseID = 1719, fallback = "Recklessness", trigger = "cooldown", group = "grp_cooldowns", display = "icon", size = 34 },
	},
	PALADIN = {
		{ baseID = 19740, fallback = "Blessing of Might", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 465, fallback = "Devotion Aura", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 21084, fallback = "Seal of Righteousness", trigger = "buff", unit = "player", group = "grp_buffs", display = "icon", size = 34 },
		{ baseID = 20185, fallback = "Judgement of Light", trigger = "debuff", unit = "target", group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 4, color = { 0.92, 0.72, 0.24, 1 } },
		{ baseID = 642, fallback = "Divine Shield", trigger = "cooldown", group = "grp_cooldowns", display = "icon", size = 34 },
	},
	HUNTER = {
		{ baseID = 13165, fallback = "Aspect of the Hawk", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 3045, fallback = "Rapid Fire", trigger = "buff", unit = "player", group = "grp_buffs", display = "icon", size = 34 },
		{ baseID = 1978, fallback = "Serpent Sting", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 4, color = { 0.28, 0.78, 0.34, 1 } },
		{ baseID = 3045, fallback = "Rapid Fire", trigger = "cooldown", group = "grp_cooldowns", display = "icon", size = 34 },
	},
	ROGUE = {
		{ baseID = 5171, fallback = "Slice and Dice", trigger = "buff", unit = "player", group = "grp_buffs", display = "bar", width = 175, height = 20, pandemic = 5, color = { 0.95, 0.78, 0.22, 1 } },
		{ baseID = 1943, fallback = "Rupture", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 4, color = { 0.88, 0.22, 0.25, 1 } },
		{ baseID = 13877, fallback = "Blade Flurry", trigger = "cooldown", group = "grp_cooldowns", display = "icon", size = 34 },
	},
	PRIEST = {
		{ baseID = 1243, fallback = "Power Word: Fortitude", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 588, fallback = "Inner Fire", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 589, fallback = "Shadow Word: Pain", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 5, color = { 0.68, 0.35, 0.92, 1 } },
		{ baseID = 8122, fallback = "Psychic Scream", trigger = "cooldown", group = "grp_cooldowns", display = "icon", size = 34 },
	},
	SHAMAN = {
		{ baseID = 324, fallback = "Lightning Shield", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 16246, fallback = "Clearcasting", trigger = "buff", unit = "player", group = "grp_buffs", display = "icon", size = 34, glow = true },
		{ baseID = 8050, fallback = "Flame Shock", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 4, color = { 0.92, 0.38, 0.18, 1 } },
		{ baseID = 8042, fallback = "Earth Shock", trigger = "cooldown", group = "grp_cooldowns", display = "icon", size = 34 },
	},
	MAGE = {
		{ baseID = 1459, fallback = "Arcane Intellect", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 7302, fallback = "Ice Armor", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 12042, fallback = "Arcane Power", trigger = "buff", unit = "player", group = "grp_buffs", display = "icon", size = 34, glow = true },
		{ baseID = 12654, fallback = "Ignite", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 2, color = { 0.95, 0.42, 0.15, 1 } },
		{ baseID = 12042, fallback = "Arcane Power", trigger = "cooldown", group = "grp_cooldowns", display = "icon", size = 34 },
	},
	WARLOCK = {
		{ baseID = 706, fallback = "Demon Armor", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 17941, fallback = "Shadow Trance", trigger = "proc", group = "grp_buffs", display = "icon", size = 38, glow = true },
		{ baseID = 172, fallback = "Corruption", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 5, color = { 0.62, 0.30, 0.88, 1 } },
		{ baseID = 980, fallback = "Curse of Agony", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 5, color = { 0.85, 0.25, 0.48, 1 } },
	},
	DRUID = {
		{ baseID = 1126, fallback = "Mark of the Wild", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 467, fallback = "Thorns", trigger = "missing", unit = "player", group = "grp_missing", display = "icon", size = 36, glow = true },
		{ baseID = 8921, fallback = "Moonfire", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 4, color = { 0.45, 0.62, 0.95, 1 } },
		{ baseID = 1822, fallback = "Rake", trigger = "debuff", unit = "target", onlyMine = true, group = "grp_dots", display = "bar", width = 175, height = 20, pandemic = 3, color = { 0.90, 0.26, 0.22, 1 } },
		{ baseID = 29166, fallback = "Innervate", trigger = "cooldown", group = "grp_cooldowns", display = "icon", size = 34 },
	},
}

local VALID_TRIGGERS = { buff = true, debuff = true, missing = true, cooldown = true, proc = true }
local VALID_UNITS = { player = true, target = true, focus = true, pet = true }
local VALID_GROW = { RIGHT = true, LEFT = true, UP = true, DOWN = true, CENTER_H = true }

local groupFrames = {}
local nodes = {} -- [id] = node
local nodeOrder = {}
local soundHandles = {}
local activeProcs = {}
local seqCounter = 0
local inFight = false
local previewing = false
local pendingRebuild = false
local moversRegistered = {}

local function isSecret(v)
	return issecretvalue and issecretvalue(v) and true or false
end

local function readable(v)
	if isSecret(v) then return nil end
	return v
end

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function playerClass()
	if UnitClass then
		local _, cls = UnitClass("player")
		cls = readable(cls)
		if type(cls) == "string" and cls ~= "" then return cls end
	end
	return "WARRIOR"
end

function AE.IsEnabled()
	return ns.Get and ns.Get(PREFIX .. "enabled") and true or false
end

function AE.SetEnabled(on)
	if ns.Set then ns.Set(PREFIX .. "enabled", on and true or false) end
end

local function clamp(v, lo, hi)
	return max(lo, min(hi, v))
end

local function nextID(prefix)
	seqCounter = seqCounter + 1
	local t = GetTime and floor(GetTime() * 100) or 0
	return prefix .. "_" .. t .. "_" .. seqCounter
end

function AE.NormalizeGroup(raw)
	raw = type(raw) == "table" and raw or {}
	local id = type(raw.id) == "string" and raw.id ~= "" and raw.id or nextID("grp")
	local name = type(raw.name) == "string" and raw.name ~= "" and raw.name or id
	local grow = VALID_GROW[raw.grow] and raw.grow or "RIGHT"
	local spacing = clamp(floor(tonumber(raw.spacing) or 6), 0, 32)
	local pos = type(raw.pos) == "table" and type(raw.pos[1]) == "string" and {
		raw.pos[1],
		raw.pos[2] or raw.pos[1],
		tonumber(raw.pos[3]) or 0,
		tonumber(raw.pos[4]) or 0,
	} or { "CENTER", "CENTER", 0, 0 }
	return { id = id, name = name, grow = grow, spacing = spacing, pos = pos }
end

function AE.NormalizeItem(raw)
	raw = type(raw) == "table" and raw or {}
	local trig = VALID_TRIGGERS[raw.trigger] and raw.trigger or "buff"
	local defUnit = (trig == "debuff") and "target" or "player"
	local unit = VALID_UNITS[raw.unit] and raw.unit or defUnit
	local display = (raw.display == "bar") and "bar" or "icon"
	local glow = raw.glow
	if glow == nil then glow = (trig == "missing" or trig == "proc") end

	local c = type(raw.color) == "table" and raw.color or nil
	local defCol = (trig == "debuff") and { 0.88, 0.25, 0.22, 1 }
		or (trig == "missing" and { 0.95, 0.76, 0.24, 1 })
		or { 0.28, 0.68, 0.96, 1 }
	local color = c and {
		tonumber(c[1]) or defCol[1],
		tonumber(c[2]) or defCol[2],
		tonumber(c[3]) or defCol[3],
		tonumber(c[4]) or defCol[4],
	} or defCol

	local pc = type(raw.pandemicColor) == "table" and raw.pandemicColor or { 0.96, 0.28, 0.22, 1 }
	local queryStr = raw.query ~= nil and tostring(raw.query) or ""
	local resolved = SI and SI.Resolve and SI.Resolve(queryStr, raw.exactID == true) or nil
	local fallbackName = (resolved and resolved.name ~= "" and resolved.name) or queryStr
	local name = type(raw.name) == "string" and raw.name ~= "" and raw.name or fallbackName

	return {
		id = type(raw.id) == "string" and raw.id ~= "" and raw.id or nextID("aura"),
		name = name,
		enabled = raw.enabled ~= false,
		query = queryStr,
		exactID = raw.exactID == true,
		trigger = trig,
		unit = unit,
		onlyMine = raw.onlyMine == true,
		display = display,
		size = clamp(floor(tonumber(raw.size) or 36), 16, 96),
		width = clamp(floor(tonumber(raw.width) or 170), 60, 420),
		height = clamp(floor(tonumber(raw.height) or 20), 10, 48),
		showIcon = raw.showIcon ~= false,
		color = color,
		bgColor = type(raw.bgColor) == "table" and deepCopy(raw.bgColor) or { 0.05, 0.05, 0.07, 0.90 },
		pandemic = max(0, tonumber(raw.pandemic) or 0),
		pandemicColor = {
			tonumber(pc[1]) or 0.96,
			tonumber(pc[2]) or 0.28,
			tonumber(pc[3]) or 0.22,
			tonumber(pc[4]) or 1,
		},
		glow = glow and true or false,
		sound = raw.sound == true,
		combatOnly = raw.combatOnly == true,
		classOnly = type(raw.classOnly) == "string" and raw.classOnly ~= "" and raw.classOnly or nil,
		group = type(raw.group) == "string" and raw.group or "",
	}
end

function AE.GetGroups()
	local raw = ns.Get and ns.Get(PREFIX .. "groups")
	local list = {}
	local seen = {}
	if type(raw) == "table" then
		for _, g in ipairs(raw) do
			local ng = AE.NormalizeGroup(g)
			if not seen[ng.id] then
				seen[ng.id] = true
				list[#list + 1] = ng
			end
		end
	end
	if #list == 0 then
		for _, g in ipairs(AE.DEFAULT_GROUPS) do
			list[#list + 1] = AE.NormalizeGroup(g)
		end
	end
	return list
end

function AE.GetGroup(id)
	for _, g in ipairs(AE.GetGroups()) do
		if g.id == id then return g end
	end
	return nil
end

function AE.SaveGroup(group)
	local ng = AE.NormalizeGroup(group)
	local list = AE.GetGroups()
	local replaced = false
	for i, g in ipairs(list) do
		if g.id == ng.id then
			list[i] = ng
			replaced = true
			break
		end
	end
	if not replaced then list[#list + 1] = ng end
	if ns.Set then ns.Set(PREFIX .. "groups", list) end
	return ng
end

function AE.DeleteGroup(id)
	if type(id) ~= "string" or id == "" then return false end
	local list, removed = {}, false
	for _, g in ipairs(AE.GetGroups()) do
		if g.id == id then
			removed = true
		else
			list[#list + 1] = g
		end
	end
	if not removed then return false end
	local items = AE.GetItems()
	for _, it in ipairs(items) do
		if it.group == id then it.group = "" end
	end
	if ns.Batch then
		ns.Batch(function()
			ns.Set(PREFIX .. "groups", list)
			ns.Set(PREFIX .. "items", items)
		end)
	elseif ns.Set then
		ns.Set(PREFIX .. "groups", list)
		ns.Set(PREFIX .. "items", items)
	end
	return true
end

function AE.GetItems()
	local raw = ns.Get and ns.Get(PREFIX .. "items")
	local list = {}
	if type(raw) == "table" then
		for _, it in ipairs(raw) do
			list[#list + 1] = AE.NormalizeItem(it)
		end
	end
	return list
end

function AE.GetItem(id)
	for _, it in ipairs(AE.GetItems()) do
		if it.id == id then return it end
	end
	return nil
end

function AE.SaveItem(item)
	local ni = AE.NormalizeItem(item)
	local list = AE.GetItems()
	local replaced = false
	for i, it in ipairs(list) do
		if it.id == ni.id then
			list[i] = ni
			replaced = true
			break
		end
	end
	if not replaced then list[#list + 1] = ni end
	if ns.Set then ns.Set(PREFIX .. "items", list) end
	return ni
end

function AE.DuplicateItem(id)
	local src = AE.GetItem(id)
	if not src then return nil end
	local copy = deepCopy(src)
	copy.id = nextID("aura")
	copy.name = (src.name ~= "" and src.name or "Aura") .. " (2)"
	return AE.SaveItem(copy)
end

function AE.DeleteItem(id)
	if type(id) ~= "string" or id == "" then return false end
	local list, removed = {}, false
	for _, it in ipairs(AE.GetItems()) do
		if it.id == id then
			removed = true
		else
			list[#list + 1] = it
		end
	end
	if removed and ns.Set then ns.Set(PREFIX .. "items", list) end
	return removed
end

function AE.ToggleItem(id, on)
	local it = AE.GetItem(id)
	if not it then return false end
	it.enabled = on and true or false
	AE.SaveItem(it)
	return true
end

function AE.LoadClassTemplate(classToken, replaceExisting)
	local cls = (type(classToken) == "string" and classToken ~= "") and classToken or playerClass()
	local tmpl = AE.CLASS_TEMPLATES[cls]
	if not tmpl then return 0 end
	local list = replaceExisting and {} or AE.GetItems()
	local count = 0
	for i, sp in ipairs(tmpl) do
		local localized = SI and SI.NameForID and SI.NameForID(sp.baseID)
		local query = localized or sp.fallback
		local raw = deepCopy(sp)
		raw.id = "tpl_" .. cls:lower() .. "_" .. i
		raw.name = query
		raw.query = query
		raw.classOnly = cls
		list[#list + 1] = AE.NormalizeItem(raw)
		count = count + 1
	end
	if ns.Set then ns.Set(PREFIX .. "items", list) end
	return count
end

local function clearSounds()
	local ca = rawget(_G, "C_UnitAuras")
	if ca and type(ca.RemoveAuraSound) == "function" then
		for _, sid in ipairs(soundHandles) do
			pcall(ca.RemoveAuraSound, sid)
		end
	end
	soundHandles = {}
end

local function registerSounds(nodeList)
	clearSounds()
	if not AE.IsEnabled() then return end
	local ca = rawget(_G, "C_UnitAuras")
	local en = rawget(_G, "Enum")
	local trig = en and en.UnitAuraSoundTrigger
	local trigVal = trig and type(trig.AuraApplied) == "number" and trig.AuraApplied or nil
	if not (ca and type(ca.AddAuraSound) == "function" and trigVal ~= nil) then return end

	for _, node in ipairs(nodeList) do
		local it = node.item
		if it.enabled and it.sound and node.activeClass and (it.trigger == "buff" or it.trigger == "debuff" or it.trigger == "missing") then
			for _, id in ipairs(node.resolved.ids) do
				local ok, sid = pcall(ca.AddAuraSound, trigVal, {
					unitToken = it.unit,
					spellID = id,
					throttleSeconds = 0.5,
				})
				if ok and sid ~= nil then
					if isSecret(sid) then
						if ca.RemoveAuraSound then pcall(ca.RemoveAuraSound, sid) end
					elseif type(sid) == "number" then
						soundHandles[#soundHandles + 1] = sid
					end
				end
			end
		end
	end
end

local function itemDimensions(it)
	if it.display == "bar" then return it.width, it.height end
	return it.size, it.size
end

local function posForGroup(g)
	local saved = ns.Get and ns.Get(PREFIX .. "pos.grp_" .. g.id)
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	local p = g.pos or { "CENTER", "CENTER", 0, 0 }
	return p[1], p[2] or p[1], p[3] or 0, p[4] or 0
end

local function posForItem(id)
	local saved = ns.Get and ns.Get(PREFIX .. "pos.item_" .. id)
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	return "CENTER", "CENTER", 0, 0
end

local function ensureGroupFrame(g)
	local gf = groupFrames[g.id]
	if not gf then
		gf = CreateFrame("Frame", "AzerothRouteAuraGroup_" .. g.id, UIParent)
		gf:SetSize(40, 40)
		gf:Hide()
		groupFrames[g.id] = gf
	end
	if not inCombat() then
		local p, rp, x, y = posForGroup(g)
		gf:ClearAllPoints()
		gf:SetPoint(p, UIParent, rp, x, y)
	end
	if not moversRegistered["grp_" .. g.id] and ns.Movers and ns.Movers.Register then
		moversRegistered["grp_" .. g.id] = true
		ns.Movers.Register({
			key = "aurastudio_grp_" .. g.id,
			label = g.name,
			frame = function() return groupFrames[g.id] end,
			size = function()
				local f = groupFrames[g.id]
				if f and f.GetSize then return f:GetSize() end
				return 160, 40
			end,
			get = function() return posForGroup(AE.GetGroup(g.id) or g) end,
			set = function(p, rp, x, y)
				if ns.Set then ns.Set(PREFIX .. "pos.grp_" .. g.id, { p, rp, x, y }) end
				local f = groupFrames[g.id]
				if f and not inCombat() then
					f:ClearAllPoints()
					f:SetPoint(p, UIParent, rp, x, y)
				end
			end,
			reset = function()
				if ns.Set then ns.Set(PREFIX .. "pos.grp_" .. g.id, nil) end
				local f = groupFrames[g.id]
				if f and not inCombat() then
					local p, rp, x, y = posForGroup(AE.GetGroup(g.id) or g)
					f:ClearAllPoints()
					f:SetPoint(p, UIParent, rp, x, y)
				end
			end,
			enabled = AE.IsEnabled,
			keys = { PREFIX .. "pos.grp_" .. g.id },
			settings = "auraStudio.enabled",
		})
	end
	return gf
end

local function styleDisplayVisual(visual, it)
	local w, h = itemDimensions(it)
	if CC and CC.ApplyFont then
		if it.display == "bar" then
			CC.ApplyFont(visual._nameFS, "small", max(0.75, h / 22), "OUTLINE")
			CC.ApplyFont(visual._durFS, "number", max(0.75, h / 22), "OUTLINE")
			CC.ApplyFont(visual._countFS, "number", max(0.72, h / 24), "OUTLINE")
		else
			CC.ApplyFont(visual._durFS, "number", max(0.75, min(w, h) / 30), "OUTLINE")
			CC.ApplyFont(visual._countFS, "number", max(0.72, min(w, h) / 32), "OUTLINE")
		end
	end
	if CC and CC.Border then CC.Border(visual, it.color[1], it.color[2], it.color[3], 0.90, 1) end
end

local function createDisplayVisual(parent, it, texPath, labelText)
	local w, h = itemDimensions(it)
	local visual = CreateFrame("Frame", nil, parent)
	visual:SetAllPoints(parent)
	local ar, ag, ab = it.color[1], it.color[2], it.color[3]
	local bc = it.bgColor or { 0.05, 0.05, 0.07, 0.90 }

	if it.display == "bar" then
		local bg = visual:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(bc[1] or 0.05, bc[2] or 0.05, bc[3] or 0.07, bc[4] or 0.90)

		local iconW = it.showIcon and h or 0
		if it.showIcon then
			local ic = visual:CreateTexture(nil, "ARTWORK")
			ic:SetPoint("TOPLEFT", visual, "TOPLEFT", 1, -1)
			ic:SetPoint("BOTTOMLEFT", visual, "BOTTOMLEFT", 1, 1)
			ic:SetWidth(max(8, iconW - 2))
			ic:SetTexture(texPath)
			ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			visual._icon = ic
		end

		local bar = CreateFrame("StatusBar", nil, visual)
		bar:SetPoint("TOPLEFT", visual, "TOPLEFT", iconW + 1, -1)
		bar:SetPoint("BOTTOMRIGHT", visual, "BOTTOMRIGHT", -1, 1)
		bar:SetStatusBarTexture(WHITE)
		bar:SetStatusBarColor(ar, ag, ab, it.color[4] or 1)
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(1)
		visual._bar = bar

		local overlay = CreateFrame("Frame", nil, bar)
		overlay:SetAllPoints(bar)
		overlay:SetFrameLevel((bar:GetFrameLevel() or 1) + 2)

		local nameFS = overlay:CreateFontString(nil, "OVERLAY")
		nameFS:SetPoint("LEFT", overlay, "LEFT", 4, 0)
		nameFS:SetJustifyH("LEFT")
		visual._nameFS = nameFS

		local durFS = overlay:CreateFontString(nil, "OVERLAY")
		durFS:SetPoint("RIGHT", overlay, "RIGHT", -4, 0)
		durFS:SetJustifyH("RIGHT")
		visual._durFS = durFS

		local countFS = overlay:CreateFontString(nil, "OVERLAY")
		countFS:SetPoint("RIGHT", durFS, "LEFT", -6, 0)
		countFS:SetJustifyH("RIGHT")
		visual._countFS = countFS
	else
		local bg = visual:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(bc[1] or 0.05, bc[2] or 0.05, bc[3] or 0.07, bc[4] or 0.90)

		local ic = visual:CreateTexture(nil, "ARTWORK")
		ic:SetPoint("TOPLEFT", 1, -1)
		ic:SetPoint("BOTTOMRIGHT", -1, 1)
		ic:SetTexture(texPath)
		ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		visual._icon = ic

		local cd = CreateFrame("Cooldown", nil, visual, "CooldownFrameTemplate")
		cd:SetAllPoints(ic)
		cd:SetReverse(true)
		cd:SetDrawEdge(false)
		cd:SetDrawBling(false)
		if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
		cd.noCooldownCount = true
		visual._cd = cd

		local overlay = CreateFrame("Frame", nil, visual)
		overlay:SetAllPoints()
		overlay:SetFrameLevel((cd:GetFrameLevel() or 1) + 4)

		local durFS = overlay:CreateFontString(nil, "OVERLAY")
		durFS:SetPoint("CENTER", 0, 0)
		durFS:SetJustifyH("CENTER")
		visual._durFS = durFS

		local countFS = overlay:CreateFontString(nil, "OVERLAY")
		countFS:SetPoint("BOTTOMRIGHT", -1, 1)
		countFS:SetJustifyH("RIGHT")
		visual._countFS = countFS
	end

	styleDisplayVisual(visual, it)
	if visual._nameFS then visual._nameFS:SetText(labelText or "") end
	visual._durFS:SetText("")
	visual._countFS:SetText("")
	return visual
end

local function buildAuraNode(node)
	local it = node.item
	local resolved = node.resolved
	local w, h = itemDimensions(it)
	local host = node.frame
	host:SetSize(w, h)

	local hasNative = CC and CC.HasAuraContainerSupport and CC.HasAuraContainerSupport()
	local filterStr = (it.trigger == "debuff") and "HARMFUL" or "HELPFUL"
	if it.onlyMine then filterStr = filterStr .. "|PLAYER" end

	if (it.trigger == "buff" or it.trigger == "debuff") and hasNative and #resolved.ids > 0 then
		local cont = CC.CreateAuraContainer(host, it.unit, (host:GetFrameLevel() or 1) + 1)
		if cont and (type(cont.AddAuraSlot) == "function" or type(cont.AddAuraGroup) == "function") then
			cont:SetAllPoints(host)
			cont:Show()
			local addFn = cont.AddAuraSlot or cont.AddAuraGroup
			pcall(addFn, cont, "studio_" .. it.id, filterStr, {
				candidateFilters = { includeSpellIDs = resolved.ids },
				initializeFrame = function(btn)
					btn:ClearAllPoints()
					btn:SetAllPoints(host)
					btn:SetFrameLevel(cont:GetFrameLevel() or 1)
					if btn.SetMouseClickEnabled then pcall(btn.SetMouseClickEnabled, btn, false) end
					if btn.EnableMouseMotion then pcall(btn.EnableMouseMotion, btn, false) end
					if btn.SetHideTooltipInCombat then pcall(btn.SetHideTooltipInCombat, btn, false) end
					local vis = createDisplayVisual(btn, it, resolved.icon, resolved.name)
					node._nativeVisuals = node._nativeVisuals or {}
					node._nativeVisuals[#node._nativeVisuals + 1] = vis
					if vis._icon and btn.SetIcon then pcall(btn.SetIcon, btn, vis._icon) end
					if it.display == "bar" and vis._bar and btn.SetDurationBar then
						local dirs = rawget(_G, "Enum") and _G.Enum.StatusBarTimerDirection
						local dir = dirs and type(dirs.RemainingTime) == "number" and dirs.RemainingTime or 1
						pcall(btn.SetDurationBar, btn, vis._bar, { direction = dir })
						if vis._nameFS and btn.SetSpellName then pcall(btn.SetSpellName, btn, vis._nameFS) end
					elseif vis._cd and btn.SetDurationCooldown then
						pcall(btn.SetDurationCooldown, btn, vis._cd)
					end
					if vis._durFS and btn.SetDurationText then
						pcall(btn.SetDurationText, btn, vis._durFS, CC.CreateCountdownFormatter(0))
					end
					if vis._countFS and btn.SetApplicationCount then
						pcall(btn.SetApplicationCount, btn, vis._countFS, {})
					end
					if it.glow and CC.Glow then
						CC.Glow.Show(btn, { color = it.color })
					end
				end,
			})
			node._container = cont
			return
		end
	end

	if it.trigger == "missing" then
		local cont = hasNative and CC.CreateAuraContainer(host, it.unit, (host:GetFrameLevel() or 1) + 1) or nil
		local clip = CreateFrame("Frame", nil, host)
		if clip.SetClipsChildren then clip:SetClipsChildren(true) end
		if cont and (type(cont.AddAuraSlot) == "function" or type(cont.AddAuraGroup) == "function") then
			cont:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
			cont:SetHeight(h)
			cont:Show()
			local addFn = cont.AddAuraSlot or cont.AddAuraGroup
			pcall(addFn, cont, "miss_" .. it.id, "HELPFUL", {
				candidateFilters = { includeSpellIDs = resolved.ids },
				initializeFrame = function(btn)
					if btn.SetSize then btn:SetSize(w, h) end
					if btn.SetAlpha then btn:SetAlpha(0) end
				end,
			})
			clip:SetPoint("TOPLEFT", cont, "TOPRIGHT", 0, 0)
			clip:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 0, 0)
			node._container = cont
		else
			clip:SetAllPoints(host)
		end
		local vis = createDisplayVisual(clip, it, resolved.icon, resolved.name)
		if it.glow and CC and CC.Glow then
			CC.Glow.Show(clip, { color = it.color })
		end
		node._clip = clip
		node._visual = vis
		return
	end

	-- Cooldown, Proc, or non-native fallback Buff/Debuff
	node._visual = createDisplayVisual(host, it, resolved.icon, resolved.name)
	if it.glow and CC and CC.Glow then
		CC.Glow.Show(host, { color = it.color })
	end
end

local function updateCooldownNode(node)
	local it = node.item
	local spellID = node.resolved.primaryID
	local vis = node._visual
	if not (spellID and vis) then return end

	local cs = rawget(_G, "C_Spell")
	local durObj
	if cs and type(cs.GetSpellChargeDuration) == "function" then
		local ok, d = pcall(cs.GetSpellChargeDuration, spellID)
		if ok and d ~= nil then durObj = d end
	end
	if not durObj and cs and type(cs.GetSpellCooldownDuration) == "function" then
		local ok, d = pcall(cs.GetSpellCooldownDuration, spellID)
		if ok and d ~= nil then durObj = d end
	end

	if vis._cd and durObj and vis._cd.SetCooldownFromDurationObject then
		pcall(vis._cd.SetCooldownFromDurationObject, vis._cd, durObj)
	elseif vis._bar and durObj and vis._bar.SetTimerDuration then
		local en = rawget(_G, "Enum")
		local interp = en and en.StatusBarInterpolation and en.StatusBarInterpolation.Immediate or 0
		local dir = en and en.StatusBarTimerDirection and en.StatusBarTimerDirection.RemainingTime or 1
		pcall(vis._bar.SetTimerDuration, vis._bar, durObj, interp, dir)
	end

	if vis._countFS and cs and type(cs.GetSpellDisplayCount) == "function" then
		local ok, disp = pcall(cs.GetSpellDisplayCount, spellID)
		if ok and disp ~= nil then
			pcall(vis._countFS.SetText, vis._countFS, disp)
		else
			vis._countFS:SetText("")
		end
	end

	local targetTex = vis._icon or (vis._bar and vis._bar.GetStatusBarTexture and vis._bar:GetStatusBarTexture())
	if targetTex then
		local atk = UnitExists and readable(UnitExists("target")) ~= false
			and UnitCanAttack and readable(UnitCanAttack("player", "target")) == true
		if atk and cs and type(cs.IsSpellInRange) == "function" then
			local ok, inRange = pcall(cs.IsSpellInRange, spellID, "target")
			if ok and inRange ~= nil then
				if CC and CC.SetVertexColorFromBool then
					CC.SetVertexColorFromBool(targetTex, inRange, { 1, 1, 1, 1 }, { 0.90, 0.25, 0.25, 1 })
				end
				return
			end
		end
		if cs and type(cs.IsSpellUsable) == "function" then
			local ok, usable, noMana = pcall(cs.IsSpellUsable, spellID)
			if ok then
				local rNoMana, rUsable = readable(noMana), readable(usable)
				if rNoMana == true and targetTex.SetVertexColor then
					targetTex:SetVertexColor(0.45, 0.55, 1.0, 1)
				elseif rUsable == false and targetTex.SetVertexColor then
					targetTex:SetVertexColor(0.55, 0.55, 0.58, 1)
				elseif targetTex.SetVertexColor then
					targetTex:SetVertexColor(1, 1, 1, 1)
				end
			end
		end
	end
end

local function updateFallbackVisibility(node)
	local it = node.item
	if it.trigger == "missing" and not node._container and node._clip then
		local present = false
		local ca = rawget(_G, "C_UnitAuras")
		if ca and type(ca.GetPlayerAuraBySpellID) == "function" then
			for _, id in ipairs(node.resolved.ids) do
				local ok, data = pcall(ca.GetPlayerAuraBySpellID, id)
				if ok and data ~= nil then present = true; break end
			end
		end
		node._clip:SetShown(previewing or not present)
	end
end

local function nodeVisible(node)
	if not AE.IsEnabled() then return false end
	local it = node.item
	if not (it.enabled and node.activeClass) then return false end
	if previewing then return true end
	if it.combatOnly and not inFight then return false end
	if it.trigger == "proc" then
		for id in pairs(node.resolved.idSet) do
			if activeProcs[id] then return true end
		end
		return false
	end
	return true
end

local function hidePreviewTooltip(frame)
	if GameTooltip and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

local function configurePreviewTooltip(node)
	local frame = node.frame
	frame:SetScript("OnEnter", function(self)
		if not (node.previewHover and not inCombat() and GameTooltip) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local resolved, item = node.resolved, node.item
		if resolved.primaryID and GameTooltip.SetSpellByID then
			GameTooltip:SetSpellByID(resolved.primaryID)
		else
			GameTooltip:SetText(item.name ~= "" and item.name or item.id)
		end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", hidePreviewTooltip)
	frame:SetScript("OnHide", hidePreviewTooltip)
end

local function refreshVisibility()
	local on = AE.IsEnabled()
	local canHover = previewing and not inFight and not inCombat()
	for id, gf in pairs(groupFrames) do
		local anyVisible = false
		for _, node in pairs(nodes) do
			if node.item.group == id and nodeVisible(node) then
				anyVisible = true
				break
			end
		end
		gf:SetShown(on and (previewing or anyVisible))
	end
	for _, id in ipairs(nodeOrder) do
		local node = nodes[id]
		if node and node.frame then
			local vis = nodeVisible(node)
			local hover = vis and canHover
			if node.previewHover ~= hover then
				node.previewHover = hover
				node.frame:EnableMouseMotion(hover)
				if not hover then hidePreviewTooltip(node.frame) end
			end
			node.frame:SetShown(vis)
			if vis and node.item.trigger == "cooldown" and not previewing then
				updateCooldownNode(node)
			elseif vis and node.item.trigger == "missing" then
				updateFallbackVisibility(node)
			end
		end
	end
end

local function layoutGroups()
	if inCombat() then return end
	local byGroup = {}
	for _, id in ipairs(nodeOrder) do
		local node = nodes[id]
		if node and node.item.group ~= "" then
			byGroup[node.item.group] = byGroup[node.item.group] or {}
			byGroup[node.item.group][#byGroup[node.item.group] + 1] = node
		elseif node and node.frame then
			node.frame:SetParent(UIParent)
			local p, rp, x, y = posForItem(node.item.id)
			node.frame:ClearAllPoints()
			node.frame:SetPoint(p, UIParent, rp, x, y)
		end
	end

	for _, g in ipairs(AE.GetGroups()) do
		local gf = ensureGroupFrame(g)
		local members = byGroup[g.id] or {}
		local grow = g.grow or "RIGHT"
		local gap = g.spacing or 6
		local totalW, totalH, maxW, maxH = 0, 0, 0, 0
		for i, node in ipairs(members) do
			local w, h = itemDimensions(node.item)
			maxW = max(maxW, w)
			maxH = max(maxH, h)
			totalW = totalW + w + (i > 1 and gap or 0)
			totalH = totalH + h + (i > 1 and gap or 0)
		end
		if grow == "UP" or grow == "DOWN" then
			gf:SetSize(max(36, maxW), max(36, totalH))
		else
			gf:SetSize(max(36, totalW), max(36, maxH))
		end

		local offset = (grow == "CENTER_H") and (-totalW / 2) or 0
		for _, node in ipairs(members) do
			local w, h = itemDimensions(node.item)
			node.frame:SetParent(gf)
			node.frame:ClearAllPoints()
			if grow == "LEFT" then
				node.frame:SetPoint("RIGHT", gf, "RIGHT", -offset, 0)
				offset = offset + w + gap
			elseif grow == "UP" then
				node.frame:SetPoint("BOTTOM", gf, "BOTTOM", 0, offset)
				offset = offset + h + gap
			elseif grow == "DOWN" then
				node.frame:SetPoint("TOP", gf, "TOP", 0, -offset)
				offset = offset + h + gap
			elseif grow == "CENTER_H" then
				node.frame:SetPoint("LEFT", gf, "CENTER", offset, 0)
				offset = offset + w + gap
			else
				node.frame:SetPoint("LEFT", gf, "LEFT", offset, 0)
				offset = offset + w + gap
			end
		end
	end
end

local function teardownNodes()
	clearSounds()
	for _, node in pairs(nodes) do
		if node.frame then
			hidePreviewTooltip(node.frame)
			if CC and CC.Glow then
				CC.Glow.Hide(node.frame)
				if node._clip then CC.Glow.Hide(node._clip) end
			end
			node.frame:Hide()
		end
	end
	nodes = {}
	nodeOrder = {}
end

local function rebuildAll()
	if inCombat() then
		pendingRebuild = true
		refreshVisibility()
		return
	end
	pendingRebuild = false
	teardownNodes()

	if not AE.IsEnabled() then
		for _, gf in pairs(groupFrames) do gf:Hide() end
		return
	end

	local cls = playerClass()
	local list = AE.GetItems()
	local builtList = {}
	for _, g in ipairs(AE.GetGroups()) do ensureGroupFrame(g) end

	for _, it in ipairs(list) do
		local resolved = SI and SI.Resolve and SI.Resolve(it.query, it.exactID) or { ids = {}, idSet = {}, name = it.name, icon = 134400 }
		local parent = (it.group ~= "" and groupFrames[it.group]) or UIParent
		local f = CreateFrame("Frame", "AzerothRouteAuraItem_" .. it.id, parent)
		f:Hide()
		local node = {
			item = it,
			resolved = resolved,
			activeClass = (not it.classOnly) or (it.classOnly == cls),
			frame = f,
		}
		nodes[it.id] = node
		nodeOrder[#nodeOrder + 1] = it.id
		builtList[#builtList + 1] = node
		configurePreviewTooltip(node)
		buildAuraNode(node)

		if it.group == "" and not moversRegistered["item_" .. it.id] and ns.Movers and ns.Movers.Register then
			moversRegistered["item_" .. it.id] = true
			ns.Movers.Register({
				key = "aurastudio_item_" .. it.id,
				label = it.name ~= "" and it.name or it.id,
				frame = function() return nodes[it.id] and nodes[it.id].frame end,
				size = function() return itemDimensions(it) end,
				get = function() return posForItem(it.id) end,
				set = function(p, rp, x, y)
					if ns.Set then ns.Set(PREFIX .. "pos.item_" .. it.id, { p, rp, x, y }) end
					local nd = nodes[it.id]
					if nd and nd.frame and not inCombat() then
						nd.frame:ClearAllPoints()
						nd.frame:SetPoint(p, UIParent, rp, x, y)
					end
				end,
				reset = function()
					if ns.Set then ns.Set(PREFIX .. "pos.item_" .. it.id, nil) end
					local nd = nodes[it.id]
					if nd and nd.frame and not inCombat() then
						local p, rp, x, y = posForItem(it.id)
						nd.frame:ClearAllPoints()
						nd.frame:SetPoint(p, UIParent, rp, x, y)
					end
				end,
				enabled = function()
					local cur = AE.GetItem(it.id)
					return AE.IsEnabled() and cur and cur.enabled and cur.group == ""
				end,
				keys = { PREFIX .. "pos.item_" .. it.id },
				settings = "auraStudio.enabled",
			})
		end
	end

	layoutGroups()
	refreshVisibility()
	registerSounds(builtList)
end

function AE.IsPreview()
	return previewing
end

function AE.SetPreview(on)
	if inCombat() then return false end
	if not on then
		previewing = false
		refreshVisibility()
		return true
	end
	if not AE.IsEnabled() then return false end
	previewing = true
	refreshVisibility()
	return true
end

local function onEvent(event, arg1)
	if event == "PLAYER_ENTERING_WORLD" then
		inFight = UnitAffectingCombat and readable(UnitAffectingCombat("player")) == true or false
		rebuildAll()
	elseif event == "PLAYER_REGEN_DISABLED" then
		inFight = true
		previewing = false
		refreshVisibility()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inFight = false
		if pendingRebuild then rebuildAll() else refreshVisibility() end
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_TALENT_UPDATE" then
		rebuildAll()
	elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
		local id = readable(arg1)
		if type(id) == "number" then
			activeProcs[floor(id)] = true
			refreshVisibility()
		end
	elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
		local id = readable(arg1)
		if type(id) == "number" then
			activeProcs[floor(id)] = nil
			refreshVisibility()
		end
	elseif event == "SPELL_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_CHARGES"
		or event == "SPELL_UPDATE_USABLE" or event == "PLAYER_TARGET_CHANGED" then
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and nd.item.trigger == "cooldown" and nd.frame and nd.frame:IsShown() then
				updateCooldownNode(nd)
			end
		end
	elseif event == "UNIT_AURA" and arg1 == "player" then
		for _, id in ipairs(nodeOrder) do
			local nd = nodes[id]
			if nd and nd.item.trigger == "missing" and not nd._container then
				updateFallbackVisibility(nd)
			end
		end
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({
		"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
		"SPELLS_CHANGED", "PLAYER_TALENT_UPDATE",
		"SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
		"SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELL_UPDATE_USABLE",
		"PLAYER_TARGET_CHANGED", "UNIT_AURA",
	}) do
		ns.RegisterEvent(ev, onEvent)
	end
end

if Theme and Theme.OnChanged then
	-- Repaint the existing displays: rebuilding would replace native slots,
	-- active timers, and sound registrations on every theme refresh.
	Theme.OnChanged(function()
		for _, node in pairs(nodes) do
			if node._visual then styleDisplayVisual(node._visual, node.item) end
			for _, visual in ipairs(node._nativeVisuals or {}) do styleDisplayVisual(visual, node.item) end
		end
	end, true)
end

if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "auraStudio" or path:match("^auraStudio%.")) then
			rebuildAll()
		end
	end)
	ns.On("AURASPELLINDEX_UPDATED", rebuildAll)
	ns.On("MOVERS_UNLOCKED", function() AE.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() AE.SetPreview(false) end)
end

if ns.RegisterCommand then
	ns.RegisterCommand("auras", function() ns.Fire("SHOW_OPTIONS", "aurastudio") end, L["Open the Aura Studio editor"])
end

AE._itemFrame = function(id) return nodes[id] and nodes[id].frame or nil end
AE._groupFrame = function(id) return groupFrames[id] end
AE._rebuildAll = rebuildAll
