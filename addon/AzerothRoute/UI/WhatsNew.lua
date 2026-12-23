-- What's new: a window in the welcome's look (UI/Welcome.lua's building
-- blocks), 600 wide and centred, that tells a player who updated what the
-- release changed for them. One page: a compact night hero (the band, the
-- haze, the Dipper and the emblem on the right) with "What's new in
-- AzerothRoute <version>" in Hero; the release's notes under hairlines, each a
-- glyph, a heading and its line, in a list that scrolls once it would make
-- the window taller than MAX_H; a footer with "Full notes: <site>" (text
-- only, and only with a SITE set) on the left, "Open the guide list" and
-- "Got it" on the right.
--
-- NOTES holds the releases' notes, newest first: a release with something to
-- tell adds an entry, and the window shows the newest.
--
-- Per account: AzerothRouteDB.whatsNewSeen, the version of the notes last shown.
-- The notes are about the addon, not one character, so a player with alts
-- reads them once. A fresh install (ns.IsNewAccount) gets Install, and
-- the newest notes are marked seen without showing; an account from before
-- this window (no flag) has updated, so its notes are due. At login they
-- open while the flag differs from the newest notes' version; opening sets
-- it, so a /reload or a logout with it still up does not bring it back.
--
-- It opens a few seconds after login, never in combat, during a cinematic,
-- in an instance or battleground, over the route choice, or while the
-- welcome is up or due: it waits for each to end (WELCOME_CLOSED,
-- PLAYER_REGEN_ENABLED, CINEMATIC_STOP, PLAYER_ENTERING_WORLD, the route
-- choice's close). /azerothroute whatsnew (SHOW_WHATSNEW) and About open it
-- again at any time out of combat.

local ADDON, ns = ...
local UI, Theme, W, Anim = ns.UI, ns.Theme, ns.Widgets, ns.Anim
local L = ns.L
local max = math.max

local WN = {}
UI.WhatsNew = WN

local function cmd(text)
	return "|c" .. Theme.Hex("text") .. text .. "|r"
end

-- A zone by its map ID in the client's language (Forever's new zones have
-- no name of AzerothRoute's own to translate).
local function zone(id, english)
	return ns.Compat.GetMapName(id) or english
end

local LOCALES_100 = {
	es = {
		["Pretty Tooltips and Tooltip Studio"] = "Pretty Tooltips y estudio de tooltips",
		["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."] = "Tooltips estructurados para objetos, mascotas/esbirros, unidades, hechizos, objetos del mundo, beneficios, misiones, macros y correo con tablas de subasta, GearScore/segunda especialización, barra de durabilidad y /ar tooltips.",
		["Aura Studio v2 and Adaptive Class Kits"] = "Aura Studio v2 y kits adaptativos de clase",
		["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."] = "Kits adaptativos para las nueve clases, 11 disparadores incluyendo temporizador de golpe, superposiciones de proc y marcas de acumulación, importación de WeakAuras/EverAuras y /ar auras.",
		["First stable release (1.0.0)"] = "Primera versión estable (1.0.0)",
		["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."] = "AzerothRoute sale de Beta con soporte completo y seguro en combate para WoW Forever 16001 en cuatro estilos visuales y diez idiomas.",
	},
	deDE = {
		["Pretty Tooltips and Tooltip Studio"] = "Pretty Tooltips und Tooltip-Studio",
		["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."] = "Strukturierte Tooltips für Gegenstände, Begleiter/Diener, Einheiten, Zauber, Objekte, Buffs, Quests, Makros und Post mit Auktionshaus-Tabellen, GearScore/Nebenspez., Haltbarkeitsleiste und /ar tooltips.",
		["Aura Studio v2 and Adaptive Class Kits"] = "Aura Studio v2 und adaptive Klassen-Kits",
		["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."] = "Adaptive Klassen-Kits für alle neun Klassen, 11 Auslöser inklusive Schwungtimer, Proc-Overlays und Stapelpunkten, WeakAuras/EverAuras-Import und /ar auras.",
		["First stable release (1.0.0)"] = "Erste stabile Version (1.0.0)",
		["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."] = "AzerothRoute verlässt die Beta-Phase mit vollständiger WoW Forever 16001 Kampf- und UI-Unterstützung in vier Designs und zehn Sprachen.",
	},
	frFR = {
		["Pretty Tooltips and Tooltip Studio"] = "Pretty Tooltips et studio d'infobulles",
		["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."] = "Infobulles structurées pour objets, familiers/serviteurs, unités, sorts, objets du monde, améliorations, quêtes, macros et courrier avec tableaux d'hôtel des ventes, GearScore/spé secondaire, barre de durabilité et /ar tooltips.",
		["Aura Studio v2 and Adaptive Class Kits"] = "Aura Studio v2 et kits adaptatifs de classe",
		["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."] = "Kits adaptatifs pour les neuf classes, 11 déclencheurs dont le timer d'attaque, overlays de proc et points d'accumulation, import WeakAuras/EverAuras et /ar auras.",
		["First stable release (1.0.0)"] = "Première version stable (1.0.0)",
		["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."] = "AzerothRoute quitte la phase Bêta avec une prise en charge complète et sécurisée en combat pour WoW Forever 16001, quatre thèmes et dix langues.",
	},
	ptBR = {
		["Pretty Tooltips and Tooltip Studio"] = "Pretty Tooltips e Estúdio de Tooltips",
		["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."] = "Tooltips estruturados para itens, ajudantes/lacaios, unidades, feitiços, objetos, bônus, missões, macros e correio com tabelas da Casa de Leilões, GearScore/segunda especialização, barra de durabilidade e /ar tooltips.",
		["Aura Studio v2 and Adaptive Class Kits"] = "Aura Studio v2 e kits adaptativos de classe",
		["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."] = "Kits adaptativos para todas as nove classes, 11 gatilhos incluindo temporizador de ataque, sobreposições de proc e marcadores de carga, importação WeakAuras/EverAuras e /ar auras.",
		["First stable release (1.0.0)"] = "Primeira versão estável (1.0.0)",
		["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."] = "AzerothRoute sai da fase Beta com suporte completo e seguro em combate para WoW Forever 16001 em quatro visuais e dez idiomas.",
	},
	ruRU = {
		["Pretty Tooltips and Tooltip Studio"] = "Pretty Tooltips и студия подсказок",
		["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."] = "Структурированные подсказки для предметов, питомцев, существ, заклинаний, объектов, эффектов, заданий, макросов и почты с таблицами аукциона, GearScore/второй специализацией, полосой прочности и /ar tooltips.",
		["Aura Studio v2 and Adaptive Class Kits"] = "Aura Studio v2 и адаптивные наборы классов",
		["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."] = "Адаптивные наборы для всех девяти классов, 11 триггеров включая таймер взмаха, оверлеи проков и индикаторы стаков, импорт WeakAuras/EverAuras и /ar auras.",
		["First stable release (1.0.0)"] = "Первый стабильный выпуск (1.0.0)",
		["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."] = "AzerothRoute выходит из беты с полной безопасной поддержкой боя и интерфейса WoW Forever 16001 в четырёх темах и на десяти языках.",
	},
	koKR = {
		["Pretty Tooltips and Tooltip Studio"] = "Pretty Tooltips 및 툴팁 스튜디오",
		["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."] = "아이템, 소환수/하수인, 대상, 주문, 오브젝트, 강화/약화 효과, 퀘스트, 매크로 및 우편용 구조화된 툴팁과 경매장 표, GearScore/보조 특성, 내구도 바 및 /ar tooltips를 제공합니다.",
		["Aura Studio v2 and Adaptive Class Kits"] = "Aura Studio v2 및 적응형 직업 키트",
		["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."] = "9개 직업 전체용 적응형 키트, 스윙 타이머를 포함한 11가지 트리거, 발동 오버레이 및 중첩 표시기, WeakAuras/EverAuras 가져오기 및 /ar auras를 지원합니다.",
		["First stable release (1.0.0)"] = "첫 정식 출시 (1.0.0)",
		["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."] = "AzerothRoute가 베타를 졸업하고 4가지 스킨과 10개 언어로 WoW Forever 16001 전투 및 UI를 완전하게 지원합니다.",
	},
	zhCN = {
		["Pretty Tooltips and Tooltip Studio"] = "Pretty Tooltips 与鼠标提示工作室",
		["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."] = "为物品、宠物/仆从、单位、法术、世界物件、增益、任务、宏与邮件提供结构化提示，包含拍卖行价格表、GearScore/副专精、耐久条及 /ar tooltips。",
		["Aura Studio v2 and Adaptive Class Kits"] = "Aura Studio v2 与自适应职业套装",
		["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."] = "全九大职业自适应光环套装、含平砍计时器的 11 种触发器、浮动触发光效与层数标记、WeakAuras/EverAuras 导入及 /ar auras。",
		["First stable release (1.0.0)"] = "首个稳定版本 (1.0.0)",
		["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."] = "AzerothRoute 正式脱离测试阶段，全面安全支持 WoW Forever 16001 战斗与界面、四套皮肤及十种语言。",
	},
	zhTW = {
		["Pretty Tooltips and Tooltip Studio"] = "Pretty Tooltips 與滑鼠提示工作室",
		["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."] = "為物品、寵物/僕從、單位、法術、世界物件、增益、任務、巨集與郵件提供結構化提示，包含拍賣場價格表、GearScore/副專精、耐久條與 /ar tooltips。",
		["Aura Studio v2 and Adaptive Class Kits"] = "Aura Studio v2 與自適應職業組合",
		["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."] = "全九大職業自適應光環組合、含揮擊計時器的 11 種觸發器、浮動觸發特效與層數標記、WeakAuras/EverAuras 匯入與 /ar auras。",
		["First stable release (1.0.0)"] = "首個穩定版本 (1.0.0)",
		["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."] = "AzerothRoute 正式脫離測試階段，完整安全支援 WoW Forever 16001 戰鬥與介面、四種外觀與十種語言。",
	},
}
LOCALES_100.esES = LOCALES_100.es
LOCALES_100.esMX = LOCALES_100.es

local LOCALES_090 = {
	es = {
		["Auction tools and Gold Guide"] = "Subasta y Guía de oro",
		["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."] = "Escaneos completos de subasta con historial de 15 días, pestaña Qué vender, paneles guiados de venta y compra, precios en descripciones y página de Guía de oro.",
		["Fishing routes, trainer panel and bank helper"] = "Rutas de pesca, instructor y panel de banco",
		["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."] = "Rutas de bancos de peces por nivel de zona, panel de hechizos en el instructor de clase, fabricación de pasos en un clic y panel de banco para retirar objetos de la guía.",
		["Off-spec tooltips, notice history and re-equip"] = "Otra espec en descripciones, historial de avisos y reequipar",
		["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."] = "Compara objetos con una segunda especialización en descripciones, consulta avisos guardados en /ar notices y reequipa tu equipo tras objetos de misión.",
		["Dungeon upgrades, 3D boss models and party sync"] = "Mejoras de mazmorras, modelos 3D de jefes y sincronización de grupo",
		["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."] = "Ordena mazmorras por mejoras de equipo, inspecciona modelos 3D rotables de jefes, previsualiza los PNJ del paso y sincroniza pasos con tu grupo.",
		["Classic skin overhaul and live Forever data"] = "Renovación del aspecto Clásico y datos en vivo de Forever",
		["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."] = "Arte moderno de Blizzard en el aspecto Clásico, panel de Talentos centrado en los árboles, Opciones ordenadas y datos en vivo de talentos, objetos y profesiones de WoW Forever.",
	},
	deDE = {
		["Auction tools and Gold Guide"] = "Auktionswerkzeuge und Goldführer",
		["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."] = "Vollständige Auktionshaus-Scans mit 15-Tage-Preisverlauf, Reiter „Was verkaufen“, geführten Verkaufs- und Kauffeldern, Tooltip-Preisen und einer Goldführer-Seite.",
		["Fishing routes, trainer panel and bank helper"] = "Angelrouten, Lehrerfenster und Bankhelfer",
		["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."] = "Fischschwarm-Routen nach Gebietsstufe, ein Zauberfenster beim Klassenlehrer, Schrittherstellung per Klick und ein Bankfenster für Guide-Gegenstände.",
		["Off-spec tooltips, notice history and re-equip"] = "Nebenspez.-Tooltips, Hinweisverlauf und Wiederanlegen",
		["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."] = "Gegenstände in Tooltips mit einer zweiten Spezialisierung vergleichen, gespeicherte Hinweise in /ar notices ansehen und Ausrüstung nach Questgegenständen automatisch wieder anlegen.",
		["Dungeon upgrades, 3D boss models and party sync"] = "Dungeon-Verbesserungen, 3D-Bossmodelle und Gruppensync",
		["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."] = "Dungeons nach Ausrüstungs-Verbesserungen sortieren, drehbare 3D-Bossmodelle ansehen, Schritt-NSCs anzeigen und Schritte mit der Gruppe abgleichen.",
		["Classic skin overhaul and live Forever data"] = "Überarbeitung des Classic-Stils und Live-Daten von Forever",
		["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."] = "Moderne Blizzard-Grafiken für den Classic-Stil, ein Talentfenster mit Fokus auf die Bäume, aufgeräumte Optionen sowie Live-Daten zu Talenten, Gegenständen und Berufen aus WoW Forever.",
	},
	frFR = {
		["Auction tools and Gold Guide"] = "Outils d'enchères et Guide d'or",
		["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."] = "Analyses complètes de l'hôtel des ventes avec historique sur 15 jours, onglet À vendre, panneaux guidés de vente et d'achat, prix en infobulle et page Guide d'or.",
		["Fishing routes, trainer panel and bank helper"] = "Routes de pêche, maître de classe et panneau de banque",
		["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."] = "Routes de bancs de poissons triées par niveau de zone, panneau de sorts au maître de classe, artisanat d'étape en un clic et panneau de banque pour retirer les objets du guide.",
		["Off-spec tooltips, notice history and re-equip"] = "Infobulles spé secondaire, historique des avis et rééquipement",
		["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."] = "Comparez les objets avec une seconde spécialisation en infobulle, consultez les avis dans /ar notices et rééquipez automatiquement votre équipement après un objet de quête.",
		["Dungeon upgrades, 3D boss models and party sync"] = "Améliorations en donjon, modèles 3D de boss et synchro de groupe",
		["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."] = "Classez les donjons par améliorations d'équipement, inspectez les modèles 3D orientables de boss, affichez le PNJ de l'étape et synchronisez vos étapes en groupe.",
		["Classic skin overhaul and live Forever data"] = "Refonte du thème Classique et données en direct de Forever",
		["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."] = "Graphismes Blizzard modernes pour le thème Classique, panneau Talents centré sur les arbres, Options réorganisées et données en direct des talents, objets et métiers de WoW Forever.",
	},
	ptBR = {
		["Auction tools and Gold Guide"] = "Ferramentas de leilão e Guia de ouro",
		["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."] = "Varreduras completas da casa de leilões com histórico de 15 dias, aba O que vender, painéis guiados de venda e compra, preços nas dicas e página Guia de ouro.",
		["Fishing routes, trainer panel and bank helper"] = "Rotas de pesca, painel de instrutor e ajudante do banco",
		["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."] = "Rotas de cardumes classificadas por nível de zona, painel de feitiços no instrutor de classe, criação de passos em um clique e painel de banco para retirar itens do guia.",
		["Off-spec tooltips, notice history and re-equip"] = "Dicas de especialização secundária, histórico de avisos e reequipar",
		["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."] = "Compare itens com uma segunda especialização nas dicas, consulte avisos salvos em /ar notices e reequipe automaticamente seu equipamento após itens de missão.",
		["Dungeon upgrades, 3D boss models and party sync"] = "Melhorias de masmorra, modelos 3D de chefes e sincronia de grupo",
		["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."] = "Ordene masmorras por melhorias de equipamento, inspecione modelos 3D giratórios de chefes, pré-visualize NPCs do passo e sincronize passos com seu grupo.",
		["Classic skin overhaul and live Forever data"] = "Renovação do visual Clássico e dados ao vivo de Forever",
		["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."] = "Arte moderna da Blizzard para o visual Clássico, painel de Talentos focado nas árvores, Opções organizadas e dados ao vivo de talentos, itens e profissões de WoW Forever.",
	},
	ruRU = {
		["Auction tools and Gold Guide"] = "Аукцион и руководство по золоту",
		["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."] = "Полное сканирование аукциона с 15-дневной историей цен, вкладкой «Что продать», панелями продажи и покупки, ценами в подсказках и страницей руководства по золоту.",
		["Fishing routes, trainer panel and bank helper"] = "Маршруты рыбалки, панель учителя и помощник банка",
		["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."] = "Маршруты косяков рыбы по уровню зон, панель заклинаний у учителя класса, создание предметов шага в один клик и панель банка для взятия нужных предметов.",
		["Off-spec tooltips, notice history and re-equip"] = "Вторая специализация, история уведомлений и перенадевание",
		["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."] = "Сравнивайте предметы со второй специализацией в подсказках, просматривайте сохранённые уведомления в /ar notices и автоматически возвращайте экипировку после квестовых предметов.",
		["Dungeon upgrades, 3D boss models and party sync"] = "Улучшения подземелий, 3D-модели боссов и синхронизация группы",
		["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."] = "Сортировка подземелий по улучшениям экипировки, поворотные 3D-модели боссов, предпросмотр НИП шага и синхронизация шагов с группой.",
		["Classic skin overhaul and live Forever data"] = "Обновление стиля Классика и живые данные Forever",
		["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."] = "Современное оформление Blizzard для стиля Классика, окно талантов с фокусом на ветках, упорядоченные настройки и актуальные данные талантов, предметов и профессий из WoW Forever.",
	},
	koKR = {
		["Auction tools and Gold Guide"] = "경매장 도구 및 골드 가이드",
		["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."] = "15일 가격 기록이 포함된 전체 경매장 스캔, 판매할 물품 탭, 안내 판매 및 구매 패널, 툴팁 가격, 골드 가이드 페이지를 제공합니다.",
		["Fishing routes, trainer panel and bank helper"] = "낚시 경로, 상급자 패널 및 은행 도우미",
		["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."] = "지역 레벨순 낚시 떼 경로, 직업 상급자 주문 패널, 원클릭 단계 제작, 가이드 아이템을 꺼내는 은행 패널을 추가합니다.",
		["Off-spec tooltips, notice history and re-equip"] = "보조 특성 툴팁, 알림 기록 및 재장착",
		["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."] = "툴팁에서 보조 특성과 장비를 비교하고, /ar notices에서 저장된 알림을 확인하며, 퀘스트 아이템 사용 후 기존 장비를 자동으로 다시 착용합니다.",
		["Dungeon upgrades, 3D boss models and party sync"] = "던전 업그레이드, 3D 우두머리 모델 및 파티 동기화",
		["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."] = "장비 업그레이드 기준으로 던전을 정렬하고, 회전 가능한 3D 우두머리 모델과 단계 NPC를 미리 보며, 파티원과 단계를 동기화합니다.",
		["Classic skin overhaul and live Forever data"] = "클래식 스킨 개편 및 실시간 Forever 데이터",
		["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."] = "클래식 스킨에 최신 Blizzard 아트를 적용하고, 트리 중심 특성 창과 정리된 설정, WoW Forever의 실시간 특성·아이템·제작 데이터를 사용합니다.",
	},
	zhCN = {
		["Auction tools and Gold Guide"] = "拍卖行工具与赚金指南",
		["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."] = "完整的拍卖行扫描与 15 天价格历史、待售物品标签页、引导出售与购买面板、鼠标提示价格以及赚金指南页面。",
		["Fishing routes, trainer panel and bank helper"] = "钓鱼路线、训练师面板与银行助手",
		["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."] = "按区域等级排序的鱼群采集路线、职业训练师法术面板、一键步骤制造以及取出指南所需物品的银行面板。",
		["Off-spec tooltips, notice history and re-equip"] = "副专精提示、通知历史与自动换回装备",
		["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."] = "在物品鼠标提示中对比第二专精、通过 /ar notices 查看已保存的通知，并在任务物品使用后自动换回原装备。",
		["Dungeon upgrades, 3D boss models and party sync"] = "地下城提升、3D 首领模型与小队同步",
		["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."] = "按装备提升排序地下城、查看可旋转的 3D 首领模型、预览步骤 NPC，并与小队同步步骤。",
		["Classic skin overhaul and live Forever data"] = "经典皮肤重制与 Forever 实时数据",
		["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."] = "经典皮肤采用现代 Blizzard 美术资源，天赋面板以天赋树为主，整理了设置选项，并直接读取 WoW Forever 的实时天赋、物品与专业数据。",
	},
	zhTW = {
		["Auction tools and Gold Guide"] = "拍賣場工具與賺金指南",
		["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."] = "完整的拍賣場掃描與 15 天價格歷史、待售物品分頁、引導出售與購買面板、滑鼠提示價格以及賺金指南頁面。",
		["Fishing routes, trainer panel and bank helper"] = "釣魚路線、訓練師面板與銀行助手",
		["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."] = "依區域等級排序的魚群採集路線、職業訓練師法術面板、一鍵步驟製造以及領取指南所需物品的銀行面板。",
		["Off-spec tooltips, notice history and re-equip"] = "副專精提示、通知紀錄與自動換回裝備",
		["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."] = "在物品滑鼠提示中比較第二專精、透過 /ar notices 瀏覽已保存的通知，並在任務物品不再需要後自動換回原裝備。",
		["Dungeon upgrades, 3D boss models and party sync"] = "地城提升、3D 首領模型與隊伍同步",
		["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."] = "依裝備提升排序地城、檢視可旋轉的 3D 首領模型、預覽步驟 NPC，並與隊伍同步步驟。",
		["Classic skin overhaul and live Forever data"] = "經典外觀翻新與 Forever 即時資料",
		["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."] = "經典外觀換上現代 Blizzard 美術樣式，天賦面板以天賦樹為主、整理設定分頁，並直接讀取 WoW Forever 的即時天賦、物品與專業資料。",
	},
}
LOCALES_090.esES = LOCALES_090.es
LOCALES_090.esMX = LOCALES_090.es
local loc090 = GetLocale and GetLocale()
if L and loc090 then
	if LOCALES_090[loc090] then for k, v in pairs(LOCALES_090[loc090]) do L[k] = v end end
	if LOCALES_100[loc090] then for k, v in pairs(LOCALES_100[loc090]) do L[k] = v end end
end

-- The releases' notes, newest first. Each note: its glyph and colour, its
-- heading and its line (a function, so the commands it names take the
-- theme's colours when shown), and the setting it is about when it has one
-- (`setting`, a settings key: the note opens the settings on it).
-- AzerothRoute's own release notes.
-- The newest release says 1.2.0 (from VERSION); older ones keep their number.
local NOTES = {
	{
		version = "1.2.0",
		notes = {
			{ glyph = "bolt", color = "accent", head = L["Weapon enchants, casts and totems"], setting = "auraStudio.enabled", text = function()
				return L["New Aura Studio triggers for any class: the oil, poison or imbue on your weapons, what you, your target or your focus are casting, and each totem."]
			end },
			{ glyph = "sliders", color = "accent", head = L["Marks on the aura bars"], setting = "auraStudio.enabled", text = function()
				return L["Write 0.4, 1.5 or 30% and the bar shows where to act: seconds left, an amount of your resource or a share of health."]
			end },
			{ glyph = "palette", color = "accent", head = L["Ready-made auras and a tidier list"], setting = "auraStudio.enabled", text = function()
				return L["A set for all classes and more for each one. Search your auras, move them inside their group and delete the empty groups."]
			end },
			{ glyph = "check", color = "success", head = L["Auras that keep counting in a fight"], text = function()
				return L["Cooldowns show their sweep and their seconds during a fight and after it, and the sound alerts play."]
			end },
		},
	},
	{
		version = "1.1.0",
		notes = {
			{ glyph = "icon-dungeon", color = "accent", head = L["Dungeon panel"], text = function()
				return L["Inside a dungeon: the bosses in order, which ones are down, their loot, the upgrades for you and your quests there. /ar bosses shows or hides it."]
			end },
			{ glyph = "icon-explore", color = "accent", head = L["Dungeon floor plans"], text = function()
				return L["Maps of 30 dungeons and raids with zoom, floors, bosses and your group, from the dungeon panel or /ar dungeonmap."]
			end },
			{ glyph = "guides", color = "accent", head = L["Every client language"], text = function()
				return L["The guides, the settings, the tooltips and the flight games are translated into every client language."]
			end },
			{ glyph = "check", color = "success", head = L["Clearer arrow, target list and auras"], text = function()
				return L["The arrow no longer points the wrong way, the target list names only creatures nearby, and auras on screen let the mouse through."]
			end },
		},
	},
	{
		version = "1.0.0",
		notes = {
			{ glyph = "palette", color = "accent", head = L["Pretty Tooltips and Tooltip Studio"], setting = "tooltips.enabled", text = function()
				return L["Structured tooltips for items, pets/minions, units, spells, objects, buffs, quests, macros and mail with Auction House tables, GearScore/off-spec, durability bar and /ar tooltips."]
			end },
			{ glyph = "bolt", color = "accent", head = L["Aura Studio v2 and Adaptive Class Kits"], setting = "auraStudio.enabled", text = function()
				return L["Adaptive class kits for all nine classes, 11 triggers including swing timer, floating proc overlays and stack pips, WeakAuras/EverAuras import, and /ar auras."]
			end },
			{ glyph = "check", color = "success", head = L["First stable release (1.0.0)"], text = function()
				return L["AzerothRoute graduates from Beta with full WoW Forever 16001 secret-safe combat and UI support across four skins and ten languages."]
			end },
		},
	},
	{
		version = "0.9.0",
		notes = {
			{ glyph = "guides", color = "accent", head = L["Auction tools and Gold Guide"], text = function()
				return L["Full auction house scans with 15-day price history, What to sell tab, guided selling and buying panels, tooltip prices, and a Gold Guide page."]
			end },
			{ glyph = "icon-collect", color = "accent", head = L["Fishing routes, trainer panel and bank helper"], setting = "professions.fishingRoutes", text = function()
				return L["Fishing pool routes ranked by zone level, a class trainer spell panel, one-click step crafting, and a bank panel to withdraw guide items."]
			end },
			{ glyph = "bolt", color = "accent", head = L["Off-spec tooltips, notice history and re-equip"], setting = "qol.noticeHistory", text = function()
				return L["Compare items against a second spec on tooltips, browse saved notices in /ar notices, and re-equip gear automatically after quest items."]
			end },
			{ glyph = "qol-target", color = "accent", head = L["Dungeon upgrades, 3D boss models and party sync"], text = function()
				return L["Rank dungeons by gear upgrades, inspect rotatable 3D boss models, preview step NPCs, and sync steps with your party."]
			end },
			{ glyph = "palette", color = "accent", head = L["Classic skin overhaul and live Forever data"], text = function()
				return L["Modern Blizzard art for the Classic skin, trees-first Talents panel, tidied Options, and live talent, item and craft data from WoW Forever."]
			end },
		},
	},
	{
		version = "0.8.0",
		notes = {
			{ glyph = "bolt", color = "accent", head = L["Aura Studio"], setting = "auraStudio.enabled", text = function()
				return L["Open the Aura Studio editor"]
			end },
			{ glyph = "sliders", color = "accent", head = L["Combat HUD"], setting = "auras.playerEnabled", text = function()
				return L["Player buffs, debuffs, class resources and cooldown styling."]
			end },
			{ glyph = "check", color = "success", head = L["Copy chat"], text = function()
				return L["Select text to copy, then press Ctrl+C."]
			end },
		},
	},
	{
		version = "0.7.0",
		notes = {
			{ glyph = "qol-target", color = "accent", head = L["Unit frames in combat"], text = function()
				return L["Target and focus buffs, debuffs and cast bars stay visible in combat, and the ones you cast are larger."]
			end },
			{ glyph = "sliders", color = "accent", head = L["More in the installer"], text = function()
				return L["A new Interface page, plus switches for object glow, loot sparkles and flight games."]
			end },
			{ glyph = "check", color = "success", head = L["Copy chat fix"], text = function()
				return L["The copy window keeps long chat inside its frame and scrolls."]
			end },
		},
	},
	{
		version = "0.6.0",
		notes = {
			{ glyph = "palette", color = "accent", head = L["A new look"], text = function()
				return L["Rounded windows and buttons, a flat header, blue buttons and switches, and Continue guide at the foot of the menu, in the style of the Battle.net app."]
			end },
			{ glyph = "icon-collect", color = "accent", head = L["Gathering routes"], text = function()
				return L["A new page in the menu: a loop of herb or ore spots for your Herbalism or Mining in the best zones, and the arrow takes you round it."]
			end },
			{ glyph = "hourglass", color = "accent", head = L["Race your best character"], text = function()
				return L["Leveling pace now compares every level with your fastest other character: a mark on the bar and how much faster or slower you were."]
			end },
			{ glyph = "icon-level", color = "accent", head = L["A card every 10 levels"], text = function()
				return L["At 20, 30, 40, 50 and 60: those ten levels' time, kills, quests and deaths, against your best character. At 60, your whole run."]
			end },
			{ glyph = "check", color = "success", head = L["Self-found, respected"], text = function()
				return L["Self-found characters no longer get auction house buys."]
			end },
		},
	},
	{
		version = "0.5.2",
		notes = {
			{ glyph = "check", color = "success", head = L["Options window fix"], text = function()
				return L["Resizing the Options window no longer shows an error."]
			end },
			{ glyph = "palette", color = "accent", head = L["WoW Forever's blue and gold"], text = function()
				return L["The Azeroth colours now match WoW Forever: night blue grounds, gold, and Forever blue for quests and the route."]
			end },
		},
	},
	{
		version = "0.5.1",
		notes = {
			{ glyph = "palette", color = "accent", head = L["WoW Forever's blue and gold"], text = function()
				return L["The Azeroth colours now match WoW Forever: night blue grounds, gold, and Forever blue for quests and the route."]
			end },
		},
	},
	{
		version = "0.5.0",
		notes = {
			{ glyph = "hourglass", color = "accent", head = L["Leveling pace"], text = function()
				return L["A new page in the menu: your XP per hour, the time to your next level and to 60 at your pace, and every level you played as a bar."]
			end },
		},
	},
	{
		version = "0.4.0",
		notes = {
			{ glyph = "icon-learn", color = "accent", head = L["Talent points, one click"], text = function()
				return L["After a level-up a card names your plan's next talent: Apply talents spends the point without opening anything."]
			end },
		},
	},
	{
		version = "0.3.0",
		notes = {
			{ glyph = "plus", color = "accent", head = L["Import your own talent plan"], text = function()
				return L["Paste an Icy Veins talent calculator link under Talents > Import a plan: it becomes a plan you can follow and apply, in the order of its points."]
			end },
		},
	},
	{
		version = "0.2.0",
		notes = {
			{ glyph = "icon-learn", color = "accent", head = L["Talent plans from Icy Veins"], text = function()
				return L["Every spec's leveling build from Icy Veins' WoW Forever guides, one point a level from 10 to 60."]
			end },
			{ glyph = "check", color = "success", head = L["Today's talent trees"], text = function()
				return L["Talents Forever added or changed, like Shieldsworn or Boot Knife, are in the plans and the trees."]
			end },
		},
	},
	{
		version = "0.1.0",
		notes = {
			{ glyph = "guides", color = "accent", head = L["The first AzerothRoute release"], text = function()
				return L["A new engine: leveling 1 to 60 for every race, class quests, professions, reputations, dungeons and rares."]
			end },
			{ glyph = "icon-goto", color = "accent", head = L["Your route, walked for you"], text = function()
				return L["The arrow takes real roads, the journey lists every flight and boat, and the map draws the way."]
			end },
			{ glyph = "icon-learn", color = "accent", head = L["Talent plans"], text = function()
				return L["A plan for every spec, pick by pick, and Apply talents to spend your points in order."]
			end },
			{ glyph = "palette", color = "accent", head = L["A new look"], text = function()
				return L["The Azeroth colours and the route mark, with every theme still in Options."]
			end },
		},
	},
}
WN.NOTES = NOTES
WN.LATEST = NOTES[1].version

local DELAY = 3 -- seconds after login: after the welcome's own delay, so a due welcome goes first
local MAX_H = 440 -- the window's height at most (its size with five notes); more notes scroll
local SITE = nil -- no website: the footer's "Full notes" line stays hidden

local F
local pending -- nil | "login" | "asked": waiting for the moment it may open
local hookedRC

local function seen()
	return ns.DB().whatsNewSeen == WN.LATEST
end

local function inCinematic()
	return (InCinematic and InCinematic()) or (IsInCinematicScene and IsInCinematicScene()) or false
end

local function welcomeBusy()
	local Wel = UI.Welcome
	return Wel and Wel.Busy and Wel.Busy() or false
end

local function routeChoiceUp()
	local RC = UI.RouteChoice
	return RC and RC.IsShown and RC.IsShown() or false
end

local function close()
	if F then F:Hide() end
end

-- The guide list on its home view: the open tabs, then "Suggested for you".
local function openGuideList()
	close()
	UI.ShowPicker()
	if UI.Picker and UI.Picker.SetView then UI.Picker.SetView("home") end
end

local function build()
	local K = UI.Welcome.Kit
	F = CreateFrame("Frame", "AzerothRouteWhatsNew", ns.UIParent)
	F:SetFrameStrata("DIALOG")
	F:SetToplevel(true)
	F:SetClampedToScreen(true)
	F:EnableMouse(true)
	F:SetMovable(true)
	F:SetWidth(K.WIDTH)
	F:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	F:Hide()
	Theme.Skin(F, "window")
	local function drag(frame)
		ns.DragWindow(frame, F)
	end
	drag(F)

	-- The hero: the night, the Dipper and the emblem on the right, the title
	-- on the 32 edge. It drags the window.
	local h = CreateFrame("Frame", nil, F)
	h:SetWidth(K.INNER)
	Anim.Anchor(h, "TOPLEFT", F, "TOPLEFT", 1, -1)
	if h.SetClipsChildren then h:SetClipsChildren(true) end
	drag(h)
	h.Sky = CreateFrame("Frame", nil, h)
	h.Sky:SetAllPoints(h)
	h.Night = K.night(h, h.Sky, 160, { haze = 0.8, band = 0.6, bottom = "bg" })
	K.dipper(h.Sky, 400, 52, 0.62, -8)
	K.emblem(h.Sky, 40, K.SIDE_X, K.SIDE_Y, 120, 44)
	h.Title = K.para(h.Sky, "hero", "text", K.CHERO_TEXT_W, 2)
	F.Hero = h

	-- The notes on the 32 edge, in a list that scrolls when they don't fit.
	local sf = W.Scroll(F)
	F.Scroll = sf
	local p = sf.Child
	p:SetWidth(K.CW)
	F.Body = p
	p.Notes = {}

	-- The ✕.
	F.Close = W.IconButton(F, "close", 28, L["Close"], close, 12)
	F.Close:SetPoint("TOPRIGHT", F, "TOPRIGHT", -12, -12)
	F.Close:SetFrameLevel(F:GetFrameLevel() + 40)
	W.FrameClose(F, F.Close)

	-- The footer: the notes' site on the left, the buttons on the right.
	local foot = CreateFrame("Frame", nil, F)
	foot:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", 1, 1)
	foot:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -1, 1)
	foot:SetHeight(K.FOOT_H)
	foot:SetFrameLevel(F:GetFrameLevel() + 30)
	W.Fill(foot, "footer")
	local rule = W.Divider(foot)
	rule:SetPoint("TOPLEFT", foot, "TOPLEFT", 0, 0)
	rule:SetPoint("TOPRIGHT", foot, "TOPRIGHT", 0, 0)
	F.Foot = foot
	F.Site = W.Text(foot, "note", "textMuted")
	F.Site:SetPoint("LEFT", foot, "LEFT", K.FOOT_PAD, 0)
	F.GotIt = W.Button(foot, L["Got it"], close, { primary = true })
	F.GotIt:SetPoint("RIGHT", foot, "RIGHT", -K.FOOT_PAD, 0)
	F.GuideList = W.Button(foot, L["Open the guide list"], openGuideList)
	F.GuideList:SetPoint("RIGHT", F.GotIt, "LEFT", -8, 0)

	if W.Rim then F.Rim = W.Rim(F) end
	F:SetScript("OnShow", function(self)
		Anim.To(self, "alpha", 0, 1, Anim.BASE, "out")
		Anim.Anchor(h, "TOPLEFT", F, "TOPLEFT", 1, -1)
		Anim.To(h, "alpha", 0, 1, Anim.BASE, "out")
		Anim.To(h, "offset", -8, 0, Anim.BASE, "out")
	end)
	ns.CloseOnEscape("AzerothRouteWhatsNew")
	WN.frame = F
	if ns.Gamepad and ns.Gamepad.Register then
		ns.Gamepad.Register(F, {
			initial = function(rows)
				for i, w in ipairs(rows) do if w == F.GotIt then return i end end
			end,
		})
	end
end

-- A note about a setting leads to it: the whole note answers the pointer
-- (the hover wash, a chevron on its heading's line) and a click opens the
-- settings on that setting's row (UI.ShowSetting), What's new closing. A
-- note with no setting stays text: no wash, no click.
local function linkNote(p, n, key)
	n.psSetting = key
	if not key then
		if n.Hit then n.Hit:Hide() end
		if n.Chevron then n.Chevron:Hide() end
		n.Link = nil
		return
	end
	if not n.Hit then
		local b = CreateFrame("Button", nil, p)
		W.Hover(b)
		b:SetScript("OnClick", function()
			local k = n.psSetting
			close()
			if k and UI.ShowSetting then UI.ShowSetting(k) end
		end)
		b:SetScript("OnEnter", function(self)
			W.Color(n.Chevron, "text")
			W.Tooltip(self, "ANCHOR_TOP", n.Head:GetText(), { L["Click to open this setting."] })
		end)
		b:SetScript("OnLeave", function(self)
			W.Color(n.Chevron, "textMuted")
			W.HideTooltip(self)
		end)
		n.Hit = b
		n.Chevron = W.Tex(p, "ARTWORK", "chevron-right", "textMuted")
		n.Chevron:SetSize(9, 9)
	end
	n.Link = n.Chevron
end

-- Lays the newest notes out; the window takes their height.
local function render()
	local K = UI.Welcome.Kit
	local entry = NOTES[1]
	local h, p = F.Hero, F.Body
	h.Title:SetText(L["What's new in AzerothRoute %s"]:format(entry.version))
	K.place(h.Title, K.EDGE, 40)
	local heroH = max(112, 40 + h.Title:GetStringHeight() + 28)
	h:SetHeight(heroH)

	for _, n in pairs(p.Notes) do
		K.layNote(p, n, 0, false)
		if n.Hit then n.Hit:Hide() end
	end
	local y = 0
	for i, note in ipairs(entry.notes) do
		local n = p.Notes[i]
		if not n then
			n = K.noteRow(p, note.glyph, note.color, note.head)
			p.Notes[i] = n
		end
		n.Head:SetText(note.head)
		n.Text:SetText(note.text())
		linkNote(p, n, note.setting)
		local top = y
		y = K.layNote(p, n, y, true)
		if note.setting then
			n.Hit:ClearAllPoints()
			n.Hit:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -top)
			n.Hit:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -top)
			n.Hit:SetHeight(max(1, y - top))
			n.Hit:Show()
		end
	end
	local bodyH = max(1, y - 10)
	local fixed = 1 + heroH + K.BOTTOM + K.FOOT_H + 1
	local viewH = math.min(bodyH, MAX_H - fixed)
	local sf = F.Scroll
	sf:ClearAllPoints()
	sf:SetPoint("TOPLEFT", F, "TOPLEFT", 1 + K.EDGE, -(1 + heroH))
	sf:SetPoint("TOPRIGHT", F, "TOPRIGHT", -1, -(1 + heroH))
	sf:SetHeight(viewH)
	W.SetScrollContent(sf, viewH < bodyH and y or bodyH, viewH) -- scrolled to the end, the last note keeps its margin
	W.ScrollTo(sf, 0)
	if SITE and SITE ~= "" then
		F.Site:SetText(L["Full notes: %s"]:format(SITE))
		F.Site:Show()
	else
		F.Site:SetText("")
		F.Site:Hide()
	end
	F:SetHeight(math.ceil(fixed + viewH))
	if F.Rim and W.LayoutRim then W.LayoutRim(F) end
end

local try -- forward

-- Wait for the route choice to close (not for AzerothRoute hiding it with the
-- rest: it stays open then), then try again.
local function afterRouteChoice()
	local RC = UI.RouteChoice
	if not hookedRC and RC and RC.frame then
		hookedRC = true
		RC.frame:HookScript("OnHide", function(self) if not self:IsShown() then try() end end)
	end
end

-- Open now, or once the fight, the cinematic, the instance, the route choice
-- or the welcome allows. A request opens anywhere out of combat.
local function open(why)
	if ns.Compat.InCombat() or inCinematic() then
		pending = pending == "asked" and "asked" or why
		return
	end
	if why == "login" then
		if ns.Compat.IsInInstance() or welcomeBusy() then
			pending = "login"
			return
		end
		if routeChoiceUp() then
			pending = "login"
			afterRouteChoice()
			return
		end
	end
	pending = nil
	ns.DB().whatsNewSeen = WN.LATEST -- shown: a reload or logout from here does not repeat it
	if not F then build() end
	render()
	F:Show()
	F:Raise()
end

function try()
	if pending == "asked" or (pending == "login" and not seen()) then open(pending) end
end

function WN.Show()
	open("asked")
end

function WN.Hide()
	pending = nil
	close()
end

function WN.IsShown()
	return F ~= nil and F:IsShown()
end

-- A fresh install marks the newest notes seen: it gets the welcome instead. Its settings up to this
-- release are not new either (optionsSince, read by the settings window's New badges).
ns.OnInit(function()
	local db = ns.DB()
	if db.whatsNewSeen == nil and ns.IsNewAccount() then db.whatsNewSeen = WN.LATEST end
	if db.optionsSince == nil and ns.IsNewAccount() then db.optionsSince = tostring(ns.version or "") end
end)

ns.OnLogin(function()
	if seen() then return end
	pending = "login"
	if C_Timer and C_Timer.After then ns.After(DELAY, try) else try() end
end)

ns.RegisterEvent("PLAYER_REGEN_ENABLED", function() try() end)
ns.RegisterEvent("CINEMATIC_STOP", function()
	if C_Timer and C_Timer.After then ns.After(1, try) else try() end
end)
-- Out of an instance or battleground.
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
	if pending and C_Timer and C_Timer.After then ns.After(DELAY, try) end
end)
ns.On("WELCOME_CLOSED", function() try() end)
ns.On("SHOW_WHATSNEW", function() WN.Show() end)
Theme.OnChanged(function()
	if F and F:IsShown() then render() end
end)
