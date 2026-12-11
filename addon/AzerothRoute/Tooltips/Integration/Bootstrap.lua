-- AzerothRoute Pretty Tooltips lifecycle bootstrap: registers Integration hooks, /ar tooltips, and SETTING_CHANGED sync.
local _, _ar = ...
local ns = _ar.TT
if not ns then return end

local started = false

function ns.start()
	if started then return end
	started = true
	if ns.migrateOptions then ns.migrateOptions() end
	if ns.ItemLite and ns.ItemLite.register then ns.ItemLite.register() end
	if ns.Hooks and ns.Hooks.install then ns.Hooks.install() end
	if ns.Details and ns.Details.register then ns.Details.register() end
	if ns.Cursor and ns.Cursor.register then ns.Cursor.register() end
	if ns.Hooks and ns.Hooks.setSuspended and not ns.option("enabled") then
		ns.Hooks.setSuspended(true)
	end
end

-- Slash command: /ar tooltips opens Options directly on the Tooltips page
if _ar.RegisterCommand then
	_ar.RegisterCommand("tooltips", function()
		_ar.Fire("SHOW_OPTIONS", "tooltips")
	end, (_ar.L and _ar.L["Open Tooltip Studio"]) or "Open Tooltip Studio")
end

-- Sync AzerothRoute settings changes (enabling/disabling or live styling)
if _ar.On then
	_ar.On("ADDON_LOADED", function(addon)
		if addon == "AzerothRoute" then ns.start() end
	end)
	_ar.On("PLAYER_LOGIN", function()
		ns.start()
	end)
	_ar.On("SETTING_CHANGED", function(path)
		if path == "tooltips.enabled" or path == "tooltips" then
			if ns.Hooks and ns.Hooks.setSuspended then
				ns.Hooks.setSuspended(not ns.option("enabled"))
			end
			ns.settingsVersion = (ns.settingsVersion or 0) + 1
		elseif type(path) == "string" and path:sub(1, 9) == "tooltips." then
			ns.settingsVersion = (ns.settingsVersion or 0) + 1
		end
	end)
end

-- Run immediately if DB already initialized (or deferred via ADDON_LOADED/PLAYER_LOGIN)
if _ar.DB and _ar.DB() then
	ns.start()
end
