Objective: the Talents panel puts the talent trees first, with the plan's steps in a sidebar that collapses, and no thin single-purpose pages.
Branch: feat/talents-panel-ux · Delivery: ask-on-risk · Runner: luajit Tests/<name>_check.lua (all at close)

## Specs

- S1 (L1): "necesito que reordenes el panel, mejora la experiencia UI/UX de este"
- S2 (L1): "no quiero ventanas de 1 sola opcion con poca data si ese se puede relacionar a otra ventana de datos generales de ese tipo" — Import a plan stops being a tab of its own (one paste box and a list the tabs already show) and becomes an inline card opened from the plan's header; Notes and Source (a one-line section) merge into one "About this plan" section; the footer (a bar for one or two buttons) goes, its actions move into the plan's header.
- S3 (L1): "que los talentos los pasos se puedan como ocultar tipo sidebar para que se vean principalmente el arbol y al presionar un boton expanda los pasos algo asi" — the steps list is a sidebar that collapses to a narrow rail (toggle button, progress, the next pick's icon); collapsed by default so the trees get the width; one button expands it; the choice is remembered.
- S4 (L1): "quiero que trabajes en mejorar el panel, y que de verdad se vea una version solida" — a fixed plan header: plan name and split, where you stand (status with the next pick), a progress bar, and the actions (Follow / Keep, Follow my spec, Apply talents, Remove plan, Import a plan) in one place.
- Out of scope: Tree.lua's drawing of the trees (only gets more width).

## Tasks

- T1 S2-S4 inline — View.lua: plan header, collapsible steps sidebar, inline import card, About this plan; load_check section 12 updated; strings translated (Core/Identity.lua). — done (see L3)
- T2 — all checks, fork parity, README, merge, in-game checklist. — done (22/22 checks; 762 regenerated files identical)

## Log

- L1 (2026-12-07): "necesito que reordenes el panel, mejora la experiencia UI/UX de este, no quiero ventanas de 1 sola opcion con poca data si ese se puede relacionar a otra ventana de datos generales de ese tipo, quiero que trabajes en mejorar el panel, y que de verdad se vea una version solida, que los talentos los pasos se puedan como ocultar tipo sidebar para que se vean principalmente el arbol y al presionar un boton expanda los pasos algo asi, tu sabes de UI/UX aplica todo tu conocimiento aca" (screenshot: Plan Reprensión, steps list left 272px, trees right, "Mantener este plan" alone in a footer).
- L2: Map. Talents/View.lua (own file, overwrite; tools/fork/files/Talents/View.lua) builds list (LIST_W 272) + detail (title, status note, summary, "Talent trees" head + TV.DrawTree, "Notes", "Source", footer Follow/Auto/Apply/Remove); nav tabs per plan + "Import a plan" tab (renderImport). Tree.lua sizes nodes from the width it gets (MAX_NODE 34). Tests: load_check section 12 (Import tab, ImportFromBoxes refusal, Remove on imported). Strings: Core/Identity.lua locale tables (own file).
- L3: T1 RED load_check (Import a plan still a tab; no SetImport/SetSteps/About), GREEN after the View.lua rewrite; tests call UIT.Render() after each action as the old ones did (repaint renders through the Picker, which the mock does not show). Four new strings in 9 locales (TALENTS_UX_LOCALES). Risk: item 6, the layout (header button widths, rail, card) is only checkable in the client.
