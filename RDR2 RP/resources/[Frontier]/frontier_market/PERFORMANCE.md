# Performance pass — deployment and verification

Stop FXServer and back up the oxmysql database. Apply these two additive migrations using a SQL client that understands DELIMITER, after all previous migrations (including market 011):
1. frontier_inventory/sql/migrations/012_inventory_delta.sql
2. frontier_market/sql/012_performance.sql

The runtime SQL user needs EXECUTE on frontier_inventory_delta_v2 and SELECT/INSERT/DELETE on frontier_business_receipt_queue. The migration user needs routine, trigger, index and table creation privileges. All existing inventory, funds, transaction receipts, history, offers and contracts remain intact. Existing inventory commit procedures are intentionally retained. Deploy the changed resources together and restart the server. No new ensure entry.

## Architecture
- Inventory.Load captures a private, weak-key snapshot of original slots. Commit sends only additions/changes and deleted slot numbers if the original revision is available. The delta routine retains sorted locks, optimistic revisions, stack/weight validation, instance uniqueness, idempotency receipts and atomic ground deletion. Legacy calls without an original snapshot still use the old routines. Set InventoryConfig.DeltaCommits=false and restart Inventory and its dependents for SQL-routine rollback if necessary.
- MarketStock aggregates quantities by item without issuing an upsert on existing stock. Actual transactions still load current slots and use database revision checks.
- Market background recovery uses bounded batches and completion-based intervals. One warehouse reviewed for freight every 10 seconds; normal procurement stock review every 60 seconds; company offer matching every 30 seconds in batches of 10. Admin reports are cached and costly totals collected only when requested. Exchange listings refresh on actual simulation ticks or while viewed. The first view may show a cached snapshot; refresh to obtain the newer data.
- Business receipts use an outbox triggered by terminal transaction transitions, with a one-time historical backfill. A separate worker records a bounded batch and acknowledges it in the same SQL transaction. Taxes/dividends are reviewed once a minute. Specialty views are loaded only on request and repeat authorization is cached only within a single read.
- Freight work prioritizes player contracts and processes two NPC contracts per five-second pass. No work is discarded; backlog will drain over time. Accelerated simulation is paced to avoid a tight loop, and may run slower than nominal 60x if SQL is saturated.

## Check on a disposable/test database first
1. Apply both SQL migrations and check for schema errors. Restart at 1x market speed.
2. Compare oxmysql slow-query counts over five minutes with the same activity before/after. Open personal inventory, move/split a stack, transfer a unique item, open Business Ledger, use stock and trade, and buy from an NPC store.
3. Test restart during trade/retail/freight settlement. Verify exact stock, company bank and receipts; confirm no duplicates.
4. Verify both existing and newly completed trade/specialty receipts appear in the Business Ledger. Queue may take several seconds to drain.
5. Open admin overview and refresh after the first snapshot is collected. Check company matching, production, freight, specialty orders, and everyday counter sales. Then optionally test 10x and 60x separately.
6. If still slow, capture oxmysql slow-query output, MariaDB SHOW FULL PROCESSLIST and SHOW ENGINE INNODB STATUS (redact credentials and private identifiers). Measure query throughput and lock waits rather than assuming all database delay is market-specific.

No measured speedup is asserted without live server profiling. SQL regression workflow exercises the inventory delta routine on MariaDB 10.4.32; runtime RedM and the receipt migration still require live testing. Do not truncate historical tables or delete pending receipts/escrows to improve performance.
