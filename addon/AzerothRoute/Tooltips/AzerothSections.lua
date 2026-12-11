-- AzerothRoute Pretty Tooltips — native AzerothRoute sections (Auction House, Gear/Off-Spec, Lookup, Marks, QuestDB).
-- Prevents duplicate hook lines by skipping AzerothRoute hook owners and rendering structured sections inside Pretty Tooltips.
local _, _ar = ...
local ns = _ar.TT
local util = ns.util
local colors = ns.Palette.roles

local AZ = {}
ns.AzerothSections = AZ

-- Hooks (Core/Hooks.lua) owners whose lines are rendered natively by AzerothSections when enabled.
AZ.SKIP_ITEM = { ["auction-tooltip"] = true, ["Gear"] = true, ["lookup"] = true, ["marks"] = true, ["quests"] = true }
AZ.SKIP_UNIT = { ["lookup"] = true, ["quests"] = true }
AZ.SKIP_OBJECT = { ["quests"] = true }

local STATUS_COLORS = {
	cheap = { .30, .95, .35 },
	normal = { .95, .95, .95 },
	rising = { 1.00, .62, .18 },
	expensive = { 1.00, .28, .25 },
}

local HISTORY_COLORS = {
	low = { 1.00, .88, .20 },
	fair = { .92, .92, .92 },
	good = { .30, .95, .35 },
}

local AGE_COLORS = {
	fresh = { .90, .88, .82 },
	stale = { 1.00, .88, .20 },
	old = { 1.00, .30, .26 },
}

local L = setmetatable({}, {
	__index = function(_, key)
		local arL = _ar and _ar.L
		if arL and arL[key] and arL[key] ~= key then return arL[key] end
		return (ns.L and ns.L[key]) or key
	end,
})

local function themeColor(name, r, g, b)
	local T = _ar and _ar.Theme
	if T and T.Color then
		local cr, cg, cb = T.Color(name)
		if cr then return { cr, cg, cb } end
	end
	return { r, g, b }
end

local function formatMoney(copper)
	if type(copper) ~= "number" or copper <= 0 then return nil end
	if ns.ui and ns.ui.formatMoney then return ns.ui.formatMoney(copper) end
	if _ar and _ar.MoneyText then return _ar.MoneyText(copper) end
	return tostring(copper) .. "c"
end

-- Marks badge ("Junk" / "Keep") shown beside item icon plate/title badges when enabled.
function AZ.itemMarkBadge(itemID)
	if not (itemID and ns.option("arGearSection", "item")) then return nil end
	if not (_ar and _ar.Get and _ar.Get("qol.itemMarks")) then return nil end
	local Marks = _ar.QoL and _ar.QoL.Marks
	if not (Marks and Marks.Get) then return nil end
	local kind = Marks.Get(itemID)
	if kind == "junk" then
		return { label = util.upper(L["Junk"]), color = { .95, .42, .30 } }
	elseif kind == "keep" then
		return { label = util.upper(L["Keep"]), color = { .35, .88, .48 } }
	end
	return nil
end

-- Structured 2-column Auction House table (SellAdvice + AuctionScan + Materials).
function AZ.itemAuctionRows(tooltip, itemID)
	if not (itemID and ns.option("arAuctionSection", "item")) then return nil end
	if not (_ar and _ar.Get and _ar.Get("qol.auctionTooltip")) then return nil end
	local AT = _ar.AuctionTooltip
	if AT and AT.Bound and tooltip and AT.Bound(tooltip, itemID) then return nil end
	local SA = _ar.SellAdvice
	if not (SA and SA.Suggest) then return nil end
	local ok, each, lowest, source, age = pcall(SA.Suggest, itemID)
	if not ok or type(each) ~= "number" or each <= 0 then return nil end

	local rows = {}
	if type(lowest) == "number" and lowest > 0 then
		rows[#rows + 1] = { left = L["Auction"], right = formatMoney(lowest) }
	end
	rows[#rows + 1] = {
		left = L["Suggested"],
		right = formatMoney(each),
		rightColor = { .95, .84, .46 },
	}
	if source == "trend" then
		rows[#rows + 1] = { left = L["Competition"], right = L["No competition"], rightColor = STATUS_COLORS.cheap }
	end

	local AS = _ar.AuctionScan
	local trend = AS and AS.Trend and AS.Trend(itemID)
	if type(trend) == "table" and trend.lo and trend.md and trend.hi then
		local tText = string.format("%s / %s / %s", formatMoney(trend.lo), formatMoney(trend.md), formatMoney(trend.hi))
		rows[#rows + 1] = { left = L["15d Trend"], right = tText, rightColor = { .82, .82, .86 } }
		local status = lowest and AS.Status and AS.Status(itemID, lowest)
		if status and STATUS_COLORS[status] then
			local statusLabels = {
				cheap = L["Cheap"],
				normal = L["Normal"],
				rising = L["Rising"],
				expensive = L["Expensive"],
			}
			rows[#rows + 1] = {
				left = L["Price status"],
				right = statusLabels[status] or status,
				rightColor = STATUS_COLORS[status],
			}
		end
		local quality = AS.Quality and AS.Quality(itemID)
		if quality and HISTORY_COLORS[quality] then
			local qLabels = {
				low = L["History: %d days (low)"],
				fair = L["History: %d days (fair)"],
				good = L["History: %d days (good)"],
			}
			local days = trend.days or 1
			local right = days == 1 and L["History: 1 day (low)"] or string.format(qLabels[quality], days)
			-- Extract the compact parenthesized rating/days after colon if translated with prefix
			local compact = right:match(":%s*(.+)$") or right
			rows[#rows + 1] = {
				left = L["History"],
				right = compact,
				rightColor = HISTORY_COLORS[quality],
			}
		end
	end

	if type(age) == "number" then
		local clamped = math.max(0, age)
		local red = (AT and AT.AGE_RED) or 7200
		local yellow = (AT and AT.AGE_YELLOW) or 600
		local ageColor = clamped > red and AGE_COLORS.old or clamped > yellow and AGE_COLORS.stale or AGE_COLORS.fresh
		local ageText
		if source == "auctionator" and clamped < 86400 then
			ageText = L["Today"]
		elseif clamped < 60 then
			ageText = L["Just now"]
		elseif clamped < 3600 then
			ageText = string.format("%d min", math.floor(clamped / 60))
		elseif clamped < 86400 then
			ageText = string.format("%d h", math.floor(clamped / 3600))
		else
			ageText = string.format("%d d", math.floor(clamped / 86400))
		end
		rows[#rows + 1] = { left = L["Updated"], right = ageText, rightColor = ageColor }
	end

	return #rows > 0 and rows or nil
end

-- Gear Score, Off-Spec comparison, Quest Pick, and Hunter note from Gear.TooltipLines.
function AZ.itemGearRows(link, itemID)
	if not ns.option("arGearSection", "item") then return nil end
	local Gear = _ar and _ar.Gear
	if not (Gear and Gear.TooltipLines) then return nil end
	local arg = type(link) == "string" and link or (itemID and ("item:" .. itemID))
	if not arg then return nil end
	local ok, lines = pcall(Gear.TooltipLines, arg)
	if not ok or type(lines) ~= "table" or #lines == 0 then return nil end

	local rows = {}
	for _, entry in ipairs(lines) do
		local lr, lg, lb = entry[3], entry[4], entry[5]
		local rr, rg, rb = entry[6], entry[7], entry[8]
		rows[#rows + 1] = {
			left = entry[1] or "",
			right = entry[2] or "",
			color = (type(lr) == "number") and { lr, lg, lb } or nil,
			rightColor = (type(rr) == "number") and { rr, rg, rb } or nil,
		}
	end
	return #rows > 0 and rows or nil
end

-- Codex item drop/vendor/quest sources (never loads Codex in combat).
function AZ.itemLookupRows(itemID)
	if not (itemID and ns.option("arSourcesSection", "item")) then return nil end
	if not (_ar and _ar.Get and _ar.Get("lookup.enabled") and _ar.Get("lookup.tooltip")) then return nil end
	local Lookup = _ar.Lookup
	local C = _ar.Codex
	if not (Lookup and Lookup.Sources and C) then return nil end
	if not C.IsLoaded() then
		if _ar.Compat and _ar.Compat.InCombat and _ar.Compat.InCombat() then return nil end
		if not C.Load() then return nil end
	end
	local item = C.Item and C.Item(itemID)
	if not (item and item.sources and #item.sources > 0) then return nil end
	local accent = themeColor("accent", .90, .73, .40)
	local muted = themeColor("textMuted", .50, .54, .63)
	local dim = themeColor("textDim", .69, .72, .80)
	if item.status == "retired" then
		return { { left = L["No longer obtainable"], right = "", color = muted } }
	end
	local kind = item.kind or "item"
	local list = Lookup.Sources(kind, itemID, true)
	if not (list and #list > 0) then return nil end

	local rows, seen, guideable = {}, {}, false
	for _, src in ipairs(list) do
		if src.guideable then guideable = true end
		if not seen[src.type] and #rows < 2 then
			seen[src.type] = true
			local right = (not src.available and src.whyText) or src.detail or ""
			rows[#rows + 1] = {
				left = L["From"] .. " " .. (src.label or ""),
				right = right,
				color = accent,
				rightColor = dim,
			}
		end
	end
	if _ar.Get("lookup.altClick") and ((guideable and not (Lookup.IsMount and Lookup.IsMount(item)))
		or (Lookup.CuratedGuide and Lookup.CuratedGuide(kind, itemID))) then
		rows[#rows + 1] = { left = L["Alt-click: guide me"], right = "", color = muted }
	end
	return #rows > 0 and rows or nil
end

-- Unit mount info + Codex source via Lookup.UnitMount.
function AZ.unitMountRows(unit)
	if not (unit and ns.option("arSourcesSection", "unit")) then return nil end
	if not (_ar and _ar.Get and _ar.Get("lookup.enabled") and _ar.Get("lookup.mounts")) then return nil end
	local Lookup = _ar.Lookup
	if not (Lookup and Lookup.UnitMount) then return nil end
	local ok, info = pcall(Lookup.UnitMount, unit)
	if not ok or type(info) ~= "table" or not info.name then return nil end

	local accent = themeColor("accent", .90, .73, .40)
	local dim = themeColor("textDim", .69, .72, .80)
	local muted = themeColor("textMuted", .50, .54, .63)
	local right = ""
	if info.item and Lookup.Sources and _ar.Codex then
		local item = _ar.Codex.Item and _ar.Codex.Item(info.item)
		local kind = item and item.kind or "mount"
		local list = Lookup.Sources(kind, info.item, true)
		if list and list[1] then
			right = (not list[1].available and list[1].whyText) or list[1].detail or ""
		end
	elseif info.class then
		right = L["Class mount"]
	end
	return {
		{ left = L["Mount"] .. ": " .. info.name, right = right, color = accent, rightColor = dim },
		{ left = L["/ar mount: how to get it"], right = "", color = muted },
	}
end

-- Collects native AzerothRoute QuestDB tooltip lines cleanly into panel rows.
function AZ.questRows(kind, id, name)
	local ttType = kind == "unit" and "unit" or kind == "object" and "object" or "item"
	if not ns.option("arQuestsSection", ttType) then return nil end
	if not (_ar and _ar.Get and _ar.Get("qol.questTooltips")) then return nil end
	local Q = _ar.QuestDB
	if not Q then return nil end
	if Q.IsRunning and not Q.IsRunning() then return nil end

	local rows = {}
	local collector = {
		AddLine = function(_, left, r, g, b)
			rows[#rows + 1] = {
				left = left or "",
				right = "",
				color = (type(r) == "number") and { r, g, b } or colors.quest,
			}
		end,
		AddDoubleLine = function(_, left, right, lr, lg, lb, rr, rg, rb)
			rows[#rows + 1] = {
				left = left or "",
				right = right or "",
				color = (type(lr) == "number") and { lr, lg, lb } or colors.quest,
				rightColor = (type(rr) == "number") and { rr, rg, rb } or nil,
			}
		end,
		NumLines = function() return #rows end,
		GetName = function() return nil end,
	}

	if kind == "item" and Q.AddItemLines and id then
		pcall(Q.AddItemLines, collector, id)
	elseif kind == "unit" and Q.AddUnitLines and id then
		pcall(Q.AddUnitLines, collector, id)
	elseif kind == "object" and Q.AddObjectLines and (id or name) then
		pcall(Q.AddObjectLines, collector, id, name)
	end
	return #rows > 0 and rows or nil
end
