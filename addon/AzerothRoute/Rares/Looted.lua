-- Treasures this character looted (odd/tasks/zygor-rest.md S3b): the treasure pins (Pins.lua) mark them, dimmed with
-- when in the tooltip, or leave them off the map (rares.hideLooted). A treasure counts as looted when its quest is
-- done (a Codex record with a `quest`), else when this character opened its loot: each loot window whose source is a
-- game object (GetLootSourceInfo's GUID) is noted per character, AzerothRouteCharData.lootedTreasures[object id] =
-- epoch; with the Codex loaded only its treasures are kept (an herb or a vein is not). The words are in
-- QoL/Craft.lua's LOCALES. Original AzerothRoute code (GPL-3.0-only).
--
--   Rares.TreasureLooted(rec | id) -> epoch | true (its quest done) | nil
--   Rares.NoteLoot() -> the object ids noted from the open loot window
-- Messages: RARES_LOOTED(id) when a treasure is noted.

local ADDON, ns = ...
local Rares = ns.Rares
if not Rares then return end

local type, tonumber, rawget, pcall = type, tonumber, rawget, pcall

ns.RegisterDefaults("rares", { markLooted = true, hideLooted = false })

local function store()
	local s = ns.CharState()
	if type(s.lootedTreasures) ~= "table" then s.lootedTreasures = {} end
	return s.lootedTreasures
end

function Rares.TreasureLooted(rec)
	local id, quest
	if type(rec) == "table" then
		id, quest = tonumber(rec.id), tonumber(rec.quest)
	else
		id = tonumber(rec)
	end
	if quest then
		local done = ns.Compat.IsQuestCompleted
		if done and done(quest) then return true end
	end
	local t = id and store()[id]
	if type(t) == "number" then return t end
	return nil
end

-- A game object's id from its GUID ("GameObject-0-server-instance-zone-id-spawn"), else nil.
local function objectId(guid)
	if type(guid) ~= "string" then return nil end
	local secret = rawget(_G, "issecretvalue")
	if type(secret) == "function" and secret(guid) then return nil end
	local id = guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
	return tonumber(id)
end

-- With the Codex loaded: is it a treasure? Without it: maybe (kept).
local function treasure(id)
	local C = Rares.Codex(false)
	if not (C and C.Object) then return true end
	local o = C.Object(id)
	return o ~= nil and o.treasure == true
end

function Rares.NoteLoot()
	local count, source = rawget(_G, "GetNumLootItems"), rawget(_G, "GetLootSourceInfo")
	if type(count) ~= "function" or type(source) ~= "function" then return {} end
	local ok, n = pcall(count)
	n = ok and tonumber(n) or 0
	local noted, seen = {}, {}
	local now = ns.Compat.Now()
	for slot = 1, n do
		local got, guid = pcall(source, slot)
		local id = got and objectId(guid)
		if id and not seen[id] then
			seen[id] = true
			if treasure(id) then
				store()[id] = now
				noted[#noted + 1] = id
			end
		end
	end
	for _, id in ipairs(noted) do ns.Fire("RARES_LOOTED", id) end
	return noted
end

ns.RegisterEvent("LOOT_OPENED", function() Rares.NoteLoot() end)
