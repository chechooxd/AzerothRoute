-- Upgrades for you in the Dungeons hub: the dungeons of your level ranked by the gear upgrades their bosses
-- drop for you (Dungeons/Upgrades.lua), listed with each item's boss, slot, gain and drop chance
-- (UI/DungeonUpgrades.lua). Loaded by tools/fork/patches.lua after its own list.
local root = debug.getinfo(1, "S").source:match("^@(.*)[/\\]tools[/\\]fork[/\\]dungeon_upgrades%.lua$") or "."
local function read(path)
    local file = assert(io.open(root .. "/tools/fork/files/" .. path, "rb"))
    local content = file:read("*a")
    file:close()
    return content
end
return {
    {
        file = "AzerothRoute/Dungeons/Dungeons.xml",
        find = '\t<Script file="Art.lua"/>\n',
        replace = '\t<Script file="Art.lua"/>\n\t<Script file="Upgrades.lua"/>\n',
        why = "loads the dungeon upgrade ranking",
    },
    {
        file = "AzerothRoute/Dungeons/Upgrades.lua", create = true, replace = read("Dungeons/Upgrades.lua"),
        why = "ranks the dungeons of your level by the gear upgrades they drop",
    },
    {
        file = "AzerothRoute/UI/UI.xml",
        find = '\t<Script file="Dungeons.lua"/>\n',
        replace = '\t<Script file="DungeonUpgrades.lua"/>\n\t<Script file="Dungeons.lua"/>\n',
        why = "loads the Dungeons hub's Upgrades for you view",
    },
    {
        file = "AzerothRoute/UI/DungeonUpgrades.lua", create = true, replace = read("UI/DungeonUpgrades.lua"),
        why = "the Dungeons hub's Upgrades for you view",
    },
    {
        file = "AzerothRoute/UI/Dungeons.lua",
        find = '\tif key == "level" then return forYouAs(d, plevel, f) end\n',
        replace = '\tif key == "level" or key == "upgrades" then return forYouAs(d, plevel, f) end\n',
        why = "Upgrades for you ranks the dungeons For your level lists",
    },
    {
        file = "AzerothRoute/UI/Dungeons.lua",
        find = '\titems[2] = { key = "all", label = L["All dungeons"], icon = "icon-dungeon", count = all }\n',
        replace = [=[
	-- AzerothRoute: Upgrades for you (UI/DungeonUpgrades.lua), under For your level.
	items[2] = { key = "upgrades", label = L["Upgrades for you"], icon = "icon-treasure" }
	items[3] = { key = "all", label = L["All dungeons"], icon = "icon-dungeon", count = all }
]=],
        why = "the Dungeons hub's sidebar has Upgrades for you",
    },
    {
        file = "AzerothRoute/UI/Dungeons.lua",
        find = [=[
	local rows = entries(key, plevel, f)
	-- The header: where you are and what the grid holds.
]=],
        replace = [=[
	local rows = entries(key, plevel, f)
	-- AzerothRoute: Upgrades for you lists For your level's dungeons by the gear upgrades they drop for
	-- you (Dungeons/Upgrades.lua, UI/DungeonUpgrades.lua), in place of the cards.
	local UP = UI.DungeonUpgrades
	if UP then UP.Hide() end
	if key == "upgrades" and filter == "" and UP and ns.DungeonUpgrades then
		local ranked, reason = ns.DungeonUpgrades.Rank(rows, plevel)
		local n = #ranked
		W.ShellTitle(hub, L["Upgrades for you"], format(n == 1 and L["Level %d  \194\183  1 dungeon drops upgrades for you"]
			or L["Level %d  \194\183  %d dungeons drop upgrades for you"], plevel, n))
		home.Watermark:SetShown(n == 0)
		home.psCount = 0
		hidePool(cards, 1)
		hidePool(heads, 1)
		local y = UP.Render(home.Body, mainWidth(), ranked, plevel)
		home.EmptyTitle:SetShown(n == 0)
		home.EmptyNote:SetShown(n == 0)
		if n == 0 then
			local title, note = UP.Empty(reason)
			home.EmptyTitle:SetText(title)
			home.EmptyNote:SetText(note)
			y = 120
		end
		W.SetScrollContent(home.Scroll, y + 8)
		shown.view, shown.band, shown.cards, shown.heads, shown.painted, shown.upgrades = "home", key, 0, 0, 0, n
		return
	end
	-- The header: where you are and what the grid holds.
]=],
        why = "the Dungeons hub shows Upgrades for you",
    },
}
