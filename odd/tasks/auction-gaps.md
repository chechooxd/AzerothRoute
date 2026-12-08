# Auction house: the gaps left against Zygor

Objective: the five small gaps left after odd/tasks/auction-zygor.md (Zygor's behavior reimplemented, never its code;
reference copy in .scratch/zygor-auction, git-ignored). Branch: feat/auction-gaps. Delivery: local commits, merge into
master on the user's word, merged branches deleted (user: "borralas tu cada que pasen a master"). Runner: luajit
Tests/*_check.lua (C:/Users/sergi/AppData/Local/Programs/LuaJIT/bin/luajit.exe); full fork check:
PATH="/c/Users/sergi/AppData/Local/Programs/LuaJIT/bin:$PATH" luajit Tests/fork_patches_check.lua "F:/addons/Polestar-0.4.1.1".

## Specs

- S1. "Precio cuando no hay ofertas": "Si nadie vende el objeto pero hay historial, sugiere el precio alto ×1,2. Ahora
  mismo el objeto se queda «Sin precio»." An item with no listing seen but a 15-day trend gets a suggested price of
  trend.hi × 1.2 (source "trend"), is judged against the merchant with it, and says it has no competition.
- S2. "Lista de compra: pasar al siguiente": "Al completar un objeto, selecciona solo el siguiente y lanza su búsqueda.
  Ahora la cantidad baja, pero no avanza."
- S3. "Estado del precio en la lista de compra": "Cada fila dice si comprar ahora conviene, con el color pensado para
  quien compra." (cheap = good to buy, expensive = bad, from AuctionScan.Status.)
- S4. "Fiabilidad del historial": "Según los días guardados: sin datos (0), baja (menos de 5), media (menos de 10) o
  buena. Avisa de cuándo fiarse del estado del precio."
- S5. "Actualizar las otras ventanas tras un escaneo": "Al terminar el escaneo completo solo se avisa al panel. La
  ventana de materiales y la lista de compra no se actualizan hasta su siguiente evento."
- S6. Conventions: strings in English with the 8 locales of Core/Identity.lua (each unit its own locale block);
  Polestar files changed only through tools/fork/<feature>.lua patches; AzerothRoute-owned files with identical
  copies in tools/fork/files/; README fork section; full fork check identical.

## Tasks

- T1 (S1, S4, S6) worker A, worktree gaps-price: AuctionScan quality, SellAdvice empty-market price, tooltip. Commit: 9beb692
- T2 (S2, S3, S5, S6) worker B, worktree gaps-buy: buy list next item and status, refresh after a scan. Commit: 28ff575
- T3 parent: merge, suite, fork check, merge to master on the user's word. Commit: be3e6b3

## Log

- L1 (user): "de la ultima revision que hicimos donde comparamos funcionalidades entre zygor y AzerothRoute que nos
  falta implementar para ir mejorando ?" — answer: items 1-5 (the S above) recommended first. User: "dale con ello".
- L-T1 (worker A, worktree gaps-price; S1, S4, S6). Decision (parent, on the worker's query): Trend exists exactly
  when AuctionScan.Latest does and Materials.Price falls back to Latest's scan.min, so "no listing" alone never
  happens; an empty market is also a price whose source is "scan" from a record older than AuctionScan.LastScan()
  (the newest full scan did not see the item). A fresher search's listing wins; Auctionator stays as it is;
  Materials.lua untouched. Shipped: SellAdvice.Suggest(item) -> floor(trend.hi * SellAdvice.OVERPRICE (1.2)), nil,
  "trend", nil in an empty market; Items() entries carry each = that price, source "trend", age nil,
  noCompetition = true, judged auction/vendor against the merchant; Price my bags still searches them.
  AuctionScan.Quality(item) -> "none" | "low" (< 5 days) | "fair" (< 10) | "good". Tooltip: empty market ->
  "Suggested: <price> | No competition | Low / Typical / High | History: ..." (no Auction, status or age lines);
  "History: 1 day (low)" / "History: N days (low|fair|good)" after the status, low yellow, fair white, good green.
  New locale block AUCTION_GAPS_PRICE_LOCALES (8 locales) with its own loader; fork copies identical; README
  sell_advice / auction_tooltip wording. RED: sell_advice_check.lua:244 "the last scan did not see it: the high x
  1.2, 795 800 scan 86400"; auction_scan_check.lua:293 "attempt to call field 'Quality' (a nil value)";
  auction_tooltip_check.lua:122 (no History line). GREEN: the three pass; all 32 Tests/*_check.lua pass; full fork
  check "342 patches in addon/, 772 regenerated files identical". In-game (not run by the worker): hover an item
  whose newest full scan missed it -> "Suggested" at high x 1.2 and "No competition"; a scanned item shows
  "History: N days (...)" in its colour; the What to sell row of an empty-market item is judged, not "No price yet".
- L-T2 (T2, worker B, wt/gaps-buy, S2, S3, S5, S6): Materials.Search remembers the item searched
  (Materials.Searched(), cleared when the house closes) and fires MATERIALS_SEARCH(item, count). UI/AuctionBuys.lua:
  AU.BuyList() (quest items, hand-added, materials: the panel's and the window's order), AU.MoveOn(done): on
  AUCTION_BOUGHT of the searched item, 0.3 s later (the lists recounted), if it left the list, the first item after it
  in the list as it was at the search (else the list's first) is searched with Materials.Search(item, count), only with
  the house open and the panel in Buy mode or the list window shown; nothing when nothing is left. The panel marks the
  searched row (Mark). Buy status (AU.BuyStatus(item, count): Materials.Price's info.each through AuctionScan.Status),
  first in each row's second line, panel and window (window: in fill(), so quest, hand-added and material rows):
  "Good price" cheap green (0.3,1,0.3), "Fair price" normal white, "Rising" orange (1,0.6,0.1; AUCTION_PANEL_LOCALES'
  string), "Better wait" expensive red (1,0.2,0.2), the tooltip's colours; none without a trend or a price. S5: UI/
  Materials.lua and UI/AuctionBuys.lua listen to AUCTION_SCAN_CHANGED and refresh through their own debounced
  relayout (shown only) when the state goes scanning -> idle (an aborted scan too; querying/failed -> idle is not a
  scan's end); no MATERIALS_PRICES fired. Patches tools/fork/auction_gaps_buy.lua (7, after coin_money.lua; finds kept
  out of earlier patches' replace texts: the quick check needs those intact); UI/SellAdvice.lua and its copy; 3
  strings in AUCTION_GAPS_BUY_LOCALES (8 locales, Identity.lua and its copy); README.
  RED: Tests/auction_gaps_buy_check.lua failed "UI/AuctionBuys.lua must offer AuctionBuys.BuyStatus(item, count)".
  GREEN: it passes (move on in the panel and the window with exact item and count, none with some left, nothing left
  or the house closed; the 6 price boundaries 99/100/250/251/300/301 against lo 100 md 200 hi 300, none without trend
  or price, rows of both; one refresh each after scanning -> idle, none during the scan, none for querying -> failed
  -> idle, none hidden; translations). 33/33 Tests/*_check.lua pass; full fork check: "349 patches in addon/, 772
  regenerated files identical". In-game checks open: Engine.MaterialRows dropping a bought material within 0.3 s
  (else no move on for materials); the auto search's Blizzard view and the count filled; the won message and the
  purchase event both told (one move only); the status words' fit on the rows' second line. Commit: left to parent.
- L3 (T3, parent): T1 (9beb692) and T2 (28ff575) merged (be3e6b3); Identity.lua loaders and README list joined by hand. 33/33
  Tests/*_check.lua pass; full fork check "349 patches in addon/, 772 regenerated files identical". Merge to master on the user's word.
- L4 (user, in game): "senti que el escaneo no es tan profundo, por que obtetos que tengo en mi banco no tienen presio
  sugerido para subastar ni nada, y quizas los nuevos que me salgan tampoco los tendran". Cause found in
  Core/AuctionScan.lua: a row the client had not loaded (hasAllInfo false) was waited for but its item never asked
  for, so items not seen this session never came, the scan stalled and the 30 s timeout stored nothing. Fix: the
  row's item id is asked for once per scan (C_Item.RequestLoadItemDataByID, as Auctionator loads it); a timed-out
  scan keeps what it read, adding to its day instead of replacing it. RED (auction_scan_check: "the loading row's
  item is asked for, once") then GREEN; 33/33; fork check identical. In game: a full scan reaches the end ("idle",
  not "timeout") and bank items get prices when anyone lists them; items nobody lists stay without one.
