-- The Chat page dims what does nothing while its master switch is off and says which switch to turn
-- on; the Tooltips page speaks the client's language in its part names, notes and auction sample.
package.path = "./?.lua;" .. package.path
local root = arg and arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "esES"

local function loadPack(name, namespace)
	local function loadManifest(path)
		local f = assert(io.open(path, "rb")); local c = f:read("*a"); f:close()
		local dir, entries = path:match("^(.*/)"), {}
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
-- The specs, as the pages register them.
local specs, register = {}, ns.RegisterOptions
ns.RegisterOptions = function(spec, ...)
	specs[#specs + 1] = spec
	return register(spec, ...)
end
loadPack("AzerothRoute_Options", {})

-- Chat ----------------------------------------------------------------------
local seen = 0
for _, on in ipairs({ false, true }) do
	ns.Set("chat.enabled", on)
	for _, spec in ipairs(specs) do
		for _, c in ipairs(spec.key == "chat" and spec.controls or {}) do
			if c.key ~= "chat.enabled" then
				seen = seen + 1
				assert(c.disabled, c.key .. " depends on the chat's switch")
				assert(c.disabled() == not on, c.key .. " is off exactly while the chat's switch is")
				local why = ns.UI.Options.WhyOff(c)
				if on then assert(why == nil)
				else assert(why and why:find(ns.L["Style chat window"], 1, true), c.key .. " says what to turn on") end
			end
		end
	end
end
assert(seen == 14, "every chat setting but the switch is checked, got " .. seen)

-- Tooltips ------------------------------------------------------------------
ns.RunCommand("tooltips")
local TS = assert(ns.UI.TooltipStudio)
local v = assert(TS.view)
TS.SelectCategory("item")
TS.SelectPart("title")
v.Refresh()
assert(v.HintText:GetText():find("Nombre del objeto", 1, true), "the part's name is translated: " .. v.HintText:GetText())
assert(v.PartRows.PartNote:GetText() == "Color de calidad, salvo que se elija otro.", tostring(v.PartRows.PartNote:GetText()))
local model = ns.UI.TooltipSamples.byKey.item.samples[1].build()
for _, r in ipairs(model.arAuction) do
	assert(r.left ~= "Min Buyout" and r.left ~= "Market Value (14d)", "the auction sample shows the real rows: " .. r.left)
end
assert(v.EnableBtn.Track, "the page's on/off is a switch, not one more tab")

assert(#mock.errors == 0, table.concat(mock.errors, " | "))
print("looks_clarity_check: Chat dependents dimmed with a reason, Tooltips page in the client's language")
