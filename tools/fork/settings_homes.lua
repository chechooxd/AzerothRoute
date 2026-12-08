-- One home per setting in the options window (odd/tasks/settings-cleanup.md, S1): a setting shown as a row
-- on several pages keeps the row on one page, the page of what it is for (Questing, then Guide, Map,
-- Discovery, Quality of Life), and its copies on the other pages are left out. The Essentials rows of a
-- look page (references) and the on/off beside a look row (extras) still reach it there.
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
	["maps.flightTimer"] = { "Quality of Life", "Travel", "Flights" },
	["maps.instanceDisplay"] = { "Quality of Life", "Trackers & map", "Instances" },
	["maps.instances"] = { "Quality of Life", "Trackers & map", "Instances" },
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
	["qol.xpTargetMark"] = { "Quality of Life", "Trackers & map", "Experience" },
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

local function add(spec, builtin)
]=],
        why = "each setting's one home in the options window",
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
