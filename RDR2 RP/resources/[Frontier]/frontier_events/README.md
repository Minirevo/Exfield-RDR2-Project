# Frontier Events V3
Persistent physical incidents and economic news, with a shared leased network-ped scene lifecycle.
## Physical assignments
- Riding accidents: randomized fractures/other trauma, a horse and roadside debris; use the full medical chart.
- Work accidents: one or two patients, randomized deep wounds/foreign objects/organ injuries, workplace props.
- Sick residents: pain/shock/circulatory symptoms in a field shelter scene.
- Public disturbances: multiple actors, brawl before intervention, personality-based reactions; an unarmed main suspect may be warned/dispersed or arrested.
- Wanted suspects: 1–4 criminals, autonomous patrol and flee/threaten/fight reactions, weapon pressure and injury-induced surrender, cuffs, escort on foot, office handover. Identifying a confirmed deceased primary suspect pays 15%; escape pays nothing. Accomplices do not create extra bounties.
- Shop robberies: use actual existing shopkeeper positions, close the store during the incident, criminals aim at clerk, reserve/cooldown and durable NPC theft journal.
- Contraband: discreet contact, bound consignment and delivery.
- Rival intelligence: guarded camp with documents; neutralize or drive off guards, then retrieve and deliver.
- Stolen cargo: stationary cargo wagon and guards; recover and deliver a bound cargo crate.
## Shared systems
82 candidate anchors (including actual shops) across six regions, selected deterministically by incident ID. Coordinates outside shops are provisional, not terrain-tested. Terrain must resolve before actor creation. Actor leases validate models, owner, proximity, routing bucket and network identity. Initial health must be positively observed twice; no zero-health initialization failure is treated as an arrest. Death requires an alive baseline, repeated owner samples with a health decrease and no contradictory replicated server health. Owner samples remain client-originated and not proof against a malicious network owner. Medical simulation uses durable NPC state IDs and the same treatment/operation receipts, examination views, instruments, QTEs and skill awards as player medicine. Successful NPC cases pay the department. No NPC invoices.
Shop fear gains/decay are reused from frontier_outlaw with personality bands and a hold period. Criminal completion applies idempotent gang fame, influence and heat. Economic events select goods or bundles and combine capped active modifiers; legacy events retain fixed commodities until expiry.
## Testing
Pull main and restart the entire server. The event registry upgrades its format_version column; outlaw creates two idempotent outcome tables. Existing unexpired assignments survive; old criminal parcels can still be delivered. Server console (or ACE frontier.events.admin): `eventspawn fugitive valentine`, `eventreset fugitive`. In-game prefix /. Use /events, /eventwaypoint, /cleareventroute, /eventdiscard. Select and mark a physical assignment to stream it; sheriff calls can be accepted through the dispatch board.
## Limitations
Native AI, actual terrain, animation and replication must be tested in RedM. Props and scene-only horse/wagon are local cosmetic objects. Cargo interception currently uses a guarded stationary wagon, not a moving networked convoy. NPC escorts are on foot; mounted NPC transport, ambulance transport, indoor sick-resident beds, stealth-specific objectives, coordinated cross-profession disasters and fully synchronized scene props are not included. Medical completion requires treatment on scene, not hospital transfer. This is a staged physical gameplay implementation, not a claim of live verification.
