# SPEC-51 · Profesiones y entrenamiento de habilidades

> Proyecto **AzerothRoute** (`AR`) · cliente WoW Forever (interface 16001, API Mainline).
> Estado: borrador de planificación. Sin código. Las referencias `archivo:línea` apuntan a
> `F:\addons\ZygorGuidesViewerForever` (solo lectura); se describe comportamiento y esquema, no se copia
> contenido propietario.

## 1. Propósito

Dar al jugador dos servicios:

1. **Entrenamiento de clase**: saber en todo momento qué hechizos/rangos puede aprender en su
   entrenador, cuánto cuestan y dónde está el entrenador más cercano, con recordatorios oportunos.
2. **Profesiones**: conocer el estado de sus profesiones y recetas, y subirlas con guías paso a paso
   que calculan la ruta de recetas más eficiente, la lista de compra de materiales (descontando lo
   que ya tiene) y las rutas de recolección.

## 2. Alcance

**Incluye**

- Base de datos de entrenamiento de clase (hechizo, nivel, coste, rango, prerequisitos, talento
  requerido, mascota, facción/raza, opcional).
- Recordatorios de entrenador (al iniciar sesión, al subir de nivel, al entrar en capital, por
  proximidad, al abrir el entrenador) y ventana emergente de habilidades (esenciales, opcionales,
  futuras), con exclusión ("no me interesa") y "marcar como aprendida".
- Servicio de estado de profesiones (nivel, máximo, profesiones primarias/secundarias, huecos libres).
- Caché de recetas conocidas del jugador y base de datos estática de recetas.
- Motor de ruta de leveo de profesiones (receta más eficiente por tramo) y lista de compra.
- Guías de profesión (1–300) integradas en el motor de guías: primarias, secundarias (Primeros
  auxilios, Cocina, Pesca), recolección (Herboristería, Minería, Desuello), Forzar cerraduras,
  y cadenas de especialización.
- Integración con inventario/banco y precios de subasta (vía 80-inventory-gold-actionbar).

**Excluye**

- Compra o creación automática en bucle (subastas, vendedor, crafting masivo sin clicks).
- Escaneo de subasta propio (lo provee 80).
- Arqueología e Inscripción/Joyería (no presentes en contenido Forever; ver §3.4).
- Sistema de "guía de oro" (Goldguide) completo; solo se consumen precios.

## 3. Referencia Zygor (ingeniería inversa)

### 3.1 Entrenamiento de clase (`Skills.lua`, `Data-Forever/Skill_Training.lua`)

| Aspecto | Comportamiento Zygor | Referencia |
|---|---|---|
| Datos | `SkillTraining[CLASE][nivel] = lista de entradas`; cada entrada posicional `{spellID, costeCobre}` + claves `rank`, `req` (hechizo previo requerido), `talent` (talento que habilita la línea), `pet`, `optional` (bool o expresión de condición), `faction`/`race`, `valid`. 9 clases, ≈1600 entradas, 90 con `talent=`. | `Data-Forever/Skill_Training.lua:4-40,93-181`; bloques de clase en `:5,213,376,592,812,1043,1252,1496,1724` |
| Preparación | Al iniciar: descarta otras clases, filtra por facción/raza, resuelve nombre/icono con `C_Spell.GetSpellInfo`, compila `optional` de texto a condición del parser, propaga `talent` por la cadena `req` y construye índice inverso de dependientes. | `Skills.lua:47-103` |
| "¿Ya conocido?" | `IsSpellKnown(id, pet)`, `IsPlayerSpell`, `IsSpellKnownOrOverridesKnown`, más recorrido recursivo de rangos superiores conocidos. | `Skills.lua:105-114,656` |
| Cálculo | Para niveles ≤ actual: no conocido, no excluido, no marcado, talento/req cumplido → esencial u opcional; con opción "futuras" mira hasta 3 niveles por delante. Agrupa por nombre con rango min–max y coste sumado. | `Skills.lua:633-741` |
| Popup | Tres secciones (límites 5/3/3) con icono, nombre, rango, coste; botón "Ir al entrenador" (busca NPC `Class<Clase>`), botón de entrenador de mascotas (cazador); acciones de excluir y marcar aprendida. | `Skills.lua:116-130,366-382,400-440,612-626` |
| Disparadores | Login (`nc_skills_login`), proximidad < 30 yd con reset a 60 yd evaluada cada 2 s mediante corrutina sobre todos los entrenadores de la clase, entrada a capital (tabla de mapIDs), `TRAINER_SHOW` del entrenador correcto, subida de nivel. Toast con throttle 120 s. | `Skills.lua:21-45,595-610,760-858` |
| Defecto | El disparador de subida de nivel consulta `n_popup_skills`/`n_popup_skills_level`, mientras que las opciones definen `nc_skills`/`nc_skills_level`: la ruta de nivel probablemente nunca se activa (**supuesto** por discrepancia de claves). | `ZygorGuidesViewer.lua:5701-5712` vs `Options.lua:2186-2199` |
| Ubicación de entrenadores | `NPCData` con listas `Class<Clase>`, `Class<Clase> pets`, `Trainer<Profesión>`; cada línea `npcID=s<facción>|m<mapID>|x<coord>|y<coord>`. | `Data-Forever/NPCData.lua:814-1055,2590-2630` |
| Goals de guía | `trainer` (completa al cerrar `TRAINER_SHOW` del NPC correcto), `learnspell`/`learnpetspell` con `C_SpellBook.IsSpellKnown(id, Enum.SpellBookSpellBank.*)`. | `Goal.lua:1665-1700,980-997` |

**Evidencia de API en Forever**: el código de Goal usa `C_SpellBook.IsSpellKnown` (moderno) mientras
`Skills.lua` usa los globales `IsSpellKnown`/`IsPlayerSpell`. La coexistencia sugiere que ambos
funcionan en Forever, pero **no está verificado**; AzerothRoute usará `C_SpellBook` con probe.

### 3.2 Estado de profesiones (`Code-Forever/Profession.lua`)

| Aspecto | Comportamiento Zygor | Referencia |
|---|---|---|
| Catálogo | `skillLineID → {nombre, crafting}` para 16 líneas (incl. Riding 762, Archaeology 794) + tabla de nombres localizados por skillLine. | `Profession.lua:19-55` |
| Detección | `GetProfessions()` (prof1, prof2, arch, fish, cook, firstAid) + `GetProfessionInfo(i)` → rango, máximo, skillLine. **Evidencia fuerte** de que estas APIs Mainline existen en Forever (no se usa `GetNumSkillLines`). Debounce 1 s. | `Profession.lua:68-127` |
| Eventos | `SKILL_LINES_CHANGED`, `TRADE_SKILL_SHOW`, `TRADE_SKILL_DATA_SOURCE_CHANGED`, callback `ProfessionsFrame.Show`, `TRADE_SKILL_LIST_UPDATE`, `NEW_RECIPE_LEARNED`, `CHAT_MSG_SYSTEM` (patrón `ERR_LEARN_RECIPE_S`, protegido con chequeo de secret), `CONSOLE_MESSAGE` (patrón "Skill N increased from A to B") como sustituto de `CHAT_MSG_SKILL`. | `Profession.lua:245-254,322-355,412-442` |
| Caché de recetas | Al abrir la ventana de profesión (no vinculada ni de hermandad): `C_TradeSkillUI.GetAllRecipeIDs`, `GetRecipeInfo` (learned, numSkillUps, relativeDifficulty 0–3 → optimal/medium/easy/trivial), `GetRecipeSchematic` (cantidad producida, reactivos), `GetCraftableCount`, `GetRecipeSourceText`, `GetRecipeItemLink`, `GetRecipeQualityItemIDs`. Persistido por personaje. | `Profession.lua:129-203` |
| Consulta | `GetSkill(nombre)` normaliza alias, admite valores falsos de depuración (`fakeskills`), devuelve placeholder vacío si no se tiene. | `Profession.lua:205-225` |
| Crafting desde guía | Click en goal `create` → abre la profesión, selecciona receta en `ProfessionsFrame.CraftingPage` y llama `C_TradeSkillUI.CraftRecipe(id, n, reactivos)`. | `Profession.lua:260-301`, `Goal.lua:1840-1846` |
| Defectos | `GetSkillDataByName` itera `data.subs` inexistente; `GoalRecipe` compara `parentskillID` nunca asignado; `learn` depende de una caché que solo existe si se abrió la ventana. | `Profession.lua:227-233,393-409`, `Goal.lua:917-926` |

### 3.3 Base de datos de recetas (`Data-Forever/Tradeskill_Recipes.lua`)

- Estructura `AllRecipes[skillLineID][spellID] = {name, spell, productid, type, nummade{min,max}, reagents[{id,num}], source, learnedat}` (`:4-30`).
- 1 232 recetas; `type`: 1 100 `item`, 132 `enchant`; `source`: 411 `trainer`, 820 `undefined`, 1 `quest`; `learnedat` como texto numérico.
- Líneas presentes: 129, 197, 202, 333, 164, 165, 171, 185, 186; 393 (Desuello) y 182 (Herboristería) vacías (`:6435,:30251`).
- **No incluye umbrales de dificultad** (naranja/amarillo/verde/gris), ni vendedor/precio, ni ubicación de origen: insuficiente para calcular la ruta más eficiente.
- `SpellToItem` declarado vacío (`:33489`) aunque `create … N total` lo consulta (`Goal.lua:1806-1810`).
- En Forever la DB estática **no se usa**: Goldguide solo la lee cuando `IsClassic` (`GoldUI/Goldguide-Core.lua:55`, `GoldUI/Goldguide-Crafting.lua:66`) y `IsForever` es una bandera distinta (`ZygorGuidesViewer.lua:47,53`).

`Data-Forever/Tradeskill_Status.lua` **no** es de profesiones: contiene banderas de valoración de
subasta (`Auctions.Flags :9`, `BaseValues :29`, `ItemStatus :161`, `PetStatus :4415`). Se asigna a
80-inventory-gold-actionbar.

### 3.4 Guías de profesión (`Guides-Forever/Professions/`)

| Aspecto | Observación | Referencia |
|---|---|---|
| Archivos | Alianza (≈11,8 k líneas), Horda (≈11,5 k), versiones *Trial* (≈2,6 k) y Common vacíos (3 líneas). | `wc` del directorio |
| Catálogo | 1–300 de Alquimia, Herrería, Cocina, Cocina+Pesca, Encantamiento, Ingeniería, Primeros auxilios, Pesca, Herboristería, Peletería, Forzar cerraduras, Minería, Desuello, Sastrería; ≈40 guías de farmeo de ingredientes de cocina y elementos; cadenas de especialización (Herrería, Ingeniería, Peletería) y "cómo cambiar especialización". | `ZygorProfessionsAllianceCLASSIC.lua:6,1168,2493,2819,3206-4287,4299,5340,6602,6801,7055,7958,8511,8670,9198,9752,10646-11625` |
| Cabecera | `condition_suggested` = tiene la profesión (`skill('X') > 0`), descripción, `hardcore = true`. | `:6-10`, `:2819-2823` |
| Flujo | 1) nivel 5 (`ding 5`); 2) entrenar rango (`skillmax X,75`) con NPC por raza; 3) bifurcación "recolectar todo primero" vs "recolectar sobre la marcha" (`confirm` + `next "label"`); 4) pasos *sticky* de recolección con totales; 5) por tramo: `collect N`, `buy N` en vendedor, instrucción de crear (texto) + `skill X,N`; 6) `learn` de recetas en entrenador o usando el objeto receta; 7) cierre `'|complete skill("X") >= N`. | `:11-60,409-470,490,3192-3195` |
| Volumen de verbos (Alianza) | `collect` 708, `buy` 133, `|skill` 215, `|skillmax` 56, `|learn` 135, `selfmade()` 567; el goal `create` **no se usa** en Forever (se describe en texto). | grep sobre el archivo |
| Autoencontrado | `selfmade()` = aura 431567 (desafío "self-found"); cambia tips (farmear vs subasta). | `Parser.lua:1378-1381` |
| Condiciones | `skill(nombre)`, `skillmax(nombre)` del parser leen `Professions:GetSkill`. | `Parser.lua:527-534` |

**Conclusión**: Zygor Forever no calcula rutas; las guías son **autoría manual** con totales
aproximados ("These totals are approximate"). AzerothRoute añade un motor de ruta y genera la lista
de compra; las guías pasan a ser plantillas que el motor rellena (§6.4).

### 3.5 Comportamientos que no se portan tal cual

| # | Zygor | Problema en Forever | Decisión |
|---|---|---|---|
| P1 | Lectura de "Skill N increased" desde `CONSOLE_MESSAGE` | Formato no garantizado; frágil. | Usar `SKILL_LINES_CHANGED` + `GetProfessionInfo`; `CHAT_MSG_SKILL` solo como pista. |
| P2 | `CHAT_MSG_SYSTEM` para recetas aprendidas | Texto puede ser secret string. | `NEW_RECIPE_LEARNED` primario; texto solo si `not issecretvalue`. |
| P3 | `CraftRecipe` desde click de goal | Puede requerir evento de hardware / ser restringido. | Solo desde click directo del usuario, un lote por click, con probe; nunca en bucle temporizado. |
| P4 | Corrutina de distancia sobre todos los entrenadores cada 2 s | Coste continuo. | Índice espacial por mapa y evaluación en `ZONE_CHANGED*` + muestreo lento solo en mapas con entrenador. |
| P5 | Recetas conocidas solo tras abrir la ventana | Guías no saben qué sabes. | Combinar caché con `C_TradeSkillUI` cuando se abra + `IsPlayerSpell(spellID)` de la receta como respaldo (**supuesto**: las recetas son hechizos conocidos). |
| P6 | Totales de materiales manuales | Desfasados, no descuentan inventario. | Motor de lista de compra (RF-51-12). |
| P7 | Claves de opción inconsistentes (nivel) | Recordatorio de nivel muerto. | Un único espacio de opciones `skills.*`. |
| P8 | Comparar `CLASE` por nombre localizado en lista de NPC (`Class<Clase>`) | Acoplado al inglés. | Clave por token de clase. |

## 4. Requisitos funcionales

### 4.1 Entrenamiento de clase

| ID | Requisito |
|---|---|
| RF-51-01 | **DB de entrenamiento.** Cargar, solo para la clase del jugador, las entradas por nivel con `spellID`, coste, rango, `requires` (hechizo previo), `talent`, `pet`, `optional` (bool o condición), `faction`, `race`. |
| RF-51-02 | **Cálculo de aprendibles.** Listar hechizos disponibles (nivel ≤ actual, no conocidos, prerequisitos y talento cumplidos, no excluidos), separados en esenciales, opcionales y futuros (hasta N niveles, configurable 0–5), agrupados por hechizo con rangos y coste total. |
| RF-51-03 | **Detección de conocidos.** Usar `C_SpellBook.IsSpellKnown` (banco jugador/mascota) y conocimiento de rango superior; los hechizos de mascota se evalúan solo con mascota activa. |
| RF-51-04 | **Coste y dinero.** Mostrar coste total y si el jugador lo puede pagar (`GetMoney`), aplicando descuento de reputación si la DB lo marca. |
| RF-51-05 | **Recordatorios.** Disparadores configurables: login, subida de nivel, entrada a ciudad con entrenador, proximidad (< 30 yd, rearme a 60 yd), apertura de entrenador correcto. Throttle global (default 120 s) y "no repetir para este NPC" durante 15 min. |
| RF-51-06 | **Ventana de habilidades.** Popup con tres secciones, icono, nombre, rango, coste; acciones: "Ir al entrenador" (pin + flecha al más cercano de la clase/facción), "Entrenador de mascotas" (cazador), excluir hechizo, marcar como aprendido, abrir desde Notification Center. |
| RF-51-07 | **Integración de guías.** Goals `trainer`, `learnspell`, `learnpetspell` y condición `canlearn()` (hay hechizos esenciales pendientes) para pasos opcionales de "visita a tu entrenador". |

### 4.2 Profesiones

| ID | Requisito |
|---|---|
| RF-51-08 | **Servicio de estado.** Mantener por personaje: profesiones primarias/secundarias, nivel, máximo, skillLineID, rango de entrenamiento (Aprendiz/Oficial/Experto/Artesano), especialización, huecos libres. Fuente: `GetProfessions`/`GetProfessionInfo`; refresco por eventos. |
| RF-51-09 | **Caché de recetas conocidas.** Al abrir la ventana de profesión propia, registrar recetas (aprendida, dificultad relativa, reactivos, producto, cantidad, fuente). Respaldar con comprobación por hechizo cuando la ventana no se ha abierto. |
| RF-51-10 | **DB estática de recetas.** Recetas Forever por profesión con producto, cantidad, reactivos, nivel de aprendizaje, **umbrales naranja/amarillo/verde/gris**, fuente (entrenador con coste, vendedor limitado/ilimitado con NPC, drop, quest, reputación) y facción. |
| RF-51-11 | **Motor de ruta de leveo.** Dado nivel actual y objetivo, calcular la secuencia de recetas que minimiza coste esperado (oro de materiales a precio AH o vendedor + coste de recetas + penalización de tiempo de farmeo configurable), usando probabilidad de subida por color; respetar recetas disponibles (conocidas o adquiribles), facción y modo autoencontrado. |
| RF-51-12 | **Lista de compra.** Agregar reactivos de la ruta, expandir intermedios (barras desde mineral, hilo desde tela, etc.) según preferencia, descontar inventario + banco (+ alts si 80 lo provee), y clasificar por fuente: vendedor (con NPC más cercano), subasta (precio estimado), farmeo (enlace a guía/ruta de recolección). Total estimado de oro. |
| RF-51-13 | **Guías de profesión.** Guías 1–300 por profesión en el DSL, con bifurcación "recolectar primero / sobre la marcha", pasos de entrenamiento por rango, aprendizaje de recetas y tramos de crafting; los tramos y cantidades pueden **generarse** desde el motor (RF-51-11/12) en lugar de escribirse a mano. |
| RF-51-14 | **Goals de profesión.** `skill`, `skillmax`, `learn` (receta), `create` (crear N o hasta nivel N con botón de crear), `craft`, `openskill`, `collect`, `buy`, y condiciones `skill()`, `skillmax()`, `knowsrecipe()`, `selfmade()`, `hasprofslot()`. |
| RF-51-15 | **Crear desde la guía.** Botón en el goal `create` que abre la profesión, selecciona la receta y, con click del jugador, crea la cantidad restante (o lote) si la API lo permite; si no, solo selecciona. |
| RF-51-16 | **Secundarias.** Guías y rutas para Primeros auxilios (vendas, quest de especialización), Cocina (recetas, fogata, ingredientes por zona), Pesca (requisitos de habilidad por zona, señuelos, caña) y combinado Cocina+Pesca. |
| RF-51-17 | **Recolección.** Para Herboristería/Minería/Desuello: tabla de nodos/criaturas con nivel requerido y zonas recomendadas por tramo; rutas de recolección (paths en bucle) y guías de farmeo por material. |
| RF-51-18 | **Especializaciones.** Guías de cadenas de especialización y de cambio de especialización, con condición sobre la especialización actual. |
| RF-51-19 | **Entrenadores de profesión.** "Ir al entrenador de X" (más cercano, por facción), y aviso cuando el nivel alcanza el tope del rango (p. ej. 75/75) para entrenar el siguiente rango. |
| RF-51-20 | **Sugerencia de guía.** Sugerir guía de profesión cuando el jugador tiene la profesión (`condition_suggested`), y sugerir elección de profesiones si tiene huecos libres (combinaciones recomendadas por clase). |

## 5. Requisitos no funcionales

| ID | Requisito |
|---|---|
| RNF-51-01 | DB de entrenamiento y recetas cargadas lazy por clase/profesión; recetas solo de profesiones que el personaje tiene (o al abrir una guía). |
| RNF-51-02 | Motor de ruta < 50 ms para 1–300 en una profesión (cálculo único por cambio de precios o de nivel, con caché). |
| RNF-51-03 | Sin `OnUpdate` continuo; proximidad a entrenadores con muestreo ≤ 0,5 Hz solo en mapas con entrenadores de la clase. |
| RNF-51-04 | Ninguna compra, entrenamiento o creación automática sin click del jugador; respetar `InCombatLockdown()`. |
| RNF-51-05 | Nombres de hechizo/objeto siempre desde el cliente (`C_Spell`, `C_Item`) con carga asíncrona. |
| RNF-51-06 | Tolerancia a datos faltantes: receta sin umbrales → se excluye del motor y se registra en diagnóstico. |

## 6. Diseño

### 6.1 Componentes

| Componente | Responsabilidad |
|---|---|
| `AR.Training.DB` | Carga y compila entradas de entrenamiento de la clase (filtro facción/raza, cadenas `requires`, propagación de `talent`). |
| `AR.Training.Advisor` | Calcula aprendibles (esenciales/opcionales/futuros), coste, pagable. |
| `AR.Training.Reminder` | Disparadores, throttle, memoria por NPC, publicación al Notification Center. |
| `AR.Training.Popup` | Vista (70-ui-shell). |
| `AR.Prof.State` | Estado de profesiones y huecos. |
| `AR.Prof.RecipeCache` | Recetas conocidas del jugador (SavedVariables por personaje). |
| `AR.Prof.RecipeDB` | DB estática (lazy por skillLine). |
| `AR.Prof.Planner` | Motor de ruta (RF-51-11). |
| `AR.Prof.ShoppingList` | Agregación y clasificación de materiales (RF-51-12). |
| `AR.Prof.GuideBridge` | Goals/condiciones y generación de tramos de guía desde el plan. |

### 6.2 Algoritmo del motor de ruta (prosa)

1. **Candidatas** por nivel *s*: recetas con `learnedat ≤ s`, disponibles (conocidas o adquiribles
   según fuente y facción; en modo autoencontrado se excluyen las de subasta).
2. **Probabilidad de subida** por color en *s*: naranja = 1; amarillo y verde según la fórmula
   clásica `(gris − s) / (gris − amarillo)` acotada a [0,1] (**supuesto**: Forever mantiene la fórmula
   de Classic; validar empíricamente); gris = 0.
3. **Coste por craft** = Σ reactivos × precio unitario (mínimo entre vendedor, subasta y valor de
   farmeo configurable) − valor de reventa opcional del producto.
4. **Coste esperado por punto** = coste por craft / probabilidad. Se elige por programación dinámica
   sobre *s* = actual…objetivo, añadiendo coste fijo de adquirir la receta la primera vez que se usa.
5. **Salida**: tramos `{desde, hasta, receta, crafts esperados, crafts pesimistas}`; los totales de
   la lista de compra usan crafts pesimistas (percentil configurable) para evitar quedarse corto.
6. **Replanificación** cuando cambia el nivel real, se aprende/compra una receta, o cambian precios
   significativamente (> 15 %).

### 6.3 Lista de compra

Agrega reactivos del plan → expande intermedios si el jugador elige "craftear intermedios" → resta
inventario y banco (80) → reparte por fuente: vendedor (NPC y coste exacto), subasta (precio y
cantidad; se muestra, no se compra), farmeo (guía de farmeo/ruta enlazada). Se muestra como panel
lateral de la guía activa y como goals `collect`/`buy` generados.

### 6.4 Guías de profesión como plantillas

Una guía de profesión declara: profesión, rango objetivo, entrenadores por facción/raza, puntos de
decisión (recolectar primero / sobre la marcha) y bloques fijos (quests de especialización, recetas de
vendedor). El motor inserta los tramos de crafting y de recolección resultantes del plan. La guía
estática manual sigue siendo posible (compatibilidad con autoría tipo Zygor).

### 6.5 Eventos WoW usados

`PLAYER_ENTERING_WORLD`, `PLAYER_LEVEL_UP`, `SKILL_LINES_CHANGED`, `TRADE_SKILL_SHOW`,
`TRADE_SKILL_CLOSE`, `TRADE_SKILL_LIST_UPDATE`, `TRADE_SKILL_DATA_SOURCE_CHANGED`,
`NEW_RECIPE_LEARNED`, `LEARNED_SPELL_IN_SKILL_LINE` (**supuesto**, verificar), `SPELLS_CHANGED`,
`TRAINER_SHOW`, `TRAINER_CLOSED`, `TRAINER_UPDATE`, `PET_STABLE_SHOW`, `ZONE_CHANGED_NEW_AREA`,
`PLAYER_MONEY`, `BAG_UPDATE_DELAYED`, `SPELL_DATA_LOAD_RESULT`, `ITEM_DATA_LOAD_RESULT`;
callback `EventRegistry "ProfessionsFrame.Show"` (usado por Zygor, `Profession.lua:420`).
**No** se usa `CONSOLE_MESSAGE` ni combat log.

### 6.6 Interfaces públicas (pseudo-firmas)

| Pseudo-firma | Descripción |
|---|---|
| `AR.Training:GetLearnable(level?) → {essential[], optional[], future[]}` | Resultado agrupado con coste. |
| `AR.Training:Exclude(spellID)` / `MarkLearned(spellID)` / `ResetExclusions()` | Gestión del usuario. |
| `AR.Training:FindNearestTrainer(kind) → npcRef` | `kind` = `class`, `pet`, `prof:<skillLine>`. |
| `AR.Prof:GetSkill(skillLineOrName) → {level, max, rankTier, spec}` | Estado. |
| `AR.Prof:HasFreeSlot() → bool` | Huecos de primarias. |
| `AR.Prof:KnowsRecipe(spellID) → bool, certain` | `certain=false` si solo hay respaldo heurístico. |
| `AR.Prof:Plan(skillLine, from, to, opts) → Plan` | `opts`: autoencontrado, intermedios, peso tiempo, percentil. |
| `AR.Prof:ShoppingList(plan) → lista<{itemID, need, have, source, unitPrice, npcRef}>` | Materiales. |
| `AR.Prof:CraftFromGoal(spellID, count)` | Solo desde click; ver P3. |
| Mensajes | `AR_SKILLS_LEARNABLE_CHANGED`, `AR_PROF_SKILL_CHANGED`, `AR_PROF_RECIPES_UPDATED`, `AR_PROF_PLAN_UPDATED`. |

## 7. Modelo de datos

### 7.1 Entrada de entrenamiento de clase

| Campo | Tipo | Oblig. | Descripción |
|---|---|---|---|
| `class` | token | sí | Por archivo/bloque. |
| `level` | número | sí | Nivel mínimo. |
| `spell` | número | sí | spellID del rango. |
| `cost` | número (cobre) | sí | Precio base sin descuentos. |
| `rank` | número | no | Rango del hechizo. |
| `requires` | número | no | spellID del rango previo. |
| `talent` | número | no | spellID del talento que habilita la línea (enlaza con SPEC-50). |
| `pet` | bool | no | Hechizo enseñado a la mascota. |
| `optional` | bool / condición DSL | no | Opcional (utilidad, rastreo…). |
| `faction` / `race` | lista | no | Restricción. |
| `trainerType` | enum | no | `class`, `pet`, `special` (p. ej. quest de clase). |

### 7.2 Entrenador (reutiliza NPC DB de 40/30)

| Campo | Tipo | Descripción |
|---|---|---|
| `npcID` | número | — |
| `kind` | enum | `class:<TOKEN>`, `pet`, `prof:<skillLine>`, `prof_vendor` |
| `faction` | `A`/`H`/`N` | — |
| `mapID`, `x`, `y` | número | Coordenadas 0–1. |
| `maxTier` | enum | Rango máximo que enseña (Aprendiz…Artesano). |

### 7.3 Receta (DB estática)

| Campo | Tipo | Oblig. | Descripción |
|---|---|---|---|
| `spell` | número | sí | spellID de la receta (clave). |
| `skillLine` | número | sí | 171, 164, 333… |
| `product` | {itemID, min, max} | no | Ausente si `type=enchant`. |
| `type` | enum | sí | `item` · `enchant` · `other`. |
| `reagents` | lista {itemID, qty} | sí | — |
| `tools` | lista itemID | no | Herramientas/foco requerido (fogata, yunque, forja). |
| `skill` | {learn, orange, yellow, green, gray} | sí | Umbrales de dificultad. |
| `source` | lista {kind, npcID?, cost?, itemID?, questID?, faction?, limited?} | sí | `trainer`, `vendor`, `drop`, `quest`, `reputation`, `discovery`. |
| `spec` | número | no | Especialización requerida. |

### 7.4 Material / fuente de precios

| Campo | Tipo | Descripción |
|---|---|---|
| `itemID` | número | — |
| `vendor` | lista {npcID, price, limited} | De la DB de vendedores. |
| `auction` | {price, updatedAt} | Proveído por 80. |
| `farm` | {guideId, nodeType, zones[]} | Enlace a guía/ruta de recolección. |
| `craftedBy` | spellID | Para expansión de intermedios. |

### 7.5 Recolección

| Campo | Tipo | Descripción |
|---|---|---|
| `nodeType` | enum | `herb`, `ore`, `skin`, `fish_zone` |
| `id` | número | objectID / criatura / mapID de pesca |
| `requiredSkill` | número | Habilidad mínima (verde/gris opcional). |
| `yields` | lista itemID | — |
| `zones` | lista {mapID, density, path?} | Rutas en bucle reutilizan formato `path` de 30-navigation. |

### 7.6 Persistencia

| Ámbito | Clave | Contenido |
|---|---|---|
| char | `prof.skills` | Estado de profesiones (cache para mostrar antes del primer evento). |
| char | `prof.recipes[skillLine][spell]` | Caché de recetas conocidas. |
| char | `training.excluded`, `training.learned` | Exclusiones / marcados. |
| profile | `training.reminders.*`, `prof.planner.*` | Opciones (disparadores, futuros, percentil, peso de tiempo, intermedios). |

## 8. Restricciones Forever y riesgos

| Riesgo / restricción | Impacto | Mitigación |
|---|---|---|
| `GetNumSkillLines`/`GetSkillLineInfo` no existen | Alto si se usara el modelo clásico | `GetProfessions` + `GetProfessionInfo` + `C_TradeSkillUI` (evidencia `Profession.lua:92-96,143-183`). Riding (762) y Forzar cerraduras (633) no salen de `GetProfessions`: **pregunta abierta** sobre cómo leerlos. |
| `IsSpellKnown`/`IsPlayerSpell` globales pueden desaparecer | Medio | `C_SpellBook.IsSpellKnown` con probe, global como fallback. |
| `C_TradeSkillUI.CraftRecipe` restringido o con requisito de hardware | Medio | Llamar solo desde click; degradar a "seleccionar receta". |
| Compra al entrenador (`BuyTrainerService`) / vendedor | Política | No se automatiza; solo resaltar. |
| DB de recetas de Zygor incompleta (sin umbrales, 820 fuentes `undefined`, Desuello/Herboristería vacías, `SpellToItem` vacío) | Alto para RF-51-10/11 | Pipeline de datos propio: semilla Classic Era + verificación en cliente Forever (recolector de `relativeDifficulty`/`numSkillUps` en modo dev). |
| Fórmula de probabilidad de subida no verificada en Forever | Medio | Parametrizable por receta; telemetría local opcional en modo dev. |
| Contenido Forever nuevo (recetas/zonas que no existían en vanilla) | Medio | Esquema extensible; marcar `source=unknown` y excluir del planner hasta tener datos. |
| Texto de chat como secret string | Bajo | No depender de texto; `issecretvalue` antes de cualquier parseo. |
| Precios AH inexistentes/obsoletos | Medio | Fallback a precio de vendedor ×k o "desconocido"; mostrar antigüedad del dato. |

## 9. Criterios de aceptación

1. Personaje nivel 12 de cualquier clase: el popup lista exactamente los hechizos esenciales no conocidos de niveles ≤ 12 con coste correcto; los opcionales solo si la opción está activa.
2. Excluir un hechizo lo elimina del popup y de las notificaciones hasta reiniciar exclusiones.
3. Acercarse a < 30 yd de un entrenador de la clase con hechizos pendientes muestra un toast una vez; no se repite hasta alejarse > 60 yd o pasar 15 min.
4. Aprender una profesión actualiza `AR.Prof:GetSkill` en ≤ 1 s sin abrir ninguna ventana.
5. Abrir la ventana de Alquimia registra todas las recetas conocidas con reactivos y dificultad; `knowsrecipe()` refleja `NEW_RECIPE_LEARNED` sin reabrir.
6. `Plan(Alquimia, 1, 300)` devuelve una ruta continua sin huecos, solo con recetas de la facción correcta; en modo autoencontrado no aparecen fuentes de subasta.
7. La lista de compra descuenta lo que hay en bolsas/banco y muestra el NPC vendedor más cercano para reactivos de vendedor.
8. La guía de Cocina+Pesca completa los pasos `skill Pesca,75` al alcanzar el nivel sin intervención.
9. Ninguna acción de compra, entrenamiento o creación ocurre sin un click del jugador.

## 10. Dependencias

| Spec | Relación |
|---|---|
| 10-core | Eventos, SavedVariables, `AR.Api` (probes de `C_SpellBook`, `C_TradeSkillUI`), localización, carga lazy. |
| 20-guide-engine | Goals de profesión, plantillas generadas, sugerencia de guías. |
| 21-parser | Verbos `skill`, `skillmax`, `learn`, `create`, `craft`, `trainer`, `learnspell`; condiciones `skill()`, `knowsrecipe()`, `selfmade()`, `canlearn()`. |
| 30-navigation | "Ir al entrenador/vendedor más cercano", rutas de recolección (`path`), distancia a NPC. |
| 40-quest-system | NPC DB (entrenadores, vendedores), cadenas de especialización. |
| 50-talent-advisor | Campo `talent` en entrenamiento de clase. |
| 70-ui-shell | Popup de habilidades, Notification Center, panel de lista de compra. |
| 80-inventory-gold-actionbar | Conteo de inventario/banco, precios de subasta, banderas de valoración (`Tradeskill_Status`). |

## 11. Estimación por requisito

| RF | Título | Talla | Días-persona |
|---|---|---|---|
| RF-51-01 | DB de entrenamiento | S | 1,5 |
| RF-51-02 | Cálculo de aprendibles | M | 2 |
| RF-51-03 | Detección de conocidos | S | 1 |
| RF-51-04 | Coste y dinero | S | 0,5 |
| RF-51-05 | Recordatorios | M | 2,5 |
| RF-51-06 | Ventana de habilidades | M | 3 |
| RF-51-07 | Integración de guías (entrenamiento) | S | 1 |
| RF-51-08 | Servicio de estado de profesiones | S | 1,5 |
| RF-51-09 | Caché de recetas conocidas | M | 2 |
| RF-51-10 | DB estática de recetas (esquema + pipeline) | L | 6 |
| RF-51-11 | Motor de ruta | L | 6 |
| RF-51-12 | Lista de compra | M | 3,5 |
| RF-51-13 | Guías de profesión (motor de plantillas) | L | 5 |
| RF-51-14 | Goals y condiciones de profesión | M | 2,5 |
| RF-51-15 | Crear desde la guía | S | 1,5 |
| RF-51-16 | Secundarias (PA, Cocina, Pesca) | M | 3 |
| RF-51-17 | Recolección (datos + rutas) | L | 5 |
| RF-51-18 | Especializaciones | S | 1,5 |
| RF-51-19 | Entrenadores de profesión | S | 1 |
| RF-51-20 | Sugerencia de guía y profesiones | S | 1 |
| **Total motor** | | | **≈51** |
| — | Contenido: datos de entrenamiento 9 clases (verificación Forever) + guías de 14 profesiones × 2 facciones | L | 15–20 (contenido) |

## 12. Preguntas abiertas

1. ¿Cómo se obtiene en Forever el nivel de Equitación y Forzar cerraduras (no devueltos por `GetProfessions`)? ¿Existe `C_SkillLine` o equivalente?
2. ¿Forever mantiene la fórmula clásica de probabilidad de subida por color y los umbrales de Classic Era?
3. ¿`C_TradeSkillUI.CraftRecipe` exige evento de hardware en Forever? ¿Se ofrece el botón "Crear" o solo "Seleccionar"?
4. ¿Fuente autorizada para datos de recetas, vendedores y nodos (wowhead Classic, datamining propio)? Licencia.
5. ¿Hay cambios Forever en costes de entrenador o nuevos hechizos/rangos respecto a Classic Era (la DB de Zygor incluye spellIDs ≥ 1 200 000, p. ej. `Skill_Training.lua:103,142`, señal de contenido nuevo)?
6. ¿Se soporta lista de compra multi-personaje (alts) en v1?
7. ¿El modo autoencontrado/hardcore es un requisito de producto para v1?
