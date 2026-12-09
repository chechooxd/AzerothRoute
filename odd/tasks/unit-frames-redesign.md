# Unit Frames Redesign (Phase 1)

- **Status:** pending_in_game_check
- **Started:** 2026-11-30
- **Route:** inline

## Specs

- **S1:** "primero unit frames" — Replace the superficial Blizzard health-bar overlay (`PartyFrames.lua`) with custom redesigned Unit Frames (`Player`, `Target`, `Pet`, `Target of Target`, `Focus`, `Party`, `Player Cast Bar`).
- **S2:** Three switchable frame styles (`Forever`, `FlareUI`, `Addon`) that adapt automatically to AzerothRoute's 4 active skins (`azeroth`, `classicwow`, `marble`, `terminal`).
- **S3:** Options page under Look (`key = "unitframes"`) with `previewBeside = true` showing a live preview (Player, Target, Sample Channel, Sample Cast) beside Frame toggles, Frame Style visual cards, Look options (`Full player names`, `Simple pet frame`, `Simple Target of Target`, `Frame scale`), and `Mover marcos` (`ns.Movers`) integration.
- **S4:** Categorized Colour Picker (`Health`, `Class colours`, `Reaction`, `Power` + Cast/Channel) with right-click individual reset and `Reset all colours`, updating the live preview immediately.
- **S5:** "recuerda que este addon tiene multi idiomas por lo que unit frames es en ingles pero en español y otros idiomas que soporte es distinto" — Full 10-locale translation (`enUS`/`enGB` + `esES`, `esMX`, `deDE`, `frFR`, `ptBR`, `ruRU`, `koKR`, `zhCN`, `zhTW`), e.g. `"Marcos de unidad"` in Spanish, with zero hardcoded untranslated UI strings.
- **S6:** Combat-safe (`SecureUnitButtonTemplate`, `InCombatLockdown()` deferral to `PLAYER_REGEN_ENABLED`, non-destructive Blizzard frame hiding) and Midnight secret-value safe (`ns.Compat.Readable`, raw health/power forwarded directly to `StatusBar`).
- **S7:** Keep `tools/fork/` source files, `tools/fork/patches.lua`, generated `addon/` mirrors, `README.md`, and LuaJIT test suites (`load_check.lua`, `appearance_check.lua`, `unit_frames_check.lua`) in sync and passing.

## Tasks

- [x] **T1** — ODD feature tracking + Engram mirror (`S7`, route: inline)
- [x] **T2** — 10-language localization in `Core/Identity.lua` (`S5`, route: inline)
- [x] **T3** — Shared visual engine `UI/UnitFrameSkin.lua` (`S1`, `S2`, `S4`, route: inline)
- [x] **T4** — Live secure unit frames & Movers `UI/UnitFrames.lua` (`S1`, `S2`, `S6`, route: inline)
- [x] **T5** — Options page, `patches.lua`, manifests, cleanup & `README.md` (`S2`, `S3`, `S4`, `S5`, `S7`, route: inline)
- [x] **T6** — `Tests/unit_frames_check.lua`, `Tests/appearance_check.lua` & full suite verification (`S1`–`S7`, route: inline; `unit_frames_check.lua` passed, `appearance_check.lua` passed, 474 Lua files compiled with 0 errors; `load_check.lua` passed compile/references/load/start-up/packs/migration/talents before hitting pre-existing `icyveins.lua:31` / sandbox POSIX `find`)

## Log

- **L1:** User uploaded current player/options screenshots and 4 FlareUI target screenshots: `"si pero no tienen nada que ver con lo que queria conseguir, y te muestro primero lo que tenemos y luego lo que quiero conseguir"` / `"esto quiero conseguir"` / `"primero unit frames, pero recuerda que este addon tiene multi idiomas por lo que unit frames es en ingles pero en español y otros idiomas que soporte es distinto"` / `"si confirmo"`.
- **L2:** Replaced prior `PartyFrames` / `PartyFrameOptions` plan with custom `SecureUnitButtonTemplate` unit frames, 3 styles, 4-skin integration, `previewBeside`, categorized colours, `ns.Movers`, and 10-locale `Identity.lua` coverage.
- **L3:** Independent verifier confirmed byte-for-byte parity (`tools/fork/files/` == `addon/`), 0 stray strings with the old name, 0 missing keys across all 9 non-English locales, and flagged `UFS.ApplyStyle` (`SetSize`) during combat in `refreshLayoutAndVisuals()`. Guarded `UFS.ApplyStyle` with `inCombat()` deferral to `PLAYER_REGEN_ENABLED` + added combat style-deferral test; re-ran `unit_frames_check.lua` (PASS) and `appearance_check.lua` (PASS).
