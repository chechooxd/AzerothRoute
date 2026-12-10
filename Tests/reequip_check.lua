-- Gear put back after a quest item (QoL/Reequip.lua, odd/tasks/zygor-more.md S3): a quest item worn in place of
-- regular gear is remembered per slot, and once the quest no longer needs it (or it is gone) what was worn goes back
-- on, out of combat, while it is still in the bags and the player has not put something else in that slot.
-- Run with luajit Tests/reequip_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local function loadPack(name, namespace)
	local function loadManifest(path)
		local file = assert(io.open(path, "rb"))
		local content = file:read("*a")
		file:close()
		local directory = path:match("^(.*/)")
		local entries = {}
		if path:sub(-4) == ".toc" then
			for list in content:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for variable in list:gmatch("[%w_]+") do mock.saved[variable] = true end
			end
			for line in content:gmatch("[^\r\n]+") do
				if not line:match("^%s*#") then
					local entry = line:match("^%s*(%S.-)%s*$")
					if entry then entries[#entries + 1] = entry end
				end
			end
		else
			for tag, entry in content:gmatch('<(%a+) file="([^"]+)"') do
				if tag == "Script" or tag == "Include" then entries[#entries + 1] = entry end
			end
		end
		for _, entry in ipairs(entries) do
			local child = directory .. entry:gsub("\\", "/")
			if child:sub(-4) == ".lua" then
				assert(loadfile(child))(name, namespace)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end

-- What the character wears (slot -> item id) and carries (bag 0's slots -> item id).
local worn = { [1] = 50, [16] = 100, [17] = 110 }
local bags = {}
local function link(id) return "|cffffffff|Hitem:" .. id .. "::::::::18:::::|h[Item " .. id .. "]|h|r" end
_G.GetInventoryItemID = function(unit, slot) return unit == "player" and worn[slot] or nil end
_G.GetInventoryItemLink = function(unit, slot) local id = unit == "player" and worn[slot] return id and link(id) or nil end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
local L = ns.L
local R = assert(ns.QoL.Reequip, "QoL/Reequip.lua must set QoL.Reequip")

_G.C_Container = {
	GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
	GetContainerItemInfo = function(bag, slot)
		local id = bag == 0 and bags[slot]
		if not id then return nil end
		return { itemID = id, stackCount = 1, quality = 2, hyperlink = link(id) }
	end,
}
local function inBags(id)
	for s = 1, 16 do if bags[s] == id then return s end end
end
local function count(id) return inBags(id) and 1 or 0 end
local function putInBags(id)
	if not id then return end
	for s = 1, 16 do if not bags[s] then bags[s] = id return end end
end

-- Item classes: 900 and 901 are a quest's tools (a weapon the quest needs; one of class quest), the rest gear.
local class = { [902] = 12 }
_G.C_Item = _G.C_Item or {}
C_Item.GetItemInfoInstant = function(id)
	if type(id) == "string" then id = tonumber(id:match("item:(%d+)")) end
	return id, "", "", "INVTYPE_WEAPON", 0, class[id] or 2, 0
end
C_Item.GetItemCount = function(id) return count(id) end
-- Quests: the items a quest in the log still needs.
local needed = {}
ns.QuestDB.IsItemNeeded = function(id) return needed[id] == true end
ns.QuestDB.ItemQuests = function() return nil end

-- The player (or the addon) puts an item from the bags on: what was worn goes to the bags.
local function wear(id, slot)
	local s = inBags(id)
	if s then bags[s] = nil end
	local old = worn[slot]
	worn[slot] = id
	putInBags(old)
	mock:Fire("PLAYER_EQUIPMENT_CHANGED", slot, id ~= nil)
	mock:RunTimers(2)
end
local equips = {}
C_Item.EquipItemByName = function(item, slot)
	equips[#equips + 1] = { item = item, slot = slot }
	local id = tonumber(tostring(item):match("item:(%d+)")) or item
	if inBags(id) then wear(id, slot) end
end
local chat = {}
DEFAULT_CHAT_FRAME.AddMessage = function(_, msg) chat[#chat + 1] = msg end
local function said(text)
	for _, m in ipairs(chat) do if m:find(text, 1, true) then return true end end
	return false
end
local combat = false
_G.InCombatLockdown = function() return combat end
local function questDone(id)
	needed[id] = nil
	mock:Fire("QUEST_TURNED_IN", 1, 0, 0)
	mock:Fire("QUEST_REMOVED", 1)
	mock:RunTimers(3)
end
-- Between cases: no quest weapon left over in the bags.
local function reset()
	equips, chat = {}, {}
	for s = 1, 16 do if bags[s] == 900 then bags[s] = nil end end
end

assert(ns.Get("qol.reequip") == true, "qol.reequip is on by default")

-- 1. A quest's weapon over the sword is remembered; when the quest is done the sword goes back on, once, with a line.
needed[900] = true
putInBags(900)
wear(900, 16)
assert(worn[16] == 900 and inBags(100), "the quest weapon is on, the sword in the bags")
assert(R.Remembered(16) == 100, "the sword is remembered for the main hand: " .. tostring(R.Remembered(16)))
assert(#equips == 0, "nothing is put on while the quest needs its weapon")
mock:Fire("BAG_UPDATE_DELAYED")
mock:RunTimers(3)
assert(#equips == 0, "nothing is put on while the quest needs its weapon")
questDone(900)
assert(#equips == 1 and equips[1].slot == 16 and tostring(equips[1].item):find("item:100", 1, true), "the sword goes back in the main hand")
assert(worn[16] == 100, "the sword is worn again")
assert(said(string.format(L["Put your %s back on."], link(100))), "a chat line says so: " .. table.concat(chat, " | "))
assert(R.Remembered(16) == nil, "the memory goes once the sword is on")
mock:Fire("BAG_UPDATE_DELAYED")
mock:Fire("QUEST_REMOVED", 1)
mock:RunTimers(3)
assert(#equips == 1 and #chat == 1, "once only")
assert(ns.QoL.State().reequip ~= nil, "the memory lives in the character's state")

-- 2. The quest item gone from the inventory (taken at the turn-in) ends its use too.
reset()
needed[900] = true
putInBags(900)
wear(900, 16)
assert(R.Remembered(16) == 100)
worn[16] = nil -- the turn-in takes the quest's weapon
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 16, false)
mock:RunTimers(3)
assert(#equips == 1 and worn[16] == 100, "the sword goes back on once the quest item is gone")

-- 3. In combat it waits and puts the sword on once combat ends.
reset()
needed[900] = true
putInBags(900)
wear(900, 16)
combat = true
questDone(900)
assert(#equips == 0 and worn[16] == 900, "never in combat")
combat = false
mock:Fire("PLAYER_REGEN_ENABLED")
mock:RunTimers(3)
assert(#equips == 1 and worn[16] == 100, "after combat the sword goes back on")
assert(said(string.format(L["Put your %s back on."], link(100))))

-- 4. The sword left the bags (sold, banked): nothing goes on, and nothing is remembered any more.
reset()
needed[900] = true
putInBags(900)
wear(900, 16)
bags[inBags(100)] = nil
mock:Fire("BAG_UPDATE_DELAYED")
mock:RunTimers(2)
questDone(900)
assert(#equips == 0 and #chat == 0, "nothing when the sword left the bags")
assert(R.Remembered(16) == nil, "forgotten")
putInBags(100) -- it comes back later: still nothing
mock:Fire("BAG_UPDATE_DELAYED")
mock:RunTimers(3)
assert(#equips == 0, "nothing after it was forgotten")
wear(100, 16)

-- 5. The player puts another weapon in that slot: the memory is reset, nothing goes on later.
reset()
needed[900] = true
putInBags(900)
putInBags(300)
wear(900, 16)
assert(R.Remembered(16) == 100)
wear(300, 16)
assert(R.Remembered(16) == nil, "the player's own choice resets the memory")
questDone(900)
assert(#equips == 0 and worn[16] == 300, "nothing goes on over the player's choice")
wear(100, 16)

-- 6. A regular gear swap is not remembered.
reset()
wear(300, 16)
assert(R.Remembered(16) == nil, "a regular swap is not remembered")
mock:Fire("BAG_UPDATE_DELAYED")
mock:RunTimers(3)
assert(#equips == 0)
wear(100, 16)
-- An item of class quest counts as a quest item: worn over the helm, remembered.
putInBags(902)
wear(902, 1)
assert(R.Remembered(1) == 50, "an item of class quest over the helm is remembered: " .. tostring(R.Remembered(1)))
wear(50, 1)
assert(R.Remembered(1) == nil, "putting the helm back on yourself ends it")
reset()

-- A two-hand quest item empties the off hand too: both go back, the main hand first.
needed[900] = true
putInBags(900)
bags[inBags(900)] = nil
putInBags(worn[16])
putInBags(worn[17])
worn[16], worn[17] = 900, nil
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
mock:Fire("PLAYER_EQUIPMENT_CHANGED", 17, false)
mock:RunTimers(2)
assert(R.Remembered(16) == 100 and R.Remembered(17) == 110, "both hands remembered: " .. tostring(R.Remembered(17)))
questDone(900)
assert(#equips == 2 and equips[1].slot == 16 and equips[2].slot == 17 and worn[16] == 100 and worn[17] == 110,
	"both hands back on: " .. #equips)
reset()

-- 7. Off: nothing is remembered and nothing goes on.
ns.Set("qol.reequip", false)
needed[900] = true
putInBags(900)
wear(900, 16)
assert(R.Remembered(16) == nil, "off: not remembered")
questDone(900)
assert(#equips == 0 and #chat == 0 and worn[16] == 900, "off: nothing goes on")
ns.Set("qol.reequip", true)
wear(100, 16)
reset()

-- 8. The Options switch, near the other gear conveniences.
local opts = assert(io.open(root .. "/AzerothRoute_Options/QoL/Options.lua", "rb"))
local src = opts:read("*a")
opts:close()
assert(src:find('key = "qol.reequip"', 1, true), "Options has the qol.reequip switch")

-- 9. Translations: each language loads its words, as each client would.
local WORDS = { "Put your %s back on.", "Put your gear back on",
	"When a quest has you wield a quest item in place of your weapon or other gear, puts what you wore back on once the quest no longer needs it. Never in combat, and not if you have put something else on in that slot yourself." }
local realLocale = _G.GetLocale
for _, locale in ipairs({ "esES", "esMX", "deDE", "frFR", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }) do
	_G.GetLocale = function() return locale end
	local words = {}
	local fake = { L = words, QoL = {}, RegisterDefaults = function() end, OnLogin = function() end }
	assert(loadfile(root .. "/AzerothRoute/QoL/Reequip.lua"))("AzerothRoute", fake)
	for _, key in ipairs(WORDS) do
		assert(type(words[key]) == "string" and words[key] ~= "" and words[key] ~= key, locale .. " lacks: " .. key)
	end
	assert(words["Put your %s back on."]:find("%s", 1, true), locale .. ": the chat line keeps its %s")
end
_G.GetLocale = realLocale

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("reequip_check: OK")
os.exit(0)
