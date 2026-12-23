# Feature: Aura Studio cooldowns and editor

- Branch: `claude/heuristic-moore-081f93`; merged into `master` at the end of the round (user's standing rule). No push.
- Test runner: `luajit Tests/<name>_check.lua`. Delivery: work-unit commits, `ask-on-risk` only if the user asks to publish.
- EverAuras (GPL-2.0) and FlareUI (MIT) are read for how the client behaves; no code is copied.

## Specs

- **S1** "por ejemplo cuando voy a apelear con mi paladin y tiro sentencia en el icono de aura no sale el contadon ni nada que indique cuanto falta para reutilizarlo": in combat a cooldown aura shows the sweep, the numbers and the dimmed icon until the spell is ready again, without the global cooldown counting as the spell's.
- **S2** Auras that depend on a cooldown (shown on cooldown, shown when ready, `available`, collapsed groups) appear, hide and take their place during combat, also when the cooldown ends (the game sends no event for that).
- **S3** "no se siente que se aplicaron bien las configuraciones y creacion de auras": what the editor offers works, and what the engine can do is offered: when a cooldown shows, item cooldowns with numbers, numbers in minutes and hours, sound alerts, timer/sweep/stacks/name switches, power type, swing hand, the aura half of Cooldown + Aura, icon height.
- **S4** A new aura is visible and lands in a group of the player's class (or on its own); a template whose group was deleted brings its group back; options that do nothing for a trigger are not shown for it.
- **S5** "esto deberia ser un listado": the group of an aura is picked from a list, not from a cloud of buttons.
- **S6** Unlearned ranks in the spellbook do not count as known spells.

## Tasks

- [x] T1 (S1, S2) duration text binding + cooldown reader and drawing + end-of-cooldown watcher + layout in combat; inline.
- [x] T2 (S3, S6) sounds, item cooldowns, number format, known ranks; inline.
- [x] T3 (S3, S4, S5) editor: group list, cooldown show option, per-trigger options, new aura and template groups, texts; inline.

## Log

- L1 (2026-12-23, user): "esto deberia ser un listado, y revisa a profundidad el addon EverAuras que esta en la ruta F:/addons ya que no se siente que se aplicaron bien las configuraciones y creacion de auras ademas de que por ejemplo cuando voy a apelear con mi paladin y tiro sentencia en el icono de aura no sale el contadon ni nada que indique cuanto falta para reutilizarlo" (with a screenshot of the Group section of the Actions tab: 23 group buttons).
- L2 (2026-12-23): causes found by reading the code against EverAuras and FlareUI: `isCooldownActive` answered "no" when `isActive` was true and the length secret (combat); `CC.BindDurationText` passed arguments to `CreateDurationTextBinding`, which takes none; the sweep was drawn as a buff's; nothing woke the aura when a cooldown ended; `layoutGroups` never ran in combat; `AddAuraSound` got a table the client does not accept.
- L3 (2026-12-23): sound files behind the sound kits, from the client's `SoundKitEntry` table (`tools/gamedata -- dump`): 8959 -> 567397, 8960 -> 567409, 12889 -> 567458, 3175 -> 567416.
- L4 (2026-12-23): T1 and T2 done in one commit (they share the cooldown reader). RED: `Tests/aura_cooldown_check.lua` failed on every rule before the change; GREEN after it, suite 66/66. The mocks of `combat_core_check`, `unit_frames_check` and `aura_studio_engine_check` had the wrong shape of `CreateDurationTextBinding` and `AddAuraSound`, which hid the defects: they now follow the client.
- L5 (2026-12-23): T3 done. RED: `Tests/aura_studio_ui_check.lua` failed on the group list; GREEN after it, suite 66/66. Checked with a copy of the user's saved auras (103 auras, 29 groups, 15 of them empty): the list shows the paladin kit's groups under the kit's name and the empty ones last, and "+ New aura" lands in the kit's rotation group. Judgement in a fight can only be confirmed in the client.
