# Feature: Aura Studio v2

- Branch: `feat/aura-studio-v2` (from `master` `4834d1a`, release `0.9.0`)
- Scope: Live WoW Forever DB2 aura/spell data extraction (`tools/gamedata -- auras`), procedural Proc Overlay & Stack Pip TGA art (`tools/art/make_proc_art.lua` + `UI/AuraProcArt.lua`), Forever `16001` secret-safe Aura Engine v2 (`CombatCore.lua`, `AuraEngine.lua`, `AuraStrings.lua`), and visual Aura Studio v2 editor with Forever Spec & Proc Template Browser and 8 locales (`UI/AuraStudioText.lua`, `AzerothRoute_Options/UI/Looks/AuraStudio.lua`).
- Constraints:
  - 100% original GPL-3.0-only AzerothRoute code and original procedural TGA art (reverse-engineered behavior only; zero copied ProcDoc assets; zero references to retired base addon names; zero skin branching).
  - Forever `16001` secret-value compliance (zero CLEU, curves/`AddAuraGroup`/`SetDurationText`/`SetDurationBar`/`UnitPowerPercent`/`UnitHealthPercent`, zero secret arithmetic/branching, `InCombatLockdown()` deferral).
  - Stay on `feat/aura-studio-v2` without merging/pushing/re-tagging until in-game verification.

## Specs

- **S1 — Forever DB2 Aura Catalog & Multi-Rank Index (`UI/AuraGameData.lua`, `UI/AuraSpellIndex.lua`)**
  - `tools/gamedata -- auras` extracts live Forever `SkillLineAbility`, `SkillLine`, `ChrClasses`, `SpellName`, `SpellMisc`, `SpellEffect`, `SpellDuration`, `SpellCooldowns`, `SpellAuraOptions`, and `SpellLevels` into `addon/AzerothRoute/UI/AuraGameData.lua`.
  - Covers all 9 Forever classes (`WARRIOR`, `PALADIN`, `HUNTER`, `ROGUE`, `PRIEST`, `SHAMAN`, `MAGE`, `WARLOCK`, `DRUID`), cross-rank spell ID groups, metadata (`icon`, `cat`, `duration`, `cooldown`, `dispel`, `auraType`, `talent`, `class`), and live game version tag.
  - `AuraSpellIndex.lua` hydrates from `ns.AuraGameData` on load for full multi-rank resolution, class-filtered search, and `SI.MetaFor(spellID)`.
- **S2 — Original Procedural Proc Overlay & Stack Pip Art (`tools/art/make_proc_art.lua`, `Media/Procs/*.tga`, `UI/AuraProcArt.lua`)**
  - `tools/art/make_proc_art.lua` generates 12 tintable white+glow procedural proc overlay TGAs and 8 tintable stack pip TGAs (`Media/Procs/*.tga`).
  - `UI/AuraProcArt.lua` registers geometry, mirror/rotation defaults, and clean asset metadata (`OVER_*`, `PIP_*`) with parity verified by `Tests/aura_proc_art_check.lua`.
- **S3 — Forever-Safe Aura Engine v2 (`UI/CombatCore.lua`, `UI/AuraEngine.lua`, `UI/AuraStrings.lua`)**
  - `CombatCore.lua`: 4 animated glow styles (`border`, `pixel`, `autocast`, `proc`), `ApplyPowerGate`, `ApplyHealthGate`, `CreatePandemicDurationOptions`, `AttachPulseAnimation`.
  - `AuraEngine.lua`: 10 triggers (`buff`, `debuff`, `missing`, `cooldown`, `proc`, `usable`, `available`, `item_cd`, `power`, `health`) + `castSignal`, 5 displays (`icon`, `bar`, `text`, `progresstexture`, `overlay` with ProcDoc-style mirror/scale/rotation/timer/stack pips + `StartStackTest`), real Pandemic coloring + tenths breakpoints, `AddAuraGroup` missing clip (`DisableUntrustedLayoutScriptsTemplate`), `missing_or_expiring` & `always` modes, dispel/stealable/boss/minStacks filters, range/power/health gates, dynamic collapsing/`GRID`/`CENTER_V`/sorting, load conditions (`specOnly`, `talentSpellID`, `instanceOnly`, `stanceOnly`, `outOfCombatOnly`), and Forever Spec & Proc templates (`LoadSpecTemplate`, `AddTemplateAura`, 27 specs + procs) preserving 100% v1 backwards compatibility.
  - `AuraStrings.lua`: preserves `!AR1:` Fletcher-16 export/import round-trip for all v2 group/item fields within bounds.
- **S4 — Visual Aura Studio v2 Editor & 8 Locales (`UI/AuraStudioText.lua`, `AzerothRoute_Options/UI/Looks/AuraStudio.lua`)**
  - `AuraStudioText.lua` provides full translations across `enUS`, `esES`/`esMX`, `deDE`, `frFR`, `ptBR`, `ruRU`, `koKR`, `zhCN`, `zhTW`.
  - `AuraStudio.lua` provides 5 inspector tabs (`trigger`, `display`, `conditions`, `load`, `actions`), Forever Spec & Proc Template Browser (general, procs, 3 specs/class + individual cherry-picking), real Color Picker + opacity, sound presets + preview, complete group management (rename, grid cols, delete), 5-display Live Preview, and preserves all existing test handles with zero skin branching.
- **S5 — Documentation, Verification & Local Client Install**
  - Update `README.md`, pass full `Tests/*_check.lua` suite (0 failures), and run `bash tools/install.sh`.
- **S6 — WeakAuras / EverAuras / ForeverAuras Import (`Libs/`, `UI/AuraWAImport.lua`, `UI/AuraStrings.lua`, `UI/AuraStudioText.lua`, `AzerothRoute_Options/UI/Looks/AuraStudio.lua`)**
  - User authorization: `"dale aplicalo y aplica las liberias si eso nos ayuda a mejorar mas el addon"`.
  - Support `!WA:2!` (WeakAuras, EverAuras `isM33kAuras`, ForeverAuras `secretAura`) and legacy v1 `!` imports alongside existing `!AR1:` export/import.
  - Vendor GPL-3.0-compatible codec libraries (`LibStub`, `LibDeflate`, `LibSerialize`, `AceSerializer-3.0`) under `addon/AzerothRoute/Libs/` without nested `.toc` files or `tests/` directories; skip `LibCustomGlow-1.0` (Forever `UntrustedLayoutScriptExecution` conflict) and `LibCompress` (GPLv2-only).
  - Prefer WoW Forever native `C_EncodingUtil.DecompressString(..., Enum.CompressionMethod.Deflate)` when available, falling back cleanly to `LibDeflate:DecompressDeflate`.
  - Best-effort declarative translation of groups/dynamicgroups, displays, triggers, subRegions, actions, conditions, and load settings with zero `loadstring` / custom Lua execution (`%c` replaced safely with `%p` and counted in warnings).
  - Anti-freeze bulk paste capture in `ShareBox` (`OnChar` frame buffer), 9 non-English locales in `AuraStudioText.lua`, and 100% backwards compatibility for `!AR1:`.

## Tasks

- [x] **T0**: Create branch `feat/aura-studio-v2` and logbook `odd/tasks/aura-studio-v2.md`.
- [x] **T1**: Implement `tools/gamedata/Auras.cs` (`auras` command), generate `UI/AuraGameData.lua`, update `UI/UI.xml` + `UI/AuraSpellIndex.lua`, verify with `Tests/aura_gamedata_check.lua` & `Tests/aura_studio_engine_check.lua`, commit.
- [x] **T2**: Create `tools/art/make_proc_art.lua`, generate 20 original `Media/Procs/*.tga` textures, add `UI/AuraProcArt.lua`, wire in `UI/UI.xml`, verify with `Tests/aura_proc_art_check.lua`, commit.
- [x] **T3**: Upgrade `UI/CombatCore.lua`, `UI/AuraEngine.lua`, and `UI/AuraStrings.lua` for Forever `16001` Aura Engine v2, verify with `Tests/aura_v2_engine_check.lua`, `Tests/aura_studio_engine_check.lua`, `Tests/aura_studio_share_check.lua`, and `Tests/combat_core_check.lua`, commit.
- [x] **T4**: Create `UI/AuraStudioText.lua` (8 locales) and upgrade `AzerothRoute_Options/UI/Looks/AuraStudio.lua`, verify with `Tests/aura_studio_ui_check.lua`, `Tests/aura_studio_share_check.lua`, and `Tests/aura_v2_ui_check.lua`, commit.
- [x] **T5**: Update `README.md` and `odd/tasks/aura-studio-v2.md`, commit, run full `Tests/*_check.lua` suite + `bash tools/install.sh`, sync Engram.
- [x] **T6**: Vendor codec `Libs/`, implement `UI/AuraWAImport.lua`, wire `UI/AuraStrings.lua` + `UI/AuraStudioText.lua` + `AzerothRoute_Options/UI/Looks/AuraStudio.lua` + `README.md`, verify `Tests/aura_wa_import_check.lua`, differential `!AR1:` check, full suite + independent read-only verifier, commit, and install (S6, route: inline, Risk: item 3, item 5).

## Logbook

- **L1 (2026-12-10)**: Created branch `feat/aura-studio-v2` from `master` (`4834d1a`, `0.9.0`) and initialized task logbook `odd/tasks/aura-studio-v2.md`.
- **L2 (2026-12-10, T1)**: Added `tools/gamedata/Auras.cs` (`auras` CLI command) extracting 2,714 class, talent, and proc spell entries across all 9 WoW Forever `1.60.1.71346` classes into `UI/AuraGameData.lua`, upgraded `UI/AuraSpellIndex.lua` (`MetaFor`, class-filtered `SearchKnown`, full multi-rank hydration), and verified with `Tests/aura_gamedata_check.lua`, `Tests/aura_studio_engine_check.lua`, and `Tests/load_check.lua`.
- **L3 (2026-12-10, T2)**: Created `tools/art/make_proc_art.lua` generating 12 white+glowing proc overlays and 8 stack pips in `Media/Procs/*.tga`, registered them in `UI/AuraProcArt.lua` + `UI/UI.xml`, and verified pixel/header parity via `Tests/aura_proc_art_check.lua` and `Tests/load_check.lua`.
- **L4 (2026-12-10, T3)**: Upgraded `CombatCore.lua` (4 glow styles, Pandemic ColorCurve + tenths formatter, power/health curve gates, pulse animations), `AuraEngine.lua` (10 triggers, 5 displays incl. Proc Overlays & stack pips, `castSignal` stack reader, `AddAuraGroup` missing clip with `DisableUntrustedLayoutScriptsTemplate`, dynamic collapse/`GRID`/`CENTER_V`, load conditions, 9x3 Forever Spec & Proc Templates), and `AuraStrings.lua` (`!AR1:` v2 round-trip). Verified `aura_v2_engine_check`, `aura_studio_engine_check`, `aura_studio_share_check`, `combat_core_check`, and `load_check`.
- **L5 (2026-12-10, T4)**: Added `UI/AuraStudioText.lua` (enUS + 9 non-English locales), upgraded `AzerothRoute_Options/UI/Looks/AuraStudio.lua` (5-tab inspector, Forever Template Browser for all 9 classes x general/procs/3 specs + single `+ Add`, Proc Overlay + Stack Pip controls + `Test stacks`, Color Picker hook, Sound preset preview, Group rename/GRID/delete, 5-display PreviewBox), updated `Tests/aura_studio_ui_check.lua:235` to `>= 3` ranks for Forever multi-rank coverage, and verified `aura_studio_ui_check`, `aura_v2_ui_check`, `aura_studio_share_check`, `skin_branches_check`, `settings_homes_check`, and `load_check`.
- **L6 (2026-12-10, T5)**: Documented Aura Studio v2 (`auras` DB2 command and `make_proc_art.lua`) in `README.md`, prepared final suite verification and `tools/install.sh` deployment on branch `feat/aura-studio-v2`.
- **L7 (2026-12-10, T6)**: User request: `"dale aplicalo y aplica las liberias si eso nos ayuda a mejorar mas el addon"`. Added S6 / T6 (route: inline, Risk: item 3, item 5) to vendor GPL-3.0-compatible codec libs (`LibStub`, `LibDeflate`, `LibSerialize`, `AceSerializer-3.0`) and implement `!WA:2!` / legacy `!` import (`UI/AuraWAImport.lua`) with anti-freeze `ShareBox` paste buffer.
- **L8 (2026-12-10, T6 verified)**: Independent read-only verifier returned `met` across `S1`–`S6` with 0 blockers (`!AR1:` differential identical vs `1c5512e`, 0 `.toc`/`tests/` under `Libs/`, 0 `loadstring`/`load`, byte-identical `AzerothRouteDB` on zip-bomb/empty-group rejections); appended verifier durable probes (`Tests/aura_wa_import_check.lua`), verified full suite `48/48` checks passing (`PASS=48 FAIL=0`), committed on `feat/aura-studio-v2`, and deployed via `bash tools/install.sh`.
