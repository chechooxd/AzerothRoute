-- The settings window's switch for the auction prices on item tooltips (odd/tasks/auction-zygor.md, S5, S10):
-- qol.auctionTooltip (QoL/AuctionTooltip.lua, tools/fork/auction_tooltip.lua) beside the auction-house buys.
-- Loaded by tools/fork/patches.lua after its own list, after auction_tooltip.lua.
return {
    {
        file = "AzerothRoute_Options/QoL/Options.lua",
        find = '\t\tsearch = "auction house, ah, auctioneer, buy, materials, shopping list, quest items, reagents" },\n',
        replace = '\t\tsearch = "auction house, ah, auctioneer, buy, materials, shopping list, quest items, reagents" },\n'
            .. '\t-- QoL/AuctionTooltip.lua: auction prices on item tooltips (odd/tasks/auction-zygor.md, S5).\n'
            .. '\t{ kind = "toggle", key = "qol.auctionTooltip", label = L["Auction prices on tooltips"],\n'
            .. '\t\thelp = L["Shows the lowest listing, the suggested price, the 15-day low, typical and high prices with the price\'s status, and how old the data is on item tooltips."],\n'
            .. '\t\tsearch = "auction house, ah, auction prices, tooltip, item tooltip, market value, price history, trend, price status" },\n',
        why = "a settings switch for the auction prices on item tooltips, beside the auction-house buys",
    },
}
