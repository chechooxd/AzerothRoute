-- Money as the game writes it, everywhere in the addon (odd/tasks/auction-zygor.md, L10): ns.MoneyText, which every
-- price on screen goes through, gives the game's GetMoneyString (the amounts with the gold, silver and copper icons,
-- the gold in thousands); Polestar's coin letters only where the client has none.
-- Loaded by tools/fork/patches.lua after its own list.
return {
    {
        file = "AzerothRoute/Core/Init.lua",
        find = [=[
-- An amount of copper as the guide window writes it: "1g 50s", "7s", "25c",
-- "214,748g 36s 47c" (parts that are zero left out; "0c" for none), in the
-- coins' symbols (ns.CoinSymbols), the gold in thousands.
function ns.MoneyText(copper)
	copper = math.floor(copper or 0)
]=],
        replace = [=[
-- An amount of copper as the game writes it: its GetMoneyString, the amounts
-- with the gold, silver and copper icons, the gold in thousands (AzerothRoute).
-- Else as the guide window writes it: "1g 50s", "7s", "25c",
-- "214,748g 36s 47c" (parts that are zero left out; "0c" for none), in the
-- coins' symbols (ns.CoinSymbols), the gold in thousands.
function ns.MoneyText(copper)
	copper = math.floor(copper or 0)
	if type(GetMoneyString) == "function" then
		local ok, text = pcall(GetMoneyString, copper, true)
		if ok and type(text) == "string" and text ~= "" then return text end
	end
]=],
        why = "money with the game's coin icons everywhere",
    },
}
