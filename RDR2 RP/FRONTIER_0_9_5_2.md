# Frontier 0.9.5.2 — Player experience & balance

**Incremental patch for 0.9.5.1** (a0f40cfb2e90a1e610af03da5a5c23da13dfd835). Stop the RedM server, overwrite ONLY the included resources, then restart. No manual SQL or database reset. Finish current raids before update; in-progress sessions are intentionally cleared by the existing startup logic. Existing loans retain the terms recorded when issued. Furniture and quest IDs already saved in the database remain unchanged.

## Underworld

- A tracked freight target shows a compact status card on the right, outside the lower G interaction menu. On arrival the navigation card disappears and the normal G menu is the only interaction prompt. Active raid status remains visible separately; no duplicate "press G" instruction.
- Camps probe streamed terrain before creating a contact. If a valid floor cannot be found, the contact is not spawned at the provisional height. Its actual settled position supplies the G prompt. A server-side horizontal/vertical bound retains locality.
- Bank and freight minor objectives now take 20 seconds, major objectives 35 seconds. The receiver is selected from existing named contact locations, at least 850 m (minor) or 1,300 m (major) horizontally from the raid. The actual destination can be farther. Handoff unlocks at 60/100 seconds after cargo acquisition and is denied while any crew member has an active NPC law pursuit. At least 12 minutes are provided; longer routes receive more time automatically. The server verifies crew, deadline, destination, pursuit and unlock time; reserve and settlement journal behavior is unchanged. Ordinary immediate-pay store raids and pickpocketing are not changed.
- Cargo prop is attached to an upper-spine bone instead of the ped root. Exact orientation and clearance need verification on male/female characters.
- Gang interface separates Overview, Members, Treasury & Hideout, and Directory; permissions and server routes are preserved. No fake functions or additional gang requirements.
- Quest journal adds **Underworld** (contact, trade, settled bank/freight operation) and **Underground workshops** (authorized station visit and settled batch). Trusted server milestones, no client completion. Gang membership is optional. Track/untrack still works; Quest HUD toggle hides tracked panel without forgetting the tracked quest. Completion hints and animations remain separately configurable.

## Lending

| Loan | Previous advertised cap | New max | New customer (60%) | Term |
| --- | ---: | ---: | ---: | ---: |
| Personal | $100 | $1,500 | $900 | 14 real days |
| Small business | $500 | $5,000 | $3,000 | 28 real days |

Interest remains 10% and 8%; overdue installments continue to block new loans, existing account/company permissions and active-loan limits remain. Personal lending now funds a $250 settlement kit plus starting equipment. New thresholds and terms should be tuned after live economy testing.

## Consumption presentation

- Corrected right skeletal hand bone and separate offsets for bottles, mugs and food. Owner performs the upper-body animation.
- On successful inventory debit the server grants a short-lived cosmetic lease; once the owner actually starts the animation, nearby same-bucket observers receive a matching local attached prop. End, expiry, interruption and unload clear observer props. No extra item effects or client-controlled payouts.
- This is not a live RedM validation of synchronized animation or exact prop offsets. Test with two clients in the same scene.

## Property catalogue

Reviewed all 68 furniture definitions. 45 offer semantically related alternate models. Existing primary props are retained where appropriate. Changed conspicuous mismatches:
- Normal wooden door: `p_door04x` (alternative `p_doornbd32x`).
- Saloon door: `p_doorsaloon02x`, one leaf; place two opposite-facing doors for a double entrance. Barn: `p_door_barn_3m`.
- Stove, grill and decorative stove: `p_stove09x`; fallback iron stove models `p_stoveiron01x` / `p_stove01x`.
- Bottle shelf: `p_sal_shelfset04x`; wall shelf: `p_shelfwall02x`. Alternatives retain a shelf rather than an unrelated prop.
- Card table: `p_tablepoker01x`; prep: `p_tablechop01x`; coffee table: `p_tablecoffee01x`; brewery: `p_still01x`.
- All model loading uses the same item-specific candidate order for preview and streamed objects. If no model can load, placement is cancelled rather than silently spawning a placeholder. Run **/propertymodels** in the client to load-check every furniture definition; F8 reports the actual selected prop or unavailable. It is a read-only diagnostic, not mass spawning.

Sources consulted for model names (not proof of live placement): https://oakandrocks.com/rdr2-prop/ ; https://redlookup.com/interiors/p_door04x ; https://redlookup.com/interiors/p_doorsaloon02x ; https://natives.borderlinerp.com/props?cat=generic&sub=p_door ; https://electron-services.com/models/redm/prop/p_still01x . Bone name reference: https://github.com/femga/rdr3_discoveries/blob/master/boneNames/player_zero__boneNames.lua .

## Live test order

1. Visit Cumberland contact from below and above the terrain; verify no floating NPC, marker and G proximity.
2. Track Valentine freight yard, arrive, verify no overlapping duplicate prompt. Complete a small raid, then a major raid with a second client and an on-duty sheriff. Verify far receiver, unlock delay, pursuit refusal, successful settlement and cancel/disconnect behavior.
3. Quest journal: toggle HUD off, close, reopen and relog; verify tracked quest and separate completion hints persist. Check the two outlaw lines and actual server milestone completion.
4. Gang page: independent, NPC member, player member and leader. Verify invitations, ranks, hideout, treasury, headquarters, and permissions.
5. Apply for a personal starter loan and a commercial loan; verify UI limit, daily installment and existing restrictions.
6. Both clients observe eating/drinking (water, beer, coffee, bread); interrupt by mounting/drawing weapon. Check sack position while walking/riding.
7. Run /propertymodels; place/rotate/open/lock each door, place two saloon leaves, place bottle shelf and new kitchen stations, stream out and back. Verify collision, saved rotation and station links.
   
Local syntax checks and Lua/JS mocks are not a running RedM server. Native streaming, floor accuracy, prop geometry/collision, and networked animation require this live checklist. Changed furniture may need re-alignment when loading old saved placements.
