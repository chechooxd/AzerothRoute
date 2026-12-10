-- The gold guide (odd/tasks/zygor-rest.md S4): what crafting pays and what the gathering routes pay per hour, from
-- the auction prices the addon already has (Core/Materials.lua's Price: searches, the full scan, Auctionator), with
-- its words in the client's language (English is the key, the other languages are the LOCALES table below, applied to
-- ns.L at load). UI/GoldGuide.lua draws the page. Original AzerothRoute code (GPL-3.0-only).
--
--   GoldGuide.Crafting() -> list, skipped   the known recipes of the professions the character still has, each with
--       every price known: { name, profession, item, made, cost, valueEach, value, profit, sellTo ("auction" |
--       "vendor"), age (seconds: its oldest auction price; 0 when only merchant prices), quality (the product's
--       AuctionScan.Quality), reagents = { { item, count, each, source ("auction" | "vendor") } } }, the best profit
--       first; skipped: the recipes left out for a missing price (a reagent's, or the product's auction price).
--   GoldGuide.Recipes() -> { [profession] = { count, line, t } }   what was read from the profession windows
--   GoldGuide.ReadRecipes() -> profession, count | nil   reads the open profession window's known recipes (the
--       window's TRADE_SKILL_SHOW and list updates call it); a recipe the window no longer shows (a collapsed
--       header) is kept.
--   GoldGuide.VendorPrice(item) -> copper each | nil   learned at merchants: unlimited stock, paid in gold
--   GoldGuide.ItemValue(item) -> each, sellTo, age | nil   what one sells for: the auction price less the house's cut,
--       or the merchant's price when that is more; nil with neither
--   GoldGuide.RouteKey(route) -> "map:line"
--   GoldGuide.PerHour(key) -> copper per hour, info { secs, nodes, nodesPerHour, enough, unpriced, items } | nil
--       measured from the player's own gathering on that route: the items looted from gathering nodes (Core/Gather.lua
--       knows their objects) while the route is followed (ROUTE_CHANGED), and the time it was followed; enough once
--       MIN_SECONDS were measured; unpriced: the items gathered that have no price.
--   GoldGuide.Locales() -> LOCALES
--   message GOLD_GUIDE_CHANGED
--
-- Stored: the recipes per character (AzerothRouteCharData.goldRecipes[profession] = { line, t, list = { [name] =
-- { item, made, reagents = { { item, count } } } } }); merchant prices (AzerothRouteDB.goldVendor[item] = { p, t })
-- and the routes' measures (AzerothRouteDB.goldRoutes[key] = { secs, nodes, items = { [item] = count } })
-- account-wide. Nothing here buys, crafts or sells.

local ADDON, ns = ...
local L = ns.L
if not L then return end

local LOCALES = {
	es = {
		["Gold guide"] = "Guía de oro",
		["What your crafts and your gathering routes pay, from the auction prices you have"] = "Lo que pagan tus fabricaciones y tus rutas de recolección, con los precios de subasta que tienes",
		["Crafting profit"] = "Rentabilidad de fabricar",
		["Gathering gold per hour"] = "Oro por hora recolectando",
		["Makes %d"] = "Hace %d",
		["Cost %s"] = "Coste %s",
		["Sells for %s"] = "Se vende por %s",
		["Merchant pays %s"] = "El mercader paga %s",
		["Profit %s"] = "Beneficio %s",
		["Loss %s"] = "Pérdida %s",
		["prices %s old"] = "precios de hace %s",
		["merchant prices"] = "precios de mercader",
		["history good"] = "historial bueno",
		["history fair"] = "historial aceptable",
		["history low"] = "historial escaso",
		["no history"] = "sin historial",
		["%d min"] = "%d min",
		["%d h"] = "%d h",
		["%d d"] = "%d d",
		["Open each of your profession windows once so the guide can read your recipes."] = "Abre una vez la ventana de cada profesión para que la guía lea tus recetas.",
		["No recipe has all its prices yet. Scan the Auction House or search the materials."] = "Ninguna receta tiene aún todos sus precios. Escanea la casa de subastas o busca los materiales.",
		["%d recipes left out: a material or the product has no price yet."] = "%d recetas fuera: un material o el producto aún no tiene precio.",
		["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."] = "Los precios de subasta son los últimos que tienes (escaneo completo o búsquedas), menos el 5 % de la casa. Los componentes que venden los mercaderes usan el precio que viste en un mercader.",
		["%s/h"] = "%s/h",
		["%d nodes/h"] = "%d nodos/h",
		["measured over %s"] = "medido en %s",
		["Measuring: %d of %d min"] = "Midiendo: %d de %d min",
		["Not measured yet: follow this route and gather."] = "Aún sin medir: sigue esta ruta y recolecta.",
		["%d items without a price"] = "%d objetos sin precio",
		["Follow"] = "Seguir",
		["Learn Herbalism or Mining to measure gold per hour on its routes."] = "Aprende Herboristería o Minería para medir el oro por hora en sus rutas.",
		["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."] = "El oro por hora se mide con tu propia recolección mientras sigues una ruta: los objetos de hierbas y vetas, y el tiempo en la ruta.",
	},
	deDE = {
		["Gold guide"] = "Goldleitfaden",
		["What your crafts and your gathering routes pay, from the auction prices you have"] = "Was deine Herstellung und deine Sammelrouten einbringen, nach den Auktionspreisen, die du hast",
		["Crafting profit"] = "Gewinn beim Herstellen",
		["Gathering gold per hour"] = "Gold pro Stunde beim Sammeln",
		["Makes %d"] = "Ergibt %d",
		["Cost %s"] = "Kosten %s",
		["Sells for %s"] = "Verkauf für %s",
		["Merchant pays %s"] = "Händler zahlt %s",
		["Profit %s"] = "Gewinn %s",
		["Loss %s"] = "Verlust %s",
		["prices %s old"] = "Preise %s alt",
		["merchant prices"] = "Händlerpreise",
		["history good"] = "Verlauf gut",
		["history fair"] = "Verlauf mittel",
		["history low"] = "Verlauf dünn",
		["no history"] = "kein Verlauf",
		["%d min"] = "%d Min.",
		["%d h"] = "%d Std.",
		["%d d"] = "%d T.",
		["Open each of your profession windows once so the guide can read your recipes."] = "Öffne jedes Berufsfenster einmal, damit der Leitfaden deine Rezepte lesen kann.",
		["No recipe has all its prices yet. Scan the Auction House or search the materials."] = "Noch kein Rezept hat alle Preise. Scanne das Auktionshaus oder suche die Materialien.",
		["%d recipes left out: a material or the product has no price yet."] = "%d Rezepte ausgelassen: ein Material oder das Produkt hat noch keinen Preis.",
		["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."] = "Auktionspreise sind die neuesten, die du hast (Vollscan oder Suchen), abzüglich 5 % Gebühr des Hauses. Reagenzien, die Händler verkaufen, nutzen den Preis, den du beim Händler gesehen hast.",
		["%s/h"] = "%s/Std.",
		["%d nodes/h"] = "%d Vorkommen/Std.",
		["measured over %s"] = "gemessen über %s",
		["Measuring: %d of %d min"] = "Messung: %d von %d Min.",
		["Not measured yet: follow this route and gather."] = "Noch nicht gemessen: folge dieser Route und sammle.",
		["%d items without a price"] = "%d Gegenstände ohne Preis",
		["Follow"] = "Folgen",
		["Learn Herbalism or Mining to measure gold per hour on its routes."] = "Lerne Kräuterkunde oder Bergbau, um Gold pro Stunde auf ihren Routen zu messen.",
		["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."] = "Gold pro Stunde wird aus deinem eigenen Sammeln gemessen, während du einer Route folgst: die Gegenstände aus Kräutern und Erzvorkommen und die Zeit auf der Route.",
	},
	frFR = {
		["Gold guide"] = "Guide de l'or",
		["What your crafts and your gathering routes pay, from the auction prices you have"] = "Ce que rapportent votre artisanat et vos routes de collecte, selon les prix d'enchères dont vous disposez",
		["Crafting profit"] = "Rentabilité de l'artisanat",
		["Gathering gold per hour"] = "Or par heure en collecte",
		["Makes %d"] = "Produit %d",
		["Cost %s"] = "Coût %s",
		["Sells for %s"] = "Se vend %s",
		["Merchant pays %s"] = "Le marchand paie %s",
		["Profit %s"] = "Bénéfice %s",
		["Loss %s"] = "Perte %s",
		["prices %s old"] = "prix d'il y a %s",
		["merchant prices"] = "prix marchands",
		["history good"] = "historique bon",
		["history fair"] = "historique correct",
		["history low"] = "historique faible",
		["no history"] = "pas d'historique",
		["%d min"] = "%d min",
		["%d h"] = "%d h",
		["%d d"] = "%d j",
		["Open each of your profession windows once so the guide can read your recipes."] = "Ouvrez une fois la fenêtre de chaque métier pour que le guide lise vos recettes.",
		["No recipe has all its prices yet. Scan the Auction House or search the materials."] = "Aucune recette n'a encore tous ses prix. Analysez l'hôtel des ventes ou cherchez les matériaux.",
		["%d recipes left out: a material or the product has no price yet."] = "%d recettes écartées : un matériau ou le produit n'a pas encore de prix.",
		["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."] = "Les prix d'enchères sont les plus récents dont vous disposez (analyse complète ou recherches), moins la commission de 5 % de l'hôtel. Les composants vendus par les marchands utilisent le prix vu chez un marchand.",
		["%s/h"] = "%s/h",
		["%d nodes/h"] = "%d gisements/h",
		["measured over %s"] = "mesuré sur %s",
		["Measuring: %d of %d min"] = "Mesure : %d sur %d min",
		["Not measured yet: follow this route and gather."] = "Pas encore mesuré : suivez cette route et récoltez.",
		["%d items without a price"] = "%d objets sans prix",
		["Follow"] = "Suivre",
		["Learn Herbalism or Mining to measure gold per hour on its routes."] = "Apprenez l'herboristerie ou le minage pour mesurer l'or par heure sur leurs routes.",
		["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."] = "L'or par heure est mesuré à partir de votre propre collecte pendant que vous suivez une route : les objets des herbes et des filons, et le temps passé sur la route.",
	},
	ptBR = {
		["Gold guide"] = "Guia de ouro",
		["What your crafts and your gathering routes pay, from the auction prices you have"] = "Quanto rendem suas criações e suas rotas de coleta, pelos preços de leilão que você tem",
		["Crafting profit"] = "Lucro de criação",
		["Gathering gold per hour"] = "Ouro por hora coletando",
		["Makes %d"] = "Produz %d",
		["Cost %s"] = "Custo %s",
		["Sells for %s"] = "Vende por %s",
		["Merchant pays %s"] = "O mercador paga %s",
		["Profit %s"] = "Lucro %s",
		["Loss %s"] = "Prejuízo %s",
		["prices %s old"] = "preços de %s atrás",
		["merchant prices"] = "preços de mercador",
		["history good"] = "histórico bom",
		["history fair"] = "histórico razoável",
		["history low"] = "histórico escasso",
		["no history"] = "sem histórico",
		["%d min"] = "%d min",
		["%d h"] = "%d h",
		["%d d"] = "%d d",
		["Open each of your profession windows once so the guide can read your recipes."] = "Abra uma vez a janela de cada profissão para que o guia leia suas receitas.",
		["No recipe has all its prices yet. Scan the Auction House or search the materials."] = "Nenhuma receita tem todos os preços ainda. Escaneie a casa de leilões ou pesquise os materiais.",
		["%d recipes left out: a material or the product has no price yet."] = "%d receitas de fora: um material ou o produto ainda não tem preço.",
		["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."] = "Os preços de leilão são os mais recentes que você tem (varredura completa ou buscas), menos a taxa de 5% da casa. Reagentes vendidos por mercadores usam o preço que você viu num mercador.",
		["%s/h"] = "%s/h",
		["%d nodes/h"] = "%d nós/h",
		["measured over %s"] = "medido em %s",
		["Measuring: %d of %d min"] = "Medindo: %d de %d min",
		["Not measured yet: follow this route and gather."] = "Ainda não medido: siga esta rota e colete.",
		["%d items without a price"] = "%d itens sem preço",
		["Follow"] = "Seguir",
		["Learn Herbalism or Mining to measure gold per hour on its routes."] = "Aprenda Herborismo ou Mineração para medir o ouro por hora nas rotas.",
		["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."] = "O ouro por hora é medido pela sua própria coleta enquanto segue uma rota: os itens de ervas e veios, e o tempo na rota.",
	},
	ruRU = {
		["Gold guide"] = "Гид по золоту",
		["What your crafts and your gathering routes pay, from the auction prices you have"] = "Сколько приносят ваше ремесло и маршруты сбора по известным вам ценам аукциона",
		["Crafting profit"] = "Прибыль от ремесла",
		["Gathering gold per hour"] = "Золото в час при сборе",
		["Makes %d"] = "Создаёт %d",
		["Cost %s"] = "Затраты %s",
		["Sells for %s"] = "Продаётся за %s",
		["Merchant pays %s"] = "Торговец платит %s",
		["Profit %s"] = "Прибыль %s",
		["Loss %s"] = "Убыток %s",
		["prices %s old"] = "цены %s назад",
		["merchant prices"] = "цены торговцев",
		["history good"] = "история хорошая",
		["history fair"] = "история средняя",
		["history low"] = "история скудная",
		["no history"] = "нет истории",
		["%d min"] = "%d мин",
		["%d h"] = "%d ч",
		["%d d"] = "%d дн",
		["Open each of your profession windows once so the guide can read your recipes."] = "Откройте окно каждой профессии один раз, чтобы гид прочитал ваши рецепты.",
		["No recipe has all its prices yet. Scan the Auction House or search the materials."] = "Ни у одного рецепта пока нет всех цен. Просканируйте аукцион или найдите материалы.",
		["%d recipes left out: a material or the product has no price yet."] = "Пропущено рецептов: %d — у материала или продукта ещё нет цены.",
		["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."] = "Цены аукциона — последние известные вам (полное сканирование или поиск), за вычетом 5% комиссии аукциона. Для реагентов, которые продают торговцы, берётся цена, увиденная у торговца.",
		["%s/h"] = "%s/ч",
		["%d nodes/h"] = "%d точек/ч",
		["measured over %s"] = "измерено за %s",
		["Measuring: %d of %d min"] = "Замер: %d из %d мин",
		["Not measured yet: follow this route and gather."] = "Ещё не измерено: пройдите этот маршрут и собирайте.",
		["%d items without a price"] = "Предметов без цены: %d",
		["Follow"] = "Идти",
		["Learn Herbalism or Mining to measure gold per hour on its routes."] = "Изучите травничество или горное дело, чтобы измерять золото в час на их маршрутах.",
		["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."] = "Золото в час измеряется по вашему собственному сбору, пока вы идёте по маршруту: предметы из трав и жил и время на маршруте.",
	},
	koKR = {
		["Gold guide"] = "골드 가이드",
		["What your crafts and your gathering routes pay, from the auction prices you have"] = "보유한 경매 가격으로 본 제작과 채집 경로의 수익",
		["Crafting profit"] = "제작 수익",
		["Gathering gold per hour"] = "채집 시간당 골드",
		["Makes %d"] = "%d개 제작",
		["Cost %s"] = "비용 %s",
		["Sells for %s"] = "판매가 %s",
		["Merchant pays %s"] = "상인 매입가 %s",
		["Profit %s"] = "수익 %s",
		["Loss %s"] = "손실 %s",
		["prices %s old"] = "%s 전 가격",
		["merchant prices"] = "상인 가격",
		["history good"] = "기록 충분",
		["history fair"] = "기록 보통",
		["history low"] = "기록 부족",
		["no history"] = "기록 없음",
		["%d min"] = "%d분",
		["%d h"] = "%d시간",
		["%d d"] = "%d일",
		["Open each of your profession windows once so the guide can read your recipes."] = "가이드가 제조법을 읽을 수 있도록 각 전문 기술 창을 한 번씩 여세요.",
		["No recipe has all its prices yet. Scan the Auction House or search the materials."] = "아직 모든 가격을 가진 제조법이 없습니다. 경매장을 검색하거나 재료를 찾아보세요.",
		["%d recipes left out: a material or the product has no price yet."] = "제외된 제조법 %d개: 재료나 결과물에 아직 가격이 없습니다.",
		["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."] = "경매 가격은 보유한 최신 가격(전체 검색 또는 검색)에서 경매장 수수료 5%를 뺀 값입니다. 상인이 파는 재료는 상인에게서 본 가격을 씁니다.",
		["%s/h"] = "시간당 %s",
		["%d nodes/h"] = "시간당 채집물 %d개",
		["measured over %s"] = "%s 동안 측정",
		["Measuring: %d of %d min"] = "측정 중: %d/%d분",
		["Not measured yet: follow this route and gather."] = "아직 측정되지 않음: 이 경로를 따라 채집하세요.",
		["%d items without a price"] = "가격 없는 아이템 %d개",
		["Follow"] = "따라가기",
		["Learn Herbalism or Mining to measure gold per hour on its routes."] = "약초 채집이나 채광을 배우면 경로의 시간당 골드를 측정합니다.",
		["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."] = "시간당 골드는 경로를 따라가는 동안의 직접 채집으로 측정합니다: 약초와 광맥에서 얻은 아이템과 경로에서 보낸 시간입니다.",
	},
	zhCN = {
		["Gold guide"] = "金币指南",
		["What your crafts and your gathering routes pay, from the auction prices you have"] = "按你已有的拍卖价格，看制造和采集路线能赚多少",
		["Crafting profit"] = "制造利润",
		["Gathering gold per hour"] = "采集每小时金币",
		["Makes %d"] = "产出 %d",
		["Cost %s"] = "成本 %s",
		["Sells for %s"] = "售价 %s",
		["Merchant pays %s"] = "商人收购 %s",
		["Profit %s"] = "利润 %s",
		["Loss %s"] = "亏损 %s",
		["prices %s old"] = "价格为 %s 前",
		["merchant prices"] = "商人价格",
		["history good"] = "历史充足",
		["history fair"] = "历史一般",
		["history low"] = "历史较少",
		["no history"] = "无历史",
		["%d min"] = "%d 分钟",
		["%d h"] = "%d 小时",
		["%d d"] = "%d 天",
		["Open each of your profession windows once so the guide can read your recipes."] = "把每个专业的窗口各打开一次，指南才能读取你的配方。",
		["No recipe has all its prices yet. Scan the Auction House or search the materials."] = "还没有配方拥有全部价格。请扫描拍卖行或搜索材料。",
		["%d recipes left out: a material or the product has no price yet."] = "未列出 %d 个配方：某个材料或成品还没有价格。",
		["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."] = "拍卖价格是你已有的最新价格（完整扫描或搜索），扣除拍卖行 5% 的手续费。商人出售的材料按你在商人处看到的价格计算。",
		["%s/h"] = "%s/小时",
		["%d nodes/h"] = "每小时 %d 个采集点",
		["measured over %s"] = "测量时长 %s",
		["Measuring: %d of %d min"] = "测量中：%d / %d 分钟",
		["Not measured yet: follow this route and gather."] = "尚未测量：沿这条路线采集。",
		["%d items without a price"] = "%d 种物品没有价格",
		["Follow"] = "跟随",
		["Learn Herbalism or Mining to measure gold per hour on its routes."] = "学习草药学或采矿，即可测量其路线的每小时金币。",
		["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."] = "每小时金币根据你沿路线时自己的采集测量：草药和矿脉给出的物品，以及在路线上的时间。",
	},
	zhTW = {
		["Gold guide"] = "金幣指南",
		["What your crafts and your gathering routes pay, from the auction prices you have"] = "依你已有的拍賣價格，看製造和採集路線能賺多少",
		["Crafting profit"] = "製造利潤",
		["Gathering gold per hour"] = "採集每小時金幣",
		["Makes %d"] = "產出 %d",
		["Cost %s"] = "成本 %s",
		["Sells for %s"] = "售價 %s",
		["Merchant pays %s"] = "商人收購 %s",
		["Profit %s"] = "利潤 %s",
		["Loss %s"] = "虧損 %s",
		["prices %s old"] = "價格為 %s 前",
		["merchant prices"] = "商人價格",
		["history good"] = "歷史充足",
		["history fair"] = "歷史普通",
		["history low"] = "歷史較少",
		["no history"] = "無歷史",
		["%d min"] = "%d 分鐘",
		["%d h"] = "%d 小時",
		["%d d"] = "%d 天",
		["Open each of your profession windows once so the guide can read your recipes."] = "把每個專業的視窗各開啟一次，指南才能讀取你的配方。",
		["No recipe has all its prices yet. Scan the Auction House or search the materials."] = "還沒有配方擁有全部價格。請掃描拍賣場或搜尋材料。",
		["%d recipes left out: a material or the product has no price yet."] = "未列出 %d 個配方：某個材料或成品還沒有價格。",
		["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."] = "拍賣價格是你已有的最新價格（完整掃描或搜尋），扣除拍賣場 5% 的手續費。商人販售的材料按你在商人處看到的價格計算。",
		["%s/h"] = "%s/小時",
		["%d nodes/h"] = "每小時 %d 個採集點",
		["measured over %s"] = "測量時長 %s",
		["Measuring: %d of %d min"] = "測量中：%d / %d 分鐘",
		["Not measured yet: follow this route and gather."] = "尚未測量：沿這條路線採集。",
		["%d items without a price"] = "%d 種物品沒有價格",
		["Follow"] = "跟隨",
		["Learn Herbalism or Mining to measure gold per hour on its routes."] = "學習草藥學或採礦，即可測量其路線的每小時金幣。",
		["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."] = "每小時金幣依你沿路線時自己的採集測量：草藥和礦脈給出的物品，以及在路線上的時間。",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

local Compat = ns.Compat
local type, tonumber, pairs, ipairs, rawget, floor, max, sort = type, tonumber, pairs, ipairs, rawget, math.floor, math.max, table.sort

local GG = {}
ns.GoldGuide = GG

GG.CUT = 0.05 -- the Auction House's cut of a sale
GG.MIN_SECONDS = 600 -- a route's gold per hour is shown once this long was measured
GG.CAST_WINDOW = 5 -- seconds from a gathering cast to its loot (clients without the loot's source)
-- Herb Gathering, Mining and Fishing, every rank the clients have used.
local GATHER_SPELLS = {
	[2366] = true, [2368] = true, [3570] = true, [11993] = true, [28695] = true, [50300] = true, [74519] = true,
	[2575] = true, [2576] = true, [3564] = true, [10248] = true, [29354] = true, [50310] = true, [74517] = true,
	[7620] = true, [7731] = true, [7732] = true, [18248] = true, [33095] = true, [131474] = true, [131476] = true,
}

function GG.Locales() return LOCALES end

local function fn(f)
	if type(f) == "function" then return f end
	return nil
end

local function call(f, ...)
	f = fn(f)
	if not f then return nil end
	local ok, a, b, c, d, e, g, h, i = pcall(f, ...)
	if not ok then return nil end
	return a, b, c, d, e, g, h, i
end

local function readable(v)
	if Compat and Compat.Readable then return Compat.Readable(v) end
	return v
end

local function itemOf(link)
	link = readable(link)
	if type(link) ~= "string" then return nil end
	return tonumber(link:match("item:(%d+)"))
end

local function changed() ns.Fire("GOLD_GUIDE_CHANGED") end

local function db(key)
	local d = ns.DB()
	if type(d[key]) ~= "table" then d[key] = {} end
	return d[key]
end

local function charRecipes()
	local s = ns.CharState()
	if type(s.goldRecipes) ~= "table" then s.goldRecipes = {} end
	return s.goldRecipes
end

---------------------------------------------------------------------------
-- Prices
---------------------------------------------------------------------------

function GG.VendorPrice(item)
	local r = db("goldVendor")[item]
	return type(r) == "table" and tonumber(r.p) or nil
end

local function sellPrice(item)
	local C = rawget(_G, "C_Item")
	local get = (type(C) == "table" and fn(C.GetItemInfo)) or fn(rawget(_G, "GetItemInfo"))
	if not get then return nil end
	local res = { pcall(get, item) }
	if not res[1] then return nil end
	local p = tonumber(readable(res[12]))
	return p and p > 0 and p or nil
end

-- One unit at auction: each, age.
local function auction(item)
	local M = ns.Materials
	if not (M and M.Price) then return nil end
	local ok, total, info = pcall(M.Price, item, 1)
	if not (ok and type(total) == "number" and total > 0) then return nil end
	return total, type(info) == "table" and tonumber(info.age) or nil
end

function GG.ItemValue(item)
	local each, age = auction(item)
	local net = each and floor(each * (1 - GG.CUT)) or nil
	local sell = sellPrice(item)
	if sell and (not net or sell > net) then return sell, "vendor", nil end
	if net then return net, "auction", age end
	return nil
end

-- A reagent: the cheaper of the merchant's and the auction's.
local function reagentCost(item)
	local v = GG.VendorPrice(item)
	local a, age = auction(item)
	if v and (not a or v <= a) then return v, "vendor", nil end
	if a then return a, "auction", age end
	return nil
end

---------------------------------------------------------------------------
-- Merchants
---------------------------------------------------------------------------

local function learnMerchant()
	local n = tonumber((call(rawget(_G, "GetMerchantNumItems")))) or 0
	if n <= 0 then return end
	local store, now, learned = db("goldVendor"), Compat.Now(), false
	for i = 1, n do
		local item = tonumber(readable((call(rawget(_G, "GetMerchantItemID"), i))))
		if not item then item = itemOf((call(rawget(_G, "GetMerchantItemLink"), i))) end
		local _, _, price, quantity, available, _, _, extended = call(rawget(_G, "GetMerchantItemInfo"), i)
		local MF = rawget(_G, "C_MerchantFrame")
		if price == nil and type(MF) == "table" and fn(MF.GetItemInfo) then
			local info = call(MF.GetItemInfo, i)
			if type(info) == "table" then
				price, quantity, available, extended = info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
			end
		end
		price, quantity, available = tonumber(price), tonumber(quantity) or 1, tonumber(available)
		if item and price and price > 0 and quantity > 0 and available == -1 and not extended then
			store[item] = { p = floor(price / quantity + 0.5), t = now }
			learned = true
		end
	end
	if learned then changed() end
end

local merchantPending = false
local function merchantSoon()
	if merchantPending then return end
	merchantPending = true
	ns.After(0, function()
		merchantPending = false
		learnMerchant()
	end)
end
ns.RegisterEvent("MERCHANT_SHOW", merchantSoon)
ns.RegisterEvent("MERCHANT_UPDATE", merchantSoon)

---------------------------------------------------------------------------
-- Recipes: read from the open profession window
---------------------------------------------------------------------------

-- The modern client's recipes: C_TradeSkillUI's learned recipes and their schematics.
local function readModern(T)
	local base = call(T.GetBaseProfessionInfo)
	local name = type(base) == "table" and readable(base.professionName) or nil
	local line = type(base) == "table" and tonumber(base.professionID) or nil
	if type(name) ~= "string" or name == "" then name = line and Compat.GetSkillLineName and Compat.GetSkillLineName(line) end
	if not name then return nil end
	local out = {}
	local ids = call(T.GetAllRecipeIDs)
	for _, id in ipairs(type(ids) == "table" and ids or {}) do
		local info = call(T.GetRecipeInfo, id)
		local s = info and info.learned and not info.isRecraft and call(T.GetRecipeSchematic, id, false)
		local item = type(s) == "table" and tonumber(s.outputItemID)
		if item and type(info.name) == "string" then
			local reagents, ok = {}, true
			for _, slot in ipairs(type(s.reagentSlotSchematics) == "table" and s.reagentSlotSchematics or {}) do
				if slot.reagentType == nil or slot.reagentType == 1 then
					local r = type(slot.reagents) == "table" and slot.reagents[1]
					local rid, count = r and tonumber(r.itemID), tonumber(slot.quantityRequired)
					if not (rid and count and count > 0) then ok = false break end
					reagents[#reagents + 1] = { item = rid, count = count }
				end
			end
			if ok and #reagents > 0 then
				local lo, hi = tonumber(s.quantityMin) or 1, tonumber(s.quantityMax) or tonumber(s.quantityMin) or 1
				out[info.name] = { item = item, made = (lo + hi) / 2, reagents = reagents }
			end
		end
	end
	return name, line, out
end

-- The classic window's rows.
local function readClassic()
	local name = readable((call(rawget(_G, "GetTradeSkillLine"))))
	if type(name) ~= "string" or name == "" or name == "UNKNOWN" then return nil end
	local n = tonumber((call(rawget(_G, "GetNumTradeSkills")))) or 0
	local out = {}
	for i = 1, n do
		local rname, kind = call(rawget(_G, "GetTradeSkillInfo"), i)
		local item = kind ~= "header" and kind ~= "subheader" and itemOf((call(rawget(_G, "GetTradeSkillItemLink"), i)))
		if item and type(rname) == "string" then
			local reagents, ok = {}, true
			local count = tonumber((call(rawget(_G, "GetTradeSkillNumReagents"), i))) or 0
			for j = 1, count do
				local _, _, need = call(rawget(_G, "GetTradeSkillReagentInfo"), i, j)
				local rid = itemOf((call(rawget(_G, "GetTradeSkillReagentItemLink"), i, j)))
				need = tonumber(need)
				if not (rid and need and need > 0) then ok = false break end
				reagents[#reagents + 1] = { item = rid, count = need }
			end
			if ok and #reagents > 0 then
				local lo, hi = call(rawget(_G, "GetTradeSkillNumMade"), i)
				lo = tonumber(lo) or 1
				hi = tonumber(hi) or lo
				out[rname] = { item = item, made = (lo + hi) / 2, reagents = reagents }
			end
		end
	end
	return name, nil, out
end

function GG.ReadRecipes()
	local T = rawget(_G, "C_TradeSkillUI")
	local name, line, out
	if type(T) == "table" and fn(T.GetAllRecipeIDs) and fn(T.GetRecipeSchematic) then
		name, line, out = readModern(T)
	elseif fn(rawget(_G, "GetNumTradeSkills")) then
		name, line, out = readClassic()
	end
	if not (name and out) then return nil end
	local all = charRecipes()
	local p = all[name]
	if type(p) ~= "table" or type(p.list) ~= "table" then
		p = { list = {} }
		all[name] = p
	end
	p.line, p.t = line or p.line, Compat.Now()
	local n = 0
	for k, r in pairs(out) do p.list[k] = r end
	for _ in pairs(p.list) do n = n + 1 end
	changed()
	return name, n
end

function GG.Recipes()
	local out = {}
	for name, p in pairs(charRecipes()) do
		if type(p) == "table" and type(p.list) == "table" then
			local n = 0
			for _ in pairs(p.list) do n = n + 1 end
			out[name] = { count = n, line = p.line, t = p.t }
		end
	end
	return out
end

local readPending = false
local function readSoon()
	if readPending then return end
	readPending = true
	ns.After(0, function()
		readPending = false
		GG.ReadRecipes()
	end)
end
ns.RegisterEvent("TRADE_SKILL_SHOW", readSoon)
ns.RegisterEvent("TRADE_SKILL_LIST_UPDATE", readSoon)
ns.RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED", readSoon)

---------------------------------------------------------------------------
-- Crafting profit
---------------------------------------------------------------------------

local function stillHas(name, p)
	local rank = (p.line and Compat.GetSkillRank(p.line)) or Compat.GetSkillRank(name)
	return rank ~= nil
end

local function price(name, profession, r)
	local auctionEach, auctionAge = auction(r.item)
	if not auctionEach then return nil end
	local made = tonumber(r.made) or 1
	local cost, age, reagents = 0, auctionAge or 0, {}
	for _, g in ipairs(r.reagents) do
		local each, source, gAge = reagentCost(g.item)
		if not each then return nil end
		cost = cost + each * g.count
		if gAge and gAge > age then age = gAge end
		reagents[#reagents + 1] = { item = g.item, count = g.count, each = each, source = source }
	end
	local net = floor(auctionEach * (1 - GG.CUT))
	local sell = sellPrice(r.item)
	local valueEach, sellTo = net, "auction"
	if sell and sell > net then valueEach, sellTo = sell, "vendor" end
	local value = floor(valueEach * made)
	local S = ns.AuctionScan
	return {
		name = name, profession = profession, item = r.item, made = made, cost = cost, valueEach = valueEach,
		value = value, profit = value - cost, sellTo = sellTo, age = age,
		quality = S and S.Quality and S.Quality(r.item) or "none", reagents = reagents,
	}
end

function GG.Crafting()
	local list, skipped = {}, 0
	for profession, p in pairs(charRecipes()) do
		if type(p) == "table" and type(p.list) == "table" and stillHas(profession, p) then
			for name, r in pairs(p.list) do
				local e = type(r) == "table" and type(r.reagents) == "table" and price(name, profession, r)
				if e then list[#list + 1] = e else skipped = skipped + 1 end
			end
		end
	end
	sort(list, function(a, b)
		if a.profit ~= b.profit then return a.profit > b.profit end
		return a.name < b.name
	end)
	return list, skipped
end

---------------------------------------------------------------------------
-- Gold per hour on the gathering routes: measured while following one
---------------------------------------------------------------------------

function GG.RouteKey(route)
	if type(route) ~= "table" or not route.map then return nil end
	return tostring(route.map) .. ":" .. tostring(route.line or 0)
end

local live -- { key, start } while a route is followed
local seenNodes, seenOrder = {}, {}
local lastCast -- GetTime() of the last gathering cast (clients without the loot's source)

local function record(key, make)
	local all = db("goldRoutes")
	local r = all[key]
	if type(r) ~= "table" then
		if not make then return nil end
		r = { secs = 0, nodes = 0, items = {} }
		all[key] = r
	end
	if type(r.items) ~= "table" then r.items = {} end
	return r
end

local function closeLive()
	if not live then return end
	local r = record(live.key, true)
	r.secs = (tonumber(r.secs) or 0) + max(0, GetTime() - live.start)
	live = nil
end

ns.On("ROUTE_CHANGED", function(route)
	local key = GG.RouteKey(route)
	if live and live.key == key then return end
	closeLive()
	if key then
		live = { key = key, start = GetTime() }
		record(key, true)
	end
	changed()
end)
ns.RegisterEvent("PLAYER_LOGOUT", closeLive)

ns.RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spell)
	if unit == "player" and GATHER_SPELLS[tonumber(spell) or 0] then lastCast = GetTime() end
end)

local function objectId(guid)
	guid = readable(guid)
	if type(guid) ~= "string" then return nil end
	return tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
end

local function seen(guid)
	if seenNodes[guid] then return true end
	seenNodes[guid] = true
	seenOrder[#seenOrder + 1] = guid
	if #seenOrder > 200 then seenNodes[table.remove(seenOrder, 1)] = nil end
	return false
end

local function slotItem(slot)
	local item = itemOf((call(rawget(_G, "GetLootSlotLink"), slot)))
	local _, _, qty = call(rawget(_G, "GetLootSlotInfo"), slot)
	return item, tonumber(readable(qty)) or 1
end

function GG.NoteLoot()
	if not live then return 0 end
	local n = tonumber((call(rawget(_G, "GetNumLootItems")))) or 0
	if n <= 0 then return 0 end
	local G = ns.Gather
	local r = record(live.key, true)
	local nodes, got = 0, false
	local source = fn(rawget(_G, "GetLootSourceInfo"))
	if source then
		local fresh = {} -- the nodes first seen in this loot
		for slot = 1, n do
			local guid = call(source, slot)
			local id = objectId(guid)
			if id and G and G.KindOf and G.KindOf(id) then
				if fresh[guid] == nil then
					fresh[guid] = not seen(guid)
					if fresh[guid] then nodes = nodes + 1 end
				end
				if fresh[guid] then
					local item, qty = slotItem(slot)
					if item then r.items[item] = (r.items[item] or 0) + qty got = true end
				end
			end
		end
	else
		if not (lastCast and GetTime() - lastCast <= GG.CAST_WINDOW) then return 0 end
		lastCast = nil
		nodes = 1
		for slot = 1, n do
			local item, qty = slotItem(slot)
			if item then r.items[item] = (r.items[item] or 0) + qty got = true end
		end
	end
	r.nodes = (tonumber(r.nodes) or 0) + nodes
	if nodes > 0 or got then changed() end
	return nodes
end
ns.RegisterEvent("LOOT_OPENED", function() GG.NoteLoot() end)

function GG.PerHour(key)
	local r = key and record(key, false)
	if not r then return nil end
	local secs = tonumber(r.secs) or 0
	if live and live.key == key then secs = secs + max(0, GetTime() - live.start) end
	local total, unpriced, items = 0, 0, 0
	for item, count in pairs(r.items) do
		items = items + 1
		local each = GG.ItemValue(item)
		if each then total = total + each * count else unpriced = unpriced + 1 end
	end
	local nodes = tonumber(r.nodes) or 0
	local info = {
		secs = secs, nodes = nodes, enough = secs >= GG.MIN_SECONDS, unpriced = unpriced, items = items,
		nodesPerHour = secs > 0 and floor(nodes * 3600 / secs + 0.5) or 0,
	}
	return secs > 0 and floor(total * 3600 / secs) or 0, info
end
