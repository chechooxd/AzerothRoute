# 01 · Análisis de ingeniería inversa — ZygorGuidesViewerForever

> Proyecto **AzerothRoute** (namespace `AR`). Documento de investigación: describe cómo está construido
> el addon de referencia `F:\addons\ZygorGuidesViewerForever` (TOC `16001`, versión 1.6, revisión 37602)
> para decidir qué replicar, qué rediseñar y qué descartar. No contiene código ni texto de guías de
> Zygor; las referencias `archivo:línea` son evidencia para el lector.
>
> Restricciones de plataforma: ver [00-plataforma-forever.md](00-plataforma-forever.md). Cada vez que este
> documento menciona un comportamiento de Zygor que choca con ellas, lo marca con **⚠ Forever**.

---

## 1. Resumen ejecutivo

- Zygor Forever es la **codebase Classic de Zygor** (un único árbol multi-flavor) con una capa de
  adaptación: carpeta `Code-Forever/`, datos en `Data-Forever/`, guías en `Guides-Forever/`, librerías
  sobreescritas en `Libs-Forever/`. La lógica decide el flavor en runtime con banderas `ZGV.IsClassic`,
  `ZGV.IsRetail`, `ZGV.IsForever`, etc. (`ZygorGuidesViewer.lua:47-62`).
- Arquitectura: **objeto global monolítico** `ZygorGuidesViewer`/`ZGV` construido sobre **AceAddon-3.0**
  con mixins AceConsole/AceEvent/AceTimer/AceHook (`ZygorGuidesViewer.lua:14`). Todos los subsistemas
  cuelgan de `ZGV.*` (≈60 sub-tablas) y se comunican por llamadas directas y por mensajes AceEvent.
- Arranque: `OnInitialize` (ADDON_LOADED) crea la base AceDB y las opciones; `OnEnable` (PLAYER_LOGIN)
  registra eventos; el trabajo pesado corre en una **coroutine de arranque** avanzada frame a frame por
  un `OnUpdate` con presupuesto de milisegundos adaptativo a los FPS (`ZygorGuidesViewer.lua:1057-1134`).
- Los "módulos" no tienen registro formal: cada archivo inserta `{nombre, función, after=, postcombat=}`
  en la lista `ZGV.startups` (≈50 entradas) que el hilo de arranque ejecuta por fases.
- Persistencia: **una sola SavedVariable de cuenta** `ZygorGuidesViewerClassicSettings` gestionada por
  AceDB (secciones `char`, `realm`, `factionrealm`, `global`, `profile`). La variable por personaje está
  comentada en el TOC (`ZygorGuidesViewerForever.toc:7`). No hay versionado de esquema real: las
  "migraciones" son parches imperativos con flags sueltas (`Options.lua:4726-4880`).
- Volumen: ~145 MB en disco. Las guías (47 MB, de los cuales 42 MB son imágenes `.blp`) y las tablas de
  localización de NPC/quests (16 MB) **se cargan siempre** (`## LoadOnDemand: 0`); el parseo completo de
  cada guía sí es perezoso.
- Patrón de distribución comercial: cada paquete de guías existe en versión **completa** y **Trial**;
  un **mutex** por paquete hace que solo se registre la primera que carga (`ZygorGuidesViewer.lua:5202-5205`).
  Hay además licencias con claves y fecha de expiración (`Licence.lua`, `Functions.lua:1415-1530`).
- Para AzerothRoute: conservar ideas (arranque cooperativo por fases, bus de eventos con múltiples
  handlers, parseo perezoso de guías, caché de items, modo mantenimiento), **rediseñar** la persistencia
  (esquema versionado), el sistema de módulos (registro declarativo con dependencias) y la carga de datos
  (LoadOnDemand), y **descartar** telemetría, licencias, Trial/mutex, hacks globales y código multi-flavor.

---

## 2. Arquitectura de ZGV

### 2.1 Objeto global y namespace

| Aspecto | Implementación Zygor | Evidencia |
|---|---|---|
| Creación | La tabla privada del addon (`...`) se convierte en addon AceAddon con mixins Console/Event/Timer/Hook | `ZygorGuidesViewer.lua:13-14` |
| Exportación | Se publica como `_G.ZygorGuidesViewer` y `_G.ZGV`; un `assert` impide cargar dos copias | `ZygorGuidesViewer.lua:1,19-21` |
| Sub-sistemas | Tablas colgadas: `ZGV.Pointer`, `ZGV.Parser`, `ZGV.QuestDB`, `ZGV.ItemScore`, `ZGV.Sync`, `ZGV.Log`, `ZGV.F` (utilidades), `ZGV.Modules`… | `Functions.lua:5`, `Log.lua:3-4`, `Sync.lua:3-4` |
| Flags de flavor | `IsClassic`, `IsClassicTBC`, `IsClassicWOTLK`, `IsClassicCATA`, `IsClassicMOP`, `IsRetail`, `IsForever` y variantes de temporada (SoD, Hardcore, Anniversary, Remix) | `ZygorGuidesViewer.lua:47-62` |
| Flags de expansión | Calculadas por número de build (`build>=22248` ⇒ Legion…) | `ZygorGuidesViewer.lua:116-126` |
| Versión | `ZGV.version` = metadato `Version` del TOC + revisión SVN | `Ver.lua:1-4` |
| Rutas | `ZGV.DIR`, `SKINSDIR`, `ARROWSDIR`, `IMAGESDIR` por flavor | `ZygorGuidesViewer.lua:93-103` |
| "Clases" | Tabla débil `__CLASS[obj]="Nombre"` como etiqueta de tipo, global | `Class.lua:11-12` |
| Globales filtrados | `IntroWizard` global sin namespace; `SlashCmdList.RE` (`/re` = ReloadUI) | `Modules.lua:6`, `ZygorGuidesViewer.lua:5018-5019` |

**Observaciones**

- **⚠ Forever** Las banderas de expansión por build son engañosas en Forever: el build 1.60.1.70790 supera
  todos los umbrales (`Expansion_Legion` = verdadero) aunque el contenido es Classic+. Esto confirma la
  regla de 00-plataforma: detectar sabor por `WOW_PROJECT_ID` y por presencia de API, nunca por build.
- `GetFlavourVersion()` no contempla Forever (devuelve flavour `"?"`) (`ZygorGuidesViewer.lua:64-89`).
- `Flavour.lua` (popup "flavor incorrecto") existe pero **no se carga** en este TOC (sección 4.3).

### 2.2 Secuencia de arranque

```mermaid
sequenceDiagram
    participant C as Cliente WoW
    participant F as Carga de archivos (TOC/XML)
    participant I as OnInitialize (ADDON_LOADED)
    participant E as OnEnable (PLAYER_LOGIN)
    participant M as MasterFrame OnUpdate
    participant T as Hilo de arranque (coroutine)
    C->>F: Libs.xml → Libs-Forever → Retrofit → Localization → files-Forever.xml
    F->>F: Cada archivo define ZGV.* e inserta entradas en ZGV.startups
    F->>F: Guides-Forever/Autoload.xml: RegisterGuide(...) x N (solo almacena texto crudo)
    C->>I: ADDON_LOADED (AceAddon)
    I->>I: AceDB:New, opciones + defaults, skin, frame, LibRover:DoStartup
    I->>I: Shift pulsado ⇒ modo mantenimiento
    C->>E: PLAYER_LOGIN
    E->>E: AddEventHandler(...) para ~20 eventos, hooks del mapa, Log ← db.char.debuglog
    loop cada frame mientras ZGV.loading
        M->>T: resume con presupuesto 5/10/20 ms según FPS
        T->>T: Pointer/Foglight/LibTaxi startup
        T->>T: fase before_guides → carga de guías (ParseHeader) → after_guides → after_all
        T->>T: timers repetitivos, LoadInitialGuide, espera fin de combate, fase postcombat
    end
    T-->>M: "dead" ⇒ initialized=true, se quita el OnUpdate
```

Detalle por etapa:

| Etapa | Qué ocurre | Evidencia |
|---|---|---|
| Carga de archivos | Marcas de tiempo `___ZGV_TIMESTAMP_*` y medición de memoria con `collectgarbage("count")` | `files-Forever.xml:3-7,132-138`, `Libs/Libs.xml:3-5` |
| `OnInitialize` | Crea `ZGV.db` (AceDB), incrementa `global.sv_version` (contador de cargas, no versión de esquema), registra opciones/defaults, minimapa, modo mantenimiento con Shift, inicializa estado en memoria (colas de quests, intervalos de completado), skin y frame, hookea `Minimap:GetChildren` y cinemáticas, arranca LibRover | `ZygorGuidesViewer.lua:263-461` |
| `OnEnable` | Registra eventos (regen, zonas, loading screen, cinemáticas, taxi, items, level up, criterios), hooks de pines del mapa para sugerir guías, enlaza `Log.entries` a `db.char.debuglog`, activa BETA | `ZygorGuidesViewer.lua:463-577` |
| `StartupStep` | Llamado por `MasterFrame` en cada `OnUpdate`; espera a que exista `player`/fin de pantalla de carga; crea la coroutine y la reanuda con presupuesto adaptativo (FPS<40 ⇒ 5 ms, <60 ⇒ 10 ms, si no 20 ms; 100 ms si "cargar guías completas") | `ZygorGuidesViewer.lua:1057-1134`, `MasterFrame.lua:5-10` |
| `_StartupThread` | Puntos de control `waitformaint(...)`; arranque de Pointer/Foglight/LibTaxi; fases de módulos `before_guides`, `after_guides`, `after_all`, `postcombat`; carga de guías; timers `TryToCompleteStep` (0.1 s) y `CacheCurrentMapID` (1 s); mensaje `ZGV_GUIDES_PARSED`; guía inicial; si hay combate, espera; comprobación de licencia; asistente de configuración | `ZygorGuidesViewer.lua:821-1022` |
| Carga de guías | Poda guías baneadas/beta; carga primero la guía actual ("fast start"); `ParseHeader` de todas (y `Parse` completo opcional); agrupa por ruta `Categoría\\Sub\\Título`; enlaces múltiples; parsea guías en pestañas; calcula `endlevel`; ordena; **inutiliza `RegisterGuide`** al terminar | `ZygorGuidesViewer.lua:613-733` |

### 2.3 Patrón de registro de "módulos"

No hay un registro de módulos formal. `Modules.lua` es en realidad un contenedor de tres utilidades
sueltas (asistente de checklist de oro, Housing de Retail, captura de gossip) (`Modules.lua:6-7,595,655`).
El mecanismo real es la lista `ZGV.startups`:

| Campo | Significado | Evidencia |
|---|---|---|
| `[1]` / `name` | Nombre legible (no único: hay dos `"PlayerHousing setup"`, uno es en realidad el handler de gossip) | `Modules.lua:649,687` |
| `[2]` / `func` | Función de arranque; puede hacer `yield` | `ZygorGuidesViewer.lua:774-817` |
| `after` | Nombre(s) de otros startups o flags sintéticos (`guides_loaded`, `all`) | `ZygorGuidesViewer.lua:853-892`, `Parser.lua:3050`, `QuestDB.lua:564` |
| `postcombat` | Solo corre fuera de combate | `ActionBar.lua:845`, `Pointer.lua:6647` |
| `id` | Alias para `after` | `GoldUI/Gold.lua:330` |

Algoritmo (`ZygorGuidesViewer.lua:850-902`): por cada fase se hacen hasta 20 pasadas ejecutando los
startups cuyas dependencias estén cumplidas; al final, cualquier startup no ejecutado lanza error.
Cada startup corre en su propia coroutine con su presupuesto y medición de perfil.

Registros detectados (≈50): ActionBar, Announcements, BugReport (x2), Chain Parser, Auctiontools (x2),
Gold scan, InitialFlightPaths, Map preview, Professions, Talent Advisor, CreatureDetector, Dungeons,
Faction (x2), itemcache, Kill tracking, Gold, Goldguide, Servertrends, Guide events, Guide Menu (x2),
InventoryManager, ItemScore, Item-Quest, POI map icon, Housing, Gossip, NC2, Options popup, Parser
ConditionEnv, POI hooks, Pointer additional, QAA, Quest DB, QuestTracking, Skills, Sync, Guide tabs,
Telemetry, Dataminer, UiWidgets, WhoWhere, Widgets (grep `tinsert(ZGV.startups` en todo el árbol).

### 2.4 Despacho de eventos

| Mecanismo | Descripción | Evidencia |
|---|---|---|
| `AddEventHandler(evento, handler)` | Lista de handlers por evento; registra en AceEvent solo con el primer handler. Handler puede ser función, nombre de método, `{obj,"método"}`, `{obj,func}` o `true` (llama `ZGV:EVENTO`) | `ZygorGuidesViewer.lua:1156-1227` |
| `AddMessageHandler(msg, handler)` | Igual sobre mensajes internos AceEvent (`SendMessage`) | `ZygorGuidesViewer.lua:1173-1178` |
| Mensajes internos | ≈33 nombres: `ZGV_LOADING`, `ZGV_GUIDES_PARSED`, `ZGV_INITIAL_GUIDE_LOADED`, `ZGV_STEP_CHANGED`, `ZGV_GOAL_COMPLETED`, `GUIDE_CHANGED`, `SKIN_UPDATED`, `LIBROVER_INITIALISED`… (sin prefijo uniforme) | grep `SendMessage("` |
| `DelayedRun` | Ejecuta una función una vez cuando ocurra un evento, un mensaje (`"MSG x"`), o cuando una función-condición devuelva verdadero (sondeo en OnUpdate) | `Functions.lua:755-850` |
| Frames propios | 13 archivos registran eventos en frames propios fuera del bus central (Pointer, GoldUI Scan/Auctiontools con 14 cada uno, MacroGuide…) | grep `:RegisterEvent(` |
| Desregistro | Quitar el último handler **no** desregistra el evento (`ZygorGuidesViewer.lua:1188-1194`) | — |
| Aislamiento de errores | Ninguno: un handler que falla corta la cadena del resto | `ZygorGuidesViewer.lua:1219-1222` |

**⚠ Forever** El addon conserva un handler `COMBAT_LOG_EVENT_UNFILTERED` (sin registrar; la línea de
registro está comentada) (`ZygorGuidesViewer.lua:495,5006-5014`). En Forever registrar CLEU lanza error,
así que AzerothRoute debe impedirlo en el propio bus. El conteo de kills ya usa `CHAT_MSG_COMBAT_XP_GAIN`
con guarda de secret value (`Functions.lua:2385-2436`).

### 2.5 Timers, OnUpdate y trabajo cooperativo

| Mecanismo | Uso | Evidencia |
|---|---|---|
| AceTimer `ScheduleRepeatingTimer` | Completado de pasos cada 0.1 s; mapa actual cada 1 s; checklist cada 2 s | `ZygorGuidesViewer.lua:947-948`, `Modules.lua:75-79` |
| `UpdateCentral` | Un frame con lista de handlers OnUpdate + ocultación de popups en `GLOBAL_MOUSE_UP` | `ZygorGuidesViewer.lua:1232-1294` |
| `EventDelayFrame` | OnUpdate permanente que sondea `DelayedRun`/`TimedDelayedRun` (resolución de 1 s con `time()`) | `Functions.lua:755-850` |
| `Timerize` + Promises | Frame que reanuda coroutines arbitrarias cada frame y procesa "promesas" | `Functions.lua:1765-1800` |
| `Throttler` | Limita llamadas por identificador con reintento diferido | `Functions.lua:2528-2563` |
| `safe_yield` / `coroutine_safe_pcall` | Detecta si se puede hacer yield inspeccionando `debugstack`; simula pcall con coroutine | `Functions.lua:2110-2137` |
| Contadores de uso | `ScheduleTimer/C_Timer` en ≥20 archivos; `SetScript("OnUpdate")` en ≥15 archivos | grep |

Lección: hay **cuatro planificadores distintos** (AceTimer, UpdateCentral, EventDelayFrame, Timerize)
más OnUpdates sueltos. AzerothRoute debe tener uno solo (ver 10-core RF-10-07/08).

### 2.6 SavedVariables y perfiles

TOC: `## SavedVariables: ZygorGuidesViewerClassicSettings`; la línea per-character está desactivada
(`ZygorGuidesViewerForever.toc:6-7`). En código, Retail usaría otro nombre (`ZygorGuidesViewer.lua:264-268`).
AceDB organiza la tabla así:

| Sección AceDB | Clave | Contenido principal (defaults en `Options.lua:4493-4720`) |
|---|---|---|
| `char` | `"Nombre - Reino"` | guía y paso actual (`guidename`, `step`), `guides_history`, `stephistory`, `guidestephistory`, `tabguides`, `taxis`, `RecipesKnown`, `cookingMasteries`, `learnedskills`/`bannedskills`, `completedDailies`, `debuglog` (hasta 500 líneas), flags `maint_*`, `telemetry`, `checks`, `talentbuilds`, `favourites`, `questrewards`, datos de gear/upgrades |
| `realm` / `factionrealm` | reino | `characters[nombre]` (statweights/gear de alts), `bankdata` |
| `global` | — | `gii_cache` (caché de items entre sesiones, expira a 7 días), `gii_cache_lang`, `bugreports`, `storedguides`, `bannedtoasts`, `travelmode`, `saw_tutorial`, `sv_version` |
| `profile` | nombre de perfil | cientos de opciones de UI/navegación/oro/debug (`debug_flags` con color por categoría), `frame_anchor`, `skin`, `arrowskin`, flags de migración (`tmp__was_starlight`, `singlecolorants__renamed`) |
| `profiles` / `profileKeys` | — | gestionado por AceDB |

Sistema de perfiles (`Config.lua:6-69`, `Options.lua:2320-2500`, `Options.lua:4452-4490`):

1. En el primer arranque se busca un perfil marcado `is_default`; si no existe se crea uno con el
   **nombre del personaje** y se marca `usernamed`.
2. Se eliminan automáticamente los perfiles genéricos de AceDB que no difieren de los defaults.
3. Operaciones: seleccionar, marcar por defecto, crear (copia del actual), borrar, **reset** (reaplica
   defaults por grupos de opciones y fuerza `ReloadUI`).
4. `OnProfileChanged` ⇒ `ProfileSwitch()` reposiciona frame, flecha, minimapa, oro.

"Migraciones" (`Options.lua:4746-4878`): bloque imperativo en `Options_RegisterDefaults` que fuerza
valores ("opciones que ya no se pueden cambiar"), convierte formatos (`debug_flags` booleano → tabla,
`singlecolorants` → `multicolorants`), mueve pesos de stats de `profile` a `realm/factionrealm`
(flag `statweightsmoved`) y aplica cambios de una sola vez con flags `tmp__*`. Sin número de versión,
sin orden garantizado, sin respaldo. `global.sv_version` solo cuenta cargas (`ZygorGuidesViewer.lua:272`).

### 2.7 Opciones y comandos

- Las opciones se definen como árboles AceConfig por grupo (`cover`, `display`, `stepdisplay`,
  `automation`, `actionbuttons`, `travelsystem`, `maps`, `gear`, `itemscore`, `gold`, `notification`,
  `extras`, `zta`, `profile`, `about`, y seis grupos `debug*` + `dev`) (`Options.lua:259-4427`).
  Cada grupo registra un comando de chat (`/zygor`, `/zgdisplay`, `/zgtravel`…) vía AceConfigCmd
  (`Options.lua:195-209,4906-4911`). Los defaults se extraen de campos `_default` de cada opción
  (`Options.lua:4882-4894`).
- `/zygor show|hide|options|way|debug|profiler|debugflag…` y alias `/zw` (`Options.lua:259-330,5049-5050`).
- **⚠ Forever** El grupo de Talent Advisor solo se registra para Classic/TBC/WotLK/Cata, no para Forever
  (`Options.lua:2312-2316`): la UI de opciones del asesor no está cableada en Forever.

### 2.8 Logging, depuración y errores

| Componente | Comportamiento | Evidencia |
|---|---|---|
| `ZGV.Log` | Buffer circular de 500 líneas con marca horaria; se persiste en `db.char.debuglog`; modo "loud" a chat | `Log.lua:1-66`, `ZygorGuidesViewer.lua:544-545` |
| `ZGV:Debug(msg,...)` | Solo con `profile.debug`; prefijos `&flag` filtran por categoría con color; `_PUSH/_POP` de profundidad; opcionalmente muestra el llamador vía `debugstack` | `ZygorGuidesViewer.lua:4752-4898` |
| `ZGV:Print` | Escribe en `ChatFrame1` solo si `profile.noisy` o `force` | `ZygorGuidesViewer.lua:3161-3195` |
| `ZGV:Error` / `ErrorThrow` | Imprime y acumula en `ZGV.ParseLog` (mostrado como volcado tras cargar guías) | `ZygorGuidesViewer.lua:5450-5465`, `707-709` |
| `ErrorLogger.lua` | Reemplazaba `seterrorhandler` global para capturar errores; **desactivado** (`do return end`) y no cargado | `ErrorLogger.lua:2,224-233` |
| `BugReport.lua` | Genera un informe extenso (flavor, jugador, ubicación, profesiones, viaje, paso), hace `Screenshot()`, guarda volcados en `global.bugreports` con cabecera `bug_report_sent=0` para que un **cliente externo** los suba; poda a 7 días; también feedback por paso y valoración de guías | `BugReport.lua:461-1020,948-984` |
| `TestFramework.lua` | Micro-framework `test/assertError/assertSuccess` activado por `ZGV.UseUnitTesting` (falso); no hay tests reales | `TestFramework.lua:1-82`, `ZygorGuidesViewer.lua:43-45` |
| Profiler | `ZGV.Profiler` con CPU/memoria por etiqueta, `startuptimes` y `startuptimestamps` | `Functions.lua:1552-1676`, `ZygorGuidesViewer.lua:1024-1055` |
| Modo mantenimiento | Shift en login abre `MaintenanceFrame` para desactivar etapas `maint_*` del arranque | `ZygorGuidesViewer.lua:320-332`, `MaintenanceFrame.xml:104-113` |

### 2.9 Telemetría, sincronización y licencias

| Subsistema | Qué hace | Evidencia |
|---|---|---|
| Telemetry | Registra eventos de uso (arranque, versión, guías cargadas, clicks, estado de ventana, pasos completados por minuto, escala de UI) en `db.char.telemetry` con caducidad de 7 días | `Telemetry.lua:35-202` |
| Dataminer | Con el paso actual, captura opciones de gossip elegidas por el jugador para enriquecer guías | `Telemetry.lua:205-365` |
| Sync | Compartición de guía en grupo (maestro/esclavo, "magnetic sync"): paquetes `GS/SR/SQ/SD/SS/SL/SE/MS` comprimidos con LibDeflate vía AceComm canal PARTY, prefijo propio | `Sync.lua:8-48,1013-1030` |
| Licencias | Tablas de claves por tipo de guía/tier/facción y fecha de expiración; verificación de integridad con un motor externo `GenericZygorLicenceEngine`; popup de "suscripción expirada" | `Licence.lua:1-107`, `Functions.lua:1415-1530` |

Notas:

- No hay comunicación directa con servidores de Zygor desde Lua (imposible en WoW). Los datos
  (`bugreports`, `telemetry`, precios de servidor de `GoldUI/ServerTrends.lua`) salen/entran a través de
  la **SavedVariable**, que el cliente de escritorio de Zygor lee y escribe fuera del juego.
- **⚠ Forever** Sync ya se autodesactiva en instancias en Retail/Forever (`Sync.lua:1004-1006`) y obtiene
  nombres de unidad con guardas de secret value y `UnitNameUnmodified` (`Sync.lua:50-60`).

### 2.10 Localización

- `ZygorGuidesViewer_L(nombre, locale, tabla|función|texto)` global: crea espacios (`Main`, `G_string`,
  `NPCs`, `Quests`, `Guides`, `Specials`) con metatabla que devuelve la clave si falta traducción
  (`Localization/Base.lua:6-46`). Admite un formato de texto `clave === valor` (`Base.lua:22-31`).
- `Core_<locale>.lua`: textos de UI y **patrones de tooltip para ItemScore** (`Core_esES.lua`).
  `Core_enUS.lua` pesa 140 KB; el resto 3-4 KB (traducciones parciales).
- `Localization-Forever/`: nombres de **NPC por ID** (≈27 500 entradas en enUS) y **títulos de quest por
  ID** (≈26 000) para 10 idiomas: 16 MB. `NPCs_enUS.lua` carga siempre (sin guarda de idioma) como base.
- `Localizers.lua`: nombre de NPC = caché de tooltip (`C_TooltipInfo` con GUID sintético) con fallback a
  la tabla; descarta valores secretos (`Localizers.lua:13-42`); datos de quest desde tooltip de hyperlink
  (`Localizers.lua:67-133`).
- Defecto detectado: las guardas de `NPCs_ptbr.lua`/`Quests_ptBR.lua` comparan con `"ptbr"` en
  minúsculas, por lo que nunca cargan en clientes `ptBR`.

### 2.11 Librerías embebidas

Orden de carga: `Libs/Libs.xml` y después `Libs-Forever/Libs.xml` (TOC). Varias librerías están
**forkeadas con sufijo** (`-Z`, `-ZGV`) para no colisionar con otras copias.

| Librería | Tamaño | Uso en ZGV | Decisión AR |
|---|---|---|---|
| LibStub | 4 KB | Registro de librerías | Mantener si se embebe alguna lib |
| CallbackHandler-1.0 | 9 KB | Base de AceEvent/AceComm | Solo si se adopta una lib que la requiera |
| AceAddon-3.0 | 33 KB | Ciclo de vida del addon y de sub-addons | Reemplazar por core propio (RF-10-03) |
| AceEvent-3.0 | 9 KB | Eventos y mensajes | Reemplazar por bus propio |
| AceTimer-3.0 | 13 KB | Timers | Reemplazar por `C_Timer` + scheduler |
| AceHook-3.0 | 21 KB | Hooks en ItemScore, oro, núcleo | `hooksecurefunc` directo |
| AceConsole-3.0 | 13 KB | Comandos de chat | Registro propio de slash |
| AceDB-3.0 / AceDBOptions-3.0 | 33 + 25 KB | SavedVariables, perfiles | Reemplazar por store propio versionado |
| AceConfig-3.0-Z (Registry/Dialog/Cmd) | 116 KB | Árbol de opciones, UI y comandos | Ver 70-ui-shell (Settings API nativa) |
| AceGUI-3.0-Z | 292 KB | Widgets de opciones, informes, oro | Ver 70-ui-shell |
| AceLocale-3.0 | 9 KB | Solo TitanZygor (no cargado) | Descartar |
| AceComm-3.0 | 37 KB | Sync en grupo | Descartar en v1 |
| LibDeflate | 150 KB | Compresión de paquetes Sync | Descartar en v1 |
| LibHash-1.0 | 100 KB | NotificationCenter | Descartar |
| LibGraph-2.0(-Z) | 228 KB | Widgets de oro/tokens | Descartar |
| LibGratuity-3.0 | 18 KB | Escaneo de tooltip (fallback si no hay `C_TooltipInfo`) | Descartar: Forever tiene `C_TooltipInfo` |
| LibBabble-SubZone/Faction/CreatureType | 4.5 MB + 167 KB + 68 KB | Traducción de nombres de zona/facción/tipo | Descartar: usar IDs (`uiMapID`, factionID) |
| HereBeDragons-2.0 (+Pins) "-ZGV" | 120 KB | Coordenadas y pines en mapa/minimapa | Evaluar versión upstream (30-navigation) |
| LibTaxi-1.0 (base + Forever) | 81 + 30 KB | Datos y estado de rutas de vuelo | Rediseñar en 30-navigation |
| LibRover-1.0 (base + Forever) | 298 + 62 KB | Pathfinding multi-modo, caches por facción | Rediseñar en 30-navigation |
| UIDropDownFork + EasyFork | 66 KB | Menús desplegables propios (evitar taint del dropdown de Blizzard) | Usar `MenuUtil`/menús modernos (70-ui-shell) |
| LibBetterBlizzOptions-1.0 | 9 KB | Comentada en XML | Descartar |

---

## 3. Orden de carga

1. `ZygorGuidesViewerForever.toc`: `Libs\Libs.xml` → `Libs-Forever\Libs.xml` → `Retrofit.lua` →
   `Localization\Localization.xml` → `Localization-Forever\Localization.xml` → `files-Forever.xml`
   (`ZygorGuidesViewerForever.toc:22-29`). `Bindings.xml` lo carga el cliente automáticamente.
2. `files-Forever.xml` (`files-Forever.xml:9-131`), resumido por bloques:
   1. Núcleo: `ZygorGuidesViewer.lua`, `Tooltips.lua`, `Licence.lua`, `Modules.lua`, `Ver.lua`, `Class.lua`, `Functions.lua`, `UiWidgets/`.
   2. Forever temprano: `Code-Forever/TalentAdvisor(.lua, -Data.lua)`.
   3. Servicios: `BugReport`, `Parser`, `Options`, `Waypoints`, `Log`, `Localizers`, `QuestTracking`, `Faction`, `Code-Forever/Profession`, `Dungeons`, `Announcements`, `QuestAutoAccept`, `QuestDB` + `Code-Forever/QuestDB`.
   4. Motor de guías: `Guide`, `MacroGuide`, `Step`, `Goal`, `Code-Forever/PetBattle`, `Config`, `Tutorial`, `StaticPopups`, `NotificationCenter`, `Skills`.
   5. Navegación: `MapCoords`, `Pointer`, `Code-Forever/PointerMap`, plantillas, `Arrows/`, `Foglight`.
   6. UI: `MasterFrame.xml`, `MaintenanceFrame.xml`, `Skins`, `ZygorMapIcon`, `GuideMenu(-View)`, `Data-Forever/GuideMenu-Home|Featured`, `Tabs`, `Templates.xml`, `MagicKey`, `ActionBar`, `CreatureDetector`.
   7. Ítems: `Code-Forever/Item-DataTables`, `Data-Forever/Item-Statweights`, `Item-ItemScore` (+Forever), `Item-Upgrades`, `Item-GearFinder` (+Forever), `Item-Quest`.
   8. Oro y datos: `GoldUI/`, `Code-Forever/GoldUI/`, `Data-Forever/data.xml`, `Poi`.
   9. Guías: `Guides-Forever/Autoload.xml`, `GuideSorting`.
   10. Cola: `WhoWhere`, `Inventory`, `Code-Forever/InitialFlightPaths`, `TestFramework`, `Libs/HBDragons.lua`, `Sync`, `Telemetry`, `Widgets(.lua, /)`, `ChainsParser`, `Data-Forever/Chains`.
3. Patrón "override": los archivos de `Code-Forever/` se cargan **después** del archivo genérico homónimo
   y redefinen métodos sobre la misma tabla (p. ej. `Item-ItemScore.lua` → `Code-Forever/Item-ItemScore.lua`
   reemplaza la lectura de habilidades de equipo con `C_SkillInfo`) (`Code-Forever/Item-ItemScore.lua:1-15`).

---

## 4. Inventario de archivos y carpetas

Tamaños en bytes (archivo) o en disco (carpeta). "Unidad" = analizado en profundidad en este documento;
el resto se describe por nombre, tablas que define y puntos de registro (rol inferido, a confirmar en la
spec correspondiente).

### 4.1 Núcleo e infraestructura (unidad de 10-core)

| Archivo | Tamaño | Rol |
|---|---|---|
| ZygorGuidesViewerForever.toc | 999 | Metadatos, SV, orden de carga, Addon Compartment |
| files-Forever.xml | 3 741 | Orden de carga del código Forever |
| ZygorGuidesViewer.lua | 208 830 | Objeto ZGV, arranque, eventos, registro de guías, foco/salto/completado de pasos, frame principal, debug |
| Modules.lua | 26 034 | Cajón: checklist de oro (IntroWizard), Housing (Retail), captura de gossip |
| Functions.lua | 83 858 | Utilidades (`ZGV.F`), ChainCall, DelayedRun, caché de items, ItemLink, licencias, Profiler, Timerize/Promises, Throttler, kill tracking, `IsSecret` |
| Class.lua | 174 | Etiquetado de tipos `__CLASS` |
| Ver.lua | 231 | Versión/revisión |
| Retrofit.lua | 829 | Polyfills `C_Spell.GetSpellInfo/GetSpellCooldown` para flavors antiguos |
| Flavour.lua | 971 | Popup de flavor incorrecto (no cargado) |
| Licence.lua | 2 117 | Tabla de claves por tipo/tier/facción y fecha de expiración |
| Config.lua | 1 847 | Selección/creación de perfil inicial y limpieza de perfiles |
| Options.lua | 190 457 | Árbol de opciones AceConfig, defaults, perfiles, migraciones ad hoc, `/zw` |
| Log.lua | 1 554 | Buffer circular de log |
| ErrorLogger.lua | 6 688 | Captura global de errores (desactivado, no cargado) |
| BugReport.lua | 79 385 | Informes de bug, feedback por paso, valoración de guías, `ShowDump`, serializador |
| Telemetry.lua | 10 375 | Telemetría de uso y minado de gossip |
| Sync.lua | 40 399 | Sincronización de guía en grupo |
| Localizers.lua | 3 790 | Traducción de NPC/quests vía tooltip + tablas |
| TestFramework.lua | 2 454 | Micro-framework de tests (inactivo) |
| Bindings.xml | 1 256 | 5 bindings + 5 CLICK para botones de acción |
| MagicKey.lua | 853 | Indicador de "tecla mágica" (acción contextual) |
| MasterFrame.lua / .xml | 341 / 667 | Frame cuyo OnUpdate conduce el arranque |
| MaintenanceFrame.xml | 7 203 | UI del modo mantenimiento |
| Tooltips.lua | 1 993 | `TooltipScanner` (C_TooltipInfo o LibGratuity) |
| StaticPopups.lua | 18 938 | Popups genéricos (`PopupHandler`) |

### 4.2 Motor de guías y parser (→ 20-guide-engine, 21-parser)

| Archivo | Tamaño | Rol |
|---|---|---|
| Parser.lua | 101 442 | Parser del DSL, entorno de condiciones (`ConditionEnv`) |
| Guide.lua | 47 685 | Prototipo Guide, ciclo de vida, `GuideFuncs` |
| Step.lua | 29 933 | Prototipo Step |
| Goal.lua | 192 799 | Tipos de goal y completado |
| MacroGuide.lua | 17 411 | Guías de macros |
| GuideSorting.lua | 2 322 | Orden de categorías del menú |
| ChainsParser.lua | 8 118 | Cadenas de quests |
| Tutorial.lua | 15 530 | Tutorial in-game |
| Announcements.lua | 1 818 | Anuncios |
| Waypoints.lua | 11 955 | Waypoints de pasos |

### 4.3 Navegación (→ 30-navigation)

| Archivo / carpeta | Tamaño | Rol |
|---|---|---|
| Pointer.lua | 240 849 | Flecha, marcadores, rutas animadas, integración LibRover |
| Code-Forever/PointerMap.lua | 5 814 | Vista previa de mapa (Forever) |
| PointerMarkerTemplates.xml | 10 556 | Plantillas de marcadores |
| MapCoords.lua | 44 392 | Conversión de coordenadas, mapas cósmicos |
| Foglight.lua | 7 707 | Revelado de zonas no exploradas |
| Poi.lua | 20 254 | Puntos de interés (raros, tesoros) |
| WhoWhere.lua | 18 799 | Búsqueda de NPC/servicios cercanos |
| Code-Forever/InitialFlightPaths.lua | 1 096 | Rutas de vuelo conocidas por raza al inicio |
| Arrows/ | 5.1 MB | Skins de flecha (Starlight, Stealth) |
| ZygorMapIcon.lua / .xml | 2 474 / 2 941 | Botón de minimapa |

### 4.4 Quests (→ 40-quest-system)

| Archivo | Tamaño | Rol |
|---|---|---|
| QuestTracking.lua | 21 742 | Estado del log, diarias, quests instantáneas |
| QuestDB.lua + Code-Forever/QuestDB.lua | 19 159 + 30 737 | Base de datos de quests y validez (ahora/futuro/nunca) |
| QuestAutoAccept.lua (+ Code-Forever 53 B vacío) | 12 559 | Auto aceptar/entregar **⚠ Forever** |
| Item-Quest.lua | 13 849 | Ítems de quest |
| CreatureDetector.lua / CreatureViewer.lua | 9 311 / 40 104 | Detección y visor 3D de criaturas (Viewer no cargado) |

### 4.5 Talentos, profesiones, facciones (→ 50, 51)

| Archivo | Tamaño | Rol |
|---|---|---|
| Code-Forever/TalentAdvisor.lua / -Data.lua | 15 750 / 18 501 | Asesor de talentos Forever |
| Guides-Forever/TalentAdvisor-Builds.lua | 29 866 | Builds por clase (listas de talentos por nivel) |
| Code-Forever/Profession.lua | 17 532 | Profesiones (Forever) |
| Skills.lua | 28 039 | Entrenamiento de habilidades |
| Faction.lua | 36 392 | Reputaciones |
| Dungeons.lua | 4 169 | Mazmorras |
| Code-Forever/PetBattle.lua | 357 | Mapeo especie→NPC (barrido de 6000 IDs al cargar) |

### 4.6 Ítems y equipo (→ 60-items-gear)

| Archivo | Tamaño | Rol |
|---|---|---|
| Item-ItemScore.lua + Code-Forever | 53 032 + 4 499 | Puntuación de ítems por pesos |
| Item-Upgrades.lua | 51 502 | Detección de mejoras |
| Item-GearFinder.lua + Code-Forever | 41 491 + 2 967 | Buscador de equipo por mazmorra |
| Code-Forever/Item-DataTables.lua | 18 544 | Tablas de stats/slots |

### 4.7 UI (→ 70-ui-shell)

| Archivo / carpeta | Tamaño | Rol |
|---|---|---|
| GuideMenu.lua / GuideMenu-View.lua | 31 601 / 60 785 | Menú de guías |
| Tabs.lua | 29 676 | Pestañas de guías |
| Skins.lua + Skins/ | 20 384 + 8.7 MB | Sistema de skins y texturas |
| Templates.xml | 14 339 | Plantillas de frames |
| UiWidgets/ | 180 KB | Widgets propios (botones, scroll, dropdown, tabla…) |
| Widgets.lua + Widgets/ | 38 229 + 188 KB | Widgets del home (oro, eventos, reinicios; muchos Retail) |
| NotificationCenter.lua | 27 007 | Centro de notificaciones / toasts |
| ZygorGuidesViewerMenuFrame.lua/.xml | 774 / 11 349 | Frame de menú antiguo (no cargado) |
| TitanZygor.lua/.xml | 11 378 / 906 | Plugin Titan Panel (no cargado) |

### 4.8 Inventario, oro, barra de acción (→ 80)

| Archivo / carpeta | Tamaño | Rol |
|---|---|---|
| Inventory.lua | 31 010 | Gestión de inventario/banco |
| ActionBar.lua | 34 215 | Barra de acción contextual (secure) |
| GoldUI/ | 169 KB | Guía de oro, tendencias de servidor |
| Code-Forever/GoldUI/ | ≈175 KB | Herramientas de subasta y escaneo (Forever) |

### 4.9 Datos (Data-Forever/, 2.1 MB)

| Archivo | Tamaño | Contenido |
|---|---|---|
| Tradeskill_Recipes.lua | 549 142 | Recetas |
| NPCModels.lua / ObjectModels.lua (+Extra, parse) | 527 142 / 297 784 | IDs de modelo para visores |
| Tradeskill_Status.lua | 264 723 | Estado/dificultad de recetas |
| QuestDBData.lua (+Season 13 B) | 129 745 | Datos de quests (prerrequisitos, etc.) |
| NPCData.lua | 110 857 | Datos de NPC |
| Skill_Training.lua | 94 093 | Entrenamientos por nivel |
| Foglight.lua | 40 335 | Datos de zonas exploradas |
| Chains.lua | 29 733 | Cadenas de quests |
| Item-Statweights.lua | 17 924 | Pesos de stats por clase/spec |
| LibRoverCache_ally/horde.lua | 10 268 / 10 786 | Caché de rutas precalculadas (cargada por Libs-Forever) |
| GuideMenu-Featured/Home.lua | 10 472 / 2 943 | Contenido del menú |
| Dungeons.lua, XPTable.lua, Phases.lua | 6 294 / 785 / 78 | Mazmorras, XP por nivel, fases |
| Gold/files.xml | 180 | Vacío |

### 4.10 Guías (Guides-Forever/, 47 MB)

| Carpeta | Tamaño | Contenido |
|---|---|---|
| Images/ | 42 MB | Imágenes `.blp`/`.tga` por zona y mazmorra para el menú |
| Leveling/ | 2.4 MB | Leveo Alianza/Horda/Común, completo + Trial |
| Professions/ | 1.3 MB | Profesiones (≈205 guías por facción) |
| Dungeons/ | 923 KB | Mazmorras + tablas de equipo por jefe (`ZygorGear*`) |
| Events/ | 240 KB | Eventos de calendario |
| Reputations/ | 112 KB | Reputaciones |
| Poi/ | 41 KB | Tesoros y raros (sets de puntos) |
| TalentAdvisor-Builds.lua | 32 KB | Builds de talentos |
| Includes/ | 29 KB | Plantillas reutilizables (en Forever, archivos casi vacíos) |
| PetsMounts/, Gold/, Titles/, Dailies/ | 18 / 25 / 4 / 3 KB | Mayormente cabeceras vacías (placeholders de catálogo) |

Recuento de registros por archivo (completo vs Trial), muestra representativa:

| Paquete | Completo (guías) | Trial (guías + placeholders) |
|---|---|---|
| Leveling Alianza | 67 | 3 + 64 |
| Leveling Horda | 66 | 3 + 63 |
| Dungeons Alianza / Horda | 70 / 71 | 6 + 64 / 5 + 66 |
| Professions Alianza / Horda | 205 / 203 | 37 + 168 / 37 + 166 |
| Events Alianza / Horda | 25 / 25 | 9 + 16 / 9 + 16 |
| Reputations Alianza / Horda | 15 / 15 | 0 + 15 / 0 + 15 |

Categorías de primer nivel del catálogo: `Leveling Guides`, `Dungeon Guides`, `Profession Guides`,
`Events Guides`, `Reputation Guides`, `GOLD` (y categorías vacías Pets/Mounts/Titles/Dailies).

**Hallazgos de contenido Forever** (relevantes para 04-esquemas-datos y la fase de datos): existen
zonas/razas nuevas respecto a vanilla (p. ej. una guía de inicio "Skyborne" en "Zephras Isle", archivo
`Leveling/ZygorLevelingCommonCLASSIC.lua`) y talentos no vanilla en las builds (p. ej. talentos de druida
feral de expansiones posteriores en `TalentAdvisor-Builds.lua`). La base de datos no puede asumirse
"Classic Era pura".

### 4.11 Localización

| Carpeta | Tamaño | Contenido |
|---|---|---|
| Localization/ | 193 KB | `Base.lua` (motor), `Core_<locale>.lua` x10, `Fallback.lua` |
| Localization-Forever/ | 16 MB | `NPCs_<locale>.lua` y `Quests_<locale>.lua` (≈0.8-1.2 MB cada uno) |

---

## 5. Patrón Trial vs completo y mutex

1. Cada paquete de guías se entrega en dos archivos: `...CLASSIC.lua` (completo) y `...CLASSICTrial.lua`.
   `Autoload.xml` carga **siempre el completo antes que el Trial** (`Guides-Forever/Autoload.xml:45-50` y siguientes).
2. Cada archivo empieza con guardas: existencia de ZGV, facción del jugador, y `ZGV:DoMutex("<clave>")`
   con una clave compartida por la pareja (p. ej. leveo Alianza). `DoMutex` devuelve verdadero si la
   clave ya fue tomada; en ese caso el archivo termina sin registrar nada (`ZygorGuidesViewer.lua:5202-5205`).
3. Resultado: si el usuario tiene el paquete completo, el Trial se ignora; si solo tiene el Trial, este
   registra unas pocas guías reales y el resto como **placeholders** (`RegisterGuidePlaceholder`) que
   aparecen en el menú con estado `MISSING` para incitar a la compra (`ZygorGuidesViewer.lua:4512-4535`).
4. Cada archivo fija `GuideMenuTier` (`"CLA"` completo, `"TRI"` Trial), usado por la tabla de licencias.
5. Hay 37 claves de mutex distintas (Leveling, Dungeon, Professions, Events, Reputations, Gold*, Pets*,
   Titles, Poi*, Gear, Scenario…).

**Decisión AR:** descartar. AzerothRoute no tiene niveles comerciales. Sí conservar la idea de "guía
declarada pero ausente" como **stub de catálogo** para paquetes de datos opcionales LoadOnDemand
(un paquete no instalado aparece en el menú con opción de habilitarlo). Ver 20-guide-engine.

---

## 6. Mapa de dependencias entre subsistemas

```mermaid
graph TD
    CORE[Núcleo ZGV<br/>arranque, eventos, timers, db] --> OPT[Options/Config<br/>AceDB + AceConfig]
    CORE --> LOC[Localización<br/>Localizers + tablas NPC/Quest]
    CORE --> LOG[Log/Debug/BugReport]
    PARSER[Parser + ConditionEnv] --> CORE
    PARSER --> FACTION[Faction]
    GUIDE[Guide/Step/Goal] --> PARSER
    GUIDE --> QT[QuestTracking]
    GUIDE --> QDB[QuestDB + QuestDBData]
    GUIDE --> SKILLS[Skills/Professions]
    GUIDE --> ITEMQ[Item-Quest]
    GUIDE --> POINTER[Pointer/Waypoints]
    POINTER --> ROVER[LibRover + LibTaxi]
    POINTER --> HBD[HereBeDragons-ZGV]
    POINTER --> MAP[MapCoords/Foglight/Poi]
    UI[Frame/Skins/Tabs/GuideMenu/NC] --> GUIDE
    UI --> OPT
    ITEMS[ItemScore/Upgrades/GearFinder] --> CORE
    ITEMS --> STATW[Item-Statweights]
    TA[TalentAdvisor] --> CORE
    AB[ActionBar/MagicKey] --> GUIDE
    INV[Inventory/Gold] --> ITEMS
    SYNC[Sync] --> GUIDE
    SYNC --> PARSER
    TEL[Telemetry/Dataminer] --> SYNC
    TEL --> GUIDE
    LIC[Licence] --> GUIDE
```

Acoplamientos problemáticos observados:

- `Options_RegisterDefaults` depende de `ZGV.Pointer.Icons` y `ZGV.ItemScore.Defaults` (`Options.lua:4728-4733,4848-4870`):
  los defaults del núcleo dependen de módulos de navegación e ítems.
- `Log:Add` escribe también en `ZGV.ItemScore.Logs` (`Log.lua:46-48`).
- `Telemetry` depende de `Sync` para saber el estado de grupo (`Telemetry.lua:112-116`).
- `BugReport` conoce Profesiones, LibTaxi/LibRover, paso actual: es un agregador de todo.
- El arranque llama explícitamente a Pointer/Foglight/LibTaxi antes de los módulos (`ZygorGuidesViewer.lua:834-838`).

---

## 7. Classic-legacy vs Forever-specific

| Ámbito | Legado Classic/multi-flavor | Específico Forever |
|---|---|---|
| Detección | Banderas por `WOW_PROJECT_ID` + temporadas Classic + build | `IsForever = WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` (`ZygorGuidesViewer.lua:53`); ≈41 ramas `IsForever` en 13 archivos |
| Código | Archivos raíz comunes a todos los flavors | `Code-Forever/` (11 archivos + GoldUI): TalentAdvisor, Profession, QuestDB, ItemScore/GearFinder (con `C_SkillInfo`), PointerMap, PetBattle, InitialFlightPaths, Auctiontools/Scan |
| Datos | — | `Data-Forever/`, `Guides-Forever/`, `Localization-Forever/`, `Libs-Forever/` (LibTaxi/LibRover + caches) |
| Polyfills | `Retrofit.lua` (C_Spell para Cata/Classic) | No necesarios en Forever (API moderna) |
| Retail-only en el árbol | Housing, Garrison, Chromie, Covenants, Delves, Remix, `C_PlayerChoice` (`Modules.lua:595-650`, `Functions.lua:687-750`, `Widgets/`) | Cargado pero inactivo en Forever (peso muerto) |
| Secret values | — | `ZGV.IsSecret`/`WillBeSecret` y guardas en Sync, Localizers, Telemetry, kill tracking (`Functions.lua:2565-2579`) |
| Marcadores de banda | Marcado de objetivos con iconos de raid | Desactivado en Retail/Forever (`ZygorGuidesViewer.lua:6225-6226`) |
| Comms en instancia | — | Sync bloqueado dentro de instancias (`Sync.lua:1004-1006`) |

Defectos notables en la capa Forever (útiles como lista de "no repetir"):

- `WillBeSecret` concatena cadenas con `+` en vez de `..` (error en tiempo de ejecución si se llega a ese camino) (`Functions.lua:2578`).
- `GetFlavourVersion` no reconoce Forever (`ZygorGuidesViewer.lua:64-89`).
- Guardas de idioma `ptbr` en minúsculas (sección 2.10).
- Dos startups con el mismo nombre (`Modules.lua:649,687`).
- `PetBattle.lua` itera 6 000 IDs en carga de archivo (`Code-Forever/PetBattle.lua:8-13`).

---

## 8. Comportamientos que no se pueden portar tal cual (⚠ Forever)

| Comportamiento Zygor | Motivo | Tratamiento AR |
|---|---|---|
| Auto aceptar/entregar quests (`QuestAutoAccept.lua`, defaults `autoaccept/autoturnin` en `Options.lua:4737-4738`) | Acción protegida en Forever | Solo asistir: resaltar y explicar (40-quest-system) |
| Handler de `COMBAT_LOG_EVENT_UNFILTERED` | Registrar CLEU lanza error | Prohibido en el bus (RF-10-05) |
| Reemplazo global de `seterrorhandler` (ErrorLogger) | Invasivo, rompe BugSack/otros | Captura local con `xpcall` (RF-10-15) |
| Override de `Minimap:GetChildren` (`ZygorGuidesViewer.lua:406-416`) | Modifica un frame de Blizzard: taint/"skin and inform" | Descartar |
| `/re` global (`ZygorGuidesViewer.lua:5018-5019`) | Contamina comandos de otros | Descartar |
| `SetBindingClick` dinámico de la tecla mágica (`ZygorGuidesViewer.lua:5022-5125`) | Cambiar bindings en combate es ilegal; frágil | Rediseño en 80 con `InCombatLockdown` |
| Marcadores de raid automáticos | Ya desactivado en Forever | Descartar |
| Banderas `Expansion_*` por build | Falsos positivos en Forever | Probes por API (RF-10-21) |
| Escaneo de tooltip con LibGratuity | No necesario (`C_TooltipInfo` existe) | `AR.Api.Tooltip` |
| Nombres de unidad sin guarda | Pueden ser secret strings | `AR.Api.SafeUnitName` (RF-10-22) |

---

## 9. Lecciones: qué conservar, qué rediseñar, qué descartar

### 9.1 Conservar (como idea, reimplementado)

1. **Arranque cooperativo por fases** con presupuesto de ms adaptativo a FPS y fases con dependencias
   (`before_guides` → `guides_loaded` → `all` → `postcombat`). Evita congelar la pantalla de carga.
2. **Parseo perezoso de guías**: registrar texto crudo al cargar, parsear cabecera al arrancar y cuerpo
   bajo demanda; "fast start" de la guía activa.
3. **Bus de eventos con múltiples handlers** por evento y mensajes internos.
4. **Caché persistente de ítems** con expiración e invalidación por idioma (`Functions.lua:867-936`).
5. **Modo mantenimiento/seguro** para desactivar etapas del arranque y diagnosticar.
6. **Profiler de arranque** con marcas de tiempo por etapa y memoria cargada.
7. **Registro de debug por categorías** con colores.
8. **Cola post-combate** para módulos que tocan frames protegidos.
9. **Volcado de diagnóstico** copiable (sin subida).

### 9.2 Rediseñar

1. Sistema de módulos declarativo con nombre único, dependencias, fases, aislamiento de errores y
   estado observable (en lugar de `tinsert(ZGV.startups, ...)` disperso).
2. Persistencia con **esquema versionado y migraciones numeradas**, defaults por metatabla (no copiar
   defaults dentro de la SV), SV por personaje separada, caches con límites.
3. Un único planificador (timers, throttling, jobs) y un único frame de eventos.
4. Localización: UI en archivos pequeños por idioma; nombres de NPC/quests vía API en runtime con
   caché, y paquetes de datos LoadOnDemand solo si hacen falta offline.
5. Datos y guías como addons LoadOnDemand (00-plataforma §4.3), no 60 MB cargados siempre.
6. Opciones con la Settings API nativa en lugar de AceConfig/AceGUI forkeados (70-ui-shell).
7. Capa `AR.Api` para todo acceso a API de Blizzard (probes, secret values, asincronía).

### 9.3 Descartar

1. Telemetría y Dataminer (privacidad; su único propósito era alimentar el cliente comercial).
2. Licencias, mutex Trial/completo, placeholders comerciales, popups de suscripción.
3. Hooks al cliente de escritorio vía SV (`bugreports` pendientes de subida, `ServerTrends` importados).
4. Código multi-flavor y Retail-only (Housing, Garrison, Remix, Covenants, Delves, Chromie).
5. Ace3 completo y forks `-Z`; LibBabble (4.7 MB), LibGraph, LibHash, LibGratuity.
6. Hacks globales (`Minimap:GetChildren`, `/re`, `seterrorhandler`, globales sin prefijo).
7. Sync en grupo en v1 (se puede retomar en una spec futura con `C_ChatInfo` y reglas de instancias).

---

## 10. Datos que deben trasladarse a otros documentos

| Destino | Dato |
|---|---|
| 02-arquitectura | Fases de arranque y presupuesto adaptativo; un solo bus/planificador; capas `AR.Api` → servicios → motores → UI; carga LoD de datos/guías |
| 04-esquemas-datos | Estructura de SV de Zygor (sección 2.6) como referencia; esquema propio en 10-core §Modelo de datos; caché de ítems con TTL 7 días e invalidación por idioma |
| 20-guide-engine | Registro `RegisterGuide(título, cabecera, texto)` con ruta jerárquica `Cat\\Sub\\Título`, `ParseHeader`/`Parse` perezoso, enlaces múltiples, placeholders → stubs LoD |
| 30-navigation | LibRover/LibTaxi con caches por facción precalculadas; HereBeDragons forkeado |
| 40-quest-system | Auto-accept imposible; validez de quest ahora/futuro/nunca (`Code-Forever/QuestDB.lua:1-15`) |
| 50-talent-advisor | Builds como listas ordenadas de nombres de talento por nivel; contenido no vanilla |
| 70-ui-shell | 17 grupos de opciones; Addon Compartment (`ZygorGuidesViewerForever.toc:18-20`, `ZygorGuidesViewer.lua:6185-6205`) |
