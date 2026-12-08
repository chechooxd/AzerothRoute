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
  add items by hand; test. Commit: -
- T2 (S2, S3, S7, S8, D2) after T1: the side panel, the sell flow (fill price and quantity, next item, remembered
  price, tiered undercut), hide items per character; the tab removed. Commit: -
- T3 (S5) after T1: tooltip lines (lowest, suggested, age coloured). Commit: -
- T5 (S10) parent: merge, translations reconciled, README, full suite, in-game check list. Commit: -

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
