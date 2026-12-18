# Frontier 0.9.1 – acceptance and recovery

## Installation
Stop the server. Back up files AND the database. Extract the cumulative overlay at the server root and restart. The social resource creates and migrates its new persistence table automatically; CREATE TABLE permission is required. The former singleton social row is retained as a migration backup and becomes stale. Never run old code against the migrated database. Roll back both code and database from the same backup (on a test copy first).

## NPCs
Bank/post share the existing banker. Nearby shop/wholesale services share a shop clerk. Other managed static peds attempt at least 1.65 m horizontal separation, checking the same floor and collisions before moving. If no verified position is available, the original point remains and the client logs a conflict. Inspect all towns, doors, counters, interiors and prompts, especially Valentine, Blackwater, Rhodes and Saint Denis. Run frontiernpcs in F8 while nearby. Check spawn/despawn, vertical alignment and re-entry.

## Measure before tuning
Open F9 admin > Performance monitor. Console: frontierdbstats reset, frontierdbprobe 20, frontierdbmonitor 120. Record idle and active player results. The monitor reports instrumented query counts and timing, scheduler delays, Lua memory, network entities and recovery work; it does not enumerate every client-local ped. Review actual G-Portal slow queries and EXPLAIN plans before adding indexes. No database server settings are changed.

## Live acceptance checklist
- 2, 5, 10, then 20 simultaneous players: inventories, two users of one chest, trade, shop, bank, licenses, production and gambling.
- Concurrent unrelated license purchases; duplicate purchase attempts on the same account; stalled recovery job.
- Disconnect or interrupt a chip exchange on a disposable test instance. Restart and confirm balances and stakes settle/refund once. Free practice must not write wallet records. Compare cash plus chip balances and escrow.
- NPC service sharing, mounted horse impound, horse return, farm entry, medical and sheriff duty, HUD and needs.
- Repeat after a full restart. Run a 24–48 hour soak on a test environment before public launch.
- Compare p95 query latency, slow queries, scheduler hitching, pending recovery and memory across identical workloads. Aim for responsive menus, no duplicated payments/items, bounded recovery and no sustained growing queues.

These are acceptance tests, not claims that a hosted 20-player soak has been performed. Complex business mutations and coordinated financial settlement intentionally retain serialization for safety. Paid target tournaments remain disabled pending live validation.
