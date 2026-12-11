-- Weapon imbues as a panel, reading spell metadata & weapon slot charges/remaining time.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local ui = ns.ui
local TYPES = Enum and Enum.TooltipDataType
local ITEM, SPELL = TYPES and TYPES.Item, TYPES and TYPES.Spell
if not (ui and ITEM and SPELL and ui.spellView and ui.timeSections and ui.spellModel) then return end

local util = ns.util
local isSecret, readable, trim = util.isSecret, util.readable, util.trim
local MUTED = ns.Palette.roles.caption
local IMBUE = "imbue"
local SLOT_NAMES = { [16] = "INVTYPE_WEAPONMAINHAND", [17] = "INVTYPE_WEAPONOFFHAND", [18] = "INVTYPE_RANGED" }
local NAME_LINES = { "ITEM_ENCHANT_TIME_LEFT_DAYS", "ITEM_ENCHANT_TIME_LEFT_HOURS", "ITEM_ENCHANT_TIME_LEFT_MIN",
	"ITEM_ENCHANT_TIME_LEFT_SEC" }
local REMAINING = { { 86400, "SPELL_TIME_REMAINING_DAYS" }, { 3600, "SPELL_TIME_REMAINING_HOURS" },
	{ 60, "SPELL_TIME_REMAINING_MIN" }, { 1, "SPELL_TIME_REMAINING_SEC" } }

local function slotOf(tooltip)
	local owner = util.call(tooltip.GetOwner, tooltip)
	if type(owner) ~= "table" or readable(owner.auraType) ~= "TempEnchant" then return end
	local slot = util.number((util.call(owner.GetID, owner)))
	if slot and SLOT_NAMES[slot] then return slot, owner end
end

local function shownBy(owner, imbues)
	if not imbues or #imbues == 0 then return end
	if #imbues < 2 then return imbues[1] end
	local info = readable(owner.buttonInfo)
	local expires = type(info) == "table" and util.number(info.expirationTime)
	if not expires then return end
	local count = util.number(info.count)
	local now, best, bestGap = GetTime and GetTime() or 0, nil, nil
	for _, imbue in ipairs(imbues) do
		local gap = math.abs(now + (imbue.remaining or 0) - expires)
		if count ~= imbue.charges then gap = gap + 1e6 end
		if not bestGap or gap < bestGap then best, bestGap = imbue, gap end
	end
	return best
end

local function remainingText(seconds)
	for _, unit in ipairs(REMAINING) do
		local fmt = rawget(_G, unit[2])
		if seconds >= unit[1] and type(fmt) == "string" then
			local count = unit[1] == 1 and math.ceil(seconds) or math.floor(seconds / unit[1])
			return util.fill(fmt, tostring(count))
		end
	end
	return math.ceil(seconds) .. "s"
end

local function nameOf(data)
	for _, line in ipairs(data.lines or {}) do
		local text = not isSecret(line) and type(line) == "table" and util.safeText(line.leftText)
		if text then
			for _, key in ipairs(NAME_LINES) do
				local fmt = rawget(_G, key)
				local name = type(fmt) == "string" and util.unformat(text, fmt)
				if type(name) == "string" and trim(name) ~= "" then return trim(name) end
			end
		end
	end
end

local function spellOf(spellID, game)
	local scanner, data = game.spellTooltip(spellID)
	if not scanner then return end
	local ok, model = pcall(ns.TooltipTypes[SPELL].read, scanner, data, game)
	if ok then return model end
end

local function imbueOf(tooltip, game)
	local slot, owner = slotOf(tooltip)
	local imbue = slot and shownBy(owner, game.weaponImbues(slot))
	if imbue then return slot, imbue end
end

local function claimImbue(tooltip)
	return imbueOf(tooltip, ns.Game) ~= nil
end

local function imbueKey(tooltip)
	local slot, imbue = imbueOf(tooltip, ns.Game)
	if not slot then return end
	return table.concat({ slot, imbue.enchantID or "", imbue.remaining and remainingText(imbue.remaining) or "",
		imbue.charges or "" }, ":")
end

local function readImbue(tooltip, data, game)
	if not util.canModify(tooltip) then return end
	local slot, imbue = imbueOf(tooltip, game)
	if not slot then return end
	local known = ns.imbues and ns.imbues[imbue.enchantID]
	local spell = known and spellOf(known[1], game)
	if not spell then
		local name = nameOf(data)
		if not name then return end
		spell = ui.spellModel({ name = name, icon = game.slotIcon(slot) })
	end
	local model = { spell = spell, slot = slot, charges = imbue.charges }
	local left = imbue.remaining
	if left and left > 0 then
		model.remaining = remainingText(left)
		model.expires = (GetTime and GetTime() or 0) + left
		model.duration = known and math.max(known[2], left) or nil
	end
	return model
end

local function badgesOf(model)
	local list = {}
	local slotName = rawget(_G, SLOT_NAMES[model.slot])
	if type(slotName) == "string" then list[#list + 1] = { slotName, MUTED } end
	local chgFmt = rawget(_G, "ITEM_SPELL_CHARGES")
	if model.charges and model.charges > 0 and type(chgFmt) == "string" then
		list[#list + 1] = { util.fill(chgFmt, tostring(model.charges)), MUTED }
	end
	return list
end

local function imbueView(panel, model)
	local view = ui.spellView(panel, model.spell, function(sections, color)
		ui.timeSections(sections, model, color)
	end)
	local bdg = view.header[2] and view.header[2].badges
	if bdg then
		for _, badge in ipairs(badgesOf(model)) do bdg[#bdg + 1] = badge end
	end
	return view
end

local function renderImbue(panel, tooltip, model)
	ui.renderView(panel, tooltip, imbueView(panel, model))
end

ui.imbueModel = function(fields)
	fields.spell = ui.spellModel(fields.spell or {})
	return fields
end
ui.defineTooltipType(IMBUE, { read = readImbue, render = renderImbue, key = imbueKey, option = "imbuePanels",
	linesOnly = true, claims = ITEM, claim = claimImbue })
