# The rest of Zygor: what AzerothRoute still lacks

Objective: the non-auction gaps against Zygor (map: Log L2), the four groups the user chose. Zygor's behavior is
reimplemented, never its code (proprietary; git-ignored study copy in .scratch/zygor-full and .scratch/zygor-auction).
Branch: feat/zygor-rest. Delivery: local commits per unit, merge into master on the user's word, merged branches
deleted. Runner: luajit Tests/*_check.lua (C:/Users/sergi/AppData/Local/Programs/LuaJIT/bin/luajit.exe); full fork
check: PATH="/c/Users/sergi/AppData/Local/Programs/LuaJIT/bin:$PATH" luajit Tests/fork_patches_check.lua
"F:/addons/Polestar-0.4.1.1". The parent installs to the game (bash tools/install.sh) whenever there is something to test.

## Specs

- S1. "Entrenador + modelo 3D + macro del paso (S)": "Puntos 2, 3 y 4: pequeños y útiles mientras subes de nivel."
  - S1a. "Entrenador: botón para aprender los hechizos nuevos y aviso de «tienes hechizos nuevos, hay un entrenador
    cerca»". Training only on the player's click (it spends gold), never automatic.
  - S1b. "Modelo 3D del PNJ del paso junto a la guía".
  - S1c. "Macro del paso para arrastrarla a tus barras".
- S2. "Sincronizar el grupo con el paso del líder (M)": "el grupo sigue el paso del líder, se ve quién va adelantado
  o atrasado y se puede esperar al grupo".
- S3. "Fabricar + tesoros en el mapa (S–M)":
  - S3a. "Botón de fabricar en los pasos de las guías de profesiones".
  - S3b. "Tesoros en el mapa, marcando los ya recogidos".
- S4. "Guía de oro: rentabilidad de fabricar y oro/hora (M)": "Guía de oro: rentabilidad de fabricar, con los precios
  de subasta que ya tenemos" and "Oro por hora en las rutas de recolección".
- S5. Conventions: English strings with the 8 locales (es, deDE, frFR, ptBR, ruRU, koKR, zhCN, zhTW) kept in the
  unit's own new file (a LOCALES table applied to ns.L at load), not in Core/Identity.lua; Polestar files changed only
  through find/replace patches in the unit's own tools/fork/<unit>.lua; AzerothRoute-owned files with identical
  copies in tools/fork/files/; full fork check identical; the parent adds each tools/fork/<unit>.lua to
  tools/fork/patches.lua's list and writes README and Log entries from the workers' reports.

## Tasks

- T1 (S1a, S5) worker, worktree zr-trainer. Commit: -
- T2 (S1b, S1c, S5) worker, worktree zr-step. Commit: -
- T3 (S2, S5) worker, worktree zr-party. Commit: -
- T4 (S3a, S3b, S5) worker, worktree zr-craft. Commit: -
- T5 (S4, S5) worker, worktree zr-gold. Commit: -
- T6 parent: merges, patches list, README, suite, fork check, install, in-game list. Commit: -

## Log

- L1 (user): "eso es solo respecto a subasta pero y al resto ?" Then chose all four groups (S1-S4).
- L2: explorer map (Zygor modules vs addon/ code; the old odd/tasks closures were on the AzerothRoute 1 engine, so
  status was judged from the current code). Gaps: party step-sync (Quests/Party.lua has quest counts only); trainer
  (QoL/ClassSpells.lua data, Core/ClassTrainers.lua places, no BuyTrainerService, no nearby reminder); step NPC
  model (models exist in UI/Preview.lua:53-98, QoL/Buttons.lua:2312); step macro (no CreateMacro/EditMacro; buttons
  are key-bound in QoL/Buttons.lua, QoL/QuickBind.lua); craft button (no CraftRecipe/DoTradeSkill; materials in
  Core/Materials.lua, Core/GameCrafts.lua); treasures (flag in Lookup/Codex.lua:367, only in Lookup searches; rares
  have Rares/Pins.lua); gold guide (no profit or gold/hour anywhere; auction prices in Core/AuctionScan.lua,
  Core/Materials.lua; gathering loops in Core/Routes.lua, UI/Routes.lua). Zygor refs: .scratch/zygor-full/Sync.lua,
  Skills.lua, CreatureViewer.lua, MacroGuide.lua, Profession code in Code-Forever, Poi.lua, GoldUI/ (+
  .scratch/zygor-auction/GoldUI/Gold.lua).
