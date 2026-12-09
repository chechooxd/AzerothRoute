-- Party step-sync on top of party sync (Quests/Party.lua, its "2P|" place
-- and "2G|" request): following the party leader's step, and waiting for the
-- party at a step. Original AzerothRoute code (GPL-3.0-only).
--
-- Follow the party leader's step (party.followLeader, off until the player
-- turns it on: that switch is the consent). With it on, the leader's
-- "Sync to my guide" on the guide you have open is accepted without a
-- prompt, and when the leader's place ("2P|") is ahead of yours on that
-- guide you jump to it (Engine.SkipUpTo, keeping the steps the leader does
-- not have; your ticks and skips stay). Never backwards, never another
-- guide (ignored: their request on another guide still asks with the
-- prompt), never a member who does not lead, nothing while you lead. Off,
-- every request asks first, as before.
--
-- Wait here (Party.WaitForParty; the party panel's button, /azerothroute
-- party wait): remembers your live step; the guide window's party line
-- names the members on your guide who have not reached it ("Waiting for the
-- party: Ben (2 steps behind)"), and once every member on it has (on it or
-- past it, counting only the steps you both have) chat says so, a sound
-- plays and the wait ends. You moving on keeps it; Wait here again stops it,
-- another guide or leaving the party ends it. Counted: members who run
-- AzerothRoute, are online and are on that guide with a step known there;
-- members who leave or go offline drop out of it, a reload keeps their
-- place, members on another guide are ignored and those without
-- AzerothRoute are named once and never counted. Nothing is sent.

local ADDON, ns = ...
local L = ns.L
local Party = ns.Party
if not (L and Party) then return end

local LOCALES = {
	es = {
		["Following %s: jumped to their step."] = "Siguiendo a %s: saltaste a su paso.",
		["Waiting for the party: %s"] = "Esperando al grupo: %s",
		["Waiting for the party"] = "Esperando al grupo",
		["%s (1 step behind)"] = "%s (1 paso atrás)",
		["%s (%d steps behind)"] = "%s (%d pasos atrás)",
		["Everyone has reached the step you're waiting at."] = "Todos han llegado al paso en el que esperas.",
		["Stopped waiting for the party."] = "Ya no esperas al grupo.",
		["Stopped waiting for the party: you changed guide."] = "Ya no esperas al grupo: cambiaste de guía.",
		["You're not in a party."] = "No estás en un grupo.",
		["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."] = "Activa antes «Mostrar el progreso de mi grupo en la guía»: Opciones > Misiones > Misiones > Grupo.",
		["Open a guide you haven't finished first."] = "Abre antes una guía que no hayas terminado.",
		["Waiting for the party at this step: you'll hear when everyone has reached it."] = "Esperando al grupo en este paso: te avisaremos cuando todos lleguen.",
		["Not counted (no AzerothRoute heard): %s"] = "Sin contar (no se oyó AzerothRoute): %s",
		["You'll follow the party leader's step on the guide you have open."] = "Seguirás el paso del líder del grupo en la guía que tienes abierta.",
		["You no longer follow the party leader's step."] = "Ya no sigues el paso del líder del grupo.",
		["Wait here"] = "Esperar aquí",
		["Stop waiting"] = "Dejar de esperar",
		["Waits for the party at your step: the guide window's party line names who is behind, and chat tells you when everyone has reached it."] = "Espera al grupo en tu paso: la línea del grupo de la ventana de la guía dice quién va atrasado, y el chat te avisa cuando todos han llegado.",
		["Follow the party leader's step"] = "Seguir el paso del líder del grupo",
		["When the party leader moves ahead on the guide you have open, you jump to their step, and their Sync to my guide is accepted without a prompt. Other guides are ignored. Off: every request asks you first."] = "Cuando el líder del grupo avanza en la guía que tienes abierta, saltas a su paso, y su «Sincronizar con mi guía» se acepta sin preguntar. Las demás guías se ignoran. Desactivado: cada petición te pregunta antes.",
		["Party steps"] = "Pasos del grupo",
	},
	deDE = {
		["Following %s: jumped to their step."] = "Du folgst %s: zu dessen Schritt gesprungen.",
		["Waiting for the party: %s"] = "Warten auf die Gruppe: %s",
		["Waiting for the party"] = "Warten auf die Gruppe",
		["%s (1 step behind)"] = "%s (1 Schritt zurück)",
		["%s (%d steps behind)"] = "%s (%d Schritte zurück)",
		["Everyone has reached the step you're waiting at."] = "Alle haben den Schritt erreicht, an dem du wartest.",
		["Stopped waiting for the party."] = "Du wartest nicht mehr auf die Gruppe.",
		["Stopped waiting for the party: you changed guide."] = "Du wartest nicht mehr auf die Gruppe: du hast den Leitfaden gewechselt.",
		["You're not in a party."] = "Du bist in keiner Gruppe.",
		["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."] = "Schalte zuerst „Fortschritt meiner Gruppe im Leitfaden zeigen“ ein: Optionen > Questen > Quests > Gruppe.",
		["Open a guide you haven't finished first."] = "Öffne zuerst einen Leitfaden, den du nicht beendet hast.",
		["Waiting for the party at this step: you'll hear when everyone has reached it."] = "Warten auf die Gruppe an diesem Schritt: du erfährst es, wenn alle ihn erreicht haben.",
		["Not counted (no AzerothRoute heard): %s"] = "Nicht gezählt (kein AzerothRoute gehört): %s",
		["You'll follow the party leader's step on the guide you have open."] = "Du folgst dem Schritt des Gruppenleiters im geöffneten Leitfaden.",
		["You no longer follow the party leader's step."] = "Du folgst dem Schritt des Gruppenleiters nicht mehr.",
		["Wait here"] = "Hier warten",
		["Stop waiting"] = "Nicht mehr warten",
		["Waits for the party at your step: the guide window's party line names who is behind, and chat tells you when everyone has reached it."] = "Wartet an deinem Schritt auf die Gruppe: die Gruppenzeile im Leitfadenfenster nennt, wer zurückliegt, und der Chat sagt dir, wenn alle ihn erreicht haben.",
		["Follow the party leader's step"] = "Dem Schritt des Gruppenleiters folgen",
		["When the party leader moves ahead on the guide you have open, you jump to their step, and their Sync to my guide is accepted without a prompt. Other guides are ignored. Off: every request asks you first."] = "Geht der Gruppenleiter im geöffneten Leitfaden weiter, springst du zu seinem Schritt, und sein „Mit meinem Leitfaden abgleichen“ wird ohne Nachfrage angenommen. Andere Leitfäden werden ignoriert. Aus: jede Anfrage fragt dich zuerst.",
		["Party steps"] = "Gruppenschritte",
	},
	frFR = {
		["Following %s: jumped to their step."] = "Vous suivez %s : saut à son étape.",
		["Waiting for the party: %s"] = "En attente du groupe : %s",
		["Waiting for the party"] = "En attente du groupe",
		["%s (1 step behind)"] = "%s (1 étape en retard)",
		["%s (%d steps behind)"] = "%s (%d étapes en retard)",
		["Everyone has reached the step you're waiting at."] = "Tout le monde a atteint l'étape où vous attendez.",
		["Stopped waiting for the party."] = "Vous n'attendez plus le groupe.",
		["Stopped waiting for the party: you changed guide."] = "Vous n'attendez plus le groupe : vous avez changé de guide.",
		["You're not in a party."] = "Vous n'êtes pas dans un groupe.",
		["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."] = "Activez d'abord « Afficher la progression de mon groupe dans le guide » : Options > Quêtes > Quêtes > Groupe.",
		["Open a guide you haven't finished first."] = "Ouvrez d'abord un guide que vous n'avez pas terminé.",
		["Waiting for the party at this step: you'll hear when everyone has reached it."] = "En attente du groupe à cette étape : vous serez prévenu quand tout le monde l'aura atteinte.",
		["Not counted (no AzerothRoute heard): %s"] = "Non comptés (AzerothRoute non détecté) : %s",
		["You'll follow the party leader's step on the guide you have open."] = "Vous suivrez l'étape du chef de groupe dans le guide ouvert.",
		["You no longer follow the party leader's step."] = "Vous ne suivez plus l'étape du chef de groupe.",
		["Wait here"] = "Attendre ici",
		["Stop waiting"] = "Ne plus attendre",
		["Waits for the party at your step: the guide window's party line names who is behind, and chat tells you when everyone has reached it."] = "Attend le groupe à votre étape : la ligne du groupe de la fenêtre du guide indique qui est en retard, et la discussion vous prévient quand tout le monde l'a atteinte.",
		["Follow the party leader's step"] = "Suivre l'étape du chef de groupe",
		["When the party leader moves ahead on the guide you have open, you jump to their step, and their Sync to my guide is accepted without a prompt. Other guides are ignored. Off: every request asks you first."] = "Quand le chef de groupe avance dans le guide ouvert, vous sautez à son étape, et sa demande « Synchroniser sur mon guide » est acceptée sans question. Les autres guides sont ignorés. Désactivé : chaque demande vous est d'abord posée.",
		["Party steps"] = "Étapes du groupe",
	},
	ptBR = {
		["Following %s: jumped to their step."] = "Seguindo %s: você pulou para o passo dele.",
		["Waiting for the party: %s"] = "Esperando o grupo: %s",
		["Waiting for the party"] = "Esperando o grupo",
		["%s (1 step behind)"] = "%s (1 passo atrás)",
		["%s (%d steps behind)"] = "%s (%d passos atrás)",
		["Everyone has reached the step you're waiting at."] = "Todos chegaram ao passo em que você está esperando.",
		["Stopped waiting for the party."] = "Você parou de esperar o grupo.",
		["Stopped waiting for the party: you changed guide."] = "Você parou de esperar o grupo: trocou de guia.",
		["You're not in a party."] = "Você não está em um grupo.",
		["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."] = "Ative antes \"Mostrar o progresso do meu grupo no guia\": Opções > Missões > Missões > Grupo.",
		["Open a guide you haven't finished first."] = "Abra antes um guia que você não terminou.",
		["Waiting for the party at this step: you'll hear when everyone has reached it."] = "Esperando o grupo neste passo: você será avisado quando todos chegarem.",
		["Not counted (no AzerothRoute heard): %s"] = "Não contados (AzerothRoute não detectado): %s",
		["You'll follow the party leader's step on the guide you have open."] = "Você seguirá o passo do líder do grupo no guia aberto.",
		["You no longer follow the party leader's step."] = "Você não segue mais o passo do líder do grupo.",
		["Wait here"] = "Esperar aqui",
		["Stop waiting"] = "Parar de esperar",
		["Waits for the party at your step: the guide window's party line names who is behind, and chat tells you when everyone has reached it."] = "Espera o grupo no seu passo: a linha do grupo da janela do guia diz quem está atrás, e o chat avisa quando todos chegarem.",
		["Follow the party leader's step"] = "Seguir o passo do líder do grupo",
		["When the party leader moves ahead on the guide you have open, you jump to their step, and their Sync to my guide is accepted without a prompt. Other guides are ignored. Off: every request asks you first."] = "Quando o líder do grupo avança no guia aberto, você pula para o passo dele, e o \"Sincronizar com meu guia\" dele é aceito sem perguntar. Outros guias são ignorados. Desligado: cada pedido pergunta antes.",
		["Party steps"] = "Passos do grupo",
	},
	ruRU = {
		["Following %s: jumped to their step."] = "Вы следуете за %s: переход к его шагу.",
		["Waiting for the party: %s"] = "Ожидание группы: %s",
		["Waiting for the party"] = "Ожидание группы",
		["%s (1 step behind)"] = "%s (отстаёт на 1 шаг)",
		["%s (%d steps behind)"] = "%s (отстаёт на %d шаг.)",
		["Everyone has reached the step you're waiting at."] = "Все дошли до шага, на котором вы ждёте.",
		["Stopped waiting for the party."] = "Вы больше не ждёте группу.",
		["Stopped waiting for the party: you changed guide."] = "Вы больше не ждёте группу: вы сменили руководство.",
		["You're not in a party."] = "Вы не в группе.",
		["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."] = "Сначала включите «Показывать прогресс группы в руководстве»: Настройки > Задания > Задания > Группа.",
		["Open a guide you haven't finished first."] = "Сначала откройте незавершённое руководство.",
		["Waiting for the party at this step: you'll hear when everyone has reached it."] = "Ожидание группы на этом шаге: вы узнаете, когда все до него дойдут.",
		["Not counted (no AzerothRoute heard): %s"] = "Не учитываются (AzerothRoute не обнаружен): %s",
		["You'll follow the party leader's step on the guide you have open."] = "Вы будете следовать за шагом лидера группы в открытом руководстве.",
		["You no longer follow the party leader's step."] = "Вы больше не следуете за шагом лидера группы.",
		["Wait here"] = "Ждать здесь",
		["Stop waiting"] = "Не ждать",
		["Waits for the party at your step: the guide window's party line names who is behind, and chat tells you when everyone has reached it."] = "Ждёт группу на вашем шаге: строка группы в окне руководства называет отстающих, а чат сообщит, когда все дойдут.",
		["Follow the party leader's step"] = "Следовать за шагом лидера группы",
		["When the party leader moves ahead on the guide you have open, you jump to their step, and their Sync to my guide is accepted without a prompt. Other guides are ignored. Off: every request asks you first."] = "Когда лидер группы продвигается в открытом руководстве, вы переходите к его шагу, а его «Синхронизировать с моим руководством» принимается без вопроса. Другие руководства игнорируются. Выкл.: каждый запрос сначала спрашивает вас.",
		["Party steps"] = "Шаги группы",
	},
	koKR = {
		["Following %s: jumped to their step."] = "%s 따라가기: 그 단계로 이동했습니다.",
		["Waiting for the party: %s"] = "파티 기다리는 중: %s",
		["Waiting for the party"] = "파티 기다리는 중",
		["%s (1 step behind)"] = "%s (1단계 뒤)",
		["%s (%d steps behind)"] = "%s (%d단계 뒤)",
		["Everyone has reached the step you're waiting at."] = "모두가 기다리는 단계에 도착했습니다.",
		["Stopped waiting for the party."] = "파티 기다리기를 멈췄습니다.",
		["Stopped waiting for the party: you changed guide."] = "파티 기다리기를 멈췄습니다: 가이드를 바꿨습니다.",
		["You're not in a party."] = "파티에 속해 있지 않습니다.",
		["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."] = "먼저 \"가이드에 파티 진행 상황 표시\"를 켜세요: 설정 > 퀘스트 진행 > 퀘스트 > 그룹.",
		["Open a guide you haven't finished first."] = "먼저 끝내지 않은 가이드를 여세요.",
		["Waiting for the party at this step: you'll hear when everyone has reached it."] = "이 단계에서 파티를 기다립니다: 모두 도착하면 알려 드립니다.",
		["Not counted (no AzerothRoute heard): %s"] = "제외됨 (AzerothRoute 없음): %s",
		["You'll follow the party leader's step on the guide you have open."] = "열려 있는 가이드에서 파티장의 단계를 따라갑니다.",
		["You no longer follow the party leader's step."] = "더 이상 파티장의 단계를 따라가지 않습니다.",
		["Wait here"] = "여기서 기다리기",
		["Stop waiting"] = "기다리기 중지",
		["Waits for the party at your step: the guide window's party line names who is behind, and chat tells you when everyone has reached it."] = "내 단계에서 파티를 기다립니다: 가이드 창의 파티 줄에 뒤처진 사람이 표시되고, 모두 도착하면 대화창에 알려 줍니다.",
		["Follow the party leader's step"] = "파티장의 단계 따라가기",
		["When the party leader moves ahead on the guide you have open, you jump to their step, and their Sync to my guide is accepted without a prompt. Other guides are ignored. Off: every request asks you first."] = "열려 있는 가이드에서 파티장이 앞으로 나아가면 그 단계로 이동하고, 파티장의 \"내 가이드에 맞추기\" 요청은 묻지 않고 수락합니다. 다른 가이드는 무시합니다. 끄면 모든 요청을 먼저 묻습니다.",
		["Party steps"] = "파티 단계",
	},
	zhCN = {
		["Following %s: jumped to their step."] = "正在跟随%s：已跳到其步骤。",
		["Waiting for the party: %s"] = "等待队伍：%s",
		["Waiting for the party"] = "等待队伍",
		["%s (1 step behind)"] = "%s（落后1步）",
		["%s (%d steps behind)"] = "%s（落后%d步）",
		["Everyone has reached the step you're waiting at."] = "所有人都已到达你等待的步骤。",
		["Stopped waiting for the party."] = "已停止等待队伍。",
		["Stopped waiting for the party: you changed guide."] = "已停止等待队伍：你更换了指南。",
		["You're not in a party."] = "你不在队伍中。",
		["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."] = "请先开启“在指南中显示队伍进度”：选项 > 任务 > 任务 > 队伍。",
		["Open a guide you haven't finished first."] = "请先打开一个尚未完成的指南。",
		["Waiting for the party at this step: you'll hear when everyone has reached it."] = "在此步骤等待队伍：所有人到达时会通知你。",
		["Not counted (no AzerothRoute heard): %s"] = "不计入（未检测到AzerothRoute）：%s",
		["You'll follow the party leader's step on the guide you have open."] = "你将在打开的指南中跟随队长的步骤。",
		["You no longer follow the party leader's step."] = "你不再跟随队长的步骤。",
		["Wait here"] = "在此等待",
		["Stop waiting"] = "停止等待",
		["Waits for the party at your step: the guide window's party line names who is behind, and chat tells you when everyone has reached it."] = "在你的步骤等待队伍：指南窗口的队伍行会列出落后的人，所有人到达时聊天框会通知你。",
		["Follow the party leader's step"] = "跟随队长的步骤",
		["When the party leader moves ahead on the guide you have open, you jump to their step, and their Sync to my guide is accepted without a prompt. Other guides are ignored. Off: every request asks you first."] = "队长在你打开的指南中前进时，你会跳到其步骤，且其“同步到我的指南”请求会被直接接受。其他指南将被忽略。关闭时：每个请求都会先询问你。",
		["Party steps"] = "队伍步骤",
	},
	zhTW = {
		["Following %s: jumped to their step."] = "正在跟隨%s：已跳到其步驟。",
		["Waiting for the party: %s"] = "等待隊伍：%s",
		["Waiting for the party"] = "等待隊伍",
		["%s (1 step behind)"] = "%s（落後1步）",
		["%s (%d steps behind)"] = "%s（落後%d步）",
		["Everyone has reached the step you're waiting at."] = "所有人都已到達你等待的步驟。",
		["Stopped waiting for the party."] = "已停止等待隊伍。",
		["Stopped waiting for the party: you changed guide."] = "已停止等待隊伍：你更換了指南。",
		["You're not in a party."] = "你不在隊伍中。",
		["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."] = "請先開啟「在指南中顯示隊伍進度」：選項 > 任務 > 任務 > 隊伍。",
		["Open a guide you haven't finished first."] = "請先打開一個尚未完成的指南。",
		["Waiting for the party at this step: you'll hear when everyone has reached it."] = "在此步驟等待隊伍：所有人到達時會通知你。",
		["Not counted (no AzerothRoute heard): %s"] = "不計入（未偵測到AzerothRoute）：%s",
		["You'll follow the party leader's step on the guide you have open."] = "你將在開啟的指南中跟隨隊長的步驟。",
		["You no longer follow the party leader's step."] = "你不再跟隨隊長的步驟。",
		["Wait here"] = "在此等待",
		["Stop waiting"] = "停止等待",
		["Waits for the party at your step: the guide window's party line names who is behind, and chat tells you when everyone has reached it."] = "在你的步驟等待隊伍：指南視窗的隊伍行會列出落後的人，所有人到達時聊天框會通知你。",
		["Follow the party leader's step"] = "跟隨隊長的步驟",
		["When the party leader moves ahead on the guide you have open, you jump to their step, and their Sync to my guide is accepted without a prompt. Other guides are ignored. Off: every request asks you first."] = "隊長在你開啟的指南中前進時，你會跳到其步驟，且其「同步到我的指南」請求會被直接接受。其他指南將被忽略。關閉時：每個請求都會先詢問你。",
		["Party steps"] = "隊伍步驟",
	},
}
LOCALES.esES = LOCALES.es
LOCALES.esMX = LOCALES.es

local loc = GetLocale and GetLocale()
if loc and LOCALES[loc] then
	for k, v in pairs(LOCALES[loc]) do L[k] = v end
end

local concat = table.concat

-- Off until the player turns it on: following moves your guide.
ns.RegisterDefaults("party", { followLeader = false })

local function grouped()
	return IsInGroup and IsInGroup() and not (IsInRaid and IsInRaid()) or false
end

---------------------------------------------------------------------------
-- Following the party leader's step
---------------------------------------------------------------------------

-- The party leader's roster key (Compat.UnitFullName) when it is not you;
-- nil when you lead, solo, in a raid, or while the client does not say.
function Party.LeaderKey()
	if not (grouped() and UnitIsGroupLeader and GetNumSubgroupMembers) then return nil end
	if UnitIsGroupLeader("player") then return nil end
	for i = 1, GetNumSubgroupMembers() or 0 do
		local unit = "party" .. i
		if UnitIsGroupLeader(unit) then
			local key = ns.Compat.UnitFullName(unit)
			return key or nil
		end
	end
	return nil
end

local function follows(key)
	return ns.Get("party.followLeader") == true and key ~= nil and key == Party.LeaderKey()
end

-- Chat after a jump to member `name`'s step.
function Party.Followed(name)
	ns.Print(L["Following %s: jumped to their step."]:format(name))
end

-- Party.lua asks on a "2G|" (Party.SyncOffer's offer): accepted without a
-- prompt only from the leader you follow, on the guide you have open, with
-- their step ahead of yours.
function Party.FollowsRequest(key, offer)
	return follows(key) and type(offer) == "table" and not offer.switch and not offer.ahead and not offer.same or false
end

-- A member's place ("2P|" { key, guide }): from the leader you follow, on
-- the guide you have open and ahead of your live step (counting only the
-- steps you both have), you jump there. True when it moved you.
function Party.OnMemberStep(key, name, at)
	if not follows(key) or type(at) ~= "table" then return false end
	local E = ns.Engine
	local g = E and E.GetGuide and E.GetGuide()
	if not (g and g.id == at.guide and E.SkipUpTo) then return false end
	local t = Party.StepAt(g, at.key)
	local live = E.GetLiveStep and E.GetLiveStep()
	if not (t and live) then return false end
	local who = Party.MemberWho(key)
	if Party.SharedSteps(g, live, t, who) <= 0 then return false end
	E.SkipUpTo(t, function(step) return E.StepHiddenFor(step, who) end)
	Party.Followed(name)
	return true
end

-- The switch (/azerothroute party follow), with a line in chat.
function Party.ToggleFollow()
	local on = not (ns.Get("party.followLeader") == true)
	ns.Set("party.followLeader", on)
	ns.Print(on and L["You'll follow the party leader's step on the guide you have open."] or L["You no longer follow the party leader's step."])
	return on
end

---------------------------------------------------------------------------
-- Waiting for the party at a step
---------------------------------------------------------------------------

local waitAt -- { guide = id, key = step key (Party.StepKey) }

function Party.IsWaitingForParty() return waitAt ~= nil end

-- The wait now: { behind = { { name, n (steps; nil unknown) }, ... }, here =
-- { names }, all (every member counted has reached it, and there is one) },
-- or nil without a wait on the guide you have open.
function Party.WaitStatus()
	if not waitAt then return nil end
	local E = ns.Engine
	local g = E and E.GetGuide and E.GetGuide()
	local t = g and g.id == waitAt.guide and Party.StepAt(g, waitAt.key)
	if not t then return nil end
	local out = { behind = {}, here = {} }
	for _, m in ipairs(Party.MemberSteps(g)) do
		if m.step then
			local d = Party.SharedSteps(g, t, m.step, m.who)
			if d >= 0 then
				out.here[#out.here + 1] = m.name
			else
				out.behind[#out.behind + 1] = { name = m.name, n = -d }
			end
		end
	end
	out.all = #out.here > 0 and #out.behind == 0
	return out
end

-- The party line's part (Party.StepLine) while waiting: who is behind.
function Party.WaitLine()
	local s = Party.WaitStatus()
	if not s or s.all then return nil end
	if #s.behind == 0 then return L["Waiting for the party"] end
	local names = {}
	for i, b in ipairs(s.behind) do
		names[i] = b.n == 1 and L["%s (1 step behind)"]:format(b.name) or L["%s (%d steps behind)"]:format(b.name, b.n)
	end
	return L["Waiting for the party: %s"]:format(concat(names, ", "))
end

local function arrived()
	if PlaySound and SOUNDKIT and SOUNDKIT.READY_CHECK then pcall(PlaySound, SOUNDKIT.READY_CHECK) end
	ns.Print(L["Everyone has reached the step you're waiting at."])
end

-- After any change of the party's places, the roster or your guide: the
-- wait ends when everyone counted has arrived (said once), when you change
-- guide, or silently when the party is gone.
local function check()
	if not waitAt then return end
	if not grouped() then
		waitAt = nil
		return
	end
	local E = ns.Engine
	local g = E and E.GetGuide and E.GetGuide()
	if not (g and g.id == waitAt.guide and Party.StepAt(g, waitAt.key)) then
		waitAt = nil
		ns.Print(L["Stopped waiting for the party: you changed guide."])
		ns.Fire("PARTY_PROGRESS")
		return
	end
	local s = Party.WaitStatus()
	if s and s.all then
		waitAt = nil
		arrived()
		ns.Fire("PARTY_PROGRESS")
	end
end
for _, msg in ipairs({ "PARTY_PROGRESS", "GUIDE_CHANGED", "STEP_CHANGED" }) do ns.On(msg, check) end
if ns.RegisterEvent then ns.RegisterEvent("GROUP_LEFT", check) end

-- The members in the party whose AzerothRoute was never heard (first names).
local function withoutAddon()
	local out = {}
	for i = 1, (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0) do
		local unit = "party" .. i
		if not (UnitIsConnected and not UnitIsConnected(unit)) then
			local key, short = ns.Compat.UnitFullName(unit)
			if key and not Party.Spoke(key) then out[#out + 1] = short end
		end
	end
	return out
end

-- "Wait here" (the party panel, /azerothroute party wait): starts waiting at
-- your live step, or stops a wait on. True when a wait started.
function Party.WaitForParty()
	if waitAt then
		waitAt = nil
		ns.Print(L["Stopped waiting for the party."])
		ns.Fire("PARTY_PROGRESS")
		return false
	end
	if not grouped() then
		ns.Print(L["You're not in a party."])
		return false
	end
	if not ns.Get("party.show") then
		ns.Print(L["Turn on \"Show my party's progress in the guide\" first: Options > Questing > Quests > Group."])
		return false
	end
	local pos = Party.MyPos()
	if not (pos and pos.key) then
		ns.Print(L["Open a guide you haven't finished first."])
		return false
	end
	waitAt = { guide = pos.guide, key = pos.key }
	ns.Print(L["Waiting for the party at this step: you'll hear when everyone has reached it."])
	local missing = withoutAddon()
	if #missing > 0 then ns.Print(L["Not counted (no AzerothRoute heard): %s"]:format(concat(missing, ", "))) end
	ns.Fire("PARTY_PROGRESS")
	return true
end
