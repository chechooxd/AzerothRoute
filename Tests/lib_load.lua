-- Loads the AzerothRoute addon under the mock and logs in: dofile("Tests/lib_load.lua")(mock) -> ns
return function(mock)
	local ns = {}
	local function manifest(path)
		local file = assert(io.open(path, "rb"))
		local content = file:read("*a")
		file:close()
		local dir = path:match("^(.*/)")
		local function entry(e)
			local child = dir .. e:gsub("\\", "/")
			if child:sub(-4) == ".lua" then assert(loadfile(child))("AzerothRoute", ns) elseif child:sub(-4) == ".xml" then manifest(child) end
		end
		if path:sub(-4) == ".toc" then
			for list in content:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
				for v in list:gmatch("[%w_]+") do mock.saved[v] = true end
			end
			for line in content:gmatch("[^\r\n]+") do
				if not line:match("^%s*#") and line:match("%S") then entry(line:match("^%s*(%S.-)%s*$")) end
			end
		else
			for tag, e in content:gmatch('<(%a+) file="([^"]+)"') do
				if tag == "Script" or tag == "Include" then entry(e) end
			end
		end
	end
	manifest("addon/AzerothRoute/AzerothRoute.toc")
	mock:Fire("ADDON_LOADED", "AzerothRoute")
	mock:Fire("PLAYER_LOGIN")
	mock:Fire("PLAYER_ENTERING_WORLD", true, false)
	mock:RunTimers(3)
	return ns
end
