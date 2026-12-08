-- A dungeon's Bosses tab laid out like the game's Dungeon Journal: the bosses in a list on the left, the
-- selected one (the first until another is picked) on the right with its quests and its drops always shown,
-- each drop with its slot and kind, and the boss itself as a model to turn. Rares, events and optional ones
-- come after the bosses under "Others"; a boss the encounter list spells otherwise is merged with its NPC.
-- Loaded by tools/fork/patches.lua after its own list.
return {
    {
        file = "AzerothRoute/UI/Dungeons.lua",
        find = [=[
local TIE_H = 24
]=],
        replace = [=[
local TIE_H = 24
local LIST_W, ROW_H, LOOT_H = 260, 48, 40 -- the Bosses tab's list, a boss's row in it, a drop's row
-- The selected boss's model: its height, how long (s) it waits for the client to know the boss, the radians
-- a pixel of drag turns it, its camera distance (a scale of the whole-body view: the one it starts from, the
-- closest and furthest the wheel goes, a wheel notch), and what it waits for (one table: the file is near
-- Lua's 200 locals).
local MODEL = { h = 240, wait = 30, turn = 0.012, zoom = 1.3, near = 0.4, far = 3, step = 0.15,
	waits = {}, gaveUp = {}, timer = false }
]=],
        why = "sizes of the Bosses tab's list and its drops",
    },
    {
        file = "AzerothRoute/UI/Dungeons.lua",
        find = [=[
local function bossRow(i)
	local r = bossRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, pg.Body)
	r.Num = W.Text(r, "number", "textMuted")
	r.Num:SetJustifyH("CENTER")
	r.Num:SetWidth(PAD)
	r.Num:SetPoint("CENTER", r, "TOPLEFT", GUT, -24)
	r.Name = W.Text(r, "title", "text")
	r.Name:SetPoint("LEFT", r, "TOPLEFT", PAD, -24)
	r.Level = W.Text(r, "small", "textMuted")
	r.Level:SetPoint("LEFT", r.Name, "RIGHT", 10, 0)
	r.Loot = W.Button(r, "", function(self) DS.SetBossLoot(self.psBoss) end, { ghost = true, icon = "chevron-right", height = 24 })
	r.NoLoot = label(r, L["No boss drops known"])
	r.Rule = W.Divider(r)
	r.Rule:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", PAD, 0)
	r.Rule:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -PAD, 0)
	bossRows[i] = r
	return r
end
]=],
        replace = [=[
-- A boss in the Bosses tab's list, as the game's Dungeon Journal lists them: its number, name and facts, a
-- quest glyph when it is part of a quest for the player's side; the selected one washed and barred. A click
-- shows it on the right (DS.SelectBoss).
local function bossRow(i)
	local r = bossRows[i]
	if r then return r end
	r = CreateFrame("Button", nil, pg.Body)
	r:SetHeight(ROW_H)
	W.Hover(r)
	r.Selected = r:CreateTexture(nil, "BACKGROUND")
	r.Selected:SetTexture(Theme.Media("white"))
	r.Selected:SetAllPoints(r)
	W.Painter(r.Selected, function(t) t:SetVertexColor(Theme.Wash("selected")) end)
	r.Bar = r:CreateTexture(nil, "ARTWORK")
	r.Bar:SetTexture(Theme.Media("white"))
	r.Bar:SetWidth(2)
	r.Bar:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
	r.Bar:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
	W.Color(r.Bar, "accent")
	r.Num = W.Text(r, "number", "textMuted")
	r.Num:SetJustifyH("CENTER")
	r.Num:SetWidth(PAD)
	r.Num:SetPoint("CENTER", r, "LEFT", GUT, 0)
	r.Name = W.Text(r, "label", "text")
	r.Name:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -9)
	r.Name:SetPoint("RIGHT", r, "RIGHT", -30, 0)
	r.Name:SetJustifyH("LEFT")
	r.Name:SetWordWrap(false)
	r.Level = W.Text(r, "small", "textMuted")
	r.Level:SetPoint("TOPLEFT", r.Name, "BOTTOMLEFT", 0, -4)
	r.Quest = W.Tex(r, "ARTWORK", "icon-accept", "quest")
	r.Quest:SetSize(12, 12)
	r.Quest:SetPoint("RIGHT", r, "RIGHT", -12, 0)
	r:SetScript("OnClick", function(self) DS.SelectBoss(self.psBoss) end)
	bossRows[i] = r
	return r
end

-- An item's slot and kind as the Dungeon Journal shows them under its name ("Neck", "Wrist, Cloth"): the
-- client's own names (C_Item.GetItemInfoInstant knows them without the item cached), or "" without them.
local function itemKindText(id)
	local fn = type(id) == "number" and C_Item and C_Item.GetItemInfoInstant
	if not fn then return "" end
	local ok, got, itemType, subType, equipLoc, _, classID, subclassID = pcall(fn, id)
	if not (ok and got) or secret(itemType) or secret(subType) or secret(equipLoc) then return "" end
	local slot = type(equipLoc) == "string" and equipLoc ~= "" and type(_G[equipLoc]) == "string" and _G[equipLoc] or nil
	local kind = type(subType) == "string" and subType ~= "" and subType or nil
	-- Rings, necks and trinkets (armour's Miscellaneous) and cloaks (always cloth) say only their slot.
	if slot and classID == 4 and (subclassID == 0 or equipLoc == "INVTYPE_CLOAK") then kind = nil end
	if not slot then return kind or (type(itemType) == "string" and itemType) or "" end
	return kind and (slot .. ", " .. kind) or slot
end

-- A boss's drop in the detail: the icon in its quality's border, the name in its colour, its slot and kind
-- below. Hover shows the item, a click links, tries on or guides it (as reward tiles do).
local function lootRow(i)
	local t = bossLootTiles[i]
	if t then return t end
	t = CreateFrame("Button", nil, lootBlock)
	t:SetHeight(LOOT_H - 4)
	W.Hover(t)
	t.Well = CreateFrame("Frame", nil, t)
	t.Well:SetSize(TILE_H, TILE_H)
	t.Well:SetPoint("LEFT", t, "LEFT", 0, 0)
	t.Well.Ground = W.Fill(t.Well, "scrim", "BACKGROUND", 0)
	t.Icon = t.Well:CreateTexture(nil, "ARTWORK")
	t.Icon:SetPoint("TOPLEFT", t.Well, "TOPLEFT", 1, -1)
	t.Icon:SetPoint("BOTTOMRIGHT", t.Well, "BOTTOMRIGHT", -1, 1)
	t.Name = W.Text(t, "label", "item")
	t.Name:SetPoint("BOTTOMLEFT", t.Well, "RIGHT", 10, 1)
	t.Name:SetPoint("RIGHT", t, "RIGHT", 0, 0)
	t.Name:SetJustifyH("LEFT")
	t.Name:SetWordWrap(false)
	t.Kind = W.Text(t, "small", "textMuted")
	t.Kind:SetPoint("TOPLEFT", t.Well, "RIGHT", 10, -3)
	t:SetScript("OnEnter", tileEnter)
	t:SetScript("OnLeave", tileLeave)
	t:SetScript("OnClick", tileClick)
	bossLootTiles[i] = t
	return t
end

local function fillLoot(t, id, name, quality)
	t.psID = id
	local icon = itemIcon(id)
	if icon then
		t.Icon:SetTexture(icon)
		t.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		W.Uncolor(t.Icon)
		t.Icon:SetVertexColor(1, 1, 1, 1)
	else
		t.Icon:SetTexture(Theme.Media("icon-collect"))
		t.Icon:SetTexCoord(0, 1, 0, 1)
		W.Color(t.Icon, "textMuted")
	end
	paintTile(t, id, quality)
	t.Name:SetText(name or (L["Item"] .. " " .. tostring(id)))
	t.Kind:SetText(itemKindText(id))
end
]=],
        why = "a boss is a selectable row in a list; its drops are rows with their slot and kind",
    },
    {
        file = "AzerothRoute/UI/Dungeons.lua",
        find = [=[
local function lootArea()
	if lootBlock then return lootBlock end
	lootBlock = CreateFrame("Frame", nil, pg.Body)
	lootBlock.Tiles = bossLootTiles
	lootBlock.Label = label(lootBlock, L["Drops"])
	lootBlock.Label:SetPoint("TOPLEFT", lootBlock, "TOPLEFT", PAD, -8)
	return lootBlock
end

local function renderBosses(key, f, plevel)
	if lootPage ~= key then lootPage, lootBoss = key, nil end
	if lootBlock then lootBlock:Hide() end
	local side = SIDE[f]
	local MW = mainWidth()
	local y, nt = 0, 0
	local bosses = D().Bosses(key)
	-- A Codex pack built before boss drops (#2718) has no `loot` at all: say
	-- "no drops known" only on a page whose pack carries them.
	local anyLoot = false
	for _, b in ipairs(bosses) do
		if b.loot and #b.loot > 0 then anyLoot = true; break end
	end
	for i, boss in ipairs(bosses) do
		local r = bossRow(i)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", pg.Body, "TOPLEFT", 0, -y)
		r:SetWidth(MW)
		r.Num:SetText(tostring(boss.order or i))
		r.Name:SetText(boss.name or L["Boss"])
		r.Level:SetText(bossFacts(boss))
		local h = 48
		local n = 0
		for _, t in ipairs(boss.quests or {}) do
			local q = D().Quest(key, t.id)
			if q and (not side or not q.faction or q.faction == side) then
				nt = nt + 1
				n = n + 1
				local row = tie(nt)
				local spec = TIE[t.how] or TIE.involved
				row.Glyph:SetTexture(Theme.Media(spec[1]))
				local qh = "|c" .. hexOf(difficulty(q.level, plevel)) .. (ns.Quoted(q.title) or "") .. "|r"
				local ih = "|c" .. Theme.Hex("item") .. (t.itemName or L["an item"]) .. "|r"
				if t.how == "item" or t.how == "starts" then
					row.Text:SetText(format(spec[2], ih, qh))
				else
					row.Text:SetText(format(spec[2], qh))
				end
				row.psQuest = q.id
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", pg.Body, "TOPLEFT", PAD - 4, -(y + h - 6))
				row:SetWidth(MW - PAD * 2 + 4)
				row.Text:SetWidth(MW - PAD * 2 - 24)
				row:Show()
				h = h + TIE_H
			end
		end
		if n > 0 then h = h + 10 end
		local loot = boss.loot or {}
		r.Loot:ClearAllPoints()
		r.Loot:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -h)
		r.Loot.psBoss = i
		r.NoLoot:ClearAllPoints()
		r.NoLoot:SetPoint("TOPLEFT", r, "TOPLEFT", PAD, -(h + 4))
		if #loot > 0 then
			local open = lootBoss == i
			W.SetButtonText(r.Loot, format(L["Drops (%d)"], #loot))
			W.SetIcon(r.Loot, open and "chevron-down" or "chevron-right")
			r.Loot.psTip = open and L["Collapse"] or L["Expand"]
			r.Loot:Show()
			r.NoLoot:Hide()
			h = h + 32
			if open then
				local area = lootArea()
				area:ClearAllPoints()
				area:SetPoint("TOPLEFT", pg.Body, "TOPLEFT", 0, -(y + h))
				area:SetWidth(MW)
				local items = {}
				local C = ns.Codex
				for _, id in ipairs(loot) do
					local item = C and C.Item(id)
					items[#items + 1] = { id = id, name = (item and item.name) or ns.Compat.GetItemName(id), quality = item and item.quality }
				end
				placeTiles(area, 0, items, false, 0)
				hidePool(bossLootTiles, #items + 1)
				local height = tilesHeight(#items) + 12
				area:SetHeight(height)
				area:Show()
				h = h + height
			end
		else
			r.Loot:Hide()
			if anyLoot then
				r.NoLoot:Show()
				h = h + 28
			else
				r.NoLoot:Hide()
			end
		end
		r:SetHeight(h)
		r:Show()
		y = y + h
	end
	hidePool(bossRows, #bosses + 1)
	hidePool(ties, nt + 1)
	if #bosses == 0 then
		y = emptyPage(L["No bosses known yet"], L["The sources AzerothRoute reads list no bosses for this dungeon."], 28)
	end
	shown.bosses, shown.ties, shown.lootBoss = #bosses, nt, lootBoss
	return y + 16
end
]=],
        replace = [=[
-- The selected boss's detail, right of the list: its name and facts, its quests, what it drops.
local function lootArea()
	if lootBlock then return lootBlock end
	lootBlock = CreateFrame("Frame", nil, pg.Body)
	Theme.Skin(lootBlock, "panel")
	lootBlock.Tiles = bossLootTiles
	lootBlock.Title = W.Text(lootBlock, "title", "text")
	lootBlock.Title:SetPoint("TOPLEFT", lootBlock, "TOPLEFT", PAD, -20)
	lootBlock.Title:SetJustifyH("LEFT")
	lootBlock.Meta = W.Text(lootBlock, "small", "textMuted")
	lootBlock.Meta:SetPoint("TOPLEFT", lootBlock, "TOPLEFT", PAD, -44)
	lootBlock.Rule = W.Divider(lootBlock)
	lootBlock.Rule:SetPoint("TOPLEFT", lootBlock, "TOPLEFT", PAD, -64)
	lootBlock.Rule:SetPoint("TOPRIGHT", lootBlock, "TOPRIGHT", -PAD, -64)
	lootBlock.Label = label(lootBlock, L["Drops"])
	lootBlock.NoLoot = label(lootBlock, L["No boss drops known"])
	-- The boss's model on a dark ground; drag to turn it (as Lookup's preview, UI/Preview.lua), the wheel
	-- brings it closer or further. The model keeps the preview's proportions in the middle of the ground: a
	-- wider one crops the creature's head and feet.
	local st = CreateFrame("Frame", nil, lootBlock)
	st:SetHeight(MODEL.h)
	st.Ground = W.Fill(st, "scrim", "BACKGROUND", 0)
	st.Model = CreateFrame("PlayerModel", nil, st)
	st.Model:SetPoint("TOP", st, "TOP", 0, -1)
	st.Model:SetPoint("BOTTOM", st, "BOTTOM", 0, 1)
	st.Model:SetWidth(floor(MODEL.h * 1.5))
	st.Model:EnableMouse(true)
	st.Model:EnableMouseWheel(true)
	st.Model:SetScript("OnMouseWheel", function(self, delta)
		self.psZoom = max(MODEL.near, min(MODEL.far, (self.psZoom or MODEL.zoom) - delta * MODEL.step))
		if self.SetCamDistanceScale then self:SetCamDistanceScale(self.psZoom) end
	end)
	-- The camera is placed once the creature has loaded: place it again then.
	if st.Model:HasScript("OnModelLoaded") then
		st.Model:SetScript("OnModelLoaded", function(self) MODEL.camera(self) end)
	end
	st.Model:SetScript("OnMouseDown", function(self) self.psDragX = GetCursorPosition and GetCursorPosition() or nil end)
	st.Model:SetScript("OnMouseUp", function(self) self.psDragX = nil end)
	st.Model:SetScript("OnUpdate", function(self)
		if not self.psDragX or not GetCursorPosition then return end
		local x = GetCursorPosition()
		self.psFacing = (self.psFacing or 0) + (x - self.psDragX) * MODEL.turn
		self.psDragX = x
		if self.SetFacing then self:SetFacing(self.psFacing) end
	end)
	st.Wait = W.Text(st, "small", "textMuted")
	st.Wait:SetPoint("CENTER", st, "CENTER", 0, 0)
	st.Wait:SetText(RETRIEVING_DATA or "")
	lootBlock.Stage = st
	return lootBlock
end

-- The whole creature in view (no portrait zoom), at the model's camera distance.
function MODEL.camera(m)
	if m.SetPortraitZoom then m:SetPortraitZoom(0) end
	if m.RefreshCamera then m:RefreshCamera() end
	if m.SetCamDistanceScale then m:SetCamDistanceScale(m.psZoom or MODEL.zoom) end
	if m.SetPosition then m:SetPosition(0, 0, 0) end
end

-- The selected boss's model. PlayerModel's SetCreature draws a creature only from the client's cache (an
-- uncached one stays empty and is not tried again), so a boss the client has not met is asked for
-- (Compat.CreatureCached) and drawn once the server has answered, which comes with no event: it is looked
-- for again each second, for MODEL.wait seconds; past that the detail shows no model for it.
-- -> "drawn" | "waiting" | "none"
function MODEL.paint(npc)
	local st = lootBlock.Stage
	local m = st.Model
	st.psNpc = npc
	if MODEL.gaveUp[npc] then return "none" end
	if m.psNpc == npc and m:IsShown() then return "drawn" end
	m.psNpc = nil
	if ns.Compat.CreatureCached(npc) == false then
		local now = GetTime and GetTime() or 0
		local first = MODEL.waits[npc] or now
		MODEL.waits[npc] = first
		if now - first > MODEL.wait then
			MODEL.gaveUp[npc] = true
			return "none"
		end
		m:Hide()
		st.Wait:Show()
		if not MODEL.timer and C_Timer and C_Timer.After then
			MODEL.timer = true
			C_Timer.After(1, function()
				MODEL.timer = false
				if not (lootBlock and lootBlock:IsVisible() and st:IsVisible() and st.psNpc == npc) then return end
				if MODEL.paint(npc) == "none" then DS.Render() end
			end)
		end
		return "waiting"
	end
	MODEL.waits[npc] = nil
	st.Wait:Hide()
	m:Show()
	m:SetCreature(npc)
	m.psFacing = 0
	if m.SetFacing then m:SetFacing(0) end
	m.psZoom = MODEL.zoom
	MODEL.camera(m)
	m.psNpc = npc
	return "drawn"
end

-- The Bosses tab as the game's Dungeon Journal: the bosses listed on the left, the selected one (the first
-- until another is picked, again the first on another dungeon's page) shown on the right.
local function renderBosses(key, f, plevel)
	if lootPage ~= key then lootPage, lootBoss = key, nil end
	local side = SIDE[f]
	local MW = mainWidth()
	local bosses = D().Bosses(key)
	shown.layout = "journal"
	if #bosses == 0 then
		if lootBlock then lootBlock:Hide() end
		if bossRows.Head then bossRows.Head:Hide() end
		hidePool(bossRows)
		hidePool(ties)
		shown.bosses, shown.ties, shown.loot = 0, 0, 0
		return emptyPage(L["No bosses known yet"], L["The sources AzerothRoute reads list no bosses for this dungeon."], 28) + 16
	end
	-- A Codex pack built before boss drops (#2718) has no `loot` at all: say
	-- "no drops known" only on a page whose pack carries them.
	local anyLoot = false
	for _, b in ipairs(bosses) do
		if b.loot and #b.loot > 0 then anyLoot = true; break end
	end
	-- The quests a boss is part of, for the player's side.
	local function tiesOf(boss)
		local out = {}
		for _, t in ipairs(boss.quests or {}) do
			local q = D().Quest(key, t.id)
			if q and (not side or not q.faction or q.faction == side) then out[#out + 1] = { t, q } end
		end
		return out
	end
	-- The bosses first, then the rares, events and optional ones under "Others" (the game's journal lists
	-- only the bosses).
	local list, others = {}, {}
	for i, boss in ipairs(bosses) do
		if boss.role then others[#others + 1] = i else list[#list + 1] = i end
	end
	local nb = #list
	for _, i in ipairs(others) do list[#list + 1] = i end
	local sel = bosses[lootBoss or 0] and lootBoss or list[1]
	local head = bossRows.Head
	if #others > 0 and not head then
		head = label(pg.Body, L["Others"])
		bossRows.Head = head
	end
	if head then head:SetShown(#others > 0) end
	local y = 0
	for n, i in ipairs(list) do
		local boss = bosses[i]
		if n == nb + 1 then
			head:ClearAllPoints()
			head:SetPoint("TOPLEFT", pg.Body, "TOPLEFT", PAD, -(y + 14))
			y = y + 34
		end
		local r = bossRow(n)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", pg.Body, "TOPLEFT", 0, -y)
		r:SetWidth(LIST_W)
		r.psBoss = i
		r.Num:SetText(boss.role and "" or tostring(boss.order or i))
		r.Name:SetText(boss.name or L["Boss"])
		r.Level:SetText(bossFacts(boss))
		r.Quest:SetShown(#tiesOf(boss) > 0)
		r.Selected:SetShown(i == sel)
		r.Bar:SetShown(i == sel)
		r:Show()
		y = y + ROW_H
	end
	hidePool(bossRows, #list + 1)

	local boss = bosses[sel]
	local area = lootArea()
	local x = LIST_W + 12
	local w = MW - x - CARD_X
	area:ClearAllPoints()
	area:SetPoint("TOPLEFT", pg.Body, "TOPLEFT", x, 0)
	area:SetWidth(w)
	area.Title:SetWidth(w - PAD * 2)
	area.Title:SetText(boss.name or L["Boss"])
	area.Meta:SetText(bossFacts(boss))
	local h = 80
	-- The boss as itself (a chest boss has no creature to show).
	local model
	local st = area.Stage
	st:ClearAllPoints()
	st:SetPoint("TOPLEFT", area, "TOPLEFT", PAD, -h)
	st:SetPoint("RIGHT", area, "RIGHT", -PAD, 0)
	model = boss.npc and MODEL.paint(boss.npc) or "none"
	if model == "none" then
		st.psNpc = nil
		st:Hide()
		model = nil
	else
		st:Show()
		h = h + MODEL.h + 16
		if model == "drawn" then model = boss.npc end
	end
	local nt = 0
	for _, e in ipairs(tiesOf(boss)) do
		local t, q = e[1], e[2]
		nt = nt + 1
		local row = tie(nt)
		local spec = TIE[t.how] or TIE.involved
		row.Glyph:SetTexture(Theme.Media(spec[1]))
		local qh = "|c" .. hexOf(difficulty(q.level, plevel)) .. (ns.Quoted(q.title) or "") .. "|r"
		local ih = "|c" .. Theme.Hex("item") .. (t.itemName or L["an item"]) .. "|r"
		if t.how == "item" or t.how == "starts" then
			row.Text:SetText(format(spec[2], ih, qh))
		else
			row.Text:SetText(format(spec[2], qh))
		end
		row.psQuest = q.id
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", area, "TOPLEFT", PAD - 4, -h)
		row:SetWidth(w - PAD * 2 + 4)
		row.Text:SetWidth(w - PAD * 2 - 24)
		-- The ties live on the body (one pool for every page): over the panel, not under it.
		row:SetFrameLevel(area:GetFrameLevel() + 2)
		row:Show()
		h = h + TIE_H
	end
	hidePool(ties, nt + 1)
	if nt > 0 then h = h + 12 end
	local loot = boss.loot or {}
	local n = 0
	area.NoLoot:Hide()
	if #loot > 0 then
		area.Label:SetText(L["Drops"] .. DOT .. (#loot == 1 and L["1 item"] or format(L["%d items"], #loot)))
		labelAt(area.Label, h)
		h = h + 24
		local C = ns.Codex
		for _, id in ipairs(loot) do
			n = n + 1
			local item = C and C.Item(id)
			local row = lootRow(n)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", area, "TOPLEFT", PAD, -h)
			row:SetWidth(w - PAD * 2)
			fillLoot(row, id, (item and item.name) or ns.Compat.GetItemName(id), item and item.quality)
			row:Show()
			h = h + LOOT_H
		end
	else
		labelAt(area.Label, nil)
		if anyLoot then
			area.NoLoot:ClearAllPoints()
			area.NoLoot:SetPoint("TOPLEFT", area, "TOPLEFT", PAD, -h)
			area.NoLoot:Show()
			h = h + 24
		end
	end
	hidePool(bossLootTiles, n + 1)
	h = h + 16
	area:SetHeight(h)
	area:Show()
	shown.bosses, shown.ties, shown.selected, shown.loot, shown.lootBoss = #bosses, nt, sel, n, sel
	shown.model, shown.others, shown.list = model, #others, list
	return max(y, h) + 16
end
]=],
        why = "the Bosses tab reads like the game's Dungeon Journal: a list and the selected boss's detail, with its model",
    },
    {
        file = "AzerothRoute/UI/Dungeons.lua",
        find = [=[
function DS.SetBossLoot(i)
	if not (page and tab == "bosses") then return end
	local boss = D().Bosses(page)[i]
	if not (boss and boss.loot and #boss.loot > 0) then return end
	if lootBoss == i then lootBoss = nil else lootBoss = i end
	refresh()
end
]=],
        replace = [=[
-- Shows boss i of the open page's Bosses tab on the right; a click selects, it does not toggle.
function DS.SelectBoss(i)
	if not (page and tab == "bosses") then return end
	if not D().Bosses(page)[i] then return end
	lootBoss = i
	refresh()
end
DS.SetBossLoot = DS.SelectBoss

-- The selected boss's model (PlayerModel), once the Bosses tab has been drawn.
function DS.BossModel() return lootBlock and lootBlock.Stage.Model end
-- The "Others" heading over the rares, events and optional bosses, once a page has had any.
function DS.OthersHead() return bossRows.Head end
]=],
        why = "picking a boss selects it; tests reach the boss's model",
    },
    {
        file = "AzerothRoute/Dungeons/Dungeons.lua",
        find = [=[
local function localisePage(p)
]=],
        replace = [=[
-- Whether two names are one with at most two letters changed (Levenshtein distance), ignoring case.
local function nearName(a, b)
	if type(a) ~= "string" or type(b) ~= "string" or #a < 4 or math.abs(#a - #b) > 2 then return false end
	a, b = lower(a), lower(b)
	local prev = {}
	for j = 0, #b do prev[j] = j end
	for i = 1, #a do
		local cur, best = { [0] = i }, i
		for j = 1, #b do
			local cost = a:byte(i) == b:byte(j) and 0 or 1
			cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
			if cur[j] < best then best = cur[j] end
		end
		if best > 2 then return false end
		prev = cur
	end
	return prev[#b] <= 2
end

-- One boss under two spellings is one boss: the game's encounter list names Blackfathom's Gelihast
-- "Geilhast", so its encounter came with no NPC while the NPC came as an optional boss of its own. An
-- encounter with neither NPC nor object takes the non-encounter boss whose name is nearly its own: that
-- boss's NPC, name, level, drops and quests, in the encounter's place.
local function mergeBosses(bosses)
	for _, b in ipairs(bosses) do
		if not (b.role or b.npc or b.object) then
			for j, o in ipairs(bosses) do
				if o.role and o.npc and nearName(b.name, o.name) then
					b.npc, b.name, b.level = o.npc, o.name, b.level or o.level
					if not (b.loot and #b.loot > 0) then b.loot = o.loot end
					if o.quests then
						b.quests = b.quests or {}
						for _, q in ipairs(o.quests) do b.quests[#b.quests + 1] = q end
					end
					table.remove(bosses, j)
					break
				end
			end
		end
	end
	return bosses
end

local function localisePage(p)
]=],
        why = "a boss the encounter list spells otherwise is one boss with its NPC",
    },
    {
        file = "AzerothRoute/Dungeons/Dungeons.lua",
        find = [=[
	p.bosses = p.bosses or {}
]=],
        replace = [=[
	p.bosses = mergeBosses(p.bosses or {})
]=],
        why = "merges a boss listed under two spellings",
    },
    {
        file = "AzerothRoute/UI/Dungeons.lua",
        find = [=[
		hidePool(bossRows)
		hidePool(ties)
		if lootBlock then lootBlock:Hide() end
]=],
        replace = [=[
		hidePool(bossRows)
		hidePool(ties)
		if lootBlock then lootBlock:Hide() end
		if bossRows.Head then bossRows.Head:Hide() end
]=],
        why = "the Bosses tab's Others heading goes with the tab",
    },
}
