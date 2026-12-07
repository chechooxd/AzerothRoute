-- The hub's grouped sections (odd/tasks/hub-sections.md): a section that declares `group = "<key>"` lives
-- inside another one. It leaves the rail and becomes an entry in its group's sidebar, after the group's own
-- entries; the rail marks the group while it is open. Leveling pace sits in Characters, Gathering routes in
-- Rares (shown as World), Import in Guides. Loaded by tools/fork/patches.lua after its own list.
return {
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[
--     searchPlaceholder = "...",       -- optional; or a list of wordings, longest first (the first that fits shows)
--   })
]=],
        replace = [=[
--     searchPlaceholder = "...",       -- optional; or a list of wordings, longest first (the first that fits shows)
--     group = "<key>",                 -- optional: lives inside that section (Guides too): no rail entry of
--                                      -- its own, an entry in its sidebar after the section's own
--   })
]=],
        why = "documents the `group` field of a hub section",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[
P.ActiveSection = activeSection
]=],
        replace = [=[
P.ActiveSection = activeSection

-- Grouped sections: `group` names the section a section lives inside.
local ENTRY = "section:"
function P.SectionEntry(key) return ENTRY .. key end

local function sectionOf(key)
	for _, s in ipairs(sections) do if s.key == key then return s end end
	return nil
end

-- Whether a section lives inside another (a group no section answers to: it stands on its own).
local function member(s)
	return s.group ~= nil and s.group ~= s.key and sectionOf(s.group) ~= nil
end

-- The section a section's rail entry is: its group, else itself.
function P.GroupOf(key)
	local s = sectionOf(key or GUIDES.key)
	if s and member(s) then return s.group end
	return key or GUIDES.key
end

-- A sidebar's items, then the sections grouped under `key` after a hairline; and how many there are.
local function withMembers(items, key)
	local n = 0
	for _, s in ipairs(sections) do
		if s.group == key and member(s) then
			if n == 0 then items[#items + 1] = { separator = true } end
			n = n + 1
			items[#items + 1] = { key = ENTRY .. s.key, label = s.label or s.key, icon = s.icon }
		end
	end
	return items, n
end

-- The grouped section a sidebar key opens, or nil.
local function entrySection(key)
	if type(key) == "string" and key:sub(1, #ENTRY) == ENTRY then return key:sub(#ENTRY + 1) end
	return nil
end
]=],
        why = "a section can live inside another one (Leveling pace in Characters, Gathering routes in World, Import in Guides)",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[
function P.StepSection(delta)
	local cur = P.Section()
	for i, s in ipairs(sections) do
		if s.key == cur then
			local to = sections[i + delta]
]=],
        replace = [=[
function P.StepSection(delta)
	local cur = P.GroupOf(P.Section())
	local onRail = {}
	for _, s in ipairs(sections) do if not member(s) then onRail[#onRail + 1] = s end end
	for i, s in ipairs(onRail) do
		if s.key == cur then
			local to = onRail[i + delta]
]=],
        why = "LB / RB step through the rail's sections, past the grouped ones",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[
		if not s.foot then items[#items + 1] = { key = s.key, label = s.label or s.key, icon = s.icon } end
]=],
        replace = [=[
		if not s.foot and not member(s) then items[#items + 1] = { key = s.key, label = s.label or s.key, icon = s.icon } end
]=],
        why = "a grouped section has no rail entry of its own",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[
		if s.foot then items[#items + 1] = { key = s.key, label = s.label or s.key, icon = s.icon } end
]=],
        replace = [=[
		if s.foot and not member(s) then items[#items + 1] = { key = s.key, label = s.label or s.key, icon = s.icon } end
]=],
        why = "a grouped section has no foot entry of its own",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[
		section or GUIDES.key, function(key) P.ShowSection(key) end)
end
]=],
        replace = [=[
		P.GroupOf(section), function(key) P.ShowSection(key) end)
end

-- The Guides sidebar: the guide categories, then the sections grouped under Guides. `active` is the marked
-- entry; a category opens the guide list on it.
local function guidesNav(counts, active)
	local total = 0
	for c, k in pairs(counts) do if c ~= "Favorites" then total = total + k end end
	W.ShellNav(win, (withMembers(navItems(counts, total), GUIDES.key)), active, function(key)
		local open = entrySection(key)
		if open then return P.ShowSection(open) end
		if section then P.ShowSection(nil) end
		P.SetCategory(key)
	end)
end
]=],
        why = "the rail marks a grouped section's group; the Guides sidebar lists the sections grouped under it",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[
local function sectionNav(s)
	if not s.nav then
		W.ShellNav(win, { { key = s.key, label = s.label or s.key, icon = s.icon } }, s.key, nil)
		return
	end
	local ok, items, activeKey = pcall(s.nav)
	if not ok or type(items) ~= "table" then items, activeKey = {}, nil end
	-- onNav changes the section's state and re-renders the hub (P.Render).
	W.ShellNav(win, items, activeKey, function(key) if s.onNav then s.onNav(key) end end)
end
]=],
        replace = [=[
-- A grouped section shows its group's sidebar, itself marked.
local function sectionNav(s)
	local head = member(s) and sectionOf(s.group) or s
	if head.builtin then
		local _, _, counts = P.Entries("", "All")
		guidesNav(counts or {}, ENTRY .. s.key)
		return
	end
	local items, activeKey
	if head.nav then
		local ok, its, key = pcall(head.nav)
		if ok and type(its) == "table" then items, activeKey = its, key else items = {} end
	else
		items, activeKey = { { key = head.key, label = head.label or head.key, icon = head.icon } }, head.key
	end
	local n
	items, n = withMembers(items, head.key)
	if head ~= s then activeKey = ENTRY .. s.key end
	if not head.nav and n == 0 then
		W.ShellNav(win, items, activeKey, nil)
		return
	end
	-- onNav changes the section's state and re-renders the hub (P.Render); from a grouped section it brings
	-- its group back first.
	W.ShellNav(win, items, activeKey, function(key)
		local open = entrySection(key)
		if open then return P.ShowSection(open) end
		if section ~= head.key then P.ShowSection(head.key) end
		if head.nav and head.onNav then head.onNav(key) end
	end)
end
]=],
        why = "a section's sidebar lists the sections grouped under it; a grouped section shows its group's",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[
	local entries, n, counts = P.Entries(query, view == "browse" and category or "All")
	local total = 0
	for c, k in pairs(counts) do if c ~= "Favorites" then total = total + k end end
	W.ShellNav(win, navItems(counts, total), view == "browse" and category or nil, function(key) P.SetCategory(key) end)
]=],
        replace = [=[
	local entries, n, counts = P.Entries(query, view == "browse" and category or "All")
	guidesNav(counts, view == "browse" and category or nil)
]=],
        why = "the guide list's sidebar lists the sections grouped under Guides",
    },
    {
        file = "AzerothRoute/UI/Import.lua",
        find = [==[order = 90, foot = true,]==],
        replace = [==[order = 90, group = "Guides",]==],
        why = "Import is an entry in the Guides sidebar, not a section of its own",
    },
    {
        file = "AzerothRoute/Rares/View.lua",
        find = [==[key = "Rares", label = L["Rares"], icon = "qol-target", order = 50,]==],
        replace = [==[key = "Rares", label = L["World"], icon = "qol-target", order = 50,]==],
        why = "Rares and Gathering routes share one section, World",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = [==[
			local mine = UI.PlayerFaction()
			if mine then table.insert(parts, 1, ns.FactionName(mine)) end
]==],
        replace = [==[
			local mine = UI.PlayerFaction()
			local side = mine and ns.FactionName(mine)
			if side then table.insert(parts, 1, side) end
]==],
        why = "the guide list header skips a faction with no name instead of breaking (opening Guides from a grouped section)",
    },
}
