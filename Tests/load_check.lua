-- AzerothRoute 2 headless check:
--   luajit Tests/load_check.lua
-- 1. every Lua file under addon/ compiles;
-- 2. every file a .toc or .xml names exists;
-- 3. the main addon's files load in .toc order with Tests/mock_wow.lua and its start-up events
--    (ADDON_LOADED, PLAYER_LOGIN, PLAYER_ENTERING_WORLD and the timers they start) run;
-- 4. the slash commands and key bindings carry AzerothRoute's names.
-- Exit code 0 when every check passes.

package.path = "./?.lua;" .. package.path
local ROOT = (arg and arg[1]) or "addon" -- the generated folders (a writer may generate elsewhere)
local failures = 0
local function fail(msg)
    failures = failures + 1
    print("FAIL " .. msg)
end

local function read(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

-- 1. compile
local count = 0
local h = io.popen('find ' .. ROOT .. ' -name "*.lua"')
for p in h:lines() do
    count = count + 1
    local ok, err = loadfile(p)
    if not ok then fail("compile " .. err) end
end
h:close()
print(string.format("compile: %d Lua files", count))

-- 2. references, and the load order of the main addon
local function refsOf(path)
    local s = read(path) or ""
    local dir = path:match("^(.*)/[^/]+$")
    local out = {}
    if path:match("%.toc$") then
        for line in s:gmatch("[^\r\n]+") do
            if not line:match("^#") and line:match("%S") then out[#out + 1] = dir .. "/" .. line:gsub("%s+$", ""):gsub("\\", "/") end
        end
    else
        for tag, f in s:gmatch('<(%a+) file="([^"]+)"') do
            if tag == "Script" or tag == "Include" then out[#out + 1] = dir .. "/" .. f:gsub("\\", "/") end
        end
    end
    return out
end

local missing = 0
local h2 = io.popen('find ' .. ROOT .. ' -name "*.toc" -o -name "*.xml"')
for p in h2:lines() do
    for _, r in ipairs(refsOf(p)) do
        if not read(r) then missing = missing + 1 fail("missing " .. r .. " (named in " .. p .. ")") end
    end
end
h2:close()
print(string.format("references: %d missing", missing))

local function loadOrder(path, out)
    out = out or {}
    for _, r in ipairs(refsOf(path)) do
        if r:match("%.lua$") then out[#out + 1] = r
        elseif r:match("%.xml$") then loadOrder(r, out) end
    end
    return out
end

-- 3. load and start up
local M = require("Tests.mock_wow")
-- SavedVariables start nil, as on a fresh install.
for _, toc in ipairs({ ROOT .. "/AzerothRoute/AzerothRoute.toc" }) do
    for list in (read(toc) or ""):gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
        for name in list:gmatch("[%w_]+") do M.saved[name] = true end
    end
end
-- AzerothRoute 1's settings, as an updating player has them.
rawset(_G, "AzerothRouteSavedDB", {
    profileKeys = { ["Pato - Forever"] = "Default" },
    profiles = { Default = { autoaccept = false, autoturnin = true, targetmacro = false } },
    global = { minimap = { hide = true } },
})
local ns = {}
local order = loadOrder(ROOT .. "/AzerothRoute/AzerothRoute.toc")
local loadErrors = 0
for _, file in ipairs(order) do
    local chunk, err = loadfile(file)
    if chunk then
        local ok, e = pcall(chunk, "AzerothRoute", ns)
        if not ok then loadErrors = loadErrors + 1 fail("load " .. file .. ": " .. tostring(e)) end
    end
end
print(string.format("load: %d files, %d errors", #order, loadErrors))

local function fire(event, ...)
    local before = #M.errors
    M:Fire(event, ...)
    M:RunTimers(3)
    for i = before + 1, #M.errors do fail(M.errors[i]) end
end
fire("ADDON_LOADED", "AzerothRoute")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)
print(string.format("start-up: %d errors", #M.errors))

-- 3b. load-on-demand packs, each with its own addon table, as the game loads them later
local PACKS = { "AzerothRoute_Guides", "AzerothRoute_Guides_Horde", "AzerothRoute_Guides_Alliance",
    "AzerothRoute_QuestDB", "AzerothRoute_Codex", "AzerothRoute_Experimental", "AzerothRoute_ItemDB",
    "AzerothRoute_Options", "AzerothRoute_Nav", "AzerothRoute_esMX" }
local packErrors, packFiles = 0, 0
for _, name in ipairs(PACKS) do
    local files = loadOrder(ROOT .. "/" .. name .. "/" .. name .. ".toc")
    if #files == 0 then fail("pack " .. name .. " has no files") end
    local packNs = {}
    for _, file in ipairs(files) do
        packFiles = packFiles + 1
        local chunk = loadfile(file)
        if chunk then
            local ok, e = pcall(chunk, name, packNs)
            if not ok then packErrors = packErrors + 1 fail("load " .. file .. ": " .. tostring(e)) end
        end
    end
end
M:RunTimers(3)
print(string.format("packs: %d packs, %d files, %d errors", #PACKS, packFiles, packErrors))

-- 5. AzerothRoute 1 settings carried over once
local function expect(path, want)
    local got = ns.Get(path)
    if got ~= want then fail(string.format("migration %s: expected %s, got %s", path, tostring(want), tostring(got))) end
end
expect("behavior.autoAccept", false)
expect("behavior.autoTurnin", true)
expect("qol.targetButton", false)
expect("maps.minimapButton", false)
if not _G.AzerothRouteSavedDB.migratedToV2 then fail("AzerothRoute 1 settings not marked as migrated") end
ns.Set("behavior.autoAccept", true)
if ns.MigrateV1() ~= 0 or ns.Get("behavior.autoAccept") ~= true then fail("migration ran twice") end
print("migration: checked")

-- 6. Talents: the plans are on and Apply talents spends the next picks in order
do
    local T = ns.Talents
    local data = T and T.Data("PALADIN")
    if T.SOON then fail("talent plans still 'coming soon'") end
    if not data or #data.builds ~= 3 then fail("no Paladin talent plans") else
        local build = data.builds[1]
        local function liveWith(taken, granted)
            local nodes = {}
            for id, nd in pairs(data.nodes) do nodes[id] = { active = 0, current = 0, max = nd.max, spell = nd.spell, name = nd.name } end
            for i = 1, taken do local pk = build.picks[i]; nodes[pk.node].active, nodes[pk.node].current = pk.rank, pk.rank end
            return { config = 7, nodes = nodes, granted = granted }
        end
        local function current(live)
            local valid = T.Validate(data, live)
            local ranks = {}
            for id, l in pairs(valid.map) do ranks[id] = live.nodes[l].current end
            return { data = data, build = build, live = live, valid = valid, staged = T.State(build, ranks, 15, live.granted) }
        end
        local c = current(liveWith(3, 5))
        local picks = T.Apply.Picks(c)
        if #picks ~= 2 then fail("Apply picks: expected 2, got " .. #picks)
        elseif picks[1].node ~= build.picks[4].node or picks[2].node ~= build.picks[5].node then fail("Apply picks out of plan order") end

        local bought, commits = {}, 0
        rawset(_G, "C_Traits", {
            GetNodeInfo = function() return { entryIDs = { 1 } } end,
            PurchaseRank = function(config, node) bought[#bought + 1] = node return config == 7 end,
        })
        rawset(_G, "C_ClassTalents", { CommitConfig = function() commits = commits + 1 return true end })
        local refresh = T.Refresh
        T.Refresh = function() return c end
        local n = T.Apply.Run()
        if n ~= 2 or #bought ~= 2 or commits ~= 1 then fail(string.format("Apply run: bought %d (%d calls), %d commits", n, #bought, commits)) end
        if bought[1] ~= c.valid.map[build.picks[4].node] then fail("Apply bought the wrong node") end
        -- Never in combat, never on a plan the character has left.
        rawset(_G, "InCombatLockdown", function() return true end)
        if T.Apply.Run() ~= 0 then fail("Apply ran in combat") end
        rawset(_G, "InCombatLockdown", function() return false end)
        local off = liveWith(3, 5)
        for id, nd in pairs(off.nodes) do
            local planned = false
            for _, pk in ipairs(build.picks) do if pk.node == id then planned = true end end
            if not planned then nd.active, nd.current = 1, 1 break end
        end
        c = current(off)
        if select(2, T.Apply.Picks(c)) ~= "offplan" then fail("Apply would spend on a plan the character left") end
        T.Refresh = refresh
        print("talents: checked")
    end
end

-- 6b. Talent plans from Icy Veins' WoW Forever leveling guides: one point a level 10-60 for every
-- spec, the talents Forever added or changed on the live tree, and the generator's own rules.
do
    local T = ns.Talents
    local data = T and T.Data("PALADIN")
    local gen = read(ROOT .. "/AzerothRoute/Talents/IcyVeins.lua") or ""
    local plans = 0
    for _ in gen:gmatch('\n\t\t{ key = "') do plans = plans + 1 end
    if plans ~= 27 then fail("Icy Veins plans: expected 27 (3 per class), got " .. plans) end
    if not (data and data.url == "https://www.icy-veins.com/wow-forever/leveling-guides" and data.source:find("Icy Veins", 1, true)) then fail("Paladin plans are not from Icy Veins") end
    local want = { holy = "holy-paladin", protection = "protection-paladin", retribution = "retribution-paladin" }
    for _, b in ipairs(data and data.builds or {}) do
        if #b.picks ~= 51 then fail(b.key .. ": " .. #b.picks .. " picks, not one a level 10-60") end
        if b.link ~= "https://www.icy-veins.com/wow-forever/" .. tostring(want[b.key]) .. "-leveling" then fail(b.key .. " links " .. tostring(b.link)) end
        if not (b.updated and b.updated:match("%d%d%d%d")) then fail(b.key .. " has no guide date") end
        local ranks = {}
        for _, p in ipairs(b.picks) do
            local n = data.nodes[p.node]
            ranks[p.node] = (ranks[p.node] or 0) + 1
            if not n then fail(b.key .. ": pick on a node not in the tree")
            elseif p.rank ~= ranks[p.node] or p.rank > n.max then fail(string.format("%s: %s rank %d of %d", b.key, n.name, p.rank, n.max)) end
        end
    end
    -- New in Forever: Shieldsworn, in the Protection plan, found on the game's tree by its spell.
    local sw
    for _, n in pairs(data and data.nodes or {}) do if n.spell == 1328544 then sw = n end end
    if not (sw and sw.name == "Shieldsworn" and sw.max == 1 and sw.spec == 2) then fail("Shieldsworn missing from the Paladin tree") end
    -- Changed in Forever: Champion of the Light now has 5 ranks.
    local champ
    for _, n in pairs(data and data.nodes or {}) do if n.spell == 1311084 then champ = n end end
    if not (champ and champ.max == 5) then fail("Champion of the Light keeps the snapshot's rank count") end
    if data then
        local nodes = {}
        for id, n in pairs(data.nodes) do nodes[id > 0 and id or 900000 - id] = { active = 0, current = 0, max = n.max, spell = n.spell, name = n.name } end
        local v = T.Validate(data, { nodes = nodes })
        if not v.ok then fail("Icy Veins plans do not match the game's tree: " .. table.concat(v.missing, ", ")) end
        local swLive = sw and (sw.id > 0 and sw.id or 900000 - sw.id)
        if not (sw and v.map[sw.id] == swLive) then fail("Shieldsworn not matched to the game's node") end
    end
    -- The generator refuses a plan that breaks the rules.
    local gen = dofile("tools/icyveins/icyveins.lua")
    local trees, snapshot = read("tools/icyveins/trees.txt"), read(ROOT .. "/AzerothRoute/Talents/Builds.lua")
    local function generate(source)
        local text, n = gen.build(source, trees, snapshot)
        if text then return n end
        return nil, n
    end
    -- Fixtures are read in binary mode; Git may check them out with CRLF on Windows.
    local source = assert(read("tools/icyveins/leveling.txt")):gsub("\r\n", "\n")
    local holy = assert(source:match("SPEC holy%-paladin.-\nS [%d%.]+\n"), "missing Holy Paladin test plan")
    local ok = generate(holy)
    if ok ~= 1 then fail("generator: one valid plan gave " .. tostring(ok)) end
    local n, errs = generate((holy:gsub("\nS ([%d%.]+)", function(s) return "\nS " .. s:gsub("%.%d+$", "") end)))
    if n or not (errs and errs[1]:find("50 points", 1, true)) then fail("generator took a plan one point short") end
    n, errs = generate((holy:gsub("\nS ([%d%.]+)", function(s) return "\nS " .. s:gsub("^%d+", "13") end)))
    if n or not (errs and errs[1]:find("Divine Favor rank 2 of 1", 1, true)) then fail("generator took a rank beyond the maximum") end
    n, errs = generate((holy:gsub("|1311606\n", "|999\n")))
    if n or not (errs and errs[1]:find("not in the class's talent tree", 1, true)) then fail("generator took a talent outside the tree") end
    print(string.format("icy veins: %d plans checked", plans))
end

-- 7. Identity: AzerothRoute's colours, art and words
do
    local Th = ns.Theme
    local r, g, b = Th.Accent()
    -- WoW Forever's blue and gold: gold #F2C14E accent, night blue #0A1A33 grounds, warm white
    -- #F5EFE0 text, Forever blue #4DB4FF for quests and the route.
    if not (r and math.abs(r - 0.949) < 1e-3 and math.abs(g - 0.757) < 1e-3 and math.abs(b - 0.306) < 1e-3) then fail("accent is not Forever gold #F2C14E: " .. tostring(r) .. "," .. tostring(g) .. "," .. tostring(b)) end
    local dusk = Th.SCHEMES and Th.SCHEMES.dusk
    if not (dusk and math.abs(dusk.bg[1] - 0.039) < 1e-6 and math.abs(dusk.bg[2] - 0.102) < 1e-6 and math.abs(dusk.bg[3] - 0.2) < 1e-6) then fail("default scheme ground is not Forever night blue #0A1A33") end
    if not (dusk and math.abs(dusk.text[1] - 0.961) < 1e-6 and math.abs(dusk.text[2] - 0.937) < 1e-6 and math.abs(dusk.text[3] - 0.878) < 1e-6) then fail("default scheme text is not warm white #F5EFE0") end
    local houseSrc = read(ROOT .. "/AzerothRoute/Theme/House.lua") or ""
    if not houseSrc:find("quest = { 0.302, 0.706, 1, 1 }", 1, true) then fail("quests and the route are not Forever blue #4DB4FF") end
    for _, name in ipairs({ "emblem", "emblem-color", "logo", "wordmark", "wordmark-small", "watermark", "band-stars", "emblem-hot" }) do
        local mine = read("tools/art/assets/AzerothRoute/Media/UI/" .. name .. ".tga")
        local shipped = read(ROOT .. "/AzerothRoute/Media/UI/" .. name .. ".tga")
        if not mine or mine ~= shipped then fail("texture " .. name .. " is not AzerothRoute's") end
    end
    if ns.L["Your route through Azeroth"] ~= "Tu camino por Azeroth" then fail("tagline not in Spanish: " .. tostring(ns.L["Your route through Azeroth"])) end
    print("identity: checked")
end

-- 8. No trace of the former name in what the game shows: no Lua string carries it (comments,
-- where the legal copyright headers live, are skipped; the legal notice is in LICENSE and NOTICE.txt).
-- The name is assembled from two halves so this check itself does not carry it.
do
    local OLD = "Pole" .. "star"
    local ALLOWED = {}
    local stray = {}
    local hh = io.popen('find ' .. ROOT .. ' -name "*.lua"')
    for path in hh:lines() do
        local src = read(path)
        if src and src:find(OLD, 1, true) then
            local pos, n = 1, #src
            while pos <= n do
                local st = src:find("[\"'%-%[]", pos)
                if not st then break end
                local c, e, kind = src:sub(st, st), nil, nil
                if c == "-" then
                    if src:sub(st + 1, st + 1) == "-" then
                        local eq = src:match("^%[(=*)%[", st + 2)
                        if eq then local _, ce = src:find("%]" .. eq .. "%]", st + 2) e = ce or n
                        else local nl = src:find("\n", st + 2, true) e = nl and nl - 1 or n end
                        kind = "comment"
                    end
                elseif c == "[" then
                    local eq = src:match("^%[(=*)%[", st)
                    if eq then local _, ce = src:find("%]" .. eq .. "%]", st + 2) e = ce or n kind = "string" end
                else
                    local i = st + 1
                    while i <= n do
                        local ch = src:sub(i, i)
                        if ch == "\\" then i = i + 2 elseif ch == c or ch == "\n" then break else i = i + 1 end
                    end
                    e, kind = math.min(i, n), "string"
                end
                if not kind then pos = st + 1 else
                    if kind == "string" then
                        local lit = src:sub(st, e)
                        if lit:find(OLD, 1, true) and not ALLOWED[lit] then stray[#stray + 1] = path .. ": " .. lit:sub(1, 80) end
                    end
                    pos = e + 1
                end
            end
        end
    end
    hh:close()
    for i = 1, math.min(#stray, 10) do fail("former name shown: " .. stray[i]) end
    print(string.format("brand: %d stray strings with the former name", #stray))
end

-- 9. No inherited community or history: version, thanks, recorder, Discord, release notes
do
    -- Every folder carries the version in VERSION (semantic versioning, from 0.1.0).
    local want = (read("VERSION") or ""):match("^%s*(%d+%.%d+%.%d+)%s*$")
    if not want then fail("VERSION is not MAJOR.MINOR.PATCH") end
    local h3 = io.popen('find ' .. ROOT .. ' -name "*.toc"')
    for toc in h3:lines() do
        local v = (read(toc) or ""):match("## Version:%s*([^\r\n]+)")
        if v ~= want then fail(toc .. " version " .. tostring(v) .. ", VERSION says " .. tostring(want)) end
    end
    h3:close()
    local wn = read(ROOT .. "/AzerothRoute/UI/WhatsNew.lua") or ""
    if wn:match('version = "([^"]+)"') ~= want then fail("What's new does not open on " .. tostring(want)) end
    local log = read("CHANGELOG.md") or ""
    if not log:find("## [" .. tostring(want) .. "]", 1, true) then fail("CHANGELOG.md has no entry for " .. tostring(want)) end
    local opts = read(ROOT .. "/AzerothRoute_Options/UI/Options.lua") or ""
    if opts:find('key = "thanks"', 1, true) then fail("Options still has the thanks page") end
    if opts:find('key = "recorder"', 1, true) then fail("Options still has the Recorder page") end
    if opts:find("Cinzel", 1, true) then fail("Options still credits the old wordmark font") end
    if (read(ROOT .. "/AzerothRoute/Core/Commands.lua") or ""):find('RegisterCommand("discord"', 1, true) then fail("/ar discord still registered") end
    -- The special-thanks line is off (Thanks.HeaderLink returns early), so PlaceThanks is never set:
    -- every call must check for it first (0.5.1: resizing Options called it bare and errored).
    for _, file in ipairs({ "AzerothRoute_Options/UI/Options.lua", "AzerothRoute/UI/Picker.lua" }) do
        local n = 0
        for line in ((read(ROOT .. "/" .. file) or "") .. "\n"):gmatch("([^\n]*)\n") do
            n = n + 1
            if line:find("PlaceThanks()", 1, true) and not line:find("if [%w%.%(%)\", ]*PlaceThanks[\"%)]* then") then
                fail(string.format("%s:%d calls PlaceThanks without checking it exists", file, n))
            end
        end
    end
    local wn = read(ROOT .. "/AzerothRoute/UI/WhatsNew.lua") or ""
    -- Only AzerothRoute's releases: every version the card lists has its CHANGELOG.md entry.
    local changelog = read("CHANGELOG.md") or ""
    for v in wn:gmatch('version = "([^"]+)"') do
        if not changelog:find("## [" .. v .. "]", 1, true) then fail("What's new lists a release AzerothRoute never had: " .. v) end
    end
    print("community: checked")
end

-- 10. Talent trees: every talent of the class drawn at its row and column, with its plan rank
do
    local TV = ns.UI and ns.UI.TalentsSection
    local data = ns.Talents and ns.Talents.Data("PALADIN")
    if not (TV and TV.DrawTree and data) then fail("no talent tree view") else
        local before = #M.frames
        local parent = CreateFrame("Frame")
        local h = TV.DrawTree(parent, 0, 0, 600, data.builds[1], nil)
        local nodes = 0
        for _ in pairs(data.nodes) do nodes = nodes + 1 end
        local made, withTip, ranked = 0, 0, 0
        for i = before + 1, #M.frames do
            local fr = M.frames[i]
            if fr._kind == "Frame" and fr._scripts.OnEnter and fr.Icon then
                made = made + 1
                if fr.psPlan and fr.psPlan > 0 then ranked = ranked + 1 end
                local ok = pcall(fr._scripts.OnEnter, fr)
                if ok then withTip = withTip + 1 end
            end
        end
        if not (h and h > 0) then fail("tree has no height") end
        if made ~= nodes then fail(string.format("tree drew %d talents of %d", made, nodes)) end
        if withTip ~= made then fail("a talent tooltip failed") end
        if ranked == 0 then fail("no talent carries the plan's ranks") end
        print(string.format("tree: %d talents, %d in the plan", made, ranked))
    end
end

-- 11. Talent trees from the game's own tree (C_Traits): positions, learned ranks, arrows
do
    local TV = ns.UI and ns.UI.TalentsSection
    local T = ns.Talents
    local data = T and T.Data("PALADIN")
    if TV and TV.TreeLayout and data then
        local pick
        for _, candidate in ipairs(data.builds[1].picks) do
            if data.nodes[candidate.node].spec == 1 then pick = candidate break end
        end
        local build = { data = data, picks = { assert(pick) } }
        -- A live tree: the plan's first pick node, one talent the plan never names, in three
        -- trees 3000 apart; rows by posY, an arrow from the first to the second.
        local p1 = data.nodes[build.picks[1].node]
        local live = {
            [9001] = { x = 1000, y = 1000, spell = p1.spell, max = p1.max, rank = 2, edge = 9002 },
            [9002] = { x = 1600, y = 1600, spell = 4242, max = 1, rank = 0 },
            [9003] = { x = 4000, y = 1000, spell = 4343, max = 3, rank = 0 },
            [9004] = { x = 7000, y = 2200, spell = 4444, max = 2, rank = 0 },
        }
        rawset(_G, "C_Traits", {
            GetTreeNodes = function() return { 9001, 9002, 9003, 9004 } end,
            GetNodeInfo = function(_, id)
                local n = live[id]
                return { ID = id, posX = n.x, posY = n.y, maxRanks = n.max, activeRank = n.rank, isVisible = true,
                    entryIDs = { id * 10 }, visibleEdges = n.edge and { { targetNode = n.edge } } or {} }
            end,
            GetEntryInfo = function(_, e) return { definitionID = e } end,
            GetDefinitionInfo = function(d) local n = live[d / 10] return { spellID = n.spell } end,
        })
        T.Client.ConfigID = function() return 7 end
        rawset(_G, "C_Spell", { GetSpellName = function(id) return "Talent " .. id end, GetSpellTexture = function() return 1 end })
        local valid = { map = { [build.picks[1].node] = 9001 } }
        local lay, source = TV.TreeLayout(build, { valid = valid }, true)
        if source ~= "live" then fail("tree did not read the game's tree: " .. tostring(source)) else
            local byKey = {}
            for _, n in ipairs(lay.nodes) do byKey[n.key] = n end
            if #lay.nodes ~= 4 then fail("live tree has " .. #lay.nodes .. " talents, not 4") end
            if byKey[9001].tree ~= 1 or byKey[9003].tree ~= 2 or byKey[9004].tree ~= 3 then fail("live tree split wrong") end
            if byKey[9001].row ~= 1 or byKey[9002].row ~= 2 or byKey[9004].row ~= 3 then fail("live tree rows wrong") end
            if byKey[9002].col ~= 2 then fail("live tree columns wrong") end
            if (byKey[9001].planned or 0) < 1 or byKey[9001].have ~= 2 then fail("plan or learned ranks not on the live talent") end
            if (byKey[9002].planned or 0) ~= 0 then fail("a talent the plan never names carries plan ranks") end
            if #lay.edges ~= 1 then fail("live arrows not read") end
            print("live tree: checked")
        end
        -- Forever's frame: each talent's spec column is its node group (GetGroupDisplayInfoByTreeID by
        -- orderIndex), positions are small pixel-like steps, a tier can stand empty, and two trees can
        -- share an X band. The plan names a talent the live tree no longer has: the tree is still the game's.
        local other
        for _, candidate in ipairs(data.builds[1].picks) do
            if candidate.node ~= pick.node then other = candidate break end
        end
        local fb = { data = data, picks = { pick, assert(other) } }
        local forever = {
            [9101] = { x = 100, y = 100, g = 101, spell = p1.spell, max = p1.max, rank = 2, edge = 9103 },
            [9102] = { x = 160, y = 160, g = 101, spell = 4242, max = 1, rank = 0 },
            [9103] = { x = 100, y = 340, g = 101, spell = 4343, max = 3, rank = 0 },
            [9201] = { x = 130, y = 100, g = 102, spell = 4444, max = 2, rank = 0 },
            [9301] = { x = 500, y = 100, g = 103, spell = 4545, max = 5, rank = 0 },
            [9302] = { x = 560, y = 220, g = 103, spell = 4646, max = 1, rank = 0 },
            [9399] = { x = 9000, y = 9000, g = 103, spell = 4747, max = 1, rank = 0, hidden = true },
        }
        local before = rawget(_G, "C_Traits")
        rawset(_G, "C_Traits", {
            GetTreeNodes = function() return { 9101, 9102, 9103, 9201, 9301, 9302, 9399 } end,
            GetNodeInfo = function(_, id)
                local n = forever[id]
                return { ID = id, posX = n.x, posY = n.y, maxRanks = n.max, activeRank = n.rank, isVisible = not n.hidden,
                    groupIDs = { n.g }, entryIDs = { id * 10 }, visibleEdges = n.edge and { { targetNode = n.edge } } or {} }
            end,
            GetEntryInfo = function(_, e) return { definitionID = e } end,
            GetDefinitionInfo = function(d) local n = forever[d / 10] return { spellID = n.spell } end,
            GetConfigInfo = function() return { treeIDs = { data.tree } } end,
            GetGroupDisplayInfoByTreeID = function()
                return { { groupID = 103, orderIndex = 2 }, { groupID = 101, orderIndex = 0 }, { groupID = 102, orderIndex = 1 } }
            end,
        })
        local flay, fsource = TV.TreeLayout(fb, { valid = { map = { [pick.node] = 9101 } } }, true)
        if fsource ~= "live" then fail("Forever's tree fell back to the snapshot: " .. tostring(TV.treeWhy)) else
            local at = {}
            for _, n in ipairs(flay.nodes) do at[n.key] = n end
            local function place(key, tree, row, col)
                local n = at[key]
                if not (n and n.tree == tree and n.row == row and n.col == col) then
                    fail(string.format("Forever talent %d at %s/%s/%s, not %d/%d/%d", key, tostring(n and n.tree),
                        tostring(n and n.row), tostring(n and n.col), tree, row, col))
                end
            end
            place(9101, 1, 1, 1) place(9102, 1, 2, 2) place(9103, 1, 5, 1)
            place(9201, 2, 1, 1) place(9301, 3, 1, 1) place(9302, 3, 3, 2)
            if at[9399] then fail("a hidden Forever node is drawn") end
            if flay.rows ~= 5 then fail("Forever's empty tier is not kept: " .. tostring(flay.rows) .. " rows") end
            if at[9101].have ~= 2 or (at[9101].planned or 0) < 1 then fail("Forever's learned or planned ranks lost") end
            if #(flay.missing or {}) ~= 1 then fail("the plan's talent missing from the live tree is not reported") end
            print("forever tree: checked")
        end
        rawset(_G, "C_Traits", before)
    end
    local thanksShell = ns.Widgets.Shell("AzerothRouteNoThanksProbe", { title = "Probe" })
    ns.UI.Thanks.HeaderLink(thanksShell)
    if rawget(thanksShell, "ThanksLink") or rawget(thanksShell, "PlaceThanks") then
        fail("the special-thanks line is still on")
    end
end

-- The three headings must agree with every supported class's plan even when the game's
-- X positions put multiple specializations in the same band (as in the Hunter preview).
do
    local TV = ns.UI.TalentsSection
    local traits, unitClass = rawget(_G, "C_Traits"), rawget(_G, "UnitClass")
    local function noop() end
    local fixture = { L = ns.L, RegisterDefaults = noop, OnLogin = noop, RegisterCommand = noop }
    -- The real registry keeps only the player's class when UnitClass can identify it.
    rawset(_G, "UnitClass", noop)
    for _, file in ipairs({ "Talents.lua", "Builds.lua", "Sources.lua", "IcyVeins.lua", "GameTree.lua" }) do
        assert(loadfile(ROOT .. "/AzerothRoute/Talents/" .. file))("AzerothRoute", fixture)
    end
    rawset(_G, "UnitClass", unitClass)
    -- The trees are the installed game's (tools/gamedata's GameTree.lua), and every plan's talents moved onto them.
    for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local data = assert(fixture.Talents.Data(class), class)
        if not data.gameBuild then fail(class .. " still draws the snapshot's tree, not the game's") end
        for _, build in ipairs(data.builds) do
            for _, p in ipairs(build.picks) do
                if not data.nodes[p.node] then fail(class .. " " .. build.key .. " pick " .. tostring(p.node) .. " is not on the game's tree") break end
            end
        end
        for letter, id in pairs(data.calc or {}) do
            if not data.nodes[id] then fail(class .. " calculator letter " .. letter .. " names no talent of the game's tree") break end
        end
    end
    local paladin = fixture.Talents.Data("PALADIN")
    local conviction = paladin.nodes[105703]
    if not (conviction and conviction.spec == 3 and conviction.row == 2 and conviction.col == 2 and conviction.max == 3) then
        fail("Paladin's Conviction is not where the game has it (Retribution, tier 2, column 2, 3 ranks)")
    end
    for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local data = assert(fixture.Talents.Data(class), class)
        local ids, map, nodes = {}, {}, {}
        for id in pairs(data.nodes) do
            ids[#ids + 1], map[id], nodes[id] = id, id, { active = 1 }
        end
        rawset(_G, "C_Traits", {
            GetTreeNodes = function() return ids end,
            GetNodeInfo = function(_, id)
                local n = data.nodes[id]
                -- Overlap two branches, and let the third's internal gaps define both cuts.
                local x = n.spec == 3 and 10000 + n.col * 900 or n.col * 300
                return { ID = id, posX = x, posY = n.row * 600, maxRanks = n.max, activeRank = 1 }
            end,
        })
        local context = { valid = { map = map }, live = { nodes = nodes } }
        for _, build in ipairs(data.builds) do
            local mine = build == data.builds[1]
            local layout, source = TV.TreeLayout(build, context, mine)
            local points = {}
            for i = 1, 3 do points[i] = layout.trees[i].points end
            local split = table.concat(points, "/")
            if source ~= "snapshot" or split ~= build.split then
                fail(class .. " " .. build.key .. " tree: " .. split .. " from " .. source .. ", expected " .. build.split .. " from snapshot")
            end
            local ranks, seen = {}, {}
            for _, pick in ipairs(build.picks) do ranks[pick.node] = pick.rank end
            for _, tile in ipairs(layout.nodes) do
                local n = data.nodes[tile.key]
                if n and tile.tree == n.spec and tile.col == n.col
                    and tile.planned == (ranks[tile.key] or 0) and tile.have == (mine and 1 or nil) then
                    seen[tile.key] = true
                end
            end
            for _, id in ipairs(ids) do
                if not seen[id] then fail(class .. " " .. build.key .. " misplaced talent or lost learned rank: " .. id) break end
            end
        end
        rawset(_G, "C_Traits", nil)
        local layout = TV.TreeLayout(data.builds[1], context, true)
        local slots = {}
        for _, tile in ipairs(layout.nodes) do
            local slot = string.format("%d/%d/%d", tile.tree, tile.row, tile.col)
            if slots[slot] then fail(class .. " snapshot has overlapping talents at " .. slot) break end
            slots[slot] = true
        end
    end
    -- Every class's tree as Forever's frame gives it: spec columns as node groups, pixel-like steps,
    -- overlapping X bands and a little jitter. Each talent lands on its tier and column, and every
    -- plan's talents are either on the tree or reported missing.
    for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local data = assert(fixture.Talents.Data(class), class)
        local ids, map, taken, nodes = {}, {}, {}, {}
        local sorted = {}
        for id in pairs(data.nodes) do sorted[#sorted + 1] = id end
        table.sort(sorted)
        -- The live tree holds one talent per slot (a newer talent sharing an old slot stays off it).
        for _, id in ipairs(sorted) do
            local n = data.nodes[id]
            local slot = n.spec .. "/" .. n.row .. "/" .. n.col
            if not taken[slot] then
                taken[slot] = id
                ids[#ids + 1], map[id], nodes[id] = id, id, { active = 1 }
            end
        end
        local minRow = math.huge
        for _, id in ipairs(ids) do minRow = math.min(minRow, data.nodes[id].row) end
        rawset(_G, "C_Traits", {
            GetTreeNodes = function() return ids end,
            GetNodeInfo = function(_, id)
                local n = data.nodes[id]
                local jitter = (id % 3) - 1
                return { ID = id, posX = (n.spec - 1) * 50 + n.col * 60 + jitter, posY = n.row * 60 - jitter,
                    maxRanks = n.max, activeRank = 1, isVisible = true, groupIDs = { 700 + n.spec } }
            end,
            GetConfigInfo = function() return { treeIDs = { data.tree } } end,
            GetGroupDisplayInfoByTreeID = function()
                return { { groupID = 702, orderIndex = 1 }, { groupID = 701, orderIndex = 0 }, { groupID = 703, orderIndex = 2 } }
            end,
        })
        local context = { valid = { map = map }, live = { nodes = nodes } }
        for _, build in ipairs(data.builds) do
            local layout, source = TV.TreeLayout(build, context, true)
            if source ~= "live" then
                fail(class .. " " .. build.key .. ": Forever's tree fell back to the snapshot: " .. tostring(TV.treeWhy))
                break
            end
            local at, missing = {}, {}
            for _, tile in ipairs(layout.nodes) do at[tile.key] = tile end
            for _, id in ipairs(layout.missing or {}) do missing[id] = true end
            for _, id in ipairs(ids) do
                local n, tile = data.nodes[id], at[id]
                if not (tile and tile.tree == n.spec and tile.row == n.row - minRow + 1 and tile.col == n.col) then
                    fail(class .. " talent " .. id .. " off its tier or column on Forever's tree")
                    break
                end
            end
            for _, pick in ipairs(build.picks) do
                if not (at[pick.node] or missing[pick.node]) then
                    fail(class .. " " .. build.key .. " pick " .. pick.node .. " neither drawn nor reported missing")
                    break
                end
            end
        end
    end
    rawset(_G, "C_Traits", traits)
    print("tree: branch layout checked for all nine classes")
end

-- 12. Talent plans imported from an Icy Veins calculator link pasted in the game: the link's exact
-- order, refusals that save nothing, saved per character, a tab of their own, removed again.
do
    local T = ns.Talents
    local I = T and T.Import
    local data = T and T.Data("PALADIN")
    local UIT = ns.UI and ns.UI.TalentsSection
    if not (I and data and data.calc) then fail("talent import missing") else
        local holy = T.BuildByKey(data, "holy")
        local letterOf = {}
        for letter, id in pairs(data.calc) do letterOf[id] = letter end
        local code = {}
        for i, p in ipairs(holy.picks) do code[i] = letterOf[p.node] or "?" end
        local link = "https://www.icy-veins.com/wow-forever/paladin-talent-calculator#tc-" .. table.concat(code) .. "~70755-d1899b7d"
        -- S1: the link's order, pick by pick.
        local plan, why = I.Decode(data, link)
        if not plan then fail("decode refused the Holy plan's link: " .. tostring(why)) else
            if #plan.picks ~= #holy.picks or plan.spec ~= holy.spec or plan.split ~= holy.split then fail("decoded plan differs from the Holy plan") end
            for i, p in ipairs(plan.picks) do
                if p.node ~= holy.picks[i].node or p.rank ~= holy.picks[i].rank or p.order ~= i then fail("decoded pick " .. i .. " out of order") break end
            end
        end
        local partial = I.Decode(data, "tc-" .. table.concat(code, "", 1, 5))
        if not (partial and #partial.picks == 5) then fail("a link with 5 points did not give 5 picks") end
        -- S4: refusals, each with its reason and a sentence.
        local unused
        for c in ("ZYXWVUTSR"):gmatch(".") do if not data.calc[c] then unused = c break end end
        local single
        for letter, id in pairs(data.calc) do if data.nodes[id].max == 1 then single = letter break end end
        local cases = {
            { "", "empty" },
            { "https://www.icy-veins.com/wow-forever/mage-talent-calculator#tc-00", "class" },
            { "tc-" .. tostring(unused), "letter" },
            { "tc-" .. single .. single, "rank" },
            { "tc-" .. table.concat(code) .. code[#code], "points" },
        }
        for _, case in ipairs(cases) do
            local p, reason, a, b = I.Decode(data, case[1])
            if p or reason ~= case[2] then fail(string.format("decode %q: expected %s, got %s", case[1]:sub(1, 40), case[2], tostring(reason))) end
            local text = I.Message(reason, a, b)
            if type(text) ~= "string" or text == "" then fail("no message for " .. case[2]) end
        end
        if not I.Message("class", "MAGE", "PALADIN"):find("Paladin", 1, true) and not I.Message("class", "MAGE", "PALADIN"):find("PALADIN", 1, true) then fail("class refusal does not name the class") end
        local before = #I.List()
        if I.Add("tc-" .. single .. single, "x") then fail("a refused link was saved") end
        if #I.List() ~= before then fail("a refused link changed the saved imports") end
        -- S2: saved per character, named, kept across a reload of the plans.
        local b = I.Add(link, "  My holy  ")
        if not (b and b.imported and b.specName == "My holy" and #b.picks == 51) then fail("import did not add a named plan") else
            local key = b.key
            local saved = AzerothRouteCharData and AzerothRouteCharData.talents and AzerothRouteCharData.talents.imports
            if not (saved and saved[#saved].link == link and saved[#saved].name == "My holy") then fail("import not saved on the character") end
            if #data.builds ~= 4 then fail("imported plan not listed after the class's 3") end
            -- An update reloads the class's plans: the import comes back at the next refresh.
            local base = {}
            for _, x in ipairs(data.builds) do if not x.imported then base[#base + 1] = x end end
            data.builds = base
            T.Refresh()
            if not T.BuildByKey(data, key) then fail("imported plan lost after the plans reloaded") end
            -- S3: followed like any plan, with its own tab.
            T.Choose(key)
            if T.ActiveBuild(data) ~= T.BuildByKey(data, key) then fail("imported plan cannot be followed") end
            if UIT then
                local nav = UIT.Nav()
                local keys = {}
                for _, n in ipairs(nav) do keys[n.key] = n.label end
                if keys[key] ~= "My holy" then fail("imported plan has no tab") end
                if not (keys.holy and keys.protection and keys.retribution) then fail("spec tabs not keyed by plan") end
                -- Import a plan is not a page of its own: it opens in the plan's header (S2).
                if keys.import then fail("Import a plan is still a tab of its own") end
            end
            -- The view: the plan's header opens the import card, a bad link shows its reason in it,
            -- the imported plan's header has Remove.
            if UIT then
                if not UIT.Shown then fail("no view state") end
                UIT.Build(CreateFrame("Frame"), nil)
                UIT.SetTab("holy"); UIT.Render()
                if UIT.Shown().importOpen then fail("the import card is open before it is asked for") end
                UIT.SetImport(true); UIT.Render()
                if not (UIT.Shown().importOpen and UIT.Shown().spec == "Holy") then fail("Import a plan does not open over the plan shown") end
                local nb, reason = UIT.ImportFromBoxes("tc-" .. single .. single, "")
                if nb or reason ~= "rank" or not UIT.Shown().importError or not UIT.Shown().importOpen then fail("view import did not show the refusal") end
                UIT.SetImport(false); UIT.Render()
                if UIT.Shown().importOpen or UIT.Shown().importError then fail("closing the import card kept it or its error") end
                -- An old Import tab (a saved choice) opens the card on the followed plan.
                UIT.SetTab("import"); UIT.Render()
                if not (UIT.Shown().importOpen and UIT.Shown().spec) then fail("the old Import tab does not open the import card") end
                UIT.SetImport(false); UIT.Render()
                UIT.SetTab(key); UIT.Render()
                if not (UIT.Shown().spec == "My holy" and UIT.Shown().removable) then fail("imported plan page has no Remove") end
                -- The steps: a sidebar that collapses (by default) so the trees get the width; remembered.
                local db = ns.DB()
                db.talentSteps = nil
                UIT.Render()
                local closedW = UIT.Shown().bodyWidth
                if UIT.Shown().stepsOpen ~= false then fail("the steps sidebar is not collapsed by default") end
                if UIT.rows[1] and UIT.rows[1]:IsShown() then fail("collapsed steps still show their rows") end
                UIT.SetSteps(true); UIT.Render()
                if not (UIT.Shown().stepsOpen and db.talentSteps == true) then fail("opening the steps is not remembered") end
                if not (UIT.rows[1] and UIT.rows[1]:IsShown() and UIT.Shown().rows == 51) then fail("open steps do not list the plan's picks") end
                if not (closedW and UIT.Shown().bodyWidth and closedW > UIT.Shown().bodyWidth) then fail("collapsing the steps does not give the trees more width") end
                UIT.SetSteps(false); UIT.Render()
                if UIT.Shown().stepsOpen or db.talentSteps ~= false then fail("closing the steps is not remembered") end
                -- One About this plan section: notes and source together, no one-line Source section.
                if not UIT.Shown().about then fail("no About this plan section") end
                if UIT.Shown().heads and UIT.Shown().heads.Source then fail("Source is still a section of its own") end
            end
            -- Removed: gone from the list and the saved imports, back to following the spec.
            if not I.Remove(key) then fail("remove did not find the plan") end
            if T.BuildByKey(data, key) or #I.List() ~= before then fail("removed plan still there") end
            if T.Choice() ~= "auto" then fail("removing the followed plan left it chosen") end
        end
        print("talent import: checked")
    end
end

-- 13. The talent point card: on a level-up with a point waiting, a card names the plan's next talent
-- with Apply and View plan; the setting turns it off; nothing shows with no point to spend.
do
    local T = ns.Talents
    local TT = T and T.Toast
    local data = T and T.Data("PALADIN")
    if not (TT and data) then fail("no talent point card") else
        local build = T.BuildByKey(data, "holy")
        local valid = { names = {}, map = {}, back = {}, ok = true, missing = {} }
        local function state(unspent, status)
            local s = { status = status, unspent = unspent, next = build.picks[4], done = 3, total = #build.picks }
            return { data = data, build = build, valid = valid, state = s, staged = s }
        end
        local c = state(2, "behind")
        ns.Set("talents.toast", true)
        if not TT.Notify(c) then fail("card did not show for 2 waiting points") end
        local f = TT.frame
        if not (f and f:IsShown()) then fail("card frame not shown") else
            local want = T.PickText(data, build.picks[4], valid)
            if not (f.Text:GetText() or ""):find(want, 1, true) then fail("card does not name the next talent: " .. tostring(f.Text:GetText())) end
            if not (f.Title:GetText() or ""):find("2", 1, true) then fail("card does not count the waiting points") end
            local applied, shown = 0, 0
            local run, show = T.Apply.Run, T.Show
            T.Apply.Run = function() applied = applied + 1 return 2 end
            T.Show = function() shown = shown + 1 end
            f.Apply:Click()
            f.View:Click()
            T.Apply.Run, T.Show = run, show
            if applied ~= 1 then fail("card's Apply did not apply the plan") end
            if shown ~= 1 then fail("card's View plan did not open the plan") end
            if f:IsShown() then fail("card stayed open after View plan") end
        end
        TT.Hide()
        if TT.Notify(state(0, "onplan")) then fail("card showed with no point to spend") end
        ns.Set("talents.toast", false)
        if TT.Notify(c) then fail("card showed with the setting off") end
        ns.Set("talents.toast", true)
        print("talent card: checked")
    end
end

-- 14. Leveling pace: time to the level cap from the XP left and the rate (the tracker's, else the
-- levels already played), every finished level as a bar, and a page that says when the tracker is off.
do
    local P = ns.UI and ns.UI.Pace
    if not (P and P.Estimate and P.Levels) then fail("no leveling pace page") else
        local levelXP = { [20] = 500, [21] = 2000, [22] = 3000 }
        local splits = { [18] = { seconds = 1800, xp = 3000, kills = 10, quests = 4 }, [19] = { seconds = 1800, xp = 3000, kills = 8, quests = 5, partial = true } }
        local st = { level = 20, remaining = 1000, rate = 6000, maxed = false, splits = splits }
        local e = P.Estimate(st, levelXP, 23)
        if not (e and e.xp == 6000 and math.abs(e.seconds - 3600) < 1e-6 and e.rate == 6000) then fail("time to the cap: " .. tostring(e and e.xp) .. " XP, " .. tostring(e and e.seconds) .. " s") end
        st.rate = 0
        e = P.Estimate(st, levelXP, 23)
        if not (e and e.fromSplits and e.rate == 6000 and math.abs(e.seconds - 3600) < 1e-6) then fail("time to the cap without a live rate should use the levels played") end
        if P.Estimate({ level = 20, remaining = 1000, rate = 0, splits = {} }, levelXP, 23) then fail("an estimate with no rate at all") end
        local maxed = P.Estimate({ level = 23, maxed = true, rate = 0, splits = splits }, levelXP, 23)
        if not (maxed and maxed.maxed and maxed.seconds == 0) then fail("at the cap the estimate is not done") end
        local lv = P.Levels(splits)
        if not (#lv == 2 and lv[1].level == 18 and lv[2].level == 19 and lv[2].partial and lv.total == 3600 and lv.longest == 1800) then fail("level bars wrong") end
        -- The page, with the tracker's numbers and with the tracker off.
        local QoL = ns.QoL
        local get = QoL.GetXPStats
        QoL.GetXPStats = function() return { level = 20, xp = 100, xpMax = 1100, remaining = 1000, percent = 9.1, rate = 6000, maxed = false, timeToLevel = 600, rested = 0, splits = splits } end
        P.Build(CreateFrame("Frame"), nil)
        P.Render()
        local sh = P.Shown()
        if not (sh.bars == 2 and sh.tiles == 3 and sh.toCap and not sh.off) then fail(string.format("pace page: %s bars, %s tiles", tostring(sh.bars), tostring(sh.tiles))) end
        QoL.GetXPStats = function() return nil end
        P.Render()
        if not P.Shown().off then fail("pace page does not say the tracker is off") end
        QoL.GetXPStats = get
        print("pace: checked")
    end
end

-- 15. Racing your best: every character's level times kept for the account, each level compared with
-- the fastest other character's (partly measured levels never count), and the page showing it.
do
    local P = ns.UI and ns.UI.Pace
    if not (P and P.Compare and P.Record) then fail("no comparison with your best character") else
        local store = { chars = {
            ["Thrall-Forever"] = { name = "Thrall", class = "SHAMAN", splits = { [10] = { seconds = 1200 }, [11] = { seconds = 1500 }, [12] = { seconds = 900, partial = true } } },
            ["Jaina-Forever"] = { name = "Jaina", class = "MAGE", splits = { [10] = { seconds = 1000 }, [11] = { seconds = 1800 } } },
            ["Me-Forever"] = { name = "Me", class = "PALADIN", splits = { [10] = { seconds = 1 } } },
        } }
        local mine = { [10] = { seconds = 1100 }, [11] = { seconds = 1400 }, [12] = { seconds = 1000 }, [13] = { seconds = 500, partial = true } }
        local cmp = P.Compare(mine, store, "Me-Forever")
        local b10, b11 = cmp.levels[10], cmp.levels[11]
        if not (b10 and b10.name == "Jaina" and b10.best == 1000 and b10.delta == 100) then fail("level 10 not against Jaina's 1000 s") end
        if not (b11 and b11.name == "Thrall" and b11.best == 1500 and b11.delta == -100) then fail("level 11 not against Thrall's 1500 s") end
        if cmp.levels[12] then fail("a partly measured best counted") end
        if cmp.levels[13] then fail("a partly measured level of mine counted") end
        if not (cmp.n == 2 and cmp.delta == 0) then fail(string.format("total against the best: %s levels, %s s", tostring(cmp.n), tostring(cmp.delta))) end
        if next(P.Compare(mine, { chars = {} }, "Me-Forever").levels) then fail("a comparison with no other character") end
        -- Recording this character into the account store.
        local db = ns.DB()
        db.pace = nil
        local Alts = ns.Alts
        local key = Alts and Alts.Key and Alts.Key()
        if not P.Record({ level = 14, splits = mine }) then fail("level times not recorded") end
        local rec = db.pace and db.pace.chars and key and db.pace.chars[key]
        if not (rec and rec.splits[10].seconds == 1100 and rec.splits[13].partial and rec.class) then fail("recorded entry wrong for " .. tostring(key)) end
        -- The page marks levels against the best.
        db.pace.chars["Jaina-Forever"] = store.chars["Jaina-Forever"]
        local QoL = ns.QoL
        local get = QoL.GetXPStats
        QoL.GetXPStats = function() return { level = 14, xp = 0, xpMax = 1000, remaining = 1000, rate = 5000, maxed = false, timeToLevel = 720, rested = 0, splits = mine } end
        P.Render()
        local sh = P.Shown()
        if not (sh.compared == 2 and sh.versus) then fail("pace page does not compare levels with your best: " .. tostring(sh.compared)) end
        QoL.GetXPStats = get
        db.pace = nil
        print("pace vs best: checked")
    end
end

-- 16. The milestone card: every 10 levels (20 to 60) a card sums up the last ten levels (time, kills,
-- quests, deaths) against your best other character's same ten; deaths are counted per level.
do
    local Ms = ns.UI and ns.UI.Milestone
    if not (Ms and Ms.Summary and Ms.Best and Ms.Notify) then fail("no milestone card") else
        -- Deaths at this level, from the game's PLAYER_DEAD.
        local xp = ns.QoL.State().xp
        local before = xp and xp.levelDeaths or 0
        fire("PLAYER_DEAD")
        xp = ns.QoL.State().xp
        if not (xp and (xp.levelDeaths or 0) == before + 1) then fail("a death was not counted at this level") end
        local mine = {}
        for l = 20, 29 do mine[l] = { seconds = 600, kills = 40, quests = 10, deaths = (l == 25) and 2 or 0 } end
        local sum = Ms.Summary(mine, 20, 30)
        if not (sum.seconds == 6000 and sum.kills == 400 and sum.quests == 100 and sum.deaths == 2 and sum.levels == 10 and sum.complete) then fail("milestone sums wrong") end
        mine[22] = nil
        sum = Ms.Summary(mine, 20, 30)
        if sum.complete or sum.levels ~= 9 then fail("a missing level should make the ten partly measured") end
        mine[22] = { seconds = 600, kills = 40, quests = 10, deaths = 0 }
        local store = { chars = {
            ["Jaina-Forever"] = { name = "Jaina", splits = {} },
            ["Thrall-Forever"] = { name = "Thrall", splits = {} },
            ["Me-Forever"] = { name = "Me", splits = {} },
        } }
        for l = 20, 29 do
            store.chars["Jaina-Forever"].splits[l] = { seconds = 500 }
            store.chars["Thrall-Forever"].splits[l] = { seconds = 400, partial = (l == 21) or nil }
            store.chars["Me-Forever"].splits[l] = { seconds = 1 }
        end
        local best = Ms.Best(store, "Me-Forever", 20, 30)
        if not (best and best.name == "Jaina" and best.seconds == 5000) then fail("best ten levels not Jaina's 5000 s (Thrall's has a partial level)") end
        if Ms.Best({ chars = {} }, "Me-Forever", 20, 30) then fail("a best with no other character") end
        -- The card: at 30, not at 25, not with the setting off.
        ns.Set("qol.milestoneCard", true)
        local stats = { level = 30, splits = mine }
        if not Ms.Notify(30, stats) then fail("no card at level 30") end
        local f = Ms.frame
        if not (f and f:IsShown() and (f.Title:GetText() or ""):find("30", 1, true)) then fail("milestone card not shown for 30") end
        if not (f.Text:GetText() or ""):find("2", 1, true) then fail("milestone card does not count the deaths") end
        Ms.Hide()
        if Ms.Notify(25, stats) then fail("a card at level 25") end
        ns.Set("qol.milestoneCard", false)
        if Ms.Notify(30, stats) then fail("a card with the setting off") end
        ns.Set("qol.milestoneCard", true)
        -- At 60: the whole measured run.
        local run = {}
        for l = 10, 59 do run[l] = { seconds = 100, kills = 1, quests = 1, deaths = 0 } end
        if not Ms.Notify(60, { level = 60, splits = run }) then fail("no card at 60") end
        if not (Ms.frame.Title:GetText() or ""):find("60", 1, true) then fail("no level 60 card") end
        Ms.Hide()
        print("milestone: checked")
    end
end

-- 16b. Cards shown together stand in a column at the top of the screen: the first shown on top, the next
-- under it, and one that closes lets the one under it move up (level 30 with a talent point waiting showed
-- the milestone card and the talent card one over the other).
do
    local Ms, T, Cards = ns.UI and ns.UI.Milestone, ns.Talents, ns.UI and ns.UI.Cards
    local TT = T and T.Toast
    local data = T and T.Data and T.Data("PALADIN")
    if not (Ms and TT and Cards and data) then fail("no card column (UI.Cards)") else
        local build = T.BuildByKey(data, "holy")
        local s = { status = "behind", unspent = 1, next = build.picks[4], done = 3, total = #build.picks }
        local talent = { data = data, build = build, valid = { names = {}, map = {}, back = {}, ok = true, missing = {} }, state = s, staged = s }
        local splits = {}
        for l = 20, 29 do splits[l] = { seconds = 600, kills = 40, quests = 10, deaths = 0 } end
        local level = { level = 30, splits = splits }
        local function spy(f)
            f.SetPoint = function(self, point, rel, relPoint, x, y) self.psAt = { point, rel, relPoint, x, y } end
        end
        local function under(f, other)
            local at = f.psAt
            return at and at[1] == "TOP" and at[2] == other and at[3] == "BOTTOM"
        end
        local function onTop(f)
            local at = f.psAt
            return at and at[1] == "TOP" and at[2] == UIParent and at[3] == "TOP"
        end
        ns.Set("qol.milestoneCard", true)
        ns.Set("talents.toast", true)
        Ms.Notify(30, level)
        TT.Notify(talent)
        spy(Ms.frame)
        spy(TT.frame)
        Ms.Hide()
        TT.Hide()
        Ms.Notify(30, level)
        TT.Notify(talent)
        if not onTop(Ms.frame) then fail("the first card shown is not at the top") end
        if not under(TT.frame, Ms.frame) then fail("the talent card does not stand under the milestone card") end
        Ms.Hide()
        if not onTop(TT.frame) then fail("the talent card did not move up when the milestone card closed") end
        Ms.Notify(30, level)
        if not under(Ms.frame, TT.frame) then fail("a card shown second does not stand under the first") end
        TT.Hide()
        if not onTop(Ms.frame) then fail("the milestone card did not move up when the talent card closed") end
        Ms.Hide()
        print("card column: checked")
    end
end

-- 17. Self-found: a self-found character (C_PlayerInfo.IsSelfFoundActive) gets no auction house buys
-- (card, reminder, list), whatever the setting; anyone else follows qol.auctionBuys.
do
    local AB, Mat = ns.AuctionBuys, ns.Materials
    if not (AB and AB.On and Mat and Mat.SelfFound) then fail("no auction house buys module") else
        local PI = rawget(_G, "C_PlayerInfo")
        local saved = PI and rawget(PI, "IsSelfFoundActive")
        if not PI then PI = {} rawset(_G, "C_PlayerInfo", PI) end
        local selfFound = false
        rawset(PI, "IsSelfFoundActive", function() return selfFound end)
        ns.Set("qol.auctionBuys", true)
        if not AB.On() then fail("auction house buys off for a character who can trade") end
        selfFound = true
        if AB.On() then fail("auction house buys offered to a self-found character") end
        local list = AB.List("all")
        if list and #list > 0 then fail("a self-found character got auction house items") end
        selfFound = false
        ns.Set("qol.auctionBuys", false)
        if AB.On() then fail("auction house buys on with the setting off") end
        ns.Set("qol.auctionBuys", true)
        rawset(PI, "IsSelfFoundActive", saved)
        print("self-found: checked")
    end
end

-- 18. Gathering routes: node spawn spots per zone, the kinds that still teach the skill, the zones with
-- most spots, the spots as one closed loop, and the arrow held on each spot in turn.
do
    local G, R = ns.Gather, ns.Routes
    if not (G and G.Spots and R and R.Order and R.KindsFor and R.Candidates and R.Build and R.Advance and R.Start) then fail("no gathering routes") else
        -- Spots of one zone, decoded from the generated data.
        local spots = G.Spots(1440)
        local ok = #spots > 20
        for _, s in ipairs(spots) do if not (s.k and s.x >= 0 and s.x <= 100 and s.y >= 0 and s.y <= 100 and s.f == "e") then ok = false break end end
        if not ok then fail("Ashenvale spots not decoded: " .. #spots) end
        -- The kinds that still teach Mining at 120: ores needing 21-120, none above.
        local kinds = R.KindsFor(186, 120)
        if #kinds == 0 then fail("no ores for Mining 120") end
        for _, k in ipairs(kinds) do
            local kind = G.Kind(k)
            if not (kind.line == 186 and kind.skill <= 120 and kind.skill > 20) then fail("ore " .. kind.name .. " (" .. kind.skill .. ") is not for Mining 120") end
        end
        if #R.KindsFor(182, 0) ~= 0 then fail("herbs for a skill of 0") end
        -- A square's corners, shuffled, come back as its perimeter.
        local pts = { { wx = 0, wy = 0 }, { wx = 100, wy = 100 }, { wx = 100, wy = 0 }, { wx = 0, wy = 100 } }
        local order, len = R.Order(pts)
        if #order ~= 4 or math.abs(len - 400) > 1e-6 then fail("square loop: " .. #order .. " points, " .. tostring(len) .. " yards") end
        -- A grid of 25 points: every point once, no longer than the snake through it plus the way back.
        local grid = {}
        for i = 0, 4 do for j = 0, 4 do grid[#grid + 1] = { wx = i * 50 + (j % 2) * 3, wy = j * 50 } end end
        local go, glen = R.Order(grid)
        local seen = {}
        for _, p in ipairs(go) do seen[p] = true end
        local n = 0
        for _ in pairs(seen) do n = n + 1 end
        if n ~= 25 then fail("grid loop visits " .. n .. " of 25") end
        if glen > 25 * 50 + 300 then fail("grid loop too long: " .. glen) end
        -- Candidates: zones with spots of those kinds, the most first, none far above the level.
        local cands = R.Candidates(186, 120, 25)
        if #cands == 0 then fail("no zone for Mining 120") else
            for i = 2, #cands do if cands[i].count > cands[i - 1].count then fail("zones not by spot count") break end end
            for _, c in ipairs(cands) do
                local lo = ns.Maps and ns.Maps.GetZoneLevels and ns.Maps.GetZoneLevels(c.map)
                if lo and lo > 25 + R.LEVEL_SLACK then fail("zone " .. c.map .. " (level " .. lo .. ") above level 25") end
            end
            -- Every zone offered, for any skill, makes a route.
            for _, case in ipairs({ { 182, 40, 12 }, { 182, 140, 28 }, { 186, 70, 18 }, { 186, 180, 38 }, { 186, 260, 55 }, { 182, 290, 60 } }) do
                for _, c in ipairs(R.Candidates(case[1], case[2], case[3])) do
                    if not R.Build(c.map, c.kinds, case[1]) then fail(string.format("zone %d offered for skill %d makes no route", c.map, case[2])) end
                end
            end
            local route = R.Build(cands[1].map, cands[1].kinds, 186)
            if not (route and #route.points == cands[1].count and route.length > 0) then fail("route not built from the best zone") end
            -- Following: the arrow holds the nearest spot, moves on within reach, and lets go on Stop.
            local held, unheld = {}, 0
            local Nav = ns.Nav
            local hold, unhold = Nav.Hold, Nav.Unhold
            Nav.Hold = function(map, x, y, label) held[#held + 1] = { map = map, x = x, y = y, label = label } end
            Nav.Unhold = function() unheld = unheld + 1 end
            local p1 = route.points[1]
            if R.Advance(route, 1, p1.wx + 5, p1.wy) ~= 2 then fail("not moved on within reach") end
            if R.Advance(route, 1, p1.wx + 500, p1.wy) ~= 1 then fail("moved on while far away") end
            if R.Advance(route, #route.points, route.points[#route.points].wx, route.points[#route.points].wy) ~= 1 then fail("the loop does not wrap") end
            R.Start(route, 1)
            if not (R.Active() == route and #held == 1 and held[1].map == route.map and held[1].label) then fail("start did not hold the first spot") end
            R.Skip()
            if #held ~= 2 or held[2].x ~= route.points[2].x then fail("skip did not hold the next spot") end
            R.Stop()
            if R.Active() or unheld ~= 1 then fail("stop did not let go of the arrow") end
            Nav.Hold, Nav.Unhold = hold, unhold
        end
        print("routes: checked")
    end
end

-- 19. The Gathering routes page: a route per zone for each gathering skill the character has, Start
-- follows one, and the page then shows it with Skip and Stop; no skill, a note saying so.
do
    local RV, R = ns.UI and ns.UI.Routes, ns.Routes
    if not (RV and RV.Build and RV.Render and RV.Shown) then fail("no gathering routes page") else
        local C = ns.Compat
        local rank = C.GetSkillRank
        local Nav = ns.Nav
        local hold, unhold = Nav.Hold, Nav.Unhold
        Nav.Hold, Nav.Unhold = function() end, function() end
        C.GetSkillRank = function(line) if line == 186 then return 180, 225 end return nil end
        RV.Build(CreateFrame("Frame"), nil)
        RV.Render()
        local sh = RV.Shown()
        if not (sh.skills == 1 and sh.rows and sh.rows > 0) then fail(string.format("routes page: %s skills, %s rows", tostring(sh.skills), tostring(sh.rows))) end
        RV.StartRow(1)
        if not R.Active() then fail("Start did not follow the route") end
        RV.Render()
        if not RV.Shown().active then fail("the page does not show the route being followed") end
        RV.StopActive()
        if R.Active() then fail("Stop on the page did not stop the route") end
        C.GetSkillRank = function() return nil end
        RV.Render()
        if not RV.Shown().none then fail("no note for a character without gathering skills") end
        C.GetSkillRank = rank
        Nav.Hold, Nav.Unhold = hold, unhold
        print("routes page: checked")
    end
end

-- 20. The Battle.net look: rounded surfaces (nine-slice art), flat headers with no night band, haze or
-- gold rim (kept), and primary buttons in the theme's accent.
do
    local Theme, W = ns.Theme, ns.Widgets
    local B = Theme and Theme.Battlenet
    if not B then fail("no Battle.net look") else
        for _, name in ipairs({ "round-8", "round-8-ring" }) do
            if not read("tools/art/assets/AzerothRoute/Media/UI/" .. name .. ".tga") then fail("missing art " .. name) end
        end
        local function isRound(tex) return tex and type(tex:GetTexture()) == "string" and tex:GetTexture():find("round%-8") end
        for _, kind in ipairs({ "panel", "button", "dropdown", "tile", "editbox" }) do
            local f = CreateFrame(kind == "button" and "Button" or "Frame", nil, UIParent)
            Theme.Skin(f, kind)
            local d = f.psSkin
            if not (d and isRound(d.bg)) then fail(kind .. " ground is not rounded") end
            if not (d and d.ring and d.ring:IsShown() and isRound(d.ring)) then fail(kind .. " has no rounded edge") end
            if f.psBorder then for i = 1, 4 do if f.psBorder[i]:IsShown() then fail(kind .. " keeps its square border") break end end end
        end
        -- The hub's shell: flat header.
        local shell = W.Shell("AzerothRouteBnetProbe", { rail = true, title = "Probe" })
        if not (shell.Band:GetAlpha() == 0 and shell.Haze:GetAlpha() == 0) then fail("the night band or haze still shows") end
        local rim = rawget(shell, "psRim") or rawget(shell, "Rim")
        if rim and rim:GetAlpha() == 0 then fail("the gold rim is hidden") end
        if not isRound(shell.psSkin and shell.psSkin.bg) then fail("the window is not rounded") end
        -- Primary button: the theme's accent (it follows the scheme and accent the player picks), no lit top line, no edge.
        local p = W.Button(UIParent, "Continue", nil, { primary = true })
        local r, g, b = p.psSkin.bg:GetVertexColor()
        local br, bg2, bb = Theme.Accent()
        if not (math.abs(r - br) < 1e-3 and math.abs(g - bg2) < 1e-3 and math.abs(b - bb) < 1e-3) then fail(string.format("primary button is %.2f,%.2f,%.2f, not the theme's accent", r, g, b)) end
        local hi = rawget(p, "psTopHi")
        if hi and hi:IsShown() then fail("primary button keeps the lit top line") end
        if p.psSkin.ring and p.psSkin.ring:IsShown() then fail("primary button has an edge") end
        print("battle.net look: checked")
    end
end

-- 21. The Battle.net hub: rounded selection blocks (no accent bar) in the side list and the icon rail,
-- and a big blue "Continue guide" button at the foot of the side column that opens the guide window.
do
    local Theme, W = ns.Theme, ns.Widgets
    local B = Theme and Theme.Battlenet
    if not (B and B.Continue) then fail("no Battle.net hub") else
        local function isRound(tex) return tex and type(tex:GetTexture()) == "string" and tex:GetTexture():find("round%-8") end
        local hub = W.Shell("AzerothRouteBnetHub", { rail = true, title = "Hub" })
        W.ShellNav(hub, { { key = "a", label = "Elwynn" }, { key = "b", label = "Westfall" } }, "a", function() end)
        local nb = hub.navButtons[1]
        if not (nb and isRound(nb.Selected)) then fail("side list selection is not a rounded block") end
        if nb and nb.Bar:GetAlpha() ~= 0 then fail("side list keeps the accent bar") end
        -- The hub's rail is a top bar of tabs now (section 22).
        local c = rawget(hub, "Continue")
        if not (c and c.psPrimary) then fail("no Continue guide button on the hub") else
            local shown = 0
            ns.On("SHOW_FRAME", function() shown = shown + 1 end)
            hub:Show()
            c:Click()
            if shown ~= 1 then fail("Continue guide did not open the guide window") end
            if hub:IsShown() then fail("the hub stayed open after Continue guide") end
        end
        local plain = W.Shell("AzerothRouteBnetPlain", { title = "Options" })
        if rawget(plain, "Continue") then fail("a window without the rail got the Continue guide button") end
        -- Settings switches keep the theme's own colours (no fixed blue).
        if B.PRIMARY then fail("a fixed Battle.net blue still overrides the theme") end
        -- Only AzerothRoute's own designs: its look and its three skins offered (section 30), any other saved
        -- choice drawn as its look.
        local choices = Theme.SkinChoices()
        local offered = {}
        for _, c in ipairs(choices) do offered[#offered + 1] = c.value end
        if table.concat(offered, ",") ~= "azeroth,classicwow,marble,terminal" then fail("looks offered: " .. table.concat(offered, ",")) end
        local saved = ns.Get("ui.skin")
        ns.Set("ui.skin", "halo")
        if Theme.SkinId() ~= "azeroth" then fail("a saved retired look is still drawn: " .. tostring(Theme.SkinId())) end
        ns.Set("ui.skin", saved)
        -- The target list: a common mob in the accent gold (not red), elites in quest blue, NPCs green.
        local Bt = ns.QoL and ns.QoL.Buttons
        if not (Bt and Bt.TargetLook) then fail("no target button looks") else
            local _, mob = Bt.TargetLook("kill", "Bristleback Hunter")
            local _, elite = Bt.TargetLook("kill", "Boss", nil, true)
            local _, npc = Bt.TargetLook("talk", "Innkeeper")
            if mob ~= "accent" then fail("a common mob is drawn in " .. tostring(mob) .. ", not the accent gold") end
            if elite ~= "quest" then fail("an elite is drawn in " .. tostring(elite)) end
            if npc ~= "success" then fail("an NPC is drawn in " .. tostring(npc)) end
            local src = read(ROOT .. "/AzerothRoute/QoL/Buttons.lua") or ""
            if src:find('or "danger"\n', 1, true) or src:find('"textDim" or "danger"))', 1, true) then fail("the target list still paints mobs red") end
        end
        print("battle.net hub: checked")
    end
end

-- 22. The hub's top bar: the rail becomes a bar across the top with the logo, the sections as tabs and
-- the search; the side column starts at the top with the list; the header is short.
do
    local Theme, W = ns.Theme, ns.Widgets
    local B = Theme and Theme.Battlenet
    if not (B and B.TOP) then fail("no top bar") else
        local hub = W.Shell("AzerothRouteBnetTop", { rail = true, title = "Hub", scalePath = "ui.menuScale" })
        if hub.psTopBar ~= B.TOP then fail("the hub has no top bar") end
        -- The window's tools in the bar: the search, the menu scale and a close button anyone finds.
        if hub.Search:GetParent() ~= hub.Rail then fail("the hub's search is not in the top bar") end
        if hub.psNavTop ~= 12 then fail("the side list does not start at the top: " .. tostring(hub.psNavTop)) end
        local bc = rawget(hub, "BarClose")
        if not (bc and bc:GetParent() == hub.Rail) then fail("the hub has no close button in the top bar") else
            hub:Show()
            bc:Click()
            if hub:IsShown() then fail("the top bar's close button did not close the hub") end
        end
        if hub.Close:GetAlpha() ~= 0 then fail("the old close button over the map still shows") end
        if not (hub.HeaderTools and hub.HeaderTools:GetParent() == hub.Rail and hub.HeaderTools:IsShown()) then fail("the hub's menu scale is not in the top bar") end
        hub.HeaderTools.Place()
        if hub.HeaderTools:GetParent() ~= hub.Rail or hub.Search:GetParent() ~= hub.Rail then fail("the hub's tools left the top bar when placed again") end
        if not (hub.Emblem:IsShown() and hub.Wordmark:IsShown()) then fail("the logo or the name is hidden in the top bar") end
        if not rawget(hub.Rail, "Band") then fail("the top bar has no theme band") end
        local rim = rawget(hub, "psRim") or rawget(hub, "Rim")
        if rim and rim:GetAlpha() == 0 then fail("the gold rim is hidden") end
        if B.TabLabel({ key = "Routes", label = "Gathering routes" }) == "Gathering routes" then fail("Gathering routes has no short tab name") end
        if hub.Wordmark:GetParent() ~= hub.Rail then fail("the name is not in the top bar") end
        if Theme.Metric("shellHeader", 112) ~= B.HEADER or W.SHELL.header ~= B.HEADER then fail("the header is still tall") end
        local picked
        local items = { { key = "Guides", label = "Guides", icon = "guides" }, { key = "Talents", label = "Talents", icon = "icon-learn" } }
        local foot = { { key = "Options", label = "Options", icon = "sliders" } }
        local n = W.ShellRail(hub, items, foot, "Talents", function(k) picked = k end)
        if n ~= 2 then fail("top bar shows " .. tostring(n) .. " of 2 sections") end
        if #hub.railButtons < 3 then fail("top bar buttons missing") else
            for _, b in ipairs(hub.railButtons) do if b:GetParent() ~= hub.Rail then fail("a section button is not in the top bar") break end end
            hub.railButtons[1]:Click()
            if picked ~= "Guides" then fail("a top bar tab does not open its section") end
            if not hub.railButtons[2].Under:IsShown() or hub.railButtons[1].Under:IsShown() then fail("the active tab is not marked") end
            -- The bar's search is the global one: no Lookup tab beside it.
            W.ShellRail(hub, { { key = "Guides", label = "Guides", icon = "guides" }, { key = "Lookup", label = "Lookup", icon = "search" } }, foot, "Guides", function() end)
            for _, b in ipairs(hub.railButtons) do if b:IsShown() and b.psKey == "Lookup" then fail("the Lookup tab is still in the top bar") end end
            W.ShellRail(hub, items, foot, "Talents", function(k) picked = k end)
            -- Too narrow for every name (the mock's window is 100 wide): the active tab keeps its name.
            if (hub.railButtons[2].Label:GetText() or "") == "" then fail("the active tab lost its name") end
            if (hub.railButtons[1].Label:GetText() or "") ~= "" then fail("an inactive tab kept its name in a narrow bar") end
        end
        local plain = W.Shell("AzerothRouteBnetTopPlain", { title = "Options" })
        if rawget(plain, "psTopBar") then fail("a window without the rail got the top bar") end
        -- 23. The settings: groups as tabs in a top bar, the side list holds the active group's pages.
        local opt = W.Shell("AzerothRouteOptions", { title = "Settings", headerSearch = true, scalePath = "ui.menuScale" })
        if opt.psTopBar ~= B.TOP or not rawget(opt, "GroupBar") then fail("the settings have no top bar") else
            if not (opt.Emblem:IsShown() and opt.Wordmark:IsShown() and opt.Status:IsShown()) then fail("the settings lost their logo, name or version") end
            if not rawget(opt.GroupBar, "Band") then fail("the settings' top bar has no theme band") end
            -- Folded, the real settings window keeps its top bar only (the title goes with the rest).
            local O = ns.UI and ns.UI.Options
            if O and O.Fold and ns.UI.ShowOptions then
                pcall(ns.UI.ShowOptions)
                local win = rawget(_G, "AzerothRouteOptions")
                if win and rawget(win, "psTopBar") then
                    local setH = win.SetHeight
                    local lastH
                    win.SetHeight = function(self, h) lastH = h return setH(self, h) end
                    O.Fold(true)
                    if lastH ~= win.psTopBar + 2 then fail("folded settings are " .. tostring(lastH) .. " tall, not the top bar's " .. (win.psTopBar + 2)) end
                    if win.Header:IsShown() then fail("folded settings keep the header (its title hangs below the bar)") end
                    O.Fold(false)
                    if not win.Header:IsShown() then fail("unfolded settings lost the header") end
                    win.SetHeight = setH
                    win:Hide()
                else
                    fail("the real settings window has no top bar")
                end
            end
            -- Keep close and scale in the top bar; only search docks into the header when room runs out.
            local width, getWidth = 1300, opt.GetWidth
            opt.GetWidth = function() return width end
            for _, layout in ipairs({ { 1300, opt.GroupBar }, { 100, opt.Header }, { 1300, opt.GroupBar } }) do
                width = layout[1]
                if opt.HeaderTools then opt.HeaderTools.Place() end
                if opt.Close:GetParent() ~= opt.GroupBar then fail("the settings' close button is not in the top bar") end
                if not (opt.HeaderTools and opt.HeaderTools:GetParent() == opt.GroupBar and opt.HeaderTools:IsShown()) then fail("the menu scale is not in the top bar") end
                if not (opt.Search:IsShown() and opt.Search:GetParent() == layout[2]) then fail("the settings search is not in the expected row at width " .. width) end
            end
            opt.GetWidth = getWidth
            local chosen
            local items = {
                { group = true, key = "#guided", label = "Guided" },
                { key = "guide", label = "Guide", indent = true }, { key = "map", label = "Map", indent = true },
                { group = true, key = "#look", label = "Look" },
                { key = "appearance", label = "Appearance", indent = true }, { key = "arrow", label = "Arrow", indent = true }, { key = "buttons", label = "Buttons", indent = true },
            }
            W.ShellNav(opt, items, "arrow", function(k) chosen = k end)
            local shown = {}
            for _, b in ipairs(opt.navButtons) do if b:IsShown() then shown[#shown + 1] = b.psKey or b.Label:GetText() end end
            if #shown ~= 3 then fail("the side list shows " .. #shown .. " rows, not the Look group's 3 pages") end
            local tabs = opt.groupButtons or {}
            local live = 0
            for _, t in ipairs(tabs) do if t:IsShown() then live = live + 1 end end
            if live ~= 2 then fail("the top bar shows " .. live .. " groups, not 2") end
            if tabs[2] and not tabs[2].Under:IsShown() then fail("the open page's group is not marked") end
            if tabs[1] then tabs[1]:Click() end
            if chosen ~= "guide" then fail("a group tab does not open its first page: " .. tostring(chosen)) end
            -- A search's results (no groups) stay as they are.
            W.ShellNav(opt, { { key = "arrow", label = "Arrow" }, { key = "map", label = "Map" } }, nil, function() end)
            local n = 0
            for _, b in ipairs(opt.navButtons) do if b:IsShown() then n = n + 1 end end
            if n ~= 2 then fail("search results were filtered: " .. n) end
            -- Hidden shell regions (tagline, hub status, nav bar) stay veiled across theme repaints.
            local savedSkin = ns.Get("ui.skin")
            local hubWasShown, optWasShown = hub:IsShown(), opt:IsShown()
            hub:Show()
            opt:Show()
            ns.Set("ui.skin", "classicwow")
            ns.Set("ui.skin", savedSkin)
            if not hubWasShown then hub:Hide() end
            if not optWasShown then opt:Hide() end
            if opt.Tagline:IsShown() or not opt.Tagline.psVeiled or opt.Tagline:GetAlpha() ~= 0 or select(4, opt.Tagline:GetTextColor()) ~= 0 then
                fail("settings tagline leaked back after a theme repaint")
            end
            if hub.Tagline:IsShown() or not hub.Tagline.psVeiled or select(4, hub.Tagline:GetTextColor()) ~= 0 then
                fail("hub tagline leaked back after a theme repaint")
            end
            if hub.Status:IsShown() or not hub.Status.psVeiled or select(4, hub.Status:GetTextColor()) ~= 0 then
                fail("hub status leaked back after a theme repaint")
            end
            if not opt.Status:IsShown() then
                fail("settings lost its status line")
            end
            local firstNav
            for _, b in ipairs(opt.navButtons) do if b:IsShown() then firstNav = b break end end
            if not (firstNav and firstNav.Bar and firstNav.Bar.psVeiled and select(4, firstNav.Bar:GetVertexColor()) == 0) then
                fail("nav button accent bar leaked back after a theme repaint")
            end
        end
    end
end

-- 24. The hub's search is global: typed in a section without its own search (Talents), it opens Lookup
-- with the text; in a section with its own search it stays there.
do
    local P = ns.UI and ns.UI.Picker
    if not (P and ns.UI.ShowPicker and P.ShowSection) then fail("no hub to search from") else
        -- The mock keeps no sizes or points: keep the painters the hub registers to run them on a spy.
        local W, painted = ns.Widgets, {}
        local painter = W.Painter
        W.Painter = function(obj, fn, ...) painted[obj] = fn; return painter(obj, fn, ...) end
        pcall(ns.UI.ShowPicker)
        W.Painter = painter
        local win = P.frame
        -- The close is in the top bar, so the star's dark ground holds the star alone.
        local d = P.details
        local paint = d and d.Scrim and painted[d.Scrim]
        if not (win and rawget(win, "BarClose") and d and d.Star and paint) then fail("the hub has no favourite star or top bar close")
        else
            local width, anchor
            local spy = setmetatable({
                SetWidth = function(_, w) width = w end,
                SetPoint = function(_, _, rel) anchor = rel end,
            }, { __index = function() return function() end end })
            paint(spy)
            if width ~= 36 then fail("the star's ground still spans the old close: " .. tostring(width)) end
            if anchor ~= d.Star then fail("the star's ground is not on the star") end
        end
        local box = win and win.Search
        local changed = box and box._scripts and box._scripts.OnTextChanged
        if not changed then fail("the hub's search box has no text handler") else
            P.ShowSection("Talents")
            if not box:IsShown() then fail("the global search is hidden in Talents") end
            box:SetText("Peacebloom")
            changed(box, true)
            M:RunTimers(3)
            if P.Section() ~= "Lookup" then fail("typing in Talents did not open the global search: " .. tostring(P.Section())) end
            box:SetText("")
            pcall(changed, box, true)
            pcall(M.RunTimers, M, 3)
        end
        if win then win:Hide() end
    end
end

-- 24b. Small sections live inside the section they belong to: Leveling pace in Characters, Gathering
-- routes with Rares (shown as World), Import in Guides. They leave the top bar and become entries in their
-- group's sidebar; the top bar marks the group while one is open.
do
    local P = ns.UI and ns.UI.Picker
    local W = ns.Widgets
    if not (P and P.RailItems and P.ShowSection) then fail("no hub sections") else
        local function keys(list)
            local k = {}
            for _, it in ipairs(list) do k[it.key] = it end
            return k
        end
        local rail, foot = keys(P.RailItems()), keys(P.FootItems())
        for _, k in ipairs({ "Pace", "Routes", "Import" }) do
            if rail[k] or foot[k] then fail(k .. " is still a section of its own in the top bar") end
        end
        for _, k in ipairs({ "Lookup", "Dungeons", "Talents", "Characters", "Rares" }) do
            if not rail[k] then fail(k .. " is missing from the top bar") end
        end
        if ns.L["World"] ~= "Mundo" then fail("World is not translated: " .. tostring(ns.L["World"])) end
        if rail.Rares and rail.Rares.label ~= ns.L["World"] then fail("Rares and Gathering routes are not shown as World: " .. tostring(rail.Rares.label)) end
        if not (P.GroupOf and P.GroupOf("Pace") == "Characters" and P.GroupOf("Routes") == "Rares"
            and P.GroupOf("Import") == "Guides" and P.GroupOf("Talents") == "Talents") then
            fail("sections are not grouped: Pace, Routes and Import")
        end
        -- The sidebar and the top bar, as the hub draws them.
        local nav, navActive, navSelect, railActive
        local shellNav, shellRail = W.ShellNav, W.ShellRail
        W.ShellNav = function(f, items, active, onSelect) nav, navActive, navSelect = items, active, onSelect; return shellNav(f, items, active, onSelect) end
        W.ShellRail = function(f, items, footItems, active, onSelect) railActive = active; return shellRail(f, items, footItems, active, onSelect) end
        pcall(ns.UI.ShowPicker)
        local function has(key)
            for _, it in ipairs(nav or {}) do if it.key == key then return true end end
            return false
        end
        local ok, err = pcall(function()
            P.ShowSection("Pace")
            if railActive ~= "Characters" then fail("the top bar does not mark Characters while Leveling pace is open: " .. tostring(railActive)) end
            if not (has(P.SectionEntry("Pace")) and navActive == P.SectionEntry("Pace")) then fail("Characters' sidebar does not hold and mark Leveling pace") end
            P.ShowSection("Rares")
            if not has(P.SectionEntry("Routes")) then fail("World's sidebar has no Gathering routes") end
            if not has("seen") then fail("World's sidebar lost Rares' own entries") end
            navSelect(P.SectionEntry("Routes"))
            if P.Section() ~= "Routes" then fail("Gathering routes does not open from World's sidebar") end
            if railActive ~= "Rares" then fail("the top bar does not mark World while Gathering routes is open") end
            navSelect("seen")
            if P.Section() ~= "Rares" then fail("a Rares entry does not bring World back from Gathering routes") end
            P.ShowSection("Import")
            if railActive ~= "Guides" then fail("the top bar does not mark Guides while Import is open") end
            if not (has("All") and has(P.SectionEntry("Import"))) then fail("Import is not in the Guides sidebar beside its categories") end
            navSelect("All")
            if P.Section() ~= "Guides" then fail("a guide category does not bring Guides back from Import") end
            P.ShowSection("Guides")
            if not has(P.SectionEntry("Import")) then fail("the Guides sidebar has no Import entry") end
            navSelect(P.SectionEntry("Import"))
            if P.Section() ~= "Import" then fail("Import does not open from the Guides sidebar") end
        end)
        if not ok then fail("hub groups: " .. tostring(err)) end
        W.ShellNav, W.ShellRail = shellNav, shellRail
        P.ShowSection("Guides")
        if P.frame then P.frame:Hide() end
    end
end

-- 25. Lookup's preview: a mount as the mount collection shows it (its creature display), gear tried on
-- the player as the appearances collection does, an NPC as itself; nothing for a quest or a zone.
do
    local PV = ns.UI and ns.UI.LookupPreview
    if not (PV and PV.Show and PV.Hide) then fail("no Lookup preview") else
        local d = CreateFrame("Frame", nil, UIParent)
        local MJ = rawget(_G, "C_MountJournal")
        rawset(_G, "C_MountJournal", {
            GetMountFromItem = function(id) return id == 100 and 7 or nil end,
            GetMountFromSpell = function() return nil end,
            GetMountInfoExtraByID = function(m) return m == 7 and 4321 or nil end,
        })
        local calls = {}
        local h = PV.Show(d, "mount", 100, 10, 300)
        local m = PV.Models and PV.Models.creature
        if not (h and h > 0 and m and m:IsShown()) then fail("a mount got no model") end
        if m then
            m.SetDisplayInfo = function(_, id) calls.display = id end
            m.SetCreature = function(_, id) calls.creature = id end
            PV.Show(d, "mount", 100, 10, 300)
            if calls.display ~= 4321 then fail("the mount model is not its creature display: " .. tostring(calls.display)) end
            PV.Show(d, "npc", 299, 10, 300)
            if calls.creature ~= 299 then fail("the NPC model is not the NPC") end
        end
        local IE = rawget(_G, "C_Item")
        rawset(_G, "C_Item", setmetatable({ IsEquippableItem = function(id) return id == 200 end }, { __index = IE }))
        local dh = PV.Show(d, "item", 200, 10, 300)
        local dm = PV.Models and PV.Models.dress
        if dm then
            dm.TryOn = function(_, link) calls.tryOn = link end
            PV.Show(d, "item", 200, 10, 300)
        end
        if not (dh and dh > 0 and calls.tryOn and tostring(calls.tryOn):find("200", 1, true)) then fail("gear is not tried on the player") end
        if (PV.Show(d, "item", 201, 10, 300) or 0) ~= 0 then fail("a preview for an item nobody wears") end
        if (PV.Show(d, "quest", 5, 10, 300) or 0) ~= 0 or (PV.Show(d, "zone", 12, 10, 300) or 0) ~= 0 then fail("a preview for a quest or a zone") end
        if m and m:IsShown() then fail("the model stayed for a quest") end
        rawset(_G, "C_MountJournal", MJ)
        rawset(_G, "C_Item", IE)
        print("lookup preview: checked")
    end
end

-- 26. Quest icons on enemy nameplates: on by default, the sword when the quest needs the mob killed,
-- the bag when it needs an item it drops (the sword when it needs both), as the target list shows them.
do
    local Q = ns.QuestDB
    if not (Q and Q.NameplateLook) then fail("no nameplate kill/loot icon") else
        if ns.Get("qol.nameplateIcons") ~= true then fail("nameplate quest icons are off by default") end
        local get = Q.ObjectivesForNpc
        local lists = {
            [1] = { { kind = 1, done = false, entry = {} } },
            [2] = { { kind = 2, done = false, entry = {} } },
            [3] = { { kind = 2, done = false, entry = {} }, { kind = 1, done = false, entry = {} } },
            [4] = { { kind = 1, done = true, entry = {} }, { kind = 2, done = false, entry = {} } },
        }
        Q.ObjectivesForNpc = function(id) return lists[id] end
        local function look(id) return (Q.NameplateLook(id)) end
        if look(1) ~= "icon-kill" then fail("a mob to kill does not get the sword: " .. tostring(look(1))) end
        if look(2) ~= "icon-collect" then fail("a mob to loot does not get the bag: " .. tostring(look(2))) end
        if look(3) ~= "icon-kill" then fail("a mob to kill and loot does not get the sword") end
        if look(4) ~= "icon-collect" then fail("a mob already killed enough still gets the sword") end
        Q.ObjectivesForNpc = get
        print("nameplate icons: checked")
    end
end

-- 27. The retired looks and skin folders are not shipped, and nothing asks for them.
do
    for _, name in ipairs({ "AzerothRoute_Looks", "AzerothRoute_SkinAPI", "AzerothRoute_Skin_Hairline", "AzerothRoute_Skin_Waymark" }) do
        if read(ROOT .. "/" .. name .. "/" .. name .. ".toc") then fail(name .. " is still shipped") end
    end
    local data = read(ROOT .. "/AzerothRoute/Core/Data.lua") or ""
    local packs = read(ROOT .. "/AzerothRoute/UI/Packs.lua") or ""
    if data:find('AzerothRoute_Looks = true', 1, true) or data:find('"AzerothRoute_Looks"', 1, true) then fail("the looks folder is still a companion") end
    if packs:find('AzerothRoute_Looks = true', 1, true) then fail("the looks folder is still turned back on") end
    print("unused folders: checked")
end

-- 28. Every guide step and map icon is AzerothRoute's own drawing (tools/art/make_icons.lua), flight a
-- winged boot: the shipped file is the drawn one, byte for byte.
do
    local own, list = 0, io.popen('find ' .. ROOT .. '/AzerothRoute/Media/UI ' .. ROOT .. '/AzerothRoute/Media/Map -name "icon-*.tga"')
    for p in list:lines() do
        local rel = p:sub(#ROOT + 2)
        local drawn = read("tools/art/assets/" .. rel)
        if not drawn then fail("not drawn by AzerothRoute: " .. rel)
        elseif drawn ~= read(p) then fail("not the drawn icon: " .. rel)
        else own = own + 1 end
    end
    list:close()
    if own < 70 then fail("too few icons drawn: " .. own) end
    if not read("tools/art/assets/AzerothRoute/Media/Map/medallion-azeroth.tga") then fail("the medallion is not drawn") end
    local pin = read("tools/art/assets/AzerothRoute/Media/Nav/pin.tga")
    if not pin or pin ~= read(ROOT .. "/AzerothRoute/Media/Nav/pin.tga") then fail("the map point marker is not the drawn one") end
    print("own icons: " .. own)
end

-- 4. names
if _G.AzerothRoute ~= ns then fail("global AzerothRoute is not the addon table") end
local slashes = {}
for k, v in pairs(_G) do
    if type(k) == "string" and k:match("^SLASH_") and type(v) == "string" then slashes[v] = k end
end
for _, cmd in ipairs({ "/ar", "/azerothroute" }) do
    if not slashes[cmd] then fail("slash command " .. cmd .. " not registered")
    elseif not _G.SlashCmdList[slashes[cmd]:match("^SLASH_(.-)%d+$")] then fail("no handler for " .. cmd) end
end
local bindings = read(ROOT .. "/AzerothRoute/Bindings.xml") or ""
for name in bindings:gmatch('<Binding name="([%w_]+)"') do
    if not name:match("^AZEROTHROUTE_") then fail("binding " .. name) end
end

-- 29. Flight games: the game window holds AzerothRoute's games (no Doom); Space starts, P pauses, Esc
-- closes and pauses; the flight offer opens them and puts them away.
do
    local G, A = ns.Games, ns.Arcade
    if not (G and G.Register and A) then fail("no flight games") else
        local made = {}
        G.Register({ id = "zz_test", name = "Test", blurb = "b", keys = "k", width = 120, height = 100, order = 99,
            New = function(view, host)
                local game = { resets = 0, steps = 0, keys = {} }
                function game:Reset() self.resets = self.resets + 1 end
                function game:Update(dt) self.steps = self.steps + 1 if self.steps == 3 then host.Score(7) host.Over(7) end end
                function game:Key(key, down) self.keys[#self.keys + 1] = key end
                made[#made + 1] = game
                return game
            end })
        if not A.Available() then fail("the games are not available") end
        if not G.Open("zz_test") or not G.IsOpen() then fail("the game window does not open") end
        local game = G.Game("zz_test")
        if not game or game.resets ~= 1 then fail("a game is not reset before its first start") end
        if G.State() ~= "ready" then fail("a game does not wait for Space: " .. tostring(G.State())) end
        local win = G.Window()
        local down = win:GetScript("OnKeyDown")
        down(win, "LEFT")
        if #game.keys ~= 0 then fail("a key reached a game that has not started") end
        G.lastSound = nil
        down(win, "SPACE")
        if G.State() ~= "run" then fail("Space does not start the game") end
        if G.lastSound ~= "start" then fail("starting a game makes no sound") end
        G.SetMuted(true)
        if G.Sound("kill") ~= nil then fail("a muted game still plays sounds") end
        G.SetMuted(false)
        if not G.Muted() and G.Sound("hurt") == nil then fail("a game sound does not play") end
        down(win, "LEFT")
        if game.keys[1] ~= "LEFT" then fail("a key does not reach the running game") end
        down(win, "P")
        if G.State() ~= "pause" then fail("P does not pause") end
        G.Step(0.016)
        if game.steps ~= 0 then fail("a paused game moves") end
        down(win, "P")
        down(win, "ESCAPE")
        if G.IsOpen() or G.State() ~= "pause" then fail("Esc does not close and pause") end
        A.Open("zz_test")
        down(win, "SPACE")
        for _ = 1, 3 do G.Step(0.016) end
        if G.State() ~= "over" or G.Best("zz_test") ~= 7 then fail("game over does not keep the best: " .. tostring(G.Best("zz_test"))) end
        win:GetScript("OnKeyUp")(win, "SPACE")
        for _ = 1, 60 do G.Step(0.016) end -- the result holds for a moment
        down(win, "SPACE")
        if game.resets ~= 2 or G.State() ~= "run" then fail("Space after game over does not play again") end
        local closed = A.PutAway()
        if not closed or G.IsOpen() or G.State() ~= "pause" then fail("the flight guard does not put the game away") end
        local src = read(ROOT .. "/AzerothRoute/Maps/Arcade.lua") or ""
        if src:find("Freedoom", 1, true) or src:find("Doom", 1, true) then fail("the flight offer still speaks of Doom") end
        -- The games themselves bring their own checks (Tests/game_*.lua: chunk(ns, fail, G)).
        for _, t in ipairs({ "Tests/game_runefall.lua", "Tests/game_skypatrol.lua", "Tests/game_gembazaar.lua" }) do
            local chunk = loadfile(t)
            if chunk then chunk(ns, fail, G) end
        end
        G.defs.zz_test = nil
        for k, id in ipairs(G.order) do if id == "zz_test" then table.remove(G.order, k) break end end
        print("flight games: checked")
    end
end

-- 30. AzerothRoute's skins over the new UI: Classic (the game's red buttons, its gold dialog
-- border, square corners), Marble (the marble art, gold edges) and Terminal (scanlines, neon edges,
-- HUD corners). They register through the Skin
-- API's checks, now in the core (no skin folder), are drawn when chosen, paint every kind of frame
-- without failing, and give the rounded look back when the player returns to AzerothRoute's own.
do
    local Theme, B = ns.Theme, ns.Theme and ns.Theme.Battlenet
    if read(ROOT .. "/AzerothRoute_SkinAPI/AzerothRoute_SkinAPI.toc") then fail("the skin checks still ship as a folder") end
    if not read(ROOT .. "/AzerothRoute/Theme/SkinCheck.lua") then fail("the skin checks are not in the core") end
    if not read(ROOT .. "/AzerothRoute/Media/UI/marble.tga") then fail("no marble art") end
    if not read(ROOT .. "/AzerothRoute/Media/UI/scanlines.tga") then fail("no scanline art") end
    for _, rec in ipairs({ { "classicwow", Theme.ClassicSkin }, { "marble", Theme.MarbleSkin }, { "terminal", Theme.TerminalSkin } }) do
        if not (rec[2] and rec[2].ok) then fail("skin " .. rec[1] .. " did not register: " .. tostring(rec[2] and rec[2].why)) end
    end
    local KINDS = { "window", "panel", "sidebar", "inset", "button", "dropdown", "editbox", "checkbox", "tab", "tile" }
    local frames = {}
    for _, kind in ipairs(KINDS) do
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(200, 120)
        Theme.Skin(f, kind)
        frames[kind] = f
    end
    local primary = CreateFrame("Button", nil, UIParent)
    primary.psPrimary = true
    Theme.Skin(primary, "button")
    local saved = ns.Get("ui.skin")
    local white, round = Theme.Media("white"), Theme.Media("round-8")
    local function own(f) return f.psSkin and f.psSkin.kit and f.psSkin.kit.api and f.psSkin.kit.api[Theme.SkinId()] or {} end
    local W = ns.Widgets
    local selected, nTabs = 1, 2
    local closed
    local copy = ns.UI.GuideFrame.Copy(UIParent, { GetTabs = function()
        local tabs = {}
        for i = 1, nTabs do tabs[i] = { guideId = "classic-test-" .. i, title = "Guide " .. i } end
        return tabs, selected
    end, CloseTab = function(index) closed = index end })
    copy.RenderTabs()
    copy.frame:Show()
    copy.parts.strip:Show()
    local guideTab, add = copy.tabs[1], copy.parts.strip.Add
    local close = guideTab.Close
    local nav = copy.parts.nav
    nav.Report:Show()
    local iconButtons = { close, add, nav.Prev, nav.Next, nav.Nearby, nav.Report, nav.Lookup, nav.Menu }
    local hub = W.Shell("AzerothRouteClassicChromeProbe", { rail = true, title = "Hub" })
    local windowClose = hub.BarClose
    hub:Show()
    local enabled = true
    add.Enable = function() enabled = true end
    add.Disable = function() enabled = false end
    add.IsEnabled = function() return enabled end
    local buttonStates = { "Normal", "Pushed", "Disabled", "Highlight" }
    for _, button in ipairs({ add, windowClose }) do
        local states = {}
        for _, state in ipairs(buttonStates) do
            button["Get" .. state .. "Texture"] = function() return states[state] end
            button["Set" .. state .. "Texture"] = function(_, tex)
                assert(tex, "Usage: self:Set" .. state .. "Texture(asset)")
                states[state] = tex
            end
        end
    end
    local priorAdd = add:CreateTexture()
    priorAdd:SetTexture("prior-add-art")
    add:SetNormalTexture(priorAdd)
    local priorClose = windowClose:CreateTexture()
    priorClose:SetTexture("prior-close-art")
    windowClose:SetNormalTexture(priorClose)
    local sections = { { key = "Guides", label = "Guides" }, { key = "Talents", label = "Talents" } }
    local function paintHub() W.ShellRail(hub, sections, nil, "Guides", function() end) end
    paintHub()
    local function art(tex, suffix)
        local name = tex and tex:GetTexture()
        return type(name) == "string" and name:sub(-#suffix) == suffix
    end
    local function gold(tex)
        if not tex then return false end
        local r, g, b = tex:GetVertexColor()
        return r > 0.99 and math.abs(g - 0.82) < 0.01 and b < 0.01
    end
    local function classicIcon(frame)
        local chrome = rawget(frame, "psChrome")
        local skin = chrome and chrome.classicwow
        return skin and skin.iconButton or {}
    end
    local buttons = ns.QoL.Buttons
    local target = CreateFrame("Button", nil, UIParent)
    target:SetSize(24, 24)
    local list = buttons.NewListFaces(UIParent, 2, true)
    for _, row in ipairs(list.rows) do row.Name.SetTextColor = row.Name.SetVertexColor end
    local savedPortraits = ns.Get("qol.targetPortraits")
    ns.Set("qol.targetPortraits", "flat")
    local entries = { { name = "Innkeeper", verb = "turnin" }, { name = "Trainer", verb = "talk", near = true } }
    local function paintTargets() buttons.PaintListFaces(list, target, entries, "right") end
    local function ruby(bg)
        local r, g, b = bg:GetVertexColor()
        return bg:IsShown() and r > 0.28 and g < 0.15 and b < 0.11
    end

    ns.Set("ui.skin", "classicwow")
    if Theme.SkinId() ~= "classicwow" then fail("Classic is not drawn when chosen: " .. tostring(Theme.SkinId())) end
    local win, btn = frames.window, frames.button
    if win.psSkin.bg:GetTexture() ~= white then fail("Classic: the window is still rounded") end
    if win.psSkin.ring and win.psSkin.ring:IsShown() then fail("Classic: the rounded edge still shows") end
    if not (own(win).edge and own(win).edge:IsShown()) then fail("Classic: the window has no dialog border") end
    if not (btn.psSkin.red and btn.psSkin.red[2]:IsShown()) then fail("Classic: buttons are not the game's red buttons") end
    if btn.psSkin.bg:IsShown() then fail("Classic: the house ground shows under the red button") end
    local pr, pg, pb = Theme.PrimaryText()
    if not (pr == 1 and pb == 0) then fail("Classic: primary buttons' words are not gold") end
    if Theme.SkinInfo("classicwow").failed then fail("Classic failed painting: " .. tostring(Theme.SkinInfo("classicwow").failed)) end
    copy.ApplySkin()
    copy.RenderTabs()
    local guideArt = guideTab.psClassicTab
    local railTab = hub.railButtons[1]
    if not (guideArt and guideArt.style == "file-tab" and guideArt.state == "active" and guideArt[2]:IsShown()
        and art(guideArt[2], "UI-OptionsFrame-ActiveTab") and not guideTab.Bar:IsShown()) then
        fail("Classic: the active guide tab does not open into the guide")
    end
    local picked, showPicker = nil, ns.UI.ShowPicker
    ns.UI.ShowPicker = function(opts) picked = opts.newTab end
    add:Click()
    ns.UI.ShowPicker = showPicker
    close:Click()
    if not picked or closed ~= 1 then fail("Classic: add or close changed the tab action") end
    local addArt = classicIcon(add).tbBg
    W.SetIcon(add, "search")
    if not (addArt and classicIcon(add).tbBg == addArt and addArt:IsShown() and gold(add.Icon)) then
        fail("Classic: changing the icon lost the bronze toolbar plate or gold glyph")
    end
    W.SetIcon(add, "plus")
    if classicIcon(add).tbBg ~= addArt then fail("Classic: changing back to add did not reuse the square plate") end
    selected, nTabs = 2, 6
    copy.RenderTabs()
    if not (guideArt and guideArt.state == "inactive" and art(guideArt[2], "UI-OptionsFrame-InActiveTab")) then fail("Classic: the inactive guide tab does not wear the game's inactive tab") end
    for _, button in ipairs(iconButtons) do
        local st, tier = classicIcon(button), button == close and "bare" or "toolbar"
        local plated = st.tbBg and st.tbBg:IsShown() or false
        if not (button.psClassicIconStyle == tier and plated == (tier == "toolbar") and button.Icon:IsShown() and gold(button.Icon)) then
            fail("Classic: incorrect " .. tier .. " glyph or toolbar plate for " .. button.psIconName)
        end
        if st.closeRim and st.closeRim[1]:IsShown() then fail("Classic: a window close rim remained on " .. button.psIconName) end
    end
    if not (windowClose.psClassicIconStyle == "close" and art(windowClose:GetNormalTexture(), "UI-Panel-MinimizeButton-Up")
        and art(windowClose:GetPushedTexture(), "UI-Panel-MinimizeButton-Down")
        and art(windowClose:GetDisabledTexture(), "UI-Panel-MinimizeButton-Disabled")
        and art(windowClose:GetHighlightTexture(), "UI-Panel-MinimizeButton-Highlight") and gold(windowClose.Icon)) then
        fail("Classic: the window close lost the game's own close states or gold glyph")
    end
    if add:IsEnabled() then fail("Classic: the add tab button is enabled at the tab limit") end
    local railArt = railTab.psClassicTab
    if not (railArt and railArt.style == "file-tab" and railArt[2]:IsShown() and not railTab.Under:IsShown()) then
        fail("Classic: the hub tab does not use the game's own tab")
    end
    if hub.Rail.Band:IsShown() then fail("Classic: the modern top-bar band is visible") end
    if not own(frames.tab).classicTab then fail("Classic: shared tabs have no native tab art") end
    paintTargets()
    if not (ruby(list.mark.Bg) and ruby(list.rows[1].Bg) and ruby(list.rows[2].Bg)) then
        fail("Classic: the floating target list and its marker do not have the red backing")
    end
    if not (gold(list.rows[1].Name) and gold(list.rows[2].Name) and gold(list.rows[1].Face)) then
        fail("Classic: target list labels and the idle target glyph are not gold")
    end
    local nr, ng, nb = list.rows[2].Face:GetVertexColor()
    local sr, sg, sb = Theme.Color("success")
    if nr ~= sr or ng ~= sg or nb ~= sb then fail("Classic: proximity no longer keeps the green target glyph") end
    local savedBackingColor = ns.Get("buttons.backingColor")
    ns.Set("buttons.backingColor", { 0.12, 0.34, 0.56, 0.7 })
    paintTargets()
    for _, bg in ipairs({ list.mark.Bg, list.rows[1].Bg, list.rows[2].Bg }) do
        local r, g, b, a = bg:GetVertexColor()
        if r ~= 0.12 or g ~= 0.34 or b ~= 0.56 or a ~= 0.7 then fail("Classic: the custom target background was overridden") end
    end
    ns.Set("buttons.backingColor", savedBackingColor)
    local savedBacking = ns.Get("buttons.backing")
    ns.Set("buttons.backing", "none")
    paintTargets()
    if list.mark.Bg:IsShown() or list.rows[1].Bg:IsShown() then fail("Classic: the no-backing setting did not hide the target background") end
    ns.Set("buttons.backing", savedBacking)

    ns.Set("ui.skin", "marble")
    if Theme.SkinId() ~= "marble" then fail("Marble is not drawn when chosen: " .. tostring(Theme.SkinId())) end
    selected, nTabs = 1, 2
    copy.ApplySkin()
    copy.RenderTabs()
    if not guideTab.Bar:IsShown() or (guideArt and guideArt[2]:IsShown()) then fail("Marble: the ordinary guide tab did not return") end
    if not (railTab.Under:IsShown() and hub.Rail.Band:IsShown()) or (railArt and railArt[2]:IsShown()) then fail("Marble: the ordinary hub tab bar did not return") end
    if not close.Icon:IsShown() then fail("Marble: the ordinary close glyph did not return") end
    if not add:IsEnabled() then fail("Marble: the add button remained disabled") end
    if add:GetNormalTexture() ~= priorAdd then fail("Marble: the previous add button texture did not return") end
    local restored = {}
    for i, state in ipairs(buttonStates) do
        local texture = windowClose["Get" .. state .. "Texture"](windowClose)
        local classicTexture = windowClose.psClassicIcon and windowClose.psClassicIcon[i]
        local restoredArt = i == 1 and texture == priorClose or i ~= 1 and texture and not texture:GetTexture()
        if not (restoredArt and classicTexture and not classicTexture:IsShown()) then
            fail("Marble: window close did not restore its previous or unused " .. state .. " texture")
        end
        restored[i] = texture
    end
    ns.Set("ui.skin", "classicwow")
    ns.Set("ui.skin", "marble")
    for i, state in ipairs(buttonStates) do
        if windowClose["Get" .. state .. "Texture"](windowClose) ~= restored[i] then fail("Marble: repeated theme switch replaced a restored texture") end
    end
    if add:GetNormalTexture() ~= priorAdd then fail("Marble: repeated theme switch lost the previous add button texture") end
    paintTargets()
    if ruby(list.mark.Bg) or ruby(list.rows[1].Bg) or gold(list.rows[1].Name) then fail("Marble: Classic target list styling remained") end
    ns.Set("qol.targetPortraits", savedPortraits)
    hub:Hide()
    copy.frame:Hide()
    if btn.psSkin.red and btn.psSkin.red[2]:IsShown() then fail("Marble: Classic's red buttons stayed") end
    local stone = own(win).stone
    if not (stone and stone:IsShown() and tostring(stone:GetTexture()):find("marble", 1, true)) then fail("Marble: the window is not marble") end
    if not (own(win).rule and own(win).rule[1]:IsShown()) then fail("Marble: the window has no gold line") end
    if Theme.SkinInfo("marble").failed then fail("Marble failed painting: " .. tostring(Theme.SkinInfo("marble").failed)) end
    local mr, mg, mb = Theme.PrimaryText()
    local or_, og, ob = Theme.Color("onAccent")
    if not (mr == or_ and mg == og and mb == ob) then fail("Marble: primary buttons' words are not onAccent") end

    ns.Set("ui.skin", "terminal")
    if Theme.SkinId() ~= "terminal" then fail("Terminal is not drawn when chosen: " .. tostring(Theme.SkinId())) end
    if stone:IsShown() then fail("Terminal: Marble's stone stayed") end
    local scan = own(win).scan
    if not (scan and scan:IsShown() and tostring(scan:GetTexture()):find("scanlines", 1, true)) then fail("Terminal: no scanlines on the window") end
    if not (own(win).brackets and #own(win).brackets == 8 and own(win).brackets[1]:IsShown()) then fail("Terminal: no HUD corners") end
    if win.psSkin.bg:GetTexture() ~= white then fail("Terminal: the window is still rounded") end
    if Theme.SkinInfo("terminal").failed then fail("Terminal failed painting: " .. tostring(Theme.SkinInfo("terminal").failed)) end

    ns.Set("ui.skin", "azeroth")
    if win.psSkin.bg:GetTexture() ~= round then fail("back on AzerothRoute's look the window is not rounded") end
    if stone:IsShown() then fail("back on AzerothRoute's look the marble stayed") end
    -- own() reads the store of the skin in use; the Terminal's pieces live in its own store.
    local term = win.psSkin.kit.api.terminal
    if term.brackets[1]:IsShown() then fail("back on AzerothRoute's look the HUD corners stayed") end
    if scan:IsShown() then fail("back on AzerothRoute's look the scanlines stayed") end
    ns.Set("ui.skin", saved)
    print("skins: checked")
end

-- 31. World objects that glow (QoL/ObjectGlow.lua): while on, the client's interact targeting is set for
-- objects and the player's own values are kept; off puts them back. The object the targeting picks
-- glows gold when an open quest needs it (by id or by name), green for a herb, copper for an ore, and
-- not at all for anything else, a finished objective, or a kind turned off in the settings.
do
    local Glow = ns.ObjectGlow
    if not Glow then fail("no object glow") else
        -- Off by default: the client's interact targeting it turns on has side effects (settings cleanup, S3).
        if ns.GetDefault("qol.objectGlow") ~= false then fail("the object glow is not off by default") end
        local cv = { SoftTargetInteract = "1", SoftTargetIconGameObject = "0", SoftTargetNameplateInteract = "0", SoftTargetInteractRange = "10" }
        local realCVar, realUnitName, realPlate = _G.C_CVar, _G.UnitName, _G.C_NamePlate
        _G.C_CVar = { GetCVar = function(n) return cv[n] end, SetCVar = function(n, v) cv[n] = tostring(v) return true end }
        local db = _G.AzerothRouteDB
        db.objectGlowCVars = nil
        ns.Set("qol.objectGlow", true)
        Glow.Apply()
        if not (cv.SoftTargetInteract == "3" and cv.SoftTargetIconGameObject == "1" and cv.SoftTargetNameplateInteract == "1" and cv.SoftTargetInteractRange == "15") then
            fail("the interact targeting is not set for the glow")
        end
        local kept = db.objectGlowCVars or {}
        if not (kept.SoftTargetInteract == "1" and kept.SoftTargetInteractRange == "10") then fail("the player's own targeting was not kept") end
        ns.Set("qol.objectGlowRange", 22)
        if cv.SoftTargetInteractRange ~= "22" then fail("the range setting does not reach the targeting: " .. tostring(cv.SoftTargetInteractRange)) end

        -- A quest object (by id), a herb, an ore and a plain object, as the targeting picks them.
        local Q, G = ns.QuestDB, ns.Gather
        local byId, byName, kindOf, kindRec = Q.ObjectivesForObject, Q.ObjectivesForObjectName, G.KindOf, G.Kind
        local need = { { q = 4242, kind = "object", cur = 2, max = 8, done = false } }
        Q.ObjectivesForObject = function(id) return id == 900001 and need or nil end
        Q.ObjectivesForObjectName = function(name) return name == "Lost Crate" and { { q = 4243, cur = 0, max = 1 } } or nil end
        G.KindOf = function(id) return (id == 900002 and 1) or (id == 900003 and 2) or nil end
        G.Kind = function(k) return k == 1 and { line = 182 } or k == 2 and { line = 186 } or nil end
        local names = { [900001] = "Bundle of Wood", [900002] = "Peacebloom", [900003] = "Copper Vein", [900004] = "Mailbox", [900005] = "Lost Crate" }
        local picked
        _G.UnitName = function(u) if u == "softinteract" then return names[picked] end return realUnitName and realUnitName(u) end
        _G.C_NamePlate = nil
        local function pick(id)
            picked = id
            fire("PLAYER_SOFT_INTERACT_CHANGED", nil, id and ("GameObject-0-1-2-3-" .. id .. "-0000ABCD") or nil)
            local f = Glow.Frame()
            return f and f:IsShown() and select(3, Glow.Current()) or nil, f
        end
        local kind, f = pick(900001)
        if kind ~= "quest" then fail("a quest object does not glow as a quest: " .. tostring(kind)) end
        if f and f.onPlate then fail("without a nameplate the glow should be the card on screen") end
        if f and not tostring(f.Note:GetText()):find("2/8", 1, true) then fail("the quest glow does not show the progress: " .. tostring(f.Note:GetText())) end
        if pick(900005) ~= "quest" then fail("a quest object named in the log (no id) does not glow") end
        if pick(900002) ~= "herb" then fail("a herb does not glow as a herb") end
        if pick(900003) ~= "ore" then fail("an ore does not glow as an ore") end
        if pick(900004) then fail("a plain object glows") end
        -- In combat Forever hands out a secret GUID: indexing it throws. It reads as no object.
        -- (A plain string here: the mock cannot make one throw, so the check is that it is not parsed.)
        local secretGuid = "GameObject-0-1-2-3-900001-0000SECRET"
        local realSecret = _G.issecretvalue
        _G.issecretvalue = function(v) return v == secretGuid end
        picked = nil
        fire("PLAYER_SOFT_INTERACT_CHANGED", nil, secretGuid)
        _G.issecretvalue = realSecret
        if select(1, Glow.Current()) ~= nil then fail("a secret GUID is read as an object") end
        need[1].done = true
        if pick(900001) then fail("an object of a finished objective glows") end
        need[1].done = false
        ns.Set("qol.objectGlowGather", false)
        if pick(900002) then fail("a herb glows with Herbs and ore off") end
        ns.Set("qol.objectGlowGather", true)
        ns.Set("qol.objectGlowQuest", false)
        if pick(900001) then fail("a quest object glows with Quest objects off") end
        ns.Set("qol.objectGlowQuest", true)
        -- On a nameplate the glow sits on it.
        local plate = CreateFrame("Frame", nil, UIParent)
        _G.C_NamePlate = { GetNamePlateForUnit = function(u) return u == "softinteract" and plate or nil end }
        kind, f = pick(900001)
        if not (kind == "quest" and f.onPlate) then fail("the glow does not sit on the object's nameplate") end
        if pick(nil) then fail("the glow stays when nothing is picked") end

        -- Off: no glow, and the player's own targeting is back.
        ns.Set("qol.objectGlow", false)
        if pick(900001) then fail("an object glows with the option off") end
        if not (cv.SoftTargetInteract == "1" and cv.SoftTargetIconGameObject == "0" and cv.SoftTargetInteractRange == "10") then
            fail("the player's own targeting is not back: " .. tostring(cv.SoftTargetInteract) .. " " .. tostring(cv.SoftTargetInteractRange))
        end
        if db.objectGlowCVars then fail("the kept targeting was not cleared") end
        -- Native Forever loot sparkles: independent toggle sets and clears sparkle CVars.
        if ns.GetDefault("qol.lootSparkles") ~= true then fail("qol.lootSparkles is not on by default") end
        cv.graphicsOutlineMode, cv.outlineModeShowLootEffectWhenDisabled = "2", "0"
        db.lootSparklesCVars = nil
        Glow.ApplySparkles()
        -- The outline stays the player's.
        if not (cv.graphicsOutlineMode == "2" and cv.outlineModeShowLootEffectWhenDisabled == "1") then
            fail("loot sparkles CVars were not set, or the outline was changed")
        end
        ns.Set("qol.lootSparkles", false)
        if not (cv.graphicsOutlineMode == "2" and cv.outlineModeShowLootEffectWhenDisabled == "0") then
            fail("loot sparkles CVars were not restored on off")
        end
        if db.lootSparklesCVars then fail("kept loot sparkles CVars were not cleared") end
        ns.Set("qol.lootSparkles", true)
        ns.Set("qol.objectGlow", nil)
        ns.Set("qol.objectGlowRange", nil)
        Q.ObjectivesForObject, Q.ObjectivesForObjectName, G.KindOf, G.Kind = byId, byName, kindOf, kindRec
        _G.C_CVar, _G.UnitName, _G.C_NamePlate = realCVar, realUnitName, realPlate
        pick(nil)
        print("object glow: checked")
    end
end

-- 32. The XP bar's marks on a classic-style XP bar: without the game's tracking bars, the guide's level
-- mark goes on MainMenuExpBar, over its fill, or on a UI addon's own XP bar found by its values (a shown
-- StatusBar holding the player's XP out of the level's); a bar holding other values is not taken.
do
    local Mark, QuestXP = ns.QoL and ns.QoL.XPMark, ns.QoL and ns.QoL.QuestXP
    if not (Mark and Mark.ClassicBar) then fail("no classic XP bar support") else
        local realXP, realMax, realLevel, realSTB = _G.UnitXP, _G.UnitXPMax, _G.UnitLevel, _G.StatusTrackingBarManager
        local E = ns.Engine
        local realTarget = E.LevelTarget
        _G.UnitXP, _G.UnitXPMax, _G.UnitLevel = function() return 400 end, function() return 1000 end, function() return 12 end
        _G.StatusTrackingBarManager = nil
        E.LevelTarget = function() return 14 end
        local function xpLike(bar, value, hi)
            bar.GetMinMaxValues = function() return 0, hi end
            bar.GetValue = function() return value end
            bar:Show()
            return bar
        end
        local classic = xpLike(CreateFrame("StatusBar", "MainMenuExpBar", UIParent), 400, 1000)
        if Mark.Bar() ~= classic then fail("the classic XP bar is not found") end
        Mark.Refresh()
        local m = Mark.frame
        if not (m and m:IsShown()) then fail("no guide mark on the classic XP bar") end
        if m and m.bar ~= classic then fail("the guide mark is not on the classic XP bar") end
        if m and not tostring(m.Label:GetText()):find("14", 1, true) then fail("the guide mark does not name the level: " .. tostring(m.Label:GetText())) end
        if QuestXP and QuestXP.Refresh then
            local ok, err = pcall(QuestXP.Refresh)
            if not ok then fail("completed quest XP fails on the classic XP bar: " .. tostring(err)) end
        end
        -- A UI addon's own bar, found by its values; a bar of other values is not taken.
        classic:Hide()
        _G.MainMenuExpBar = nil
        xpLike(CreateFrame("StatusBar", "SomeUIRepBar", UIParent), 400, 1000) -- not named like an XP bar
        xpLike(CreateFrame("StatusBar", "SomeUIHonorXPBar", UIParent), 3, 10)  -- named so, other values
        local own = xpLike(CreateFrame("StatusBar", "SomeUIExpBar", UIParent), 400, 1000)
        -- The search waits 30 seconds after the last one (the login's found nothing here).
        local realTime = _G.GetTime
        _G.GetTime = function() return (realTime and realTime() or 0) + 3600 end
        if Mark.ClassicBar() ~= own then fail("a UI addon's XP bar is not found by its values") end
        _G.GetTime = realTime
        own:Hide()
        _G.SomeUIExpBar, _G.SomeUIRepBar, _G.SomeUIHonorXPBar = nil, nil, nil
        _G.UnitXP, _G.UnitXPMax, _G.UnitLevel, _G.StatusTrackingBarManager = realXP, realMax, realLevel, realSTB
        E.LevelTarget = realTarget
        Mark.Refresh()
        print("classic xp bar: checked")
    end
end

-- 33. Kill targets wait for the quest: a kill goal before its quest is taken (the step's own accept still
-- open, or no accept in the step) names no mob on the target button; once the quest is in the log it does.
do
    local E, Buttons = ns.Engine, ns.QoL and ns.QoL.Buttons
    if not (E and E.WaitsAccept and E.SetGuide and Buttons and Buttons.TargetNames) then fail("no Engine.WaitsAccept") else
        local okReg, why = ns.RegisterGuide({
            id = "draft/test-kill-waits", pack = "guides", title = "Kill waits", category = "Leveling", author = "AzerothRoute",
            steps = {
                { title = "Bears", goals = {
                    { t = "accept", quest = 990001, title = "Bear Trouble", npc = 990100, npcName = "Ranger" },
                    { t = "kill", quest = 990001, title = "Bear Trouble", target = "Test Bear", npc = 990200, count = 5, oi = 1 },
                } },
                { title = "Wolves", goals = {
                    { t = "kill", quest = 990002, title = "Wolf Trouble", target = "Test Wolf", npc = 990300, count = 5, oi = 1 },
                } },
            },
        })
        if not okReg then fail("the test guide was refused: " .. tostring(why)) end
        local onQuest = {}
        local saved = C_QuestLog
        C_QuestLog = setmetatable({ IsOnQuest = function(q) return onQuest[q] == true end }, { __index = saved })
        local function names()
            local view = E.GetStepView(E.GetStepIndex())
            local out = {}
            for _, n in ipairs(Buttons.TargetNames(view, view and view.raw) or {}) do out[n] = true end
            return out
        end
        if not E.SetGuide("draft/test-kill-waits") then fail("the test guide did not load") else
            if not E.WaitsAccept(1, 2) then fail("a kill before its step's accept does not wait") end
            if names()["Test Bear"] then fail("the target button names a mob before its quest is taken") end
            if E.WaitsAccept(1, 1) then fail("an accept waits for itself") end
            if not E.WaitsAccept(2, 1) then fail("a kill for a quest not in the log does not wait") end
            onQuest[990001], onQuest[990002] = true, true
            if E.WaitsAccept(1, 2) or E.WaitsAccept(2, 1) then fail("a kill still waits with its quest in the log") end
            if not names()["Test Bear"] then fail("the target button does not name the mob of a taken quest") end
        end
        C_QuestLog = saved
        pcall(E.SetGuide, nil)
        print("kill targets wait: checked")
    end
end

-- 34. /ar perf login: the probe starts as the addon loads at the next login, once.
do
    local Perf = ns.Perf
    local slash = _G.SlashCmdList and _G.SlashCmdList.AZEROTHROUTE
    if not (Perf and Perf.LoginStart and slash) then fail("no perf login") else
        _G.AzerothRouteDB = _G.AzerothRouteDB or {}
        slash("perf login")
        if _G.AzerothRouteDB.perfAtLogin ~= true then fail("/ar perf login does not ask for the probe at the next login") end
        local started = Perf.LoginStart()
        if not started or _G.AzerothRouteDB.perfAtLogin then fail("the probe does not start at login, or asks again") end
        Perf.Stop()
        Perf.atLogin = nil
        if Perf.LoginStart() then fail("the probe starts at a login nobody asked for") end
        print("perf login: checked")
    end
end

-- 35. The instance tracker: the wait beside the count where both fit, on a line of its own under it
-- where they do not (a long translation: "la más antigua expira en 44:05").
do
    local Maps = ns.Maps
    if not (Maps and Maps.NewInstanceTracker and Maps.FillInstanceTracker) then fail("no instance tracker") else
        local f = Maps.NewInstanceTracker(UIParent)
        f.GetWidth = function() return 230 end
        f.Count.GetStringWidth = function() return 70 end
        local st = { inHour = 1, perHour = 5, wait = 0, clears = 2645, now = 0 }
        f.Wait.GetStringWidth = function() return 80 end
        Maps.FillInstanceTracker(f, st)
        if f.psWaitBelow then fail("a short wait leaves the count's line") end
        f.Wait.GetStringWidth = function() return 150 end
        Maps.FillInstanceTracker(f, st)
        if not f.psWaitBelow then fail("a wait too long for the count's line is drawn over the count") end
        st.clears = nil
        Maps.FillInstanceTracker(f, st)
        if f.psWaitBelow then fail("an empty wait takes a line") end
        print("instance tracker: checked")
    end
end

-- 36. Profession data from the installed game (Core/GameCrafts.lua, tools/gamedata professions): a Codex
-- recipe takes the game's required skill rank; a guide's craft goal takes the game's reagents.
do
    local GC, Codex, Guides = ns.GameCrafts, ns.Codex, ns.Guides
    if not (GC and GC.build and GC.recipes and GC.reagents) then fail("no GameCrafts") else
        local plans = Codex and Codex.Item(7994)
        if not (plans and plans.reqSkill == 164 and plans.reqSkillRank == 205) then
            fail("Plans: Orcish War Leggings needs Blacksmithing " .. tostring(plans and plans.reqSkillRank) .. ", the game says 205")
        end
        GC.reagents[990501] = { { item = 2840, itemName = "Copper Bar", count = 4 }, { item = 2880, itemName = "Weak Flux", count = 1 } }
        local okReg, why = ns.RegisterGuide({
            id = "draft/test-game-reagents", pack = "guides", title = "Game reagents", category = "Professions", author = "AzerothRoute",
            steps = { { title = "Craft", goals = {
                { t = "craft", spell = 990501, spellName = "Test Bar", item = 990502, itemName = "Test Bar", skillLine = 164,
                  reagents = { { item = 2840, itemName = "Copper Bar", count = 6 } } },
                { t = "craft", spell = 990503, spellName = "Other Bar", item = 990504, itemName = "Other Bar", skillLine = 164,
                  reagents = { { item = 2842, itemName = "Silver Bar", count = 2 } } },
            } } },
        })
        if not okReg then fail("the test guide was refused: " .. tostring(why)) else
            local goals = Guides.Get("draft/test-game-reagents").steps[1].goals
            local r = goals[1].reagents
            if not (#r == 2 and r[1].item == 2840 and r[1].count == 4 and r[2].item == 2880 and r[2].itemName == "Weak Flux") then
                fail("a craft goal keeps the guide's reagents over the game's")
            end
            if r == GC.reagents[990501] then fail("a craft goal shares the game's reagent table") end
            local o = goals[2].reagents
            if not (#o == 1 and o[1].item == 2842 and o[1].count == 2) then fail("a craft goal the game agrees with changed") end
        end
        GC.reagents[990501] = nil
        print("game crafts: checked")
    end
end

-- 37. Item data from the installed game (AzerothRoute_ItemDB/Game.lua, tools/gamedata items): a weapon's
-- speed and damage, an item's stats as the Forever client has them, over the Era table and its overlay.
do
    local DB = ns.ItemDB
    local destiny, jordan = DB and DB.Get(647), DB and DB.Get(873)
    if not (destiny and destiny.speed == 3600 and destiny.stats.dps and destiny.stats.dps > 50) then
        fail("Destiny swings at " .. tostring(destiny and destiny.speed) .. ", the game says 3600")
    end
    if not (jordan and jordan.stats.int == 20 and jordan.stats.spi == 10) then
        fail("Staff of Jordan has " .. tostring(jordan and jordan.stats.int) .. " intellect, the game says 20")
    end
    local robe = DB and DB.Get(10001)
    if not (robe and robe.stats.int == 8 and robe.stats.spi == 14 and robe.ilvl == 42) then
        fail("an item the game agrees with changed (Black Mageweave Robe)")
    end
    print("game items: checked")
end

-- 38. Class spells the game does not have (Forever dropped Blessing of Light and Salvation) are not offered:
-- QoL/Spells.lua's data leaves out a spell the client says does not exist.
do
    local QoL = ns.QoL
    local Spells = QoL and QoL.Spells
    if not (Spells and Spells.Data and QoL.SetClassSpells) then fail("no QoL.Spells.Data") else
        local saved = C_Spell
        C_Spell = setmetatable({ DoesSpellExist = function(id) return id ~= 19977 end }, { __index = saved })
        QoL.SetClassSpells({ PALADIN = "40=19895:20000:2:19876,19977:20000:1" })
        local d = Spells.Data("PALADIN")
        if d.byId[19977] then fail("Blessing of Light (19977), not in the game, is still offered at the trainer") end
        if not (d.byId[19895] and #d.byLevel[40] == 1) then fail("a spell the game has was left out") end
        C_Spell = { GetSpellName = function(id) if id ~= 19977 then return "Spell " .. id end end }
        QoL.SetClassSpells({ PALADIN = "40=19895:20000:2:19876,19977:20000:1" })
        d = Spells.Data("PALADIN")
        if d.byId[19977] or not d.byId[19895] then fail("without DoesSpellExist, a spell with no name in the client is still offered") end
        C_Spell = saved
        local chunk = loadfile(ROOT .. "/AzerothRoute/QoL/ClassSpells.lua")
        if chunk then chunk("AzerothRoute", ns) end
        print("class spells the game lacks: checked")
    end
end

-- 39. A dungeon's Bosses tab reads like the game's Dungeon Journal: the bosses in a list on the left, the
-- selected one (the first, until another is picked) on the right with its quests and its drops shown.
do
    local DS, Dg = ns.UI and ns.UI.DungeonsSection, ns.Dungeons
    local key = "blackfathom-deeps"
    local bosses = Dg and Dg.Load() and Dg.Bosses(key) or {}
    if not (DS and DS.Show and #bosses > 2) then fail("no Dungeons section or no Blackfathom bosses") else
        DS.Show(key); ns.UI.Picker.Render(); DS.SetTab("bosses"); DS.Render()
        local S = DS.Shown()
        if S.layout ~= "journal" then fail("the Bosses tab is not a list and a detail") end
        if S.selected ~= 1 then fail("no boss is selected when the tab opens") end
        if S.loot ~= #(bosses[1].loot or {}) then fail("the first boss's drops are not shown without a click") end
        if not (DS.SelectBoss and DS.bossRows[1].Selected and DS.bossRows[1].Selected:IsShown()) then fail("the selected boss is not marked in the list") end
        local pick
        for i = 2, #bosses do if bosses[i].loot and #bosses[i].loot > 0 then pick = i break end end
        if DS.SelectBoss and pick then
            DS.SelectBoss(pick); DS.Render()
            S = DS.Shown()
            if not (S.selected == pick and S.loot == #bosses[pick].loot) then fail("picking a boss does not show its drops") end
            if DS.bossRows[1].Selected:IsShown() then fail("the boss picked before stays marked") end
        end
        DS.Open(key)
        if DS.Shown().selected and DS.Shown().selected ~= 1 then fail("another dungeon's page keeps the boss picked before") end
        DS.Home()
        print("boss journal: checked")
    end
end

-- 40. The selected boss is shown as itself, a model to turn, above its quests and drops; one the client has
-- not met yet is drawn once the server has told the client about it, not left empty.
do
    local DS, Dg, C = ns.UI and ns.UI.DungeonsSection, ns.Dungeons, ns.Compat
    local key = "blackfathom-deeps"
    local bosses = Dg and Dg.Load() and Dg.Bosses(key) or {}
    local first = bosses[1]
    if not (DS and DS.Show and first and first.npc) then fail("no Blackfathom boss with an NPC") else
        local cached, known = C.CreatureCached, false
        C.CreatureCached = function() return known end
        DS.Show(key); ns.UI.Picker.Render(); DS.SetTab("bosses"); DS.Render()
        local m = DS.BossModel and DS.BossModel()
        if not m then fail("the boss detail has no model") else
            local drawn
            m.SetCreature = function(_, id) drawn = id end
            if DS.Shown().model ~= "waiting" or m:IsShown() then fail("a boss the client has not met is drawn empty") end
            known = true
            M:RunTimers(2)
            if not (drawn == first.npc and m:IsShown()) then fail("the boss is not drawn once the client knows it") end
            if not (m._scripts.OnMouseDown and m._scripts.OnUpdate) then fail("the boss's model does not turn") end
            -- The wheel brings it closer and further, within bounds; another boss starts from the whole view.
            local dist, full
            m.SetCamDistanceScale = function(_, d) dist = d end
            m.SetPortraitZoom = function(_, z) full = z end
            local wheel = m._scripts.OnMouseWheel
            if not wheel then fail("the boss's model does not zoom") else
                wheel(m, -1)
                local start = dist
                wheel(m, 1); wheel(m, 1)
                if not (start and dist and dist < start) then fail("the wheel does not bring the boss closer") end
                for _ = 1, 40 do wheel(m, 1) end
                local near = dist
                for _ = 1, 80 do wheel(m, -1) end
                if not (near > 0 and dist > start and dist < 10) then fail("the zoom has no bounds") end
                local pick
                for i = 2, #bosses do if bosses[i].npc then pick = i break end end
                if pick then
                    dist, full = nil, nil
                    DS.SelectBoss(pick); DS.Render()
                    if not (full == 0 and dist and dist < start + 1e-9 and dist > 0) then fail("another boss does not start from the whole view") end
                end
            end
        end
        C.CreatureCached = cached
        DS.Home()
        print("boss model: checked")
    end
end

-- 41. A boss the game's encounter list spells otherwise is one boss: Blackfathom's Gelihast ("Geilhast" in the
-- list) in its encounter's place with its NPC, level and drops. Rares, events and optional ones are listed
-- after the bosses, under "Others".
do
    local DS, Dg = ns.UI and ns.UI.DungeonsSection, ns.Dungeons
    local key = "blackfathom-deeps"
    local bosses = Dg and Dg.Load() and Dg.Bosses(key) or {}
    local geli, misspelt = {}, false
    for i, b in ipairs(bosses) do
        if b.npc == 6243 then geli[#geli + 1] = i end
        if b.name == "Geilhast" then misspelt = true end
    end
    local g = bosses[geli[1] or 0]
    if misspelt or #geli ~= 1 then fail("Gelihast is listed twice: " .. #geli .. " with its NPC")
    elseif not (g.role == nil and g.encounter and g.level == 26 and #(g.loot or {}) == 5) then
        fail("Gelihast is not the encounter with its level and drops")
    end
    if DS and DS.Show then
        DS.Show(key); ns.UI.Picker.Render(); DS.SetTab("bosses"); DS.Render()
        local S, others = DS.Shown(), 0
        for _, b in ipairs(bosses) do if b.role then others = others + 1 end end
        if others == 0 then fail("Blackfathom has no rare, event or optional boss to list apart") end
        if S.others ~= others then fail("the others are not listed apart: " .. tostring(S.others)) end
        local seenOther = false
        for _, i in ipairs(S.list or {}) do
            if bosses[i].role then seenOther = true
            elseif seenOther then fail("a boss is listed after the others") break end
        end
        if not (S.list and #S.list == #bosses) then fail("the list does not hold every boss") end
        if not (DS.OthersHead and DS.OthersHead() and DS.OthersHead():IsShown()) then fail("no Others heading") end
        DS.SetTab("quests")
        if DS.OthersHead and DS.OthersHead() and DS.OthersHead():IsShown() then fail("the Others heading stays on another tab") end
        DS.Home()
    end
    print("boss others: checked")
end

print(failures == 0 and "OK" or (failures .. " failure(s)"))
os.exit(failures == 0 and 0 or 1)
