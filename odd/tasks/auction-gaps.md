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

- T1 (S1, S4, S6) worker A, worktree gaps-price: AuctionScan quality, SellAdvice empty-market price, tooltip. Commit: -
- T2 (S2, S3, S5, S6) worker B, worktree gaps-buy: buy list next item and status, refresh after a scan. Commit: -
- T3 parent: merge, suite, fork check, merge to master on the user's word. Commit: -

## Log

- L1 (user): "de la ultima revision que hicimos donde comparamos funcionalidades entre zygor y AzerothRoute que nos
  falta implementar para ir mejorando ?" — answer: items 1-5 (the S above) recommended first. User: "dale con ello".
