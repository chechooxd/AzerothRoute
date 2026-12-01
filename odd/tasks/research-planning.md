# Feature: research-planning
Objective: reverse-engineer ZygorGuidesViewerForever and produce full specs + Gantt planner for AzerothRoute (docs only, no code).
Branch: master (docs only) · Delivery: single-pr · Test runner: n/a (passive docs, structural readback)

## Specs
- S1: "analiza el proyecto de esta ruta F:\addons\ZygorGuidesViewerForever, haz ingeneria inversa para crear mi propio addons de leveo, talentos, profeciones, etc. analizalo completamente"
- S2: "genera las specs de cada funcionalidad a trabajar, motores, todo lo necesario"
- S3: "no metas nada de codigo solo escribe los planos para llegar a ese proyecto"
- S4: "genera un tipo carta gant o planner para comenzar a trabajar en el codigo e ir tomando spec por spec hasta llegar al producto final"

## Tasks
- T1 [S1,S2,S3] 01-analisis-zygor + specs/10-core — delegated (parallel writers)
- T2 [S1,S2,S3] 03-guide-dsl + specs/20 + specs/21 — delegated
- T3 [S1,S2,S3] specs/30-navigation — delegated
- T4 [S1,S2,S3] specs/40-quest-system — delegated
- T5 [S1,S2,S3] specs/50 + specs/51 — delegated
- T6 [S1,S2,S3] specs/60-items-gear — delegated
- T7 [S1,S2,S3] specs/70-ui-shell — delegated
- T8 [S1,S2,S3] specs/80-inventory-gold-actionbar — delegated
- T9 [S2] 02-arquitectura + 04-esquemas-datos — inline (synthesis)
- T10 [S4] ROADMAP.md — inline (synthesis)

## Log
- L1 (2026-11-15): "necesito que analices el proyecto de esta ruta F:\addons\ZygorGuidesViewerForever, haz ingeneria inversa para crear mi propio addons de leveo, talentos, profeciones, etc. analizalo completamente, genera las specs de cada funcionalidad a trabajar, motores, todo lo necesario, enfocate al 100% en solo la investigacion y planeacion del proyecto, no metas nada de codigo solo escribe los planos para llegar a ese proyecto, una vez tengas toodo visto , genera un tipo carta gant o planner para comenzar a trabajar en el codigo e ir tomando spec por spec hasta llegar al producto final."
- L2: docs/README.md and docs/00-plataforma-forever.md pre-existed; index in README defines target files. Route: 8 parallel writers (writer trigger a: independent units, disjoint files, each several minutes), synthesis inline.
