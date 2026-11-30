# Employment V2 — mining and timber pilot

## Install
Stop FXServer. Apply `frontier_jobs/sql/002_employment_v2.sql` once after all existing Economy V3 migrations (including `100_auction_rivalry.sql`). Pull all changed resources and restart the server. Existing jobs, personal equipment, balances, stock, auctions and player-company memberships remain intact.

## How to play
- Visit the existing Annesburg mining foreman or timber-yard foreman (use the employment board GPS). Sign a permanent or temporary contract at the workplace. The timber foreman uses the existing hiring location, even though its economic employer is Strawberry Sawmill.
- Open Character Ledger > Employment > My jobs, or `/myjobs`. Select Employment V2, then Enter duty. An eligible company tool is automatically equipped if no weapon is drawn; otherwise holster your weapon and choose the first tool-wheel slot. The equipment is a virtual entitlement, not an inventory item. It cannot be sold, dropped, transferred, stored or damaged.
- Mine or fell trees anywhere that ordinary gathering allows. Use the existing QTE. Actual output goes straight into employer bulk stock; the usual resource/XP notification reports employer output and bonus. Other gathering/blacksmithing is unavailable during the shift. End duty from the same menu.
- Permanent work earns 120–220 cents per verified hour plus demand bonuses. First position is open to beginners; higher vacancies require skill and reputation. Promotions at the foreman do not incur a termination fee. Early resignation costs up to one hour of the position's base wage, declining to zero over two verified hours. Fees are paid from cash.
- Temporary assignments require 25 wood or 30 total mineral units; pay 120 or 150 cents on completion. Partial progress can survive ending a shift; no partial completion payment. Inactive temporary contracts expire after 24 hours when no shift is outstanding.
- Multiple permanent/temporary contracts may be held, but only one funded shift (or legacy active job) can be worked. Each permanent shift reserves $6 of employer money; start a new shift when the cap is reached. Temporary shifts reserve their fixed reward. Unused escrow is returned and earned pay goes to cash. Verified work counts intervals between successful actions, capped at five minutes; 15 minutes without a completed action ends duty. No offline/idle-only wages.
- The scheduler subtracts employee-produced units from the corresponding NPC source's next scheduled production window. Remaining output uses existing capped automatic generation. Copper and gold ore from mine employees enter the existing Annesburg metals stock. No individual NPC worker, equipment replacement or maintenance simulation.

## Regression checklist
1. Visit both foremen, hire a novice; check higher ranks and vacancies. Accept both employers; verify simultaneous duty is rejected.
2. Enter mining duty, equip/holster/reselect the virtual pickaxe. Verify personal belt and satchel unchanged; no drop, trade, storage or wear. Gather coal, stone, iron, copper and gold ore. Employer stock rises and XP is granted; no material enters personal inventory.
3. End duty, check actual cash and bank ledgers, employer bank and unused escrow. Confirm virtual tool disappears and personal tools work normally. Verify personal gathering off duty, old accepted jobs, inventory sorting and transfers.
4. Sign and complete a temporary contract; verify quota and exactly one cash payout. Pause/resume partial work. Verify idle/disconnect/restart settles earned wages without duplication. Use /gatherrecover if a claim is pending.
5. Check resignation fee at zero, intermediate and two hours of verified work; verify promotion preserves progress. Insufficient cash must refuse early resignation without deleting contract.
6. Run marketv3stats; verify source jobs continue and employee output offsets automatic source output. Verify purchases, auctions and freight still operate.
7. Test a full employer warehouse and exhausted wage budget: action should refuse rather than grant personal resources. Live MariaDB and multiplayer tests are required before wider rollout.

## Scope
Initial implementation is mining and logging. Other jobs and player-company recruitment/task postings remain on the existing system. Farming, ranching, manufacturing and freight employment require dedicated integration, not copied gathering logic. No broad rewrite of Economy V3. Rates, positions, equipment quality, stock limit and wage budget are initial balancing choices. The first 15-minute source window is based on actual player harvest timestamps, not forecasts of future production. A pending gather claim is retained and can defer settlement until recovery.
