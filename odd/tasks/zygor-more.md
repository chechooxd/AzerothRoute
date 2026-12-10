# More Zygor gaps: notices, weapon, bank, off-spec, skinning and fishing routes

Objective: five more gaps against Zygor the user chose (map: odd/tasks/zygor-rest.md L2). Zygor's behavior is
reimplemented, never its code (study copy in .scratch/zygor-full). Branch: feat/zygor-more. Delivery: a commit per
unit, merge into master on the user's word, branches deleted. addon/ is the source, edited directly; no mention of
the old base addon anywhere (odd/tasks/standalone.md S3). Runner: luajit Tests/*_check.lua
(C:/Users/sergi/AppData/Local/Programs/LuaJIT/bin/luajit.exe). Workers one at a time, each in its own worktree.

## Specs

- S1. "mira me gustaria agregar historial de avisasos, volver a poner arma, sacar cosas del banco, mejoras de otra
  espec, desuello yn pesca en las rutas"
- S2. "historial de avisos": the addon's notices (toasts, cards, alerts) are kept in a saved list the player can open
  and read again (Zygor: NotificationCenter).
- S3. "volver a poner arma": when a quest makes the player equip a quest item in place of their weapon (or other
  gear), the previous item is put back when it is no longer needed (Zygor: Item-Quest re-equip). Never in combat.
- S4. "sacar cosas del banco": at the bank, the items the guide needs (step items, materials) are taken from the
  bank to the bags, on the player's click (Zygor: Inventory).
- S5. "mejoras de otra espec": gear upgrades judged for another specialization too (Zygor: Item-Upgrades off-spec).
- S6. "desuello yn pesca en las rutas": skinning and fishing in the gathering routes, like herbs and ore.
- S7. Conventions: English strings with the 8 locales in a LOCALES table in the unit's own new file; settings with
  switches in the options; test-first; nothing that spends gold, moves items or equips happens in combat.

## Tasks

- T1 (S5, S6) explorer: feasibility map (dual spec on Forever, skinnable creatures and fishing pool data). Commit: c8a73e5
- T2 (S2, S7) worker, worktree zm-notices. Commit: bc6a064
- T3 (S3, S7) worker, worktree zm-weapon. Commit: ec738ef
- T4 (S4, S7) inline on feat/zygor-more. Commit: 507cc9d
- T5 (S5, S7) inline on feat/zygor-more, after T1. Commit: 4b2226b
- T6 (S6, S7) inline on feat/zygor-more, after T1. Commit: 8221af3
- T7 parent: merges, README, suite, install, in-game list. Commit: 095d84f

## Log

- L1 (user): "mira me gustaria agregar historial de avisasos, volver a poner arma, sacar cosas del banco, mejoras de
  otra espec, desuello yn pesca en las rutas"
- L2 (explorer, T1): S5: no evidence of dual spec on Forever (Core/Compat.lua:347-359 reads the active group only);
  Zygor's off-spec on Forever is a second weight set the user picks (Item-Upgrades.lua:448-461, Item-ItemScore.lua:
  1267-1270). Every class has weights for its 3 specs (Gear/SpecData.lua, Gear.WeightsFor); compare() and its caches
  are tied to one set (Gear.lua:1415-1477); tooltip lines in Gear/Tooltip.lua:68-186. S6: routes (Core/Routes.lua,
  R.LINES = {182, 186}) from Core/GatherData.lua, which already holds 12 fishing-pool kinds with spots (skill 1, so
  KindsFor never matches them); no zone fishing-skill table; skinning has no data (no creature type, no skinnable
  flag, no skinning loot).
- L3 (user's answers): skinning "Dejarlo fuera por ahora (recomendado)"; off-spec "Solo la línea del tooltip".
  S5 now: a setting naming the off-spec (one of the class's specs); a tooltip line "Off-spec (<spec>): +N% upgrade"
  for items that upgrade the off-spec but not the main spec; no bag mark; Forever Leveling BiS and talent stats not
  applied to the off-spec. S6 now: fishing routes through pool spawn spots, zones by zone level; skinning left out.
- L4 (T2, S2, S7): UI/Notices.lua: notices recorded per character (CharState().notices, last 100, the same within
  60 s once, nothing while qol.noticeHistory is off) by post-hooks only: UI.Toasts.Place (banners, transport
  countdowns, While you're here, rare and treasure alerts), UI.ClassToast.ShowCard (cards, spell cards), ns.Print
  (chat notices, not replies to typed /ar commands). Window: newest first by day, filter, Clear asks first, a click
  points the arrow or reopens the guide. Guide menu "Notices (N new)", /ar notices, Options > Quality of Life >
  Notices (new tab). Tests/notice_history_check.lua RED then GREEN; suite 39/39.
- L5 (T3, S3, S7): QoL/Reequip.lua + QoL/QoL.xml + Options (Questing > Rewards & gear > Quest rewards, qol.reequip
  on by default): remembers gear replaced by a quest item (step item, QuestDB.IsItemNeeded, QuestDB.ItemQuests on
  active quest, or item class Quest), including off-hand emptied by a 2H quest item, in CharState().reequip; puts
  remembered gear back out of combat via QoL.Secure when no longer needed or quest item gone; clears memory if
  missing from bags or player equips another non-quest item; 8 locales + esES/esMX. Tests/reequip_check.lua OK;
  settings_homes_check + standalone_ids_check OK. Risk: none.
- L6 (T4, S4, S7): QoL/Bank.lua + UI/BankPanel.lua + QoL.xml + UI.xml + Options (Quality of Life > Vendors > Bags,
  qol.bankPanel on by default): at BANKFRAME_OPENED, lists needed items from current step open goals (incl. craft
  reagents), Engine.KeptItems and Engine.MaterialRows("rest") that sit in bank containers (-1, bank bags, unlocked
  reagent bank) with Take and Take all buttons beside BankFrame. Never moves items on open, in combat or with item
  on cursor; handles full stacks (UseContainerItem), partial splits (SplitContainerItem + PutItemInBackpack/
  PutItemInBag) and full bags; 8 locales + esES/esMX. Tests/bank_withdraw_check.lua RED then GREEN;
  settings_homes_check, skin_branches_check, standalone_ids_check OK. Risk: none.
- L7 (T5, S5, S7): Gear/OffSpec.lua + Gear.xml + Gear/Tooltip.lua + AzerothRoute_Options/Gear/Options.lua
  (Questing > Rewards & gear > Gear advice, gear.offSpec.<CLASS> default "none"): dropdown picks a second class
  spec; Gear.OffSpecLine adds "Off-spec (<spec>)   +N% upgrade · <Slot>" on item tooltips only when the item is
  usable, not equipped, NOT an upgrade for the main spec, and upgrades the off-spec using Gear.WeightsFor directly
  (no Forever Leveling BiS, no talent stats, no bag arrows). Own caches cleared on GEAR_UPDATED; 8 locales +
  esES/esMX. Tests/offspec_check.lua RED then GREEN; settings_homes_check, load_check, dungeon_upgrades_check,
  skin_branches_check, standalone_ids_check OK. Risk: none.
- L8 (T6, S6, S7): Core/RoutesText.lua + Core.xml + Core/Routes.lua + UI/Routes.lua + Core/GoldGuide.lua +
  UI/GoldGuide.lua + Options (Guide > Professions > Materials, professions.fishingRoutes on by default): added
  Fishing (356) to R.LINES; R.KindsFor matches all 12 pool kinds at rank > 0; R.Candidates & R.Build deduplicate
  coincident (x, y) pool spots and rank fishing zones by level proximity (gap asc, count desc, map asc);
  UI/Routes and UI/GoldGuide display Fishing routes when enabled; GoldGuide GATHER_SPELLS tracks fishing casts;
  8 locales + esES/esMX; skinning left out per L3. Tests/fishing_routes_check.lua RED then GREEN; gold_guide_check,
  settings_homes_check, skin_branches_check, standalone_ids_check, load_check OK. Risk: none.
- L9 (T7, parent): merged wt/zm-notices (efdfbc7; worktree/branch removed), committed & merged T3 wt/zm-weapon
  (ec738ef / 5ff7d70; worktree/branch removed), updated README.md (095d84f). Full suite 43/43 passed (0 failed)
  via Git Bash LuaJIT runner; installed to WoW Forever via tools/install.sh (all 21 addon folders installed).
  Ready on feat/zygor-more for in-game testing before merging to master. Risk: none.
- L10 (T5 fix, inline on feat/zygor-more): user reported off-spec line was not appearing on item tooltips in game.
  Investigation found two causes: (1) `off.old == 0 and not off.empty` (worn main-spec piece scoring 0 in off-spec)
  left `off.pct` nil and caused `Gear.OffSpecLine` to return nil even when `off.delta > 0`; (2) suppressing
  downgrades, same-as-equipped, and items also upgrading main spec hid the line on almost all hovered gear. User
  chose Option 1: always show the off-spec comparison line on usable non-equipped item tooltips alongside the main
  spec (upgrade, downgrade, same as equipped, empty slot, and "big upgrade" when `off.old == 0` with `off.delta > 0`).
  Updated `Gear/OffSpec.lua`, `AzerothRoute_Options/Gear/Options.lua` (help string + 8 locales), `README.md`, and
  `Tests/offspec_check.lua` (RED -> GREEN). Risk: none.
