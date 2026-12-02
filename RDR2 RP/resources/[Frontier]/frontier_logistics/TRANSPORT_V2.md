# Transport V2 — weekend test build

Stop FXServer and back up the database. Apply existing migrations, then
`sql/migrations/003_transport_stables.sql` (if not already applied) and
`sql/migrations/004_transport_v2.sql`. Restart all resources together. No wipe.

## Player flows
- Public horse boarding remains free and unlimited; private capacities are 2/1, 6/3 and 12/6 horses/wagons. Private feed uses hay. Horses mature but do not age to death. Incapacitated horses can receive paid recovery treatment at a public stable.
- G interaction opens stable management; horse and wagon pages are linked. Owners may name private stables, configure a clear spawn point and open a public dealership.
- Buy the validated supply wagon alone or with a team. Assign owned draft horses separately. Multiple owned wagons are supported. Store a wagon with its assigned team; private spaces must fit both. Public repair and workshop repair are available. Paid transfer moves the stored wagon/team; active freight blocks transfer.
- List empty wagons and eligible horses for public sale, optionally targeting a buyer's server ID. Private dealerships can also list sales and rentals. Private sales deliver to a supported public yard for buyer access.
- Public rentals include a team: $2.50/real hour plus $15 refundable deposit for the supply wagon. Choose 1, 2, 4, 8 or 24 hours. Private dealers set their own rate and deposit. Rent as a character or authorized company. Extend before expiry; overdue vehicles are not despawned. Return empty, with no active freight, to the issuing private dealership or a public freight yard for NPC rentals. Unused full hours are refunded; late fees (capped at 720 hours) and condition loss are deducted. Additional debt must be settled. Private provider payment is journaled at return.
- Mounted horse/wagon HUD is contextual. Vehicle and horse native behavior requires live validation.

## Test checklist
1. Start cleanly after migration. Buy, deploy, board, transfer and retrieve a team; verify both private capacities and cargo preservation.
2. Rent, extend, return unused, return after deployment; check early refunds, overdue/damage debts, company accounts and private provider payout. Try returning loaded or assigned freight.
3. List and cancel a sale, buy with another player/company, retry during restart; check legal ownership and bank receipts exactly once.
4. Configure private dealership and spawn, test visitor access and unauthorized edits; check property move/demolition/foreclosure guards.
5. Incapacitate a horse, recover it, remove/refit tack, feed privately; inspect HUD.
6. Verify existing freight contracts and regional market counter purchases.

## Limitations
Only the previously validated supply wagon is enabled. Other model prices/rental settings are staged but native harness validation is outstanding. Five public horse-only sites do not offer wagon deployment. Private stable tiers share an exterior shell. Horse and wagon screens are linked, not a fully merged NUI. Native automatic wagon destruction remains disabled until safe detection is verified. Full RedM multiplayer testing is outstanding.
