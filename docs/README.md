# AzerothRoute — Documentación del proyecto

Addon propio de WoW (cliente **Forever**, interface 16001) que replica y moderniza la
funcionalidad de Zygor Guides Viewer: guías de leveo paso a paso, talentos, profesiones,
navegación con flecha y pines, tracking de quests, gear scoring y más.

Este repositorio contiene **solo investigación y planos** en esta fase: specs por subsistema,
arquitectura, esquemas de datos y plan de trabajo. El código llegará spec por spec según el roadmap.

## Índice de documentos

| Doc | Contenido | Estado |
|---|---|---|
| [00-plataforma-forever.md](docs/00-plataforma-forever.md) | Cliente Forever, restricciones de API, secret values, stack técnico | ✅ |
| [01-analisis-zygor.md](docs/01-analisis-zygor.md) | Ingeniería inversa completa de ZygorGuidesViewerForever | ⏳ |
| [02-arquitectura.md](docs/02-arquitectura.md) | Arquitectura general de AzerothRoute (módulos, eventos, datos) | ⏳ |
| [03-guide-dsl.md](docs/03-guide-dsl.md) | Gramática del DSL de guías (parser) | ⏳ |
| [04-esquemas-datos.md](docs/04-esquemas-datos.md) | Esquemas de todas las bases de datos (quests, NPCs, recetas, builds…) | ⏳ |
| specs/10-core.md | Core: bootstrap, módulo system, config, DB, eventos | ⏳ |
| specs/20-guide-engine.md | Motor de guías: Guide/Step/Goal, ciclo de vida, scoring | ⏳ |
| specs/21-parser.md | Parser del DSL | ⏳ |
| specs/30-navigation.md | Mapas, pines, flecha, rutas (LibRover-like), taxis, foglight | ⏳ |
| specs/40-quest-system.md | QuestTracking, QuestDB, chains, items de quest | ⏳ |
| specs/50-talent-advisor.md | Asesor de talentos y builds | ⏳ |
| specs/51-professions-skills.md | Profesiones y entrenamiento de habilidades | ⏳ |
| specs/60-items-gear.md | ItemScore, stat weights, GearFinder, upgrades | ⏳ |
| specs/70-ui-shell.md | Ventana principal, skins, tabs, GuideMenu, opciones | ⏳ |
| specs/80-inventory-gold-actionbar.md | Inventario, gold (AH), action bar, misc | ⏳ |
| [ROADMAP.md](ROADMAP.md) | Plan de trabajo tipo Gantt: fases, sprints, dependencias, hitos | ⏳ |

## Convenciones

- **RF-nn**: requisito funcional. **RNF-nn**: requisito no funcional. Las specs los numeran.
- Cada spec tiene: propósito, alcance, requisitos, diseño, datos, criterios de aceptación y
  dependencias con otras specs.
- El nombre interno/namespace del addon es `AR` (AzerothRoute), equivalente al `ZGV` de Zygor.
