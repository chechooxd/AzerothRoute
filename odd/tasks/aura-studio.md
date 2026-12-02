# Aura Studio (EverAuras-Inspired Multi-Rank & Multi-Display Engine)

- **Objective:** Replace rigid hardcoded aura lanes with a declarative, user-editable **Aura Studio** for WoW Forever (`Interface: 16001`) featuring automatic multi-rank spell resolution (`AuraSpellIndex`), native Icons + Progress Bars + Dynamic Groups (`AuraEngine`), an in-game visual editor (`/ar auras`), and text export/import, all with zero CLEU and Midnight secret-value safety.
- **Branch:** `feat/aura-studio` | **Delivery Strategy:** `ask-on-risk` | **Test Runner:** `luajit Tests/<suite>.lua`

## Specs

- **S1 (Phase A — Multi-Rank `AuraSpellIndex` & Declarative `AuraEngine`):**
  - `UI/AuraSpellIndex.lua`: Scans `C_SpellBook` ignoring `isPassive`/`isOffSpec` and secret IDs/names, passively learns readable `(name, spellId)` pairs from out-of-combat `UNIT_AURA` into `AzerothRouteDB.auraLearned`, expands numeric IDs or spell names across ALL ranks (`Resolve(query, exactIDOnly)`), and provides live spell search (`SearchKnown`) for the editor UI.
  - `UI/AuraEngine.lua`: Opt-in declarative aura runtime (`auraStudio` defaults, `enabled = false`) supporting `buff`, `debuff`, `missing`, `cooldown`, and `proc` triggers; native `icon` and `bar` (`SetDurationBar` / `SetTimerDuration`) displays; Pandemic/remaining-time curve coloring; 0-CPU border glow; native `C_UnitAuras.AddAuraSound` (rejecting secret handles); `combatOnly` and class filtering; dynamic group layout (`RIGHT`, `LEFT`, `UP`, `DOWN`, `CENTER_H`) and standalone positioning; Mover registration + combat-safe `SetPreview(on)`; and localized multi-rank class starter templates for all 9 classes.
- **S2 (Phase B — Visual Aura Studio Editor `/ar auras`):** Master-detail studio page in `AzerothRoute_Options` with group/aura tree, `+ New Aura`, `+ Class Template`, duplicate/delete, spellbook picker + manual name/Spell ID input with resolved rank preview, trigger/display/color/threshold/sound/glow controls, live preview, and Move shortcut.
- **S3 (Phase C — Export/Import, Legacy Cleanup, Locales & Parity):** Text export/import (`ProfileStrings`-style) for individual auras and groups, removal of legacy rigid `CombatAuras`/`CombatAlerts`/`CooldownTracker` lanes (keeping `PlayerAuras`, `CooldownManagerSkin`, `ClassResources`), 10-locale translations, and byte-for-byte `tools/fork/` parity.
- **S4 (Platform & Quality Constraints):** Forever `16001` secret-value safety (never branch/arithmetic on secret values; `SetAlphaFromBoolean` / `SetVertexColorFromBool` only), zero CLEU, `InCombatLockdown()` deferral, zero-idle `OnUpdate`, `SetFont` before `SetText`.

## Tasks

- [x] **T1** (`S1`, `S4`, route: inline) — Phase A1: Created `UI/AuraSpellIndex.lua` + `Tests/aura_studio_engine_check.lua` (multi-rank resolution, `C_SpellBook` scan ignoring passives/off-spec, passive OOC `UNIT_AURA` learner with secret guard; commit `9ad8842`).
- [x] **T2** (`S1`, `S4`, route: inline) — Phase A2: Created `UI/AuraEngine.lua` (declarative Icons + Bars, 5 triggers, Dynamic Groups, 9-class localized multi-rank starter templates, Movers + `SetPreview`), wired `UI.xml` + `tools/fork/` (`aura_studio_engine_check` + all 10 existing LuaJIT suites + `patches.lua` + SHA-256 mirrors passed; Risk: `item 3` — new `auraStudio` defaults namespace & `UI/UI.xml`).
- [x] **T3** (`S2`, `S4`, route: inline) — Phase B: Built visual Aura Studio editor (`/ar auras`) in `UI/Looks/AuraStudio.lua` with group/aura tree, `+ New aura`, `+ Class template`, spellbook picker + resolved multi-rank inspector, Icon/Progress Bar live preview, swatches, group/growth controls, duplicate/delete, 10 locales, and `tools/fork/` parity (`aura_studio_ui_check` + all 12 LuaJIT suites + `patches.lua` + SHA-256 mirrors passed; Risk: `item 3` — `Core/Identity.lua`, `UI/AuraEngine.lua`, and `AzerothRoute_Options.toc`).
- [x] **T4** (`S3`, `S4`, route: inline) — Phase C1: Added pure-Lua `!AR1:<4HEX>:<B64>` `UI/AuraStrings.lua` codec (zero `loadstring`, Fletcher-16 checksum, depth/size caps, group collision remapping) + Studio `SharePanel` (`Import / Export`, `Export aura`, `Export group`, `Export all`, `Import`) + 15 Phase C keys across 10 locales + `Tests/aura_studio_share_check.lua` (commit `4f44b0a`).
- [x] **T5** (`S3`, `S4`, route: inline) — Phase C2: Moved lean `"combat"` defaults to `CooldownManagerSkin.lua`, detached `ClassResources.lua` from `CombatAlerts`, trimmed legacy `combat*` defaults from `PlayerAuras.lua`, deleted `CombatAuras.lua`/`CombatAlerts.lua`/`CooldownTracker.lua` (and mirrors), streamlined `Combat.lua` to 2 tabs (`Auras` + `Cooldowns & resources`), updated `Welcome.lua` (`AuraStudio` + `ClassResources`), updated regression tests & `tools/fork/` parity.

## Log

- **L1 (2026-12-02):** User rejected rigid lanes vs EverAuras: `"no me convencio nada la verdad como trabajaste las auras"` / `"que es lo qeu aplicaste tu?, por que entre usar mi addon para auras vs everauras prefiero 10mil veces everauras"`.
- **L2 (2026-12-02):** User selected Option 2 (full Aura Studio inside AzerothRoute) and authorized Phase A: `"2"` / `"vamos"`.
- **L3 (2026-12-02):** Completed Phase A (`T1` commit `9ad8842`, `T2` commit `babc704`) and Phase B (`T3` commit `1db6643`) on `feat/aura-studio`.
- **L4 (2026-12-02):** User authorized Phase C (`"dale con la fase c"`). Completed `T4` (`4f44b0a`): safe `!AR1:` codec (`AuraStrings.lua`), Studio Share panel (`AuraStudio.lua`), 10-locale keys, and `aura_studio_share_check.lua`.
- **L5 (2026-12-02):** Completed `T5`: retired `CombatAuras`/`CombatAlerts`/`CooldownTracker`, streamlined `Combat.lua` (2 tabs) and `Welcome.lua` (`auraStudio.enabled` + `combat.resourcesEnabled`), verified all active LuaJIT suites, `patches.lua`, and 17 SHA-256 `tools/fork/` mirrors.
