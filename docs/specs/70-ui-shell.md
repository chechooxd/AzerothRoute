# SPEC-70 · UI Shell (ventana principal, skins, tabs, navegador de guías, opciones)

> Proyecto **AzerothRoute** (`AR`). Cliente WoW Forever, interface 16001, API Mainline.
> Restricciones de plataforma: ver [00-plataforma-forever.md](../00-plataforma-forever.md).
> Este documento es un plano; no contiene código. Las referencias `archivo:línea` apuntan al
> addon de referencia `F:\addons\ZygorGuidesViewerForever` (solo lectura) y describen
> comportamiento observado, no código a copiar.

---

## 1. Propósito

Definir la capa de presentación completa de AzerothRoute: la ventana del visor de pasos, el
sistema de temas, las pestañas multi-guía, el navegador de guías, el panel de opciones, el centro
de notificaciones, el onboarding, los popups, los widgets de panel, los puntos de entrada
(minimap, compartimento de addons, LDB) y los atajos de teclado. Además, define la **librería de
componentes propia** (`AR.UI`) sobre la que se construyen todas las demás pantallas del addon
(talentos, profesiones, gear, inventario), sustituyendo a AceGUI/AceConfig, que no se usarán en v1.

## 2. Alcance

### Incluye

- Visor principal: lista de pasos, líneas de objetivo con icono/color por estado, paso actual,
  modos de visualización (N pasos / todos), modo mini, redimensionado, bloqueo, opacidad, escala,
  anclaje, ocultar en combate/mazmorra, barra de progreso.
- Sistema de skins/estilos basado en *design tokens*.
- Pestañas multi-guía persistentes.
- Navegador de guías (GuideMenu): inicio, categorías, búsqueda, recientes, sugeridas, favoritas,
  destacadas/novedades.
- Panel de opciones (inventario completo propuesto) y su integración con la Settings API de Blizzard.
- Centro de notificaciones (toasts + historial), tutorial guiado y asistente de primer arranque.
- Popups propios (cola, minimizar a notificación).
- Widgets de panel (dashboard) — selección reducida para v1.
- Botón de minimapa, Addon Compartment, objeto LibDataBroker (opcional), keybindings.
- Accesibilidad y localización de la UI.
- Librería de componentes `AR.UI` (atoms / molecules / organisms; contenedor–presentación).

### Excluye

- Lógica de guías, estados de goals y scoring → **20-guide-engine**.
- Flecha de navegación, líneas de mapa, pines → **30-navigation** (aquí solo sus opciones).
- Barra de acción de items de quest (botones secure) → **80-inventory-gold-actionbar**.
- Ventanas propias de talentos, profesiones, gear y oro → specs 50/51/60/80 (consumen `AR.UI`).
- Reporte de bugs con subida, valoración de guías, telemetría, licencias y compartición
  maestro/esclavo de Zygor (`BugReport.lua`, `Licence.lua`, `Telemetry.lua`, `Sync.lua`): fuera de v1.
- Arte final: AzerothRoute debe producir **sus propios assets** (texturas, iconos, logo, fuentes con
  licencia libre). No se reutiliza ningún `.tga`/`.blp` de Zygor (propietarios).

## 3. Referencia Zygor

| Área | Evidencia | Comportamiento observado |
|---|---|---|
| Marco maestro | `MasterFrame.xml:3-9`, `MasterFrame.lua:5-10` | Frame raíz 40×40 movable/resizable/clamped; su `OnUpdate` dirige el arranque por pasos (`StartupStep`) mientras `ZGV.loading`. |
| Visor (skin) | `Skins/Default/ViewerFrame.lua:1228-1890`, `ViewerFrame.xml` (772 líneas) | Mixin `ZGV_DefaultSkin_Frame_Mixin`: pools de pasos (`:1429`), `AddStep` (`:1474`), `OnUpdate` (`:1536`), `OnSizeChanged` (`:1696`), rueda de ratón (`:1751`), `ResetWindow` (`:1787`), estados especiales `loading`/`select`/`normal` (`:1811-1887`). |
| Paso | `ViewerFrame.lua:56-640` | Mixin de paso: `Render` (`:230`), líneas por goal, borde de paso actual (`:593`), fondo por estado (`:602-640`), arrastre (`:187`). |
| Línea de goal | `ViewerFrame.lua:648-1125` | Icono por estado/acción (`ShowGoalIcon` `:815-866`), fondo por estado con degradado de progreso (`ShowGoalBackground` `:868-960`), flash de completado (`:937`), cabeceras, subtítulos, "loadguide" (`:999`). Estados: `passive`, `incomplete`, `complete`, `impossible`, `obsolete`, `warning`, `hidden`. |
| Render global | `ZygorGuidesViewer.lua:2637-2820` | `UpdateFrame` → `DoUpdateFrame`; temporizador de 0.01 s desactivado ("bandaid bypass" `:2638`). Ventana de pasos `showcountsteps` (0 = todos) `:2705-2716`. |
| Escala/anclaje/resize | `ZygorGuidesViewer.lua:2822-3040` | `SetFrameScale` (`:2822`), `ReanchorFrame` crece hacia arriba o abajo (`resizeup`, `:2827-2863`), `ResizeFrame` con altura máx. de contenido 600 (`:2875-2900`), autoresize si no `fixedheight` (`:2923`). |
| Combate | `ZygorGuidesViewer.lua:3438-3500` | `hideincombat`: fundido a 0 al entrar en combate, restauración al salir; acciones diferidas un frame porque `InCombatLockdown()` aún no refleja el estado. |
| Barra de progreso | `ViewerFrame.lua:1141-1222` | Modos `steps`/`quests`/`exp`, clic rota modo; color de XP según descanso (`GetRestState`). |
| Botones de título | `ViewerFrame.lua:1919-2290` | Lock, Settings (menú), Additional, Prev/Next, Help, Report, Share, Mini (toggle `showinlinetravel` `:2238`), Close (desactiva `enable_viewer` `:2273`). |
| Resizer | `ViewerFrame.lua:2332-2378` | Mixin de agarradera con resaltado. |
| Skins | `Skins.lua:7-160`, `Skins/Default/Skin.xml` | Skin → estilos con herencia (`AddStyle(id,name,inherit)` `:19`), getters con fallback (`StyleProto:GetProp` `:140`). `SetSkin` (`:106`) alterna variantes `-glass` según toggle de opacidad (`:117-121`). Estilos: Starlight, Starlight-glass, Stealth, Stealth-glass, Midnight. |
| Tokens de estilo | `Skins/Default/Stealth/Style.lua:1-50` | Colores (`Accent` `#fe6100`), tamaños (`TitleButtonSize`, `TopHeight`, `StepNumFontSize`), backdrops, `StyleAceGUI`. |
| Sets de iconos | `Skins.lua:165-711` | Atlas de iconos por nombre (pestañas, menú, líneas de paso, botones de título, botones flotantes) con `AssignToTexture/AssignToButton`. |
| Pestañas | `Tabs.lua:12, 111-160, 509-1018` | Límite duro 30 (`:12`); persistencia en `db.char.tabguides`; pestañas especiales; menú "restantes"; arrastre; marca de completado (`:989`). |
| GuideMenu (vista) | `GuideMenu-View.lua:384-400, 1108-1695` | Ventana `DIALOG`, arrastrable, cerrable con ESC (`UISpecialFrames` `:399`). Home con widgets (`:1167`), Featured (`:1254-1600`), menú de secciones, opciones embebidas en columna ancha vía AceGUI (`:765`, `:1643-1695`). |
| GuideMenu (lógica) | `GuideMenu.lua:101-986` | Home, búsqueda (≥2 caracteres, `quest:<id>` `:114-212`), historial de búsqueda en `db.char.searchhistory` (`:218-248`), carpetas (`:313`), recientes (`:400`, `gmnumrecent`), sugeridas (`:445-500`), favoritas (`db.char.favourites` `:501`), detalle de guía/quest/carpeta (`:805-930`), "solicitar guía" (`:32-76`). |
| Datos Home/Featured | `Data-Forever/GuideMenu-Home.lua:6-62`, `GuideMenu-Featured.lua` | Mensajes de bienvenida, texto de widget, *Bulletin* (changelog con enlaces a guías), secciones destacadas por temporada con `hideif`. |
| Opciones | `Options.lua:195-4450` | AceConfig con grupos registrados también como slash (`AddOptionGroup` `:195`). Registro en Blizzard (`:4941-4955`), reset por grupo (`:4896`), `SetOption` vía AceConfigCmd (`:4997`). |
| Notificaciones | `NotificationCenter.lua:184-820` | Entradas por tipo (`AddEntry` `:314`), cola (`:607`), persistencia en `db.char.savednotifications` (`:220`), disparadores (eventos de calendario, reset diario/semanal, orientación) (`:660-820`), hashes para no repetir bienvenida (`:679-699`). |
| Tutorial | `Tutorial.lua:285-535` | Recorrido por posiciones `guideviewer → steps → arrow → actionbar → model → help`, tooltip posicionado con recursión de colocación (`:216-284`). |
| Popups | `StaticPopups.lua:52-522` | Popups propios con aceptar/rechazar/más/minimizar a NC, cola (`QueuePop` `:461`). |
| Widgets | `Widgets.lua:23-1304`, `Widgets/files.xml`, `Templates.xml:64-216` | Rejilla con tamaños discretos, fijar/flotar, modo configuración, export/import (`:746-810`). 10 widgets marcados `valid = ZGV.IsRetail` (no aplican). `gold.lua:35`, `tokens.lua:26` usan LibGraph. |
| Toolkit | `UiWidgets/Main.lua:20-50` + 18 archivos | Fábrica `UI:Create(type,parent,name)`, `UI.SkinData`; Button, DropDown, EditBox, ProgressBar, ScrollTable, SuggestBox, ToggleButton, etc. |
| Minimap | `ZygorMapIcon.xml:3`, `ZygorMapIcon.lua:39-96` | Botón hijo de `Minimap`, arrastrable libremente, spinner de carga; clic izq. abre NC (si activo) o visor. |
| Compartimento | TOC `AddonCompartmentFunc*`, `ZygorGuidesViewer.lua:6185-6205` | Clic izq. toggle visor, otro botón abre opciones; tooltip con versión. |
| Titan | `TitanZygor.lua:4-60` | Plugin Titan Panel que muestra paso actual vía mensajes `ZGV_STEP_CHANGED`. |
| Keybindings | `Bindings.xml:1-23` | Toggle visor, paso anterior/siguiente, waypoint anterior/siguiente, 5 botones de la action bar (`CLICK ZygorABn`). |
| Mantenimiento | `MaintenanceFrame.xml:3-30` | Diálogo legacy con checkboxes (backdrop de Blizzard). |
| Localización | `Localization/Core_*.lua` (10 locales) | Claves `L['opt_*']`, `L['widget_<id>_name']` (`Widgets.lua:29`), `L['guidetutorial_<pos>']`. |

### 3.1 Comportamientos de Zygor que NO se portan tal cual

| # | Comportamiento Zygor | Motivo | Decisión AR |
|---|---|---|---|
| X1 | Opciones con AceConfig/AceGUI embebidas en GuideMenu (`GuideMenu-View.lua:765`, `Options.lua:4906-4955`) | Sin Ace3 en v1 | Esquema de opciones declarativo propio + renderer `AR.UI` + registro en `Settings` API de Blizzard (ver §7.6). |
| X2 | `SetOption` por cadena de comando (`Options.lua:4997`) | Depende de AceConfigCmd | API tipada `AR.Settings:Set(key, value)`; slash `/ar set <key> <valor>` solo para depuración. |
| X3 | `hideexptracker`/`hidetracker` (`Options.lua:409-410`) ocultan frames de Blizzard vía `ZGV.Replacements` | Regla "no reemplazar frames de Blizzard" | No se incluye. AR no oculta el Objective Tracker ni barras de XP. |
| X4 | Opciones de automatización (`autoacceptturnin`, `autogossip`, `autotaxi`, `autobuy`, `autosell`, `autorepair`, `autoskipcutscenes`, `Options.lua:694-756`) | Acciones protegidas/automatización prohibida en Forever | Fuera de la UI. Solo se muestran *asistencias* (resaltar, avisar) definidas en 40/80. |
| X5 | Widgets retail (`valid=ZGV.IsRetail`: renown, valor, conquest, mythicplus, callings, covenantassaults, dragonrace, dragonbane, grandhunt, feast) | Contenido inexistente en Forever | Excluidos. |
| X6 | Telemetría, valoración de guías, "solicitar guía" con subida (`GuideMenu.lua:32-99`), report button | Sin backend; privacidad | Excluido en v1. Opción futura: copiar texto a un EditBox para pegar manualmente. |
| X7 | Plugin Titan Panel con API propia de Titan (`TitanZygor.lua`) | Acopla a un addon concreto | Sustituido por objeto LibDataBroker opcional (Titan, ChocolateBar, Bazooka lo consumen). |
| X8 | Marco de mantenimiento con backdrop de diálogo legacy (`MaintenanceFrame.xml:17`) | Herramienta interna de dev | Excluido. |
| X9 | `MasterFrame` con `OnUpdate` permanente para arranque (`MasterFrame.lua:5`) | Polling innecesario | Arranque por coroutine en 10-core; el ancla del visor es un frame sin `OnUpdate`. |
| X10 | Sombreado/arte Zygor (logo, mascota "gnome", fuentes OpenSans empaquetadas) | Propietario / marca | Arte propio; fuentes de Blizzard por defecto (`GameFontNormal` etc.) o fuente libre declarada. |
| X11 | Contenido del Bulletin/Featured hardcodeado como texto (`GuideMenu-Home.lua:37-60`) | Contenido Zygor | Formato de datos propio (§8.4) con contenido AR. |
| X12 | Botones de action bar con `CLICK ZygorABn` en `Bindings.xml:15-19` | Botones secure; sujetos a `InCombatLockdown` | Se mantiene el patrón `CLICK` pero los botones pertenecen a 80; aquí solo se declaran los bindings. |
| X13 | Fades por `UIFrameFade` sobre el visor al entrar en combate | Funciona, pero el visor no debe contener hijos secure | Se porta; el visor **nunca** contiene frames protegidos, por lo que puede ocultarse en combate sin taint. |

## 4. Requisitos funcionales

### 4.1 Visor principal

| ID | Requisito |
|---|---|
| RF-70-01 | El visor muestra la guía activa como lista de **pasos**; cada paso tiene número, y una o más **líneas de goal** con icono, texto y fondo coloreado según estado (`passive`, `incomplete`, `progressing`, `complete`, `impossible`, `obsolete`, `warning`). Los estados los provee 20-guide-engine; el visor solo los representa. |
| RF-70-02 | Modo de visualización configurable: *N pasos* (1–5 a partir del actual) o *todos los pasos* con scroll. En modo N, solo el paso actual (y los *sticky*) son interactivos (cf. `ZygorGuidesViewer.lua:3738`). |
| RF-70-03 | El paso actual se resalta con borde/acento; los pasos completos pueden ocultar líneas completadas (opción "ocultar completados en modo breve"). |
| RF-70-04 | Interacción con goals: clic izquierdo sobre la línea → acción contextual (fijar waypoint, abrir info de quest); clic derecho → menú rápido del paso (saltar, marcar completado manualmente, ver quest en mapa, copiar enlace). Tooltip al pasar el ratón con detalle del goal (progreso, NPC, coordenadas). |
| RF-70-05 | Barra de herramientas: anterior / siguiente paso, ajustes, bloqueo, modo mini, cerrar, ayuda. Siguiente/anterior respetan el historial de pasos de 20-guide-engine. |
| RF-70-06 | Barra de progreso con tres modos rotables con clic: pasos, quests, experiencia (color distinto si hay descanso). |
| RF-70-07 | Redimensionado: agarradera en la esquina; altura automática según contenido en modo N pasos (con límite máximo configurable, por defecto 600 px de contenido), altura fija en modo todos. Dirección de crecimiento configurable (hacia abajo / hacia arriba). |
| RF-70-08 | Bloqueo de posición/tamaño (`locked`): sin arrastre ni resize; los clics en goals siguen activos. |
| RF-70-09 | Opacidad del fondo (0.5–1.0), escala (0.5–2.0), tamaño de fuente (relativo). Opción "mostrar borde solo al pasar el ratón". |
| RF-70-10 | Modo mini: colapsa el visor a una sola línea (título de paso actual + progreso + prev/next). |
| RF-70-11 | Estados especiales: `loading` (cargando guías), `select` (sin guía: botón "Elegir guía" que abre el navegador), `normal`. |
| RF-70-12 | Visibilidad automática: ocultar en combate (fundido y restauración), ocultar en mazmorra/banda y volver a mostrar al salir; restablecer posición (centro de pantalla). |
| RF-70-13 | Posición, tamaño, escala y estado de visibilidad persisten por perfil y se restauran en `PLAYER_LOGIN`. |

### 4.2 Skins

| ID | Requisito |
|---|---|
| RF-70-14 | Sistema de skins basado en tokens: un *tema* define colores, tipografías, espaciados, texturas y backdrops; los componentes leen solo tokens, nunca valores literales. |
| RF-70-15 | Herencia de temas (un tema puede derivar de otro y sobrescribir tokens) y variante "translúcida" por tema. Cambio de tema en caliente sin `/reload`, emitiendo mensaje interno `AR_SKIN_CHANGED`. |
| RF-70-16 | v1 incluye 2 temas propios: **Oscuro** (por defecto) y **Claro/Pergamino**, más un tema **Alto contraste** (accesibilidad). |
| RF-70-17 | Colores de estado de goal personalizables por el usuario (incompleto, progresando, completo, imposible, obsoleto, aviso), con botón de restablecer. |

### 4.3 Pestañas

| ID | Requisito |
|---|---|
| RF-70-18 | Varias guías abiertas como pestañas encima del visor; cada pestaña recuerda guía y paso. Límite configurable (por defecto 8, duro 30). |
| RF-70-19 | Botón "+" abre el navegador en modo "añadir pestaña"; menú "más" para pestañas que no caben; clic derecho en pestaña: cerrar, cerrar otras, fijar. Indicador de pestaña con guía completada. |
| RF-70-20 | Pestañas persistidas por personaje; la última activa se restaura al iniciar. |

### 4.4 Navegador de guías

| ID | Requisito |
|---|---|
| RF-70-21 | Ventana del navegador con barra lateral de secciones: **Inicio**, **Actual**, **Recientes**, **Sugeridas**, **Favoritas**, **Todas (árbol de categorías)**, **Opciones**. Cerrable con ESC. |
| RF-70-22 | Árbol de categorías navegable (carpetas → guías) con breadcrumb; opción para ocultar guías completadas; código de color por validez (nivel/facción/clase) y marca de completado. |
| RF-70-23 | Búsqueda incremental (≥2 caracteres) sobre título, categoría y etiquetas; sintaxis `quest:<id>` para buscar guías que contienen una quest; resultados agrupados por categoría; historial de búsquedas por personaje. |
| RF-70-24 | Panel de detalle: descripción, rango de nivel, requisitos, progreso, botones "Cargar", "Cargar en nueva pestaña", "Favorito". Si la guía no es válida para el personaje, explica por qué. |
| RF-70-25 | Sugeridas: lista calculada por 20-guide-engine según nivel, zona, facción y progreso; marca la principal con estrella. |
| RF-70-26 | Inicio: mensaje de bienvenida, novedades (changelog con enlaces a guías), accesos rápidos (continuar última guía, sugerida principal) y zona de widgets (§4.9). |

### 4.5 Opciones

| ID | Requisito |
|---|---|
| RF-70-27 | Esquema de opciones declarativo único (clave, tipo, valor por defecto, rango, grupo, orden, etiqueta localizada, *setter* con efectos), consumido por (a) el renderer propio dentro del navegador y (b) el registro en la Settings API de Blizzard. |
| RF-70-28 | Inventario de opciones v1 según §7.6; cada grupo con "restablecer valores del grupo". |
| RF-70-29 | Perfiles: por defecto, por personaje, por clase o compartidos; crear, copiar, borrar, restablecer; exportar/importar como cadena de texto. |
| RF-70-30 | Slash commands: `/ar` (toggle visor), `/ar options [grupo]`, `/ar guides`, `/ar reset`, `/ar tutorial`. |

### 4.6 Notificaciones, tutorial, popups

| ID | Requisito |
|---|---|
| RF-70-31 | Centro de notificaciones: toasts temporales (duración y posición configurables) y un panel de historial anclado al botón de minimapa; filtro por categoría (bienvenida/novedades, eventos de calendario, reset diario, habilidades/entrenador, mejoras de gear, guía sugerida). Persistencia del historial por personaje y "marcar como vista". |
| RF-70-32 | Tutorial guiado de 5–6 puntos sobre el visor real (visor, pasos, flecha, barra de acción, navegador, ayuda) con "siguiente/atrás/salir"; relanzable desde opciones o `/ar tutorial`. |
| RF-70-33 | Asistente de primer arranque (nuevo respecto a Zygor): 3 pantallas — tema y tamaño, comportamiento (ocultar en combate, modo pasos), y "elige tu primera guía" (con sugerida preseleccionada). Se muestra una vez por cuenta; omitible. |
| RF-70-34 | Popups propios no modales con aceptar/rechazar/"más tarde"; "más tarde" los envía al centro de notificaciones. Cola: un popup visible a la vez. Nunca se muestran en combate (se encolan). |

### 4.7 Puntos de entrada y atajos

| ID | Requisito |
|---|---|
| RF-70-35 | Botón de minimapa propio (arrastrable alrededor del borde del minimapa, ocultable): clic izq. toggle visor, clic der. menú (navegador, opciones, notificaciones), tooltip con guía y paso actuales. |
| RF-70-36 | Addon Compartment (`AddonCompartmentFunc*` en TOC): mismo comportamiento que el botón de minimapa. |
| RF-70-37 | Objeto LibDataBroker *opcional* (solo si LDB está cargado por otro addon o embebido): texto = paso actual, clic = toggle, tooltip = progreso. |
| RF-70-38 | Keybindings en categoría propia: toggle visor, paso anterior, paso siguiente, waypoint anterior/siguiente, abrir navegador, botones 1–5 de la action bar de 80. |

### 4.8 Widgets

| ID | Requisito |
|---|---|
| RF-70-39 | Rejilla de widgets en el Inicio del navegador con añadir/quitar/reordenar y tamaños discretos. v1: **Historial de guías**, **Guía sugerida**, **Tiempo jugado/nivel** (`/played` vía evento `TIME_PLAYED_MSG`), **Reset diario/semanal**, **Eventos de calendario activos**, **Espacio de bolsas**. Widgets flotantes (fuera del navegador) quedan para v2. |

### 4.9 Toolkit

| ID | Requisito |
|---|---|
| RF-70-40 | Librería `AR.UI` con atoms, molecules y organisms documentados (§7.11), fábrica `AR.UI:Create(tipo, padre, props)`, reutilizable por las specs 50/51/60/80. |
| RF-70-41 | Separación contenedor–presentación: los *containers* se suscriben a eventos/mensajes y al store; los componentes de presentación solo reciben props y emiten callbacks. |

## 5. Requisitos no funcionales

| ID | Requisito |
|---|---|
| RNF-70-01 | **Rendimiento**: render del visor solo ante cambio (*dirty flag* + coalescencia en el siguiente frame vía `C_Timer.After(0)`); nunca `OnUpdate` permanente en el visor salvo animaciones activas. Presupuesto: < 1 ms por re-render de 5 pasos; < 0,2 ms de coste por frame en reposo. |
| RNF-70-02 | **Pools**: pasos, líneas, filas de listas y pestañas se reciclan con `CreateFramePool`/`CreateObjectPool`; cero creación de frames en caliente tras el primer render. |
| RNF-70-03 | **Seguridad/combate**: ningún frame de la UI shell es protegido ni hijo de un frame secure. Cualquier acción sobre frames secure (action bar de 80) se difiere hasta `PLAYER_REGEN_ENABLED`. Mostrar/ocultar el visor es legal en combate. |
| RNF-70-04 | **Secret values**: los widgets que muestren datos de unidad (salud, nombre) los pasan directamente a `StatusBar`/`FontString` sin aritmética ni comparación; validar con `issecretvalue` a través de `AR.Api`. |
| RNF-70-05 | **No invasión**: no se ocultan, mueven ni re-skinean frames de Blizzard; no se escribe en `UISpecialFrames` más que los frames propios. |
| RNF-70-06 | **Localización**: 100 % de cadenas visibles vía `AR.L[clave]`; inglés como fallback; español (esES/esMX) completo en v1. Ancho de layouts tolerante a +40 % de longitud de texto. |
| RNF-70-07 | **Accesibilidad**: escala de UI propia combinada con la escala de UI de Blizzard; fuente mínima 10 pt a escala 1; contraste ≥ 4.5:1 en tema Alto contraste; estados de goal distinguibles por icono además de color (daltonismo). |
| RNF-70-08 | **Persistencia**: toda configuración en el SavedVariables de 10-core con versión de esquema y migraciones; ninguna lectura de SV a nivel de archivo. |
| RNF-70-09 | **Arte propio**: todos los assets en `Media/` del addon, con licencia registrada en `Media/LICENSES.md`. |
| RNF-70-10 | **Testabilidad**: los componentes de presentación son funciones de props → estado visual; se pueden probar con un *harness* de frames simulados (ver 10-core). |

## 6. Restricciones Forever y riesgos

| Riesgo / restricción | Impacto | Mitigación |
|---|---|---|
| Sin Ace3: hay que construir opciones, dropdowns, scroll y perfiles propios | Alto (esfuerzo) | Toolkit mínimo pero sistemático (§7.11); reutilizar plantillas de Blizzard (`ScrollBox`, `MinimalScrollBar`, `WowStyle1DropdownTemplate`, `Settings` API) cuando estén disponibles en 16001 — **supuesto a verificar en cliente**. |
| Settings API de Blizzard: disponibilidad y comportamiento exacto en 16001 | Medio | Probe de `Settings.RegisterCanvasLayoutCategory`; si falta, solo panel propio. |
| `UIDropDownMenu` legacy deprecado en Mainline (Zygor usa un fork `UIDropDownForkTemplate`, `Tabs.lua:136`) | Medio | Usar `MenuUtil.CreateContextMenu` / `Menu` API moderna (supuesto: presente en Forever por ser Mainline) con fallback a menú propio. |
| Taint por tocar frames de Blizzard o `UISpecialFrames` | Medio | Solo frames propios; ESC por `UISpecialFrames` con nombres propios (patrón observado en `GuideMenu-View.lua:399`). |
| Secret values en widgets | Bajo | RNF-70-04. |
| Ocultar visor en combate con hijos secure (Zygor desacopló la action bar, `ZygorGuidesViewer.lua:2877`) | Medio | Regla de diseño: el visor no tiene hijos secure; la action bar vive en su propio frame (80). |
| Coste de render con muchas líneas en modo "todos los pasos" | Medio | Virtualización con `ScrollBox` (solo se renderizan pasos visibles). |
| Arte propio requerido | Medio (dependencia de diseño) | Tema v1 basado en texturas planas (`WHITE8X8`) + atlas de Blizzard; iconos propios mínimos (≈24). |
| LibDataBroker no incluido sin Ace3 | Bajo | LDB-1.1 y CallbackHandler son independientes de Ace3 y muy pequeñas; embeber solo si se decide (pregunta abierta P3). |

## 7. Diseño

### 7.1 Mapa de componentes (organisms)

```
AR.UI (toolkit) ──────────────────────────────────────────────────────────┐
                                                                          │
AR.Shell                                                                  │
 ├─ ViewerContainer ──► ViewerFrame (organism)                            │
 │     ├─ TitleBar (molecule: Logo, StepCounter, IconButtons)             │
 │     ├─ TabStrip (organism) ◄── TabsContainer                           │
 │     ├─ StepList (organism, virtualizada)                               │
 │     │    └─ StepCard (molecule) └─ GoalLine (molecule)                 │
 │     ├─ ProgressBar (atom)                                              │
 │     └─ Resizer (atom)                                                  │
 ├─ BrowserContainer ──► GuideBrowser (organism)                          │
 │     ├─ SideNav · SearchBox · Breadcrumb · GuideList · DetailPane       │
 │     ├─ HomeView (Welcome, News, QuickActions, WidgetGrid)              │
 │     └─ OptionsView (SettingsRenderer)                                  │
 ├─ NotificationCenter (ToastStack + HistoryPanel)                        │
 ├─ PopupQueue                                                            │
 ├─ Onboarding (FirstRunWizard + Tutorial)                                │
 └─ Launchers (MinimapButton, CompartmentHandlers, LDBObject, Bindings)   │
```

### 7.2 Visor principal — wireframes

Modo *N pasos* (por defecto 2):

```
┌───────────────────────────────────────────────┐
│ [≡] AzerothRoute   ◄  Paso 14/62  ►  [🔒][_][x]│  TitleBar
├─[Elwynn 1-10]─[Westfall 10-20]─[+]─[»]────────┤  TabStrip
│▌14  ⚑ Ve a Goldshire 42.1, 65.8               │  StepCard actual (borde acento)
│     ✓ Habla con Marshal Dughan                │  GoalLine complete (verde)
│     ◐ Mata Kobold Vermin  (6/10)              │  GoalLine progressing (degradado)
│ 15  ! Acepta "Gold Dust Exchange"             │  siguiente paso (atenuado)
├───────────────────────────────────────────────┤
│ ███████████████░░░░░░░  Guía 23%  (pasos)     │  ProgressBar
└──────────────────────────────────────────────◢┘  Resizer
```

Modo mini:

```
┌──────────────────────────────────────────┐
│ ◄ 14 ⚑ Ve a Goldshire 42.1,65.8  23% ► ▣ │
└──────────────────────────────────────────┘
```

Estados del visor (máquina de estados):

```
 [loading] --guías cargadas--> [select] --SetGuide--> [normal]
     ^                            ^                      │
     └──── reload de datos ───────┴── guía descargada ◄──┘
 Ortogonal: visible / oculto-combate / oculto-mazmorra / oculto-usuario
```

**Representación de goals** (los estados vienen de 20; la UI mapea estado → icono + color + token):

| Estado (20) | Icono | Color de fondo (token) | Texto |
|---|---|---|---|
| passive | icono de acción o punto | `goal.passive` (transparente) | normal |
| incomplete | icono de acción | `goal.incomplete` | normal |
| progressing | icono de acción | interpolación `incomplete→complete` por fracción | normal + contador |
| complete | check | `goal.complete` | atenuado (opcional tachado) |
| impossible | icono desaturado | `goal.impossible` | atenuado + tooltip con motivo |
| obsolete | icono desaturado | `goal.obsolete` | atenuado |
| warning | triángulo | `goal.warning` | normal |

Animación opcional "flash" al completar (equivalente a `goalcompletionflash`, `ViewerFrame.lua:937`).

**Flujo de render**

1. 20-guide-engine emite `AR_STEP_CHANGED` / `AR_GOAL_UPDATED`.
2. `ViewerContainer` marca *dirty* y agenda un render para el siguiente frame (coalescencia).
3. Calcula el *view-model*: lista de pasos visibles `[{num, isCurrent, isSticky, lines:[{icon, text, state, progress, tooltipRef}]}]`.
4. `StepList` reconcilia con pools (reutiliza StepCard/GoalLine) y ajusta altura (autoresize con límite).
5. Si cambió la altura y `growUp`, re-ancla manteniendo fijo el borde inferior.

**Eventos WoW usados por la shell**: `ADDON_LOADED`, `PLAYER_LOGIN`, `PLAYER_ENTERING_WORLD` (detección de instancia vía `IsInInstance`), `PLAYER_REGEN_DISABLED/ENABLED`, `PLAYER_XP_UPDATE`, `UPDATE_EXHAUSTION`, `PLAYER_LEVEL_UP`, `TIME_PLAYED_MSG`, `BAG_UPDATE_DELAYED` (widget de bolsas), `CALENDAR_UPDATE_EVENT_LIST` (widget eventos), `UI_SCALE_CHANGED`, `DISPLAY_SIZE_CHANGED`, `CINEMATIC_START/STOP`, `LOADING_SCREEN_ENABLED/DISABLED` (pausar render).

**Mensajes internos** (bus de 10-core): consume `AR_GUIDES_LOADED`, `AR_GUIDE_CHANGED`, `AR_STEP_CHANGED`, `AR_GOAL_UPDATED`, `AR_SETTING_CHANGED`; emite `AR_SKIN_CHANGED`, `AR_VIEWER_SHOWN/HIDDEN`, `AR_TAB_ACTIVATED`, `AR_BROWSER_LOAD_GUIDE`.

### 7.3 Skins / theming

- **Tema** = tabla de tokens con herencia (como `AddStyle(id,name,inherit)` en `Skins.lua:19`, pero con tokens nombrados semánticamente, no por componente).
- Categorías de tokens:

| Categoría | Ejemplos de tokens |
|---|---|
| color | `bg.base`, `bg.raised`, `bg.translucentAlpha`, `border`, `accent`, `text.primary`, `text.muted`, `goal.incomplete`, `goal.progressing`, `goal.complete`, `goal.impossible`, `goal.obsolete`, `goal.warning`, `progress.steps`, `progress.xp`, `progress.xpRested` |
| tipografía | `font.body` (objeto de fuente), `font.title`, `font.small`, `font.sizeBase`, `font.outline` |
| espaciado | `space.xs/s/m/l`, `radius` (simulado con texturas de esquina), `titleBar.height`, `stepNum.width`, `iconSize` |
| texturas | `tex.flat`, `tex.edge`, `tex.iconAtlas`, `tex.titleButtons` (todas propias o atlas Blizzard) |

- Resolución: `token(theme, key)` → busca en el tema, luego en el padre, luego en el tema base; tokens del usuario (colores de goals) sobrescriben al final.
- Cambio en caliente: `AR.Skin:Apply(themeId, variant)` → emite `AR_SKIN_CHANGED` → cada componente vivo ejecuta su `ApplyTheme`.

### 7.4 Pestañas

- `TabsContainer` mantiene `[{guideId, stepNum, pinned}]` (persistido) y la pestaña activa.
- Al activar: emite `AR_TAB_ACTIVATED` → 20-guide-engine carga guía/paso.
- Overflow: si el ancho no alcanza, las pestañas restantes van al menú "»" (cf. `Tabs.lua:393`).
- Al completar una guía en una pestaña inactiva, la pestaña muestra badge ✓ (cf. `Tabs.lua:989`).

### 7.5 Navegador de guías

```
┌──────────────────────────────────────────────────────────────────┐
│ AzerothRoute — Guías                         [🔍 buscar...    ] x│
├────────────┬─────────────────────────────────────────────────────┤
│ ⌂ Inicio   │ Leveling ▸ Alianza ▸ Elwynn                          │
│ ▶ Actual   │ ┌────────────────────────────┬────────────────────┐ │
│ ⟲ Recientes│ │ ✓ Elwynn Forest (1-10)     │ Westfall (10-20)    │ │
│ ★ Sugeridas│ │ ● Westfall (10-20)    ★    │ Nivel 10-20 · Ali.  │ │
│ ♥ Favoritas│ │ ○ Redridge (15-20)         │ Requisitos: …       │ │
│ ▤ Todas    │ │ ✕ Duskwood (20-30) (nivel) │ Progreso: 0%        │ │
│ ⚙ Opciones │ │                            │ [Cargar] [+Pestaña] │ │
│            │ └────────────────────────────┴────────────────────┘ │
└────────────┴─────────────────────────────────────────────────────┘
```

- Leyenda: ✓ completada · ● válida · ○ válida pero fuera de rango recomendado · ✕ no válida (motivo en detalle).
- Búsqueda: debounce 150 ms; índice de búsqueda construido una vez tras `AR_GUIDES_LOADED` (títulos normalizados sin acentos/mayúsculas, ruta de carpetas, etiquetas). `quest:<id>` consulta 40-quest-system.
- Historial de búsqueda: entradas se fusionan si se teclea dentro de una ventana de tiempo (patrón `TYPING_TIMEOUT`, `GuideMenu.lua:225`); máx. 20.
- Recientes: últimas N guías (opción `browser.recentCount`, defecto 10).

### 7.6 Opciones — decisión y inventario

**Decisión**: esquema declarativo propio + dos renderers.

| Alternativa | Ventajas | Desventajas |
|---|---|---|
| A. Solo Settings API de Blizzard (layout vertical) | Nativo, accesible, cero UI propia | Controles limitados (sin color picker por fila cómodo, sin previews), la API cambia entre parches |
| B. Solo panel propio | Control total, previews en vivo | Más trabajo; no aparece en Opciones → AddOns |
| **C. Híbrido (recomendado)** | Panel propio completo dentro del navegador + categoría en Settings con las opciones básicas y botón "Abrir configuración completa" (Canvas) | Dos renderers que mantener (mitigado por esquema único) |

Inventario propuesto (✓ = v1, ◇ = v2, ✕ = descartada; *Ref* = clave equivalente en Zygor, `Options.lua`):

| Grupo | Clave AR | Tipo | Defecto | Ref Zygor | Estado |
|---|---|---|---|---|---|
| General | `viewer.enabled` | toggle | true | `enable_viewer` :394 | ✓ |
| General | `viewer.locked` | toggle | false | `windowlocked` :406 | ✓ |
| General | `minimap.show` | toggle | true | `showmapbutton` :612 | ✓ |
| General | `general.firstRunDone` | interno | false | — | ✓ |
| General | `general.tutorialDone` | interno | false | — | ✓ |
| Apariencia | `skin.theme` | select | `dark` | `skinstyle` :419 | ✓ |
| Apariencia | `skin.translucent` | toggle | false | `opacitytoggle` :444 | ✓ |
| Apariencia | `viewer.opacity` | slider 0.5–1 | 1 | `opacity` :454 | ✓ |
| Apariencia | `viewer.scale` | slider 0.5–2 | 1 | `framescale_s` :490 | ✓ |
| Apariencia | `viewer.fontScale` | slider 0.8–1.5 | 1 | `fontsize_s` :511 | ✓ |
| Apariencia | `viewer.borderOnHover` | toggle | false | `hideborder` (registro :4800) | ✓ |
| Apariencia | `goals.colors.*` | color ×6 | por tema | `goalback*` | ✓ |
| Apariencia | `goals.icons` | toggle | true | `goalicons` | ✓ |
| Apariencia | `goals.completionFlash` | toggle | true | `goalcompletionflash` | ✓ |
| Visor | `viewer.stepCount` | select 0–5 | 2 | `showcountsteps` :623 | ✓ |
| Visor | `viewer.fixedHeight` | toggle | false | `fixedheight` :633 | ✓ |
| Visor | `viewer.growUp` | toggle | false | `resizeup` :566 | ✓ |
| Visor | `viewer.hideCompletedInBrief` | toggle | false | `hidecompletedinbrief` | ✓ |
| Visor | `viewer.mini` | toggle | false | `showinlinetravel` :654 | ✓ |
| Visor | `viewer.progress` | toggle | true | `progress` :611 | ✓ |
| Visor | `viewer.progressMode` | select | steps | `progressbarmode` | ✓ |
| Visor | `viewer.hideInCombat` | toggle | false | `hideincombat` :600 | ✓ |
| Visor | `viewer.hideInInstances` | toggle | false | `zgvhideindungeons` :597 | ✓ |
| Visor | `viewer.showAfterInstances` | toggle | true | `showafterdungeons` :598 | ✓ |
| Visor | `viewer.resetPosition` | acción | — | `resetwindow` :615 | ✓ |
| Visor | `steps.showVendor/Trainer/Stable` | toggle ×3 | true | `showvendor` :637-639 | ✓ (lo filtra 20) |
| Visor | `steps.skipHearth/Taxi` | toggle ×2 | false | `skiphome` :642, `skiptaxi` :647 | ✓ (lo aplica 20) |
| Pestañas | `tabs.enabled` / `tabs.max` | toggle / slider | true / 8 | — / `max_tabs_limit` | ✓ |
| Navegador | `browser.hideCompleted` | toggle | false | `gmhidecompleted` | ✓ |
| Navegador | `browser.colorCode` | toggle | true | `gmcolorcode` | ✓ |
| Navegador | `browser.recentCount` | slider 5–20 | 10 | `gmnumrecent` | ✓ |
| Navegación (30) | `arrow.show/scale/alpha/skin/fontSize/freeze` | varios | — | `arrow*` :870-935 | ✓ (renderizado aquí, semántica en 30) |
| Navegación (30) | `map.lines`, `map.icons`, `travel.*` | varios | — | `maplines*` :1046, `travel*` :1034-1040 | ✓ |
| Action bar (80) | `actionbar.enabled/direction/scale/filters` | varios | — | `actionbar_*` :762-860 | ✓ |
| Gear (60) | `gear.autoSuggest`, `gear.tooltips`, `gear.upgradeMarker` | varios | — | `autogear*`, `itemscore_tooltips`, `upgrademarker` :1260-1489 | ✓ (sin auto-equipar en combate) |
| Talentos (50) | `talents.enabled` | toggle | true | `talenton` :2229 | ✓ |
| Profesiones (51) | `skills.notify*` | toggle ×n | — | `nc_skills*` :2186-2199 | ✓ |
| Notificaciones | `nc.enabled`, `nc.toastSize`, `nc.duration`, `nc.position`, `nc.sendToCenter`, `nc.markSeen`, `nc.categories.*` | varios | — | `nc_*` :2097-2183 | ✓ |
| Extras | `extras.levelUpMessage` | toggle | false | `spam_levelup` :2273 | ◇ (sin envío automático a chat de grupo/hermandad; solo mensaje local) |
| Extras | `extras.bagSpace` | toggle | false | `showbagspace` :2248 | ✓ (widget) |
| Perfiles | `profiles.*` | acciones | — | `profile_*` :2364-2523 | ✓ |
| Oro (80) | `gold.*` | varios | — | `gold*`, `auction*` :1884-2075 | ◇ |
| Automatización | `autoaccept*`, `autogossip`, `autotaxi`, `autobuy`, `autosell`, `autorepair`, `autoskipcutscenes` | — | — | :694-756 | ✕ (X4) |
| Debug | `debug.*` | varios | — | grupos debug :2612-4427 | panel oculto `/ar debug` |

Categoría en Settings de Blizzard (renderer B, v1): General + Apariencia + Visor (subset) y un botón Canvas "Abrir configuración completa".

### 7.7 Centro de notificaciones y popups

- **Entrada**: `{id, category, title, text, icon, createdAt, seen, action, expiresAt, dedupeKey}`.
- Deduplicación por `dedupeKey` y por hash de contenido (bienvenida/novedades), patrón observado en `NotificationCenter.lua:679-699`.
- Disparadores v1: bienvenida/novedades (hash de versión), reset diario/semanal, eventos de calendario activos, entrenador disponible (51), mejora de gear (60), guía sugerida al terminar una guía (20).
- **Toast stack**: posición configurable (4 esquinas o anclado al botón de minimapa); máx. 3 visibles; cola.
- **PopupQueue**: un popup a la vez; no en combate (se encola hasta `PLAYER_REGEN_ENABLED`); "más tarde" → notificación.

### 7.8 Onboarding

Asistente de primer arranque (3 pantallas):

```
 1/3 Apariencia        2/3 Comportamiento             3/3 Tu primera guía
 ( ) Oscuro            [x] Ocultar en combate         ★ Elwynn Forest (1-10)  ← sugerida
 ( ) Pergamino         Pasos visibles: [2 ▾]          [ Elegir otra… ]
 Escala: [──●──]       [x] Botón de minimapa          [Empezar]   [Omitir]
```

Al terminar, ofrece el tutorial (§RF-70-32). Tutorial = lista declarativa de *spots* `{id, targetComponent, text, placement}`; el tooltip se coloca en el primer lado que cabe en pantalla (patrón observado en `Tutorial.lua:216-284`).

### 7.9 Widgets (dashboard)

- Contrato de widget: `{id, titleKey, sizes:[{w,h}], valid(), create(parent), update(), events:[...], throttle}` (modelo análogo a `Widgets.lua:23-56`).
- Rejilla de columnas fijas (4) en el Inicio; layout persistido por perfil.
- v1: GuideHistory, GuideSuggest, TimePlayed, Resets, CalendarEvents, BagSpace. Sin LibGraph en v1 (gráficas de oro/tokens → v2 con 80).

### 7.10 Lanzadores y atajos

| Lanzador | Comportamiento | Notas |
|---|---|---|
| Botón de minimapa | Ver RF-70-35 | Implementación propia (sin LibDBIcon) o LibDBIcon si se embebe LDB (P3). Posición = ángulo alrededor del minimapa. |
| Addon Compartment | Funciones globales con prefijo `AzerothRoute_OnAddonCompartment*` declaradas en TOC | Las únicas funciones globales de la shell junto con los bindings. |
| LDB | Objeto `data source` "AzerothRoute" | Opcional (RF-70-37). |
| Bindings | `BINDING_HEADER_AZEROTHROUTE` + nombres localizados | Bindings de action bar como `CLICK ARActionButtonN:LeftButton`. |
| Slash | `/ar`, `/azerothroute` | RF-70-30. |

### 7.11 Librería de componentes `AR.UI`

Principio: **atomic design** + **container–presentational**. Todo componente de presentación expone `Create(parent, props)`, `Update(props)`, `ApplyTheme(theme)`, `Release()` (devolución al pool) y callbacks `on*`. Nunca consulta eventos WoW ni el store.

| Nivel | Componentes | Base Blizzard preferida |
|---|---|---|
| Tokens | Theme, FontObjects, IconAtlas | `CreateFont`, atlas |
| Atoms | Label, Icon, IconButton, Button, Checkbox, Radio, Slider, EditBox, ColorSwatch, ProgressBar, Divider, Badge, Spinner, Tooltip (wrapper de `GameTooltip`) | `Button`, `CheckButton`, `Slider`, `EditBox`, `StatusBar` |
| Molecules | LabeledControl (label+control+ayuda), SearchBox (edit+icono+limpiar+sugerencias), Dropdown (sobre `Menu` API), Tab, StepCard, GoalLine, ListRow, Breadcrumb, Toast, TitleBar | — |
| Organisms | Window (marco movible/redimensionable/clamp/ESC), ScrollList virtualizada (sobre `ScrollBox`+`DataProvider`), TreeList, TabStrip, StepList, SettingsRenderer, WidgetGrid, Dialog/Popup, Wizard | `ScrollBox`, `ScrollUtil` (supuesto disponible en 16001) |
| Templates/pantallas | Viewer, GuideBrowser, NotificationCenter, FirstRunWizard; y pantallas de 50/51/60/80 | — |

Containers (lógica, sin dibujo): `ViewerContainer`, `TabsContainer`, `BrowserContainer`, `SettingsContainer`, `NotificationContainer`, `WidgetsContainer`. Se suscriben al bus y al store de settings, construyen *view-models* y llaman `Update(props)` de los organisms.

Reglas:
1. Un componente solo conoce tokens del tema, no colores literales.
2. Pools para todo elemento repetido.
3. Ningún componente de `AR.UI` hereda de plantillas secure.
4. Tooltips siempre vía un único helper (`AR.UI.Tooltip`) para evitar fugas de estado de `GameTooltip`.

### 7.12 Interfaces públicas (prosa)

| Interfaz | Descripción |
|---|---|
| `AR.Shell:ToggleViewer() / ShowViewer() / HideViewer(reason)` | Visibilidad del visor; `reason` ∈ usuario/combate/instancia. |
| `AR.Shell:SetDisplayMode(stepCount)` / `SetMini(bool)` | Modo de visualización. |
| `AR.Shell:OpenBrowser(section, path?)` | Abre el navegador en sección/ruta. |
| `AR.Shell:OpenOptions(group?)` | Abre opciones en un grupo. |
| `AR.Skin:Apply(themeId, translucent)` / `AR.Skin:Token(key)` | Temas. |
| `AR.Settings:Get(key)` / `Set(key, value)` / `Reset(group)` / `Register(schemaFragment)` | Settings (el store vive en 10-core; el esquema de UI lo aporta 70 y cada spec registra el suyo). |
| `AR.Notify:Add(entry)` / `Remove(id)` / `ShowCenter()` | Notificaciones. |
| `AR.Popup:Show(def)` | Popups encolados. |
| `AR.Widgets:Register(def)` | Registro de widgets por otras specs. |
| `AR.UI:Create(type, parent, props)` / `AR.UI:Register(type, factory)` | Toolkit. |

## 8. Modelo de datos

### 8.1 Settings de UI (perfil — `ARDB.profiles[<perfil>].ui`)

| Campo | Tipo | Defecto | Notas |
|---|---|---|---|
| `viewer.enabled` | bool | true | |
| `viewer.locked` | bool | false | |
| `viewer.anchor` | {point, relPoint, x, y} | centro | guardado tras arrastre |
| `viewer.width` / `viewer.height` | number | 340 / 220 | `height` solo si `fixedHeight` o modo todos |
| `viewer.maxAutoHeight` | number | 600 | |
| `viewer.scale` / `viewer.opacity` / `viewer.fontScale` | number | 1 / 1 / 1 | |
| `viewer.stepCount` | int 0–5 | 2 | 0 = todos |
| `viewer.fixedHeight`, `growUp`, `mini`, `borderOnHover`, `hideCompletedInBrief` | bool | false | |
| `viewer.progress` / `viewer.progressMode` | bool / enum | true / `steps` | `steps`·`quests`·`xp` |
| `viewer.hideInCombat`, `hideInInstances`, `showAfterInstances` | bool | false/false/true | |
| `skin.theme` / `skin.translucent` | string / bool | `dark` / false | |
| `goals.icons`, `goals.completionFlash` | bool | true | |
| `goals.colors` | map estado → {r,g,b,a} | por tema | sobrescribe tokens |
| `tabs.enabled` / `tabs.max` | bool / int | true / 8 | |
| `browser.hideCompleted`, `colorCode`, `recentCount` | bool/bool/int | false/true/10 | |
| `minimap.show` / `minimap.angle` | bool / number | true / 225 | |
| `nc.*` | ver §7.6 | | |
| `widgets.layout` | lista `{id, col, row, size}` | set por defecto | |

### 8.2 Estado por personaje (`ARDBChar.ui`)

| Campo | Tipo | Notas |
|---|---|---|
| `tabs` | lista `{guideId, stepNum, pinned}` | máx. `tabs.max` |
| `activeTab` | int | |
| `recentGuides` | lista `{guideId, lastUsed}` | |
| `favorites` | set de `guideId` | |
| `searchHistory` | lista `{query, results, time}` | máx. 20 |
| `notifications` | lista de entradas (§7.7) | máx. 100, FIFO |
| `seenHashes` | map categoría → hash | bienvenida/novedades |

### 8.3 Estado global de cuenta (`ARDB.global.ui`)

| Campo | Tipo | Notas |
|---|---|---|
| `firstRunDone` | bool | asistente una vez por cuenta |
| `tutorialDone` | bool | |
| `bannedToasts` | set | categorías silenciadas permanentemente |

### 8.4 Datos estáticos de contenido del navegador (`Data/Browser/*.lua`)

| Entidad | Campos |
|---|---|
| `News` | `{date, version, items:[{text, guideId?}]}` |
| `Featured` | `{id, title, hideIf(cond declarativa), sections:[{title, items:[{text, guideId}]}]}` |
| `WelcomeMessage` | `{titleKey, textKey, action}` |

### 8.5 Esquema de opción (registro declarativo)

| Campo | Descripción |
|---|---|
| `key` | ruta con puntos (`viewer.scale`) |
| `group` / `order` | agrupación y orden |
| `type` | toggle · slider · select · color · action · text · header |
| `default` | valor por defecto (o función de tema) |
| `min/max/step` / `values` | restricciones |
| `labelKey` / `descKey` | claves de localización |
| `scope` | profile · char · global |
| `onChange` | mensaje a emitir (no función arbitraria en datos) |
| `blizzard` | bool: aparece también en Settings de Blizzard |
| `requiresOutOfCombat` | bool: el setter se difiere si `InCombatLockdown()` |

## 9. Criterios de aceptación

1. Con una guía cargada, el visor muestra los pasos con el número configurado; cambiar `viewer.stepCount` de 2 a 0 muestra todos los pasos con scroll sin `/reload`.
2. Un goal que pasa de 0/10 a 6/10 cambia su fondo al color interpolado y su texto a "(6/10)" en ≤ 1 frame tras `AR_GOAL_UPDATED`.
3. Con `viewer.hideInCombat` activo, entrar en combate oculta el visor y salir lo restaura, sin errores de "Interface action failed" ni taint en `/console taintLog 1`.
4. Bloquear el visor impide arrastre y resize; los clics en goals siguen funcionando.
5. Cambiar de tema actualiza visor, navegador y notificaciones en caliente.
6. Abrir 3 pestañas, hacer `/reload`: las 3 pestañas y la activa se restauran con su paso.
7. Buscar "west" en el navegador devuelve "Westfall" agrupada por categoría; `quest:<id>` devuelve las guías que contienen esa quest.
8. Las opciones básicas aparecen en Opciones → AddOns → AzerothRoute; el botón abre el panel completo.
9. Primer login en cuenta nueva: aparece el asistente; tras completarlo o omitirlo no vuelve a aparecer.
10. El botón de minimapa y el Addon Compartment abren/cierran el visor; el clic derecho abre el menú.
11. Todas las cadenas visibles existen en `enUS` y `esES`; con locale `esES` no aparece ninguna clave cruda.
12. Profiling: en reposo con visor visible, coste de CPU del addon < 0,2 ms/frame; ningún frame nuevo creado tras 100 cambios de paso.
13. Ningún asset de Zygor está presente en `Media/`.

## 10. Dependencias

| Spec | Relación |
|---|---|
| 10-core | Bus de eventos/mensajes, store de settings con perfiles y migraciones, localización `AR.L`, `AR.Api` (probes, `issecretvalue`), arranque. **Bloqueante.** |
| 20-guide-engine | Guía/paso/goal activos, estados de goal, historial de pasos, sugeridas, validez y completado de guías, índice de guías. **Bloqueante para visor y navegador.** |
| 21-parser | Metadatos de guía (título, carpeta, nivel, etiquetas) para el navegador. |
| 30-navigation | Acciones de clic en goal (waypoint), opciones de flecha/mapa, binding de waypoints. |
| 40-quest-system | Búsqueda `quest:<id>`, info de quest en tooltip/menú rápido. |
| 50-talent-advisor | Consume `AR.UI`; registra su grupo de opciones. |
| 51-professions-skills | Consume `AR.UI`; notificaciones de entrenador. |
| 60-items-gear | Consume `AR.UI`; notificaciones/popup de mejora. |
| 80-inventory-gold-actionbar | Action bar secure (bindings), widget de bolsas/oro; consume `AR.UI`. |

## 11. Estimación por RF (días-persona)

| RF | Título | Talla | Días |
|---|---|---|---|
| RF-70-01 | Lista de pasos y líneas de goal por estado | L | 5 |
| RF-70-02 | Modos N pasos / todos (virtualizado) | M | 3 |
| RF-70-03 | Resaltado paso actual / ocultar completados | S | 1 |
| RF-70-04 | Interacción con goals, tooltip y menú rápido | M | 3 |
| RF-70-05 | Barra de título y botones | S | 1.5 |
| RF-70-06 | Barra de progreso 3 modos | S | 1 |
| RF-70-07 | Resize, autoaltura, dirección de crecimiento | M | 2.5 |
| RF-70-08 | Bloqueo | S | 0.5 |
| RF-70-09 | Opacidad, escala, fuente, borde al hover | S | 1.5 |
| RF-70-10 | Modo mini | S | 1.5 |
| RF-70-11 | Estados especiales | S | 1 |
| RF-70-12 | Visibilidad automática combate/instancia | S | 1.5 |
| RF-70-13 | Persistencia de posición/tamaño | S | 1 |
| RF-70-14 | Motor de temas por tokens | M | 3 |
| RF-70-15 | Herencia, variante translúcida, cambio en caliente | M | 2 |
| RF-70-16 | 3 temas v1 (incl. arte propio mínimo) | M | 4 |
| RF-70-17 | Colores de goal personalizables | S | 1 |
| RF-70-18 | Pestañas multi-guía | M | 3 |
| RF-70-19 | Añadir/overflow/menú de pestaña | M | 2 |
| RF-70-20 | Persistencia de pestañas | S | 0.5 |
| RF-70-21 | Ventana del navegador y secciones | M | 3 |
| RF-70-22 | Árbol de categorías, filtros y validez | M | 3 |
| RF-70-23 | Búsqueda, `quest:<id>`, historial | M | 3 |
| RF-70-24 | Panel de detalle | S | 1.5 |
| RF-70-25 | Sugeridas | S | 1 |
| RF-70-26 | Inicio (bienvenida, novedades, accesos) | M | 2 |
| RF-70-27 | Esquema declarativo + renderer propio + Settings API | L | 6 |
| RF-70-28 | Inventario de opciones v1 | M | 3 |
| RF-70-29 | Perfiles + export/import | M | 3 |
| RF-70-30 | Slash commands | S | 0.5 |
| RF-70-31 | Centro de notificaciones | M | 4 |
| RF-70-32 | Tutorial | M | 2.5 |
| RF-70-33 | Asistente de primer arranque | M | 2.5 |
| RF-70-34 | Popups encolados | S | 1.5 |
| RF-70-35 | Botón de minimapa | S | 1.5 |
| RF-70-36 | Addon Compartment | S | 0.5 |
| RF-70-37 | Objeto LDB opcional | S | 1 |
| RF-70-38 | Keybindings | S | 0.5 |
| RF-70-39 | Rejilla de widgets + 6 widgets | L | 6 |
| RF-70-40 | Toolkit `AR.UI` (atoms/molecules/organisms) | L | 10 |
| RF-70-41 | Containers y view-models | M | 3 |
| **Total** | | | **≈ 97,5** |

Tallas: S ≤ 2 d · M 2–4 d · L > 4 d. RNF de accesibilidad/localización/rendimiento incluidos en cada RF (+≈10 % de QA transversal no contabilizado).

## 12. Preguntas abiertas

| # | Pregunta | Impacto |
|---|---|---|
| P1 | ¿Está disponible y estable en 16001 la `Settings` API (vertical + canvas), `ScrollBox`/`DataProvider` y la `Menu` API? Requiere verificación en cliente (supuesto actual: sí, por ser familia Mainline). | Alto: cambia RF-70-27 y el toolkit. |
| P2 | ¿Se acepta el modelo híbrido de opciones (propio + Settings) o se prefiere solo panel propio? | Medio. |
| P3 | ¿Embeber LibDataBroker-1.1 + LibDBIcon-1.0 (pequeñas, no-Ace) o botón de minimapa 100 % propio? | Bajo. |
| P4 | ¿Quién produce el arte (iconos, logo, texturas de tema) y con qué licencia? | Medio: bloquea RF-70-16. |
| P5 | ¿Se quiere un tema que imite la estética de Blizzard (NineSlice/atlas nativos) como tema por defecto en lugar de "Oscuro" plano? | Bajo. |
| P6 | ¿Widgets flotantes (fuera del navegador) en v1 o v2? | Bajo. |
| P7 | Locales v1: ¿solo enUS + esES/esMX, o los 10 de Zygor? | Medio (coste de traducción). |
