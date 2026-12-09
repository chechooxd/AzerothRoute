# AzerothRoute_Nav: credits

The walking router in this folder started from
[Shortest Path Forever](https://github.com/cjber/shortest-path-forever) by
**Cillian Berragan** ([cjber](https://github.com/cjber),
[cillian.dev](https://cillian.dev)), used with his permission:
"Definitely feel free to use my pathing logic, really appreciate you asking
me as well! Feel free to contribute" (2026-10-15). His permission, given
directly to Fitz, is recorded in
[shortest-path-forever#143](https://github.com/cjber/shortest-path-forever/issues/143).
Thank you, Cillian.

## What came from Shortest Path Forever

Version 1.16.0, commit
[b1ad5bd](https://github.com/cjber/shortest-path-forever/commit/b1ad5bd4bf579c781937af0e25f5233cc94b3726),
GPL-3.0-or-later, Copyright (C) 2026 Cillian Berragan.

**The router.** Polestar's walking router started from Shortest Path Forever
v1.16.0 by Cillian Berragan; Polestar modified it since 2026-10-16 and
AzerothRoute since 2026-11-20. `Routing/PathGrid.lua`, `Routing/Path.lua` and
`Routing/PathJobs.lua` began as his files of that commit and have been changed
since. Each keeps his copyright and the GPL notice under a header line saying
where it started.

**Ported from version 1.33.0** (commit
[863815c](https://github.com/cjber/shortest-path-forever/commit/863815c6314f3143f6e52fa43fe4453c3d2b1dde),
GPL-3.0-or-later, with the same permission), each credited in its file: only
ground a player can reach (his v1.24.8, from his `tools/baker/gen_nav.py` and
`tools/baker/places.lua`), ledge drops (his v1.31) and spawn heights where
floors overlap (his v1.30, `Routing/Path.lua`'s spawnHeight, from his
`tools/gen_heights.py` and `tools/bake_heights.lua`).

## The walking maps

The walking maps of Eastern Kingdoms (`Nav/Nav0*.lua`), Kalimdor
(`Nav/Nav1*.lua`) and Zephras Isle (`Nav/Nav2991*.lua`, his until
2026-10-16) are Polestar's, in a map format grown from his format, written by
a port of his `tools/baker/gen_nav.py` and `tools/pack_nav.py` (Portions
Copyright (C) 2026 Cillian Berragan, GPL-3.0-or-later, used with his
permission). `Nav/Chokepoints.lua` is Polestar's too.

Also adapted from his work (v1.15.0, GPL-3.0-or-later, with the same
permission), outside this folder, each file saying so at its top:

- `addon/AzerothRoute/Maps/RouteStrokes.lua`: from his `UI/Strokes.lua` and
  `UI/FlightLines.lua`.
- `addon/AzerothRoute/Maps/RouteLines.lua`: from his `UI/Route.lua`.
- `addon/AzerothRoute/Nav/Prompts.lua`: from his `UI/Arrow.lua` and
  `Journey/Journey.lua`.
- `addon/AzerothRoute/Nav/Alerts.lua`: from his `UI/Alert.lua`.
- `addon/AzerothRoute/QoL/Flight.lua`: from his `Transport/Taxi.lua`.
- `addon/AzerothRoute/Nav/Journey.lua`: from his `Journey/JourneyInput.lua`,
  `Core/API.lua`, `Core/TomTom.lua` and `Core/Way.lua`.
- `addon/AzerothRoute/Nav/Nearby.lua`: from his `UI/Nearby.lua`.
- `addon/AzerothRoute/UI/JourneyPanel.lua`: from his `UI/Tracker.lua` and
  `Journey/JourneySteps.lua`.
- `addon/AzerothRoute/Nav/Transit.lua`: from his `Transport/Model.lua`,
  `Timetable.lua`, `Observer.lua`, `Sync.lua` and `Teleports.lua`.
- `addon/AzerothRoute/Nav/Walk.lua`, which also carries his copyright notice.

## Leffe's navigation maps

The surfaces, floors, ground classes, zones, entrance graph and the jumps and
drops in these walking maps (maps format 5) are **Leffe's navigation maps**,
used with his permission. Polestar added the area names of the floors and
`Nav/Chokepoints.lua`. Thank you, Leffe.

## Licence

Everything in this folder is GPL-3.0-or-later (`LICENSE`). Polestar's
guide-pack exception does not apply here, and nothing from this folder goes
into a guide pack.
