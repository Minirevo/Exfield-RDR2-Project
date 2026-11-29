# Performance hotfix
After the previous performance update, stop FXServer, back up the database and apply sql/013_delivery_queue.sql. Deploy updated frontier_market, frontier_trade, frontier_business and frontier_inventory together and restart. The migration adds a derived queue, triggers and indexes only; it preserves the actual delivery and receipt records.

- Fix specialty counter LIMIT using the correct performance configuration. Test the real worker, not just its valuation rules.
- Pending paid NPC procurement deliveries are enqueued atomically on completion and removed after claim or freight scheduling. Existing unclaimed deliveries are backfilled. Freight planning and direct collection share one bounded lookup; direct collection validates the exact delivery and uses its existing inventory receipt. Failed attempts remain queued and rotation avoids blocking later deliveries.
- Business ledger opens without scanning trade or storage history. Trade, Storage and Activity log load on navigation. Storage audit uses the company/created index and indexed inventory receipt key.
- CI's prior MariaDB test was blocked by TLS negotiation on the isolated container. The CI-only client now explicitly disables SSL for that disposable local service; no live database security settings are changed.

## Verify
1. Confirm everyday NPC counter purchase, direct procurement delivery, freight creation, and the Business ledger sections.
2. Confirm an already paid delivery survives a restart and appears exactly once in warehouse stock or the freight queue.
3. Keep the market at 1x while profiling. Compare slow query timings. If basic inventory commits still take hundreds of milliseconds, inspect database lock waits and disk latency instead of assuming the Lua worker is the only cause.

Read-only diagnostic statements:
```sql
SHOW FULL PROCESSLIST;
SHOW ENGINE INNODB STATUS;
SHOW GLOBAL STATUS WHERE Variable_name IN ('Threads_running','Threads_connected','Innodb_row_lock_current_waits','Innodb_row_lock_waits','Innodb_row_lock_time','Innodb_buffer_pool_reads','Innodb_buffer_pool_read_requests','Innodb_log_waits','Innodb_os_log_pending_fsyncs');
SHOW VARIABLES WHERE Variable_name IN ('innodb_buffer_pool_size','innodb_flush_log_at_trx_commit','max_connections','sync_binlog');
```
Capture while experiencing the delay; redact identifiers and credentials before sharing. No database durability settings are changed by this patch.
