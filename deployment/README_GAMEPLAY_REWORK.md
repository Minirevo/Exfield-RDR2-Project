# Frontier Gameplay Rework — staged release candidate

Base: c3ec8c78 (horse hotfix). Stop FXServer, back up resources and database, then extract the resources folder into server-data. No SQL import or new resources. Restart the entire server. Test with two players before public play.

## Changes
- Medical: clinically eligible procedures do not require a fixed sequence or prior assessment for medics. Dirty closure retains contamination, infection risk increases over active online ticks, severe infection can become critical. Small cuts and bruises may escalate on repeat injury. Tourniquet application/removal, new supply, and emergency bread/water actions for conscious patients. Injury model remains session-local, as before.
- Movement: only frame-local sprint restriction on foot for injured legs or severe weakness; no walk speed multipliers, movement clipsets, weapon recoil/accuracy/damage modifiers. Both-arm firing restriction OFF by default. See frontier_medical/config.lua.
- /giveup after 300 seconds of unconsciousness, subject to treatment, dispatch and custody restrictions. /medicappoint SERVER_ID on|off (console or medical administrator) adds character-based access. Quick wheel opens medical desk.
- /medictransport load SERVER_ID and /medictransport unload SERVER_ID (on-duty medic, stopped registered horse nearby, unconscious unrestrained player). Experimental attachment requiring live multiplayer verification.
- Sheriff: fixed rank equipment permission matrix in Personnel, new purchases and weapon draw checks; previously drawn weapons/paid orders are not revoked. Immediate custody controls moved out of office screen; H contextual menu remains. NPC escort hold/follow/load/unload actions on a registered horse.
- Robbery event durable journal and shop reservations, cooldown. Physical NPC events continue to reset on restart.
- Regional buybacks and broader local goods catalogues. New NPC employment contracts +50% base wages/rewards, higher shift budget, bounded NPC reserve funding with receipt key. Existing contracts unchanged; player-owned businesses still pay from their own balance.
- Unfinished: native lasso capture, persistent department-owned horses, final production location changes, richer injury animations and complete recruitment UI. Wound preview guard is a targeted fix, not live verification. Native civilian reactions and horse transport remain live-test items; existing custom shop fear already excludes on-duty officers.

## Test order
1. Login, walk, sprint, draw/holster/reload, mount, climb, then repeat with arm injury, leg injury, splint and healing.
2. Medical chart, contaminated closure, disinfect, tourniquet and removal; test food and water using actual inventory.
3. Two players: unconscious horse transport, dismount, wake, disconnect; then NPC and cuffed-player transport.
4. Trigger a shop robbery, confirm no duplicate, complete/expire, confirm shop reopens.
5. Start a new NPC industrial job, complete a task, check pay and receipts. Sell raw meat at a butcher; compare regional prices and capacity.
