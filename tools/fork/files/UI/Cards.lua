-- AzerothRoute: the cards that pop up at the top of the screen (the milestone card, the talent point card)
-- stand in one column: the first shown on top, each next one under the one before it, and the ones under a
-- card that closes move up. Original AzerothRoute code (GPL-3.0-only).
--
--   UI.Cards.Add(frame, y)  frame is a card; y: its offset from the top of the screen when it stands first
--   UI.Cards.Show(frame)    shows it, at the foot of the column
--   UI.Cards.Hide(frame)    hides it; the cards under it move up

local ADDON, ns = ...
local UI = ns.UI
if not UI then return end

local Cards = {}
UI.Cards = Cards

local GAP = 8
local column = {} -- the cards on screen, in the order they came

local function place()
	local above
	for _, f in ipairs(column) do
		f:ClearAllPoints()
		if above then
			f:SetPoint("TOP", above, "BOTTOM", 0, -GAP)
		else
			f:SetPoint("TOP", UIParent, "TOP", 0, f.psCardY or -110)
		end
		above = f
	end
end

local function remove(f)
	for i, x in ipairs(column) do
		if x == f then
			table.remove(column, i)
			return
		end
	end
end

function Cards.Add(f, y)
	f.psCardY = y
	f:ClearAllPoints()
	f:SetPoint("TOP", UIParent, "TOP", 0, y)
end

function Cards.Show(f)
	local there = false
	for _, x in ipairs(column) do if x == f then there = true end end
	if not there then column[#column + 1] = f end
	place()
	f:Show()
end

function Cards.Hide(f)
	remove(f)
	f:Hide()
	place()
end
