# Frontier V2 runtime candidate

This is a cumulative FTP overlay from Economy V4 (22d2e4a), including the earlier state-first work and the inventory hotfix. Existing Frontier SQL schema must already be installed. No new SQL migrations. Keep all existing tables, receipts, and stored procedures.

## Install on a test copy
1. Stop FXServer fully. Back up the entire resources directory and export the MariaDB database.
2. Extract this ZIP. Overlay its resources/ directory onto the server resources directory; keep the directory structure.
3. Start the server normally; frontier_lib must start before dependent resources (existing manifests declare it).
4. Confirm character selection, inventory opening and same-satchel move/split/merge/sort. Move items to equipment/storage, eat/drink, purchase/sell, gather and earn wages. Check rejoin and a planned server restart.
5. Run frontierdbstats reset, then frontierdbstats after a five-minute idle test and again after playing. New queueMs/maxQueue/inFlight/deferred metrics distinguish queue admission from driver return time. Run frontierdbprobe 5 in the FXServer console to time SELECT 1 through oxmysql.
6. Before stopping, run frontierdbflush, then frontierlayoutstatus until there are zero pending satchel checkpoints. Confirm XP and world checkpoint completion. An abrupt crash can lose recent arrangement/XP/position progress.

## Changes
- One shared DB admission coordinator: default four active instrumented requests, at most one background scan; excess scans defer instead of waiting. Optional server.cfg setting: set frontier_db_concurrency 4 (range 2-16). The driver itself and third-party resources are unchanged.
- Same-satchel moves, merges, splits and sorting in authoritative Lua memory. Five-minute checkpoints, logout/flush, and a barrier before normal inventory loads/commits. A revision conflict discards ONLY the unsaved layout; real assets stay in the durable ledger.
- The previous computer-local cosmetic layout is no longer used. Server slot order is authoritative.
- Character data from online session, existing identity fast path, cached company/rank/member lookups, no per-tick wagon SQL, simplified NPC gang upkeep, conditional law and market recovery writes.
- Prior session-only needs, injury progression, virtual NPC market and batched XP remain included.

## Limits
This is not a completed full memory-first rewrite. Real asset transfers, food use, weapon ammunition, most production/employment/trade contracts and bank payments continue to use durable SQL procedures and can still wait on DB latency. The autonomous NPC gang simulation was intentionally removed; existing factions, player operations and player-facing supply contracts remain. Pending recovery scans retain a fallback; some active workers remain database-first. The new queue can delay background recovery under sustained load; it does not fix a 30-second MariaDB/driver stall.

Do not deploy to a public live server before testing. Roll back by restoring your resource backup with the server stopped (do not restore an old DB over newer player progress unless deliberately rolling back the whole server). No live G-Portal validation was performed.
