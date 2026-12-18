# Frontier 0.9.5 — The Underworld

**Incremental update for Frontier 0.9.4 (commit 909299c80e9930be379878a6710a475d1dc17cc3).** Do not install directly onto 0.9.2 or the unmerged main branch. Back up your database and resources; stop the server, overwrite only the included files, restart. No resources are deleted. The four new fo_ tables and railway reserves are created idempotently at outlaw startup; no manual SQL migration is required if the existing database user has CREATE permission.

## Bank and railway freight
- At a bank, intimidate the clerk until the existing compliance interaction appears. Select small or major raid. In the lobby, other members of the same gang can join at the marker. The leader uses G to begin.
- Minor operations allow independent players, or gang crews (up to 4). Major ones need 2–4 same-gang members, at least 100 gang fame and a real sheriff on duty. Crew stays at the objective while the timer runs. Deliver cargo as a crew to the marked receiver within five minutes.
- All cargo is session-bound; the local sack is cosmetic, not a transferable inventory item. The reserve, witness reports and crew reward shares are journalled in one transaction at commitment. Only successful delivery releases payment. A failed operation does not refund the consumed reserve. Disconnect, detention, incapacitation or resource restart aborts undelivered jobs. Once delivery commits, payment is retried by the original idempotent journal if needed. No player bank savings are touched.
- Railway freight encounters are stationary, configurable freight points on existing provisional scene anchors. Find them in /outlaw > Operations and select a marker. Actual synchronized moving trains and train carriages are not included. Validate each anchor/prop in RedM before opening the server to players.
- Bank customer service is suspended while a committed raid is underway, and resumes on completion/failure. Ordinary shop robbery mechanics are unchanged.

## Underground business and investigations
- Acquire fictional workshop supplies from an underworld contact. Place a normal property brewery, apothecary, carpentry or gunsmith station. Stand next to it and open /outlaw > Workshops. The recipe list is station-specific, and uses the existing skill bonus and durable inventory transaction. Collect at the original fixture. Legacy 0.9.4 queued jobs can still be collected at the contact.
- Current implementation uses the existing **outlaw timed job journal** at real furniture, not the regular production QTE/employee automation system. Production requires a player's work rights. It does not generate passive NPC income.
- Being on a property or being a gang member is not evidence. A nearby player (within four meters of a genuinely active job and a present authorized operator) can submit a witnessed report from /outlaw > Investigations. It does not create an immediate wanted record. The server independently checks both participants. This is proximity verification, not a fully simulated line-of-sight system.
- On-duty sheriffs see case locations in Investigations, can mark a property, inspect live work, issue a warrant (one witness plus inspection, or three distinct witnesses), and execute it in person. Evidence expires after 30 minutes. Warrants last 30 minutes.
- If no player sheriff is on duty, an existing warrant and a present operator can trigger a 30-second NPC warning. If they remain, the unfinished job is interrupted and the sheriff crime registry receives a verified offense. The existing capped NPC law response leases can then dispatch officers to the operator. No offline raids, property destruction, arbitrary chest confiscation, or blanket wanted flags. Already-settled goods and materials in storage stay untouched.
- The NPC fallback is intentionally limited to an already-issued warrant. NPCs do not independently invent evidence or autonomously issue warrants.

## Gang camps and HQ
- Five additional remote contact camps, using existing event-site coordinates, with locally streamed contact peds. Original contacts remain usable. Camp and railway props/peds are presentation only and are bounded to one local scene.
- Player gang leaders can register their owned property camp as headquarters from Gangs. Members can mark it; rank 2+ members with property storage rights can use the existing shared gang hideout inventory at headquarters as well as the gang home contact. Existing gang roles, diplomacy, influence and treasury remain intact.
- Independent players may now take existing criminal world events as well as smaller robbery activities.

## Focused live-test checklist
1. Solo small bank: lobby, start, timer, cancel, repeat after cooldown; test bank service blocking during raid and returning afterward.
2. Major bank: one player rejected; second same-gang member joins; active sheriff required; test escape, exact combined payout, different gang denied, lost sheriff/crew/disconnect abort. Confirm a repeat delivery cannot pay twice.
3. Railway: verify all three stationary freight anchors, ground height, local props and receiver routes; test small and major, ride to receiver, luggage visual & cleanup.
4. Production: correct/wrong recipe per station, outsider denied, missing supplies, inventory full, moved/removed station, restart pending job, collect twice. Test legacy pending craft.
5. Property: no crime for normal workstation use. Try distant fabricated reports; witness report from near live illicit job, duplicate witness, independent witnesses, sheriff inspection, warrant expiry, officer search, absent operator protected, NPC warning then leave/stay, player sheriff returns. Confirm the NPC response only uses wanted logic and is bounded.
6. Gang HQ: leader/non-leader check, property rights, transfer/sale/removal, old hideout inventory preserved.
7. Test both language settings, G interaction list, /outlaw, map marker, session cleanup, resource restart and database failure.

## Verification
Local Lua/JS syntax and the existing mock regression tests plus new crew/settlement/evidence mock tests are run. RedM natives, Cfx streaming, real MySQL schema/transaction behavior, and terrain anchors require live-server testing. This is a staged test release rather than a live-certified build.
