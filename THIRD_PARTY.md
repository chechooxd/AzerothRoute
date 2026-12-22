# Third-party components and data

AzerothRoute is licensed under the GNU General Public License, version 3 only (see LICENSE).
The components below keep their own licences and notices: each `addon/` folder carries a `NOTICE.txt`;
`addon/AzerothRoute/LICENSE` (Shortest Path Forever and CMaNGOS portions), `addon/AzerothRoute_Nav/LICENSE`
and `CREDITS.md`, the fonts' OFL texts in `addon/AzerothRoute/Media/Fonts/`, each language folder's
`CREDITS.md` and `LICENSE-DATA.txt`, and the guide and item data notices (`LICENSE-DATA.txt`) travel with them.

## Polestar

- Source: Polestar 0.4.1.1, https://github.com/fitzforge/polestar.
- Copyright (c) 2026 The Polestar authors. Licence: GPL-3.0-only.
- AzerothRoute is a modified version of it.

## Shortest Path Forever

- By Cillian Berragan, https://github.com/cjber/shortest-path-forever. Licence: GPL-3.0-or-later.
- Used in: the walking router and route lines (`addon/AzerothRoute_Nav/`, and the
  files `addon/AzerothRoute/LICENSE` names).

## Icy Veins

- Talent plans: the level-by-level leveling talent builds and talent trees of Icy Veins' WoW Forever
  guides (https://www.icy-veins.com/wow-forever/leveling-guides), credited and linked per spec in the
  plan's Source line. Only the talent choices and tree facts are used, no guide text.
  Kept in `tools/icyveins/` and generated into `addon/AzerothRoute/Talents/IcyVeins.lua`.

## Data

The guides, names and item data carry facts from the sources each `LICENSE-DATA.txt` lists: EG Link
output for World of Warcraft: Forever (data from Efficient Games, https://efficient.games, CC BY 4.0),
the Forever TrinityCore world database (GPL-2.0), CMaNGOS classic-db (GPL-3.0), pfQuest (MIT),
QuestieDB facts (in the guide, QuestDB, Codex and Experimental packs; its
maintainers ask that QuestieDB be treated as all rights reserved), and Blizzard client tables.
Where bosses stand on the dungeon floor plans follows the spawn points and portals of the AzerothCore
world database (https://github.com/azerothcore/azerothcore-wotlk, GPL-2.0); only those numbers are used.
AzerothRoute would remove any of them on a rights holder's request.

## PrettyTooltip

- Source: PrettyTooltip 1.5.2. Copyright (c) 2026 FallenShard. Licence: MIT (see [addon/AzerothRoute/Media/Tooltips/LICENSE-PrettyTooltip-MIT.txt](addon/AzerothRoute/Media/Tooltips/LICENSE-PrettyTooltip-MIT.txt)).
- Adapted natively into `addon/AzerothRoute/Tooltips/`, `addon/AzerothRoute/Media/Tooltips/`, and `addon/AzerothRoute_Options/UI/Looks/Tooltip{Samples,Studio}.lua`.

## Vendored Libraries

Bundled under `addon/AzerothRoute/Libs/` (listed in `addon/AzerothRoute/NOTICE.txt`):
- **LibStub** — Public Domain (Kaelten, Cladhaire, ckknight, Mikk, Ammo, Nevcairiel, joshborke).
- **LibDeflate 1.0.2** — zlib License, Copyright (C) 2018-2021 Haoqian He (`addon/AzerothRoute/Libs/LibDeflate/LICENSE.txt`).
- **LibSerialize** — MIT License, Copyright (c) 2020 Ross Nichols.
- **AceSerializer-3.0** — BSD License, Ace3 Development Team.
