# The rest of Zygor: what AzerothRoute still lacks

Objective: the non-auction gaps against Zygor (map: Log L2), the four groups the user chose. Zygor's behavior is
reimplemented, never its code (proprietary; git-ignored study copy in .scratch/zygor-full and .scratch/zygor-auction).
Branch: feat/zygor-rest. Delivery: local commits per unit, merge into master on the user's word, merged branches
deleted. Runner: luajit Tests/*_check.lua (C:/Users/sergi/AppData/Local/Programs/LuaJIT/bin/luajit.exe). addon/ is
the source, edited directly (odd/tasks/standalone.md). The parent installs to the game (bash tools/install.sh) whenever there is something to test.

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
  unit's own new file (a LOCALES table applied to ns.L at load), not in Core/Identity.lua; code edited directly in
  addon/; new files loaded through the right .xml/.toc; the parent writes README and Log entries from the workers'
  reports. No mention of the old base addon anywhere (odd/tasks/standalone.md S3).

## Tasks

- T1 (S1a, S5) worker, worktree zr-trainer. Commit: 4b335d0
- T2 (S1b, S1c, S5) worker, worktree zr-step. Commit: a71f6c5
- T3 (S2, S5) worker, worktree zr-party. Commit: 9b99642
- T4 (S3a, S3b, S5) worker, worktree zr-craft. Commit: fe323f2
- T5 (S4, S5) worker, worktree zr-gold. Commit: 0c24aa3
- T6 parent: merges, README, suite, install, in-game list. Commit: 457127e
- T7 (S7) worker, worktree zr-model: the step model on hover, closable, an always-show option. Commit: 93d9250
- T8 (S8) worker, worktree zr-scan: the full scan reads every row and keeps it, with a diagnosis line. Commit: a6ffb4c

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
- L3 (parent): resumed after odd/tasks/standalone.md: no patches or fork copies; workers run one at a time, each
  in its own worktree (five at once ran the machine out of memory).
- L4 (T1, S1a, S5): QoL/Trainer.lua (+ QoL/TrainerText.lua with the LOCALES table, UI/TrainerPanel.lua): at the
  player's class trainer a panel lists the spells to learn with each cost, the total and the money, Learn per spell
  and Learn all (only on a click, never in combat; what the money does not cover is skipped and named). When new
  spells wait and a trainer of the player's class and side is within 100 yd: a card with Show me (else a chat line),
  once per level per trainer town, never in combat or with the trainer open. Engine.ClassTrainerPlaces() added (read
  only). Settings qol.trainerPanel and qol.trainerNear (on; no options switch yet). Tests/trainer_check.lua RED then
  GREEN; suite 34/34. In game: GetTrainerServiceInfo's value order on Forever (Engine.lua:15982 reads the 2nd value
  as the kind); quick successive purchases.
- L5 (T2, S1b, S1c, S5): QoL/StepExtras.lua (LOCALES, StepNpc, StepMacro) and UI/StepModel.lua: the step's NPC as a
  3D model beside the guide window with its name, drag to turn; qol.stepModel on, qol.stepModelCombat off; hidden
  with no NPC, with the window, and in combat unless asked; uncached creatures drawn when they arrive. Step macro
  "AzerothRouteStep" (per character) presses the step key; made only on a click (guide menu "Make step macro",
  Options button), CreateMacro once then EditMacro, PickupMacro, never in combat, a message when macros are full; at
  login a stale body is rewritten, a missing one never made. Options switches added. Tests/step_extras_check.lua RED
  then GREEN; suite 35/35. In game: one action per macro press (key-down on and off), the macro icon, the model's
  side and size, uncached NPCs.
- L6 (T3, S2, S5): Quests/PartyFollow.lua (LOCALES, follow and wait), hooks in Quests/Party.lua, a Wait here button in
  UI/PartyPanel.lua, /azerothroute party follow|wait, an Options switch (Questing > Quests > Party steps). Step
  sharing, the ahead/behind line and the prompted sync already existed. party.followLeader (off; turning it on is the
  consent): the leader's sync on the guide you have open is accepted without a prompt, and their steps ahead move you
  there; never backwards, never another guide, never a non-leader. Wait here: names who is behind; when every counted
  member (online, same guide, step known) reaches it, a chat line and the ready-check sound, once. Members without
  AzerothRoute named once and not counted. Tests/party_sync_check.lua RED then GREEN; suite 36/36. In game: the panel
  header with two buttons, the ready-check sound on Forever, a follow jump in combat.
- L7 (T4, S3a, S3b, S5): QoL/Craft.lua (LOCALES, Plan/Do) and UI/CraftButton.lua: on a profession craft step a
  button below the guide window crafts what the step still needs (Engine.CraftsLeft, read only), limited by the
  reagents in the bags; only on a click, never in combat; opens a closed profession window first
  (C_TradeSkillUI.OpenTradeSkill), crafts with C_TradeSkillUI.CraftRecipe, else DoTradeSkill. qol.craftButton (on).
  Treasure pins already existed (Rares/Pins.lua); Rares/Looted.lua marks looted ones (done quest if any, else this
  character's loot via LOOT_OPENED/GetLootSourceInfo, Codex treasures only), dimmed with "Looted <ago>" or hidden;
  rares.markLooted (on), rares.hideLooted (off); Options switches. Tests/craft_treasures_check.lua RED then GREEN;
  suite 37/37. In game: which craft API Forever has, professionID = skill line, the button's place,
  GetLootSourceInfo on chests, the dimmed pin; classic Enchanting's separate window is not handled.
- L8 (T5, S4, S5): Core/GoldGuide.lua (LOCALES, Crafting/PerHour) and UI/GoldGuide.lua: hub page "Gold guide" (World
  group). Crafting: known recipes read from the open profession window (merged per character), reagents at the
  cheaper of auction and merchant prices learned at merchants, products at auction less 5% or the merchant price,
  ranked by profit with the oldest price's age and AuctionScan.Quality; recipes missing a price counted as left out.
  Gathering: the route data has spots, not nodes or time, so gold per hour is measured per route (time while
  following it, items from gathering-node loot, once per node), shown after 10 min with nodes/h. Nothing buys,
  crafts or sells. Tests/gold_guide_check.lua RED then GREEN; suite 38/38. In game: the trade-skill API on Forever,
  GetMerchantItemInfo's values, GetLootSourceInfo on nodes, the page layout; idle time counts while following.
- L9 (T6, parent): settings switches for the trainer (qol.trainerPanel, qol.trainerNear) after the craft button,
  translated in TrainerText.lua's LOCALES; RED (trainer_check: "the settings offer a toggle for qol.trainerPanel")
  then GREEN; suite 38/38. T1-T5 merged on feat/zygor-rest and installed.
- L10 (user, in game): "el modelo 3D que aparece, me gustaria que solo fuera quizas un hover om que se pueda cerrar
  por que molesta que este ahi todo el rato, el escaneo de subasta es un desastre, no se escanea toda la subasta ni
  queda bien guardado, y por lo mismo el poner precio igual falla."
- L11 (parent, evidence): the player's SavedVariables (WTF/Account/<acct>/SavedVariables/AzerothRoute.lua):
  AzerothRouteDB.auctionScan["-Horde"] (realm part empty) holds two server days: the earlier 5583 items, today's
  (last 10:42) only 564: a stalled scan's partial read. Core/AuctionScan.lua readRow waits for every row whose
  hasAllInfo is false (asking the client to load its item) even though the row already carries its item id, buyout
  and quantity; with thousands of unloaded items the 30 s stall timeout ends the scan. SavedVariables are written
  only on logout or /reload.
- S7. (L10) The step NPC model: shown only while hovering the step in the guide window by default, with a close
  button; an option keeps it always shown; qol.stepModel still turns it off.
- S8. (L10) The full scan reads the whole house and keeps it; the prices it gives the sell flow come from it.
- L12 (T7, S7): UI/StepModel.lua: the model shows only while the pointer is on the guide window's step (OnEnter/
  OnLeave hooked with HookScript on the window, the step card's header, goal list and rows, and the model, plus a
  0.1 s watcher over the window) and hides 0.4 s after the pointer leaves both (crossing onto the model keeps it). A
  close button hides it until the next step, guide or tab. qol.stepModelAlways (off; "Always show it") keeps it
  shown, still closable. Tests/step_extras_check.lua RED then GREEN; suite 38/38.
- L13 (T8, S8, S5): Core/AuctionScan.lua (+ Core/AuctionScanText.lua). Causes confirmed: readRow waited for every
  row with hasAllInfo false though it carried item id, buyout and count; each frame looked only at the first 1000
  unread rows (loading rows at the head hid the rest); only rows read and count growth counted as progress; the end
  could come on a one-frame pause. Fix: rows with item id, buyout and count are read at once; only rows without an id,
  or unloaded without a buyout, wait (asked once); the cursor wraps; list updates, item loads, count changes and rows
  read are progress, and a scan fails only after 30 s of silence, keeping what it read; it starts on
  REPLICATE_ITEM_LIST_UPDATE and ends with every row read or skipped and the list settled. AuctionScan.Summary()
  saved per house; a chat line at the end with the counts and "Saved at your next logout or /reload."; /ar scan
  prints the last summary. Tests RED then GREEN; suite 38/38. Open: closing the house mid-scan still stores nothing.
- L14 (user): "como le hace zygor para el escaner de subasta ? y por que lo estamos haciendo distinto ?" Then chose
  "Ir directo al método de Zygor": "Quito la lectura sin esperar y hago exactamente lo que hace Zygor: esperar al
  aviso del juego, tolerar menos de 200 anuncios sin datos y cerrar a los 2 s. Lo más probado, sin suposiciones."
  Zygor's scan (.scratch/zygor-auction/Code-Forever/Scan.lua, read by the parent): rows without hasAllInfo (or link/
  name) are counted and the pass breaks (asking for the row sends it as a query to the server, its comment says);
  scanning resumes on REPLICATE_ITEM_LIST_UPDATE (scan_waits_for_RILU); at most QUERY_AT_FIRST (10000) / QUERY_AT_ONCE
  missing rows per pass; when fewer than 200 rows are missing a 2 s timer closes the scan with what it has
  (Scan.lua:705-709, 816-817, 879-889).
- S9. (L14) The full scan follows Zygor's method: rows are read only with their full data; missing rows break the
  pass and the scan resumes on the game's list update; under 200 missing rows, 2 s later the scan closes with what it
  has; no reading of incomplete rows. The summary, chat line and /ar scan stay.
- T9 (S9) worker, worktree zr-scan2: the full scan on Zygor's method. Commit: 6c489ec
- L15 (T9, S9, S5): Core/AuctionScan.lua on Zygor's method (its Scan.lua 63-79, 242-282, 445-530, 598-900): a row is
  read only with its full data and an item id (the read-at-once path and RequestLoadItemDataByID removed); the game's
  list update starts the reading; a pass stops after 10000 (first) / 2000 missing rows and the scan resumes on the
  next REPLICATE_ITEM_LIST_UPDATE from the first unread row; a pass with nothing missing ends it; under 200 missing,
  2 s after the last pass it closes done ("(N listings never arrived)"); 5 s without an answer = cooldown; 30 s without
  growth or an update = failed, keeping what it read. Summary, /ar scan, panel status, Abort and house close
  unchanged. Tests RED then GREEN; suite 38/38. Open: closing the house mid-scan stores nothing.
