# Feature: Pretty Tooltips (PrettyTooltip v1.5.2 Reverse-Engineered Integration)

- Branch: `feat/aura-studio-v2` (from commit `382f52a`)
- Scope: Full PrettyTooltip v1.5.2 (Camelot / Forever 16001, MIT License, Copyright (c) 2026 FallenShard) tooltip engine natively integrated into `AzerothRoute` (`ns.TT` / `ns.Tooltips`) with first-class AzerothRoute adaptations (structured Auction House table, Gear Score & Off-Spec, QuestDB objectives, Lookup sources/mounts, Marks badges, distinct Pet/Minion layout, visual Durability bar, AzerothRoute Theme integration) and interactive `Tooltips` Style Editor in `AzerothRoute_Options`.
- Constraints:
  - Copy MIT `LICENSE` (`addon/AzerothRoute/Media/Tooltips/LICENSE-PrettyTooltip-MIT.txt`) and include attribution header in adapted files.
  - Zero `[AllowLoadTextLocale]` in `.toc`; use `Tooltips\Tooltips.xml` + `GetLocale()` guards in regional locales so `Tests/load_check.lua` passes cleanly.
  - Zero skin-name branching (`Tests/skin_branches_check.lua`); zero `loadstring`/`load`; zero `TooltipDataProcessor` pre-calls; secret/forbidden guards throughout.
  - Preserve `Core/Hooks.lua` native callbacks unchanged when `tooltips.enabled = false` or `originalKey` (`Alt`) is held.
  - Keep `docs/auras/` untracked; commit slices `T1`..`T6` on `feat/aura-studio-v2` without `Co-Authored-By`; never merge/push/re-tag until verified.

## Specs

- **S1 — Full 12-Type PrettyTooltip v1.5.2 Engine (`Util`, `Palette`, `Settings`, `PlacementPlan`, `Data/*`, `PanelLayout`, `PanelRender`, `Integration/*`, `Builders/*`)**
  - User request: `"para finalizar esta version, es mejorar los tooltips del juego, hay un addon en mi carpeta de addons de inspiracion es prettytooltip esta en F:\addons\PrettyTooltip quiero que sean asi, que se organice perfectamente el texto, que se diferencien entre items, mascotas, personajes, etc, que la info del escaneo de subastas quede bien colocado, todo bien organizado, pero no quiero una leve inspiracion quiero ingeneria inversa al addon y que literar tenga las mismas funcionalidades mas las adaptaciones correspondientes de Azerothroute porfa"`
  - Implements all 12 tooltip types (`Item`, `Unit`, `Spell`, `Object`, `Aura`, `Quest`, `Imbue`, `Macro`, `PetAction`, `Minimap`, `FlightPath`, `Mail`), line-index diffing + `0.25s` poll + offscreen FadeOut parking + atomic `ShoppingTooltip1/2` comparison placement + cursor anchoring + `Alt` original / `Shift` details toggles + `Details` / `ItemLite` fallback modes.
- **S2 — Visual Differentiation Across Tooltip Categories & Distinct Pet / Minion Layout**
  - Clear structural separation between Items (quality/quest header band, icon + iLvl badge, DPS/Armor hero stats, diamond/sword/sparkle/gear stat markers & semantic colors, sets, recipes/reagents, disenchant, visual Durability bar), Players (class color, guild/rank/realm, 200x200 faction crest watermark), NPCs (reaction color, rare/elite/boss dragon watermark, skinning, quests), **Pets / Minions** (dedicated pet accent/badge, owner in header subtitle, creature family/type, loyalty/happiness/diet), Spells (4-cell strip, school gradient, coefficients/rates, talent next rank), Objects, Auras, Quests (checkbox objectives + optional parchment), Macros, Mail, Flight Paths, and Minimap (secret-safe `hiddenPool`).
- **S3 — First-Class AzerothRoute Native Sections (`Core/Hooks.lua` `LineOwner` + `AzerothSections.lua`)**
  - `Core/Hooks.lua` tracks `Hooks.LineOwner(tooltip, index)` without altering native behavior.
  - Native `Item`/`Unit`/`Object` builders replace generic duplicate lines from `"auction-tooltip"`, `"Gear"`, `"lookup"`, `"marks"`, `"quests"` with organized native sections: Marks badge in header, `AUCTION HOUSE` structured 2-col table (`Auction`, `Suggested`, `15d Trend`, `Price status`, `History`, `Updated`), `AZEROTHROUTE` Gear Score + Off-Spec + Best pick, Codex drop sources + Unit mounts, QuestDB objectives + `GatherData` fallback, and `ns.Materials.Price`/`ns.SellAdvice` feeding Disenchant/Object expected value.
- **S4 — Interactive Tooltip Studio in `AzerothRoute_Options` (`TooltipSamples.lua`, `TooltipStudio.lua`, `/ar tooltips`)**
  - Registered under `group = "interface"`, `page = L["Tooltips"]`, `key = "tooltips"`, `order = 40` (`Tests/settings_homes_check.lua` clean).
  - Live preview with click-to-edit part hitboxes (`panel.hits`), all 8 categories + example sub-tabs (including `Auction & Gear` and `Pet`), live Item/Spell ID scanner, per-part font/size/color/outline/caps, global/appearance/layout/color/behavior/AzerothRoute controls, and `AzerothRoute Theme` (`"azeroth"`), `Flat`, `Blizzard Border`, `DialogueUI`, and `Quest Parchment` styles.
- **S5 — 10-Locale Parsing & UI Localization (`Tooltips/Locale.lua`, `Tooltips/Locales/*.lua`, `Core/Identity.lua`)**
  - Full `enUS`, `deDE`, `esES`, `esMX`, `frFR`, `koKR`, `ptBR`, `ruRU`, `zhCN`, `zhTW` parsing rules and UI strings (including Spanish translations for all new AzerothRoute Tooltip Studio labels).
- **S6 — Full Verification Suite & Local Deployment**
  - Pass all 49 existing tests + new unit tests (`tooltips_core_check`, `tooltips_panel_check`, `tooltips_builders_check`, `tooltips_integration_check`, `tooltips_studio_ui_check`) with `FAIL=0`, verify clean `tools/install.sh`.

## Tasks

- [x] **T0**: Create `odd/tasks/pretty-tooltips.md` and mirror to Engram (`odd/pretty-tooltips/tasks`). (`S1`–`S6`, route: inline)
- [x] **T1**: Copy MIT license + 9 `.tga` art assets to `Media/Tooltips/`, implement `Tooltips/{Util,Palette,Settings,PlacementPlan,Locale}.lua` + 10 `Tooltips/Locales/*.lua` + `Tooltips/Tooltips.xml` + `AzerothRoute.toc`, verify with `Tests/tooltips_core_check.lua`, `load_check.lua`, `skin_branches_check.lua`, commit. (`S1`, `S5`, `S6`, route: inline)
- [ ] **T2**: Port all 10 `Data/*.lua` tables (`Schools`, `Stats`, `Imbues`, `Disenchant`, `NodeSkills`, `Nodes`, `NodeNames`, `Skinning`, `SpellParts`, `Coefficients`) to `Tooltips/Data/`, wire `Tooltips.xml`, expand `Tests/tooltips_core_check.lua`, verify, commit. (`S1`, `S2`, `S3`, `S5`, route: inline)
- [ ] **T3**: Add `Hooks.LineOwner` to `Core/Hooks.lua`, implement `GameBridge.lua`, `TooltipData.lua`, `SpellAmounts.lua`, `PanelLayout.lua` (`"azeroth"` style + durability bar), `PanelRender.lua`, verify with `Tests/tooltips_panel_check.lua` + existing checks, commit. (`S1`, `S2`, `S3`, `S6`, route: inline)
- [ ] **T4**: Implement `AzerothSections.lua` and `Builders/{Item,Unit,Spell,Object}.lua` (with distinct Pet/Minion branch & first-class Auction/Gear/Quest/Lookup/Marks integration), verify with `Tests/tooltips_builders_check.lua` + existing checks, commit. (`S1`, `S2`, `S3`, `S5`, route: inline)
- [ ] **T5**: Implement `Builders/{Aura,Quest,Imbue,Macro,PetAction,Minimap,FlightPath,Mail}.lua` and `Integration/{Native,Placement,Hooks,Details,ItemLite,Cursor,Bootstrap}.lua`, verify with `Tests/tooltips_integration_check.lua` + existing checks, commit. (`S1`, `S2`, `S6`, route: inline)
- [ ] **T6**: Implement `AzerothRoute_Options/UI/Looks/{TooltipSamples,TooltipStudio}.lua`, wire `AzerothRoute_Options.toc` and `Core/Identity.lua`, verify with `Tests/tooltips_studio_ui_check.lua`, `settings_homes_check.lua`, `skin_branches_check.lua`, `skins_check.lua`, `load_check.lua`, commit. (`S4`, `S5`, `S6`, route: inline)
- [ ] **T7**: Run full test suite across all `*_check.lua`, verify clean git status, update `odd/tasks/pretty-tooltips.md` + Engram, deploy via `tools/install.sh`, and report results. (`S6`, route: inline)

## Logbook

- **L1 (2026-12-10)**: User requested full PrettyTooltip (`F:\addons\PrettyTooltip`) reverse-engineered implementation inside AzerothRoute (`"para finalizar esta version, es mejorar los tooltips del juego, hay un addon en mi carpeta de addons de inspiracion es prettytooltip esta en F:\addons\PrettyTooltip quiero que sean asi, que se organice perfectamente el texto, que se diferencien entre items, mascotas, personajes, etc, que la info del escaneo de subastas quede bien colocado, todo bien organizado, pero no quiero una leve inspiracion quiero ingeneria inversa al addon y que literar tenga las mismas funcionalidades mas las adaptaciones correspondientes de Azerothroute porfa"`).
- **L2 (2026-12-10, T1)**: Copied 9 `.tga` tooltip assets + MIT license to `Media/Tooltips/`, implemented `Tooltips/{Util,Palette,Locale,Settings,PlacementPlan}.lua` and all 10 `Locales/*.lua` with `GetLocale()` guards and `AzerothRouteDB.settings.tooltips` persistence, wired `Tooltips/Tooltips.xml` into `AzerothRoute.toc`, verified with `tooltips_core_check`, `skin_branches_check`, and `load_check`.
