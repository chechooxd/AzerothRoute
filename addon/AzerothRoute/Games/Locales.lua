-- AzerothRoute: the words of the flight games (Games/*.lua, Maps/Arcade.lua) in the client's language.
-- They live in the core because the games register their summaries and keys while it loads, before a
-- language pack does. Spanish is in Core/Identity.lua; the games' names are the same everywhere.
-- Three spaces part the actions of a keys text, as in the English (Tests/games_locale_check.lua).
-- Original AzerothRoute code (GPL-3.0-only).

local _, ns = ...
local L = ns.L
if not L then return end

local COLUMN = { deDE = 1, frFR = 2, ptBR = 3, ruRU = 4, koKR = 5, zhCN = 6, zhTW = 7 }
local column = COLUMN[GetLocale and GetLocale() or ""]
if not column then return end

-- English = { German, French, Portuguese, Russian, Korean, Simplified Chinese, Traditional Chinese }
local WORDS = {
	["Sound on"] = { "Ton an", "Son activé", "Som ligado", "Звук включён", "소리 켜짐", "声音已开启", "音效已開啟" },
	["Sound off"] = { "Ton aus", "Son désactivé", "Som desligado", "Звук выключен", "소리 꺼짐", "声音已关闭", "音效已關閉" },
	["Score %d"] = { "Punkte %d", "Score %d", "Pontos %d", "Счёт %d", "점수 %d", "得分 %d", "得分 %d" },
	["Score %d   Best %d"] = {
		"Punkte %d   Rekord %d", "Score %d   Record %d", "Pontos %d   Recorde %d", "Счёт %d   Рекорд %d",
		"점수 %d   최고 %d", "得分 %d   最高 %d", "得分 %d   最高 %d",
	},
	["New best: %d"] = {
		"Neuer Rekord: %d!", "Nouveau record : %d !", "Novo recorde: %d!", "Новый рекорд: %d!",
		"최고 기록 경신: %d!", "新纪录：%d！", "新紀錄：%d！",
	},
	["P: pause   Esc: close"] = {
		"P: Pause   Esc: schließen", "P : pause   Échap : fermer", "P: pausa   Esc: fechar", "P: пауза   Esc: закрыть",
		"P: 일시 정지   Esc: 닫기", "P：暂停   Esc：关闭", "P：暫停   Esc：關閉",
	},
	["Paused"] = { "Pausiert", "En pause", "Pausado", "Пауза", "일시 정지", "已暂停", "已暫停" },
	["Game over"] = { "Spiel vorbei", "Partie terminée", "Fim de jogo", "Игра окончена", "게임 종료", "游戏结束", "遊戲結束" },
	["Space or click to start"] = {
		"Leertaste oder Klick zum Starten", "Espace ou clic pour commencer", "Espaço ou clique para começar",
		"Пробел или щелчок, чтобы начать", "스페이스 바 또는 클릭으로 시작", "按空格键或点击开始", "按空白鍵或點擊開始",
	},
	["Space, P or click to go on"] = {
		"Leertaste, P oder Klick zum Fortsetzen", "Espace, P ou clic pour continuer", "Espaço, P ou clique para continuar",
		"Пробел, P или щелчок, чтобы продолжить", "스페이스 바, P 또는 클릭으로 계속", "按空格键、P 或点击继续", "按空白鍵、P 或點擊繼續",
	},
	["Space or click to play again"] = {
		"Leertaste oder Klick für ein neues Spiel", "Espace ou clic pour rejouer", "Espaço ou clique para jogar de novo",
		"Пробел или щелчок, чтобы сыграть ещё раз", "스페이스 바 또는 클릭으로 다시 하기", "按空格键或点击再玩一次", "按空白鍵或點擊再玩一次",
	},

	-- Rune Fall
	["Fit the falling runestones into full rows to dissolve them."] = {
		"Füge die fallenden Runensteine zu vollen Reihen zusammen, um sie aufzulösen.",
		"Assemblez les pierres runiques qui tombent en rangées complètes pour les dissoudre.",
		"Encaixe as pedras rúnicas que caem em fileiras completas para dissolvê-las.",
		"Складывайте падающие рунные камни в полные ряды, чтобы они исчезали.",
		"떨어지는 룬석으로 줄을 가득 채워 없애세요.",
		"将下落的符文石拼成完整的一行即可消除。",
		"將落下的符文石拼成完整的一列即可消除。",
	},
	["Arrows or WASD: move, turn (up), drop (down)   Space: slam"] = {
		"Pfeile oder WASD: bewegen, drehen (hoch), senken (runter)   Leertaste: fallen lassen",
		"Flèches ou WASD : bouger, tourner (haut), descendre (bas)   Espace : lâcher",
		"Setas ou WASD: mover, girar (cima), descer (baixo)   Espaço: soltar",
		"Стрелки/WASD: двигать, поворот (вверх), спуск (вниз)   Пробел: сбросить",
		"방향키 또는 WASD: 이동, 회전(위), 내리기(아래)   스페이스 바: 바로 떨어뜨리기",
		"方向键或 WASD：移动、旋转（上）、下降（下）   空格键：直接落下",
		"方向鍵或 WASD：移動、旋轉（上）、下降（下）   空白鍵：直接落下",
	},

	["Next piece"] = { "Nächster", "Suivante", "Próxima", "Следующая", "다음 조각", "下一块", "下一塊" },

	-- Sky Patrol
	["Hold off the bats and harpies from your gryphon."] = {
		"Wehre auf deinem Greifen die Fledermäuse und Harpyien ab.",
		"Repoussez les chauves-souris et les harpies depuis votre griffon.",
		"Detenha os morcegos e as harpias montado no seu grifo.",
		"Отбивайтесь от летучих мышей и гарпий верхом на грифоне.",
		"그리핀을 타고 박쥐와 하피를 물리치세요.",
		"骑着狮鹫击退蝙蝠和鹰身人。",
		"騎著獅鷲擊退蝙蝠和鷹身人。",
	},
	["Arrows or A/D: fly   Space: throw"] = {
		"Pfeile oder A/D: fliegen   Leertaste: werfen", "Flèches ou A/D : voler   Espace : lancer",
		"Setas ou A/D: voar   Espaço: lançar", "Стрелки или A/D: лететь   Пробел: бросить",
		"방향키 또는 A/D: 비행   스페이스 바: 던지기", "方向键或 A/D：飞行   空格键：投掷", "方向鍵或 A/D：飛行   空白鍵：投擲",
	},
	["Wave %d"] = { "Welle %d", "Vague %d", "Onda %d", "Волна %d", "%d번째 무리", "第 %d 波", "第 %d 波" },

	-- Gem Bazaar
	["Swap neighbouring gems to line up three or more. Reach the level's target before your moves run out."] = {
		"Vertausche benachbarte Edelsteine, um drei oder mehr aufzureihen. Erreiche das Ziel der Stufe, bevor dir die Züge ausgehen.",
		"Échangez des gemmes voisines pour en aligner trois ou plus. Atteignez l'objectif du niveau avant d'être à court de coups.",
		"Troque gemas vizinhas para alinhar três ou mais. Alcance o objetivo do nível antes que as jogadas acabem.",
		"Меняйте местами соседние камни, чтобы собрать три и более в ряд. Наберите цель уровня, пока не кончились ходы.",
		"이웃한 보석을 바꿔 세 개 이상 나란히 놓으세요. 이동 횟수가 떨어지기 전에 레벨 목표를 달성하세요.",
		"交换相邻的宝石，使三颗或更多连成一线。在步数用完前达到本级目标。",
		"交換相鄰的寶石，讓三顆或更多連成一線。在步數用完前達到本級目標。",
	},
	["Mouse: click two gems   Arrows or WASD: move, Space and an arrow: swap"] = {
		"Maus: zwei Edelsteine anklicken   Pfeile/WASD: bewegen; Leertaste und Pfeil: tauschen",
		"Souris : cliquez sur deux gemmes   Flèches/WASD : bouger ; Espace et flèche : échanger",
		"Mouse: clique em duas gemas   Setas ou WASD: mover; Espaço e uma seta: trocar",
		"Мышь: щёлкните два камня   Стрелки/WASD: двигаться; пробел и стрелка: обмен",
		"마우스: 보석 두 개 클릭   방향키/WASD: 이동, 스페이스 바와 방향키: 교환",
		"鼠标：点击两颗宝石   方向键或 WASD：移动；空格键加方向键：交换",
		"滑鼠：點擊兩顆寶石   方向鍵或 WASD：移動；空白鍵加方向鍵：交換",
	},
	["Level %d   Target %d   Moves %d"] = {
		"Stufe %d   Ziel %d   Züge %d", "Niveau %d   Objectif %d   Coups %d", "Nível %d   Objetivo %d   Jogadas %d",
		"Уровень %d   Цель %d   Ходы %d", "레벨 %d   목표 %d   이동 %d", "等级 %d   目标 %d   步数 %d", "等級 %d   目標 %d   步數 %d",
	},
	["Cascade x%d"] = { "Kaskade x%d!", "Cascade x%d !", "Cascata x%d!", "Каскад x%d!", "연쇄 x%d!", "连锁 x%d！", "連鎖 x%d！" },
	["No moves: new gems"] = {
		"Keine Züge: neue Edelsteine", "Aucun coup : nouvelles gemmes", "Sem jogadas: gemas novas", "Нет ходов: новые камни",
		"이동 불가: 새 보석", "无法移动：更换宝石", "無法移動：更換寶石",
	},

	-- On a flight (Maps/Arcade.lua) and the setting
	["Play a game"] = { "Ein Spiel spielen", "Jouer à un jeu", "Jogar um jogo", "Сыграть в игру", "게임 하기", "玩游戏", "玩遊戲" },
	["Offer a game on long flights"] = {
		"Auf langen Flügen ein Spiel anbieten", "Proposer un jeu pendant les longs vols", "Oferecer um jogo em voos longos",
		"Предлагать игру в долгих перелётах", "긴 비행 중 게임 제안", "长途飞行时提供游戏", "長途飛行時提供遊戲",
	},
	["Long flight ahead. Play while you wait?"] = {
		"Ein langer Flug liegt vor dir. Spielen, während du wartest?", "Long vol en perspective. Jouer en attendant ?",
		"Voo longo pela frente. Quer jogar enquanto espera?", "Впереди долгий перелёт. Сыграть, пока ждёте?",
		"긴 비행입니다. 기다리는 동안 게임을 할까요?", "飞行时间较长，要边玩边等吗？", "飛行時間較長，要邊玩邊等嗎？",
	},
	["Light games of AzerothRoute's own. Esc closes them, and they wait for you."] = {
		"Kleine Spiele von AzerothRoute. Esc schließt sie, und sie warten auf dich.",
		"De petits jeux signés AzerothRoute. Échap les ferme, et ils vous attendent.",
		"Jogos leves do próprio AzerothRoute. Esc os fecha, e eles esperam por você.",
		"Небольшие игры самого AzerothRoute. Esc закрывает их, и они вас подождут.",
		"AzerothRoute가 만든 가벼운 게임입니다. Esc로 닫아도 그대로 기다립니다.",
		"AzerothRoute 自制的小游戏。按 Esc 关闭，进度会为你保留。",
		"AzerothRoute 自製的小遊戲。按 Esc 關閉，進度會為你保留。",
	},
	["Your game is paused."] = {
		"Dein Spiel ist pausiert.", "Votre partie est en pause.", "Seu jogo está pausado.", "Ваша игра на паузе.",
		"게임이 일시 정지되었습니다.", "你的游戏已暂停。", "你的遊戲已暫停。",
	},
	["Your game is paused for the fight: type %s to go on."] = {
		"Dein Spiel ist für den Kampf pausiert: Gib %s ein, um weiterzuspielen.",
		"Votre partie est en pause pendant le combat : tapez %s pour continuer.",
		"Seu jogo está pausado por causa do combate: digite %s para continuar.",
		"Ваша игра на паузе из-за боя: введите %s, чтобы продолжить.",
		"전투 때문에 게임을 일시 정지했습니다. 계속하려면 %s 명령을 입력하세요.",
		"因进入战斗，你的游戏已暂停：输入 %s 继续。",
		"因進入戰鬥，你的遊戲已暫停：輸入 %s 繼續。",
	},
	["Landed. Your game is paused: type %s to go on."] = {
		"Gelandet. Dein Spiel ist pausiert: Gib %s ein, um weiterzuspielen.",
		"Atterrissage. Votre partie est en pause : tapez %s pour continuer.",
		"Você pousou. Seu jogo está pausado: digite %s para continuar.",
		"Вы приземлились. Игра на паузе: введите %s, чтобы продолжить.",
		"착륙했습니다. 게임이 일시 정지되었습니다. 계속하려면 %s 명령을 입력하세요.",
		"已降落。你的游戏已暂停：输入 %s 继续。",
		"已降落。你的遊戲已暫停：輸入 %s 繼續。",
	},
	["Locked: landing in 10 seconds"] = {
		"Gesperrt: Landung in 10 Sekunden", "Verrouillé : atterrissage dans 10 secondes", "Bloqueado: pouso em 10 segundos",
		"Заблокировано: посадка через 10 секунд", "잠김: 10초 후 착륙", "已锁定：10 秒后降落", "已鎖定：10 秒後降落",
	},
	["The games open after the fight."] = {
		"Die Spiele öffnen sich nach dem Kampf.", "Les jeux s'ouvrent après le combat.", "Os jogos abrem depois do combate.",
		"Игры можно открыть после боя.", "게임은 전투가 끝난 뒤에 열 수 있습니다.", "战斗结束后才能打开游戏。", "戰鬥結束後才能開啟遊戲。",
	},
	["On a flight with a minute or more to go, AzerothRoute asks if you want to play one of its light games while you wait: Rune Fall, Sky Patrol or Gem Bazaar. 10 seconds before you land, or in a fight, the game is paused and closed, and it goes on where it was. /ar arcade opens them any time."] = {
		"Auf einem Flug, der noch mindestens eine Minute dauert, fragt AzerothRoute, ob du eines seiner kleinen Spiele spielen willst: Rune Fall, Sky Patrol oder Gem Bazaar. 10 Sekunden vor der Landung oder in einem Kampf wird das Spiel pausiert und geschlossen, und es geht später dort weiter. /ar arcade öffnet sie jederzeit.",
		"Pendant un vol d'encore une minute ou plus, AzerothRoute vous propose un de ses petits jeux : Rune Fall, Sky Patrol ou Gem Bazaar. 10 secondes avant l'atterrissage, ou en combat, le jeu est mis en pause et fermé, puis il reprend où il en était. /ar arcade les ouvre à tout moment.",
		"Em um voo com um minuto ou mais pela frente, o AzerothRoute pergunta se você quer jogar um dos seus jogos leves enquanto espera: Rune Fall, Sky Patrol ou Gem Bazaar. 10 segundos antes de pousar, ou em combate, o jogo é pausado e fechado, e depois continua de onde parou. /ar arcade os abre a qualquer momento.",
		"Если лететь ещё минуту или дольше, AzerothRoute предложит сыграть в одну из своих небольших игр: Rune Fall, Sky Patrol или Gem Bazaar. За 10 секунд до посадки или в бою игра ставится на паузу и закрывается, а потом продолжается с того же места. /ar arcade открывает их в любое время.",
		"비행 시간이 1분 이상 남으면 기다리는 동안 가벼운 게임을 할지 AzerothRoute가 묻습니다: Rune Fall, Sky Patrol, Gem Bazaar. 착륙 10초 전이나 전투 중에는 게임이 일시 정지되고 닫히며, 나중에 그 자리에서 이어집니다. /ar arcade 명령어로 언제든 열 수 있습니다.",
		"飞行剩余一分钟或更久时，AzerothRoute 会询问你是否想边等边玩一款小游戏：Rune Fall、Sky Patrol 或 Gem Bazaar。降落前 10 秒或进入战斗时，游戏会暂停并关闭，之后可从原处继续。随时可用 /ar arcade 打开。",
		"飛行剩餘一分鐘或更久時，AzerothRoute 會詢問你是否想邊等邊玩一款小遊戲：Rune Fall、Sky Patrol 或 Gem Bazaar。降落前 10 秒或進入戰鬥時，遊戲會暫停並關閉，之後可從原處繼續。隨時可用 /ar arcade 開啟。",
	},
}
for key, texts in pairs(WORDS) do L[key] = texts[column] end
