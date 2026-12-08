# Auction house like Zygor's Auction Tools

Objective: the Auction House works like Zygor's Auction Tools (studied in .scratch/zygor-auction, a git-ignored copy of F:/addons/ZygorGuidesViewerForever; proprietary: its behavior is reimplemented, none of its code copied).
Branch: feat/auction-zygor (from fix/sell-advice-tab-taint). Delivery: local commits, merge into master on the user's word, no push. Runner: luajit Tests/*_check.lua (C:/Users/sergi/AppData/Local/Programs/LuaJIT/bin/luajit.exe).

## Specs

- S1. "mira el tema de subastas quiero que sea mas comom zygor, no reinventemos la rueda, haz ingeneria inversa a zygor
  en la parte de subastas y aplicalo aca" ("zygor esta en f:/addons"). Kept from AzerothRoute (Zygor lacks them):
  the merchant-price comparison, the quest-item and protected-item filters, Auctionator as a price source.
- S2. Placement, the user's choice: "Panel lateral acoplado, como Zygor (recomendado)": "Fuera de la ventana de la casa,
  a la derecha; cambia entre Comprar y Vender con las pestañas de Blizzard. Los botones Publicar/Comprar de Blizzard
  siguen visibles. Se quita la pestaña 'What to sell'."
- S3. "Rellenar precio y cantidad + pasar al siguiente": "Un clic deja la venta lista en la ventana de Blizzard (tú
  pulsas Publicar) y luego avanza solo al siguiente objeto. Recuerda tu último precio por objeto."
  (Zygor: puts the item in the sell frame, sets its quantity and price inputs, never posts; after
  ITEM_COUNT_CHANGED / AUCTION_OWNED_LIST_UPDATE selects the next item; a price typed by hand is remembered.)
- S4. "Escaneo completo de la casa": "Un solo escaneo (ReplicateItems) pone precio a todo, en vez de una búsqueda por
  objeto. Con progreso y botón para cancelar." (Zygor: C_AuctionHouse.ReplicateItems, rows read in batches per frame
  with GetReplicateItemInfo, waits for rows without hasAllInfo, 5 s without an answer = on cooldown, 30 s without
  progress = failed; skips the player's own auctions and those without a buyout.)
- S5. "Precios en el tooltip": "Más bajo, sugerido y antigüedad del dato (amarillo >10 min, rojo >2 h) al pasar el
  ratón por un objeto."
- S6. "Histórico de 15 días y estado del precio": "Precio bajo/típico/alto (percentiles 10/50/90) y estado: normal,
  subiendo, caro, barato."
- S7. Suggested price, the user's choice: "Rebajar un poco la oferta más baja (recomendado)": "Rebaja escalonada como
  en la guía de oro de Zygor: 1 cobre si es barato, hasta 1 oro si vale más de 100 oro. Te pones el primero de la
  lista." Steps (Zygor's gold guide): over 100g: 1g; over 10g: 10s; over 1g: 1s; over 10s: 10c; over 1s: 5c; else 1c.
- S8. "Ocultar objetos de la lista de venta": "Clic derecho para ocultar un objeto; se guarda por personaje."
- S9. "Mejoras en la lista de compra": "Baja la cantidad al ganar una compra y permite añadir objetos a mano."
- S10. Project conventions: new or changed strings in English with the 8 locales of Core/Identity.lua; README;
  every change to a Polestar file is a patch in tools/fork/<feature>.lua and every AzerothRoute-owned file has its
  copy in tools/fork/files/ (as tools/fork/sell_advice.lua); fork_patches_check passes.

## Design (parent's, binding for the tasks)

- D1. Core/AuctionScan.lua (new, ns.AuctionScan): Start() -> ok, why; Abort(); State() -> "idle" | "querying" |
  "scanning" | "failed"; Progress() -> done, total | nil; fires AUCTION_SCAN_CHANGED. Stores, per auction house
  (realm and faction, as Materials' prices), one condensed record per item per day, kept 15 days:
  { min (lowest unit buyout), lo, md, hi (10/50/90 percentiles of the unit buyouts, weighted by quantity), n (units),
  t (time of the scan) }; never the raw listings (size). Trend(item) -> { lo, md, hi, days } over the stored days
  (median of each day's value) | nil; Status(item, price) -> "expensive" (price > hi) | "rising" (price > (md+hi)/2) |
  "cheap" (price < lo) | "normal" | nil (no trend). Materials.Price also reads the latest scan (source "scan", its age),
  the freshest of scan / search / Auctionator winning.
- D2. The side panel (replaces UI/SellAdvice.lua's tab): docked outside the Auction House on its right; Sell mode
  while Blizzard shows a sell view, Buy mode on its Buy view (hooksecurefunc AuctionHouseFrame:SetDisplayMode);
  never writes Blizzard tables. Footer: Full scan (with progress and an abort), Price my bags, last-updated age.
  The Buy mode shows the existing auction-buys list (UI/AuctionBuys.lua) content.

## Tasks

- T1 (S4, S6, D1) worker A, worktree auction-scan: Core/AuctionScan.lua, its Materials.Price patch, test. Commit: f29ffb8
- T4 (S9) worker B, worktree auction-buys: auction-buys list: lower the count when a buy is won (ERR_AUCTION_WON_S),
  add items by hand; test. Commit: a8b2900
- T2 (S2, S3, S7, S8, D2) after T1: the side panel, the sell flow (fill price and quantity, next item, remembered
  price, tiered undercut), hide items per character; the tab removed. Commit: 73f8641
- T3 (S5) after T1: tooltip lines (lowest, suggested, age coloured). Commit: acdbb34
- T5 (S10) parent: merge, translations reconciled, README, full suite, in-game check list. Commit: 51f463d, f5b1e17 (settings switch)

## Log

- L1 (2026-12-08, user): "mira el tema de subastas quiero que sea mas comom zygor, no reinventemos la rueda, haz
  ingeneria inversa a zygor en la parte de subastas y aplicalo aca". Then: "zygor esta en f:/addons".
- L2: Zygor's auction code mapped (explorer, from .scratch/zygor-auction): no tabs, a 398 px panel docked on the
  house's right that follows SetDisplayMode; full scan through ReplicateItems; daily snapshots 15 days; percentile
  trends; price status; the sell flow fills Blizzard's inputs and moves on; buy list with ERR_AUCTION_WON_S.
- L3 (user's answers): placement "Panel lateral acoplado, como Zygor (recomendado)"; first delivery "Rellenar precio y
  cantidad + pasar al siguiente, Escaneo completo de la casa, Precios en el tooltip, Histórico de 15 días y estado
  del precio"; price "Rebajar un poco la oferta más baja (recomendado)"; later "Ocultar objetos de la lista de venta,
  Mejoras en la lista de compra".
- L4: no Engram memory tools in this session: this document is the only mirror.
- L5 (T1, worker A, wt/auction-scan): Core/AuctionScan.lua (ns.AuctionScan: Start, Abort, State -> state, why
  "cooldown" | "timeout", Progress, Latest, LastScan, Trend, Status; AUCTION_SCAN_CHANGED), history in
  AzerothRouteDB.auctionScan[Materials.House()].days[server day][item] = { min, lo, md, hi, n, t }, 15 days;
  Materials.Price takes the freshest of search / scan / Auctionator (Auctionator by whole days, ties to search then
  scan); patches in tools/fork/auction_scan.lua, copy in tools/fork/files/Core/AuctionScan.lua.
  RED: Tests/auction_scan_check.lua failed "Core/AuctionScan.lua must set ns.AuctionScan" before the code. GREEN: it
  passes; all 28 Tests/*_check.lua pass, fork_patches_check 324 patches in addon/. Unit price = floor(buyout /
  count) (Auctionator's and TSM's reading of GetReplicateItemInfo; Zygor's Forever code keeps buyout whole, noting
  stacks can no longer be posted). In-game checks open: unit price on a stack row; a throttled ReplicateItems leaves
  the count unchanged (5 s -> "cooldown"); the count arriving whole; ownerFullName's form for own auctions; rows
  without hasAllInfo resolving within 30 s; BATCH 1000 rows per frame without hitches. Commit: left to the parent.
- L6 (T4, worker B, a8b2900, S9, S10): CHAT_MSG_SYSTEM equal to ERR_AUCTION_WON_S formatted with the name of an
  item on the hand-added list, the quest items or the profession guide's materials to buy calls Materials.Won(item):
  one counted as coming (Materials.Have) unless the house's purchase event for that item came within 10 s (then
  the event's count wins, never added twice); AUCTION_BOUGHT(item, n) lowers a hand-added item, removed at 0.
  Hand-add UX: an Add box under the list window's hint (Enter or "Add to the list"): a Shift-clicked item while
  it has focus (ChatEdit_InsertLink / ChatFrameUtil.InsertLink hooked), an item id or a cached name, an optional
  count before it ("20 Silk Cloth", "20x ..."); the same item adds to its count; a bad input stays in the box with
  "No item found for ..." under it. Saved per character (CharState().auctionOwn), rows after the quest items marked
  "Added by hand", an X removes one; they count in the menu entry and open the list at the Auction House.
  Patches: tools/fork/auction_buys.lua (Materials, Quests/AuctionBuys, UI/AuctionBuys); 6 strings in 8 locales.
  Evidence: RED Tests/auction_buys_more_check.lua failed ("must offer AuctionBuys.Own, .Add and .Remove"); GREEN
  it passes; all 28 Tests/*_check.lua pass (fork_patches_check: 332 patches in addon/). Full fork check against
  the Polestar folder not run. Open in-game checks: the message text on Forever (ERR_AUCTION_WON_S, one message per
  purchase?) and whether COMMODITY_PURCHASED/ITEM_PURCHASED also fire (the dedup); Shift-click into the box with
  and without a chat box open (no double insert); the box and rows' layout docked at the Auction House; at 0 no
  next item is auto-selected (Zygor does; left for T2's panel).
- L-T3 (T3, worker, wt/auction-tooltip, S5, S6, S10): QoL/AuctionTooltip.lua (ns.AuctionTooltip: Lines(item),
  Bound(tooltip, item)) adds to item tooltips through Hooks.ItemLines("auction-tooltip") (Core/Hooks.lua: the
  TooltipDataProcessor post-call, else GameTooltip/ItemRefTooltip OnTooltipSetItem), under qol.auctionTooltip (on by
  default; ns.RegisterDefaults in the module, no options-window toggle: the options files were outside T3's
  surfaces). Lines, from SellAdvice.Suggest (Materials.Price) and AuctionScan.Trend/Status: "Auction: <lowest>",
  "Suggested: <undercut>", with a trend "Low / Typical / High: a / b / c" and "Price status: cheap|normal|rising|
  expensive" (green / white / orange / red), then "Updated just now | N min | N h | N d ago" (Auctionator's whole
  days: "Updated today"), white up to 600 s, yellow over 600 s, red over 7200 s. None without a price, for bind on
  pickup or quest items (GetItemInfo bind type 1 / 4), or when the tooltip's lines say soulbound / account-bound
  (ITEM_SOULBOUND and siblings, colour codes stripped). The stack's total (x count) is left out. 13 strings in 8
  locales (AUCTION_TOOLTIP_LOCALES in Core/Identity.lua and its copy); patches tools/fork/auction_tooltip.lua
  (QoL.xml after SellAdvice.lua; the file's copy in tools/fork/files/QoL/), listed in patches.lua; README.
  RED: Tests/auction_tooltip_check.lua failed "QoL/AuctionTooltip.lua must set ns.AuctionTooltip" before the code.
  GREEN: it passes (exact lines, trend/status only with a trend, ages 600/601/7200/7201 s, unknown, bind-on-pickup
  and soulbound items without lines, the option, the OnTooltipSetItem fallback with TooltipDataProcessor absent,
  translations); all 30 Tests/*_check.lua pass; full fork check against F:/addons/Polestar-0.4.1.1: "340 patches
  in addon/, 772 regenerated files identical". Open in-game checks: the lines on bag, merchant, chat-link
  (ItemRefTooltip) and Auction House row tooltips on Forever; ITEM_SOULBOUND matching a bound BoE's line; no
  duplicate lines on a tooltip refresh; the colours readable; an options toggle for qol.auctionTooltip (parent's
  call, T5). Commit: left to the parent.

- L7 (T2, worker, wt/auction-panel, S2, S3, S7, S8, S10, D2): UI/SellAdvice.lua is now the side panel (the tab is
  gone): frame AzerothRouteSellAdvice parented to AuctionHouseFrame, TOPLEFT/BOTTOMLEFT at its TOPRIGHT/BOTTOMRIGHT
  +4 px, 398 px wide; hooksecurefunc(AuctionHouseFrame, "SetDisplayMode") only (no Tabs or other Blizzard table
  written): ItemSell/CommoditiesSell -> Sell, Buy/ItemBuy/CommoditiesBuy -> Buy, anything else (Auctions, WoW token)
  -> hidden; the opening mode from GetDisplayMode, else Buy. Close button -> a "Side panel" button on the house's
  right edge brings it back (closed state per character, CharState().auctionPanelClosed). While open the panel hides
  UI/AuctionBuys.lua's docked list window (its public AU.Hide(); that file untouched: both docked at the same spot).
  Sell rows: icon, name, count, price (the remembered one as "Your price X", else Suggest's), lowest + merchant line,
  chip = AuctionScan.Status (Normal/Rising/Expensive/Cheap) for auction rows with a trend, else the verdict (merchant
  rows keep "Merchant" so the click doing nothing reads right). Footer: Full scan / Stop scan, progress line and
  "Scanning N of M", cooldown/timeout in plain words, last full scan's age, Price my bags (Sell mode only).
  Buy mode: AuctionBuys.List("all") (when On), .Own(), Materials.BuyRows(); a click -> Materials.Search(item, count).
  QoL/SellAdvice.lua: Fill (Post + QuantityInput:SetQuantity whole count / 1 when the item stacks to 1 +
  PriceInput:SetAmount, MoneyInputFrame fallback; again a frame later and once after the item's search results come,
  within TIMEOUT s), never posts; hooksecurefunc C_AuctionHouse.PostCommodity/PostItem records the posted price
  (remembered when unlike the suggestion, forgotten when equal; account-wide per auction house, DB().sellPrices[house]);
  after a post, BAG_UPDATE_DELAYED / ITEM_COUNT_CHANGED / AUCTION_OWNED_LIST_UPDATE (0.2 s debounce) fill the same item
  while some is left, else the first auction row not hidden; hidden items per character (CharState().sellHidden),
  right-click menu Hide / Show again / Forget my price, "Hidden (N)" toggle. 25 strings in AUCTION_PANEL_LOCALES
  (8 locales). No Polestar file changed: no tools/fork/auction_panel.lua (copies in tools/fork/files/ identical).
  Evidence: RED Tests/auction_panel_check.lua "SellAdvice.Fill is missing", Tests/sell_advice_check.lua "the What to
  sell tab is gone"; GREEN both pass; all 30 Tests/*_check.lua pass; fork_patches_check against
  F:/addons/Polestar-0.4.1.1: "338 patches in addon/, 771 regenerated files identical". Open in-game checks: the
  panel's place and height beside the house (scale, screen edge); SetDisplayMode's argument identity against
  AuctionHouseFrameDisplayMode and GetDisplayMode on Forever; QuantityInput:SetQuantity / PriceInput:SetAmount taking
  effect (Post button's total updates) and Blizzard's own default price not overwriting ours after its search;
  ItemSellFrame's price input (PriceInput:SetAmount vs MoneyInputFrame); PostItem's buyout per unit; the next item
  after a post (bag event order vs AUCTION_OWNED_LIST_UPDATE); right-click menu placement; the Side panel button.
- L-T5a (T5 part, worker, wt/auction-options, S5, S10): the settings switch for qol.auctionTooltip, a toggle right
  after "Auction house buys" in AzerothRoute_Options/QoL/Options.lua (Questing > Quests > Quest log and tooltips):
  "Auction prices on tooltips", help "Shows the lowest listing, the suggested price, the 15-day low, typical and
  high prices with the price's status, and how old the data is on item tooltips.", search keywords (auction house,
  ah, auction prices, tooltip, item tooltip, market value, price history, trend, price status). Patch in
  tools/fork/auction_options.lua, listed in patches.lua after auction_tooltip.lua; the 2 strings in the 8 locales
  (AUCTION_TOOLTIP_LOCALES, Core/Identity.lua and its byte-identical copy in tools/fork/files/Core/).
  RED: Tests/auction_tooltip_check.lua (extended: the options registry's toggle, its label / help / keywords, placed
  right after qol.auctionBuys in the same page / tab / section; off removes the lines, on brings them back through
  the toggle's key; the 2 strings translated in esMX, esES and the 7 others) failed "the settings offer a toggle for
  qol.auctionTooltip" before the change. GREEN: it passes; all 30 Tests/*_check.lua pass; full fork check against
  F:/addons/Polestar-0.4.1.1: "341 patches in addon/, 772 regenerated files identical". Open in-game check: the
  toggle shows in the settings window and turns the tooltip lines off/on live. Commit: left to the parent.
- L8 (T5, parent): T1, T4, T3, T2 and the settings switch merged into feat/auction-zygor; Identity.lua conflicts were
  separate locale blocks (kept both; one shared `end` restored after a merge broke the file, caught by the suite).
  Evidence: 31/31 Tests/*_check.lua pass; full fork check against F:/addons/Polestar-0.4.1.1: "341 patches in addon/,
  772 regenerated files identical". Accepted worker choices: merchant rows keep the Merchant chip; the panel hides
  the auction-buys docked window while open; remembered prices per auction house, hidden items per character.
  In-game checks (none run yet): the panel's place and Sell/Buy/hidden switching; the filled count and price
  stick and the Post total updates; next item after a post; Full scan (duration, cooldown, unit buyout of
  GetReplicateItemInfo); the won-auction message on Forever; Shift-click into the Add box; tooltip lines and the
  settings switch; no "action blocked" errors when buying or posting.
- L9 (user): "me gusta , pero en el tooltip seria bueno usar los indicadores de precio de wow, si es 1 de oro que salga
  1 y el icono de oro tal como lo hace wow". The tooltip writes money with GetMoneyString (the game's coin icons),
  ns.MoneyText only without it. RED (Tests/auction_tooltip_check.lua 3b) then GREEN; 31/31 pass, fork check identical.
- L10 (user): "aplica lo mismo para todo el addon, todo lo que tenga relacion con precios usa ese mismo metodo".
  Every price on screen goes through ns.MoneyText (Core/Init.lua; the others, SpellCards and SellWarning, already
  used the game's coins): patched (tools/fork/coin_money.lua) to return GetMoneyString(copper, true), the coin
  letters only without it or on an empty answer or error; AuctionTooltip uses it. RED (Tests/money_text_check.lua:
  "the game's coins: 1g 23s 45c") then GREEN; 32/32 pass; full fork check "342 patches, 772 identical".
  In-game: icons in the panel, buy list, materials, Alts, Lookup and guide goals; row widths with icons.
