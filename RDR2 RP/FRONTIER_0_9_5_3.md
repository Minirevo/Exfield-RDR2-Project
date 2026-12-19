# Frontier 0.9.5.3 — Furniture hotfix

Incremental update for **0.9.5.2** (35fe80ab4e6f59820efd2141485036b748d994c2). Stop the server, overwrite the included resource files, restart. No SQL changes. All item IDs, functions, prices and the other 63 furniture primary models remain unchanged.

## Five unavailable entries

Based on the live /propertymodels report (63 loadable, 5 unavailable), candidates were replaced for these entries only.

| Item | Primary | Alternatives, in order |
|---|---|---|
| Wooden bench | `p_bench03x` | `p_bench06x`, `p_bench15x`, `p_bench09x`, `p_bench18x` |
| Saloon bench | `p_bench15x` | `p_bench06x`, `p_bench17x`, `p_benchnbx02x`, `p_bench03x` |
| Upright piano | `p_piano02x` | `p_piano03x`, `p_nbmpiano01x`, `p_nbxpiano01x` |
| Woven rug | `p_ambfloorrug04x` | `p_ambfloorrug02x`, `p_ambfloorrug05x`, `p_ambfloorrug06x`, `p_ambfloorrug01x` |
| Wall clock | `p_clock06x` | `p_clock09x`, `p_clock10x` |

These are RedM/RDR2 catalogue candidates, not verified in the running server. Check shape and wall attachment on clocks, seating height/clearance on benches, and rug floor alignment. Saved entries with obsolete primary names can now also try the current primary model before its alternatives, retaining saved coordinates and heading. Re-align an old placement if a different prop has a different origin.

## Collision streaming

The four reported collision warnings concern successfully loaded models, not the five unavailable items. Previously every placed prop blocked its placement loop for up to 1.5 seconds while waiting for collision before creation. Now completed props request collision without blocking placement and retry near the player. A warning appears only after eight seconds of pending nearby collision, with backoff to five-second requests; recovery is logged separately. Ghost previews remain non-colliding. Existing completed props keep collision enabled. A native readiness result is not proof of actual physical collision mesh behavior.

## Live retest

1. Run `/propertymodels retry` — only the five changed entries; send the names/unavailable results from F8. Full `/propertymodels` remains available.
2. Place the five revised items. Check visual geometry and alignment, then stream away and return.
3. Stand near the wooden chair, chest, card table and canvas shelter for at least eight seconds; try walking into the solid parts. Run `/propertymodels collision` to report unique nearby spawned models' collision-native readiness. The diagnostic is read-only and creates no props.
4. Send any persistent unconfirmed collision messages plus whether the actual prop can be walked through.

No other resources are changed. Local Lua/JS mocks test logic, not actual RedM model streaming or collision geometry.
