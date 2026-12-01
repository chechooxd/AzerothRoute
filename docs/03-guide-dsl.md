# DOC-03 · DSL de guías: gramática Zygor (ingeniería inversa) y DSL propuesto de AzerothRoute

> Proyecto **AzerothRoute** (`AR`). Documento de referencia del lenguaje de guías.
> Parte I describe el DSL de Zygor tal como lo interpreta `Parser.lua` del addon de referencia
> (`F:\addons\ZygorGuidesViewerForever`). Parte II define el DSL propio de AzerothRoute (EBNF),
> qué se conserva, qué se renombra y qué se elimina por las restricciones de Forever
> (ver [00-plataforma-forever.md](00-plataforma-forever.md)).
>
> Specs relacionadas: [specs/20-guide-engine.md](specs/20-guide-engine.md) (semántica en tiempo de
> ejecución) y [specs/21-parser.md](specs/21-parser.md) (implementación del parser y linter).

**Convenciones de evidencia.** Las rutas `archivo:línea` son relativas a la raíz del addon de
referencia. Los ejemplos de sintaxis son ilustraciones inventadas (nombres de quest/NPC ficticios);
no se reproduce texto de guías de Zygor, que es propietario.

---

## Parte I — DSL de Zygor (estado actual)

### 1. Arquitectura de carga del contenido

| Aspecto | Comportamiento observado | Evidencia |
|---|---|---|
| Contenedor | Cada guía es una llamada Lua `ZygorGuidesViewer:RegisterGuide(titulo, cabecera, cuerpo)`; la cabecera es una tabla Lua (puede contener funciones) y el cuerpo un *long string* `[[ ... ]]` con el DSL. | `Guides-Forever/Leveling/ZygorLevelingAllianceCLASSIC.lua:6`, `ZygorGuidesViewer.lua:4481` |
| Orden de carga | `files-Forever.xml` → `Guides-Forever/Autoload.xml`, que carga includes, luego guías por categoría (Leveling, Dailies, Dungeons, Gear, Professions, PetsMounts, Titles, Reputations, Events, Gold, Poi) y por último `TalentAdvisor-Builds.lua`. | `Guides-Forever/Autoload.xml` |
| Filtro de facción | Cada archivo aborta al inicio si la facción del jugador no coincide (`UnitFactionGroup`). Es un filtro **a nivel de archivo**, no de guía. | `Guides-Forever/Leveling/ZygorLevelingAllianceCLASSIC.lua:3` |
| Mutex Trial/Full | Cada archivo llama `ZGV:DoMutex("<set>")`; si el set ya fue registrado devuelve `true` y el archivo aborta. Autoload carga primero el archivo completo y luego el `...Trial.lua`; así la versión Trial solo se registra si falta la completa. | `ZygorGuidesViewer.lua:5202-5205`, `Guides-Forever/Autoload.xml` |
| Placeholders | Los archivos Trial registran `RegisterGuidePlaceholder(titulo)` para guías que solo existen en la versión completa (estado `MISSING`, para *upsell*). | `ZygorGuidesViewer.lua:4512-4535`, `Guides-Forever/Leveling/ZygorLevelingAllianceCLASSICTrial.lua:6` |
| Nivel de menú | `ZygorGuidesViewer.GuideMenuTier = "CLA"|"TRI"` antes de registrar; se copia al campo `subtype` de la guía. | `Guide.lua:96`, `Guide.lua:135-147` |
| Includes | Mecanismo `ZGV:RegisterInclude(titulo, texto)` con parámetros `%param%`; en Forever **todos los archivos `Includes/*` están vacíos** (solo guardas de facción) y **ningún cuerpo usa `#include`**. | `ZygorGuidesViewer.lua:4569-4579`, `Guides-Forever/Includes/General/*.lua` |
| Título | Ruta tipo carpeta con `\\` (`"Leveling Guides\\Human Starter (1-13)"`); se normaliza con `SanitizeGuideTitle` (prefijos antiguos → `LEVELING\`, `DUNGEONS\`, etc.). El primer segmento define el **tipo** de guía. | `ZygorGuidesViewer.lua:4449-4474`, `Guide.lua:22-25` |
| Nivel desde título | En sabores Classic, si la ruta contiene `LEVEL`, `startlevel`/`endlevel` se extraen del sufijo `(a-b)` del título. | `Guide.lua:99-104` |

Volumen medido (análisis automatizado de `Guides-Forever`, excluyendo `Includes`, `Images`, `Poi`,
`TalentAdvisor-Builds.lua`):

| Métrica | Valor |
|---|---|
| Archivos de guía | 72 |
| Tamaño total | ≈ 5,0 MB de texto |
| `RegisterGuide` | 874 (764 completas + 110 Trial duplicadas) |
| `RegisterGuidePlaceholder` | 654 |
| Pasos (`step`) | 17 919 |
| Líneas no vacías de DSL | ≈ 110 000 |
| Archivo mayor | `Leveling/ZygorLevelingHordeCLASSIC.lua` ≈ 973 KB |

### 2. Cabecera de guía (opciones de `RegisterGuide`)

La cabecera es una tabla Lua. `Guide:New` procesa algunas claves en el registro y
`Parser:ParseHeader` el resto; cualquier clave desconocida se copia tal cual a la guía
(`Parser.lua:3033`).

| Clave | Tipo | Semántica | Frecuencia en Forever | Evidencia |
|---|---|---|---|---|
| `condition_suggested` | función | Guía sugerida para el personaje (estado `SUGGESTED`). | 101 | `Parser.lua:2882-2897`, `Guide.lua:254-262` |
| `condition_suggested_exclusive` | bool/número | Prioridad al elegir guía inicial; además suprime la sugerencia de "siguiente guía". | 14 | `ZygorGuidesViewer.lua:1350-1361`, `ZygorGuidesViewer.lua:2492` |
| `condition_visible` | función | Visibilidad en menú. | 16 | `Parser.lua:2882` |
| `condition_valid` / `condition_invalid` (+ `_msg`) | función / texto | Validez para el personaje; con mensaje explicativo. | 0 | `Parser.lua:2882-2902`, `Guide.lua:177-196` |
| `condition_end` | función | La guía se considera completa. | 62 | `Guide.lua:233-243` |
| `condition_suggested_race` | función | Variante racial de sugerencia. | 0 | `Parser.lua:2889` |
| `hideif` | bool/función | Si es verdadero la guía **no se registra**. | 35 | `Guide.lua:28-37` |
| `next` | texto/función | Guía siguiente (título o `id:`); si es función se evalúa al registrar. | 87 | `Guide.lua:39-43`, `Parser.lua:3021` |
| `startlevel` / `endlevel` | número | Rango de nivel; se usan en `valid`, `suggested`, `outleveled`, `end`, y completitud `level`. Si falta `endlevel` se infiere del `startlevel` de `next`. | implícito por título | `Guide.lua:197-232`, `ZygorGuidesViewer.lua:689-697` |
| `id` | texto | Identificador estable alternativo al título (`id:xxx` en saltos). | 0 | `Guide.lua:45-50` |
| `description` | texto | Descripción con colores. | 360 | `Parser.lua:2904` |
| `image`, `icon`, `model` | texto/num | Arte para menú/visor. | 235 / 0 / 48 | `Parser.lua:2963-2999` |
| `author`, `keywords` | texto | Metadatos y búsqueda. | 82 / 0 | `Parser.lua:3002-3012` |
| `hardcore`, `only_hardcore` | bool | Guía apta para Hardcore; si no lo es en servidor HC se antepone un paso de advertencia. | 630 | `Guide.lua:55-66` |
| `linked`, `linkedhidden` | lista/bool | La guía aparece en varias carpetas del menú. | 14 / 14 | `ZygorGuidesViewer.lua:4484-4491`, `ZygorGuidesViewer.lua:652-664` |
| `noscoring`, `orientation`, `noendstep`, `poiloader` | bool | Suprimen el paso final de puntuación. | 2 / 2 | `Parser.lua:2804` |
| `singlestep` | número | Guía de un solo paso fijo. | 0 | `ZygorGuidesViewer.lua:1577`, `Guide.lua:490` |
| `completion` | lista | Modo de completitud explícito (`skill`, `script`, …). | 0 | `Parser.lua:2877-2880`, `Guide.lua:270-397` |
| `meta` | tabla | Metadatos libres (en profesiones: `goldtype`, `levelreq`). | 393 | `Guides-Forever/Professions/ZygorProfessionsAllianceCLASSIC.lua:3207` |
| `items`, `maps` | listas | Ítems y mapas de una ruta de farmeo (consumidos por el módulo Gold). | 393 / 349 | ídem `:3208-3209` |
| `lfgid` | número | Id LFG de la mazmorra. | 75 | `Guides-Forever/Dungeons/ZygorDungeonAllianceCLASSIC.lua:9` |
| `class`, `spec` | texto | Restricción de clase/especialización. | 0 | `Parser.lua:2924-2958` |
| `sugGroup`, `achieveid`, `mounts`, `pet(s)`, `playertitle`, `getquestonmap` | varios | Retail/colecciones. | 0 | `Parser.lua:2840-2875`, `Parser.lua:3024-3029` |

Modos de completitud por defecto según tipo (`Guide.lua:270-284`): `quests` para LEVELING,
LOREMASTER y DAILIES; `none` para DUNGEONS; `achievement`, `mounts`, `battlepet`, `playertitle`
según cabecera; `function_end` si hay `condition_end`; en otro caso `steps`.

### 3. Estructura léxica del cuerpo

Procesamiento por línea (`Parser.lua:1820-1920`):

1. Recorte de espacios. Las secciones entre `--@@BETASTART` y `--@@BETAEND` marcan pasos *beta*
   (`Parser.lua:1846-1847`).
2. **Comentarios**: se elimina todo desde `--` o `//` hasta fin de línea (`Parser.lua:1849`).
   Consecuencia: el texto de una guía **no puede contener `--` ni `//` literales** (URLs incluidas).
3. **Indentación**: puntos iniciales (`..texto`) → `goal.indent` = número de puntos
   (`Parser.lua:1877-1878`, `Parser.lua:2711`).
4. **Asterisco** inicial `*` → la línea se muestra en el modo "breve" (`showinbrief`)
   (`Parser.lua:1887-1888`, `Parser.lua:2690`); equivalente a `|important`.
5. Se elimina un `|` inicial (`Parser.lua:1891`). Por eso `|tip …` en línea propia es válido.
6. **Escapes**: `\|` → pipe literal, `\_` → guion bajo literal (`Parser.lua:1905-1915`).
7. La línea se divide en **chunks** por `|` (uno o más consecutivos). Cada chunk se divide en
   `cmd` (primera palabra) y `params` (resto). Máximo 20 chunks por línea (`Parser.lua:2659-2662`).
8. El **primer chunk** de una línea decide si los modificadores aplican al **paso** o al
   **objetivo** (`chunkcount==1` → paso, ver `|only if` en `Parser.lua:2357`).
9. Si `cmd` no es palabra clave conocida, el chunk completo es **texto** del objetivo
   (`Parser.lua:2588-2655`). Un apóstrofo inicial `'` fuerza texto literal (`Parser.lua:2589`).
10. Las líneas anteriores al primer `step` se ignoran salvo `meta`, `stickystart`, `leechsteps`
    (p. ej. `defaultfor Human` en guías de leveo no tiene efecto: no existe en el motor;
    `Guides-Forever/Leveling/ZygorLevelingAllianceCLASSIC.lua:82`).
11. `||` en el texto crudo es un salto de línea "falso" que se expande tras los includes
    (`Parser.lua:1747-1748`).

Formato del texto visible (`Parser.lua:1600-1640`, `Parser.lua:2588-2655`):

| Marca | Efecto |
|---|---|
| `_texto_` | Resaltado amarillo. |
| `{o}texto{}` | Color por código: `o/orange`, `g/green`, `r/red`, `b/blue`, `y/yellow`, `p/purple`, `w/white`, `q0..q8`/calidades de ítem; `{#rrggbb}` color libre; `{}` cierra. |
| `[mapa x,y]` / `[x,y]` | Coordenada inline: crea waypoint adicional (`goal.ways`) y fuerza `|n`; con `-` inicial se oculta del texto. |
| `$NAME` | Nombre del personaje. |
| `{=expr??magic=}` | Bloques protegidos (uso interno). |

### 4. Identificadores y argumentos

| Forma | Significado | Evidencia |
|---|---|---|
| `Nombre##123` | Nombre visible + id numérico (NPC, ítem, quest, spell). | `Parser.lua:278-292` |
| `Nombre##123/2` | Id + índice de objetivo de quest (`objnum`). | `Parser.lua:281-286` |
| `5 Nombre##123` | Cantidad requerida. | `Goal.lua:449-460` |
| `Nombre##123+` | Plural (texto en plural). | `Goal.lua:462-470` |
| `A##1,B##2` | Varios objetivos alternativos en un mismo goal (`targets`), con detección de nombre común. | `Goal.lua:476-532` |
| `1-5,8` | Rangos (`ParseRanges`) en `abandon`, `gossip`, `autoacceptany`. | `Parser.lua:295-321` |
| Coordenadas | `Mapa/piso x,y`, `Mapa x,y < dist`, `Mapa x,y > dist` (salir del área), `x,y` (usa mapa previo), `##mapid`; obsoleta `x,y,dist`. Coordenadas en porcentaje (0-100). | `Parser.lua:162-230` |
| Mapa heredado | Cada paso hereda `map/floor` del anterior (`prevmap`). | `Parser.lua:2079`, `Parser.lua:2241-2243` |

### 5. Palabras clave de estructura (nivel de paso)

| Palabra | Parámetros | Semántica | Evidencia |
|---|---|---|---|
| `step` | `[label]` | Abre un paso. Solo crea paso nuevo si el anterior tiene objetivos (tolera `step step`). Hereda mapa, piso y título fijo. | `Parser.lua:2067-2108` |
| `label` | `"nombre"` | Etiqueta del paso; varias etiquetas se acumulan en `extralabels`. Cierra un sticky abierto con ese nombre. | `Parser.lua:1779-1802`, `Parser.lua:2113-2114` |
| `title` | `texto` / `+texto` | Título del paso; con `+` persiste en pasos siguientes. | `Parser.lua:2117-2127` |
| `map` | `Mapa[/piso]` | Mapa por defecto para coordenadas posteriores. | `Parser.lua:2129-2133` |
| `stickystart` | `"label"` | Abre un *sticky*: el paso con esa etiqueta se mostrará "pegado" en los pasos siguientes hasta cerrarse. | `Parser.lua:2044-2055`, `Parser.lua:1806-1827` |
| `stickystop` | `"label"` | Cierra el sticky. | `Parser.lua:2056-2064` |
| `sticky` | `[only]` | Marca el paso actual como sticky (modo heredado, desaconsejado en el propio código). `only` = solo visible como sticky. | `Parser.lua:2137-2167` |
| `stickyif` | `expr` | Condición para mostrarse como sticky. | `Parser.lua:2377-2384`, `Step.lua:723-748` |
| `travelfor` | `n` | Paso de viaje que puede saltarse si los `n` siguientes ya están hechos. | `Parser.lua:2135`, `Step.lua:362-415` |
| `delay` | `segundos` | El paso permanece visible tras completarse o volverse imposible. | `Parser.lua:2177-2179`, `Step.lua:203-215` |
| `orlogic` | expresión Lua | Combina grupos `|or` (`grupoA and grupoB`). | `Parser.lua:2181-2185`, `Step.lua:98-111` |
| `blockstart` / `blockend` | `nombre` | Delimita bloques nombrados reutilizables por `leechsteps`. | `Parser.lua:2172-2175`, `Guide.lua:520-529` |
| `leechsteps` | `"guía" [a-b]` o `"guía" "bloque"` | Clona pasos de otra guía (fuerza su parseo completo). | `Parser.lua:1940-2022` |
| `template`, `shared_origin`, `nomovieskip`, `travelcfg`, `nohearth` | varios | Configuración interna del paso/viaje. | `Parser.lua:2169-2171`, `Parser.lua:2525-2536` |
| `meta` | `k=v,…` (Lua) | Metadatos ejecutados con `loadstring`; a nivel guía, paso u objetivo. | `Parser.lua:2029-2042` |
| `#include` | `"nombre", p="v"` | Sustitución textual recursiva (≤ 20 niveles) con parámetros `%p%`. | `Parser.lua:1704-1745` |

### 6. Acciones de objetivo (goal types)

Un objetivo es una línea dentro de un paso. Su **acción** es el primer `cmd` reconocido en
`GOALTYPES` (`Goal.lua:65`); cada tipo implementa `parse`, `iscomplete` (devuelve
*completo, posible, hechos, necesarios, comentario, malo*), `gettext`, y opcionalmente `events`,
`onevent`, `onenter`, `onclick`, `iscompletable`, `skippable` (contrato en `Goal.lua:305-318`).
Sin acción explícita: con coordenadas → `goto`; con texto → `text` (`Parser.lua:2679-2685`).

Se definen 126 claves en `GOALTYPES`. Tabla de las relevantes para Forever (frecuencia =
apariciones como acción de línea + como modificador):

| Acción | Parámetros | Completa cuando | Frec. | Evidencia | Portabilidad Forever |
|---|---|---|---|---|---|
| `goto` / `at` | coordenadas, `"título"`, `@punto`, `zone X`/`notzone X` | Jugador dentro del radio (por defecto) o fuera si `>`; subzona entrada/salida; no completa en taxi salvo `|gotoontaxi`. Solo es completable si es el último goto de un paso solo-gotos o lleva `|c`. | 106 + 20 846 | `Goal.lua:2633-2726`, `Goal.lua:3618-3632` | Sí (depende de posición del jugador, ver 30-navigation) |
| `talk` | `NPC##id` | No completable por sí mismo (informativo, waypoint al NPC). | 9 504 + 1 | `Goal.lua:1582` | Sí |
| `accept` | `Quest##id` | Quest en el log o ya completada. | 5 433 + 4 | `Goal.lua:1011-1049` | Sí (detección); **sin auto-aceptar** |
| `turnin` | `Quest##id` | Quest completada y fuera del log; espera recompensa si se observó `QUEST_COMPLETE`. | 4 860 | `Goal.lua:1074-1129` | Sí; **sin auto-entregar** |
| `turninany` | lista de quests | Todas las relevantes entregadas. | 2 | `Goal.lua:1131-1189` | Sí |
| `collect` / `get` | `[n] Ítem##id[+]` | `C_Item.GetItemCount ≥ n` (con `|usebank` cuenta banco). | 5 249 | `Goal.lua:556-614`, `Goal.lua:819-832` | Sí (detección); auto-mover desde banco **no** |
| `kill` | `[n] Mob##id[+]` | Solo vía `|q` (objetivo de quest); sin quest se fuerza no completable. `|killcount` depende de contador de bajas. | 2 967 | `Goal.lua:793-812`, `Parser.lua:2693-2705` | Parcial: `|killcount` **no portable** (sin combat log) |
| `click` / `clicknpc` | objeto/NPC | Informativo (completa por `|q`). | 1 283 / 41 | `Goal.lua:2229-2270` | Sí |
| `use` / `useany` | `Ítem##id` | Informativo; crea botón de uso. | 1 158 | `Goal.lua:1539-1580` | Sí, con botón seguro propio fuera de combate |
| `cast` | `Spell##id` | Informativo; botón de lanzar. | 82 | `Goal.lua:2296` | Sí (botón seguro) |
| `buy` | `[n] Ítem##id [maxprice x]` | Igual que `get`; además **auto-selecciona gossip de vendedor**. | 503 | `Goal.lua:751-791` | Detección sí; auto-gossip **no** |
| `bank` / `trash` | `Ítem##id` | Ítem ya no está en bolsas; `bank` **mueve ítems automáticamente** al abrir el banco. | 152 / 141 | `Goal.lua:616-648` | Detección sí; mover ítems **no** en v1 |
| `learn` / `learnspell` / `learnpetspell` / `learnmount` / `learnpet` | `Spell##id` | Spell conocido. | 146+341 / 8+105 / 12 | `Goal.lua:917-998` | Sí (`C_Spell`/`IsSpellKnown`) |
| `trainer` / `vendor` / `stablemaster` | `NPC##id` | Se abrió y cerró la ventana del NPC correcto. Ocultable por opciones. | 942 / 127 / 24 | `Goal.lua:1629-1737` | Sí |
| `gossip` | ids | **Selecciona opciones de diálogo automáticamente**. | 251 | `Goal.lua:1604-1627` | **No portable** (automatización de diálogo) |
| `home` | `Lugar` | `GetBindLocation` coincide; además auto-gossip de posadero. | 80 | `Goal.lua:2327-2364` | Detección sí; auto-gossip **no** |
| `hearth` | `Lugar` | Informativo (botón de piedra). | — | `Goal.lua:2366` | Sí |
| `fpath` | `Ruta` | Ruta de vuelo conocida (LibTaxi). | 128 | `Goal.lua:2796-2829` | Sí (datos de taxis, ver 30-navigation) |
| `ding` / `level` | `nivel[,xp]` | Nivel preciso ≥ objetivo. | 188 + 393 | `Goal.lua:2491-2547` | Sí (`UnitLevel`/`UnitXP`; vigilar secret values) |
| `skill` / `reachskill` / `skillmax` | `Prof,valor` | Nivel/máximo de profesión. | 6 + 543 / 248 | `Goal.lua:1739-1785` | Sí (ver 51-professions-skills) |
| `create` / `craft` / `firstcraft` | receta | Conteo de crafteos. | 0 | `Goal.lua:1787-1911` | Revisar con `C_TradeSkillUI` |
| `confirm` | `[always|begin|skip|flag]` | Clic del usuario; con nombre de flag alterna `guideflags`. Un `confirm` completo completa el paso entero. | 76 + 1 413 | `Goal.lua:840-868`, `Step.lua:69-71` | Sí |
| `equipped` / `equip` / `unequipped` | `Ítem##id` | Ítem equipado/no. | 12+6+2 / 8 | `Goal.lua:1975-2015` | Sí |
| `rep` / `repcollect` / `expcollect` | facción/estado | Reputación alcanzada; colecta de rep/xp. | 0 / 34 / 7 | `Goal.lua:2018-2144` | Sí |
| `havebuff` / `nobuff` | spell | Aura presente/ausente. | 82 / 7 | `Goal.lua:2179-2227` | Riesgo: auras pueden ser secret values |
| `invehicle` / `outvehicle` / `ontaxi` / `offtaxi` | — | Estado de vehículo/taxi. | 0 | `Goal.lua:2146-2177` | Sí |
| `q` / `quest` | `id[/obj]` | Completa por quest/objetivo; base de la "lógica de caída" (*fallthrough*). | 7 447 | `Goal.lua:1214-1292` | Sí (núcleo) |
| `multiq` | `id,id,…` | Todas completas o fuera del log. | 68 | `Goal.lua:1294-1333` | Sí |
| `noquest`, `abandon` | ids | Quest no en log / abandonar quests "inútiles". | 0 | `Goal.lua:1051-1072`, `Goal.lua:1335` | `abandon` requiere confirmación del usuario |
| `count` / `countremains` | quest/obj | Conteo remanente de objetivos ocultos. | 24 | `Goal.lua:1191-1212`, `Goal.lua:2846` | Sí |
| `mapmarker` | coordenadas | Marcador adicional en mapa (no completable). | 6 868 | `Goal.lua:2728-2742` | Sí |
| `path` | lista de coordenadas y variables (`follow`, `loop`, `dist`, `ants`, `use goto`) | Ruta de farmeo/patrulla sobre el paso. | 5 489 | `Parser.lua:2253-2300` | Sí |
| `talknpcs` / `findcity` / `openskill` | tipo de NPC/ciudad/profesión | Asistente de arranque: busca el NPC más cercano por tipo. | 6 / 2 / 18 | `Goal.lua:323-447` | Sí (depende de base de NPCs) |
| `loadguide` / `nexttab` | guía[,paso] | Carga otra guía / pestaña. | 2 | `Goal.lua:1930-1973` | Sí |
| `zombiewalk` | — | Paso de recuperar cadáver. | 68 | `Goal.lua:3084-3090` | Sí |
| `popuptext` | texto/URL | Muestra texto copiable. | 2 | `Goal.lua:3286` | Sí (texto copiable, sin abrir navegador) |
| `image` | ruta | Imagen emergente. | 2 | `Goal.lua:3036` | Sí |
| `guideflag` | flag | Alterna flag de personaje. | 0 | `Goal.lua:870-883` | Sí |
| Retail / otros sabores | `scenario*`, `achieve*`, `havebuilding`, `follower`, `appearance`, `furniture`, `houselevel`, `worldquestqueue`, `specialtalent*`, `playerchoice`, `petding`, `petaction`, `getrune`/`userune` (SoD), `killboss`, `bosshp`, `polish`, `debugvar`, `debugevent`, `devmsg`, `web*` | — | 0 en Forever | `Goal.lua:1383-1537`, `Goal.lua:2397-2490`, `Goal.lua:2870-3460` | Fuera de alcance |

### 7. Modificadores de objetivo (`|mod`)

| Modificador | Aplica a | Semántica | Frec. | Evidencia |
|---|---|---|---|---|
| `|q id[/obj]` | goal | Liga el objetivo a una quest u objetivo de quest (completitud y "posible"). | 7 447 | `Goal.lua:1214`, `Goal.lua:3714-3726` |
| `|future` | goal | La quest puede no estar aún en el log; no marcar imposible. | 1 121 | `Parser.lua:2441-2442` |
| `|only if expr` / `|only Raza,Clase` / `|if expr` | paso (si es primer chunk de línea) o goal | Visibilidad condicional. La forma sin `if` es lista raza/clase: en goal **descarta el objetivo en tiempo de parseo**; en paso se guarda como `requirement`. | 4 686 + 6 405 | `Parser.lua:2351-2375` |
| `|complete expr` / `|condition expr` | goal | Expresión de completitud que **anula** la lógica del tipo; puede devolver `true/false/"complete"/"incomplete"/"impossible"`. | 1 734 | `Parser.lua:2321-2328`, `Goal.lua:3660-3678` |
| `|c` | goal | Fuerza completable (p. ej. un `goto` intermedio). | 490 | `Parser.lua:2415-2416` |
| `|n` | goal | Fuerza **no** completable (solo informativo). | 863 | `Parser.lua:2413-2414` |
| `|or [n] [grupo]` | goal | Grupo OR: el paso completa si se cumplen `n` objetivos del grupo (por defecto 1); varios grupos se combinan con `orlogic` o "cualquiera". | 2 781 | `Parser.lua:2488-2497`, `Step.lua:77-118` |
| `|override` | goal | Si se completa, completa el paso entero. | 0 | `Parser.lua:2500-2501`, `Step.lua:84` |
| `|opt` / `|optional` / `|required` | goal | Opcional (no bloquea el paso) / saltable por opción / obligatorio aunque la opción lo oculte. | 0 / 1 / 0 | `Parser.lua:2419-2424` |
| `|h` / `|hide` | goal | Ocultar al completarse. | 0 | `Parser.lua:2417-2418` |
| `|next ["label"|+n|-n|"guía::paso"|id:x]` | goal | Salto al completarse el objetivo (o el paso). Validado si `loadguidesfully`. | 12 + 386 | `Parser.lua:2398-2409`, `Step.lua:552-628` |
| `|tip texto` | goal | Texto de ayuda (tooltip/subtexto). | 21 831 | `Parser.lua:2462-2476` |
| `|noway` / `|nowayinzone` / `|direct [d]` / `|notravel` / `|gotoontaxi` | goal | Control de creación de waypoints y viaje. | 232 / 0 / 0 / 14 / 0 | `Parser.lua:2427-2436` |
| `|walk` | goal | Ruta a pie (no omitir aunque se pueda volar). | 1 879 | `Goal.lua:2753-2757` |
| `|region x` / `|minizone x` / `|indoors [start]` / `|outdoors` | goal | Metadatos de navegación interior/región. | 13 / 0 / — | `Parser.lua:2236-2245`, `Parser.lua:2506-2511` |
| `|grouprole ROL [or ROL]` | goal | Visible solo para el rol (TANK/HEALER/DPS), deducido de spec si no hay rol. | 800 | `Parser.lua:2386-2396`, `Goal.lua:3521-3553` |
| `|sticky [saved]` | goal | Una vez completo permanece completo; `saved` lo persiste en SavedVariables. | — | `Parser.lua:2437-2439`, `Goal.lua:5145-5157` |
| `|notinsticky` / `|onlyinsticky` | goal | Visibilidad según si el paso se muestra como sticky. | 1 201 | `Parser.lua:2513-2514`, `Goal.lua:2744-2751` |
| `|important` | goal | Igual que `*`: se muestra en modo breve. | 0 | `Parser.lua:2439-2440` |
| `|instant` | goal | Quest instantánea (usar título). | 108 | `Parser.lua:2502-2504` |
| `|daily` / `|repeatable` / `|noobsolete` | goal/guía | Marcas de periodicidad/obsolescencia. | 0 | `Parser.lua:2444-2458` |
| `|more` | goal (get/buy) | Recolectar N **adicionales** a lo que ya se tiene. | 0 | `Parser.lua:2443` |
| `|usebank` | goal | Contar también el banco. | 5 | `Parser.lua:2552-2553` |
| `|countexpr expr` / `|updatescript lua` | goal | Cantidad calculada / script por actualización. | 0 | `Parser.lua:2337-2338`, `Goal.lua:3647-3657` |
| `|autoscript lua` / `|execute lua` / `|script lua` / `|macro src` | goal | **Ejecuta Lua arbitrario** al entrar al paso / al hacer clic. | 2 | `Parser.lua:2329-2334`, `Parser.lua:2411-2412`, `Goal.lua:4804-4826` |
| `|noautoaccept [inparty]` / `|autoacceptany` / `|autoturninany` / `|noautogossip` | goal | Control de **automatización** de quests/gossip. | 42 / 0 | `Parser.lua:2538-2550` |
| `|model`, `|modelnpc`, `|modeldisplay`, `|nomodels`, `|buttonicon`, `|mapicon`, `|blizztooltip`, `|showtext`, `|noordinal`, `|usename`, `|accountwide`, `|forceuse`, `|killcount`, `|simulate`, `|debug on` | goal | Presentación, depuración y casos especiales. | ≤ 1 | `Parser.lua:2338-2345`, `Parser.lua:2477-2486`, `Parser.lua:2516-2570` |

### 8. Lenguaje de expresiones (`|only if`, `|complete`, `condition_*`)

**Mecanismo (Zygor).** `MakeCondition` (`Parser.lua:1529-1585`):

1. Si la expresión es el nombre de una función del entorno, se le añade `()`
   (`|only if hardcore` ≡ `hardcore()`); igual con `not func`.
2. Expande atajos `Raza Clase` y `Raza Spec Clase` a `(Raza and Clase)` por reemplazo de texto.
3. Envuelve en `_SelfUpdate() return not not (expr)` y compila con **`loadstring`**.
4. Asigna el entorno `ConditionEnv` con `setfenv`. Su metatabla busca primero en minúsculas y
   **luego cae a `_G`** (`Parser.lua:1523`): una condición puede leer y llamar *cualquier* global.
5. `_SelfUpdate` refresca variables (`level` preciso, `intlevel`, `walking`, specs) antes de cada
   evaluación (`Parser.lua:487-504`).

**Literales registrados** (`Parser.lua:438-477`): clases (`Warrior`, `Mage`, …), razas
(`Human`, `NightElf`, `Undead`/`Scourge`, alias), facciones (`Alliance`, `Horde`, `Neutral`),
niveles de reputación (`Friendly`, `Exalted`, …), `Renown1..25`, specs y nombres de expansión de
Chromie. Variables: `level`, `intlevel`, `walking`, `guide`, `step`, `goal`, `sticky`.

**Funciones del entorno** (98 definidas, `Parser.lua:507-1520`). Uso real en guías Forever:

| Función | Usos | Semántica |
|---|---|---|
| `selfmade()` | 1 624 | Aura de modo "self-found" presente. |
| `skill(prof)` | 1 051 (+68 cabecera) | Nivel de profesión. |
| `subzone(n)` / `zone(n)` | 591 / 69 | Subzona/zona actual. |
| `haveq(ids…)` | 548 | Alguna quest en el log. |
| `completedq(ids…)` | 521 (+83 cabecera) | Alguna quest completada. |
| `itemcount(ids…)` | 440 | Cantidad de ítems. |
| `hardcore()` | 329 + 85 forma desnuda | Servidor Hardcore. |
| `indoors()` | 250 | Interior. |
| `rep(f)` / `repval(f,est)` | 191 / 110 | Estado/valor de reputación. |
| `guideflag(f)` | 131 | Flag del personaje alternado por `confirm`. |
| `isdead` | 106 (desnuda) | Jugador muerto. |
| `discountgold(f,n)` | 96 | Oro con descuento de reputación. |
| `hasbuff(spell)` | 78 | Aura presente. |
| `weaponskill(n)` | 74 | Habilidad de arma. |
| `dist(coords)` | 72 | Distancia a punto. |
| `skillmax(p)` | 69 | Máximo de profesión. |
| `knowsrecipe(id)` | 46 | Receta conocida. |
| `readyq(ids…)` | 41 | Quest lista para entregar. |
| `hasprof`, `hasprofunscanned`, `raceclass`, `equipped`, `warlockpet`, `completedallq`, `itembanked`, `knowspell` | ≤ 18 | Varios. |
| Acceso crudo a `ZGV.*` / globales (`GetMoney`, `IsIndoors`, `GetItemCount`, `ZGV.IsClassicSoD`, `ZGV.TalentAdvisor:…`) | ≥ 70 | Lectura directa del estado del addon/cliente vía caída a `_G`. |
| Variable `level` | 58 | Nivel preciso (p. ej. `level >= 12`). |

Las 98 funciones incluyen muchas exclusivas de Retail (garrison, covenant, torghast, jailer,
invasion, scenario, warfront…) que en Forever nunca se usan.

**Scripts ejecutables.** `autoscript`/`execute` (`Goal.lua:4804-4826`), `script`/`macro`,
`updatescript` (`Goal.lua:3651-3657`), `countexpr` (`Goal.lua:4727-4735`), `meta`
(`Parser.lua:2029-2042`), `orlogic` (`Parser.lua:2181-2185`) y `completion script`
(`Guide.lua:349-358`) compilan Lua arbitrario con `loadstring`. Ejemplo real de efecto colateral:
el asistente de arranque modifica opciones de perfil desde un `|autoscript`
(`Guides-Forever/Leveling/ZygorLevelingAllianceCLASSIC.lua:20`).

### 9. Frecuencias globales (Forever)

Acción/primera palabra de línea (incluye `|tip` y `|only` en línea propia, porque el `|` inicial
se elimina):

| # | Palabra | Frec. | # | Palabra | Frec. |
|---|---|---|---|---|---|
| 1 | `tip` | 21 831 | 16 | `map` | 723 |
| 2 | `step` | 17 919 | 17 | `buy` | 503 |
| 3 | *(texto libre)* | 15 039 | 18 | `ding` | 188 |
| 4 | `talk` | 9 504 | 19 | `stickystop` | 181 |
| 5 | `mapmarker` | 6 868 | 20 | `bank` | 152 |
| 6 | `path` | 5 489 | 21 | `learn` | 146 |
| 7 | `accept` | 5 433 | 22 | `trash` | 141 |
| 8 | `collect` | 5 249 | 23 | `fpath` | 128 |
| 9 | `turnin` | 4 860 | 24 | `goto` | 106 |
| 10 | `only` | 4 686 | 25 | `cast` | 82 |
| 11 | `kill` | 2 967 | 26 | `home` | 80 |
| 12 | `'` (texto literal) | 1 756 | 27 | `confirm` | 76 |
| 13 | `label` | 1 744 | 28 | `clicknpc` | 41 |
| 14 | `stickystart` | 1 575 | 29 | `repcollect` | 30 |
| 15 | `click` / `use` | 1 283 / 1 158 | 30 | `openskill`, `delay`, `equip`, `next`, `learnspell`, `stickyif`, `expcollect`, `talknpcs`, `skill`, `sticky`, `execute` | ≤ 18 |

Modificadores (chunks 2..n): `goto` 20 846 · `q` 7 447 · `only` 6 405 · `or` 2 781 · `walk` 1 879 ·
`complete` 1 734 · `confirm` 1 413 · `notinsticky` 1 201 · `future` 1 121 · `trainer` 942 · `n` 863 ·
`grouprole` 800 · `skill` 543 · `c` 490 · `ding` 393 · `next` 386 · `learn` 341 · `gossip` 251 ·
`skillmax` 248 · `noway` 232 · `vendor` 127 · `instant` 108 · `learnspell` 105 · `havebuff` 82 ·
`zombiewalk` 68 · `multiq` 68 · `noautoaccept` 42 · `stablemaster` 24 · `count` 24 · `macro` 18 ·
`notravel` 14 · `region` 13 · `learnpetspell` 12 · resto ≤ 8.

Distribución por categoría (top): Leveling domina (`goto` 13 996, `step` 10 634, `mapmarker` 6 788,
`talk` 6 573, `|q` 5 786); Profesiones usa intensivamente `path` (4 868), `|or` (2 228),
`|complete` (1 041) y `'` (1 529); Mazmorras usa `|grouprole` (800) y `|confirm` (639); Eventos
usa `|next` (181) y `|or` (276). Las carpetas Dailies, PetsMounts y Titles solo contienen
registros Trial/placeholder (sin guías reales en Forever).

**Defectos de contenido detectados** (el parser los acepta en silencio porque una palabra
desconocida se convierte en texto): `colect` en
`Guides-Forever/Leveling/ZygorLevelingHordeCLASSIC.lua:9358` (debió ser `collect`; el objetivo
pierde su completitud por ítem) y `tickystart` en `…HordeCLASSIC.lua:16927` (el sticky nunca se
abre). Esto justifica el linter offline de [21-parser](specs/21-parser.md).

### 10. Semántica de saltos y etiquetas

`Step:GetJumpDestination` (`Step.lua:568-628`) acepta: número absoluto; `+n`/`-n` relativo;
`"label"` (la ocurrencia más cercana, hacia atrás o adelante); `"+label"`/`"-label"` (siguiente /
anterior); `"Carpeta\\Guía::paso|label"` (otra guía); `id:ident::paso`. El salto se toma del primer
objetivo visible con `|next` que esté completo o no sea completable (`Step.lua:552-565`); si no,
`+1`. Las etiquetas inexistentes se validan solo con `loadguidesfully` (`Parser.lua:2766-2799`,
`ZygorGuidesViewer.lua:742-768`).

---

## Parte II — DSL propuesto de AzerothRoute ("ARG", AzerothRoute Guide language)

### 11. Principios

1. **Datos, no código.** Un archivo de guía no ejecuta lógica: registra cabeceras de datos puros
   y cuerpos de texto. Ninguna construcción del DSL compila Lua arbitrario.
2. **Compatibilidad conceptual** con Zygor (mismas palabras para el 95 % del uso real) para que
   los autores sean productivos; renombrado solo donde hay ambigüedad.
3. **Asistir, no automatizar** (00-plataforma §3-4): ninguna acción selecciona gossip, acepta,
   entrega, compra, mueve ítems ni abandona quests por el jugador.
4. **Identidad estable**: guías y pasos tienen ids estables para que el progreso guardado
   sobreviva a ediciones de contenido.
5. **Detectable estáticamente**: toda palabra clave desconocida es error de linter (no texto
   silencioso); el texto libre se marca explícitamente o se reconoce por empezar con mayúscula,
   número o signo.
6. Contenido **propio**: AzerothRoute no redistribuye guías de Zygor (ver §17).

### 12. Contenedor de archivo

- Archivo `.lua` en un addon de contenido (p. ej. `AzerothRoute_Guides_Leveling`, LoadOnDemand)
  que solo llama a `AR.Guides:Register(id, cabecera, cuerpo)`; sin guardas de facción ni mutex en
  el archivo: la cabecera declara `faction`.
- `cabecera`: tabla de **valores literales** (texto, número, booleano, listas). Las condiciones
  son **cadenas** en el lenguaje de expresiones de §15, no funciones Lua.
- `cuerpo`: *long string* con el DSL.
- Un manifiesto generado offline (`manifest.lua`) lista id, título, tipo, facción, rango de nivel y
  addon contenedor para poder mostrar el menú sin cargar los cuerpos (ver 20-guide-engine §Registro).

### 13. Cabecera AR (tabla de opciones)

| Clave | Tipo | Obligatoria | Semántica | Origen Zygor |
|---|---|---|---|---|
| `id` | texto `[a-z0-9_.-]+` | Sí | Identificador estable y único (clave de progreso). | `id` opcional → **obligatorio** |
| `title` | texto | Sí | Título visible (sin ruta). | parte final del título |
| `path` | texto `Categoría/Sub` | Sí | Carpeta en el menú; primer segmento = tipo. | ruta con `\\` |
| `type` | enum `LEVELING, DUNGEON, PROFESSION, REPUTATION, EVENT, DAILY, GOLD, TITLE, MISC` | Sí | Tipo de guía. | derivado del título |
| `faction` | enum `Alliance, Horde, Both` | Sí | Filtro de facción. | guarda de archivo |
| `levelRange` | `{min,max}` | LEVELING | Rango de nivel; alimenta `valid/suggested/outleveled/end`. | `startlevel/endlevel` / título |
| `next` | id de guía | No | Guía siguiente. | `next` |
| `suggestedIf` | expresión | No | Condición de sugerencia (además del rango de nivel). | `condition_suggested` |
| `suggestPriority` | entero ≥ 0 | No | Desempate al elegir guía inicial / suprime sugerencia de siguiente. | `condition_suggested_exclusive` |
| `visibleIf` | expresión | No | Visibilidad en menú. | `condition_visible`, `hideif` |
| `validIf` + `invalidMessage` | expresión + texto | No | Validez con mensaje. | `condition_valid(_msg)` |
| `completeIf` | expresión | No | Fin de guía. | `condition_end` |
| `completion` | enum `quests, steps, level, skill:<prof>:<max>, none` | No | Modo de progreso (por defecto según tipo). | `completion` / defaults |
| `class` / `race` | listas | No | Restricción. | `class`, `spec` |
| `aliases` | lista de títulos/ids | No | Títulos anteriores para migrar progreso. | — (nuevo) |
| `linked` | lista de rutas | No | Carpetas adicionales del menú. | `linked` |
| `description`, `author`, `image`, `keywords` | texto/lista | No | Presentación. | igual |
| `hardcore` | bool | No | Apta para Hardcore (no antepone advertencia). | `hardcore` |
| `dungeon` | `{lfgId=…}` | DUNGEON | Metadatos de mazmorra. | `lfgid` |
| `farm` | `{items={…}, maps={…}, goldtype=…, levelreq=…}` | GOLD/PROF | Metadatos tipados de ruta de farmeo. | `meta`, `items`, `maps` |
| `contentVersion` | entero | Sí | Versión del contenido; cambia el *fingerprint* de pasos (ver 20-guide-engine). | — (nuevo) |

Eliminadas: `hideif` como función, `next` como función, `meta` libre, `completion script`,
`noscoring`/`orientation` (no hay paso de puntuación), `subtype/GuideMenuTier`, placeholders,
claves de Retail.

### 14. Gramática (EBNF)

```ebnf
(* ---------- cuerpo ---------- *)
body          = { blank | comment | pre_step } , { step_block } ;
pre_step      = sticky_start | include_stmt ;              (* únicas sentencias antes del 1er step *)
step_block    = step_line , { step_stmt | goal_line | blank | comment } ;
step_line     = "step" , [ ws , label_name ] , eol ;
step_stmt     = ( label_stmt | title_stmt | map_stmt | sticky_start | sticky_stop
                | step_cond | travelfor_stmt | delay_stmt | orlogic_stmt
                | block_start | block_end | include_stmt ) , eol ;

label_stmt    = "label" , ws , label_name ;
title_stmt    = "title" , ws , [ "+" ] , text ;
map_stmt      = "map" , ws , map_ref ;
sticky_start  = "stickystart" , ws , label_name ;
sticky_stop   = "stickystop" , ws , label_name ;
step_cond     = "|" , "only" , ws , cond_tail ;            (* primer chunk de línea => paso *)
travelfor_stmt= "travelfor" , ws , int ;
delay_stmt    = "delay" , ws , number ;
orlogic_stmt  = "orlogic" , ws , bool_expr ;               (* sobre nombres de grupo |or *)
block_start   = "blockstart" , ws , ident ;
block_end     = "blockend" , ws , ident ;
include_stmt  = "#include" , ws , quoted , { "," , ws , ident , "=" , quoted } ;

(* ---------- objetivos ---------- *)
goal_line     = [ indent ] , [ "*" ] , goal_head , { "|" , modifier } , eol ;
indent        = "." , { "." } ;
goal_head     = action , [ ws , action_args ]
              | text_goal ;
text_goal     = ( "'" , text ) | free_text ;               (* free_text: empieza por mayúscula, dígito,
                                                              "_", "{" o signo; nunca por palabra
                                                              minúscula desconocida *)
modifier      = mod_name , [ ws , mod_args ] | action , [ ws , action_args ] ;

action        = "goto" | "talk" | "accept" | "turnin" | "turninany" | "collect" | "kill"
              | "click" | "clicknpc" | "use" | "cast" | "buy" | "learn" | "learnspell"
              | "trainer" | "vendor" | "stablemaster" | "gossip" | "home" | "hearth" | "fpath"
              | "level" | "skill" | "skillmax" | "confirm" | "equip" | "unequip" | "rep"
              | "trash" | "bank" | "havebuff" | "nobuff" | "ontaxi" | "offtaxi"
              | "invehicle" | "outvehicle" | "q" | "multiq" | "count" | "mapmarker" | "path"
              | "loadguide" | "zombiewalk" | "popuptext" | "image" | "flag" | "findnpc" ;

mod_name      = "q" | "future" | "only" | "complete" | "c" | "n" | "or" | "override"
              | "opt" | "required" | "hide" | "next" | "tip" | "noway" | "nowayinzone"
              | "direct" | "notravel" | "walk" | "region" | "indoors" | "outdoors"
              | "grouprole" | "sticky" | "notinsticky" | "onlyinsticky" | "important"
              | "instant" | "repeatable" | "more" | "usebank" | "count" | "model" | "icon" ;

cond_tail     = "if" , ws , bool_expr | race_class_list ;
race_class_list = ident , { "," , ident } ;

(* ---------- argumentos ---------- *)
action_args   = [ int , ws ] , object_ref , { "," , object_ref } , [ ws , coords ]
              | coords | quest_ref | text ;
object_ref    = name , "##" , int , [ "/" , int ] , [ "+" ] ;   (* Nombre##id[/obj][+] *)
quest_ref     = int , [ "/" , int ] ;
coords        = [ map_ref , ws ] , number , "," , number , [ ws , ( "<" | ">" ) , ws , number ]
              | "@" , ident ;                                    (* punto con nombre *)
map_ref       = ( name , [ "/" , int ] ) | ( "##" , int ) ;
label_name    = quoted | ident ;
jump          = quoted                                           (* "label" *)
              | ( "+" | "-" ) , ( int | quoted )
              | "guide:" , guide_id , [ "::" , ( int | ident ) ] ;

(* ---------- expresiones (|only if, |complete, cabecera) ---------- *)
bool_expr     = or_expr ;
or_expr       = and_expr , { "or" , and_expr } ;
and_expr      = not_expr , { "and" , not_expr } ;
not_expr      = [ "not" ] , cmp_expr ;
cmp_expr      = sum_expr , [ ( "==" | "~=" | "<" | "<=" | ">" | ">=" ) , sum_expr ] ;
sum_expr      = term , { ( "+" | "-" ) , term } ;
term          = factor , { ( "*" | "/" ) , factor } ;
factor        = number | string | "true" | "false" | variable | call | "(" , bool_expr , ")" ;
call          = func_name , "(" , [ arg , { "," , arg } ] , ")" ;
arg           = number | string | int ;
variable      = "level" | "intlevel" | literal_name ;            (* literales: Clase, Raza, Facción, Estado de rep *)

(* ---------- léxico ---------- *)
comment       = ( "//" | "--" ) , { any } ;    (* solo al inicio de línea o tras espacio;
                                                   dentro de texto entrecomillado o URL no aplica *)
escape        = "\|" | "\_" | "\\" ;
eol           = newline ;
```

Notas normativas:

- **Comentarios**: a diferencia de Zygor, `//` y `--` solo inician comentario si están al inicio de
  la línea (tras indentación) o precedidos de espacio y fuera de texto entrecomillado; así se
  permiten URLs en `popuptext`.
- **Texto libre**: una línea cuya primera palabra es minúscula y no es palabra clave es **error**
  (`E-DSL-UNKNOWN-KEYWORD`), salvo que empiece con `'`. Esto cierra la clase de defectos de §9.
- **Raza/clase sin `if`** (`|only Human,Dwarf`) se mantiene como azúcar sintáctico, pero ya no
  descarta objetivos en tiempo de parseo: se compila a condición de visibilidad (permite cambiar de
  personaje sin re-parsear y facilita el linter).
- Las condiciones con atajos `Raza Clase` se expanden en el **compilador** (AST), no por
  reemplazo de texto.

### 15. Lenguaje de expresiones AR (sandbox)

- Gramática cerrada de §14: sin asignaciones, sin índices `a.b`/`a[b]`, sin llamadas a métodos,
  sin `function`, sin acceso a globales. Literales y llamadas solo a funciones de la lista blanca.
- Se compila a **closure** a partir del AST (ver 21-parser §Compilación); jamás se pasa texto de
  guía a `loadstring` sin pasar por el AST validado.
- Lista blanca v1 (prioridad por uso real en §8):

| Función AR | Equivalente Zygor | Fuente de datos (Forever) |
|---|---|---|
| `completedq(id…)`, `completedallq(id…)` | igual | `C_QuestLog.IsQuestFlaggedCompleted` / caché 40-quest-system |
| `haveq(id…)`, `readyq(id…)` | igual | `C_QuestLog` (índice del log) |
| `itemcount(id…)`, `itembanked(id…)` | igual | `C_Item.GetItemCount` |
| `skill(p)`, `skillmax(p)`, `hasprof(p[,min])`, `knowsrecipe(id)` | igual | 51-professions-skills |
| `rep(f)`, `repval(f,estado)` | igual | API de reputación |
| `subzone(n)`, `zone(n)`, `indoors()`, `dist(coords)` | igual | 30-navigation |
| `hardcore()`, `selfmade()` | igual | detección de reino / aura (verificar secret values) |
| `flag(nombre)` | `guideflag` | estado de guía en SavedVariables |
| `hasbuff(id)`, `isdead()`, `incombat()` | igual | `C_UnitAuras`, `UnitIsDeadOrGhost`, `InCombatLockdown` (con guarda `issecretvalue`) |
| `knowspell(id)`, `weaponskill(n)`, `equipped(id)` | igual | `C_Spell`, 60-items-gear |
| `talentknown(...)`, `buildselected()` | `talentknown`, `ZGV.TalentAdvisor:IsBuildSelected()` | 50-talent-advisor |
| `ontaxi()`, `invehicle()` | igual | `UnitOnTaxi`, `UnitInVehicle` |
| Variables `level`, `intlevel`; literales de clase, raza, facción y estados de reputación | igual | `UnitLevel`/`UnitXP` |

- Cualquier necesidad que en Zygor se resolvía con `ZGV.*`/globales (≈ 76 usos) se cubre añadiendo
  una función nombrada a la lista blanca (p. ej. `money()` en lugar de `GetMoney()`), con
  revisión de seguridad.

### 16. Tabla de decisiones: conservar, renombrar, eliminar

| Construcción Zygor | Decisión AR | Motivo |
|---|---|---|
| `step`, `label`, `title`, `map`, `stickystart/stickystop`, `travelfor`, `delay`, `blockstart/blockend` | **Conservar** | Núcleo estructural, uso alto. |
| `sticky` (forma heredada) | **Eliminar** (linter sugiere `stickystart`) | El propio código lo desaconseja (`Parser.lua:2150`). |
| `stickyif` | Conservar | Uso bajo pero semántica clara. |
| `orlogic` (Lua) | Conservar como expresión booleana sobre nombres de grupo (sin Lua). | Seguridad. |
| `leechsteps` | **Reemplazar** por `#include "guia_id:bloque"` resuelto en build offline. | Evitar clonado en runtime y parseo forzado de otra guía. |
| `#include` con parámetros | Conservar; resolución offline preferente, runtime como respaldo. | Reutilización (rutinas de entrenamiento, viajes). |
| `meta` (Lua libre) | **Eliminar**; campos tipados en cabecera. | Ejecución de código. |
| `goto`, `talk`, `accept`, `turnin`, `collect`, `kill`, `click`, `use`, `cast`, `learn*`, `fpath`, `home` (detección), `hearth`, `confirm`, `equip`, `trash`, `mapmarker`, `path`, `q`, `multiq`, `count`, `zombiewalk`, `loadguide`, `image` | **Conservar** | Detección vía `C_*` sin acciones protegidas. |
| `get` | Renombrar a alias de `collect`. | Duplicado. |
| `ding` | Renombrar canónico a `level` (`ding` alias). | Claridad. |
| `guideflag` (acción) | Renombrar a `flag`. | Brevedad. |
| `talknpcs`, `findcity` | Unificar en `findnpc <tipo>` (`trainer:Mining`, `innkeeper`, `flightmaster`, `city`). | Una sola acción con tipo. |
| `openskill` | Conservar como `openskill <prof>` (escaneo de profesión). | Arranque. |
| `gossip` | **Conservar solo informativo**: muestra "elige la opción X"; sin `SelectOption`. | Automatización de diálogo prohibida. |
| `buy`, `home` | Conservar detección; **eliminar auto-gossip**. | Ídem. |
| `bank`, `get` con auto-mover | Conservar detección; **eliminar movimiento automático** en v1. | Riesgo de acción protegida / acción por el jugador. |
| `abandon` | Conservar con confirmación explícita del jugador por quest. | Acción destructiva. |
| `kill |killcount` | **Eliminar** | Requiere combat log (no disponible). `kill` completa solo vía `|q` o `|complete`. |
| `|autoscript`, `|execute`, `|script`, `|updatescript`, `|macro`, `|countexpr` | **Eliminar** | Lua arbitrario. `countexpr` → expresión AR en `|count expr`. |
| `|noautoaccept`, `|autoacceptany`, `|autoturninany`, `|noautogossip` | **Eliminar** | No hay automatización que controlar. |
| `|c`, `|n` | Conservar (alias largos `|forcecomplete`, `|nocomplete`). | Uso alto. |
| `|opt`/`|optional`/`|required` | Unificar: `|opt` (opcional), `|required`. | Ambigüedad `opt` vs `optional`. |
| `|h`/`|hide` | Unificar en `|hide`. | — |
| `|next` | Conservar; destinos `guide:<id>` en vez de títulos. | Identidad estable. |
| `|tip`, `|only`, `|complete`, `|or`, `|override`, `|future`, `|walk`, `|noway`, `|notravel`, `|region`, `|indoors`, `|grouprole`, `|notinsticky`, `|onlyinsticky`, `|sticky [saved]`, `|important`, `|instant`, `|more`, `|usebank` | Conservar | — |
| `|daily`, `|noobsolete` | Conservar como metadatos de quest (consumidos por 40-quest-system). | — |
| `|model*`, `|nomodels`, `|buttonicon`, `|mapicon`, `|showtext`, `|blizztooltip`, `|noordinal`, `|usename`, `|forceuse` | Diferir a v2 (presentación). | Bajo uso. |
| `|accountwide`, `|simulate`, `|debug`, `--@@BETA*`, `ZGV.DevStart()` | Reemplazar por `#if dev` del preprocesador offline. | Depuración fuera del runtime. |
| Acciones Retail (scenario, garrison, covenant, achievements, battle pets, housing, runes SoD…) | **Eliminar** | Fuera de Forever. |
| `defaultfor` | Eliminar (no tiene efecto en Zygor). | Código muerto. |
| `RegisterGuidePlaceholder`, `DoMutex`, `GuideMenuTier`, paso de puntuación final | **Eliminar** | No hay modelo Trial/Full ni sistema de valoración. |

### 17. Pipeline de autoría de contenido (necesidad)

AzerothRoute **debe escribir su propio contenido**; las guías de Zygor son propietarias y solo se
usan como referencia de *formato* y de *cobertura*. Necesidades:

| Necesidad | Descripción | Responsable |
|---|---|---|
| Fuente de datos | Ids de quests/NPCs/ítems/coordenadas desde bases propias (04-esquemas-datos) construidas a partir de datos de juego verificados en Forever, no de guías de terceros. | 40-quest-system, 04-esquemas-datos |
| Plantillas | Includes AR para patrones repetidos (entrenar clase, viajar a ciudad, hearth). | 21-parser |
| Linter | Validación offline obligatoria en CI antes de publicar (ids existentes, coordenadas dentro de mapa, saltos válidos, quest aceptada antes de entregar, palabras clave conocidas). | 21-parser |
| Herramientas de captura | Comando de desarrollo en juego para copiar "posición actual + mapa" y "quest/NPC objetivo" en formato DSL al portapapeles (sin automatización). | 70-ui-shell (modo dev) |
| Revisión | Guía de estilo de autoría (tono, longitud de `|tip`, colores permitidos) y revisión por pares. | Proceso |
| Versionado | `contentVersion` por guía y *changelog* para re-anclar progreso. | 20-guide-engine |
| Pruebas de recorrido | Ejecución simulada de la guía con un estado de personaje sintético (offline) para detectar pasos inalcanzables. | 21-parser |

Cobertura mínima propuesta para v1 (orientativa): guías de inicio por raza y leveo 1-60 por
facción; profesiones primarias 1-300; mazmorras clásicas como guías de objetivos (sin
automatización).
