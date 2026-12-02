-- AzerothRoute: the words of AzerothRoute's own identity ("the route") in the client's language.
-- The theme (Theme/House.lua, patched: WoW Forever night blue grounds, gold accent, Forever blue route) and the art
-- (Media/UI: emblem, logo, wordmark, watermark, band) come from tools/fork. Original AzerothRoute
-- code (GPL-3.0-only).

local ADDON, ns = ...
local L = ns.L
if not L then return end

local ES = {
	["Your route through Azeroth"] = "Tu camino por Azeroth",
	["Azeroth"] = "Azeroth",
	["AzerothRoute plans your route step by step: who to talk to, what to kill or collect, and where to go next."] =
		"AzerothRoute traza tu ruta paso a paso: con quién hablar, qué matar o conseguir y a dónde ir después.",
	["Based on Polestar by The Polestar authors"] = "Basado en Polestar, de los autores de Polestar",
	["Talent trees"] = "Árboles de talentos",
	["The plan puts %d of %d ranks here"] = "El plan pone %d de %d rangos aquí",
	["First point: pick %d"] = "Primer punto: punto %d del plan",
	["Not in this plan"] = "No está en este plan",
	["Learned: %d of %d"] = "Aprendido: %d de %d",
	["Pick %d of the plan, rank %d of %d"] = "Punto %d del plan, rango %d de %d",
	["(trimmed)"] = "(recortado)",
	["AzerothRoute plans your road through Azeroth: every quest, every flight and every step, in order, so you play instead of planning."] =
		"AzerothRoute traza tu camino por Azeroth: cada misión, cada vuelo y cada paso, en orden, para que juegues en vez de planificar.",
	["It is free and open source under the GPL-3.0."] = "Es gratis y de código abierto bajo la GPL-3.0.",
	["It is young, so expect the odd wrong step or waypoint. Send a report with /ar report and it gets fixed."] =
		"Es joven: puede haber algún paso o punto equivocado. Envía un informe con /ar report y se corrige.",
	["A new page in the menu: your XP per hour, the time to your next level and to 60 at your pace, and every level you played as a bar."] =
		"Una página nueva en el menú: tu XP por hora, el tiempo para tu siguiente nivel y para el 60 a tu ritmo, y cada nivel que jugaste como una barra.",
	["Rounded windows and buttons, a flat header, blue buttons and switches, and Continue guide at the foot of the menu, in the style of the Battle.net app."] =
		"Ventanas y botones redondeados, una cabecera plana, botones e interruptores azules, y Continuar guía al pie del menú, al estilo de la app de Battle.net.",
	["A new page in the menu: a loop of herb or ore spots for your Herbalism or Mining in the best zones, and the arrow takes you round it."] =
		"Una página nueva en el menú: un circuito de puntos de hierbas o vetas para tu Herboristería o Minería en las mejores zonas, y la flecha te lleva por él.",
	["Self-found, respected"] = "Autosuficiente, respetado",
	["Self-found characters no longer get auction house buys."] = "Los personajes autosuficientes ya no reciben compras de la casa de subastas.",
	["A card every 10 levels"] = "Una tarjeta cada 10 niveles",
	["At 20, 30, 40, 50 and 60: those ten levels' time, kills, quests and deaths, against your best character. At 60, your whole run."] =
		"En el 20, 30, 40, 50 y 60: el tiempo, enemigos, misiones y muertes de esos diez niveles, contra tu mejor personaje. En el 60, toda tu subida.",
	["Race your best character"] = "Compite con tu mejor personaje",
	["Leveling pace now compares every level with your fastest other character: a mark on the bar and how much faster or slower you were."] =
		"Ritmo de subida ahora compara cada nivel con tu otro personaje más rápido: una marca en la barra y cuánto más rápido o lento fuiste.",
	["Options window fix"] = "Arreglo de la ventana de Opciones",
	["Resizing the Options window no longer shows an error."] = "Cambiar el tamaño de la ventana de Opciones ya no muestra un error.",
	["WoW Forever's blue and gold"] = "El azul y dorado de WoW Forever",
	["The Azeroth colours now match WoW Forever: night blue grounds, gold, and Forever blue for quests and the route."] =
		"Los colores Azeroth ahora son los de WoW Forever: fondos azul noche, dorado y el azul de Forever para misiones y la ruta.",
	["Talent points, one click"] = "Puntos de talento, en un clic",
	["After a level-up a card names your plan's next talent: Apply talents spends the point without opening anything."] =
		"Al subir de nivel, una tarjeta muestra el siguiente talento de tu plan: Aplicar talentos gasta el punto sin abrir nada.",
	["Import your own talent plan"] = "Importa tu propio plan de talentos",
	["Paste an Icy Veins talent calculator link under Talents > Import a plan: it becomes a plan you can follow and apply, in the order of its points."] =
		"Pega un enlace del calculador de talentos de Icy Veins en Talentos > Importar un plan: se vuelve un plan que puedes seguir y aplicar, en el orden de sus puntos.",
	["Talent plans from Icy Veins"] = "Planes de talentos de Icy Veins",
	["Every spec's leveling build from Icy Veins' WoW Forever guides, one point a level from 10 to 60."] =
		"La build de subida de cada especialización de las guías de WoW Forever de Icy Veins, un punto por nivel del 10 al 60.",
	["Today's talent trees"] = "Los árboles de talentos actuales",
	["Talents Forever added or changed, like Shieldsworn or Boot Knife, are in the plans and the trees."] =
		"Los talentos que Forever agregó o cambió, como Shieldsworn o Boot Knife, están en los planes y en los árboles.",
	["The first AzerothRoute release"] = "La primera versión de AzerothRoute",
	["A new engine: leveling 1 to 60 for every race, class quests, professions, reputations, dungeons and rares."] =
		"Un motor nuevo: subida del 1 al 60 para cada raza, misiones de clase, profesiones, reputaciones, calabozos y raros.",
	["Your route, walked for you"] = "Tu ruta, trazada para ti",
	["The arrow takes real roads, the journey lists every flight and boat, and the map draws the way."] =
		"La flecha va por caminos reales, el trayecto lista cada vuelo y barco, y el mapa dibuja el camino.",
	["Talent plans"] = "Planes de talentos",
	["A plan for every spec, pick by pick, and Apply talents to spend your points in order."] =
		"Un plan para cada especialización, punto por punto, y Aplicar talentos para gastarlos en orden.",
	["A new look"] = "Un aspecto nuevo",
	["The Azeroth colours and the route mark, with every theme still in Options."] =
		"Los colores Azeroth y la marca de la ruta, con todos los temas aún en Opciones.",
	["Send it to the developer"] = "Envíalo al desarrollador",
	["1. Press Copy report, then Ctrl+C (Cmd+C on a Mac).\n2. Paste it where you talk with the AzerothRoute developer, with a short line about what went wrong."] =
		"1. Pulsa Copiar informe y luego Ctrl+C (Cmd+C en Mac).\n2. Pégalo donde hablas con el desarrollador de AzerothRoute, con una línea sobre qué salió mal.",
	["Write what went wrong and copy the report for the AzerothRoute developer."] = "Escribe qué salió mal y copia el informe para el desarrollador de AzerothRoute.",
	["report a problem with a step"] = "informar un problema con un paso",
	["This translation was made with AI."] = "Esta traducción se hizo con IA.",
	["Played to the end in tests, but not yet by players. If a step is wrong, press %s in the guide window and send a report with /ar report."] =
		"Se recorrió hasta el final en pruebas, pero todavía no la han probado jugadores. Si un paso está mal, pulsa %s en la ventana de la guía y envía un informe con /ar report.",
	-- Flight games (Games/Host.lua, Maps/Arcade.lua).
	["Play a game"] = "Jugar un juego",
	["Flight games"] = "Juegos en vuelo",
	["Offer a game on long flights"] = "Ofrecer un juego en vuelos largos",
	["On a flight with a minute or more to go, AzerothRoute asks if you want to play one of its light games while you wait: Rune Fall, Sky Patrol or Gem Bazaar. 10 seconds before you land, or in a fight, the game is paused and closed, and it goes on where it was. /ar arcade opens them any time."] =
		"En un vuelo de un minuto o más, AzerothRoute te pregunta si quieres jugar uno de sus juegos ligeros mientras esperas: Rune Fall, Sky Patrol o Gem Bazaar. 10 segundos antes de aterrizar, o en un combate, el juego se pausa y se cierra, y sigue donde quedó. /ar arcade los abre cuando quieras.",
	["Long flight ahead. Play while you wait?"] = "Vuelo largo por delante. ¿Juegas mientras esperas?",
	["Light games of AzerothRoute's own. Esc closes them, and they wait for you."] =
		"Juegos ligeros propios de AzerothRoute. Esc los cierra y te esperan donde quedaron.",
	["Your game is paused for the fight: type %s to go on."] = "Tu juego quedó en pausa por el combate: escribe %s para seguir.",
	["Your game is paused."] = "Tu juego quedó en pausa.",
	["Locked: landing in 10 seconds"] = "Bloqueado: aterrizaje en 10 segundos",
	["Landed. Your game is paused: type %s to go on."] = "Aterrizaste. Tu juego quedó en pausa: escribe %s para seguir.",
	["The games open after the fight."] = "Los juegos se abren después del combate.",
	["Score %d   Best %d"] = "Puntos %d   Récord %d",
	["Score %d"] = "Puntos %d",
	["P: pause   Esc: close"] = "P: pausa   Esc: cerrar",
	["Space to start"] = "Espacio para empezar",
	["Paused"] = "En pausa",
	["Space or P to go on"] = "Espacio o P para seguir",
	["Game over"] = "Fin del juego",
	["New best: %d"] = "¡Nuevo récord: %d!",
	["Space to play again"] = "Espacio para jugar otra vez",
	["Rune Fall"] = "Rune Fall",
	["Fit the falling runestones into full rows to dissolve them."] = "Encaja las runas que caen en filas completas para disolverlas.",
	["Arrows or WASD: move, turn (up), drop (down)   Space: slam"] = "Flechas o WASD: mover, girar (arriba), bajar (abajo)   Espacio: soltar",
	["Level %d"] = "Nivel %d",
	["Sky Patrol"] = "Sky Patrol",
	["Hold off the bats and harpies from your gryphon."] = "Detén a los murciélagos y arpías desde tu grifo.",
	["Arrows or A/D: fly   Space: throw"] = "Flechas o A/D: volar   Espacio: lanzar",
	["Wave %d"] = "Oleada %d",
	["Gem Bazaar"] = "Gem Bazaar",
	["Swap neighbouring gems to line up three or more. Reach the level's target before your moves run out."] =
		"Intercambia gemas vecinas para alinear tres o más. Alcanza el objetivo del nivel antes de quedarte sin movimientos.",
	["Click two gems, or arrows or WASD and Space: pick, then an arrow swaps"] =
		"Haz clic en dos gemas, o flechas o WASD y Espacio: elige, y una flecha intercambia",
	["Level %d   Target %d   Moves %d"] = "Nivel %d   Objetivo %d   Movimientos %d",
	["Cascade x%d"] = "¡Cascada x%d!",
	["No moves: new gems"] = "Sin jugadas: gemas nuevas",
	["Sound on"] = "Sonido activado",
	["Sound off"] = "Sonido desactivado",
	-- The perf probe (Core/Perf.lua).
	["/ar perf: on, off, login, report or reset"] = "/ar perf: on, off, login, report o reset",
	["The perf probe starts at your next login or /reload and times the login too. Then type /ar perf report."] =
		"La sonda de rendimiento arranca en tu próximo inicio de sesión o /reload y mide también la entrada. Luego escribe /ar perf report.",
	["AzerothRoute perf report"] = "Informe de rendimiento de AzerothRoute",
	["Find what makes your game stutter: times AzerothRoute's own work (on, off, report, reset)"] =
		"Encuentra qué hace que tu juego se trabe: mide el trabajo propio de AzerothRoute (on, off, report, reset)",
	["Perf probe off. What it measured stays in /ar report until you reload."] =
		"Sonda de rendimiento apagada. Lo que midió queda en /ar report hasta que recargues.",
	["Perf probe on: AzerothRoute now times its own work. Play as usual, then type /ar report and paste it."] =
		"Sonda de rendimiento encendida: AzerothRoute ahora mide su propio trabajo. Juega como siempre, luego escribe /ar report y pégalo.",
	["Perf probe: measurements cleared."] = "Sonda de rendimiento: mediciones borradas.",
	["The perf probe has not run yet: type /ar perf to start it."] =
		"La sonda de rendimiento todavía no se ha encendido: escribe /ar perf para empezar.",
	["The perf probe needs debugprofilestop, which this client does not have."] =
		"La sonda de rendimiento necesita debugprofilestop, y este cliente no lo tiene.",
	-- AzerothRoute's skins (Theme/SkinClassic.lua, Theme/SkinMarble.lua).
	["Classic"] = "Clásico",
	["The game's own red buttons, gold-trimmed dialog frames and gold titles on dark grounds."] =
		"Los botones rojos del juego, marcos de diálogo con borde dorado y títulos dorados sobre fondos oscuros.",
	["Marble"] = "Mármol",
	["White marble with beige veins and gold threads, gold trim and dark ink."] =
		"Mármol blanco con vetas beige e hilos dorados, bordes dorados y tinta oscura.",
	-- World objects that glow (QoL/ObjectGlow.lua and its settings).
	["World objects"] = "Objetos del mundo",
	["Quest item loot sparkles"] = "Destellos de botín en objetos de misión",
	["Keeps the classic golden loot sparkles on quest objects on the ground, even when a graphics preset tries to turn them off. Sets the game's loot sparkle CVar on and disables object outlines while active, and turns sparkles back off (restoring your outline setting) when disabled. Turning it off may need a game restart to clear cached sparkles."] =
		"Mantiene los destellos dorados clásicos de botín en los objetos de misión del suelo, incluso si un preajuste gráfico intenta desactivarlos. Activa la CVar de destellos de botín y desactiva el contorno de objetos mientras está activo, y los vuelve a desactivar (restaurando tu ajuste de contorno) al apagarlo. Al desactivarlo puede ser necesario reiniciar el juego para quitar los destellos en caché.",
	["Make world objects glow"] = "Hacer brillar objetos del mundo",
	["When you face an object a quest still needs, or a herb or ore vein, near you, it glows with an icon and its name. The game only tells addons about the nearest object in front of you, so that one glows. AzerothRoute turns on the game's interact targeting for objects while this is on and puts your own settings back when you turn it off."] =
		"Cuando miras un objeto cercano que una misión todavía necesita, o una hierba o veta de mineral, brilla con un ícono y su nombre. El juego solo informa a los addons del objeto más cercano frente a ti, así que ese es el que brilla. Mientras esto está activo, AzerothRoute activa la selección de interacción del juego para objetos y devuelve tus ajustes al desactivarlo.",
	["Quest objects"] = "Objetos de misión",
	["Objects an open quest still needs glow gold, with the quest and your progress under them."] =
		"Los objetos que una misión abierta todavía necesita brillan dorados, con la misión y tu progreso debajo.",
	["Herbs and ore"] = "Hierbas y minerales",
	["Herbs glow green and ore veins copper."] = "Las hierbas brillan en verde y las vetas de mineral en cobre.",
	["Detection range"] = "Distancia de detección",
	["How far away an object can be for the game to pick it."] = "Qué tan lejos puede estar un objeto para que el juego lo detecte.",
	["Herb"] = "Hierba",
	["Ore"] = "Mineral",
	["Terminal"] = "Terminal",
	["A neon code terminal: phosphor green text on black under scanlines, cyan edges and HUD corners."] =
		"Una terminal de código de neón: texto verde fósforo sobre negro con líneas de escaneo, bordes cian y esquinas de HUD.",
}

-- Unit frames (UI/UnitFrameSkin.lua, UI/UnitFrames.lua, UI/Looks/UnitFrames.lua)
-- and Target cards across all supported non-English locales.
local LOCALES = {
	es = {
		["Target cards"] = "Tarjetas de objetivo",
		["Unit frames"] = "Marcos de unidad",
		["Frames"] = "Marcos",
		["Colours"] = "Colores",
		["Enable frames"] = "Activar marcos",
		["Frame style"] = "Estilo de marco",
		["Look"] = "Aspecto",
		["Health"] = "Salud",
		["Class colours"] = "Colores de clase",
		["Reaction"] = "Reacción",
		["Power"] = "Poder",
		["Cast bars"] = "Barras de lanzamiento",
		["Main frames"] = "Marcos principales",
		["Your player, target, pet, target of target and focus frames."] =
			"Tus marcos de jugador, objetivo, mascota, objetivo del objetivo y foco.",
		["Party frames"] = "Marcos de grupo",
		["Custom frames for your party members."] = "Marcos personalizados para los miembros de tu grupo.",
		["Boss frames"] = "Marcos de jefe",
		["Custom frames for boss encounters."] = "Marcos personalizados para encuentros de jefe.",
		["Raid frames"] = "Marcos de banda",
		["Custom frames for your raid group."] = "Marcos personalizados para tu grupo de banda.",
		["Low-health tint"] = "Tinte de salud baja",
		["Only my debuffs"] = "Solo mis perjuicios",
		["Player buffs"] = "Beneficios del jugador",
		["Player debuffs"] = "Perjuicios del jugador",
		["Combat buffs"] = "Beneficios de combate",
		["Target DoTs"] = "DoTs del objetivo",
		["Missing buffs"] = "Beneficios faltantes",
		["Player cast bar"] = "Barra de lanzamiento del jugador",
		["Replaces the default player spell cast and channel bar."] =
			"Reemplaza la barra predeterminada de lanzamiento y canalización de hechizos del jugador.",
		["Pet frame"] = "Marco de mascota",
		["Show the custom pet frame when Main frames is enabled."] =
			"Muestra el marco personalizado de mascota cuando los marcos principales están activos.",
		["Target of Target"] = "Objetivo del objetivo",
		["Show the Target of Target frame when Main frames is enabled."] =
			"Muestra el marco del objetivo del objetivo cuando los marcos principales están activos.",
		["Focus frame"] = "Marco de foco",
		["Show the custom focus frame when Main frames is enabled."] =
			"Muestra el marco personalizado de foco cuando los marcos principales están activos.",
		["Forever"] = "Forever",
		["Clean circular portrait with level badge, dark nameplate and satin health bar."] =
			"Retrato circular limpio con insignia de nivel, placa de nombre oscura y barra de salud satinada.",
		["Modern"] = "Moderno",
		["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] =
			"Marco moderno estilizado con nombre superpuesto, retrato solapado y barra de poder delgada.",
		["Addon"] = "Addon",
		["Compact flat bars without a portrait for maximum clarity."] =
			"Barras planas compactas sin retrato para máxima claridad.",
		["Target buffs & debuffs"] = "Bufos y debufos del objetivo",
		["Show buffs and debuffs beneath the target frame."] =
			"Muestra los beneficios y perjuicios debajo del marco del objetivo.",
		["Full player names"] = "Nombres completos de jugador",
		["Show surnames alongside character names on unit frames."] =
			"Muestra los apellidos junto al nombre del personaje en los marcos de unidad.",
		["Simple pet frame"] = "Marco de mascota simple",
		["Use a compact portrait-less bar for your pet."] =
			"Usa una barra compacta sin retrato para tu mascota.",
		["Simple Target of Target"] = "Objetivo del objetivo simple",
		["Use a compact portrait-less bar for Target of Target."] =
			"Usa una barra compacta sin retrato para el objetivo del objetivo.",
		["Frame scale"] = "Escala de marcos",
		["Scale of the custom unit frames."] = "Escala de los marcos de unidad personalizados.",
		["Health text"] = "Texto de salud",
		["Percentage"] = "Porcentaje",
		["Numeric value"] = "Valor numérico",
		["Both"] = "Ambos",
		["None"] = "Ninguno",
		["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] =
			"Elige cómo se muestra la salud en los marcos de unidad: porcentaje, valor numérico, ambos u oculto.",
		["Move unit frames"] = "Mover marcos de unidad",
		["Default health"] = "Salud predeterminada",
		["Tapped / Offline"] = "Reclamado / Desconectado",
		["Hostile"] = "Hostil",
		["Neutral"] = "Neutral",
		["Friendly"] = "Amistoso",
		["Mana"] = "Maná",
		["Rage"] = "Ira",
		["Energy"] = "Energía",
		["Focus"] = "Enfoque",
		["Cast bar"] = "Barra de lanzamiento",
		["Channel bar"] = "Barra de canalización",
		["Right-click to reset this colour to its default."] =
			"Haz clic derecho para restablecer este color a su valor predeterminado.",
		["Reset all colours"] = "Restablecer todos los colores",
		["Reset every unit frame colour back to the default palette."] =
			"Restablece cada color de los marcos de unidad a la paleta predeterminada.",
		["Target"] = "Objetivo",
		["Sample Channel"] = "Canalización de ejemplo",
		["Sample Cast"] = "Lanzamiento de ejemplo",
		["Offline"] = "Desconectado",
		["Dead"] = "Muerto",
		["Ghost"] = "Fantasma",
		["Player frame"] = "Marco del jugador",
		["Target frame"] = "Marco del objetivo",
		["Target of Target frame"] = "Marco de objetivo del objetivo",
		["Warrior"] = "Guerrero",
		["Paladin"] = "Paladín",
		["Hunter"] = "Cazador",
		["Rogue"] = "Pícaro",
		["Priest"] = "Sacerdote",
		["Shaman"] = "Chamán",
		["Mage"] = "Mago",
		["Warlock"] = "Brujo",
		["Druid"] = "Druida",
	},
	deDE = {
		["Target cards"] = "Zielkarten",
		["Unit frames"] = "Einheitenfenster",
		["Frames"] = "Fenster",
		["Colours"] = "Farben",
		["Enable frames"] = "Fenster aktivieren",
		["Frame style"] = "Fensterstil",
		["Look"] = "Aussehen",
		["Health"] = "Gesundheit",
		["Class colours"] = "Klassenfarben",
		["Reaction"] = "Reaktion",
		["Power"] = "Ressource",
		["Cast bars"] = "Zauberleisten",
		["Main frames"] = "Hauptfenster",
		["Your player, target, pet, target of target and focus frames."] =
			"Deine Fenster für Spieler, Ziel, Begleiter, Ziel des Ziels und Fokus.",
		["Party frames"] = "Gruppenfenster",
		["Custom frames for your party members."] = "Eigene Fenster für deine Gruppenmitglieder.",
		["Boss frames"] = "Bossfenster",
		["Custom frames for boss encounters."] = "Eigene Fenster für Bosskämpfe.",
		["Raid frames"] = "Schlachtzugsfenster",
		["Custom frames for your raid group."] = "Eigene Fenster für deine Schlachtzugsgruppe.",
		["Low-health tint"] = "Färbung bei wenig Leben",
		["Only my debuffs"] = "Nur meine Schwächungszauber",
		["Player buffs"] = "Spieler-Stärkungszauber",
		["Player debuffs"] = "Spieler-Schwächungszauber",
		["Combat buffs"] = "Kampf-Stärkungszauber",
		["Target DoTs"] = "Ziel-DoTs",
		["Missing buffs"] = "Fehlende Stärkungszauber",
		["Player cast bar"] = "Spieler-Zauberleiste",
		["Replaces the default player spell cast and channel bar."] =
			"Ersetzt die standardmäßige Zauber- und Kanalisierungsleiste des Spielers.",
		["Pet frame"] = "Begleiterfenster",
		["Show the custom pet frame when Main frames is enabled."] =
			"Zeigt das eigene Begleiterfenster an, wenn Hauptfenster aktiviert sind.",
		["Target of Target"] = "Ziel des Ziels",
		["Show the Target of Target frame when Main frames is enabled."] =
			"Zeigt das Ziel-des-Ziels-Fenster an, wenn Hauptfenster aktiviert sind.",
		["Focus frame"] = "Fokusfenster",
		["Show the custom focus frame when Main frames is enabled."] =
			"Zeigt das eigene Fokusfenster an, wenn Hauptfenster aktiviert sind.",
		["Forever"] = "Forever",
		["Clean circular portrait with level badge, dark nameplate and satin health bar."] =
			"Klares rundes Porträt mit Stufenplakette, dunklem Namensfeld und satinierter Gesundheitsleiste.",
		["Modern"] = "Modern",
		["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] =
			"Schlankes modernes Fenster mit eingeblendetem Namen, überlappendem Porträt und schmaler Ressourcenleiste.",
		["Addon"] = "Addon",
		["Compact flat bars without a portrait for maximum clarity."] =
			"Kompakte flache Leisten ohne Porträt für maximale Übersicht.",
		["Target buffs & debuffs"] = "Ziel-Stärkungs- & Schwächungszauber",
		["Show buffs and debuffs beneath the target frame."] =
			"Zeigt Stärkungs- und Schwächungszauber unter dem Zielfenster an.",
		["Full player names"] = "Vollständige Spielernamen",
		["Show surnames alongside character names on unit frames."] =
			"Zeigt Nachnamen zusammen mit Charakternamen in Einheitenfenstern an.",
		["Simple pet frame"] = "Einfaches Begleiterfenster",
		["Use a compact portrait-less bar for your pet."] =
			"Verwendet eine kompakte Leiste ohne Porträt für deinen Begleiter.",
		["Simple Target of Target"] = "Einfaches Ziel des Ziels",
		["Use a compact portrait-less bar for Target of Target."] =
			"Verwendet eine kompakte Leiste ohne Porträt für das Ziel des Ziels.",
		["Frame scale"] = "Fensterskalierung",
		["Scale of the custom unit frames."] = "Skalierung der eigenen Einheitenfenster.",
		["Health text"] = "Gesundheitstext",
		["Percentage"] = "Prozentwert",
		["Numeric value"] = "Numerischer Wert",
		["Both"] = "Beides",
		["None"] = "Keiner",
		["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] =
			"Wählt aus, wie Gesundheit auf Einheitenfenstern angezeigt wird: Prozentwert, numerischer Wert, beides oder ausgeblendet.",
		["Move unit frames"] = "Einheitenfenster verschieben",
		["Default health"] = "Standardgesundheit",
		["Tapped / Offline"] = "Markiert / Offline",
		["Hostile"] = "Feindlich",
		["Neutral"] = "Neutral",
		["Friendly"] = "Freundlich",
		["Mana"] = "Mana",
		["Rage"] = "Wut",
		["Energy"] = "Energie",
		["Focus"] = "Fokus",
		["Cast bar"] = "Zauberleiste",
		["Channel bar"] = "Kanalisierungsleiste",
		["Right-click to reset this colour to its default."] =
			"Rechtsklick, um diese Farbe auf den Standard zurückzusetzen.",
		["Reset all colours"] = "Alle Farben zurücksetzen",
		["Reset every unit frame colour back to the default palette."] =
			"Setzt jede Farbe der Einheitenfenster auf die Standardpalette zurück.",
		["Target"] = "Ziel",
		["Sample Channel"] = "Beispiel-Kanalisierung",
		["Sample Cast"] = "Beispiel-Zauber",
		["Offline"] = "Offline",
		["Dead"] = "Tot",
		["Ghost"] = "Geist",
		["Player frame"] = "Spielerfenster",
		["Target frame"] = "Zielfenster",
		["Target of Target frame"] = "Ziel-des-Ziels-Fenster",
		["Warrior"] = "Krieger",
		["Paladin"] = "Paladin",
		["Hunter"] = "Jäger",
		["Rogue"] = "Schurke",
		["Priest"] = "Priester",
		["Shaman"] = "Schamane",
		["Mage"] = "Magier",
		["Warlock"] = "Hexenmeister",
		["Druid"] = "Druide",
	},
	frFR = {
		["Target cards"] = "Cartes de cible",
		["Unit frames"] = "Cadres d'unité",
		["Frames"] = "Cadres",
		["Colours"] = "Couleurs",
		["Enable frames"] = "Activer les cadres",
		["Frame style"] = "Style de cadre",
		["Look"] = "Apparence",
		["Health"] = "Vie",
		["Class colours"] = "Couleurs de classe",
		["Reaction"] = "Réaction",
		["Power"] = "Ressource",
		["Cast bars"] = "Barres d'incantation",
		["Main frames"] = "Cadres principaux",
		["Your player, target, pet, target of target and focus frames."] =
			"Vos cadres de joueur, cible, familier, cible de la cible et focalisation.",
		["Party frames"] = "Cadres de groupe",
		["Custom frames for your party members."] = "Cadres personnalisés pour les membres de votre groupe.",
		["Boss frames"] = "Cadres de boss",
		["Custom frames for boss encounters."] = "Cadres personnalisés pour les rencontres de boss.",
		["Raid frames"] = "Cadres de raid",
		["Custom frames for your raid group."] = "Cadres personnalisés pour votre groupe de raid.",
		["Low-health tint"] = "Teinte vie faible",
		["Only my debuffs"] = "Uniquement mes affaiblissements",
		["Player buffs"] = "Améliorations du joueur",
		["Player debuffs"] = "Affaiblissements du joueur",
		["Combat buffs"] = "Améliorations de combat",
		["Target DoTs"] = "DoTs de la cible",
		["Missing buffs"] = "Améliorations manquantes",
		["Player cast bar"] = "Barre d'incantation du joueur",
		["Replaces the default player spell cast and channel bar."] =
			"Remplace la barre d'incantation et de canalisation par défaut du joueur.",
		["Pet frame"] = "Cadre du familier",
		["Show the custom pet frame when Main frames is enabled."] =
			"Affiche le cadre personnalisé du familier lorsque les cadres principaux sont activés.",
		["Target of Target"] = "Cible de la cible",
		["Show the Target of Target frame when Main frames is enabled."] =
			"Affiche le cadre de la cible de la cible lorsque les cadres principaux sont activés.",
		["Focus frame"] = "Cadre de focalisation",
		["Show the custom focus frame when Main frames is enabled."] =
			"Affiche le cadre de focalisation personnalisé lorsque les cadres principaux sont activés.",
		["Forever"] = "Forever",
		["Clean circular portrait with level badge, dark nameplate and satin health bar."] =
			"Portrait circulaire épuré avec badge de niveau, plaque de nom sombre et barre de vie satinée.",
		["Modern"] = "Moderne",
		["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] =
			"Cadre moderne épuré avec nom superposé, portrait chevauchant et fine barre de ressource.",
		["Addon"] = "Addon",
		["Compact flat bars without a portrait for maximum clarity."] =
			"Barres plates compactes sans portrait pour une lisibilité maximale.",
		["Target buffs & debuffs"] = "Améliorations et affaiblissements de la cible",
		["Show buffs and debuffs beneath the target frame."] =
			"Affiche les améliorations et affaiblissements sous le cadre de la cible.",
		["Full player names"] = "Noms complets des joueurs",
		["Show surnames alongside character names on unit frames."] =
			"Affiche les noms de famille avec les noms de personnage sur les cadres d'unité.",
		["Simple pet frame"] = "Cadre du familier simple",
		["Use a compact portrait-less bar for your pet."] =
			"Utilise une barre compacte sans portrait pour votre familier.",
		["Simple Target of Target"] = "Cible de la cible simple",
		["Use a compact portrait-less bar for Target of Target."] =
			"Utilise une barre compacte sans portrait pour la cible de la cible.",
		["Frame scale"] = "Échelle des cadres",
		["Scale of the custom unit frames."] = "Échelle des cadres d'unité personnalisés.",
		["Health text"] = "Texte de vie",
		["Percentage"] = "Pourcentage",
		["Numeric value"] = "Valeur numérique",
		["Both"] = "Les deux",
		["None"] = "Aucun",
		["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] =
			"Choisissez comment la vie s'affiche sur les cadres d'unité : pourcentage, valeur numérique, les deux ou masqué.",
		["Move unit frames"] = "Déplacer les cadres d'unité",
		["Default health"] = "Vie par défaut",
		["Tapped / Offline"] = "Engagé / Hors ligne",
		["Hostile"] = "Hostile",
		["Neutral"] = "Neutre",
		["Friendly"] = "Amical",
		["Mana"] = "Mana",
		["Rage"] = "Rage",
		["Energy"] = "Énergie",
		["Focus"] = "Focalisation",
		["Cast bar"] = "Barre d'incantation",
		["Channel bar"] = "Barre de canalisation",
		["Right-click to reset this colour to its default."] =
			"Clic droit pour réinitialiser cette couleur par défaut.",
		["Reset all colours"] = "Réinitialiser toutes les couleurs",
		["Reset every unit frame colour back to the default palette."] =
			"Réinitialise toutes les couleurs des cadres d'unité vers la palette par défaut.",
		["Target"] = "Cible",
		["Sample Channel"] = "Canalisation exemple",
		["Sample Cast"] = "Incantation exemple",
		["Offline"] = "Hors ligne",
		["Dead"] = "Mort",
		["Ghost"] = "Fantôme",
		["Player frame"] = "Cadre du joueur",
		["Target frame"] = "Cadre de la cible",
		["Target of Target frame"] = "Cadre de cible de la cible",
		["Warrior"] = "Guerrier",
		["Paladin"] = "Paladin",
		["Hunter"] = "Chasseur",
		["Rogue"] = "Voleur",
		["Priest"] = "Prêtre",
		["Shaman"] = "Chaman",
		["Mage"] = "Mage",
		["Warlock"] = "Démoniste",
		["Druid"] = "Druide",
	},
	ptBR = {
		["Target cards"] = "Cartões de alvo",
		["Unit frames"] = "Quadros de unidade",
		["Frames"] = "Quadros",
		["Colours"] = "Cores",
		["Enable frames"] = "Ativar quadros",
		["Frame style"] = "Estilo do quadro",
		["Look"] = "Aparência",
		["Health"] = "Vida",
		["Class colours"] = "Cores de classe",
		["Reaction"] = "Reação",
		["Power"] = "Poder",
		["Cast bars"] = "Barras de lançamento",
		["Main frames"] = "Quadros principais",
		["Your player, target, pet, target of target and focus frames."] =
			"Seus quadros de jogador, alvo, ajudante, alvo do alvo e foco.",
		["Party frames"] = "Quadros de grupo",
		["Custom frames for your party members."] = "Quadros personalizados para os membros do grupo.",
		["Boss frames"] = "Quadros de chefe",
		["Custom frames for boss encounters."] = "Quadros personalizados para encontros de chefe.",
		["Raid frames"] = "Quadros de raide",
		["Custom frames for your raid group."] = "Quadros personalizados para o seu grupo de raide.",
		["Low-health tint"] = "Tom de vida baixa",
		["Only my debuffs"] = "Apenas meus efeitos negativos",
		["Player buffs"] = "Benefícios do jogador",
		["Player debuffs"] = "Penalidades do jogador",
		["Combat buffs"] = "Benefícios de combate",
		["Target DoTs"] = "DoTs do alvo",
		["Missing buffs"] = "Benefícios ausentes",
		["Player cast bar"] = "Barra de lançamento do jogador",
		["Replaces the default player spell cast and channel bar."] =
			"Substitui a barra padrão de lançamento e canalização do jogador.",
		["Pet frame"] = "Quadro do ajudante",
		["Show the custom pet frame when Main frames is enabled."] =
			"Mostra o quadro personalizado do ajudante quando os quadros principais estão ativos.",
		["Target of Target"] = "Alvo do alvo",
		["Show the Target of Target frame when Main frames is enabled."] =
			"Mostra o quadro de alvo do alvo quando os quadros principais estão ativos.",
		["Focus frame"] = "Quadro de foco",
		["Show the custom focus frame when Main frames is enabled."] =
			"Mostra o quadro personalizado de foco quando os quadros principais estão ativos.",
		["Forever"] = "Forever",
		["Clean circular portrait with level badge, dark nameplate and satin health bar."] =
			"Retrato circular limpo com selo de nível, placa de nome escura e barra de vida acetinada.",
		["Modern"] = "Moderno",
		["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] =
			"Quadro moderno elegante com nome sobreposto, retrato encaixado e barra de poder fina.",
		["Addon"] = "Addon",
		["Compact flat bars without a portrait for maximum clarity."] =
			"Barras planas compactas sem retrato para máxima clareza.",
		["Target buffs & debuffs"] = "Bônus e penalidades do alvo",
		["Show buffs and debuffs beneath the target frame."] =
			"Mostra bônus e penalidades abaixo do quadro do alvo.",
		["Full player names"] = "Nomes completos de jogador",
		["Show surnames alongside character names on unit frames."] =
			"Mostra sobrenomes junto aos nomes dos personagens nos quadros de unidade.",
		["Simple pet frame"] = "Quadro de ajudante simples",
		["Use a compact portrait-less bar for your pet."] =
			"Usa uma barra compacta sem retrato para seu ajudante.",
		["Simple Target of Target"] = "Alvo do alvo simples",
		["Use a compact portrait-less bar for Target of Target."] =
			"Usa uma barra compacta sem retrato para o alvo do alvo.",
		["Frame scale"] = "Escala dos quadros",
		["Scale of the custom unit frames."] = "Escala dos quadros de unidade personalizados.",
		["Health text"] = "Texto de vida",
		["Percentage"] = "Porcentagem",
		["Numeric value"] = "Valor numérico",
		["Both"] = "Ambos",
		["None"] = "Nenhum",
		["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] =
			"Escolha como a vida é exibida nos quadros de unidade: porcentagem, valor numérico, ambos ou oculto.",
		["Move unit frames"] = "Mover quadros de unidade",
		["Default health"] = "Vida padrão",
		["Tapped / Offline"] = "Marcado / Desconectado",
		["Hostile"] = "Hostil",
		["Neutral"] = "Neutro",
		["Friendly"] = "Amigável",
		["Mana"] = "Mana",
		["Rage"] = "Raiva",
		["Energy"] = "Energia",
		["Focus"] = "Foco",
		["Cast bar"] = "Barra de lançamento",
		["Channel bar"] = "Barra de canalização",
		["Right-click to reset this colour to its default."] =
			"Clique com o botão direito para restaurar a cor padrão.",
		["Reset all colours"] = "Redefinir todas as cores",
		["Reset every unit frame colour back to the default palette."] =
			"Redefine todas as cores dos quadros de unidade para a paleta padrão.",
		["Target"] = "Alvo",
		["Sample Channel"] = "Canalização de exemplo",
		["Sample Cast"] = "Lançamento de exemplo",
		["Offline"] = "Desconectado",
		["Dead"] = "Morto",
		["Ghost"] = "Fantasma",
		["Player frame"] = "Quadro do jogador",
		["Target frame"] = "Quadro do alvo",
		["Target of Target frame"] = "Quadro de alvo do alvo",
		["Warrior"] = "Guerreiro",
		["Paladin"] = "Paladino",
		["Hunter"] = "Caçador",
		["Rogue"] = "Ladino",
		["Priest"] = "Sacerdote",
		["Shaman"] = "Xamã",
		["Mage"] = "Mago",
		["Warlock"] = "Bruxo",
		["Druid"] = "Druida",
	},
	ruRU = {
		["Target cards"] = "Карточки целей",
		["Unit frames"] = "Рамки юнитов",
		["Frames"] = "Рамки",
		["Colours"] = "Цвета",
		["Enable frames"] = "Включить рамки",
		["Frame style"] = "Стиль рамок",
		["Look"] = "Внешний вид",
		["Health"] = "Здоровье",
		["Class colours"] = "Цвета классов",
		["Reaction"] = "Отношение",
		["Power"] = "Ресурс",
		["Cast bars"] = "Полосы заклинаний",
		["Main frames"] = "Основные рамки",
		["Your player, target, pet, target of target and focus frames."] =
			"Рамки игрока, цели, питомца, цели цели и фокуса.",
		["Party frames"] = "Рамки группы",
		["Custom frames for your party members."] = "Особые рамки для участников вашей группы.",
		["Boss frames"] = "Рамки боссов",
		["Custom frames for boss encounters."] = "Особые рамки для сражений с боссами.",
		["Raid frames"] = "Рамки рейда",
		["Custom frames for your raid group."] = "Особые рамки для вашей рейдовой группы.",
		["Low-health tint"] = "Оттенок низкого здоровья",
		["Only my debuffs"] = "Только мои отрицательные эффекты",
		["Player buffs"] = "Баффы игрока",
		["Player debuffs"] = "Дебаффы игрока",
		["Combat buffs"] = "Боевые баффы",
		["Target DoTs"] = "ДоТы на цели",
		["Missing buffs"] = "Отсутствующие баффы",
		["Player cast bar"] = "Полоса заклинаний игрока",
		["Replaces the default player spell cast and channel bar."] =
			"Заменяет стандартную полосу применения и поддержания заклинаний игрока.",
		["Pet frame"] = "Рамка питомца",
		["Show the custom pet frame when Main frames is enabled."] =
			"Показывать особую рамку питомца при включении основных рамок.",
		["Target of Target"] = "Цель цели",
		["Show the Target of Target frame when Main frames is enabled."] =
			"Показывать рамку цели цели при включении основных рамок.",
		["Focus frame"] = "Рамка фокуса",
		["Show the custom focus frame when Main frames is enabled."] =
			"Показывать особую рамку фокуса при включении основных рамок.",
		["Forever"] = "Forever",
		["Clean circular portrait with level badge, dark nameplate and satin health bar."] =
			"Аккуратный круглый портрет со значком уровня, тёмной табличкой имени и гладкой полосой здоровья.",
		["Modern"] = "Современный",
		["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] =
			"Современная рамка с наложенным именем, перекрывающим портретом и тонкой полосой ресурса.",
		["Addon"] = "Addon",
		["Compact flat bars without a portrait for maximum clarity."] =
			"Компактные плоские полосы без портрета для максимальной чёткости.",
		["Target buffs & debuffs"] = "Баффы и дебаффы цели",
		["Show buffs and debuffs beneath the target frame."] =
			"Показывает баффы и дебаффы под рамкой цели.",
		["Full player names"] = "Полные имена игроков",
		["Show surnames alongside character names on unit frames."] =
			"Показывать фамилии вместе с именами персонажей на рамках юнитов.",
		["Simple pet frame"] = "Простая рамка питомца",
		["Use a compact portrait-less bar for your pet."] =
			"Использовать компактную полосу без портрета для питомца.",
		["Simple Target of Target"] = "Простая цель цели",
		["Use a compact portrait-less bar for Target of Target."] =
			"Использовать компактную полосу без портрета для цели цели.",
		["Frame scale"] = "Масштаб рамок",
		["Scale of the custom unit frames."] = "Масштаб особых рамок юнитов.",
		["Health text"] = "Текст здоровья",
		["Percentage"] = "Проценты",
		["Numeric value"] = "Числовое значение",
		["Both"] = "Оба значения",
		["None"] = "Нет",
		["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] =
			"Выберите формат отображения здоровья на рамках юнитов: проценты, числовое значение, оба значения или скрыть.",
		["Move unit frames"] = "Переместить рамки юнитов",
		["Default health"] = "Здоровье по умолчанию",
		["Tapped / Offline"] = "Занята / Не в сети",
		["Hostile"] = "Враждебная",
		["Neutral"] = "Нейтральная",
		["Friendly"] = "Дружелюбная",
		["Mana"] = "Мана",
		["Rage"] = "Ярость",
		["Energy"] = "Энергия",
		["Focus"] = "Фокус",
		["Cast bar"] = "Полоса заклинания",
		["Channel bar"] = "Полоса поддержания",
		["Right-click to reset this colour to its default."] =
			"ПКМ, чтобы сбросить этот цвет к значению по умолчанию.",
		["Reset all colours"] = "Сбросить все цвета",
		["Reset every unit frame colour back to the default palette."] =
			"Сбрасывает все цвета рамок юнитов к стандартной палитре.",
		["Target"] = "Цель",
		["Sample Channel"] = "Пример поддержания",
		["Sample Cast"] = "Пример заклинания",
		["Offline"] = "Не в сети",
		["Dead"] = "Мёртв",
		["Ghost"] = "Призрак",
		["Player frame"] = "Рамка игрока",
		["Target frame"] = "Рамка цели",
		["Target of Target frame"] = "Рамка цели цели",
		["Warrior"] = "Воин",
		["Paladin"] = "Паладин",
		["Hunter"] = "Охотник",
		["Rogue"] = "Разбойник",
		["Priest"] = "Жрец",
		["Shaman"] = "Шаман",
		["Mage"] = "Маг",
		["Warlock"] = "Чернокнижник",
		["Druid"] = "Друид",
	},
	koKR = {
		["Target cards"] = "대상 카드",
		["Unit frames"] = "유닛 프레임",
		["Frames"] = "프레임",
		["Colours"] = "색상",
		["Enable frames"] = "프레임 사용",
		["Frame style"] = "프레임 스타일",
		["Look"] = "외형",
		["Health"] = "생명력",
		["Class colours"] = "직업 색상",
		["Reaction"] = "우호도",
		["Power"] = "자원",
		["Cast bars"] = "시전 바",
		["Main frames"] = "주 프레임",
		["Your player, target, pet, target of target and focus frames."] =
			"플레이어, 대상, 소환수, 대상의 대상 및 주시 대상 프레임입니다.",
		["Party frames"] = "파티 프레임",
		["Custom frames for your party members."] = "파티원을 위한 사용자 지정 프레임입니다.",
		["Boss frames"] = "우두머리 프레임",
		["Custom frames for boss encounters."] = "우두머리 전투용 사용자 지정 프레임입니다.",
		["Raid frames"] = "공격대 프레임",
		["Custom frames for your raid group."] = "공격대원을 위한 사용자 지정 프레임입니다.",
		["Low-health tint"] = "낮은 생명력 강조",
		["Only my debuffs"] = "내 약화 효과만",
		["Player buffs"] = "플레이어 강화 효과",
		["Player debuffs"] = "플레이어 약화 효과",
		["Combat buffs"] = "전투 강화 효과",
		["Target DoTs"] = "대상 지속 피해",
		["Missing buffs"] = "누락된 강화 효과",
		["Player cast bar"] = "플레이어 시전 바",
		["Replaces the default player spell cast and channel bar."] =
			"기본 플레이어 주문 시전 및 정신 집중 바를 대체합니다.",
		["Pet frame"] = "소환수 프레임",
		["Show the custom pet frame when Main frames is enabled."] =
			"주 프레임이 활성화된 경우 사용자 지정 소환수 프레임을 표시합니다.",
		["Target of Target"] = "대상의 대상",
		["Show the Target of Target frame when Main frames is enabled."] =
			"주 프레임이 활성화된 경우 대상의 대상 프레임을 표시합니다.",
		["Focus frame"] = "주시 대상 프레임",
		["Show the custom focus frame when Main frames is enabled."] =
			"주 프레임이 활성화된 경우 사용자 지정 주시 대상 프레임을 표시합니다.",
		["Forever"] = "Forever",
		["Clean circular portrait with level badge, dark nameplate and satin health bar."] =
			"레벨 배지, 어두운 이름표 및 매끄러운 생명력 바가 있는 깔끔한 원형 초상화입니다.",
		["Modern"] = "모던",
		["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] =
			"겹쳐진 이름과 초상화, 슬림한 자원 바를 갖춘 세련된 현대식 프레임입니다.",
		["Addon"] = "Addon",
		["Compact flat bars without a portrait for maximum clarity."] =
			"최고의 시인성을 위해 초상화가 없는 간결한 평면 바입니다.",
		["Target buffs & debuffs"] = "대상 강화 및 약화 효과",
		["Show buffs and debuffs beneath the target frame."] =
			"대상 프레임 아래에 강화 및 약화 효과를 표시합니다.",
		["Full player names"] = "전체 플레이어 이름",
		["Show surnames alongside character names on unit frames."] =
			"유닛 프레임에서 캐릭터 이름과 함께 성씨를 표시합니다.",
		["Simple pet frame"] = "간단한 소환수 프레임",
		["Use a compact portrait-less bar for your pet."] =
			"소환수에 초상화가 없는 간결한 바를 사용합니다.",
		["Simple Target of Target"] = "간단한 대상의 대상",
		["Use a compact portrait-less bar for Target of Target."] =
			"대상의 대상에 초상화가 없는 간결한 바를 사용합니다.",
		["Frame scale"] = "프레임 크기",
		["Scale of the custom unit frames."] = "사용자 지정 유닛 프레임의 배율입니다.",
		["Health text"] = "생명력 표시",
		["Percentage"] = "백분율",
		["Numeric value"] = "수치",
		["Both"] = "둘 다 표시",
		["None"] = "표시 안 함",
		["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] =
			"유닛 프레임에 생명력을 표시하는 방식을 선택합니다: 백분율, 수치, 둘 다 표시 또는 숨김.",
		["Move unit frames"] = "유닛 프레임 이동",
		["Default health"] = "기본 생명력",
		["Tapped / Offline"] = "선점됨 / 오프라인",
		["Hostile"] = "적대적",
		["Neutral"] = "중립",
		["Friendly"] = "우호적",
		["Mana"] = "마나",
		["Rage"] = "분노",
		["Energy"] = "기력",
		["Focus"] = "집중",
		["Cast bar"] = "시전 바",
		["Channel bar"] = "정신 집중 바",
		["Right-click to reset this colour to its default."] =
			"오른쪽 클릭으로 이 색상을 기본값으로 초기화합니다.",
		["Reset all colours"] = "모든 색상 초기화",
		["Reset every unit frame colour back to the default palette."] =
			"모든 유닛 프레임 색상을 기본 팔레트로 되돌립니다.",
		["Target"] = "대상",
		["Sample Channel"] = "샘플 정신 집중",
		["Sample Cast"] = "샘플 시전",
		["Offline"] = "오프라인",
		["Dead"] = "죽음",
		["Ghost"] = "유령",
		["Player frame"] = "플레이어 프레임",
		["Target frame"] = "대상 프레임",
		["Target of Target frame"] = "대상의 대상 프레임",
		["Warrior"] = "전사",
		["Paladin"] = "성기사",
		["Hunter"] = "사냥꾼",
		["Rogue"] = "도적",
		["Priest"] = "사제",
		["Shaman"] = "주술사",
		["Mage"] = "마법사",
		["Warlock"] = "흑마법사",
		["Druid"] = "드루이드",
	},
	zhCN = {
		["Target cards"] = "目标卡片",
		["Unit frames"] = "单位框体",
		["Frames"] = "框体",
		["Colours"] = "颜色",
		["Enable frames"] = "启用框体",
		["Frame style"] = "框体样式",
		["Look"] = "外观",
		["Health"] = "生命值",
		["Class colours"] = "职业颜色",
		["Reaction"] = "声望阵营",
		["Power"] = "能量资源",
		["Cast bars"] = "施法条",
		["Main frames"] = "主框体",
		["Your player, target, pet, target of target and focus frames."] =
			"玩家、目标、宠物、目标的目标和焦点框体。",
		["Party frames"] = "小队框体",
		["Custom frames for your party members."] = "为小队成员显示自定义框体。",
		["Boss frames"] = "首领框体",
		["Custom frames for boss encounters."] = "为首领战斗显示自定义框体。",
		["Raid frames"] = "团队框体",
		["Custom frames for your raid group."] = "为你的团队显示自定义框体。",
		["Low-health tint"] = "低生命值染色",
		["Only my debuffs"] = "仅显示我的减益",
		["Player buffs"] = "玩家增益",
		["Player debuffs"] = "玩家减益",
		["Combat buffs"] = "战斗增益",
		["Target DoTs"] = "目标持续伤害",
		["Missing buffs"] = "缺失增益",
		["Player cast bar"] = "玩家施法条",
		["Replaces the default player spell cast and channel bar."] =
			"替换默认的玩家法术施放和引导条。",
		["Pet frame"] = "宠物框体",
		["Show the custom pet frame when Main frames is enabled."] =
			"启用主框体时显示自定义宠物框体。",
		["Target of Target"] = "目标的目标",
		["Show the Target of Target frame when Main frames is enabled."] =
			"启用主框体时显示目标的目标框体。",
		["Focus frame"] = "焦点框体",
		["Show the custom focus frame when Main frames is enabled."] =
			"启用主框体时显示自定义焦点框体。",
		["Forever"] = "Forever",
		["Clean circular portrait with level badge, dark nameplate and satin health bar."] =
			"简洁的圆形头像配等级徽章、深色姓名栏与平滑生命条。",
		["Modern"] = "现代",
		["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] =
			"现代简洁风格，带叠加名称、交叠头像和纤细能量条。",
		["Addon"] = "Addon",
		["Compact flat bars without a portrait for maximum clarity."] =
			"无头像的紧凑扁平条，清晰直观。",
		["Target buffs & debuffs"] = "目标增益与减益",
		["Show buffs and debuffs beneath the target frame."] =
			"在目标框体下方显示增益和减益效果。",
		["Full player names"] = "显示完整玩家姓名",
		["Show surnames alongside character names on unit frames."] =
			"在单位框体上同时显示角色名和姓氏。",
		["Simple pet frame"] = "简洁宠物框体",
		["Use a compact portrait-less bar for your pet."] =
			"为宠物使用无头像的紧凑条形框体。",
		["Simple Target of Target"] = "简洁目标的目标",
		["Use a compact portrait-less bar for Target of Target."] =
			"为目标的目标使用无头像的紧凑条形框体。",
		["Frame scale"] = "框体缩放",
		["Scale of the custom unit frames."] = "自定义单位框体的缩放比例。",
		["Health text"] = "生命值文本",
		["Percentage"] = "百分比",
		["Numeric value"] = "数值",
		["Both"] = "两者都显示",
		["None"] = "无",
		["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] =
			"选择单位框体上生命值的显示方式：百分比、数值、两者都显示或隐藏。",
		["Move unit frames"] = "移动单位框体",
		["Default health"] = "默认生命值",
		["Tapped / Offline"] = "已被抢占 / 离线",
		["Hostile"] = "敌对",
		["Neutral"] = "中立",
		["Friendly"] = "友善",
		["Mana"] = "法力值",
		["Rage"] = "怒气",
		["Energy"] = "能量",
		["Focus"] = "集中值",
		["Cast bar"] = "施法条",
		["Channel bar"] = "引导条",
		["Right-click to reset this colour to its default."] =
			"右键点击将此颜色重置为默认值。",
		["Reset all colours"] = "重置所有颜色",
		["Reset every unit frame colour back to the default palette."] =
			"将所有单位框体颜色重置为默认调色板。",
		["Target"] = "目标",
		["Sample Channel"] = "引导示例",
		["Sample Cast"] = "施法示例",
		["Offline"] = "离线",
		["Dead"] = "死亡",
		["Ghost"] = "灵魂",
		["Player frame"] = "玩家框体",
		["Target frame"] = "目标框体",
		["Target of Target frame"] = "目标的目标框体",
		["Warrior"] = "战士",
		["Paladin"] = "圣骑士",
		["Hunter"] = "猎人",
		["Rogue"] = "潜行者",
		["Priest"] = "牧师",
		["Shaman"] = "萨满祭司",
		["Mage"] = "法师",
		["Warlock"] = "术士",
		["Druid"] = "德鲁伊",
	},
	zhTW = {
		["Target cards"] = "目標卡片",
		["Unit frames"] = "單位框架",
		["Frames"] = "框架",
		["Colours"] = "顏色",
		["Enable frames"] = "啟用框架",
		["Frame style"] = "框架樣式",
		["Look"] = "外觀",
		["Health"] = "生命值",
		["Class colours"] = "職業顏色",
		["Reaction"] = "陣營關係",
		["Power"] = "能量資源",
		["Cast bars"] = "施法條",
		["Main frames"] = "主框架",
		["Your player, target, pet, target of target and focus frames."] =
			"玩家、目標、寵物、目標的目標與專注目標框架。",
		["Party frames"] = "隊伍框架",
		["Custom frames for your party members."] = "為隊伍成員顯示自訂框架。",
		["Boss frames"] = "首領框架",
		["Custom frames for boss encounters."] = "為首領戰鬥顯示自訂框架。",
		["Raid frames"] = "團隊框架",
		["Custom frames for your raid group."] = "為你的團隊顯示自訂框架。",
		["Low-health tint"] = "低生命值染色",
		["Only my debuffs"] = "僅顯示我的減益",
		["Player buffs"] = "玩家增益",
		["Player debuffs"] = "玩家減益",
		["Combat buffs"] = "戰鬥增益",
		["Target DoTs"] = "目標持續傷害",
		["Missing buffs"] = "缺失增益",
		["Player cast bar"] = "玩家施法條",
		["Replaces the default player spell cast and channel bar."] =
			"取代預設的玩家法術施放與引導條。",
		["Pet frame"] = "寵物框架",
		["Show the custom pet frame when Main frames is enabled."] =
			"啟用主框架時顯示自訂寵物框架。",
		["Target of Target"] = "目標的目標",
		["Show the Target of Target frame when Main frames is enabled."] =
			"啟用主框架時顯示目標的目標框架。",
		["Focus frame"] = "專注目標框架",
		["Show the custom focus frame when Main frames is enabled."] =
			"啟用主框架時顯示自訂專注目標框架。",
		["Forever"] = "Forever",
		["Clean circular portrait with level badge, dark nameplate and satin health bar."] =
			"簡潔的圓形頭像搭配等級徽章、深色名稱列與柔滑生命條。",
		["Modern"] = "現代",
		["Sleek modern frame with overlaid name, overlapping portrait and slim power bar."] =
			"現代簡潔風格，附帶疊加名稱、交疊頭像與纖細能量條。",
		["Addon"] = "Addon",
		["Compact flat bars without a portrait for maximum clarity."] =
			"無頭像的精簡扁平條，清晰易讀。",
		["Target buffs & debuffs"] = "目標增益與減益",
		["Show buffs and debuffs beneath the target frame."] =
			"在目標框架下方顯示增益與減益效果。",
		["Full player names"] = "顯示完整玩家名稱",
		["Show surnames alongside character names on unit frames."] =
			"在單位框架上同時顯示角色名稱與姓氏。",
		["Simple pet frame"] = "精簡寵物框架",
		["Use a compact portrait-less bar for your pet."] =
			"為寵物使用無頭像的精簡條形框架。",
		["Simple Target of Target"] = "精簡目標的目標",
		["Use a compact portrait-less bar for Target of Target."] =
			"為目標的目標使用無頭像的精簡條形框架。",
		["Frame scale"] = "框架縮放",
		["Scale of the custom unit frames."] = "自訂單位框架的縮放比例。",
		["Health text"] = "生命力文字",
		["Percentage"] = "百分比",
		["Numeric value"] = "數值",
		["Both"] = "兩者皆顯示",
		["None"] = "無",
		["Choose how health is shown on unit frames: percentage, numeric value, both, or hidden."] =
			"選擇單位框架上生命力的顯示方式：百分比、數值、兩者皆顯示或隱藏。",
		["Move unit frames"] = "移動單位框架",
		["Default health"] = "預設生命值",
		["Tapped / Offline"] = "已被搶佔 / 離線",
		["Hostile"] = "敵對",
		["Neutral"] = "中立",
		["Friendly"] = "友善",
		["Mana"] = "法力",
		["Rage"] = "怒氣",
		["Energy"] = "能量",
		["Focus"] = "集中值",
		["Cast bar"] = "施法條",
		["Channel bar"] = "引導條",
		["Right-click to reset this colour to its default."] =
			"右鍵點擊以將此顏色重設為預設值。",
		["Reset all colours"] = "重設所有顏色",
		["Reset every unit frame colour back to the default palette."] =
			"將所有單位框架顏色重設回預設調色盤。",
		["Target"] = "目標",
		["Sample Channel"] = "引導範例",
		["Sample Cast"] = "施法範例",
		["Offline"] = "離線",
		["Dead"] = "死亡",
		["Ghost"] = "鬼魂",
		["Player frame"] = "玩家框架",
		["Target frame"] = "目標框架",
		["Target of Target frame"] = "目標的目標框架",
		["Warrior"] = "戰士",
		["Paladin"] = "聖騎士",
		["Hunter"] = "獵人",
		["Rogue"] = "盜賊",
		["Priest"] = "牧師",
		["Shaman"] = "薩滿",
		["Mage"] = "法師",
		["Warlock"] = "術士",
		["Druid"] = "德魯伊",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

-- Chat & Meters (UI/Chat.lua, UI/Meters.lua, UI/Looks/Chat.lua, UI/Looks/Meters.lua).
local CHAT_METERS_LOCALES = {
	es = {
		["Chat"] = "Chat",
		["Meters"] = "Medidores",
		["Combat meter"] = "Medidor de combate",
		["Chat window"] = "Ventana de chat",
		["Message formatting"] = "Formato de mensajes",
		["Combat & threat meter"] = "Medidor de combate y amenaza",
		["Layout & bars"] = "Diseño y barras",
		["Style chat window"] = "Estilizar ventana de chat",
		["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] =
			"Ventana de chat oscura con marco limpio, pestañas planas, rueda del ratón y botones sobrantes ocultos.",
		["Timestamps"] = "Marcas de tiempo",
		["Show <HH:MM> timestamps before chat messages."] = "Muestra marcas <HH:MM> antes de los mensajes de chat.",
		["Short channel names"] = "Nombres cortos de canal",
		["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] =
			"Reemplaza las etiquetas largas de canal por siglas cortas como [S], [G], [P], [R], [W].",
		["Class icons & colours"] = "Iconos y colores de clase",
		["Show class icons and class-coloured names for players in chat."] =
			"Muestra iconos y nombres con color de clase para los jugadores en el chat.",
		["Hover link tooltips"] = "Descripciones al pasar el cursor",
		["Show item, spell, quest and achievement tooltips when hovering chat links."] =
			"Muestra descripciones de objetos, hechizos, misiones y logros al pasar sobre enlaces del chat.",
		["Whisper markers"] = "Marcadores de susurro",
		["Highlight incoming and outgoing whispers cleanly."] =
			"Resalta de forma limpia los susurros entrantes y salientes.",
		["Backdrop opacity"] = "Opacidad del fondo",
		["Opacity of the dark panel behind the window."] = "Opacidad del panel oscuro detrás de la ventana.",
		["Chat font size"] = "Tamaño de fuente del chat",
		["Text size inside the chat window."] = "Tamaño del texto dentro de la ventana de chat.",
		["Copy chat"] = "Copiar chat",
		["Scroll to bottom"] = "Ir al final",
		["Press Ctrl+C to copy the recent chat lines."] = "Pulsa Ctrl+C para copiar las líneas recientes del chat.",
		["Game"] = "Juego",
		["Guild"] = "Hermandad",
		["Channels"] = "Canales",
		["Enable combat meter"] = "Activar medidor de combate",
		["Show AzerothRoute's Damage, Healing and Threat meter powered by WoW's native meter API."] =
			"Muestra el medidor de Daño, Sanación y Amenaza de AzerothRoute impulsado por la API nativa de WoW.",
		["Default view"] = "Vista predeterminada",
		["Metric shown when opening the meter."] = "Métrica mostrada al abrir el medidor.",
		["Segment"] = "Segmento",
		["Current fight"] = "Combate actual",
		["Overall"] = "Total",
		["Damage Done"] = "Daño infligido",
		["DPS"] = "DPS",
		["Healing Done"] = "Sanación realizada",
		["HPS"] = "HPS",
		["Absorbs"] = "Absorciones",
		["Interrupts"] = "Interrupciones",
		["Dispels"] = "Disipaciones",
		["Damage Taken"] = "Daño recibido",
		["Deaths"] = "Muertes",
		["Threat"] = "Amenaza",
		["Visible rows"] = "Filas visibles",
		["Maximum number of bars shown in the meter."] = "Número máximo de barras mostradas en el medidor.",
		["Bar height"] = "Altura de barra",
		["Height of each meter bar in pixels."] = "Altura de cada barra del medidor en píxeles.",
		["Show class icons"] = "Mostrar iconos de clase",
		["Show class or specialization icons beside each bar."] =
			"Muestra iconos de clase o especialización junto a cada barra.",
		["Lock meter position"] = "Bloquear posición del medidor",
		["Prevent dragging or resizing the meter directly."] =
			"Evita arrastrar o redimensionar el medidor directamente.",
		["Show test bars"] = "Mostrar barras de prueba",
		["Display sample bars while out of combat to preview sizing and layout."] =
			"Muestra barras de ejemplo fuera de combate para previsualizar el tamaño y diseño.",
		["Reset combat data"] = "Reiniciar datos de combate",
		["Clear all stored combat meter segments."] = "Borra todos los segmentos guardados del medidor de combate.",
		["No combat data yet."] = "Sin datos de combate todavía.",
		["No target selected."] = "Ningún objetivo seleccionado.",
		["Cycle metric"] = "Cambiar métrica",
		["Toggle segment"] = "Cambiar segmento",
		["Chat & Meters"] = "Chat y medidores",
	},
	deDE = {
		["Chat"] = "Chat",
		["Meters"] = "Anzeigen",
		["Combat meter"] = "Kampfanzeige",
		["Chat window"] = "Chatfenster",
		["Message formatting"] = "Nachrichtenformat",
		["Combat & threat meter"] = "Kampf- & Bedrohungsanzeige",
		["Layout & bars"] = "Layout & Leisten",
		["Style chat window"] = "Chatfenster gestalten",
		["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] =
			"Dunkel gerahmtes Chatfenster mit flachen Reitern, Mausrad-Scrollen und ausgeblendeten Schaltflächen.",
		["Timestamps"] = "Zeitstempel",
		["Show <HH:MM> timestamps before chat messages."] = "Zeigt <HH:MM>-Zeitstempel vor Chatnachrichten.",
		["Short channel names"] = "Kurze Kanalnamen",
		["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] =
			"Ersetzt lange Kanalnamen durch Kürzel wie [S], [G], [P], [R], [W].",
		["Class icons & colours"] = "Klassensymbole & -farben",
		["Show class icons and class-coloured names for players in chat."] =
			"Zeigt Klassensymbole und klassenfarbene Namen für Spieler im Chat.",
		["Hover link tooltips"] = "Link-Tooltips beim Überfahren",
		["Show item, spell, quest and achievement tooltips when hovering chat links."] =
			"Zeigt Gegenstands-, Zauber-, Quest- und Erfolgs-Tooltips beim Überfahren von Chatlinks.",
		["Whisper markers"] = "Flüstermarkierungen",
		["Highlight incoming and outgoing whispers cleanly."] =
			"Hebt ein- und ausgehende Flüsternachrichten sauber hervor.",
		["Backdrop opacity"] = "Hintergrund-Deckkraft",
		["Opacity of the dark panel behind the window."] = "Deckkraft des dunklen Hintergrunds hinter dem Fenster.",
		["Chat font size"] = "Chat-Schriftgröße",
		["Text size inside the chat window."] = "Textgröße im Chatfenster.",
		["Copy chat"] = "Chat kopieren",
		["Scroll to bottom"] = "Nach unten scrollen",
		["Press Ctrl+C to copy the recent chat lines."] = "Drücke Strg+C, um die letzten Chatzeilen zu kopieren.",
		["Game"] = "Spiel",
		["Guild"] = "Gilde",
		["Channels"] = "Kanäle",
		["Enable combat meter"] = "Kampfanzeige aktivieren",
		["Show AzerothRoute's Damage, Healing and Threat meter powered by WoW's native meter API."] =
			"Zeigt AzerothRoutes Schadens-, Heilungs- und Bedrohungsanzeige über WoWs native API.",
		["Default view"] = "Standardansicht",
		["Metric shown when opening the meter."] = "Beim Öffnen angezeigter Messwert.",
		["Segment"] = "Segment",
		["Current fight"] = "Aktueller Kampf",
		["Overall"] = "Gesamt",
		["Damage Done"] = "Verursachter Schaden",
		["DPS"] = "DPS",
		["Healing Done"] = "Gewirkte Heilung",
		["HPS"] = "HPS",
		["Absorbs"] = "Absorptionen",
		["Interrupts"] = "Unterbrechungen",
		["Dispels"] = "Bannungen",
		["Damage Taken"] = "Erlittener Schaden",
		["Deaths"] = "Tode",
		["Threat"] = "Bedrohung",
		["Visible rows"] = "Sichtbare Zeilen",
		["Maximum number of bars shown in the meter."] = "Maximale Anzahl angezeigter Leisten.",
		["Bar height"] = "Leistenhöhe",
		["Height of each meter bar in pixels."] = "Höhe jeder Leiste in Pixeln.",
		["Show class icons"] = "Klassensymbole anzeigen",
		["Show class or specialization icons beside each bar."] =
			"Zeigt Klassen- oder Spezialisierungssymbole neben jeder Leiste.",
		["Lock meter position"] = "Position sperren",
		["Prevent dragging or resizing the meter directly."] =
			"Verhindert direktes Verschieben oder Skalieren der Anzeige.",
		["Show test bars"] = "Testleisten anzeigen",
		["Display sample bars while out of combat to preview sizing and layout."] =
			"Zeigt außerhalb des Kampfes Beispielleisten zur Vorschau.",
		["Reset combat data"] = "Kampfdaten zurücksetzen",
		["Clear all stored combat meter segments."] = "Löscht alle gespeicherten Kampfsegmente.",
		["No combat data yet."] = "Noch keine Kampfdaten.",
		["No target selected."] = "Kein Ziel ausgewählt.",
		["Cycle metric"] = "Messwert wechseln",
		["Toggle segment"] = "Segment umschalten",
		["Chat & Meters"] = "Chat & Anzeigen",
	},
	frFR = {
		["Chat"] = "Discussion",
		["Meters"] = "Compteurs",
		["Combat meter"] = "Compteur de combat",
		["Chat window"] = "Fenêtre de discussion",
		["Message formatting"] = "Format des messages",
		["Combat & threat meter"] = "Compteur de combat et menace",
		["Layout & bars"] = "Disposition et barres",
		["Style chat window"] = "Styliser la fenêtre de discussion",
		["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] =
			"Fenêtre sombre encadrée avec onglets plats, défilement à la molette et boutons superflus masqués.",
		["Timestamps"] = "Horodatage",
		["Show <HH:MM> timestamps before chat messages."] = "Affiche l'heure <HH:MM> avant chaque message.",
		["Short channel names"] = "Noms de canaux courts",
		["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] =
			"Remplace les noms de canaux longs par des balises courtes comme [S], [G], [P], [R], [W].",
		["Class icons & colours"] = "Icônes et couleurs de classe",
		["Show class icons and class-coloured names for players in chat."] =
			"Affiche les icônes et noms colorés par classe dans la discussion.",
		["Hover link tooltips"] = "Infobulles au survol des liens",
		["Show item, spell, quest and achievement tooltips when hovering chat links."] =
			"Affiche les infobulles d'objet, sort, quête et haut fait au survol des liens.",
		["Whisper markers"] = "Marqueurs de chuchotement",
		["Highlight incoming and outgoing whispers cleanly."] =
			"Met proprement en évidence les chuchotements entrants et sortants.",
		["Backdrop opacity"] = "Opacité du fond",
		["Opacity of the dark panel behind the window."] = "Opacité du panneau sombre derrière la fenêtre.",
		["Chat font size"] = "Taille de police du chat",
		["Text size inside the chat window."] = "Taille du texte dans la fenêtre de discussion.",
		["Copy chat"] = "Copier la discussion",
		["Scroll to bottom"] = "Aller en bas",
		["Press Ctrl+C to copy the recent chat lines."] = "Appuyez sur Ctrl+C pour copier les lignes récentes.",
		["Game"] = "Jeu",
		["Guild"] = "Guilde",
		["Channels"] = "Canaux",
		["Enable combat meter"] = "Activer le compteur de combat",
		["Show AzerothRoute's Damage, Healing and Threat meter powered by WoW's native meter API."] =
			"Affiche le compteur de dégâts, soins et menace d'AzerothRoute via l'API native de WoW.",
		["Default view"] = "Vue par défaut",
		["Metric shown when opening the meter."] = "Mesure affichée à l'ouverture du compteur.",
		["Segment"] = "Segment",
		["Current fight"] = "Combat actuel",
		["Overall"] = "Global",
		["Damage Done"] = "Dégâts infligés",
		["DPS"] = "DPS",
		["Healing Done"] = "Soins prodigués",
		["HPS"] = "HPS",
		["Absorbs"] = "Absorptions",
		["Interrupts"] = "Interruptions",
		["Dispels"] = "Dissipations",
		["Damage Taken"] = "Dégâts subis",
		["Deaths"] = "Morts",
		["Threat"] = "Menace",
		["Visible rows"] = "Lignes visibles",
		["Maximum number of bars shown in the meter."] = "Nombre maximal de barres affichées.",
		["Bar height"] = "Hauteur des barres",
		["Height of each meter bar in pixels."] = "Hauteur de chaque barre en pixels.",
		["Show class icons"] = "Afficher les icônes de classe",
		["Show class or specialization icons beside each bar."] =
			"Affiche les icônes de classe ou spécialisation à côté de chaque barre.",
		["Lock meter position"] = "Verrouiller la position",
		["Prevent dragging or resizing the meter directly."] =
			"Empêche de déplacer ou redimensionner directement le compteur.",
		["Show test bars"] = "Afficher les barres de test",
		["Display sample bars while out of combat to preview sizing and layout."] =
			"Affiche des barres d'exemple hors combat pour prévisualiser la taille.",
		["Reset combat data"] = "Réinitialiser les données",
		["Clear all stored combat meter segments."] = "Efface tous les segments de combat enregistrés.",
		["No combat data yet."] = "Aucune donnée de combat.",
		["No target selected."] = "Aucune cible sélectionnée.",
		["Cycle metric"] = "Changer de mesure",
		["Toggle segment"] = "Changer de segment",
		["Chat & Meters"] = "Discussion & Compteurs",
	},
	ptBR = {
		["Chat"] = "Bate-papo",
		["Meters"] = "Medidores",
		["Combat meter"] = "Medidor de combate",
		["Chat window"] = "Janela de bate-papo",
		["Message formatting"] = "Formatação de mensagens",
		["Combat & threat meter"] = "Medidor de combate e ameaça",
		["Layout & bars"] = "Layout e barras",
		["Style chat window"] = "Estilizar janela de bate-papo",
		["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] =
			"Janela escura com abas planas, rolagem com a roda do mouse e botões extras ocultos.",
		["Timestamps"] = "Marcação de horário",
		["Show <HH:MM> timestamps before chat messages."] = "Mostra horários <HH:MM> antes das mensagens.",
		["Short channel names"] = "Nomes curtos de canal",
		["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] =
			"Substitui nomes longos de canal por siglas curtas como [S], [G], [P], [R], [W].",
		["Class icons & colours"] = "Ícones e cores de classe",
		["Show class icons and class-coloured names for players in chat."] =
			"Mostra ícones e nomes coloridos por classe no bate-papo.",
		["Hover link tooltips"] = "Dicas ao passar sobre links",
		["Show item, spell, quest and achievement tooltips when hovering chat links."] =
			"Mostra dicas de item, feitiço, missão e conquista ao passar o cursor sobre links.",
		["Whisper markers"] = "Marcadores de sussurro",
		["Highlight incoming and outgoing whispers cleanly."] =
			"Destaca claramente sussurros recebidos e enviados.",
		["Backdrop opacity"] = "Opacidade do fundo",
		["Opacity of the dark panel behind the window."] = "Opacidade do painel escuro atrás da janela.",
		["Chat font size"] = "Tamanho da fonte do chat",
		["Text size inside the chat window."] = "Tamanho do texto na janela de bate-papo.",
		["Copy chat"] = "Copiar bate-papo",
		["Scroll to bottom"] = "Ir para o final",
		["Press Ctrl+C to copy the recent chat lines."] = "Pressione Ctrl+C para copiar as linhas recentes.",
		["Game"] = "Jogo",
		["Guild"] = "Guilda",
		["Channels"] = "Canais",
		["Enable combat meter"] = "Ativar medidor de combate",
		["Show AzerothRoute's Damage, Healing and Threat meter powered by WoW's native meter API."] =
			"Mostra o medidor de Dano, Cura e Ameaça do AzerothRoute usando a API nativa do WoW.",
		["Default view"] = "Visualização padrão",
		["Metric shown when opening the meter."] = "Métrica exibida ao abrir o medidor.",
		["Segment"] = "Segmento",
		["Current fight"] = "Combate atual",
		["Overall"] = "Geral",
		["Damage Done"] = "Dano causado",
		["DPS"] = "DPS",
		["Healing Done"] = "Cura realizada",
		["HPS"] = "HPS",
		["Absorbs"] = "Absorções",
		["Interrupts"] = "Interrupções",
		["Dispels"] = "Dissipações",
		["Damage Taken"] = "Dano recebido",
		["Deaths"] = "Mortes",
		["Threat"] = "Ameaça",
		["Visible rows"] = "Linhas visíveis",
		["Maximum number of bars shown in the meter."] = "Número máximo de barras exibidas no medidor.",
		["Bar height"] = "Altura da barra",
		["Height of each meter bar in pixels."] = "Altura de cada barra em pixels.",
		["Show class icons"] = "Mostrar ícones de classe",
		["Show class or specialization icons beside each bar."] =
			"Mostra ícones de classe ou especialização ao lado de cada barra.",
		["Lock meter position"] = "Travar posição do medidor",
		["Prevent dragging or resizing the meter directly."] =
			"Impede arrastar ou redimensionar o medidor diretamente.",
		["Show test bars"] = "Mostrar barras de teste",
		["Display sample bars while out of combat to preview sizing and layout."] =
			"Exibe barras de exemplo fora de combate para visualizar o layout.",
		["Reset combat data"] = "Redefinir dados de combate",
		["Clear all stored combat meter segments."] = "Limpa todos os segmentos salvos do medidor.",
		["No combat data yet."] = "Sem dados de combate ainda.",
		["No target selected."] = "Nenhum alvo selecionado.",
		["Cycle metric"] = "Alternar métrica",
		["Toggle segment"] = "Alternar segmento",
		["Chat & Meters"] = "Bate-papo e Medidores",
	},
	ruRU = {
		["Chat"] = "Чат",
		["Meters"] = "Счётчики",
		["Combat meter"] = "Счётчик боя",
		["Chat window"] = "Окно чата",
		["Message formatting"] = "Формат сообщений",
		["Combat & threat meter"] = "Счётчик боя и угрозы",
		["Layout & bars"] = "Вид и полосы",
		["Style chat window"] = "Оформить окно чата",
		["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] =
			"Тёмное окно чата с аккуратной рамкой, плоскими вкладками, прокруткой колесом и без лишних кнопок.",
		["Timestamps"] = "Метки времени",
		["Show <HH:MM> timestamps before chat messages."] = "Показывать время <ЧЧ:ММ> перед сообщениями.",
		["Short channel names"] = "Короткие названия каналов",
		["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] =
			"Заменять длинные названия каналов короткими тегами [S], [G], [P], [R], [W].",
		["Class icons & colours"] = "Значки и цвета классов",
		["Show class icons and class-coloured names for players in chat."] =
			"Показывать значки классов и окрашенные имена игроков в чате.",
		["Hover link tooltips"] = "Подсказки при наведении на ссылки",
		["Show item, spell, quest and achievement tooltips when hovering chat links."] =
			"Показывать подсказки предметов, заклинаний, заданий и достижений при наведении.",
		["Whisper markers"] = "Метки шёпота",
		["Highlight incoming and outgoing whispers cleanly."] =
			"Аккуратно выделять входящий и исходящий шёпот.",
		["Backdrop opacity"] = "Непрозрачность фона",
		["Opacity of the dark panel behind the window."] = "Непрозрачность тёмного фона за окном.",
		["Chat font size"] = "Размер шрифта чата",
		["Text size inside the chat window."] = "Размер текста внутри окна чата.",
		["Copy chat"] = "Копировать чат",
		["Scroll to bottom"] = "Прокрутить вниз",
		["Press Ctrl+C to copy the recent chat lines."] = "Нажмите Ctrl+C, чтобы скопировать последние строки чата.",
		["Game"] = "Игра",
		["Guild"] = "Гильдия",
		["Channels"] = "Каналы",
		["Enable combat meter"] = "Включить счётчик боя",
		["Show AzerothRoute's Damage, Healing and Threat meter powered by WoW's native meter API."] =
			"Показывать счётчик урона, исцеления и угрозы AzerothRoute на базе встроенного API WoW.",
		["Default view"] = "Режим по умолчанию",
		["Metric shown when opening the meter."] = "Показатель при открытии счётчика.",
		["Segment"] = "Сегмент",
		["Current fight"] = "Текущий бой",
		["Overall"] = "Всего",
		["Damage Done"] = "Нанесённый урон",
		["DPS"] = "УВС (DPS)",
		["Healing Done"] = "Исцеление",
		["HPS"] = "ИВС (HPS)",
		["Absorbs"] = "Поглощение",
		["Interrupts"] = "Прерывания",
		["Dispels"] = "Рассеивания",
		["Damage Taken"] = "Полученный урон",
		["Deaths"] = "Смерти",
		["Threat"] = "Угроза",
		["Visible rows"] = "Видимых строк",
		["Maximum number of bars shown in the meter."] = "Максимальное число полос в окне счётчика.",
		["Bar height"] = "Высота полосы",
		["Height of each meter bar in pixels."] = "Высота каждой полосы в пикселях.",
		["Show class icons"] = "Показывать значки классов",
		["Show class or specialization icons beside each bar."] =
			"Показывать значок класса или специализации рядом с каждой полосой.",
		["Lock meter position"] = "Закрепить положение",
		["Prevent dragging or resizing the meter directly."] =
			"Запретить перетаскивание и изменение размера счётчика вручную.",
		["Show test bars"] = "Показать тестовые полосы",
		["Display sample bars while out of combat to preview sizing and layout."] =
			"Показывать примерные полосы вне боя для предпросмотра.",
		["Reset combat data"] = "Сбросить данные боя",
		["Clear all stored combat meter segments."] = "Очистить все сохранённые сегменты счётчика.",
		["No combat data yet."] = "Данных боя пока нет.",
		["No target selected."] = "Цель не выбрана.",
		["Cycle metric"] = "Сменить показатель",
		["Toggle segment"] = "Переключить сегмент",
		["Chat & Meters"] = "Чат и счётчики",
	},
	koKR = {
		["Chat"] = "대화",
		["Meters"] = "미터기",
		["Combat meter"] = "전투 미터기",
		["Chat window"] = "대화창",
		["Message formatting"] = "메시지 형식",
		["Combat & threat meter"] = "전투 및 위협 수준 미터기",
		["Layout & bars"] = "배치 및 막대",
		["Style chat window"] = "대화창 스타일 적용",
		["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] =
			"어두운 테두리, 깔끔한 평면 탭, 마우스 휠 스크롤, 불필요한 버튼 숨김이 적용된 대화창입니다.",
		["Timestamps"] = "시간 표시",
		["Show <HH:MM> timestamps before chat messages."] = "대화 메시지 앞에 <HH:MM> 시간을 표시합니다.",
		["Short channel names"] = "짧은 채널 이름",
		["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] =
			"긴 채널 이름을 [S], [G], [P], [R], [W] 같은 짧은 태그로 바꿉니다.",
		["Class icons & colours"] = "직업 아이콘 및 색상",
		["Show class icons and class-coloured names for players in chat."] =
			"대화창에 플레이어의 직업 아이콘과 직업 색상을 표시합니다.",
		["Hover link tooltips"] = "링크 마우스 오버 툴팁",
		["Show item, spell, quest and achievement tooltips when hovering chat links."] =
			"대화 링크에 마우스를 올리면 아이템, 주문, 퀘스트, 업적 툴팁을 표시합니다.",
		["Whisper markers"] = "귓속말 표시",
		["Highlight incoming and outgoing whispers cleanly."] =
			"받은 귓속말과 보낸 귓속말을 깔끔하게 강조합니다.",
		["Backdrop opacity"] = "배경 불투명도",
		["Opacity of the dark panel behind the window."] = "창 뒤 어두운 패널의 불투명도입니다.",
		["Chat font size"] = "대화 글꼴 크기",
		["Text size inside the chat window."] = "대화창 내부 텍스트 크기입니다.",
		["Copy chat"] = "대화 복사",
		["Scroll to bottom"] = "맨 아래로 스크롤",
		["Press Ctrl+C to copy the recent chat lines."] = "최근 대화 내용을 복사하려면 Ctrl+C를 누르세요.",
		["Game"] = "일반",
		["Guild"] = "길드",
		["Channels"] = "채널",
		["Enable combat meter"] = "전투 미터기 사용",
		["Show AzerothRoute's Damage, Healing and Threat meter powered by WoW's native meter API."] =
			"WoW 기본 미터기 API를 사용하는 AzerothRoute 피해량, 치유량, 위협 수준 미터기를 표시합니다.",
		["Default view"] = "기본 보기",
		["Metric shown when opening the meter."] = "미터기를 열 때 표시되는 항목입니다.",
		["Segment"] = "구간",
		["Current fight"] = "현재 전투",
		["Overall"] = "전체",
		["Damage Done"] = "피해량",
		["DPS"] = "DPS",
		["Healing Done"] = "치유량",
		["HPS"] = "HPS",
		["Absorbs"] = "흡수량",
		["Interrupts"] = "방해",
		["Dispels"] = "해제",
		["Damage Taken"] = "받은 피해",
		["Deaths"] = "죽음",
		["Threat"] = "위협 수준",
		["Visible rows"] = "표시 줄 수",
		["Maximum number of bars shown in the meter."] = "미터기에 표시할 최대 막대 수입니다.",
		["Bar height"] = "막대 높이",
		["Height of each meter bar in pixels."] = "각 미터기 막대의 높이(픽셀)입니다.",
		["Show class icons"] = "직업 아이콘 표시",
		["Show class or specialization icons beside each bar."] =
			"각 막대 옆에 직업 또는 전문화 아이콘을 표시합니다.",
		["Lock meter position"] = "미터기 위치 잠금",
		["Prevent dragging or resizing the meter directly."] =
			"미터기를 직접 드래그하거나 크기를 조절하지 못하게 합니다.",
		["Show test bars"] = "테스트 막대 표시",
		["Display sample bars while out of combat to preview sizing and layout."] =
			"비전투 상태에서 크기와 배치를 미리 볼 수 있도록 예시 막대를 표시합니다.",
		["Reset combat data"] = "전투 기록 초기화",
		["Clear all stored combat meter segments."] = "저장된 모든 전투 미터기 구간을 지웁니다.",
		["No combat data yet."] = "아직 전투 데이터가 없습니다.",
		["No target selected."] = "선택한 대상이 없습니다.",
		["Cycle metric"] = "항목 전환",
		["Toggle segment"] = "구간 전환",
		["Chat & Meters"] = "대화 및 미터기",
	},
	zhCN = {
		["Chat"] = "聊天",
		["Meters"] = "统计面板",
		["Combat meter"] = "战斗统计",
		["Chat window"] = "聊天窗口",
		["Message formatting"] = "消息格式",
		["Combat & threat meter"] = "伤害与仇恨统计",
		["Layout & bars"] = "布局与计量条",
		["Style chat window"] = "美化聊天窗口",
		["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] =
			"深色边框聊天窗口，配有简洁标签、滚轮翻页并隐藏多余按钮。",
		["Timestamps"] = "时间戳",
		["Show <HH:MM> timestamps before chat messages."] = "在聊天消息前显示 <HH:MM> 时间戳。",
		["Short channel names"] = "简短频道名称",
		["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] =
			"将冗长的频道标签替换为 [S]、[G]、[P]、[R]、[W] 等简写。",
		["Class icons & colours"] = "职业图标与颜色",
		["Show class icons and class-coloured names for players in chat."] =
			"在聊天中显示玩家的职业图标和职业着色名称。",
		["Hover link tooltips"] = "悬停链接提示",
		["Show item, spell, quest and achievement tooltips when hovering chat links."] =
			"鼠标悬停聊天链接时显示物品、法术、任务和成就提示。",
		["Whisper markers"] = "密语标记",
		["Highlight incoming and outgoing whispers cleanly."] = "清晰高亮显示收发密语。",
		["Backdrop opacity"] = "背景不透明度",
		["Opacity of the dark panel behind the window."] = "窗口后方深色面板的不透明度。",
		["Chat font size"] = "聊天字体大小",
		["Text size inside the chat window."] = "聊天窗口内的文字大小。",
		["Copy chat"] = "复制聊天",
		["Scroll to bottom"] = "滚动到底部",
		["Press Ctrl+C to copy the recent chat lines."] = "按 Ctrl+C 复制最近的聊天内容。",
		["Game"] = "综合",
		["Guild"] = "公会",
		["Channels"] = "频道",
		["Enable combat meter"] = "启用战斗统计",
		["Show AzerothRoute's Damage, Healing and Threat meter powered by WoW's native meter API."] =
			"显示由魔兽原生统计 API 驱动的 AzerothRoute 伤害、治疗与仇恨统计面板。",
		["Default view"] = "默认视图",
		["Metric shown when opening the meter."] = "打开统计面板时显示的指标。",
		["Segment"] = "分段",
		["Current fight"] = "当前战斗",
		["Overall"] = "全部",
		["Damage Done"] = "伤害总量",
		["DPS"] = "每秒伤害",
		["Healing Done"] = "治疗总量",
		["HPS"] = "每秒治疗",
		["Absorbs"] = "吸收量",
		["Interrupts"] = "打断",
		["Dispels"] = "驱散",
		["Damage Taken"] = "承受伤害",
		["Deaths"] = "死亡",
		["Threat"] = "仇恨",
		["Visible rows"] = "显示行数",
		["Maximum number of bars shown in the meter."] = "统计面板中最多显示的计量条数量。",
		["Bar height"] = "计量条高度",
		["Height of each meter bar in pixels."] = "每条统计栏的像素高度。",
		["Show class icons"] = "显示职业图标",
		["Show class or specialization icons beside each bar."] =
			"在每条统计栏旁显示职业或专精图标。",
		["Lock meter position"] = "锁定面板位置",
		["Prevent dragging or resizing the meter directly."] = "防止直接拖动或调整统计面板大小。",
		["Show test bars"] = "显示测试计量条",
		["Display sample bars while out of combat to preview sizing and layout."] =
			"非战斗时显示示例计量条以预览大小和布局。",
		["Reset combat data"] = "重置战斗数据",
		["Clear all stored combat meter segments."] = "清除所有已保存的战斗统计分段。",
		["No combat data yet."] = "暂无战斗数据。",
		["No target selected."] = "未选择目标。",
		["Cycle metric"] = "切换指标",
		["Toggle segment"] = "切换分段",
		["Chat & Meters"] = "聊天与统计",
	},
	zhTW = {
		["Chat"] = "聊天",
		["Meters"] = "統計面板",
		["Combat meter"] = "戰鬥統計",
		["Chat window"] = "聊天視窗",
		["Message formatting"] = "訊息格式",
		["Combat & threat meter"] = "傷害與仇恨統計",
		["Layout & bars"] = "版面與計量條",
		["Style chat window"] = "美化聊天視窗",
		["Dark framed chat window with clean flat tabs, mousewheel scroll, and hidden button clutter."] =
			"深色邊框聊天視窗，具備簡潔分頁、滾輪捲動並隱藏多餘按鈕。",
		["Timestamps"] = "時間戳記",
		["Show <HH:MM> timestamps before chat messages."] = "在聊天訊息前顯示 <HH:MM> 時間戳記。",
		["Short channel names"] = "簡短頻道名稱",
		["Replace verbose channel labels with short tags like [S], [G], [P], [R], [W]."] =
			"將冗長的頻道標籤替換為 [S]、[G]、[P]、[R]、[W] 等簡稱。",
		["Class icons & colours"] = "職業圖示與顏色",
		["Show class icons and class-coloured names for players in chat."] =
			"在聊天中顯示玩家的職業圖示與職業著色名稱。",
		["Hover link tooltips"] = "懸停連結提示",
		["Show item, spell, quest and achievement tooltips when hovering chat links."] =
			"滑鼠懸停聊天連結時顯示物品、法術、任務與成就提示。",
		["Whisper markers"] = "密語標記",
		["Highlight incoming and outgoing whispers cleanly."] = "清晰突顯收發的密語。",
		["Backdrop opacity"] = "背景不透明度",
		["Opacity of the dark panel behind the window."] = "視窗後方深色面板的不透明度。",
		["Chat font size"] = "聊天字型大小",
		["Text size inside the chat window."] = "聊天視窗內的文字大小。",
		["Copy chat"] = "複製聊天",
		["Scroll to bottom"] = "捲動至底部",
		["Press Ctrl+C to copy the recent chat lines."] = "按 Ctrl+C 複製最近的聊天內容。",
		["Game"] = "綜合",
		["Guild"] = "公會",
		["Channels"] = "頻道",
		["Enable combat meter"] = "啟用戰鬥統計",
		["Show AzerothRoute's Damage, Healing and Threat meter powered by WoW's native meter API."] =
			"顯示由魔獸原生統計 API 驅動的 AzerothRoute 傷害、治療與仇恨統計面板。",
		["Default view"] = "預設檢視",
		["Metric shown when opening the meter."] = "開啟統計面板時顯示的指標。",
		["Segment"] = "分段",
		["Current fight"] = "目前戰鬥",
		["Overall"] = "全部",
		["Damage Done"] = "傷害總量",
		["DPS"] = "每秒傷害",
		["Healing Done"] = "治療總量",
		["HPS"] = "每秒治療",
		["Absorbs"] = "吸收量",
		["Interrupts"] = "斷法",
		["Dispels"] = "驅散",
		["Damage Taken"] = "承受傷害",
		["Deaths"] = "死亡",
		["Threat"] = "仇恨",
		["Visible rows"] = "顯示行數",
		["Maximum number of bars shown in the meter."] = "統計面板中最多顯示的計量條數量。",
		["Bar height"] = "計量條高度",
		["Height of each meter bar in pixels."] = "每條統計欄的像素高度。",
		["Show class icons"] = "顯示職業圖示",
		["Show class or specialization icons beside each bar."] =
			"在每條統計欄旁顯示職業或專精圖示。",
		["Lock meter position"] = "鎖定面板位置",
		["Prevent dragging or resizing the meter directly."] = "防止直接拖曳或調整統計面板大小。",
		["Show test bars"] = "顯示測試計量條",
		["Display sample bars while out of combat to preview sizing and layout."] =
			"非戰鬥時顯示範例計量條以預覽大小與版面。",
		["Reset combat data"] = "重置戰鬥資料",
		["Clear all stored combat meter segments."] = "清除所有已儲存的戰鬥統計分段。",
		["No combat data yet."] = "尚無戰鬥資料。",
		["No target selected."] = "未選取目標。",
		["Cycle metric"] = "切換指標",
		["Toggle segment"] = "切換分段",
		["Chat & Meters"] = "聊天與統計",
	},
}
CHAT_METERS_LOCALES.esES = CHAT_METERS_LOCALES.es
CHAT_METERS_LOCALES.esMX = CHAT_METERS_LOCALES.es

local NATIVE_METER_LOCALES = {
	es = {
		["Style Blizzard damage meter"] = "Estilizar medidor de daño de Blizzard",
		["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] =
			"Estiliza las ventanas integradas del medidor de daño de Blizzard con el aspecto activo de AzerothRoute, fondo oscuro nítido, bordes y barras satinadas.",
		["Clean header backdrop"] = "Fondo de cabecera limpio",
		["Replace Blizzard's default header art with a flat dark header matching your active skin."] =
			"Reemplaza el arte predeterminado de la cabecera de Blizzard por una cabecera oscura plana acorde a tu skin activo.",
		["Header divider"] = "Separador de cabecera",
		["Show a crisp accent line separating the header from the bars."] =
			"Muestra una línea de acento nítida que separa la cabecera de las barras.",
		["Satin flat bars"] = "Barras planas satinadas",
		["Replace Blizzard's default bar texture with a crisp satin bar finish."] =
			"Reemplaza la textura predeterminada de las barras de Blizzard por un acabado satinado limpio.",
		["Bar borders"] = "Bordes de barras",
		["Draw a subtle skin-accent border around each meter bar."] =
			"Dibuja un borde sutil con el color del skin alrededor de cada barra del medidor.",
		["Bar height"] = "Altura de barras",
		["Height of each player bar in the damage meter."] = "Altura de cada barra de jugador en el medidor de daño.",
		["Text size"] = "Tamaño de texto",
		["Scale of the text inside the damage meter."] = "Escala del texto dentro del medidor de daño.",
	},
	deDE = {
		["Style Blizzard damage meter"] = "Blizzard-Schadensanzeige gestalten",
		["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] =
			"Gestaltet Blizzards integrierte Schadensanzeige im aktiven AzerothRoute-Look mit dunklem Hintergrund, Rahmen und satinierten Leisten.",
		["Clean header backdrop"] = "Schlichter Kopfbereich",
		["Replace Blizzard's default header art with a flat dark header matching your active skin."] =
			"Ersetzt die Standardgrafik der Kopfzeile durch einen schlichten dunklen Hintergrund passend zum Skin.",
		["Header divider"] = "Kopfzeilen-Trennlinie",
		["Show a crisp accent line separating the header from the bars."] =
			"Zeigt eine klare Akzentlinie zwischen Kopfzeile und Leisten.",
		["Satin flat bars"] = "Satinierte flache Leisten",
		["Replace Blizzard's default bar texture with a crisp satin bar finish."] =
			"Ersetzt die Standard-Leistentextur durch ein klares, satiniertes Finish.",
		["Bar borders"] = "Leistenrahmen",
		["Draw a subtle skin-accent border around each meter bar."] =
			"Zeichnet einen dezenten Akzentrahmen um jede Leiste der Anzeige.",
		["Bar height"] = "Leistenhöhe",
		["Height of each player bar in the damage meter."] = "Höhe jeder Spielerleiste in der Schadensanzeige.",
		["Text size"] = "Textgröße",
		["Scale of the text inside the damage meter."] = "Textskalierung innerhalb der Schadensanzeige.",
	},
	frFR = {
		["Style Blizzard damage meter"] = "Styliser le compteur de Blizzard",
		["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] =
			"Habille les fenêtres du compteur intégré de Blizzard avec l'apparence active d'AzerothRoute, fond sombre, bordures et barres satinées.",
		["Clean header backdrop"] = "En-tête épuré",
		["Replace Blizzard's default header art with a flat dark header matching your active skin."] =
			"Remplace l'habillage d'en-tête par défaut de Blizzard par un fond sombre plat assorti au thème.",
		["Header divider"] = "Séparateur d'en-tête",
		["Show a crisp accent line separating the header from the bars."] =
			"Affiche une fine ligne d'accent séparant l'en-tête des barres.",
		["Satin flat bars"] = "Barres plates satinées",
		["Replace Blizzard's default bar texture with a crisp satin bar finish."] =
			"Remplace la texture de barre par défaut par un rendu satiné net.",
		["Bar borders"] = "Bordures des barres",
		["Draw a subtle skin-accent border around each meter bar."] =
			"Trace une bordure discrète aux couleurs du thème autour de chaque barre.",
		["Bar height"] = "Hauteur des barres",
		["Height of each player bar in the damage meter."] = "Hauteur de chaque barre de joueur dans le compteur de dégâts.",
		["Text size"] = "Taille du texte",
		["Scale of the text inside the damage meter."] = "Échelle du texte dans le compteur de dégâts.",
	},
	ptBR = {
		["Style Blizzard damage meter"] = "Estilizar medidor da Blizzard",
		["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] =
			"Estiliza as janelas integradas do medidor de dano da Blizzard com o visual ativo do AzerothRoute, fundo escuro, bordas e barras acetinadas.",
		["Clean header backdrop"] = "Fundo de cabeçalho limpo",
		["Replace Blizzard's default header art with a flat dark header matching your active skin."] =
			"Substitui a arte padrão do cabeçalho da Blizzard por um fundo escuro plano no estilo do tema.",
		["Header divider"] = "Divisor do cabeçalho",
		["Show a crisp accent line separating the header from the bars."] =
			"Mostra uma linha nítida de destaque separando o cabeçalho das barras.",
		["Satin flat bars"] = "Barras planas acetinadas",
		["Replace Blizzard's default bar texture with a crisp satin bar finish."] =
			"Substitui a textura padrão das barras da Blizzard por um acabamento acetinado limpo.",
		["Bar borders"] = "Bordas das barras",
		["Draw a subtle skin-accent border around each meter bar."] =
			"Desenha uma borda sutil na cor do tema ao redor de cada barra do medidor.",
		["Bar height"] = "Altura das barras",
		["Height of each player bar in the damage meter."] = "Altura de cada barra de jogador no medidor de dano.",
		["Text size"] = "Tamanho do texto",
		["Scale of the text inside the damage meter."] = "Escala do texto dentro do medidor de dano.",
	},
	ruRU = {
		["Style Blizzard damage meter"] = "Оформить счётчик Blizzard",
		["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] =
			"Оформляет встроенные окна счётчика урона Blizzard в стиле активной темы AzerothRoute с тёмным фоном, рамками и гладкими полосами.",
		["Clean header backdrop"] = "Чистый фон заголовка",
		["Replace Blizzard's default header art with a flat dark header matching your active skin."] =
			"Заменяет стандартный фон заголовка Blizzard на плоский тёмный заголовок в цвет темы.",
		["Header divider"] = "Разделитель заголовка",
		["Show a crisp accent line separating the header from the bars."] =
			"Показывает чёткую акцентную линию между заголовком и полосами.",
		["Satin flat bars"] = "Гладкие плоские полосы",
		["Replace Blizzard's default bar texture with a crisp satin bar finish."] =
			"Заменяет стандартную текстуру полос Blizzard на аккуратную гладкую.",
		["Bar borders"] = "Рамки полос",
		["Draw a subtle skin-accent border around each meter bar."] =
			"Рисует тонкую рамку цвета темы вокруг каждой полосы счётчика.",
		["Bar height"] = "Высота полос",
		["Height of each player bar in the damage meter."] = "Высота каждой полосы игрока в счётчике урона.",
		["Text size"] = "Размер текста",
		["Scale of the text inside the damage meter."] = "Масштаб текста внутри счётчика урона.",
	},
	koKR = {
		["Style Blizzard damage meter"] = "블리자드 미터기 스타일 적용",
		["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] =
			"블리자드 기본 피해량 미터기 창에 AzerothRoute 테마의 어두운 배경, 테두리, 매끄러운 막대 스타일을 적용합니다.",
		["Clean header backdrop"] = "깔끔한 헤더 배경",
		["Replace Blizzard's default header art with a flat dark header matching your active skin."] =
			"블리자드 기본 헤더 이미지를 현재 스킨에 맞는 평면 어두운 헤더로 바꿉니다.",
		["Header divider"] = "헤더 구분선",
		["Show a crisp accent line separating the header from the bars."] =
			"헤더와 막대 사이에 선명한 강조 구분선을 표시합니다.",
		["Satin flat bars"] = "매끄러운 평면 막대",
		["Replace Blizzard's default bar texture with a crisp satin bar finish."] =
			"블리자드 기본 막대 텍스처를 깔끔한 새틴 마감으로 교체합니다.",
		["Bar borders"] = "막대 테두리",
		["Draw a subtle skin-accent border around each meter bar."] =
			"각 미터기 막대 주위에 스킨 강조 색상의 얇은 테두리를 그립니다.",
		["Bar height"] = "막대 높이",
		["Height of each player bar in the damage meter."] = "피해량 미터기에서 각 플레이어 막대의 높이입니다.",
		["Text size"] = "글꼴 크기",
		["Scale of the text inside the damage meter."] = "피해량 미터기 내부 텍스트 크기 비율입니다.",
	},
	zhCN = {
		["Style Blizzard damage meter"] = "美化暴雪伤害统计",
		["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] =
			"使用 AzerothRoute 当前皮肤美化暴雪内置伤害统计窗口，提供深色背景、边框与平滑计量条。",
		["Clean header backdrop"] = "简洁标题背景",
		["Replace Blizzard's default header art with a flat dark header matching your active skin."] =
			"将暴雪默认标题栏背景替换为匹配当前皮肤的深色扁平风格。",
		["Header divider"] = "标题分隔线",
		["Show a crisp accent line separating the header from the bars."] =
			"在标题栏与计量条之间显示一条清晰的主题强调分隔线。",
		["Satin flat bars"] = "平滑扁平计量条",
		["Replace Blizzard's default bar texture with a crisp satin bar finish."] =
			"将暴雪默认计量条材质替换为清晰的平滑质感。",
		["Bar borders"] = "计量条边框",
		["Draw a subtle skin-accent border around each meter bar."] =
			"在每条统计栏周围绘制细致的主题配色边框。",
		["Bar height"] = "计量条高度",
		["Height of each player bar in the damage meter."] = "伤害统计中每名玩家计量条的高度。",
		["Text size"] = "文字大小",
		["Scale of the text inside the damage meter."] = "伤害统计窗口内文字的缩放比例。",
	},
	zhTW = {
		["Style Blizzard damage meter"] = "美化暴雪傷害統計",
		["Skins Blizzard's built-in Damage Meter windows with AzerothRoute's active look, crisp dark backdrop, borders and satin bars."] =
			"使用 AzerothRoute 目前外觀美化暴雪內建傷害統計視窗，提供深色背景、邊框與柔滑計量條。",
		["Clean header backdrop"] = "簡潔標題背景",
		["Replace Blizzard's default header art with a flat dark header matching your active skin."] =
			"將暴雪預設標題列背景替換為符合目前外觀的深色扁平樣式。",
		["Header divider"] = "標題分隔線",
		["Show a crisp accent line separating the header from the bars."] =
			"在標題列與計量條之間顯示一條清晰的主題強調分隔線。",
		["Satin flat bars"] = "柔滑扁平計量條",
		["Replace Blizzard's default bar texture with a crisp satin bar finish."] =
			"將暴雪預設計量條材質替換為清晰的柔滑質感。",
		["Bar borders"] = "計量條邊框",
		["Draw a subtle skin-accent border around each meter bar."] =
			"在每條統計欄周圍繪製細緻的主題配色邊框。",
		["Bar height"] = "計量條高度",
		["Height of each player bar in the damage meter."] = "傷害統計中每位玩家計量條的高度。",
		["Text size"] = "文字大小",
		["Scale of the text inside the damage meter."] = "傷害統計視窗內文字的縮放比例。",
	},
}
NATIVE_METER_LOCALES.esES = NATIVE_METER_LOCALES.es
NATIVE_METER_LOCALES.esMX = NATIVE_METER_LOCALES.es

local INSTALLER_LOCALES = {
	es = {
		["Interface"] = "Interfaz",
		["Optional AzerothRoute frames and skins for your game interface."] =
			"Marcos opcionales y skins de AzerothRoute para la interfaz de tu juego.",
		["Highlights nearby quest objects, herbs and ore veins when you face them."] =
			"Resalta objetos de misión, hierbas y vetas de mineral cercanos cuando los miras.",
		["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."] =
			"Mantiene los destellos dorados clásicos de botín en objetos de misión del suelo, incluso si un ajuste gráfico intenta apagarlos.",
		["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."] =
			"Juega Rune Fall, Sky Patrol o Gem Bazaar en vuelos de más de un minuto, o cuando quieras con /ar arcade.",
		["More looks"] = "Más aspectos",
	},
	deDE = {
		["Interface"] = "Oberfläche",
		["Optional AzerothRoute frames and skins for your game interface."] =
			"Optionale AzerothRoute-Fenster und -Designs für deine Spieloberfläche.",
		["Make world objects glow"] = "Weltobjekte hervorheben",
		["Highlights nearby quest objects, herbs and ore veins when you face them."] =
			"Hebt nahe Questobjekte, Kräuter und Erzadern hervor, wenn du sie ansiehst.",
		["Quest item loot sparkles"] = "Beutefunkeln für Questobjekte",
		["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."] =
			"Behält das klassische goldene Beutefunkeln auf Questobjekten am Boden bei, auch wenn eine Grafikeinstellung es ausschalten will.",
		["Offer a game on long flights"] = "Spiel auf langen Flügen anbieten",
		["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."] =
			"Spiele Rune Fall, Sky Patrol oder Gem Bazaar auf Flügen über einer Minute oder jederzeit mit /ar arcade.",
		["More looks"] = "Weitere Designs",
	},
	frFR = {
		["Interface"] = "Interface",
		["Optional AzerothRoute frames and skins for your game interface."] =
			"Cadres et habillages optionnels d'AzerothRoute pour votre interface de jeu.",
		["Make world objects glow"] = "Faire briller les objets du monde",
		["Highlights nearby quest objects, herbs and ore veins when you face them."] =
			"Met en surbrillance les objets de quête, herbes et filons de minerai proches lorsque vous leur faites face.",
		["Quest item loot sparkles"] = "Scintillement de butin sur les objets de quête",
		["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."] =
			"Conserve le scintillement doré classique sur les objets de quête au sol, même si un réglage graphique tente de le désactiver.",
		["Offer a game on long flights"] = "Proposer un jeu sur les longs trajets",
		["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."] =
			"Jouez à Rune Fall, Sky Patrol ou Gem Bazaar sur les vols de plus d'une minute, ou à tout moment avec /ar arcade.",
		["More looks"] = "Plus d'apparences",
	},
	ptBR = {
		["Interface"] = "Interface",
		["Optional AzerothRoute frames and skins for your game interface."] =
			"Quadros e visuais opcionais do AzerothRoute para a interface do seu jogo.",
		["Make world objects glow"] = "Fazer objetos do mundo brilharem",
		["Highlights nearby quest objects, herbs and ore veins when you face them."] =
			"Destaca objetos de missão, ervas e veios de minério próximos quando você olha para eles.",
		["Quest item loot sparkles"] = "Brilho clássico em itens de missão",
		["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."] =
			"Mantém o brilho dourado clássico nos objetos de missão no chão, mesmo que uma predefinição gráfica tente desativá-lo.",
		["Offer a game on long flights"] = "Oferecer um jogo em voos longos",
		["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."] =
			"Jogue Rune Fall, Sky Patrol ou Gem Bazaar em voos com mais de um minuto, ou a qualquer momento com /ar arcade.",
		["More looks"] = "Mais visuais",
	},
	ruRU = {
		["Interface"] = "Интерфейс",
		["Optional AzerothRoute frames and skins for your game interface."] =
			"Необязательные рамки и оформление AzerothRoute для вашего игрового интерфейса.",
		["Make world objects glow"] = "Подсвечивать объекты в мире",
		["Highlights nearby quest objects, herbs and ore veins when you face them."] =
			"Подсвечивает ближайшие объекты заданий, траву и рудные жилы, когда вы смотрите на них.",
		["Quest item loot sparkles"] = "Искры добычи на предметах заданий",
		["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."] =
			"Сохраняет классическое золотое мерцание на предметах заданий на земле, даже если настройки графики пытаются его отключить.",
		["Offer a game on long flights"] = "Предлагать игру на долгих перелётах",
		["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."] =
			"Играйте в Rune Fall, Sky Patrol или Gem Bazaar во время перелётов дольше минуты или в любое время командой /ar arcade.",
		["More looks"] = "Другие темы",
	},
	koKR = {
		["Interface"] = "인터페이스",
		["Optional AzerothRoute frames and skins for your game interface."] =
			"게임 인터페이스를 위한 선택적 AzerothRoute 프레임과 스킨입니다.",
		["Make world objects glow"] = "월드 오브젝트 강조 표시",
		["Highlights nearby quest objects, herbs and ore veins when you face them."] =
			"바라보는 방향 근처의 퀘스트 오브젝트, 약초, 광맥을 강조 표시합니다.",
		["Quest item loot sparkles"] = "퀘스트 아이템 전리품 반짝임",
		["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."] =
			"그래픽 설정이 끄려고 해도 바닥의 퀘스트 오브젝트에 클래식 황금빛 반짝임을 유지합니다.",
		["Offer a game on long flights"] = "긴 비행 중 미니게임 제안",
		["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."] =
			"1분 이상 비행할 때나 /ar arcade 명령어로 언제든 Rune Fall, Sky Patrol, Gem Bazaar를 플레이하세요.",
		["More looks"] = "추가 외형",
	},
	zhCN = {
		["Interface"] = "界面",
		["Optional AzerothRoute frames and skins for your game interface."] =
			"为你的游戏界面提供可选的 AzerothRoute 框体与皮肤。",
		["Make world objects glow"] = "高亮世界物体",
		["Highlights nearby quest objects, herbs and ore veins when you face them."] =
			"当你面向附近的任务物体、草药或矿脉时将其高亮显示。",
		["Quest item loot sparkles"] = "任务物品经典闪光",
		["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."] =
			"即使图形预设尝试关闭，也保留地面任务物体上的经典金色拾取闪光。",
		["Offer a game on long flights"] = "长途飞行时推荐小游戏",
		["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."] =
			"在超过一分钟的飞行途中随时游玩 Rune Fall、Sky Patrol 或 Gem Bazaar，或使用 /ar arcade 打开。",
		["More looks"] = "更多外观",
	},
	zhTW = {
		["Interface"] = "介面",
		["Optional AzerothRoute frames and skins for your game interface."] =
			"為你的遊戲介面提供可選的 AzerothRoute 框架與外觀。",
		["Make world objects glow"] = "高亮世界物件",
		["Highlights nearby quest objects, herbs and ore veins when you face them."] =
			"當你面向附近的任務物件、草藥或礦脈時將其高亮顯示。",
		["Quest item loot sparkles"] = "任務物品經典閃光",
		["Keeps classic golden loot sparkles on ground quest objects, even if a graphics preset tries to turn them off."] =
			"即使圖形預設嘗試關閉，也保留地面任務物件上的經典金色拾取閃光。",
		["Offer a game on long flights"] = "長途飛行時推薦小遊戲",
		["Play Rune Fall, Sky Patrol or Gem Bazaar on flights over a minute, or anytime with /ar arcade."] =
			"在超過一分鐘的飛行途中隨時遊玩 Rune Fall、Sky Patrol 或 Gem Bazaar，或使用 /ar arcade 開啟。",
		["More looks"] = "更多外觀",
	},
}
INSTALLER_LOCALES.esES = INSTALLER_LOCALES.es
INSTALLER_LOCALES.esMX = INSTALLER_LOCALES.es

local UF_CAST_LOCALES = {
	es = {
		["Target & focus cast bars"] = "Barras de lanzamiento de objetivo y foco",
		["Show spell cast and channel bars beneath the target and focus frames."] =
			"Muestra las barras de lanzamiento y canalización de hechizos debajo de los marcos de objetivo y foco.",
		["Target cast bar"] = "Barra de lanzamiento del objetivo",
		["Focus cast bar"] = "Barra de lanzamiento del foco",
	},
	deDE = {
		["Target & focus cast bars"] = "Ziel- & Fokus-Zauberleisten",
		["Show spell cast and channel bars beneath the target and focus frames."] =
			"Zeigt Zauber- und Kanalisierungsleisten unter dem Ziel- und Fokusfenster an.",
		["Target cast bar"] = "Ziel-Zauberleiste",
		["Focus cast bar"] = "Fokus-Zauberleiste",
	},
	frFR = {
		["Target & focus cast bars"] = "Barres d'incantation cible et focalisation",
		["Show spell cast and channel bars beneath the target and focus frames."] =
			"Affiche les barres d'incantation et de canalisation sous les cadres de cible et de focalisation.",
		["Target cast bar"] = "Barre d'incantation de la cible",
		["Focus cast bar"] = "Barre d'incantation de la focalisation",
	},
	ptBR = {
		["Target & focus cast bars"] = "Barras de lançamento de alvo e foco",
		["Show spell cast and channel bars beneath the target and focus frames."] =
			"Mostra as barras de lançamento e canalização abaixo dos quadros de alvo e foco.",
		["Target cast bar"] = "Barra de lançamento do alvo",
		["Focus cast bar"] = "Barra de lançamento do foco",
	},
	ruRU = {
		["Target & focus cast bars"] = "Полосы заклинаний цели и фокуса",
		["Show spell cast and channel bars beneath the target and focus frames."] =
			"Показывает полосы чтения и поддержания заклинаний под рамками цели и фокуса.",
		["Target cast bar"] = "Полоса заклинаний цели",
		["Focus cast bar"] = "Полоса заклинаний фокуса",
	},
	koKR = {
		["Target & focus cast bars"] = "대상 및 주시 대상 시전 바",
		["Show spell cast and channel bars beneath the target and focus frames."] =
			"대상 및 주시 대상 프레임 아래에 주문 시전 및 정신 집중 바를 표시합니다.",
		["Target cast bar"] = "대상 시전 바",
		["Focus cast bar"] = "주시 대상 시전 바",
	},
	zhCN = {
		["Target & focus cast bars"] = "目标与焦点施法条",
		["Show spell cast and channel bars beneath the target and focus frames."] =
			"在目标和焦点框体下方显示法术施放与引导条。",
		["Target cast bar"] = "目标施法条",
		["Focus cast bar"] = "焦点施法条",
	},
	zhTW = {
		["Target & focus cast bars"] = "目標與專注目標施法條",
		["Show spell cast and channel bars beneath the target and focus frames."] =
			"在目標與專注目標框架下方顯示法術施放與引導條。",
		["Target cast bar"] = "目標施法條",
		["Focus cast bar"] = "專注目標施法條",
	},
}
UF_CAST_LOCALES.esES = UF_CAST_LOCALES.es
UF_CAST_LOCALES.esMX = UF_CAST_LOCALES.es

local loc = GetLocale and GetLocale()
if loc == "esMX" or loc == "esES" then
	for k, v in pairs(ES) do L[k] = v end
end
if loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end
if loc and CHAT_METERS_LOCALES[loc] then
	for k, v in pairs(CHAT_METERS_LOCALES[loc]) do L[k] = v end
end
if loc and NATIVE_METER_LOCALES[loc] then
	for k, v in pairs(NATIVE_METER_LOCALES[loc]) do L[k] = v end
end
if loc and INSTALLER_LOCALES[loc] then
	for k, v in pairs(INSTALLER_LOCALES[loc]) do L[k] = v end
end
if loc and UF_CAST_LOCALES[loc] then
	for k, v in pairs(UF_CAST_LOCALES[loc]) do L[k] = v end
end
