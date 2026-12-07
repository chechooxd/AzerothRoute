Objective: modules never ask which skin is on; each skin declares its own look (Theme.ChromeLook) and the modules read it.
Branch: refactor/skin-tokens · Delivery: ask-on-risk · Runner: luajit Tests/<name>_check.lua (all at close)
Follows odd/tasks/classic-modern-theme.md S2.

## Specs

- S1 (L1): "la arquitectura esta optima para que la skin quede 100% separada de lo funcional? osea que si yo pongo la skin de AzerothRoute esta deberia su UI y los marcos, chat, metricas, etc toma esa tematica no ?" — accepted proposal (L2 "Sí, hacela"): modules only ask for a surface or a look value; each skin defines it in its own file; adding a skin needs no module edit.
- S2 (L2): the Meters "Clean header" option works the same in every skin (Classic no longer ignores it).
- S3: the look stays as it is today in every skin (values move, they do not change), except S2.
- S4: a check fails when a module outside the skin files compares the active skin id with a skin name. Polestar's own checks for its house skin ("polestar") and the skin picker (which lists and chooses skins) are not module branches.
- Out of scope: Battlenet's B.SQUARE (already declared by each skin, not a branch on names); Polestar's own house-skin checks (House.lua, the guide band).

## Tasks

- T1 S2 inline — Meters: Clean header in every skin; meter look values (ground cap, title token, rule colour) from Theme.ChromeLook("meters"). — done 357800c
- T2 S1,S3 inline — Theme.ChromeLook in SkinChrome.lua; Chat tab marker, ground cap, header and rule alphas from ChromeLook("chat"). — done 8d1bb77
- T3 S1,S3 inline — UnitFrameSkin PaintTheme/PaintCastTheme from ChromeLook("unitFrame"/"castBar"); Classic, Marble and Terminal values move to their skin files. — done b1eeb8e
- T4 S1,S3 inline — Battlenet band, guide progress bar (GuideFrameLook patch) and target list tones (QoL/Buttons patch) from ChromeLook. — done dd7aa9c
- T5 S4 — the guard check, README, all checks, merge. — done (22/22 checks; fork regenerates identically from Polestar 0.4.1.1)

## Log

- L1 (2026-12-07): "la arquitectura esta optima para que la skin quede 100% separada de lo funcional? osea que si yo pongo la skin de AzerothRoute esta deberia su UI y los marcos, chat, metricas, etc toma esa tematica no ?"
- L2 (2026-12-07): Answer: functionally separate since 3662278, but 20 skin-name comparisons in 8 module files; Meters ignores Clean header under Classic. Proposed skin-declared looks. User: "Sí, hacela"
- L3: Map. Own files (tools/fork/files): UI/Chat.lua (tab marker, ground cap 0.72, header 0.35, rule 0.55), UI/Meters.lua (stripHdr, ground cap, title token, rule colour), UI/UnitFrameSkin.lua (PaintTheme, PaintCastTheme: classicwow/marble/terminal), Theme/Battlenet.lua:117 (band hidden in Classic). Patched Polestar files: UI/GuideFrameLook.lua progress bar (tools/fork/skin_chrome.lua), QoL/Buttons.lua target tones (tools/fork/patches.lua:~730, skin_chrome.lua:~711). Extension point: Theme.RegisterChrome(skinId, handlers) in SkinChrome.lua (own file) — handlers gain a `look` table.
- L4: T1 RED chat_meters_check:947 (Classic ignored Clean header), GREEN. Classic's meter header now follows Clean header like every skin (default on: Blizzard header buttons dimmed).
- L5: T5's guard written before T2 (RED: 14 module branches), driven to 0 by T2-T4; all 22 checks green after each task; `luajit Tests/fork_patches_check.lua F:/addons/Polestar-0.4.1.1`: 259 patches, 762 regenerated files identical. Values moved unchanged (S3). Risk: item 6, the unit frame and target-list colours are only partly pinned by tests; the in-game round confirms them.
