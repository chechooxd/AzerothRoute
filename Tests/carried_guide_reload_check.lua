-- Run with luajit Tests/carried_guide_reload_check.lua [addon directory].
require("Tests.mock_wow")

local root = (arg[1] or "addon") .. "/AzerothRoute/"
local state, guideId = {}, "lookup/carried/log"
local function noop() end
local function frame() return CreateFrame("Frame") end

local function session(loggedIn, carried)
	local init, registry = {}, {}
	local ns = {
		L = setmetatable({}, { __index = function(_, key) return key end }),
		UI = {}, Lookup = { ITEM_KINDS = {} }, Hooks = { ItemClick = noop },
		Theme = { Skin = noop, Band = frame, BandCoords = function() return 0, 1, 0, 1 end },
		Anim = { To = noop },
		Widgets = {
			IconButton = frame, FrameClose = noop, Text = frame,
			Scroll = function() return { Child = frame() } end,
			Button = function(_, _, callback)
				local button = frame()
				button:SetScript("OnClick", callback)
				return button
			end,
		},
		Compat = { MapName = function() return "Test zone" end },
		Codex = { Load = function() return true end },
		Guides = { Get = function(id) return registry[id] end },
		RegisterPack = noop, RegisterEvent = noop, On = noop,
		DragWindow = noop, CloseOnEscape = noop, Print = noop,
		CharState = function() return state end,
		IsLoggedIn = function() return loggedIn end,
		OnInit = function(fn) init[#init + 1] = fn end,
		PlayerPoint = function() return { map = 1, x = 0, y = 0 } end,
		RoutePlan = {
			Carried = carried,
			Ender = function(q) return { npc = q, name = "NPC " .. q, map = 1, x = q / 100, y = 0.5 } end,
		},
	}
	ns.Engine = { GetTabs = function() return {} end, OpenTab = function(id)
		assert(registry[id], "cannot open an unregistered guide")
		state.tabs, state.guide, state.activeTab = { "leveling", id }, id, 2
		return 2
	end }
	ns.RegisterGuide = function(def)
		registry[def.id] = def
		-- The real registry mutates its input for display. The saved plan must be independent.
		def.steps[1].title = "Rendered: " .. def.steps[1].title
		return true
	end
	assert(loadfile(root .. "Lookup/Guide.lua"))("AzerothRoute", ns)
	assert(loadfile(root .. "UI/QuestRoom.lua"))("AzerothRoute", ns)
	for _, fn in ipairs(init) do fn() end
	return ns, registry
end

local list = {}
for q = 1, 5 do list[q] = { quest = q, title = "Quest " .. q } end
local playing, registered = session(true, function() return list end)
playing.UI.LayoutQuestRoom = noop
playing.UI.ShowQuestRoom("carried")
AzerothRouteQuestRoom.GuideMe:Click()
assert(state.tabs[2] == guideId and registered[guideId], "click should still open the delivery guide")

local function reload()
	state = CopyTable(state)
	local _, rebuilt = session(false, function() return nil end) -- No active route at OnInit.
	return rebuilt[guideId]
end

local restored = assert(reload(), "saved delivery tab must have a registered guide before login")
assert(state.activeTab == 2 and state.tabs[1] == "leveling" and state.tabs[2] == guideId,
	"restoring the guide must leave tab order and selection to the Engine")
assert(restored.title == registered[guideId].title and #restored.steps == 5)
for i, step in ipairs(restored.steps) do
	local goal = step.goals[1]
	assert(step.title == registered[guideId].steps[i].title and goal.t == "turnin" and goal.quest == i and goal.npc == i,
		"reload must preserve the accepted delivery stops and their order")
end
assert(reload().steps[1].title == restored.steps[1].title, "repeated reload must not mutate the saved plan")

state.tabs, state.guide, state.activeTab = { "leveling" }, "leveling", 1
assert(not reload(), "an explicitly closed delivery tab must not reopen")
print("carried delivery guide reload: OK")
