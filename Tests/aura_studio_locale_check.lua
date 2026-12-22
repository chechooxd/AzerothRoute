-- Verifies that Aura Studio shows no English copy on a Spanish client (classes, specs, kit groups, aura names,
-- trigger/display labels, pills), that a renamed kit group keeps the user's name, that saved data
-- stays in English, and that its panels carry no pale wash over the theme's panel colour.
local root = "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "esES"
mock.player.class = "PALADIN"
_G.InCombatLockdown = function() return false end
_G.UnitAffectingCombat = function() return false end
_G.UnitClass = function() return "Paladín", "PALADIN", 2 end
-- The client names spells in its own language; the mark shows a name came from it.
local CLIENT = { [1311606] = "Choque Sagrado", [20554] = "Rabiar", [7384] = "Abrumar" }
_G.C_Spell = _G.C_Spell or {}
_G.C_Spell.GetSpellName = function(id) return CLIENT[id] or ("ES#" .. id) end

do
	local origCreateFrame = CreateFrame
	CreateFrame = function(...)
		local f = origCreateFrame(...)
		f.SetWidth = function(s, w) s._w = w end
		f.GetWidth = function(s) return s._w or 100 end
		f.SetHeight = function(s, h) s._h = h end
		f.GetHeight = function(s) return s._h or 20 end
		f.SetSize = function(s, w, h) s._w = w; s._h = h end
		f.GetSize = function(s) return s._w or 100, s._h or 20 end
		local origTex = f.CreateTexture
		f.CreateTexture = function(self, ...)
			local t = origTex(self, ...)
			self._textures = self._textures or {}
			self._textures[#self._textures + 1] = t
			local tint, alpha = t.SetVertexColor, t.SetAlpha
			t.SetVertexColor = function(s, ...) s._tinted = true; return tint(s, ...) end
			t.SetAlpha = function(s, a) s._alpha = a; return alpha(s, a) end
			return t
		end
		return f
	end
end
_G.UIParent.GetWidth = function() return 1920 end
_G.UIParent.GetHeight = function() return 1080 end

local function loadPack(name, namespace)
	local function loadManifest(path)
		local f = assert(io.open(path, "rb")); local c = f:read("*a"); f:close()
		local dir = path:match("^(.*/)")
		local entries = {}
		if path:sub(-4) == ".toc" then
			for list in c:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for v in list:gmatch("[%w_]+") do mock.saved[v] = true end
			end
			for line in c:gmatch("[^\r\n]+") do
				local e = not line:match("^%s*#") and line:match("^%s*(%S.-)%s*$")
				if e then entries[#entries + 1] = e end
			end
		else
			for tag, e in c:gmatch('<(%a+) file="([^"]+)"') do
				if tag == "Script" or tag == "Include" then entries[#entries + 1] = e end
			end
		end
		for _, e in ipairs(entries) do
			local p = dir .. e:gsub("\\", "/")
			if p:sub(-4) == ".lua" then assert(loadfile(p))(name, namespace)
			elseif p:sub(-4) == ".xml" then loadManifest(p) end
		end
	end
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end

local ns = {}
loadPack("AzerothRoute", ns)
loadPack("AzerothRoute_esES", {})
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
ns.UI.LoadOptions = function() return true end
loadPack("AzerothRoute_Options", {})
ns.RunCommand("auras")
local AE = assert(ns.AuraEngine)
local AS = assert(ns.UI.AuraStudio)
local v = assert(AS.view)

-- Every fixed string of the page has a Spanish translation of its own or in the language pack.
do
	local f = assert(io.open(root .. "/AzerothRoute_Options/UI/Looks/AuraStudio.lua", "rb"))
	local src = f:read("*a"); f:close()
	local missing, seen = {}, {}
	for fn, key in src:gmatch('%f[%w](LA?)[%[%(]"(.-)"[%]%)]') do
		if not seen[fn .. key] then
			seen[fn .. key] = true
			local own = fn == "LA" and ns.AuraStudioText.STRINGS.esES[key]
			if not own and not rawget(ns.L, key) then missing[#missing + 1] = fn .. ":" .. key end
		end
	end
	assert(#missing == 0, "untranslated in Spanish: " .. table.concat(missing, " | "))
end

local function text(b) return b.Label and b.Label:GetText() or b.Text and b.Text:GetText() or b.psText and b.psText:GetText() or b:GetText() end
local function eq(got, want, what) assert(got == want, ("%s: expected %q, got %q"):format(what, want, tostring(got))) end

eq(text(v.PreviewBtn), "Vista previa", "preview button")
v.BrowserBtn:Click("LeftButton")
v.ClassBtns.PALADIN:Click("LeftButton")
eq(text(v.ClassBtns.WARRIOR), "Guerrero", "class pill")
eq(text(v.CatBtns.spec1), "Sagrado", "spec pill")
v.ClassBtns.HUNTER:Click("LeftButton")
eq(text(v.CatBtns.spec1), "Dominio de bestias", "two-word spec pill")
eq(text(v.UnitBtns.focus), "Foco", "unit pill")
eq(text(v.DispelBtns.Magic), "Magia", "dispel pill")
eq(text(v.OverlayPosBtns.SIDES), "Lados", "overlay position pill")
eq(text(v.SoundKitBtns.raidwarning), "Aviso de banda", "sound pill")
eq(v.TemplateRows[1].Meta:GetText():find("buff", 1, true), nil, "template row meta")

-- Kit groups: Spanish on screen, English in the saved data.
AE.LoadClassKit("PALADIN")
AS.Select(AS.SelectedID())
local function headers()
	local out = {}
	for _, h in ipairs(v.TreeHeaderBtns) do if h:IsShown() then out[h._groupID] = h.Text:GetText() end end
	return out
end
local h = headers()
assert(h.grp_kit_paladin:find("Kit de Paladín", 1, true), "kit header: " .. h.grp_kit_paladin)
assert(h.grp_kit_paladin_buffs:find("Beneficios", 1, true), "kit group: " .. h.grp_kit_paladin_buffs)
eq(AE.GetGroup("grp_kit_paladin_buffs").name, "Active Buffs", "saved group name")
local rows = 0
for _, r in ipairs(v.TreeRows) do
	if r:IsShown() then
		rows = rows + 1
		local m = r.Meta:GetText()
		assert(not m:find("icon ", 1, true) and not m:find("cooldown", 1, true) and not m:find("buff", 1, true), "row meta: " .. m)
	end
end
assert(rows > 0, "the tree must show rows")
-- Aura names: spells from the client, the kits' own labels from AuraStudioText, the user's untouched.
local Kits = ns.AuraClassKits
eq(Kits.AuraLabel("Holy Shock", "1311606"), "Choque Sagrado", "spell by id")
eq(Kits.AuraLabel("Berserking", "20554"), "Rabiar", "racial outside the catalogue")
eq(Kits.AuraLabel("Overpower Ready", "7384"), "Abrumar: listo", "ready alert")
eq(Kits.AuraLabel("Paladin Procs", "437063; 20128"), "Procs: Paladín", "class procs")
eq(Kits.AuraLabel("Global Cooldown", "29515"), "Reutilización global", "kit label")
eq(Kits.AuraLabel("Mi aura", "1311606"), "Mi aura", "user name")
eq(Kits.AuraLabel("Holy Shock (Copia)", "1311606"), "Holy Shock (Copia)", "user copy")
do
	local left = {}
	for name, query in pairs(Kits.DefaultNames()) do
		if Kits.AuraLabel(name, query) == name then left[#left + 1] = name .. " [" .. query .. "]" end
	end
	table.sort(left)
	assert(#left == 0, "aura names left in English: " .. table.concat(left, " | "))
end
local shock
for _, r in ipairs(v.TreeRows) do if r:IsShown() and r.Name:GetText() == "Choque Sagrado" then shock = r._itemID end end
assert(shock, "the tree must show the client's spell name")
eq(AE.GetItem(shock).name, "Holy Shock", "saved aura name")

local g = AE.GetGroup("grp_kit_paladin_buffs"); g.name = "Mis cosas"; AE.SaveGroup(g); AS.Select(AS.SelectedID())
assert(headers().grp_kit_paladin_buffs:find("Mis cosas", 1, true), "a renamed kit group keeps the user's name")

-- Panels: only the themed background, no untinted translucent layer on top.
for _, p in ipairs({ v.LeftPanel, v.RightPanel, v.TemplateBrowser, v.SharePanel, v.PreviewBox }) do
	for _, t in ipairs(p._textures or {}) do
		assert(t._tinted or not t._alpha or t._alpha == 0, "panel must not lay a pale wash over its background")
	end
end

assert(#mock.errors == 0, "unexpected errors: " .. table.concat(mock.errors, " | "))
print("aura_studio_locale_check: Spanish classes, specs, kit groups, labels and unwashed panels passed")
