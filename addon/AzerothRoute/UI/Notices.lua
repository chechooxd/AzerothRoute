-- The notice history (AzerothRouteNotices; odd/tasks/zygor-more.md S2, S7): every notice AzerothRoute shows the
-- player is also kept, per character (CharState().notices), so it can be read again later. Original AzerothRoute code
-- (GPL-3.0-only). English is the key, the other languages are the LOCALES table below, applied to ns.L at load.
--
-- What is kept, each at the one place it shows (post-hooks: nothing about the notices themselves changes):
--   toast   the alert banner's notices and transport countdowns (Nav/Alerts.lua) and "While you're here"
--           (UI/WhileHere.lua): UI.Toasts.Place, where every toast goes as it shows
--   rare    the rare and treasure alerts (Rares/Toast.lua): UI.Toasts.Place too, with the alert's place
--   card    the heads-up cards on the guide window (class quests, dungeons, the trainer, updates...): ClassToast.ShowCard
--   spells  the level-up and old-rank spell cards (UI/SpellCards.lua), which ClassToast.ShowCard shows
--   chat    AzerothRoute's own chat notices (ns.Print), but not its replies to a typed /ar command nor debug lines
-- Each record: { id, t (server time), kind, title, text, icon, act, key }; act (optional) is what a click on its row
-- does again: { map, x, y, name } points the arrow there, { guide } opens that guide in a tab. The same notice (kind,
-- title and text, or the same alert by key) within WINDOW seconds is kept once; at most MAX, the oldest dropped.
-- Nothing is kept while qol.noticeHistory is off (Options > Quality of Life > Quests).
--
-- The window: newest first, grouped by day, each row with its kind's icon, title, text and how long ago; a filter by
-- kind; Clear (asks first). Opened from the guide window's menu ("Notices (N new)", UI/GuideFrameMenu.lua) and
-- /ar notices. Opening it reads the unread ones.
--
--   UI.Notices.Record(e) -> the record | nil     e = { kind, title, text, icon, act, key }
--   UI.Notices.List() -> records, newest first     .Unread(), .Clear(), .On()
--   UI.Notices.Show(), .Hide(), .Frame(), .SetFilter(kind | nil), .Lines(), .Rows(), .MenuItem()

local ADDON, ns = ...
local L = ns.L

local LOCALES = {
	es = {
		["Notices"] = "Avisos",
		["Notices (%d new)"] = "Avisos (%d nuevos)",
		["Notice history"] = "Historial de avisos",
		["Keeps the notices AzerothRoute shows you (toasts, cards on the guide window, rare alerts, level-up spell cards and its chat notices) in a list per character, the last 100. Open it from the guide window's menu or with /ar notices."] = "Guarda los avisos que AzerothRoute te muestra (alertas emergentes, tarjetas en la ventana de la guía, alertas de raros, tarjetas de hechizos al subir de nivel y sus avisos en el chat) en una lista por personaje, los últimos 100. Ábrela desde el menú de la ventana de la guía o con /ar notices.",
		["Open the notice history"] = "Abrir el historial de avisos",
		["No notices yet."] = "Aún no hay avisos.",
		["No notices of this kind."] = "No hay avisos de este tipo.",
		["Clear every notice in this character's history? This can't be undone."] = "¿Borrar todos los avisos del historial de este personaje? No se puede deshacer.",
		["Filter: %s"] = "Filtro: %s",
		["Toasts"] = "Alertas emergentes",
		["Heads-up cards"] = "Tarjetas de aviso",
		["Rare alerts"] = "Alertas de raros",
		["Spell cards"] = "Tarjetas de hechizos",
		["Chat notices"] = "Avisos en el chat",
		["Today"] = "Hoy",
		["Yesterday"] = "Ayer",
		["Click: point the arrow there again."] = "Clic: vuelve a apuntar la flecha allí.",
		["Click: open its guide again."] = "Clic: vuelve a abrir su guía.",
		["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."] = "El historial de avisos está desactivado: los avisos nuevos no se guardan. Actívalo en Opciones > Calidad de vida > Avisos.",
	},
	deDE = {
		["Notices"] = "Hinweise",
		["Notices (%d new)"] = "Hinweise (%d neu)",
		["Notice history"] = "Hinweisverlauf",
		["Keeps the notices AzerothRoute shows you (toasts, cards on the guide window, rare alerts, level-up spell cards and its chat notices) in a list per character, the last 100. Open it from the guide window's menu or with /ar notices."] = "Bewahrt die Hinweise, die AzerothRoute dir zeigt (Meldungen, Karten am Guide-Fenster, Rare-Alarme, Zauberkarten beim Stufenaufstieg und seine Chathinweise), in einer Liste pro Charakter auf, die letzten 100. Öffne sie über das Menü des Guide-Fensters oder mit /ar notices.",
		["Open the notice history"] = "Hinweisverlauf öffnen",
		["No notices yet."] = "Noch keine Hinweise.",
		["No notices of this kind."] = "Keine Hinweise dieser Art.",
		["Clear every notice in this character's history? This can't be undone."] = "Alle Hinweise im Verlauf dieses Charakters löschen? Das lässt sich nicht rückgängig machen.",
		["Filter: %s"] = "Anzeige: %s",
		["Toasts"] = "Meldungen",
		["Heads-up cards"] = "Hinweiskarten",
		["Rare alerts"] = "Rare-Alarme",
		["Spell cards"] = "Zauberkarten",
		["Chat notices"] = "Chathinweise",
		["Today"] = "Heute",
		["Yesterday"] = "Gestern",
		["Click: point the arrow there again."] = "Klick: den Pfeil wieder dorthin richten.",
		["Click: open its guide again."] = "Klick: seinen Guide wieder öffnen.",
		["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."] = "Der Hinweisverlauf ist aus: neue Hinweise werden nicht aufbewahrt. Schalte ihn unter Optionen > Komfort > Hinweise ein.",
	},
	frFR = {
		["Notices"] = "Avis",
		["Notices (%d new)"] = "Avis (%d nouveaux)",
		["Notice history"] = "Historique des avis",
		["Keeps the notices AzerothRoute shows you (toasts, cards on the guide window, rare alerts, level-up spell cards and its chat notices) in a list per character, the last 100. Open it from the guide window's menu or with /ar notices."] = "Conserve les avis qu'AzerothRoute vous montre (notifications, cartes sur la fenêtre du guide, alertes de rares, cartes de sorts au passage de niveau et ses avis dans la discussion) dans une liste par personnage, les 100 derniers. Ouvrez-la depuis le menu de la fenêtre du guide ou avec /ar notices.",
		["Open the notice history"] = "Ouvrir l'historique des avis",
		["No notices yet."] = "Aucun avis pour l'instant.",
		["No notices of this kind."] = "Aucun avis de ce type.",
		["Clear every notice in this character's history? This can't be undone."] = "Effacer tous les avis de l'historique de ce personnage ? C'est irréversible.",
		["Filter: %s"] = "Filtre : %s",
		["Toasts"] = "Notifications",
		["Heads-up cards"] = "Cartes d'avis",
		["Rare alerts"] = "Alertes de rares",
		["Spell cards"] = "Cartes de sorts",
		["Chat notices"] = "Avis dans la discussion",
		["Today"] = "Aujourd'hui",
		["Yesterday"] = "Hier",
		["Click: point the arrow there again."] = "Clic : pointer à nouveau la flèche là-bas.",
		["Click: open its guide again."] = "Clic : rouvrir son guide.",
		["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."] = "L'historique des avis est désactivé : les nouveaux avis ne sont pas conservés. Activez-le dans Options > Confort de jeu > Avis.",
	},
	ptBR = {
		["Notices"] = "Avisos",
		["Notices (%d new)"] = "Avisos (%d novos)",
		["Notice history"] = "Histórico de avisos",
		["Keeps the notices AzerothRoute shows you (toasts, cards on the guide window, rare alerts, level-up spell cards and its chat notices) in a list per character, the last 100. Open it from the guide window's menu or with /ar notices."] = "Guarda os avisos que o AzerothRoute mostra (notificações, cartões na janela do guia, alertas de raros, cartões de feitiços ao subir de nível e seus avisos no chat) numa lista por personagem, os últimos 100. Abra-a pelo menu da janela do guia ou com /ar notices.",
		["Open the notice history"] = "Abrir o histórico de avisos",
		["No notices yet."] = "Ainda não há avisos.",
		["No notices of this kind."] = "Nenhum aviso deste tipo.",
		["Clear every notice in this character's history? This can't be undone."] = "Apagar todos os avisos do histórico deste personagem? Isso não pode ser desfeito.",
		["Filter: %s"] = "Filtro: %s",
		["Toasts"] = "Notificações",
		["Heads-up cards"] = "Cartões de aviso",
		["Rare alerts"] = "Alertas de raros",
		["Spell cards"] = "Cartões de feitiços",
		["Chat notices"] = "Avisos no chat",
		["Today"] = "Hoje",
		["Yesterday"] = "Ontem",
		["Click: point the arrow there again."] = "Clique: aponta a seta para lá de novo.",
		["Click: open its guide again."] = "Clique: abre o guia de novo.",
		["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."] = "O histórico de avisos está desligado: avisos novos não são guardados. Ligue-o em Opções > Qualidade de vida > Avisos.",
	},
	ruRU = {
		["Notices"] = "Уведомления",
		["Notices (%d new)"] = "Уведомления (новых: %d)",
		["Notice history"] = "История уведомлений",
		["Keeps the notices AzerothRoute shows you (toasts, cards on the guide window, rare alerts, level-up spell cards and its chat notices) in a list per character, the last 100. Open it from the guide window's menu or with /ar notices."] = "Сохраняет уведомления, которые показывает AzerothRoute (всплывающие оповещения, карточки у окна гайда, оповещения о редких, карточки заклинаний при новом уровне и его сообщения в чате), в списке для каждого персонажа, последние 100. Откройте его из меню окна гайда или командой /ar notices.",
		["Open the notice history"] = "Открыть историю уведомлений",
		["No notices yet."] = "Уведомлений пока нет.",
		["No notices of this kind."] = "Нет уведомлений этого типа.",
		["Clear every notice in this character's history? This can't be undone."] = "Удалить все уведомления из истории этого персонажа? Это нельзя отменить.",
		["Filter: %s"] = "Фильтр: %s",
		["Toasts"] = "Всплывающие оповещения",
		["Heads-up cards"] = "Карточки-подсказки",
		["Rare alerts"] = "Оповещения о редких",
		["Spell cards"] = "Карточки заклинаний",
		["Chat notices"] = "Сообщения в чате",
		["Today"] = "Сегодня",
		["Yesterday"] = "Вчера",
		["Click: point the arrow there again."] = "Щелчок: снова навести стрелку туда.",
		["Click: open its guide again."] = "Щелчок: снова открыть его гайд.",
		["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."] = "История уведомлений выключена: новые уведомления не сохраняются. Включите её в Настройки > Удобство > Уведомления.",
	},
	koKR = {
		["Notices"] = "알림 기록",
		["Notices (%d new)"] = "알림 기록 (새 알림 %d개)",
		["Notice history"] = "알림 기록 보관",
		["Keeps the notices AzerothRoute shows you (toasts, cards on the guide window, rare alerts, level-up spell cards and its chat notices) in a list per character, the last 100. Open it from the guide window's menu or with /ar notices."] = "AzerothRoute가 보여 주는 알림(토스트, 가이드 창의 카드, 희귀 알림, 레벨 업 주문 카드, 채팅 알림)을 캐릭터별 목록에 최근 100개까지 보관합니다. 가이드 창 메뉴나 /ar notices로 엽니다.",
		["Open the notice history"] = "알림 기록 열기",
		["No notices yet."] = "아직 알림이 없습니다.",
		["No notices of this kind."] = "이 종류의 알림이 없습니다.",
		["Clear every notice in this character's history? This can't be undone."] = "이 캐릭터의 알림 기록을 모두 지울까요? 되돌릴 수 없습니다.",
		["Filter: %s"] = "필터: %s",
		["Toasts"] = "토스트",
		["Heads-up cards"] = "안내 카드",
		["Rare alerts"] = "희귀 알림",
		["Spell cards"] = "주문 카드",
		["Chat notices"] = "채팅 알림",
		["Today"] = "오늘",
		["Yesterday"] = "어제",
		["Click: point the arrow there again."] = "클릭: 화살표가 다시 그곳을 가리킵니다.",
		["Click: open its guide again."] = "클릭: 해당 가이드를 다시 엽니다.",
		["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."] = "알림 기록 보관이 꺼져 있어 새 알림은 보관되지 않습니다. 설정 > 편의 기능 > 알림 기록에서 켜세요.",
	},
	zhCN = {
		["Notices"] = "通知",
		["Notices (%d new)"] = "通知（%d 条新）",
		["Notice history"] = "通知历史",
		["Keeps the notices AzerothRoute shows you (toasts, cards on the guide window, rare alerts, level-up spell cards and its chat notices) in a list per character, the last 100. Open it from the guide window's menu or with /ar notices."] = "把 AzerothRoute 显示给你的通知（弹出提示、指南窗口上的卡片、稀有提醒、升级法术卡片和聊天通知）按角色保存在列表中，保留最近 100 条。可从指南窗口菜单或用 /ar notices 打开。",
		["Open the notice history"] = "打开通知历史",
		["No notices yet."] = "还没有通知。",
		["No notices of this kind."] = "没有此类通知。",
		["Clear every notice in this character's history? This can't be undone."] = "清除此角色历史中的所有通知？此操作无法撤销。",
		["Filter: %s"] = "筛选：%s",
		["Toasts"] = "弹出提示",
		["Heads-up cards"] = "提示卡片",
		["Rare alerts"] = "稀有提醒",
		["Spell cards"] = "法术卡片",
		["Chat notices"] = "聊天通知",
		["Today"] = "今天",
		["Yesterday"] = "昨天",
		["Click: point the arrow there again."] = "点击：再次将箭头指向那里。",
		["Click: open its guide again."] = "点击：再次打开其指南。",
		["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."] = "通知历史已关闭：新通知不会保存。请在 选项 > 便利功能 > 通知 中开启。",
	},
	zhTW = {
		["Notices"] = "通知",
		["Notices (%d new)"] = "通知（%d 則新）",
		["Notice history"] = "通知歷史",
		["Keeps the notices AzerothRoute shows you (toasts, cards on the guide window, rare alerts, level-up spell cards and its chat notices) in a list per character, the last 100. Open it from the guide window's menu or with /ar notices."] = "將 AzerothRoute 顯示給你的通知（彈出提示、指南視窗上的卡片、稀有警示、升級法術卡片與聊天通知）依角色保存在清單中，保留最近 100 則。可從指南視窗選單或用 /ar notices 開啟。",
		["Open the notice history"] = "開啟通知歷史",
		["No notices yet."] = "還沒有通知。",
		["No notices of this kind."] = "沒有此類通知。",
		["Clear every notice in this character's history? This can't be undone."] = "清除此角色歷史中的所有通知？此動作無法復原。",
		["Filter: %s"] = "篩選：%s",
		["Toasts"] = "彈出提示",
		["Heads-up cards"] = "提示卡片",
		["Rare alerts"] = "稀有警示",
		["Spell cards"] = "法術卡片",
		["Chat notices"] = "聊天通知",
		["Today"] = "今天",
		["Yesterday"] = "昨天",
		["Click: point the arrow there again."] = "點擊：再次將箭頭指向那裡。",
		["Click: open its guide again."] = "點擊：再次開啟其指南。",
		["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."] = "通知歷史已關閉：新通知不會保存。請在 選項 > 便利功能 > 通知 中開啟。",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

-- Loaded only for its strings (a namespace without the UI): nothing more to do.
local UI = ns.UI
if not UI then return end

local Theme, W = ns.Theme, ns.Widgets
local floor, format, type, ipairs, pairs, tostring, select, concat = math.floor, string.format, type, ipairs, pairs, tostring, select, table.concat

local N = {}
UI.Notices = N

N.MAX = 100
N.WINDOW = 60
-- The English strings this file adds (the translations' keys).
local STRINGS = {}
for k in pairs(LOCALES.es) do STRINGS[#STRINGS + 1] = k end
table.sort(STRINGS)
N.STRINGS = STRINGS
N.LOCALES = LOCALES

ns.RegisterDefaults("qol", { noticeHistory = true })

-- The kinds, in the filter's order, with their label and icon.
N.KINDS = { "toast", "card", "rare", "spells", "chat" }
local KIND = {
	toast = { label = L["Toasts"], icon = "info" },
	card = { label = L["Heads-up cards"], icon = "icon-note" },
	rare = { label = L["Rare alerts"], icon = "qol-target" },
	spells = { label = L["Spell cards"], icon = "icon-train" },
	chat = { label = L["Chat notices"], icon = "icon-talk" },
}

function N.On() return ns.Get("qol.noticeHistory") and true or false end

local function now() return ns.Compat.Now() end

-- This character's history: { list (oldest first), next (the next id), seen (the last id read) }.
local function store()
	local s = ns.CharState()
	local n = s.notices
	if type(n) ~= "table" or type(n.list) ~= "table" then
		n = { list = {}, next = 1, seen = 0 }
		s.notices = n
	end
	if type(n.next) ~= "number" then n.next = #n.list + 1 end
	if type(n.seen) ~= "number" then n.seen = 0 end
	return n
end

local function clean(s)
	if type(s) == "number" then s = tostring(s) end
	if type(s) ~= "string" then return nil end
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	return s ~= "" and s or nil
end

local layout

-- Not before login: the saved variables load after the files, and a character's table made earlier would hide that
-- it is new (Core/Init.lua).
function N.Record(e)
	if type(e) ~= "table" or not ns.IsLoggedIn() or not N.On() then return nil end
	local title, text = clean(e.title), clean(e.text)
	if not (title or text) then return nil end
	local kind = KIND[e.kind] and e.kind or "toast"
	local st = store()
	local list, t = st.list, now()
	-- The same notice, or the same alert again (by key), within WINDOW: the one entry, brought up to date.
	for i = #list, 1, -1 do
		local o = list[i]
		if t - (o.t or 0) > N.WINDOW then break end
		if o.kind == kind and ((e.key ~= nil and o.key == e.key) or (o.title == title and o.text == text)) then
			o.title, o.text = title, text
			if e.icon then o.icon = e.icon end
			if e.act then o.act = e.act end
			if layout then layout() end
			return o
		end
	end
	local entry = { id = st.next, t = t, kind = kind, title = title, text = text, icon = e.icon, act = e.act, key = e.key }
	st.next = st.next + 1
	list[#list + 1] = entry
	while #list > N.MAX do table.remove(list, 1) end
	if layout then layout() end
	return entry
end

function N.List()
	local list, out = store().list, {}
	for i = #list, 1, -1 do out[#out + 1] = list[i] end
	return out
end

function N.Unread()
	local st, n = store(), 0
	for _, e in ipairs(st.list) do
		if (e.id or 0) > st.seen then n = n + 1 end
	end
	return n
end

local function markRead()
	local st = store()
	st.seen = st.next - 1
end

function N.Clear()
	local st = store()
	st.list = {}
	st.seen = st.next - 1
	if layout then layout() end
end

-- A recorder never breaks the notice it follows.
local function safe(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then ns.Debug("Notices: " .. tostring(err)) end
end

---------------------------------------------------------------------------
-- Where the notices show
---------------------------------------------------------------------------

-- A toast as it goes to its place (UI.Toasts.Place: the rare alert, the banner, While you're here), its words set.
-- Placed again while it shows and says the same (a setting moved it): nothing new.
local function fromToast(kind, frame)
	if type(frame) ~= "table" or not frame.psToast or frame.psToast.sandbox then return end
	local e
	if kind == "rare" then
		local R = ns.Rares and ns.Rares.Toast
		local a = R and R.Current and R.Current()
		if type(a) ~= "table" then return end
		e = { kind = "rare", title = a.name, text = R.Facts and R.Facts(a) or a.zone,
			icon = Theme.Media(a.kind == "treasure" and "icon-treasure" or "qol-target"),
			key = a.key ~= nil and ("rare:" .. tostring(a.key)) or nil }
		if a.map and a.x and a.y then e.act = { map = a.map, x = a.x, y = a.y, name = a.name } end
	elseif kind == "transport" then
		local notice = frame.psNotice and true or false
		e = { kind = "toast", title = frame.Title and frame.Title:GetText(), text = frame.When and frame.When:GetText(),
			icon = Theme.Media(notice and "info" or "icon-boat") }
		-- A transport's countdown: one entry while it counts down.
		if not notice then e.key = "transport:" .. tostring(e.title) end
	elseif kind == "whilehere" then
		local v = frame.psLine
		if type(v) ~= "table" then return end
		e = { kind = "toast", title = L["While you're here"], text = UI.HereText and UI.HereText(v) or v.hereText,
			icon = Theme.VerbIcon and Theme.VerbIcon(v.here == "turnin" and "turnin" or v.t) or nil }
		if v.map and v.x and v.y then e.act = { map = v.map, x = v.x, y = v.y, name = v.hereText } end
	else
		return
	end
	local sig = tostring(e.title) .. "\n" .. (kind == "transport" and tostring(frame.psNotice) or tostring(e.text))
	if frame:IsShown() and frame.psNoticeSig == sig then return end
	frame.psNoticeSig = sig
	N.Record(e)
end

-- A heads-up card on the guide window (ClassToast.ShowCard), once it is on screen.
local SPELL_CARDS = { levelUp = true, oldRanks = true }
local function fromCard(m)
	local CT = UI.ClassToast
	if type(m) ~= "table" or not (CT and CT.current == m and CT.frame and CT.frame:IsShown()) then return end
	local lines = {}
	for _, s in ipairs({ m.giver, m.route }) do
		if type(s) == "string" and s ~= "" then lines[#lines + 1] = s end
	end
	local e = { kind = SPELL_CARDS[m.kind] and "spells" or "card", title = m.title, text = concat(lines, "\n"),
		icon = type(m.art) == "table" and m.art.file or m.icon }
	e.key = "card:" .. tostring(m.kind or (m.quest and ("q" .. m.quest)) or m.title)
	if m.guideId then
		e.act = { guide = m.guideId }
	elseif m.map and m.x and m.y then
		e.act = { map = m.map, x = m.x, y = m.y, name = m.who }
	end
	N.Record(e)
end

if UI.Toasts and UI.Toasts.Place then
	hooksecurefunc(UI.Toasts, "Place", function(kind, frame) safe(fromToast, kind, frame) end)
end
if UI.ClassToast and UI.ClassToast.ShowCard then
	hooksecurefunc(UI.ClassToast, "ShowCard", function(m) safe(fromCard, m) end)
end

-- AzerothRoute's chat notices: what ns.Print says by itself, not a typed /ar command's reply (the player asked) nor
-- a debug line (ns.Debug's tag).
local DEBUG_TAG = "|cff8a8f98[debug]|r"
local replying = 0
local rawPrint = ns.Print
function ns.Print(...)
	rawPrint(...)
	if replying > 0 or select("#", ...) == 0 or (...) == DEBUG_TAG then return end
	local parts = {}
	for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
	safe(N.Record, { kind = "chat", title = concat(parts, " ") })
end
local slash = SlashCmdList and SlashCmdList.AZEROTHROUTE
if type(slash) == "function" then
	SlashCmdList.AZEROTHROUTE = function(...)
		replying = replying + 1
		local ok, err = pcall(slash, ...)
		replying = replying - 1
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
end

---------------------------------------------------------------------------
-- Acting again
---------------------------------------------------------------------------

local function actOn(e)
	local a = e and e.act
	if type(a) ~= "table" then return false end
	if a.guide then
		local E = ns.Engine
		if not (E and E.OpenTab) then return false end
		if not E.OpenTab(a.guide) then
			ns.Print(L["Six tabs is the limit. Close one to open another."])
			return false
		end
		ns.Set("ui.shown", true)
		return true
	end
	local Nav = ns.Nav
	if a.map and a.x and a.y and Nav and Nav.SetTarget then
		Nav.SetTarget(a.map, a.x, a.y, a.name or e.title)
		return true
	end
	return false
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local WIDTH, PAD, HEAD_H, BAR_H, VIEW_H = 440, 20, 56, 28, 380
local ROW_H, DAY_H, ICON = 46, 24, 20
local F
local filter -- nil: every kind

local function dayKey(t) return date("%Y-%m-%d", t) end

local function dayLabel(t)
	local key, today = dayKey(t), now()
	if key == dayKey(today) then return L["Today"] end
	if key == dayKey(today - 86400) then return L["Yesterday"] end
	return key
end

local function ago(t)
	local d = math.max(0, now() - (t or 0))
	if d < 60 then return L["just now"] end
	if d < 3600 then return format(L["%d min ago"], floor(d / 60)) end
	if d < 86400 then return format(L["%d h ago"], floor(d / 3600)) end
	local days = floor(d / 86400)
	return days == 1 and L["yesterday"] or format(L["%d days ago"], days)
end

-- What the window lists: { header = day } and { entry = record }, newest first, the filter's kind only.
function N.Lines()
	local out, last = {}, nil
	for _, e in ipairs(N.List()) do
		if not filter or e.kind == filter then
			local day = dayKey(e.t or 0)
			if day ~= last then
				out[#out + 1] = { header = dayLabel(e.t or 0) }
				last = day
			end
			out[#out + 1] = { entry = e }
		end
	end
	return out
end

local function iconOf(e)
	if e.icon then return e.icon end
	return Theme.Media((KIND[e.kind] or KIND.toast).icon)
end

local function rowEnter(self)
	local e = self.psEntry
	if not e then return end
	local lines = {}
	if e.text then lines[#lines + 1] = e.text end
	local a = e.act
	if type(a) == "table" then
		lines[#lines + 1] = { a.guide and L["Click: open its guide again."] or L["Click: point the arrow there again."], Theme.Accent() }
	end
	W.Tooltip(self, "ANCHOR_RIGHT", e.title or "", lines)
end

local function row(i)
	local r = F.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, F.List.Child)
	r.Icon = r:CreateTexture(nil, "ARTWORK")
	r.Icon:SetSize(ICON, ICON)
	r.Icon:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -4)
	r.Title = W.Text(r, "label", "text")
	r.Title:SetJustifyH("LEFT")
	r.Title:SetWordWrap(false)
	r.Ago = W.Text(r, "note", "textDim")
	r.Ago:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, -4)
	r.Ago:SetJustifyH("RIGHT")
	r.Text = W.Text(r, "note", "textDim")
	r.Text:SetJustifyH("LEFT")
	r.Text:SetWordWrap(false)
	r:SetScript("OnEnter", rowEnter)
	r:SetScript("OnLeave", function(self) W.HideTooltip(self) end)
	r:SetScript("OnClick", function(self) if actOn(self.psEntry) then F:Hide() end end)
	F.rows[i] = r
	return r
end

local function fillRow(r, line, width)
	r.psEntry = line.entry
	r:ClearAllPoints()
	r.Title:ClearAllPoints()
	if line.header then
		r:SetHeight(DAY_H)
		r.Title:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 4)
		r.Title:SetWidth(width)
		W.Color(r.Title, "accent")
		r.Title:SetText(line.header)
		r.Icon:Hide()
		r.Ago:Hide()
		r.Text:Hide()
		r:EnableMouse(false)
		return DAY_H
	end
	local e = line.entry
	r:SetHeight(ROW_H)
	r:EnableMouse(true)
	r.Icon:SetTexture(iconOf(e))
	r.Icon:Show()
	r.Ago:SetText(ago(e.t))
	r.Ago:Show()
	local textW = width - ICON - 10
	r.Title:SetPoint("TOPLEFT", r, "TOPLEFT", ICON + 10, -4)
	r.Title:SetWidth(math.max(40, textW - 90))
	W.Color(r.Title, "text")
	r.Title:SetText(e.title or e.text or "")
	r.Text:ClearAllPoints()
	r.Text:SetPoint("TOPLEFT", r.Title, "BOTTOMLEFT", 0, -3)
	r.Text:SetWidth(textW)
	r.Text:SetText(e.title and e.text and e.text:gsub("\n", "  \194\183  ") or "")
	r.Text:Show()
	return ROW_H
end

local function filterLabel() return format(L["Filter: %s"], filter and KIND[filter].label or L["All"]) end

local function openFilter(button)
	if W.MenuShown(button) then return W.HideMenu() end
	local items = { { text = L["All"], checked = filter == nil, onClick = function() N.SetFilter(nil) end } }
	for _, k in ipairs(N.KINDS) do
		items[#items + 1] = { text = KIND[k].label, checked = filter == k, onClick = function() N.SetFilter(k) end }
	end
	W.ShowMenu(button, items)
end

local CLEAR = "AZEROTHROUTE_CLEAR_NOTICES"
local function askClear()
	if not (StaticPopupDialogs and StaticPopup_Show) then return end
	StaticPopupDialogs[CLEAR] = StaticPopupDialogs[CLEAR] or {
		text = L["Clear every notice in this character's history? This can't be undone."],
		button1 = YES or "Yes",
		button2 = NO or "No",
		OnAccept = function() N.Clear() end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}
	StaticPopup_Show(CLEAR)
end

local function build()
	F = CreateFrame("Frame", "AzerothRouteNotices", ns.UIParent)
	F:SetFrameStrata("DIALOG")
	F:SetToplevel(true)
	F:SetClampedToScreen(true)
	F:EnableMouse(true)
	F:SetMovable(true)
	F:SetSize(WIDTH, HEAD_H + 12 + BAR_H + 10 + VIEW_H + PAD)
	F:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	F:Hide()
	Theme.Skin(F, "window")

	local head = CreateFrame("Frame", nil, F)
	head:SetPoint("TOPLEFT", F, "TOPLEFT", 1, -1)
	head:SetPoint("TOPRIGHT", F, "TOPRIGHT", -1, -1)
	head:SetHeight(HEAD_H)
	ns.DragWindow(head, F)
	F.Band = Theme.Band(head, "BACKGROUND", -5)
	F.Band:SetAllPoints(head)
	F.Band:SetTexCoord(Theme.BandCoords(WIDTH - 2, HEAD_H))
	F.Close = W.IconButton(head, "close", 28, L["Close"], function() F:Hide() end, 14)
	F.Close:SetPoint("TOPRIGHT", head, "TOPRIGHT", -12, -14)
	W.FrameClose(F, F.Close)
	F.Title = W.Text(head, "title", "text")
	F.Title:SetPoint("LEFT", head, "LEFT", PAD, 0)
	F.Title:SetPoint("RIGHT", F.Close, "LEFT", -8, 0)
	F.Title:SetJustifyH("LEFT")
	F.Title:SetText(L["Notices"])

	local barY = -(HEAD_H + 12)
	F.Filter = W.Button(F, filterLabel(), function(self) openFilter(self) end, { ghost = true, height = BAR_H })
	F.Filter:SetPoint("TOPLEFT", F, "TOPLEFT", PAD - 8, barY)
	F.Clear = W.Button(F, L["Clear"], askClear, { ghost = true, danger = true, height = BAR_H })
	F.Clear:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, barY)

	local listY = barY - BAR_H - 10
	F.Off = W.Text(F, "note", "warning")
	F.Off:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, listY)
	F.Off:SetWidth(WIDTH - PAD * 2)
	F.Off:SetJustifyH("LEFT")
	F.Off:SetWordWrap(true)
	F.Off:SetText(L["The notice history is off: new notices aren't kept. Turn it on in Options > Quality of Life > Notices."])
	F.Off:Hide()
	F.Empty = W.Text(F, "label", "textDim")
	F.Empty:SetPoint("TOP", F, "TOP", 0, listY - 60)
	F.Empty:Hide()

	F.List = W.Scroll(F)
	F.List:SetPoint("TOPLEFT", F, "TOPLEFT", PAD, listY)
	F.List:SetPoint("TOPRIGHT", F, "TOPRIGHT", -1, listY)
	F.List:SetHeight(VIEW_H)
	F.List.Child:SetWidth(WIDTH - PAD * 2)

	F.rows = {}
	F:SetScript("OnShow", function(self) ns.Anim.To(self, "alpha", 0, 1, ns.Anim.FAST, "out") end)
	ns.CloseOnEscape("AzerothRouteNotices")
	if ns.Gamepad and ns.Gamepad.Register then ns.Gamepad.Register(F, {}) end
end

-- The list as it is now (while the window shows); what it shows is read.
function layout()
	if not (F and F:IsShown()) then return end
	markRead()
	W.SetButtonText(F.Filter, filterLabel())
	local off = not N.On()
	F.Off:SetShown(off)
	local top = off and (F.Off:GetStringHeight() + 8) or 0
	local lines = N.Lines()
	local width = WIDTH - PAD * 2 - 12
	local y = top
	for i, line in ipairs(lines) do
		local r = row(i)
		local h = fillRow(r, line, width)
		r:SetPoint("TOPLEFT", F.List.Child, "TOPLEFT", 0, -y)
		r:SetWidth(width)
		r:Show()
		y = y + h
	end
	for i = #lines + 1, #F.rows do F.rows[i]:Hide() end
	F.Empty:SetText(filter and #store().list > 0 and L["No notices of this kind."] or L["No notices yet."])
	F.Empty:SetShown(#lines == 0)
	F.Clear:SetEnabled(#store().list > 0)
	W.SetScrollContent(F.List, y, VIEW_H)
end

function N.Show()
	if not F then build() end
	F:Show()
	F:Raise()
	layout()
end

function N.Hide() if F then F:Hide() end end
function N.Frame() return F end

function N.Rows()
	local out = {}
	if not F then return out end
	for _, r in ipairs(F.rows) do
		if r:IsShown() then out[#out + 1] = r end
	end
	return out
end

function N.SetFilter(kind)
	filter = KIND[kind] and kind or nil
	layout()
end

-- The guide window's menu entry, with the unread count (UI/GuideFrameMenu.lua).
function N.MenuItem()
	local n = N.Unread()
	return { text = n > 0 and format(L["Notices (%d new)"], n) or L["Notices"], icon = "info", onClick = function() N.Show() end }
end

ns.RegisterCommand("notices", function() N.Show() end, L["Open the notice history"])

ns.On("SETTING_CHANGED", function(path)
	if path == "" or path == "qol" or path == "qol.noticeHistory" then layout() end
end)
