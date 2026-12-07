# Frontier Performance V2 — new host

Fresh deployment: install the matching main resources and import deployment/Frontier_Clean_Install.sql once into a completely empty MariaDB database. Do not separately apply old migrations or the multiplayer update. Existing deployment instead: back up the schema, stop FXServer, apply frontier_jobs/sql/007_recovery_index.sql, and overlay the updated resources. No existing records are dropped.

## Runtime
- SQL remains authoritative for money, inventory ownership, journals and idempotent receipts. No new storage service or destructive table merge. Shared per-resource scheduler uses memory deadlines and mutation invalidation with bounded persistent recovery.
- Job expiry uses indexed deadline reads; active employment status batches up to 32 shifts, HUD sends only changes, local job UUIDs avoid database round trips. Market dispatch isolates worker exceptions. Interaction ranking avoids unnecessary camera work and verifies the latest provider target.
- Read projection requests coalesce only while the same invalidation generation is current. Opening and refreshing inventory batches player/belt/equipment/pending-ammo containers in one query. SQL revision checks and all receipts are retained.
- frontierdbstats reset: reset counters; frontierdbstats: query histogram p95/p99 upper bounds, peak concurrency, slow and shared reads; frontierdbprobe 10: controlled SELECT 1 latency; frontierdbmonitor 120: concurrent scheduler drift and read-only SQL probes, console or frontier.admin ACE only. No SQL argument values in slow operation traces.

## Windows VPS starting point (6 vCPU / 10 GB / 60 GB)
Use standalone MariaDB 11.4 with bind-address=127.0.0.1, innodb_buffer_pool_size=2G, innodb_flush_log_at_trx_commit=1, max_connections=100. Keep SQL port closed externally; use a distinct application user with privileges confined to the Frontier database. Keep off-host backups; monitor free storage and CPU/host contention. These are starting settings, not measured limits.

## Validation / remaining work
CI tests cache/scheduler behaviour, SQL bootstrap, opening-cash idempotency, and existing subsystem tests. The 32-session projection and account provisioning tests are synthetic, not 32 connected RedM clients. Live FXServer, crash/power-loss and full multiplayer load/recovery tests still required. NPC stock/prices are already session-only in V4. The 177 tables are intentional current schema definitions: old commerce/recovery tables and journals cannot safely be removed without checking every SQL routine and legacy asset reference. Do not remove them merely to reduce count. Further full inventory state migration, shared cross-resource scheduling, network deltas and complete client profiling require measured follow-up; this update does not replace the persistent transaction engine. The prior hosted coordinator was not found on main and is not included in this build.
