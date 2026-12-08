# Settings cleanup

Objective: every setting in one place, the game-interface pages under one advanced group, the object glow off by default.
Branch: feat/settings-cleanup. Delivery: ask-on-risk (local commits, merge into master, no push). Runner: luajit Tests/*_check.lua.

## Specs

- S1. A setting repeated on several pages keeps one home; the other copies are gone. Behaviour lives on the
  functional pages (precedence Questing, Guide, Map, Discovery, Quality of Life), look pages keep only their look
  settings. Kept: the Essentials tabs (a deliberate summary), inline extras on a look row (the on/off beside a
  size), and repeats inside one page (Route lines' colours, shown by line style). Sections and tabs left empty
  disappear (the options window already hides them).
- S2. The game-interface pages (Unit frames, Combat HUD, Meters, Chat, Aura Studio) sit under one group,
  "Game interface (advanced)", after Setup. Assumption: the group already existed with four of them ("Game
  interface"); Aura Studio had its own top tab.
- S3. qol.objectGlow (the world-object glow) is off by default; its help names the side effects of the client's
  interact targeting it turns on. Verified: the glow needs SoftTargetInteract=3 with keyboard and mouse, so the
  CVar stays while the glow is on.

- S4. No Essentials tab on the look pages: its rows repeated the page's own. The presets it held stand first
  on the page's first tab.
- S5. Quality of Life: the tab "Trackers & map" (only experience and instances left) is "Experience &
  instances"; "Hearth and travel" (one row left) joins "Flights" as "Flights and hearth"; the subtitle says
  what the page holds.

## Tasks

- T1 (S3) inline: halo default off + help. Done: 600c2ed.
- T2 (S1) inline: one home per setting (tools/fork/settings_homes.lua on AzerothRoute_Options/UI/Options.lua `add`). Done: 9c4080d.
- T3 (S2) inline: one advanced group. Done: 2347f74.
- T4 (S4, S5) inline: arrange() in tools/fork/settings_homes.lua. Done: 1edff98.

## Log

- L1 (2026-12-08, user): "analiza todos los ajustes por que creo qeu hay muchos o que se repiten o que no hacen
  nada o no se, revisalos todos" — then, on the plan (one place per setting, the interface pages grouped, the
  glow off by default): "Sí, aplícalo". On removing SoftTargetInteract=3 from the glow: "si".
- L2: audit: ~770 controls on 20 pages, ~700 stored values; no setting found that no code reads; 113 keys shown
  2-4 times (87 by the Essentials tabs, 37 keys across pages).
- L3: the options window's built-in pages (Guide, Map, Questing, ...) do not go through RegisterOptions, so the
  real count is 53 keys across pages, not 37 (the Guide page also repeated Arrow, Guide window, Route lines and
  Map pins settings). Tests/settings_homes_check.lua pins it.
- L4: the game-interface pages were already grouped ("Game interface"), Aura Studio aside as a solo tab; the
  audit missed it. Aura Studio joins the group: its editor now has the group's sidebar beside it (it was full
  width as a solo tab).
- L5 (2026-12-08, user): "dale porfa arregla todas las configuraciones, todos los addon qeu me inspire para
  azerothRoute estan en la ruta F:/addons, lo que necesito es que reorganices todo, si hay ajustes "duplicados"
  limpialos y bueno ya sabes el resto". Survey of RXPGuides, Zygor, FlareUI, EverAuras, FollowTheArrow: topical
  pages, appearance apart, profiles on their own page, no summary tab repeating a page's rows. Proposal: drop
  Essentials (79 repeated rows), tidy Quality of Life. User on dropping Essentials: "Sí, quítalas".
- L6 (2026-12-08): Classic hover fix 912a744. Loot sparkles: a graphics restart on switching them off (2ad4e20)
  was dropped at the user's request ("es como que el juego se crashea"); switching them off says in chat to
  close and reopen the game (cb8405c).
- L7 (2026-12-08, user, in game): hover, one home per setting, no Essentials, Quality of Life tabs, the
  advanced group, glow off by default and the sparkle notice: "1 ok, 2 ok, 3 ok, 4 ok, 5 ok, 6 ok, 7 ok".
  Feature closed.
