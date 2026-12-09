-- Party step-sync (Quests/Party.lua, Quests/PartyFollow.lua; odd/tasks/zygor-rest.md S2): each member running
-- AzerothRoute shares its guide and step (an addon message, debounced, only on a change); the guide window's party
-- line says who is ahead, behind or on the same step; the party leader's step is followed only by a member who turned
-- "Follow the party leader's step" on (else every request asks first), only on the guide that member has open, never
-- backwards; "Wait here" tells the one waiting when every member on that guide has reached the step. Members who leave,
-- reload or do not run AzerothRoute are handled; nothing jumps without consent.
-- Run with luajit Tests/party_sync_check.lua [generated addon directory].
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

---------------------------------------------------------------------------
-- The party, as the client tells it
---------------------------------------------------------------------------

local grouped = false
-- party slots: { first, surname, online }
local party = {}
local leader = "party1"
_G.IsInGroup = function() return grouped end
_G.IsInRaid = function() return false end
_G.GetNumSubgroupMembers = function() return grouped and #party or 0 end
_G.GetNumGroupMembers = function() return grouped and (#party + 1) or 0 end
_G.UnitName = function(unit)
	if unit == "player" then return "Pato", "Forever" end
	local i = type(unit) == "string" and tonumber(unit:match("^party(%d)$"))
	local p = i and party[i]
	if p then return p[1], p[2] end
	return nil
end
_G.UnitIsConnected = function(unit)
	local i = tonumber(unit:match("^party(%d)$") or "")
	return not (i and party[i] and party[i][3] == false)
end
_G.UnitIsGroupLeader = function(unit) return grouped and unit == leader end
_G.UnitIsUnit = function(a, b) return a == b end
_G.Ambiguate = function(name) return name end

local sent = {}
_G.C_ChatInfo = {
	SendAddonMessage = function(prefix, text, channel)
		sent[#sent + 1] = { prefix = prefix, text = text, channel = channel }
		return true
	end,
	RegisterAddonMessagePrefix = function() return true end,
	IsAddonMessagePrefixRegistered = function() return true end,
}
local popups = {}
_G.StaticPopup_Show = function(which, text, _, data) popups[#popups + 1] = { which = which, text = text, data = data } end
_G.StaticPopup_Hide = function() end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
assert(#mock.errors == 0, table.concat(mock.errors, "\n"))

local Party = assert(ns.Party, "Quests/Party.lua must set ns.Party")

local printed = {}
ns.Print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local function said(text)
	for _, line in ipairs(printed) do if line:find(text, 1, true) then return true end end
	return false
end

---------------------------------------------------------------------------
-- A guide, and where you are on it
---------------------------------------------------------------------------

local function guideOf(id, n)
	local g = { id = id, title = id, pack = "", steps = {} }
	for i = 1, n do g.steps[i] = { title = id .. " step " .. i, goals = { { t = "goto", map = 1, x = i * 3, y = i * 5 } } } end
	return g
end
local G1, G2 = guideOf("G1", 8), guideOf("G2", 8)
local guides = { G1 = G1, G2 = G2 }
local active, live = G1, 3
local skips = {}

local E = ns.Engine
E.GetGuide = function() return active end
E.GetLiveStep = function() return active and live or nil end
E.StepHiddenFor = function() return false end
E.GetStepView = function() return { goals = {} } end
E.StepNumberOf = function(_, s) return s end
E.IsQuestSkipped = function() return false end
E.OpenTab = function() return false end
E.SkipUpTo = function(t, keep)
	skips[#skips + 1] = t
	if t > live then live = t end
	return 1
end
local Gd = ns.Guides
Gd.Get = function(id) return guides[id] end
Gd.GuideMatches = function() return true end
Gd.OtherStart = function() return false end
Gd.Matches = function() return true end
Gd.Pack = function() return nil end

local function K(g, i) return assert(Party.StepKey(g, i)) end
local function hear(from, text) mock:Fire("CHAT_MSG_ADDON", Party.PREFIX, text, "PARTY", from) end
-- A member's place as their client sends it: "1P|" (step number, versions), then "2P|" (step key).
local function at(from, g, i)
	hear(from, Party.EncodePos({ step = i, addon = "0.4.1.1", pack = "", packVersion = "", guide = g.id }))
	hear(from, Party.EncodeAt({ key = K(g, i), guide = g.id }))
end
local function settle() mock:RunTimers(4) end
local function sentText(pattern)
	for _, m in ipairs(sent) do if m.text:find(pattern) then return m end end
	return nil
end
local function line() return (Party.StepLine()) or "" end
local function reset() sent, printed, popups, skips = {}, {}, {}, {} end

---------------------------------------------------------------------------
-- 1. Sharing your guide and step
---------------------------------------------------------------------------

party = { { "Ana", "Smith" }, { "Ben", "Jones" }, { "Cid", "Lee" } }
grouped = true
mock:Fire("GROUP_ROSTER_UPDATE")
settle()
assert(sentText("^1H|"), "joining a party says hello")
-- Ana and Ben run AzerothRoute; Cid does not and never answers.
hear("Ana Smith", Party.EncodeHello(true))
hear("Ben Jones", Party.EncodeHello(true))
settle()
assert(sentText("^2P|" .. K(G1, 3) .. "|G1$"), "your guide and step go out once a member runs AzerothRoute")
for _, m in ipairs(sent) do assert(m.channel == "PARTY" and m.prefix == Party.PREFIX, "party addon messages only") end

reset()
live = 4
ns.Fire("STEP_CHANGED")
ns.Fire("STEP_UPDATED")
ns.Fire("STEP_CHANGED")
settle()
local n = 0
for _, m in ipairs(sent) do if m.text:match("^2P|") then n = n + 1 end end
assert(n == 1, "a burst of step changes sends one position: " .. n)
assert(sentText("^2P|" .. K(G1, 4) .. "|G1$"), "the new step")
reset()
ns.Fire("STEP_UPDATED")
settle()
assert(not sentText("^2P|"), "the same step is not sent again")
live = 3
ns.Fire("STEP_CHANGED")
settle()

---------------------------------------------------------------------------
-- 2. The guide window's party line: ahead, behind, on the same step
---------------------------------------------------------------------------

at("Ana Smith", G1, 5)
at("Ben Jones", G1, 1)
settle()
local l = line()
assert(l:find("Ana: 2 steps ahead", 1, true), "who is ahead: " .. l)
assert(l:find("Ben: 2 steps behind", 1, true), "who is behind: " .. l)
assert(not l:find("Cid", 1, true), "a member without AzerothRoute is not on the line: " .. l)
at("Ben Jones", G1, 3)
settle()
assert(line():find("Ben: on this step", 1, true), "on the same step: " .. line())
at("Ben Jones", G2, 2)
settle()
assert(line():find("Ben: other guide", 1, true), "another guide: " .. line())

---------------------------------------------------------------------------
-- 3. Following the leader: never without consent
---------------------------------------------------------------------------

assert(ns.Get("party.followLeader") == false, "following the leader is off by default")
reset()
at("Ana Smith", G1, 6)
settle()
assert(#skips == 0 and live == 3, "off: the leader moving ahead moves nobody")
mock.now = mock.now + 100
hear("Ana Smith", Party.EncodeAt({ key = K(G1, 6), guide = "G1" }, true))
assert(#popups == 1 and #skips == 0, "off: the leader's request asks first (a prompt), nothing moves")
assert(Party.DeclineSync(popups[1].data) and sentText("^2A|n$"), "declined: nothing moves")
assert(live == 3 and #skips == 0)

Party.ToggleFollow()
assert(ns.Get("party.followLeader") == true and said("You'll follow the party leader's step"), "the follow switch")
reset()
at("Ana Smith", G1, 6)
settle()
assert(#skips == 1 and skips[1] == 6 and live == 6, "on: you jump to the leader's step on the same guide")
assert(said("Following Ana: jumped to their step."), "and chat says so")

reset()
at("Ana Smith", G1, 2)
settle()
assert(#skips == 0 and live == 6, "never backwards: the leader behind you moves nothing")
at("Ana Smith", G2, 8)
settle()
assert(#skips == 0 and live == 6 and active == G1, "another guide is ignored")
at("Ben Jones", G1, 8)
settle()
assert(#skips == 0 and live == 6, "a member who does not lead is never followed")

-- The leader's request: accepted without a prompt on the guide you have open.
reset()
mock.now = mock.now + 100
hear("Ana Smith", Party.EncodeAt({ key = K(G1, 7), guide = "G1" }, true))
assert(#popups == 0, "on: no prompt for the leader on your guide")
assert(#skips == 1 and live == 7 and sentText("^2A|y$"), "accepted: the jump and the answer")
-- Another guide: the prompt asks, nothing switches by itself.
reset()
mock.now = mock.now + 100
hear("Ana Smith", Party.EncodeAt({ key = K(G2, 4), guide = "G2" }, true))
assert(#popups == 1 and #skips == 0 and active == G1, "on another guide the leader's request still asks")
Party.DeclineSync(popups[1].data)
-- Ben's request (not the leader): always a prompt.
reset()
mock.now = mock.now + 100
hear("Ben Jones", Party.EncodeAt({ key = K(G1, 8), guide = "G1" }, true))
assert(#popups == 1 and #skips == 0, "a member who does not lead always asks")
Party.DeclineSync(popups[1].data)

Party.ToggleFollow()
assert(ns.Get("party.followLeader") == false and said("You no longer follow"), "off again")
reset()
at("Ana Smith", G1, 8)
settle()
assert(#skips == 0 and live == 7, "off again: nothing moves")

-- You lead: nobody to follow.
Party.ToggleFollow()
leader = nil
_G.UnitIsGroupLeader = function(unit) return grouped and unit == "player" end
reset()
mock.now = mock.now + 100
hear("Ana Smith", Party.EncodeAt({ key = K(G1, 8), guide = "G1" }, true))
assert(#popups == 1 and #skips == 0, "you lead: a member's request asks")
Party.DeclineSync(popups[1].data)
Party.ToggleFollow()

---------------------------------------------------------------------------
-- 4. Waiting for the party at a step
---------------------------------------------------------------------------

live = 4
at("Ana Smith", G1, 6)
at("Ben Jones", G1, 2)
settle()
reset()
assert(Party.WaitForParty() == true, "Wait here starts")
assert(said("Waiting for the party at this step"), "chat says it waits")
assert(said("Not counted (no AzerothRoute heard): Cid"), "a member without AzerothRoute is not counted")
settle()
l = line()
assert(l:find("Waiting for the party: Ben (2 steps behind)", 1, true), "who is behind the step: " .. l)
assert(not l:find("Ana (", 1, true), "a member past the step has reached it: " .. l)
assert(Party.IsWaitingForParty())

-- Ben reloads: his hello does not count as reaching the step.
hear("Ben Jones", Party.EncodeHello(false))
settle()
assert(Party.IsWaitingForParty() and not said("Everyone has reached"), "a reload is not an arrival")
-- You moving on does not end the wait: it is for the step you were on.
live = 5
ns.Fire("STEP_CHANGED")
at("Ben Jones", G1, 3)
settle()
assert(line():find("Ben (1 step behind)", 1, true), "still one behind the waited step: " .. line())
assert(not said("Everyone has reached"))
at("Ben Jones", G1, 4)
settle()
assert(said("Everyone has reached the step you're waiting at."), "everyone there: chat says so")
assert(not Party.IsWaitingForParty(), "and the wait ends")
assert(not line():find("Waiting for the party", 1, true), "the line drops it: " .. line())
local count = 0
for _, p in ipairs(printed) do if p:find("Everyone has reached", 1, true) then count = count + 1 end end
at("Ben Jones", G1, 5)
settle()
for _, p in ipairs(printed) do if p:find("Everyone has reached", 1, true) then count = count - 1 end end
assert(count == 0, "said once")

-- A member who leaves: no longer waited for.
live = 6
at("Ben Jones", G1, 1)
settle()
reset()
Party.WaitForParty()
settle()
assert(line():find("Ben (5 steps behind)", 1, true), line())
party = { { "Ana", "Smith" }, { "Cid", "Lee" } }
mock:Fire("GROUP_ROSTER_UPDATE")
settle()
assert(said("Everyone has reached"), "Ben left: the others are there")
assert(not Party.IsWaitingForParty())

-- A member on another guide is not waited for.
party = { { "Ana", "Smith" }, { "Ben", "Jones" }, { "Cid", "Lee" } }
mock:Fire("GROUP_ROSTER_UPDATE")
hear("Ben Jones", Party.EncodeHello(true))
at("Ben Jones", G2, 1)
at("Ana Smith", G1, 2)
settle()
reset()
Party.WaitForParty()
settle()
l = line()
assert(l:find("Ana (4 steps behind)", 1, true) and not l:find("Ben (", 1, true), "another guide is not waited for: " .. l)

-- Toggled off: stops, nothing said about arrivals.
reset()
assert(Party.WaitForParty() == false and said("Stopped waiting for the party."), "Wait here again stops it")
at("Ana Smith", G1, 6)
settle()
assert(not said("Everyone has reached"), "stopped: no arrival notice")

-- Everyone already there: said at once, no wait left on.
reset()
assert(Party.WaitForParty() == true and said("Everyone has reached") and not Party.IsWaitingForParty(), "everyone there already")

-- Changing guide ends it.
live = 7
Party.WaitForParty()
assert(Party.IsWaitingForParty())
active = G2
ns.Fire("GUIDE_CHANGED")
settle()
assert(not Party.IsWaitingForParty() and said("you changed guide"), "another guide ends the wait")
active = G1

-- The party panel's Wait here button.
ns.UI.PartyPanel.Sync()
local panel = assert(ns.UI.PartyPanel.Frame(), "the party panel is built in a party with AzerothRoute members")
assert(panel.Wait, "the party panel has a Wait here button")
reset()
panel.Wait:Click()
assert(Party.IsWaitingForParty() and said("Waiting for the party at this step"), "a click waits")
panel.Wait:Click()
assert(not Party.IsWaitingForParty() and said("Stopped waiting for the party."), "a second click stops")

-- Showing the party's progress off: the wait cannot see anyone, so it does not start.
ns.Set("party.show", false)
settle()
reset()
assert(Party.WaitForParty() == false and said("Show my party's progress in the guide") and not Party.IsWaitingForParty(), "show off: no wait")
ns.Set("party.show", true)
settle()

-- Leaving the party ends it, silently; solo it cannot start.
Party.WaitForParty()
assert(Party.IsWaitingForParty())
reset()
grouped = false
mock:Fire("GROUP_ROSTER_UPDATE")
mock:Fire("GROUP_LEFT")
settle()
assert(not Party.IsWaitingForParty() and not said("Everyone has reached"), "out of the party: no wait, nothing said")
assert(Party.StepLine() == nil, "solo: no party line")
reset()
assert(Party.WaitForParty() == false and said("You're not in a party."), "solo: cannot wait")
reset()
at("Ana Smith", G1, 8)
settle()
assert(#sent == 0 and #skips == 0, "solo: nothing sent, nothing moves")

-- The party panel's command line: /azerothroute party follow | wait.
local PP = assert(ns.UI.PartyPanel and ns.UI.PartyPanel.Toggle and ns.UI.PartyPanel, "the party panel")
local was = ns.Get("party.followLeader")
PP.Toggle("follow")
assert(ns.Get("party.followLeader") == not was, "party follow switches following")
PP.Toggle("follow")
assert(ns.Get("party.followLeader") == was)
reset()
PP.Toggle("wait")
assert(said("You're not in a party.") and not Party.IsWaitingForParty(), "party wait, solo")

-- Translations.
assert(ns.L["Wait here"] == "Wait here")

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("party_sync_check: OK")
