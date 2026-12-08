-- Auction prices on item tooltips (odd/tasks/auction-zygor.md, S5, S6): the lowest listing, the suggested price,
-- the 15-day trend and the price's status, and the data's age coloured (QoL/AuctionTooltip.lua). Zygor's Auction
-- Tools show them; reimplemented, none of its code copied. Loaded by tools/fork/patches.lua after its own list,
-- after sell_advice.lua (whose SellAdvice.lua line in QoL.xml it follows).
local root = debug.getinfo(1, "S").source:match("^@(.*)[/\\]tools[/\\]fork[/\\]auction_tooltip%.lua$") or "."
local function read(path)
    local file = assert(io.open(root .. "/tools/fork/files/" .. path, "rb"))
    local content = file:read("*a")
    file:close()
    return content
end
return {
    {
        file = "AzerothRoute/QoL/QoL.xml",
        find = '\t<Script file="SellAdvice.lua"/>\n',
        replace = '\t<Script file="SellAdvice.lua"/>\n\t<Script file="AuctionTooltip.lua"/>\n',
        why = "loads the auction prices on item tooltips",
    },
    {
        file = "AzerothRoute/QoL/AuctionTooltip.lua", create = true, replace = read("QoL/AuctionTooltip.lua"),
        why = "auction prices on item tooltips: lowest, suggested, trend, status and the data's age",
    },
}
