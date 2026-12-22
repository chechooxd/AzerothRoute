-- Interactive Tooltip Studio UI check: registration, 8-category/sample previews,
-- clickable hit overlays, per-part & global style persistence, and esES/esMX localization.
-- Run with: luajit Tests/tooltips_studio_ui_check.lua [addon directory]
package.path = "./?.lua;" .. package.path
local ROOT = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local function loadPack(name, namespace)
	local function loadManifest(path)
		local file = assert(io.open(path, "rb"), "missing manifest: " .. path)
		local content = file:read("*a")
		file:close()
		local directory = path:match("^(.*/)")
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
			local child = directory .. entry:gsub("\\", "/")
			if child:sub(-4) == ".lua" then
				assert(loadfile(child))(name, namespace)
			elseif child:sub(-4) == ".xml" then
				loadManifest(child)
			end
		end
	end
	loadManifest(ROOT .. "/" .. name .. "/" .. name .. ".toc")
end

local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
loadPack("AzerothRoute_Options", {})

local O = assert(ns.UI and ns.UI.Options, "ns.UI.Options missing")
local TS = assert(ns.UI and ns.UI.TooltipStudio, "TooltipStudio missing")
local Samples = assert(ns.UI and ns.UI.TooltipSamples, "TooltipSamples missing")
local TT = assert(ns.TT, "ns.TT missing")

-- 1. Verify Options registration under group = "interface", key = "tooltips", ordered after aurastudio (order 40 > 39)
assert(O.GroupOf("tooltips") == "interface", "tooltips must be in group 'interface'")
local foundPage, tooltipsIdx, auraIdx
for idx, p in ipairs(O.Pages()) do
	if p.key == "aurastudio" then auraIdx = idx end
	if p.key == "tooltips" then foundPage = p; tooltipsIdx = idx end
end
assert(foundPage, "tooltips options page not registered")
assert(foundPage.group == "interface", "expected group 'interface', got " .. tostring(foundPage.group))
if auraIdx then
	assert(tooltipsIdx > auraIdx, "expected tooltips after aurastudio in page order")
end

local foundEnabledCtrl = false
for _, c in ipairs(O.AllControls()) do
	if c.key == "tooltips.enabled" and c.page and c.page.key == "tooltips" then
		foundEnabledCtrl = true
		break
	end
end
assert(foundEnabledCtrl, "tooltips.enabled toggle control not registered on tooltips page")

-- 2. Build the view and render initial preview + hits
local host = CreateFrame("Frame", nil, UIParent)
host:SetSize(820, 900)
host:Show()
local view = CreateFrame("Frame", nil, host)
view:SetSize(820, 900)
view:Show()
TS.Build(view)
local h = TS.Relayout()
assert(type(h) == "number" and h > 200, "expected built view height > 200, got " .. tostring(h))
assert(view.PreviewPanel and type(view.PreviewPanel.hits) == "table" and #view.PreviewPanel.hits > 0,
	"initial Auction & Gear preview produced no hit regions")

-- 3. Switch across all 8 categories and every sub-sample
for _, cat in ipairs(Samples.categories) do
	TS.SelectCategory(cat.key)
	for sIdx = 1, #cat.samples do
		TS.SelectSample(sIdx)
		local panel = view.PreviewPanel
		assert(panel and type(panel.hits) == "table" and #panel.hits > 0,
			string.format("sample %s#%d produced no hits", cat.key, sIdx))
	end
end

-- Explicitly check Unit Pet & Minion and Item Auction & Gear previews
TS.SelectCategory("unit")
TS.SelectSample(1) -- Pet
assert(Samples.byKey.unit.samples[1].key == "pet", "unit sample 1 must be Pet")
assert(view.PreviewPanel and #view.PreviewPanel.hits > 0, "Pet sample produced no hits")
TS.SelectSample(2) -- Minion
assert(Samples.byKey.unit.samples[2].key == "minion", "unit sample 2 must be Minion")
assert(view.PreviewPanel and #view.PreviewPanel.hits > 0, "Minion sample produced no hits")

TS.SelectCategory("item")
TS.SelectSample(1) -- Auction & Gear
assert(Samples.byKey.item.samples[1].key == "auction_gear", "item sample 1 must be Auction & Gear")
local hasAuctionHit = false
for _, hit in ipairs(view.PreviewPanel.hits) do
	if hit.key == "arAuction" or hit.key == "arGear" then hasAuctionHit = true break end
end
assert(hasAuctionHit, "Auction & Gear preview must expose clickable arAuction/arGear hits")

-- 4. Clickable hit-testing overlay
local targetBtn
for _, btn in ipairs(view.HitButtons) do
	if btn:IsShown() and btn._partKey and btn._partKey ~= "title" then
		targetBtn = btn
		break
	end
end
assert(targetBtn, "no secondary clickable HitButton found in preview overlay")
TS.SelectTab("style")
targetBtn:GetScript("OnClick")(targetBtn)
assert(TS.State().selectedPart == targetBtn._partKey, "clicking HitButton did not select " .. tostring(targetBtn._partKey))
assert(TS.State().inspectorTab == "part", "clicking HitButton did not focus 'part' inspector tab")

-- 5. All 4 inspector tabs relayout cleanly
for _, tabKey in ipairs({ "part", "style", "azeroth", "behavior", "part" }) do
	TS.SelectTab(tabKey)
	local tabH = TS.Relayout()
	assert(type(tabH) == "number" and tabH > 200, "tab " .. tabKey .. " returned invalid height")
end

-- 6. Persistence via Studio / Settings API
TT.setOption("backdropStyle", "dialogue")
assert(ns.Get("tooltips.backdropStyle") == "dialogue", "backdropStyle did not persist 'dialogue'")
TT.setOption("backdropStyle", "azeroth")
assert(ns.Get("tooltips.backdropStyle") == "azeroth", "backdropStyle did not persist 'azeroth'")

TT.setOption("durabilityStyle", "icon")
assert(ns.Get("tooltips.durabilityStyle") == "icon", "durabilityStyle did not persist 'icon'")
TT.setOption("durabilityStyle", "bar")
assert(ns.Get("tooltips.durabilityStyle") == "bar", "durabilityStyle did not persist 'bar'")

TT.setOption("arAuctionSection", false)
assert(ns.Get("tooltips.arAuctionSection") == false, "arAuctionSection toggle failed")
TT.setOption("arAuctionSection", true)
assert(ns.Get("tooltips.arAuctionSection") == true, "arAuctionSection restore failed")

TT.setOption("arPetSection", false)
assert(ns.Get("tooltips.arPetSection") == false, "arPetSection toggle failed")
TT.setOption("arPetSection", true)
assert(ns.Get("tooltips.arPetSection") == true, "arPetSection restore failed")

-- Master EnableBtn toggle
local prevEnabled = TT.option("enabled")
view.EnableBtn:GetScript("OnClick")(view.EnableBtn)
assert(ns.Get("tooltips.enabled") == (not prevEnabled), "EnableBtn did not toggle tooltips.enabled")
view.EnableBtn:GetScript("OnClick")(view.EnableBtn)
assert(ns.Get("tooltips.enabled") == prevEnabled, "EnableBtn did not restore tooltips.enabled")

-- Per-part edit + ResetPartBtn
TS.SelectPart("title")
TT.setElementSetting("title", "size", 24)
TT.setElementSetting("title", "color", { 1, 0.5, 0.2 })
assert(TT.elementSetting("title", "size") == 24, "element size edit did not persist")
view.ResetPartBtn:GetScript("OnClick")(view.ResetPartBtn)
view.ResetPartBtn:GetScript("OnClick")(view.ResetPartBtn) -- the second click confirms
assert(TT.elementSetting("title", "size") == nil, "ResetPartBtn did not clear custom part size")

-- Live ID lookup graceful handling on empty / invalid query
TS.LookupID("not_a_number")
assert(type(TS.State().liveStatus) == "string" and TS.State().liveStatus ~= "", "invalid LookupID should set liveStatus")
TS.LookupID("")
assert(TS.State().liveModel == nil and TS.State().liveStatus == nil, "empty LookupID should clear liveModel")

-- 7. Spanish localization check (esES & esMX)
local realGetLocale = _G.GetLocale
for _, locCode in ipairs({ "esES", "esMX" }) do
	_G.GetLocale = function() return locCode end
	local locNs = { L = setmetatable({}, { __index = function(_, k) return k end }) }
	assert(loadfile(ROOT .. "/AzerothRoute/Core/Identity.lua"))("AzerothRoute", locNs)
	for _, key in ipairs({
		"Open Tooltip Studio",
		"Enable Pretty Tooltips",
		"Click any part of the preview to restyle it.",
		"Auction & Gear",
		"Backdrop style",
		"AzerothRoute Theme",
		"Durability style",
		"Visual Bar",
		"Auction House prices section",
		"Dedicated Pet & Minion layout",
	}) do
		assert(locNs.L[key] ~= key, locCode .. " translation missing: " .. key)
	end
end
_G.GetLocale = realGetLocale

print("OK: tooltips_studio_ui_check passed")
os.exit(0)
