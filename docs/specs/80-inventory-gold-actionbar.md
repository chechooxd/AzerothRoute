# SPEC-80 · Inventario, oro, barra de acción y misceláneos

> Proyecto **AzerothRoute** (`AR`). Cliente WoW Forever, interface 16001, API estilo Mainline.
> Esta spec asume como ley las restricciones de [00-plataforma-forever.md](../00-plataforma-forever.md):
> nada de automatización en nombre del jugador, botones secure propios respetando `InCombatLockdown()`,
> secret values, sin Ace3 en v1, namespace `AR`.
>
> Referencia analizada: `F:\addons\ZygorGuidesViewerForever` (solo lectura). Las citas `archivo:línea`
> apuntan a esa carpeta. No se copia código ni datos de Zygor: se describe comportamiento y esquemas.

---

## 1. Propósito

Definir los servicios de soporte que rodean al motor de guías:

1. **Servicio de inventario**: conteo fiable de items en bolsas y banco, usado por goals como
   `collect`/`get`/`buy`/`use` del motor (SPEC-20).
2. **Asistencia de vendedor**: detección de basura, lista de compra de la guía y reparación,
   siempre con acción final del jugador.
3. **Barra de acción de guía**: botones secure con los items/hechizos/objetivos del paso actual.
4. **Tecla mágica**: atajo contextual opcional.
5. **Módulo de oro**: base de precios, escaneo de casa de subastas, guías de farming/gathering/gold
   runs y cálculo de rentabilidad.
6. **Guías de mascotas y monturas**, **sincronización de grupo** y **anuncios** de subida de nivel.

## 2. Alcance

### Incluye

- Contadores de items por personaje (bolsas, banco, banco de cuenta si existe en Forever) con caché.
- Snapshot persistente del banco para consultas offline.
- Botones en la UI del vendedor: vender basura, comprar items de la guía, reparar.
- Barra de acción de guía con 5 botones con keybinding + pool dinámico.
- Diseño de la tecla mágica (fase 2).
- Módulo de oro completo como **fase 2/3** con estudio de viabilidad de la API de subastas en Forever.
- Contenido de guías de mascotas de cazador y monturas como guías normales del motor.
- Protocolo de sync de grupo (fase 3, opcional) y anuncio de nivel (opt-in).

### Excluye

- Venta, compra, reparación, movimiento banco↔bolsas o publicación en subastas **automáticas** sin
  click del jugador (ver §8).
- Destrucción de items sin confirmación explícita.
- Ejecución de código arbitrario de la guía (`/run` con scripts libres) desde la barra de acción.
- Mascotas de batalla (Pet Battles): no se asume que existan en Forever (pregunta abierta P-80-05).
- Backend propio de tendencias de precios (Zygor importa "Server Trends" desde su servidor).
- Gestión de correo (Zygor registra `MAIL_SHOW` en `Inventory.lua:715` sin lógica relevante aquí).
- Puntuación de equipo y detección de mejoras: pertenecen a SPEC-60; aquí solo se consumen.

## 3. Referencia Zygor

### 3.1 Inventario y vendedor (`Inventory.lua`, 831 líneas)

| Funcionalidad | Evidencia | Comportamiento observado |
|---|---|---|
| Compatibilidad de info de vendedor | `Inventory.lua:13-21` | Usa `GetMerchantItemInfo` si existe; si no, `C_MerchantFrame.GetItemInfo` (tabla). En Forever aplica la segunda. |
| Reposicionar viewer junto al vendedor | `Inventory.lua:24-43` | Si el viewer queda tapado por `MerchantFrame`, guarda ancla y lo mueve a la derecha; lo restaura al cerrar. |
| Detección de basura gris | `Inventory.lua:49-67` | Recorre bolsas 0..`NUM_BAG_SLOTS` con `C_Container.GetContainerItemLink/Info`; calidad 0 y no marcada como "conservar"; ordena por valor de venta ascendente. |
| Lista "conservar" del usuario | `Inventory.lua:72-76` | `db.char.keptItems[itemID]=true` y refresca la barra. |
| Destruir basura desde la barra | `Inventory.lua:78-105` | Shift+click izquierdo: `PickupContainerItem` + `DeleteCursorItem`, sin diálogo de confirmación. Click derecho: añadir a "conservar". |
| Items inútiles (equipo no mejora) | `Inventory.lua:136-192` | Armas/armaduras ligadas o blancas que no son mejora (usa ItemScore), excluye sets de equipo, herramientas de profesión (lista fija `Inventory.lua:120-133`), objetos de viaje de LibRover, legendarios. La venta automática está comentada (`Inventory.lua:666`). |
| Botón "vender grises" | `Inventory.lua:195-203` | Botón `UIPanelButtonTemplate` hijo de `MerchantFrame`. |
| Venta de grises | `Inventory.lua:205-283` | Corrutina que llama `C_Container.UseContainerItem` por cada gris mientras `MerchantFrame` es visible; blacklist de items problemáticos; imprime total. |
| Venta automática al abrir vendedor | `Inventory.lua:661-672` | En `MERCHANT_SHOW`, si `autosell` (por defecto `true`, `Options.lua:715`) vende grises **sin click**; además dispara búsqueda de compras y reparación automática. |
| Lista de compra de la guía | `Inventory.lua:301-380` | Junta goals `buy` incompletos del paso; cruza con el inventario del vendedor (`GetMerchantNumItems`, `GetMerchantItemLink`, `GetMerchantItemMaxStack`); ignora coste extendido; calcula coste total y huecos; muestra notificación anclada al vendedor con botón "Buy items". |
| Compra | `Inventory.lua:382-405` | `BuyMerchantItem(index, cantidad)` por stacks, disparado desde el botón de la notificación (click del jugador). |
| Indicador de espacio libre | `Inventory.lua:409-450` | FontString dibujado **sobre** `MainMenuBarBackpackButton` (frame de Blizzard) con huecos libres/totales vía `C_Container.GetContainerNumSlots/NumFreeSlots`. |
| Snapshot de banco | `Inventory.lua:460-526` | Al abrir/actualizar el banco serializa cada bolsa como cadenas `bag^id^icon^slots^free^nombre` e items por enlace; incluye pestañas de banco de cuenta. Guarda en `db.realm.bankdata` o `db.factionrealm.bankdata` por personaje (`Inventory.lua:699-704`). |
| Conteo en banco offline | `Inventory.lua:529-614` | Parsea el snapshot a un resumen `itemlink→count`; `CountBank(itemid)`. |
| Reparación automática | `Inventory.lua:616-655` | En `MERCHANT_SHOW`, según modo (1 desactivado, 2 dinero propio, 3 gremio primero, 4 propio primero) llama `RepairAllItems` / `RepairAllItems(1)` **sin click**. |
| Eventos | `Inventory.lua:657-731` | `MERCHANT_SHOW/UPDATE/CLOSED`, `BANKFRAME_OPENED/CLOSED`, `BAG_UPDATE`, `BAG_UPDATE_DELAYED`, `PLAYERBANKSLOTS_CHANGED`, mensajes internos `ZGV_STEP_FINALISED`, `ZGV_GOAL_COMPLETED/UNCOMPLETED`. |
| Mover banco↔bolsas | `Inventory.lua:739-830` + `Goal.lua:600-612` | Cola de movimientos; al abrir el banco (`PLAYER_INTERACTION_MANAGER_FRAME_SHOW`, tipo Banker) el goal `get` **encola automáticamente** retirar los items necesarios; usa `SplitContainerItem`/`UseContainerItem`. |

Conteo usado por goals: `Goal.lua:560-590` calcula `got`, `bags`, `bank` con
`C_Item.GetItemCount(id, includeBank)` y resta para separar banco de bolsas; existen más de 25 usos
de `C_Item.GetItemCount` en `Goal.lua` (p. ej. `Goal.lua:621, 681, 2076, 4320, 4545`), lo que
confirma que el conteo de items es una dependencia transversal del motor.

### 3.2 Barra de acción (`ActionBar.lua`, 947 líneas)

| Funcionalidad | Evidencia | Comportamiento observado |
|---|---|---|
| Plantilla secure | `Templates.xml:294` | `ZygorActionButton` hereda `SecureActionButtonTemplate,SecureHandlerStateTemplate`; overlay visual separado no clicable (`Templates.xml:295`, `ActionBar.lua:97-107`). |
| 5 botones con keybinding | `ActionBar.lua:72-75`, `ActionBar.lua:128-132`, `Bindings.xml` (`CLICK ZygorAB1..5:LeftButton`) | Botones nombrados para que el jugador asigne teclas; del 6 en adelante salen de un `FramePool`. |
| Contenedor | `ActionBar.lua:302-340` | Frame `SecureHandlerStateTemplate`, arrastrable solo fuera de combate. |
| Refresco | `ActionBar.lua:25-46`, `ActionBar.lua:76-86` | Se recalcula en cambio de paso, goal completado/descompletado, skipping, traducción de NPC, `BAG_UPDATE_DELAYED` (solo para botón basura), `PLAYER_REGEN_*`. |
| Bloqueo en combate | `ActionBar.lua:162-176`, `ActionBar.lua:668-672` | Si `InCombatLockdown()` reprograma cada 1 s hasta salir de combate; vuelve a comprobar justo antes de escribir atributos. |
| Derivación de acciones | `ActionBar.lua:178-290` | Recorre goals visibles e incompletos del paso actual **más pasos sticky incompletos**; genera acciones: `spell` (castspell), `extraaction`, `item`/`equip` (si el item es equipable y no está equipado), `emote`, `script`, `macro`, `petaction`, `equip`, `talk`, `clicknpc`, `kill` (una por objetivo), `openskill`, `create`; deduplica por tipo+objeto; añade botón "basura" al final. Items sin existencias se muestran desaturados. |
| Contenido del botón | `ActionBar.lua:519-692` | Todo se resuelve como `type=macro` con `macrotext`: `/use item:ID`, `/equip item:ID`, `/cast nombre`, `/click ExtraActionButton1`, `/cleartarget` + `/target nombre` + `/tm n` (marca de banda), `/run <script de la guía>`, `/run` de funciones internas para crear recetas. |
| Ocultar en combate | `ActionBar.lua:787-800` | `RegisterAttributeDriver(frame,"state-combathide","[combat] hide; show")`. |
| Limpieza de macros heredadas | `ActionBar.lua:137-152` | Borra macros `ZygorAction<n>` de versiones antiguas con `DeleteMacro`. |

### 3.3 Tecla mágica (`MagicKey.lua`, 39 líneas + `ZygorGuidesViewer.lua:5005-5110`)

- Frame de pista con texto y botón (`MagicKey.lua:11-35`).
- **Desactivado** en Zygor: la creación y el temporizador están comentados
  (`ZygorGuidesViewer.lua:971-972`) y la ruta en goals está deshabilitada "por avisos de script"
  (`Goal.lua:4831`).
- Lógica prevista (`ZygorGuidesViewer.lua:5022-5110`): cada 0,2 s reasigna una tecla con
  `SetBinding`/`SetBindingClick` a: aceptar/entregar quest si la ventana está abierta, apuntar al
  último objetivo (cadáver), `InteractTarget` para lootear/hablar/atacar, o el macro/botón del goal.

### 3.4 Módulo de oro (`GoldUI/`, `Code-Forever/GoldUI/`, ~9.565 líneas)

| Pieza | Evidencia | Comportamiento observado |
|---|---|---|
| Base de precios | `Code-Forever/GoldUI/Scan.lua:38-41` | `db.factionrealm.gold_scan_data[n][itemID][precio]=cantidad` (histograma por precio unitario) + `gold_scan_time[n]`. Índice 1 = último escaneo. |
| Escaneo completo | `Scan.lua:63-77`, `Scan.lua:445-470`, `Scan.lua:598-700` | Consulta vacía "full scan" mediante un proxy; lee resultados con `C_AuctionHouse.GetNumReplicateItems` / `GetReplicateItemInfo` / `GetReplicateItemLink`; reloj de reintento de 1 h (`Auctiontools-Core.lua:301-308`). |
| Escaneo por nombre / clave | `Scan.lua:81-111`, `Scan.lua:113-147`, `Scan.lua:340-440` | `C_AuctionHouse.SendBrowseQuery`, `SendSearchQuery`, `GetCommoditySearchResultInfo`, `GetItemSearchResultInfo`; eventos `AUCTION_HOUSE_BROWSE_RESULTS_*`, `AUCTION_HOUSE_NEW_RESULTS_RECEIVED`, `AUCTION_HOUSE_SHOW/CLOSED` (`Scan.lua:1241-1250`). |
| Ruta heredada | `Scan.lua:161`, `Scan.lua:173-189`, `Scan.lua:684` | Llamadas a `GetAuctionItemInfo("list",…)` y `QueryAuctionItems` como fallback de la API clásica. |
| Precio | `Scan.lua:1181-1238`, `GoldUI/Gold.lua:142-145` | Precio = mínimo del histograma del día; percentiles 10/50/90 para análisis; precio de vendedor desde info de item. |
| Precio de venta con subcotización | `GoldUI/Gold.lua:147-205` | Undercut porcentual o fijo (`appraiser_undercut`). |
| Estado de precio | `GoldUI/Gold.lua:208-290` | Clasifica (sin datos, bajo, normal, alto, inflado) contra tendencias `p_lo/p_md/p_hi` ajustadas por `gold_profitlevel`. |
| Saturación de mercado | `GoldUI/Gold.lua:291-308` | Cantidad total listada de un item. |
| Server Trends | `GoldUI/ServerTrends.lua:47-190`, `ServerTrends.lua:195-295` | Importa volcados de precios generados por el servidor de Zygor o deriva tendencias de los escaneos locales. |
| Chores de oro | `GoldUI/Goldguide-Core.lua:326-366` | Cada guía `GOLD`/`PROFESSIONS` con `meta.goldtype="route"` se convierte en una "chore" de farming con `items`, `maps`, `meta`. |
| Profit/hora | `Goldguide-Core.lua:495-548` | Suma `cantidad × precio AH` (o precio vendedor si item marcado como basura o mercado no "vivo") × 60 / `tiempo` de la ruta. |
| Chores de subasta (flipping) | `GoldUI/Goldguide-Auctions.lua:15-55` | Cruza escaneo actual con tendencias; descarta items sin salud de mercado. |
| Chores de crafteo | `GoldUI/Goldguide-Crafting.lua:49-97`, `:127-180`, `:256-370` | Para recetas conocidas: coste de reactivos (AH o vendedor, lista de reactivos BoP) vs precio del producto; **genera una guía en texto DSL** (pasos de compra de reactivos, farmeo alternativo, crear). |
| Tamaños de stack útiles | `Code-Forever/GoldUI/StackSizes.lua:1-30` | Tabla de tamaños de lote por tipo de material para recomendar venta. |
| Lista de búsqueda rápida | `Code-Forever/GoldUI/Auctiontools-Data.lua:4-60` | Lista de IDs de materiales, incluye IDs de expansiones posteriores (indicio de port desde retail). |
| Vender en AH | `Auctiontools-Sell.lua:293-330`, `:426-475` | Coge el item con `C_Container.PickupContainerItem` y llama al método interno `AuctionHouseFrame.ItemSellFrame:OnOverlayClick()`; el jugador confirma la publicación en la UI de Blizzard. |
| Comprar en AH | `Auctiontools-Buy.lua:201-236`, `:318-326` | Rellena `AuctionHouseFrame.SearchBar` y la cantidad en `CommoditiesBuyFrame` (manipula frames internos de Blizzard); el jugador confirma. |
| Contenido de guías | `Guides-Forever/Gold/*.lua` (101 líneas en 18 archivos) | Solo `ZygorFarmingCommonCLASSIC.lua:6-19` registra una guía (cabecera `items`, `meta{goldtype,levelreq,itemtype}`, `maps`); el resto son stubs con mutex y sin `RegisterGuide`. `Data-Forever/Gold/files.xml` está vacío. |

### 3.5 Mascotas y monturas

- `Code-Forever/PetBattle.lua:5-13`: al cargar el archivo recorre especies 1..6000 con
  `C_PetJournal.GetPetInfoBySpeciesID` para mapear especie↔NPC (coste en carga; útil solo para
  mascotas de batalla y para el AH de mascotas, `Auctiontools-Buy.lua:226-229`).
- `Guides-Forever/PetsMounts/*.lua` (14 archivos, 5 líneas cada uno): stubs de mascotas de cazador,
  monturas y mascotas por facción, **sin ninguna guía registrada**.

### 3.6 Sincronización de grupo (`Sync.lua`, 1.143 líneas)

- Prefijo `zygor7sync`; paquetes `GS` (estado de guía: título, paso, estado de goals), `SR`
  (petición de estado), `SQ/SD/SS/SL/SE` (petición y envío de contenido de paso), `MS` (modo
  esclavo) (`Sync.lua:8-17`).
- Modelo "magnético": el grupo solo avanza cuando todos están en el mismo paso y completo
  (`Sync.lua:25-45`, `Sync.lua:478-498`); modos maestro/esclavo con confirmación (`Sync.lua:841-918`).
- Transporte AceComm + LibDeflate (`Sync.lua:182-185`, `Sync.lua:1013-1030`), canal `PARTY`.
- Ya contempla secret strings en nombres de unidad (`Sync.lua:50-61`).
- `LibHash` solo se usa para hashes MD5 de avisos en `NotificationCenter.lua:21`, `:678-696` (no
  pertenece a esta spec).

### 3.7 Anuncios (`Announcements.lua`, 57 líneas)

- En `PLAYER_LEVEL_UP` envía "subí de nivel X a Y (tiempo)" a EMOTE/PARTY/GUILD según opciones
  (`Announcements.lua:16-56`); usa `db.char.timeperlevel` (`Options.lua:4534`); respeta
  `C_ChatInfo.InChatMessagingLockdown` (`Announcements.lua:47`).

---

## 4. Requisitos funcionales

### 4.1 Servicio de inventario

| ID | Requisito | Fase |
|---|---|---|
| RF-80-01 | **Conteo de items**. El servicio expone el conteo de un item (o lista de IDs alternativos) separando bolsas y banco. Usa `C_Item.GetItemCount(id, incluirBanco)` y cachea resultados por ID; invalida la caché en `BAG_UPDATE_DELAYED`, `PLAYERBANKSLOTS_CHANGED` y cierre del banco. Emite `AR_INVENTORY_CHANGED` (debounced) para que el motor (SPEC-20) reevalúe goals `collect`/`get`/`buy`/`use`. | MVP |
| RF-80-02 | **Snapshot de banco**. Al abrir el banco (`PLAYER_INTERACTION_MANAGER_FRAME_SHOW` con tipo Banker o `BANKFRAME_OPENED`) registra por personaje: bolsas, huecos libres e items (ID, cantidad). Permite consultar conteos de banco con el banco cerrado y de otros personajes del mismo reino (vista "alts"). | Fase 2 |
| RF-80-03 | **Indicador de espacio en bolsas**. Muestra huecos libres/totales en un elemento propio de AR (barra de estado del viewer o tooltip), no dibujando sobre botones de Blizzard. Avisa cuando un paso requiere más huecos de los disponibles (p. ej. compra). | MVP |
| RF-80-04 | **Asistente banco↔bolsas**. Cuando un goal necesita items que están en el banco y el banco está abierto, AR muestra un botón "Retirar N × Item"; cada click del jugador mueve un lote. Nunca se encola ni ejecuta al abrir el banco. | Fase 2 |

### 4.2 Asistencia de vendedor

| ID | Requisito | Fase |
|---|---|---|
| RF-80-05 | **Detección de basura**. Lista items de calidad 0 con precio de venta > 0, excluyendo la lista "conservar" del personaje y una blacklist propia. Ordena por valor total. | MVP |
| RF-80-06 | **Venta de basura iniciada por el jugador**. Con el vendedor abierto, AR muestra un botón propio anclado a su panel (no hijo de `MerchantFrame`, ver RNF-80-04) con el total estimado. Cada click vende **un lote** (tamaño configurable, por defecto 10 stacks) y actualiza el total; se detiene si el vendedor se cierra. Opción "vender todo al abrir" **no se ofrece** en v1. | MVP |
| RF-80-07 | **Lista de compra de la guía**. Con el vendedor abierto, AR cruza los goals `buy` incompletos del paso actual (y stickies) con el inventario del vendedor; muestra items, cantidades, coste total, huecos necesarios y avisos (sin stock, dinero insuficiente, coste en moneda no oro). Un botón "Comprar" ejecuta la compra completa con ese click. | MVP |
| RF-80-08 | **Reparación asistida**. Si el vendedor puede reparar y el coste > 0, AR muestra el coste y un botón "Reparar" (fuente: propia / gremio primero / propia primero). La reparación al abrir el vendedor sin click queda como opción desactivada por defecto y solo se habilita si las pruebas en Forever confirman que no es una acción protegida (P-80-01). | MVP |
| RF-80-09 | **Equipo vendible**. Sugiere armas/armaduras que no son mejora según SPEC-60, excluyendo sets de equipo, herramientas de profesión, objetos de viaje y legendarios. Solo sugerencia con check por ítem; la venta usa el mismo flujo por lotes de RF-80-06. | Fase 2 |
| RF-80-10 | **Reposicionar viewer**. Si el panel del vendedor tapa el viewer, AR lo desplaza temporalmente y lo restaura al cerrar (opción, por defecto activada). | MVP |

### 4.3 Barra de acción de guía

| ID | Requisito | Fase |
|---|---|---|
| RF-80-11 | **Derivación de acciones**. A partir de los goals visibles e incompletos del paso actual y de los pasos sticky incompletos, AR produce una lista ordenada y deduplicada de acciones: usar item, equipar item, lanzar hechizo, botón de acción extra, acción de mascota, apuntar a NPC (talk/clicknpc/kill), abrir profesión, crear receta. Items ausentes se muestran desaturados. | MVP |
| RF-80-12 | **Botones secure**. 5 botones nombrados con entrada en el menú de teclas (`Bindings.xml` propio) + pool para el resto. Cada botón usa `SecureActionButtonTemplate` con atributos estándar (`type=item/spell/macro`, `item`, `spell`, `macrotext`) escritos solo fuera de combate. | MVP |
| RF-80-13 | **Gestión de combate**. Si la lista cambia en combate, se marca "pendiente" y se aplica en `PLAYER_REGEN_ENABLED`; no se usa sondeo por temporizador. La barra muestra un indicador "desactualizada" mientras haya cambios pendientes. | MVP |
| RF-80-14 | **Tipos de acción permitidos**. Solo acciones de una lista blanca: `/use item:ID`, `/equip item:ID`, `/cast`, `/click` sobre el botón de acción extra, `/target` + `/cleartarget` + marca de banda opcional, abrir profesión. Se **elimina** la acción `script` con `/run` libre de la guía; si una guía la necesita, se define una acción tipada nueva en el DSL (SPEC-21). | MVP |
| RF-80-15 | **Botón de basura**. Muestra la basura más barata; Shift+click abre un diálogo de confirmación propio antes de destruir; click derecho la añade a "conservar". | Fase 2 |
| RF-80-16 | **Apariencia y posición**. Dirección de crecimiento, escala, alpha, anclaje al viewer o libre, arrastre solo fuera de combate, ocultar en combate por `RegisterAttributeDriver` (`[combat] hide; show`). | MVP |

### 4.4 Tecla mágica

| ID | Requisito | Fase |
|---|---|---|
| RF-80-17 | **Tecla contextual**. Una única tecla configurada por el jugador que, fuera de combate, se vincula (override binding de AR) al botón secure de la primera acción relevante: acción de la barra, o `INTERACTTARGET` si el objetivo actual coincide con el NPC/mob del goal. Un rótulo muestra qué hará. **No** acepta ni entrega quests ni pulsa botones de diálogos de Blizzard. Reasignación solo por evento (cambio de paso, de objetivo, salida de combate), nunca por temporizador. | Fase 2 |

### 4.5 Módulo de oro

| ID | Requisito | Fase |
|---|---|---|
| RF-80-18 | **Base de precios**. Almacena por reino-facción y por escaneo: histograma `precio unitario → cantidad` por item, marca de tiempo, y estadísticos derivados (mín., p10, mediana, p90, cantidad listada). Conserva N escaneos (por defecto 7) para tendencias locales. | Fase 2 |
| RF-80-19 | **Escaneo de subastas**. Con la casa de subastas abierta y a petición del jugador: (a) escaneo completo si la API de replicación existe en Forever, respetando su límite de frecuencia; (b) escaneo por lista (materiales de las guías de oro, lista de compra) mediante búsquedas por item. Muestra progreso y se cancela al cerrar la AH. | Fase 2 (viabilidad: P-80-02) |
| RF-80-20 | **Precio en tooltip**. Añade al tooltip de item: precio de vendedor, precio AH mínimo/mediana y antigüedad del dato. | Fase 2 |
| RF-80-21 | **Guías de oro**. Soporta guías `GOLD` con cabecera: tipo (`farming`, `gathering`, `goldrun`), items esperados por hora, nivel requerido, profesión requerida (gathering), mapas, tiempo estimado. Se listan en un panel con filtro por requisitos cumplidos. Su contenido de pasos usa el DSL común. | Fase 2 |
| RF-80-22 | **Rentabilidad**. Calcula oro/hora de cada guía de oro (items × precio AH o vendedor / tiempo) y, para recetas conocidas (SPEC-51), margen = precio producto − coste de reactivos (AH o vendedor, según lo más barato y disponible). Indica la confianza del dato (antigüedad, volumen). | Fase 3 |
| RF-80-23 | **Asistente de AH**. Listas de compra y de venta: AR muestra el siguiente item, precio sugerido (undercut configurable) y cantidad; el jugador realiza la búsqueda y la publicación en la UI de Blizzard o en un panel propio que solo llama APIs públicas con click del jugador. AR no rellena ni pulsa elementos internos de `AuctionHouseFrame`. | Fase 3 |

### 4.6 Mascotas, monturas, grupo y anuncios

| ID | Requisito | Fase |
|---|---|---|
| RF-80-24 | **Guías de mascotas de cazador y monturas**. Se modelan como guías normales (categorías `PETS`, `MOUNTS`) con goals existentes (`goto`, `kill`, `tame` si SPEC-20 lo define, `buy`, `talk`). Para monturas, un goal de "tener montura" basado en hechizos conocidos o `C_MountJournal` si existe en Forever. | Fase 2 |
| RF-80-25 | **Sync de grupo** (opcional). Comparte entre miembros del grupo con AR: guía, paso y estado de goals; muestra quién va por delante/detrás y bloquea el avance automático hasta que el grupo complete el paso (si el modo está activo). Transporte: `C_ChatInfo.SendAddonMessage` con prefijo registrado, troceado propio y compresión opcional. Modo maestro/seguidor requiere confirmación del seguidor. | Fase 3 |
| RF-80-26 | **Anuncio de nivel**. Opt-in, desactivado por defecto: al subir de nivel publica un mensaje con el tiempo invertido en el nivel en los canales elegidos (emote, grupo, hermandad), respetando el bloqueo de mensajería. | Fase 2 |

## 5. Requisitos no funcionales

| ID | Requisito |
|---|---|
| RNF-80-01 | **Sin automatización en nombre del jugador**: toda venta, compra, reparación, movimiento de items, destrucción, búsqueda o publicación en AH ocurre como consecuencia directa de un click/tecla del jugador en ese mismo momento. Ninguna se dispara desde eventos, temporizadores ni corrutinas desacopladas del click. |
| RNF-80-02 | **Combate**: ningún atributo secure, ancla, tamaño, visibilidad (salvo state driver) ni binding se modifica con `InCombatLockdown()` verdadero. Los cambios se encolan y se aplican en `PLAYER_REGEN_ENABLED`. |
| RNF-80-03 | **Rendimiento**: el recálculo de la barra y del conteo de items es O(goals del paso) y se agrupa (debounce ≥ 0,1 s); recorrer todas las bolsas solo ante `BAG_UPDATE_DELAYED` o vendedor/banco abiertos. Cero trabajo en `OnUpdate` salvo animaciones visuales. |
| RNF-80-04 | **Sin taint de Blizzard**: no se crean hijos ni regiones en frames de Blizzard (`MerchantFrame`, `MainMenuBarBackpackButton`, `AuctionHouseFrame`), no se llaman métodos internos de sus mixins ni se escriben atributos secure ajenos. Los paneles de AR se anclan visualmente a esos frames como paneles independientes. |
| RNF-80-05 | **Secret values**: nombres de unidad, objetivo y similares se comprueban con la utilidad central `issecretvalue` de `AR.Api` (SPEC-10) antes de comparar o enviar por red. |
| RNF-80-06 | **Carga**: el módulo de oro y sus datos son carga diferida (solo al abrir la AH, el panel de oro o pedir un tooltip de precio). No hay bucles de inicialización masivos en tiempo de carga (anti-patrón `PetBattle.lua:7-13`). |
| RNF-80-07 | **Persistencia acotada**: la base de precios guarda como máximo N escaneos y purga items sin datos recientes; tamaño objetivo < 5 MB de SavedVariables por reino. |
| RNF-80-08 | **Seguridad de datos de red**: los mensajes de sync se validan (versión, longitud, campos) y nunca se ejecutan como código. |
| RNF-80-09 | **Configurabilidad**: cada asistente (vendedor, barra, tecla mágica, oro, sync, anuncios) se activa/desactiva por separado; valores por defecto conservadores (anuncios y sync desactivados). |
| RNF-80-10 | **Localización**: textos de botones y avisos vía tabla de localización de AR (SPEC-70). |

## 6. Diseño

### 6.1 Componentes

| Componente | Responsabilidad | Consumidores |
|---|---|---|
| `AR.Inventory` | Conteo cacheado, snapshot de banco, espacio en bolsas, basura. | Motor de guías (SPEC-20), barra, vendedor, oro |
| `AR.Vendor` | Panel junto al vendedor: vender basura, comprar items de la guía, reparar. | Jugador |
| `AR.ActionBar` | Derivación de acciones y botones secure. | Jugador, tecla mágica |
| `AR.MagicKey` | Override binding contextual. | Jugador |
| `AR.Gold.PriceDB` | Base de precios y estadísticas. | Tooltips, rentabilidad, AH |
| `AR.Gold.Scanner` | Máquina de estados de escaneo AH. | PriceDB |
| `AR.Gold.Planner` | Listado de guías de oro, oro/hora, márgenes de crafteo. | UI de oro (SPEC-70) |
| `AR.Gold.AHAssist` | Listas de compra/venta y precio sugerido. | Jugador |
| `AR.Sync` | Protocolo de grupo. | Motor de guías |
| `AR.Announce` | Mensaje de subida de nivel. | Jugador |

### 6.2 Interfaces públicas (pseudo-firmas)

| Pseudo-firma | Devuelve | Notas |
|---|---|---|
| `Inventory.Count(itemID, opciones{banco, alts})` | `total, enBolsas, enBanco` | Opciones permiten sumar IDs alternativos (lista). |
| `Inventory.CountAny(listaIDs, opciones)` | igual | Para goals con varios objetivos. |
| `Inventory.FreeSlots()` | `libres, totales` | Solo bolsas normales. |
| `Inventory.GetJunk()` | lista `{bolsa, hueco, itemID, cantidad, valor}` | Ordenada por valor. |
| `Inventory.KeepItem(itemID, sí/no)` | — | Persistente por personaje. |
| `Inventory.GetBankSnapshot(personaje)` | snapshot o `nil` | Fase 2. |
| `Vendor.SellJunkBatch()` | `vendidos, restantes` | Solo desde `OnClick` del botón propio. |
| `Vendor.GetShoppingList(paso)` | lista + coste + avisos | Pura, sin efectos. |
| `Vendor.BuyShoppingList()` | resultado | Solo desde `OnClick`. |
| `Vendor.Repair(fuente)` | resultado | Solo desde `OnClick`. |
| `ActionBar.Derive(paso)` | lista de acciones tipadas | Pura, testeable sin UI. |
| `ActionBar.Apply(acciones)` | aplicado / pendiente | Respeta combate. |
| `MagicKey.Resolve(contexto)` | acción + texto de pista | Pura. |
| `PriceDB.GetPrice(itemID, modo)` | `precio, antigüedad, volumen` | Modo: mínimo, mediana. |
| `PriceDB.Record(scan)` | — | Desde Scanner. |
| `Scanner.Start(modo, lista)` / `Scanner.Cancel()` | estado | Modo: completo, lista. |
| `Planner.GetGoldGuides(filtros)` | lista con oro/hora | Fase 2/3. |
| `Planner.GetCraftMargins(profesión)` | lista con margen | Fase 3. |
| `Sync.Broadcast(estado)` / `Sync.OnMessage(remitente, datos)` | — | Fase 3. |

### 6.3 Mensajes internos

| Mensaje | Emisor | Uso |
|---|---|---|
| `AR_INVENTORY_CHANGED` | Inventory | Reevaluar goals de items; refrescar barra (items desaturados). |
| `AR_BANK_SNAPSHOT_UPDATED` | Inventory | Paneles de alts. |
| `AR_STEP_CHANGED`, `AR_GOAL_COMPLETED`, `AR_GOAL_UNCOMPLETED` | Motor (SPEC-20) | Barra, vendedor (lista de compra), tecla mágica, sync. |
| `AR_PRICES_UPDATED` | PriceDB | Tooltips y planner. |
| `AR_PARTY_STATUS_CHANGED` | Sync | Indicadores en el viewer. |

### 6.4 Eventos WoW utilizados

| Evento | Componente |
|---|---|
| `BAG_UPDATE_DELAYED`, `BAG_UPDATE` (solo con banco abierto), `PLAYERBANKSLOTS_CHANGED` | Inventory |
| `PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE` (tipos Merchant, Banker, Auctioneer), `MERCHANT_SHOW/UPDATE/CLOSED`, `BANKFRAME_OPENED/CLOSED` | Vendor, Inventory, Scanner |
| `PLAYER_REGEN_DISABLED/ENABLED` | ActionBar, MagicKey |
| `PLAYER_TARGET_CHANGED`, `UPDATE_BINDINGS` | MagicKey |
| `ACTIONBAR_UPDATE_COOLDOWN`, `SPELL_UPDATE_COOLDOWN`, `BAG_UPDATE_COOLDOWN` | Overlays de la barra |
| `ITEM_DATA_LOAD_RESULT`, `SPELL_DATA_LOAD_RESULT` | Barra (iconos/nombres asíncronos) |
| `AUCTION_HOUSE_SHOW/CLOSED`, `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED/ADDED`, `COMMODITY_SEARCH_RESULTS_UPDATED`, `ITEM_SEARCH_RESULTS_UPDATED`, `REPLICATE_ITEM_LIST_UPDATE` | Scanner (sujeto a P-80-02) |
| `CHAT_MSG_ADDON`, `GROUP_ROSTER_UPDATE` | Sync |
| `PLAYER_LEVEL_UP` | Announce |

### 6.5 APIs WoW utilizadas

| Área | APIs |
|---|---|
| Contenedores | `C_Container.GetContainerNumSlots`, `GetContainerNumFreeSlots`, `GetContainerItemInfo`, `GetContainerItemID`, `GetContainerItemLink`, `UseContainerItem` (solo en click), `PickupContainerItem` (solo en click), `SplitContainerItem` (fase 2, en click), `C_Item.GetItemCount`, `C_Item.GetItemInfo/GetItemInfoInstant`, `C_Item.IsEquippedItem` |
| Vendedor | `C_MerchantFrame.GetItemInfo` (o `GetMerchantItemInfo` si existe), `GetMerchantNumItems`, `GetMerchantItemLink`, `GetMerchantItemMaxStack`, `BuyMerchantItem`, `CanMerchantRepair`, `GetRepairAllCost`, `RepairAllItems`, `CanGuildBankRepair`, `GetGuildBankWithdrawMoney`, `GetMoney` |
| Barra | `SecureActionButtonTemplate`, `RegisterAttributeDriver`, `InCombatLockdown`, `C_Spell.GetSpellInfo`, `GetBindingKey` |
| Tecla mágica | `SetOverrideBindingClick`, `SetOverrideBinding`, `ClearOverrideBindings` (solo fuera de combate) |
| Subastas | `C_AuctionHouse.ReplicateItems`, `GetNumReplicateItems`, `GetReplicateItemInfo/Link`, `SendBrowseQuery`, `SendSearchQuery`, `GetCommoditySearchResultInfo`, `GetItemSearchResultInfo`, `GetItemKeyInfo` (todas a verificar en Forever) |
| Chat | `C_ChatInfo.RegisterAddonMessagePrefix`, `C_ChatInfo.SendAddonMessage`, `C_ChatInfo.SendChatMessage`, `C_ChatInfo.InChatMessagingLockdown` |

### 6.6 Flujos

**F1 — Goal `collect` actualizado.**
`BAG_UPDATE_DELAYED` → Inventory invalida caché → emite `AR_INVENTORY_CHANGED` (debounce) → el motor
reevalúa goals de item del paso actual con `Inventory.Count` → si cambia el estado, emite
`AR_GOAL_COMPLETED` → la barra recalcula (botón desaparece o se desatura).

**F2 — Vendedor.**
`PLAYER_INTERACTION_MANAGER_FRAME_SHOW` (Merchant) → espera a que el panel de Blizzard sea visible
(siguiente frame, igual que Zygor `Inventory.lua:669-672`) → AR muestra su panel anclado con tres
secciones: basura (total, botón "Vender lote"), compras de la guía (lista, coste, botón "Comprar"),
reparación (coste, botón "Reparar"). Cada botón ejecuta su acción solo en su `OnClick`. Al cerrar
el vendedor se oculta el panel y se descarta la lista.

**F3 — Barra de acción.**
`AR_STEP_CHANGED` → `ActionBar.Derive` (pura) → si `InCombatLockdown()` marca pendiente y muestra
indicador; si no, `ActionBar.Apply` escribe atributos en los botones (primero los 5 nombrados) →
`PLAYER_REGEN_ENABLED` aplica lo pendiente.

**F4 — Tecla mágica.**
Cambio de paso / objetivo / salida de combate → `MagicKey.Resolve` → fuera de combate, se fija un
override binding de la tecla del jugador al botón secure correspondiente o a `INTERACTTARGET` → se
actualiza el rótulo. En combate no se toca; queda el último binding válido.

**F5 — Escaneo AH (fase 2).**
Jugador abre la AH → panel de oro ofrece "Escanear" → click → Scanner pasa a `consultando` → recibe
resultados por eventos → procesa por lotes en el tiempo (sin bloquear el frame) → `PriceDB.Record`
→ `AR_PRICES_UPDATED`. Cerrar la AH cancela y guarda lo parcial marcado como incompleto.

**F6 — Sync (fase 3).**
Cambio de paso → `Sync.Broadcast` del estado compacto → miembros con AR actualizan su tabla de
estados → el viewer muestra adelantados/atrasados; en modo "magnético", el auto-avance local espera
a que todos los estados conocidos del paso estén completos (con timeout).

### 6.7 Máquina de estados del escáner

| Estado | Entrada | Salida |
|---|---|---|
| `inactivo` | AH abierta | `listo` |
| `listo` | Click "Escanear" | `consultando` |
| `consultando` | Resultados recibidos | `procesando` |
| `procesando` | Lote completo / quedan items en la lista | `consultando` o `guardando` |
| `guardando` | Escritura en PriceDB | `listo` |
| cualquiera | AH cerrada / error / timeout | `inactivo` (guarda parcial) |

## 7. Modelo de datos

### 7.1 SavedVariables por personaje (`AR_CharDB`)

| Clave | Tipo | Descripción |
|---|---|---|
| `inventory.keep` | mapa `itemID → true` | Items a no tratar como basura. |
| `vendor.batchSize` | número | Stacks por click (por defecto 10). |
| `vendor.repairSource` | enum `none/own/guildFirst/ownFirst` | Fuente de reparación. |
| `actionbar.position` | tabla `{ancla, x, y, escala, alpha, dirección, anclado}` | Posición de la barra. |
| `magickey.key` | cadena | Tecla elegida por el jugador. |
| `stats.timePerLevel` | mapa `nivel → segundos` | Para anuncios (lo mantiene SPEC-10/20; asunción). |

### 7.2 SavedVariables por reino (`AR_RealmDB`)

| Clave | Tipo | Descripción |
|---|---|---|
| `bank[personaje]` | tabla `{actualizado, bolsas[{id, huecos, libres}], items{itemID → cantidad}}` | Snapshot de banco. Se guarda por ID, no por enlace completo (más compacto que Zygor `Inventory.lua:460-526`). |
| `prices[facción].scans` | lista de `{t, completo, items{itemID → {precio → cantidad}}}` | Histogramas, máximo N. |
| `prices[facción].stats` | mapa `itemID → {min, p10, p50, p90, listados, t}` | Derivados del último escaneo. |
| `prices[facción].lastScan` | número | Hora del último escaneo. |

### 7.3 Datos estáticos

| Tabla | Contenido | Origen |
|---|---|---|
| `Data/Gold/StackSizes` | Tamaño de lote recomendado por clase/subclase de item | Propio, inspirado en el concepto de `StackSizes.lua`. |
| `Data/Gold/VendorReagents` | Reactivos de vendedor con precio fijo | Propio. |
| `Data/Inventory/NeverJunk` | Herramientas de profesión, objetos de viaje | Propio + SPEC-30 (objetos de viaje). |

### 7.4 Acción derivada de la barra (estructura)

| Campo | Tipo | Ejemplo semántico |
|---|---|---|
| `kind` | enum `item, equip, spell, extra, petaction, target, openskill, craft` | `item` |
| `id` | número o nombre | ID de item/hechizo o nombre de NPC |
| `label` | cadena localizada | "Usar Antorcha" |
| `icon` | textura | — |
| `available` | booleano | `false` → desaturado |
| `sticky` | booleano | Proviene de un paso sticky |
| `sourceGoal` | referencia | Para depuración/tooltip |

### 7.5 Cabecera de guía de oro (extensión del DSL, SPEC-21)

| Campo | Tipo | Descripción |
|---|---|---|
| `goldType` | enum `farming, gathering, goldrun` | Clasificación. |
| `items` | lista `{itemID, porHora, esBasura?}` | Rendimiento esperado. |
| `levelReq` | rango | Nivel mínimo/máximo. |
| `skillReq` | mapa `profesión → nivel` | Para gathering. |
| `itemType` | enum (`cloth`, `leather`, `herb`, `ore`…) | Filtro. |
| `maps` | lista de zonas | Para mostrar ubicación. |
| `minutes` | número | Duración de referencia para oro/hora. |

### 7.6 Paquete de sync (fase 3)

| Campo | Contenido |
|---|---|
| Prefijo | `AzerothRoute` (≤ 16 caracteres) |
| Tipo | `ST` estado, `RQ` petición de estado, `FL` petición de seguir, `FA` aceptación |
| Versión | entero de protocolo |
| Estado | identificador de guía (hash corto), número de paso, bits de goals completos |
| Troceado | fragmentos ≤ 250 bytes con índice/total; sin compresión en v1 del protocolo (estado compacto cabe en un mensaje). |

## 8. Restricciones Forever y riesgos

### 8.1 Comportamientos de Zygor que no se portan tal cual

| Comportamiento Zygor | Evidencia | Problema en Forever | Decisión AR |
|---|---|---|---|
| Venta automática de grises al abrir el vendedor | `Inventory.lua:661-666`, `:220-256`, `Options.lua:715` | Automatización sin click; corrutina de `UseContainerItem` desacoplada de la acción del jugador | Botón "Vender lote" por click (RF-80-06). |
| Reparación automática | `Inventory.lua:616-655`, `:671` | Gasto de oro sin click | Botón "Reparar"; auto solo tras verificar (P-80-01), desactivada por defecto. |
| Retirada automática del banco al abrirlo | `Goal.lua:600-612`, `Inventory.lua:739-830` | Movimiento de items en nombre del jugador | Botón "Retirar" por click (RF-80-04). |
| Destruir basura con Shift+click sin confirmación | `Inventory.lua:91-105` | Irreversible; `DeleteCursorItem` puede exigir evento hardware (asunción) | Diálogo de confirmación propio (RF-80-15). |
| Botones creados como hijos de `MerchantFrame` / texto sobre `MainMenuBarBackpackButton` | `Inventory.lua:197`, `:409-450` | Riesgo de taint y contrario a "skin and inform" | Paneles propios anclados (RNF-80-04). |
| Acción `script`/`/run` con código de la guía en la barra | `ActionBar.lua:596-604` | Ejecuta código arbitrario de datos de guía | Lista blanca de acciones tipadas (RF-80-14). |
| Tecla mágica con reasignación cada 0,2 s y aceptar/entregar quests | `ZygorGuidesViewer.lua:972`, `:5057-5062` | Polling; automatizar diálogos de quest está prohibido (00 §3) | Override binding por evento, sin diálogos (RF-80-17). |
| Rellenar y pulsar elementos internos de `AuctionHouseFrame` | `Auctiontools-Sell.lua:321-323`, `Auctiontools-Buy.lua:209-210`, `:232-233` | Llama métodos internos de mixins de Blizzard: taint y fragilidad ante parches | Asistente informativo + APIs públicas en click (RF-80-23). |
| Escaneo con API clásica y retail mezcladas | `Scan.lua:161`, `:679-684` | Doble ruta; no sabemos cuál expone Forever | Una sola ruta tras sondeo de capacidades (P-80-02). |
| Bucle de 6.000 especies en carga | `PetBattle.lua:7-13` | Coste de carga; pet battles probablemente inexistentes | Excluido. |
| AceComm + LibDeflate para sync | `Sync.lua:22-23`, `:1013-1030` | Sin Ace3 en v1 | Transporte propio sobre `C_ChatInfo.SendAddonMessage`. |
| Server Trends importados del backend de Zygor | `ServerTrends.lua:47-105` | No hay backend propio | Tendencias solo locales (N escaneos). |
| Borrado de macros heredadas | `ActionBar.lua:137-152` | Innecesario: AR no crea macros de usuario | No se porta. |

### 8.2 Riesgos

| Riesgo | Impacto | Probabilidad | Mitigación |
|---|---|---|---|
| `UseContainerItem` en vendedor, `BuyMerchantItem` o `RepairAllItems` pasan a ser protegidos o exigen evento hardware en Forever | Alto (vendedor inútil) | Media | Llamadas solo dentro de `OnClick`; lotes pequeños por click; sondeo en build de prueba. |
| La API de AH de Forever difiere (sin replicación, throttling estricto, o `SendBrowseQuery` con evento hardware) | Alto para oro | Media | Módulo de oro en fase 2 tras spike de viabilidad; modo "escaneo por lista" como mínimo viable; escaneo siempre iniciado por click. |
| Escrituras de atributos en combate (taint, "Interface action failed") | Alto | Baja con diseño | RNF-80-02 + pruebas de entrada en combate durante refresco. |
| `/target nombre` con nombres localizados o secretos | Medio | Media | Usar nombre traducido de la base de NPCs (SPEC-40) y no depender del nombre del objetivo actual. |
| Datos de precios grandes en SavedVariables | Medio | Media | RNF-80-07, purga y límite de escaneos. |
| Ausencia de contenido de guías de oro/mascotas en la referencia | Medio | Cierta | Planificar autoría propia de contenido (ROADMAP); la referencia solo aporta el esquema de cabecera. |
| Abuso de canales de chat por anuncios/sync | Bajo | Baja | Opt-in, límite de frecuencia, `InChatMessagingLockdown`. |

## 9. Criterios de aceptación

| ID | Criterio | RF |
|---|---|---|
| CA-80-01 | Con un goal `collect 5 × X` y 3 en bolsas + 2 en banco, el goal muestra 3/5 si la guía no admite banco y 5/5 si lo admite; al recoger 2 más se completa en < 0,5 s tras `BAG_UPDATE_DELAYED`. | 01 |
| CA-80-02 | Abrir un vendedor nunca vende, compra ni repara nada sin click (verificado comparando dinero y bolsas antes/después de abrir y cerrar). | 05-08 |
| CA-80-03 | Con 25 stacks grises y lote 10, se necesitan 3 clicks para venderlo todo; el total mostrado coincide con el oro recibido. | 06 |
| CA-80-04 | Items en la lista "conservar" nunca aparecen como basura. | 05 |
| CA-80-05 | Un paso con `buy 20 × Y` muestra coste, huecos necesarios y aviso de dinero insuficiente cuando aplica; "Comprar" adquiere exactamente la cantidad que falta. | 07 |
| CA-80-06 | Entrar en combate mientras cambia el paso no produce errores ni "Interface action failed"; la barra se actualiza al salir de combate. | 12, 13 |
| CA-80-07 | Las 5 primeras acciones son asignables desde el menú de teclas y ejecutan la acción correcta (usar item, lanzar hechizo, apuntar NPC). | 11, 12 |
| CA-80-08 | Ningún botón de la barra ejecuta `/run` con texto procedente de una guía (inspección de atributos). | 14 |
| CA-80-09 | `/fstack` y el registro de taint no muestran regiones de AR dentro de frames de Blizzard ni taint atribuido a AR al abrir vendedor/AH. | RNF-80-04 |
| CA-80-10 | (Fase 2) Un escaneo por lista de 50 items termina, guarda precios y el tooltip muestra precio y antigüedad. Cerrar la AH a mitad deja datos parciales marcados. | 18-20 |
| CA-80-11 | (Fase 2) La tecla mágica nunca acepta ni entrega una quest ni cambia binding en combate. | 17 |
| CA-80-12 | (Fase 3) Dos clientes en grupo ven el paso del otro en < 2 s tras cambiar de paso; mensajes malformados se descartan sin error. | 25 |
| CA-80-13 | El anuncio de nivel está desactivado por defecto y no envía nada con el bloqueo de mensajería activo. | 26 |

## 10. Dependencias

| Spec | Relación |
|---|---|
| 10-core | Bus de eventos/mensajes, SavedVariables con versión, `AR.Api` (probes de capacidad, `issecretvalue`), temporizadores, keybindings. |
| 20-guide-engine | Paso actual, stickies, goals y su estado; consumidor principal de `Inventory.Count`; emisor de `AR_STEP_CHANGED`/`AR_GOAL_*`. |
| 21-parser | Acciones tipadas de goals (use, equip, cast, buy, collect, talk, kill, create), cabecera de guías de oro, eliminación de `/run`. |
| 30-navigation | Lista de objetos de viaje (no tratarlos como basura); mapas de guías de oro. |
| 40-quest-system | Items de quest (botones "usar"); nombres de NPC traducidos para `/target`. |
| 50-talent-advisor | Ninguna directa. |
| 51-professions-skills | Recetas conocidas y reactivos para márgenes de crafteo; acción "abrir profesión" y "crear". |
| 60-items-gear | Detección de mejoras para "equipo vendible" (RF-80-09). |
| 70-ui-shell | Paneles (vendedor, oro, sync), opciones, skins, localización, notificaciones. |

## 11. Estimación por RF

Talla: S ≤ 1 día, M 1,5–3 días, L > 3 días (días-persona, incluye pruebas en cliente).

| RF | Título | Talla | Días | Fase |
|---|---|---|---|---|
| RF-80-01 | Conteo de items | M | 2 | MVP |
| RF-80-02 | Snapshot de banco | M | 2 | 2 |
| RF-80-03 | Espacio en bolsas | S | 0,5 | MVP |
| RF-80-04 | Asistente banco↔bolsas | M | 2 | 2 |
| RF-80-05 | Detección de basura | S | 1 | MVP |
| RF-80-06 | Venta de basura por click | M | 1,5 | MVP |
| RF-80-07 | Lista de compra de la guía | M | 2 | MVP |
| RF-80-08 | Reparación asistida | S | 0,5 | MVP |
| RF-80-09 | Equipo vendible | M | 2 | 2 |
| RF-80-10 | Reposicionar viewer | S | 0,5 | MVP |
| RF-80-11 | Derivación de acciones | L | 3,5 | MVP |
| RF-80-12 | Botones secure | L | 3,5 | MVP |
| RF-80-13 | Gestión de combate | M | 1,5 | MVP |
| RF-80-14 | Tipos de acción permitidos | M | 2 | MVP |
| RF-80-15 | Botón de basura | S | 1 | 2 |
| RF-80-16 | Apariencia y posición | M | 1,5 | MVP |
| RF-80-17 | Tecla mágica | M | 2,5 | 2 |
| RF-80-18 | Base de precios | L | 4 | 2 |
| RF-80-19 | Escaneo de subastas (incluye spike de viabilidad 1 día) | L | 5 | 2 |
| RF-80-20 | Precio en tooltip | S | 1 | 2 |
| RF-80-21 | Guías de oro (motor + panel; contenido aparte) | M | 3 | 2 |
| RF-80-22 | Rentabilidad | M | 3 | 3 |
| RF-80-23 | Asistente de AH | L | 4 | 3 |
| RF-80-24 | Guías de mascotas de cazador y monturas (soporte; contenido aparte) | S | 1 | 2 |
| RF-80-25 | Sync de grupo | L | 5 | 3 |
| RF-80-26 | Anuncio de nivel | S | 0,5 | 2 |

Totales: **MVP ≈ 20 días** (RF-01, 03, 05-08, 10-14, 16) · **Fase 2 ≈ 23 días** · **Fase 3 ≈ 12 días**.
El contenido de guías de oro, mascotas y monturas no está incluido: la referencia no aporta contenido
útil (§3.4, §3.5).

### Recomendación de fases

- **MVP**: inventario + vendedor + barra de acción. Son los que el motor de guías de leveo necesita
  para que los goals de item y "usar objeto de quest" sean jugables.
- **Fase 2**: banco, tecla mágica, base de precios y escaneo (tras spike de viabilidad de la AH en
  Forever), guías de oro y mascotas/monturas, anuncios. Se justifica porque el oro no bloquea el
  leveo y depende de una API cuya disponibilidad en Forever no está verificada.
- **Fase 3**: rentabilidad de crafteo, asistente de AH y sync de grupo (alto coste, valor opcional).

## 12. Preguntas abiertas

| ID | Pregunta | Impacto |
|---|---|---|
| P-80-01 | ¿`UseContainerItem` en vendedor, `BuyMerchantItem`, `RepairAllItems` y `DeleteCursorItem` están protegidos o requieren evento hardware en Forever? Requiere prueba en cliente. | Diseño de RF-80-06/07/08/15 |
| P-80-02 | ¿La AH de Forever usa `C_AuctionHouse` moderno (Zygor Forever lo asume en `Code-Forever/GoldUI/Scan.lua`) o la API clásica? ¿Existe `ReplicateItems` y con qué límite? ¿Es una AH por facción o neutral/compartida? | Viabilidad de RF-80-18/19 y clave `facción` de la PriceDB |
| P-80-03 | ¿Forever tiene banco de cuenta / pestañas de banco de cuenta (Zygor las lee en `Inventory.lua:518-521`, `C_Bank.FetchPurchasedBankTabData`)? | Alcance de RF-80-02 |
| P-80-04 | ¿Se quiere vista de inventario de alts en el MVP o basta con el personaje actual? | Prioridad de RF-80-02 |
| P-80-05 | ¿Existen mascotas de batalla y `C_MountJournal` en Forever? | Alcance de RF-80-24 |
| P-80-06 | ¿El sync de grupo es un objetivo del producto o se descarta? | RF-80-25 completo |
| P-80-07 | ¿Quién autora el contenido de guías de oro, mascotas de cazador y monturas, y con qué fuente de datos de rendimiento por hora? | ROADMAP de contenido |
| P-80-08 | ¿La tecla mágica merece entrar en el producto, dado que Zygor la tiene desactivada? | RF-80-17 |
