-- Gathering routes strings (Core/Routes.lua, UI/Routes.lua, Options; odd/tasks/zygor-more.md S6, S7). Original
-- AzerothRoute code (GPL-3.0-only). English is the key, the other 8 languages are the LOCALES table below, applied to
-- ns.L at load.

local ADDON, ns = ...
local L = ns.L

local LOCALES = {
	es = {
		["Fishing"] = "Pesca",
		["Fishing routes"] = "Rutas de pesca",
		["Include Fishing pool loops on the Gathering routes and Gold guide pages, picked by zone level for your character."] = "Incluye circuitos de bancos de peces en las páginas de Rutas de recolección y Guía de oro, elegidos por el nivel de zona para tu personaje.",
		["Levels %d–%d"] = "Niveles %d–%d",
		["Loops of herb, ore and fishing pool spots, followed with the arrow"] = "Circuitos de hierbas, vetas y bancos de peces, siguiendo la flecha",
		["Learn Herbalism, Mining or Fishing to get gathering routes."] = "Aprende Herboristería, Minería o Pesca para tener rutas de recolección.",
		["A spot is where a node or pool can spawn, not a promise one is up. Find Herbs or Find Minerals on the minimap shows the herbs and veins that are."] = "Un punto es donde puede aparecer un nodo o un banco, no una promesa de que esté ahí. Buscar hierbas o Buscar minerales en el minimapa muestra las hierbas y vetas que están.",
		["Route: %s (%d of %d)"] = "Ruta: %s (%d de %d)",
	},
	deDE = {
		["Fishing"] = "Angeln",
		["Fishing routes"] = "Angelrouten",
		["Include Fishing pool loops on the Gathering routes and Gold guide pages, picked by zone level for your character."] = "Fügt Fischschwarm-Schleifen auf den Seiten Sammelrouten und Goldleitfaden hinzu, gewählt nach Zonenstufe für deinen Charakter.",
		["Levels %d–%d"] = "Stufen %d–%d",
		["Loops of herb, ore and fishing pool spots, followed with the arrow"] = "Schleifen aus Kräuter-, Erz- und Fischschwarm-Punkten, dem Pfeil nach",
		["Learn Herbalism, Mining or Fishing to get gathering routes."] = "Lerne Kräuterkunde, Bergbau oder Angeln, um Sammelrouten zu erhalten.",
		["A spot is where a node or pool can spawn, not a promise one is up. Find Herbs or Find Minerals on the minimap shows the herbs and veins that are."] = "Ein Punkt zeigt, wo ein Vorkommen oder Schwarm erscheinen kann, kein Versprechen, dass er da ist. Kräutersuche oder Mineraliensuche auf der Minikarte zeigt aktive Kräuter und Erze.",
		["Route: %s (%d of %d)"] = "Route: %s (%d von %d)",
	},
	frFR = {
		["Fishing"] = "Pêche",
		["Fishing routes"] = "Routes de pêche",
		["Include Fishing pool loops on the Gathering routes and Gold guide pages, picked by zone level for your character."] = "Inclut les boucles de bancs de poissons sur les pages Routes de collecte et Guide de l'or, choisies selon le niveau de zone pour votre personnage.",
		["Levels %d–%d"] = "Niveaux %d–%d",
		["Loops of herb, ore and fishing pool spots, followed with the arrow"] = "Boucles de points d'herbes, de minerais et de bancs de poissons, suivies à la flèche",
		["Learn Herbalism, Mining or Fishing to get gathering routes."] = "Apprenez l'herboristerie, le minage ou la pêche pour obtenir des routes de collecte.",
		["A spot is where a node or pool can spawn, not a promise one is up. Find Herbs or Find Minerals on the minimap shows the herbs and veins that are."] = "Un point indique où un gisement ou un banc peut apparaître, pas qu'il soit actif. Découverte d'herbes ou Découverte de gisements sur la minicarte montre ceux qui sont présents.",
		["Route: %s (%d of %d)"] = "Route : %s (%d sur %d)",
	},
	ptBR = {
		["Fishing"] = "Pesca",
		["Fishing routes"] = "Rotas de pesca",
		["Include Fishing pool loops on the Gathering routes and Gold guide pages, picked by zone level for your character."] = "Inclui circuitos de cardumes nas páginas Rotas de coleta e Guia de ouro, escolhidos pelo nível da zona para seu personagem.",
		["Levels %d–%d"] = "Níveis %d–%d",
		["Loops of herb, ore and fishing pool spots, followed with the arrow"] = "Circuitos de pontos de ervas, minérios e cardumes, seguidos pela seta",
		["Learn Herbalism, Mining or Fishing to get gathering routes."] = "Aprenda Herborismo, Mineração ou Pesca para obter rotas de coleta.",
		["A spot is where a node or pool can spawn, not a promise one is up. Find Herbs or Find Minerals on the minimap shows the herbs and veins that are."] = "Um ponto é onde um nó ou cardume pode surgir, não uma garantia de que esteja ativo. Localizar Ervas ou Localizar Minérios no minimapa mostra os que estão lá.",
		["Route: %s (%d of %d)"] = "Rota: %s (%d de %d)",
	},
	ruRU = {
		["Fishing"] = "Рыбная ловля",
		["Fishing routes"] = "Рыболовные маршруты",
		["Include Fishing pool loops on the Gathering routes and Gold guide pages, picked by zone level for your character."] = "Добавляет круговые маршруты по косякам рыбы на страницы маршрутов сбора и гида по золоту, подобранные по уровню зоны.",
		["Levels %d–%d"] = "Уровни %d–%d",
		["Loops of herb, ore and fishing pool spots, followed with the arrow"] = "Круги по точкам трав, руды и рыбных косяков, ведомые стрелкой",
		["Learn Herbalism, Mining or Fishing to get gathering routes."] = "Изучите травничество, горное дело или рыбную ловлю, чтобы получать маршруты сбора.",
		["A spot is where a node or pool can spawn, not a promise one is up. Find Herbs or Find Minerals on the minimap shows the herbs and veins that are."] = "Точка показывает, где может появиться ресурс или косяк, а не то, что он там сейчас есть. Поиск трав или Поиск минералов на миникарте показывает активные травы и жилы.",
		["Route: %s (%d of %d)"] = "Маршрут: %s (%d из %d)",
	},
	koKR = {
		["Fishing"] = "낚시",
		["Fishing routes"] = "낚시 경로",
		["Include Fishing pool loops on the Gathering routes and Gold guide pages, picked by zone level for your character."] = "캐릭터 레벨에 맞는 지역의 물고기 떼 순환 경로를 채집 경로 및 골드 가이드 페이지에 포함합니다.",
		["Levels %d–%d"] = "레벨 %d–%d",
		["Loops of herb, ore and fishing pool spots, followed with the arrow"] = "화살표를 따라 도는 약초, 광맥 및 물고기 떼 위치 순환",
		["Learn Herbalism, Mining or Fishing to get gathering routes."] = "채집 경로를 얻으려면 약초 채집, 채광 또는 낚시를 배우세요.",
		["A spot is where a node or pool can spawn, not a promise one is up. Find Herbs or Find Minerals on the minimap shows the herbs and veins that are."] = "지점은 채집물이나 물고기 떼가 생성될 수 있는 곳이며 항상 있다는 보장은 아닙니다. 미니맵의 약초 찾기나 광물 찾기가 실제 위치를 표시합니다.",
		["Route: %s (%d of %d)"] = "경로: %s (%d / %d)",
	},
	zhCN = {
		["Fishing"] = "钓鱼",
		["Fishing routes"] = "钓鱼路线",
		["Include Fishing pool loops on the Gathering routes and Gold guide pages, picked by zone level for your character."] = "在采集路线和金币指南页面中加入按角色等级挑选地区的鱼群循环路线。",
		["Levels %d–%d"] = "等级 %d–%d",
		["Loops of herb, ore and fishing pool spots, followed with the arrow"] = "草药、矿脉和鱼群点位的循环路线，跟随箭头前往",
		["Learn Herbalism, Mining or Fishing to get gathering routes."] = "学习草药学、采矿或钓鱼以获取采集路线。",
		["A spot is where a node or pool can spawn, not a promise one is up. Find Herbs or Find Minerals on the minimap shows the herbs and veins that are."] = "点位表示采集点或鱼群可能刷新的位置，并不保证此刻存在。小地图上的寻找草药或寻找矿物会显示当前存在的草药和矿脉。",
		["Route: %s (%d of %d)"] = "路线：%s（%d / %d）",
	},
	zhTW = {
		["Fishing"] = "釣魚",
		["Fishing routes"] = "釣魚路線",
		["Include Fishing pool loops on the Gathering routes and Gold guide pages, picked by zone level for your character."] = "在採集路線與金幣指南頁面中加入依角色等級挑選地區的魚群循環路線。",
		["Levels %d–%d"] = "等級 %d–%d",
		["Loops of herb, ore and fishing pool spots, followed with the arrow"] = "草藥、礦脈與魚群點位的循環路線，跟隨箭頭前往",
		["Learn Herbalism, Mining or Fishing to get gathering routes."] = "學習草藥學、採礦或釣魚以取得採集路線。",
		["A spot is where a node or pool can spawn, not a promise one is up. Find Herbs or Find Minerals on the minimap shows the herbs and veins that are."] = "點位表示採集點或魚群可能重生的位置，並不保證此刻存在。小地圖上的尋找草藥或尋找礦物會顯示目前存在的草藥與礦脈。",
		["Route: %s (%d of %d)"] = "路線：%s（%d / %d）",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if L and loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

local RT = {}
ns.RoutesText = RT
function RT.Locales() return LOCALES end
