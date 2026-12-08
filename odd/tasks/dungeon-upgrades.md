# Dungeon upgrades (gear finder)

Objective: the Dungeons section ranks the dungeons for your level by the gear upgrades they drop for you, as Zygor's Gear Finder does.
Branch: feat/dungeon-upgrades. Delivery: ask-on-risk (local commits, merge into master, no push). Runner: luajit Tests/*_check.lua.

## Specs

- S1. A sidebar entry in the hub's Dungeons section, "Upgrades for you", under "For your level". Its view is the
  user's choice "Por mazmorra (Recomendado)": "Ranking de mazmorras por cuánto te mejoran. Cada una muestra sus
  objetos de mejora, con el jefe, la ranura, el % de mejora y la probabilidad de botín. Responde a «¿a qué
  mazmorra voy?»." Only the dungeons of your level range ("En los dos casos solo salen las mazmorras de tu rango
  de nivel"): the ones For your level lists.
- S2. An upgrade is a boss drop Gear scores above what you wear (Gear.CompareToEquipped: usable by your class,
  delta > 0, at least gear.minUpgrade percent). Assumption: a drop you can only wear a few levels later still
  counts (up to the dungeon's top level), marked with its level; dungeons rank by the sum over slots of the best
  upgrade's percent for that slot (an empty slot counts a fixed 25, more than 100 counts 100), best first;
  within a dungeon, items by gain; an item two bosses drop is listed once.
- S3. A dungeon's row opens its page (the existing journal page); an item row shows the game's tooltip on hover.
- S4. Strings in English with the 8 locales of Core/Identity.lua.

## Tasks

- T1 (S2) inline, done: Dungeons/Upgrades.lua (owned, create patch): DungeonUpgrades.Rank(dungeons, plevel).
- T2 (S1, S3) inline, done: UI/DungeonUpgrades.lua (owned) + patches on UI/Dungeons.lua (nav item, home render);
  patch list tools/fork/dungeon_upgrades.lua.
- T3 (S4) inline, done: translations (DUNGEON_UPGRADES_LOCALES), README.

## Log

- L1 (2026-12-08, user): "si me comparas contra zygor ahora mismo en cuando a funcionalidades que mejoren o
  ayuden a mejorar la experiencia, que funcionbalidades tiene que yo aun no ?" — then, after the quest log
  cleanup: "eso lo probare en otro momento, por ahora sigue con lo siguiente en la lista, y lod e guia de oro y
  subasta igual ayuda mucho". Choice: "Por mazmorra (Recomendado)".
- L2: verified gap: Gear scores items offline (Gear/ItemDB.lua, Gear.CompareToEquipped) and the dungeon pages
  show each boss's drops (Dungeons.Bosses(key).loot) with Gear's verdict on hover; no ranked list exists. Gold
  guides and auction tools come after this feature.
- L3: RED observed (Tests/dungeon_upgrades_check.lua: no ns.DungeonUpgrades), then GREEN: ranking, hub view
  (sidebar entry, rows, hover, row opens the page), translations. fork_patches_check 310 patches, 768 files
  identical; every Tests/*_check.lua passes. Pending: in-game check.
