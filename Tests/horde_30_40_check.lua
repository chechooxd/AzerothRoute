-- The Horde's 30-40 route: the quests that lie on its way are taken, worked and handed in, in that order.
-- Run with luajit Tests/horde_30_40_check.lua
local guides = {}
for _, addon in ipairs({ "AzerothRoute_Guides", "AzerothRoute_Guides_Horde" }) do
	_G.AzerothRoute = setmetatable({ RegisterGuide = function(def) guides[def.id] = def end },
		{ __index = function() return function() end end })
	assert(loadfile("addon/" .. addon .. "/Guides.lua"))(addon, {})
end

-- Where each goal of a quest stands along the route, from the first Hillsbrad guide to the Riverglades.
local ROUTE = { "30-40/01-hillsbrad-foothills", "30-40/02-thousand-needles", "30-40/03-stranglethorn-vale",
	"30-40/04-dustwallow-marsh", "30-40/05-arathi-highlands", "30-40/06-badlands",
	"40-50/01-stranglethorn-vale", "40-50/01b-riverglades" }
local at, n = {}, 0
for _, id in ipairs(ROUTE) do
	local g = assert(guides["forever/horde/" .. id], id)
	for _, step in ipairs(g.steps) do
		for _, goal in ipairs(step.goals) do
			n = n + 1
			if goal.quest then
				at[goal.quest] = at[goal.quest] or {}
				at[goal.quest][#at[goal.quest] + 1] = { n = n, t = goal.t, guide = id }
			end
		end
	end
	-- Every name a text of the guide uses is one the guide declares (else the player sees the token).
	local function tokens(v)
		if type(v) == "string" then
			for token in v:gmatch("{(%l+:%d+)}") do
				assert(g.names[token], id .. " has no name for " .. token)
			end
		elseif type(v) == "table" then
			for _, x in pairs(v) do tokens(x) end
		end
	end
	tokens(g.steps)
end

-- quest, its work ("" when it is only an errand), the guide that hands it in
local QUESTS = {
	{ 1361, "", "30-40/04-dustwallow-marsh" }, { 1362, "", "30-40/04-dustwallow-marsh" },
	{ 5501, "collect", "30-40/04-dustwallow-marsh" }, { 6027, "collect", "30-40/04-dustwallow-marsh" },
	{ 97453, "kill", "30-40/03-stranglethorn-vale" },
	{ 95663, "", "30-40/06-badlands" }, { 705, "", "30-40/06-badlands" },
	{ 95773, "collect", "40-50/01-stranglethorn-vale" },
	{ 93429, "kill", "40-50/01-stranglethorn-vale" }, { 93430, "collect", "40-50/01-stranglethorn-vale" },
	{ 95143, "", "40-50/01b-riverglades" },
}
for _, q in ipairs(QUESTS) do
	local id, work, guide = q[1], q[2], q[3]
	local first = {}
	for _, e in ipairs(at[id] or {}) do first[e.t] = first[e.t] or e end
	assert(first.accept, id .. " is never taken")
	assert(first.turnin and first.turnin.guide == guide, id .. " is not handed in at " .. guide)
	assert(first.accept.n < first.turnin.n, id .. " is handed in before it is taken")
	if work ~= "" then
		assert(first[work] and first[work].n > first.accept.n and first[work].n < first.turnin.n, id .. ": its work is out of place")
	end
end

-- The pearls are gathered on the reef, long before the Badlands ask for them; without the nine, that stop is skipped.
local function find(id, test)
	for i, step in ipairs(guides["forever/horde/" .. id].steps) do
		for _, goal in ipairs(step.goals) do if test(goal) then return step, i, goal end end
	end
end
local _, _, pearls = find("30-40/03-stranglethorn-vale", function(g) return g.item == 4611 end)
assert(pearls and pearls.t == "collect" and pearls.count == 9 and pearls.optional and not pearls.quest, "the pearls")
local stop = find("30-40/06-badlands", function(g) return g.quest == 705 end)
assert(stop.when and stop.when[1].k == "has" and stop.when[1].item == 4611 and stop.when[1].n == 9, "the pearls' stop")
print("horde_30_40_check: OK")
