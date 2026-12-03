# AzerothRoute UI/UX & Native Edit Mode Overhaul
Branch: `feat/ui-ux-overhaul` (base: `9586e4f` on `master`)
Goal: Reorganize Options menus with a dedicated **Game interface** (`Interfaz de juego`) top-bar section, fix shell/widget bugs, integrate AzerothRoute movers natively into Blizzard's WoW Edit Mode (FlareUI-style, zero taint), and polish remaining UI modules.

## Specs
- S1: Reorganize Options menus: promote 1-page `About` group to solo top-bar section (`solo = true`); collapse 1-control sections in `Integrations` (`Spoken`, `Shortest Path Forever`, `Flight games`, `Questie`) into `Compatible addons`, and collapse 1-control `Cooldowns` section in `Combat HUD` into `Resources & cooldowns`.
- S2: Add dedicated `Game interface` (`Interfaz de juego`, `key = "interface"`) top-bar section separate from guide-panel `Look` (`Aspecto`), moving `UnitFrames` (`31`), `Chat` (`32`), `Meters` (`33`), and `Combat HUD` (`34`) there (`group = "interface"`), with `Aura Studio` at `order = 40` (`group = "auras"`, `solo = true`).
- S3: Fix all `Look` (`20..27`) and `interface` (`31..34`) page `order` ties, distinct TGA icons, and missing subtitles.
- S4: Fix shell/Options bugs: `W.ShellTitle` respecting docked search `psSubtitleW`, `Install` button visibility (`psNoRoom` vs `psHiddenByBar`), `UnitFrames` `fullNames` preview ternary, and `Reset all colours` duplicate button label -> `Reset`.
- S5: Native Blizzard Edit Mode integration (`addon/AzerothRoute/UI/EditMode.lua`): bridge `ns.Movers` specs into `EditModeManagerFrame` with `EditModeSystemSelectionTemplate` overlays, read-only `EditModeMagnetismManager` snapping, per-Edit-Mode-layout `SavedVariables` persistence (`editModeLayouts`), `PLAYER_REGEN_DISABLED`/`ENABLED` combat preview safety, and zero taint (`C_EditMode.SaveLayouts`, `C_EditMode.SetActiveLayout`, and `ClearSelectedSystem()` NEVER called).
- S6: Live previews & hardened Blizzard frame hiding: `UF.SetPreview(on)` in `UnitFrames.lua`, `PA.SetPreview(on)` in `PlayerAuras.lua`, `CC.HideBase` + `Show` hook across `UnitFrames`/`BossFrames`/`RaidFrames`/`PlayerAuras`.
- S7: Module UI/UX polish pass across `UnitFrames`/`UnitFrameTile` (hover highlight), `PlayerAuras` (`spacing = 0`, weapon enchant tooltips/timers, scale watch), `CooldownManagerSkin` (live unskin + CVar hint), `ClassResources` (`Theme.OnChanged`, scale watch, `shiftManaBar`/`manaCostBar` in preview), `AuraEngine` (`Theme.OnChanged`, preview tooltips), `BossFrames` (castbar width sync), `RaidFrames` (preview/mover alignment), and `Chat` (`"Chat settings"` tooltip).
- S8: 10-locale strings in `addon/AzerothRoute/Core/Identity.lua`, fork mirror parity in `tools/fork/files/`, and patch updates in `tools/fork/patches.lua`.
- S9: Full LuaJIT test verification including new `Tests/edit_mode_check.lua` and SHA-256 mirror parity.

## Tasks
- [x] T1 | S1, S2, S3, S4, S8 | inline | Reorganize menus, add Game interface section, fix shell/Options bugs, locales & mirrors | commit: (T1 slice, hash in next doc update)
- [ ] T2 | S5, S6, S8, S9 | inline | Native Blizzard Edit Mode (`UI/EditMode.lua`), `UF.SetPreview`/`PA.SetPreview`, hardened hiding, tests | commit: pending
- [ ] T3 | S7, S8, S9 | inline | Module UI/UX polish pass, mirrors/patches, full verification | commit: pending

## Log
- L1: "realiza un recorrido completo del addon, necesito que reorganices menus, si vez que hay un menu con solo 1 opcion agrupalos si coinciden en algo o dejaslos solos como seccion, dale un tome mas UI/UX a todo, y revisa cosas que pasamos por alto en tema de UI como por ejemplo que en modo edicion de wow, no puedo mover los marcos de unidad pero parece que flareUI como que se integra nativamente a ello, para que lo consideres"
- L2: "prefiero dejarlas en interfaz de juego"
- L3: "por si sumo mas cosas a la UI que es separado del aspecto del panel de guias"
- L4 (2026-12-02): Resume from Engram. T1 found implemented in worktree (22 files, +401/-70, uncommitted). Stale `Tests/appearance_check.lua` asserted UnitFrames in the Look sidebar; updated to pin S2 (negative assertion in Look + visible in Game interface group). Evidence: 15/16 LuaJIT checks GREEN (appearance, unit_frames, chat_meters, combat_auras, aura_studio ui/engine/share, phase4, welcome_install, skins, combat_core, combat_alerts, loot_sparkles, arcade_button, unit_frames_phase1, unit_frames_check). Known environmental failure: `Tests/load_check.lua` crashes in `tools/fork/icyveins.lua:31` because `tools/fork/icyveins/leveling.txt` checks out CRLF under core.autocrlf (files untouched vs base; pre-existing, not caused by T1).
