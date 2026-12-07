Objective: the hub keeps fewer, fuller sections: small sections live inside the section they belong to.
Branch: feat/hub-sections · Delivery: ask-on-risk · Runner: luajit Tests/<name>_check.lua (all at close)

## Specs

- S1 (L1): "pero no solo te enfoques en el panel de talentos, sino en todo, por ejemplo rutas es una seccion muy pequeña, siento que si no se le agregan mas acciones se deberia unificar con otra seccion"
- S2 (L2): "ritmo igual, deberia ir en el personaje no ?"
- S3 (L3, chosen "Las tres"): Leveling pace goes inside Characters; Gathering routes and Rares become one section, "World" (Rares, Treasures, Seen, Gathering routes); Import (guides) goes inside Guides. The hub's top bar goes from 9 entries to 7: Guides, Lookup, Dungeons, Talents, Characters, World, Options.
- S4: a section joins another by declaring `group = "<key>"` (UI.RegisterSection): it leaves the top bar and becomes an entry in its group's sidebar, after the group's own entries; the top bar marks the group while it is open; every existing opener (Milestone's "Pace", the rail's Talents...) still works.
- Out of scope: the pages' own content (Pace, Routes and Import draw as before).

## Tasks

- T1 S3,S4 inline — Picker: group-aware rail, foot, sidebar and gamepad stepping (patches in tools/fork/hub_groups.lua); Pace (group Characters), Routes (group Rares), Import (group Guides); Rares' rail label "World"; test. — done (see L5)
- T2 — strings, README, all checks, fork regeneration, merge, in-game checklist. — done (22/22 checks; 270 patches, 762 regenerated files identical)

## Log

- L1 (2026-12-07): "pero no solo te enfoques en el panel de talentos, sino en todo, por ejemplo rutas es una seccion muy pequeña, siento que si no se le agregan mas acciones se deberia unificar con otra seccion"
- L2 (2026-12-07): "ritmo igual, deberia ir en el personaje no ?"
- L3 (2026-12-07): Audit (explorer): Pace keys its store by Alts.Key() (UI/Pace.lua:109), no nav; Routes ~3 rows and a button, no nav; both show a sidebar with only themselves (Picker.lua sectionNav). Rares has nav Rares/Treasures/Seen; Characters nav = one entry per character; Import is a foot section with a paste box. Proposal (9 -> 7) asked; answer: "Las tres (Recommended)".
- L4: Design. Import becomes an entry in the Guides sidebar (under its community guides) instead of a card on the guide list: the same mechanism as the other two, and the Guides page keeps its own layout. Files: UI/Picker.lua, Rares/View.lua, UI/Import.lua are Polestar files (patches); UI/Pace.lua, UI/Routes.lua are AzerothRoute's (tools/fork/files).
- L5: T1 RED load_check 24b (Pace/Routes/Import on the top bar, no P.GroupOf/P.SectionEntry), GREEN after Picker's `group` (patches in tools/fork/hub_groups.lua). Found on the way: the guide list header broke on a faction with no name (ns.FactionName nil) when Guides opened from Import's sidebar; it now skips it. "World" translated in 8 locales (HUB_LOCALES, Core/Identity.lua). Risk: item 6, the sidebars' layout and the top bar's marking are only checkable in the client.
