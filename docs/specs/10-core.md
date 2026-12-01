# SPEC-10 · Core de AzerothRoute

> Proyecto **AzerothRoute** (namespace `AR`), cliente WoW Forever (interface 16001).
> Estado: borrador de planificación. Sin código: las pseudo-firmas en tablas describen contratos.
> Fuentes: [00-plataforma-forever.md](../00-plataforma-forever.md) (ley de plataforma) y
> [01-analisis-zygor.md](../01-analisis-zygor.md) (ingeniería inversa).

## 1. Propósito

Definir la base sobre la que se apoyan todos los motores de AzerothRoute: arranque, sistema de
módulos, bus de eventos, planificador, persistencia versionada con perfiles, logging, captura de
errores, localización, comandos, atajos de teclado, capa de abstracción de API (`AR.Api`) y la
estrategia de pruebas. El core no conoce guías, mapas ni ítems: ofrece servicios genéricos y
contratos estables.

## 2. Alcance

**Incluye**

- Bootstrap del namespace y detección de plataforma.
- Ciclo de vida del addon (carga de archivos → `ADDON_LOADED` → `PLAYER_LOGIN` → `PLAYER_ENTERING_WORLD` → listo → `PLAYER_LOGOUT`).
- Registro de módulos con dependencias, fases y aislamiento de fallos.
- Bus de eventos WoW y mensajes internos.
- Planificador: timers, throttle/debounce, trabajos cooperativos con presupuesto por frame, cola post-combate.
- Almacenamiento: SavedVariables de cuenta y de personaje, defaults en capas, versionado de esquema, migraciones, perfiles, caches con caducidad.
- Logging por niveles y categorías, captura de errores, informe de diagnóstico local.
- Localización de textos de UI.
- Comandos de chat y keybindings.
- `AR.Api`: probes de capacidad, wrappers de API, guardas de secret values y de acciones protegidas.
- Modo seguro, perfilado de arranque, flags de desarrollo.
- Estrategia de tests offline e in-game.

**Excluye**

- UI de opciones y ventana principal (70-ui-shell); el core solo expone el modelo de opciones.
- Formato y carga de guías (20-guide-engine, 21-parser).
- Comandos de dominio (`/ar way`): el core da el registro; el handler pertenece a 30-navigation.
- Telemetría, licencias, sincronización con servicios de Zygor y Sync en grupo (ver §11).

## 3. Referencia Zygor

| Tema | Qué hace Zygor hoy | Evidencia |
|---|---|---|
| Namespace | Tabla privada convertida en addon AceAddon; exporta `ZygorGuidesViewer` y `ZGV` globales; `assert` contra doble carga | `ZygorGuidesViewer.lua:1,13-21` |
| Detección de flavor | Banderas por `WOW_PROJECT_ID`; flags de expansión por número de build (falsos positivos en Forever); `GetFlavourVersion` sin rama Forever | `ZygorGuidesViewer.lua:47-89,116-126` |
| Popup de flavor erróneo | Existe pero no se carga | `Flavour.lua:1-21` |
| Inicialización | `OnInitialize` = ADDON_LOADED (AceDB, opciones, skin, frame); `OnEnable` = PLAYER_LOGIN (eventos, hooks) | `ZygorGuidesViewer.lua:263-577` |
| Arranque pesado | Coroutine conducida por `OnUpdate` de un frame XML, presupuesto 5/10/20 ms según FPS, puntos `waitformaint` | `ZygorGuidesViewer.lua:821-1134`, `MasterFrame.lua:5-10` |
| Módulos | Lista `ZGV.startups` con `{nombre, func, after, postcombat, id}`; fases sintéticas `guides_loaded`, `all`; hasta 20 ciclos por fase; error si queda alguno sin ejecutar | `ZygorGuidesViewer.lua:840-1003` |
| `Modules.lua` | No es un registro: contiene checklist de oro, Housing (Retail) y captura de gossip | `Modules.lua:6,595,655` |
| Eventos | `AddEventHandler`/`AddMessageHandler` con lista de handlers; sin aislamiento de errores; no desregistra | `ZygorGuidesViewer.lua:1156-1227` |
| Timers | AceTimer + `UpdateCentral` + `EventDelayFrame` (OnUpdate permanente) + `Timerize`/Promises + `Throttler` | `ZygorGuidesViewer.lua:1232-1294`, `Functions.lua:755-850,1765-1800,2528-2563` |
| Yield seguro | Detecta frames C en `debugstack` antes de `yield` | `Functions.lua:2110-2137` |
| SavedVariables | Una SV de cuenta `ZygorGuidesViewerClassicSettings` (AceDB); SV por personaje comentada en TOC | `ZygorGuidesViewerForever.toc:6-7`, `ZygorGuidesViewer.lua:264-268` |
| Defaults | Tabla `defaults` (char/realm/factionrealm/global/profile) + `_default` de cada opción; dependencias con Pointer e ItemScore | `Options.lua:4493-4744,4882-4894` |
| Migraciones | Parches imperativos con flags (`statweightsmoved`, `tmp__was_starlight`, `singlecolorants__renamed`); `sv_version` es un contador de cargas | `Options.lua:4746-4878`, `ZygorGuidesViewer.lua:272` |
| Perfiles | Perfil por defecto marcado `is_default` o nombrado como el personaje; limpieza de perfiles genéricos; crear/copiar/borrar/reset (+ReloadUI) | `Config.lua:6-69`, `Options.lua:2320-2500,4452-4490` |
| Log | Buffer circular 500 líneas persistido en `char.debuglog` | `Log.lua:1-66`, `ZygorGuidesViewer.lua:544-545` |
| Debug | `ZGV:Debug` con flags `&categoría` coloreadas, profundidad, llamador | `ZygorGuidesViewer.lua:4752-4898` |
| Errores | `ZGV:Error` acumula en `ParseLog`; ErrorLogger global desactivado | `ZygorGuidesViewer.lua:5450-5465`, `ErrorLogger.lua:2` |
| Informe de bug | Informe completo + `Screenshot()`; volcado en `global.bugreports` para subida externa | `BugReport.lua:461-1020` |
| Localización | Función global `ZygorGuidesViewer_L` con metatabla de fallback a la clave; tablas NPC/quest por ID (16 MB) | `Localization/Base.lua:6-46`, `Localizers.lua:1-134` |
| Comandos | `/zygor` y un comando por grupo de opciones vía AceConfigCmd; `/zw`; `/re` global | `Options.lua:195-209,5049-5050`, `ZygorGuidesViewer.lua:5018-5019` |
| Bindings | 5 bindings con nombre + 5 `CLICK` para botones de acción | `Bindings.xml:1-24` |
| Tecla mágica | Rebind dinámico de una tecla a la acción del paso con `SetBindingClick` fuera de combate | `ZygorGuidesViewer.lua:5022-5125`, `MagicKey.lua` |
| Secret values | `ZGV.IsSecret` (issecretvalue/issecrettable); `WillBeSecret` con defecto de concatenación | `Functions.lua:2565-2579` |
| Polyfills | `Retrofit.C_Spell.*` para flavors sin `C_Spell` | `Retrofit.lua:1-30` |
| Tests | Micro-framework inactivo, sin tests | `TestFramework.lua:1-82` |
| Mantenimiento | Shift en login ⇒ panel para desactivar etapas `maint_*` | `ZygorGuidesViewer.lua:320-332`, `MaintenanceFrame.xml:104-113` |
| Perfilado | `Profiler`, `startuptimes`, `startuptimestamps`, memoria de carga | `Functions.lua:1552-1676`, `ZygorGuidesViewer.lua:1024-1055`, `files-Forever.xml:3-7,132-138` |
| Telemetría / Sync / Licencias | Ver §11 | `Telemetry.lua`, `Sync.lua`, `Licence.lua` |

## 4. Requisitos funcionales

### Bootstrap y plataforma

**RF-10-01 · Namespace y bootstrap.** El addon usa la tabla privada `...` como namespace `AR`. Expone
un único global `AzerothRoute` (API pública mínima y estable). No crea otros globales salvo los que
exige el cliente (bindings, funciones de Addon Compartment, `SLASH_*`). Si detecta una segunda copia
cargada, aborta su propia inicialización y lo registra.

**RF-10-02 · Detección de plataforma.** Al cargar, el core determina: `projectId`, si es Forever
(`WOW_PROJECT_ID == WOW_PROJECT_CAMELOT`, con fallback al valor numérico 18), versión/build/interface
(`GetBuildInfo`), locale, y versión del addon (metadato del TOC). Si el cliente no es Forever, muestra
un aviso único y entra en modo seguro (no carga motores). Nunca usa umbrales de build para inferir
funcionalidades.

**RF-10-03 · Ciclo de vida por fases.** El core orquesta estas fases, en orden, y publica un mensaje
interno al completar cada una:

| Fase | Disparador | Garantías al entrar |
|---|---|---|
| `load` | Ejecución de archivos | Solo definiciones; sin acceso a SV ni a API de unidad |
| `init` | `ADDON_LOADED` del propio addon | SV disponibles y migradas; defaults aplicados |
| `enable` | `PLAYER_LOGIN` | Datos de personaje (clase, raza, facción, nivel) disponibles |
| `world` | Primer `PLAYER_ENTERING_WORLD` | Mapa actual consultable |
| `ready` | Fin de trabajos de arranque (cooperativos) | Todos los módulos habilitados ejecutados |
| `postcombat` | `ready` + fuera de combate | Se pueden crear/modificar frames protegidos |
| `logout` | `PLAYER_LOGOUT` | Último punto para podar/serializar estado |

Las recargas (`/reload`) recorren las mismas fases; `PLAYER_ENTERING_WORLD` informa `isReloadingUi`.

### Módulos

**RF-10-04 · Registro declarativo de módulos.** Cada módulo se declara con: nombre único, lista de
dependencias (otros módulos), fase mínima, si requiere fuera de combate, si es opcional (desactivable
por el usuario), defaults propios de configuración (namespaced), y callbacks de ciclo de vida
(`OnInit`, `OnEnable`, `OnReady`, `OnDisable`). El core:
1. Rechaza nombres duplicados y dependencias inexistentes en `init`.
2. Ordena topológicamente; un ciclo es error de arranque que desactiva los módulos implicados.
3. Ejecuta cada callback aislado (RF-10-15); un fallo marca el módulo como `failed` y desactiva sus
   dependientes, sin detener el resto.
4. Mantiene un estado consultable por módulo (`registered`, `initialized`, `enabled`, `ready`,
   `disabled`, `failed`) y su tiempo de arranque.

**RF-10-05 · Bus de eventos WoW.** Un único frame de eventos con tabla `evento → lista de handlers`.
Requisitos: registro en el cliente con el primer handler y desregistro con el último; soporte de
eventos de unidad (`RegisterUnitEvent`); validación con `C_EventUtils.IsEventValid` cuando exista;
**lista de eventos prohibidos** (como mínimo `COMBAT_LOG_EVENT_UNFILTERED`) que el bus rechaza con
error de log en vez de registrarlos; despacho resistente a altas/bajas durante el propio despacho;
cada handler aislado.

**RF-10-06 · Mensajes internos.** Publicación/suscripción de mensajes con prefijo `AR_` y carga útil
posicional, mismo modelo de aislamiento. Catálogo inicial del core: `AR_PHASE`, `AR_MODULE_STATE`,
`AR_PROFILE_CHANGED`, `AR_CONFIG_CHANGED`, `AR_COMBAT_ENTER`, `AR_COMBAT_LEAVE`, `AR_LOCALE_READY`.
Otras specs añaden sus mensajes en su propio documento con el mismo prefijo.

### Planificador

**RF-10-07 · Timers, throttle y debounce.** Basado en `C_Timer`: temporizador único, repetitivo y con
nombre (reprogramar un nombre existente lo reemplaza), cancelación, throttle (como máximo una ejecución
por intervalo, con ejecución final opcional) y debounce (ejecutar tras N segundos sin nuevas llamadas).
Prohibido usar `OnUpdate` permanentes en módulos cuando existe un evento equivalente.

**RF-10-08 · Trabajos cooperativos.** Cola de trabajos basados en coroutines con presupuesto de ms por
frame adaptativo a FPS (referencia Zygor: 5/10/20 ms) y prioridad (`startup`, `normal`, `background`).
El runner solo tiene `OnUpdate` activo mientras haya trabajos. Un trabajo puede ceder voluntariamente;
el runner detecta errores, informa progreso (0-100 %) y permite cancelar. Ninguna API del core debe
ceder desde un contexto no reanudable (sustituye el truco de `debugstack` de Zygor por contratos
explícitos: solo se cede dentro de trabajos del runner).

**RF-10-09 · Cola post-combate.** Las acciones marcadas como "requiere fuera de combate" se encolan si
`InCombatLockdown()` y se ejecutan en orden al recibir `PLAYER_REGEN_ENABLED`. Duplicados por clave se
fusionan.

### Persistencia

**RF-10-10 · SavedVariables y defaults en capas.** Dos SV en el TOC: `AzerothRouteDB` (cuenta) y
`AzerothRouteCharDB` (personaje). Solo se leen en `ADDON_LOADED` del propio addon. Los defaults no se
copian en la SV: se resuelven por metatabla (valor guardado → default del módulo → default del core).
Al escribir un valor igual al default se elimina de la SV. El acceso a configuración es por ruta con
namespace de módulo (p. ej. `navigation.arrow.scale`).

**RF-10-11 · Versionado de esquema y migraciones.** Cada SV lleva `schemaVersion` entero. El core
mantiene una lista ordenada de migraciones `N → N+1` (core y por módulo, cada módulo con su propia
versión). En `init`: si la versión guardada es menor, se toma una copia de seguridad de una sola ranura
de las secciones afectadas, se aplican migraciones en orden, y se actualiza la versión tras cada paso.
Si una migración falla: se restaura la copia, se registra el error y se arranca en modo seguro. Si la
versión guardada es **mayor** que la del código (downgrade), no se modifica la SV y se arranca en
modo solo-lectura de configuración con aviso.

**RF-10-12 · Perfiles.** Perfiles de configuración a nivel de cuenta; cada personaje apunta a uno.
Operaciones: crear (vacío o copia), seleccionar, renombrar, copiar desde, borrar (no el activo),
restablecer a defaults (sin `ReloadUI` obligatorio), marcar perfil por defecto para personajes nuevos.
El estado de progreso (guía/paso actual, historial) **no** forma parte del perfil: vive en la SV de
personaje. Cambio de perfil ⇒ `AR_PROFILE_CHANGED` para que los módulos reapliquen.

**RF-10-13 · Caches con caducidad.** Servicio de caché persistente con espacio por nombre, TTL,
tamaño máximo (entradas) e invalidación por locale y por versión del addon. Poda en `ready` y en
`logout`. Primer consumidor: caché de información de ítems/hechizos (referencia Zygor: 7 días,
invalida al cambiar idioma, `Functions.lua:867-936`).

### Observabilidad

**RF-10-14 · Logging.** Niveles `ERROR`, `WARN`, `INFO`, `DEBUG`, `TRACE`; categorías registradas por
módulo con color; filtro por nivel global y por categoría; buffer circular en memoria (por defecto 1 000
entradas) y persistencia opcional de las últimas N (por defecto 200) en la SV de personaje; salida a un
frame de chat configurable. El formateo es seguro frente a secret values (se sustituyen por un
marcador) y frente a argumentos `nil`.

**RF-10-15 · Captura de errores.** Toda entrada de código del core hacia módulos (callbacks de ciclo de
vida, handlers de eventos/mensajes, timers, trabajos, comandos) se ejecuta con `xpcall`. El error se
normaliza (mensaje, módulo, origen, traza corta), se deduplica por firma con contador, se guarda en un
anillo persistente (últimos 20) y se reenvía a `geterrorhandler()` para que BugSack/BugGrabber lo vean.
El core no reemplaza `seterrorhandler` global. Si un mismo handler falla más de K veces en una sesión
(por defecto 5), se desactiva y se informa.

**RF-10-16 · Informe de diagnóstico local.** `/ar report` genera un texto copiable con: versión del
addon y cliente, locale, plataforma detectada, resultado de probes (RF-10-20), estado de módulos,
últimos errores y últimas líneas de log, y un bloque que cada módulo puede aportar (p. ej. guía y paso
actuales). Sin subida, sin capturas automáticas y sin datos de otros jugadores.

**RF-10-17 · Perfilado de arranque y memoria.** Marcas de tiempo por fase y por módulo, memoria
consumida tras la carga de archivos y tras `ready` (`collectgarbage("count")`, `debugprofilestop`),
consultables por `/ar perf`.

### Localización, comandos y bindings

**RF-10-18 · Localización.** Tabla `AR.L` con fallback a enUS y, si falta, a la propia clave (con
registro `DEBUG` de la clave ausente). Un archivo por locale con guarda exacta del código de locale
(`enUS`, `enGB→enUS`, `esES`, `esMX`, `deDE`, `frFR`, `itIT`, `ptBR`, `ruRU`, `koKR`, `zhCN`, `zhTW`).
Los nombres de entidades del juego (NPC, quest, ítem, zona) **no** se localizan con tablas estáticas
en el core: se obtienen en runtime vía `AR.Api` con caché (RF-10-13); paquetes de datos offline, si
se necesitan, serán addons LoadOnDemand definidos en 04-esquemas-datos.

**RF-10-19 · Comandos de chat.** Comandos raíz `/ar` y `/azerothroute`. Registro de subcomandos por
módulo con nombre, ayuda breve, parámetros y handler; `/ar` sin argumentos muestra/oculta la ventana
principal; `/ar help` lista subcomandos. Subcomandos del core: `help`, `config`, `profile`, `debug`,
`log`, `report`, `perf`, `safemode`, `selftest`, `version`. Sin alias globales ajenos al addon (nada
como `/re`).

**RF-10-20 · Keybindings.** `Bindings.xml` con cabecera de categoría propia y bindings para: mostrar/
ocultar ventana, paso anterior, paso siguiente, waypoint siguiente/anterior, y botones de acción
contextuales mediante `CLICK` sobre botones secure propios (los define 80). Los textos de binding usan
`AR.L`. Cualquier cambio programático de binding se hace solo fuera de combate (RF-10-09).

### Capa de API

**RF-10-21 · `AR.Api` con probes de capacidad.** En `load`/`init` se ejecuta una tabla de probes que
registra, por capacidad, si está disponible y qué implementación se usa. Todo módulo accede a la API de
Blizzard a través de `AR.Api` (regla de revisión). Capacidades mínimas:

| Capacidad | Probe | Uso |
|---|---|---|
| `spellInfo` | `C_Spell.GetSpellInfo` | Hechizos (tabla) + carga asíncrona |
| `itemInfo` | `C_Item.GetItemInfo`, `C_Item.RequestLoadItemDataByID` | Ítems + `ITEM_DATA_LOAD_RESULT`/`GET_ITEM_INFO_RECEIVED` |
| `questLog` | `C_QuestLog.*` | Quests |
| `map` | `C_Map.*`, `C_Map.SetUserWaypoint` | Mapas y pines |
| `skills` | `C_SkillInfo` (presente en Forever, usado por `Code-Forever/Item-ItemScore.lua:6-12`) | Profesiones/armas |
| `talents` | `C_Talent*` / `C_Specialization*` según existan | Talentos (50) |
| `tradeskill` | `C_TradeSkillUI.*` | Recetas |
| `tooltip` | `C_TooltipInfo.*` | Lectura de tooltips sin escaneo de frames |
| `gossip` | `C_GossipInfo.*` | Diálogos (solo lectura) |
| `secrets` | `issecretvalue`, `issecrettable`, `C_Secrets` | Guardas (RF-10-22) |
| `addons` | `C_AddOns.*` | Metadatos y LoadOnDemand |
| `events` | `C_EventUtils.IsEventValid` | Validación del bus |

Los wrappers asíncronos ofrecen "obtener o solicitar y avisar" (callback/mensaje cuando el dato llega),
con timeout. Las capacidades ausentes devuelven un resultado explícito "no disponible" en lugar de
lanzar error, y los módulos dependientes se degradan.

**RF-10-22 · Guardas de secret values y acciones protegidas.** `AR.Api` ofrece: detección de secreto
(valor o tabla), comparación segura (devuelve "desconocido" si alguno es secreto), conversión a texto
segura, nombre de unidad seguro (descarta secretos; referencia `Sync.lua:50-60`), y una **lista negra
de funciones protegidas** que nunca deben invocarse (`C_SuperTrack.SetSuperTrackedUserWaypoint`,
`ChatFrame_OpenChat`, `ChatEdit_ActivateChat`, aceptación/entrega automática de quests). Las
herramientas de desarrollo (luacheck, RF-10-25) deben detectar llamadas directas a esa lista.

### Operación

**RF-10-23 · Modo seguro.** Se activa si: Shift está pulsado durante la carga, `/ar safemode` (efectivo
en la siguiente carga), fallo de migración, cliente no Forever, o downgrade de esquema. En modo seguro
solo cargan core, logging, comandos y diagnóstico; el resto de módulos queda `disabled`. Se muestra un
aviso con cómo salir.

**RF-10-24 · Flags de desarrollo.** Flags en SV de cuenta (`dev.enabled`, `dev.verboseStartup`,
`dev.fake.*` para simular nivel/profesión en pruebas) con aviso visible al iniciar si alguna simulación
está activa (referencia `ZygorGuidesViewer.lua:5693-5700`).

### Pruebas

**RF-10-25 · Harness offline.** Tests en Lua 5.1 fuera del juego con: stubs de la API de WoW
(`CreateFrame` con registro de eventos/scripts, `C_Timer` con reloj simulado, `InCombatLockdown`,
`GetLocale`, `C_*` mínimos), simulador de eventos (disparar `ADDON_LOADED`, `PLAYER_LOGIN`, combate),
fixtures de SavedVariables por versión de esquema para probar migraciones, y stubs de secret values
(un tipo que falla en aritmética/comparación). Se acompaña de análisis estático (luacheck) con lista de
globales permitidos y prohibición de funciones de la lista negra.

**RF-10-26 · Smoke tests in-game.** `/ar selftest` ejecuta comprobaciones no destructivas: probes de
API, ciclo de vida completo, estado de módulos, ida y vuelta de configuración en un perfil temporal,
y un trabajo cooperativo de prueba; imprime PASS/FAIL por comprobación y lo incluye en `/ar report`.

## 5. Requisitos no funcionales

| ID | Requisito |
|---|---|
| RNF-10-01 | El core (sin datos ni motores) carga en < 15 ms y ocupa < 1 MB de memoria Lua tras `ready`. |
| RNF-10-02 | Ningún frame del core supera el presupuesto de trabajos configurado; durante el arranque la tasa de frames no baja de 30 FPS en hardware de referencia (asunción: a medir en la fase de prototipo). |
| RNF-10-03 | Sin `OnUpdate` activos en reposo: con el addon en `ready` y sin trabajos, 0 scripts `OnUpdate` del core activos. |
| RNF-10-04 | Sin taint: el core no modifica frames ni funciones de Blizzard (solo `hooksecurefunc` cuando una spec lo justifique). |
| RNF-10-05 | Sin librerías Ace3 en v1; cualquier librería embebida se lista en 02-arquitectura con justificación. |
| RNF-10-06 | Sin dependencia de combat log, sin acciones protegidas, sin secure snippets. |
| RNF-10-07 | Compatibilidad de SV hacia delante: una SV de versión N se migra hasta la versión actual en un solo arranque, sin intervención. |
| RNF-10-08 | Tamaño de SV acotado: caches y logs persistidos con límites (objetivo < 2 MB por cuenta en uso normal). |
| RNF-10-09 | Cobertura de tests offline ≥ 80 % de líneas en el core. |
| RNF-10-10 | Todo texto visible al usuario pasa por `AR.L`. |
| RNF-10-11 | Un error en un módulo nunca impide el arranque de módulos que no dependen de él. |
| RNF-10-12 | El core es agnóstico de dominio: no importa símbolos de 20/30/40/50/60/70/80. |

## 6. Diseño

### 6.1 Componentes

| Componente | Responsabilidad |
|---|---|
| `AR.Boot` | Namespace, detección de plataforma, orquestación de fases, modo seguro |
| `AR.Modules` | Registro, orden topológico, estados, ciclo de vida |
| `AR.Events` | Frame único de eventos, mensajes internos, lista de prohibidos |
| `AR.Scheduler` | Timers, throttle/debounce, runner de trabajos, cola post-combate |
| `AR.Store` | SV, defaults en capas, migraciones, perfiles, caches |
| `AR.Log` | Logging por niveles/categorías, buffer, persistencia |
| `AR.Errors` | `xpcall` centralizado, deduplicación, anillo persistente, desactivación de handlers |
| `AR.Diag` | Informe, perfilado, selftest |
| `AR.L` | Localización de UI |
| `AR.Commands` | Registro de slash y subcomandos |
| `AR.Api` | Probes, wrappers, guardas secret/protegidas |

Dependencias internas: `Api` y `Log` no dependen de nadie; `Errors` → `Log`; `Events`/`Scheduler` →
`Errors`; `Store` → `Log`, `Errors`; `Modules` → todos los anteriores; `Boot` → todos.

### 6.2 Flujo de arranque

1. **load**: cada archivo del addon define su módulo y lo registra (`AR.Modules`), sin efectos.
2. **ADDON_LOADED (propio)**: `Boot` ejecuta probes, detecta plataforma, decide modo seguro;
   `Store` abre SV, valida, migra, aplica defaults; `Modules` valida grafo y llama `OnInit` en orden.
3. **PLAYER_LOGIN**: `OnEnable` en orden; se registran eventos de módulos.
4. **PLAYER_ENTERING_WORLD (primero)**: fase `world`; se encolan trabajos de arranque de módulos
   (`OnReady` puede ser un trabajo cooperativo).
5. Al vaciarse la cola de arranque: fase `ready`; poda de caches; mensaje `AR_PHASE("ready")`.
6. Fuera de combate: fase `postcombat` y vaciado de la cola post-combate.
7. **PLAYER_LOGOUT**: poda final, persistencia del log, `OnDisable` informativo.

### 6.3 Eventos WoW usados por el core

`ADDON_LOADED`, `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD`, `PLAYER_LOGOUT`, `PLAYER_REGEN_DISABLED`,
`PLAYER_REGEN_ENABLED`, `LOADING_SCREEN_ENABLED`, `LOADING_SCREEN_DISABLED` (pausar trabajos durante
pantallas de carga), `SPELL_DATA_LOAD_RESULT`, `ITEM_DATA_LOAD_RESULT`, `GET_ITEM_INFO_RECEIVED`
(wrappers asíncronos de `AR.Api`).

### 6.4 Interfaces públicas (pseudo-firmas)

| Interfaz | Entradas | Salida / efecto |
|---|---|---|
| `AR.Modules:Register(nombre, descriptor)` | descriptor: deps, fase, combate, opcional, defaults, versión de esquema, callbacks | módulo registrado o error |
| `AR.Modules:GetState(nombre)` | — | estado + tiempos |
| `AR.Events:On(evento, handler[, unidad])` | evento WoW | token de suscripción |
| `AR.Events:Off(token)` | token | desuscribe |
| `AR.Events:Send(mensaje, ...)` / `AR.Events:Listen(mensaje, handler)` | mensaje `AR_*` | publicación / token |
| `AR.Scheduler:After(seg, fn)` / `Every(seg, fn, nombre)` / `Cancel(nombre)` | — | timer |
| `AR.Scheduler:Throttle(clave, seg, fn)` / `Debounce(clave, seg, fn)` | — | función envuelta |
| `AR.Scheduler:Job(nombre, fnCoroutine, prioridad)` | — | handle con progreso/cancelar |
| `AR.Scheduler:OutOfCombat(clave, fn)` | — | ejecuta ya o encola |
| `AR.Store:Get(ruta)` / `Set(ruta, valor)` / `Reset(ruta)` | ruta con namespace | valor efectivo / persistencia |
| `AR.Store:Char()` / `AR.Store:Global()` | — | vistas de las SV |
| `AR.Store:Profiles()` + `Create/Select/Copy/Rename/Delete/ResetProfile` | nombre | operación + `AR_PROFILE_CHANGED` |
| `AR.Store:RegisterMigration(ámbito, desde, fn)` | ámbito core o módulo | migración |
| `AR.Store:Cache(nombre, opciones)` | TTL, máximo, invalidación | objeto caché |
| `AR.Log:For(categoría, color)` | — | logger con niveles |
| `AR.Errors:Wrap(origen, fn)` | — | función protegida |
| `AR.Commands:Register(sub, ayuda, handler)` | — | subcomando |
| `AR.Api:Has(capacidad)` / `AR.Api.<Capacidad>.*` | — | disponibilidad / wrappers |
| `AR.Api:IsSecret(v)`, `SafeEquals(a,b)`, `SafeText(v)`, `SafeUnitName(unidad)` | — | guardas |

### 6.5 Modo seguro y diagnóstico

El modo seguro reemplaza el panel de mantenimiento de Zygor por una regla simple (RF-10-23). El
diagnóstico agrega contribuciones de módulos mediante una interfaz opcional `OnReport` en el
descriptor del módulo.

## 7. Modelo de datos

### 7.1 `AzerothRouteDB` (cuenta)

| Clave | Tipo | Descripción |
|---|---|---|
| `schemaVersion` | entero | Versión de esquema del core |
| `addonVersion` | texto | Última versión que escribió la SV |
| `createdAt` / `updatedAt` | entero (epoch) | Auditoría |
| `profiles` | mapa nombre → tabla | Configuración diferencial respecto a defaults, por módulo |
| `profileKeys` | mapa charKey → nombre | Perfil activo por personaje (`charKey` = `Nombre-Reino`) |
| `defaultProfile` | texto | Perfil asignado a personajes nuevos (por defecto `"Default"`) |
| `modules` | mapa módulo → `{schemaVersion, enabled}` | Versionado y habilitación por módulo |
| `global` | mapa módulo → tabla | Datos de cuenta no configurables (p. ej. rutas de vuelo descubiertas por cuenta, si aplica) |
| `caches` | mapa nombre → `{locale, addonVersion, entries}` | Caches persistentes con `entries[id] = {value, t}` |
| `errors` | lista (≤ 20) | `{firma, mensaje, módulo, origen, traza, conteo, primera, última, versión}` |
| `dev` | tabla | Flags de desarrollo |
| `backup` | tabla o nil | Copia de una sola ranura antes de migrar `{fromVersion, data, at}` |

### 7.2 `AzerothRouteCharDB` (personaje)

| Clave | Tipo | Descripción |
|---|---|---|
| `schemaVersion` | entero | Versión de esquema de personaje |
| `charKey`, `class`, `race`, `faction` | texto | Identidad (para diagnóstico y validación) |
| `lastLogin` | entero | Epoch |
| `modules` | mapa módulo → tabla | Estado por personaje de cada módulo (p. ej. guía/paso actual, historial — definidos en 20) |
| `log` | lista (≤ 200) | Últimas líneas de log persistidas (opcional) |
| `safeModeNext` | booleano | Forzar modo seguro en la próxima carga |

### 7.3 Descriptor de módulo (en memoria)

| Campo | Tipo | Obligatorio |
|---|---|---|
| `name` | texto único | sí |
| `deps` | lista de nombres | no |
| `phase` | `init`/`enable`/`world`/`ready` | no (por defecto `enable`) |
| `needsOutOfCombat` | booleano | no |
| `optional` | booleano | no |
| `schemaVersion` | entero | si persiste datos |
| `defaults` | `{profile, char, global}` | no |
| `OnInit`, `OnEnable`, `OnReady`, `OnDisable`, `OnReport` | callbacks | no |

### 7.4 Migraciones

| Campo | Descripción |
|---|---|
| ámbito | `core` o nombre de módulo |
| desde | versión origen N (la migración lleva a N+1) |
| alcance | `account`, `char` o ambos |
| idempotente | obligatorio: reejecutar sobre datos ya migrados no cambia nada |

## 8. Restricciones Forever y riesgos

| Riesgo / restricción | Impacto | Mitigación |
|---|---|---|
| Secret values en API de unidad | Errores al comparar/concatenar en log o lógica | Guardas centralizadas (RF-10-22) y logger seguro (RF-10-14) |
| `COMBAT_LOG_EVENT_UNFILTERED` lanza error | Caída de módulos | Lista de eventos prohibidos en el bus (RF-10-05) |
| Acciones protegidas registran "Interface action failed" incluso con `pcall` | Ruido y bloqueos | Lista negra + luacheck (RF-10-22, RF-10-25) |
| Datos asíncronos (`C_Spell`/`C_Item` nil hasta cachear) | Datos vacíos al arrancar | Wrappers "obtener o solicitar" con caché persistente |
| Cambios de API por parche | Rotura silenciosa | Probes y `/ar selftest` por build; degradación por capacidad |
| Detección de flavor por build engañosa (Zygor) | Ramas equivocadas | Solo `WOW_PROJECT_ID` + probes |
| Corrupción o downgrade de SV | Pérdida de configuración | Copia previa a migrar, modo solo-lectura en downgrade |
| Coroutines que ceden desde contexto C | Error "attempt to yield across C-call boundary" | Solo se cede dentro del runner (RF-10-08) |
| `InCombatLockdown` al cambiar bindings o frames secure | Fallo de acción | Cola post-combate (RF-10-09) |
| Comms de addon restringidas en instancias | Sync roto | Sync fuera de v1 (§11) |

## 9. Criterios de aceptación

1. Con el addon instalado en un cliente Forever, `/ar version` muestra versión, build e indicador
   `Forever=sí`; en un cliente no Forever aparece un único aviso y solo cargan core y diagnóstico.
2. Un test offline registra módulos A→B→C (C depende de B, B de A) en orden aleatorio y verifica que
   `OnInit` se llama en orden A, B, C; un ciclo A↔B deja ambos en `failed` y C (independiente) en `ready`.
3. Un handler de evento que lanza error no impide que el siguiente handler del mismo evento se
   ejecute; el error aparece una sola vez en `errors` con `conteo` creciente y llega a `geterrorhandler()`.
4. Intentar suscribirse a `COMBAT_LOG_EVENT_UNFILTERED` no registra el evento en el frame y deja una
   entrada `ERROR` en el log.
5. Con reloj simulado, `Debounce` de 1 s llamado 10 veces en 0.5 s ejecuta la función una vez, 1 s
   después de la última llamada; `Throttle` de 1 s llamado durante 3 s ejecuta ≤ 4 veces.
6. Un trabajo cooperativo de 200 ms de CPU con presupuesto de 10 ms se completa en ≥ 20 frames y
   ningún frame del runner supera 12 ms (medido en el harness con tiempo simulado).
7. En reposo tras `ready` no hay scripts `OnUpdate` del core activos (verificación en selftest).
8. Una acción encolada con `OutOfCombat` durante combate simulado se ejecuta exactamente una vez al
   disparar `PLAYER_REGEN_ENABLED`.
9. Fixture de SV en `schemaVersion = 1` migra a la versión actual en un arranque; una migración que
   falla deja la SV idéntica a la de entrada y activa modo seguro; una SV con versión superior no se
   modifica.
10. Escribir un valor igual a su default elimina la clave de la SV; `Get` devuelve el default.
11. Crear perfil "Raid" como copia, seleccionarlo, cambiar una opción y volver a "Default" restaura el
    valor anterior sin `ReloadUI`, y emite `AR_PROFILE_CHANGED` dos veces.
12. Una caché con TTL de 7 días elimina entradas de 8 días en la poda de `ready` y se vacía al cambiar
    el locale guardado.
13. Con `GetLocale()` = `ptBR`, `esMX` o `enGB`, `AR.L` devuelve textos del locale correcto (o enUS) y
    nunca `nil`.
14. `/ar help` lista todos los subcomandos registrados; ningún comando global fuera de `/ar` y
    `/azerothroute` es creado por el core.
15. El análisis estático falla si el código contiene una llamada directa a una función de la lista
    negra o un global no declarado.
16. `/ar selftest` en el cliente imprime PASS en todas las comprobaciones del core en una instalación
    limpia, y el resultado aparece en `/ar report`.
17. `AR.Api:SafeEquals` con un valor secreto simulado devuelve "desconocido" sin lanzar error; el
    logger muestra el marcador de secreto.

## 10. Dependencias con otras specs

| Spec | Relación |
|---|---|
| 20-guide-engine | Consume módulos, eventos, trabajos cooperativos (parseo), `Store.Char` para estado de guía, cachés |
| 21-parser | Consume trabajos cooperativos y logging de errores de parseo |
| 30-navigation | Registra `/ar way`, consume `AR.Api.map`, scheduler y cola post-combate |
| 40-quest-system | Consume `AR.Api.questLog`, eventos de quest, guardas de acciones protegidas |
| 50-talent-advisor | Consume `AR.Api.talents`, probes |
| 51-professions-skills | Consume `AR.Api.skills` y `tradeskill` |
| 60-items-gear | Consume `AR.Api.itemInfo` asíncrono y caché de ítems |
| 70-ui-shell | Construye la UI de opciones/perfiles sobre `AR.Store`; Addon Compartment; muestra informes |
| 80-inventory-gold-actionbar | Consume bindings `CLICK`, cola post-combate y guardas de combate |
| 02-arquitectura / 04-esquemas-datos | Deben incorporar §6 y §7 de esta spec |

## 11. Funcionalidad de Zygor descartada o rediseñada

| Funcionalidad | Decisión | Motivo |
|---|---|---|
| Telemetría y Dataminer (`Telemetry.lua`) | Descartar | Registra uso y elecciones de gossip del jugador para alimentar el cliente comercial de Zygor vía SV. AzerothRoute no tiene backend, no debe recoger datos de uso y el valor para el jugador es nulo. El diagnóstico local (RF-10-16) cubre la depuración. |
| Licencias, Trial/mutex, placeholders comerciales (`Licence.lua`, `Functions.lua:1415-1530`, `ZygorGuidesViewer.lua:5202-5205`) | Descartar | DRM propietario y modelo de venta; no aplica a un addon propio. Los "paquetes ausentes" se rediseñan como stubs LoadOnDemand (20-guide-engine). |
| Intercambio con servicios de Zygor (bugreports pendientes de subida, `ServerTrends` importados) | Descartar | Depende de un cliente de escritorio que lee/escribe la SV; no existe para AzerothRoute y añade peso a la SV. |
| Sync de guía en grupo (`Sync.lua`) | Aplazar a una spec futura (fuera de v1) | Requiere comms de addon (restringidas en instancias en Forever, ya bloqueadas por Zygor en `Sync.lua:1004-1006`), nombres de unidad que pueden ser secretos y compresión con librería extra. Si se retoma: `C_ChatInfo.SendAddonMessage`, solo fuera de instancia, protocolo versionado. |
| ErrorLogger global | Rediseñar | Sustituido por `xpcall` local + reenvío a `geterrorhandler()` (RF-10-15). |
| Tecla mágica con rebind dinámico | Rediseñar en 80 | Bindings fijos `CLICK` sobre botones secure propios, cambios solo fuera de combate. |
| Ace3 / AceDB / AceConfig forkeados | Reemplazar | Core propio mínimo (00-plataforma §5). |
| Polyfills multi-flavor (`Retrofit.lua`) | Descartar | Forever expone `C_Spell`; la variabilidad se cubre con probes. |

## 12. Estimación por RF

| RF | Título | Talla | Días-persona |
|---|---|---|---|
| RF-10-01 | Namespace y bootstrap | S | 1 |
| RF-10-02 | Detección de plataforma | S | 1 |
| RF-10-03 | Ciclo de vida por fases | M | 2 |
| RF-10-04 | Registro declarativo de módulos | M | 3 |
| RF-10-05 | Bus de eventos WoW | M | 2 |
| RF-10-06 | Mensajes internos | S | 1 |
| RF-10-07 | Timers, throttle, debounce | M | 2 |
| RF-10-08 | Trabajos cooperativos | M | 3 |
| RF-10-09 | Cola post-combate | S | 1 |
| RF-10-10 | SV y defaults en capas | M | 3 |
| RF-10-11 | Versionado y migraciones | M | 3 |
| RF-10-12 | Perfiles | M | 3 |
| RF-10-13 | Caches con caducidad | S | 1.5 |
| RF-10-14 | Logging | M | 2 |
| RF-10-15 | Captura de errores | M | 2 |
| RF-10-16 | Informe de diagnóstico | S | 1.5 |
| RF-10-17 | Perfilado de arranque | S | 1 |
| RF-10-18 | Localización | M | 2 |
| RF-10-19 | Comandos de chat | S | 1.5 |
| RF-10-20 | Keybindings | S | 1 |
| RF-10-21 | `AR.Api` con probes | L | 5 |
| RF-10-22 | Guardas secret/protegidas | M | 2 |
| RF-10-23 | Modo seguro | S | 1 |
| RF-10-24 | Flags de desarrollo | S | 0.5 |
| RF-10-25 | Harness offline + luacheck | L | 5 |
| RF-10-26 | Smoke tests in-game | M | 2 |
| **Total** | | | **≈ 53** |

Escala: S ≤ 1.5 d, M 2-3 d, L ≥ 4 d. Incluye tests offline de cada RF.

## 13. Preguntas abiertas

1. ¿Se expone el global corto `AR` además de `AzerothRoute`? Riesgo de colisión con otros addons
   (recomendación: solo `AzerothRoute`; `AR` queda como namespace privado).
2. Runner de tests offline: ¿busted (dependencia externa) o un runner mínimo propio? Afecta CI.
3. ¿Se persiste el log por defecto o solo con debug activado? (privacidad vs diagnóstico).
4. Lista exacta de funciones protegidas y eventos prohibidos en Forever: debe validarse en cliente
   real y mantenerse por build (asunción: la lista de 00-plataforma es completa a fecha de lanzamiento).
5. ¿Existe en Forever `C_Secrets` y con qué tipos? (Zygor lo comprueba con guarda, `Functions.lua:2573-2575`).
6. ¿El perfil por defecto para personajes nuevos debe ser compartido ("Default") o uno por personaje
   (comportamiento Zygor)? Recomendación: compartido.
7. Umbrales de presupuesto por frame y objetivos de RNF-10-01/02: a fijar tras prototipo medido.
