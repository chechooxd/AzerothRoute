-- The full Auction House scan (Core/AuctionScan.lua): one ReplicateItems query prices every item, kept as a 15-day
-- price history per auction house with its trend and price status; Materials.Price takes the freshest of the scan,
-- the searches and Auctionator (odd/tasks/auction-zygor.md, T1). Loaded by tools/fork/patches.lua after its own list.
local root = debug.getinfo(1, "S").source:match("^@(.*)[/\\]tools[/\\]fork[/\\]auction_scan%.lua$") or "."
local function read(path)
    local file = assert(io.open(root .. "/tools/fork/files/" .. path, "rb"))
    local content = file:read("*a")
    file:close()
    return content
end
return {
    {
        file = "AzerothRoute/Core/AuctionScan.lua", create = true, replace = read("Core/AuctionScan.lua"),
        why = "the full Auction House scan and its 15-day price history",
    },
    {
        file = "AzerothRoute/Core/Core.xml",
        find = '\t<Script file="Materials.lua"/>\n',
        replace = '\t<Script file="Materials.lua"/>\n\t<Script file="AuctionScan.lua"/>\n',
        why = "loads the full Auction House scan",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = "--   Materials.Price(item, count) -> copper | nil, info { each, age, source = \"search\" | \"auctionator\", short }\n",
        replace = "--   Materials.Price(item, count) -> copper | nil, info { each, age, source = \"search\" | \"scan\" | \"auctionator\", short }\n--   Materials.House() -> the auction house's key (realm and faction) prices are kept under\n",
        why = "documents the scan as a price source and Materials.House",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = [=[
-- listings, so a count is priced for that many, kept per auction house (realm and faction) for PRICE_DAYS; else
-- Auctionator's when it is installed (its public API). Shown with their age; they decide nothing.
]=],
        replace = [=[
-- listings, so a count is priced for that many, kept per auction house (realm and faction) for PRICE_DAYS; the
-- latest full scan's lowest unit buyout (Core/AuctionScan.lua); Auctionator's when it is installed (its public API).
-- The freshest wins (Auctionator's age is in whole days: it wins only on a fresher day; a tie goes to the search,
-- then the scan). Shown with their age; they decide nothing.
]=],
        why = "documents which price source wins",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = [=[
local function house()
	local info = Compat.GetPlayerInfo()
	return (info.realm or "?") .. "-" .. (info.faction or "?")
end
]=],
        replace = [=[
local function house()
	local info = Compat.GetPlayerInfo()
	return (info.realm or "?") .. "-" .. (info.faction or "?")
end
Materials.House = house
]=],
        why = "the scan keeps its history under the same auction house key as the searches",
    },
    {
        file = "AzerothRoute/Core/Materials.lua",
        find = [=[
	local now = Compat.Now()
	if type(rec) == "table" and type(rec.rows) == "table" and rec.rows[1] and now - (rec.t or 0) <= PRICE_DAYS * 86400 then
		local total, left = 0, count
		for _, r in ipairs(rec.rows) do
			local take = min(left, r.q)
			total, left = total + take * r.p, left - take
			if left <= 0 then break end
		end
		return total, { each = rec.rows[1].p, age = now - rec.t, source = "search", short = left > 0 and left or nil }
	end
	local each, days = auctionator(item)
	if each then return each * count, { each = each, age = days and days * 86400 or nil, source = "auctionator" } end
	return nil
end
]=],
        replace = [=[
	local now = Compat.Now()
	local best, info
	if type(rec) == "table" and type(rec.rows) == "table" and rec.rows[1] and now - (rec.t or 0) <= PRICE_DAYS * 86400 then
		local total, left = 0, count
		for _, r in ipairs(rec.rows) do
			local take = min(left, r.q)
			total, left = total + take * r.p, left - take
			if left <= 0 then break end
		end
		best, info = total, { each = rec.rows[1].p, age = now - rec.t, source = "search", short = left > 0 and left or nil }
	end
	local S = ns.AuctionScan
	local scan, scanAge
	if S and S.Latest then scan, scanAge = S.Latest(item) end
	if type(scan) == "table" and type(scan.min) == "number" and (not info or scanAge < info.age) then
		best, info = scan.min * count, { each = scan.min, age = scanAge, source = "scan" }
	end
	local each, days = auctionator(item)
	if each and (not info or (days and days < math.floor(info.age / 86400))) then
		return each * count, { each = each, age = days and days * 86400 or nil, source = "auctionator" }
	end
	return best, info
end
]=],
        why = "Materials.Price takes the freshest of the search, the full scan and Auctionator",
    },
}
