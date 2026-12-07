-- Skins change the look, never which code a module runs: a module never compares the active
-- skin with a skin's name. Each skin declares its look in its own file (Theme.RegisterChrome's
-- `look`, read with Theme.ChromeLook) and the modules read it. The skin files themselves and
-- Polestar's own checks for its house skin ("polestar") are not module branches.
-- Run: luajit Tests/skin_branches_check.lua

local NAMES = { "classicwow", "marble", "terminal" }
local SKIN_FILE = "^addon/AzerothRoute/Theme/Skin[%w]*%.lua$"

local found = {}
local h = io.popen('find addon -name "*.lua" | sort')
local files = 0
for path in h:lines() do
	path = path:gsub("\\", "/")
	if not path:match(SKIN_FILE) then
		files = files + 1
		local f = assert(io.open(path, "rb"))
		local n = 0
		for line in f:lines() do
			n = n + 1
			local code = line:gsub("%-%-.*$", "")
			for _, name in ipairs(NAMES) do
				local q = '"' .. name .. '"'
				if code:find("[=~]=%s*" .. q) or code:find(q .. "%s*[=~]=") then
					found[#found + 1] = path .. ":" .. n .. ": " .. line:gsub("^%s+", "")
				end
			end
		end
		f:close()
	end
end
h:close()

assert(files > 100, "skin_branches_check: found only " .. files .. " Lua files; run it from the repository root")
if #found > 0 then
	for _, l in ipairs(found) do print("FAIL: module branches on a skin name: " .. l) end
	error(#found .. " module branch(es) on a skin name; move the value into the skin's look (Theme.ChromeLook)")
end
print("skin_branches_check: no module branches on a skin's name (" .. files .. " files)")
