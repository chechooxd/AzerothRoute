# SPEC-40 · Sistema de quests y conocimiento del mundo

> Proyecto **AzerothRoute** (`AR`) · cliente WoW Forever (interface 16001, API estilo Mainline).
> Documento de planificación: no contiene código. Toda referencia a Zygor apunta a
> `F:\addons\ZygorGuidesViewerForever` (solo lectura) con formato `archivo:línea`.
> Restricciones de plataforma: ver [00-plataforma-forever.md](../00-plataforma-forever.md).

---

## 1. Propósito

Definir el subsistema que **sabe qué pasa con las quests del jugador y dónde están las cosas del
mundo**: estado del quest log y de sus objetivos, historial de quests completadas, base de datos
estática de quests y cadenas, items de quest, asistencia en las ventanas de quest, base de NPCs y
buscador de servicios (vendedores, entrenadores, buzones…), visor 3D de criaturas, reputación,
mazmorras y fases.

Este subsistema es el **proveedor de verdad** que consume el motor de guías (SPEC-20) para decidir
si un goal (`accept`, `turnin`, `q`/objetivo, `kill`, `rep`, `phase`…) está completo, y el que
alimenta navegación (SPEC-30) con coordenadas de NPCs.

## 2. Alcance

### Incluye

| Bloque | Resumen |
|---|---|
| Quest State Service | Escaneo del quest log, objetivos, historial completado, eventos de dominio, diarias. |
| Quest DB | Esquema de datos de quests (inicio, fin, objetivos, requisitos), carga diferida, índice quest→guías. |
| Cadenas | Grafo de prerrequisitos/sucesores, breadcrumbs, exclusiones, validez (`IsQuestPossible`), catch-up. |
| Items de quest | Botón seguro para usar items de objetivo, sugerencia de equipar items de quest, protección de venta. |
| Asistencia en ventana de quest | Sustituto de *auto-accept*: resaltar, informar, sugerir recompensa. **Sin clicks simulados.** |
| NPC DB + NPC Finder | Base de NPCs de servicio por categoría, búsqueda del más cercano, buzones, ubicaciones favoritas. |
| Creature Viewer | Visor 3D del NPC/objeto del paso actual. |
| Creature Detector | Sugerir guía al targetear montura/mascota (baja prioridad). |
| Reputación | Caché y API de reputaciones, cálculo de distancia a un standing. |
| Mazmorras | Catálogo de mazmorras/raids de Forever (niveles, mapas). |
| Fases | Flags de fase de contenido. |
| Anuncios | Mensaje opcional de subida de nivel (opt-in). |
| Datasets | Esquemas, fuentes, pipeline de construcción y recolector in-game para datos Forever. |

### Excluye

- Parser del DSL y semántica de goals (SPEC-21, SPEC-20). Aquí solo se expone la API que consultan.
- Pathfinding, flecha, pines y taxis (SPEC-30). Aquí solo se entregan destinos.
- Puntuación de items para elegir recompensa (SPEC-60). Aquí solo se consume su resultado.
- Entrenadores de habilidades/profesiones como lógica de negocio (SPEC-51); aquí solo la ubicación del NPC.
- **Aceptar, entregar o elegir recompensa automáticamente** (prohibido en Forever, ver §8).
- Detección de kills o progreso por combat log (prohibido en Forever).
- World quests, bounties, paragon, renown/major factions, covenants (no aplican a Forever; ver §8).

## 3. Referencia Zygor (ingeniería inversa)

### 3.1 Inventario de archivos analizados

| Archivo | Líneas | Rol |
|---|---|---|
| `QuestTracking.lua` | 581 | Caché del quest log, parseo de objetivos, eventos de quest nueva/completada/perdida/abandonada, limpieza de quests inútiles. |
| `QuestDB.lua` | 563 | Índice guía→quests (`Quest_Cache*`), "buscar quest en guías", caché de nombres de quest. |
| `Code-Forever/QuestDB.lua` | 783 | Validez por cadenas (`IsQuestPossible`), `GetChain`, catch-up SIS (`FindStartingPoint`), popup "Guide Helper". |
| `Data-Forever/QuestDBData.lua` | 2706 | Datos guía→quest IDs por facción, con condiciones. |
| `Data-Forever/QuestDBDataSeason.lua` | 0 | Vacío en Forever. |
| `QuestAutoAccept.lua` | 383 | Auto aceptar/entregar/elegir recompensa vía gossip/quest frames. |
| `Code-Forever/QuestAutoAccept.lua` | 0 (1 comentario) | Sin overrides: Forever usa la misma automatización. |
| `ChainsParser.lua` | 294 | Parser del mini-lenguaje de cadenas → `Chains`, `RevChains`, `ChainsBreadcrumbs`, `ChainsSiblings`, `ChainsInProgress`. |
| `Data-Forever/Chains.lua` | 1530 | Texto de cadenas (`RegisterQuestChains`). |
| `Item-Quest.lua` | 400 | Glow de recompensa sugerida, popup para equipar item de quest, items protegidos. |
| `UiWidgets/ActionButton.lua` | — | Botón seguro (`SecureActionButtonTemplate`) usado para items/spells de goals. |
| `CreatureDetector.lua` | 290 | Target → detectar montura/mascota → sugerir guía. |
| `CreatureViewer.lua` | 1026 | Visor 3D (`PlayerModel`) de NPCs/objetos del paso. |
| `Data-Forever/NPCModels*.lua`, `ObjectModels*.lua`, `DisplayModelsExtra.lua` | 45460 / 582 / 28 / 7432 / 519 / 10 | NPC→displayID, objeto→ruta de modelo, ajustes de cámara. |
| `Data-Forever/NPCData.lua` | 2931 | NPCs de servicio por categoría + buzones. |
| `WhoWhere.lua` | 609 | Buscador de NPC más cercano, buzones, ubicaciones favoritas. |
| `Faction.lua` | 1024 | Caché de reputaciones, tipos de standing, API `GetReputation`. |
| `Dungeons.lua` + `Data-Forever/Dungeons.lua` | 111 / 83 | Catálogo de mazmorras y fases de contenido. |
| `Data-Forever/Phases.lua` | 5 | Tabla de fases vacía. |
| `Announcements.lua` | 57 | Mensaje de subida de nivel a chat. |

### 3.2 Comportamientos observados (resumen con evidencia)

**Quest log y objetivos**
- El cálculo del log se dispara en `QUEST_LOG_UPDATE`, `QUEST_WATCH_LIST_CHANGED` y al arrancar
  (`QuestTracking.lua:5-22`); se re-evalúa el paso 0,1 s después (`QuestTracking.lua:409-414`).
- En combate, si no hay ventana de quest/gossip abierta, el escaneo se *throttlea* a 0,5 s
  (`QuestTracking.lua:153-158`); no escanea durante pantalla de carga (`QuestTracking.lua:163`).
- Por cada entrada no-cabecera de `C_QuestLog.GetInfo(i)` construye un registro con título (limpiando
  `[nn]`), texto, nivel, tipo (`tagnum`), `complete`, `failed`, diaria/semanal, objetivos, id e índice
  (`QuestTracking.lua:195-232`). Mantiene `quests` (lista) y `questsbyid` (mapa persistente en sesión).
- Objetivos: usa los globales clásicos `GetNumQuestLeaderBoards`/`GetQuestLogLeaderBoard` y **parsea el
  texto** "n/m" con regex (`QuestTracking.lua:57-104`, `107-134`); barras de progreso con
  `GetQuestProgressBarPercent`. Tiene overrides por quest (`quest_force_overrides`, `QuestTracking.lua:103-105`).
- World quests vía `GetTaskInfo`/`GetQuestObjectiveInfo` (`QuestTracking.lua:236-260`) — irrelevante en Forever.

**Historial completado**
- `completedQuests` es una tabla con metatabla `__index` que delega en
  `C_QuestLog.IsQuestFlaggedCompleted` y se sobrescribe con `true` al completar en sesión
  (`QuestTracking.lua:29-31`, `483`).
- Detección de completado: (a) parseo del mensaje de sistema `ERR_QUEST_COMPLETE_S` en
  `CHAT_MSG_SYSTEM` con guarda de *secret value* (`QuestTracking.lua:419-440`); (b) desaparición del
  log + id registrado en `QUEST_COMPLETE` (`QuestTracking.lua:280-297`, `507-512`); buffer de 3 s de
  quests perdidas para reconciliar orden de eventos (`QuestTracking.lua:294-296`).
- Abandono detectado con `hooksecurefunc` sobre `C_QuestLog.SetAbandonQuest`/`AbandonQuest`
  (`QuestTracking.lua:12-13`, `514-536`).
- Goals consultan `questsbyid[id].inlog`, `completedQuests[id]` y objetivos por índice (`Goal.lua:1036-1043`,
  `1225-1270`).

**Quest DB (índice guía→quests)**
- Zygor **no tiene una base de quests con NPCs/coordenadas**: `QuestDBData.lua` solo mapea
  *título de guía* → paquetes `{ids="...", cond=..., cond_if=...}` separados en Accept/Turnin y por facción
  (`QuestDBData.lua:1`, `749`, `1371`, `2100`). Las coordenadas viven dentro de los pasos de guía.
- En `Init` filtra por facción, evalúa `cond` (raza/clase) una sola vez, expande `ids` y construye
  `GuideForQuest[questID] → {guías}` (`QuestDB.lua:22-139`), cediendo con corrutinas.
- `GetGuidesForQuest` decide buscar el paso `accept` o `turnin` según si la quest está completada
  (`QuestDB.lua:141-198`). Botón "Find in Zygor" en el detalle del quest log (`QuestDB.lua:200-266`).
- Nombres de quest cacheados en SavedVariables por locale y versión (`QuestDB.lua:374-413`, `534-541`).
  Defecto observado: el hilo de caché usa una variable no definida (`QuestDB.lua:358`) — no replicar.
- Volumen Forever: ~2 695 IDs clásicos y **412 IDs ≥ 90000** (contenido nuevo de Forever) en
  `QuestDBData.lua` (conteo propio sobre el archivo).

**Cadenas**
- Mini-DSL documentado en `Chains.lua:4-24`: `A,B` (B requiere A), `A and B,C`, `A or B,C`,
  `A breadcrumb`, `A inlog`, prefijos de facción `A `/`H `. Parser en `ChainsParser.lua:15-216`;
  genera `Chains[post] = pre | {"AND"|"OR", ...}`, `RevChains`, `ChainsBreadcrumbs`, `ChainsSiblings`
  (exclusividad OR), `ChainsInProgress`. Admite `func <lua>` con `loadstring` (`ChainsParser.lua:36-39`).
- `IsQuestPossible` → `VALID_NOW | VALID_FUTURE | VALID_NEVER` considerando sucesor completado,
  hermanos OR, breadcrumbs, prereq en log o entregable en el mismo paso (`Code-Forever/QuestDB.lua:19-100`).
- Catch-up "SIS": `FindStartingPoint` elige guía sugerida por nivel, busca el paso `ding` del nivel,
  recolecta cadena pendiente y define un destino; `MaybeSkipThisGoal` salta goals fuera de cadena
  (`Code-Forever/QuestDB.lua:170-461`). Modo "solo entregas" (`guideTurnInsOnly`, `QuestDB.lua:340-348`).
- Limpieza: marca quests "inútiles" (no en guía, no diarias…) y ofrece abandonarlas llamando
  `C_QuestLog.AbandonQuest` (`QuestTracking.lua:538-581`).

**Auto-accept (no portable)**
- Registra `GOSSIP_SHOW`, `QUEST_GREETING`, `QUEST_DETAIL`, `QUEST_PROGRESS`, `QUEST_COMPLETE`,
  `QUEST_FINISHED`, `QUEST_ACCEPTED` y un timer de reintento cada 2 s (`QuestAutoAccept.lua:19-31`, `73-96`).
- Llama `C_GossipInfo.SelectAvailableQuest/SelectActiveQuest`, `AcceptQuest`, `CompleteQuest`,
  `GetQuestReward` y simula click de recompensa (`QuestAutoAccept.lua:98-150`, `198-235`, `271-290`).
- Bloqueo por Alt, por declinar reciente y por lista negra (`QuestAutoAccept.lua:10-17`, `37-49`).
- Activado por defecto (`Options.lua:697`). `Code-Forever/QuestAutoAccept.lua` confirma que no hay
  adaptación para Forever.

**Items de quest**
- Botones de goal: `SecureActionButtonTemplate` + `SecureHandlerStateTemplate` con atributos
  `type=item`, `item=item:<id>`, siempre comprobando `InCombatLockdown()` (`UiWidgets/ActionButton.lua:76-120`,
  `244-256`). Usa un snippet `_onstate-combathide` (`UiWidgets/ActionButton.lua:87`).
- El click programático del botón se desactivó por no permitido (`Goal.lua:5137-5142`).
- `Item-Quest.lua`: glow de recompensa sugerida (`:18-62`), índice de recompensa por mejora o
  precio de venta (`:79-121`), caché quest→item a equipar (`:143-171`), items protegidos por zona o
  quest (`:173-200`), popup equipar/re-equipar (`:301-388`).

**NPCs y WhoWhere**
- `NPCData.lua`: ~2 764 NPCs en 41 categorías (Vendor, Repair, Flight master, Trainer<Profesión>,
  Class<Clase>, Banker, Auctioneer, Stable Master, Innkeeper vía LibRover…) + 53 buzones
  (`NPCData.lua:2-2877`, `2878`). Registro: `npcID=s<A|H|B>|m<mapID>|x<..>|y<..>[|c<condición>][|w..][|r..]`.
- Parseo perezoso: el blob de texto se busca con patrones al consultar (`WhoWhere.lua:356-404`);
  se filtran NPCs de facción hostil al cargar (`WhoWhere.lua:383-389`).
- Búsqueda directa: recorre la categoría en corrutina y elige el más cercano por distancia de zona
  (`WhoWhere.lua:225-251`); búsqueda "smart" pasa todos los candidatos del continente a LibRover como
  destinos múltiples y toma el de menor coste de ruta (`WhoWhere.lua:270-316`).
- Limpia el waypoint manual al cerrar la interacción con ese NPC (`WhoWhere.lua:485-507`).
  Ubicaciones favoritas grabadas por personaje (`WhoWhere.lua:509-603`).

**Visor 3D y detector**
- Decide modelos por goal: `model`, objeto `click`, `mobs`, `kill targets`, `npcid` y también de pasos
  sticky (`CreatureViewer.lua:75-199`). Prioridad: ruta de modelo > displayID > creatureID
  (`CreatureViewer.lua:948-981`), con ajustes de cámara por NPC/objeto/display (`:983-1010`).
- `NPCModels`: ~45 455 pares `npcID=displayID` en un blob con `__index` por patrón
  (`NPCModels_parse.lua:3-6`); `ObjectModels`: rutas de modelo comprimidas por diccionario de bytes y
  sufijo `.mdx` (`ObjectModels.lua`, función `unpak` al final).
- `CreatureDetector`: en `PLAYER_TARGET_CHANGED` comprueba secret values de `UnitIsPlayer`,
  `UnitCreatureType`, `UnitGUID` antes de usar (`CreatureDetector.lua:24-38`, `226-240`).

**Reputación**
- Normaliza `C_Reputation.GetFactionDataByID` a la firma clásica (`Faction.lua:12-20`); tipos de standing
  con umbrales y colores (`Faction.lua:38-420`); recorre IDs 1..5000 en cada `UPDATE_FACTION`
  (`Faction.lua:8`, `662-682`, `720-725`); `GetReputation` admite id o nombre localizado con caché y
  duplicados conocidos (`Faction.lua:688-718`); objeto `Rep` con `CalcTo`, `EqualOrAbove`, `Going`…
  (`Faction.lua:845-1000`). Reputaciones "falsas" para pruebas (`Faction.lua:512-521`).

**Mazmorras, fases, anuncios**
- `Dungeons` resuelve por id con datos hardcodeados o `GetLFGDungeonInfo` (`Dungeons.lua:27-87`);
  Forever trae 31 entradas hardcodeadas incluidas nuevas (City of Dalaran, Excavation Site: Wetlands,
  Hall of Thanes, Ruins of Lordaeron) y otras comentadas sin id (`Data-Forever/Dungeons.lua:23-72`).
- `Phases` vacío en Forever (`Data-Forever/Phases.lua`); goal `phase` lee `ZGV.Phases[name]` (`Goal.lua:885-899`).
- Anuncio de nivel a EMOTE/PARTY/GUILD con guarda `InChatMessagingLockdown` (`Announcements.lua:46-54`).

## 4. Requisitos funcionales

### 4.1 Quest State Service

| ID | Requisito |
|---|---|
| RF-40-01 | **Escaneo del quest log.** Mantener una caché `QuestLogCache` con una entrada por quest del log (id, título limpio, nivel, tipo, frecuencia, `isComplete`, `isFailed`, índice, objetivos). Recalcular de forma *coalescida* (máx. 1 escaneo por frame/ventana configurable, por defecto 0,2 s) ante eventos de quest; nunca por `OnUpdate` continuo. |
| RF-40-02 | **Objetivos estructurados.** Obtener objetivos mediante la API estructurada (`C_QuestLog.GetQuestObjectives`: texto, tipo, `finished`, `numFulfilled`, `numRequired`) con fallback a globales clásicos solo si la sonda de capacidad lo exige. **Prohibido** depender del parseo de texto localizado salvo para mostrar. Soportar barra de progreso (porcentaje) y objetivos opcionales. |
| RF-40-03 | **Historial completado.** Exponer `IsCompleted(questID)` respaldado por `C_QuestLog.IsQuestFlaggedCompleted`, con capa de sesión que marque como completada una quest entregada antes de que el servidor refresque el flag. Sin persistencia propia de completadas salvo diarias/semanales (RF-40-05). |
| RF-40-04 | **Eventos de dominio.** Publicar en el bus interno (SPEC-10): `AR_QUEST_ACCEPTED`, `AR_QUEST_OBJECTIVE_CHANGED`, `AR_QUEST_READY` (todas las metas cumplidas), `AR_QUEST_TURNED_IN`, `AR_QUEST_ABANDONED`, `AR_QUEST_REMOVED`, `AR_QUEST_FAILED`, derivados de diferencias entre escaneos + eventos nativos (`QUEST_ACCEPTED`, `QUEST_TURNED_IN`, `QUEST_REMOVED`). **No** usar `CHAT_MSG_SYSTEM` como fuente primaria. |
| RF-40-05 | **Diarias/semanales.** Registrar entregas de quests repetibles con marca temporal y reiniciarlas según el reset diario/semanal del reino; exponer `IsRepeatableDoneThisPeriod(questID)`. |
| RF-40-06 | **API de consulta para goals.** Ofrecer a SPEC-20: `IsInLog`, `IsCompleted`, `IsReadyToTurnIn`, `GetObjective(questID, n)`, `GetObjectiveProgress`, `GetQuestTitle(questID)` (con carga asíncrona `QUEST_DATA_LOAD_RESULT`). |

### 4.2 Quest DB y cadenas

| ID | Requisito |
|---|---|
| RF-40-07 | **Quest DB estática.** Base de datos de quests Forever (esquema §7.1) cargada de forma diferida (addon de datos LoadOnDemand o blob parseado bajo demanda), consultable por id: inicio/fin (NPC/objeto/item), nivel, requisitos de raza/clase/nivel/skill/reputación, objetivos con sus fuentes (criaturas, objetos, items) y zonas. |
| RF-40-08 | **Índice quest→guías.** Construir al cargar guías (SPEC-20) el índice `questID → [(guía, paso accept), (guía, paso turnin)]`, derivado del parseo de guías en vez de un archivo mantenido a mano como `QuestDBData.lua`. |
| RF-40-09 | **"Buscar en AzerothRoute".** En el detalle de quest del quest log/mapa, mostrar un botón propio (no secure, sin tocar frames Blizzard) que abra el menú de guías filtrado por la quest y enfoque el paso de aceptación o de entrega según `IsCompleted`. |
| RF-40-10 | **Grafo de cadenas.** Representar prerrequisitos (AND/OR), sucesores, breadcrumbs, exclusiones mutuas (hermanos OR) y "requiere en log". Fuente: compilado offline desde la Quest DB (`preQuestSingle/Group`, `exclusiveTo`, `breadcrumbFor`) + fichero de correcciones manuales. Sin código ejecutable en datos. |
| RF-40-11 | **Validez de quest.** `GetQuestAvailability(questID) → NOW | FUTURE | NEVER | UNKNOWN` con motivo legible, mismas reglas que `IsQuestPossible` de Zygor (sucesor hecho, hermano exclusivo hecho, prereqs en log/completadas/entregables en el paso actual, breadcrumbs) + requisitos de nivel/raza/clase de la Quest DB. |
| RF-40-12 | **Catch-up (punto de partida inteligente).** Dado nivel y quests completadas, proponer guía + paso de inicio y la lista de quests de cadena pendientes; permitir modo "solo entregas" y cancelar. Registro de decisiones consultable (debug). |
| RF-40-13 | **Limpieza de quests.** Listar quests del log que ninguna guía activa usa (excluyendo repetibles, cuenta, legendarias) y ofrecer abandonarlas **una por una con click explícito del usuario**; si `AbandonQuest` resulta protegida en Forever, degradar a "abrir quest log en esa quest". |

### 4.3 Items de quest

| ID | Requisito |
|---|---|
| RF-40-14 | **Botón de uso de item.** Para goals `use`/`kill+use`/`click` con item, ofrecer un botón propio basado en `SecureActionButtonTemplate` (atributos `type=item`, `item=item:<id>`), configurado **solo fuera de combate**; los cambios pedidos en combate se encolan y aplican en `PLAYER_REGEN_ENABLED`. Mostrar cooldown y cantidad. Nunca activarlo por código. |
| RF-40-15 | **Detección del item de quest.** Resolver el item de un goal por: dato explícito del goal → Quest DB (`sourceItem`/item de inicio) → item especial del quest log (`GetQuestLogSpecialItemInfo` si existe, verificar). |
| RF-40-16 | **Equipar item de quest.** Si un goal pide equipar un item (disfraz, herramienta), sugerirlo con un popup informativo y recordar re-equipar el original al terminar (persistencia por perfil de `questItemEquip`). El equipado lo hace el jugador (click en el popup = acción de hardware; verificar si `C_Item.EquipItemByName` está permitido desde click). |
| RF-40-17 | **Items protegidos.** Exponer `IsProtectedQuestItem(itemID)` (requerido por quest activa, zona o goal) para que SPEC-80 no lo venda/borre. |

### 4.4 Asistencia en ventana de quest (reemplazo de auto-accept)

| ID | Requisito |
|---|---|
| RF-40-18 | **Detección de interacción.** Detectar apertura de gossip/quest frames (`GOSSIP_SHOW`, `QUEST_GREETING`, `QUEST_DETAIL`, `QUEST_PROGRESS`, `QUEST_COMPLETE`, `QUEST_FINISHED`, `PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE`) e identificar NPC (npcID desde GUID con guarda de secret value) y quests ofertadas/activas. |
| RF-40-19 | **Resaltado e información.** Marcar visualmente (overlay propio anclado, sin modificar frames ni atributos Blizzard) las quests que la guía pide aceptar/entregar en ese NPC y las "irrelevantes"; mostrar un aviso en la ventana de AR ("Acepta X", "Entrega Y", "Esta quest no la usa tu guía"). |
| RF-40-20 | **Sugerencia de recompensa.** En `QUEST_COMPLETE`, pedir a SPEC-60 la mejor recompensa (mejora o mayor precio de venta) y resaltarla con glow; esperar carga asíncrona de items. **No** seleccionar ni entregar. |
| RF-40-21 | **Registro del último dador.** Guardar npcID y tiempo de la última aceptación/cierre para goals tipo `noquest`/"habla con" (equivalente a `last_questgiver_*`, `QuestAutoAccept.lua:295-310`). |

### 4.5 Mundo: NPCs, visor, reputación, mazmorras, fases

| ID | Requisito |
|---|---|
| RF-40-22 | **NPC DB.** Base de NPCs (esquema §7.3) con id, nombre por locale, facción, mapa/coords (múltiples spawns), roles de servicio (vendor, repair, trainer:<skill>, class:<clase>, flightmaster, innkeeper, banker, auctioneer, stablemaster, mailbox-objeto…), condiciones (nivel, raza) y modelo. |
| RF-40-23 | **NPC Finder.** `FindNearest(role, opts)` → destino más cercano filtrado por facción y condición; modo directo (distancia) y modo ruta (delegar a SPEC-30 con destinos múltiples y elegir menor coste). Ejecución troceada (sin congelar frames). Menú por categorías dependiente de clase y profesiones de Forever. |
| RF-40-24 | **Buzones y favoritos.** Buzón más cercano; grabar/renombrar/borrar ubicaciones favoritas por personaje; limpiar el waypoint manual al interactuar con el NPC destino. |
| RF-40-25 | **Creature Viewer.** Mostrar el/los modelos 3D relevantes del paso actual (NPC objetivo, mobs a matar, objeto a clicar) con rotación, ciclo entre varios modelos y ajustes de cámara por modelo; degradar a "sin modelo" si no hay datos. |
| RF-40-26 | **Creature Detector (opcional).** Al targetear una montura/mascota con guía asociada, notificar la guía. Con guardas de secret value; desactivado por defecto. |
| RF-40-27 | **Servicio de reputación.** Caché de reputaciones por factionID (standing, min, max, valor, progreso) actualizada en `UPDATE_FACTION` solo para facciones conocidas (lista de Forever, no barrido 1..5000); API `GetReputation(id|nombre)` con `CalcTo(standing)`, `EqualOrAbove`, `Below`, texto de progreso; notificación opcional de cambios. |
| RF-40-28 | **Catálogo de mazmorras.** Datos estáticos de mazmorras/raids de Forever (id, instanceID, nombre, nivel mínimo/recomendado, tamaño, mapa interior, entrada en el mundo, fase) consultables por id o nombre; usados por GearFinder (SPEC-60) y menú de guías. |
| RF-40-29 | **Fases de contenido.** Tabla de flags de fase (p. ej. desbloqueo de raids/zonas de Forever) editable por datos y por opción de usuario; consultada por goals `phase` y por el catálogo de mazmorras. |
| RF-40-30 | **Anuncio de nivel (opt-in).** Enviar mensaje de subida de nivel con tiempo jugado al canal elegido, desactivado por defecto y respetando `InChatMessagingLockdown`. |

### 4.6 Datos

| ID | Requisito |
|---|---|
| RF-40-31 | **Pipeline de datasets.** Herramienta offline (fuera del addon) que construye los archivos de datos (quests, NPCs, objetos, items de inicio, cadenas, modelos, mazmorras, facciones) desde fuentes con licencia verificada y aplica parches manuales Forever (§7.10). |
| RF-40-32 | **Recolector in-game (modo datos).** Modo opcional que registra en SavedVariables observaciones del jugador (quest aceptada/entregada + npcID + mapa/coords, objetivos, spawns de NPCs de servicio) para completar contenido nuevo de Forever; exportable para el pipeline. |

## 5. Requisitos no funcionales

| ID | Requisito |
|---|---|
| RNF-40-01 | **Rendimiento:** un escaneo completo del log (≤ 25 quests) < 1 ms promedio; sin asignaciones de tablas nuevas por escaneo (reutilizar). |
| RNF-40-02 | **Memoria:** Quest DB + NPC DB + modelos residentes < 15 MB; carga diferida, índices por id; blobs de texto parseados bajo demanda como en `NPCModels_parse.lua`. |
| RNF-40-03 | **Arranque:** construcción de índices (quest→guía, cadenas inversas) troceada en corrutinas sin superar ~8 ms por frame. |
| RNF-40-04 | **Cumplimiento Forever:** cero llamadas a funciones de quest/gossip que acepten, entreguen o elijan; cero uso de combat log; cero escritura de atributos en frames Blizzard; cero snippets secure restringidos. Verificable por revisión y por test de humo sin "Interface action failed". |
| RNF-40-05 | **Secret values:** toda lectura de unidad (`UnitGUID`, `UnitName`, `UnitIsPlayer`, texto de chat) pasa por la guarda central `AR.Api.IsSecret` antes de comparar/indexar. |
| RNF-40-06 | **Combate:** ninguna creación/re-anclado/cambio de atributos de botones seguros con `InCombatLockdown()`; cola diferida a `PLAYER_REGEN_ENABLED`. |
| RNF-40-07 | **Robustez de API:** todas las APIs no garantizadas en Forever se acceden vía sondas de capacidad (`AR.Api`), con degradación documentada. |
| RNF-40-08 | **Localización:** ninguna lógica depende de cadenas localizadas (títulos, texto de objetivos, mensajes de sistema); solo ids. |
| RNF-40-09 | **Licencias:** cada dataset incluye manifiesto de procedencia (fuente, licencia, fecha, transformación). Ningún dato de Zygor se copia. |
| RNF-40-10 | **Testabilidad:** servicios puros (cadenas, availability, nearest) testeables fuera del cliente con datos de fixture. |

## 6. Diseño

### 6.1 Componentes

| Componente | Responsabilidad | Equivalente Zygor |
|---|---|---|
| `AR.Quest.State` | Caché del log, diffs, eventos de dominio, historial de sesión, diarias. | `QuestTracking.lua` |
| `AR.Quest.DB` | Acceso a la Quest DB estática (lazy), nombres de quest, requisitos. | (no existe; parcial en `QuestDB.lua`) |
| `AR.Quest.GuideIndex` | Índice quest→(guía, paso), botón "Buscar en AR". | `QuestDB.lua:22-266` |
| `AR.Quest.Chains` | Grafo de cadenas, availability, recorrido de cadena hacia atrás/adelante. | `ChainsParser.lua`, `Code-Forever/QuestDB.lua:19-163` |
| `AR.Quest.CatchUp` | Punto de partida inteligente y modo solo-entregas. | `Code-Forever/QuestDB.lua:170-517` |
| `AR.Quest.Cleanup` | Detección de quests sin uso y abandono asistido. | `QuestTracking.lua:538-581` |
| `AR.Quest.Items` | Botones seguros de item, item a equipar, items protegidos. | `UiWidgets/ActionButton.lua`, `Item-Quest.lua` |
| `AR.Quest.Assist` | Asistencia en gossip/quest frames (resaltado, avisos, glow de recompensa). | `QuestAutoAccept.lua` (redefinido) |
| `AR.World.NPC` | NPC DB, finder, buzones, favoritos. | `NPCData.lua`, `WhoWhere.lua` |
| `AR.World.Models` | Resolución npc/objeto → modelo + ajustes de cámara. | `NPCModels*`, `ObjectModels*`, `DisplayModelsExtra` |
| `AR.UI.CreatureViewer` | Frame de visor 3D (pertenece a la UI shell, lógica de selección aquí). | `CreatureViewer.lua` |
| `AR.World.CreatureDetector` | Target → guía de montura/mascota. | `CreatureDetector.lua` |
| `AR.World.Reputation` | Caché y API de reputación. | `Faction.lua` |
| `AR.World.Dungeons` / `AR.World.Phases` | Catálogo y flags. | `Dungeons.lua`, `Phases.lua` |
| `AR.Social.Announce` | Anuncio de nivel opt-in. | `Announcements.lua` |
| `AR.Data.Harvester` | Recolector in-game. | (no existe) |

### 6.2 Eventos WoW usados

> Todos sujetos a verificación de disponibilidad en Forever 1.60.x (asunción: API Mainline 12.x).

| Evento | Uso |
|---|---|
| `QUEST_LOG_UPDATE`, `UNIT_QUEST_LOG_CHANGED("player")`, `QUEST_WATCH_UPDATE` | Disparan escaneo coalescido (RF-40-01/02). |
| `QUEST_ACCEPTED(questID)` | Aceptación inmediata (RF-40-04). |
| `QUEST_TURNED_IN(questID, xp, money)` | Fuente primaria de entrega (RF-40-03/04). |
| `QUEST_REMOVED(questID)` | Quest fuera del log (entregada o abandonada; se desambigua con `QUEST_TURNED_IN` en el mismo frame). |
| `QUEST_DATA_LOAD_RESULT(questID, success)` | Títulos asíncronos. |
| `QUEST_DETAIL`, `QUEST_PROGRESS`, `QUEST_COMPLETE`, `QUEST_GREETING`, `QUEST_FINISHED`, `GOSSIP_SHOW`, `GOSSIP_CLOSED` | Asistencia (RF-40-18..21). |
| `PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE` | Identificar NPC/buzón con el que se interactúa (RF-40-24). |
| `PLAYER_REGEN_DISABLED/ENABLED` | Cola de cambios a botones seguros (RF-40-14). |
| `BAG_UPDATE_DELAYED`, `ITEM_DATA_LOAD_RESULT` | Conteo de items de quest, carga de info de recompensas. |
| `UPDATE_FACTION` | Reputación (RF-40-27). |
| `PLAYER_TARGET_CHANGED` | Creature Detector (RF-40-26). |
| `PLAYER_LEVEL_UP` | Anuncio (RF-40-30) y re-evaluación de availability. |
| `CHAT_MSG_SYSTEM` | **Solo** fallback opcional de diagnóstico; guarda de secret value obligatoria. |

### 6.3 Flujo: actualización del quest log

1. Llega cualquier evento de §6.2 de log → `State` marca "sucio" y programa un único escaneo
   (coalescencia; en combate se mantiene el escaneo si es barato, ya que no es acción protegida).
2. El escaneo recorre las entradas del log, reutiliza registros por questID y obtiene objetivos estructurados.
3. Se calcula el **diff** contra el escaneo anterior: nuevas, desaparecidas, objetivos cambiados,
   pasa a `ready`, `failed`.
4. Las desaparecidas se reconcilian con un buffer corto (≈3 s, como `QuestTracking.lua:294-296`) contra
   `QUEST_TURNED_IN`/`QUEST_REMOVED`/hook de abandono para clasificar entregada vs abandonada vs perdida.
5. Se publican eventos de dominio; SPEC-20 re-evalúa el paso (una sola vez por lote).

### 6.4 Flujo: asistencia en ventana de quest

1. `GOSSIP_SHOW`/`QUEST_GREETING`: leer quests disponibles/activas (`C_GossipInfo.GetAvailableQuests/GetActiveQuests`
   y equivalentes de greeting).
2. Cruzar con goals del paso actual y stickies (como `getCurrentStepGoals`, `QuestAutoAccept.lua:59-71`).
3. Dibujar overlays propios (icono/borde) sobre las líneas correspondientes cuando se puedan anclar sin
   modificar el frame; si no, listar en la ventana de AR.
4. `QUEST_DETAIL`: si la quest es de la guía → aviso "Acepta"; si no → aviso "no requerida".
5. `QUEST_COMPLETE`: glow de recompensa sugerida (RF-40-20). El jugador decide y hace click.

### 6.5 Flujo: NPC Finder

1. Usuario elige categoría (menú) o un goal pide "ve al vendedor más cercano".
2. Se filtran candidatos por facción, condición y continente.
3. Modo directo: distancia de zona (vía `AR.Api` / HereBeDragons); modo ruta: se envía la lista a SPEC-30
   como destinos múltiples.
4. Se fija waypoint "manual" con título del NPC (nombre localizado vía DB o caché del cliente).
5. Al abrir interacción con ese npcID, se limpia el waypoint.

### 6.6 Interfaces públicas (pseudo-firmas)

| Servicio | Pseudo-firma | Devuelve |
|---|---|---|
| `AR.Quest.State` | `IsInLog(questID)` | booleano |
| | `IsCompleted(questID)` | booleano (flag servidor ∪ sesión) |
| | `IsReadyToTurnIn(questID)` | booleano |
| | `GetObjective(questID, index)` | registro objetivo (§7.6) o nada |
| | `GetLogEntries()` | lista de registros de log (solo lectura) |
| | `IsRepeatableDoneThisPeriod(questID)` | booleano |
| `AR.Quest.DB` | `Get(questID)` | registro Quest (§7.1) o nada |
| | `GetTitle(questID)` | texto o nada (dispara carga asíncrona) |
| | `GetStarters(questID)` / `GetFinishers(questID)` | listas de {tipo, id} |
| `AR.Quest.GuideIndex` | `GetGuidesForQuest(questID, action)` | lista {guía, paso} |
| `AR.Quest.Chains` | `GetAvailability(questID)` | `NOW`/`FUTURE`/`NEVER`/`UNKNOWN`, motivo |
| | `GetPrerequisites(questID, onlyIncomplete)` | conjunto de questIDs |
| | `GetFollowups(questID)` | conjunto de questIDs |
| `AR.Quest.CatchUp` | `Plan(guía?, paso?)` / `Cancel()` / `ShouldSkip(goal)` | plan / — / booleano, motivo |
| `AR.Quest.Items` | `RequestUseButton(slot, itemID)` | id de botón (aplicación diferida en combate) |
| | `IsProtectedQuestItem(itemID)` | booleano |
| `AR.World.NPC` | `FindNearest(role, opts)` | destino {npcID, mapID, x, y} (asíncrono vía callback/evento) |
| | `GetNPC(npcID)` | registro NPC (§7.3) |
| `AR.World.Models` | `ResolveForGoal(goal)` | lista de modelos (§7.8) |
| `AR.World.Reputation` | `Get(factionID | nombre)` | objeto Rep |
| | `rep.CalcTo(standing)` / `rep.EqualOrAbove(standing)` | número / booleano |
| `AR.World.Dungeons` | `Get(id | nombre)` | registro Dungeon (§7.9) |
| `AR.World.Phases` | `IsActive(phase)` | booleano |

Eventos internos publicados: `AR_QUEST_ACCEPTED`, `AR_QUEST_OBJECTIVE_CHANGED`, `AR_QUEST_READY`,
`AR_QUEST_TURNED_IN`, `AR_QUEST_ABANDONED`, `AR_QUEST_REMOVED`, `AR_QUEST_FAILED`, `AR_REP_CHANGED`,
`AR_NPC_INTERACT_START/END`, `AR_QUESTWINDOW_OPEN/CLOSE`.

## 7. Modelo de datos

> Esquemas lógicos. El formato físico (tablas Lua compactas, blobs de texto con índice por patrón,
> o arrays posicionales) lo fija `04-esquemas-datos.md`. Campos marcados *(opc.)* pueden faltar.

### 7.1 Quest (estático)

| Campo | Tipo | Descripción |
|---|---|---|
| `id` | entero | questID. |
| `name` | texto | Nombre enUS (otros locales en tabla aparte o desde cliente). |
| `level` / `minLevel` | entero | Nivel de quest / nivel requerido. |
| `side` | `A`/`H`/`B` | Facción. |
| `races` / `classes` | bitmask | Restricciones (0 = todas). |
| `zone` | entero | uiMapID o zoneOrSort (categoría). |
| `startedBy` | {npcs[], objects[], items[]} | Dadores. |
| `finishedBy` | {npcs[], objects[]} | Receptores. |
| `objectives` | lista de Objective (§7.2) | En orden del cliente. |
| `preSingle` *(opc.)* | lista ids | Basta una completada (OR). |
| `preGroup` *(opc.)* | lista ids | Todas completadas (AND). |
| `exclusiveTo` *(opc.)* | lista ids | Mutuamente excluyentes. |
| `breadcrumbFor` *(opc.)* | id | Quest a la que conduce. |
| `next` *(opc.)* | id | Siguiente en cadena. |
| `sourceItem` *(opc.)* | itemID | Item entregado al aceptar (útil para botón de uso). |
| `requiredSkill` *(opc.)* | {skillLineID, valor} | Profesión. |
| `requiredRep` *(opc.)* | {factionID, min, max} | Reputación. |
| `repeatable` | `none`/`daily`/`weekly`/`repeatable` | Frecuencia. |
| `flags` *(opc.)* | bitmask | Elite, grupo, mazmorra, raid, PvP. |
| `forever` | booleano | Contenido nuevo de Forever (id ≥ 90000 en evidencia actual). |
| `src` | código | Procedencia (manifiesto §7.10). |

### 7.2 Objective (estático)

| Campo | Tipo | Descripción |
|---|---|---|
| `index` | entero | Posición. |
| `type` | `monster`/`item`/`object`/`event`/`reputation`/`progressbar`/`log` | Tipo. |
| `targetId` | entero | creatureID / itemID / objectID / factionID. |
| `count` | entero | Requerido. |
| `sources` *(opc.)* | {npcs[], objects[]} | De dónde sale el item (drops/objetos). |
| `killCredit` *(opc.)* | lista creatureIDs | Criaturas que cuentan como el objetivo. |

### 7.3 NPC

| Campo | Tipo | Descripción |
|---|---|---|
| `id` | entero | creatureID. |
| `name` | texto | enUS; localización desde cliente/caché. |
| `side` | `A`/`H`/`B` | Reacción para el jugador. |
| `spawns` | lista {mapID, x, y, floor?} | Coordenadas 0–100 o 0–1 (fijar en 04). |
| `roles` | conjunto | `vendor`, `repair`, `food`, `reagent`, `ammo`, `poison`, `trainer:<skillLineID>`, `class:<CLASS>`, `petTrainer`, `flightmaster`, `innkeeper`, `banker`, `auctioneer`, `stablemaster`, `questgiver`. |
| `cond` *(opc.)* | expresión declarativa | Nivel máx/mín, raza, clase (sin código ejecutable). |
| `displayId` *(opc.)* | entero | Modelo (§7.8). |
| `level` *(opc.)* | rango | Nivel. |

Equivalencia Zygor: `NPCData.lua` usa claves de una letra `s`,`m`,`x`,`y`,`c`,`t`,`w`,`r`
(`WhoWhere.lua:356-372`); `c` es una condición del parser de guías (p. ej. nivel < 25).

### 7.4 Object (GameObject)

| Campo | Tipo | Descripción |
|---|---|---|
| `id` | entero | objectID. |
| `name` | texto | enUS. |
| `spawns` | lista {mapID, x, y} | Coordenadas. |
| `kind` *(opc.)* | `mailbox`/`chest`/`questobject`/`herb`/`vein`… | Uso. |
| `modelFileId` *(opc.)* | entero | FileDataID del modelo (ver riesgo R-06). |

### 7.5 QuestLogEntry (runtime)

| Campo | Tipo | Descripción |
|---|---|---|
| `id`, `title`, `level` | — | Del cliente. |
| `logIndex` | entero | Índice actual. |
| `frequency` | enum | Normal/diaria/semanal. |
| `isComplete`, `isFailed` | booleano | Del cliente. |
| `objectives` | lista Objective runtime (§7.6) | — |
| `inLog` | booleano | Presencia. |
| `firstSeen` | tiempo | Para diferenciar quest nueva vs recargada. |

### 7.6 Objective (runtime)

| Campo | Tipo |
|---|---|
| `index`, `text` (solo display), `type`, `finished`, `numFulfilled`, `numRequired`, `optional` | — |

### 7.7 ChainGraph (compilado)

| Estructura | Descripción |
|---|---|
| `pre[questID]` | `{mode = AND|OR, ids = [...]}` o id único. |
| `post[questID]` | Lista de sucesores (inverso de `pre`). |
| `breadcrumb[questID]` | Verdadero si es opcional/omitible. |
| `exclusive[questID]` | Grupo de exclusión (hermanos OR / `exclusiveTo`). |
| `needsInLog[questID]` | Prereq válido si está en el log. |

Formato fuente de correcciones: texto declarativo inspirado en el mini-DSL de `Chains.lua:4-24`
(redactado de nuevo, sin copiar datos), **sin** la forma `func` ejecutable.

### 7.8 Model

| Campo | Tipo | Descripción |
|---|---|---|
| `npcId → displayId` | mapa | Para `SetDisplayInfo`. |
| `objectId → modelFileId` | mapa | Para `SetModel` por FileDataID. |
| `crop[npcId | objectId | displayId]` | {scale, cx, cy, cz, facing, camScale, portrait} | Ajustes de cámara. |

### 7.9 Dungeon

| Campo | Tipo |
|---|---|
| `id`, `instanceId`, `name`, `kind` (dungeon/raid/world-boss), `minLevel`, `recLevelMin/Max`, `maxPlayers`, `innerMapIds[]`, `entrance {mapID,x,y}`, `phase` *(opc.)*, `side` *(opc.)*, `forever` |

### 7.10 Manifiesto de procedencia

| Campo | Descripción |
|---|---|
| `dataset` | quests / npcs / objects / chains / models / dungeons / factions. |
| `source` | Nombre y versión/commit de la fuente. |
| `license` | Licencia declarada por la fuente (verificada por persona responsable). |
| `generated` | Fecha y build de Forever objetivo. |
| `patches` | Lista de parches manuales aplicados (ids). |

### 7.11 SavedVariables (este subsistema)

| Ámbito | Clave | Contenido |
|---|---|---|
| Personaje | `quest.repeatables` | questID → marca temporal de última entrega. |
| Personaje | `quest.catchup` | Plan activo (guía destino, paso, conjunto de quests, guías implicadas). |
| Personaje | `world.favorites` | Lista de ubicaciones {mapID, x, y, nombre, fecha}. |
| Perfil | `quest.equipItems` | questID → itemID a equipar; item reemplazado. |
| Global | `quest.titleCache` | {locale, build, questID → título}. |
| Global | `harvest.*` | Observaciones del recolector (solo con modo datos activo). |

## 8. Restricciones Forever y riesgos

### 8.1 Comportamientos Zygor que **no** se pueden portar tal cual

| # | Comportamiento Zygor | Evidencia | Problema en Forever | Decisión AR |
|---|---|---|---|---|
| NP-01 | Auto aceptar/entregar quests y seleccionar recompensa (`SelectAvailableQuest`, `SelectActiveQuest`, `AcceptQuest`, `CompleteQuest`, `GetQuestReward`, click simulado en recompensa), activo por defecto, timer de reintento 2 s | `QuestAutoAccept.lua:19-31`, `73-150`, `198-235`, `271-290`; `Options.lua:697` | Automatizar diálogo/aceptar quests es acción prohibida (00 §3) | Reemplazado por RF-40-18..21 (resaltar e informar). Sin opción para reactivar. |
| NP-02 | Completado detectado parseando `CHAT_MSG_SYSTEM` | `QuestTracking.lua:419-440` | Texto de chat puede ser secret; dependiente de locale | `QUEST_TURNED_IN`/`QUEST_REMOVED` + diff; chat solo diagnóstico. |
| NP-03 | Objetivos por parseo de texto "n/m" con globales clásicos | `QuestTracking.lua:57-134` | Globales posiblemente ausentes/deprecados; locale | `C_QuestLog.GetQuestObjectives` (RF-40-02). |
| NP-04 | Click programático del botón de item | `Goal.lua:5137-5142` (ya comentado como "NOT allowed") | Acción protegida | Solo click del jugador. |
| NP-05 | Snippet secure `_onstate-combathide` en botones | `UiWidgets/ActionButton.lua:87` | Compilación de snippets falló en betas (00 §3) | Ocultar/mostrar solo fuera de combate o mantener visible; sin state drivers restringidos. |
| NP-06 | Abandono masivo `AbandonUselessQuests` | `QuestTracking.lua:549-557` | Posible acción protegida en bucle | Una quest por click explícito; fallback a abrir quest log. |
| NP-07 | Barrido de factionIDs 1..5000 en cada `UPDATE_FACTION`; `IsFactionParagon` sin sonda | `Faction.lua:8`, `640`, `662-682` | Coste; API retail no garantizada | Lista de facciones de Forever + sondas. |
| NP-08 | Tipos de reputación retail (renown, friendship, bodyguard, paragon, covenants) | `Faction.lua:38-420`, `1022` | No aplican al contenido vanilla/Forever | Solo `faction` estándar (8 standings); extensible por datos si Forever añade otros. |
| NP-09 | Datos de chains con `func` (código Lua en datos) | `ChainsParser.lua:36-39` | Riesgo de seguridad/mantenibilidad | Prohibido código en datos. |
| NP-10 | `ObjectModels` como rutas `.mdx` | `Data-Forever/ObjectModels.lua` (función `unpak`) | `SetModel` por ruta probablemente no soportado en cliente Mainline (asunción) | FileDataIDs (verificar en Forever). |
| NP-11 | Lectura de unidad en detector | `CreatureDetector.lua:24-38` | Secret values | Guardas centralizadas (RNF-40-05). |
| NP-12 | Anuncio a chat | `Announcements.lua:46-54` | Envío de chat puede estar en lockdown | Opt-in, guarda de lockdown, por defecto apagado. |
| NP-13 | Mazmorras vía `GetLFGDungeonInfo` | `Dungeons.lua:37-41` | LFG posiblemente ausente en Forever | Catálogo estático propio. |
| NP-14 | World quests / tasks | `QuestTracking.lua:236-260` | No existen en Forever | Excluido. |
| NP-15 | Índice guía→quest mantenido a mano (`QuestDBData.lua`) | `QuestDBData.lua:1-2706` | Duplica la información de guías; propenso a desincronizarse | Generado desde las guías parseadas (RF-40-08). |

### 8.2 Riesgos

| ID | Riesgo | Impacto | Prob. | Mitigación |
|---|---|---|---|---|
| R-01 | Contenido nuevo de Forever (≥ 412 quests nuevas, zonas como Zephras Isle `m2521`, mazmorras nuevas) ausente de cualquier DB comunitaria clásica | Alto | Alta | Recolector in-game (RF-40-32) + parches manuales + fase de datos en roadmap. |
| R-02 | Licencias de DBs comunitarias (p. ej. Questie, pfQuest, emuladores MaNGOS) incompatibles con la distribución deseada | Alto | Media | Revisión legal antes de importar; manifiesto; preferir fuentes propias/derivadas de datos del cliente. |
| R-03 | `QUEST_TURNED_IN` o `C_QuestLog.GetQuestObjectives` ausentes o distintos en Forever | Alto | Baja-Media | Sondas + fallback (diff del log + `IsQuestFlaggedCompleted`). |
| R-04 | `C_QuestLog.AbandonQuest` o `EquipItemByName` protegidas | Medio | Media | Degradar a acciones guiadas. |
| R-05 | GUIDs de NPC como secret values impiden identificar el NPC en ventanas de quest | Medio | Media | Guardas; alternativa por título de quest ofertada (questID desde `C_GossipInfo`). |
| R-06 | Visor 3D: modelos por ruta no cargan; `SetCreature` sin caché | Bajo | Media | displayID preferente; FileDataID; "sin modelo". |
| R-07 | Coordenadas: mapIDs de Forever difieren de Classic Era | Alto | Media | Normalizar en pipeline contra `C_Map` del cliente Forever (SPEC-30). |
| R-08 | Interpretar "entregada" vs "abandonada" cuando llegan eventos desordenados | Medio | Media | Buffer de reconciliación de 3 s + hook de abandono (`hooksecurefunc` es seguro). |
| R-09 | Volumen de datos y tiempo de carga | Medio | Media | LoadOnDemand + blobs con índice perezoso (patrón probado en `NPCModels_parse.lua`). |

## 9. Criterios de aceptación

| ID | Criterio |
|---|---|
| CA-40-01 | Aceptar una quest emite `AR_QUEST_ACCEPTED` una sola vez y el goal `accept` correspondiente pasa a completo en < 0,5 s. |
| CA-40-02 | Matar/recolectar un objetivo actualiza `numFulfilled` y emite `AR_QUEST_OBJECTIVE_CHANGED` sin usar combat log ni texto localizado (verificado en cliente con locale distinto de enUS). |
| CA-40-03 | Entregar una quest emite `AR_QUEST_TURNED_IN` y `IsCompleted` devuelve verdadero inmediatamente y tras `/reload`. |
| CA-40-04 | Abandonar una quest emite `AR_QUEST_ABANDONED` y **no** la marca completada. |
| CA-40-05 | Abrir un NPC con quests de la guía muestra resaltado/aviso y **ninguna** quest se acepta, entrega ni se elige recompensa sin click del jugador; sesión completa sin "Interface action failed". |
| CA-40-06 | En `QUEST_COMPLETE` con varias recompensas se resalta la sugerida por SPEC-60 en < 1 s tras cargar items. |
| CA-40-07 | El botón de item no cambia en combate; un cambio solicitado en combate se aplica al salir. |
| CA-40-08 | `GetAvailability` reproduce los casos: sin prereqs → NOW; prereq AND incompleta → FUTURE; hermano exclusivo completado → NEVER; breadcrumb único → NOW (fixtures). |
| CA-40-09 | `FindNearest("repair")` en Elwynn devuelve un NPC de la propia facción y fija waypoint; no aparecen NPCs de facción contraria. |
| CA-40-10 | Al interactuar con el NPC destino del finder, el waypoint manual se limpia. |
| CA-40-11 | El visor muestra el modelo del NPC del paso o el estado "sin modelo" sin errores Lua. |
| CA-40-12 | `GetReputation("Stormwind")` (o id) devuelve standing y `CalcTo("Honored")` correcto; actualización tras ganar reputación. |
| CA-40-13 | Cada dataset publicado incluye manifiesto con licencia verificada. |
| CA-40-14 | Escaneo del log con 20 quests < 1 ms promedio medido con perfilador. |

## 10. Dependencias

| Spec | Relación |
|---|---|
| 10-core | Bus de eventos, frame único de eventos, scheduler/corrutinas, `AR.Api` (sondas y `IsSecret`), SavedVariables y migraciones. |
| 20-guide-engine | Consumidor principal (goals `accept`/`turnin`/`q`/`kill`/`use`/`rep`/`phase`); proveedor de guías para el índice quest→guía y del paso actual para asistencia. |
| 21-parser | Expresiones de condición declarativas (reutilizadas para `cond` de NPC/quest packs). |
| 30-navigation | Waypoints, rutas con destinos múltiples, distancia de zona, normalización de mapIDs. |
| 50-talent-advisor | Ninguna directa. |
| 51-professions-skills | Roles `trainer:<skill>` del NPC Finder; requisitos de skill en quests. |
| 60-items-gear | Puntuación de recompensas (RF-40-20), datos de item para botones. |
| 70-ui-shell | Frame del visor 3D, menú de categorías WhoWhere, popups, botón "Buscar en AR", widget de favoritos. |
| 80-inventory-gold-actionbar | Consume `IsProtectedQuestItem`; posible integración de botones de item en la action bar propia. |

## 11. Estimación por RF

Escala: S ≤ 2 días · M 2–4 días · L > 4 días (días-persona, incluye pruebas).

| RF | Título | Talla | Días |
|---|---|---|---|
| RF-40-01 | Escaneo del quest log | M | 3 |
| RF-40-02 | Objetivos estructurados | S | 2 |
| RF-40-03 | Historial completado | S | 1,5 |
| RF-40-04 | Eventos de dominio | M | 3 |
| RF-40-05 | Diarias/semanales | S | 1,5 |
| RF-40-06 | API de consulta para goals | S | 1,5 |
| RF-40-07 | Quest DB estática (runtime) | L | 5 |
| RF-40-08 | Índice quest→guías | S | 2 |
| RF-40-09 | Botón "Buscar en AR" | S | 1,5 |
| RF-40-10 | Grafo de cadenas | M | 3 |
| RF-40-11 | Validez de quest | M | 2,5 |
| RF-40-12 | Catch-up | L | 5 |
| RF-40-13 | Limpieza de quests | S | 1,5 |
| RF-40-14 | Botón seguro de item | M | 3 |
| RF-40-15 | Detección del item de quest | S | 1 |
| RF-40-16 | Equipar item de quest | S | 2 |
| RF-40-17 | Items protegidos | S | 1 |
| RF-40-18 | Detección de interacción | S | 1,5 |
| RF-40-19 | Resaltado e información | M | 3 |
| RF-40-20 | Sugerencia de recompensa | S | 1,5 |
| RF-40-21 | Registro del último dador | S | 0,5 |
| RF-40-22 | NPC DB (runtime) | M | 2,5 |
| RF-40-23 | NPC Finder | M | 3,5 |
| RF-40-24 | Buzones y favoritos | S | 2 |
| RF-40-25 | Creature Viewer | M | 4 |
| RF-40-26 | Creature Detector | S | 1,5 |
| RF-40-27 | Servicio de reputación | M | 3 |
| RF-40-28 | Catálogo de mazmorras | S | 1,5 |
| RF-40-29 | Fases de contenido | S | 1 |
| RF-40-30 | Anuncio de nivel | S | 0,5 |
| RF-40-31 | Pipeline de datasets (offline) | L | 8 |
| RF-40-32 | Recolector in-game | L | 5 |
| **Total** | | | **≈ 83,5** |

## 12. Datasets: construcción para Forever

### 12.1 Inventario de datasets

| Dataset | Esquema | Fuente candidata | Observaciones |
|---|---|---|---|
| Quests | §7.1–7.2 | DB comunitaria clásica (estilo Questie/pfQuest o emuladores tipo vMaNGOS/cMaNGOS) + recolector + parches | Cubre ~vanilla; contenido Forever (ids ≥ 90000) solo por recolector/manual. |
| NPCs | §7.3 | Igual que quests; roles de servicio desde flags de NPC de la fuente | Validar posiciones en Forever (zonas rediseñadas). |
| Objetos | §7.4 | Igual; buzones desde la fuente | — |
| Cadenas | §7.7 | Compilado desde campos `pre*`/`exclusiveTo`/`breadcrumb` + correcciones manuales | No usar `Chains.lua` de Zygor (aviso explícito del autor en `Chains.lua:27-31`). |
| Modelos | §7.8 | Tablas del cliente (Creature→DisplayInfo, GameObjectDisplayInfo→FileDataID) exportadas con herramientas de DB2 | Verificar términos de uso de datos de cliente; ajustes de cámara autorados por AR. |
| Mazmorras | §7.9 | Tablas del cliente (Map, LFGDungeons si existe) + autoría manual | Pocas filas; mantener a mano. |
| Facciones | lista factionID + nombre + lado | API en runtime + lista estática | Sin barrido. |
| Títulos localizados | id → título | Cliente en runtime (`C_QuestLog.GetTitleForQuestID`) | No empaquetar locales salvo necesidad. |

### 12.2 Pipeline (planificación; implementación fuera de esta fase)

1. **Ingesta** de fuentes con versión fijada (commit/fecha) y licencia registrada.
2. **Normalización**: ids enteros, coordenadas a una sola convención, mapIDs convertidos a uiMapID de
   Forever con una tabla de equivalencias validada en cliente (SPEC-30).
3. **Fusión** con observaciones del recolector (prioridad: recolector Forever > parche manual > fuente).
4. **Validación**: referencias colgantes (NPC inexistente), quests sin dador, ciclos en cadenas,
   coordenadas fuera de rango, ids duplicados.
5. **Compilación** a archivos de datos del addon de datos (LoadOnDemand), con formato compacto e
   índices perezosos; generación del manifiesto (§7.10).
6. **Informe de cobertura**: % de quests de las guías con dador/receptor/objetivos conocidos.

### 12.3 Recolector in-game

| Observación | Disparador | Datos |
|---|---|---|
| Quest aceptada | `QUEST_ACCEPTED` + NPC de la interacción | questID, npcID/objeto, mapa/coords del jugador, nivel, facción. |
| Quest entregada | `QUEST_TURNED_IN` | questID, npcID, coords. |
| Objetivos | Primer escaneo tras aceptar | tipo, count, texto (solo referencia). |
| NPC de servicio | `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` (tipo de interacción) | npcID, tipo (vendor, trainer, taxi…), coords. |
| Sonda de API | Arranque | Funciones/eventos disponibles en la build (alimenta `AR.Api`). |

Restricciones: solo con opción activa; sin enviar nada por red ni chat; tolerante a secret values
(descarta la observación si el GUID es secreto); coordenadas pueden no estar disponibles en
instancias.

### 12.4 Licencias

- Antes de importar cualquier DB comunitaria, **verificar la licencia vigente** en su repositorio
  (asunción no verificada: varias son GPL; incorporar datos GPL podría obligar a distribuir AR bajo
  licencia compatible). Decisión pendiente (P-02).
- Datos y código de Zygor son propietarios: solo se usan como referencia de comportamiento; ningún
  archivo ni tabla se copia.
- Datos extraídos del cliente: revisar términos de Blizzard sobre redistribución en addons
  (práctica habitual en la comunidad, pero confirmar).

## 13. Preguntas abiertas

| ID | Pregunta |
|---|---|
| P-01 | ¿Existen en Forever `QUEST_TURNED_IN`, `QUEST_REMOVED`, `C_QuestLog.GetQuestObjectives` y `GetQuestLogSpecialItemInfo` con firma Mainline? (sonda en cliente). |
| P-02 | ¿Qué licencia se elige para AzerothRoute y es compatible con la DB comunitaria a importar? |
| P-03 | ¿`C_QuestLog.AbandonQuest` y equipar items desde click de popup propio generan "Interface action failed" en Forever? |
| P-04 | ¿Es aceptable anclar overlays propios sobre botones del `GossipFrame`/`QuestFrame` sin considerarse modificación de frames Blizzard, o solo informar en la ventana de AR? |
| P-05 | ¿Forever tiene reputaciones especiales (friendship/renown) que justifiquen más tipos de standing? |
| P-06 | ¿`Model:SetModel` acepta rutas o solo FileDataIDs en Forever? |
| P-07 | ¿El catch-up (SIS) entra en v1 o se difiere, dado su coste (5 días) y dependencia fuerte de SPEC-20? |
| P-08 | ¿Se habilita el Creature Detector (monturas/mascotas) en un juego de contenido vanilla, o se descarta? |
