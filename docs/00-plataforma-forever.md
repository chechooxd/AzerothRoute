# SPEC-00 · Plataforma objetivo y restricciones técnicas

> Proyecto **AzerothRoute** — viewer de guías de leveo propio para *World of Warcraft: Forever*.
> Este documento define el terreno: qué cliente atacamos y qué límites impone. Todo el resto de
> specs asume estas restricciones como ley.

## 1. El cliente: WoW Forever (Camelot)

| Dato | Valor |
|---|---|
| Juego | World of Warcraft: **Forever** (Classic+ de Blizzard, lanzado 2026-11-04) |
| TOC Interface | `## Interface: 16001` |
| `WOW_PROJECT_ID` | `18` (`WOW_PROJECT_CAMELOT`) — *verificado en Flavour.lua del addon de referencia* |
| Codename interno | Camelot (alias TOC: `_Forever.toc` / `_Camelot.toc`) |
| Familia de UI | **Mainline** (comparte la arquitectura y la mayoría de APIs de 12.1.5 / Midnight) |
| Carpeta de instalación | `World of Warcraft\_forever_\Interface\AddOns\<Addon>\` |
| Lua | 5.1 modificado: sin `goto`, sin `//`, sin operadores bitwise nativos (usar lib `bit`), sin `io`/`os`/`require`/`dofile` |
| Build de referencia | 1.60.1.70790 (launch) |

**Consecuencia clave:** NO es un cliente Classic Era. El contenido del juego es vanilla/Classic+
pero la API es moderna (Mainline). El addon de referencia (Zygor Forever) es en realidad la codebase
Classic de Zygor con capas de adaptación; nosotros escribimos **nativo para Forever** desde el día 1.

## 2. API: moderna, no clásica

Reglas confirmadas por la comunidad de autores de addons para Forever:

- **Usar namespaces `C_*`**: `C_Spell.GetSpellInfo` (devuelve tabla), `C_Item.GetItemInfo`,
  `C_QuestLog.*`, `C_Map.*`, `C_TradeSkillUI.*`, `C_Talent*`/`C_Specialization*` (según aplique).
- **Globales clásicos ausentes**: `GetSpellInfo`, `GetItemInfo`, `GetSpellBookItemName`,
  `GetNumTalentTabs`, `GetTalentInfo`, `GetNumSkillLines` → NO existen. Todo vía `C_*`.
- **Datos asíncronos**: `C_Spell`/`C_Item` devuelven `nil` hasta que se cachean; pedir carga y
  escuchar `SPELL_DATA_LOAD_RESULT` / `ITEM_DATA_LOAD_RESULT`.
- **Map pins**: `C_Map.SetUserWaypoint` con `UiMapPoint`; NO llamar
  `C_SuperTrack.SetSuperTrackedUserWaypoint` (acción protegida que registra fallo de interfaz).
- **Links de item/spell**: pasar por `HandleModifiedItemClick`.
- **Detección de sabor**: nunca por prefijo de versión ("empieza en 1" → Classic Era 11509 también
  cumple). Comparar constantes nombradas (`WOW_PROJECT_ID == WOW_PROJECT_CAMELOT`) y/o
  `select(4, GetBuildInfo())` + probe de presencia de API.

## 3. Desarme de addons estilo Midnight (activo en Forever)

- **Secret values**: `UnitHealth("player")` y similares pueden ser *secret numbers*
  (`type()` dice "number" pero la aritmética/comparación lanza error). Nombres de unidad pueden ser
  *secret strings*; `UnitCanAttack`/`UnitExists` *secret booleans*.
  → Regla: antes de comparar/ramificar/imprimir valores de unidad, guardar con
  `issecretvalue` si existe; pasar health directo a `StatusBar:SetMinMaxValues/SetValue`.
- **Combat log restringido**: registrarse a `COMBAT_LOG_EVENT_UNFILTERED` lanza error;
  `CombatLogGetCurrentEventInfo` reportado no disponible.
  → NO diseñar nada que dependa de combat log (ni damage meters, ni detección de kills por CLEU).
  La detección de progreso de quest debe apoyarse en `C_QuestLog` y eventos de quest.
- **Acciones prohibidas** (registran "Interface action failed"): `ChatFrame_OpenChat`,
  `ChatEdit_ActivateChat`, automatizar diálogo/aceptar quests en nombre del jugador,
  escribir atributos secure en frames de Blizzard.
- **Secure snippets**: la compilación falló en builds beta (click-casting, paging). No depender
  de ello; usar botones propios con atributos secure estándar y respetar `InCombatLockdown()`.
- `pcall` no hace segura una llamada protegida: el cliente registra el fallo igual.

## 4. Implicaciones de diseño para AzerothRoute

1. **Sin automatización de quests** (aceptar/entregar automático tipo QuestAutoAccept de Zygor):
   en Forever eso cae en acciones protegidas. El addon *asiste e informa*, el jugador hace click.
   → La spec de "auto-accept" se redefine como: detección de ventana de quest abierta, resaltado,
   y guía de pasos; nada de simular clicks.
2. **Detección de kills/objectives solo por quest log** (`C_QuestLog` + `QUEST_LOG_UPDATE`,
   `QUEST_WATCH_UPDATE`, etc.), nunca por combat log.
3. **Arquitectura de datos pesados fuera de Lua hot-path**: bases (quests, NPCs, recetas, builds)
   como archivos de datos cargados lazy (`LoadOnDemand`-style por tabla o parse diferido).
4. **SavedVariables** se leen en `ADDON_LOADED` del propio addon, nunca a nivel de archivo.
5. **Un solo frame de eventos + tabla de handlers por evento** (patrón recomendado, sin cadenas
   if/elseif ni polling con OnUpdate cuando existe evento).
6. **UI "skin and inform"**: no reemplazar frames de Blizzard ni sistemas que Blizzard ya provee.

## 5. Stack técnico elegido (propuesta)

| Capa | Decisión | Motivo |
|---|---|---|
| Lenguaje | Lua 5.1 (WoW) | único permitido |
| Librerías | **Sin Ace3 en v1**; core propio mínimo + librerías embebidas selectivas (p. ej. HandyNotes/HereBeDragons-2.0 para coords, si aporta) | Zygor empaqueta Ace3 completo (6 MB); un core propio pequeño reduce superficie y carga. HereBeDragons es el estándar de facto para mapas multi-continent |
| Formato de guías | DSL de texto propio (ver SPEC-02), archivos `.lua` con `RegisterGuide(...)` | compatible conceptualmente con el ecosistema Zygor, fácil de autorar y versionar |
| Persistencia | SavedVariables propio con versión de esquema + migraciones | control total, perfiles por cuenta/ personaje |
| Distribución | Carpeta única, TOC `16001`, sufijo `_Forever.toc` opcional | CurseForge flavor Forever (`gameVersionTypeId=88568`) |

## 6. Riesgos de plataforma

| Riesgo | Impacto | Mitigación |
|---|---|---|
| Blizzard mueve el interface number o restringe más APIs en parches | Alto | Capa de abstracción de API (`AR.Api`) con probes de capacidad; tests de humo por build |
| Secret values expandiéndose a más APIs | Medio | `issecretvalue` centralizado en la capa de abstracción |
| Datos de contenido Forever incompletos (zonas/quests nuevas vs vanilla) | Alto | DB inicial basada en Classic Era + pipeline de corrección con datos de Forever (fase de datos dedicada) |
| Pathfinding/rutas de vuelo cambian en Forever (nuevas zonas) | Medio | Cache de rutas regenerable; diseño de LibRover propio tolerante a datos faltantes |
