-- The full auction scan's words (Core/AuctionScan.lua: its chat lines and /ar scan) in the client's language:
-- English is the key, the other languages are this LOCALES table, applied to ns.L at load. Original AzerothRoute
-- code (GPL-3.0-only).

local _, ns = ...
local L = ns.L
if not L then return end

local LOCALES = {
	es = {
		["Auction scan: %s listings, %s items priced."] = "Escaneo de subasta: %s subastas, %s objetos con precio.",
		["Auction scan: %s listings, %s items priced (%s listings never arrived)."] = "Escaneo de subasta: %s subastas, %s objetos con precio (%s subastas no llegaron nunca).",
		["Auction scan stopped: %s listings still loading; %s items priced so far."] = "Escaneo de subasta detenido: %s subastas aún cargando; %s objetos con precio hasta ahora.",
		["Saved at your next logout or /reload."] = "Se guarda al salir del juego o con /reload.",
		["Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."] = "Último escaneo completo %s: %s subastas, %s leídas, %s omitidas (tuyas o sin precio de compra), %s aún cargando; %s objetos.",
		["Show the last full auction scan's numbers"] = "Muestra las cifras del último escaneo completo de subasta",
	},
	deDE = {
		["Auction scan: %s listings, %s items priced."] = "Auktionsscan: %s Angebote, %s Gegenstände mit Preis.",
		["Auction scan: %s listings, %s items priced (%s listings never arrived)."] = "Auktionsscan: %s Angebote, %s Gegenstände mit Preis (%s Angebote kamen nie an).",
		["Auction scan stopped: %s listings still loading; %s items priced so far."] = "Auktionsscan abgebrochen: %s Angebote laden noch; bisher %s Gegenstände mit Preis.",
		["Saved at your next logout or /reload."] = "Gespeichert beim nächsten Ausloggen oder /reload.",
		["Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."] = "Letzter vollständiger Scan %s: %s Angebote, %s gelesen, %s übersprungen (deine oder ohne Sofortkauf), %s laden noch; %s Gegenstände.",
		["Show the last full auction scan's numbers"] = "Zeigt die Zahlen des letzten vollständigen Auktionsscans",
	},
	frFR = {
		["Auction scan: %s listings, %s items priced."] = "Analyse des enchères : %s enchères, %s objets avec un prix.",
		["Auction scan: %s listings, %s items priced (%s listings never arrived)."] = "Analyse des enchères : %s enchères, %s objets avec un prix (%s enchères ne sont jamais arrivées).",
		["Auction scan stopped: %s listings still loading; %s items priced so far."] = "Analyse des enchères arrêtée : %s enchères encore en chargement ; %s objets avec un prix pour l'instant.",
		["Saved at your next logout or /reload."] = "Enregistré à votre prochaine déconnexion ou /reload.",
		["Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."] = "Dernière analyse complète %s : %s enchères, %s lues, %s ignorées (les vôtres ou sans achat immédiat), %s encore en chargement ; %s objets.",
		["Show the last full auction scan's numbers"] = "Affiche les chiffres de la dernière analyse complète des enchères",
	},
	ptBR = {
		["Auction scan: %s listings, %s items priced."] = "Varredura do leilão: %s anúncios, %s itens com preço.",
		["Auction scan: %s listings, %s items priced (%s listings never arrived)."] = "Varredura do leilão: %s anúncios, %s itens com preço (%s anúncios nunca chegaram).",
		["Auction scan stopped: %s listings still loading; %s items priced so far."] = "Varredura do leilão interrompida: %s anúncios ainda carregando; %s itens com preço até agora.",
		["Saved at your next logout or /reload."] = "Salvo no próximo logout ou /reload.",
		["Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."] = "Última varredura completa %s: %s anúncios, %s lidos, %s ignorados (seus ou sem arremate), %s ainda carregando; %s itens.",
		["Show the last full auction scan's numbers"] = "Mostra os números da última varredura completa do leilão",
	},
	ruRU = {
		["Auction scan: %s listings, %s items priced."] = "Сканирование аукциона: %s лотов, цены для %s предметов.",
		["Auction scan: %s listings, %s items priced (%s listings never arrived)."] = "Сканирование аукциона: %s лотов, цены для %s предметов (%s лотов так и не пришли).",
		["Auction scan stopped: %s listings still loading; %s items priced so far."] = "Сканирование аукциона остановлено: %s лотов ещё загружаются; пока цены для %s предметов.",
		["Saved at your next logout or /reload."] = "Сохранится при следующем выходе или /reload.",
		["Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."] = "Последнее полное сканирование %s: %s лотов, %s прочитано, %s пропущено (ваши или без выкупа), %s ещё загружаются; %s предметов.",
		["Show the last full auction scan's numbers"] = "Показывает итоги последнего полного сканирования аукциона",
	},
	koKR = {
		["Auction scan: %s listings, %s items priced."] = "경매장 검색: 경매 %s개, 가격 확인된 아이템 %s개.",
		["Auction scan: %s listings, %s items priced (%s listings never arrived)."] = "경매장 검색: 경매 %s개, 가격 확인된 아이템 %s개 (경매 %s개는 끝내 도착하지 않음).",
		["Auction scan stopped: %s listings still loading; %s items priced so far."] = "경매장 검색 중단: 경매 %s개 아직 불러오는 중; 지금까지 가격 확인된 아이템 %s개.",
		["Saved at your next logout or /reload."] = "다음 로그아웃 또는 /reload 때 저장됩니다.",
		["Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."] = "마지막 전체 검색 %s: 경매 %s개, 읽음 %s개, 건너뜀 %s개(내 경매 또는 즉시 구입가 없음), 불러오는 중 %s개; 아이템 %s개.",
		["Show the last full auction scan's numbers"] = "마지막 전체 경매장 검색의 수치를 표시합니다",
	},
	zhCN = {
		["Auction scan: %s listings, %s items priced."] = "拍卖扫描：%s 条拍卖，%s 件物品已定价。",
		["Auction scan: %s listings, %s items priced (%s listings never arrived)."] = "拍卖扫描：%s 条拍卖，%s 件物品已定价（%s 条拍卖始终未到达）。",
		["Auction scan stopped: %s listings still loading; %s items priced so far."] = "拍卖扫描已停止：%s 条拍卖仍在加载；目前 %s 件物品已定价。",
		["Saved at your next logout or /reload."] = "将在下次登出或 /reload 时保存。",
		["Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."] = "上次完整扫描 %s：%s 条拍卖，已读取 %s，跳过 %s（你的或无一口价），仍在加载 %s；%s 件物品。",
		["Show the last full auction scan's numbers"] = "显示上次完整拍卖扫描的数据",
	},
	zhTW = {
		["Auction scan: %s listings, %s items priced."] = "拍賣掃描：%s 筆拍賣，%s 件物品已定價。",
		["Auction scan: %s listings, %s items priced (%s listings never arrived)."] = "拍賣掃描：%s 筆拍賣，%s 件物品已定價（%s 筆拍賣始終未到達）。",
		["Auction scan stopped: %s listings still loading; %s items priced so far."] = "拍賣掃描已停止：%s 筆拍賣仍在載入；目前 %s 件物品已定價。",
		["Saved at your next logout or /reload."] = "將在下次登出或 /reload 時儲存。",
		["Last full scan %s: %s listings, %s read, %s skipped (yours or no buyout), %s still loading; %s items."] = "上次完整掃描 %s：%s 筆拍賣，已讀取 %s，略過 %s（你的或無直購價），仍在載入 %s；%s 件物品。",
		["Show the last full auction scan's numbers"] = "顯示上次完整拍賣掃描的數據",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end
