-- AzerothRoute opt-in Combat Auras monitor (3 dynamic lanes: Active Buffs/Procs,
-- Target DoTs with Pandemic curves/ticks, Missing-Buff clip alerts + AddAuraSound) (GPL-3.0-only).
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local CC = ns.CombatCore

local CA = {}
ns.CombatAuras = CA

local PREFIX = "auras."
local floor, max, min = math.floor, math.max, math.min
local readable = (CC and CC.Readable) or (Compat and Compat.Readable) or function(v) return v end

CA.DEFAULT_POS = {
	combatBuffs = { "CENTER", "CENTER", 0, -90 },
	combatDots = { "CENTER", "CENTER", 0, -50 },
	combatMissing = { "CENTER", "CENTER", 0, 120 },
}

CA.CLASS_PRESETS = {
	WARRIOR = {
		buffs = {
			{ spellID = 6673, pandemic = 15 },  -- Battle Shout
			{ spellID = 12880, pandemic = 3 },  -- Enrage
			{ spellID = 12966, pandemic = 3 },  -- Flurry
			{ spellID = 12328, pandemic = 3 },  -- Sweeping Strikes
		},
		dots = {
			{ spellID = 772, pandemic = 4 },    -- Rend
			{ spellID = 7386, pandemic = 5 },   -- Sunder Armor
			{ spellID = 6343, pandemic = 5 },   -- Thunder Clap
			{ spellID = 1160, pandemic = 5 },   -- Demoralizing Shout
		},
		missing = {
			{ spellID = 6673 },                 -- Battle Shout
		},
	},
	PALADIN = {
		buffs = {
			{ spellID = 21084, pandemic = 5 },  -- Seal of Righteousness
			{ spellID = 20375, pandemic = 5 },  -- Seal of Command
			{ spellID = 20050, pandemic = 4 },  -- Vengeance
			{ spellID = 31884, pandemic = 3 },  -- Avenging Wrath
		},
		dots = {
			{ spellID = 20185, pandemic = 4 },  -- Judgement of Light
			{ spellID = 20186, pandemic = 4 },  -- Judgement of Wisdom
			{ spellID = 21183, pandemic = 4 },  -- Judgement of the Crusader
		},
		missing = {
			{ spellID = 19740 },                -- Blessing of Might
			{ spellID = 465 },                  -- Devotion Aura
		},
	},
	HUNTER = {
		buffs = {
			{ spellID = 3045, pandemic = 3 },   -- Rapid Fire
			{ spellID = 19574, pandemic = 3 },  -- Bestial Wrath
			{ spellID = 6150, pandemic = 3 },   -- Quick Shots
		},
		dots = {
			{ spellID = 1978, pandemic = 4 },   -- Serpent Sting
			{ spellID = 1130, pandemic = 10 },  -- Hunter's Mark
			{ spellID = 3034, pandemic = 3 },   -- Viper Sting
		},
		missing = {
			{ spellID = 13165 },                -- Aspect of the Hawk
			{ spellID = 19506 },                -- Trueshot Aura
		},
	},
	ROGUE = {
		buffs = {
			{ spellID = 5171, pandemic = 5 },   -- Slice and Dice
			{ spellID = 13877, pandemic = 3 },  -- Blade Flurry
			{ spellID = 13750, pandemic = 3 },  -- Adrenaline Rush
		},
		dots = {
			{ spellID = 1943, pandemic = 4 },   -- Rupture
			{ spellID = 703, pandemic = 4 },    -- Garrote
			{ spellID = 8647, pandemic = 5 },   -- Expose Armor
		},
		missing = {
			{ spellID = 5171 },                 -- Slice and Dice
		},
	},
	PRIEST = {
		buffs = {
			{ spellID = 14751, pandemic = 3 },  -- Inner Focus
			{ spellID = 10060, pandemic = 3 },  -- Power Infusion
			{ spellID = 14893, pandemic = 4 },  -- Inspiration
			{ spellID = 15271, pandemic = 3 },  -- Spirit Tap
		},
		dots = {
			{ spellID = 589, pandemic = 5 },    -- Shadow Word: Pain
			{ spellID = 2944, pandemic = 5 },   -- Devouring Plague
			{ spellID = 15286, pandemic = 6 },  -- Vampiric Embrace
		},
		missing = {
			{ spellID = 1243 },                 -- Power Word: Fortitude
			{ spellID = 588 },                  -- Inner Fire
		},
	},
	SHAMAN = {
		buffs = {
			{ spellID = 16256, pandemic = 3 },  -- Flurry
			{ spellID = 16246, pandemic = 3 },  -- Clearcasting
			{ spellID = 16188, pandemic = 3 },  -- Nature's Swiftness
		},
		dots = {
			{ spellID = 8050, pandemic = 4 },   -- Flame Shock
			{ spellID = 17364, pandemic = 3 },  -- Stormstrike
		},
		missing = {
			{ spellID = 324 },                  -- Lightning Shield
		},
	},
	MAGE = {
		buffs = {
			{ spellID = 12536, pandemic = 3 },  -- Clearcasting
			{ spellID = 12042, pandemic = 3 },  -- Arcane Power
			{ spellID = 12043, pandemic = 3 },  -- Presence of Mind
			{ spellID = 11129, pandemic = 3 },  -- Combustion
			{ spellID = 12472, pandemic = 3 },  -- Icy Veins
		},
		dots = {
			{ spellID = 12654, pandemic = 2 },  -- Ignite
			{ spellID = 133, pandemic = 2 },    -- Fireball
			{ spellID = 12579, pandemic = 4 },  -- Winter's Chill
			{ spellID = 116, pandemic = 2 },    -- Frostbolt
		},
		missing = {
			{ spellID = 1459 },                 -- Arcane Intellect
			{ spellID = 7302 },                 -- Ice Armor
		},
	},
	WARLOCK = {
		buffs = {
			{ spellID = 17941, pandemic = 3 },  -- Shadow Trance
			{ spellID = 18288, pandemic = 3 },  -- Amplify Curse
			{ spellID = 34936, pandemic = 2 },  -- Backlash
		},
		dots = {
			{ spellID = 172, pandemic = 5 },    -- Corruption
			{ spellID = 980, pandemic = 5 },    -- Curse of Agony
			{ spellID = 348, pandemic = 4 },    -- Immolate
			{ spellID = 18265, pandemic = 5 },  -- Siphon Life
		},
		missing = {
			{ spellID = 706 },                  -- Demon Armor
		},
	},
	DRUID = {
		buffs = {
			{ spellID = 16870, pandemic = 3 },  -- Clearcasting
			{ spellID = 5217, pandemic = 2 },   -- Tiger's Fury
			{ spellID = 16689, pandemic = 5 },  -- Nature's Grasp
			{ spellID = 29166, pandemic = 4 },  -- Innervate
		},
		dots = {
			{ spellID = 8921, pandemic = 4 },   -- Moonfire
			{ spellID = 5570, pandemic = 4 },   -- Insect Swarm
			{ spellID = 1822, pandemic = 3 },   -- Rake
			{ spellID = 1079, pandemic = 4 },   -- Rip
			{ spellID = 770, pandemic = 6 },    -- Faerie Fire
		},
		missing = {
			{ spellID = 1126 },                 -- Mark of the Wild
			{ spellID = 467 },                  -- Thorns
		},
	},
}

local buffsLane, dotsLane, missingLane
local missingSlots = {}
local soundHandles = {}
local pandemicCurves = {}
local pendingRefresh = false

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function isEnabled()
	return ns.Get and ns.Get(PREFIX .. "combatEnabled") and true or false
end

local function getSetting(k, def)
	local v = ns.Get and ns.Get(PREFIX .. k)
	if v == nil then return def end
	return v
end

local function playerClass()
	if UnitClass then
		local _, cls = UnitClass("player")
		cls = readable(cls)
		if type(cls) == "string" and CA.CLASS_PRESETS[cls] then return cls end
	end
	return "WARRIOR"
end

function CA.GetClassPreset(classFile)
	return CA.CLASS_PRESETS[classFile or playerClass()] or CA.CLASS_PRESETS.WARRIOR
end

local function mergedEntries()
	local preset = CA.GetClassPreset()
	local out = { buffs = {}, dots = {}, missing = {} }
	local seen = { buffs = {}, dots = {}, missing = {} }
	for _, lane in ipairs({ "buffs", "dots", "missing" }) do
		for _, item in ipairs(preset[lane] or {}) do
			if item.spellID and not seen[lane][item.spellID] then
				seen[lane][item.spellID] = true
				out[lane][#out[lane] + 1] = item
			end
		end
	end
	local custom = getSetting("combatCustomSpells", {})
	if type(custom) == "table" then
		for _, item in ipairs(custom) do
			local lane = item and item.lane
			local id = item and tonumber(item.spellID)
			if lane and id and out[lane] and not seen[lane][id] then
				seen[lane][id] = true
				out[lane][#out[lane] + 1] = { spellID = id, pandemic = item.pandemic }
			end
		end
	end
	return out
end

local function extractIDs(list)
	local ids = {}
	for _, item in ipairs(list or {}) do
		if item.spellID then ids[#ids + 1] = item.spellID end
	end
	return ids
end

function CA.PandemicColorCurve(thresholdSec)
	local thr = max(0.5, tonumber(thresholdSec) or 4)
	if pandemicCurves[thr] then return pandemicCurves[thr] end
	if not (CC and CC.CreateColorCurve) then return nil end
	local ct = Enum and Enum.LuaCurveType and type(Enum.LuaCurveType.Step) == "number" and Enum.LuaCurveType.Step or 0
	local curve = CC.CreateColorCurve(ct, {
		{ 0, { 1.00, 0.30, 0.20, 1 } },
		{ thr, { 1.00, 1.00, 1.00, 1 } },
	})
	pandemicCurves[thr] = curve
	return curve
end

function CA.BuildPandemicTick(bar, durationObj, thresholdRatio)
	if not bar then return nil end
	local ratio = max(0.05, min(0.95, tonumber(thresholdRatio) or 0.30))
	local holder = CreateFrame("Frame", nil, bar)
	holder:SetAllPoints(bar)

	local posBar = CreateFrame("StatusBar", nil, holder)
	posBar:SetAllPoints(holder)
	if posBar.SetReverseFill then posBar:SetReverseFill(true) end
	if posBar.SetMinMaxValues then posBar:SetMinMaxValues(0, 1) end
	if posBar.SetValue then posBar:SetValue(ratio) end
	if posBar.SetAlpha then posBar:SetAlpha(0) end
	if durationObj and CC and CC.SetTimerDuration then
		CC.SetTimerDuration(posBar, durationObj, true, false)
	end

	local mark = holder:CreateTexture(nil, "OVERLAY")
	mark:SetTexture(CC and CC.Media and CC.Media("white") or "Interface\\Buttons\\WHITE8x8")
	mark:SetVertexColor(1, 0.85, 0.25, 0.95)
	mark:SetWidth(2)
	local fillTex = posBar.GetStatusBarTexture and posBar:GetStatusBarTexture()
	if fillTex then
		mark:SetPoint("TOP", fillTex, "TOPLEFT", 0, 0)
		mark:SetPoint("BOTTOM", fillTex, "BOTTOMLEFT", 0, 0)
	else
		mark:SetPoint("TOP", holder, "TOP", 0, 0)
		mark:SetPoint("BOTTOM", holder, "BOTTOM", 0, 0)
	end
	holder._posBar = posBar
	holder._mark = mark
	return holder
end

local function posFor(id)
	local saved = ns.Get and ns.Get(PREFIX .. "pos." .. id)
	if type(saved) == "table" and type(saved[1]) == "string" and type(saved[3]) == "number" and type(saved[4]) == "number" then
		return saved[1], saved[2] or saved[1], saved[3], saved[4]
	end
	local def = CA.DEFAULT_POS[id] or CA.DEFAULT_POS.combatBuffs
	return def[1], def[2], def[3], def[4]
end

local function applyPos(frame, id)
	if not frame or inCombat() then return end
	local p, rp, x, y = posFor(id)
	frame:ClearAllPoints()
	frame:SetPoint(p, UIParent, rp, x, y)
end

local function laneSize()
	local sz = max(20, min(64, floor(tonumber(getSetting("combatIconSize", 34)) or 34)))
	return sz, 4
end

local function spellTexture(spellID)
	local cs = rawget(_G, "C_Spell")
	if cs and type(cs.GetSpellTexture) == "function" then
		local ok, tex = pcall(cs.GetSpellTexture, spellID)
		if ok and tex ~= nil then return tex end
	end
	return 134400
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

local function syncAuraSounds(lists)
	clearSounds()
	if not (isEnabled() and getSetting("combatSounds", true)) then return end
	local ca = rawget(_G, "C_UnitAuras")
	local en = rawget(_G, "Enum")
	local trig = en and en.UnitAuraSoundTrigger
	local trigVal = trig and type(trig.AuraApplied) == "number" and trig.AuraApplied or nil
	if not (ca and type(ca.AddAuraSound) == "function" and trigVal ~= nil) then return end

	for _, lane in ipairs({ "buffs", "missing" }) do
		for _, item in ipairs(lists[lane] or {}) do
			if item.spellID then
				local ok, sid = pcall(ca.AddAuraSound, trigVal, {
					unitToken = "player",
					spellID = item.spellID,
					throttleSeconds = 0.5,
				})
				if ok and sid ~= nil then
					if CC and CC.IsSecret and CC.IsSecret(sid) then
						if ca.RemoveAuraSound then pcall(ca.RemoveAuraSound, sid) end
					elseif type(sid) == "number" then
						soundHandles[#soundHandles + 1] = sid
					end
				end
			end
		end
	end
end

local function ensureLanes()
	if buffsLane and dotsLane and missingLane then return true end
	if inCombat() then
		pendingRefresh = true
		return false
	end
	local sz, gap = laneSize()
	local hasNative = CC and CC.HasAuraContainerSupport and CC.HasAuraContainerSupport()

	buffsLane = CreateFrame("Frame", "AzerothRouteCombatBuffs", UIParent)
	buffsLane:SetSize(sz * 8 + gap * 7, sz + 8)
	buffsLane:Hide()

	dotsLane = CreateFrame("Frame", "AzerothRouteCombatDots", UIParent)
	dotsLane:SetSize(sz * 8 + gap * 7, sz + 8)
	dotsLane:Hide()

	missingLane = CreateFrame("Frame", "AzerothRouteCombatMissing", UIParent)
	missingLane:SetSize(sz * 4 + gap * 3, sz + 8)
	missingLane:Hide()

	if hasNative then
		local bCont = CC.CreateAuraContainer(buffsLane, "player", (buffsLane:GetFrameLevel() or 1) + 2)
		if bCont then
			bCont:SetAllPoints(buffsLane)
			if bCont.SetFlowLayoutAxis then pcall(bCont.SetFlowLayoutAxis, bCont, 0) end
			if bCont.SetFlowLayoutSpacing then pcall(bCont.SetFlowLayoutSpacing, bCont, gap, gap) end
			buffsLane._auraContainer = bCont
			buffsLane._auraStore = {}
		end
		local dCont = CC.CreateAuraContainer(dotsLane, "target", (dotsLane:GetFrameLevel() or 1) + 2)
		if dCont then
			dCont:SetAllPoints(dotsLane)
			if dCont.SetFlowLayoutAxis then pcall(dCont.SetFlowLayoutAxis, dCont, 0) end
			if dCont.SetFlowLayoutSpacing then pcall(dCont.SetFlowLayoutSpacing, dCont, gap, gap) end
			dotsLane._auraContainer = dCont
			dotsLane._auraStore = {}
		end
	end
	return true
end

local function rebuildMissingSlots(missingList)
	local sz, gap = laneSize()
	local hasNative = CC and CC.HasAuraContainerSupport and CC.HasAuraContainerSupport()
	local count = #missingList
	if not inCombat() then
		missingLane:SetSize(max(sz, count * sz + max(0, count - 1) * gap), sz + 8)
	end
	for i, item in ipairs(missingList) do
		local slot = missingSlots[i]
		if not slot then
			slot = CreateFrame("Frame", nil, missingLane)
			missingSlots[i] = slot
		end
		slot:SetSize(sz, sz)
		slot:ClearAllPoints()
		slot:SetPoint("LEFT", missingLane, "LEFT", (i - 1) * (sz + gap), 0)
		slot._spellID = item.spellID

		if hasNative and not slot._container then
			-- Missing-Buff Clip Pattern (EverAuras): engine sizes container to 1px when absent vs W+1px when present;
			-- clipFrame anchored from container TOPRIGHT to slot BOTTOMRIGHT exposes icon ONLY when missing.
			local cont = CC.CreateAuraContainer(slot, "player", (slot:GetFrameLevel() or 1) + 1)
			if cont then
				cont:SetPoint("TOPLEFT", slot, "TOPLEFT", 0, 0)
				cont:SetHeight(sz)
				cont:Show()
				slot._container = cont
				slot._store = {}
			end
		end
		if not slot._clipFrame then
			local clip = CreateFrame("Frame", nil, slot)
			if clip.SetClipsChildren then clip:SetClipsChildren(true) end
			if slot._container then
				clip:SetPoint("TOPLEFT", slot._container, "TOPRIGHT", 0, 0)
				clip:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 0, 0)
			else
				clip:SetAllPoints(slot)
			end
			local bg = clip:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(0.05, 0.05, 0.06, 0.92)
			local icon = clip:CreateTexture(nil, "ARTWORK")
			icon:SetPoint("TOPLEFT", 1, -1)
			icon:SetPoint("BOTTOMRIGHT", -1, 1)
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			if CC and CC.Border then CC.Border(clip, 0.95, 0.72, 0.22, 0.95, 1) end
			slot._clipFrame = clip
			slot._icon = icon
		end

		if slot._icon and slot._icon.SetTexture then
			slot._icon:SetTexture(spellTexture(item.spellID))
		end
		if slot._container and CC and CC.ConfigureAuraGroup then
			local key = CC.ConfigureAuraGroup(slot._container, slot._store, "miss_" .. item.spellID, "HELPFUL", {
				maxFrameCount = 1,
				candidateFilters = { includeSpellIDs = { item.spellID } },
				initializeFrame = function(btn)
					if btn.SetSize then btn:SetSize(sz, sz) end
					if btn.SetAlpha then btn:SetAlpha(0) end
				end,
			})
			CC.DisableUnusedAuraGroups(slot._container, slot._store, key and { [key] = true } or {})
		end
		slot:Show()
		if CC and CC.Glow then CC.Glow.Show(slot._clipFrame, { color = { 1, 0.78, 0.24, 0.85 } }) end
	end
	for i = count + 1, #missingSlots do
		local slot = missingSlots[i]
		if slot._clipFrame and CC and CC.Glow then CC.Glow.Hide(slot._clipFrame) end
		slot:Hide()
	end
end

local function refreshFallbackMissing()
	if not (missingLane and missingLane:IsShown()) then return end
	local ca = rawget(_G, "C_UnitAuras")
	for _, slot in ipairs(missingSlots) do
		if slot._spellID and not slot._container then
			local present = false
			if ca and type(ca.GetPlayerAuraBySpellID) == "function" then
				local ok, data = pcall(ca.GetPlayerAuraBySpellID, slot._spellID)
				if ok and data ~= nil then present = true end
			end
			slot:SetShown(not present)
		end
	end
end

local function refreshAll()
	pendingRefresh = false
	local on = isEnabled()
	if on and not ensureLanes() then return end
	if not buffsLane then return end

	local lists = mergedEntries()
	local sz, gap = laneSize()
	local sortEnum = Enum and Enum.AuraContainerSortMethod and type(Enum.AuraContainerSortMethod.ExpirationOnly) == "number"
		and Enum.AuraContainerSortMethod.ExpirationOnly or 1
	local dirEnum = Enum and Enum.AuraContainerSortDirection and type(Enum.AuraContainerSortDirection.Normal) == "number"
		and Enum.AuraContainerSortDirection.Normal or 0

	if not inCombat() then
		local scale = max(0.5, min(2, tonumber(ns.Get and ns.Get("unitFrames.scale")) or 1))
		for id, f in pairs({ combatBuffs = buffsLane, combatDots = dotsLane, combatMissing = missingLane }) do
			f:SetScale(scale)
			applyPos(f, id)
		end
		buffsLane:SetShown(on and getSetting("combatShowBuffs", true))
		dotsLane:SetShown(on and getSetting("combatShowDots", true))
		missingLane:SetShown(on and getSetting("combatShowMissing", true))
	end

	if on then
		if buffsLane._auraContainer and CC and CC.ConfigureAuraGroup then
			local ids = extractIDs(lists.buffs)
			buffsLane._auraContainer:Show()
			if buffsLane._auraContainer.SetFlowLayoutSpacing then
				pcall(buffsLane._auraContainer.SetFlowLayoutSpacing, buffsLane._auraContainer, gap, gap)
			end
			local k = CC.ConfigureAuraGroup(buffsLane._auraContainer, buffsLane._auraStore, "combat_buffs", "HELPFUL", {
				maxFrameCount = max(1, #ids),
				sortMethod = sortEnum,
				sortDirection = dirEnum,
				candidateFilters = { includeSpellIDs = ids },
				look = sz,
				initializeFrame = function(btn)
					if CC.InitNativeAuraButton then CC.InitNativeAuraButton(btn, sz, false, true) end
				end,
			})
			CC.DisableUnusedAuraGroups(buffsLane._auraContainer, buffsLane._auraStore, k and { [k] = true } or {})
		end

		if dotsLane._auraContainer and CC and CC.ConfigureAuraGroup then
			local ids = extractIDs(lists.dots)
			dotsLane._auraContainer:Show()
			if dotsLane._auraContainer.SetFlowLayoutSpacing then
				pcall(dotsLane._auraContainer.SetFlowLayoutSpacing, dotsLane._auraContainer, gap, gap)
			end
			local k = CC.ConfigureAuraGroup(dotsLane._auraContainer, dotsLane._auraStore, "combat_dots", "HARMFUL|PLAYER", {
				maxFrameCount = max(1, #ids),
				sortMethod = sortEnum,
				sortDirection = dirEnum,
				candidateFilters = { includeSpellIDs = ids },
				look = sz,
				initializeFrame = function(btn)
					if CC.InitNativeAuraButton then CC.InitNativeAuraButton(btn, sz, true, true) end
				end,
			})
			CC.DisableUnusedAuraGroups(dotsLane._auraContainer, dotsLane._auraStore, k and { [k] = true } or {})
		end

		rebuildMissingSlots(lists.missing)
		refreshFallbackMissing()
	else
		for _, slot in ipairs(missingSlots) do
			if slot._clipFrame and CC and CC.Glow then CC.Glow.Hide(slot._clipFrame) end
		end
	end

	syncAuraSounds(lists)
end

function CA.AddCustomSpell(entry)
	if type(entry) ~= "table" or not tonumber(entry.spellID) then return false end
	local id = floor(tonumber(entry.spellID))
	local lane = (entry.lane == "buffs" or entry.lane == "dots" or entry.lane == "missing") and entry.lane or "buffs"
	local list = {}
	local cur = getSetting("combatCustomSpells", {})
	if type(cur) == "table" then
		for _, item in ipairs(cur) do
			if tonumber(item.spellID) ~= id then list[#list + 1] = item end
		end
	end
	list[#list + 1] = { spellID = id, lane = lane, pandemic = tonumber(entry.pandemic) }
	if ns.Set then ns.Set(PREFIX .. "combatCustomSpells", list) end
	refreshAll()
	return true
end

function CA.RemoveCustomSpell(spellID)
	local id = tonumber(spellID)
	if not id then return false end
	local list = {}
	local cur = getSetting("combatCustomSpells", {})
	if type(cur) == "table" then
		for _, item in ipairs(cur) do
			if tonumber(item.spellID) ~= id then list[#list + 1] = item end
		end
	end
	if ns.Set then ns.Set(PREFIX .. "combatCustomSpells", list) end
	refreshAll()
	return true
end

local moversRegistered = false
local previewing = false

function CA.IsPreview()
	return previewing
end

local function setLanePreview(lane, want, sz, gap, iconPaths)
	if not lane then return end
	if not want then
		if lane._previewIcons then
			for _, f in ipairs(lane._previewIcons) do f:Hide() end
		end
		return
	end
	lane:Show()
	lane._previewIcons = lane._previewIcons or {}
	for i, tex in ipairs(iconPaths) do
		local f = lane._previewIcons[i]
		if not f then
			f = CreateFrame("Frame", nil, lane)
			local bg = f:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(0.05, 0.05, 0.06, 0.92)
			local icon = f:CreateTexture(nil, "ARTWORK")
			icon:SetPoint("TOPLEFT", 1, -1)
			icon:SetPoint("BOTTOMRIGHT", -1, 1)
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			f._icon = icon
			lane._previewIcons[i] = f
		end
		f:SetSize(sz, sz)
		f:ClearAllPoints()
		f:SetPoint("LEFT", lane, "LEFT", (i - 1) * (sz + gap), 0)
		f._icon:SetTexture(tex)
		local ar, ag, ab = 0.85, 0.72, 0.35
		if CC and CC.Accent then ar, ag, ab = CC.Accent() end
		if CC and CC.Border then CC.Border(f, ar, ag, ab, 0.90, 1) end
		f:Show()
	end
end

function CA.SetPreview(on)
	if inCombat() then return false end
	if not on then
		previewing = false
		setLanePreview(buffsLane, false)
		setLanePreview(dotsLane, false)
		setLanePreview(missingLane, false)
		refreshAll()
		return true
	end
	if not isEnabled() then return false end
	if not ensureLanes() then return false end
	previewing = true
	local sz, gap = laneSize()
	local scale = max(0.5, min(2, tonumber(ns.Get and ns.Get("unitFrames.scale")) or 1))
	for id, f in pairs({ combatBuffs = buffsLane, combatDots = dotsLane, combatMissing = missingLane }) do
		f:SetScale(scale)
		applyPos(f, id)
	end
	if getSetting("combatShowBuffs", true) then
		setLanePreview(buffsLane, true, sz, gap, { "Interface\\Icons\\Spell_Holy_PowerInfusion", "Interface\\Icons\\Spell_Nature_BloodLust" })
	else
		buffsLane:Hide()
	end
	if getSetting("combatShowDots", true) then
		setLanePreview(dotsLane, true, sz, gap, { "Interface\\Icons\\Spell_Shadow_ShadowWordPain", "Interface\\Icons\\Spell_Shadow_AbominationExplosion" })
	else
		dotsLane:Hide()
	end
	if getSetting("combatShowMissing", true) then
		setLanePreview(missingLane, true, sz, gap, { "Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Holy_GreaterBlessingofKings" })
	else
		missingLane:Hide()
	end
	return true
end

local function registerMovers()
	if moversRegistered or not (ns.Movers and ns.Movers.Register) then return end
	moversRegistered = true
	local function reg(id, key, labelKey, getF, showKey)
		ns.Movers.Register({
			key = key,
			label = L[labelKey],
			frame = function()
				ensureLanes()
				return getF()
			end,
			size = function()
				local f = getF()
				if f and f.GetSize then return f:GetSize() end
				return 160, 40
			end,
			get = function() return posFor(id) end,
			set = function(p, rp, x, y)
				if ns.Set then ns.Set(PREFIX .. "pos." .. id, { p, rp, x, y }) end
				local f = getF()
				if f then applyPos(f, id) end
			end,
			reset = function()
				if ns.Set then ns.Set(PREFIX .. "pos." .. id, nil) end
				local f = getF()
				if f then applyPos(f, id) end
			end,
			enabled = function() return isEnabled() and getSetting(showKey, true) end,
			keys = { PREFIX .. "pos." .. id },
			settings = "auras.combatEnabled",
		})
	end
	reg("combatBuffs", "auras_combat_buffs", "Combat buffs", function() return buffsLane end, "combatShowBuffs")
	reg("combatDots", "auras_combat_dots", "Target DoTs", function() return dotsLane end, "combatShowDots")
	reg("combatMissing", "auras_combat_missing", "Missing buffs", function() return missingLane end, "combatShowMissing")
end

local function onEvent(event, unit)
	if event == "PLAYER_ENTERING_WORLD" then
		registerMovers()
		refreshAll()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingRefresh then refreshAll() end
	elseif event == "UNIT_AURA" and unit == "player" then
		refreshFallbackMissing()
	end
end

if ns.RegisterEvent then
	for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "UNIT_AURA" }) do
		ns.RegisterEvent(ev, onEvent)
	end
end

if Theme and Theme.OnChanged then
	Theme.OnChanged(function()
		if isEnabled() then refreshAll() end
	end)
end
if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) == "string" and (path == "" or path == "auras" or path:match("^auras%.")) then
			refreshAll()
		end
	end)
	ns.On("MOVERS_UNLOCKED", function() CA.SetPreview(true) end)
	ns.On("MOVERS_LOCKED", function() CA.SetPreview(false) end)
end
registerMovers()

CA._buffsLane = function() return buffsLane end
CA._dotsLane = function() return dotsLane end
CA._missingLane = function() return missingLane end
CA._missingSlots = function() return missingSlots end
CA._refreshAll = refreshAll
