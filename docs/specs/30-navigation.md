# SPEC-30 · Motor de navegación (mapas, flecha, pines, rutas, taxis, Foglight, POIs)

> Proyecto **AzerothRoute** (namespace `AR`, cliente WoW Forever, interface 16001).
> Esta spec es de **planificación**: describe comportamiento, interfaces y datos. No contiene código.
> Toda referencia a Zygor apunta a `F:\addons\ZygorGuidesViewerForever` (solo lectura) con
> `archivo:línea` como evidencia. Las rutas de librerías se abrevian: `LR/` = `Libs/LibRover-1.0/`,
> `LRF/` = `Libs-Forever/LibRover-1.0/`, `LT/` = `Libs/LibTaxi-1.0/`, `LTF/` = `Libs-Forever/LibTaxi-1.0/`.
> Restricciones de plataforma: ver [00-plataforma-forever.md](../00-plataforma-forever.md); son ley.

---

## 1. Propósito

Dar al jugador una respuesta continua a la pregunta **"¿cómo llego al siguiente objetivo de la guía?"**:

1. Resolver dónde está el jugador y dónde está el objetivo en un sistema de coordenadas común.
2. Calcular la **ruta de viaje** más conveniente (a pie, montado, taxi, barco/zepelín, portal, piedra de hogar,
   objetos de teletransporte) y traducirla en **pasos legibles** ("Habla con X, vuela a Y", "Sube al barco a Z").
3. Presentar la ruta con una **flecha 3D-sprite** (dirección, distancia, ETA, estados especiales), **pines** en mapa
   del mundo y minimapa, y **líneas/hormigas** de recorrido.
4. Enriquecer el mapa con capas auxiliares: **Foglight** (zonas no exploradas) y **POIs** (raros, tesoros, etc.).
5. Ser el proveedor de navegación del motor de guías (SPEC-20): `goto`, waypaths, `fpath`, `hearth`, etc.

## 2. Alcance

### Incluye (v1)

- Abstracción de mapas sobre `C_Map` (uiMapID, continentes, tipos de mapa, jerarquía, alias de fase).
- Conversión zona↔mundo, distancia y ángulo entre puntos del mismo continente.
- Gestor de waypoints (tipos, conjuntos, persistencia de manuales, comando `/way`, Shift+clic en el mapa).
- Flecha con skins por sprite-sheet, estados (llegado, esperando, error, escaleras, barco, taxi, cadáver, lejos/otro continente).
- Botón de acción en la flecha (usar piedra de hogar/objeto/hechizo de teletransporte) con atributos *secure* estándar.
- Flecha de cadáver (fantasma).
- Pines en mapa del mundo (data provider propio) y minimapa; líneas y "hormigas" animadas.
- Router de viaje propio (`AR.Travel`, equivalente funcional a LibRover) con grafo, Dijkstra time-sliced, modelo de coste y caché horneada.
- Conocimiento de rutas de vuelo (`AR.Taxi`, equivalente a LibTaxi): aprendizaje, tiempos medidos, persistencia.
- Generación de itinerario textual y poda de puntos triviales.
- Resaltado del destino en el mapa de vuelo de Blizzard (solo visual, sin pulsar por el jugador).
- Foglight (capa de zonas no exploradas) y POIs con data provider propio.
- Herramientas de desarrollo: depuración de nodos/rutas, horneado de caché de vecindad, batería de tests de rutas.

### Excluye

- `C_SuperTrack.SetSuperTrackedUserWaypoint` y cualquier "secuestro" del super-tracking de Blizzard (acción protegida en Forever).
- Auto-gossip (seleccionar opciones de diálogo en nombre del jugador), auto-tomar taxi, auto-aceptar barcos.
- Modo "preview" que reescala/oculta elementos del `WorldMapFrame` de Blizzard (Zygor `Code-Forever/PointerMap.lua`) → **v2 opcional**, reescrito como ventana propia.
- Override de mixins de Blizzard (p. ej. zoom del mapa, `MapCoords.lua:1016-1019`).
- Contenido retail sin equivalente en Forever: guarniciones, Vindicaar, dragonriding, Khaz Algar, Shadowlands, housing/neighborhood, Argus, glifos.
- Dependencia de combat log (prohibido en Forever).
- Ace3 (no se usa en v1; timers/eventos vienen de SPEC-10).

## 3. Referencia Zygor (qué hace hoy)

### 3.1 Mapa de componentes

| Componente Zygor | Archivo | Tamaño | Rol |
|---|---|---|---|
| Pointer | `Pointer.lua` | 6 647 líneas | Waypoints, flecha, pines, hormigas, cadáver, menú de ruta, integración LibRover |
| Waypoints (guía→Pointer) | `Waypoints.lua` | 306 líneas | `ZGV:ShowWaypoints()`: traduce goals de un paso a waypoints/waypaths |
| MapCoords | `MapCoords.lua` | 1 246 líneas | Caché de `C_Map`, continente, `Mdist`, `Mangle`, `Mxlt` |
| HereBeDragons (fork "ZGV") | `Libs/HereBeDragons/HereBeDragons-2.0.lua:3` | MINOR 37 | Coordenadas mundo, pines de minimapa/mapa (`HereBeDragons-Pins`) |
| Parches HBD | `Libs/HBDragons.lua` | 49 líneas | Correcciones de continentes y helpers de dirección a icono |
| LibRover | `LR/LibRover-1.0.lua` | 6 451 líneas | Grafo de viaje + búsqueda de caminos + itinerario |
| Nodo / heap | `LR/Node.lua`, `LR/NodeSetHeap.lua` | 760 + 149 | Enlazado walk/fly, conocimiento de taxi, heap binario |
| Datos LibRover Forever | `LRF/data*.lua` | ~9 archivos | Mapas, fronteras, transportes, posadas, objetos, mazmorras, regiones |
| Caché horneada | `Data-Forever/LibRoverCache_ally.lua`, `_horde.lua` | ~10 KB c/u | Vecindad precalculada (292 nodos, versión 27) |
| LibTaxi | `LT/LibTaxi-1.0.lua` + `LTF/data.lua` | 2 185 líneas + datos | Puntos de vuelo, conexiones y tiempos, aprendizaje |
| Initial flight paths | `Code-Forever/InitialFlightPaths.lua` | 48 líneas | Taxis conocidos por raza al crear personaje |
| Skins de flecha | `Arrows/` (Starlight, Stealth) | sprites 1024² | Sprite-sheet 150 frames, iconos especiales |
| Plantillas XML | `PointerMarkerTemplates.xml` | 265 líneas | Marcadores minimapa/mapa/taxi, hormigas, líneas, pin Foglight |
| Foglight | `Foglight.lua` + `Data-Forever/Foglight.lua` | 239 + 40 KB | Overlays de zonas no exploradas (47 mapas) |
| POI | `Poi.lua` + `Guides-Forever/Poi/*` | 642 líneas | Raros, tesoros, leylines en mapa |
| PointerMap (Forever) | `Code-Forever/PointerMap.lua` | 185 líneas | Preview de mapa de instancia reusando `WorldMapFrame` |
| Icono de minimapa | `ZygorMapIcon.lua/.xml` | 94 líneas | Botón arrastrable alrededor del minimapa (pertenece a SPEC-70) |

### 3.2 Coordenadas y mapas

- Posición del jugador: `C_Map.GetBestMapForUnit` + `C_Map.GetPlayerMapPosition` (`MapCoords.lua:14-20`). LibRover añade
  *fallback* con `UnitPosition` → `HBD:GetZoneCoordinatesFromWorld` y **remapeo por rectángulos** en coordenadas mundo
  (`LR/LibRover-1.0.lua:5735-5797`, datos `LRF/data.lua:260-288`: entradas de mazmorra que Blizzard reporta como continente).
- Caché de `C_Map.GetMapInfo` con tipos/padres forzados y pares de fase (`MapCoords.lua:120-187`).
- Continente = subir por `parentMapID` hasta `mapType` Continent/Dungeon/Orphan (`MapCoords.lua:189-202`).
- Tabla `MAPDATA[uiMapID] = {instance, left, top, width, height}` en yardas, construida desde HBD y completada con
  `C_Map.GetWorldPosFromMapPos` (`MapCoords.lua:300-356`, orden de construcción `:1242-1246`).
- `Mdist` (distancia en yardas, mismo mapa o mismo `instance`; `nil` si distinto continente) y `Mangle`
  (`atan2(-dx,dy)` normalizado a [0,2π)) en `MapCoords.lua:378-408`.
- Parches manuales a datos de HBD en `Pointer.lua` `Startup` (mapas 32 y 20) y `Libs/HBDragons.lua:8-15` (Teldrassil).

### 3.3 Waypoints y flecha

- `SetWaypoint(m,x,y,data,arrow)`: obtiene marcador de un *pool*, asigna tipo (`way` por defecto), icono, título,
  muestra flecha para tipos `manual/way/route/corpse`, opcionalmente lanza pathfinding (`Pointer.lua:747-844`).
  Persistencia de manuales en `db.char.pointsetsmanual` (`Pointer.lua:829-838`).
- Un waypoint `corpse` bloquea otros salvo `manual` (`Pointer.lua:758-761`).
- `ShowArrow` registra el icono en minimapa (normal y "lejano" en borde) vía HBD-Pins y, **si `hijack_builtin_waypoint`,
  llama a `C_Map.SetUserWaypoint` + `C_SuperTrack.SetSuperTrackedUserWaypoint(true)`** (`Pointer.lua:993-1045`, en concreto `:1036-1040`). ⚠ No portable.
- Bucle de flecha a 30 fps (`Pointer.lua:2812-2822`): obtiene posición, calcula `Mangle`, resta `GetPlayerFacing()`
  (`:2984` y siguientes), detecta "otro continente" y "posición desconocida" (`:2898-2930`), radio de llegada por defecto
  8 yd en suelo / 15 yd volando (`:2478-2492`), condiciones adicionales de zona/subzona/indoors del nodo de ruta
  (`:2992-3007`), modo barco (`BoatLock`) y estados especiales (`:3010-3140`).
- Velocidad y ETA: media móvil de hasta 30 muestras de Δdistancia/Δt; si hay < 5, usa velocidad máxima de la zona
  (`Pointer.lua:2704-2815`). `GetUnitSpeed` puede ser *secret* y se cachea el último valor no secreto (`Pointer.lua:110-121`).
- Avisos sonoros por giro/llegada con `PlaySoundFile` por ruta de archivo (`Pointer.lua:2743-2781`).
- Color de flecha según ángulo o distancia; "medidor de precisión" (`Arrows/Arrows.lua:147-162`, `Arrows/ArrowSkin.lua:44-86`).
- Skin = sprite-sheet de 150 sprites espejados (360°) + hoja de iconos especiales (`Arrows/Starlight/Arrow.lua`).
- Botón de acción "spell arrow": botón secure con atributos `type=spell|item|toy|action` según el nodo de ruta, solo
  fuera de combate (`Pointer.lua:2562-2685`).
- Flecha de cadáver: chequeo cada 3 s; `C_DeathInfo.GetCorpseMapPosition` sobre el mapa donde murió
  (`Pointer.lua:3897-3990`, temporizador en `Startup`).
- Menú de ruta (clic derecho en la flecha) con el itinerario completo (`Pointer.lua:3426-3860`).
- `/way` con formatos "zona x,y", "zona/piso x y", "x,y" y "from A to B" (`Pointer.lua:5913-5985`).
- Shift+clic en el mapa crea waypoint manual (`Pointer.lua:6500-6565`).

### 3.4 Waypaths (rutas de la guía)

- `ZGV:ShowWaypoints()` (`Waypoints.lua:13-300`): si el paso no trae `waypath`, **improvisa** uno con los `goto`
  consecutivos (`:63-101`); muestra conjuntos `path` (lineal) o `farm` (bucle) vía `Pointer:ShowSet` y apunta la flecha.
- Modos de seguimiento `follow`: `smart`, `loose`, `smart2/3`, `smartbounce`, `bounce`, `route`, `strict`
  (`Pointer.lua:2687-2700`, `:4110-4616`). Temporizador de 0,2 s re-evalúa el "siguiente" punto.

### 3.5 Router de viaje (LibRover)

- **Algoritmo**: Dijkstra uniforme (sin heurística A*): se extrae el nodo de menor `cost` del heap binario
  (`LR/NodeSetHeap.lua:20-60`), se cierra, y se relajan sus vecinos con `cost = current.cost + mycost`
  (`LR/LibRover-1.0.lua:3100-3940`, extracción en `:3108`, relajación en `:3792-3830`). Termina al cerrar un nodo `end`.
  Se ejecuta en una **corrutina** con presupuesto de ms por frame (`:2626-2786`, `:3039-3098`, `:4417-4560`); en combate
  baja a 1 ms/frame (`:4462`). Resultado con coste ≥ `COST_FAILURE` se considera fallo (`:4557`).
- **Grafo**: nodos tipados (`start`, `end`, `taxi`, `border`, `portal`, `ship`, `zeppelin`, `inn`, `misc`, `temp`, `road`)
  indexados por mapa y continente (`:143`, `AddNode :555-636`). Enlaces `{mode, cost, dist, cond, title_atob, ...}`.
- **Enlazado automático** al añadir nodo: con todos los del mismo continente, `fly` si `CanFlyTo`, si no `walk` si
  `CanWalkTo` (`LR/Node.lua:135-238`). `CanWalkTo` exige mismo mapa, misma región o "green border"; `CanFlyTo`
  aplica reglas de zonas no volables, interiores y regiones (`LR/Node.lua:413-607`).
- **Caché horneada** de vecindad por facción, versionada (`Data-Forever/LibRoverCache_ally.lua`: claves
  `'Azeroth walk'`, `'neither'`, `count=292`, `version=27`) consumida en `ProcessBakedNeighbourCache` (`:1896-1923`).
- **Modelo de coste** (`:150-175`, `:3410-3780`): tiempo real (dist/velocidad, horarios de taxi, barco 240 s, tranvía 300 s,
  portal 10 s, objeto 30 s, montar 2 s) y luego penalizaciones (caminar ×1.2, zonas hostiles, comodidad, cambios de modo,
  portales +500 si `avoid_portals`, taxis desconocidos +500 o fallo, nodos con requisitos de reputación/misión/clase → fallo,
  atravesar instancias → fallo).
- **Viaje rápido inicial** (`SetupInitialQuickTravel`, `:2138-2370`): piedra de hogar (destino = posada que coincide con
  `GetBindLocation()`), objetos y hechizos (`LRF/data_items.lua`), con coste = coste base + cooldown restante.
- **Recalculo** (`:4560-4740`, eventos `:5041-5170`): cada 30 s si el jugador se movió >50 yd, en cambios de zona,
  `NEW_WMO_CHUNK`, vehículos, aprendizaje de hechizos/logros; en taxi fuerza el destino del vuelo; "BoatLock" congela
  durante trayectos en barco (`:2552-2625`).
- **Itinerario**: reconstrucción hacia atrás por `parent` (`:3966-3980`), luego texto por **plantillas contextuales**
  `modo_tipo__modoSiguiente_tipoSiguiente` con comodines (`LR/data_common.lua:32` en adelante; matcheo en
  `LR/LibRover-1.0.lua:4075-4105`), y poda de "ya estoy encima" y "horquillas" (`:4160-4360`).
- **Destino imposible** por nivel/continente (`:2437-2550`).

### 3.6 Taxis (LibTaxi)

- Datos estáticos: `taxipoints[continente][zona] = {name, faction, npc, npcid, x, y}` (65 en Forever, `LTF/data.lua:1-210`) y
  `flightcost[continente] = {nodeID, name, neighbors{[nodeID]=segundos}}` (`LTF/data.lua:214` en adelante).
- Conocimiento: `db.char.taxis[nodeID]=true|false`; marcado por nombre/nodeID, misiones, operador (`LT/LibTaxi-1.0.lua:611-650`).
- Aprendizaje: `TAXIMAP_OPENED` → escaneo del mapa (`C_TaxiMap.GetAllTaxiNodes`, `NumTaxiNodes`, `TaxiNodeGetType`),
  `UI_INFO_MESSAGE == ERR_NEWTAXIPATH` y toast `FlightpointDiscovered` → `LearnCurrentTaxi` + recalculo (`LT/LibTaxi-1.0.lua:390-420`).
- Tiempos de vuelo **medidos** al aterrizar y guardados por build en `db.global.taxitimes[build]["dep_arr"]` (`:285-350`, `:177-180`).
- Estimación cuando falta tiempo: `dist × 1.2 / (7 × 4.5)` (`:240-250`).
- Taxis iniciales por raza (`Code-Forever/InitialFlightPaths.lua:5-45`).

### 3.7 Foglight y POI

- Foglight: data provider sobre `WorldMapFrame` con un pin único que dibuja *tiles* de textura para las áreas **no**
  exploradas; descarta las que `C_MapExplorationInfo.GetExploredMapTextures` ya reporta (`Foglight.lua:141-228`).
  Datos: `data[uiMapID] = { { {fileDataID,...}, ancho, alto, offsetX, offsetY [, phase] }, ... }` (`Data-Forever/Foglight.lua`).
  ⚠ Defecto: elimina elementos de la tabla fuente iterando con `pairs` (`Foglight.lua:165-169`), muta los datos.
- POI: conjuntos de puntos `{type, name, spot="Zona/piso x,y", quest|achieve[, achievecriteria], condition, item, currency}`
  (`Guides-Forever/Poi/*`), validez por opciones/condición/completado (`Poi.lua:121-167`), data providers para mapa y zona actual
  (`Poi.lua:469-642`), POI activo persistido en `db.char.activepoi` (`Poi.lua:338-385`).

### 3.8 Integración con guías

- Goal `goto` (`Goal.lua:2633-2725`): parámetros mapa (hasta 3 alternativos), x, y, `dist` (defecto 3 yd, `:2631`;
  negativo = "salir de la zona"), `@puntoNombrado`, título; modo `zone/notzone` por subzona. Se completa por distancia
  (`HBD:GetZoneDistance`), no en taxi, y nunca dentro de mapas de mazmorra sin coordenadas.
- `Goal:IsInlineTravel` / acciones de viaje `goto`, `fly`, `hearth` (`Goal.lua:4800`, `:5159`), `fpath` (`:2796`),
  `home` (`:2327`), `zombiewalk` (`:3084`).

## 4. Requisitos funcionales

### 4.1 Mapas y coordenadas

- **RF-30-01 · Servicio de mapas.** `AR.Map` envuelve `C_Map` con caché: info de mapa, tipo, padre, hijos, nombre
  localizado, continente (subiendo hasta Continent/Dungeon/Orphan), alias de mapas con fases, y mapas "virtuales" de
  instancia sin coordenadas definidos en datos.
- **RF-30-02 · Rectángulos de mundo.** Para cada uiMapID navegable se dispone de `{instanceID, izquierda, arriba, ancho, alto}`
  en yardas, calculado en runtime con `C_Map.GetWorldPosFromMapPos` en (0,0) y (1,1), con tabla de correcciones manuales
  en datos. Sin dependencia obligatoria de HereBeDragons (ver §7, decisión D-1).
- **RF-30-03 · Distancia, vector y ángulo.** Funciones de distancia (opcionalmente al cuadrado), delta (dx, dy) y rumbo
  entre dos puntos `(mapa,x,y)`; devuelven `nil` + motivo si están en distinto `instanceID`. Traducción de coordenadas
  entre mapas del mismo continente.
- **RF-30-04 · Posición del jugador robusta.** Devuelve `(x, y, mapa, origen)` con cadena de *fallbacks*:
  `GetPlayerMapPosition` → `UnitPosition` traducido → remapeo por rectángulos de mundo (entradas de mazmorra) →
  "mapa sin coordenadas" (instancia). Todo valor obtenido se protege con el guardián de *secret values* de `AR.Api`.

### 4.2 Waypoints y flecha

- **RF-30-05 · Gestor de waypoints.** Alta/baja/limpieza por tipo de waypoints con *pool* de marcadores. Tipos:
  `goal` (de la guía), `manual`, `route` (nodo de ruta), `path`, `farm`, `corpse`, `poi`. Prioridades: `corpse` > `manual` > `route` > `goal`.
  Conjuntos (*sets*) con nombre (`path`, `farm`, `route`) que agrupan puntos ordenados y su modo de seguimiento.
- **RF-30-06 · Waypoints manuales.** Comando `/way` (formatos: `zona x,y`, `zona x y`, `x,y` sobre mapa actual, `from A to B`),
  Shift+clic en el mapa del mundo, borrado individual/total, y persistencia por personaje.
- **RF-30-07 · Pin nativo de Blizzard (opcional).** Si la opción está activa, el destino final se replica con
  `C_Map.SetUserWaypoint`; **nunca** se llama `C_SuperTrack.SetSuperTrackedUserWaypoint`. Al limpiar, `C_Map.ClearUserWaypoint`.
- **RF-30-08 · Flecha direccional.** Rumbo relativo = rumbo al objetivo − orientación del jugador; distancia en yardas o metros;
  título del paso; color por precisión angular o por cercanía; refresco ≤ 30 Hz.
- **RF-30-09 · ETA y velocidad.** ETA por media móvil de velocidad real; si hay pocas muestras, velocidad máxima esperada
  según la montura/zona; formato `m:ss`.
- **RF-30-10 · Estados de flecha.** `arrived` (dentro de radio, con condiciones de zona/subzona/interior del nodo),
  `waiting` (router calculando, con progreso), `error` (sin ruta / destino imposible con motivo),
  `upstairs/downstairs` (distinto piso), `ship`/`taxi` (viaje involuntario), `far` (otro continente: muestra "Zona, Continente"),
  `unknown` (posición desconocida / mapa abierto), `ghost` (cadáver), `hidden` (opciones/combate/pet battle).
- **RF-30-11 · Skins de flecha.** Registro de skins con: sprite-sheet de N frames de rotación (espejado opcional),
  textura especular opcional, hoja de iconos especiales indexada por nombre, paleta de 3 colores. Al menos 1 skin propio en v1.
- **RF-30-12 · Botón de acción en flecha.** Cuando el paso de ruta requiere usar piedra de hogar, objeto, juguete o hechizo de
  teletransporte, la flecha muestra el icono con cooldown y es un botón *secure* que el jugador pulsa. Los atributos solo
  se escriben fuera de combate; en combate se mantiene el último estado y se aplica al salir (`PLAYER_REGEN_ENABLED`).
- **RF-30-13 · Flecha de cadáver.** Al morir se guarda el mapa; al ser fantasma se apunta a `C_DeathInfo.GetCorpseMapPosition`
  con prioridad máxima; se retira al resucitar. Excluido en campos de batalla/arenas.
- **RF-30-14 · Avisos.** Sonido opcional al llegar y al desviarse (por FileDataID / `SOUNDKIT`, no por ruta de archivo).

### 4.3 Pines y capas de mapa

- **RF-30-15 · Pines de mapa del mundo.** Data provider propio (`MapCanvasDataProviderMixin`) con plantilla de pin propia:
  iconos por tipo, tooltip (título, distancia, paso), clic izquierdo = apuntar flecha, clic derecho = menú (borrar, etc.).
- **RF-30-16 · Pines de minimapa.** Iconos posicionados por coordenada mundo relativa al jugador, con variante "en el borde"
  cuando el punto queda fuera del radio, rotación del minimapa respetada, sin capturar ratón por defecto.
- **RF-30-17 · Líneas y hormigas.** Dibujo de la ruta/waypath como segmentos y puntos animados (rectos o curvos Catmull-Rom),
  con icono de hormiga por modo (a pie, vuelo, taxi, barco, portal), en mapa del mundo y minimapa.
- **RF-30-18 · Resaltado en mapa de vuelo.** Al abrir el mapa de taxis, si la ruta activa incluye un vuelo, marcar visualmente
  el nodo destino (marcador + zoom opcional). Sin tomar el taxi en nombre del jugador.
- **RF-30-19 · Foglight.** Capa conmutable que dibuja las texturas de áreas no exploradas de la zona visible, excluyendo las ya
  exploradas según `C_MapExplorationInfo.GetExploredMapTextures`, sin mutar los datos fuente.
- **RF-30-20 · POIs.** Carga de conjuntos de POI (raros, tesoros, otros), filtros por tipo y modo, validez por condición y por
  misión/logro completado, pines en mapa del mundo y zona actual, "POI activo" que genera un mini-paso de guía y persiste.

### 4.4 Router de viaje

- **RF-30-21 · Modelo de grafo y carga de datos.** Nodos tipados con mapa, coordenada, radio, facción, condiciones y metadatos;
  enlaces dirigidos con modo y coste opcional. Fuentes: taxis, fronteras, transportes (portales, barcos, zepelines, tranvía),
  posadas, mazmorras, regiones avanzadas, objetos/hechizos. Los datos se escriben en un **DSL de nodos** (§6.4) y se compilan
  al iniciar de forma incremental (time-sliced) o desde una caché horneada.
- **RF-30-22 · Enlazado automático.** Para pares del mismo continente: `fly` si ambos admiten vuelo y el jugador puede volar,
  si no `walk` si comparten mapa, región o *green border*. Regiones `dark` solo admiten enlaces explícitos (penalización
  "barro" para inicio ×10 y fin ×100). Fronteras de tierra se ignoran en vuelo. Muros opcionales bloquean segmentos.
- **RF-30-23 · Caché de vecindad horneada.** Resultado del enlazado estático serializado por facción y versión de datos;
  si la versión no coincide, se recalcula en el arranque. Herramienta dev para regenerarla.
- **RF-30-24 · Búsqueda de caminos.** Dijkstra con heap binario indexado, corrutina con presupuesto de ms/frame configurable
  (lento/medio/rápido), reducido en combate, soporte de **múltiples destinos** (el más barato gana), reintentos si la
  posición inicial es desconocida, aborto y re-encolado. Fallo si coste ≥ umbral de fallo o no se alcanza ningún destino.
- **RF-30-25 · Modelo de coste.** Coste = tiempo estimado de viaje (s) × modificadores (§6.5). Configurable: preferir taxi,
  comodidad (0–1), usar piedra de hogar, objetos, hechizos, evitar portales, evitar zonas de alto nivel.
- **RF-30-26 · Viaje rápido.** En el nodo inicio se añaden enlaces de teletransporte: piedra de hogar → posada vinculada
  (`GetBindLocation` ↔ dataset de posadas), objetos/juguetes y hechizos de clase (con requisitos: objeto en bolsa y usable,
  hechizo conocido, condición, reagente p. ej. *Rune of Teleportation*), coste = base + cooldown restante.
- **RF-30-27 · Conocimiento de taxis.** Estado por nodo `conocido / desconocido / quizá`; fuentes: taxis iniciales por raza,
  escaneo al abrir mapa de vuelo, mensaje "nuevo camino de vuelo", toast de descubrimiento. Persistencia por personaje.
  Regla: nunca **aterrizar** en un taxi desconocido; sobrevolarlo está permitido salvo que los datos lo prohíban.
- **RF-30-28 · Tiempos de vuelo.** Tabla estática de tiempos entre nodos directos + medición real al aterrizar
  (persistencia global por build) + estimación por distancia si falta.
- **RF-30-29 · Itinerario.** Del camino se generan pasos con: punto (mapa,x,y), radio, modo de llegada, tipo de nodo,
  texto localizado por plantillas contextuales, icono de acción, "noskip" (paradas obligatorias: taxi, portal, barco, destino).
  Poda de puntos donde el jugador ya está y de "horquillas" con ángulo agudo.
- **RF-30-30 · Recalculo.** Re-encolar ruta silenciosa: movimiento > 50 yd en ventana de 30 s (1 s si se aleja del objetivo),
  `ZONE_CHANGED*`, `NEW_WMO_CHUNK`, `LOADING_SCREEN_DISABLED`, vehículos, aprendizaje de taxi/hechizo, cambio de paso.
  En taxi: el siguiente nodo forzado es el destino del vuelo. En barco: congelación (*BoatLock*) hasta cambio de zona.
- **RF-30-31 · Destino imposible y requisitos.** Antes de buscar: rechazo rápido por nivel/continente/facción con mensaje.
  Durante la búsqueda: nodos con requisito de reputación, misión, clase, nivel o condición fallida cuestan "fallo".
- **RF-30-32 · Menú de ruta.** Lista desplegable desde la flecha con todos los pasos, ETA total y opciones rápidas
  (preferir taxi, no usar hogar, recalcular).

### 4.5 Integración y herramientas

- **RF-30-33 · Proveedor de navegación para el motor de guías.** API para que SPEC-20 publique los objetivos navegables del paso
  actual (goals `goto` y similares, waypaths con modo `follow`), y para consultar "¿está el jugador en el goal?" con la misma
  métrica de distancia. Improvisación de waypath con `goto` consecutivos. Ver §5.6.
- **RF-30-34 · Herramientas de desarrollo.** Comandos `/ar nav ...`: volcar nodos de una zona, ruta "from A to B",
  explicar costes de una ruta, mostrar todos los nodos/regiones en el mapa, banear nodo/enlace, hornear caché, escanear taxis
  y exportar tiempos/nodos nuevos, batería de tests de rutas con resultado esperado.
- **RF-30-35 · Preview de mapa de instancia (v2).** Ventana propia que muestra el mapa del objetivo en instancias sin coordenadas.
  No reutiliza ni oculta elementos del `WorldMapFrame`.

## 4bis. Requisitos no funcionales

| ID | Requisito | Medida / verificación |
|---|---|---|
| RNF-30-01 · CPU por frame | El bucle de flecha, pines de minimapa y hormigas no superan en conjunto 1 ms/frame (p95) fuera de combate; refresco de flecha ≤ 30 Hz y re-evaluación de waypaths ≤ 5 Hz. | `debugprofilestop` en modo dev; ver CA-30-10 |
| RNF-30-02 · Presupuesto del router | El cálculo de rutas se ejecuta en corrutina con presupuesto configurable (lento 1 ms, medio 15 ms, rápido 50 ms por frame, por defecto medio) y **≤ 1 ms/frame en combate** o en recalculo silencioso; una ruta típica intracontinental se resuelve en < 1 s de reloj. Ningún frame supera 20 ms por causa del router. | CA-30-10 |
| RNF-30-03 · Arranque | La inicialización del router (compilar datos, enlazar, aplicar caché) cuesta < 1,5 s acumulados de CPU repartidos en frames, sin bloquear el login; la flecha muestra progreso mientras tanto. | CA-30-18 |
| RNF-30-04 · Memoria | Huella de navegación (grafo + caché + taxis + skins cargadas) < 3 MB de memoria Lua tras el arranque; los campos temporales de búsqueda se limpian tras cada ruta (sin crecimiento entre búsquedas, medido con `collectgarbage("count")` tras 50 rutas). Texturas de skin ≤ 1 MB por skin. | Prueba dev de 50 rutas |
| RNF-30-05 · Carga bajo demanda | Solo se cargan los datos de la facción del jugador; Foglight y POIs se cargan al abrir el mapa por primera vez o al activar la opción; la caché horneada de la facción contraria nunca se procesa. | Inspección de memoria y orden de carga |
| RNF-30-06 · Seguridad ante secret values y acciones protegidas | Todo valor de unidad/movimiento (`GetUnitSpeed`, `UnitPosition`, `GetPlayerFacing`) pasa por `AR.Api.IsSecret` antes de operar; ningún flujo llama APIs protegidas (`C_SuperTrack.*` de escritura, gossip, taxi) ni escribe atributos secure en combate. Cero "Interface action failed" en 30 min de uso con ruta activa. | CA-30-04 |
| RNF-30-07 · Robustez | Ante datos faltantes (taxi sin tiempo, mapa sin rectángulo, posición desconocida) el sistema degrada a estimación o línea recta, nunca lanza error Lua; los errores del router se capturan y se muestran como estado `error` de la flecha. | Batería de tests con datos podados |
| RNF-30-08 · Localización | Todo texto visible (estados de flecha, itinerario, plantillas D18, menús) sale de la tabla i18n de SPEC-10; claves de datos en inglés (nombres de zona) y nombres mostrados vía `C_Map`/APIs localizadas; distancia en yardas o metros según opción. | Revisión con cliente esES/enUS |
| RNF-30-09 · Testabilidad | Funciones puras (distancia, rumbo, coste, poda, plantillas, Dijkstra sobre grafo sintético) separadas de frames y eventos, ejecutables fuera del cliente con stubs de `C_Map`; batería de rutas A→B por facción con resultado esperado ejecutable en cliente. | CA-30-17 |
| RNF-30-10 · Compatibilidad de plataforma | Toda API se accede por `AR.Api` con *probe* de existencia (`C_EventUtils.IsEventValid` para eventos); sin Ace3 ni HereBeDragons obligatorio; sin tocar frames ni mixins de Blizzard salvo vía data providers/pins públicos. | Smoke test por build |

## 5. Diseño

### 5.1 Componentes

| Componente | Namespace | Responsabilidad | Equivalente Zygor |
|---|---|---|---|
| Servicio de mapas | `AR.Map` | Caché `C_Map`, continente, rectángulos de mundo, distancia/ángulo/traducción, posición jugador | `MapCoords.lua` + HBD |
| Gestor de waypoints | `AR.Waypoints` | Pool de marcadores, tipos, sets, prioridades, persistencia manual, `/way` | `Pointer.lua` 600-1000, 5420-5560, 5913-6005 |
| Flecha | `AR.Arrow` | Frame, bucle de 30 Hz, estados, ETA, botón de acción, sonido | `Pointer.lua` 1440-1600, 2420-3400 |
| Skins de flecha | `AR.ArrowSkins` | Registro y render de sprite-sheets | `Arrows/` |
| Capa de pines | `AR.MapPins` | Data provider de mapa, pines de minimapa, líneas, hormigas | `Pointer.lua` 1050-1440, 2013-2420, 4725-5420, 6089-6280 |
| Seguimiento de waypaths | `AR.PathFollow` | Siguiente punto según `follow`, avance al llegar | `Pointer.lua` 4072-4616 |
| Cadáver | `AR.Corpse` | Detección muerte/fantasma, waypoint `corpse` | `Pointer.lua` 3897-3990 |
| Router | `AR.Travel` | Grafo, compilación de datos, Dijkstra, coste, itinerario, recalculo | LibRover |
| Taxis | `AR.Taxi` | Datos de taxi, conocimiento, tiempos, eventos de mapa de vuelo | LibTaxi + InitialFlightPaths |
| Foglight | `AR.Foglight` | Overlay de no explorado | `Foglight.lua` |
| POI | `AR.Poi` | Conjuntos de POI, filtros, providers, POI activo | `Poi.lua` |
| Puente de guía | `AR.NavBridge` | Contrato con SPEC-20 (goals→waypoints, completado por distancia) | `Waypoints.lua`, `Goal.lua` goto |

Dependencias internas: `Map` ← todos; `Travel` ← `Taxi`; `Waypoints` ← `Travel` (rutas) y `NavBridge`; `Arrow`/`MapPins` ← `Waypoints`.
Comunicación por el bus de mensajes de SPEC-10 (sin llamadas cruzadas a frames).

### 5.2 Flujo principal: del paso de guía a la flecha

1. SPEC-20 emite `AR_STEP_CHANGED` / `AR_GOAL_VISIBILITY_CHANGED`.
2. `NavBridge` construye la lista de objetivos navegables del paso (goals con coordenadas visibles; waypath explícito o
   improvisado con `goto` consecutivos si hay ≥ 2) y llama a `Waypoints:SetGoalTargets(...)`.
3. `Waypoints` elige el **destino** (primer goal completable o el elegido por el usuario) y, si el router está activo,
   llama a `Travel:FindPath(start=jugador, end=destino, opciones)`; si no, apunta la flecha en línea recta.
4. Mientras calcula: `Arrow` en estado `waiting` con progreso.
5. `Travel` devuelve `success(itinerario)` / `failure(motivo)`; `Waypoints` crea el set `route` (punto 1 = jugador, oculto)
   y apunta la flecha al punto 2.
6. Al llegar a un punto de `route` (radio y condiciones) sin `noskip`, avanza al siguiente y pide recalculo silencioso.
   Con `noskip` espera la acción (subir al taxi, cruzar portal); el recalculo posterior lo resuelve.
7. Al alcanzar el destino final: estado `arrived`; SPEC-20 completa el goal `goto` por su propia evaluación (misma métrica de `AR.Map`).

### 5.3 Flujo del router

1. **Arranque** (tras `PLAYER_LOGIN`, time-sliced ≤ N ms/frame): cargar datasets → compilar DSL → crear nodos de taxi
   (facción propia) → enlazar taxis con sus tiempos → aplicar caché de vecindad (o enlazar en vivo) → viajes rápidos.
   La flecha muestra "Inicializando sistema de viaje… X %".
2. **Consulta**: validar inicio/fin → `IsDestinationImpossible` → crear nodos `start`/`end` temporales y enlazarlos →
   añadir enlaces de viaje rápido y (si en taxi) enlace forzado al destino del vuelo → limpiar campos temporales →
   Dijkstra en corrutina.
3. **Resultado**: reconstrucción de camino → marcado de tramos de taxi (destino real del vuelo) → texto por plantillas →
   poda → entrega al manejador.
4. **Recalculo** según RF-30-30, con prioridad baja (`quiet`) y presupuesto reducido.

### 5.4 Eventos WoW utilizados

| Evento | Componente | Uso |
|---|---|---|
| `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD` | Map, Travel, Taxi | Inicialización, posición |
| `ZONE_CHANGED`, `ZONE_CHANGED_INDOORS`, `ZONE_CHANGED_NEW_AREA`, `NEW_WMO_CHUNK` | Travel, Waypoints | Recalculo, liberar BoatLock, refresco de waypaths |
| `LOADING_SCREEN_DISABLED` | Travel | Fin de BoatLock por carga |
| `UNIT_ENTERING_VEHICLE`, `UNIT_ENTERED_VEHICLE`, `UNIT_EXITED_VEHICLE` | Travel | Recalculo |
| `PLAYER_CONTROL_LOST/GAINED` o `UNIT_FLAGS` (player) | Taxi, Travel | Detección de inicio/fin de vuelo (`UnitOnTaxi`) |
| `TAXIMAP_OPENED`, `TAXIMAP_CLOSED` | Taxi, MapPins | Escaneo de nodos, resaltado de destino |
| `UI_INFO_MESSAGE` (`ERR_NEWTAXIPATH`), `UI_ERROR_MESSAGE` (`ERR_TAXINOPATHS`) | Taxi | Aprendizaje / corrección |
| `LEARNED_SPELL_IN_SKILL_LINE` (o equivalente disponible), `SPELLS_CHANGED` | Travel | Velocidades, hechizos de teletransporte |
| `BAG_UPDATE_DELAYED`, `SPELL_UPDATE_COOLDOWN`, `BAG_UPDATE_COOLDOWN` | Travel, Arrow | Disponibilidad/cooldown de objetos de viaje |
| `HEARTHSTONE_BOUND` | Travel | Posada vinculada |
| `PLAYER_DEAD`, `PLAYER_ALIVE`, `PLAYER_UNGHOST`, `CORPSE_POSITION_UPDATE` | Corpse | Flecha de cadáver |
| `PLAYER_REGEN_DISABLED/ENABLED` | Arrow, Travel | Bloqueo de atributos secure; presupuesto de cálculo |
| `MAP_EXPLORATION_UPDATED` | Foglight | Refresco de overlays |
| `QUEST_TURNED_IN`, `ACHIEVEMENT_EARNED`, `QUEST_LOG_UPDATE` | Poi, Travel | Validez de POI y nodos condicionados |
| `ITEM_DATA_LOAD_RESULT`, `SPELL_DATA_LOAD_RESULT` | Arrow, Travel | Nombres/iconos asíncronos |

Antes de registrar cualquier evento se comprueba con `C_EventUtils.IsEventValid` (patrón ya usado por Zygor en
`LT/LibTaxi-1.0.lua:148-149`). Un solo frame de eventos por módulo con tabla de handlers (00-plataforma §4.5).

### 5.5 Interfaces públicas (pseudo-firmas)

| Módulo | Pseudo-firma | Descripción |
|---|---|---|
| `AR.Map` | `GetInfo(mapID) → MapInfo?` | Info cacheada con tipo/padre corregidos |
| | `GetContinent(mapID) → contID, kind` | `kind` ∈ continent, dungeon, orphan, unknown |
| | `GetPlayerPosition() → x, y, mapID, source` | `source` ∈ map, world, remap, virtual, none |
| | `Distance(m1,x1,y1,m2,x2,y2[,squared]) → dist?, dx, dy, err` | Yardas; `nil` si distinto instanceID |
| | `Bearing(m1,x1,y1,m2,x2,y2) → rad?, dist?` | Rumbo absoluto [0,2π) |
| | `Translate(m1,x,y,m2) → x2?, y2?` | Entre mapas del mismo continente |
| | `ParseLocation(text) → mapID, x, y, err` | "Zona/piso x,y" usado por DSL, `/way` y POIs |
| `AR.Waypoints` | `Add(mapID,x,y,opts) → Waypoint` | `opts`: type, title, icon, radius, noskip, findpath, onArrive |
| | `Remove(wp \| type)`, `Clear(type?)` | |
| | `ShowSet(name, points, follow, loop)` / `ClearSet(name)` | Sets `path`, `farm`, `route` |
| | `SetDestination(wp)` | Destino de la flecha y del router |
| | `GetActive() → Waypoint?` | Punto que muestra la flecha |
| `AR.Arrow` | `SetSkin(id)`, `SetState(state, payload)` | Estados de RF-30-10 |
| | `SetActionButton(kind, id)` | kind ∈ item, toy, spell; diferido fuera de combate |
| `AR.Travel` | `FindPath(from, to \| ends[], opts, handler) → requestID` | `handler(state, itinerary \| reason \| progress)` |
| | `Abort(reason)`, `Recalculate(quiet)` | |
| | `IsReady() → bool, progress` | |
| | `Explain(requestID) → table` | Desglose de costes (dev) |
| `AR.Taxi` | `IsKnown(nodeID) → true\|false\|nil` | nil = "quizá" |
| | `GetTripTime(fromID, toID) → secs, precise` | |
| | `GetNodes(continent) → TaxiNode[]` | |
| `AR.Foglight` | `SetEnabled(bool)` | |
| `AR.Poi` | `RegisterSet(name, points)`, `SetActive(ident)` | |
| `AR.NavBridge` | `PublishStepTargets(step)` | Llamado por SPEC-20 |
| | `IsAtGoal(goal) → bool, dist` | Métrica única para `goto` |

### 5.6 Contrato con el motor de guías (SPEC-20 / SPEC-21)

| Elemento del DSL | Responsable de parseo | Lo que recibe navegación |
|---|---|---|
| `goto Zona x,y [radio] ["título"]` | SPEC-21 | `{mapID, x, y, dist, title, alt maps[]}` |
| `goto @nombre` | SPEC-21 | Punto con nombre resuelto contra `Travel` (nodo con `id`) |
| `goto zone X` / `notzone X` | SPEC-21 | Sin coordenadas; completado por subzona (SPEC-20) |
| `path` / waypath (`follow`, `loop`, `ants`) | SPEC-21 | Set `path` o `farm` |
| `fpath` (aprender taxi) | SPEC-20 | Navega al NPC; `Taxi` informa aprendizaje |
| `hearth Posada` / `home Posada` | SPEC-20 | Destino = posada; botón de acción de piedra de hogar |
| `fly Destino` (instrucción de taxi) | SPEC-20 | Waypoint al maestro de vuelo + resaltado de destino |

Reglas: un `goto` no se completa estando en taxi; con `dist` negativo se completa al **salir** del mapa; en mapas sin
coordenadas (mazmorra) se considera no posicionable. Las coordenadas de guía se escriben en porcentaje (0–100) y
`AR.Map` las normaliza a 0–1.

## 6. Modelo de datos

### 6.1 Waypoint (runtime)

| Campo | Tipo | Descripción |
|---|---|---|
| `m`, `x`, `y` | int, num 0–1 | Ubicación |
| `c` | int | Continente cacheado |
| `type` | enum | goal, manual, route, path, farm, corpse, poi |
| `title`, `arrowTitle` | string | Etiqueta de mapa / texto de flecha |
| `icon`, `antIcon`, `actionIcon` | ref | Iconos de pin, hormiga y acción (upstairs, etc.) |
| `radius` | num (yd) | Radio de llegada (defecto 8 suelo / 15 vuelo) |
| `noskip` | bool | No avanzar automáticamente |
| `set`, `index` | string, int | Pertenencia a set |
| `goal` | ref | Goal de la guía origen (si aplica) |
| `pathNode` | ref | Nodo del itinerario (si `route`) |
| `arrived` | bool | Estado de llegada |

### 6.2 Nodo de viaje

| Campo | Tipo | Descripción |
|---|---|---|
| `num` | int | Índice estable (clave de la caché horneada) |
| `type` | enum | start, end, taxi, border, portal, ship, zeppelin, tram, inn, misc, road, temp |
| `m`, `x`, `y`, `c` | int, num, num, int | Ubicación y continente |
| `radius` | num | Radio de llegada |
| `faction` | A/H/nil | Facción permitida |
| `region` | string | Región avanzada (beelining controlado) |
| `dark`, `nofly`, `onlyHardwire` | bool | Restricciones de enlazado |
| `cond` | expr | Condición (se compila con el motor de condiciones de SPEC-21) |
| `quest`, `factionID`+`standing`, `class`, `level` | req | Requisitos de acceso |
| `taxiNodeID`, `npcID`, `npc` | int, int, string | Datos de taxi/posada |
| `title`, `titleAtoB`, `titleBtoA` | string | Texto de acción |
| `links[]` | Link | Vecinos salientes |

### 6.3 Enlace

| Campo | Tipo | Descripción |
|---|---|---|
| `to` | ref nodo | Destino |
| `mode` | enum | walk, fly, taxi, ship, zeppelin, tram, portal, hearth, useitem, spell |
| `cost` | num (s)? | Tiempo explícito; si falta se deriva |
| `dist` | num (yd) | Cacheado |
| `penalty`, `mud`, `costmod` | num | Ajustes |
| `implicit` | bool | Creado por enlazado automático |
| `cond` | expr | Condición de uso |
| `title` | string | Texto de acción para este tramo |

### 6.4 DSL de nodos (formato de datos, no código)

Cada entrada es una línea con: `Ubicación [<attr:valor>…] [-to- | -x- Ubicación [<attr:valor>…]] [{clave:valor}…]`.
`-to-` = sentido único, `-x-` = doble sentido, `<…>` = atributos del nodo, `{…}` = atributos del enlace
(`mode`, `fac`, `cost`, `title_atob`, `title_btoa`, `cond`, `autotype`). `@+` encadena con el nodo anterior.
Evidencia del formato original: `LRF/data_transit.lua`, `LRF/data_borders.lua`, `LRF/data_dungeons.lua`, parser en
`LR/LibRover-1.0.lua:788-960`. AzerothRoute reutiliza la **idea** con gramática propia documentada en 03-guide-dsl
(sección "nodos de viaje"); las condiciones usan el mismo evaluador que las guías.

### 6.5 Modelo de coste (parámetros por defecto, a calibrar)

| Concepto | Valor | Origen Zygor |
|---|---|---|
| Caminar/volar | `dist / (velocidad_zona × 7 yd/s)` + 2 s al montar | `LR/LibRover-1.0.lua:3445-3470` |
| Taxi | Tiempo tabulado o medido; si falta `dist × 1.2 / (7 × 4.3)` | `:3408-3418` |
| Barco / zepelín | 240 s | `:3435-3444` |
| Tranvía | 300 s | `:3421-3423`, `:152` |
| Portal | 10 s (o coste explícito) | `:3432-3433`, `:151` |
| Piedra de hogar | 80 s + cooldown restante | `LRF/data_items.lua` |
| Otros objetos | 30 s (o explícito) + cooldown | `LRF/data_items.lua` |
| Penalización caminar | × 1.2 | `:165` |
| Comodidad (0–1) | caminar × (1+c), taxi × (1−0.5c), cambio de modo × (1+0.2·c·n) | `:3583-3614` |
| Preferir taxi | taxi × 0.5 | `:3616-3620` |
| Evitar portales | coste = base + 500 | `:3646-3649` |
| Taxi "quizá" conocido | +500 | `:175`, `:3655-3665` |
| Aterrizar en taxi desconocido / requisito no cumplido / >1 cruce de instancia | +`FALLO` (100 000) | `:3634-3642`, `:3709-3725` |
| Zona hostil (opción) | × 1 o × 5 (por nivel) | `:3555-3575` |
| Carretera | × 0.7 | `:3732-3735` |

### 6.6 Persistencia (SavedVariables, esquema propio de SPEC-10)

| Ámbito | Clave | Contenido |
|---|---|---|
| char | `nav.manualWaypoints[]` | `{m, x, y, title}` |
| char | `nav.corpseMap` | uiMapID donde murió |
| char | `nav.activePoi` | identificador de POI |
| char | `taxi.known[nodeID]` | `true/false` |
| char | `taxi.initialLoaded` | bool |
| global | `taxi.times[build]["from_to"]` | segundos medidos |
| global | `travel.bakedCacheVersion` | versión usada (diagnóstico) |
| profile | `nav.*` | opciones: router on/off, velocidad de cálculo, comodidad, preferir taxi, usar hogar/objetos/hechizos, evitar portales, skin, escala, colores, sonidos, Foglight, POIs, pin nativo |

## 7. Datos de navegación (datasets)

Todos los datasets son **datos propios** (no copiar los de Zygor; se reconstruyen por harvest en cliente Forever o desde
datos de cliente). Se cargan *lazy* por facción/continente cuando aplique. Volumen orientativo según Zygor Forever.

| # | Dataset | Esquema | Volumen ref. | Fuente para Forever |
|---|---|---|---|---|
| D1 | **Mapas navegables** | `uiMapID → {name, parent, mapType, continent, floor?, instanceID?}` | ~60 zonas + instancias | Runtime `C_Map.GetMapInfo`/`GetMapChildrenInfo` sobre continentes 1414/1415/947 y mapas Forever (p. ej. 2482, 2521, 2524, 2548, 2652, 2665 según `LRF/data.lua:13-25`); harvester dev exporta tabla congelada |
| D2 | **Nombre → uiMapID** | `name(enUS) → {[piso]=uiMapID, c?, instance?}` | ~90 | Derivado de D1; nombres en inglés como clave estable, localización por `C_Map` |
| D3 | **Rectángulos de mundo** | `uiMapID → {instance, left, top, width, height}` | = D1 | Runtime `C_Map.GetWorldPosFromMapPos` (0,0)/(1,1); tabla de correcciones manual |
| D4 | **Mapas virtuales de instancia** | `nombre → {id virtual, continente, instanceID}` | ~30 | Lista de mazmorras/raids (cruce con SPEC-40 Dungeons) + `GetInstanceInfo` |
| D5 | **Remapeo por rectángulo** | `mapaFuente → [{top,bottom,left,right (yardas mundo), target, cond?, offset?}]` | ~20 | Harvest dev en cliente (registrar `UnitPosition` en entradas de mazmorra) |
| D6 | **ZoneMeta** | `uiMapID → {flyable?, hostile?, levelHostile?, nofly?, routable?}` | ~60 | Curado manual; nivel por `C_Map.GetMapLevels` |
| D7 | **Green borders** | `[{zonaA, zonaB}]` | ~15 | Curado manual (zonas sin muros entre sí) |
| D8 | **Fronteras** | Nodo-par `A <radius> -x- B <radius> {title}` | ~50 | Harvest dev (grabar puntos de cruce caminando) + revisión |
| D9 | **Transportes** | Nodo-par con `{mode: portal|ship|zeppelin|tram, fac, cost, cond, títulos}` | ~30 | Curado: barcos/zepelines clásicos + transportes nuevos Forever (p. ej. aeronave Zephras Isle–Dalaran, `LRF/data_transit.lua`) |
| D10 | **Taxis** | `continente → zona → [{name, faction, npc, npcID, x, y, taxiNodeID, questKnown?}]` | ~65 | Runtime `C_TaxiMap.GetAllTaxiNodes(uiMapContinente)` (nodeID, nombre, posición) + harvester de NPC al abrir mapa de vuelo |
| D11 | **Conexiones y tiempos de taxi** | `nodeID → {neighbors = {[nodeID] = segundos}}` | ~65 nodos | Harvest: rutas directas al abrir mapa (`TaxiIsDirectFlight`/`GetNumRoutes`) + medición real de vuelos; agregación de `taxi.times` de testers |
| D12 | **Taxis iniciales por raza** | `raceFile → {taxiNodeID…}` | 8 razas (+ nuevas Forever) | Curado (verificar razas Forever) |
| D13 | **Posadas** | `zona → [{name, faction, npc, npcID, x, y}]` + nombre de `GetBindLocation` | ~57 | NPC DB (SPEC-40) filtrada por innkeepers; nombre de vínculo validado en cliente |
| D14 | **Objetos/hechizos de viaje** | `[{item|spell|toy, destination ("_HEARTH" o ubicación), mode, cost, cooldown, cond, maxLevel?}]` | ~9 | Curado; IDs verificados con `C_Item`/`C_Spell` en Forever (p. ej. piedra de hogar 6948, Astral Recall 556) |
| D15 | **Entradas de mazmorra** | Cadenas de nodos `@+` con `dark`, `autotype:portal_dungeon` | ~25 | Harvest dev + D4 |
| D16 | **Regiones avanzadas** | `{name, center+radius | minimapZone[, mapZone], nofly?, dark?, greenBorders?}` | ~10 | Curado |
| D17 | **Muros** | `mapa → [segmentos]` | 0 hoy | Opcional |
| D18 | **Plantillas de itinerario** | `[{patrón "modo_tipo__modo_tipo", texto con {node},{name},{next_name},{npc},{item},{spell},{map}}]` | ~40 | Redacción propia + localización (SPEC-10 i18n) |
| D19 | **Caché de vecindad horneada** | `{version, count, [clave modo]={[num]={[num]=1}}}` por facción | 292 nodos / ~1 000 enlaces | Generada por herramienta dev a partir de D8–D16 |
| D20 | **Foglight** | `uiMapID → [{fileDataIDs[], width, height, offsetX, offsetY, phase?}]` | 47 mapas | Harvest con personaje con mapas 100 % explorados (`C_MapExplorationInfo.GetExploredMapTextures`) o extracción de la tabla de overlays del cliente (WorldMapOverlay/Tile) de la build Forever |
| D21 | **POIs** | `set → [{type, name, spot, quest|achieve(+criteria), condition, item?, currency?, icon?}]` | Variable | Curado por contenido (SPEC-40 para IDs de quest) |
| D22 | **Skins de flecha** | `{sprW, sprH, imgW, imgH, frames, mirror, colores, texturas, iconos{name→{col,row,w,h}}}` | 1–2 | Arte propio |

Pipeline de datos: harvesters en un **modo dev** del addon que escriben en SavedVariables → script externo (fuera de alcance de
esta spec, ver 04-esquemas-datos) normaliza a archivos de datos versionados → el arranque valida versión e integra.

## 8. Restricciones Forever y riesgos

### 8.1 Comportamientos de Zygor **no portables** tal cual

| # | Comportamiento Zygor | Evidencia | Problema en Forever | Decisión AzerothRoute |
|---|---|---|---|---|
| F1 | Super-track del waypoint nativo | `Pointer.lua:1036-1040` | `C_SuperTrack.SetSuperTrackedUserWaypoint` es protegida → "Interface action failed" | Solo `C_Map.SetUserWaypoint` (RF-30-07) |
| F2 | Auto-gossip con nodo de ruta | `Pointer.lua:145-160` | Automatizar diálogo está prohibido | Eliminado; se resalta la opción en texto |
| F3 | Preview reutilizando `WorldMapFrame` (oculta botones, cambia escala/alpha) | `Code-Forever/PointerMap.lua:11-20, 44-140` | Contradice "skin and inform"; riesgo de taint | v2 con ventana propia (RF-30-35) |
| F4 | Override de `MapCanvasScrollControllerMixin:CreateZoomLevels` | `MapCoords.lua:1016-1019` | Modifica mixin de Blizzard | Excluido |
| F5 | Fork HBD con `mapData` parcheado a mano | `Pointer.lua` `Startup`, `Libs/HBDragons.lua:8-15` | Mantenimiento frágil; datos de retail | `AR.Map` propio sobre `C_Map` (D-1) |
| F6 | `GetUnitSpeed` secreto | `Pointer.lua:110-121` | Valores secretos lanzan error al operar | Guardián `AR.Api.IsSecret` + último valor válido |
| F7 | Sonidos por ruta de archivo | `Pointer.lua:2753, 2768` | Rutas pueden no existir; API moderna usa FileDataID | `PlaySound(SOUNDKIT…)` / FileDataID |
| F8 | APIs globales clásicas: `GetFactionInfoByID`, `IsQuestFlaggedCompleted` global, `GetPlayerMapPosition`, `GetGlyphSocketInfo` | `LR/LibRover-1.0.lua:49-55, 276-278, 3714`; glifos en `SetupInitialQuickTravel` | Pueden no existir en Forever (Mainline) | Solo `C_*` vía `AR.Api` con *probe* |
| F9 | API de taxi legacy (`NumTaxiNodes`, `TaxiNodeName`, `TaxiNodeGetType`, `GetNumRoutes`) | `LT/LibTaxi-1.0.lua:19-20` | **Supuesto**: existen en Mainline; verificar en build 1.60 | Probe; preferir `C_TaxiMap.GetAllTaxiNodes` |
| F10 | Contenido retail (guarnición, Vindicaar, dragonriding, Khaz Algar, housing, Shadowlands) | `LR/LibRover-1.0.lua:3082-3090, 5173-5190, 6225`; `LT/LibTaxi-1.0.lua:183-230` | Ruido y eventos inexistentes | No se porta |
| F11 | Foglight muta su tabla fuente | `Foglight.lua:165-169` | Tras abrir el mapa una vez se pierden overlays | Filtrar en copia |
| F12 | Datos Foglight con fileDataIDs de otra build | `Data-Forever/Foglight.lua` | Texturas Forever pueden diferir | Re-harvest (D20) |
| F13 | Mago: teletransportes con runa | `LRF/data_transit.lua:147` | Requiere reagente en bolsa | Condición de reagente en D14/D9 |

### 8.2 Riesgos

| Riesgo | Impacto | Prob. | Mitigación |
|---|---|---|---|
| `GetPlayerFacing`/`UnitPosition` restringidos o *secret* en instancias (**supuesto** por familia Midnight) | Alto (flecha ciega) | Media | Estado `unknown`; fallback a posición de mapa; probe en cada build |
| Coste de CPU del router en zonas densas | Medio | Media | Presupuesto ms/frame, combate 1 ms, caché horneada, límite de pasos |
| Datos de taxis/fronteras incompletos para zonas nuevas de Forever | Alto | Alta | Harvesters dev; el router tolera nodos faltantes (línea recta como último recurso) |
| Tiempos de taxi desconocidos | Bajo | Alta | Estimación + medición real persistida |
| Diferencias de nombres de `GetBindLocation` por idioma | Medio | Media | Mapear por posición del NPC (D13) además del nombre |
| Taint por tocar mapas de Blizzard (data providers, flight map) | Medio | Baja | Solo APIs de data provider/pin públicas; nunca escribir en frames de Blizzard |
| Atributos secure en combate | Medio | Media | Cola diferida a `PLAYER_REGEN_ENABLED` |
| Tamaño de sprites de flecha (Zygor ~1 MB por textura) | Bajo | Alta | Sprite-sheet propio más pequeño (p. ej. 512² con 72 frames de 5°) |

## 9. Criterios de aceptación

| ID | Criterio verificable |
|---|---|
| CA-30-01 | `AR.Map.Distance` entre dos puntos conocidos de Elwynn Forest difiere < 2 % de la distancia medida en juego (corriendo con velocidad conocida). |
| CA-30-02 | `Distance` entre Kalimdor y Reinos del Este devuelve `nil` con motivo "distinto continente". |
| CA-30-03 | `/way Elwynn Forest 42,65` crea un waypoint manual, la flecha apunta y queda tras `/reload`. |
| CA-30-04 | Con la opción de pin nativo activa, el pin de Blizzard aparece y **no** se registra ningún "Interface action failed" en 30 min de uso. |
| CA-30-05 | Girando 360° en el sitio, la flecha recorre todos los frames sin saltos > 1 frame de skin. |
| CA-30-06 | Al entrar en el radio (8 yd a pie) la flecha cambia a `arrived` en ≤ 0,2 s. |
| CA-30-07 | Un personaje humano nivel 20 en Elwynn con destino Westfall (sin vuelo) obtiene ruta a pie o vía taxi conocido; si Sentinel Hill es desconocido nunca aterriza ahí. |
| CA-30-08 | Destino en otro continente produce itinerario con barco/zepelín/portal correcto para la facción y texto "Sube al barco hacia …". |
| CA-30-09 | Con piedra de hogar disponible y posada cerca del destino, la ruta empieza con "Usa la piedra de hogar" y el botón de la flecha la lanza al pulsarlo. Con cooldown activo el coste incluye el tiempo restante. |
| CA-30-10 | El cálculo nunca supera el presupuesto configurado por frame (medido con `debugprofilestop`, p95) y baja a ≤ 1 ms en combate. |
| CA-30-11 | Al aprender un taxi (mensaje de nuevo camino) la ruta se recalcula en ≤ 2 s y lo usa. |
| CA-30-12 | Tras volar entre dos taxis, el tiempo medido queda persistido y la siguiente estimación lo usa. |
| CA-30-13 | Al morir y liberar, la flecha apunta al cadáver; al resucitar vuelve al objetivo de la guía. |
| CA-30-14 | Foglight muestra áreas no exploradas en Durotar y, tras abrir/cerrar el mapa 3 veces, el número de overlays no cambia. |
| CA-30-15 | Un POI de tesoro con misión completada no se muestra. |
| CA-30-16 | Un paso con 3 `goto` sin waypath genera un set `path` y la flecha avanza al llegar a cada punto. |
| CA-30-17 | La batería de tests de rutas (≥ 20 casos A→B por facción) pasa al 100 % con la caché horneada y sin ella. |
| CA-30-18 | Arranque del router completo en < 1,5 s acumulados de CPU, repartidos sin frames > 20 ms. |

## 10. Dependencias

| Spec | Relación |
|---|---|
| 10-core | Bus de eventos/mensajes, timers, SavedVariables con migraciones, `AR.Api` (probes, `IsSecret`), i18n, comandos `/ar` |
| 20-guide-engine | Emite cambios de paso/goal; consume `NavBridge.IsAtGoal`; acciones `goto/fpath/hearth/home/fly/zombiewalk` |
| 21-parser | Parseo de `goto`, waypaths y del DSL de nodos; evaluador de condiciones compartido |
| 40-quest-system | NPC DB (posadas, maestros de vuelo), estado de misiones para nodos/POIs, lista de mazmorras |
| 51-professions-skills | Requisitos de ingeniería para objetos de teletransporte; skill de montar |
| 60-items-gear | Detección de objetos/juguetes de viaje en bolsas (uso compartido de inventario) |
| 70-ui-shell | Opciones de navegación, botón de minimapa (`ZygorMapIcon` equivalente), anclaje de la flecha, skins |
| 80-inventory-gold-actionbar | Coordinación con barra de acción (botones secure) |

## 11. Estimación por RF

Escala: **S** ≤ 2 d · **M** 3–5 d · **L** 6–10 d (días-persona, incluye pruebas y datos mínimos).

| RF | Título | Talla | Días |
|---|---|---|---|
| RF-30-01 | Servicio de mapas | M | 3 |
| RF-30-02 | Rectángulos de mundo | S | 2 |
| RF-30-03 | Distancia/ángulo/traducción | S | 2 |
| RF-30-04 | Posición del jugador robusta | M | 3 |
| RF-30-05 | Gestor de waypoints | M | 4 |
| RF-30-06 | Waypoints manuales y `/way` | S | 2 |
| RF-30-07 | Pin nativo opcional | S | 0,5 |
| RF-30-08 | Flecha direccional | M | 3 |
| RF-30-09 | ETA y velocidad | S | 1 |
| RF-30-10 | Estados de flecha | M | 3 |
| RF-30-11 | Skins de flecha (motor + 1 skin) | M | 4 |
| RF-30-12 | Botón de acción secure | M | 3 |
| RF-30-13 | Flecha de cadáver | S | 1 |
| RF-30-14 | Avisos sonoros | S | 0,5 |
| RF-30-15 | Pines mapa del mundo | M | 3 |
| RF-30-16 | Pines minimapa | M | 4 |
| RF-30-17 | Líneas y hormigas | M | 5 |
| RF-30-18 | Resaltado en mapa de vuelo | S | 2 |
| RF-30-19 | Foglight (motor) | S | 2 |
| RF-30-20 | POIs | M | 4 |
| RF-30-21 | Grafo + DSL de nodos + carga | L | 8 |
| RF-30-22 | Enlazado automático | L | 6 |
| RF-30-23 | Caché horneada | M | 3 |
| RF-30-24 | Dijkstra time-sliced | M | 5 |
| RF-30-25 | Modelo de coste | M | 4 |
| RF-30-26 | Viaje rápido | M | 3 |
| RF-30-27 | Conocimiento de taxis | M | 4 |
| RF-30-28 | Tiempos de vuelo | S | 2 |
| RF-30-29 | Itinerario y poda | L | 6 |
| RF-30-30 | Recalculo y BoatLock | M | 4 |
| RF-30-31 | Destino imposible y requisitos | S | 2 |
| RF-30-32 | Menú de ruta | S | 2 |
| RF-30-33 | NavBridge con guías | M | 4 |
| RF-30-34 | Herramientas dev + tests de rutas | L | 6 |
| RF-30-35 | Preview de instancia (v2) | M | 4 |
| — | **Datos** D1–D22 (harvest + curado, 2 facciones) | L | 15 |
| | **Total v1 (sin RF-30-35)** | | **≈ 138,5** |

## 12. Preguntas abiertas

1. **D-1 · ¿HereBeDragons-2.0 upstream o `AR.Map` propio?** Propuesta: propio sobre `C_Map.GetWorldPosFromMapPos` (sin libs en v1); HBD solo si el cálculo de minimapa resulta costoso. Afecta a 02-arquitectura.
2. ¿`GetPlayerFacing` y `UnitPosition` devuelven valores utilizables (no secretos, no `nil`) en mazmorras de Forever? Requiere prueba en cliente.
3. ¿Siguen existiendo las APIs legacy de taxi (`NumTaxiNodes`, `TaxiNodeGetType`, `GetNumRoutes`, `TaxiIsDirectFlight`) en la build 1.60.x? ¿El mapa de vuelo es `TaxiFrame` o `FlightMapFrame` en Forever?
4. ¿Hay vuelo con montura en alguna zona de Forever (afecta a `CanFlyTo` y a la caché horneada "fly")? Zygor Forever solo hornea `walk` (`LibRoverCache_ally.lua`).
5. ¿Qué transportes nuevos tiene Forever (aeronaves, portales de zonas nuevas como Zephras Isle, Shen'dralas, Riverglades)? Necesario para D9.
6. ¿Se permite (sin "Interface action failed") que un data provider propio añada pines al `FlightMapFrame`/`TaxiFrame`?
7. ¿Flecha 3D sprite propia o flecha 2D rotada por `SetRotation` (más ligera)? Decisión de UI con SPEC-70.
8. ¿Se agregan tiempos de taxi medidos por la comunidad (export/import) o solo locales?
9. ¿POIs en v1 o se difieren junto con su contenido (raros/tesoros Forever)?
