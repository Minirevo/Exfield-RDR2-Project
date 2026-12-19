# Frontier 0.9.6.1 — Furniture editing hotfix
Base: tested 0.9.6 (c6ab1e1188ebb85465acc76ef92b4b96bab8fad9). Incremental only, no database migration.

- Stand next to a placed object on a property where you have Furnish permission. Select its normal G interaction **Manage furniture · Move or pick up**. If the object is a functional chest, counter, station, table or door, scroll through the existing interaction choices to select Manage furniture; the ordinary function remains available.
- The compact property menu lets you move the item without paying again or confirm pickup to inventory. No trip to the camp is required.
- The placed-furniture ledger now has search, actual distance, nearby management and a map route for distant objects; it sorts by distance. Selecting a distant furniture marker closes the menu so you can walk there. Existing /propertyfurniture opens the ledger from an authorized plot.
- Moving starts at the saved coordinates/height/rotation (without automatically snapping it onto a floor or furniture surface). The original is temporarily dimmed locally, remains collidable, and is restored upon confirm/cancel. The original property record changes only on validated confirmation.
- Server rechecks permission, plot, proximity, listing and fixture/station registration. A concurrently relocated or newly registered fixture cannot be moved using a stale preview. A failed inventory return leaves the object in place; full inventory gets specific feedback.
- English and German interface labels. No changes to the catalogue, models, production recipes, existing doors, saved properties or business storage.

## Test
1. At camp, select Furniture → Placed furniture, search a distant chair, mark it and walk there.
2. Look at it, press G, Move furniture, adjust and confirm; open again and confirm pickup. Check the original kit in inventory.
3. Cancel a move on raised furniture and verify position and opacity are restored.
4. Test for a member with/without Furnish permission, a registered vs unregistered chest/station, and a full inventory.
5. Scroll through interaction targets at functional furniture; normal use is preserved.

All 27 local regression tests pass. Live positioning, prompt visibility and game controls still require a RedM client test.
