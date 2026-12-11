# Frontier — Living World Update (development)
Base: 7433298fa84cc9614f561f8d39da7f8a7fbabb01. This is a cumulative overlay for the working NPC Rescue V1 build, not a complete server installation.

## Installation — one maintenance window
1. End active freight shifts if practical, stop the server, back up resources and the database.
2. Extract this archive into the server root, so resources/ merges with the existing resources directory.
3. Apply resources/[Frontier]/frontier_jobs/sql/007_freight_pay.sql to the existing Frontier database (after migrations 001–006). The procedure is replaced; existing contracts and receipts are preserved.
4. Start the server once. No new resource ensure entries required.
5. Keep the prior resources and original 006 procedure available for rollback. Restore affected files and the previous procedure from backup if needed.

## Included
- Incapacitated HUD: dispatch status, nearest available medic distance, alert and give-up actions, existing 300-second timeout. Actual provider death remains terminal and uses existing respawn flow.
- NPC rescue pain tonic: same temporary relief as normal medication, included in existing rescue bill.
- Shared city patrols: Saint Denis 3; Valentine and Blackwater 2 each; smaller cities 1. Uniformed law models, proximity reporting, firearm display offence for an otherwise unwarranted civilian. Patrols only exist in active areas.
- Wanted response: 3 stars one nonlethal pursuer, 4 stars two armed pursuers, 5 stars three. Three-star arrest uses sustained close proximity and existing custody booking (5 minutes); not a physical lasso/escort simulation. Existing player officer duties remain exempt.
- VORP clothing/beauty/barber payment callbacks now debit Frontier cash, with restricted server export. Existing price configs preserved. Legacy appearance-save atomicity and complete cosmetic price validation are not redesigned.
- Permanent freight hourly rates $18/$24/$30, $60 shift escrow, $1.50 courier bonus or 30% freight reward ($1.50–$5). Temporary contracts $12 per two deliveries. Rates apply to new shifts. Example: 5-minute assistant courier earns $3, paid at shift end.
- Employment freight pickup/drop-off blips and world markers, 18m interaction reach and stationary wagon within 35m of destination. Physical crate carrying deferred.

## Live acceptance checklist
- Become unconscious, alert a medic, verify NPC and player call acceptance, distance and give-up lock; wake and verify pain relief and HUD disappearance. Test actual death separately.
- Two players in same town: confirm patrol counts are shared. Draw/holster firearm, commit one minor offence near patrol; confirm no star spam. Test ordinary witness behaviour out of patrol range.
- Test 3-star pursuit and booking, 4/5-star reinforcement count, escaping/despawn, NPC deaths and reconnect/ownership migration. Native navigation, combat, model appearance and blips require live RedM validation.
- Test clothing and barber purchase with sufficient/insufficient Frontier cash. Confirm appearance saves, the legacy VORP balance does not change and the correct cash is debited.
- Start new freight shift, collect/deliver using blip and world marker, test near/far acceptance, end shift and verify wage receipt. Test duplicate settlement.
- Watch server resource monitor and DB stats with several players. No live multiplayer benchmark is claimed.
