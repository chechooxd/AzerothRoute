-- The options window's layout cleaned up (odd/tasks/settings-cleanup.md):
--   S1 one home per setting: a setting shown as a row on several pages keeps the row on one page, the page of
--      what it is for (Questing, then Guide, Map, Discovery, Quality of Life); its copies elsewhere are left
--      out. The on/off beside a look row (extras) still reaches it there.
--   S4 no Essentials tab: its rows repeated the page's own; the presets it held stand first on the page's
--      first tab.
--   S5 Quality of Life: Trackers & map is Experience & instances, the hearth's one row joins Flights.
-- Loaded by tools/fork/patches.lua after its own list.
return {
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[
local function add(spec, builtin)
]=],
        replace = [=[
-- AzerothRoute: the one page, tab and section each setting below is a row on (English names: L translates
-- them as the pages do). Its row on any other page is left out by add (settings cleanup, S1).
local HOME = {
	["behavior.autoAccept"] = { "Questing", "Quests", "Faster questing" },
	["behavior.autoTurnin"] = { "Questing", "Quests", "Faster questing" },
	["behavior.trainReminder"] = { "Guide", "Automation", "Guides" },
	["dungeons.headsUp"] = { "Discovery", "Lookup", "Dungeons and characters" },
	["maps.coords"] = { "Map", "Rares, travel & zones", "Zones and coordinates" },
	["maps.flightTimer"] = { "Quality of Life", "Travel", "Flights and hearth" },
	["maps.instanceDisplay"] = { "Quality of Life", "Experience & instances", "Instances" },
	["maps.instances"] = { "Quality of Life", "Experience & instances", "Instances" },
	["maps.minimapButton"] = { "Guide", "Window", "Show and hide" },
	["maps.minimapCoords"] = { "Map", "Rares, travel & zones", "Zones and coordinates" },
	["nav.alertBanner"] = { "Guide", "Arrow & routes", "Along the route" },
	["nav.alertFlash"] = { "Guide", "Arrow & routes", "Along the route" },
	["nav.alertSound"] = { "Guide", "Arrow & routes", "Along the route" },
	["nav.alerts"] = { "Guide", "Arrow & routes", "Along the route" },
	["nav.arrivalSound"] = { "Guide", "Arrow & routes", "Arrow" },
	["nav.arrow"] = { "Guide", "Arrow & routes", "Arrow" },
	["nav.castPrompt"] = { "Questing", "Buttons", "Action buttons" },
	["nav.distanceUnit"] = { "Guide", "Arrow & routes", "Arrow" },
	["nav.hideArrowWithGuide"] = { "Guide", "Arrow & routes", "Arrow" },
	["nav.journeySteps"] = { "Guide", "Arrow & routes", "Routes" },
	["nav.lineStyle"] = { "Guide", "Arrow & routes", "Routes" },
	["nav.minimapPins"] = { "Map", "Guide & quests", "Guide" },
	["nav.nearbyButton"] = { "Guide", "Arrow & routes", "Getting around" },
	["nav.nearbyMenu"] = { "Guide", "Arrow & routes", "Getting around" },
	["nav.routeLines"] = { "Guide", "Arrow & routes", "Routes" },
	["nav.upcomingPins"] = { "Map", "Guide & quests", "Guide" },
	["nav.worldPins"] = { "Map", "Guide & quests", "Guide" },
	["party.panel"] = { "Questing", "Quests", "Group" },
	["qol.fastLoot"] = { "Questing", "Quests", "Faster questing" },
	["qol.hearthButton"] = { "Questing", "Buttons", "Action buttons" },
	["qol.hideErrors"] = { "Questing", "Quests", "Faster questing" },
	["qol.hideQuestTracker"] = { "Questing", "Quests", "Quest log and tooltips" },
	["qol.instanceTrack"] = { "Questing", "Quests", "Quest log and tooltips" },
	["qol.instantQuestText"] = { "Questing", "Quests", "Faster questing" },
	["qol.itemButton"] = { "Questing", "Buttons", "Action buttons" },
	["qol.questLoot"] = { "Questing", "Buttons", "Action buttons" },
	["qol.rewardAutoPick"] = { "Questing", "Rewards & gear", "Quest rewards" },
	["qol.rewardEquip"] = { "Questing", "Rewards & gear", "Quest rewards" },
	["qol.skipGossip"] = { "Questing", "Quests", "Faster questing" },
	["qol.stepInteract"] = { "Questing", "Buttons", "Action buttons" },
	["qol.targetPlate"] = { "Questing", "Buttons", "Targeting" },
	["qol.xpTargetMark"] = { "Quality of Life", "Experience & instances", "Experience" },
	["rares.alerts"] = { "Discovery", "Rares", "When a rare shows up" },
	["rares.combatAlerts"] = { "Discovery", "Rares", "When a rare shows up" },
	["rares.soundKit"] = { "Discovery", "Rares", "When a rare shows up" },
	["rares.toastSeconds"] = { "Discovery", "Rares", "When a rare shows up" },
	["rares.treasureAlerts"] = { "Discovery", "Rares", "When a rare shows up" },
	["ui.combat"] = { "Guide", "Window", "Show and hide" },
	["ui.compact"] = { "Guide", "Window", "What it shows" },
	["ui.growUp"] = { "Guide", "Window", "Position" },
	["ui.instance"] = { "Guide", "Window", "Show and hide" },
	["ui.maxHeight"] = { "Guide", "Window", "What it shows" },
	["ui.upcoming"] = { "Guide", "Window", "What it shows" },
}

-- Whether control c of spec stands away from its setting's home: a row left out.
local function away(spec, c)
	if rawget(c, "ref") or spec.lead then return false end
	local h = c.key and HOME[c.key]
	if not h then return false end
	return spec.page ~= L[h[1]] or (spec.tab or "") ~= L[h[2]] or (spec.section or "") ~= L[h[3]]
end

-- AzerothRoute: tabs and sections renamed per page (S5), and no Essentials tab (S4).
local ESSENTIALS = L["Essentials"]
local RENAME = {
	[L["Quality of Life"] ] = {
		tabs = { [L["Trackers & map"] ] = L["Experience & instances"] },
		sections = { [L["Flights"] ] = L["Flights and hearth"], [L["Hearth and travel"] ] = L["Flights and hearth"] },
	},
}

-- Puts spec where it now goes. An Essentials spec loses its reference rows; what it holds of its own (the
-- presets) goes first on the page's first tab (spec.psTop), and one with nothing left only declares its
-- page (spec.psMeta: icon, order, group).
local function arrange(spec)
	local r = RENAME[spec.page]
	if r then
		spec.tab = r.tabs[spec.tab] or spec.tab
		spec.section = r.sections[spec.section] or spec.section
	end
	if spec.tab ~= ESSENTIALS or spec.psTop or spec.psMeta then return end
	local own = {}
	for _, c in ipairs(spec.controls or {}) do
		if not rawget(c, "ref") then own[#own + 1] = c end
	end
	spec.controls, spec.lead, spec.jump = own, nil, nil
	if spec.toggle and rawget(spec.toggle, "ref") then spec.toggle = nil end
	if #own > 0 or spec.toggle then spec.psTop = true else spec.psMeta = true end
end

local function add(spec, builtin)
]=],
        why = "each setting's one home in the options window",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[
	Index.spec = nil
	local p = pageOf(spec.page, spec.icon, spec.order, builtin, spec.key)
]=],
        replace = [=[
	Index.spec = nil
	arrange(spec)
	local p = pageOf(spec.page, spec.icon, spec.order, builtin, spec.key)
]=],
        why = "a registration goes where the cleaned-up layout puts it",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[
	local tab = tabOf(p, spec.tab)
	-- The page's lead tab (Essentials): first, whatever registered before it.
]=],
        replace = [=[
	-- AzerothRoute: no Essentials tab. What it held of its own goes on the page's first tab, once the page
	-- has one (until then it waits in p.psPending).
	if spec.psMeta then return end
	if spec.psTop then
		local first
		for _, t in ipairs(p.tabs) do
			if t.name ~= ESSENTIALS then first = t break end
		end
		if not first then
			p.psPending = p.psPending or {}
			p.psPending[#p.psPending + 1] = spec
			return
		end
		spec.tab = first.name
		if first.preview then spec.preview = nil end
	end
	local tab = tabOf(p, spec.tab)
	-- The page's lead tab (Essentials): first, whatever registered before it.
]=],
        why = "an Essentials tab's own rows go on the page's first tab",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[
	local s = sectionOf(tab, spec.section)
	s.psOff = nil
]=],
        replace = [=[
	local s = sectionOf(tab, spec.section)
	s.psOff = nil
	if spec.psTop then
		for i, x in ipairs(tab.sections) do
			if x == s then table.remove(tab.sections, i) break end
		end
		table.insert(tab.sections, 1, s)
	end
]=],
        why = "a look page's presets stand first on its first tab",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[
	-- A page or tab already on screen picks up late registrations.
	if win and win:IsShown() then
]=],
        replace = [=[
	-- AzerothRoute: presets that waited for the page's first tab.
	if p.psPending and not spec.psTop then
		local list = p.psPending
		p.psPending = nil
		for _, x in ipairs(list) do add(x, builtin) end
	end
	-- A page or tab already on screen picks up late registrations.
	if win and win:IsShown() then
]=],
        why = "presets registered before their page's first tab find it",
    },
    {
        file = "AzerothRoute_Options/Core/ProfileStrings.lua",
        find = [=[[L["Trackers & map"]] = "hud" } },]=],
        replace = [=[[L["Experience & instances"]] = "hud" } },]=],
        why = "the profiles' category of Quality of Life's renamed tab",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[L["Small conveniences: questing, travel, invitations, merchants, bags, trackers and the map."]]=],
        replace = [=[L["Small conveniences: travel, invitations, merchants, bags, experience and instances."]]=],
        why = "Quality of Life's subtitle names what it holds now",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[
	if spec.toggle then
		place(spec.toggle)
		s.toggle = spec.toggle
	end
]=],
        replace = [=[
	if spec.toggle and not away(spec, spec.toggle) then
		place(spec.toggle)
		s.toggle = spec.toggle
	end
]=],
        why = "a section's switch whose setting lives on another page is left out",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[
	for _, c in ipairs(spec.controls or {}) do
		place(c)
		-- A child depends on the setting before it that is none.
		if c.child then c.psParent = s.psLastParent else s.psLastParent = c end
		s.controls[#s.controls + 1] = c
	end
]=],
        replace = [=[
	local orphan = false -- a row left out: the rows under it stand on their own
	for _, c in ipairs(spec.controls or {}) do
		if away(spec, c) then
			if not c.child then orphan = true end
		else
			if c.child and orphan then c.child = nil end
			if not c.child then orphan = false end
			place(c)
			-- A child depends on the setting before it that is none.
			if c.child then c.psParent = s.psLastParent else s.psLastParent = c end
			s.controls[#s.controls + 1] = c
		end
	end
]=],
        why = "a row whose setting lives on another page is left out",
    },
}
