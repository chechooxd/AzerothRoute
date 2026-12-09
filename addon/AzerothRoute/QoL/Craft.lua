-- The craft button's logic (odd/tasks/zygor-rest.md S3a), with its words and the looted treasures' (Rares/Looted.lua)
-- in the client's language (English is the key, the other languages are the LOCALES table below, applied to ns.L
-- at load). UI/CraftButton.lua draws the button below the guide window. Original AzerothRoute code (GPL-3.0-only).
--
--   Craft.Plan(view, raw) -> plan | nil   the current step's first open craft goal (a numeric spell) that still
--       asks for something: { goal, spell, name, line, profession, needed (Engine.CraftsLeft), makeable (what the
--       reagents in the bags, and the open window's own count, allow; nil when unknown), count (what a click
--       crafts), open (its profession's window is open), canOpen (the client can open it from here) }.
--       view, raw: QoL.CurrentStep()'s, read when nil.
--   Craft.WindowOpen(line) -> bool         a profession window is open, and it is skill line `line`'s when the
--       client says which one it is.
--   Craft.Do() -> true, count | false, why ("combat", "none", "opened", "closed", "unknown", "materials", "recipe",
--       "api")   only on the player's click: never in combat; with the window closed it opens it (the next click
--       crafts); then C_TradeSkillUI.CraftRecipe(spell, count), else DoTradeSkill(index, count) by the recipe's line
--       in the open window. Each outcome but "none" says so in chat.

local ADDON, ns = ...
local L = ns.L
local QoL = ns.QoL
if not (L and QoL) then return end

local LOCALES = {
	es = {
		["Craft %d: %s"] = "Fabricar %d: %s",
		["Open %s to craft"] = "Abrir %s para fabricar",
		["No materials for %s"] = "Sin materiales para %s",
		["your profession"] = "tu profesión",
		["You can't craft in combat."] = "No puedes fabricar en combate.",
		["No materials in your bags for %s."] = "No tienes materiales en las bolsas para %s.",
		["Opening %s: click again to craft."] = "Abriendo %s: vuelve a hacer clic para fabricar.",
		["Open your %s window, then click again."] = "Abre la ventana de %s y vuelve a hacer clic.",
		["%s isn't in the open profession window."] = "%s no está en la ventana de profesión abierta.",
		["You don't know %s yet."] = "Todavía no conoces %s.",
		["Crafting %d: %s."] = "Fabricando %d: %s.",
		["This client can't craft from here."] = "Este cliente no puede fabricar desde aquí.",
		["The step still asks for %d."] = "El paso aún pide %d.",
		["Your bags hold materials for %d."] = "Tus bolsas tienen materiales para %d.",
		["Crafts them in the profession window, only when you click. Never in combat."] = "Los fabrica en la ventana de profesión, solo cuando haces clic. Nunca en combate.",
		["Craft button"] = "Botón de fabricar",
		["On a profession guide's craft step, a button below the guide window crafts what the step still asks for, as many as the materials in your bags allow. It opens the profession window first when it is closed. Only on your click, never in combat."] = "En un paso de fabricar de una guía de profesión, un botón bajo la ventana de la guía fabrica lo que el paso aún pide, tantos como permitan los materiales de tus bolsas. Si la ventana de profesión está cerrada, primero la abre. Solo con tu clic, nunca en combate.",
		["Looted %s"] = "Saqueado %s",
		["Looted"] = "Saqueado",
		["Mark looted treasures"] = "Marcar tesoros saqueados",
		["Treasures this character has looted (or whose quest is done) are dimmed on the map, with when in the tooltip."] = "Los tesoros que este personaje ya saqueó (o cuya misión está hecha) se ven atenuados en el mapa, con el cuándo en la descripción.",
		["Hide looted treasures"] = "Ocultar tesoros saqueados",
		["Looted treasures leave the map instead."] = "Los tesoros saqueados desaparecen del mapa en vez de atenuarse.",
	},
	deDE = {
		["Craft %d: %s"] = "%d herstellen: %s",
		["Open %s to craft"] = "%s zum Herstellen öffnen",
		["No materials for %s"] = "Keine Materialien für %s",
		["your profession"] = "deinen Beruf",
		["You can't craft in combat."] = "Im Kampf kannst du nichts herstellen.",
		["No materials in your bags for %s."] = "Keine Materialien für %s in deinen Taschen.",
		["Opening %s: click again to craft."] = "%s wird geöffnet: Klick noch einmal, um herzustellen.",
		["Open your %s window, then click again."] = "Öffne dein %s-Fenster und klick dann noch einmal.",
		["%s isn't in the open profession window."] = "%s steht nicht im offenen Berufsfenster.",
		["You don't know %s yet."] = "Du kennst %s noch nicht.",
		["Crafting %d: %s."] = "Stelle %d her: %s.",
		["This client can't craft from here."] = "Dieser Client kann von hier aus nichts herstellen.",
		["The step still asks for %d."] = "Der Schritt verlangt noch %d.",
		["Your bags hold materials for %d."] = "Deine Taschen haben Materialien für %d.",
		["Crafts them in the profession window, only when you click. Never in combat."] = "Stellt sie im Berufsfenster her, nur wenn du klickst. Nie im Kampf.",
		["Craft button"] = "Herstellen-Knopf",
		["On a profession guide's craft step, a button below the guide window crafts what the step still asks for, as many as the materials in your bags allow. It opens the profession window first when it is closed. Only on your click, never in combat."] = "Bei einem Herstellungsschritt eines Berufsleitfadens stellt ein Knopf unter dem Leitfadenfenster her, was der Schritt noch verlangt, so viele, wie die Materialien in deinen Taschen erlauben. Ist das Berufsfenster zu, öffnet er es zuerst. Nur auf deinen Klick, nie im Kampf.",
		["Looted %s"] = "Geplündert %s",
		["Looted"] = "Geplündert",
		["Mark looted treasures"] = "Geplünderte Schätze markieren",
		["Treasures this character has looted (or whose quest is done) are dimmed on the map, with when in the tooltip."] = "Schätze, die dieser Charakter geplündert hat (oder deren Quest erledigt ist), erscheinen auf der Karte abgeblendet, mit dem Zeitpunkt im Tooltip.",
		["Hide looted treasures"] = "Geplünderte Schätze ausblenden",
		["Looted treasures leave the map instead."] = "Geplünderte Schätze verschwinden stattdessen von der Karte.",
	},
	frFR = {
		["Craft %d: %s"] = "Fabriquer %d : %s",
		["Open %s to craft"] = "Ouvrir %s pour fabriquer",
		["No materials for %s"] = "Pas de composants pour %s",
		["your profession"] = "votre métier",
		["You can't craft in combat."] = "Impossible de fabriquer en combat.",
		["No materials in your bags for %s."] = "Aucun composant dans vos sacs pour %s.",
		["Opening %s: click again to craft."] = "Ouverture de %s : cliquez à nouveau pour fabriquer.",
		["Open your %s window, then click again."] = "Ouvrez votre fenêtre %s, puis cliquez à nouveau.",
		["%s isn't in the open profession window."] = "%s n'est pas dans la fenêtre de métier ouverte.",
		["You don't know %s yet."] = "Vous ne connaissez pas encore %s.",
		["Crafting %d: %s."] = "Fabrication de %d : %s.",
		["This client can't craft from here."] = "Ce client ne peut pas fabriquer d'ici.",
		["The step still asks for %d."] = "L'étape en demande encore %d.",
		["Your bags hold materials for %d."] = "Vos sacs contiennent des composants pour %d.",
		["Crafts them in the profession window, only when you click. Never in combat."] = "Les fabrique dans la fenêtre de métier, seulement quand vous cliquez. Jamais en combat.",
		["Craft button"] = "Bouton de fabrication",
		["On a profession guide's craft step, a button below the guide window crafts what the step still asks for, as many as the materials in your bags allow. It opens the profession window first when it is closed. Only on your click, never in combat."] = "Sur une étape de fabrication d'un guide de métier, un bouton sous la fenêtre du guide fabrique ce que l'étape demande encore, autant que les composants de vos sacs le permettent. Il ouvre d'abord la fenêtre de métier si elle est fermée. Seulement sur votre clic, jamais en combat.",
		["Looted %s"] = "Pillé %s",
		["Looted"] = "Pillé",
		["Mark looted treasures"] = "Marquer les trésors pillés",
		["Treasures this character has looted (or whose quest is done) are dimmed on the map, with when in the tooltip."] = "Les trésors que ce personnage a pillés (ou dont la quête est faite) sont estompés sur la carte, avec la date dans l'infobulle.",
		["Hide looted treasures"] = "Masquer les trésors pillés",
		["Looted treasures leave the map instead."] = "Les trésors pillés disparaissent de la carte à la place.",
	},
	ptBR = {
		["Craft %d: %s"] = "Fabricar %d: %s",
		["Open %s to craft"] = "Abrir %s para fabricar",
		["No materials for %s"] = "Sem materiais para %s",
		["your profession"] = "sua profissão",
		["You can't craft in combat."] = "Não é possível fabricar em combate.",
		["No materials in your bags for %s."] = "Sem materiais nas bolsas para %s.",
		["Opening %s: click again to craft."] = "Abrindo %s: clique de novo para fabricar.",
		["Open your %s window, then click again."] = "Abra a janela de %s e clique de novo.",
		["%s isn't in the open profession window."] = "%s não está na janela de profissão aberta.",
		["You don't know %s yet."] = "Você ainda não conhece %s.",
		["Crafting %d: %s."] = "Fabricando %d: %s.",
		["This client can't craft from here."] = "Este cliente não pode fabricar daqui.",
		["The step still asks for %d."] = "A etapa ainda pede %d.",
		["Your bags hold materials for %d."] = "Suas bolsas têm materiais para %d.",
		["Crafts them in the profession window, only when you click. Never in combat."] = "Fabrica na janela de profissão, só quando você clica. Nunca em combate.",
		["Craft button"] = "Botão de fabricar",
		["On a profession guide's craft step, a button below the guide window crafts what the step still asks for, as many as the materials in your bags allow. It opens the profession window first when it is closed. Only on your click, never in combat."] = "Numa etapa de fabricação de um guia de profissão, um botão abaixo da janela do guia fabrica o que a etapa ainda pede, tantos quanto os materiais das suas bolsas permitirem. Se a janela de profissão estiver fechada, ele a abre primeiro. Só no seu clique, nunca em combate.",
		["Looted %s"] = "Saqueado %s",
		["Looted"] = "Saqueado",
		["Mark looted treasures"] = "Marcar tesouros saqueados",
		["Treasures this character has looted (or whose quest is done) are dimmed on the map, with when in the tooltip."] = "Os tesouros que este personagem já saqueou (ou cuja missão está feita) ficam esmaecidos no mapa, com quando na dica.",
		["Hide looted treasures"] = "Ocultar tesouros saqueados",
		["Looted treasures leave the map instead."] = "Os tesouros saqueados saem do mapa em vez disso.",
	},
	ruRU = {
		["Craft %d: %s"] = "Создать %d: %s",
		["Open %s to craft"] = "Открыть «%s» для создания",
		["No materials for %s"] = "Нет материалов для «%s»",
		["your profession"] = "профессию",
		["You can't craft in combat."] = "Нельзя создавать предметы в бою.",
		["No materials in your bags for %s."] = "В сумках нет материалов для «%s».",
		["Opening %s: click again to craft."] = "Открываю «%s»: нажмите ещё раз, чтобы создать.",
		["Open your %s window, then click again."] = "Откройте окно «%s» и нажмите ещё раз.",
		["%s isn't in the open profession window."] = "«%s» нет в открытом окне профессии.",
		["You don't know %s yet."] = "Вы ещё не знаете «%s».",
		["Crafting %d: %s."] = "Создаю %d: %s.",
		["This client can't craft from here."] = "Этот клиент не может создавать предметы отсюда.",
		["The step still asks for %d."] = "Шаг ещё требует %d.",
		["Your bags hold materials for %d."] = "В сумках материалов на %d.",
		["Crafts them in the profession window, only when you click. Never in combat."] = "Создаёт их в окне профессии, только по вашему нажатию. Никогда в бою.",
		["Craft button"] = "Кнопка создания",
		["On a profession guide's craft step, a button below the guide window crafts what the step still asks for, as many as the materials in your bags allow. It opens the profession window first when it is closed. Only on your click, never in combat."] = "На шаге создания в гиде по профессии кнопка под окном гида создаёт то, что шаг ещё требует, столько, сколько позволяют материалы в сумках. Если окно профессии закрыто, сначала открывает его. Только по вашему нажатию, никогда в бою.",
		["Looted %s"] = "Обыскано %s",
		["Looted"] = "Обыскано",
		["Mark looted treasures"] = "Отмечать обысканные сокровища",
		["Treasures this character has looted (or whose quest is done) are dimmed on the map, with when in the tooltip."] = "Сокровища, которые этот персонаж уже обыскал (или чьё задание выполнено), на карте приглушены, а во всплывающей подсказке указано когда.",
		["Hide looted treasures"] = "Скрывать обысканные сокровища",
		["Looted treasures leave the map instead."] = "Обысканные сокровища вместо этого убираются с карты.",
	},
	koKR = {
		["Craft %d: %s"] = "%d개 제작: %s",
		["Open %s to craft"] = "제작하려면 %s 열기",
		["No materials for %s"] = "%s 재료 없음",
		["your profession"] = "전문 기술",
		["You can't craft in combat."] = "전투 중에는 제작할 수 없습니다.",
		["No materials in your bags for %s."] = "가방에 %s 재료가 없습니다.",
		["Opening %s: click again to craft."] = "%s 창을 엽니다. 제작하려면 다시 클릭하세요.",
		["Open your %s window, then click again."] = "%s 창을 연 다음 다시 클릭하세요.",
		["%s isn't in the open profession window."] = "열린 전문 기술 창에 %s|1이;가; 없습니다.",
		["You don't know %s yet."] = "아직 %s|1을;를; 배우지 않았습니다.",
		["Crafting %d: %s."] = "%d개 제작 중: %s.",
		["This client can't craft from here."] = "이 클라이언트는 여기서 제작할 수 없습니다.",
		["The step still asks for %d."] = "단계에서 아직 %d개가 필요합니다.",
		["Your bags hold materials for %d."] = "가방에 %d개분의 재료가 있습니다.",
		["Crafts them in the profession window, only when you click. Never in combat."] = "클릭할 때만 전문 기술 창에서 제작합니다. 전투 중에는 하지 않습니다.",
		["Craft button"] = "제작 버튼",
		["On a profession guide's craft step, a button below the guide window crafts what the step still asks for, as many as the materials in your bags allow. It opens the profession window first when it is closed. Only on your click, never in combat."] = "전문 기술 가이드의 제작 단계에서 가이드 창 아래의 버튼이 단계에 아직 필요한 만큼, 가방의 재료가 허락하는 만큼 제작합니다. 전문 기술 창이 닫혀 있으면 먼저 엽니다. 클릭할 때만, 전투 중에는 하지 않습니다.",
		["Looted %s"] = "획득함 %s",
		["Looted"] = "획득함",
		["Mark looted treasures"] = "획득한 보물 표시",
		["Treasures this character has looted (or whose quest is done) are dimmed on the map, with when in the tooltip."] = "이 캐릭터가 획득한(또는 퀘스트를 마친) 보물은 지도에서 흐리게 표시되고, 툴팁에 언제인지 나옵니다.",
		["Hide looted treasures"] = "획득한 보물 숨기기",
		["Looted treasures leave the map instead."] = "획득한 보물을 흐리게 하는 대신 지도에서 뺍니다.",
	},
	zhCN = {
		["Craft %d: %s"] = "制作%d个：%s",
		["Open %s to craft"] = "打开%s以制作",
		["No materials for %s"] = "没有%s的材料",
		["your profession"] = "你的专业",
		["You can't craft in combat."] = "战斗中无法制作。",
		["No materials in your bags for %s."] = "背包里没有%s的材料。",
		["Opening %s: click again to craft."] = "正在打开%s：再次点击以制作。",
		["Open your %s window, then click again."] = "请打开%s窗口，然后再次点击。",
		["%s isn't in the open profession window."] = "打开的专业窗口中没有%s。",
		["You don't know %s yet."] = "你还不会%s。",
		["Crafting %d: %s."] = "正在制作%d个：%s。",
		["This client can't craft from here."] = "此客户端无法从这里制作。",
		["The step still asks for %d."] = "该步骤还需要%d个。",
		["Your bags hold materials for %d."] = "背包里的材料够做%d个。",
		["Crafts them in the profession window, only when you click. Never in combat."] = "只在你点击时于专业窗口中制作。战斗中不会制作。",
		["Craft button"] = "制作按钮",
		["On a profession guide's craft step, a button below the guide window crafts what the step still asks for, as many as the materials in your bags allow. It opens the profession window first when it is closed. Only on your click, never in combat."] = "在专业指南的制作步骤中，指南窗口下方的按钮会制作该步骤还需要的数量，以背包材料允许的为限。专业窗口关闭时会先打开它。只在你点击时，战斗中不会。",
		["Looted %s"] = "已拾取 %s",
		["Looted"] = "已拾取",
		["Mark looted treasures"] = "标记已拾取的宝藏",
		["Treasures this character has looted (or whose quest is done) are dimmed on the map, with when in the tooltip."] = "此角色已拾取（或其任务已完成）的宝藏在地图上变暗，提示中显示拾取时间。",
		["Hide looted treasures"] = "隐藏已拾取的宝藏",
		["Looted treasures leave the map instead."] = "已拾取的宝藏改为从地图上移除。",
	},
	zhTW = {
		["Craft %d: %s"] = "製作%d個：%s",
		["Open %s to craft"] = "打開%s以製作",
		["No materials for %s"] = "沒有%s的材料",
		["your profession"] = "你的專業",
		["You can't craft in combat."] = "戰鬥中無法製作。",
		["No materials in your bags for %s."] = "背包裡沒有%s的材料。",
		["Opening %s: click again to craft."] = "正在打開%s：再次點擊以製作。",
		["Open your %s window, then click again."] = "請打開%s視窗，然後再次點擊。",
		["%s isn't in the open profession window."] = "打開的專業視窗中沒有%s。",
		["You don't know %s yet."] = "你還不會%s。",
		["Crafting %d: %s."] = "正在製作%d個：%s。",
		["This client can't craft from here."] = "此用戶端無法從這裡製作。",
		["The step still asks for %d."] = "該步驟還需要%d個。",
		["Your bags hold materials for %d."] = "背包裡的材料夠做%d個。",
		["Crafts them in the profession window, only when you click. Never in combat."] = "只在你點擊時於專業視窗中製作。戰鬥中不會製作。",
		["Craft button"] = "製作按鈕",
		["On a profession guide's craft step, a button below the guide window crafts what the step still asks for, as many as the materials in your bags allow. It opens the profession window first when it is closed. Only on your click, never in combat."] = "在專業指南的製作步驟中，指南視窗下方的按鈕會製作該步驟還需要的數量，以背包材料允許的為限。專業視窗關閉時會先打開它。只在你點擊時，戰鬥中不會。",
		["Looted %s"] = "已拾取 %s",
		["Looted"] = "已拾取",
		["Mark looted treasures"] = "標記已拾取的寶藏",
		["Treasures this character has looted (or whose quest is done) are dimmed on the map, with when in the tooltip."] = "此角色已拾取（或其任務已完成）的寶藏在地圖上變暗，提示中顯示拾取時間。",
		["Hide looted treasures"] = "隱藏已拾取的寶藏",
		["Looted treasures leave the map instead."] = "已拾取的寶藏改為從地圖上移除。",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

local type, tonumber, ipairs, rawget, floor, format = type, tonumber, ipairs, rawget, math.floor, string.format

ns.RegisterDefaults("qol", { craftButton = true })

local Craft = {}
QoL.Craft = Craft

local function fn(f)
	if type(f) == "function" then return f end
	return nil
end

-- The client's trade-skill namespace when it is a real one.
local function tradeUI()
	local T = rawget(_G, "C_TradeSkillUI")
	if type(T) == "table" then return T end
	return nil
end

local function fighting()
	local lock = fn(rawget(_G, "InCombatLockdown"))
	return lock and lock() and true or false
end

---------------------------------------------------------------------------
-- The profession window
---------------------------------------------------------------------------

-- TRADE_SKILL_SHOW .. TRADE_SKILL_CLOSE; the game's own windows as well (a reload with one open).
local shownByEvent = false
local WINDOWS = { "ProfessionsFrame", "TradeSkillFrame" }

local function windowShown()
	if shownByEvent then return true end
	for _, name in ipairs(WINDOWS) do
		local f = rawget(_G, name)
		if type(f) == "table" and fn(f.IsShown) and f:IsShown() then return true end
	end
	return false
end

-- The open window's skill line or name, when the client says.
local function openProfession()
	local T = tradeUI()
	local base = T and fn(T.GetBaseProfessionInfo)
	if base then
		local ok, info = pcall(base)
		local id = ok and type(info) == "table" and info.professionID
		if type(id) == "number" and id > 0 then return id, nil end
	end
	local lineOf = fn(rawget(_G, "GetTradeSkillLine"))
	if lineOf then
		local ok, name = pcall(lineOf)
		if ok and type(name) == "string" and name ~= "" and name ~= "UNKNOWN" then return nil, name end
	end
	return nil, nil
end

function Craft.WindowOpen(line)
	if not windowShown() then return false end
	if type(line) ~= "number" then return true end
	local id, name = openProfession()
	if id then return id == line end
	if name then
		local want = ns.Compat.GetSkillLineName and ns.Compat.GetSkillLineName(line)
		if want then return name == want end
	end
	return true
end

local function canOpen(line)
	local T = tradeUI()
	return type(line) == "number" and T ~= nil and fn(T.OpenTradeSkill) ~= nil
end

---------------------------------------------------------------------------
-- The plan
---------------------------------------------------------------------------

local function recipeInfo(spell)
	local T = tradeUI()
	local get = T and fn(T.GetRecipeInfo)
	if not get then return nil end
	local ok, info = pcall(get, spell)
	if ok and type(info) == "table" then return info end
	return nil
end

-- What the bags (and the open window's own count) allow; nil when nothing says.
local function makeable(goal, open)
	local n
	if type(goal.reagents) == "table" then
		for _, r in ipairs(goal.reagents) do
			local per = tonumber(r.count) or 1
			if type(r) == "table" and r.item and per > 0 then
				local k = floor((ns.Compat.GetItemCount(r.item) or 0) / per)
				if not n or k < n then n = k end
			end
		end
	end
	if open then
		local info = recipeInfo(goal.spell)
		local avail = info and tonumber(info.numAvailable)
		if avail and avail >= 0 and (not n or avail < n) then n = avail end
	end
	return n
end

local function spellName(goal)
	local N = ns.Names
	return (N and N.Spell and N.Spell(goal.spell)) or goal.spellName or tostring(goal.spell)
end

function Craft.Plan(view, raw)
	if not view then view, raw = QoL.CurrentStep() end
	if type(view) ~= "table" then return nil end
	local E = ns.Engine
	if not (E and E.CraftsLeft) then return nil end
	local goals = view.goals or {}
	for g = 1, #goals do
		local gv = goals[g]
		local goal = raw and raw[g]
		if type(gv) == "table" and gv.t == "craft" and QoL.Open(gv) and type(goal) == "table" and type(goal.spell) == "number" then
			local needed = E.CraftsLeft(goal)
			if needed > 0 then
				local line = tonumber(goal.skillLine)
				local open = Craft.WindowOpen(line)
				local have = makeable(goal, open)
				local count = needed
				if have and have < count then count = have end
				local C = ns.Compat
				return {
					goal = goal, spell = goal.spell, name = spellName(goal), line = line,
					profession = line and C.GetSkillLineName and C.GetSkillLineName(line) or L["your profession"],
					needed = needed, makeable = have, count = count, open = open, canOpen = canOpen(line),
				}
			end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Crafting, on the click
---------------------------------------------------------------------------

-- The recipe's line in the open window (the classic list), by its name.
local function classicIndex(plan)
	local count, info = fn(rawget(_G, "GetNumTradeSkills")), fn(rawget(_G, "GetTradeSkillInfo"))
	if not (count and info) then return nil end
	local n = tonumber(count()) or 0
	local other = plan.goal.spellName
	for i = 1, n do
		local name, kind = info(i)
		if kind ~= "header" and type(name) == "string" and (name == plan.name or name == other) then return i end
	end
	return nil
end

function Craft.Do()
	if fighting() then
		ns.Print(L["You can't craft in combat."])
		return false, "combat"
	end
	local plan = Craft.Plan()
	if not plan then return false, "none" end
	if not plan.open then
		if plan.canOpen then
			pcall(tradeUI().OpenTradeSkill, plan.line)
			ns.Print(format(L["Opening %s: click again to craft."], plan.profession))
			return false, "opened"
		end
		ns.Print(format(L["Open your %s window, then click again."], plan.profession))
		return false, "closed"
	end
	local info = recipeInfo(plan.spell)
	if info and info.learned == false then
		ns.Print(format(L["You don't know %s yet."], plan.name))
		return false, "unknown"
	end
	if plan.count <= 0 then
		ns.Print(format(L["No materials in your bags for %s."], plan.name))
		return false, "materials"
	end
	local T = tradeUI()
	local craft = T and fn(T.CraftRecipe)
	if craft then
		craft(plan.spell, plan.count)
	else
		local doIt = fn(rawget(_G, "DoTradeSkill"))
		if not doIt then
			ns.Print(L["This client can't craft from here."])
			return false, "api"
		end
		local index = classicIndex(plan)
		if not index then
			ns.Print(format(L["%s isn't in the open profession window."], plan.name))
			return false, "recipe"
		end
		doIt(index, plan.count)
	end
	ns.Print(format(L["Crafting %d: %s."], plan.count, plan.name))
	return true, plan.count
end

ns.RegisterEvent("TRADE_SKILL_SHOW", function()
	shownByEvent = true
	ns.Fire("CRAFT_WINDOW")
end)
ns.RegisterEvent("TRADE_SKILL_CLOSE", function()
	shownByEvent = false
	ns.Fire("CRAFT_WINDOW")
end)
