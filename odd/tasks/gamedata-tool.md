Objective: a tool that reads the installed WoW Forever client's own tables and regenerates the addon's game data (talents first, then professions and the rest), so the data matches the build the player runs.
Branch: feat/gamedata-tool · Delivery: ask-on-risk · Runner: luajit Tests/<name>_check.lua (all at close); dotnet run --project tools/gamedata

## Specs

- S1 (L1): "Puedes hacer algún script o algo que analice los archivos del juego instalado en mi equipo, para poder tener actualizado todo eso, talentos, profesiones y demás?"
- S2 (L2, "Autorizado"): a .NET tool in tools/gamedata reads the local install (TACTSharp: CASC by FileDataID from WoWDBDefs' manifest; DBCD: DB2 tables with WoWDBDefs definitions, downloaded per table and cached). Downloads authorized: DBCD 2.3.1, TACTSharp 0.3.0-alpha (nuget.org), WoWDBDefs definitions (github.com/wowdev/WoWDBDefs).
- S3: talents first: the class trees (nodes, ranks, spells, names, spec column, tier, column, arrows, tier gates) come from the installed build's trait tables; the plans (ForeverDB and Icy Veins) keep working on them.
- S4: the generated data is an AzerothRoute file of its own (tools/fork/files), so the fork still regenerates identically from Polestar.
- Later (not this round): professions and the other data sets, one generator each in the same tool.

## Tasks

- T1 S2 inline — tool skeleton: open the install, load a table, `dump <table>` to CSV. — done (see L4)
- T2 S3,S4 inline — talents generator -> Talents/GameTree.lua; the addon uses it over the snapshot; tests. — done (see L5)
- T3 — README, .gitignore (cache, bin, obj), all checks, merge, in-game checklist. — done (22/22 checks; 271 patches, 763 regenerated files identical)

## Log

- L1 (2026-12-07): "Puedes hacer algún script o algo que analice los archivos del juego instalado en mi equipo, para poder tener actualizado todo eso, talentos, profesiones y demás?"
- L2 (2026-12-07): Found: install at C:\Program Files (x86)\World of Warcraft, product wowf, build 1.60.1.71309; Builds.lua's trees come from 1.60.1.70450 (Polestar's forge, not in this repo). Data is CASC (53 GB); dotnet 10 present. Proposal (TACTSharp + DBCD) and downloads approved: "Autorizado".
- L3: Probe: LoadLocal(wow, "wowf") loads the build; TraitNode 559, TraitTree 17, TraitNodeGroup 372, TraitEdge 99, TraitDefinition 665, SpellName 32159 rows read through DBCD.
- L4: T1 tools/gamedata (Game.cs: TACTSharp LoadLocal + WoWDBDefs manifest FDIDs + DBCD with GithubDBDProvider; Program.cs: dump/talents). TACTSharp pings Blizzard's CDNs on load (it reads the local storage first).
- L5: T2 RED load_check (nine classes still on the snapshot; Paladin Conviction not at Retribution 2/2), GREEN with Talents.cs + T.UseGameTree (Sources.lua). Findings: the game reuses node ids across builds (105331 was Holy's Unyielding Faith, now Retribution's), so plans move by spell; stray hidden copies far off the grid (Hunter 105003, 104982) left out; "VisualOnly" edges are not requirements (Druid Nature's Splendor/Majesty pair). Plan replay: on the snapshot 10 Icy Veins plans broke the rules (Paladin Holy 26 errors); on the game's tree only Druid balance, "Improved Starfire rank 3 after 2 of 2" (the game has 2 ranks; Icy Veins' plan spends 3). Splits are counted again on the game's tree (Paladin retribution 16/0/35 -> 18/0/33: Holy Conduit moved to Holy). Risk: item 6 for the panel's look; plan behaviour pinned by load_check.
