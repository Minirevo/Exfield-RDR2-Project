# Economy V3 — test server deployment

This is a coordinated inventory/market/trade upgrade, not a drop-in replacement for one resource.

## Install

1. Stop the FXServer (including all Frontier resources). Take a database backup if you want a rollback point.
2. Ensure all existing V2 migrations and business, inventory, production, farming, trade and logistics schemas are installed.
3. Apply these two SQL files, in order, to the existing MariaDB database with a SQL client that supports DELIMITER:
   - `frontier_inventory/sql/migrations/099_bulk_stock.sql`
   - `frontier_market/sql/099_economy_v3.sql`
4. Update all Frontier resources together and start FXServer. The manifest dependencies load the market after inventory, economy, production, trade, farming and gathering. Do not run the old resources against the migrated database.
5. Wait for initial stock and wallet registration. Check the console for `[frontier_market]`, `[frontier_market/v3]`, and database errors. `marketv3stats` (console or frontier.trade.admin ACE) reports processed tasks, auctions, failures, last pass duration, due batch size and oldest due lag.

Existing NPC default-metadata commodities are copied to bulk quantity rows once; their old slot rows are left as inert migration backup. Company, wagon, production and trade commodity stacks are consolidated, with unique instances/metadata preserved. Existing funded unassigned requests are converted to auctions; active deliveries are retained. Do not manually delete the delivery/payment/receipt journals.

## Test in order

- Open a personal inventory and company chest. Move ordinary wood between both; company stock consolidates, player stack limits still apply. Repeat with a quality-bearing item and wagon. Check quantities, weight, permissions and replay behavior.
- Open /handel: create a funded request with maximum price and 1–12 hour bidding window. Bid from another character/company. NPC preparation occurs once, with up to two scheduled counterbid rounds before the lowest eligible bid wins at deadline. A company winner must fund its security deposit. Verify no self-bidding, over-cap bids or immediate acceptance. NPC goods are debited at award and transferred via bulk transit; player winners fulfill real contracts.
- Test two different player companies selling the same commodity in a region. Observe demand batches, price/reputation weighting and real bank settlement; stock is revalidated before goods move. NPC retail shops use the same regional budget.
- Inspect source stock, manufacturer inputs and completed outputs. Production reserves inputs and finishes after configured station time. Test restart while work is pending.
- Verify the scheduler remains bounded under several simultaneous auctions and monitor due lag and failures. Economy V3 uses wall-clock deadlines; the older simulation speed control does not accelerate all new jobs.

## Scope and tuning

10 regions, 18 managed retail sites, 13 primary resource sources, 20 manufacturer profiles and finite harbour supplies. Catalogue prices, source rates, population allowances, chance weights, reserve limits and reused depot locations are initial tuning values in config.lua / catalog_v3.lua / v3.lua. The managed catalogue covers ordinary commodities; unique-item/quality services and legacy specialty shop items keep their existing paths. Player inventory slots remain physical. Commercial storage uses consolidated slots rather than a separate warehouse ledger UI. Region catalogue cache is refreshed on demand (60 seconds), not maintained as a push-driven index. Trade snapshots retain existing UI result limits.

Tests: existing inventory/logistics UI regression suite, `frontier_market/tests/v3.lua` and `frontier_inventory/tests/commodity_v3.lua`. CI checks Lua syntax and runs the two V3 regression tests. Live MariaDB migration/transaction and RedM multiplayer tests are required before production use. No server tick or database load benchmark has yet been measured.

## Auction rivalry update

Apply `frontier_market/sql/100_auction_rivalry.sql` after 099, before starting the updated market resource. Existing bids, stock and deadlines are preserved. Primary suppliers have a 90% initial participation chance, producers 92%, harbour 65%, conditional on stock and price. Opening offers are capped at the buyer maximum only if a 5% cost margin is possible. Up to two additional rounds use the same persistent due queue; at most one supplier lowers its bid or enters per round. Counterbids use a 5–12% supplier-specific margin and never occur in the final 60 seconds. Bid size, stock and final award checks are unchanged. `marketv3stats` now includes `counterRounds` and `counterbids`. These settings are provisional balancing values, not measured success rates.
