# Guides import
Objective: relicense AzerothRoute under GPL-3.0-only and ship the 0.4.1.1 guides of the GPL base code through an adapter.
Branch: a guides-import branch (merged and deleted) · Delivery: work-unit commits, merged into master · Runner: `luajit Tests/run_tests.lua`

## Specs
- S1: "sí, pasa a GPL-3 e importa las guías" — AzerothRoute is published under GPL-3.0-only (LICENSE, toc X-License, README), crediting the base code.
- S2: Import the base code's guides (its Guides, _Horde and _Alliance folders) so they appear in the Guide Center and run in the guide window, keeping their notices.
- S3: Leave out what the user agreed to exclude: `Legs.lua` (Leffe's maps) and QuestieDB data packs; strip spawn spots, crumbs and smart-target candidates (unused, unclear provenance).
- S4: Generated, reproducible: an import tool (`tools/import_*.lua <source dir>`, since removed) rewrites the data files.

## Tasks
- T1 (S1) inline: LICENSE, THIRD_PARTY.md, toc, README. done 9da6c03
- T2 (S2-S4) inline: import tool writing the imported guides under Guides/ + notices. done fb9e9dc
- T3 (S2) inline: guide adapter in Guides/ (guide/step/goal mapping, when/only conditions, faction gating, categories). done 66fc454
- T4 (S2) inline: Guide Center categories (Class, Reputation, Collectibles, Other), tests. done 66fc454 (an imported-guides test, 4 tests; 189 pass)

## Log
- L1 (2026-11-20): "sí, pasa a GPL-3 e importa las guías" (after: "las guias de [the base] las podemos usar para no? la licencia que el tiene es 100% free ? si es asi yo igual voy por ese camino").
- L2: The imported guides are compiled Lua tables (265 guides, 6780 steps, 28 goal kinds, 15 `when` kinds); an adapter maps them to Guide/Step/Goal objects instead of a lossy text conversion.
- L3: Built headless for both factions: Horde 176 guides / 4058 steps, Alliance 186 / 4297, ~0.1 s each, no build errors. Race/class lookups first returned nil (`a and f()` keeps one value); fixed and covered by the class-letter test.
- L4: Open: the old built-in guides stay next to the imported ones (duplicate zones); in-game check pending.
- L5 (2026-11-20): "Yes, hide them" - built-in Leveling\ and Professions\ guides are hidden from lists, search and suggestions once the imported guides load; open ones keep working; dungeons and gold stay.
