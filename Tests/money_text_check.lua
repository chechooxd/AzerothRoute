-- Money as the game writes it (ns.MoneyText, Core/Init.lua): the amounts with the gold, silver and copper icons
-- (GetMoneyString), so every price in the addon looks like the game's; the coin letters only without it.
-- Run with luajit Tests/money_text_check.lua [generated addon directory].
local root = arg[1] or "addon"
local mock = require("Tests.mock_wow")
mock.player.locale = "enUS"

local function loadPack(name, namespace)
	local function loadManifest(path)
		local file = assert(io.open(path, "rb"))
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
	loadManifest(root .. "/" .. name .. "/" .. name .. ".toc")
end
local ns = {}
loadPack("AzerothRoute", ns)
mock:Fire("ADDON_LOADED", "AzerothRoute")
mock:Fire("PLAYER_LOGIN")
mock:Fire("PLAYER_ENTERING_WORLD", true, false)
mock:RunTimers(3)
local L = ns.L
local S = assert(ns.SellAdvice, "QoL/SellAdvice.lua must set ns.SellAdvice")

-- 1. Without the game's GetMoneyString: the coin letters, zero units left out.
_G.GetMoneyString = nil
assert(ns.MoneyText(12345) == "1g 23s 45c" and ns.MoneyText(500) == "5s" and ns.MoneyText(0) == "0c",
	"the coin letters without the game's: " .. ns.MoneyText(12345))

-- 2. With it: the game's text, the gold in thousands, the amount rounded down to a copper.
local seen
_G.GetMoneyString = function(c, thousands) seen = thousands return "<coins " .. c .. ">" end
assert(ns.MoneyText(12345.7) == "<coins 12345>", "the game's coins: " .. ns.MoneyText(12345.7))
assert(seen == true, "the gold in thousands, as the coin letters write it")
assert(ns.MoneyText(nil) == "<coins 0>", "no amount: none")

-- 3. The game's answering nothing, or failing: the coin letters.
_G.GetMoneyString = function() return "" end
assert(ns.MoneyText(500) == "5s", "an empty answer: the coin letters")
_G.GetMoneyString = function() error("boom") end
assert(ns.MoneyText(500) == "5s", "an error: the coin letters")
_G.GetMoneyString = nil

assert(#mock.errors == 0, table.concat(mock.errors, "\n"))
print("money text: checked")
print("OK")
os.exit(0)
