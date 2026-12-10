-- AzerothRoute: the Gold guide section of the hub (odd/tasks/zygor-rest.md S4). Crafting profit: the recipes the
-- character knows, best profit first, each with what its materials cost, what the product sells for after the
-- house's cut (or at a merchant when that pays more), the prices' age and the product's price history. Gathering
-- gold per hour: the routes of the gathering skills the character has (Core/Routes.lua), each with the gold per hour
-- measured from the player's own gathering on it, and Follow, which starts the route. The figures and the words come
-- from Core/GoldGuide.lua. Original AzerothRoute code (GPL-3.0-only).
--
--   GoldGuide view: UI.GoldGuide.Build(parent, shell), .Render(), .Rows(), .RouteRows(), .Shown()

local ADDON, ns = ...
local UI, Theme, W = ns.UI, ns.Theme, ns.Widgets
local L = ns.L
local format, floor, min, max = string.format, math.floor, math.min, math.max
if not (UI and W and W.SHELL and ns.GoldGuide) then return end

local GV = {}
UI.GoldGuide = GV

local LINE_NAME = { [182] = "Herbalism", [186] = "Mining", [356] = "Fishing" }
local QUALITY = { good = "history good", fair = "history fair", low = "history low", none = "no history" }
local MAX_RECIPES = 30

local SH = W.SHELL
local PAD = SH.side or 24
local ROW_H = 52

local root, shellRef, scroll, body
local rows, routeRows, heads, notes = {}, {}, {}, {}
local shown = {}
local offered = {} -- the route rows on show: their routes

local function GG() return ns.GoldGuide end

local function money(c) return ns.MoneyText(c) end

local function ageText(secs)
	secs = secs or 0
	if secs < 3600 then return format(L["%d min"], max(0, floor(secs / 60))) end
	if secs < 86400 then return format(L["%d h"], floor(secs / 3600)) end
	return format(L["%d d"], floor(secs / 86400))
end

local function itemName(item)
	local C = ns.Compat
	return (C and C.GetItemName and C.GetItemName(item)) or format("#%d", item)
end

local function zoneName(map)
	local C = ns.Compat
	local name = C and (C.GetMapName and C.GetMapName(map) or (C.MapName and C.MapName(map)))
	return name or format("Zone %d", map)
end

local function width()
	local full = shellRef and (shellRef:GetWidth() - (shellRef.psRail or 0) - (shellRef.psSidebar or SH.sidebar) - 2) or 0
	if full <= 0 then full = 878 end
	return full - PAD * 2
end

function GV.Build(parent, shell)
	if root then return root end
	shellRef = shell
	root = CreateFrame("Frame", nil, parent)
	root:SetAllPoints(parent)
	W.Fill(root, "panel")
	scroll = W.Scroll(root)
	scroll:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -1)
	scroll:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -4, 4)
	body = scroll.Child
	return root
end

local function newRow(list, i, button)
	local r = list[i]
	if r then return r end
	r = CreateFrame("Frame", nil, body)
	r:SetHeight(ROW_H)
	r.Title = W.Text(r, "body", "text")
	r.Title:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -8)
	r.Sub = W.Text(r, "small", "textMuted")
	r.Sub:SetPoint("TOPLEFT", r.Title, "BOTTOMLEFT", 0, -4)
	r.Sub:SetJustifyH("LEFT")
	r.Value = W.Text(r, "body", "success")
	r.Value:SetJustifyH("RIGHT")
	if button then
		r.Go = W.Button(r, L["Follow"], function() GV.FollowRow(r.psIndex) end, { height = 26, icon = "icon-goto" })
		r.Go:SetPoint("RIGHT", r, "RIGHT", 0, 0)
		r.Value:SetPoint("RIGHT", r.Go, "LEFT", -12, 0)
	else
		r.Value:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	end
	r.Rule = W.Divider(r, false, 0.6)
	r.Rule:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
	r.Rule:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
	list[i] = r
	return r
end

local function writer()
	local w = { y = -24, h = 0, n = 0, width = width() }
	function w.head(text, count)
		w.h = w.h + 1
		local h = heads[w.h] or W.SectionHeader(body)
		heads[w.h] = h
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, w.y)
		h:SetWidth(w.width)
		W.SetSection(h, text, count)
		h:Show()
		w.y = w.y - 46
	end
	function w.note(text, color)
		w.n = w.n + 1
		local n = notes[w.n]
		if not n then
			n = W.Text(body, "note", "textDim")
			n:SetWordWrap(true)
			n:SetJustifyH("LEFT")
			notes[w.n] = n
		end
		W.Color(n, color or "textDim")
		n:ClearAllPoints()
		n:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, w.y - 6)
		n:SetWidth(min(640, w.width))
		n:SetText(text)
		n:Show()
		w.y = w.y - 6 - n:GetStringHeight() - 10
	end
	function w.place(r)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, w.y)
		r:SetWidth(w.width)
		r.Sub:SetWidth(max(80, w.width - 240))
		r:Show()
		w.y = w.y - ROW_H
	end
	return w
end

local function hideAll()
	for _, t in ipairs({ rows, routeRows, heads, notes }) do
		for _, f in ipairs(t) do f:Hide() end
	end
end

local function level()
	local lv = UnitLevel and UnitLevel("player")
	if ns.Compat and ns.Compat.IsSecret and ns.Compat.IsSecret(lv) then return 60 end
	return tonumber(lv) or 60
end

local DOT = "  \194\183  "

local function renderCrafting(w)
	local G = GG()
	local list, skipped = G.Crafting()
	local known = next(G.Recipes()) ~= nil
	w.head(L["Crafting profit"], #list > 0 and tostring(#list) or nil)
	if not known then
		w.note(L["Open each of your profession windows once so the guide can read your recipes."])
	elseif #list == 0 then
		w.note(L["No recipe has all its prices yet. Scan the Auction House or search the materials."])
	end
	for i = 1, min(#list, MAX_RECIPES) do
		local e = list[i]
		local r = newRow(rows, i)
		local title = e.name
		if e.made ~= 1 then title = title .. DOT .. format(L["Makes %d"], floor(e.made + 0.5)) end
		r.Title:SetText(title .. DOT .. e.profession)
		local parts = {
			format(L["Cost %s"], money(e.cost)),
			format(e.sellTo == "vendor" and L["Merchant pays %s"] or L["Sells for %s"], money(e.value)),
			format(e.profit >= 0 and L["Profit %s"] or L["Loss %s"], money(math.abs(e.profit))),
		}
		parts[#parts + 1] = e.age > 0 and format(L["prices %s old"], ageText(e.age)) or L["merchant prices"]
		parts[#parts + 1] = L[QUALITY[e.quality] or "no history"]
		r.Sub:SetText(table.concat(parts, DOT))
		r.Value:SetText((e.profit < 0 and "-" or "") .. money(math.abs(e.profit)))
		W.Color(r.Value, e.profit >= 0 and "success" or "danger")
		w.place(r)
	end
	if skipped > 0 then w.note(format(L["%d recipes left out: a material or the product has no price yet."], skipped)) end
	w.note(L["Auction prices are the latest you have (full scan or searches), less the house's 5% cut. Reagents merchants sell use the price you saw at a merchant."], "textMuted")
	shown.recipes, shown.skipped = min(#list, MAX_RECIPES), skipped
end

local function routeText(key)
	local G = GG()
	local gph, info = G.PerHour(key)
	if not info or (info.secs <= 0 and info.nodes == 0) then return L["Not measured yet: follow this route and gather."], nil end
	if not info.enough then
		return format(L["Measuring: %d of %d min"], floor(info.secs / 60), floor(G.MIN_SECONDS / 60)), nil
	end
	local parts = {
		format(L["%s/h"], money(gph)),
		format(L["%d nodes/h"], info.nodesPerHour),
		format(L["measured over %s"], ageText(info.secs)),
	}
	if info.unpriced > 0 then parts[#parts + 1] = format(L["%d items without a price"], info.unpriced) end
	return table.concat(parts, DOT), gph
end

local function renderGathering(w)
	local Routes, Gather, C = ns.Routes, ns.Gather, ns.Compat
	w.head(L["Gathering gold per hour"])
	local skills, n = 0, 0
	local fishLine = Routes and Routes.FISHING or 356
	for _, line in ipairs(Routes and Routes.LINES or {}) do
		local enabled = line ~= fishLine or ns.Get("professions.fishingRoutes") ~= false
		local rank = enabled and C.GetSkillRank(line) or nil
		if rank then
			skills = skills + 1
			for _, c in ipairs(Routes.Candidates(line, rank, level())) do
				local route = Routes.Build(c.map, c.kinds, line)
				if route then
					n = n + 1
					offered[n] = route
					local r = newRow(routeRows, n, true)
					r.psIndex = n
					local names = {}
					for _, k in ipairs(c.kinds or {}) do
						local kind = Gather and Gather.Kind and Gather.Kind(k)
						if kind then names[#names + 1] = kind.name end
					end
					r.Title:SetText(zoneName(c.map) .. DOT .. ((C.GetSkillLineName and C.GetSkillLineName(line)) or L[LINE_NAME[line] or "Herbalism"]) .. (#names > 0 and (DOT .. table.concat(names, ", ")) or ""))
					local text, gph = routeText(GG().RouteKey(route))
					r.Sub:SetText(text)
					r.Value:SetText(gph and format(L["%s/h"], money(gph)) or "")
					W.Color(r.Value, "success")
					w.place(r)
				end
			end
		end
	end
	if skills == 0 then w.note(L["Learn Herbalism or Mining to measure gold per hour on its routes."]) end
	w.note(L["Gold per hour is measured from your own gathering while you follow a route: the items from herb and ore nodes, and the time on the route."], "textMuted")
	shown.routes, shown.gatherSkills = n, skills
end

function GV.Render()
	if not root then return end
	hideAll()
	for k in pairs(shown) do shown[k] = nil end
	for k in pairs(offered) do offered[k] = nil end
	if shellRef then W.ShellTitle(shellRef, L["Gold guide"], L["What your crafts and your gathering routes pay, from the auction prices you have"]) end
	body:SetWidth(width() + PAD * 2)
	local w = writer()
	renderCrafting(w)
	w.y = w.y - 8
	renderGathering(w)
	W.SetScrollContent(scroll, -w.y + 24)
end

-- Follow: the route starts on the player's click (it only holds the arrow).
function GV.FollowRow(i)
	local route, Routes = offered[i], ns.Routes
	if not (route and Routes and Routes.Start) then return end
	Routes.Start(route)
	GV.Render()
end

function GV.Rows() return rows end
function GV.RouteRows() return routeRows end
function GV.Shown() return shown end

local function refresh() if root and root:IsVisible() then GV.Render() end end
for _, msg in ipairs({ "GOLD_GUIDE_CHANGED", "MATERIALS_PRICES", "ROUTE_CHANGED" }) do ns.On(msg, refresh) end
ns.On("AUCTION_SCAN_CHANGED", function(state) if state == "idle" then refresh() end end)

if UI.RegisterSection then
	UI.RegisterSection({
		key = "GoldGuide", label = L["Gold guide"], icon = "qol-coin", order = 47, group = "Rares",
		build = GV.Build, render = GV.Render,
	})
end
