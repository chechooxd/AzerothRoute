# SPEC-60 · Items & Gear (ItemScore, Upgrades, Quest Reward Advisor, GearFinder)

> Proyecto **AzerothRoute** (`AR`). Cliente WoW Forever, interface 16001, API Mainline.
> Estado: planificación. Este documento NO contiene código; describe comportamiento, contratos y datos.
> Restricciones de plataforma: ver [00-plataforma-forever.md](../00-plataforma-forever.md) (ley para esta spec).

---

## 1. Propósito

Dotar a AzerothRoute de un subsistema de equipo que, durante el leveo:

1. Obtenga información de ítems de forma asíncrona y cacheada (servicio de ítems).
2. Extraiga las estadísticas de cualquier ítem (API + datos de tooltip).
3. Puntúe cada ítem con un modelo de **pesos de estadística** por clase/build, con topes (*caps*) y reglas de tipo de armadura por nivel.
4. Determine si un ítem es **equipable** y si es una **mejora** para el jugador (y para sus alts/specs secundarias).
5. **Notifique** las mejoras en bolsas y ofrezca equiparlas con un clic del jugador (nunca en combate, nunca automatizado sin hardware event).
6. Sugiera la mejor **recompensa de misión** a elegir (resaltado, no selección automática obligatoria).
7. Liste, en el **GearFinder**, mejoras alcanzables en mazmorras/raids (y su jefe/misión de origen).
8. Muestre todo lo anterior en los **tooltips** de ítem.

## 2. Alcance

### Incluye

- Servicio `AR.Items` (información de ítem asíncrona, caché en memoria y caché persistente opcional).
- Extracción de stats (`C_Item.GetItemStats` + `C_TooltipInfo.GetHyperlink`), normalización de nombres de stat.
- Modelo de pesos (`AR.Gear.Weights`): datos por defecto por clase/build, overrides de usuario, import/export (formato tipo Pawn).
- Motor de puntuación (`AR.Gear.Score`) con caps, peso mínimo para armadura/DPS "blancos", penalización por tipo de armadura.
- Reglas de equipabilidad (`AR.Gear.Rules`): slots, 1H/2H/off-hand, dual wield, habilidades de arma/armadura, clase/nivel requeridos, únicos-equipados.
- Detección de mejoras (`AR.Gear.Upgrades`): equipado vs. bolsas, cola por slot, rechazos ("bad upgrade"), notificación y popup.
- Asesor de recompensa de misión (`AR.Gear.QuestReward`): resalta la mejor opción (mejora o valor de venta).
- Protección de ítems de misión equipados por la guía (ítem "quest equip") y reequipado sugerido.
- GearFinder (`AR.Gear.Finder`): dataset de fuentes (mazmorra → jefe → ítems), filtros por nivel/fase/dificultad, resultados por slot, ítems futuros.
- Integración con tooltips (`TooltipDataProcessor`).
- Datasets y esquemas: pesos, fuentes de equipo, familias únicas, ítems protegidos, mapeo de habilidades.

### Excluye

- Auto-equipar sin acción del jugador (ver §8, decisión de diseño).
- Auto-seleccionar recompensa y entregar la misión (`GetQuestReward` automático): fuera por SPEC-00 §3/§4.
- Gemas/encantamientos, Azerite, artefactos, Mythic+, Timewalking, Chromie Time, ítems con bonus IDs de retail (no aplican a Forever; existen en Zygor solo por herencia retail).
- Overlay de mejora en botones de bolsa de Blizzard (Zygor lo tiene desactivado en Forever, §3); se delega a SPEC-80 como opcional.
- Gestión de inventario / venta / AH (SPEC-80).
- Simulación de DPS real (no hay combat log en Forever).

## 3. Referencia Zygor

Rutas relativas a `F:\addons\ZygorGuidesViewerForever`.

| Comportamiento | Evidencia | Notas para AR |
|---|---|---|
| Catálogo de keywords de stat (nombre canónico, nombre visible, patrón de tooltip global de Blizzard) | `Code-Forever/Item-DataTables.lua:13-71` | ~45 stats estilo Classic/TBC (hit/crit por escuela, spell damage por escuela, resistencias, block value, defense, feral AP). Se reutiliza el *concepto*, la lista se reescribe. |
| Conversión de plantillas globales (`ITEM_MOD_*`, `*_SHORT`) a patrones Lua, con variante CJK | `Code-Forever/Item-DataTables.lua:73-107` | Dependiente de locale; frágil. |
| Stat "multi" (una línea alimenta dos stats: daño+sanación) | `Code-Forever/Item-DataTables.lua:69` | Mantener concepto `multi`. |
| Tipos de arma/armadura por subclassID | `Code-Forever/Item-DataTables.lua:122-168` | Usar `Enum.ItemWeaponSubclass`/`Enum.ItemArmorSubclass` en AR. |
| `INVTYPE_*` → slot | `Code-Forever/Item-DataTables.lua:170-194` | Ídem. |
| Habilidades de arma por ID con nombres localizados en 11 idiomas | `Code-Forever/Item-DataTables.lua:196-227` | AR debe indexar **solo por skillLineID**, sin tabla de nombres. |
| Precarga de ~600 spells "Equip:" para que el tooltip muestre valores | `Code-Forever/Item-DataTables.lua:229-261` | Necesario porque las stats Classic vienen como efectos "Equip:"; AR lo hace bajo demanda. |
| Reglas por clase/build: `name`, `itemtypes`, `stats`, `caps` (9 clases, 3-4 builds) | `Data-Forever/Item-Statweights.lua:3-189` | `itemtypes` codifica nivel: negativo = "válido hasta nivel N", positivo >1 = "desde nivel N" (`:30`, `:70`, `:130`, `:170`). Pesos no dependen del nivel. |
| `JEWELERY` siempre válido; DPS↔DAMAGE_PER_SECOND | `Item-ItemScore.lua:47-59` | |
| Eventos: `PLAYER_LEVEL_UP`, `PLAYER_EQUIPMENT_CHANGED`, `BAG_UPDATE_DELAYED`, `CHARACTER_POINTS_CHANGED`, `CONSOLE_MESSAGE`; mensajes internos de paso finalizado y ruta | `Item-ItemScore.lua:62-81`, `:115-132` | Debounce 0,5 s (`:122-126`, `:134-140`). |
| Base de alts por facción-reino (clase, nivel, pesos custom, mejor score por slot) | `Item-ItemScore.lua:83-112` | |
| Composición del ruleset efectivo (defaults + overrides `"<spec>_<STAT>"`), `whiteScoreWeight` = 10 % del menor peso positivo | `Item-ItemScore.lua:150-199` | |
| Selección de build en Forever: `gear_active_build` elegido por el usuario; `playerspec` **no se asigna** en Forever | `Item-ItemScore.lua:211-218` vs `:220-235` | Ver defecto D-2. |
| Invalidación total de caché al cambiar pesos/nivel | `Item-ItemScore.lua:275-281` | |
| Normalización de nombres de stat (`ITEM_MOD_X_SHORT`→`X`, `RESISTANCE0`→`ARMOR`) | `Item-ItemScore.lua:284-305` | |
| Carga asíncrona con `Item:CreateFromItemLink` + `ContinueOnItemLoad`, dedupe de peticiones | `Item-ItemScore.lua:307-333` | Patrón correcto; se adopta. |
| Extracción: `GetItemInfo` (wrapper con caché persistente), `C_Item.GetDetailedItemLevelInfo`, `GetItemStats` solo para sockets, **parseo de tooltip** para todo lo demás (clase/spec requerida, nivel mínimo, stats) | `Item-ItemScore.lua:335-507`; wrapper `Functions.lua:867-902` | AR invierte la prioridad: API primero, tooltip como complemento. |
| Escáner de tooltip: `C_TooltipInfo` si existe; fallback LibGratuity | `Tooltips.lua:1-85` | En Forever `C_TooltipInfo` existe → LibGratuity no se necesita. |
| Puntuación: Σ stat×peso; caps (peso/2 si ya se supera el cap **o si el jugador no está a nivel máximo**); armadura/DPS al peso mínimo si no tienen peso; ×0,9 en "gracia" de 10 niveles y ×0,5 pasada la gracia para tipo de armadura inferior | `Item-ItemScore.lua:519-615` | Ver defecto D-3 (caps). Se puntúa para **todos** los alts y specs a la vez. |
| Heirlooms: lógica desactivada por `return` temprano | `Item-ItemScore.lua:623-627` | No aplica en Forever. |
| Validez: slot, subclase permitida por build, nivel de tipo de armadura, habilidad de arma, clase requerida, spec requerida, nivel mínimo; resultado cacheado con estado textual | `Item-ItemScore.lua:656-814` | |
| Dual wield por clase/spec (tabla retail) | `Code-Forever/Item-ItemScore.lua:17-56` | Ver defecto D-2: incorrecto para Forever. |
| Slots válidos (1H, 2H, off-hand, anillos, abalorios) | `Code-Forever/Item-ItemScore.lua:59-105` | Abalorios devuelven "sin slot" → no puntuados (`Item-ItemScore.lua:1249-1252`). |
| Habilidades de equipo vía `C_SkillInfo` | `Code-Forever/Item-ItemScore.lua:3-14` | En el core, actualización por parseo de `CONSOLE_MESSAGE` en inglés (`Item-ItemScore.lua:1331-1347`): frágil. |
| Valor de stat equipado (suma de stats de ítems, para caps) | `Item-ItemScore.lua:1349-1363` | No usa API de personaje. |
| Import/export Pawn | `Item-ItemScore.lua:1366-1446` | Tablas `Gear_PawnToZygor` **no definidas** en el código Forever (grep: solo referencias en `Item-ItemScore.lua`) → probablemente roto. |
| Tooltip: hook `OnTooltipSetItem` o `TooltipDataProcessor.AddTooltipPostCall(Item)`; muestra % de cambio por slot, "Equipped", "Upgrade", alts/offspec que mejoran, "No build selected" | `Item-ItemScore.lua:1052-1290`, registro `:1449-1462` | Guarda contra secret values solo en retail (`:1063-1073`). |
| Escaneo de equipado (reintento cada 1 s si falta info), mejor score por slot persistido por spec | `Item-Upgrades.lua:81-176` | |
| Únicos-equipados vía `C_Item.GetItemUniqueness` + familias manuales | `Item-Upgrades.lua:178-230` | |
| Regla de mejora: ítems protegidos, ítem en uso por la ruta (portkey), ítem viejo inválido ⇒ 100 %, slot vacío ⇒ 100 %, viejo gris con score 0 ⇒ mejora, si no % de cambio | `Item-Upgrades.lua:232-308` | |
| `IsUpgrade`: rechazados, validez, ítem de misión protegido, coincidencia 2H/1H, protección de equipo de pesca, cálculo por slot 1/2 y únicos | `Item-Upgrades.lua:322-406` | No compara 2H vs MH+OH combinados (salvo parámetro no usado en bolsas). |
| Upgrade para alt/offspec contra mejor score registrado | `Item-Upgrades.lua:419-464` | |
| Escaneo de bolsas (`C_Container`), cola por slot ordenada por score, notificación de nuevas mejoras | `Item-Upgrades.lua:558-734` | |
| **Auto-equip** (`autogearauto`): `C_Container.PickupContainerItem` + `EquipCursorItem` desde un timer, sin comprobar combate | `Item-Upgrades.lua:694-697`, `:743-761`; opción `Options.lua:1282` | No portable (§8). |
| Popup de mejora con Aceptar/Rechazar (rechazar ⇒ lista negra "bad upgrade") | `Item-Upgrades.lua:1177-1290`, `:1373-1488` | |
| Rechazo del diálogo "ligar al equipar" ⇒ lista negra | `Item-Upgrades.lua:1163-1171` | Buena idea; se adopta vía evento, no hook global. |
| Overlay de mejoras en bolsas y hooks de click: **comentados** en Forever | `Item-Upgrades.lua:1124-1162` | |
| Habilitación por nivel (`autogear_max`) | `Item-Upgrades.lua:1111-1119` | |
| Recompensa de misión: espera a que todas las opciones estén cacheadas; mejor % de mejora, si no mayor `sellPrice×cantidad`; glow con flecha o moneda | `Item-Quest.lua:18-123` | |
| Uso: `QuestAutoAccept` resalta y opcionalmente selecciona y entrega (`GetQuestReward`) | `QuestAutoAccept.lua:236-290` | Entrega automática no portable. |
| Ítem de misión equipable: caché `questid→itemid` desde metas `equipped` de la guía; ítems protegidos por zona; popup de equipar/reequipar | `Item-Quest.lua:125-392` | |
| GearFinder: validez de mazmorra (fase, nivel min/max, expansión, dificultad, sintonización por logro/quest), límites ±30/+5 niveles | `Item-GearFinder.lua:44-111`; constantes `Code-Forever/Item-GearFinder.lua:4-5` | |
| GearFinder: corrutina por lotes, reintento con abort tras 30 ciclos sin progreso, no mezclar 1H↔2H, dedupe entre slots pareados, ítems futuros | `Item-GearFinder.lua:152-372`, `:403-500` | |
| GearFinder UI: pestaña en `CharacterFrame` y ensanchado del frame de Blizzard | `Code-Forever/Item-GearFinder.lua:24-97` | Choca con "skin and inform" (SPEC-00 §4.6). |
| Dataset de fuentes: `Items["Classic Dungeons\\<Nombre>"] = { dungeonmap, normal, {boss, name, ALL={itemIDs}} }`, 40 entradas | `Guides-Forever/Dungeons/ZygorGearCommonCLASSIC.lua:5-3509` | Claves duplicadas (Stockade ×3, Ragefire ×3) se sobrescriben; ver D-5. Ficheros por facción vacíos (`do return end`). |
| Metadatos de mazmorra (instanceID, minLevel, difficulty, nombre) | `Data-Forever/Dungeons.lua:22-30` | Pertenece a SPEC-30/20; aquí se consume. |

### 3.1 Defectos y comportamientos NO portables tal cual

| ID | Comportamiento Zygor | Motivo | Decisión AR |
|---|---|---|---|
| D-1 | Auto-equipar mejoras desde un timer (`Item-Upgrades.lua:743-761`) | Equipar desde código sin hardware event es una zona gris; en combate el cambio de armadura falla; un BoE dispara el diálogo de ligado. SPEC-00 §3 prohíbe automatizar en nombre del jugador. | **Eliminado.** Solo botón "Equipar" (clic del jugador), bloqueado en `InCombatLockdown()`, diferido a `PLAYER_REGEN_ENABLED`. |
| D-2 | Dual wield por tabla de specs retail usando `playerspec`, que en Forever es `nil` (`Code-Forever/Item-ItemScore.lua:28-56`, `Item-ItemScore.lua:220`) | Resultado: solo pícaros "pueden" dual wield; guerreros/cazadores nunca. Además druida feral no dual-wieldea en Classic. | Detectar por **hechizo conocido** "Dual Wield" (674) y habilidad de arma, no por spec. Pendiente de verificar el API exacto en Forever (`C_SpellBook.IsSpellKnown` u homólogo). |
| D-3 | Caps reducen el peso a la mitad **siempre que el jugador no esté a nivel máximo** (`Item-ItemScore.lua:548-554`) | Durante todo el leveo el hit queda infravalorado; el valor equipado se suma de ítems, no del personaje. | Cap con efecto solo cuando el total equipado ≥ cap; modelo de cap configurable por build. |
| D-4 | `GetItemInfo` global/wrapper con caché persistente en SavedVariables (`Functions.lua:867-902`) | Global ausente en Forever; caché persistente de resultados posicionales es frágil entre parches. | `C_Item.*` + `Item` mixin asíncrono; caché persistente solo de campos derivados con versión de build. |
| D-5 | Dataset con claves duplicadas y escapes `\\\B` inconsistentes (`ZygorGearCommonCLASSIC.lua`, listado de claves) | Datos perdidos silenciosamente. | Clave = `instanceID` numérico + validador de dataset en build/test. |
| D-6 | Parseo de `CONSOLE_MESSAGE` en inglés para skill-ups (`Item-ItemScore.lua:1331-1347`) | Localización y evento no garantizado. | `SKILL_LINES_CHANGED` + `C_SkillInfo` (verificar presencia del evento en Forever). |
| D-7 | Import Pawn referencia tablas inexistentes en Forever | Roto. | Reimplementar con tabla de mapeo propia. |
| D-8 | Pestaña inyectada en `CharacterFrame`, cambiando su ancho (`Code-Forever/Item-GearFinder.lua:24-83`) | Taint/conflictos con otros addons; viola "skin and inform". | Ventana propia (pestaña del shell SPEC-70) + botón anclado opcional sin redimensionar frames de Blizzard. |
| D-9 | Entrega automática de la misión tras elegir recompensa (`QuestAutoAccept.lua:270-290`) | Prohibido (SPEC-00 §3). | Solo resaltado; selección opcional de la recompensa visible si el API lo permite sin acción protegida (pregunta abierta Q-3). |
| D-10 | Guardas de *secret values* solo en retail (`Item-ItemScore.lua:1063-1073`) | En Forever también existen secret values. | Toda lectura de líneas de tooltip pasa por `AR.Api.IsSecret`. |
| D-11 | Abalorios (trinkets) no puntuados | Limitación consciente; los trinkets Classic son "Use:" | Mantener exclusión en v1, con override manual de score por ítem (dataset). |

## 4. Requisitos funcionales

| ID | Requisito |
|---|---|
| RF-60-01 | **Servicio de información de ítem asíncrono.** `AR.Items` debe aceptar itemID o itemLink, devolver inmediatamente los datos si están cacheados o un estado "pendiente", solicitar la carga (`Item` mixin / `C_Item.RequestLoadItemDataByID`) y notificar por callback/mensaje interno cuando llegue `ITEM_DATA_LOAD_RESULT`. Debe deduplicar peticiones concurrentes del mismo ítem y manejar ítems inexistentes (resultado `success=false`). |
| RF-60-02 | **Normalización de clave de ítem.** Toda caché se indexa por una clave canónica derivada del link (itemID + sufijo/random enchant si existe), ignorando campos irrelevantes (nivel de personaje, especialización en link). |
| RF-60-03 | **Extracción de stats por API.** Obtener stats con `C_Item.GetItemStats` y normalizarlas al vocabulario canónico de AR (catálogo de stats, §7.1). |
| RF-60-04 | **Extracción complementaria por tooltip.** Con `C_TooltipInfo.GetHyperlink` obtener: clases permitidas, nivel requerido, líneas "Equip:" con stats Classic (hit %, crit %, spell damage por escuela, sanación, MP5, defensa, resistencias), DPS y velocidad de arma, armadura. Los patrones se construyen desde las cadenas globales de Blizzard del locale activo, no con texto fijo. Las stats obtenidas por API prevalecen sobre las de tooltip ante conflicto. |
| RF-60-05 | **Catálogo de stats canónico.** Mantener un catálogo único (ID canónico, nombre visible localizable, fuentes API, patrones de tooltip, indicador `multi`) consumido por extracción, pesos, UI y import/export. |
| RF-60-06 | **Modelo de pesos por clase/build.** Proveer pesos por defecto por clase y build (p. ej. 3-4 builds por clase), con: lista de tipos de ítem permitidos y su rango de nivel (desde/hasta), pesos por stat, caps opcionales. Opcional: pesos por tramo de nivel (pregunta abierta Q-1). |
| RF-60-07 | **Selección de build.** El jugador elige build activo por personaje; por defecto se propone el build que sugiera el Talent Advisor (SPEC-50) a partir de los puntos gastados por árbol. |
| RF-60-08 | **Pesos personalizados.** El jugador puede sobrescribir cualquier peso por build, restaurar defaults y ver qué builds usan pesos custom. |
| RF-60-09 | **Import/export de pesos** en un formato de texto compatible con cadenas tipo Pawn ("Pawn: v1: …"), con mapeo explícito de nombres y aviso de stats no soportadas. |
| RF-60-10 | **Motor de puntuación.** Score = Σ(valor×peso) + armadura y DPS al peso mínimo (10 % del menor peso positivo) si el build no los pondera + ajustes de tipo de armadura (gracia de 10 niveles ×0,9; pasada la gracia ×0,5) + ajuste de caps. Debe poder devolver un desglose (verbose) para depuración y tooltip avanzado. |
| RF-60-11 | **Caps.** Si el valor total equipado de una stat con cap (excluyendo el ítem del mismo slot que se reemplaza) ya alcanza el cap, el exceso aporta con peso reducido (factor configurable, defecto 0,5). No se penaliza por "no estar a nivel máximo" (corrige D-3). |
| RF-60-12 | **Puntuación multi-perfil.** Un ítem se puntúa para el build activo y, bajo demanda, para otros builds del personaje y para alts conocidos de la misma facción-reino. |
| RF-60-13 | **Reglas de equipabilidad.** Un ítem es válido si: tiene slot de equipo; su subclase está permitida por el build en el nivel actual; el personaje posee la habilidad de arma/armadura (skillLine); la línea de clases permitidas incluye la clase; el nivel requerido ≤ nivel del personaje (o marca "válido en el futuro"). Devuelve `{valid, validFuture, final, reason}` con `reason` codificado (no texto libre). |
| RF-60-14 | **Slots y armas.** Mapeo INVTYPE→slots: 1H a mano principal (y secundaria solo con dual wield), 2H a mano principal (bloquea secundaria), off-hand/escudo/sostenible a secundaria, anillos a 2 slots, abalorios excluidos en v1, rango/arrojadiza/varita/reliquia a slot de rango. Dual wield por hechizo conocido, no por spec (corrige D-2). |
| RF-60-15 | **Únicos-equipados.** Respetar `C_Item.GetItemUniqueness` y un dataset de familias manuales; no sugerir un segundo ejemplar si se alcanza el máximo, salvo como reemplazo del mismo. |
| RF-60-16 | **Escaneo de equipado.** Puntuar los slots equipados al iniciar, al cambiar equipo, nivel, build o habilidades; reintentar con backoff si falta información; persistir el mejor score por slot y build. |
| RF-60-17 | **Detección de mejoras en bolsas.** Tras `BAG_UPDATE_DELAYED` (con debounce), evaluar cada ítem equipable de las bolsas contra el equipado: slot vacío ⇒ mejora; equipado inválido o gris con score 0 ⇒ mejora; si no, mejora si score nuevo > score actual. Mantener una cola por slot ordenada por score. |
| RF-60-18 | **Coherencia 1H/2H.** No sugerir cambiar entre 2H y 1H(+OH) salvo comparando el par completo (score 2H vs. score MH+OH, usando el mejor OH disponible). |
| RF-60-19 | **Protecciones.** No sugerir reemplazar: ítems de misión que la guía requiere equipados (RF-60-24), ítems en lista de protección (dataset), equipo de pesca mientras hay caña equipada, ítems usados por la ruta de navegación (SPEC-30). |
| RF-60-20 | **Notificación de mejoras.** Al detectar mejoras nuevas, notificar (centro de notificaciones de SPEC-70) y/o mostrar popup con: ítem nuevo, ítem reemplazado, % de cambio, diferencias de stats y botones "Equipar", "No sugerir más", "Opciones". |
| RF-60-21 | **Equipar con clic, nunca automático.** "Equipar" solo se ejecuta desde un clic del jugador fuera de combate. En combate el botón se deshabilita y la sugerencia se reofrece tras `PLAYER_REGEN_ENABLED`. Si el ítem requiere confirmación de ligado, se deja el diálogo de Blizzard; si el jugador cancela, el ítem pasa a la lista de rechazados. |
| RF-60-22 | **Lista de rechazados.** "No sugerir más" añade la clave del ítem a una lista por personaje y build; gestionable desde opciones (ver/limpiar). |
| RF-60-23 | **Asesor de recompensa de misión.** En `QUEST_COMPLETE` con opciones de recompensa: esperar a que todas carguen (RF-60-01); elegir la de mayor % de mejora; si ninguna es mejora, la de mayor valor de venta × cantidad; resaltar con icono (flecha=mejora, moneda=venta). Nunca entregar la misión. |
| RF-60-24 | **Ítems de misión equipables.** Si el paso actual de la guía contiene una meta "equipar ítem X" (SPEC-20/21), ofrecer popup para equiparlo (clic), recordar el ítem reemplazado y, al completar la misión, ofrecer reequiparlo. Proteger ítems por zona (dataset). |
| RF-60-25 | **GearFinder: dataset de fuentes.** Cargar bajo demanda un dataset de fuentes de equipo: instancia (instanceID), dificultad, rango de nivel, fase, sintonización (quest/logro), jefes (encounter/NPC, nombre localizable) e ítems por clase o `ALL`, más fuentes de misión (questID por facción). |
| RF-60-26 | **GearFinder: validez de fuente.** Filtrar fuentes por fase activa, nivel máximo superado, nivel mínimo > nivel+5 (futura), nivel máx. escalado < nivel−30 (superada), filtros de dificultad del usuario y sintonización; producir razón codificada. |
| RF-60-27 | **GearFinder: búsqueda.** Puntuar ítems de fuentes válidas en lotes por frame (sin bloquear), ignorar ítems de misiones ya completadas, no mezclar 1H↔2H respecto al arma actual, deduplicar el mismo ítem entre slots pareados, ordenar por score y, si quedan slots sin mejora, buscar en fuentes futuras. Abortar tras N ciclos sin progreso (ítems que no cargan). |
| RF-60-28 | **GearFinder: presentación.** Ventana/pestaña propia con mejor mejora por slot: ítem, % de cambio, instancia, jefe, misión de origen y acceso a la guía de mazmorra correspondiente (SPEC-20). Resultados invalidados al cambiar equipo, nivel o build. |
| RF-60-29 | **Tooltip de ítem.** Añadir bloque "AzerothRoute ItemScore (<build>)": por cada slot aplicable, % de cambio o "Equipado"/"Mejora"/"Mejora futura (nivel N)"/"No válido: <razón>"; alts y builds secundarios para los que es mejora; desglose opcional en modo depuración. Si no hay build seleccionado, indicarlo. |
| RF-60-30 | **Habilitación y límites.** Opciones: activar/desactivar módulo, desactivar al nivel máximo, tooltips, popup vs. solo notificación, "solo mejor por slot", filtro por slot, filtros de dificultad del GearFinder, asesor de recompensa. |

## 5. Requisitos no funcionales

| ID | Requisito |
|---|---|
| RNF-60-01 | Sin llamadas a globales clásicos ausentes (`GetItemInfo`, `GetItemStats` global, `GetSkillLineInfo`, `GetNumSkillLines`). Todo vía `AR.Api` → `C_Item`, `C_TooltipInfo`, `C_SkillInfo`, `C_Container`. |
| RNF-60-02 | Ninguna acción protegida ni automatización en nombre del jugador: no equipar fuera de un hardware event, no `GetQuestReward`, nada en combate (`InCombatLockdown()`). |
| RNF-60-03 | Rendimiento: el hook de tooltip debe resolver en < 1 ms con caché caliente; el escaneo de bolsas completo (≈100 slots) < 5 ms por frame, repartido en varios frames si excede; el GearFinder procesa por lotes (p. ej. ≤ 50 ítems/frame) sin caída perceptible de FPS. |
| RNF-60-04 | Memoria: caché en memoria LRU acotada (p. ej. 2.000 entradas); entradas de tooltip temporales purgadas tras 60 s; dataset de fuentes y pesos cargados de forma diferida. |
| RNF-60-05 | Robustez ante secret values: cualquier texto/valor de tooltip o unidad se comprueba con `AR.Api.IsSecret` antes de comparar o parsear; si es secreto, se omite esa línea sin error. |
| RNF-60-06 | Localización: extracción por tooltip basada en cadenas globales del cliente; sin tablas de nombres traducidos para habilidades (solo IDs). Funcional en enUS/esES/esMX/deDE/frFR como mínimo. |
| RNF-60-07 | Determinismo: mismo ítem + mismo ruleset ⇒ mismo score; caché invalidada de forma total y explícita al cambiar ruleset, nivel o habilidades. |
| RNF-60-08 | Persistencia versionada: pesos custom, rechazados, mejor score por slot y alts en SavedVariables con versión de esquema y migraciones (SPEC-10). |
| RNF-60-09 | Datos auditables: datasets validados por un script/test de integridad (claves únicas, itemIDs numéricos, stats del catálogo) antes de publicar. |
| RNF-60-10 | Sin dependencia de LibGratuity ni de Ace3 (SPEC-00 §5). |

## 6. Diseño

### 6.1 Componentes

| Componente | Responsabilidad | Consume | Expone a |
|---|---|---|---|
| `AR.Items` (ItemInfoService) | Carga asíncrona, caché de info básica (nombre, calidad, equipLoc, class/subclass, ilvl, sellPrice, icono, nivel req.) | `C_Item`, `Item` mixin, `ITEM_DATA_LOAD_RESULT` | Todo el addon (SPEC-40, 51, 80 también) |
| `AR.Gear.Stats` (StatExtractor) | Stats canónicas por ítem, requisitos de tooltip | `AR.Items`, `C_Item.GetItemStats`, `C_TooltipInfo` | Score, Rules, UI |
| `AR.Gear.Catalog` | Catálogo de stats, tipos y slots | datos estáticos | Stats, Weights, UI |
| `AR.Gear.Weights` | Rulesets por clase/build, overrides, import/export | dataset de pesos, SavedVariables | Score |
| `AR.Gear.Rules` | Equipabilidad, slots, dual wield, únicos, habilidades | `C_SkillInfo`, spells conocidos, `C_Item.GetItemUniqueness` | Score, Upgrades, Finder |
| `AR.Gear.Score` | Score por ruleset con desglose; caché por (clave ítem, ruleset) | Stats, Weights, Rules | Upgrades, Finder, Tooltip, QuestReward |
| `AR.Gear.Equipped` | Snapshot de equipado y totales de stats | `GetInventoryItemLink`, Score | Score (caps), Upgrades |
| `AR.Gear.Upgrades` | Cola de mejoras de bolsas, rechazados, notificación, popup, acción de equipar | `C_Container`, Equipped, Score | UI shell (SPEC-70), SPEC-80 |
| `AR.Gear.QuestReward` | Recomendación de recompensa | `GetNumQuestChoices`/`GetQuestItemLink` (verificar en Forever), Score | QuestFrame overlay |
| `AR.Gear.QuestEquip` | Ítems de misión a equipar/reequipar | Guide engine (metas `equipped`), SPEC-40 | Upgrades (protección) |
| `AR.Gear.Finder` | Dataset de fuentes, filtros, búsqueda por corrutina, resultados | dataset fuentes, `C_QuestLog`, Score | UI GearFinder |
| `AR.Gear.Tooltip` | Inyección de líneas en tooltip de ítem | `TooltipDataProcessor`, Score, Upgrades | — |

### 6.2 Flujos principales

**F-1 Obtener datos de un ítem**
1. Consumidor pide `AR.Items:Get(link)`.
2. Si la clave canónica está en caché → devuelve entrada.
3. Si no, registra callback, solicita carga (una sola vez por clave) y devuelve `pending`.
4. `ITEM_DATA_LOAD_RESULT(itemID, success)` → si `success`, construye entrada básica; si no, entrada de error (cacheada con TTL corto).
5. Emite mensaje interno `AR_ITEM_READY(key)` y ejecuta callbacks.

**F-2 Extraer stats**
1. Para ítems equipables (equipLoc ≠ vacío): `C_Item.GetItemStats(link)` → mapa API.
2. `C_TooltipInfo.GetHyperlink(link)` → líneas (izquierda/derecha); descartar líneas secretas.
3. Parsear: clases permitidas, nivel requerido, líneas "Equip:" (stats Classic), DPS/velocidad, armadura, resistencias; ignorar bonus de set/socket.
4. Fusionar (API prevalece); normalizar a IDs canónicos; aplicar `multi`.
5. Si la info de hechizos "Equip:" no está cargada (texto incompleto), solicitar carga de spell (`C_Spell.RequestLoadSpellData`), marcar entrada como `partial` y reprocesar en `SPELL_DATA_LOAD_RESULT`.

**F-3 Puntuar**
1. Obtener ruleset efectivo (defaults + overrides) para (personaje, build).
2. Σ stat×peso con ajuste de caps (RF-60-11).
3. Añadir armadura/DPS al peso mínimo si no ponderados.
4. Ajuste por tipo de armadura y nivel (gracia).
5. Guardar en caché `scores[personaje][build]`.

**F-4 Detectar mejoras en bolsas**
1. Disparadores: `BAG_UPDATE_DELAYED`, `PLAYER_EQUIPMENT_CHANGED` (debounce 0,5 s), cambio de nivel/build/habilidades, paso de guía cambiado.
2. Snapshot equipado → scores por slot (reintento con backoff si falta info).
3. Recorrer bolsas → para cada equipable válido calcular mejora por slot(s) con reglas 1H/2H, únicos, protecciones, rechazados.
4. Cola por slot ordenada; detectar "nuevas" vs. ya reportadas.
5. Notificar (RF-60-20). Si en combate, posponer notificación interactiva hasta `PLAYER_REGEN_ENABLED`.

**F-5 Equipar (acción del jugador)**
1. Clic en "Equipar" (hardware event) → comprobar `InCombatLockdown()`; si en combate, rechazar con mensaje.
2. Revalidar que el ítem sigue en la bolsa/slot esperados.
3. Ejecutar equipamiento con API de equipo no protegida fuera de combate (`C_Item.EquipItemByName` o equivalente; verificar en Forever).
4. Si aparece confirmación de ligado, delegar en el diálogo de Blizzard; si se cancela (`EQUIP_BIND_*` / cancelación), marcar rechazado.
5. Rescanear tras `PLAYER_EQUIPMENT_CHANGED`.

**F-6 Recompensa de misión**
1. `QUEST_COMPLETE` → si hay > 1 opción, pedir carga de todas.
2. Cuando todas listas: evaluar mejora (`rawvalues`) y valor de venta.
3. Mostrar overlay sobre el botón de recompensa de Blizzard (frame propio anclado, sin modificar atributos del frame de Blizzard).
4. `QUEST_FINISHED` → ocultar overlay.

**F-7 GearFinder**
1. Usuario abre GearFinder → si resultados válidos en caché, mostrarlos.
2. Cargar dataset de fuentes (lazy), filtrar fuentes (RF-60-26).
3. Corrutina: por lotes, solicitar datos, puntuar, encolar mejoras; yield por frame; actualizar progreso.
4. Post-proceso: ordenar, dedupe slots pareados, fuentes futuras si faltan slots.
5. Pintar resultados; invalidar con `PLAYER_EQUIPMENT_CHANGED`, nivel, build.

### 6.3 Eventos WoW usados

| Evento | Uso |
|---|---|
| `ITEM_DATA_LOAD_RESULT` | Completar entradas pendientes de `AR.Items` |
| `SPELL_DATA_LOAD_RESULT` | Reprocesar ítems con efectos "Equip:" incompletos |
| `PLAYER_EQUIPMENT_CHANGED` | Rescan de equipado; invalidar GearFinder |
| `BAG_UPDATE_DELAYED` | Rescan de bolsas |
| `PLAYER_LEVEL_UP` | Recalcular rulesets (con retardo: el nivel se actualiza después) |
| `CHARACTER_POINTS_CHANGED` / evento de talentos de Forever | Re-sugerir build (vía SPEC-50) |
| `SKILL_LINES_CHANGED` (verificar) | Actualizar habilidades de arma/armadura |
| `SPELLS_CHANGED` | Detectar aprendizaje de Dual Wield |
| `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED` | Bloquear/reanudar acciones interactivas |
| `QUEST_COMPLETE` / `QUEST_FINISHED` | Asesor de recompensa |
| `EQUIP_BIND_CONFIRM` / `AUTOEQUIP_BIND_CONFIRM` (verificar) | Detectar diálogo de ligado y su cancelación |
| Mensajes internos `AR_STEP_CHANGED`, `AR_ROUTE_CHANGED` | Protección de ítems de misión y de ruta |

### 6.4 Interfaces públicas (pseudo-firmas)

| Componente | Operación | Entrada | Salida |
|---|---|---|---|
| `AR.Items` | `Get` | itemID o link | entrada básica o `pending` |
| `AR.Items` | `Request` | itemID/link, callback | id de petición |
| `AR.Items` | `Key` | link | clave canónica |
| `AR.Gear.Stats` | `GetStats` | link | mapa `statID→valor`, requisitos, flag `partial` |
| `AR.Gear.Weights` | `GetRuleset` | personaje, buildId | ruleset efectivo |
| `AR.Gear.Weights` | `SetOverride` / `ResetBuild` | buildId, statID, peso | — |
| `AR.Gear.Weights` | `Import` / `Export` | cadena | resultado + stats ignoradas / cadena |
| `AR.Gear.Rules` | `IsValid` | link, opciones (`future`, personaje, build) | `valid, validFuture, final, reasonCode` |
| `AR.Gear.Rules` | `GetSlots` | entrada de ítem, contexto | slot1, slot2, esDosManos |
| `AR.Gear.Score` | `Score` | link, personaje?, build?, `verbose?` | score, ok, desglose |
| `AR.Gear.Upgrades` | `IsUpgrade` | link, opciones | `isUpgrade, slot, change, score, reason, slot2, change2` |
| `AR.Gear.Upgrades` | `GetQueue` | — | mejoras por slot |
| `AR.Gear.Upgrades` | `Equip` | entrada de cola | resultado (solo desde UI, fuera de combate) |
| `AR.Gear.Upgrades` | `Reject` / `ClearRejected` | link | — |
| `AR.Gear.QuestReward` | `Recommend` | — | índice, razón (`upgrade`/`money`/`only`/`pending`) |
| `AR.Gear.Finder` | `Run` / `GetResults` / `Invalidate` | — | resultados por slot |

### 6.5 Códigos de razón (validez / mejora)

`ok`, `not_equipment`, `type_not_allowed`, `armor_outleveled`, `level_required`, `no_skill`, `wrong_class`, `unique_limit`, `rejected`, `protected_quest_item`, `protected_route_item`, `fishing`, `hand_mismatch`, `not_better`, `pending_data`, `trinket_unscored`. Para fuentes: `phase_inactive`, `outleveled`, `too_high`, `filtered_difficulty`, `attunement_needed`, `no_data`.

## 7. Modelo de datos

### 7.1 Catálogo de stats (`stat_catalog`)

| Campo | Tipo | Descripción |
|---|---|---|
| `id` | string | ID canónico (`STRENGTH`, `HIT_SPELL`, `SPELL_DAMAGE_NATURE`, `MP5`, `ARMOR`, `DPS`…) |
| `labelKey` | string | Clave de localización |
| `apiKeys` | lista string | Claves de `C_Item.GetItemStats` que mapean a este ID |
| `tooltipTemplates` | lista string | Nombres de cadenas globales usadas para construir patrones |
| `multi` | lista string? | IDs que recibe una misma línea (p. ej. daño y sanación) |
| `category` | enum | `primary`, `secondary`, `school`, `defense`, `resist`, `weapon`, `misc` |
| `pawnName` | string? | Nombre en el formato de import/export |

### 7.2 Dataset de pesos (`gear_weights`)

| Campo | Tipo | Descripción |
|---|---|---|
| `class` | string | Token de clase (`WARRIOR`…) |
| `builds[]` | lista | Builds de la clase |
| `builds[].id` | string | ID estable (`WARRIOR_ARMS`), no índice numérico |
| `builds[].nameKey` | string | Clave localizable |
| `builds[].talentTree` | entero? | Árbol dominante para auto-sugerir (enlace SPEC-50) |
| `builds[].role` | enum | `tank`, `healer`, `melee`, `ranged`, `caster` |
| `builds[].itemTypes` | mapa `typeID→{from?, until?}` | Tipos permitidos y rango de nivel (sustituye la codificación con signo de Zygor) |
| `builds[].weights` | mapa `statID→número` | Pesos |
| `builds[].weightsByLevel` | lista `{minLevel, weights}`? | Opcional (Q-1) |
| `builds[].caps` | mapa `statID→{value, overflowFactor}` | Caps |
| `meta.version` / `meta.source` | string | Versión y origen de los pesos (autoría propia) |

Autoría: pesos derivados de fuentes públicas de theorycraft de Classic adaptadas a Forever; documentar la fuente por build en `meta.source`. No copiar los valores de Zygor.

### 7.3 Dataset de fuentes de equipo (`gear_sources`)

| Campo | Tipo | Descripción |
|---|---|---|
| `instanceID` | entero | Clave única (no nombre de guía) |
| `kind` | enum | `dungeon`, `raid`, `quest`, `world` |
| `difficulty` | entero | ID de dificultad |
| `minLevel` / `maxLevel` / `maxScaleLevel` | entero | Rango |
| `phase` | string? | Fase de contenido Forever |
| `attunement` | `{questID?, achievementID?, questOn?}` | Requisitos |
| `guideRef` | string? | Guía de mazmorra asociada (SPEC-20) |
| `encounters[]` | lista | Jefes/cofres |
| `encounters[].encounterID` / `npcID` | entero? | Identificador |
| `encounters[].nameKey` | string | Nombre localizable |
| `encounters[].phase` | string? | Fase del jefe |
| `encounters[].quest` | `{alliance?, horde?}` | Misión que otorga el ítem |
| `encounters[].items` | mapa `classToken|ALL → lista itemID` | Botín relevante |

Validación: `instanceID` único, itemIDs numéricos, sin claves duplicadas (corrige D-5). Fuente de datos: pipeline propio (SPEC-04-esquemas), no copia del dataset de Zygor.

### 7.4 Datasets auxiliares

| Dataset | Campos | Uso |
|---|---|---|
| `unique_families` | `familyID → {itemIDs, max}` | Únicos no informados por API |
| `protected_items` | `itemID → {zone?, quest?, always?}` | Ítems que no deben reemplazarse |
| `fishing_items` | lista itemID | Protección de pesca |
| `skill_map` | `skillLineID → typeID` | Habilidades de arma/armadura (solo IDs) |
| `item_overrides` | `itemID → {score?, slotExclude?}` | Trinkets u objetos especiales (D-11) |

### 7.5 Estado persistido (SavedVariables)

| Ámbito | Clave | Contenido |
|---|---|---|
| personaje | `gear.activeBuild` | ID de build |
| personaje | `gear.overrides[buildId][statId]` | Pesos custom |
| personaje | `gear.rejected[buildId][itemKey]` | Rechazados |
| personaje | `gear.bestBySlot[buildId][slot]` | Mejor score registrado |
| personaje | `gear.questEquip` | `{itemID, replacedItemID, questID}` |
| facción-reino | `alts[nombre]` | clase, nivel, dualWield, `bestBySlot`, activeBuild |
| perfil | `gear.options.*` | Opciones RF-60-30 |
| global (opcional) | `itemCache` | Campos derivados con `build` y TTL |

### 7.6 Entrada de caché en memoria (`ItemEntry`)

| Campo | Descripción |
|---|---|
| `key`, `itemID`, `link` | Identidad |
| `quality`, `equipLoc`, `classID`, `subclassID`, `itemLevel`, `reqLevel`, `sellPrice`, `icon` | Info básica |
| `stats` | Mapa canónico |
| `allowedClasses` | Lista de tokens (del tooltip) |
| `slot1`, `slot2`, `twoHand` | Slots |
| `partial` | Faltan datos de spells |
| `scores[personaje][build]` | Caché de score |
| `validity` | `{valid, validFuture, reason}` del contexto activo |
| `temporary`, `touchedAt` | Para purga LRU/TTL |

## 8. Restricciones Forever y riesgos

| Tema | Restricción / riesgo | Mitigación |
|---|---|---|
| `GetItemInfo` global ausente | Zygor depende de un wrapper (`Functions.lua:867`) | `AR.Api` mapea a `C_Item.GetItemInfo`/`GetItemInfoInstant` + `Item` mixin |
| Datos asíncronos | `C_Item` devuelve `nil` hasta cachear | F-1, estados `pending`, nunca bucles de reintento por timer sin límite |
| Stats Classic como "Equip:" | `C_Item.GetItemStats` puede no incluir hit/crit/spell damage de Classic | Tooltip complementario + precarga de spells bajo demanda (F-2 paso 5). **Verificar** en cliente qué devuelve `GetItemStats` en Forever |
| Secret values | Texto de tooltip/unidad puede ser secreto | `AR.Api.IsSecret` en cada línea (RNF-60-05) |
| Auto-equip | Prohibido como automatización; en combate falla | Solo clic del jugador fuera de combate (RF-60-21) |
| Selección/entrega de recompensa | `GetQuestReward` automático prohibido | Solo resaltado (RF-60-23) |
| Frames de Blizzard | Modificar `CharacterFrame`/`QuestInfoRewardsFrame` causa taint | Overlays propios anclados; sin cambiar tamaños ni atributos |
| Dual wield | Zygor usa specs retail inexistentes | Hechizo conocido (RF-60-14) |
| Localización de patrones | Cadenas globales pueden variar en Forever | Tests por locale; fallback a stats API |
| Datos de contenido Forever | Ítems nuevos (IDs altos ≥ 250000 observados en el dataset Zygor) y mazmorras nuevas (p. ej. "Hall of Thanes", "Excavation Site: Wetlands") | Pipeline de datos dedicado; dataset versionado |
| Pesos | Calidad de recomendaciones depende de pesos; sin combat log no se puede calibrar en vivo | Pesos editables + import Pawn + fuente documentada |
| Escalado | Caps y pesos únicos para todos los niveles | Opción `weightsByLevel` (Q-1) |

## 9. Criterios de aceptación

| ID | Criterio | RF |
|---|---|---|
| CA-60-01 | Pedir 50 ítems no cacheados a la vez produce 50 resultados sin errores Lua y sin peticiones duplicadas; ítem inexistente devuelve error controlado. | 01, 02 |
| CA-60-02 | Para un ítem Classic con "Equip: +1% hit" y "+12 spell damage", el extractor devuelve `HIT=1` y `SPELL_DAMAGE=12` en enUS y esES. | 03-05 |
| CA-60-03 | Con un build de caster, un ítem de cuero puntúa ×0,9 entre nivel N y N+9 y ×0,5 desde N+10 cuando el build limita cuero hasta N. | 06, 10 |
| CA-60-04 | Si el hit equipado ≥ cap, un ítem con hit adicional suma ese hit al factor de exceso; si < cap, al peso completo, independientemente del nivel. | 11 |
| CA-60-05 | Guerrero con Dual Wield aprendido: una 1H aparece como mejora posible en mano secundaria; sin el hechizo, no. | 13, 14 |
| CA-60-06 | Con una 2H equipada, una 1H solo se sugiere si score(1H + mejor OH) > score(2H). | 18 |
| CA-60-07 | Al lootear una mejora, aparece notificación/popup; "Equipar" en combate no hace nada y avisa; fuera de combate equipa y desaparece la sugerencia. Ningún registro de "Interface action failed". | 17, 20, 21 |
| CA-60-08 | "No sugerir más" impide que el ítem vuelva a sugerirse tras recargar la UI. | 22 |
| CA-60-09 | En una misión con 3 recompensas, se resalta la que más mejora; si ninguna mejora, la de mayor valor de venta; la misión nunca se entrega sola. | 23 |
| CA-60-10 | Un ítem requerido equipado por el paso de la guía nunca se sugiere reemplazar mientras la misión está activa. | 19, 24 |
| CA-60-11 | GearFinder a nivel 30 lista mejoras de mazmorras válidas con jefe y mazmorra; no lista instancias de fase inactiva ni misiones completadas; la UI no baja de 30 FPS durante la búsqueda. | 25-28 |
| CA-60-12 | El tooltip de un ítem equipable muestra % por slot, mejoras para alts conocidos y no lanza error con líneas secretas. | 29, RNF-05 |
| CA-60-13 | Import de una cadena Pawn válida aplica pesos y lista stats ignoradas; export y re-import producen los mismos pesos. | 09 |
| CA-60-14 | El validador de datasets falla si hay `instanceID` duplicado o stat desconocida. | 25, RNF-09 |

## 10. Dependencias

| Spec | Relación |
|---|---|
| 10-core | Bus de eventos, mensajes internos, SavedVariables versionadas, `AR.Api` (probes, `IsSecret`), timers/debounce, carga lazy de datasets |
| 20-guide-engine | Metas `equipped`/`unequipped` del paso actual, mensaje de paso cambiado, guías de mazmorra para enlazar desde GearFinder |
| 21-parser | Sintaxis de metas de equipar ítem en el DSL |
| 30-navigation | Ítems usados por la ruta (protección), posición/zona para ítems protegidos por zona, metadatos de mazmorras |
| 40-quest-system | QuestDB (nombres de misión, estado completado), eventos de misión, ventana de recompensa |
| 50-talent-advisor | Build sugerido según talentos → build de pesos por defecto |
| 51-professions-skills | Habilidades (skill lines) compartidas: armas/armadura vía `C_SkillInfo` |
| 70-ui-shell | Centro de notificaciones, popups, ventana/pestaña GearFinder, panel de opciones de pesos |
| 80-inventory-gold-actionbar | Consume `AR.Items` y `IsUpgrade` para no vender mejoras; overlay opcional de bolsas |

## 11. Estimación por RF

Tamaños: S ≤ 1 día, M 2-3 días, L 4-6 días (días-persona, incluye pruebas).

| RF | Título | Tamaño | Días |
|---|---|---|---|
| RF-60-01 | Servicio de ítems asíncrono | M | 3 |
| RF-60-02 | Clave canónica | S | 0,5 |
| RF-60-03 | Stats por API | S | 1 |
| RF-60-04 | Stats por tooltip | L | 5 |
| RF-60-05 | Catálogo de stats | M | 2 |
| RF-60-06 | Modelo de pesos (+ autoría de datos 9 clases) | L | 5 |
| RF-60-07 | Selección de build | S | 1 |
| RF-60-08 | Pesos personalizados | M | 2 |
| RF-60-09 | Import/export Pawn | M | 2 |
| RF-60-10 | Motor de puntuación | M | 3 |
| RF-60-11 | Caps | S | 1 |
| RF-60-12 | Multi-perfil (alts/builds) | M | 2 |
| RF-60-13 | Reglas de equipabilidad | M | 3 |
| RF-60-14 | Slots y armas / dual wield | M | 2 |
| RF-60-15 | Únicos-equipados | S | 1 |
| RF-60-16 | Escaneo de equipado | M | 2 |
| RF-60-17 | Mejoras en bolsas | M | 3 |
| RF-60-18 | Coherencia 1H/2H | M | 2 |
| RF-60-19 | Protecciones | S | 1 |
| RF-60-20 | Notificación y popup | M | 3 |
| RF-60-21 | Equipar con clic / combate / ligado | M | 2 |
| RF-60-22 | Rechazados | S | 1 |
| RF-60-23 | Asesor de recompensa | M | 2 |
| RF-60-24 | Ítems de misión equipables | M | 3 |
| RF-60-25 | Dataset de fuentes (esquema + pipeline inicial) | L | 6 |
| RF-60-26 | Validez de fuente | M | 2 |
| RF-60-27 | Búsqueda por corrutina | M | 3 |
| RF-60-28 | UI GearFinder | L | 4 |
| RF-60-29 | Tooltip | M | 3 |
| RF-60-30 | Opciones | S | 1 |
| **Total** | | | **≈ 72,5** |

## 12. Preguntas abiertas

| ID | Pregunta | Impacto |
|---|---|---|
| Q-1 | ¿Se requieren pesos por tramo de nivel (p. ej. 1-20, 21-40, 41-60) o basta un juego por build como Zygor? | Esquema `weightsByLevel`, esfuerzo de autoría |
| Q-2 | ¿Qué devuelve exactamente `C_Item.GetItemStats` en Forever para stats Classic "Equip:" (hit %, spell damage por escuela, MP5)? Verificar en cliente. | Peso relativo de la extracción por tooltip |
| Q-3 | ¿Es seguro pre-seleccionar la recompensa en la UI de Blizzard (sin entregar) en Forever, o debe quedarse en resaltado puro? | RF-60-23, opción `autoselect` |
| Q-4 | ¿API exacta y estado de protección de equipar desde bolsa en Forever (`C_Item.EquipItemByName` vs. pickup+equip) y eventos de confirmación de ligado? | RF-60-21 |
| Q-5 | ¿Evento disponible para cambios de habilidades (`SKILL_LINES_CHANGED`) y API para "hechizo conocido" (Dual Wield 674) en Forever? | RF-60-13/14 |
| Q-6 | ¿Puntuar abalorios en v1 mediante `item_overrides` manuales o mantener exclusión total? | D-11, RF-60-14 |
| Q-7 | ¿El GearFinder debe incluir recompensas de misión del mundo (dataset de SPEC-40) además de mazmorras? | Alcance de RF-60-25 |
| Q-8 | ¿Fuente/licencia de los pesos por defecto (theorycraft público) y responsable de mantenerlos? | RF-60-06, legal |
