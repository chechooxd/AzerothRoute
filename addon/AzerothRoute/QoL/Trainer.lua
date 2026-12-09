-- Class trainer: what a class trainer of the character's class can teach now,
-- learned only on the player's click, and the "new spells, a trainer is near"
-- reminder (odd/tasks/zygor-rest.md S1a). UI/TrainerPanel.lua draws both;
-- QoL/TrainerText.lua has the words. Original AzerothRoute code (GPL-3.0-only).
--
-- At the trainer (qol.trainerPanel, on by default): TRAINER_SHOW at a class
-- trainer of the character's class (Engine.IsClassTrainer on the NPC's id)
-- fires CLASS_TRAINER_SHOW; TRAINER_UPDATE and PLAYER_MONEY fire
-- CLASS_TRAINER_UPDATE while it is open; TRAINER_CLOSED fires
-- CLASS_TRAINER_CLOSED. Nothing is bought by opening it.
--
--   Trainer.Services() -> list, total, money, why
--       list = { { index, name, rank, cost, icon } }: the services the client
--       marks "available" (learnable now), in the trainer's order; why
--       "filter" when the trainer's own "Available" filter hides them, "api"
--       without the client's trainer functions (an empty list then).
--   Trainer.Plan(list, money) -> buy, skip   what the money covers, in the
--       list's order (an unaffordable spell does not stop a cheaper one after it)
--   Trainer.Learn(index) -> true | false, why ("closed", "combat", "api",
--       "money", "gone")   one spell, on the player's click
--   Trainer.LearnAll() -> bought, skipped, message | nil, why   the plan, bought
--       from the bottom of the list up (the places above stay put while the
--       client updates the list); what the money does not cover is named in chat.
--   Trainer.IsOpen() -> npc id of the open class trainer, or nil
--
-- Never in combat (InCombatLockdown or UnitAffectingCombat): it says so and
-- buys nothing. Only BuyTrainerService spends gold, and only from Learn and
-- LearnAll, which only the panel's buttons call.
--
-- Near (qol.trainerNear, on by default): every EVERY seconds, on a zone change,
-- a level-up and when combat ends, Trainer.CheckNear() looks for a class
-- trainer of the character's class and side (Engine.ClassTrainerPlaces, one per
-- town, Core/ClassTrainers.lua) within NEAR yards on the player's continent.
-- With spells new since the last visit to a class trainer
-- (CharState().classTrainLevel, the Engine's; QoL/Spells.lua NewAt for each
-- level since, at most LEVELS) it fires TRAINER_NEAR(notice) once per level
-- per trainer town (the trainer's map; QoL.State().trainerNear = { level,
-- towns }): { level, trainer, yards, spells = { { id, rank, cost } }, cost,
-- money }. Never in combat (it waits for PLAYER_REGEN_ENABLED), in an
-- instance, or with a trainer's window open.
--
-- Client: GetNumTrainerServices, GetTrainerServiceInfo (name, rank, kind;
-- an older (name, kind) order is read too), GetTrainerServiceCost,
-- GetTrainerServiceIcon, GetTrainerServiceTypeFilter, BuyTrainerService; each
-- may be missing.

local ADDON, ns = ...
local L = ns.L
local QoL = ns.QoL
local Client = QoL.Client

local type, ipairs, tonumber, format, concat, sqrt = type, ipairs, tonumber, string.format, table.concat, math.sqrt

local Trainer = {}
QoL.Trainer = Trainer

ns.RegisterDefaults("qol", { trainerPanel = true, trainerNear = true })

Trainer.NEAR = 100  -- yards: a trainer this close is near
Trainer.EVERY = 5   -- seconds between the reminder's looks
Trainer.LEVELS = 10 -- levels back the reminder counts new spells for

local openNpc -- the open class trainer's npc id

-- A client function, or nil when the client has none.
local function api(name)
	local f = _G[name]
	if type(f) == "function" then return f end
	return nil
end

local KINDS = { available = true, unavailable = true, used = true, header = true }

-- name, rank, kind of service i.
local function serviceInfo(info, i)
	local a, b, c = info(i)
	if KINDS[c] then return a, b, c end
	if KINDS[b] then return a, nil, b end
	return a, b, nil
end

function Trainer.IsOpen() return openNpc end

function Trainer.Services()
	local list, total, money = {}, 0, Client.Money()
	local count, info = api("GetNumTrainerServices"), api("GetTrainerServiceInfo")
	if not (count and info) then return list, 0, money, "api" end
	local filter = api("GetTrainerServiceTypeFilter")
	if filter and not filter("available") then return list, 0, money, "filter" end
	local costOf, iconOf = api("GetTrainerServiceCost"), api("GetTrainerServiceIcon")
	for i = 1, tonumber(count()) or 0 do
		local name, rank, kind = serviceInfo(info, i)
		if kind == "available" and type(name) == "string" then
			local cost = costOf and tonumber((costOf(i))) or 0
			list[#list + 1] = { index = i, name = name, rank = (type(rank) == "string" and rank ~= "") and rank or nil,
				cost = cost, icon = iconOf and iconOf(i) or nil }
			total = total + cost
		end
	end
	return list, total, money
end

function Trainer.Plan(list, money)
	local buy, skip, left = {}, {}, money or 0
	for _, e in ipairs(list) do
		if e.cost <= left then
			buy[#buy + 1] = e
			left = left - e.cost
		else
			skip[#skip + 1] = e
		end
	end
	return buy, skip
end

-- "Retribution Aura (20s), Holy Light (1g)"
function Trainer.Names(list)
	local out = {}
	for i, e in ipairs(list) do out[i] = format("%s (%s)", e.name, ns.MoneyText(e.cost)) end
	return concat(out, ", ")
end

local function ready()
	if not openNpc then return false, "closed" end
	if ns.Compat.InCombat() then
		ns.Print(L["You cannot train in combat."])
		return false, "combat"
	end
	if not api("BuyTrainerService") then return false, "api" end
	return true
end

local function buy(index)
	local ok = pcall(api("BuyTrainerService"), index)
	return ok
end

function Trainer.Learn(index)
	local ok, why = ready()
	if not ok then return false, why end
	local list, _, money = Trainer.Services()
	for _, e in ipairs(list) do
		if e.index == index then
			if e.cost > money then
				ns.Print(format(L["Not enough money for: %s."], Trainer.Names({ e })))
				return false, "money", e
			end
			buy(index)
			return true, nil, e
		end
	end
	return false, "gone"
end

function Trainer.LearnAll()
	local ok, why = ready()
	if not ok then return nil, why end
	local list, _, money = Trainer.Services()
	local plan, skip = Trainer.Plan(list, money)
	local spent = 0
	for k = #plan, 1, -1 do
		buy(plan[k].index)
		spent = spent + plan[k].cost
	end
	local lines = {}
	if #plan == 1 then
		lines[1] = format(L["Learning 1 spell for %s."], ns.MoneyText(spent))
	elseif #plan > 1 then
		lines[1] = format(L["Learning %d spells for %s."], #plan, ns.MoneyText(spent))
	end
	if #skip > 0 then lines[#lines + 1] = format(L["Not enough money for: %s."], Trainer.Names(skip)) end
	local message = concat(lines, " ")
	if message ~= "" then ns.Print(message) end
	return plan, skip, message
end

---------------------------------------------------------------------------
-- New spells, a trainer is near
---------------------------------------------------------------------------

local FACTION = { Alliance = "A", Horde = "H" }

-- The nearest class trainer of the character's class and side within `yards`
-- on the player's continent: place, yards | nil.
function Trainer.NearTrainer(yards)
	local E = ns.Engine
	local places = E and E.ClassTrainerPlaces and E.ClassTrainerPlaces()
	local C = ns.Compat
	local pc, px, py = C.GetPlayerWorldPosition()
	if type(places) ~= "table" or not pc then return nil end
	local p = C.GetPlayerInfo() or {}
	local side = FACTION[C.GetPlayerFaction() or ""]
	local best, bestD
	for _, t in ipairs(places) do
		local mine = false
		for _, cls in ipairs(t.classes or {}) do
			if cls == p.class then mine = true end
		end
		local sideOk = not t.faction or (side and t.faction:find(side, 1, true)) or false
		if mine and sideOk then
			local c, wx, wy = C.MapToWorld(t.map, t.x, t.y, t.f)
			if c == pc and wx and wy then
				local d = sqrt((wx - px) ^ 2 + (wy - py) ^ 2)
				if d <= yards and (not bestD or d < bestD) then best, bestD = t, d end
			end
		end
	end
	return best, bestD
end

-- The spells new since the last class training, up to `level`: list, cost.
function Trainer.Pending(level)
	local S = QoL.Spells
	local out, cost = {}, 0
	if not (S and S.NewAt and level) then return out, 0 end
	local last = tonumber(ns.CharState().classTrainLevel)
	if last and last >= level then return out, 0 end
	local from = last and last + 1 or level
	if level - from >= Trainer.LEVELS then from = level - Trainer.LEVELS + 1 end
	for l = from, level do
		for _, s in ipairs(S.NewAt(l)) do
			out[#out + 1] = s
			cost = cost + (s.cost or 0)
		end
	end
	return out, cost
end

local waitCombat = false

function Trainer.CheckNear()
	if not QoL.On("trainerNear") or openNpc then return false end
	local C = ns.Compat
	if C.IsInInstance() then return false end
	if C.InCombat() then
		waitCombat = true
		return false
	end
	waitCombat = false
	local level = (C.GetPlayerInfo() or {}).level
	if not level then return false end
	local t, yards = Trainer.NearTrainer(Trainer.NEAR)
	if not t then return false end
	local state = QoL.State()
	local seen = state.trainerNear
	if type(seen) ~= "table" or seen.level ~= level or type(seen.towns) ~= "table" then
		seen = { level = level, towns = {} }
		state.trainerNear = seen
	end
	if seen.towns[t.map] then return false end
	local spells, cost = Trainer.Pending(level)
	if #spells == 0 then return false end
	seen.towns[t.map] = true
	ns.Fire("TRAINER_NEAR", { level = level, trainer = t, yards = yards, spells = spells, cost = cost, money = Client.Money() })
	return true
end

local function checkSoon(seconds)
	ns.After(seconds, function() ns.SafeCall(Trainer.CheckNear) end)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

ns.RegisterEvent("TRAINER_SHOW", function()
	local npc = ns.Compat.GetNpcID("npc")
	local E = ns.Engine
	if not (npc and E and E.IsClassTrainer and E.IsClassTrainer(npc)) then
		openNpc = nil
		return
	end
	openNpc = npc
	ns.Fire("CLASS_TRAINER_SHOW", npc)
end)

local function changed()
	if openNpc then ns.Fire("CLASS_TRAINER_UPDATE") end
end
ns.RegisterEvent("TRAINER_UPDATE", changed)
ns.RegisterEvent("PLAYER_MONEY", changed)

ns.RegisterEvent("TRAINER_CLOSED", function()
	if not openNpc then return end
	openNpc = nil
	ns.Fire("CLASS_TRAINER_CLOSED")
end)

ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if waitCombat then checkSoon(1) end
end)
for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA" }) do
	ns.RegisterEvent(event, function() checkSoon(1) end)
end
ns.RegisterEvent("PLAYER_LEVEL_UP", function() checkSoon(3) end)

local ticking = false
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
	if ticking then return end
	ticking = true
	ns.NewTicker(Trainer.EVERY, function() Trainer.CheckNear() end)
end)
