-- Fork drift check: addon/ must stay what tools/fork_polestar.lua regenerates, so an edit made
-- straight in addon/ is not lost on the next Polestar update.
--
--   luajit Tests/fork_patches_check.lua                         every patch's result is in addon/
--   luajit Tests/fork_patches_check.lua <Polestar addons dir>   also regenerates addon/ and compares
--
-- The quick check catches a patch whose text no longer matches addon/ (an edit over patched code).
-- Only the full check catches an edit with no patch at all; run it before a release or a Polestar update.
local POLESTAR = arg[1]

local function read(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return (s:gsub("\r\n", "\n"))
end

local version = assert(read("VERSION"), "run from the repository root"):match("%d+%.%d+%.%d+")
local patches = dofile("tools/fork/patches.lua")
local stale = {}
for i, p in ipairs(patches) do
	local s = read("addon/" .. p.file)
	local want = p.replace:gsub("@VERSION@", version):gsub("\r\n", "\n")
	if not s then
		stale[#stale + 1] = string.format("#%d %s: file missing (%s)", i, p.file, p.why or "")
	elseif not s:find(want, 1, true) then
		stale[#stale + 1] = string.format("#%d %s: replace text not in addon/ (%s)", i, p.file, p.why or "")
	end
end
assert(#stale == 0, "patches out of step with addon/:\n" .. table.concat(stale, "\n"))

if POLESTAR then
	local tmp = (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/")
	local out = string.format("%s/azerothroute_fork_check_%d", tmp, os.time())
	local cmd = string.format('luajit tools/fork_polestar.lua "%s" "%s"', POLESTAR, out)
	local h = io.popen(cmd .. " 2>&1")
	local log = h:read("*a")
	h:close()
	assert(log:find(" 0 missed;", 1, true), "fork_polestar.lua reported missed patches:\n" .. log)
	local function files(dir)
		local list = {}
		-- No cd: on Windows cmd.exe's cd does not change drives.
		local p = io.popen('find "' .. dir .. '" -type f | sort')
		for line in p:lines() do list[#list + 1] = line:sub(#dir + 2) end
		p:close()
		return list
	end
	local drift = {}
	local made, seen = files(out), {}
	for _, rel in ipairs(made) do
		seen[rel] = true
		if read(out .. "/" .. rel) ~= read("addon/" .. rel) then drift[#drift + 1] = "differs: " .. rel end
	end
	for _, rel in ipairs(files("addon")) do
		if not seen[rel] then drift[#drift + 1] = "not generated: " .. rel end
	end
	os.execute('rm -rf "' .. out .. '"')
	assert(#drift == 0, "addon/ drifted from the fork tooling:\n" .. table.concat(drift, "\n"))
	print(string.format("fork patches: %d patches in addon/, %d regenerated files identical", #patches, #made))
else
	print(string.format("fork patches: %d patches in addon/ (pass the Polestar addons dir for the full check)", #patches))
end
