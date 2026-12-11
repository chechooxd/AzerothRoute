-- Unit test for Pretty Tooltips T3 pipeline: Hooks.LineOwner, GameBridge, TooltipData, PanelLayout, PanelRender.
-- Run with: luajit Tests/tooltips_panel_check.lua
package.path = "./?.lua;" .. package.path
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local function readFile(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

local ns = {}
local function loadManifest(path)
	local content = assert(readFile(path), "missing manifest " .. path)
	local dir = path:match("^(.*/)")
	local entries = {}
	if path:sub(-4) == ".toc" then
		for list in content:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
			for variable in list:gmatch("[%w_]+") do mock.saved[variable] = true end
		end
		for line in content:gmatch("[^\r\n]+") do
			if not line:match("^%s*#") then
				local entry = line:match("^%s*(%S.-)%s*$")
				if entry then entries[#entries + 1] = entry end
			end
		end
	else
		for tag, entry in content:gmatch('<(%a+) file="([^"]+)"') do
			if tag == "Script" or tag == "Include" then entries[#entries + 1] = entry end
		end
	end
	for _, entry in ipairs(entries) do
		local child = dir .. entry:gsub("\\", "/")
		if child:sub(-4) == ".lua" then
			assert(loadfile(child))("AzerothRoute", ns)
		elseif child:sub(-4) == ".xml" then
			loadManifest(child)
		end
	end
end

loadManifest("addon/AzerothRoute/AzerothRoute.toc")
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")

local TT = assert(ns.TT, "ns.TT missing")
local game = assert(TT.Game, "TT.Game missing")
local tdata = assert(TT.TooltipData, "TT.TooltipData missing")
local proc = assert(TT.Processor, "TT.Processor missing")
local ui = assert(TT.ui, "TT.ui missing")
local Hooks = assert(ns.Hooks, "ns.Hooks missing")

-- 1. Locale enGB also marks supported=true
do
	local oldGetLocale = _G.GetLocale
	_G.GetLocale = function() return "enGB" end
	local testNs = { TT = { Locale = { formats = {}, skills = {}, dispels = {}, questTags = {} } } }
	assert(loadfile("addon/AzerothRoute/Tooltips/Locales/enUS.lua"))("AzerothRoute", testNs)
	assert(testNs.TT.Locale.supported == true, "enGB should mark locale supported")
	_G.GetLocale = oldGetLocale
end

-- 2. Mock GameTooltip helper with working Left/Right lines
local function makeLineFS(tip, fsName, text, color)
	local fs = tip:CreateFontString(fsName)
	fs:SetText(text or "")
	fs._color = color or { 1, 1, 1 }
	fs.GetTextColor = function(self) return self._color[1], self._color[2], self._color[3] end
	fs.IsForbidden = function() return false end
	fs.IsProtected = function() return false end
	fs.GetWidth = function() return 100 end
	return fs
end

local function makeMockTooltip(name, lines)
	local tip = CreateFrame("Frame", name)
	local leftFS, rightFS = {}, {}
	for i, row in ipairs(lines) do
		leftFS[i] = makeLineFS(tip, name and (name .. "TextLeft" .. i) or nil, row.left, row.color)
		if row.right and row.right ~= "" then
			rightFS[i] = makeLineFS(tip, name and (name .. "TextRight" .. i) or nil, row.right, row.rightColor or row.color)
		end
	end
	function tip:NumLines() return #leftFS end
	function tip:IsForbidden() return false end
	function tip:IsProtected() return false end
	function tip:GetLeftLine(i) return leftFS[i] end
	function tip:GetRightLine(i) return rightFS[i] end
	function tip:AddLine(text, r, g, b)
		local idx = #leftFS + 1
		leftFS[idx] = makeLineFS(self, name and (name .. "TextLeft" .. idx) or nil, text, { r or 1, g or 1, b or 1 })
	end
	function tip:AddDoubleLine(leftText, rightText, lr, lg, lb, rr, rg, rb)
		local idx = #leftFS + 1
		leftFS[idx] = makeLineFS(self, name and (name .. "TextLeft" .. idx) or nil, leftText, { lr or 1, lg or 1, lb or 1 })
		rightFS[idx] = makeLineFS(self, name and (name .. "TextRight" .. idx) or nil, rightText, { rr or 1, rg or 1, rb or 1 })
	end
	return tip
end

-- 3. Hooks.LineOwner & TooltipData.appendedRows filtering
do
	local customTip = makeMockTooltip("GameTooltip", {
		{ left = "Silk Cloth" },
		{ left = "External Addon Line", color = { .5, .8, 1 } },
	})
	customTip.GetItem = function() return "Silk Cloth", "|cffffffff|Hitem:4306::::::::60:::::|h[Silk Cloth]|h|r" end
	local origGT = _G.GameTooltip
	_G.GameTooltip = customTip

	Hooks.ItemLines("test-owned-marker", function(tip)
		Hooks.AddLine(tip, "AR Owned Marker", "99s", 1, 1, 1)
	end)
	local addedCount = Hooks.OnItemTooltip(customTip, { id = 4306 })
	assert(addedCount >= 1, "Hooks.OnItemTooltip should add test-owned-marker line")
	customTip:AddLine("External Addon After", .7, .9, .7)

	local ownedIdx
	for i = 3, customTip:NumLines() do
		if Hooks.LineOwner(customTip, i) == "test-owned-marker" then ownedIdx = i end
	end
	assert(ownedIdx ~= nil, "Hooks.LineOwner should record 'test-owned-marker' owner on added line")

	local rowsAll = tdata.appendedRows(customTip, { [1] = true })
	assert(#rowsAll >= 3, "appendedRows without skipOwners should include all extra lines")

	local filtered = tdata.appendedRows(customTip, { [1] = true }, { ["test-owned-marker"] = true })
	local sawOwned, sawExtBefore, sawExtAfter = false, false, false
	for _, r in ipairs(filtered) do
		if r.left == "AR Owned Marker" then sawOwned = true end
		if r.left == "External Addon Line" then sawExtBefore = true end
		if r.left == "External Addon After" then sawExtAfter = true end
	end
	assert(not sawOwned, "appendedRows with skipOwners should exclude owned line")
	assert(sawExtBefore and sawExtAfter, "appendedRows should preserve unowned/3rd-party lines")

	-- Also verify OnTooltipCleared resets lineOwners
	local onCleared = customTip:GetScript("OnTooltipCleared")
	if onCleared then onCleared(customTip) end
	assert(Hooks.LineOwner(customTip, ownedIdx) == nil, "OnTooltipCleared should reset lineOwners")

	_G.GameTooltip = origGT
end

-- 4. GameBridge.auctionPrice priority (Materials.Price -> SellAdvice.Suggest -> Auctionator) & Pet APIs
do
	local origMats = ns.Materials
	local origSell = ns.SellAdvice
	local origAuc = _G.Auctionator

	ns.Materials = { Price = function(id) if id == 100 then return 2500 end end }
	ns.SellAdvice = { Suggest = function(id) if id == 100 or id == 101 then return 1800, 1800, "scan", 60 end end }
	_G.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return 999 end } } }

	assert(game.auctionPrice(100) == 2500, "Materials.Price should have priority 1")
	assert(game.auctionPrice(101) == 1800, "SellAdvice.Suggest market should have priority 2")
	assert(game.auctionPrice(102) == 999, "Auctionator should be fallback priority 3")

	ns.Materials = origMats
	ns.SellAdvice = origSell
	_G.Auctionator = origAuc

	-- Pet & addonInstalled checks
	_G.UnitCreatureFamily = function(u) return u == "pet" and "Wolf" or nil end
	_G.UnitPlayerControlled = function(u) return u == "pet" end
	_G.UnitIsOtherPlayersPet = function(u) return u == "party1pet" end
	_G.GetPetLoyalty = function() return "Loyalty Level 6" end
	_G.GetPetHappiness = function() return 3, 1.25, 15 end
	_G.GetPetFoodTypes = function() return "Meat", "Fish" end

	assert(game.unitCreatureFamily("pet") == "Wolf", "unitCreatureFamily failed")
	assert(game.unitIsPlayerControlled("pet") == true, "unitIsPlayerControlled failed")
	assert(game.unitIsOtherPlayersPet("party1pet") == true, "unitIsOtherPlayersPet failed")
	assert(game.petLoyalty() == "Loyalty Level 6", "petLoyalty failed")
	local hap, dmg, lps = game.petHappiness()
	assert(hap == 3 and dmg == 1.25 and lps == 15, "petHappiness failed")
	local foods = game.petFoodTypes()
	assert(foods == "Meat, Fish", "petFoodTypes failed: " .. tostring(foods))

	local oldCA = _G.C_AddOns
	_G.C_AddOns = {
		DoesAddOnExist = function(name) return name == "AzerothRoute" end,
		GetAddOnInfo = function(name)
			if name == "AzerothRoute" then return "AzerothRoute" end
			return nil, nil, nil, nil, "MISSING"
		end,
	}
	assert(game.addonInstalled("AzerothRoute") == true)
	assert(game.addonInstalled("EllesmereUI") == false)
	_G.C_AddOns = oldCA
end

-- 5. Processor onData/onKey & enabled guard
do
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
		proc.onData("panel", Enum.TooltipDataType.Item, function() end)
		local stages = proc.stages(Enum.TooltipDataType.Item)
		local hasPanel = false
		for _, s in ipairs(stages) do
			if s == "panel" then hasPanel = true end
		end
		assert(hasPanel and #stages >= 1, "Processor stages mismatch")
	end
end

-- 6. PanelLayout & PanelRender: azeroth backdrop, flat/native/parchment modes, drawDurabilityBar, hits, hiddenPool
do
	-- Verify default backdropStyle is "azeroth" -> uses _ar.Theme.Color and sets panel.backdropMode = "azeroth"
	assert(TT.option("backdropStyle", "item") == "azeroth", "default backdropStyle should be azeroth")

	local anchor = CreateFrame("Frame", "ARPreviewAnchor")
	anchor:SetSize(400, 300)
	local view = {
		tooltipType = "item",
		color = { .25, .62, .95 },
		tint = { .25, .62, .95 },
		strength = .9,
		icon = "Interface\\Icons\\INV_Sword_04",
		iconSize = 36,
		badge = "iLvl 66",
		tag = "Equipped",
		header = {
			{ text = "Verigan's Fist", style = ui.styleOf("title", "item"), color = { .0, .44, .87 }, gap = 2 },
			{ text = "Mace  |cffffffffTwo-Hand|r", style = ui.styleOf("subtitle", "item"), color = { .8, .8, .8 }, gap = 3 },
		},
		sections = {
			{
				kind = "rows",
				separator = { rule = { .4, .5, .7 } },
				rows = {
					{ left = "25.6 Damage per Second", right = "Speed 3.20" },
					{ left = "+10 Spirit" },
				},
				style = ui.styleOf("stats", "item"),
				color = { 1, 1, 1 },
			},
			{
				kind = "prose",
				separator = { divider = { .9, .75, .4 } },
				sentences = { "Use: Forged in Light." },
				style = ui.styleOf("effects", "item"),
				color = { .12, .95, .35 },
			},
			{
				kind = "custom",
				separator = { caption = "AUCTION HOUSE", style = ui.styleOf("caption", "item") },
				draw = function(panel, y)
					ui.drawDurabilityBar(panel, ui.pad(panel), y, 70, 6, 0.85, .25, .85, .35)
					return y + 14
				end,
			},
		},
		footer = {
			rows = { { left = "Classes: Paladin", right = "74s 43c" } },
			style = ui.styleOf("footer", "item"),
			color = { .82, .76, .66 },
		},
	}

	ui.defineTooltipType(Enum.TooltipDataType.Item, {
		read = function() return view end,
		render = function(panel, tooltip, model)
			ui.renderView(panel, tooltip, model)
		end,
	})

	local preview = ui.renderPreview(anchor, view, Enum.TooltipDataType.Item)
	assert(preview ~= nil, "renderPreview failed")
	assert(preview.backdropMode == "azeroth", "expected azeroth backdropMode, got " .. tostring(preview.backdropMode))
	assert(preview.texturesUsed >= 6, "expected pooled textures (rules/divider/durability bar), got " .. tostring(preview.texturesUsed))
	assert(preview.used >= 4, "expected pooled fontstrings")
	assert(preview.hits and #preview.hits >= 2, "expected interactive hits (badge + header styles)")

	-- hiddenTextAt / hiddenPool test
	local hText = ui.hiddenTextAt(preview, "Secret Flavor", ui.pad(preview), 120, 200, ui.styleOf("effects", "item"), { .7, .7, .7 })
	assert(hText > 0 and preview.hiddenUsed == 1 and #preview.hiddenPool == 1, "hiddenPool failed")
	ui.clearPool(preview)
	assert(preview.hiddenUsed == 0, "clearPool should reset hiddenUsed")

	-- Verify flat mode switch & dialogue fallback without NineSlice/DialogueAssets
	ns.Set("tooltips.backdropStyle", "flat")
	local flatTip = makeMockTooltip("ARFlatTip", { { left = "Flat" } })
	local panel = ui.getPanel(flatTip)
	ui.renderView(panel, flatTip, view)
	assert(panel.backdropMode == "flat", "expected flat backdropMode, got " .. tostring(panel.backdropMode))
	assert(ui.shownPanel(flatTip) == panel, "shownPanel failed")

	-- Verify pinPanel returns true when bounds exist
	panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 100, 400)
	panel.GetLeft = function() return 100 end
	panel.GetTop = function() return 400 end
	assert(ui.pinPanel(panel) == true, "pinPanel failed")

	-- Restore default backdropStyle
	ns.Set("tooltips.backdropStyle", "azeroth")
end

print("OK: tooltips_panel_check passed")
