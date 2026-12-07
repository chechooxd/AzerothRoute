Objective: Classic is a modern-WoW theme (Dragonflight/TWW art) over every AzerothRoute surface; skins change the look, never the function.
Branch: feat/classic-modern-theme · Delivery: ask-on-risk · Runner: luajit Tests/<name>_check.lua (all at close)
Supersedes odd/tasks/native-classic-ui.md S2, S3 and T4 (reverted here).

## Specs

- S1 (L1): "quiero que sigan una linea de UI vonstante, los botones no son como los de wow, o si bien se parece no tiene como esa escencia de wow moderno, porfa trabaja un diseño wow moderno, que se vea naturar de wow" (reference images: Dragonflight UI kit by Casey Graham, the modern HUD, the Camelot talents window).
- S2 (L2): "lo que la skins sea un cam,bio en la tematica, pero no en funcionalidad" — no skin turns a module on or off; Classic no longer stands the Blizzard replacements down (confirmed L3: "Sí, así").
- S3 (L2): "y el chat, dale un toque moderno igual, con los 3 botones lateralez izquierdos juntos como en las otras skins y bordes y color"
- S4 (L2): "y que la UI de opciones mas modernas y una ruta mas hacia el futuro de los juegos"
- S5 (L4): Classic's art comes from the real modern atlases (map in Log L4); every one is guarded with C_Texture.GetAtlasInfo and has a Blizzard fallback; an in-game probe lists which ones the client has.

## Tasks

- T1 S2 inline — revert functional gating (297f536, c5d0136) and the dead-branch cleanup (074106c); README. — done 3662278
- T2 S5 inline — /ar atlas probe: prints the modern atlases Classic uses that the client lacks. — done ed8a435
- T3 S1,S4,S5 delegated (writer) — Classic painters and options shell in modern art. — done ed8a435
- T4 S3 — chat (grouped utility dock, borders, colour), meters and unit frames under modern Classic. — done 0ddfdf9 (chat docks its utility buttons again now that Classic no longer turns it off; tab marker, unit frames and cast bar in slate and metal; meters keep the client's own header buttons)
- T5 — all checks, merge, in-game checklist. — done (21/21 checks; merged into master; in-game round pending with the user)

## Log

- L1 (2026-12-07): "quiero que sigan una linea de UI vonstante, los botones no son como los de wow, o si bien se parece no tiene como esa escencia de wow moderno, porfa trabaja un diseño wow moderno, que se vea naturar de wow, te dejare imagenes de referencia de esa escencia que busco." In-game screenshots: guide window with yellow-bordered square icon buttons; options with red spellbook-arrow steppers (Classic asked for Minimal_Slider_* atlases that do not exist, so it fell back) and faint checkmarks.
- L2 (2026-12-07): "y el chat, dale un toque moderno igual, con los 3 botones lateralez izquierdos juntos como en las otras skins y bordes y color, lo que la skins sea un cam,bio en la tematica, pero no en funcionalidad, y que la UI de opciones mas modernas y una ruta mas hacia el futuro de los juegos"
- L3 (2026-12-07): Q: Classic stops turning the replacements off and draws them in the modern style? A: "Sí, así"
- L4: Research, Gethe/wow-ui-source live 12.1.7 (client is likely the "Camelot" game type: Mainline templates + Camelot overrides). Engram topic azerothroute/modern-blizzard-ui-art holds the full map. Key atlases: UI-Frame-Metal-* (ButtonFrameTemplateNoPortrait), UI-Frame-Inner* (Inset), UI-Frame-DiamondMetal-* (Dialog, header), FlatPanelBackgroundTemplate; RedButton-Exit*; common-button-square-gray-up/-down (icon drawn ADD as highlight); common-button-tertiary-*; uiframe-tab-*/uiframe-activetab-*; Options_Tab_*/Options_Tab_Active_*; Options_CategoryHeader_1..3, Options_List_Active/Hover, Options_InnerFrame; checkbox-minimal/checkmark-minimal; Minimal_SliderBar_Left/_Middle/Right/Button/Button_Left/Button_Right; minimal-scrollbar-*; common-dropdown-textholder + common-dropdown-a-button*; common-search-*; UIPanelButtonTemplate is file art Interface\Buttons\UI-Panel-Button-*.
- L5: T1 revert 3662278 (all 21 checks green). T2+T3 by a bounded writer, ed8a435: one ATLAS table in SkinClassic.lua feeds the painters and `/ar atlas`; RED skins_check:478 (ClassicAtlasNames nil), GREEN. Risk: item 6, the atlas shapes (metal corners, dropdown holder margins, scrollbar thumb without caps) only show in the client.
- L6: T4 inline, 0ddfdf9: RED unit_frames_check:216 (Classic rim 1,0.82,0), GREEN; all 21 checks green. Open: rowLabel stays gold (modern Settings labels are white); the three `/ar atlas` strings are English only.
- L7 (2026-12-07): In game `/ar atlas` reported "Classic atlases found: 58 / 58". Copy Chat showed the one-line search border stretched over its tall well and a gold custom close; fixed in e1f2e18 (RED skins_check tall-well checks and chat_meters_check:651; GREEN 21/21).
