-- AzerothRoute changes applied on top of the renamed Polestar code by tools/fork_polestar.lua.
-- Each patch: file (relative to addon/), find (exact text after the rename) and replace, or
-- create = true with the whole file in replace; why says what it is for.
-- A patch that no longer finds its text is reported and fails the run.

local root = debug.getinfo(1, "S").source:match("^@(.*)[/\\]tools[/\\]fork[/\\]patches%.lua$") or "."

local function read(rel)
    local f = assert(io.open(root .. "/tools/fork/files/" .. rel, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local patches = {
    -- Flight games (odd/tasks/flight-games.md): AzerothRoute's own games on long flights, in place of
    -- Polestar's Freedoom Arcade (user, 2026-11-22: "se pueda jugar algo ligero ... menos Doom").
    { file = "AzerothRoute/Games/Games.xml", create = true, replace = read("Games/Games.xml"), why = "flight games: load list" },
    { file = "AzerothRoute/Games/Host.lua", create = true, replace = read("Games/Host.lua"), why = "flight games: the game window" },
    { file = "AzerothRoute/Games/RuneFall.lua", create = true, replace = read("Games/RuneFall.lua"), why = "flight games: Rune Fall" },
    { file = "AzerothRoute/Games/SkyPatrol.lua", create = true, replace = read("Games/SkyPatrol.lua"), why = "flight games: Sky Patrol" },
    { file = "AzerothRoute/Games/GemBazaar.lua", create = true, replace = read("Games/GemBazaar.lua"), why = "flight games: Gem Bazaar" },
    {
        file = "AzerothRoute/Maps/Arcade.lua", overwrite = true, replace = read("Maps/Arcade.lua"),
        why = "flight games: the offer on flights opens AzerothRoute's games",
    },
    {
        file = "AzerothRoute/AzerothRoute.toc",
        find = "UI\\UI.xml\r\n",
        replace = "UI\\UI.xml\r\nGames\\Games.xml\r\n",
        why = "flight games: loaded after the interface",
    },
    {
        file = "AzerothRoute_Options/Maps/Options.lua",
        find = [=[	register({ page = L["Integrations"], section = "Freedoom Arcade", controls = {
		{ kind = "toggle", key = "maps.flightArcade", label = L["Offer Freedoom Arcade on flights"],
			help = L["On a flight with a minute or more to go, AzerothRoute asks if you want to play Freedoom Arcade by petllama while you wait: three levels of Freedoom, or the whole game when the Freedoom Arcade addon is installed. 10 seconds before you land, the game is saved, paused and closed. /ar arcade opens it any time."],
			search = "doom, freedoom, arcade, game, flight, taxi, petllama",]=],
        replace = [=[	register({ page = L["Integrations"], section = L["Compatible addons"], controls = {
		{ kind = "toggle", key = "maps.flightArcade", label = L["Offer a game on long flights"],
			help = L["On a flight with a minute or more to go, AzerothRoute asks if you want to play one of its light games while you wait: Rune Fall, Sky Patrol or Gem Bazaar. 10 seconds before you land, or in a fight, the game is paused and closed, and it goes on where it was. /ar arcade opens them any time."],
			search = "game, games, arcade, flight, taxi, rune fall, sky patrol, play",]=],
        why = "flight games: the option names AzerothRoute's games",
    },
    {
        file = "AzerothRoute/UI/GuideFrameMenu.lua",
        find = [=[table.insert(items, 5, { text = L["Play Freedoom Arcade"], icon = "gamepad", onClick = function() arcade.Open() end })]=],
        replace = [=[table.insert(items, 5, { text = L["Play a game"], icon = "gamepad", onClick = function() arcade.Open() end })]=],
        why = "flight games: the menu row",
    },
    -- The looks and skin folders are not shipped (tools/fork_polestar.lua EXCLUDE): nothing asks for them.
    {
        file = "AzerothRoute/Core/Data.lua",
        find = [[local COMPANIONS = { "AzerothRoute_Guides", "AzerothRoute_Codex", "AzerothRoute_Options", "AzerothRoute_Looks", "AzerothRoute_Nav", "AzerothRoute_SkinAPI", "AzerothRoute_Arcade", "AzerothRoute_QuestDB", "AzerothRoute_ItemDB" }
local REQUIRED = { AzerothRoute_Guides = true, AzerothRoute_Codex = true, AzerothRoute_Options = true, AzerothRoute_Looks = true }]],
        replace = [[local COMPANIONS = { "AzerothRoute_Guides", "AzerothRoute_Codex", "AzerothRoute_Options", "AzerothRoute_Nav", "AzerothRoute_QuestDB", "AzerothRoute_ItemDB" }
local REQUIRED = { AzerothRoute_Guides = true, AzerothRoute_Codex = true, AzerothRoute_Options = true }]],
        why = "the looks, skin checks and arcade folders are not shipped, so they are neither required nor compared",
    },
    {
        file = "AzerothRoute/UI/Packs.lua",
        find = "local NEEDED = { AzerothRoute_Options = true, AzerothRoute_Looks = true }",
        replace = "local NEEDED = { AzerothRoute_Options = true }",
        why = "the looks folder is not shipped, so it is not turned back on",
    },
    {
        file = "AzerothRoute/README.txt", create = true, replace = read("README.txt"),
        why = "AzerothRoute's install notes and credits in place of Polestar's README",
    },
    -- HU-05: AzerothRoute 1's settings carry over once.
    {
        file = "AzerothRoute/Core/MigrateV1.lua", create = true, replace = read("Core/MigrateV1.lua"),
        why = "reads AzerothRoute 1's saved settings once (HU-05)",
    },
    {
        file = "AzerothRoute/Core/Core.xml",
        find = '\t<Script file="Perf.lua"/>\n',
        replace = '\t<Script file="Perf.lua"/>\n\t<Script file="MigrateV1.lua"/>\n',
        why = "loads the AzerothRoute 1 migration",
    },
    {
        file = "AzerothRoute/AzerothRoute.toc",
        find = "## SavedVariables: AzerothRouteDB\r\n",
        replace = "## SavedVariables: AzerothRouteDB, AzerothRouteSavedDB\r\n",
        why = "AzerothRoute 1's account settings (AzerothRouteSavedDB), read by Core/MigrateV1.lua",
    },
    -- Talents: Polestar's plans (27, every class) are on, with AzerothRoute's "Apply talents".
    {
        file = "AzerothRoute/Talents/Talents.lua", find = "T.SOON = true",
        replace = "T.SOON = false -- AzerothRoute: the plans are on (user request, 2026-11-20)",
        why = "shows the talent plans instead of Coming soon",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [[		-- Talents: { L["Talents"], { L["Talent plan"] } } here once the plans are back (Talents.lua, T.SOON).]],
        replace = [[		{ L["Talents"], { L["Talent plan"] } },]],
        why = "restores the Talents tab in Options now that the plans are on",
    },
    {
        file = "AzerothRoute/Talents/Apply.lua", create = true, replace = read("Talents/Apply.lua"),
        why = "Apply talents: spends unspent points on the followed plan (AzerothRoute 1 feature)",
    },
    {
        file = "AzerothRoute/Talents/Talents.xml",
        find = '\t<Script file="Builds.lua"/>\n',
        replace = '\t<Script file="Builds.lua"/>\n\t<Script file="Sources.lua"/>\n\t<Script file="IcyVeins.lua"/>\n\t<Script file="GameTree.lua"/>\n\t<Script file="Import.lua"/>\n\t<Script file="Apply.lua"/>\n\t<Script file="Toast.lua"/>\n',
        why = "loads the Icy Veins plans (Sources.lua, generated IcyVeins.lua), the installed game's trees (GameTree.lua, written by tools/gamedata), imported plans, Apply.lua and the talent point card",
    },
    -- The Battle.net look (Theme/Battlenet.lua): rounded surfaces, flat headers, blue primary buttons.
    {
        file = "AzerothRoute/Theme/Battlenet.lua", create = true, replace = read("Theme/Battlenet.lua"),
        why = "the Battle.net look over the house style",
    },
    {
        -- The settings' groups are tabs in the top bar (Theme/Battlenet.lua): a group folded before
        -- would leave its tab without its pages, so none is folded.
        file = "AzerothRoute_Options/UI/Options.lua",
        find = "\t\t\tlocal fold = folded[g.key] and true or false\n",
        replace = "\t\t\tlocal fold = false -- AzerothRoute: groups are top bar tabs, never folded\n",
        why = "settings groups are never folded",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = '\t{ key = "look", label = L["Look"] },\n\t{ key = "setup", label = L["Setup"] },\n\t{ key = "about", label = L["About"] },\n',
        replace = '\t{ key = "look", label = L["Look"] },\n\t{ key = "setup", label = L["Setup"] },\n\t{ key = "interface", label = L["Game interface (advanced)"] },\n\t{ key = "about", label = L["About"], solo = true },\n',
        why = "adds the Game interface (advanced) group, Aura Studio in it, after Setup (settings cleanup, S2), and a solo top-bar section for About",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = '\tif o >= 20 and o < 30 then return "look" end\n',
        replace = '\tif o >= 20 and o < 30 then return "look" end\n\tif o >= 31 and o < 40 then return "interface" end\n',
        why = "routes Game interface orders 31-39 cleanly without touching Map order 30",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = 'add({ page = L["Integrations"], section = "Spoken", controls = {\n',
        replace = 'local COMPATIBLE_ADDONS = L["Compatible addons"]\nadd({ page = L["Integrations"], section = COMPATIBLE_ADDONS, controls = {\n',
        why = "consolidates single-toggle integrations into Compatible addons",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = '\t\tlocal room = tonumber(rawget(win, "psMainW")) or 0\n\t\twin.Install:SetShown(room >= SIZE.INSTALL_ROOM)\n',
        replace = '\t\tlocal room = tonumber(rawget(win, "psMainW")) or 0\n\t\tlocal noRoom = room < SIZE.INSTALL_ROOM\n\t\twin.Install.psNoRoom = noRoom\n\t\twin.Install:SetShown(not noRoom)\n',
        why = "tracks psNoRoom so Battlenet.ToolsToBar never re-shows Install when main column lacks room",
    },
    {
        file = "AzerothRoute_Options/Nav/Options.lua",
        find = '\t\tpage = L["Integrations"], section = "Shortest Path Forever",\n',
        replace = '\t\tpage = L["Integrations"], section = L["Compatible addons"],\n',
        why = "consolidates single-toggle Shortest Path Forever option into Compatible addons",
    },
    {
        file = "AzerothRoute_Options/UI/GuideOptions.lua",
        find = '\tregister({ page = L["Integrations"], section = "Questie", controls = {\n',
        replace = '\tregister({ page = L["Integrations"], section = L["Compatible addons"], controls = {\n',
        why = "consolidates single-toggle Questie option into Compatible addons",
    },
    {
        file = "AzerothRoute_Options/Nav/ArrowOptions.lua",
        find = '\t{ page = PAGE, key = "arrow", icon = "icon-goto", order = 22, group = "look", tab = L["Look"], section = L["Arrow"],\n',
        replace = '\t{ page = PAGE, key = "arrow", icon = "dart", order = 22, group = "look", tab = L["Look"], section = L["Arrow"],\n',
        why = "gives Arrow its own distinct icon instead of colliding with Route lines",
    },
    {
        file = "AzerothRoute_Options/Nav/PinsOptions.lua",
        find = '\t{ page = PAGE, key = "mappins", icon = "icon-goto", order = 23, group = "look", tab = L["Pins"], section = L["Target pin"],\n',
        replace = '\t{ page = PAGE, key = "mappins", icon = "icon-explore", order = 23, group = "look", tab = L["Pins"], section = L["Target pin"],\n',
        why = "gives Map pins its own distinct icon instead of colliding with Route lines",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        -- SetSubtitle's own width (the layout pass keeps the body's width).
        find = "\t-- The main column's width between its pads (a hub's narrower column too).\n\tf.Subtitle:SetWidth(f.BodyWidth)\n",
        replace = "\t-- The main column's width between its pads (respecting docked header search when active).\n"
            .. '\tf.Subtitle:SetWidth(rawget(f, "psSubtitleW") or f.BodyWidth)\n',
        why = "keeps Subtitle wrapped cleanly when header search is docked",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = "\t\t\titems[#items + 1] = { group = true, key = GROUP_PREFIX .. g.key, label = g.label, folded = fold }\n",
        replace = "\t\t\titems[#items + 1] = { group = true, key = GROUP_PREFIX .. g.key, label = g.label, folded = fold, solo = g.solo or nil }\n",
        why = "forwards solo-group metadata to Battlenet groupNav",
    },
    {
        -- The top bar's search is global (Theme/Battlenet.lua): typed outside a section with its own search,
        -- it looks the text up in Lookup (guides, items, mounts, NPCs, quests, places) instead of the guide list.
        file = "AzerothRoute/UI/Picker.lua",
        find = [=[	if s and text ~= "" then section = nil end
	-- A new search looks through every guide; a category picked while
	-- searching narrows it.]=],
        replace = [=[	-- AzerothRoute: the global search: Lookup takes the text.
	if text ~= "" and UI.ShowLookup then
		UI.ShowLookup({ query = text })
		return
	end
	if s and text ~= "" then section = nil end
	-- A new search looks through every guide; a category picked while
	-- searching narrows it.]=],
        why = "the hub's search is global (Lookup)",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = "\twin.Search:SetShown(not s or s.search ~= nil)\n",
        replace = "\twin.Search:Show() -- AzerothRoute: the global search is there in every section\n",
        why = "the global search shows in every section",
    },
    -- The hub's close lives in the top bar (Theme/Battlenet.lua: BarClose, the old one hidden), so the star
    -- takes the art's corner and its dark ground holds the star alone (user, 2026-11-22: "eso deberia ser
    -- solo para la estrella (marcar como favorito) ya que la x de antesx esta fuera").
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = "\td.Star:SetPoint(\"RIGHT\", win.Close, \"LEFT\", -4, 0)\n",
        replace = "\tif rawget(win, \"BarClose\") then -- AzerothRoute: the close is in the top bar\n"
            .. "\t\td.Star:SetPoint(\"TOPRIGHT\", d.Art, \"TOPRIGHT\", -12, -12)\n"
            .. "\telse\n"
            .. "\t\td.Star:SetPoint(\"RIGHT\", win.Close, \"LEFT\", -4, 0)\n"
            .. "\tend\n",
        why = "the favourite star takes the art's corner when the close is in the top bar",
    },
    {
        file = "AzerothRoute/UI/Picker.lua",
        find = "\t\tlocal alone = Theme.Kit() ~= nil\n",
        replace = "\t\tlocal alone = Theme.Kit() ~= nil or rawget(win, \"BarClose\") ~= nil -- AzerothRoute\n",
        why = "the star's dark ground holds the star alone when the close is in the top bar",
    },
    -- Quest icons on enemy nameplates: on by default; the sword to kill, the bag to loot, as the target list
    -- (user, 2026-11-21: "que la barra del enemigo salga el saquito o espada segun lo que se requiera").
    {
        file = "AzerothRoute/Quests/QuestDB.lua",
        find = "\tnameplateIcons = false, -- quest icon on nameplates of objective mobs\n",
        replace = "\tnameplateIcons = true, -- quest icon on nameplates of objective mobs (AzerothRoute: on)\n",
        why = "nameplate quest icons on by default",
    },
    {
        file = "AzerothRoute/Quests/Tooltips.lua",
        find = [=[	-- All objectives on nameplates are mobs to kill or loot: show the game's skull.
	local skullTex = ns.Theme and ns.Theme.Media and ns.Theme.Media("icon-skull")
		or "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
	f.tex:SetTexture(skullTex)
	f.tex:SetVertexColor(1, 1, 1, 1)]=],
        replace = [=[		-- AzerothRoute: what the quest needs from the mob, as the target list shows it: the sword to kill
	-- it, the bag to loot an item it drops; in the accent.
	local T = ns.Theme
	f.tex:SetTexture(T and T.Media and T.Media((Q.NameplateLook(npc))) or "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
	if T and T.Accent then f.tex:SetVertexColor(T.Accent()) else f.tex:SetVertexColor(1, 1, 1, 1) end]=],
        why = "the nameplate icon says kill or loot",
    },
    {
        file = "AzerothRoute/Quests/Tooltips.lua",
        find = "-- Units currently showing a quest icon (tests, debugging).\n",
        replace = [=[-- AzerothRoute: the nameplate icon for NPC id: "icon-kill" while an open objective needs it killed, else
-- "icon-collect" while one needs an item it drops (the sword when both). -> media name
function Q.NameplateLook(npcID)
	local list = npcID and Q.ObjectivesForNpc(npcID)
	local loot = false
	for _, o in ipairs(list or {}) do
		if not o.done and not (o.entry and o.entry.ready) then
			if o.kind == 1 then return "icon-kill" end
			if o.kind == 2 then loot = true end
		end
	end
	return loot and "icon-collect" or "icon-kill"
end

-- Units currently showing a quest icon (tests, debugging).
]=],
        why = "kill or loot on the nameplate",
    },
    -- Lookup's preview (UI/Preview.lua): mounts, gear and NPCs as the collections show them.
    {
        file = "AzerothRoute/UI/Preview.lua", create = true, replace = read("UI/Preview.lua"),
        why = "Lookup's model preview",
    },
    {
        file = "AzerothRoute/UI/Lookup.lua",
        find = [=[	else
		d.Status:Hide()
	end
	local Lk = ns.Lookup]=],
        replace = [=[	else
		d.Status:Hide()
	end
	-- AzerothRoute: the thing itself, as the game's collections show it (UI/Preview.lua).
	if UI.LookupPreview then y = y + UI.LookupPreview.Show(d, s.kind, s.id, y, DETAIL_W - DPAD * 2) end
	local Lk = ns.Lookup]=],
        why = "the preview under a result's title",
    },
    {
        file = "AzerothRoute/UI/Lookup.lua",
        find = [=[	for _, p in ipairs({ d.Well, d.Title, d.Sub, d.Status, d.Head, d.Scroll, d.Note, d.Primary, d.Secondary }) do p:Hide() end]=],
        replace = [=[	for _, p in ipairs({ d.Well, d.Title, d.Sub, d.Status, d.Head, d.Scroll, d.Note, d.Primary, d.Secondary }) do p:Hide() end
	if UI.LookupPreview then UI.LookupPreview.Hide(d) end -- AzerothRoute]=],
        why = "no preview on an empty page",
    },
    {
        file = "AzerothRoute/UI/UI.xml",
        find = '\t<Script file="Lookup.lua"/>\n',
        replace = '\t<Script file="Preview.lua"/>\n\t<Script file="Lookup.lua"/>\n',
        why = "loads the preview before Lookup",
    },
    {
        -- Folded under the top bar (Theme/Battlenet.lua): the bar alone, the header and its title go too.
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[		away(rawget(win, "ThanksLink"))
		O.HideMore()
		W.HideMenu()
		win:SetHeight(SH.header + 2)]=],
        replace = [=[		away(rawget(win, "ThanksLink"))
		-- AzerothRoute: under the top bar the window folds to the bar; the header (its title) goes too.
		local bar = rawget(win, "psTopBar")
		if bar then away(win.Header) end
		O.HideMore()
		W.HideMenu()
		win:SetHeight(bar and (bar + 2) or (SH.header + 2))]=],
        why = "folded settings keep the top bar only",
    },
    {
        -- The body's view height leaves out the Battle.net look's top bar (Theme/Battlenet.lua).
        file = "AzerothRoute/Theme/Widgets.lua",
        find = "\tf.psViewH = f:GetHeight() - SHELL.header - (tabs and SHELL.tabs or 0) - (foot and SHELL.footer or 0) - ph\n",
        replace = "\tf.psViewH = f:GetHeight() - (rawget(f, \"psTopBar\") or 0) - SHELL.header - (tabs and SHELL.tabs or 0) - (foot and SHELL.footer or 0) - ph\n",
        why = "the body's height under a top bar",
    },
    {
        file = "AzerothRoute/Theme/Theme.xml",
        find = '\t<Script file="Widgets.lua"/>\n',
        replace = '\t<Script file="Widgets.lua"/>\n\t<Script file="Battlenet.lua"/>\n\t<Script file="SkinChrome.lua"/>\n\t<Script file="SkinClassic.lua"/>\n\t<Script file="SkinMarble.lua"/>\n\t<Script file="SkinTerminal.lua"/>\n',
        why = "loads the Battle.net look after the widgets it wraps, then SkinChrome and AzerothRoute's skins over it",
    },
    -- AzerothRoute's own skins (user, 2026-11-22: "crea 2 nuevas skin para esta nueva ui"): Classic (the game's
    -- buttons and frames) and Marble (white marble and gold), registered through the Skin API's checks,
    -- which now load with the core (tools/fork_polestar.lua MOVE) instead of a folder of their own.
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[local function iconFrame(b)
	-- The game's looks draw their own plates, page arrows and close button.
	Theme.KitIconButton(b)]=],
        replace = [=[local function iconFrame(b)
	-- The game's looks draw their own plates, page arrows and close button.
	if not (Theme.PaintChrome and Theme.PaintChrome("iconButton", b)) then
		if not (Theme.PaintClassicIcon and Theme.PaintClassicIcon(b)) then Theme.KitIconButton(b) end
	end]=],
        why = "give a registered skin's chrome, then Classic, first paint of the shared icon buttons",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[	b:SetSize(size, size)
	hoverTexture(b)
	local g = b:CreateTexture(nil, "ARTWORK")]=],
        replace = [=[	b:SetSize(size, size)
	b.psIconHover = hoverTexture(b)
	local g = b:CreateTexture(nil, "ARTWORK")]=],
        why = "let Classic temporarily hide the ordinary icon hover",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[function W.SetIcon(b, icon)
	b.psIconName = icon
	b.Icon:SetTexture(Theme.Media(Theme.Icon(icon)))
end]=],
        replace = [=[function W.SetIcon(b, icon)
	b.psIconName = icon
	b.Icon:SetTexture(Theme.Media(Theme.Icon(icon)))
	if not (Theme.PaintChrome and Theme.PaintChrome("iconButton", b)) and Theme.PaintClassicIcon then
		Theme.PaintClassicIcon(b)
	end
end]=],
        why = "repaint a registered skin's chrome, else Classic icon art, when a control changes glyph",
    },
    {
        file = "AzerothRoute/UI/GuideFrameLook.lua",
        find = [=[		local kit, mid = Theme.KitTab(b, b.psActive, nil, true, b.Close)
]=],
        replace = [=[		local kit, mid = Theme.KitTab(b, b.psActive, nil, true, b.Close)
		local classic, hideClassicBar
		if Theme.PaintChrome then
			classic, hideClassicBar = Theme.PaintChrome("tab", b, b.psActive, GF.BarsBottom())
		end
		if not classic and Theme.PaintClassicTab then
			classic = Theme.PaintClassicTab(b, b.psActive, GF.BarsBottom())
			hideClassicBar = classic
		end
]=],
        why = "paint guide tabs with a registered skin's chrome, else the Classic chrome",
    },
    {
        file = "AzerothRoute/UI/GuideFrameLook.lua",
        find = [=[		elseif kit then
			b.Selected:Hide()
			b.Bar:Hide()
			W.Color(b.Label, b.psActive and "title" or "tabRest")
		end]=],
        replace = [=[		elseif kit or hideClassicBar then
			b.Selected:Hide()
			b.Bar:Hide()
			W.Color(b.Label, b.psActive and "title" or "tabRest")
		elseif b.psClassicTab or classic then
			b.Selected:SetShown(b.psActive)
			b.Bar:SetShown(b.psActive)
			W.Color(b.Label, b.psActive and "text" or "textMuted")
		end]=],
        why = "replace and restore the guide strip's selection wash and underline as the skin changes",
    },
    {
        file = "AzerothRoute/Theme/Theme.xml",
        find = '\t<Script file="SkinApi.lua"/>\n',
        replace = '\t<Script file="SkinApi.lua"/>\n\t<Script file="SkinCheck.lua"/>\n',
        why = "loads the Skin API's checks with the core",
    },
    {
        file = "AzerothRoute/Theme/SkinChrome.lua", create = true, replace = read("Theme/SkinChrome.lua"),
        why = "shared widget chrome registry and builders for full-UI skins",
    },
    {
        file = "AzerothRoute/Theme/SkinClassic.lua", create = true, replace = read("Theme/SkinClassic.lua"),
        why = "the Classic skin",
    },
    {
        file = "AzerothRoute/Theme/SkinMarble.lua", create = true, replace = read("Theme/SkinMarble.lua"),
        why = "the Marble skin",
    },
    {
        file = "AzerothRoute/UI/CombatCore.lua", create = true, replace = read("UI/CombatCore.lua"),
        why = "adds shared Forever 16001 combat, curve, duration, and animation primitives",
    },
    {
        file = "AzerothRoute/UI/UnitFrameSkin.lua", create = true, replace = read("UI/UnitFrameSkin.lua"),
        why = "adds the shared unit-frame and cast-bar visual engine",
    },
    {
        file = "AzerothRoute/UI/UnitFrames.lua", create = true, replace = read("UI/UnitFrames.lua"),
        why = "adds the opt-in custom secure unit frames and player cast bar",
    },
    {
        file = "AzerothRoute/UI/UnitFramesDebug.lua", create = true, replace = read("UI/UnitFramesDebug.lua"),
        why = "adds /ar ufdebug and /ar ufdump slash diagnostics for unit frames",
    },
    {
        file = "AzerothRoute/UI/UnitFrameTile.lua", create = true, replace = read("UI/UnitFrameTile.lua"),
        why = "adds shared secure unit tile kit for boss and raid frames",
    },
    {
        file = "AzerothRoute/UI/BossFrames.lua", create = true, replace = read("UI/BossFrames.lua"),
        why = "adds opt-in custom boss1..5 frames",
    },
    {
        file = "AzerothRoute/UI/RaidFrames.lua", create = true, replace = read("UI/RaidFrames.lua"),
        why = "adds opt-in custom raid frames with reversible native-frame parking",
    },
    {
        file = "AzerothRoute/UI/PlayerAuras.lua", create = true, replace = read("UI/PlayerAuras.lua"),
        why = "adds opt-in BuffFrame/DebuffFrame replacement with weapon enchants and private anchors",
    },
    {
        file = "AzerothRoute/UI/AuraSpellIndex.lua", create = true, replace = read("UI/AuraSpellIndex.lua"),
        why = "adds multi-rank spellbook indexer and passive out-of-combat aura learner",
    },
    {
        file = "AzerothRoute/UI/AuraEngine.lua", create = true, replace = read("UI/AuraEngine.lua"),
        why = "adds declarative multi-display Aura Studio runtime (Icons, Bars, Dynamic Groups, Class Templates)",
    },
    {
        file = "AzerothRoute/UI/AuraStrings.lua", create = true, replace = read("UI/AuraStrings.lua"),
        why = "adds safe pure-Lua !AR1 export/import codec for Aura Studio without loadstring",
    },
    {
        file = "AzerothRoute/UI/CooldownManagerSkin.lua", create = true, replace = read("UI/CooldownManagerSkin.lua"),
        why = "adds opt-in weak-table in-place skin for Blizzard CooldownViewer frames",
    },
    {
        file = "AzerothRoute/UI/ClassResources.lua", create = true, replace = read("UI/ClassResources.lua"),
        why = "adds Classic+ combo points, Druid shift mana, 5-Second Rule, and mana cost preview",
    },
    {
        file = "AzerothRoute/UI/Chat.lua", create = true, replace = read("UI/Chat.lua"),
        why = "adds the opt-in cleaner chat styling, formatting, and copy dialog",
    },
    {
        file = "AzerothRoute/UI/Meters.lua", create = true, replace = read("UI/Meters.lua"),
        why = "adds the opt-in native combat and threat meter",
    },
    {
        file = "AzerothRoute/UI/UI.xml",
        find = '\t<Script file="NameTargets.lua"/>\n',
        replace = '\t<Script file="NameTargets.lua"/>\n\t<Script file="CombatCore.lua"/>\n\t<Script file="UnitFrameSkin.lua"/>\n\t<Script file="UnitFrames.lua"/>\n\t<Script file="UnitFramesDebug.lua"/>\n\t<Script file="UnitFrameTile.lua"/>\n\t<Script file="BossFrames.lua"/>\n\t<Script file="RaidFrames.lua"/>\n\t<Script file="PlayerAuras.lua"/>\n\t<Script file="AuraSpellIndex.lua"/>\n\t<Script file="AuraEngine.lua"/>\n\t<Script file="AuraStrings.lua"/>\n\t<Script file="CooldownManagerSkin.lua"/>\n\t<Script file="ClassResources.lua"/>\n\t<Script file="Chat.lua"/>\n\t<Script file="Meters.lua"/>\n',
        why = "loads combat core, unit frames, boss/raid frames, auras, combat alerts/CDs/resources, cleaner chat, and combat meters",
    },
    {
        file = "AzerothRoute_Options/UI/Looks/UnitFrames.lua", create = true, replace = read("UI/UnitFrameOptions.lua"),
        why = "adds unit-frame style, toggle, preset, and colour settings with live preview",
    },
    {
        file = "AzerothRoute_Options/UI/Looks/Combat.lua", create = true, replace = read("UI/CombatOptions.lua"),
        why = "adds Combat & Auras settings page with live preview, presets, and class resource controls",
    },
    {
        file = "AzerothRoute_Options/UI/Looks/AuraStudio.lua", create = true, replace = read("UI/AuraStudioOptions.lua"),
        why = "adds visual Aura Studio editor (/ar auras) with spellbook picker and live preview",
    },
    {
        file = "AzerothRoute/Maps/MinimapButton.lua",
        find = '\titems[#items + 1] = { text = L["Lookup"], icon = "search", onClick = open("SHOW_LOOKUP") }\n\titems[#items + 1] = { text = L["Settings"], icon = "sliders", onClick = open("SHOW_OPTIONS") }\n',
        replace = '\titems[#items + 1] = { text = L["Lookup"], icon = "search", onClick = open("SHOW_LOOKUP") }\n\titems[#items + 1] = { text = L["Aura Studio"], icon = "bolt", onClick = function()\n\t\tns.SetHidden(false)\n\t\tif ns.UI and ns.UI.ShowOptions then ns.UI.ShowOptions("aurastudio")\n\t\telse ns.Fire("SHOW_OPTIONS") end\n\tend }\n\titems[#items + 1] = { text = L["Settings"], icon = "sliders", onClick = open("SHOW_OPTIONS") }\n',
        why = "adds Aura Studio shortcut to minimap and launcher context menu",
    },
    {
        file = "AzerothRoute_Options/UI/Looks/Chat.lua", create = true, replace = read("UI/ChatOptions.lua"),
        why = "adds cleaner chat settings and live preview",
    },
    {
        file = "AzerothRoute_Options/UI/Looks/Meters.lua", create = true, replace = read("UI/MetersOptions.lua"),
        why = "adds combat and threat meter settings and live preview",
    },
    {
        file = "AzerothRoute_Options/AzerothRoute_Options.toc",
        find = "UI\\Looks\\Theme.lua\r\n",
        replace = "UI\\Looks\\Theme.lua\r\nUI\\Looks\\UnitFrames.lua\r\nUI\\Looks\\Combat.lua\r\nUI\\Looks\\AuraStudio.lua\r\nUI\\Looks\\Chat.lua\r\nUI\\Looks\\Meters.lua\r\n",
        why = "loads unit-frame, combat & auras, aura studio, chat, and meter settings pages",
    },
    -- World objects that glow (user, 2026-11-22: "cuando se trate de misiones de interactuar con cosas del
    -- mundo ... estos objetos brillen como en wow retail y que esa opcion se pueda activar o no"): the object
    -- the game's interact targeting picks, when a quest needs it or it is a herb or ore vein.
    {
        file = "AzerothRoute/QoL/ObjectGlow.lua", create = true, replace = read("QoL/ObjectGlow.lua"),
        why = "the glow on quest objects, herbs and ore",
    },
    {
        file = "AzerothRoute/QoL/QoL.xml",
        find = '\t<Script file="InstanceTrack.lua"/>\n',
        replace = '\t<Script file="InstanceTrack.lua"/>\n\t<Script file="ObjectGlow.lua"/>\n',
        why = "loads the object glow",
    },
    {
        file = "AzerothRoute_Options/QoL/ObjectGlowOptions.lua", create = true, replace = read("QoL/ObjectGlowOptions.lua"),
        why = "the World objects settings",
    },
    {
        file = "AzerothRoute_Options/AzerothRoute_Options.toc",
        find = "Quests\\Options.lua\r\n",
        replace = "Quests\\Options.lua\r\nQoL\\ObjectGlowOptions.lua\r\n",
        why = "loads the World objects settings",
    },
    -- The XP bar's marks (the guide's level, completed quest XP) on a classic-style XP bar too (user,
    -- 2026-11-22: "en la barra de experiencia no se ve el dato que generamos", a screenshot of a classic bar):
    -- Polestar only looked for the game's tracking bars (StatusTrackingBarManager).
    {
        file = "AzerothRoute/QoL/XPMark.lua",
        find = [=[		if type(bar) == "table" and bar.StatusBar and bar.IsShown and bar:IsShown() then return bar end
	end
	return nil
end
Mark.Bar = xpBar]=],
        replace = [=[		if type(bar) == "table" and bar.StatusBar and bar.IsShown and bar:IsShown() then return bar end
	end
	return Mark.ClassicBar()
end
Mark.Bar = xpBar

-- AzerothRoute: without the game's tracking bars, the classic XP bar (MainMenuExpBar), or a UI addon's own,
-- found by its values: a shown StatusBar, named like an XP bar, holding the player's XP out of the level's.
-- The search runs once every 30 seconds at most while none is found; the bar found is kept.
local found, searched
local function isXPBar(sb)
	local ok, kind = pcall(sb.GetObjectType, sb)
	if not ok or kind ~= "StatusBar" then return false end
	local okShown, shown = pcall(sb.IsShown, sb)
	if not (okShown and shown) then return false end
	local xp = readable(UnitXP and UnitXP("player"))
	local limit = readable(UnitXPMax and UnitXPMax("player"))
	if type(xp) ~= "number" or type(limit) ~= "number" or limit <= 0 then return false end
	local okRange, _, hi = pcall(sb.GetMinMaxValues, sb)
	local okValue, value = pcall(sb.GetValue, sb)
	return okRange and okValue and readable(hi) == limit and readable(value) == xp
end
Mark.IsXPBar = isXPBar
function Mark.ClassicBar()
	local classic = _G.MainMenuExpBar
	if type(classic) == "table" and classic.IsShown and classic:IsShown() then return classic end
	if found and found:IsShown() then return found end
	local now = GetTime and GetTime() or 0
	if searched and now - searched < 30 then return nil end
	searched = now
	for name, v in pairs(_G) do
		if type(name) == "string" and type(v) == "table" and type(v.GetObjectType) == "function"
			and (name:find("[Xx][Pp]") or name:find("[Ee]xp")) and isXPBar(v) then
			found = v
			return v
		end
	end
	return nil
end
-- The part of the bar its fill covers: the tracking bar's StatusBar, or the bar itself.
function Mark.Fill(bar) return type(bar.StatusBar) == "table" and bar.StatusBar or bar end]=],
        why = "the guide mark on a classic-style XP bar",
    },
    {
        file = "AzerothRoute/QoL/XPMark.lua",
        find = "\t\tframe:SetAllPoints(bar.StatusBar)\n",
        replace = "\t\tframe:SetAllPoints(Mark.Fill(bar))\n",
        why = "the guide mark over a classic bar's fill",
    },
    {
        file = "AzerothRoute/QoL/QuestXP.lua",
        find = "\t\tframe:SetAllPoints(bar.StatusBar)\n",
        replace = "\t\tframe:SetAllPoints(type(bar.StatusBar) == \"table\" and bar.StatusBar or bar)\n",
        why = "completed quest XP over a classic bar's fill",
    },
    {
        file = "AzerothRoute/QoL/QuestXP.lua",
        find = "\tlocal tick = type(bar.ExhaustionTick) == \"table\" and bar.ExhaustionTick or nil\n",
        replace = "\tlocal tick = type(bar.ExhaustionTick) == \"table\" and bar.ExhaustionTick\n\t\tor (bar == _G.MainMenuExpBar and type(_G.ExhaustionTick) == \"table\" and _G.ExhaustionTick) or nil\n",
        why = "the classic bar's rested tick",
    },
    {
        file = "AzerothRoute/QoL/QuestXP.lua",
        find = "\tlocal bar = QoL.XPMark.Bar()\n\tif not bar then if frame then frame:Hide() end; return end\n",
        replace = "\tlocal bar = QoL.XPMark.Bar()\n\tif not bar then if frame then frame:Hide() end; return end\n\t-- A classic-style bar is hooked as the tracking bars are (hookBars).\n\tif type(bar.StatusBar) ~= \"table\" and bar.HookScript then hook(bar) end\n",
        why = "a classic bar's show and tooltip hooks",
    },
    -- A classic bar has no OverlayFrame (a UI addon's may hold anything there): only a frame's level is read.
    {
        file = "AzerothRoute/QoL/XPMark.lua",
        find = "\tlocal over = bar.OverlayFrame\n",
        replace = "\tlocal over = type(bar.OverlayFrame) == \"table\" and bar.OverlayFrame or nil\n",
        why = "a classic bar without an overlay frame",
    },
    {
        file = "AzerothRoute/QoL/QuestXP.lua",
        find = "\tlocal overlay = bar.OverlayFrame\n",
        replace = "\tlocal overlay = type(bar.OverlayFrame) == \"table\" and bar.OverlayFrame or nil\n",
        why = "a classic bar without an overlay frame",
    },
    -- A third (user, 2026-11-22: "agrega otra skin tipo terminal code, cyberpunk").
    {
        file = "AzerothRoute/Theme/SkinTerminal.lua", create = true, replace = read("Theme/SkinTerminal.lua"),
        why = "the Terminal skin",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[		if self.psPrimary then
			local r, g, bb = Theme.Accent()
			if d and d.bg then d.bg:SetVertexColor(r, g, bb, 1) end
			if self.psBorder then for i = 1, 4 do self.psBorder[i]:SetVertexColor(r, g, bb, 1) end end
			W.Uncolor(self.Label)
			self.Label:SetTextColor(Theme.Color("onAccent"))
			if icon then icon:SetVertexColor(Theme.Color("onAccent")) end
			-- The house primary: one lit line inside its top edge.
			if Theme.SkinKey() == "polestar" and not self.psGhost then]=],
        replace = [=[		if self.psPrimary then
			-- AzerothRoute: a look may give primary buttons its own colour (Theme.PrimaryFill); else the accent.
			local r, g, bb = (Theme.PrimaryFill or Theme.Accent)()
			if d and d.bg then d.bg:SetVertexColor(r, g, bb, 1) end
			if self.psBorder then for i = 1, 4 do self.psBorder[i]:SetVertexColor(r, g, bb, 1) end end
			W.Uncolor(self.Label)
			if Theme.PrimaryText then self.Label:SetTextColor(Theme.PrimaryText()) else self.Label:SetTextColor(Theme.Color("onAccent")) end
			if icon then if Theme.PrimaryText then icon:SetVertexColor(Theme.PrimaryText()) else icon:SetVertexColor(Theme.Color("onAccent")) end end
			-- The house primary: one lit line inside its top edge (not on the Battle.net look's rounded button).
			if Theme.SkinKey() == "polestar" and not self.psGhost and not Theme.Battlenet then]=],
        why = "primary buttons in Battle.net blue with white text",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[	b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.Icon:SetPoint("CENTER", self, "CENTER", 0, -1) end end)
	b:SetScript("OnMouseUp", function(self) self.Icon:SetPoint("CENTER", self, "CENTER", 0, 0) end)]=],
        replace = [=[	b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.Icon:SetPoint("CENTER", self, "CENTER", 0, -1) end end)
	b:SetScript("OnMouseUp", function(self) self.Icon:SetPoint("CENTER", self, "CENTER", 0, 0) end)
	b:HookScript("OnHide", function(self)
		self.Icon:SetPoint("CENTER", self, "CENTER", 0, 0)
		W.Color(self.Icon, self.psActive and "accent" or "icon", self:IsEnabled() and 1 or 0.35)
	end)]=],
        why = "resets IconButton offset and icon tint on hide",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[	b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.Label:SetPoint("CENTER", self, "CENTER", self.psLabelX or 0, -1) end end)
	b:SetScript("OnMouseUp", function(self) self.Label:SetPoint("CENTER", self, "CENTER", self.psLabelX or 0, 0) end)]=],
        replace = [=[	b:SetScript("OnMouseDown", function(self)
		if self:IsEnabled() then
			self.Label:SetPoint("CENTER", self, "CENTER", self.psLabelX or 0, -1)
			if not self.psGhost then self.psPressed = true; W.RepaintButton(self) end
		end
	end)
	b:SetScript("OnMouseUp", function(self)
		self.Label:SetPoint("CENTER", self, "CENTER", self.psLabelX or 0, 0)
		if self.psPressed then self.psPressed = nil; W.RepaintButton(self) end
	end)
	b:HookScript("OnHide", function(self)
		if self.psPressed then self.psPressed = nil; W.RepaintButton(self) end
	end)]=],
        why = "preserves primary/danger button fills through mouse press and release",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[-- Re-run a button's paint (after toggling psPrimary).
function W.RepaintButton(b)
	local fn = painters[b]
	if fn then
		if not b.psPrimary then W.Color(b.Label, b.psDanger and "danger" or (b.psGhost and "textDim" or "text")) end
		fn(b)
	end
end]=],
        replace = [=[-- Re-run a button's paint (after toggling psPrimary or psPressed).
function W.RepaintButton(b)
	local fn = painters[b]
	if fn then
		if not b.psGhost then Theme.Repaint(b) end
		if not b.psPrimary then W.Color(b.Label, b.psDanger and "danger" or (b.psGhost and "textDim" or "buttonText")) end
		fn(b)
	end
end]=],
        why = "repaints base control background before clearing psPrimary so old selected pills never keep accent fill; plain labels take the skin's buttonText",
    },
    -- The target button and its list: common mobs in the accent gold, not red (user, 2026-11-21: "corrige esos
    -- colores, son horribles y no pega con el azul"); elites stay quest blue, NPCs green, far items red.
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = '\treturn VERB_ICON[verb] or "icon-kill", "danger", false\n',
        replace = '\treturn VERB_ICON[verb] or "icon-kill", "accent", false -- AzerothRoute: gold, not red\n',
        why = "common mobs in the accent gold",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[		local look = r.looks and r.applied and r.looks[r.applied]
		local tone = look and select(2, Buttons.TargetLook(look[1], r.applied, look[2], look[3])) or "danger"
		color(r.Name, tone)
		color(r.Note, "textDim")
		color(r.Mark, (r.closeUnit or r.psNear) and "success" or (tone == "success" and "textDim" or "danger"))]=],
        replace = [=[		local T = Theme()
		-- The skin's target list look (Theme.ChromeLook): name, idleMark and face are fixed tones
		-- (Classic's gold); success is the tone a finished target shows (Marble's accent).
		local tl = T and T.ChromeLook and T.ChromeLook("targetList") or {}
		local look = r.looks and r.applied and r.looks[r.applied]
		local tone = look and select(2, Buttons.TargetLook(look[1], r.applied, look[2], look[3])) or "accent"
		local rowTone = (tone == "success" and tl.success) or tone
		local idleMark = tl.idleMark or (tone == "success" and (tl.success or "textDim") or "accent")
		color(r.Name, tl.name or rowTone)
		color(r.Note, "textDim")
		color(r.Mark, (r.closeUnit or r.psNear) and "success" or idleMark)]=],
        why = "the target rows take the skin's targetList look (Classic: gold; Marble: success in its accent); other skins keep the target's tone",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[			color(r.Face, near and not grey and "success" or t2)]=],
        replace = [=[			local faceTone = (t2 == "success" and tl.success) or t2
			color(r.Face, near and not grey and "success" or (tl.face or faceTone))]=],
        why = "the target glyph takes the skin's targetList look (Classic: gold unless close; Marble: success in its accent)",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[		b.Icon:SetTexture(media("qol-target"))
		color(b.Icon, "danger")]=],
        replace = [=[		b.Icon:SetTexture(media("qol-target"))
		color(b.Icon, "accent")]=],
        why = "the target button's plain icon in the accent gold",
    },
    -- Only AzerothRoute's own design (the Battle.net look): Polestar's other looks are neither drawn nor offered.
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[	local id = "polestar"
	if SKINS[k] and not FAILED[k] and (Theme._testShowHidden or not HIDDEN_SKINS[k]) then id = k end]=],
        replace = [=[	-- AzerothRoute: its own designs only (its look and its own skins, Theme/SkinClassic.lua,
	-- SkinMarble.lua); another saved choice is kept, never drawn.
	local id = "polestar"
	local own = SKINS[k]
	if own and not own.builtin and own.addon == ADDON and not FAILED[k] then id = k end]=],
        why = "only AzerothRoute's designs are drawn",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[		if s and (Theme._testShowHidden or not HIDDEN_SKINS[id]) then
			if s.builtin then]=],
        replace = [=[		-- AzerothRoute: its own designs only (its look and its own skins).
		if s and (id == "polestar" or (not s.builtin and s.addon == ADDON)) and (Theme._testShowHidden or not HIDDEN_SKINS[id]) then
			if s.builtin then]=],
        why = "only AzerothRoute's designs are offered",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[function Theme.ScriptFont(text)
	if type(text) ~= "string" then return nil end]=],
        replace = [=[function Theme.ScriptFont(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end]=],
        why = "ignore secret strings when checking CJK script font",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[local function textAgain(fs)
	if fs.HasFocus and fs:HasFocus() then return end
	local text = fs.GetText and fs:GetText()
	if text and text ~= "" then]=],
        replace = [=[local function textAgain(fs)
	if fs.HasFocus and fs:HasFocus() then return end
	local text = fs.GetText and fs:GetText()
	if issecretvalue and issecretvalue(text) then return end
	if text and text ~= "" then]=],
        why = "skip font-refresh text re-application on secret strings",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[
local repaintAll
do
	local paintWhenShown
	local weak = { __mode = "k" }
	local stale = setmetatable({}, weak) -- hiding frame -> { [skinned frame] = true }
	local hooked = setmetatable({}, weak)
	local walked -- while a refresh runs: frame -> its hider (false: none)
]=],
        replace = [=[
local function safeVisible(o)
	if not (o and o.IsVisible) then return false end
	local v = o:IsVisible()
	if issecretvalue and issecretvalue(v) then return false end
	return v and true or false
end

local function safeShown(o)
	if not (o and o.IsShown) then return true end
	local v = o:IsShown()
	if issecretvalue and issecretvalue(v) then return true end
	return v and true or false
end

local repaintAll
do
	local paintWhenShown
	local weak = { __mode = "k" }
	local stale = setmetatable({}, weak) -- hiding frame -> { [skinned frame] = true }
	local hooked = setmetatable({}, weak)
	local walked -- while a refresh runs: frame -> its hider (false: none)

]=],
        why = "safeVisible/safeShown helpers, ahead of the deferred painter and the live repaint that use them",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[			local shown = p.IsShown
			if shown and not shown(p) then]=],
        replace = [=[			if p.IsShown and not safeShown(p) then]=],
        why = "guard secret IsShown booleans while walking parent visibility",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[			if not (h and not h:IsShown() and waitParent[frame] == frame:GetParent()) then paintWhenShown(frame, kind) end]=],
        replace = [=[			if not (h and not safeShown(h) and waitParent[frame] == frame:GetParent()) then paintWhenShown(frame, kind) end]=],
        why = "guard secret IsShown booleans on waitOn frames",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[local function repaintShown(changed)
	for sky in pairs(bands) do
		if sky:IsVisible() then paintBand(sky) end
	end
	for frame, kind in pairs(skinned) do
		if frame:IsVisible() then paint(frame, kind) end
	end
	if changed.shade then
		for fs in pairs(fonted) do
			if fs:IsVisible() then paintShadow(fs) end
		end
	end
end]=],
        replace = [=[local function repaintShown(changed)
	for sky in pairs(bands) do
		if safeVisible(sky) then paintBand(sky) end
	end
	for frame, kind in pairs(skinned) do
		if safeVisible(frame) then paint(frame, kind) end
	end
	if changed.shade then
		for fs in pairs(fonted) do
			if safeVisible(fs) then paintShadow(fs) end
		end
	end
end]=],
        why = "guard secret IsVisible booleans during live Theme repaints",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[function Theme.LiveHidden(frame) return liveChanged ~= nil and not frame:IsVisible() end]=],
        replace = [=[function Theme.LiveHidden(frame) return liveChanged ~= nil and not safeVisible(frame) end]=],
        why = "guard secret IsVisible booleans in Theme.LiveHidden",
    },
    {
        file = "AzerothRoute/Theme/Theme.lua",
        find = [=[local function within(region, frame)
	local p = region:GetParent()
	while p do
		if p == frame then return true end
		p = p:GetParent()
	end
	return false
end
function Theme.RetextLater(frame)
	if type(frame) ~= "table" or not (C_Timer and C_Timer.After) then return end
	if retextFrames[frame] then return end
	retextFrames[frame] = true
	ns.After(0, function()
		retextFrames[frame] = nil
		if not frame:IsVisible() then return end
		for fs in pairs(fonted) do
			-- Font strings only: an edit box's text set again would run its search.
			if fs:GetObjectType() == "FontString" and fs:IsVisible() and within(fs, frame) then textAgain(fs) end
		end]=],
        replace = [=[local function canRetext(object)
	if not object.IsForbidden then return true end
	local forbidden = object:IsForbidden()
	if issecretvalue and issecretvalue(forbidden) then return false end
	return not forbidden
end

local function isRetextFontString(object)
	return object:GetObjectType() == "FontString"
end

local function within(region, frame)
	local p = region:GetParent()
	while p do
		if not canRetext(p) then return false end
		if p == frame then return true end
		p = p:GetParent()
	end
	return false
end
function Theme.RetextLater(frame)
	if type(frame) ~= "table" or not (C_Timer and C_Timer.After) then return end
	if retextFrames[frame] then return end
	retextFrames[frame] = true
	ns.After(0, function()
		retextFrames[frame] = nil
		if not canRetext(frame) or not safeVisible(frame) then return end
		for fs in pairs(fonted) do
			-- A pooled region can reject the type query even after IsForbidden passes.
			-- Skip only that region; retexting edit boxes would run searches.
			if canRetext(fs) then
				local ok, fontString = pcall(isRetextFontString, fs)
				if ok and fontString and within(fs, frame) and safeVisible(fs) then textAgain(fs) end
			end
		end]=],
        why = "skip inaccessible regions and secret visibility values in Theme.RetextLater",
    },
    -- Gathering routes (Core/Routes.lua, UI/Routes.lua): every spot of a zone from the gather data.
    {
        file = "AzerothRoute/Core/Gather.lua",
        find = 'ns.RegisterEvent("MINIMAP_UPDATE_TRACKING", function() ns.Fire("GATHER_UP_CHANGED") end)\n',
        replace = [=[ns.RegisterEvent("MINIMAP_UPDATE_TRACKING", function() ns.Fire("GATHER_UP_CHANGED") end)

-- AzerothRoute: every spot of a zone, whatever the character gathers now (Core/Routes.lua):
-- { { k, x, y, f }... }, x and y in map percent, f "e" on an Era frame.
function Gather.Spots(map)
	local out = {}
	local text = data and data.maps and data.maps[map]
	if not text then return out end
	local frame = text:sub(1, 1) == "e" and "e" or nil
	for k, spots in text:gmatch(";(%d+):([^;]*)") do
		k = tonumber(k)
		for p = 1, #spots - 3, 4 do
			local x, y = percent(spots, p), percent(spots, p + 2)
			if k and x and y then out[#out + 1] = { k = k, x = x, y = y, f = frame } end
		end
	end
	return out
end

-- AzerothRoute: the zones the data has spots for (uiMapIDs, sorted).
function Gather.Maps()
	local out = {}
	for map in pairs(data and data.maps or {}) do out[#out + 1] = map end
	table.sort(out)
	return out
end
]=],
        why = "gathering routes read every spot of a zone",
    },
    {
        file = "AzerothRoute/Core/Core.xml",
        find = '\t<Script file="GatherData.lua"/>\n',
        replace = '\t<Script file="GatherData.lua"/>\n\t<Script file="Routes.lua"/>\n',
        why = "loads the gathering routes after the gather data",
    },
    {
        file = "AzerothRoute/Core/Routes.lua", create = true, replace = read("Core/Routes.lua"),
        why = "gathering routes: loops of node spawn spots for the character's skill",
    },
    {
        file = "AzerothRoute/UI/Routes.lua", create = true, replace = read("UI/Routes.lua"),
        why = "the Gathering routes section of the hub",
    },
    -- Self-found characters have no auction house: no buys on the card, the reminder or the list.
    {
        file = "AzerothRoute/Quests/AuctionBuys.lua",
        find = 'function AB.On() return ns.Get("qol.auctionBuys") and true or false end',
        replace = [=[function AB.On()
	-- AzerothRoute: never for a self-found character (C_PlayerInfo.IsSelfFoundActive), who has no auction house.
	local M = ns.Materials
	if M and M.SelfFound and M.SelfFound() then return false end
	return ns.Get("qol.auctionBuys") and true or false
end]=],
        why = "no auction house buys for self-found characters",
    },
    -- Deaths at each level in the XP tracker's splits (the milestone card, UI/Milestone.lua).
    {
        file = "AzerothRoute/QoL/XP.lua",
        find = "\ts.levelSeconds, s.levelXP, s.levelKills, s.levelQuests = 0, 0, 0, 0\n",
        replace = "\ts.levelSeconds, s.levelXP, s.levelKills, s.levelQuests = 0, 0, 0, 0\n\ts.levelDeaths = 0 -- AzerothRoute: deaths at this level\n",
        why = "a new level starts with no deaths",
    },
    {
        file = "AzerothRoute/QoL/XP.lua",
        find = "\t\tquests = s.levelQuests or 0,\n",
        replace = "\t\tquests = s.levelQuests or 0,\n\t\tdeaths = s.levelDeaths or 0, -- AzerothRoute\n",
        why = "each level's split keeps its deaths",
    },
    {
        file = "AzerothRoute/QoL/XP.lua",
        find = 'ns.RegisterEvent("PLAYER_LOGOUT", tick)\n',
        replace = [=[ns.RegisterEvent("PLAYER_LOGOUT", tick)
-- AzerothRoute: deaths at this level (PLAYER_DEAD), for the milestone card (UI/Milestone.lua).
ns.RegisterEvent("PLAYER_DEAD", function()
	if not enabled() then return end
	local s = levelState()
	s.levelDeaths = (s.levelDeaths or 0) + 1
end)
]=],
        why = "counts deaths at each level",
    },
    {
        file = "AzerothRoute/UI/Milestone.lua", create = true, replace = read("UI/Milestone.lua"),
        why = "the milestone card every 10 levels",
    },
    {
        file = "AzerothRoute_Options/QoL/Options.lua",
        find = [=[		help = L["XP per hour, time, kills and quests to level, and level splits (/ar xp)."], search = "experience, xp per hour, exp, leveling speed, time to level" },
]=],
        replace = [=[		help = L["XP per hour, time, kills and quests to level, and level splits (/ar xp)."], search = "experience, xp per hour, exp, leveling speed, time to level" },
	-- AzerothRoute: the milestone card (UI/Milestone.lua).
	{ kind = "toggle", key = "qol.milestoneCard", label = L["Milestone card every 10 levels"], child = true,
		disabled = function() return not ns.Get("qol.xpTracker") end,
		help = L["At levels 20, 30, 40, 50 and 60, a card with those ten levels' time, kills, quests and deaths, against your best other character."],
		search = "milestone, level 60, leveling time, deaths, speedrun" },
]=],
        why = "the milestone card's setting",
    },
    {
        file = "AzerothRoute/UI/Pace.lua", create = true, replace = read("UI/Pace.lua"),
        why = "the Leveling pace section: XP per hour, time to the next level and to the cap, level bars",
    },
    {
        file = "AzerothRoute/UI/UI.xml",
        find = '\t<Script file="WhatsNew.lua"/>\n',
        replace = '\t<Script file="WhatsNew.lua"/>\n\t<Script file="Pace.lua"/>\n\t<Script file="Cards.lua"/>\n\t<Script file="Milestone.lua"/>\n\t<Script file="Routes.lua"/>\n',
        why = "loads the Leveling pace section after the hub (Picker.lua), the top cards' column and the milestone card",
    },
    {
        file = "AzerothRoute/UI/Cards.lua", create = true, replace = read("UI/Cards.lua"),
        why = "the column the cards at the top of the screen stand in, so they never overlap",
    },
    {
        file = "AzerothRoute/Talents/Toast.lua", create = true, replace = read("Talents/Toast.lua"),
        why = "the talent point card: the plan's next talent with Apply and View plan after a level-up",
    },
    {
        file = "AzerothRoute/Talents/Talents.lua",
        find = [=[	ns.Print(format(L["Talent point: %s (%s plan)."], T.PickText(c.data, s.next, c.valid), c.build.specName))
end]=],
        replace = [=[	ns.Print(format(L["Talent point: %s (%s plan)."], T.PickText(c.data, s.next, c.valid), c.build.specName))
	-- AzerothRoute: and the talent point card, with Apply (Talents/Toast.lua).
	if T.Toast then T.Toast.Notify(c) end
end]=],
        why = "shows the talent point card after a level-up",
    },
    {
        file = "AzerothRoute_Options/Talents/Options.lua",
        find = [=[			help = L["A chat line naming the plan's next talent when a point is waiting."] },
]=],
        replace = [=[			help = L["A chat line naming the plan's next talent when a point is waiting."] },
		-- AzerothRoute: the talent point card (Talents/Toast.lua).
		{ kind = "toggle", key = "talents.toast", label = L["Show a card with Apply when a point is waiting"], disabled = function() return off() or not T.Get("reminder") end, child = true,
			search = "talents, talent points, card, toast, apply, level up",
			help = L["After a level-up, a card names the plan's next talent with Apply talents and View plan."] },
]=],
        why = "the talent point card's setting",
    },
    {
        file = "AzerothRoute/Talents/Sources.lua", create = true, replace = read("Talents/Sources.lua"),
        why = "T.UseSource: the talent plans from another source in place of the snapshot's",
    },
    {
        file = "AzerothRoute/Talents/GameTree.lua", create = true, replace = read("Talents/GameTree.lua"),
        why = "the class talent trees as the installed game has them (tools/gamedata), over the snapshot's",
    },
    {
        file = "AzerothRoute/Talents/Import.lua", create = true, replace = read("Talents/Import.lua"),
        why = "talent plans imported from an Icy Veins calculator link pasted in the game",
    },
    {
        -- AzerothRoute owns the Talents view: Polestar's, with the Apply button, icons and tooltips,
        -- the talent trees, the Icy Veins source line, tabs keyed by plan and the Import page.
        file = "AzerothRoute/Talents/View.lua", overwrite = true, replace = read("Talents/View.lua"),
        why = "AzerothRoute's Talents view",
    },
    -- Identity: "the route" (2026-11-21). WoW Forever's blue and gold: night blue #0A1A33 grounds,
    -- gold #F2C14E accent, Forever blue #4DB4FF for quests and the route, warm white #F5EFE0 text,
    -- jade for what is done; own art in tools/fork/assets.
    {
        file = "AzerothRoute/Theme/House.lua", find = "local DEFAULT_ACCENT = { 0.9, 0.73, 0.4 }",
        replace = "local DEFAULT_ACCENT = { 0.949, 0.757, 0.306 } -- AzerothRoute: Forever gold #F2C14E",
        why = "AzerothRoute's accent",
    },
    {
        file = "AzerothRoute/Theme/House.lua", find = "\tsuccess = { 0.42, 0.85, 0.6, 1 },",
        replace = "\tsuccess = { 0.361, 0.769, 0.604, 1 }, -- AzerothRoute: jade",
        why = "AzerothRoute's done colour",
    },
    {
        file = "AzerothRoute/Theme/House.lua", find = "\tquest = { 1, 0.84, 0.45, 1 },",
        replace = "\tquest = { 0.302, 0.706, 1, 1 }, -- AzerothRoute: Forever blue #4DB4FF",
        why = "AzerothRoute's Forever blue for quests and the route",
    },
    {
        file = "AzerothRoute/Theme/House.lua",
        find = [[	dusk = {
		bg = { 0.095, 0.115, 0.178, 0.97 },
		panel = { 0.11, 0.133, 0.203, 0.98 },
		panelAlt = { 0.139, 0.166, 0.249, 1 },
		sidebar = { 0.072, 0.088, 0.14, 1 },
		footer = { 0.08, 0.097, 0.151, 1 },
		sky = { 0.156, 0.196, 0.329, 1 },
		text = { 0.967, 0.974, 0.991, 1 },
		textDim = { 0.765, 0.793, 0.868, 1 },
		textMuted = { 0.606, 0.637, 0.726, 1 },
		ink = { 1, 1, 1, 1 },
		star = { 1, 1, 1, 1 },
		shade = { 0, 0, 0.02, 1 },
		scrim = { 0.02, 0.03, 0.06, 1 },
		onAccent = { 0.04, 0.05, 0.08, 1 },
		shadow = { 0, 0, 0.02, 0.6 },
	},]],
        replace = [[	-- AzerothRoute: the default scheme, "Azeroth": WoW Forever's night blue #0A1A33 grounds, warm white #F5EFE0 text.
	dusk = {
		bg = { 0.039, 0.102, 0.2, 0.97 },
		panel = { 0.059, 0.141, 0.278, 0.98 },
		panelAlt = { 0.086, 0.2, 0.384, 1 },
		sidebar = { 0.031, 0.078, 0.165, 1 },
		footer = { 0.035, 0.09, 0.188, 1 },
		sky = { 0.102, 0.231, 0.439, 1 },
		text = { 0.961, 0.937, 0.878, 1 },
		textDim = { 0.824, 0.784, 0.69, 1 },
		textMuted = { 0.561, 0.651, 0.776, 1 },
		ink = { 0.961, 0.937, 0.878, 1 },
		star = { 0.949, 0.757, 0.306, 1 },
		shade = { 0, 0.01, 0.03, 1 },
		scrim = { 0.01, 0.04, 0.09, 1 },
		onAccent = { 0.039, 0.102, 0.2, 1 },
		shadow = { 0, 0.01, 0.03, 0.6 },
	},]],
        why = "AzerothRoute's default colour scheme",
    },
    {
        file = "AzerothRoute/Theme/SkinApi.lua", find = [[dusk = function() return ns.L["Dusk"] end,]],
        replace = [[dusk = function() return ns.L["Azeroth"] end,]],
        why = "names the default scheme Azeroth",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua", find = [[f.Tagline:SetText(opts.tagline or L["A community project"])]],
        replace = [[f.Tagline:SetText(opts.tagline or L["Your route through Azeroth"])]],
        why = "AzerothRoute's tagline in the Guide Center",
    },
    {
        file = "AzerothRoute/UI/OptionsLoader.lua", find = [[	tag:SetText(L["A community project"])]],
        replace = [[	tag:SetText(L["Your route through Azeroth"])]],
        why = "AzerothRoute's tagline in the game's AddOns options",
    },
    -- The colour emblem (Media/UI/emblem-color.tga, the painted compass "A", untinted) wherever the
    -- brand stands: the hub and options lockup (and the Battle.net look's bar, which reuses it), the
    -- setup pages and What's new, the Options About hero, the game's AddOns options, the guide end, the
    -- route choice, the thanks podium and the empty guide window. Its ink fills the box as the tinted
    -- emblem's does (0.72), so sizes and places stay. The bright pin core (emblem-hot) is the old
    -- mark's and is not laid over it. The tinted emblem stays for one-colour icons and menus.
    { file = "AzerothRoute/UI/Welcome.lua", find = [[	local e = W.Tex(parent, "ARTWORK", "emblem", "accent")]],
        replace = [[	local e = W.Tex(parent, "ARTWORK", "emblem-color")]], why = "setup and What's new: the colour emblem" },
    { file = "AzerothRoute_Options/UI/Options.lua", find = [[	local emblem = W.Tex(hero, "ARTWORK", "emblem", "accent")]],
        replace = [[	local emblem = W.Tex(hero, "ARTWORK", "emblem-color")]], why = "Options About: the colour emblem" },
    { file = "AzerothRoute/UI/OptionsLoader.lua", find = [[	local emblem = W.Tex(canvas, "ARTWORK", "emblem", "accent")]],
        replace = [[	local emblem = W.Tex(canvas, "ARTWORK", "emblem-color")]], why = "the game's AddOns options: the colour emblem" },
    { file = "AzerothRoute/Theme/Widgets.lua", find = [[	f.Emblem = W.Tex(railFrame or side, "ARTWORK", "emblem", "accent")]],
        replace = [[	f.Emblem = W.Tex(railFrame or side, "ARTWORK", "emblem-color")]], why = "hub and options lockup: the colour emblem" },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [[	-- As on the website and the app icon: the gold star's bright centre over
	-- it (emblem-hot.tga, the same box) and a soft accent glow behind it.
	local emblemParent = railFrame or side
	f.Emblem.Hot = W.Tex(emblemParent, "OVERLAY", "emblem-hot")
	f.Emblem.Hot:SetAllPoints(f.Emblem)
	f.Emblem.Hot:SetVertexColor(1, 0.93, 0.76)
]],
        replace = [[	-- A soft accent glow behind the colour emblem.
	local emblemParent = railFrame or side
]],
        why = "hub and options lockup: no old pin core over the colour emblem",
    },
    { file = "AzerothRoute/UI/GuideEnd.lua", find = [[	F.Emblem = W.Tex(head, "ARTWORK", "emblem", "accent")]],
        replace = [[	F.Emblem = W.Tex(head, "ARTWORK", "emblem-color")]], why = "guide end: the colour emblem" },
    {
        file = "AzerothRoute/UI/GuideEnd.lua",
        find = [[	F.Hot = W.Tex(head, "OVERLAY", "emblem-hot")
	F.Hot:SetAllPoints(F.Emblem)
	F.Hot:SetVertexColor(1, 0.93, 0.76)
]],
        replace = "",
        why = "guide end: no old pin core over the colour emblem",
    },
    { file = "AzerothRoute/UI/RouteChoice.lua", find = [[	F.Emblem = W.Tex(head, "ARTWORK", "emblem", "accent")]],
        replace = [[	F.Emblem = W.Tex(head, "ARTWORK", "emblem-color")]], why = "route choice: the colour emblem" },
    { file = "AzerothRoute/UI/Thanks.lua", find = [[	p.Emblem = W.Tex(p, "ARTWORK", "emblem", "accent")]],
        replace = [[	p.Emblem = W.Tex(p, "ARTWORK", "emblem-color")]], why = "thanks podium: the colour emblem" },
    {
        file = "AzerothRoute/UI/GuideFrame.lua",
        find = [[		empty.Glyph:SetTexture(Theme.Media(glyph))
		W.Color(empty.Glyph, color)
]],
        replace = [[		if glyph == "emblem" then
			-- AzerothRoute: the brand in colour, untinted.
			empty.Glyph:SetTexture(Theme.Media("emblem-color"))
			W.Uncolor(empty.Glyph)
			empty.Glyph:SetVertexColor(1, 1, 1, 1)
		else
			empty.Glyph:SetTexture(Theme.Media(glyph))
			W.Color(empty.Glyph, color)
		end
]],
        why = "empty guide window: the colour emblem",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [[L["AzerothRoute guides you step by step: who to talk to, what to kill or collect, and where to go."]],
        replace = [[L["AzerothRoute plans your route step by step: who to talk to, what to kill or collect, and where to go next."]],
        why = "the setup's welcome line in AzerothRoute's voice",
    },
    {
        file = "AzerothRoute/Core/Identity.lua", create = true, replace = read("Core/Identity.lua"),
        why = "AzerothRoute's identity words in Spanish",
    },
    {
        file = "AzerothRoute/Core/Core.xml",
        find = '\t<Script file="MigrateV1.lua"/>\n',
        replace = '\t<Script file="MigrateV1.lua"/>\n\t<Script file="Identity.lua"/>\n',
        why = "loads Identity.lua",
    },
    -- No trace of Polestar's channels (2026-11-20, user: "elimina todo rastro de polestar").
    {
        file = "AzerothRoute/Core/Commands.lua",
        find = [=[ns.RegisterCommand("discord", function() ns.Fire("SHOW_DISCORD") end, L["The invite to the AzerothRoute Discord"])
]=],
        replace = [=[]=],
        why = "no /ar discord: Polestar's community channel",
    },
    {
        file = "AzerothRoute/UI/Report.lua",
        find = [=[	F.DiscordTitle:SetText(L["Report it on Discord"])]=],
        replace = [=[	F.DiscordTitle:SetText(L["Send it to the developer"])]=],
        why = "report window: no Discord",
    },
    {
        file = "AzerothRoute/UI/Report.lua",
        find = [=[	F.DiscordNote:SetText(L["1. Press Copy report, then Ctrl+C (Cmd+C on a Mac).\n2. In the AzerothRoute Discord, open #bugs and press New Post. Not in it yet? Get the invite.\n3. Paste the report, give it a short title and post it. A bot files it for the developers and tells you in your thread when it's fixed."])]=],
        replace = [=[	F.DiscordNote:SetText(L["1. Press Copy report, then Ctrl+C (Cmd+C on a Mac).\n2. Paste it where you talk with the AzerothRoute developer, with a short line about what went wrong."])]=],
        why = "report window: no Discord",
    },
    {
        file = "AzerothRoute/UI/Report.lua",
        find = [=[	F.Invite = W.Button(F, L["Get the invite"], function() UI.ShowDiscord() end)]=],
        replace = [=[	F.Invite = W.Button(F, L["Get the invite"], function() UI.ShowDiscord() end)
	for _, w in ipairs({ F.Invite, F.Logo }) do w:Hide() w.Show = w.Hide w.SetShown = w.Hide end -- AzerothRoute: no Polestar channel]=],
        why = "report window: no Discord invite",
    },
    {
        file = "AzerothRoute/UI/Report.lua",
        find = [=[	F.GitHub = W.Button(F, L["Open on GitHub"], openGitHub)]=],
        replace = [=[	F.GitHub = W.Button(F, L["Open on GitHub"], openGitHub)
	for _, w in ipairs({ F.GitHub, F.GitHubNote, F.GitHubRule }) do w:Hide() w.Show = w.Hide w.SetShown = w.Hide end -- AzerothRoute: no Polestar channel]=],
        why = "report window: no Polestar GitHub issues",
    },
    {
        file = "AzerothRoute/UI/Report.lua",
        find = [=[function UI.ShowDiscord()]=],
        replace = [=[function UI.ShowDiscord()
	do return end -- AzerothRoute: no Polestar Discord]=],
        why = "no Discord invite window",
    },
    {
        file = "AzerothRoute/UI/Report.lua",
        find = [=[	if rawget(f, "Discord") or not rawget(f, "Sidebar") then return end]=],
        replace = [=[	do return end -- AzerothRoute: no Discord mark in the sidebar
	if rawget(f, "Discord") or not rawget(f, "Sidebar") then return end]=],
        why = "no Discord mark in the hub and options sidebar",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[		p.Beta.Text:SetText((L["Played to the end in tests, but not yet by players. If a step is wrong, press %s in the guide window and tell us on Discord."]):format(cmd(L["Skip"])))]=],
        replace = [=[		p.Beta.Text:SetText((L["Played to the end in tests, but not yet by players. If a step is wrong, press %s in the guide window and send a report with /ar report."]):format(cmd(L["Skip"])))]=],
        why = "setup: no Discord",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[		y = layNote(p, p.Recorder, y, true)]=],
        replace = [=[		y = layNote(p, p.Recorder, y, false) -- AzerothRoute: no Polestar Recorder]=],
        why = "setup: no Polestar Recorder row",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[		y = layNote(p, p.Discord, y, true)]=],
        replace = [=[		y = layNote(p, p.Discord, y, false) -- AzerothRoute: no Discord]=],
        why = "setup: no Discord row",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[		F.AutoGuide = toggleRow(p, L["Load a guide for me when I log in"], "behavior.autoSelectGuide",
			L["Opens the suggested guide when no tab is open."])
		F.Gear = optionGroup(p, { title = L["Stat weights"],
			note = L["Gear advice scores quest rewards with them: it names the one to take and marks upgrades. Automatic follows your talents."],
			get = function()
				local class = gearClass()
				return class and ns.Get("gear.spec." .. class)
			end,
			set = function(v)
				local class = gearClass()
				if class then ns.Set("gear.spec." .. class, v) end
			end,
			choices = gearChoices })
		p.Keep = keepLine(p)
	end,
	layout = function(P)
		local heroH = layoutCompactHero(P.Hero)
		local p = P.Body
		local y = layRows({ F.AutoQuest, F.SkipGrey, F.AutoGuide }, 0, function() return full end)]=],
        replace = [=[		F.AutoGuide = toggleRow(p, L["Load a guide for me when I log in"], "behavior.autoSelectGuide",
			L["Opens the suggested guide when no tab is open."])
		F.ObjectGlow = toggleRow(p, L["Make world objects glow"], "qol.objectGlow",
			L["Highlights nearby quest objects, herbs and ore veins when you face them."])
		F.LootSparkles = toggleRow(p, L["Quest item loot sparkles"], "qol.lootSparkles",
			L["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."])
		F.Gear = optionGroup(p, { title = L["Stat weights"],
			note = L["Gear advice scores quest rewards with them: it names the one to take and marks upgrades. Automatic follows your talents."],
			get = function()
				local class = gearClass()
				return class and ns.Get("gear.spec." .. class)
			end,
			set = function(v)
				local class = gearClass()
				if class then ns.Set("gear.spec." .. class, v) end
			end,
			choices = gearChoices })
		p.Keep = keepLine(p)
	end,
	layout = function(P)
		local heroH = layoutCompactHero(P.Hero)
		local p = P.Body
		local y = layRows({ F.AutoQuest, F.SkipGrey, F.AutoGuide, F.ObjectGlow, F.LootSparkles }, 0, function(row)
			if not full then return false end
			if row == F.ObjectGlow then return ns.GetDefault("qol.objectGlow") ~= nil end
			if row == F.LootSparkles then return ns.GetDefault("qol.lootSparkles") ~= nil end
			return true
		end)]=],
        why = "setup questing: add world object glow and loot sparkles toggles",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[		-- The route line's look, with the route lines (Maps/RouteLines.lua).
		buildLines(p)
		p.Keep = keepLine(p)
	end,
	layout = function(P)
		local heroH = layoutCompactHero(P.Hero)
		local p = P.Body
		place(p.Map, 0, 0)
		paintMap(p.Map)
		local y = MAP_H + 10
		for _, c in ipairs(F.Styles) do
			place(c, 0, y)
			y = y + layoutStyleRow(c) + 6
		end
		y = y - 6 + 8
		place(p.Foot, 0, y)
		y = y + p.Foot:GetStringHeight() + 16
		y = layLines(p, y) + 14
		place(p.Keep, 0, y)]=],
        replace = [=[		-- The route line's look, with the route lines (Maps/RouteLines.lua).
		buildLines(p)
		F.FlightArcade = toggleRow(p, L["Offer a game on long flights"], "maps.flightArcade",
			L["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."])
		p.Keep = keepLine(p)
	end,
	layout = function(P)
		local heroH = layoutCompactHero(P.Hero)
		local p = P.Body
		place(p.Map, 0, 0)
		paintMap(p.Map)
		local y = MAP_H + 10
		for _, c in ipairs(F.Styles) do
			place(c, 0, y)
			y = y + layoutStyleRow(c) + 6
		end
		y = y - 6 + 8
		place(p.Foot, 0, y)
		y = y + p.Foot:GetStringHeight() + 16
		y = layLines(p, y) + 8
		y = layRows({ F.FlightArcade }, y, function() return ns.GetDefault("maps.flightArcade") ~= nil end) + 14
		place(p.Keep, 0, y)]=],
        why = "setup route: add flight games toggle",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[	local LOOK_COLS, LOOK_GAP, LOOK_THUMB_H, LOOK_NAME_H, LOOK_RESERVE = 6, 8, 40, 20, 3]=],
        replace = [=[	local LOOK_COLS, LOOK_GAP, LOOK_THUMB_H, LOOK_NAME_H, LOOK_RESERVE = 6, 8, 40, 20, 1]=],
        why = "setup look: compact grid reserve height for built-in skins",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[			p.AddonTitle:SetText(L["Concept looks"])]=],
        replace = [=[			p.AddonTitle:SetText(L["More looks"])]=],
        why = "setup look: rename external skin group heading",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[			for _, ch in ipairs(choices) do table.insert(groups[ch.addon and 2 or 1], ch) end]=],
        replace = [=[			for _, ch in ipairs(choices) do table.insert(groups[(ch.addon and ch.addon ~= ADDON) and 2 or 1], ch) end]=],
        why = "setup look: group AzerothRoute skins under Built in",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[			y = max(y, top + LOOK_RESERVE * (LOOK_H + LOOK_GAP) + 2 * 18 + 12)]=],
        replace = [=[			y = max(y, top + LOOK_RESERVE * (LOOK_H + LOOK_GAP) + 18 + 12)]=],
        why = "setup look: reserve height for one built-in heading",
    },
    {
        file = "AzerothRoute/UI/Welcome.lua",
        find = [=[		title = function(P) return P.Hero.Title:GetText() end,
	}
end

-- 7. Finish ----------------------------------------------------------------------]=],
        replace = [=[		title = function(P) return P.Hero.Title:GetText() end,
	}
end

-- 7. Interface -------------------------------------------------------------------

local function interfaceShown()
	return ns.GetDefault("unitFrames.mainEnabled") ~= nil
		or ns.GetDefault("unitFrames.partyEnabled") ~= nil
		or ns.GetDefault("unitFrames.raidEnabled") ~= nil
		or ns.GetDefault("unitFrames.castBarEnabled") ~= nil
		or ns.GetDefault("auraStudio.enabled") ~= nil
		or ns.GetDefault("combat.resourcesEnabled") ~= nil
		or ns.GetDefault("chat.enabled") ~= nil
		or ns.GetDefault("meters.enabled") ~= nil
end

PAGES[#PAGES + 1] = {
	key = "interface",
	shown = function() return full and interfaceShown() end,
	build = function(P)
		compactHero(P.Hero, L["Interface"], L["Optional AzerothRoute frames and skins for your game interface."], true)
		local p = P.Body
		F.UnitFramesMain = toggleRow(p, L["Main frames"], "unitFrames.mainEnabled",
			L["Your player, target, pet, target of target and focus frames."])
		F.UnitFramesParty = toggleRow(p, L["Party frames"], "unitFrames.partyEnabled",
			L["Custom frames for your party members."])
		F.UnitFramesRaid = toggleRow(p, L["Raid frames"], "unitFrames.raidEnabled",
			L["Custom frames for raid groups."])
		F.UnitFramesCastBar = toggleRow(p, L["Player cast bar"], "unitFrames.castBarEnabled",
			L["Replaces the default player spell cast and channel bar."])
		F.UnitFrameStyle = optionGroup(p, {
			title = L["Frame style"],
			get = function() return oneOf("unitFrames.style", { "forever", "flare", "addon" }, "forever") end,
			set = function(v) ns.Set("unitFrames.style", v) end,
			choices = function()
				return {
					{ value = "forever", name = L["Forever"],
						desc = L["Clean circular portrait with level badge, dark nameplate and satin health bar."] },
					{ value = "flare", name = L["Modern"],
						desc = L["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] },
					{ value = "addon", name = L["Addon"],
						desc = L["Compact flat bars without a portrait for maximum clarity."] },
				}
			end,
		})
		F.AuraStudio = toggleRow(p, L["Aura Studio"], "auraStudio.enabled",
			L["Custom multi-rank buffs, debuffs, missing buffs, cooldowns and procs with icons and progress bars."])
		F.ClassResources = toggleRow(p, L["Class resources"], "combat.resourcesEnabled",
			L["Show segmented Combo Points, Druid shapeshift mana, spell cost preview and the Five-Second Rule bar."])
		F.ChatStyle = toggleRow(p, L["Style chat window"], "chat.enabled",
			L["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."])
		F.MetersStyle = toggleRow(p, L["Style Blizzard damage meter"], "meters.enabled",
			L["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."])
		p.Keep = keepLine(p)
	end,
	layout = function(P)
		local heroH = layoutCompactHero(P.Hero)
		local p = P.Body
		local y = layRows({ F.UnitFramesMain, F.UnitFramesParty, F.UnitFramesRaid, F.UnitFramesCastBar }, 0, function(row)
			if row == F.UnitFramesMain then return ns.GetDefault("unitFrames.mainEnabled") ~= nil end
			if row == F.UnitFramesParty then return ns.GetDefault("unitFrames.partyEnabled") ~= nil end
			if row == F.UnitFramesRaid then return ns.GetDefault("unitFrames.raidEnabled") ~= nil end
			if row == F.UnitFramesCastBar then return ns.GetDefault("unitFrames.castBarEnabled") ~= nil end
			return false
		end)
		local hasStyle = ns.GetDefault("unitFrames.style") ~= nil
		y = layGroup(F.UnitFrameStyle, (hasStyle and y > 0) and y + 12 or y, hasStyle)
		if hasStyle then y = y + 10 end
		y = layRows({ F.AuraStudio, F.ClassResources, F.ChatStyle, F.MetersStyle }, y, function(row)
			if row == F.AuraStudio then return ns.GetDefault("auraStudio.enabled") ~= nil end
			if row == F.ClassResources then return ns.GetDefault("combat.resourcesEnabled") ~= nil end
			if row == F.ChatStyle then return ns.GetDefault("chat.enabled") ~= nil end
			if row == F.MetersStyle then return ns.GetDefault("meters.enabled") ~= nil end
			return false
		end) + 14
		place(p.Keep, 0, y)
		return heroH, y + p.Keep:GetStringHeight()
	end,
	title = function(P) return P.Hero.Title:GetText() end,
}

-- 8. Finish ----------------------------------------------------------------------]=],
        why = "setup: add Interface page for unit frames, cleaner chat and damage meter skin",
    },
    {
        file = "AzerothRoute/UI/GuideFrame.lua",
        find = [=[		nav.Report.psTipLines = { L["Write what went wrong, copy the report and paste it on the AzerothRoute Discord."] }]=],
        replace = [=[		nav.Report.psTipLines = { L["Write what went wrong and copy the report for the AzerothRoute developer."] }]=],
        why = "guide window: no Discord",
    },
    {
        file = "AzerothRoute/Rares/Rares.lua",
        find = [=[	founder = true, -- say when the founder is nearby (Rares.FOUNDER)]=],
        replace = [=[	founder = false, -- AzerothRoute: no founder alert (Polestar's founder)]=],
        why = "no Polestar founder alert",
    },
    {
        file = "AzerothRoute_Options/Rares/Options.lua",
        find = [=[		{ kind = "toggle", key = "rares.founder", label = L["Say when AzerothRoute's founder is nearby"], disabled = off,
			search = "founder, fitz, wave, hello, say hi",
			help = string.format(L["When %s comes into sight, a card says so and the rare button targets him and waves. At most once a day, never in combat or instances."], Rares.FOUNDER) },
]=],
        replace = [=[]=],
        why = "no founder alert setting",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[	aiNote:SetText(L["This translation was made with AI. Help improve it on Discord."])]=],
        replace = [=[	aiNote:SetText(L["This translation was made with AI."])]=],
        why = "options: no Discord",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[	local aiLink = W.Link(view, (ns.DiscordURL:gsub("^%a+://", "")), function() UI.ShowDiscord() end)]=],
        replace = [=[	local aiLink = W.Link(view, (ns.DiscordURL:gsub("^%a+://", "")), function() UI.ShowDiscord() end)
	for _, w in ipairs({ aiLink }) do w:Hide() w.Show = w.Hide w.SetShown = w.Hide end -- AzerothRoute: no Polestar channel]=],
        why = "options: no Discord link",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[		.. hex .. "/ar report|r   " .. L["report a problem with a step on the AzerothRoute Discord"] .. "\n"]=],
        replace = [=[		.. hex .. "/ar report|r   " .. L["report a problem with a step"] .. "\n"]=],
        why = "options: no Discord",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[		.. hex .. "/ar arcade|r   " .. L["play Freedoom Arcade by petllama"] .. "\n"
]=],
        replace = [=[]=],
        why = "options: no arcade command (Arcade not shipped)",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[		.. L["Freedoom Arcade by petllama (GPL-2.0 or later) plays three levels of Freedoom by the Freedoom project (BSD License), from the AzerothRoute_Arcade folder."] .. "\n"
		.. L["Discord and its logo are trademarks of Discord Inc.; the logo marks the link to the AzerothRoute Discord."] .. "\n"]=],
        replace = [=[		.. L["Based on Polestar by The Polestar authors"] .. " (GPL-3.0-only)." .. "\n"]=],
        why = "options credits: the legal notice in place of the arcade and Discord lines",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[add({ page = REC, key = "recorder", icon = "record", order = 90, subtitle = L["The data recorder for guide authors."], custom = buildRecorder }, true)
]=],
        replace = [=[]=],
        why = "options: no Polestar Recorder page",
    },
    -- No Polestar history, thanks or community wording (2026-11-20, user: "cualquier rastro de polestar debe desaparecer").
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[add({ page = L["Guiding Stars"], key = "thanks", icon = "star", order = 80, subtitle = L["Celebrating the supporters, contributors and bug reporters behind AzerothRoute."],
	custom = UI.Thanks.Build }, true)
]=],
        replace = [=[]=],
        why = "no thanks page (Polestar's supporters and contributors)",
    },
    {
        -- With the special-thanks line off (Thanks.HeaderLink returns early) PlaceThanks is never
        -- set; Polestar's resize handler called it bare (0.5.1: an error on resizing Options).
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[		if rawget(win, "psHeadTools") then placeInstall() end
		win.PlaceThanks()
	end)]=],
        replace = [=[		if rawget(win, "psHeadTools") then placeInstall() end
		if rawget(win, "PlaceThanks") then win.PlaceThanks() end
	end)]=],
        why = "resizing Options no longer calls the missing special-thanks placer",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[		.. L["Wordmark set in Cinzel by The Cinzel Project Authors, SIL Open Font License 1.1."] .. "\n"
]=],
        replace = [=[]=],
        why = "no Cinzel credit: the wordmark is AzerothRoute's own drawing",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[	-- Why Polestar: the manifesto, right under the hero. Body type so it reads
	-- as the page's lead; what Polestar does not claim stands out in text
	-- colour; the closing line apart in Title and text. The beta paragraph
	-- goes with the release stage.
	local whyH = W.SectionHeader(view)
	W.SetSection(whyH, L["Why AzerothRoute"])
	local paras = {
		L["Leveling guides have become a business: the best routes sit behind subscriptions and paywalls. AzerothRoute goes the other way. It is free, open source under the GPL-3.0, and built by the community that plays it."],
		hex .. L["AzerothRoute doesn't claim to be the fastest guide, or the smoothest. It is a free alternative, and it gets better with time."] .. "|r",
		L["Anyone can read the code, fix a step, sharpen a route or write a new guide, and contributions are welcome. The GPL keeps it that way: every copy and every fork stays open."],]=],
        replace = [=[	-- AzerothRoute: why it exists, in its own words.
	local whyH = W.SectionHeader(view)
	W.SetSection(whyH, L["Why AzerothRoute"])
	local paras = {
		L["AzerothRoute plans your road through Azeroth: every quest, every flight and every step, in order, so you play instead of planning."],
		hex .. L["It is free and open source under the GPL-3.0."] .. "|r",
	}
	if ns.stage then
		paras[#paras + 1] = L["It is young, so expect the odd wrong step or waypoint. Send a report with /ar report and it gets fixed."]
	end]=],
        why = "the About page's Why in AzerothRoute's words",
    },
    {
        file = "AzerothRoute/UI/Report.lua",
        find = [=[L["(trimmed to fit Discord)"]]=],
        replace = [=[L["(trimmed)"]]=],
        why = "report: no Discord",
    },
    {
        file = "AzerothRoute/Core/Init.lua",
        find = [=[ns.DiscordURL = "https://discord.gg/polestar"]=],
        replace = [=[ns.DiscordURL = "" -- AzerothRoute: no Polestar Discord]=],
        why = "no Polestar Discord invite URL",
    },
    {
        file = "AzerothRoute/UI/WhatsNew.lua",
        find = [=[local SITE = "polestar.guide"]=],
        replace = [=[local SITE = nil -- AzerothRoute: no Polestar website]=],
        why = "What's new: no polestar.guide footer URL",
    },
    {
        file = "AzerothRoute/UI/WhatsNew.lua",
        find = [=[	F.Site:SetText(L["Full notes: %s"]:format(SITE))]=],
        replace = [=[	if SITE and SITE ~= "" then
		F.Site:SetText(L["Full notes: %s"]:format(SITE))
		F.Site:Show()
	else
		F.Site:SetText("")
		F.Site:Hide()
	end]=],
        why = "What's new: hide site footer when SITE is nil",
    },
    {
        file = "AzerothRoute/UI/WhatsNew.lua",
        find = [=[local NOTES = {
	{
		version = "0.4.0",
		notes = {
			{ glyph = "icon-forever", color = "accent", head = L["Two new zones in your route"], text = function()
				return L["%s and %s are now part of the 1 to 60 route, for both factions."]:format(zone(2548, "Riverglades"), zone(2652, "Shen'dralas"))
			end },
			{ glyph = "guides", color = "accent", head = L["Safer, smoother routes"], text = function()
				return L["Every zone reviewed: less walking back, less grinding, fewer mobs well above your level."]
			end },
			{ glyph = "icon-dungeon", color = "accent", head = L["A dungeon instead of a grind"], text = function()
				return L["Grind steps suggest a dungeon that fits you now, with the game's own level ranges."]
			end },
			{ glyph = "icon-turnin", color = "accent", head = L["Finished quests stay found"], text = function()
				return L["Handed in where the route passes their NPC; when a guide ends, it says what carries on."]
			end },
			{ glyph = "sliders", color = "accent", head = L["A new settings window"], text = function()
				return L["Live previews, search that answers questions, Undo, and a short %s for new characters."]:format(L["Install"])
			end },
			{ glyph = "palette", color = "accent", head = L["New and rebuilt skins"], setting = "ui.skin", text = function()
				return L["Nine new skins; %s, %s, %s and %s rebuilt, arrow and all."]:format(L["WoW Forever"], L["Blizzard"], L["Classic"], L["Hearth"])
			end },
			{ glyph = "qol-target", color = "accent", head = L["A target list"], setting = "qol.targetRows", text = function()
				return L["The target button lists the step's mobs and what they drop; click one to target it."]
			end },
			{ glyph = "icon-repair", color = "accent", head = L["Small helpers"], setting = "behavior.whileHereVendors", text = function()
				return L["Sell and repair reminders before you leave town; compact mode now has tabs."]
			end },
			{ glyph = "icon-talk", color = "accent", head = L["Fully translated"], text = function()
				return L["In 9 languages, now with German and Latin American Spanish guides. Thanks, translators!"]
			end },
			{ glyph = "check", color = "success", head = L["Fixes from your reports"], text = function()
				return L["Caves, cities, flights and more. Found something off? Type %s."]:format(cmd("/ar report"))
			end },
		},
	},
	{
		version = "0.3.7",
		notes = {
			{ glyph = "dart", color = "accent", head = L["A steadier arrow"], text = function()
				return L["Keeps up on slopes and ledges, takes the faster flight, and no turning back after you land."]
			end },
			{ glyph = "bolt", color = "accent", head = L["Smoother indoors"], text = function()
				return L["No more stutter in the Undercity, buildings and caves; less work in the background."]
			end },
			{ glyph = "reload", color = "accent", head = L["Update notice"], setting = "update.card", text = function()
				return L["At login, a card says when a newer AzerothRoute is out and how to update."]
			end },
			{ glyph = "icon-train", color = "accent", head = L["New spells"], setting = "qol.levelUpSpells", text = function()
				return L["A level-up card lists what to train; %s updates your bars."]:format(cmd(L["Upgrade"]))
			end },
			{ glyph = "icon-accept", color = "accent", head = L["Quest helpers"], setting = "qol.questLoot", text = function()
				return L["Loot that starts a quest glows on the quest item button; timed quests count down."]
			end },
			{ glyph = "emblem", color = "accent", head = L["Hide it all"], setting = "maps.minimapButton", text = function()
				return L["A click on the minimap button hides all of AzerothRoute; another brings it back."]
			end },
			{ glyph = "menu", color = "accent", head = L["Browse all steps"], text = function()
				return L["Click the step number to see every step of the guide (thanks TTik3r and aalejandrofer)."]
			end },
			{ glyph = "icon-craft", color = "accent", head = L["Profession guides"], text = function()
				return L["Rebuilt on Forever's trainers, and they start where your skill is."]
			end },
			{ glyph = "icon-talk", color = "accent", head = L["Fully translated"], text = function()
				return L["All of 0.3.7 in 9 languages, with thanks to our translators."]
			end },
			{ glyph = "check", color = "success", head = L["Fixes from your reports"], text = function()
				return L["Routes, trainers, dungeons and more. Found something off? Type %s."]:format(cmd("/ar report"))
			end },
		},
	},
	{
		version = "0.3.6",
		notes = {
			{ glyph = "guides", color = "accent", head = L["Every route reviewed"], text = function()
				return L["More quests and shorter grinds at 40-60, fewer walk-backs, no pointless travel steps."]
			end },
			{ glyph = "icon-turnin", color = "accent", head = L["Dynamic Questing saves trips"], text = function()
				return L["Hand in and pick up at NPCs on your way; auto-accept takes the next steps' quests."]
			end },
			{ glyph = "qol-target", color = "accent", head = L["The arrow finds your targets"], text = function()
				return L["Grinds go to the nearest spawns, past emptied camps; Target shows who, pings, marks."]
			end },
			{ glyph = "dart", color = "accent", head = L["Route lines your way"], text = function()
				return L["%s, %s or %s on map and minimap: set in Install or in Settings."]:format(L["Line"], L["Dots"], L["Sparkles"])
			end },
			{ glyph = "icon-forever", color = "accent", head = L["New in Forever"], text = function()
				return L["Quests only Forever has carry a small ∞ mark."]
			end },
			{ glyph = "window", color = "accent", head = L["Tabs and windows"], text = function()
				return L["Closed tabs reopen where you were; %s backing; floating button; Esc menu."]:format(L["Transparent"])
			end },
			{ glyph = "icon-dungeon", color = "accent", head = L["Groups and dungeons"], text = function()
				return L["%s in a party; Dungeons shows what fits your level, when more unlock."]:format(cmd(L["Sync to my guide"]))
			end },
			{ glyph = "icon-elite", color = "accent", head = L["Rares"], text = function()
				return L["Target and ping a rare right from its card."]
			end },
			{ glyph = "icon-talk", color = "accent", head = L["Fully translated"], text = function()
				return L["In 9 languages, with thanks to our translators."]
			end },
			{ glyph = "check", color = "success", head = L["Fixes from your reports"], text = function()
				return L["Gear spec, trainers, map spots and more. Found something off? Type %s."]:format(cmd("/ar report"))
			end },
		},
	},
}]=],
        replace = [=[-- AzerothRoute: its own release notes (Polestar's history is not AzerothRoute's).
-- The newest release says @VERSION@ (from VERSION); older ones keep their number.
local NOTES = {
	{
		version = "@VERSION@",
		notes = {
			{ glyph = "bolt", color = "accent", head = L["Aura Studio"], setting = "auraStudio.enabled", text = function()
				return L["Open the Aura Studio editor"]
			end },
			{ glyph = "sliders", color = "accent", head = L["Combat HUD"], setting = "auras.playerEnabled", text = function()
				return L["Player buffs, debuffs, class resources and cooldown styling."]
			end },
			{ glyph = "check", color = "success", head = L["Copy chat"], text = function()
				return L["Select text to copy, then press Ctrl+C."]
			end },
		},
	},
	{
		version = "0.7.0",
		notes = {
			{ glyph = "qol-target", color = "accent", head = L["Unit frames in combat"], text = function()
				return L["Target and focus buffs, debuffs and cast bars stay visible in combat, and the ones you cast are larger."]
			end },
			{ glyph = "sliders", color = "accent", head = L["More in the installer"], text = function()
				return L["A new Interface page, plus switches for object glow, loot sparkles and flight games."]
			end },
			{ glyph = "check", color = "success", head = L["Copy chat fix"], text = function()
				return L["The copy window keeps long chat inside its frame and scrolls."]
			end },
		},
	},
	{
		version = "0.6.0",
		notes = {
			{ glyph = "palette", color = "accent", head = L["A new look"], text = function()
				return L["Rounded windows and buttons, a flat header, blue buttons and switches, and Continue guide at the foot of the menu, in the style of the Battle.net app."]
			end },
			{ glyph = "icon-collect", color = "accent", head = L["Gathering routes"], text = function()
				return L["A new page in the menu: a loop of herb or ore spots for your Herbalism or Mining in the best zones, and the arrow takes you round it."]
			end },
			{ glyph = "hourglass", color = "accent", head = L["Race your best character"], text = function()
				return L["Leveling pace now compares every level with your fastest other character: a mark on the bar and how much faster or slower you were."]
			end },
			{ glyph = "icon-level", color = "accent", head = L["A card every 10 levels"], text = function()
				return L["At 20, 30, 40, 50 and 60: those ten levels' time, kills, quests and deaths, against your best character. At 60, your whole run."]
			end },
			{ glyph = "check", color = "success", head = L["Self-found, respected"], text = function()
				return L["Self-found characters no longer get auction house buys."]
			end },
		},
	},
	{
		version = "0.5.2",
		notes = {
			{ glyph = "check", color = "success", head = L["Options window fix"], text = function()
				return L["Resizing the Options window no longer shows an error."]
			end },
			{ glyph = "palette", color = "accent", head = L["WoW Forever's blue and gold"], text = function()
				return L["The Azeroth colours now match WoW Forever: night blue grounds, gold, and Forever blue for quests and the route."]
			end },
		},
	},
	{
		version = "0.5.1",
		notes = {
			{ glyph = "palette", color = "accent", head = L["WoW Forever's blue and gold"], text = function()
				return L["The Azeroth colours now match WoW Forever: night blue grounds, gold, and Forever blue for quests and the route."]
			end },
		},
	},
	{
		version = "0.5.0",
		notes = {
			{ glyph = "hourglass", color = "accent", head = L["Leveling pace"], text = function()
				return L["A new page in the menu: your XP per hour, the time to your next level and to 60 at your pace, and every level you played as a bar."]
			end },
		},
	},
	{
		version = "0.4.0",
		notes = {
			{ glyph = "icon-learn", color = "accent", head = L["Talent points, one click"], text = function()
				return L["After a level-up a card names your plan's next talent: Apply talents spends the point without opening anything."]
			end },
		},
	},
	{
		version = "0.3.0",
		notes = {
			{ glyph = "plus", color = "accent", head = L["Import your own talent plan"], text = function()
				return L["Paste an Icy Veins talent calculator link under Talents > Import a plan: it becomes a plan you can follow and apply, in the order of its points."]
			end },
		},
	},
	{
		version = "0.2.0",
		notes = {
			{ glyph = "icon-learn", color = "accent", head = L["Talent plans from Icy Veins"], text = function()
				return L["Every spec's leveling build from Icy Veins' WoW Forever guides, one point a level from 10 to 60."]
			end },
			{ glyph = "check", color = "success", head = L["Today's talent trees"], text = function()
				return L["Talents Forever added or changed, like Shieldsworn or Boot Knife, are in the plans and the trees."]
			end },
		},
	},
	{
		version = "0.1.0",
		notes = {
			{ glyph = "guides", color = "accent", head = L["The first AzerothRoute release"], text = function()
				return L["A new engine: leveling 1 to 60 for every race, class quests, professions, reputations, dungeons and rares."]
			end },
			{ glyph = "icon-goto", color = "accent", head = L["Your route, walked for you"], text = function()
				return L["The arrow takes real roads, the journey lists every flight and boat, and the map draws the way."]
			end },
			{ glyph = "icon-learn", color = "accent", head = L["Talent plans"], text = function()
				return L["A plan for every spec, pick by pick, and Apply talents to spend your points in order."]
			end },
			{ glyph = "palette", color = "accent", head = L["A new look"], text = function()
				return L["The Azeroth colours and the route mark, with every theme still in Options."]
			end },
		},
	},
}]=],
        why = "what's new: AzerothRoute's own notes",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[	end
	}
	if ns.stage then
		paras[#paras + 1] = L["It is young and still in beta, so expect the odd wrong step, waypoint or quest. Every report and every fix tunes it, and together we'll get it where it should be."]
	end
]=],
        replace = [=[	end
]=],
        why = "drops the rest of Polestar's Why paragraphs",
    },
    -- Talents: icons and tooltips on the plan's picks (2026-11-20).
    {
        file = "AzerothRoute/UI/Thanks.lua",
        find = "function T.HeaderLink(f)\n",
        replace = "function T.HeaderLink(f)\n\tdo return end -- AzerothRoute: no special-thanks line (Polestar's supporters)\n",
        why = "no Special thanks to: in the hub and options headers",
    },
    -- Talents: the plan as talent trees, like a talent calculator (2026-11-20).
    {
        file = "AzerothRoute/Talents/Tree.lua", create = true, replace = read("Talents/Tree.lua"),
        why = "the plan drawn as the three talent trees",
    },
    {
        file = "AzerothRoute/Talents/Talents.xml",
        find = [=[	<Script file="View.lua"/>
]=],
        replace = [=[	<Script file="View.lua"/>
	<Script file="Tree.lua"/>
]=],
        why = "loads Tree.lua after View.lua",
    },
    -- Kill targets and kill areas wait for the quest (user, 2026-11-22: "me marcaron una zona de matar osos, me
    -- puse a matar pero aun no tenia la quest"). The arrow already waited (Own.acceptFirst); the target button,
    -- its list, the step key and the map's goal pins and areas did not.
    {
        file = "AzerothRoute/Core/Engine.lua",
        find = "\treturn nil\nend\n\n-- Lead the arrow to an open, located goal of a listed along step",
        replace = [=[	return nil
end

-- AzerothRoute: true while goal g of step s waits for its quest: a goal before
-- the step's own open accept (Own.acceptFirst), or a kill for a quest not in
-- the log and not done (its mobs count for nothing yet). The target button, its
-- list and the map's goal pins and areas pass such a goal over.
function Engine.WaitsAccept(s, g)
	local step = guide and guide.steps and guide.steps[s]
	local goal = step and step.goals and step.goals[g]
	if not (goal and goal.quest) then return false end
	if Own.acceptFirst(s, goal) then return true end
	if goal.t == "kill" then
		local q = goal.quest
		return not (Compat().IsOnQuest(q) or questDone(q))
	end
	return false
end

-- Lead the arrow to an open, located goal of a listed along step]=],
        why = "Engine.WaitsAccept: a goal waiting for its quest",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = "\t\tif QoL.Open(gv) and mobGoal(gv, rg) then\n\t\t\tif g <= own then newGoal(gv.t, stepIndex, g) else newGoal(gv.t, gv.step, gv.index) end\n",
        replace = [=[		-- AzerothRoute: not a goal that waits for its quest (Engine.WaitsAccept).
		local ws, wg = stepIndex, gv.index or g
		if g > own then ws, wg = gv.step, gv.index end
		local waits = E and E.WaitsAccept and ws and wg and E.WaitsAccept(ws, wg)
		if QoL.Open(gv) and mobGoal(gv, rg) and not waits then
			if g <= own then newGoal(gv.t, stepIndex, g) else newGoal(gv.t, gv.step, gv.index) end
]=],
        why = "the target button and its list pass over goals waiting for their quest",
    },
    {
        file = "AzerothRoute/Nav/Layers.lua",
        find = "\tfor i, goal in ipairs(list) do\n\t\tif goal.map and goal.x and goal.y and (goal.status == \"active\" or goal.status == \"pending\")\n",
        replace = [=[	for i, goal in ipairs(list) do
		-- AzerothRoute: not a goal that waits for its quest (Engine.WaitsAccept).
		local ws, wg = index, goal.index
		if i > own then ws, wg = goal.step, goal.index end
		local waits = Engine.WaitsAccept and ws and wg and Engine.WaitsAccept(ws, wg)
		if not waits and goal.map and goal.x and goal.y and (goal.status == "active" or goal.status == "pending")
]=],
        why = "the map's goal pins pass over goals waiting for their quest",
    },
    {
        file = "AzerothRoute/Nav/Layers.lua",
        find = "\t\t\tlocal goal = (v.status == \"active\" or v.status == \"pending\") and step.goals and step.goals[v.index]\n",
        replace = "\t\t\tlocal goal = (v.status == \"active\" or v.status == \"pending\") and step.goals and step.goals[v.index]\n"
            .. "\t\t\tif goal and Engine.WaitsAccept and Engine.WaitsAccept(index, v.index) then goal = nil end -- AzerothRoute\n",
        why = "the map's kill areas pass over the step's goals waiting for their quest",
    },
    {
        file = "AzerothRoute/Nav/Layers.lua",
        find = "\t\t\t\t\tlocal goal = Engine.AlongGoal(v.step, v.index)\n\t\t\t\t\tlocal places = placesOf(goal)\n",
        replace = "\t\t\t\t\tlocal goal = Engine.AlongGoal(v.step, v.index)\n"
            .. "\t\t\t\t\tif goal and Engine.WaitsAccept and Engine.WaitsAccept(v.step, v.index) then goal = nil end -- AzerothRoute\n"
            .. "\t\t\t\t\tlocal places = placesOf(goal)\n",
        why = "the map's kill areas pass over along goals waiting for their quest",
    },
    -- /ar perf login: the probe starts as the addon loads at the next login or /reload, so it times the
    -- login's own work too (user, 2026-11-22: a 1250 ms peak before the probe was on; "Sí, búscalo").
    {
        file = "AzerothRoute/Core/Perf.lua",
        find = "ns.RegisterCommand(\"perf\", function(rest)\n",
        replace = [=[-- AzerothRoute: /ar perf login asks for the probe at the next login: it starts
-- when the addon's saved settings load, before the login's handlers run.
function Perf.LoginStart()
	local db = _G.AzerothRouteDB
	if type(db) == "table" and db.perfAtLogin then
		db.perfAtLogin = nil
		Perf.atLogin = Perf.Start() and true or nil
	end
	return Perf.atLogin == true
end
do
	local f = CreateFrame("Frame")
	f:RegisterEvent("ADDON_LOADED")
	f:SetScript("OnEvent", function(self, _, name)
		if name ~= ADDON then return end
		self:UnregisterEvent("ADDON_LOADED")
		Perf.LoginStart()
	end)
end

ns.RegisterCommand("perf", function(rest)
]=],
        why = "the perf probe can start at the next login",
    },
    {
        file = "AzerothRoute/Core/Perf.lua",
        find = "\telseif arg == \"reset\" then\n",
        replace = [=[	elseif arg == "login" then
		local db = _G.AzerothRouteDB
		if type(db) == "table" then
			db.perfAtLogin = true
			ns.Print(L["The perf probe starts at your next login or /reload and times the login too. Then type /ar perf report."])
		end
	elseif arg == "reset" then
]=],
        why = "/ar perf login",
    },
    {
        file = "AzerothRoute/Core/Perf.lua",
        find = "\t\tns.Print(L[\"/ar perf: on, off, report or reset\"])\n",
        replace = "\t\tns.Print(L[\"/ar perf: on, off, login, report or reset\"])\n",
        why = "/ar perf names login",
    },
    -- The instance tracker: where the count and the wait do not fit on one line (a long translation, a narrow
    -- tracker), the wait takes a line of its own under the count (user, 2026-11-22: "1/5 esta hora" and "la más
    -- antigua expira en 44:05" drawn over each other).
    {
        file = "AzerothRoute/Maps/Instances.lua",
        find = [=[	local k = math.max(1, frame.psTextK or 1)
	local top = math.floor(14 * k + 0.5)
	frame.Run:ClearAllPoints()
	frame.Run:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -(16 + top))
	frame.RunInfo:ClearAllPoints()
	frame.RunInfo:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -(16 + top))
	frame.Run:SetPoint("RIGHT", frame.RunInfo, "LEFT", -8, 0)
	local h = 16 + top
]=],
        replace = [=[	local k = math.max(1, frame.psTextK or 1)
	local top = math.floor(14 * k + 0.5)
	-- AzerothRoute: the wait beside the count where both fit (the lock, 7, the count, 12, the wait, in the
	-- tracker's 10 margins), else on a line of its own under the count.
	local waitText = frame.Wait:GetText()
	local need = 10 + 14 + 7 + (frame.Count:GetStringWidth() or 0) + 12 + (frame.Wait:GetStringWidth() or 0) + 10
	local below = waitText ~= nil and waitText ~= "" and need > (frame:GetWidth() or 230)
	local extra = below and math.floor(14 * k + 0.5) or 0
	frame.Wait:ClearAllPoints()
	if below then
		frame.Wait:SetPoint("TOPLEFT", frame, "TOPLEFT", 31, -(12 + top))
		frame.Wait:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
		frame.Wait:SetJustifyH("LEFT")
	else
		frame.Wait:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -9)
		frame.Wait:SetJustifyH("RIGHT")
	end
	frame.psWaitBelow = below or nil
	frame.Run:ClearAllPoints()
	frame.Run:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -(16 + top + extra))
	frame.RunInfo:ClearAllPoints()
	frame.RunInfo:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -(16 + top + extra))
	frame.Run:SetPoint("RIGHT", frame.RunInfo, "LEFT", -8, 0)
	local h = 16 + top + extra
]=],
        why = "the instance tracker's wait takes its own line where it does not fit beside the count",
    },
    {
        file = "AzerothRoute_Options/UI/Movers.lua",
        find = "\tif frame and frame.GetEffectiveScale then\n\t\tlocal u = UIParent:GetEffectiveScale()\n\t\tif u and u > 0 then return frame:GetEffectiveScale() / u end\n\tend\n",
        replace = "\tif frame and frame.GetEffectiveScale then\n\t\tlocal es, u = frame:GetEffectiveScale(), UIParent:GetEffectiveScale()\n\t\tif type(es) == \"number\" and type(u) == \"number\" and u > 0 then return es / u end\n\tend\n",
        why = "guards M.Ratio when a mover frame has no numeric effective scale yet",
    },
    {
        file = "AzerothRoute_Options/UI/Movers.lua",
        find = "function M.Keys()\n",
        replace = "function M.Spec(key)\n\treturn specs[key]\nend\n\nfunction M.Keys()\n",
        why = "exposes M.Spec(key) for mover metadata inspection",
    },
    {
        file = "AzerothRoute_Options/UI/Movers.lua",
        find = "\tunlocked, suspended = false, true\n\tns.RegisterEvent(\"PLAYER_REGEN_ENABLED\", onCombatEnd)\n",
        replace = "\tunlocked, suspended = false, true\n\tif ns.Fire then ns.Fire(\"MOVERS_LOCKED\") end\n\tns.RegisterEvent(\"PLAYER_REGEN_ENABLED\", onCombatEnd)\n",
        why = "notifies combat/unit frame previews to stand down on combat lockdown",
    },
    {
        file = "AzerothRoute_Options/UI/Movers.lua",
        find = "\tbarAway(false)\n\troot:Show()\n\trefresh(true)\n\tif selected then selectBox(selected) end\n",
        replace = "\tbarAway(false)\n\troot:Show()\n\trefresh(true)\n\tif ns.Fire then ns.Fire(\"MOVERS_UNLOCKED\") end\n\tif selected then selectBox(selected) end\n",
        why = "restores mover live previews when combat ends",
    },
    {
        file = "AzerothRoute_Options/UI/Movers.lua",
        find = "\t\tbarAway(false)\n\t\troot:Show()\n\t\trefresh(true)\n\t\tfirstCallout()\n",
        replace = "\t\tbarAway(false)\n\t\troot:Show()\n\t\trefresh(true)\n\t\tif ns.Fire then ns.Fire(\"MOVERS_UNLOCKED\") end\n\t\tfirstCallout()\n",
        why = "emits MOVERS_UNLOCKED so Boss/Raid/CombatAuras/Alerts/CDs/Resources show previews",
    },
    {
        file = "AzerothRoute_Options/UI/Movers.lua",
        find = "\tif unlocked then standDown() end\n\tunlocked, suspended = false, false\n\tselectBox(nil)\n",
        replace = "\tif unlocked then standDown() end\n\tunlocked, suspended = false, false\n\tif ns.Fire then ns.Fire(\"MOVERS_LOCKED\") end\n\tselectBox(nil)\n",
        why = "emits MOVERS_LOCKED so mover previews restore live visibility",
    },
    -- Restore the accepted finished-quest guide before the Engine opens its saved tab.
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = "\nlocal F\n\n-- What a quest's hand-in status means for the player.\n",
        replace = "\nlocal F, captureCarriedSteps\n\n-- What a quest's hand-in status means for the player.\n",
        why = "scope the hand-in plan capture to the guide window",
    },
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = [=[
		local gid, why = Lk and Lk.Guide and Lk.Guide("carried", "log")
		if gid then
]=],
        replace = [=[
		local steps
		captureCarriedSteps = function(plan) steps = CopyTable(plan) end
		local gid, why = Lk and Lk.Guide and Lk.Guide("carried", "log")
		captureCarriedSteps = nil
		if gid then
			ns.CharState().carriedTurnInSteps = steps
]=],
        why = "save the accepted hand-in plan only after opening its tab",
    },
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = "local function carriedGuide()\n\tlocal P = ns.RoutePlan\n",
        replace = [=[
local function carriedGuide()
	local title = L["Hand in your finished quests"]
	if not ns.IsLoggedIn() then
		-- Lookup rebuilds saved tabs before the route and quest log are ready.
		-- Keep the accepted steps intact; the Engine marks delivered quests done.
		local saved = ns.CharState().carriedTurnInSteps
		if type(saved) == "table" and #saved > 0 then
			return { title = title, steps = CopyTable(saved) }
		end
		return nil, "unsettled"
	end
	local P = ns.RoutePlan
]=],
        why = "rebuild the saved hand-in guide without an active route at startup",
    },
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = "\treturn { title = L[\"Hand in your finished quests\"], steps = steps }\n",
        replace = [=[
	-- Capture before the registry normalizes the steps, but save only on open.
	if captureCarriedSteps then captureCarriedSteps(steps) end
	return { title = title, steps = steps }
]=],
        why = "capture the hand-in plan before guide registration mutates it",
    },
    -- Native Blizzard Edit Mode bridge (odd/tasks/ui-ux-overhaul.md, S5/S6).
    {
        file = "AzerothRoute/UI/EditMode.lua", create = true, replace = read("UI/EditMode.lua"),
        why = "native Edit Mode: mover selection overlays, per-layout positions, zero taint",
    },
    {
        file = "AzerothRoute/UI/UI.xml",
        find = '\t<Script file="Movers.lua"/>\n',
        replace = '\t<Script file="Movers.lua"/>\n\t<Script file="EditMode.lua"/>\n',
        why = "loads the Edit Mode bridge after the movers' door",
    },
    -- Profession data from the installed game (odd/tasks/profession-data.md).
    {
        file = "AzerothRoute/Core/GameCrafts.lua", create = true, replace = read("Core/GameCrafts.lua"),
        why = "the recipe ranks and craft reagents where the installed game differs (tools/gamedata professions)",
    },
    {
        file = "AzerothRoute/Core/Core.xml",
        find = '\t<Script file="Identity.lua"/>\n',
        replace = '\t<Script file="Identity.lua"/>\n\t<Script file="GameCrafts.lua"/>\n',
        why = "loads GameCrafts.lua",
    },
    {
        file = "AzerothRoute/Core/Guides.lua",
        find = [==[
-- Checked steps: their goals with packed spots read them through Own.PACKED.
function Own.packedGoals(steps)
	for _, step in ipairs(steps) do
		for _, goal in ipairs(step.goals) do
			if rawget(goal, "spotsPacked") ~= nil and getmetatable(goal) == nil then setmetatable(goal, Own.PACKED) end
		end
	end
end
]==],
        replace = [==[
-- Checked steps: their goals with packed spots read them through Own.PACKED; a
-- craft goal takes the reagents the installed game gives its spell where the
-- two differ (Core/GameCrafts.lua, written by tools/gamedata), a copy per goal.
function Own.packedGoals(steps)
	local game = ns.GameCrafts and ns.GameCrafts.reagents
	for _, step in ipairs(steps) do
		for _, goal in ipairs(step.goals) do
			if rawget(goal, "spotsPacked") ~= nil and getmetatable(goal) == nil then setmetatable(goal, Own.PACKED) end
			local list = game and goal.t == "craft" and game[goal.spell]
			if list then
				local reagents = {}
				for i, r in ipairs(list) do reagents[i] = { item = r.item, itemName = r.itemName, count = r.count } end
				goal.reagents = reagents
			end
		end
	end
end
]==],
        why = "a guide craft goal takes the installed game's reagents (GameCrafts.lua)",
    },
    {
        file = "AzerothRoute/Lookup/Codex.lua",
        find = [==[
		if src then rec.sources[#rec.sources + 1] = src end
	end
	return rec
end

local function decodeNpc(group, id, s)
]==],
        replace = [==[
		if src then rec.sources[#rec.sources + 1] = src end
	end
	-- The skill and rank the installed game asks of a recipe, where they differ
	-- (Core/GameCrafts.lua, written by tools/gamedata).
	local game = ns.GameCrafts and ns.GameCrafts.recipes[id]
	if game then rec.reqSkill, rec.reqSkillRank = game[1], game[2] end
	return rec
end

local function decodeNpc(group, id, s)
]==],
        why = "a Codex recipe takes the installed game's skill rank (GameCrafts.lua)",
    },
    -- Item data from the installed game (odd/tasks/gamedata-tool.md, S6).
    {
        file = "AzerothRoute_ItemDB/Game.lua", create = true, replace = read("ItemDB/Game.lua"),
        why = "items as the installed game has them (tools/gamedata items), over the Era table and its Forever overlay",
    },
    {
        file = "AzerothRoute_ItemDB/AzerothRoute_ItemDB.toc",
        find = "Items.lua\r\nForever.lua\r\n",
        replace = "Items.lua\r\nForever.lua\r\nGame.lua\r\n",
        why = "loads Game.lua after the Forever overlay",
    },
    -- Class spells the game no longer has (odd/tasks/gamedata-tool.md, S7).
    {
        file = "AzerothRoute/QoL/Spells.lua",
        find = [==[
-- entry: { id, cost, rank, prev, races, level }
function Spells.Data(class)
]==],
        replace = [==[
-- A spell the client has. Forever dropped trainer spells the data still lists
-- (Blessing of Light and Salvation, and their Greater forms); without the
-- client's answer (C_Spell.DoesSpellExist, else a name from C_Spell.GetSpellName:
-- names come from the client's own tables, there without a cache) every spell counts.
local function exists(id)
	local S = C_Spell
	if S and S.DoesSpellExist then return S.DoesSpellExist(id) and true or false end
	if S and S.GetSpellName then return S.GetSpellName(id) ~= nil end
	return true
end

-- entry: { id, cost, rank, prev, races, level }
function Spells.Data(class)
]==],
        why = "the trainer spells leave out those the client does not have (Forever dropped Blessing of Light and Salvation)",
    },
    {
        file = "AzerothRoute/QoL/Spells.lua",
        find = "\t\t\tif id then\n",
        replace = "\t\t\tif id and exists(tonumber(id)) then\n",
        why = "skips a spell the client does not have",
    },
}

for _, file in ipairs({ "colour_workspace.lua", "target_card.lua", "skin_chrome.lua", "hub_groups.lua", "boss_journal.lua",
        "settings_homes.lua", "abandon_all.lua", "dungeon_upgrades.lua", "sell_advice.lua", "auction_scan.lua", "auction_buys.lua",
        "auction_tooltip.lua", "auction_options.lua", "coin_money.lua", "auction_gaps_buy.lua" }) do
    for _, patch in ipairs(dofile(root .. "/tools/fork/" .. file)) do
        patches[#patches + 1] = patch
    end
end
return patches
