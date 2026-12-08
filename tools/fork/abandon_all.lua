-- Abandon all in the quest room (UI/QuestRoom.lua's Make room and Not part of your route): one button for
-- every quest the list shows, one confirmation in the game's own dialog naming them all, then each quest
-- still in the log abandoned (Compat.AbandonQuests). Loaded by tools/fork/patches.lua after its own list.
return {
    {
        file = "AzerothRoute/Core/Compat.lua",
        find = [=[
	show("ABANDON_QUEST", Compat.GetQuestTitle(questID) or "")
	return true
end
]=],
        replace = [=[
	show("ABANDON_QUEST", Compat.GetQuestTitle(questID) or "")
	return true
end

-- AzerothRoute: abandon quests the player confirmed all at once (the quest room's Abandon all), each the way
-- the game's own confirmation does: selected, marked, abandoned. A quest no longer in the log is passed over
-- (selecting it would leave another one marked). -> how many were abandoned; 0 when the client offers no
-- way, and with the gamepad interface (as AskAbandonQuest).
function Compat.AbandonQuests(ids)
	local QL = C_QuestLog
	if ns.GamepadUI() or not (QL and QL.SetSelectedQuest and QL.SetAbandonQuest and QL.AbandonQuest) then return 0 end
	local n = 0
	for _, q in ipairs(ids or {}) do
		if Compat.IsOnQuest(q) then
			QL.SetSelectedQuest(q)
			QL.SetAbandonQuest()
			QL.AbandonQuest()
			n = n + 1
		end
	end
	return n
end
]=],
        why = "abandons the quests confirmed together in the quest room",
    },
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = "\nlocal function build()\n",
        replace = [=[

-- AzerothRoute: Abandon all. The game's own dialog names every quest the list shows (the first MAX_NAMED,
-- then how many more); Accept abandons those still in the log (Compat.AbandonQuests).
local ABANDON_ALL = "AZEROTHROUTE_ABANDON_ALL"
local MAX_NAMED = 15
local function askAbandonAll()
	local all = F and F.psAll or {}
	if #all == 0 or not (StaticPopupDialogs and StaticPopup_Show) then return end
	StaticPopupDialogs[ABANDON_ALL] = StaticPopupDialogs[ABANDON_ALL] or {
		text = "%s",
		button1 = YES or "Yes",
		button2 = NO or "No",
		OnAccept = function(_, ids)
			local n = ns.Compat.AbandonQuests(ids)
			if n > 0 then ns.Print(L["Abandoned %d quests."]:format(n)) end
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		showAlert = true,
		preferredIndex = 3,
	}
	local names, ids = {}, {}
	for i, u in ipairs(all) do
		ids[#ids + 1] = u.quest
		if i <= MAX_NAMED then names[#names + 1] = u.title or ("#" .. u.quest) end
	end
	if #all > MAX_NAMED then names[#names + 1] = L["and %d more"]:format(#all - MAX_NAMED) end
	StaticPopup_Show(ABANDON_ALL, L["Abandon these %d quests? This can't be undone."]:format(#all) .. "\n\n" .. table.concat(names, "\n"), nil, ids)
end

local function build()
]=],
        why = "the quest room's Abandon all asks once, in the game's own dialog",
    },
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = "\tF.Switch:Hide()\n",
        replace = [=[
	F.Switch:Hide()
	-- AzerothRoute: Abandon all (askAbandonAll), on the window's last row at the right.
	F.AbandonAll = W.Button(F, L["Abandon all (%d)"]:format(0), askAbandonAll, { ghost = true, danger = true, height = 28 })
	F.AbandonAll:Hide()
]=],
        why = "the quest room's Abandon all button",
    },
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = [=[
	local switch = carried or (finished ~= nil and #finished > 0)
	local foot = ((carried and guided) or switch) and (BUTTON_H + ROW_GAP) or 0
]=],
        replace = [=[
	local switch = carried or (finished ~= nil and #finished > 0)
	-- AzerothRoute: Abandon all, in the lists whose every row has Abandon (Make room, Not part of your
	-- route), from two quests on; not with the gamepad interface (Compat.AbandonQuests).
	local all = {}
	if mode == nil or mode == "offroute" then
		for _, u in ipairs(list or {}) do all[#all + 1] = { quest = u.quest, title = u.title } end
	end
	F.psAll = all
	local allShown = #all >= 2 and not (ns.GamepadUI and ns.GamepadUI())
	local allH = allShown and (BUTTON_H + ROW_GAP) or 0
	local foot = allH + (((carried and guided) or switch) and (BUTTON_H + ROW_GAP) or 0)
]=],
        why = "the quest room makes room for Abandon all",
    },
    -- The Abandon buttons say "Abandon quest" (Spanish "Abandonar", as Abandon all): "Abandon" is the guide
    -- step's verb ("Abandona", with "Acepta" and "Entrega").
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = "\tr.Abandon = W.Button(r, L[\"Abandon\"], function(self)\n",
        replace = "\tr.Abandon = W.Button(r, L[\"Abandon quest\"], function(self)\n",
        why = "the quest room's row button has its own word, apart from the guide step's verb",
    },
    {
        file = "AzerothRoute/UI/GuideFrame.lua",
        find = "\t\t\t\t\t{ text = L[\"Abandon\"], icon = \"close\", onClick = function() ns.Compat.AskAbandonQuest(q) end },\n",
        replace = "\t\t\t\t\t{ text = L[\"Abandon quest\"], icon = \"close\", onClick = function() ns.Compat.AskAbandonQuest(q) end },\n",
        why = "the guide's quest menu has its own word for Abandon, apart from the guide step's verb",
    },
    {
        file = "AzerothRoute/UI/QuestRoom.lua",
        find = "\tF.Switch:SetShown(switch)\n",
        replace = [=[
	F.Switch:SetShown(switch)
	F.AbandonAll:ClearAllPoints()
	F.AbandonAll:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PAD, -(under + foot - allH))
	if allShown then W.SetButtonText(F.AbandonAll, L["Abandon all (%d)"]:format(#all)) end
	F.AbandonAll:SetShown(allShown)
]=],
        why = "the quest room shows Abandon all under the list",
    },
}
