-- Players, NPCs, and Pets / Minions as a panel, with faction/dragon watermarks and AzerothRoute Mount/QuestDB sections.
-- Adapted from PrettyTooltip v1.5.2 (MIT License, Copyright (c) 2026 FallenShard) for AzerothRoute.
local _, _ar = ...
local ns = _ar.TT
local ui = ns.ui
local UNIT = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
if not (ui and UNIT and ui.renderView) then return end

local descriptor = {}
local util = ns.util
local AZ = ns.AzerothSections
local tooltipData = ns.TooltipData
local colors = ns.Palette.roles
local isSecret, safeText, trim, hex = util.isSecret, util.safeText, util.trim, util.hex
local unformat = util.unformat
local formats = ns.Locale.formats
local L = ns.L
local get = util.call
local LINE = (Enum and Enum.TooltipDataLineType) or {}
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ICON_SIZE = 38
local TINT_STRENGTH = .7
local TAPPED = { .55, .55, .55 }
local DETAIL_COLOR = colors.detail
local MUTED = colors.caption
local EXTRAS_RULE = { .50, .50, .54 }
local UNMET_COLOR = colors.unmet
local PET_COLOR = colors.pet or { .35, .88, .78 }
local MINION_COLOR = colors.minion or { .72, .56, .95 }
local REACTION = {
	{ 1, .27, .22 }, { 1, .27, .22 }, { 1, .50, .20 }, { 1, .82, .20 },
	{ .30, .85, .35 }, { .30, .85, .35 }, { .30, .85, .35 }, { .30, .85, .35 },
}

local function strGlobal(val, fallback)
	return type(val) == "string" and val or fallback
end

local function isType(lineType, name)
	return LINE ~= nil and LINE[name] ~= nil and lineType == LINE[name]
end

local BADGES = {
	elite = { strGlobal(ELITE, "Elite"), { .95, .78, .30 } },
	rareelite = { formats.rareElite or "Rare Elite", { .70, .80, .95 } },
	rare = { formats.rare or "Rare", { .70, .80, .95 } },
	worldboss = { strGlobal(BOSS, "Boss"), { 1, .35, .25 } },
}

local RANKS = {}
for _, rank in ipairs({ { strGlobal(BOSS, "Boss"), "worldboss" }, { strGlobal(ELITE, "Elite"), "elite" },
	{ formats.rare, "rare" }, { formats.rareElite, "rareelite" } }) do
	if type(rank[1]) == "string" and rank[1] ~= "" then RANKS[rank[1]] = rank[2] end
end

local SHOWN_ELSEWHERE = {}
for _, word in pairs({ FACTION_ALLIANCE, FACTION_HORDE, PVP_ENABLED, DEAD, CORPSE, UNIT_SKINNABLE_LEATHER }) do
	if type(word) == "string" and word ~= "" then SHOWN_ELSEWHERE[word] = true end
end

local function levelKind(text)
	if type(TOOLTIP_UNIT_LEVEL_RACE_TYPE) == "string" then
		local level, race, kind = unformat(text, TOOLTIP_UNIT_LEVEL_RACE_TYPE)
		if level then return kind, level, race end
	end
	if type(TOOLTIP_UNIT_LEVEL_TYPE) == "string" then
		local level, kind = unformat(text, TOOLTIP_UNIT_LEVEL_TYPE)
		return kind, level
	end
end

local ART = ns.MEDIA_DIR
local FACTION_SIZE = { width = 200, height = 200, right = -44, top = -24, alpha = .12, coords = { 0, 1, 0, 1 } }
local function factionArt(file, color)
	return setmetatable({ file = ART .. file, color = color }, { __index = FACTION_SIZE })
end
local FACTION_ART = {
	Alliance = factionArt("faction-alliance", { .40, .60, 1 }),
	Horde = factionArt("faction-horde", { .90, .25, .20 }),
}

local DRAGON_HEIGHT, DRAGON_RIGHT, DRAGON_TOP, DRAGON_ALPHA = 229, -19, 17, .35
local ATLAS = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-"
local DRAGONS = {
	elite = { atlas = ATLAS .. "Gold", x = 0, y = 0 },
	worldboss = { atlas = ATLAS .. "Gold-Winged", x = 11, y = 5 },
	rare = { atlas = ATLAS .. "Rare-Silver", x = 0, y = 0 },
	rareelite = { atlas = ATLAS .. "Rare-Silver-Winged", x = 8, y = 8 },
}
local NO_TINT = { 1, 1, 1 }
local HEALTH_BEFORE, HEALTH_HEIGHT = 6, 6
local PARTS = { "unitName", "unitInfo", "unitBadges", "unitGuild", "unitRealm", "unitSkinning",
	"unitDetails", "petInfo", "unitQuests", "extras" }

local function unitFor(tooltip, guid, game)
	if isSecret(guid) then guid = nil end
	local _, unit = get(tooltip.GetUnit, tooltip)
	if type(unit) == "string" and game.unitExists(unit) and (not guid or game.unitGUID(unit) == guid) then
		return unit
	end
	if guid then
		unit = game.unitToken(guid)
		if type(unit) == "string" and game.unitExists(unit) then return unit end
	end
	if guid and game.unitExists("mouseover") and game.unitGUID("mouseover") == guid then
		return "mouseover"
	end
end

local function unitColor(unit, game)
	if game.unitIsPlayer(unit) then
		local _, classFile = game.unitClass(unit)
		return ns.Palette.classColor(classFile, game)
	end
	local reaction = game.unitReaction(unit, "player")
	return reaction and REACTION[reaction]
end

local function levelColor(level)
	if level == -1 then return UNMET_COLOR end
	return ns.Game.difficultyColor(level)
end

local SKINNABLE_COLOR = { .80, .62, .42 }
local LOOT_ICON = 14
local RARE = 5

local function skinningNeeded(level)
	if level <= 10 then return 1 end
	if level <= 20 then return (level - 10) * 10 end
	return level * 5
end

local function npcID(guid)
	if type(guid) ~= "string" then return end
	return tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
		or guid:match("^Vehicle%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
end

local function skinning(model, game)
	if not (model.dead and ns.hasData("skinningLoot")) then return end
	local creatureID = npcID(model.guid)
	local drops = creatureID and ns.skinningLoot(creatureID)
	if not (drops or model.skinnable) then return end
	local needed = type(model.level) == "number" and model.level > 0 and skinningNeeded(model.level) or nil
	if not (drops or needed) then return end
	local rows = {}
	for _, drop in ipairs(drops or {}) do
		local icon = game.itemIcon(drop[1])
		local count = drop[4] == drop[5] and "" or (" (" .. util.fill(L["%s to %s"], drop[4], drop[5]) .. ")")
		local name = game.itemName(drop[1]) or drop[2]
		rows[#rows + 1] = { left = (icon and ("|T" .. icon .. ":" .. LOOT_ICON .. "|t ") or "") .. name .. count,
			right = drop[3] .. "%", rare = drop[3] < RARE }
	end
	return { needed = needed, player = game.skill("Skinning"), rows = rows }
end

local function guildRealmIn(text, guild)
	if isSecret(text) or type(text) ~= "string" then return end
	local plain = trim(util.plainText(text))
	local inner, after = plain:match("^<(.*)>%-(.+)$")
	if inner then
		plain = inner .. "-" .. after
	else
		plain = plain:match("^<(.*)>$") or plain
	end
	if plain:sub(1, #guild + 1) ~= guild .. "-" then return end
	local realm = trim(plain:sub(#guild + 2))
	return realm ~= "" and realm or nil
end

local function readGuildRealm(model)
	local guild = model.guild
	if isSecret(guild) or type(guild) ~= "string" or guild == "" then return end
	if model.tag then
		local realm = guildRealmIn(model.tag, guild)
		if realm then
			model.guildRealm, model.tag = realm, nil
			return
		end
	end
	for index, row in ipairs(model.extras) do
		local realm = (row.right or "") == "" and guildRealmIn(row.left, guild)
		if realm then
			model.guildRealm = realm
			table.remove(model.extras, index)
			return
		end
	end
end

local function completeModel(model, unit, game, tooltip, data)
	if unit then
		model.isPlayer = game.unitIsPlayer(unit)
		model.level = game.unitLevel(unit)
		if model.isPlayer then
			model.className, model.classFile, model.classID = game.unitClass(unit)
			model.race = game.unitRace(unit)
			model.guild, model.guildRank = game.unitGuild(unit)
			model.faction = game.unitFaction(unit)
			model.afk, model.dnd = game.unitIsAFK(unit), game.unitIsDND(unit)
		else
			model.creature = game.unitCreatureType(unit)
			model.creatureFamily = model.creatureFamily or (game.unitCreatureFamily and game.unitCreatureFamily(unit))
			model.classification = game.unitClassification(unit)
			local controlled = game.unitIsPlayerControlled and game.unitIsPlayerControlled(unit)
			local otherPet = game.unitIsOtherPlayersPet and game.unitIsOtherPlayersPet(unit)
			if controlled or otherPet or model.owner ~= nil then
				model.isPet = true
				model.isOwnPet = unit == "pet" or (game.unitIsUnit and game.unitIsUnit(unit, "pet") == true) or false
			end
		end
		model.pvp = game.unitIsPVP(unit)
		model.dead = game.unitIsDead(unit)
		model.reaction = game.unitReaction(unit, "player")
		model.tapped = game.unitIsTapDenied(unit)
		local target = unit .. "target"
		if game.unitExists(target) then
			model.target = game.unitName(target)
			model.targetIsYou = game.unitIsUnit(target, "player")
			model.targetColor = unitColor(target, game)
		end
	elseif model.owner and not model.isPlayer then
		model.isPet = true
	end

	-- Dedicated Pet / Minion detail enrichment
	if not model.isPlayer and model.isPet and model.isOwnPet and ns.option("arPetSection", "unit") then
		model.petLoyalty = model.petLoyalty or (game.petLoyalty and game.petLoyalty())
		model.petFood = model.petFood or (game.petFoodTypes and game.petFoodTypes())
		if not model.petHappiness and game.petHappiness then
			local hap, dmgPct, rate = game.petHappiness()
			if type(hap) == "number" then
				model.petHappiness = { state = hap, damage = dmgPct, rate = rate }
			end
		end
	end

	if model.isPlayer then readGuildRealm(model) end
	if not model.isPlayer and not model.tag and model.levelIndex then
		for index, row in ipairs(model.extras) do
			if row.lineIndex and row.lineIndex < model.levelIndex and (row.right or "") == "" then
				model.tag = trim(row.left)
				table.remove(model.extras, index)
				break
			end
		end
	end
	local rank = not model.isPlayer and model.levelLine and RANKS[levelKind(model.levelLine) or ""]
	if rank then model.classification = rank end

	local shown = {}
	for _, value in ipairs({ model.guild or false, model.className or false, model.race or false,
		model.creature or false, model.creatureFamily or false }) do
		if value then shown[value] = true end
	end
	for index = #model.extras, 1, -1 do
		local row = model.extras[index]
		if (row.right or "") == "" and shown[(trim(row.left):gsub("^<(.*)>$", "%1"))] then
			table.remove(model.extras, index)
		end
	end

	if not model.isPlayer and not model.isPet and model.levelIndex then
		for index, row in ipairs(model.extras) do
			if row.lineIndex == model.levelIndex + 1 and (row.right or "") == ""
				and not (type(ITEM_REQ_SKILL) == "string" and unformat(trim(row.left), ITEM_REQ_SKILL)) then
				model.factionName = trim(row.left)
				table.remove(model.extras, index)
				break
			end
		end
	end

	model.skinning = model.skinning or skinning(model, game)

	-- First-class AzerothRoute Mount & QuestDB sections
	if AZ and unit then
		model.arMounts = model.isPlayer and AZ.unitMountRows(unit) or nil
		local id = npcID(model.guid)
		if not model.isPlayer and id then
			model.arQuests = AZ.questRows("unit", id)
		end
	end

	if model.isPlayer then
		model.color = ns.Palette.classColor(model.classFile, game)
	elseif model.tapped then
		model.color = TAPPED
	elseif model.isPet and ns.option("arPetSection", "unit") then
		local isHunterPet = model.isOwnPet or model.petHappiness or model.creatureFamily or model.petLoyalty
		model.color = isHunterPet and PET_COLOR or MINION_COLOR
	else
		model.color = model.reaction and REACTION[model.reaction]
	end

	local extension = descriptor.extension
	if extension and extension.afterRead then
		extension.afterRead(model, { nativeTooltip = tooltip, data = data, game = game, rootModel = model })
	end
	return model
end

local function unitKey(_, data)
	if not data or isSecret(data.guid) then return end
	return data.guid
end

local function readUnit(tooltip, data, game)
	if isSecret(data) or not data or isSecret(data.lines) or not data.lines then return end
	local unit = unitFor(tooltip, data.guid, game)
	local model = { quests = {}, extras = {}, lineIndices = {}, unit = unit,
		guid = not isSecret(data.guid) and data.guid or nil }
	for _, line in ipairs(data.lines) do
		if isSecret(line) or not line or isSecret(line.type) or isSecret(line.lineIndex) then return end
		if line.lineIndex then
			local left, right = safeText(line.leftText), safeText(line.rightText)
			if not left or not right then return end
			model.lineIndices[line.lineIndex] = true
			local text = trim(left)
			if not model.name then
				model.name = text
			elseif text ~= "" or right ~= "" then
				if type(TOOLTIP_UNIT_LEVEL) == "string" and unformat(text, TOOLTIP_UNIT_LEVEL) then
					local kind, level, race = levelKind(text)
					model.levelLine, model.levelIndex = text, line.lineIndex
					if type(PLAYER) == "string" and kind == PLAYER then
						model.levelLine = race and type(TOOLTIP_UNIT_LEVEL_RACE) == "string"
							and util.fill(TOOLTIP_UNIT_LEVEL_RACE, level, race)
							or util.fill(TOOLTIP_UNIT_LEVEL, level)
					end
				elseif text:match("^<.+>$") and not model.tag then
					model.tag = text
				elseif type(UNIT_SKINNABLE_LEATHER) == "string" and text == UNIT_SKINNABLE_LEATHER then
					model.skinnable, model.skinnableColor = true, util.rgb(line.leftColor)
				elseif SHOWN_ELSEWHERE[text] then
					-- Shown as badges
				elseif isType(line.type, "UnitOwner") then
					model.owner = text
				elseif isType(line.type, "QuestTitle") then
					tooltipData.add(model.quests, left, right)
					model.quests[#model.quests].title = true
				elseif isType(line.type, "QuestObjective") or isType(line.type, "QuestPlayer") then
					tooltipData.add(model.quests, left, right)
					if not isSecret(line.completed) then
						model.quests[#model.quests].completed = line.completed == true
					end
				else
					tooltipData.add(model.extras, left, right)
					local row = model.extras[#model.extras]
					row.color, row.rightColor = tooltipData.colorOf(line.leftColor), tooltipData.colorOf(line.rightColor)
					row.lineIndex = line.lineIndex
				end
			end
		end
	end
	if not model.name or model.name == "" then return end
	local appended = tooltipData.appendedRows(tooltip, model.lineIndices, AZ and AZ.SKIP_UNIT or nil)
	if not appended then return end
	tooltipData.addExtras(model.extras, appended)
	return completeModel(model, unit, game, tooltip, data)
end

local function levelBadge(model, hasIcon)
	if not hasIcon or type(model.level) ~= "number" or not ns.option("unitLevelBadge") then return end
	return model.level == -1 and "??" or tostring(model.level)
end

local function infoText(model, plated)
	local class = model.specClass or trim(table.concat({ model.spec or "", model.className or "" }, " "))
	local what
	if model.isPlayer then
		what = table.concat({ model.race or "", class }, " ")
	elseif model.isPet and model.creatureFamily then
		what = model.creature and (model.creatureFamily .. " \194\183 " .. model.creature) or model.creatureFamily
	else
		what = model.creature or ""
	end
	local info
	if plated then
		info = trim(what)
	elseif not model.level then
		info = model.levelLine or ""
	else
		local level = model.level
		local levelText = level == -1 and "??" or tostring(level)
		local color = levelColor(level)
		if color then levelText = "|cff" .. hex(color) .. levelText .. "|r" end
		local lvlFmt = type(TOOLTIP_UNIT_LEVEL_RACE) == "string" and TOOLTIP_UNIT_LEVEL_RACE or "Level %s %s"
		info = trim(util.fill(lvlFmt, levelText, what))
	end
	local tag = not model.isPlayer and model.tag and model.tag:gsub("^<(.*)>$", "%1")
	if tag and tag ~= "" then info = info ~= "" and (info .. " \194\183 " .. tag) or tag end
	return info ~= "" and info or nil
end

local function badges(model)
	local list = {}
	if model.isPet and ns.option("arPetSection", "unit") then
		local isHunterPet = model.isOwnPet or model.petHappiness or model.creatureFamily or model.petLoyalty
		list[#list + 1] = {
			isHunterPet and util.upper(L["Pet"]) or util.upper(L["Minion"]),
			isHunterPet and PET_COLOR or MINION_COLOR,
		}
	end
	local classification = model.classification and BADGES[model.classification]
	if classification then list[#list + 1] = classification end
	if model.pvp then list[#list + 1] = { strGlobal(PVP_ENABLED, "PvP"), { 1, .45, .35 } } end
	if model.afk then list[#list + 1] = { L["AFK"], MUTED } end
	if model.dnd then list[#list + 1] = { L["DND"], MUTED } end
	if model.dead then list[#list + 1] = { strGlobal(DEAD, "Dead"), TAPPED } end
	local skin = model.skinning
	if skin or model.skinnable then
		list[#list + 1] = { strGlobal(UNIT_SKINNABLE_LEATHER, "Skinnable"), model.skinnableColor
			or (skin and ns.Palette.skillUpColor(skin.needed, skin.player)) or SKINNABLE_COLOR }
	end
	return list
end

local function guildText(model)
	if model.guild then
		local guild, rank = "<" .. model.guild .. ">", model.guildRank
		if ns.option("unitGuildRank") and not isSecret(rank) and type(rank) == "string" and rank ~= "" then
			return util.fill(L["%s of %s"], rank, guild)
		end
		return guild
	end
	if model.isPlayer then return model.tag end
	if model.isPet and model.owner and ns.option("arPetSection", "unit") then
		return model.owner
	end
end

local HAPPINESS_STATES = {
	[1] = { label = L["Unhappy"], color = { 1.00, .34, .28 } },
	[2] = { label = L["Content"], color = { .95, .78, .30 } },
	[3] = { label = L["Happy"], color = { .36, .88, .42 } },
}

local function petDetailRows(model)
	if not (model.isPet and ns.option("arPetSection", "unit")) then return {} end
	local rows = {}
	if model.owner then
		rows[#rows + 1] = { left = L["Owner"], right = model.owner, rightColor = { .92, .88, .80 } }
	end
	if model.creatureFamily then
		rows[#rows + 1] = { left = L["Family"], right = model.creatureFamily, rightColor = PET_COLOR }
	end
	if model.petLoyalty and model.petLoyalty ~= "" then
		rows[#rows + 1] = { left = L["Loyalty"], right = model.petLoyalty, rightColor = { .82, .88, .96 } }
	end
	if model.petHappiness then
		local h = model.petHappiness
		local state = HAPPINESS_STATES[h.state or 2] or HAPPINESS_STATES[2]
		local dmg = type(h.damage) == "number" and (" (" .. math.floor(h.damage * 100 + .5) .. "%)") or ""
		rows[#rows + 1] = {
			left = L["Happiness"],
			right = state.label .. dmg,
			rightColor = state.color,
		}
	end
	if model.petFood and model.petFood ~= "" then
		rows[#rows + 1] = { left = L["Diet"], right = model.petFood, rightColor = { .84, .82, .74 } }
	end
	return rows
end

local function detailRows(model)
	local rows = {}
	if model.owner and not (model.isPet and ns.option("arPetSection", "unit")) then
		rows[#rows + 1] = { left = model.owner, right = "" }
	end
	if model.target then
		rows[#rows + 1] = model.targetIsYou
			and { left = strGlobal(TARGET, "Target"), right = strGlobal(YOU, "YOU"), rightColor = UNMET_COLOR }
			or { left = strGlobal(TARGET, "Target"), right = model.target, rightColor = model.targetColor }
	end
	return rows
end

local function showWatermark(panel, art)
	local mark = panel.watermark
	if not mark then
		mark = panel:CreateTexture(nil, "BORDER", nil, 3)
		panel.watermark = mark
	end
	local inset = panel.inset or 1
	local width, height = panel:GetWidth(), panel:GetHeight()
	local w, h = art.width, art.height
	local left, top = width - w - art.right, art.top
	local x0, x1 = math.max(left, inset), math.min(left + w, width - inset)
	local y0, y1 = math.max(top, inset), math.min(top + h, height - inset)
	if x1 <= x0 or y1 <= y0 then
		mark:Hide()
		return
	end
	local u0, u1, v0, v1 = art.coords[1], art.coords[2], art.coords[3], art.coords[4]
	local function u(x) return u0 + (u1 - u0) * (x - left) / w end
	local function v(y) return v0 + (v1 - v0) * (y - top) / h end
	mark:SetTexture(art.file)
	if mark.SetTexCoord then mark:SetTexCoord(u(x0), u(x1), v(y0), v(y1)) end
	mark:ClearAllPoints()
	mark:SetPoint("TOPLEFT", panel, "TOPLEFT", x0, -y0)
	mark:SetSize(x1 - x0, y1 - y0)
	mark:SetVertexColor(art.color[1], art.color[2], art.color[3], art.alpha)
	mark:Show()
end

local function dragonArt(classification, game)
	local dragon = DRAGONS[classification]
	local info = dragon and game.atlasInfo(dragon.atlas)
	local elite = info and game.atlasInfo(DRAGONS.elite.atlas)
	if not elite then return end
	local scale = DRAGON_HEIGHT / elite.height
	return {
		file = info.file,
		coords = { info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord },
		width = info.width * scale, height = info.height * scale,
		right = DRAGON_RIGHT - dragon.x * scale, top = DRAGON_TOP + dragon.y * scale,
		alpha = DRAGON_ALPHA, color = NO_TINT,
	}
end

local function skinningRows(skin)
	local rows = {}
	if skin.needed then
		rows[1] = { left = util.fill(L["Requires %s %s"], ns.Locale.skillName("Skinning"), skin.needed),
			right = skin.player and util.fill(L["Your skill %s"], skin.player) or "",
			color = ns.Palette.skillUpColor(skin.needed, skin.player) or DETAIL_COLOR, rightColor = colors.caption }
	end
	for _, row in ipairs(skin.rows) do
		rows[#rows + 1] = { left = row.left, right = row.right, color = row.rare and colors.caption or nil,
			rightColor = row.rare and colors.caption or nil }
	end
	return rows
end

local function unitView(panel, model, healthBar)
	local styles = {}
	for _, key in ipairs(PARTS) do styles[key] = ui.styleOf(key, "unit") end
	local color = model.color or colors.neutral
	local hasIcon = ns.option("iconUnits") and (model.unit or model.iconPath) and true or false
	local plate = levelBadge(model, hasIcon)

	local header = { { text = model.name, style = styles.unitName, color = color, gap = 2 } }
	local guild = guildText(model)
	if guild then
		local realm = model.guild and model.guildRealm and ns.option("unitRealm")
			and { text = model.guildRealm, style = styles.unitRealm, color = DETAIL_COLOR } or nil
		header[#header + 1] = { text = guild, style = styles.unitGuild,
			color = { color[1] * .5 + .5, color[2] * .5 + .5, color[3] * .5 + .5 }, after = realm, gap = 2 }
	end
	local info = infoText(model, plate ~= nil)
	if info then header[#header + 1] = { text = info, style = styles.unitInfo, color = DETAIL_COLOR, gap = 4 } end
	if model.factionName then
		header[#header + 1] = { text = model.factionName, style = styles.unitInfo, color = DETAIL_COLOR, gap = 4 }
	end
	header[#header + 1] = { badges = badges(model), style = styles.unitBadges, before = 1, gap = 4 }

	local sections = {}
	local petRows = petDetailRows(model)
	if #petRows > 0 then
		sections[#sections + 1] = { separator = { divider = ui.GOLD_RULE }, kind = "rows", rows = petRows,
			style = styles.petInfo or styles.unitDetails, color = { .78, .92, .88 }, gap = 2 }
	end
	local details = detailRows(model)
	if #details > 0 then
		sections[#sections + 1] = { separator = #sections > 0 and { rule = EXTRAS_RULE } or { divider = ui.GOLD_RULE },
			kind = "rows", rows = details, style = styles.unitDetails, color = DETAIL_COLOR, gap = 2 }
	end
	if model.arMounts and #model.arMounts > 0 and ns.option("arSourcesSection", "unit") then
		sections[#sections + 1] = { separator = #sections > 0 and { rule = EXTRAS_RULE } or { divider = ui.GOLD_RULE },
			kind = "rows", rows = model.arMounts, style = styles.unitDetails, color = DETAIL_COLOR, gap = 2 }
	end
	local skin = model.skinning
	if skin and ns.showsDetail("gatheringLoot", panel) then
		sections[#sections + 1] = { separator = #sections > 0 and { rule = EXTRAS_RULE } or { divider = ui.GOLD_RULE },
			kind = "rows", rows = skinningRows(skin), style = styles.unitSkinning, color = DETAIL_COLOR, gap = 2 }
	end
	if #model.quests > 0 then
		local quests = {}
		for index, row in ipairs(model.quests) do
			quests[index] = row.title and { left = row.left, right = row.right, color = colors.quest }
				or { left = row.left, right = row.right, color = row.completed and colors.done or colors.objective, indent = 8 }
		end
		sections[#sections + 1] = { separator = { divider = ui.GOLD_RULE },
			kind = "rows", rows = quests, style = styles.unitQuests, gap = 2 }
	end
	if model.arQuests and #model.arQuests > 0 and ns.option("arQuestsSection", "unit") then
		sections[#sections + 1] = { separator = #sections > 0 and { rule = EXTRAS_RULE } or { divider = ui.GOLD_RULE },
			kind = "rows", rows = model.arQuests, style = styles.unitQuests, color = colors.quest, gap = 2 }
	end
	local extras = ui.withID(panel, model.extras, L["NPC ID: %s"], npcID(model.guid))
	if #extras > 0 then
		sections[#sections + 1] = { separator = #sections > 0 and { rule = EXTRAS_RULE } or { space = 4 },
			kind = "rows", rows = extras, style = styles.extras, color = ui.EXTRA_COLOR, gap = 2, wrap = true }
	end
	if healthBar then
		sections[#sections + 1] = { separator = { space = HEALTH_BEFORE }, kind = "custom", draw = function(p, y)
			p.healthTop = y
			return y + HEALTH_HEIGHT
		end }
	end
	return {
		tooltipType = "unit",
		color = color,
		tint = model.color,
		strength = TINT_STRENGTH,
		icon = hasIcon and (model.iconPath or WHITE) or nil,
		iconSize = ICON_SIZE,
		portrait = hasIcon and model.unit or nil,
		badge = plate,
		badgeColor = model.level and levelColor(model.level),
		header = header,
		sections = sections,
	}
end

local lent
local hookedHealthBars = setmetatable({}, { __mode = "k" })

local function placeBar(bar, panel)
	local top = -ui.snap(panel, panel.healthTop)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", panel, "TOPLEFT", ui.pad(panel), top)
	bar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -ui.pad(panel), top)
	bar:SetHeight(HEALTH_HEIGHT)
end

local function placeHealthBar()
	if not (lent and lent.panel.healthTop and util.canModify(lent.bar)) then return end
	lent.placing = true
	pcall(placeBar, lent.bar, lent.panel)
	lent.placing = false
end

local function returnHealthBar(panel)
	panel.release = nil
	if not (lent and lent.panel == panel) then return end
	if not util.canModify(lent.bar) or not util.canModify(lent.parent) then
		lent.returnPending = true
		return
	end
	local bar = lent.bar
	lent.placing = true
	local ok = pcall(function()
		bar:SetParent(lent.parent)
		bar:ClearAllPoints()
		for _, point in ipairs(lent.points) do bar:SetPoint(unpack(point)) end
		bar:SetHeight(lent.height)
	end)
	lent.placing = false
	if ok then lent = nil else lent.returnPending = true end
end

local healthBarRestore = CreateFrame("Frame")
healthBarRestore:RegisterEvent("PLAYER_REGEN_ENABLED")
healthBarRestore:SetScript("OnEvent", ui.probe("unit health bar return", function()
	if lent and lent.returnPending then returnHealthBar(lent.panel) end
end))

local function lendHealthBar(panel, bar)
	if not util.canModify(bar) then return end
	if not (lent and lent.panel == panel) then
		local points, height = util.framePoints(bar), util.number(bar:GetHeight())
		local parent = bar:GetParent()
		if not points or not height or not util.canModify(parent) then return end
		lent = { bar = bar, panel = panel, parent = parent, points = points, height = height }
		if not hookedHealthBars[bar] then
			hooksecurefunc(bar, "SetPoint", ui.probe("unit health bar SetPoint", function()
				if lent and lent.bar == bar and not lent.placing then placeHealthBar() end
			end))
			hookedHealthBars[bar] = true
		end
		if not panel.returnsHealthBar then
			panel:HookScript("OnHide", ui.probe("unit OnHide", function(hidden)
				if not hidden:IsShown() then returnHealthBar(hidden) end
			end))
			panel.returnsHealthBar = true
		end
	end
	lent.returnPending = nil
	panel.release = returnHealthBar
	local ok = pcall(bar.SetParent, bar, panel)
	if not ok then returnHealthBar(panel); return end
	placeHealthBar()
end

local SAMPLE_BAR = "Interface\\TargetingFrame\\UI-StatusBar"

local function hideSampleHealth(panel)
	panel.release = nil
	if panel.sampleHealth then panel.sampleHealth:Hide() end
end

local function showSampleHealth(panel, share)
	local bar = panel.sampleHealth
	if not bar then
		bar = CreateFrame("StatusBar", nil, panel)
		local texture = GameTooltipStatusBar and GameTooltipStatusBar.GetStatusBarTexture
			and GameTooltipStatusBar:GetStatusBarTexture()
		if bar.SetStatusBarTexture then bar:SetStatusBarTexture(texture and texture:GetTexture() or SAMPLE_BAR) end
		if bar.SetStatusBarColor then bar:SetStatusBarColor(0, 1, 0) end
		if bar.SetMinMaxValues then bar:SetMinMaxValues(0, 1) end
		panel.sampleHealth = bar
	end
	if bar.SetValue then bar:SetValue(share) end
	placeBar(bar, panel)
	bar:Show()
	panel.release = hideSampleHealth
end

local function renderUnit(panel, tooltip, model)
	local shown = ns.option("unitHealthBar")
	local bar = shown and tooltip == GameTooltip and rawget(_G, "GameTooltipStatusBar")
	if not (type(bar) == "table" and bar.IsShown and util.canModify(bar) and bar:IsShown() == true) then bar = nil end
	local sample = shown and panel.isPreview and model.healthShare
	panel.healthTop = nil
	ui.renderView(panel, tooltip, unitView(panel, model, bar ~= nil or sample ~= nil))
	local art
	if model.isPlayer then
		art = FACTION_ART[model.faction]
	else
		art = dragonArt(model.classification, ns.Game)
	end
	if art then showWatermark(panel, art) end
	if panel.healthTop then
		if bar then
			lendHealthBar(panel, bar)
		elseif sample then
			showSampleHealth(panel, sample)
		end
	end
end

ui.unitModel = function(fields)
	for _, list in ipairs({ "quests", "extras" }) do fields[list] = fields[list] or {} end
	return completeModel(fields, nil, ns.Game)
end

local function details(model, context)
	local rows = {}
	if model.skinning and ns.showsDetail("gatheringLoot", context) then
		for _, row in ipairs(skinningRows(model.skinning)) do
			row.color = row.color or DETAIL_COLOR
			rows[#rows + 1] = row
		end
	end
	rows[#rows + 1] = ui.idRow(context, L["NPC ID: %s"], npcID(model.guid))
	return rows
end

descriptor.read = readUnit
descriptor.render = renderUnit
descriptor.key = unitKey
descriptor.option = "unitPanels"
descriptor.alwaysRedraw = true
descriptor.details = details
descriptor.detailKeys = { "gatheringLoot", "showIDs" }
ui.defineTooltipType(UNIT, descriptor)
