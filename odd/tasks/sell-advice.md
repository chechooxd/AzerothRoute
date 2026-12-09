# Sell advice at the auction house

Objective: at the Auction House, a window says which items in your bags are worth more at auction than at a merchant, prices them, and puts one in the game's sell view.
Branch: feat/sell-advice. Delivery: ask-on-risk (local commits, merge into master, no push). Runner: luajit Tests/*_check.lua.

## Specs

- S1. "Asistente de venta en la subasta: pone precio a lo que llevas en las bolsas y te dice si conviene
  subastarlo o venderlo al vendedor." Items considered: the bags' tradeable items (not bound, not quest
  items, not grey), less those the addon protects (marked to keep, kept for a later step: Marks.Protected)
  and those a quest still needs (QuestDB.IsItemNeeded); the same item once, its counts summed.
- S2. Verdict per item from the cheapest listing seen (Materials.Price: the player's searches, else
  Auctionator) against the merchant's price: "auction" when the listing, less the house's 5% cut, is worth
  more than MARGIN (1.5) times the merchant price and the stack gains at least MIN_GAIN (1 silver);
  "vendor" otherwise; "unpriced" when no price is known. Assumption: thresholds chosen by me. Order:
  auction (by gain), unpriced, vendor.
- S3. "Price my bags": searches the auction house for every unpriced or stale (over a day) item, one at a
  time as the house's throttle allows, and records the listings (Materials.NoteSearch).
- S4. "el boton no podria estar como una pestaña mas abajo, donde esta comprar, vender, subastas ahi al lado
  sea que vender, y dentro salga esa pantalla": a "What to sell" tab after the house's own tabs, its page inside
  the house's window (opaque, over its content); another house tab takes the window back. A row: icon, name,
  count, the auction price each and the merchant price each, the verdict; hover shows the item; a click on an
  auction row puts it in the game's sell view where the client offers one (AuctionHouseFrame:SetPostItem).
- S5. Strings in English with the 8 locales of Core/Identity.lua; README.

## Tasks

- T1 (S1, S2, S3) inline, done: QoL/SellAdvice.lua (owned): SellAdvice.Items(), .Scan(), .Scanning(); patch on
  Core/Materials.lua so watched items record their listings.
- T2 (S4) inline, done: UI/SellAdvice.lua (owned): the window and the Auction House button.
- T3 (S5) inline, done: translations, README.

## Log

- L1 (2026-12-08, user): "eso lo probare en otro momento, por ahora sigue con lo siguiente en la lista, y lod e
  guia de oro y subasta igual ayuda mucho". Then, to "¿Empiezo por el asistente de venta en la subasta?":
  "Sí, empieza".
- L2: verified: Materials keeps the listings of searches made through its shopping list (NoteSearch,
  PRICE_DAYS 14) and reads Auctionator's price; the auction house buys window docks at the Auction
  House's right. Nothing prices the bags or compares to the merchant.
- L3: RED observed (Tests/sell_advice_check.lua: no ns.SellAdvice), then GREEN: items and verdicts, Price my bags
  (one search at a time, unanswered given up after TIMEOUT), the window (button, rows, sell view, closes with
  the house), translations. fork_patches_check 318 patches, 770 files identical; every check passes.
  Pending: in-game check (the button's place over the house's window, the searches, SetPostItem on Forever).
- L4 (2026-12-08, user, in game): the button and window worked, prices filled in; then "el boton no podria
  estar como una pestaña mas abajo, donde esta comprar, vender, subastas ahi al lado sea que vender, y dentro
  salga esa pantalla no se ?". S4 rewritten: What to sell is a tab after the house's Buy, Sell and Auctions
  (its own tab template where the client has one), its page inside the house's window over its content,
  opaque; another house tab (SetDisplayMode) takes the window back; the house opens on its own tab. T2
  reopened and done on branch feat/sell-advice-tab; the separate window and its button are gone.
- L5 (2026-12-08, user, in game): "SellAdvice.lua:209: Action[SetPoint] failed because[Cannot anchor to itself]:
  attempted from: AzerothRouteSellAdviceTab:SetPoint." Cause: the game's tab template adds the tab it makes to
  AuctionHouseFrame.Tabs, so the "last tab" was the new one. Fix: the tab is taken out of the house's list again
  and anchored after the house's own last tab; the test reproduces the template (RED, then GREEN).
- L6 (2026-12-08, user, after a review of the last changes): "dale empieza por ellos" (1: the tab wrote to
  AuctionHouseFrame.Tabs, a Blizzard table: taint risk; 4: an item the client has not loaded had a merchant price
  of 0 and could be judged "auction"). Fix on branch fix/sell-advice-tab-taint: the tab is made with
  PanelTabButtonTemplate (no parentArray), the house's Tabs only read; an item without its merchant price is
  "unpriced", its data asked for (C_Item.RequestLoadItemDataByID), and GET_ITEM_INFO_RECEIVED fires
  SELL_ADVICE_CHANGED. RED then GREEN (Tests/sell_advice_check.lua sections 4 and 6); 27 checks pass.
  Pending: in-game check of the tab's look and place with PanelTabButtonTemplate.
