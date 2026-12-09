-- The step's NPC and the step macro (odd/tasks/zygor-rest.md S1b, S1c), with their words in the client's language
-- (English is the key, the other languages are the LOCALES table below, applied to ns.L at load). UI/StepModel.lua
-- draws the NPC beside the guide window. Original AzerothRoute code (GPL-3.0-only).
--
--   StepExtras.StepNpc(view, raw) -> creature id | nil   the creature the current step sends you to: the first
--       open goal (guide order) that talks to, accepts from, turns in to, trains at, buys from... an NPC, or kills
--       a mob, with a numeric id. view, raw: QoL.CurrentStep()'s, read when nil.
--
-- The step macro (StepMacro): one macro for this character, NAME, whose body (StepMacro.Body) presses the step key
-- (AzerothRouteStepButton, QoL/Buttons.lua: its secure button, bound as CLICK AzerothRouteStepButton:LeftButton),
-- a press and a release, as a key does; the player's ActionButtonUseKeyDown picks which one acts.
--
--   StepMacro.Make() -> true | false, why ("api", "combat", "full")   only on the player's click (the guide
--       window's menu, Options): made with CreateMacro the first time, kept current with EditMacro after, and put
--       on the cursor (PickupMacro). Never in combat; never past MAX_CHARACTER_MACROS. Each outcome says so in chat.
--   StepMacro.Sync() -> true when it rewrote the macro   at login, out of combat, an existing macro whose body is
--       not the current one gets it; a missing macro is never made here.
--   StepMacro.MenuItem() -> the guide window's menu entry (off in combat).

local ADDON, ns = ...
local L = ns.L
local QoL = ns.QoL
if not (L and QoL) then return end

local LOCALES = {
	es = {
		["Make step macro"] = "Crear macro del paso",
		["Puts a macro on your cursor that does what the step key does: drop it on an action bar."] = "Pone en tu cursor una macro que hace lo mismo que la tecla del paso: suéltala en una barra de acción.",
		["You can't make the step macro in combat."] = "No puedes crear la macro del paso en combate.",
		["Your character macros are full (%d of %d). Delete one to make room for the step macro."] = "Tus macros de personaje están llenas (%d de %d). Borra una para dejar sitio a la macro del paso.",
		["Step macro on your cursor: drop it on an action bar."] = "Macro del paso en tu cursor: suéltala en una barra de acción.",
		["This client can't make macros."] = "Este cliente no puede crear macros.",
		["Step NPC model"] = "Modelo del PNJ del paso",
		["Beside the guide window, a 3D model of the NPC or mob the current step sends you to. Hidden on steps with none. Drag it to turn it."] = "Junto a la ventana de la guía, un modelo 3D del PNJ o enemigo al que te manda el paso actual. Se oculta en los pasos que no tienen. Arrástralo para girarlo.",
		["Show it in combat"] = "Mostrarlo en combate",
		["Keeps the step's NPC model up while you fight."] = "Mantiene el modelo del PNJ del paso mientras luchas.",
		["Step macro"] = "Macro del paso",
		["Make macro"] = "Crear macro",
		["Makes a macro for this character that does what the step key does and puts it on your cursor, to drop on an action bar. Never in combat."] = "Crea una macro para este personaje que hace lo mismo que la tecla del paso y la pone en tu cursor para soltarla en una barra de acción. Nunca en combate.",
	},
	deDE = {
		["Make step macro"] = "Schritt-Makro erstellen",
		["Puts a macro on your cursor that does what the step key does: drop it on an action bar."] = "Legt ein Makro auf deinen Mauszeiger, das tut, was die Schritt-Taste tut: Zieh es auf eine Aktionsleiste.",
		["You can't make the step macro in combat."] = "Im Kampf kannst du das Schritt-Makro nicht erstellen.",
		["Your character macros are full (%d of %d). Delete one to make room for the step macro."] = "Deine Charaktermakros sind voll (%d von %d). Lösche eins, um Platz für das Schritt-Makro zu machen.",
		["Step macro on your cursor: drop it on an action bar."] = "Schritt-Makro am Mauszeiger: Zieh es auf eine Aktionsleiste.",
		["This client can't make macros."] = "Dieser Client kann keine Makros erstellen.",
		["Step NPC model"] = "Modell des Schritt-NPCs",
		["Beside the guide window, a 3D model of the NPC or mob the current step sends you to. Hidden on steps with none. Drag it to turn it."] = "Neben dem Leitfadenfenster ein 3D-Modell des NPCs oder Gegners, zu dem dich der aktuelle Schritt schickt. Bei Schritten ohne einen ausgeblendet. Ziehen dreht es.",
		["Show it in combat"] = "Im Kampf zeigen",
		["Keeps the step's NPC model up while you fight."] = "Lässt das Modell des Schritt-NPCs sichtbar, während du kämpfst.",
		["Step macro"] = "Schritt-Makro",
		["Make macro"] = "Makro erstellen",
		["Makes a macro for this character that does what the step key does and puts it on your cursor, to drop on an action bar. Never in combat."] = "Erstellt für diesen Charakter ein Makro, das tut, was die Schritt-Taste tut, und legt es auf deinen Mauszeiger, um es auf eine Aktionsleiste zu ziehen. Nie im Kampf.",
	},
	frFR = {
		["Make step macro"] = "Créer la macro d'étape",
		["Puts a macro on your cursor that does what the step key does: drop it on an action bar."] = "Place sur votre curseur une macro qui fait ce que fait la touche d'étape : déposez-la sur une barre d'action.",
		["You can't make the step macro in combat."] = "Impossible de créer la macro d'étape en combat.",
		["Your character macros are full (%d of %d). Delete one to make room for the step macro."] = "Vos macros de personnage sont pleines (%d sur %d). Supprimez-en une pour faire de la place à la macro d'étape.",
		["Step macro on your cursor: drop it on an action bar."] = "Macro d'étape sur votre curseur : déposez-la sur une barre d'action.",
		["This client can't make macros."] = "Ce client ne peut pas créer de macros.",
		["Step NPC model"] = "Modèle du PNJ de l'étape",
		["Beside the guide window, a 3D model of the NPC or mob the current step sends you to. Hidden on steps with none. Drag it to turn it."] = "À côté de la fenêtre du guide, un modèle 3D du PNJ ou du monstre vers lequel l'étape actuelle vous envoie. Masqué sur les étapes qui n'en ont pas. Faites-le glisser pour le tourner.",
		["Show it in combat"] = "L'afficher en combat",
		["Keeps the step's NPC model up while you fight."] = "Garde le modèle du PNJ de l'étape affiché pendant le combat.",
		["Step macro"] = "Macro d'étape",
		["Make macro"] = "Créer la macro",
		["Makes a macro for this character that does what the step key does and puts it on your cursor, to drop on an action bar. Never in combat."] = "Crée pour ce personnage une macro qui fait ce que fait la touche d'étape et la place sur votre curseur, à déposer sur une barre d'action. Jamais en combat.",
	},
	ptBR = {
		["Make step macro"] = "Criar macro da etapa",
		["Puts a macro on your cursor that does what the step key does: drop it on an action bar."] = "Coloca no cursor uma macro que faz o mesmo que a tecla da etapa: solte-a numa barra de ações.",
		["You can't make the step macro in combat."] = "Não é possível criar a macro da etapa em combate.",
		["Your character macros are full (%d of %d). Delete one to make room for the step macro."] = "Suas macros de personagem estão cheias (%d de %d). Apague uma para abrir espaço para a macro da etapa.",
		["Step macro on your cursor: drop it on an action bar."] = "Macro da etapa no cursor: solte-a numa barra de ações.",
		["This client can't make macros."] = "Este cliente não pode criar macros.",
		["Step NPC model"] = "Modelo do PNJ da etapa",
		["Beside the guide window, a 3D model of the NPC or mob the current step sends you to. Hidden on steps with none. Drag it to turn it."] = "Ao lado da janela do guia, um modelo 3D do PNJ ou inimigo para o qual a etapa atual te manda. Oculto nas etapas sem um. Arraste para girá-lo.",
		["Show it in combat"] = "Mostrar em combate",
		["Keeps the step's NPC model up while you fight."] = "Mantém o modelo do PNJ da etapa visível enquanto você luta.",
		["Step macro"] = "Macro da etapa",
		["Make macro"] = "Criar macro",
		["Makes a macro for this character that does what the step key does and puts it on your cursor, to drop on an action bar. Never in combat."] = "Cria uma macro para este personagem que faz o mesmo que a tecla da etapa e a coloca no cursor, para soltar numa barra de ações. Nunca em combate.",
	},
	ruRU = {
		["Make step macro"] = "Создать макрос шага",
		["Puts a macro on your cursor that does what the step key does: drop it on an action bar."] = "Помещает на курсор макрос, который делает то же, что клавиша шага: перетащите его на панель команд.",
		["You can't make the step macro in combat."] = "Нельзя создать макрос шага в бою.",
		["Your character macros are full (%d of %d). Delete one to make room for the step macro."] = "Макросы персонажа заполнены (%d из %d). Удалите один, чтобы освободить место для макроса шага.",
		["Step macro on your cursor: drop it on an action bar."] = "Макрос шага на курсоре: перетащите его на панель команд.",
		["This client can't make macros."] = "Этот клиент не может создавать макросы.",
		["Step NPC model"] = "Модель НИП шага",
		["Beside the guide window, a 3D model of the NPC or mob the current step sends you to. Hidden on steps with none. Drag it to turn it."] = "Рядом с окном гида — 3D-модель НИП или противника, к которому ведёт текущий шаг. Скрыта на шагах без него. Перетащите, чтобы повернуть.",
		["Show it in combat"] = "Показывать в бою",
		["Keeps the step's NPC model up while you fight."] = "Модель НИП шага остаётся на экране во время боя.",
		["Step macro"] = "Макрос шага",
		["Make macro"] = "Создать макрос",
		["Makes a macro for this character that does what the step key does and puts it on your cursor, to drop on an action bar. Never in combat."] = "Создаёт для этого персонажа макрос, который делает то же, что клавиша шага, и помещает его на курсор, чтобы перетащить на панель команд. Никогда в бою.",
	},
	koKR = {
		["Make step macro"] = "단계 매크로 만들기",
		["Puts a macro on your cursor that does what the step key does: drop it on an action bar."] = "단계 키와 같은 일을 하는 매크로를 커서에 올립니다. 행동 단축바에 놓으세요.",
		["You can't make the step macro in combat."] = "전투 중에는 단계 매크로를 만들 수 없습니다.",
		["Your character macros are full (%d of %d). Delete one to make room for the step macro."] = "캐릭터 매크로가 가득 찼습니다(%d/%d). 단계 매크로를 위해 하나를 지우세요.",
		["Step macro on your cursor: drop it on an action bar."] = "단계 매크로가 커서에 있습니다. 행동 단축바에 놓으세요.",
		["This client can't make macros."] = "이 클라이언트는 매크로를 만들 수 없습니다.",
		["Step NPC model"] = "단계 NPC 모델",
		["Beside the guide window, a 3D model of the NPC or mob the current step sends you to. Hidden on steps with none. Drag it to turn it."] = "가이드 창 옆에 현재 단계가 안내하는 NPC나 몬스터의 3D 모델을 보여 줍니다. 없는 단계에서는 숨겨집니다. 끌어서 돌릴 수 있습니다.",
		["Show it in combat"] = "전투 중에도 표시",
		["Keeps the step's NPC model up while you fight."] = "전투 중에도 단계 NPC 모델을 계속 보여 줍니다.",
		["Step macro"] = "단계 매크로",
		["Make macro"] = "매크로 만들기",
		["Makes a macro for this character that does what the step key does and puts it on your cursor, to drop on an action bar. Never in combat."] = "단계 키와 같은 일을 하는 이 캐릭터용 매크로를 만들어 커서에 올립니다. 행동 단축바에 놓으세요. 전투 중에는 만들지 않습니다.",
	},
	zhCN = {
		["Make step macro"] = "创建步骤宏",
		["Puts a macro on your cursor that does what the step key does: drop it on an action bar."] = "在光标上放一个与步骤键作用相同的宏：把它放到动作条上。",
		["You can't make the step macro in combat."] = "战斗中无法创建步骤宏。",
		["Your character macros are full (%d of %d). Delete one to make room for the step macro."] = "你的角色宏已满（%d/%d）。删除一个为步骤宏腾出位置。",
		["Step macro on your cursor: drop it on an action bar."] = "步骤宏在你的光标上：把它放到动作条上。",
		["This client can't make macros."] = "此客户端无法创建宏。",
		["Step NPC model"] = "步骤NPC模型",
		["Beside the guide window, a 3D model of the NPC or mob the current step sends you to. Hidden on steps with none. Drag it to turn it."] = "在指南窗口旁显示当前步骤要你去找的NPC或怪物的3D模型。没有时隐藏。拖动可旋转。",
		["Show it in combat"] = "战斗中显示",
		["Keeps the step's NPC model up while you fight."] = "战斗时也保留步骤NPC模型。",
		["Step macro"] = "步骤宏",
		["Make macro"] = "创建宏",
		["Makes a macro for this character that does what the step key does and puts it on your cursor, to drop on an action bar. Never in combat."] = "为此角色创建一个与步骤键作用相同的宏并放到你的光标上，以便放到动作条上。战斗中不会创建。",
	},
	zhTW = {
		["Make step macro"] = "建立步驟巨集",
		["Puts a macro on your cursor that does what the step key does: drop it on an action bar."] = "在游標上放一個與步驟鍵作用相同的巨集：把它放到快捷列上。",
		["You can't make the step macro in combat."] = "戰鬥中無法建立步驟巨集。",
		["Your character macros are full (%d of %d). Delete one to make room for the step macro."] = "你的角色巨集已滿（%d/%d）。刪除一個為步驟巨集騰出位置。",
		["Step macro on your cursor: drop it on an action bar."] = "步驟巨集在你的游標上：把它放到快捷列上。",
		["This client can't make macros."] = "此用戶端無法建立巨集。",
		["Step NPC model"] = "步驟NPC模型",
		["Beside the guide window, a 3D model of the NPC or mob the current step sends you to. Hidden on steps with none. Drag it to turn it."] = "在指南視窗旁顯示目前步驟要你去找的NPC或怪物的3D模型。沒有時隱藏。拖曳可旋轉。",
		["Show it in combat"] = "戰鬥中顯示",
		["Keeps the step's NPC model up while you fight."] = "戰鬥時也保留步驟NPC模型。",
		["Step macro"] = "步驟巨集",
		["Make macro"] = "建立巨集",
		["Makes a macro for this character that does what the step key does and puts it on your cursor, to drop on an action bar. Never in combat."] = "為此角色建立一個與步驟鍵作用相同的巨集並放到你的游標上，以便放到快捷列上。戰鬥中不會建立。",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

local type, format = type, string.format

ns.RegisterDefaults("qol", { stepModel = true, stepModelCombat = false })

local SX = {}
QoL.StepExtras = SX

---------------------------------------------------------------------------
-- The step's NPC
---------------------------------------------------------------------------

-- Goals whose NPC you go to (talk, accept, turn in, train, buy...), and kill goals whose mob you go to.
local NPC_GOALS = { accept = true, turnin = true, talk = true, train = true, vendor = true, buy = true, auction = true,
	sethome = true, getfp = true, learn = true, kill = true }

function SX.StepNpc(view, raw)
	if not view then view, raw = QoL.CurrentStep() end
	if type(view) ~= "table" then return nil end
	local goals = view.goals or {}
	for g = 1, #goals do
		local gv = goals[g]
		local rg = raw and raw[g] or gv
		if type(gv) == "table" and NPC_GOALS[gv.t] and QoL.Open(gv) then
			local id = gv.npc
			if type(id) ~= "number" and type(rg) == "table" then id = rg.npc end
			if type(id) == "number" and id > 0 then return id end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- The step macro
---------------------------------------------------------------------------

local MK = {}
QoL.StepMacro = MK

MK.NAME = "AzerothRouteStep"
MK.ICON = "INV_Misc_Map_01"
-- The step key's secure button (QoL/Buttons.lua), pressed and released.
local STEP_BUTTON = "AzerothRouteStepButton"
local BODY = "/click " .. STEP_BUTTON .. " LeftButton 1\n/click " .. STEP_BUTTON .. " LeftButton"

function MK.Body() return BODY end

local function api(name)
	local f = _G[name]
	if type(f) == "function" then return f end
	return nil
end

local function fighting()
	local lock = api("InCombatLockdown")
	return lock and lock() and true or false
end

-- The macro's index, or nil.
local function existing()
	local byName = api("GetMacroIndexByName")
	local i = byName and byName(MK.NAME)
	if type(i) == "number" and i > 0 then return i end
	return nil
end

-- The macro's icon now (the player may have picked another), else ours.
local function iconOf(index)
	local info = api("GetMacroInfo")
	local _, icon = nil, nil
	if info then _, icon = info(index) end
	return icon or MK.ICON
end

function MK.Make()
	if not (api("CreateMacro") and api("EditMacro") and api("GetMacroIndexByName") and api("GetNumMacros") and api("PickupMacro")) then
		ns.Print(L["This client can't make macros."])
		return false, "api"
	end
	if fighting() then
		ns.Print(L["You can't make the step macro in combat."])
		return false, "combat"
	end
	local index = existing()
	if index then
		index = EditMacro(index, MK.NAME, iconOf(index), BODY) or index
	else
		local _, perCharacter = GetNumMacros()
		local most = tonumber(MAX_CHARACTER_MACROS) or 18
		if (tonumber(perCharacter) or 0) >= most then
			ns.Print(format(L["Your character macros are full (%d of %d). Delete one to make room for the step macro."], tonumber(perCharacter) or most, most))
			return false, "full"
		end
		index = CreateMacro(MK.NAME, MK.ICON, BODY, true)
		if type(index) ~= "number" or index <= 0 then
			ns.Print(format(L["Your character macros are full (%d of %d). Delete one to make room for the step macro."], most, most))
			return false, "full"
		end
	end
	PickupMacro(index)
	ns.Print(L["Step macro on your cursor: drop it on an action bar."])
	return true
end

function MK.Sync()
	if not (api("EditMacro") and api("GetMacroIndexByName") and api("GetMacroBody")) or fighting() then return false end
	local index = existing()
	if not index or GetMacroBody(index) == BODY then return false end
	EditMacro(index, MK.NAME, iconOf(index), BODY)
	return true
end

function MK.MenuItem()
	return { text = L["Make step macro"], icon = "icon-interact", disabled = fighting(),
		tip = L["Puts a macro on your cursor that does what the step key does: drop it on an action bar."],
		onClick = function() MK.Make() end }
end

ns.OnLogin(function() MK.Sync() end)
