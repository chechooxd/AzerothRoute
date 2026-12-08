-- Sell advice at the auction house: which items in the bags are worth more at auction than at a merchant
-- (QoL/SellAdvice.lua), in a window beside the Auction House (UI/SellAdvice.lua). Loaded by
-- tools/fork/patches.lua after its own list.
local root = debug.getinfo(1, "S").source:match("^@(.*)[/\\]tools[/\\]fork[/\\]sell_advice%.lua$") or "."
local function read(path)
    local file = assert(io.open(root .. "/tools/fork/files/" .. path, "rb"))
    local content = file:read("*a")
    file:close()
    return content
end
return {
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = "local keyWait -- an item whose auction key the client is still loading\n",
        replace = [=[
local keyWait -- an item whose auction key the client is still loading
-- AzerothRoute: items whose listings are kept from any search while the Auction House is open (QoL/SellAdvice.lua's
-- Price my bags), as a tracked material's are.
local watched = {}
function Materials.Watch(item)
	if type(item) == "number" then watched[item] = true end
end
]=],
        why = "sell advice records the listings of the bag items it searches",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = [=[
	if type(item) ~= "number" or not AH or not (searching[item] or Materials.Tracked()[item]) then return end
	local rows = {}
]=],
        replace = [=[
	if type(item) ~= "number" or not AH or not (searching[item] or watched[item] or Materials.Tracked()[item]) then return end
	local rows = {}
]=],
        why = "a watched stackable's listings are recorded",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = [=[
	if type(item) ~= "number" or not AH or not (searching[item] or Materials.Tracked()[item]) then return end
	searching[item] = nil
]=],
        replace = [=[
	if type(item) ~= "number" or not AH or not (searching[item] or watched[item] or Materials.Tracked()[item]) then return end
	searching[item] = nil
]=],
        why = "a watched item's listings are recorded",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = "\tsearching, keyWait = {}, nil\n",
        replace = "\tsearching, keyWait, watched = {}, nil, {}\n",
        why = "the watched items are forgotten when the Auction House closes",
    },
    {
        file = "AzerothRoute/QoL/QoL.xml",
        find = '\t<Script file="Restock.lua"/>\n',
        replace = '\t<Script file="Restock.lua"/>\n\t<Script file="SellAdvice.lua"/>\n',
        why = "loads the sell advice",
    },
    {
        file = "AzerothRoute/QoL/SellAdvice.lua", create = true, replace = read("QoL/SellAdvice.lua"),
        why = "which bag items are worth more at auction than at a merchant",
    },
    {
        file = "AzerothRoute/UI/UI.xml",
        find = '\t<Script file="AuctionBuys.lua"/>\n',
        replace = '\t<Script file="AuctionBuys.lua"/>\n\t<Script file="SellAdvice.lua"/>\n',
        why = "loads the sell advice window",
    },
    {
        file = "AzerothRoute/UI/SellAdvice.lua", create = true, replace = read("UI/SellAdvice.lua"),
        why = "the sell advice window beside the Auction House",
    },
}
