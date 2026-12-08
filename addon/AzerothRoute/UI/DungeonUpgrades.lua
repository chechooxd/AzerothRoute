-- AzerothRoute: the Dungeons hub's Upgrades for you (UI/Dungeons.lua, the sidebar key "upgrades"): the
-- dungeons of your level ranked by the gear upgrades they drop for you (Dungeons/Upgrades.lua), each with
-- its upgrades under it: the item, its slot, the boss that drops it, the drop chance and the gain.
-- A dungeon's row opens its page; an item's row shows the item on hover, and a click links, tries on or
-- guides it (W.ItemClick, as the page's drops).
--
--   DungeonUpgrades.Render(parent, width, ranked, plevel) -> height   -- ranked: DungeonUpgrades.Rank's
--   DungeonUpgrades.Hide()
--   DungeonUpgrades.Empty(reason) -> title, note   -- what the view says with nothing to list
--   DungeonUpgrades.Rows() -> heads, items   -- the row pools, for tests
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI
local W = ns.Widgets
local Theme = ns.Theme

local format = string.format

local DU = {}
UI.DungeonUpgrades = DU

local PAD, HEAD_H, ITEM_H, ICON = 16, 46, 40, 32
local DOT = "  \194\183  "
local heads, items = {}, {}

local function itemIcon(id)
	local C = C_Item
	if not (C and type(C.GetItemIconByID) == "function") then return nil end
	local ok, icon = pcall(C.GetItemIconByID, id)
	return ok and icon or nil
end

local function itemName(id)
	local name = ns.Compat.GetItemName and ns.Compat.GetItemName(id)
	if not name and ns.ItemDB and ns.ItemDB.ItemName then name = ns.ItemDB.ItemName(id) end
	if not name and ns.Codex and ns.Codex.Item then
		local it = ns.Codex.Item(id)
		name = it and it.name
	end
	return name or (L["Item"] .. " " .. tostring(id))
end

local function quality(id)
	local rec = ns.ItemDB and ns.ItemDB.Get and ns.ItemDB.Get(id)
	local q = rec and rec.quality
	local t = q and type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[q]
	if type(t) == "table" and type(t.r) == "number" then return t.r, t.g, t.b end
	return nil
end

local function gainText(it)
	if it.empty then return L["Empty slot"] end
	local G = ns.Gear
	if it.pct and G and G.GainText then return (G.GainText(it.pct)) end
	return ""
end

local function open(self)
	local DS = UI.DungeonsSection
	if self.psKey and DS and DS.Open then DS.Open(self.psKey) end
end

local function head(parent, i)
	local h = heads[i]
	if h then return h end
	h = CreateFrame("Button", nil, parent)
	h:SetHeight(HEAD_H)
	Theme.Skin(h, "button")
	W.Hover(h)
	h.Name = W.Text(h, "title", "text")
	h.Name:SetPoint("TOPLEFT", h, "TOPLEFT", PAD - 4, -7)
	h.Name:SetJustifyH("LEFT")
	h.Facts = W.Text(h, "small", "textDim")
	h.Facts:SetPoint("TOPLEFT", h.Name, "BOTTOMLEFT", 0, -3)
	h.Gain = W.Text(h, "title", "success")
	h.Gain:SetPoint("RIGHT", h, "RIGHT", -(PAD - 4), 0)
	h:SetScript("OnClick", open)
	heads[i] = h
	return h
end

local function enter(self) W.ItemTip(self, self.psID) end
local function leave(self) W.HideTooltip(self) end
local function click(self) W.ItemClick(self.psID) end

local function itemRow(parent, i)
	local r = items[i]
	if r then return r end
	r = CreateFrame("Button", nil, parent)
	r:SetHeight(ITEM_H - 4)
	W.Hover(r)
	r.Icon = r:CreateTexture(nil, "ARTWORK")
	r.Icon:SetSize(ICON, ICON)
	r.Icon:SetPoint("LEFT", r, "LEFT", 4, 0)
	r.Name = W.Text(r, "label", "item")
	r.Name:SetPoint("BOTTOMLEFT", r.Icon, "RIGHT", 10, 1)
	r.Name:SetJustifyH("LEFT")
	r.Name:SetWordWrap(false)
	r.Kind = W.Text(r, "small", "textMuted")
	r.Kind:SetPoint("TOPLEFT", r.Icon, "RIGHT", 10, -3)
	r.Kind:SetJustifyH("LEFT")
	r.Gain = W.Text(r, "label", "success")
	r.Gain:SetPoint("RIGHT", r, "RIGHT", -4, 0)
	r:SetScript("OnEnter", enter)
	r:SetScript("OnLeave", leave)
	r:SetScript("OnClick", click)
	items[i] = r
	return r
end

-- "Head · Van Cleef · 12.5% drop · From level 19", the level in the warning colour.
local function kindText(it)
	local parts = {}
	local slot = it.slot and ns.Gear and ns.Gear.SlotName and ns.Gear.SlotName(it.slot)
	if slot then parts[#parts + 1] = slot end
	if it.boss then parts[#parts + 1] = it.boss end
	if it.chance then
		local c = it.chance >= 10 and format("%d", it.chance + 0.5) or format("%.1f", it.chance):gsub("%.0$", "")
		parts[#parts + 1] = format(L["%s%% drop"], c)
	end
	if it.later then parts[#parts + 1] = "|c" .. Theme.Hex("warning") .. format(L["From level %d"], it.later) .. "|r" end
	return table.concat(parts, DOT)
end

function DU.Render(parent, width, ranked, plevel)
	local y, nh, ni = 20, 0, 0
	local rowW = width - PAD * 2
	for _, r in ipairs(ranked or {}) do
		local d = r.dungeon
		nh = nh + 1
		local h = head(parent, nh)
		h.psKey = d.key
		h.Name:SetText(d.name or d.key)
		local facts = {}
		local lv = UI.LevelRange and UI.LevelRange(d.minLevel, d.maxLevel)
		if lv then facts[#facts + 1] = format(L["Levels %s"], lv) end
		facts[#facts + 1] = #r.items == 1 and L["1 upgrade"] or format(L["%d upgrades"], #r.items)
		h.Facts:SetText(table.concat(facts, DOT))
		h.Gain:SetText("+" .. math.floor(r.gain + 0.5) .. "%")
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -y)
		h:SetWidth(rowW)
		h:Show()
		y = y + HEAD_H + 6
		for _, it in ipairs(r.items) do
			ni = ni + 1
			local row = itemRow(parent, ni)
			row.psID = it.id
			local icon = itemIcon(it.id)
			if icon then
				row.Icon:SetTexture(icon)
				row.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			else
				row.Icon:SetTexture(Theme.Media("icon-collect"))
				row.Icon:SetTexCoord(0, 1, 0, 1)
			end
			row.Name:SetText(itemName(it.id))
			local qr, qg, qb = quality(it.id)
			if qr then row.Name:SetTextColor(qr, qg, qb) else W.Color(row.Name, "item") end
			row.Kind:SetText(kindText(it))
			row.Gain:SetText(gainText(it))
			row.Name:SetWidth(rowW - ICON - 110)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD + 8, -y)
			row:SetWidth(rowW - 8)
			row:Show()
			y = y + ITEM_H
		end
		y = y + 14
	end
	for i = nh + 1, #heads do heads[i]:Hide() end
	for i = ni + 1, #items do items[i]:Hide() end
	return y
end

function DU.Hide()
	for _, h in ipairs(heads) do h:Hide() end
	for _, r in ipairs(items) do r:Hide() end
end

function DU.Empty(reason)
	if reason == "gear" then
		return L["Gear advice is off"], L["Turn on gear advice in the settings to see which dungeons drop upgrades for you."]
	elseif reason == "itemdb" then
		return L["Item data is not loaded"], L["Enable AzerothRoute's item data to see which dungeons drop upgrades for you."]
	end
	return L["No upgrades found"], L["No dungeon for your level drops something better than what you wear."]
end

function DU.Rows() return heads, items end
