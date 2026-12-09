# AzerothRoute standalone

Objective: AzerothRoute is its own addon: no build from another addon, no mention of it anywhere but the one legal
notice the GPL-3.0 requires. Branch: feat/standalone (from master). Delivery: local commits per unit, merge into
master on the user's word, merged branches deleted. Runner: luajit Tests/*_check.lua
(C:/Users/sergi/AppData/Local/Programs/LuaJIT/bin/luajit.exe). The parent installs to the game when there is
something to test.

## Specs

- S1. "no quiero que tome nada de polestar, AzerothRoute ya es un addon totalmete aparte no quiero ni que se mencione
  polestar, ese tools/fork_plestar eliminalo, no lo quiero ni ver."
- S2. The user's choice: "Independizar y borrar todo salvo el aviso legal (recomendado)": "Fuera fork_polestar,
  tools/fork y su prueba; addon/ es el código fuente. Se quita Polestar de código, juego, README y documentos. Solo
  queda el aviso de copyright en LICENSE, THIRD_PARTY.md y NOTICE.txt."
- S3. Kept, legally required, and only these (user: "Conservarlos donde la licencia lo exige (recomendado)": "El
  nombre queda solo en avisos legales: LICENSE, THIRD_PARTY.md, NOTICE.txt, las cabeceras de copyright de ~10
  archivos de Nav, la licencia de Nav y la cadena de permiso de los datos. Nada en el juego, en los comentarios ni en
  los documentos."): the copyright line in LICENSE, one entry in THIRD_PARTY.md, NOTICE.txt in the addon folders,
  the copyright and modification headers of the source files that carry one (Nav/Routing/*.lua, Nav/Nav*.lua,
  Maps/RouteLines.lua, Maps/RouteStrokes.lua), AzerothRoute_Nav/LICENSE,
  and the permission chain in the data licences (LICENSE-DATA.txt, CREDITS.md). Their wording is legal only (no build
  or feature talk). Nothing else names it. Git history is not rewritten.
- S4. Nothing the player has breaks: saved settings and data keep loading; features that exist only to read or
  talk to that other addon are removed, each listed in the Log.

## Tasks

- T1 (S2) explorer: map of every mention by kind (functional vs text) and of the tests/tools that read tools/fork.
- T2 (S1, S2) worker: move tools/fork/{assets,icyveins,icyveins.lua,make_*.lua} to tools/art and tools/icyveins;
  delete the fork tool (tools/fork_*.lua), tools/fork/, Tests/fork_patches_check.lua; fix the tests and tools/gamedata that
  read them; README build section. Commit: 2f4731d
- T3a (S3, S4) worker: stored ids renamed with migration and aliases (skin, presets, pack, bag widgets, media). Commit: 4146448
- T3b-T3d (S3) workers, sequential: comments and texts by folder (explorer split U2-U4). Commit: -
- T4 (S3) tests, tools, README, CHANGELOG, docs, odd/tasks scrub; legal notices only in the S3 places. Commit: -
- T5 parent: suite, a final grep that finds the name only in the S3 places, install, merge on the user's word.
- Paused: odd/tasks/zygor-rest.md (branch feat/zygor-rest) resumes after this, editing addon/ directly.

## Log

- L1 (user): "no quiero que tome nada de polestar, AzerothRoute ya es un addon totalmete aparte no quiero ni que se
  mencione polestar, ese tools/fork_plestar eliminalo, no lo quiero ni ver."
- L2 (parent): measured: 303 files / 1908 lines in addon/, 16 in tools, 8 tests, 25 docs; that addon is GPL-3.0-only
  and addon/ is built from its code, so its copyright notice must stay (explained to the user, who chose S2).
- L3 (explorer, T1): no code talks to the other addon; no globals, SavedVariables or bindings carry the name. Stored
  IDs carry it: the old house skin id (ui.skin default, presets in Pins/Buttons/Toasts/Trackers options, profiles),
  the experimental pack id (guide ids), bag corner widget ids, the map medallion texture.
  ~1,600 comment lines. tools/fork/ also holds sources still used: assets (art), icyveins data, make_*.lua art
  generators; tests compare addon/ to tools/fork/files and read tools/fork/assets and icyveins; tools/gamedata writes
  a second copy into tools/fork/files. Legal notices also in Nav source headers, AzerothRoute_Nav/LICENSE and the
  data-licence permission chains.
- L4 (user): legal notices kept where the licence requires them (S3 rewritten). Parent's technical choices: stored
  ids are renamed with a migration of saved values and aliases for old ids, so settings, guide progress and bag
  layouts keep working; tools/fork sources move to tools/art and tools/icyveins before the rest is deleted.
- L5 (worker, T2): tools/fork/{assets,make_*.lua} moved to tools/art and {icyveins.lua, icyveins/*.txt} to
  tools/icyveins (luajit tools/icyveins/icyveins.lua regenerates addon/AzerothRoute/Talents/IcyVeins.lua).
  the fork tool, the rest of tools/fork and Tests/fork_patches_check.lua removed; 12 tests' comparison
  blocks with tools/fork removed (no other assertion touched); load_check and game_skypatrol read tools/art and
  tools/icyveins; tools/gamedata writes only into addon/ (dotnet build: 0 errors); README build section rewritten.
  Suite 32/32. Mentions of tools/fork left in CHANGELOG.md, THIRD_PARTY.md, addon/ comments, IcyVeins.lua's header
  and the 19 NOTICE.txt files: T3/T4. Art regenerated in tools/art must be copied into addon/ by hand.
- L6 (worker, T3a): stored ids renamed: skin, icon pack and preset ids -> "azeroth"; experimental pack
  id -> "azerothroute-experimental" (guide ids with it; old pack ids stay reserved); bag widgets
  ids -> azerothroute_*; Gear source, Party row flag, the options sample id, Report's version function, the
  Nav cost class; the map medallion -> Media/Map/medallion-azeroth.tga. Core/Ids.lua migrates at ADDON_LOADED,
  before profiles load: saved tables re-keyed once (renamedIds = 1); settings migration "standaloneIds" moves
  ui.skin, nav.mapIcons and the skin-variant key on every profile and old profile strings. Old ids still work as
  aliases. The bag addon's own corner layout can't be migrated: moved markers go back to their default corner. New
  Tests/standalone_ids_check.lua (RED 32 failures, then GREEN); 9 tests updated to the new ids; suite 33/33. Left:
  Ids.lua's alias table (needed by the migration; removable once old saves are gone), the in-game credit line
  (removed in T3b per S2), end-of-line comments.
- L7 (worker, T3b U2): Core, Gear, Lookup, Maps, Rares, Talents, Alts, Dungeons, Games (74 files, ~450 comment lines)
  and AzerothRoute/README.txt no longer name it; fork-build comments point to tools/art and tools/icyveins; the
  in-game credit is gone (Identity.lua's translation by the worker, the Options credits line by the parent) and
  load_check allows no in-game string naming it. Left: Core/Ids.lua's alias table and the third-party notices in
  Maps/RouteLines.lua:16 and Maps/RouteStrokes.lua:13 (kept intact, S3). Suite 33/33. NOTICE.txt needs a
  legal-only rewrite (T4).
- L8 (worker, T3c U3, 9c07584): UI, Nav, Theme, QoL, Quests and Rares no longer name it (110 files, ~650 comment
  lines); generated-file headers say "Generated from <sources>. Do not edit by hand."; Fitz credits dropped. Removed
  feature: the old base's founder alert (card + target-and-wave macro; setting rares.founder, default off); old saves
  keep rares.founder/founderAt, unread. Kept (S3): the Cillian Berragan "Portions Copyright ... adapted for ..."
  lines in Nav/Alerts, Journey, Nearby, Prompts, Transit, TravelData, Walk (x2), UI/JourneyPanel.lua:39,
  QoL/Flight.lua:25. An outside checkout to master at 20:13 interrupted the first run (reverted by the worker; the
  rerun used an isolated worktree). Suite 33/33.
- L9 (worker, T3d U4, d6269c4): Options, Codex, Nav, QuestDB/ItemDB/Guides/Experimental and the 9 locale packs no longer
  name it (90 files; 373 dead locale lines deleted, ~200 comment lines rewritten); the founder's 8 unused locale keys
  and Media/UI/founder-emblem.tga removed; ClientInfo.lua's header rewritten; Fitz credits dropped (Talents.lua:39 by
  the parent). Game NPC names like "Fitzwrench" stay (game data). Kept (S3): Ids.lua aliases, the copyright and
  "adapted for" headers, LICENSE/NOTICE/LICENSE-DATA/CREDITS. For T4: line 1 of AzerothRoute_Nav/Routing/Path*.lua
  headers (legal-only wording), the tools/gamedata generators that write the Names/Subzones headers. Suite 33/33.
- L10 (worker, T4, 3dc03d4): tests, tools, README, CHANGELOG and odd/tasks no longer name it (odd/tasks renamed
  azerothroute-2-base.md, guides-import.md, ui-parity.md); load_check keeps its in-game string guard. Legal-only
  wording: LICENSE's modified-version paragraph, THIRD_PARTY.md's single entry, the 21 NOTICE.txt files, the data
  licences (permission chains verbatim), Nav CREDITS.md and LICENSE, the Path*.lua headers. addon/AzerothRoute/LICENSE
  (the original licence file shipped with the code, with its own notices) is kept as it is (S3). Suite 33/33.
