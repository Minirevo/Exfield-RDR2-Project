# Frontier feedback hotfix — regional buyers, industrial wages, medical wheel

This is a code-only incremental overlay against 39d68d94 (the previous Gameplay Rework).
Stop FXServer, back up your resources, then extract the resources folder into server-data and overwrite the matching files. Restart the entire server. No database migration or reset is required. Install the previous Gameplay Rework first if you have not done so.

## Sell & export
Trade /handel > Sell & export now lists standing regional buyers in Valentine, Blackwater, Strawberry, Rhodes, Annesburg and Van Horn alongside the Saint Denis harbour and funded requests. Each has a selection of relevant commodities, changing bids, a maximum intake of 200 per commodity, and simulated demand that frees capacity. Mark depot, go there and submit the sale. Personal inventory counts are shown; eligible owned goods are sorted first. Wagon sales continue to require authorized cargo/owner. Farm licence rules are unchanged. Nearby wholesale and retail full-stock prices cap local bids to reduce stationary buy/resell loops; different locations may offer better prices. Actual prices and capacity are checked again server-side, items are removed using the original inventory receipt, and settlement uses the existing exchange journal. Regional demand is session-local and resets on resource/server restart, like the rest of V4 simulated stock.

## NPC industrial employment
New shifts use $12/$18/$24 per hour for assistant/worker/specialist, plus 24–40 cents maximum per completed batch depending on QTE complexity and demand; completed batches earn 80–100% of that quote based on timing, subject to remaining budget. Temporary ten-batch production assignments pay $7–$11 on completion. Permanent industrial shifts reserve up to $60 instead of $9. Existing industrial contracts get the new rates automatically when starting their next shift; already funded shifts keep their existing escrow and hourly wage. End duty to receive accumulated cash. Other jobs and player-owned businesses are unchanged. These are initial balance settings, not measured earnings from a live session. No change to QTE duration or timing validation.

## Medical
TAB quick wheel > Medical chart now calls /medical without an argument, opening the character's own medical chart anywhere the ordinary chart is allowed. Hospital/medic desk remains separate.

## Verify
- Select Medical chart outside a hospital; confirm it opens self and not another player.
- Open Sell & export with goods in satchel. Compare prices, mark a regional buyer, sell and check inventory, bank receipt, demand, and repeat/replay behavior. Confirm nearby buy/sell spread is non-positive and other regions offer worthwhile bids.
- End your existing NPC industrial shift, start a new one, produce a few batches, check displayed bonus and clock out. Compare permanent and temporary income and test poor/accurate QTE timing.
- Targeted automated tests cover pricing, demand reservation/refund, QTE completion and replay, employment rules, medical and wheel layout. Live RedM and multi-client settlement tests still needed.
