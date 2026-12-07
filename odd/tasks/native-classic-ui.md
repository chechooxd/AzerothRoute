Objective: the Classic skin is the game's own UI, 100% Blizzard; switching skins stops fighting Blizzard's frames.
Branch: feat/native-classic-ui · Delivery: ask-on-risk · Runner: luajit Tests/<name>_check.lua (all of Tests/*_check.lua at close)

## Specs

- S1 (L1): "lo principal seria que el addon funcione con la ui de wow, esa es su skin classic, es literalmente los botones del wow nativos, las ventanas del wow nativos, todo nativo"
- S2 (L2): With Classic active, the replacements of Blizzard's UI are off: "Apagados, 100% Blizzard". Covers unit frames (player, target, pet, ToT, focus, party, cast bars), boss frames, raid frames, player auras, class resources, Cooldown Manager skin, Chat skin, damage meter skin.
  - The player's saved toggles are not rewritten; leaving Classic brings back exactly what was on.
  - The switch is live (no /reload), out of combat; in combat it applies when the fight ends (each module's existing deferral).
- S3 (L1, accepted proposal): The options show those toggles as unavailable while Classic is active, saying why.
- S4 (L1, accepted proposal): Classic paints AzerothRoute's own windows and controls with Blizzard's own art (its NineSlice layouts, atlases and interface textures), not AzerothRoute's custom classic-*.tga imitations.
- S5 (L1, "muchos conflicto cuando cambio de skin"): Modules stop branching on Classic's skin id; Classic's meaning lives in one place (Theme/SkinClassic.lua).
- Out of scope (not asked): the skin presets that write ui.bgOpacity/ui.border/ui.shadow; a general hook registry for Blizzard hooks (revisit after the in-game round if conflicts remain).

## Tasks

- T1 S2,S5 inline — Theme.NativeUI() in SkinClassic.lua + NATIVE_UI_CHANGED; every replacement module gates on it; fork mirrors; checks. — done 297f536
- T2 S3 inline — options toggles disabled under Classic with the reason. — done c5d0136
- T3 S4 delegated (writer; parallel with T4, disjoint surfaces) — Classic painters use Blizzard art only; drop classic-*.tga. — done 0da0e9f
- T4 S5 inline — remove dead "classicwow" branches. — done 074106c (Chat, Meters, UnitFrameSkin); GuideFrameLook, QoL/Buttons, Battlenet kept, see L7
- T5 — all checks, in-game checklist for the user. — done (20/20 checks; in-game round pending with the user)

## Log

- L1 (2026-12-07): "dale mira, necesito que arreglemos como la arquitectura del proyecto, por que hay muchos conflicto cuando cambio de skin y mas ahora que agregue cambios a la UI de wow, lo principal seria que el addon funcione con la ui de wow, esa es su skin classic, es literalmente los botones del wow nativos, las ventanas del wow nativos, todo nativo"
- L2 (2026-12-07): Q: with Classic active, replacements off or drawn natively? A: "Apagados, 100% Blizzard"
- L3: Map. Classic registers base="polestar" with custom .tga (SkinClassic.lua:748-761); skin-id branches in Chat, Meters, UnitFrameSkin, GuideFrameLook, Buttons, Battlenet. Modules gate on their own isEnabled (ns.Get); all refresh on Theme.OnChanged but PlayerAuras/Meters only when enabled, so a skin switch alone cannot turn them off. Fork: tools/fork/files/** must stay byte-identical to addon/** (parity checks).
- L4: Design for S2: gate on the saved choice (ns.Get("ui.skin") == "classicwow"), so a skin registered late at login or a failed Classic still means native; one event NATIVE_UI_CHANGED fired by SkinClassic when the state flips; modules refreshAll on it.
- L5: T1 RED chat_meters_check:945 (Theme.NativeUI missing), phase4:249 (player frame not restored); GREEN all 20 checks. A Classic switch in combat defers through each module (phase4 asserts it). RDD is off in this clone: no native review.
- L6: T2 adds disabledWhy to option controls (Options.lua patch in tools/fork/patches.lua) and one string in 8 locale blocks (Core/Identity.lua). RED phase4:268; GREEN all checks.
- L7: Pre-existing fork drift: the patches.lua replace text for QoL/Buttons.lua no longer matches addon/QoL/Buttons.lua, and GuideFrameLook.lua's classicwow check has no fork source. Editing them in addon/ only would widen the drift, so those Classic look details stay (they are AzerothRoute's own visuals, not Blizzard frames).
- L8: T3 by a bounded writer: Classic copies art from hidden Blizzard template donors (SkinChrome.lua C.Donor/C.CopyArt; ButtonFrameTemplateNoPortrait, InsetFrameTemplate, UIPanelCloseButton, UICheckButtonTemplate, UIPanelButtonTemplate) with Blizzard interface-file fallbacks. classic-frame.tga and classic-check-box.tga deleted (and their generators in tools/fork/make_skin_art.lua); classic-panel/-arrow/-check-mark/-diamond stay because Marble and Terminal use them. RED skins_check (~17 fails), GREEN; parent re-ran all 20 checks green. Risk: item 6, the in-game look (donor availability on WoW Forever, fallback sizes and texcoords, window border thickness) is only checkable in the client.
- L9 (2026-12-07): Superseded. The user reversed L2 ("lo que la skins sea un cam,bio en la tematica, pero no en funcionalidad"); T1, T2 and T4 reverted in 3662278. Classic continues in odd/tasks/classic-modern-theme.md.
