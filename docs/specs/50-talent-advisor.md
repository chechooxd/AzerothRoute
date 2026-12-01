# SPEC-50 · Asesor de talentos (Talent Advisor)

> Proyecto **AzerothRoute** (`AR`) · cliente WoW Forever (interface 16001, API Mainline).
> Estado: borrador de planificación. Sin código. Las referencias `archivo:línea` apuntan a
> `F:\addons\ZygorGuidesViewerForever` (solo lectura) y describen comportamiento, no se copia contenido.

## 1. Propósito

Recomendar al jugador, punto a punto, qué talento comprar según una *build* elegida (leveo o
endgame), marcar visualmente en el panel de talentos de Blizzard los nodos correctos, pendientes y
erróneos, y ofrecer la acción asistida de "aplicar build" que deja los cambios **preparados** (no
confirmados) para que el jugador pulse *Aplicar* en la UI de Blizzard.

## 2. Alcance

**Incluye**

- Modelo del árbol de talentos de Forever a través de `C_Traits` (árbol de rasgos único con tres
  secciones visuales, ver §3.1).
- Formato de build declarativo, versionado, con múltiples builds por clase (y por especialización si
  Forever la expone), con builds de leveo y de endgame.
- Motor de estado: por nodo *correcto / pendiente (n puntos) / erróneo / bloqueado*, y "siguiente
  punto recomendado".
- Superposición (overlay) de iconos sobre los botones del panel de talentos de Blizzard, tooltip,
  menú de selección de build.
- Notificación al subir de nivel cuando hay puntos sin gastar (vía Notification Center de 70-ui-shell).
- Aplicación asistida de la build (preparación en la configuración en staging).
- Previsualización de la build completa (vista "fantasma" de puntos futuros).
- Condición de guía `talentbuildselected()` / paso de guía "elige tu build".
- Herramientas de autor: exportar la configuración actual a formato de build y validar builds
  contra el árbol en vivo.

**Excluye**

- Talentos de mascota de cazador (fuera de v1; ver Preguntas abiertas).
- Glifos, runas/grabados de temporada u otros sistemas de rasgos secundarios (se evaluará si
  Forever los expone como árboles `C_Traits` adicionales).
- Confirmar el commit de talentos en nombre del jugador sin interacción (se diseña para que el
  jugador pulse *Aplicar*).
- Sincronización/descarga de builds desde servicios externos.

## 3. Referencia Zygor (ingeniería inversa)

### 3.1 Hallazgo clave: Zygor Forever usa el sistema de rasgos Mainline

| Evidencia | Qué demuestra |
|---|---|
| `Code-Forever/TalentAdvisor.lua:11` engancha `PlayerSpellsFrame.TalentsFrame` (OnShow) | La UI de talentos en Forever es el frame Mainline `Blizzard_PlayerSpells`, no `PlayerTalentFrame` clásico. |
| `Code-Forever/TalentAdvisor.lua:530-532` inicializa con `EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", …)` | El panel es load-on-demand; hay que esperar a su carga. |
| `Code-Forever/TalentAdvisor.lua:13` escucha `TRAIT_TREE_CURRENCY_INFO_UPDATED` (y deja comentado `TRAIT_NODE_CHANGED`, línea 12) | Eventos de refresco disponibles en Forever. |
| `Code-Forever/TalentAdvisor.lua:172-174` obtiene `configID` de `TalentsFrame.configurationInfo.ID`; `:343` lee `talentTreeID`; `:230,:348` usa `treeCurrencyInfo[1].maxQuantity` | Hay **un único árbol** con **una sola moneda** de puntos; el máximo de puntos sale de la moneda. |
| `Code-Forever/TalentAdvisor.lua:325,374,376` usa `C_Traits.ResetTree`, `C_Traits.SetSelection`, `C_Traits.PurchaseRank` | La compra programática de rangos existe en Forever. Zygor **no** llama a `C_Traits.CommitConfig`: deja los cambios en staging y el jugador confirma. |
| `Parser.lua:1482-1488` (`traitknown`) usa `C_Traits.GetConfigIDByTreeID` y `C_Traits.GetNodeInfo` | Lectura directa de nodos sin depender del frame. |
| `Code-Forever/TalentAdvisor-Data.lua:3-489` mapea nombre de talento → `"posX,posY,entryIndex"` por clase | Zygor identifica nodos **por coordenadas de layout**, no por ID. Las X agrupan tres bloques (≈1020–2820, ≈5020–6820, ≈9080–10880): las tres "ramas" clásicas dibujadas en un solo árbol. |
| `Guides-Forever/TalentAdvisor-Builds.lua:1-1575` | 9 clases × 3 builds de leveo (p. ej. DRUID en líneas 2-176); cada build ≈51 líneas = 51 puntos (niveles 10–60). |
| `Item-ItemScore.lua:221-222`, `Guide.lua:209-210`, `Parser.lua:493` | Para especialización se prueban en cascada `GetPrimaryTalentTree` → `GetSpecialization` → `C_SpecializationInfo.*`. No hay evidencia de que Forever tenga especializaciones reales; ver §9. |

**Confirmación de restricción de plataforma:** en todo el código de Forever no aparecen
`GetTalentInfo`, `GetNumTalentTabs` ni `LearnTalent` para el asesor; el diseño de Zygor Forever
reemplazó por completo el modelo clásico por `C_Traits`. AzerothRoute adopta el mismo modelo.

### 3.2 Comportamiento observado

| Aspecto | Comportamiento Zygor | Referencia |
|---|---|---|
| Formato de build | Tabla por clase; cada build tiene `name`, `ident`, `suggested` opcional y `talents` como bloque de texto con un nombre de talento por línea (orden = orden de compra). Se admiten comentarios `//`/`--` y se descarta el sufijo `/N`. | `TalentAdvisor-Builds.lua:2-60`, `TalentAdvisor.lua:147-170` |
| Selección de build | Busca por `ident` guardado en `db.char.talentbuilds`; si no, la primera con `suggested`. Compara `v.spec == spec` con `spec` no declarado (siempre `nil`): funciona por accidente. Muta la tabla compartida (`build.parsed`). | `TalentAdvisor.lua:176-209` |
| Mapeo nodo↔entrada | Recorre `TalentsFrame.nodeIDToButton`, construye clave `posX,posY,entryNum` → `entryID`; nodos de elección (varias entradas) se tratan como entradas separadas; nodos `type==0` con dos entradas se recortan a una. | `TalentAdvisor.lua:83-107` |
| Estado por nodo | Cuenta puntos objetivo por entrada; compara con rango actual: igual = `GOOD`, menor objetivo = `BAD`, mayor = número pendiente. Rangos otorgados automáticamente (`currentRank > ranksPurchased`) = `GOOD`. Nodos capstone se tratan aparte. | `TalentAdvisor.lua:224-287` |
| Siguiente punto | Recorre la build en orden; el primer pendiente se marca "siguiente" (`{n, false}`) y los posteriores "no disponible todavía" (`{n, true}`). | `TalentAdvisor.lua:289-314` |
| Overlay | Pool de botones sobre cada botón Blizzard (esquina superior derecha), desaturado si no alcanzable/no pagable, animación de brillo en el siguiente punto, `BAD` siempre resaltado. | `TalentAdvisor.lua:118-145,485-528` |
| Menú | Botón junto a *Apply*: alternar iconos, "seleccionar sugerido" (aplicar build), lista de builds con check, opciones DEV (grabar, volcar, exportar, comprobar cambios). | `TalentAdvisor.lua:414-483` |
| Aplicar build | `ResetTree` → en el siguiente frame activa un temporizador repetitivo a 0,1 s que compra un rango por tick (`SetSelection` o `PurchaseRank`) hasta agotar puntos o fallar (requisitos de aristas no cumplidos, entrada/nodo inexistente). Muta `node.activeEntry` del frame para simular avance. | `TalentAdvisor.lua:317-395,63-67` |
| Opciones | `talenton` (activar asesor), `ta_toggle_icons`. | `Options.lua:2229-2234,4716,4837` |
| Integración con guías | El paso inicial de las guías de leveo pide elegir build con `|complete ZGV.TalentAdvisor:IsBuildSelected()`, función **inexistente** en el código Forever. | `Guides-Forever/Leveling/ZygorLevelingAllianceCLASSIC.lua:18`, `…HordeCLASSIC.lua:18` |
| Notificación de puntos | No existe en la variante Forever (solo overlay al abrir el panel). | grep sin resultados en `Code-Forever/` |

### 3.3 Defectos y comportamientos que NO se portan tal cual

| # | Comportamiento Zygor | Problema | Decisión AzerothRoute |
|---|---|---|---|
| D1 | Identificación de nodos por coordenadas `posX,posY` | Frágil ante cualquier reajuste de layout de Blizzard; no localizable. | Identificar por `nodeID` + `entryID` + `spellID` de la definición, con verificación cruzada (§6). |
| D2 | Builds escritas con nombres de talento en inglés | Rompe en clientes no ingleses si se resuelve por nombre. | Nombre solo como comentario de autor; resolución por ID. |
| D3 | `spec` global no declarado en `GetBuild` | Selección de sugerida accidental. | Selección explícita por clase/rol/spec con prioridad documentada (RF-50-06). |
| D4 | Mutación de la tabla de datos (`build.parsed`, `node.activeEntry`) | Estado oculto, irreproducible. | Datos inmutables; compilado a estructuras derivadas en cache. |
| D5 | Aplicación por temporizador repetitivo 0,1 s permanente | Coste continuo, sin backoff, ignora combate. | Cola dirigida por eventos (`TRAIT_NODE_CHANGED`/`TRAIT_CONFIG_UPDATED`), abortable, bloqueada en `InCombatLockdown()`. |
| D6 | Dependencia exclusiva del frame Blizzard (`nodeIDToButton`) para el estado | Sin panel abierto no hay estado ni recomendación. | Motor de estado basado en `C_Traits` puro; el overlay es un consumidor. |
| D7 | `IsBuildSelected` inexistente | El paso de guía no puede completarse. | API pública `AR.Talents:IsBuildSelected()` + condición de DSL. |
| D8 | Sin aviso de puntos sin gastar | Falta funcionalidad clave del producto. | RF-50-09. |
| D9 | Builds sin nivel explícito por punto | El nivel se infiere del índice (punto i → nivel i+9). | Mantener inferencia por defecto pero permitir anotaciones de nivel y puntos otorgados por quest/otros. |

## 4. Requisitos funcionales

| ID | Requisito |
|---|---|
| RF-50-01 | **Modelo de árbol.** El servicio construye un modelo del árbol activo del jugador (nodos, entradas, rangos máximos, aristas/prerequisitos, puertas por puntos gastados, moneda) leyendo exclusivamente `C_Traits`, sin necesidad de que el panel esté abierto. |
| RF-50-02 | **Catálogo de builds.** Cargar builds por clase desde archivos de datos (lazy, solo la clase del jugador). Cada build tiene identificador estable, nombre localizable, tipo (`leveling`/`endgame`/`pvp`/`custom`), rol, spec opcional, versión de árbol, autor, y la secuencia ordenada de puntos. |
| RF-50-03 | **Resolución de IDs.** Al cargar, cada punto de la build se resuelve a (`nodeID`, `entryID`) y se valida contra el árbol en vivo; los fallos se registran en el log de diagnóstico y la build se marca `degradada` con la lista de puntos irresolubles, sin errores Lua visibles. |
| RF-50-04 | **Estado por nodo.** Calcular para cada nodo: `correcto`, `pendiente(n)`, `erróneo` (rango/entrada no prevista o exceso), `otorgado` (rango concedido automáticamente, no reembolsable), `bloqueado` (aristas o puerta no cumplidas, o sin puntos). |
| RF-50-05 | **Siguiente punto.** Determinar el siguiente punto recomendado: el primer punto de la secuencia aún no satisfecho que sea comprable ahora; exponer también los N siguientes (vista previa) y el número de puntos disponibles. |
| RF-50-06 | **Selección de build.** Persistir por personaje la build elegida; si no hay elección, sugerir la marcada como recomendada para la clase (y spec/rol si aplica). Cambiar de build recalcula estado inmediatamente. |
| RF-50-07 | **Desviaciones.** Detectar que el jugador gastó puntos fuera de la build; mostrar lista de desviaciones y ofrecer: (a) continuar ignorando desviaciones, (b) adoptar la build más cercana (puntuación de similitud), (c) sugerir reinicio (respec) con coste conocido si el cliente lo expone. |
| RF-50-08 | **Overlay en panel Blizzard.** Al abrir el panel de talentos, superponer iconos por nodo según estado; resaltar el siguiente punto; tooltip con explicación (posición en la build, nota del autor). Activable/desactivable. |
| RF-50-09 | **Notificación de puntos sin gastar.** En `PLAYER_LEVEL_UP` y al entrar al mundo, si hay puntos disponibles y build seleccionada, emitir una entrada al Notification Center con el/los siguientes talentos y acceso para abrir el panel. Con throttle configurable. |
| RF-50-10 | **Aplicar build (asistido).** Acción que prepara en la configuración en staging todos los puntos que la build pide hasta los disponibles (opcionalmente reiniciando el árbol), sin llamar a `CommitConfig`; el jugador confirma con *Aplicar*. Bloqueado en combate; abortable; informa del primer punto que no pudo aplicarse y por qué. |
| RF-50-11 | **Previsualización.** Vista que muestra la build completa sobre el árbol (puntos actuales, siguientes y finales), navegable por nivel ("¿cómo estaré en el nivel 40?"). |
| RF-50-12 | **Integración con guías.** Exponer condición del DSL `talentbuildselected()` y `talentpoints()` (puntos sin gastar), y una acción de paso "elige tu build" que abre el selector. |
| RF-50-13 | **Herramientas de autor.** Exportar la configuración actual del jugador como build (orden reconstruido por registro histórico si se grabó, o por profundidad/rama si no) y validar todas las builds de una clase contra el árbol en vivo con reporte. |
| RF-50-14 | **Builds de usuario.** El jugador puede duplicar una build, renombrarla y editar el orden (UI simple de lista) e importarla/exportarla como cadena de texto. |
| RF-50-15 | **Múltiples configuraciones.** Si Forever soporta varias configuraciones guardadas (loadouts), la build elegida se asocia a la configuración activa (`configID`), no solo al personaje. |

## 5. Requisitos no funcionales

| ID | Requisito |
|---|---|
| RNF-50-01 | Cálculo de estado completo < 2 ms para un árbol de ~60 nodos; se recalcula solo ante eventos de rasgos (sin `OnUpdate` permanente). |
| RNF-50-02 | Datos de builds cargados solo para la clase del jugador; memoria residente del módulo < 150 KB. |
| RNF-50-03 | Cero errores Lua ante builds inválidas o árbol cambiado por parche: degradación con diagnóstico. |
| RNF-50-04 | Ninguna llamada a API protegida en combate; todas las mutaciones `C_Traits` envueltas en guardas `InCombatLockdown()` y en la capa `AR.Api`. |
| RNF-50-05 | Overlay sin taint: frames propios hijos/anclados al botón Blizzard sin escribir atributos ni sobrescribir scripts (solo `HookScript`/`hooksecurefunc`). |
| RNF-50-06 | Todas las cadenas de UI localizables; nombres de talento obtenidos del cliente (`C_Traits.GetDefinitionInfo` → `spellID` → `C_Spell.GetSpellName`). |

## 6. Diseño

### 6.1 Componentes

| Componente | Responsabilidad |
|---|---|
| `AR.Talents.TreeModel` | Lee el árbol (`GetConfigIDByTreeID`, `GetTreeNodes`, `GetNodeInfo`, `GetEntryInfo`, `GetDefinitionInfo`, `GetTreeCurrencyInfo`) y produce una instantánea inmutable con índice `spellID → (nodeID, entryID)`. Cachea la parte estática por `treeID`+build del cliente. |
| `AR.Talents.BuildRepo` | Carga builds (datos de addon + builds de usuario), las compila a secuencias de (`nodeID`,`entryID`), guarda diagnóstico. |
| `AR.Talents.Advisor` | Motor puro: dada instantánea + build → estado por nodo, siguiente punto, desviaciones, similitud. Sin dependencias de UI. Testeable con instantáneas sintéticas. |
| `AR.Talents.Applier` | Cola de compra asistida dirigida por eventos; aplica un paso, espera confirmación del cliente, sigue; nunca confirma. |
| `AR.Talents.Overlay` | Pinta iconos sobre `PlayerSpellsFrame.TalentsFrame` cuando se carga `Blizzard_PlayerSpells`; consume el estado del Advisor. |
| `AR.Talents.Notifier` | Emite entradas al Notification Center (70-ui-shell). |
| `AR.Talents.AuthorTools` | Exportación, validación, grabación de orden de compra (modo dev). |

### 6.2 Flujos

1. **Arranque:** `ADDON_LOADED(AR)` → registrar handlers; `PLAYER_ENTERING_WORLD` → `TreeModel` construye instantánea (si `configID` disponible; si no, reintentar en `TRAIT_CONFIG_LIST_UPDATED`) → `BuildRepo` compila build elegida → `Advisor` calcula → `Notifier` evalúa puntos sin gastar.
2. **Cambio de rasgos:** `TRAIT_NODE_CHANGED` / `TRAIT_CONFIG_UPDATED` / `TRAIT_TREE_CURRENCY_INFO_UPDATED` → invalidar parte dinámica de la instantánea (rangos) con *debounce* de 1 frame → recalcular → refrescar overlay si visible.
3. **Subida de nivel:** `PLAYER_LEVEL_UP` → tras actualización de moneda → `Notifier`.
4. **Panel abierto:** `ContinueOnAddOnLoaded("Blizzard_PlayerSpells")` → hook `OnShow` del panel → `Overlay` adquiere iconos del pool por nodo.
5. **Aplicar build:** usuario elige "Aplicar" → comprobar combate → (opcional) `ResetTree` → `Applier` emite `PurchaseRank`/`SetSelection` del siguiente punto → espera `TRAIT_NODE_CHANGED` (timeout 1 s) → siguiente → fin: mensaje "Pulsa Aplicar para confirmar".
6. **Desviación:** `Advisor` detecta `erróneo` → Overlay lo marca → Notifier (una vez por sesión) propone opciones RF-50-07.

### 6.3 Eventos WoW usados

`ADDON_LOADED`, `PLAYER_ENTERING_WORLD`, `PLAYER_LEVEL_UP`, `TRAIT_CONFIG_LIST_UPDATED`,
`TRAIT_CONFIG_UPDATED`, `TRAIT_NODE_CHANGED`, `TRAIT_TREE_CURRENCY_INFO_UPDATED`,
`PLAYER_REGEN_DISABLED`/`PLAYER_REGEN_ENABLED` (pausar/reanudar Applier),
`SPELL_DATA_LOAD_RESULT` (nombres/iconos de talentos asíncronos). Existencia en Forever de
`TRAIT_NODE_CHANGED` y `TRAIT_CONFIG_UPDATED`: **supuesto** (Zygor solo usa
`TRAIT_TREE_CURRENCY_INFO_UPDATED`); verificar con probe.

### 6.4 Interfaces públicas (pseudo-firmas)

| Pseudo-firma | Descripción |
|---|---|
| `AR.Talents:GetBuilds(classToken) → lista<BuildInfo>` | Builds disponibles (addon + usuario). |
| `AR.Talents:GetSelectedBuild() → BuildInfo?` | Build activa del personaje/configuración. |
| `AR.Talents:SelectBuild(buildId)` | Persiste elección y recalcula; dispara mensaje `AR_TALENT_BUILD_CHANGED`. |
| `AR.Talents:IsBuildSelected() → bool` | Para guías. |
| `AR.Talents:GetStatus() → StatusSnapshot` | Estado por nodo, puntos libres, siguiente punto, desviaciones. |
| `AR.Talents:GetNextPoints(n) → lista<PointRef>` | Próximos n puntos recomendados. |
| `AR.Talents:PreviewAtLevel(level) → StatusSnapshot` | Estado proyectado. |
| `AR.Talents:ApplyBuild(opts{reset:bool}) → ok, reason` | Preparación asistida (no confirma). |
| `AR.Talents:CancelApply()` | Aborta la cola. |
| `AR.Talents:ExportCurrent() → string` / `ImportBuild(string) → BuildInfo, err` | Herramientas. |
| Mensajes internos | `AR_TALENT_STATUS_UPDATED`, `AR_TALENT_BUILD_CHANGED`, `AR_TALENT_POINTS_AVAILABLE`. |

## 7. Modelo de datos

### 7.1 Build (archivo de datos, por clase)

| Campo | Tipo | Oblig. | Descripción |
|---|---|---|---|
| `id` | string | sí | Identificador estable (`DRUID_FERAL_LEVELING`). |
| `class` | token | sí | `DRUID`, `HUNTER`… |
| `name` | clave de locale | sí | Nombre mostrado. |
| `kind` | enum | sí | `leveling` · `endgame` · `pvp` · `custom`. |
| `role` | enum | no | `tank`/`healer`/`dps`. |
| `spec` | número | no | Solo si Forever expone especializaciones. |
| `recommended` | bool | no | Sugerida por defecto (una por clase y `kind`). |
| `treeVersion` | string | sí | Build de cliente/árbol contra el que se validó (p. ej. `1.60.1`). |
| `levelRange` | [min,max] | no | Default `[10,60]`. |
| `points` | lista ordenada de `Point` | sí | Una entrada por punto. |
| `notes` | lista de {pointIndex, texto} | no | Notas del autor (tooltip). |
| `next` | id | no | Build a la que transicionar al terminar (leveo → endgame). |

**Point**

| Campo | Tipo | Descripción |
|---|---|---|
| `spell` | número | `spellID` de la definición de la entrada (clave primaria de resolución). |
| `node` | número | `nodeID` (verificación cruzada; opcional). |
| `choice` | número | Índice de entrada en nodos de elección (opcional, si `spell` es ambiguo). |
| `level` | número | Nivel en que se compra (opcional; default índice+9). |
| `label` | string | Nombre para autores (no se usa en runtime). |

Formato de autoría: texto compacto de una línea por punto (`spellID [@nivel] [# comentario]`) o tabla,
compilado por la herramienta de build a la estructura anterior. La gramática se fija en
`04-esquemas-datos.md`.

### 7.2 Persistencia (SavedVariables)

| Ámbito | Clave | Contenido |
|---|---|---|
| char | `talents.selected[configID or "default"]` | `buildId`. |
| char | `talents.dismissedDeviations` | hash de desviaciones aceptadas. |
| global | `talents.userBuilds[class]` | Builds de usuario (mismo esquema). |
| profile | `talents.enabled`, `talents.overlay`, `talents.notify`, `talents.notifyThrottle` | Opciones. |

### 7.3 Instantánea del árbol (memoria)

`treeID`, `configID`, `currency{max, spent, available}`, `nodes[nodeID]{entries[], maxRanks,
currentRank, ranksPurchased, activeEntryID, edgesMet, gateMet, type}`, `bySpell[spellID] →
{nodeID, entryID}`.

## 8. Restricciones Forever y riesgos

| Riesgo / restricción | Impacto | Mitigación |
|---|---|---|
| `GetTalentInfo`, `GetNumTalentTabs`, `LearnTalent` no existen | Bloqueante si se usara el modelo clásico | Modelo `C_Traits` exclusivamente (evidencia §3.1). |
| `C_Traits.PurchaseRank`/`SetSelection`/`ResetTree` podrían pasar a protegidos o requerir evento de hardware en parches | Alto para RF-50-10 | Applier detrás de probe de capacidad; si falla, RF-50-10 se degrada a "resaltar y guiar" (el jugador hace click). Nunca reintentar en bucle (un `pcall` no evita el registro de fallo). |
| Confirmación (`CommitConfig`) automática | Riesgo de violar la política "asistir, no automatizar" de SPEC-00 §4 | Prohibido: el jugador confirma. |
| Taint al anclar frames sobre `PlayerSpellsFrame` | Medio | Frames propios, sin tocar atributos; probar en combate y con el panel abierto. |
| Cambio de layout/IDs del árbol por parche | Medio | Resolución por `spellID` + `nodeID`; validación en carga; `treeVersion` y comando de validación masiva. |
| Especializaciones: no confirmado que Forever tenga spec activa | Medio | `spec` opcional; selección por clase+`kind`+`role`. |
| Datos de hechizo asíncronos (`C_Spell`) | Bajo | Mostrar placeholder y refrescar en `SPELL_DATA_LOAD_RESULT`. |
| Rangos otorgados automáticamente por nivel | Bajo | Estado `otorgado`; no cuentan como desviación (como Zygor, `TalentAdvisor.lua:258-260`). |
| Secret values | Bajo (datos de rasgos no son de unidad) | Igualmente pasar por `AR.Api` con `issecretvalue`. |

## 9. Criterios de aceptación

1. Con el panel cerrado, `GetStatus()` devuelve puntos disponibles y siguiente talento correctos para un personaje nivel 10–60 de cada clase (prueba manual por clase + pruebas unitarias con instantáneas).
2. Abrir el panel muestra iconos en todos los nodos con estado ≠ correcto, y el siguiente punto animado; desactivar la opción los oculta sin recargar.
3. Una build con un `spellID` inexistente carga como `degradada`, se lista en el diagnóstico y no produce error Lua.
4. Al subir de nivel con build elegida aparece una notificación con el nombre e icono del siguiente talento, como máximo una vez por nivel.
5. "Aplicar build" desde árbol vacío deja en staging exactamente los N primeros puntos de la build (N = puntos disponibles); el botón *Aplicar* de Blizzard queda habilitado; nada se confirma sin el jugador. En combate la acción se rechaza con mensaje.
6. Gastar un punto fuera de la build lo marca `erróneo` y lanza una única propuesta de corrección.
7. La condición `talentbuildselected()` completa el paso de guía correspondiente.
8. Exportar → importar la configuración actual produce una build que valida sin errores.

## 10. Dependencias

| Spec | Relación |
|---|---|
| 10-core | Bus de eventos, SavedVariables con migraciones, capa `AR.Api` con probes, log de diagnóstico, localización. |
| 21-parser | Condiciones `talentbuildselected()`, `talentpoints()`. |
| 20-guide-engine | Paso "elige tu build" y acción para abrir selector. |
| 70-ui-shell | Notification Center, ventana de opciones, selector/preview de builds, skin de iconos. |
| 60-items-gear | Consumidor: la build/rol elegido alimenta pesos de stats (opcional). |
| 51-professions-skills | Requisitos de hechizos de entrenador condicionados a talento (`talent=`) consultan el estado de talentos. |

## 11. Estimación por requisito

| RF | Título | Talla | Días-persona |
|---|---|---|---|
| RF-50-01 | Modelo de árbol `C_Traits` | M | 3 |
| RF-50-02 | Catálogo/carga de builds | S | 1,5 |
| RF-50-03 | Resolución y validación de IDs | M | 2 |
| RF-50-04 | Estado por nodo | M | 2 |
| RF-50-05 | Siguiente punto | S | 1 |
| RF-50-06 | Selección y persistencia | S | 1 |
| RF-50-07 | Desviaciones y similitud | M | 2,5 |
| RF-50-08 | Overlay panel Blizzard | M | 3 |
| RF-50-09 | Notificación puntos sin gastar | S | 1 |
| RF-50-10 | Aplicar build asistido | M | 3 |
| RF-50-11 | Previsualización por nivel | M | 3 |
| RF-50-12 | Integración con guías | S | 0,5 |
| RF-50-13 | Herramientas de autor | M | 3 |
| RF-50-14 | Builds de usuario / import-export | M | 3 |
| RF-50-15 | Múltiples configuraciones | S | 1 |
| — | Autoría de datos: 27 builds de leveo (9 clases × 3) + builds endgame | L | 8–10 (contenido) |
| **Total motor** | | | **≈30,5** |

## 12. Preguntas abiertas

1. ¿Forever expone especializaciones (`C_SpecializationInfo.GetSpecialization`) con efecto real, o solo el árbol único? Determina si `spec` es obligatorio.
2. ¿Existen loadouts múltiples (`C_ClassTalents.GetConfigIDsBySpecID` o equivalente) en Forever?
3. ¿Hay coste de reinicio de talentos expuesto por API (para RF-50-07c) o solo por diálogo de NPC?
4. ¿Los talentos de mascota del cazador usan `C_Traits` en Forever? (fuera de v1, pero condiciona el modelo).
5. ¿Política de producto: ofrecer "Aplicar build" a todos los usuarios o solo "resaltar y guiar" por defecto?
6. ¿Fuente de las builds de endgame (autoría propia, comunidad con licencia)?
