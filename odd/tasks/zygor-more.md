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

- T1 (S5, S6) explorer: feasibility map (dual spec on Forever, skinnable creatures and fishing pool data). Commit: -
- T2 (S2, S7) worker, worktree zm-notices. Commit: bc6a064
- T3 (S3, S7) worker, worktree zm-weapon. Commit: -
- T4 (S4, S7) worker, worktree zm-bank. Commit: -
- T5 (S5, S7) worker, after T1. Commit: -
- T6 (S6, S7) worker, after T1. Commit: -
- T7 parent: merges, README, suite, install, in-game list.

## Log

- L1 (user): "mira me gustaria agregar historial de avisasos, volver a poner arma, sacar cosas del banco, mejoras de
  otra espec, desuello yn pesca en las rutas"
- L4 (T2, S2, S7): UI/Notices.lua: notices recorded per character (CharState().notices, last 100, the same within
  60 s once, nothing while qol.noticeHistory is off) by post-hooks only: UI.Toasts.Place (banners, transport
  countdowns, While you're here, rare and treasure alerts), UI.ClassToast.ShowCard (cards, spell cards), ns.Print
  (chat notices, not replies to typed /ar commands). Window: newest first by day, filter, Clear asks first, a click
  points the arrow or reopens the guide. Guide menu "Notices (N new)", /ar notices, Options > Quality of Life >
  Notices (new tab). Tests/notice_history_check.lua RED then GREEN; suite 39/39.
