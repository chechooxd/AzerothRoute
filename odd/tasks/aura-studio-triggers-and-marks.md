# Feature: Aura Studio triggers, marks and list tools

- Branch: `claude/heuristic-moore-081f93`; merged into `master` at the end of the round (user's standing rule). No push.
- Test runner: `luajit Tests/<name>_check.lua`. Delivery: work-unit commits, `ask-on-risk` only if the user asks to publish.
- EverAuras (GPL-2.0) is read for how the client behaves; no code is copied.

## Specs

- **S1** "es general como EverAuras, que se pueda hacer algo para el paladin esta genial pero que para las otras clases igual se puedan hacer cosas": every option works for any class; ready-made auras exist for all nine.
- **S2** Weapon enchant trigger (oils, stones, poisons, imbues) for main hand, off hand and ranged: shows while it lasts, when it is missing or about to end, or always. No warning for a hand without a weapon.
- **S3** Cast trigger: what the player, target, focus or pet is casting, with its name, icon and time, also in a fight; optionally only what can be interrupted.
- **S4** Totem trigger: one of the four totems, while it stands, when it is missing or always.
- **S5** Marks on any bar ("0.4, 1.5, 30%"): seconds left on a timer, an amount on a power bar, a share of the bar with %, a percentage on a health bar. They hold in a fight, when the length is secret.
- **S6** The list on the left can be searched; an aura can change its place in its group (or its offset where the group places each aura freely); the empty groups go with one button.
- **S7** Ready-made auras for S2-S5: a set for any class and additions to each class's own.
- **S8** Shared strings and WeakAuras/EverAuras imports carry S2-S5.

## Tasks

- [x] T1 (S2, S3, S4, S8) engine triggers, share fields, import; inline; `0f0847b`, editor controls in the T3-T4 commit.
- [x] T2 (S5, S8) marks; inline; `0f0847b`, editor box and preview in the T3-T4 commit.
- [x] T3 (S6) list tools; inline; commit "edit the new triggers and marks, search and tidy the list".
- [x] T4 (S1, S7) ready-made auras, texts in nine languages; inline; same commit as T3.

## Log

- L1 (2026-12-23, user): "ya pero no te enfoques solo en paladin, es general como EverAuras, que se pueda hacer algo para el paladin esta genial pero que para las otras clases igual se puedan hacer cosas y ya con eso claro trabaja en las cosas que mencionas". The things mentioned: marks on the swing bar, list search + order inside a group + removal of empty groups, weapon enchant warning, target casts, totems.
- L2 (2026-12-23): costs and conditions for the ready-made auras, from the client's tables (`tools/gamedata -- dump SpellPower / SpellAuraRestrictions / SpellCastTimes`, 1.60.1.71619): energy 35 (Eviscerate, Ferocious Bite), 45 (Sinister Strike, Claw), 60 (Backstab, Ambush, Shred); rage 15 (Heroic Strike, Slam, Execute), 30 (Mortal Strike, Bloodthirst); under 20% health: Execute, Hammer of Wrath, Early Demise; Slam casts in 1.5 s, Aimed Shot in 2 s.
- L3 (2026-12-23): T1-T2 RED: `aura_triggers_check` 43 rules broken before the engine change, GREEN after. Found on the way: a cooldown begun in a fight stopped counting when the fight ended (runtime driver not started again); RED on 7ecbf57, GREEN now.
- L4 (2026-12-23): T3 RED: `aura_studio_ui_check` 4f-4g, GREEN after. A box also saves when it is left without Enter, on the aura it was typed for; Escape discards.
- L5 (2026-12-23): T4 RED: `aura_v2_engine_check` 2b-2c and `aura_v2_ui_check`, GREEN after. Bars without a spell go in their own "Bars" group, created only when used. Ready-made auras that follow no spell are told apart by unit, hand, totem or power, so a set adds each once. Suite: 67 checks pass.
- L6: only the client can confirm: marks, casts, totems and enchants with secret times in a fight.
