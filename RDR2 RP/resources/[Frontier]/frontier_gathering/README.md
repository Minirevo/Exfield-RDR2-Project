# Frontier Gathering — review build

This update combines Inventory V2, private six-slot toolbelts, persistent character skills, natural resource gathering, tool tiers/quality/durability, and workshop crafting and repair.

## Deployment
Back up the database and deploy to a test server first. Apply the new frontier_skills/sql/001_skills.sql and frontier_gathering/sql/001_gathering.sql migrations to the server database. Verify the database account can read/write the new tables. Keep all existing Frontier migrations installed. Deploy the changed resources together, not just gathering.

Start frontier_inventory and the existing Frontier dependencies, including property and production, before frontier_skills and frontier_gathering. Start the modified vorp_fishing adapter when using native fishing. Restart affected resources together during maintenance, before accepting players. Disable legacy vorp_lumberjack, vorp_mining, vorp_herbs and vorp_hunting to prevent competing interactions/rewards. Frontier hunting replaces the legacy reward flow, including legacy butcher sales; test the cutover. Existing farming water collection is unchanged.

## Player commands
- /skills: skill ledger
- /gather: inspect/interact with a nearby compatible resource; the prompt also provides the contextual interaction
- /gatherwater prospecting, clay or sand: select shoreline activity
- /fish: native fishing with the native rod equipped, Frontier rod and bait
- /smith pickaxe steel: craft a tool near a completed permitted workshop
- /repair pickaxe: repair a selected/available tool near a permitted workshop
- /gatherrecover: recover a pending gathering reward
- /gathersurvey: administrator survey command (see config and command help)
- frontier_belt_1 through frontier_belt_6: bindable preferred-tool selection commands; no default number bindings to avoid native weapon conflicts

Gathering tools and bait are sold through the existing property general store. Toolbelts are private persistent storage, restricted to eligible equipment, and do not replace the main inventory. Existing items remain in the bag.

## Security and limitations
This is a review build, not a live-tested release. Static map entities cannot always be independently verified on the server; default permissive discovery checks model, distance, action timing and persistent depletion but cannot prove every client-reported tree or rock. Set strictSurvey=true for a public server and survey approved locations. River zones are approximate and need testing. Trees are hidden and replaced with stumps rather than physically animated falling trees. Native models, animation dictionaries, fishing and skinning events need RedM validation. Fish/animal coverage is limited to configured species; fish size and animal quality are not yet fully modeled. Toolbelt shortcuts select a preferred tool, not a physical prop. Existing farm/construction/production professions are listed in the ledger, but their XP hooks remain future work; gathering and blacksmithing are the implemented progression paths.

## Test checklist
- Existing bag/chest transactions, stack splitting, retries, drag/drop and slot changes.
- Private belt: equip, remove, reconnect, weight limits, rejection of ordinary materials and simultaneous transfers.
- Every gathering action: correct tool, cancellation, five-second completion (herbs shorter), yield, wear, full bag, duplicate requests, depletion, regrowth and restart recovery.
- Skills persist by character; duplicate reward IDs never grant XP twice.
- Craft several tiers, check unique quality metadata and repair without losing the tool.
- Native fishing and hunting pay once into Frontier inventory and never also into VORP.
- Verify all new trade and production materials and balance gathering versus house construction.
- Verify legacy farm water, property construction and other existing workflows.

## Gathering input and native catch diagnostics
The contextual key is E (`0xCEFD9220`); `/gather` remains an alternative. Native hunting no longer requires current network ownership for server-confirmed dead animals. Validation checks distance, routing bucket, configured model, death evidence and duplicate claims. `nativeDebug=true` logs precise rejection reasons. `allowHuntingHealthFloor=true` permits a health value of exactly 100 only when max health is higher, the current network owner is the claimant, the client reports death and strictSurvey is false. Disable this compatibility fallback on untrusted servers. This is not equivalent to authoritative proof of native skinning. RedM runtime validation is still required.

## Position and rock detection hotfix
Gathering shares the existing inventory session policy rather than rejecting players using an independent health check. Outdoor bucket 0 is allowed by default; add an outdoor bucket to worldBuckets only if your server intentionally uses it. Do not add property interiors or character-selection buckets. Use /gatherdebug to print client nearby object hashes and server position, bucket and health. If no rock appears, stand beside a rock and run /gather mining; this explicitly searches rock models, including a direct model lookup fallback. Rock centers have an 8m horizontal and 7m vertical reach because many natural rocks have buried origins. All 441 distinct rock models from the bundled VORP configuration are included; some are small scree/stone clusters and may need balancing or removal after testing. Restart frontier_inventory then frontier_gathering together. No new migration. These changes are untested in RedM.

## Equipped tools and recovery
Right-click a gathering tool in satchel/toolbelt and choose Equip tool, or use the belt slot command. The same action puts it away; /toolholster clears selection. Prompts require the correct equipped item and server checks the instance at start and completion. Pan selects prospecting; shovel defaults to clay, /gatherwater sand switches to sand. Knife and rod use native skinning/fishing animations; other tools show a local held prop when their model loads. Skinning gives meat and one Animal pelt. Existing generic hides remain valid. Pending claims are retained and /gatherrecover retries the original transaction; diagnostics distinguish malformed request parameters from SQL rejection. No migration. Native props and SQL recovery still require live verification.

## Server startup regression fix
Repair a malformed UUID function and duplicated source introduced in the equipment/recovery patch. A successful restart must print `[frontier_gathering] ready`. `/gatherdebug` now reports any nearby compatible model, the actual filtered interaction and equipped state on both client/server. Equipment synchronizes during the periodic world refresh as well as immediately on selection. No migration; restart inventory and gathering. Retry saved claims with `/gatherrecover` after startup.


## Gathering interaction overhaul
Matching tools gate prompts. Herbalism requires a sickle; decorative bushes no longer yield herbs or berries. The initial allowlist retains two existing named herb models; further species and berry models need survey. Sickles use the four existing quality tiers and repair paths; crude/iron sold at general stores and all tiers craftable at the anvil. Dedicated sickle prop/cutting animation awaits verified assets. Logging/mining have three stages, panning/clay/sand/smithing two, each 2.8–3.2 seconds plus pause. Herb harvest is 4.5 seconds without QTE. Misses reduce yield/XP. Server validates bounded capture timestamps and calculates score. Tree/plant selection prefers forward targets, keeps displayed selection and automatically turns the character. Stumps use fallback models and ground alignment; native falling-tree animation is not implemented. Fishing/hunting unchanged. No new SQL. Restart gathering, production and shops together with players disconnected. Test actual assets, animations, slopes, plant availability, QTE and multiplayer depletion.


### Tree detection and work props
Logging uses a wider horizontal/vertical origin tolerance, facing preference (not a hard facing restriction), bounded rolling model lookup and optional entity ray selection. Only allowlisted standing models remain eligible. The old 3m cell could mark two adjacent trees depleted together; new tree keys include the model and half-metre origin cells. Matching old depleted/surveyed trees remain respected. Town protection remains in effect. /gatherdebug prints model, coordinates and rejection reasons for nearby detected entities. Large trees with no entity or unlisted models still need live diagnostics; no unrestricted world-geometry harvesting.
Full-sized p_axe02x replaces the hatchet, with the same pitchfork carrying posture used by the bundled lumberjack/mining scripts. Axes/pickaxes swing on the existing QTE input, and crouched scenario tasks avoid duplicate manually attached props. Pose and object cleanup on holster/finish/cancel. No QTE timing or yield changes. Native carry and raycast behaviour still needs live verification.

## Repeatable logging and mining
Trees and rocks remain visible and can be harvested repeatedly without depletion or regeneration timers. Old logging/mining depletion rows are ignored, not deleted. Other resource cooldowns are unchanged. Reward claims, tool checks, needs, skill XP and QTE timing are preserved. The mature-tree fallback accepts the material hash observed at the test pine, matching two forward near-vertical contacts with no readable model; it is client-reported, not independently server-verifiable, and disabled with strictSurvey=true or allowStaticTreeMaterial=false. It may match other static wood surfaces and will need in-game verification. /gatherdebug reports material contacts. The experimental vegetation removal commands have been removed. Restart frontier_gathering after pulling; no new SQL migration.

## Native hunting knife bridge
Equip a working Frontier hunting knife from the satchel or toolbelt. Gathering temporarily supplies the native `WEAPON_MELEE_KNIFE` without creating a second inventory item or forcing it into the player's hand. Use the normal RDR2 skinning interaction. The server still verifies the selected Frontier knife instance and applies wear, rewards and XP through the existing claim transaction. Holstering, switching tools, leaving the character session, death or stopping gathering/inventory removes only a native knife granted by this resource; an already-present native knife is not removed. Test native skinning and cleanup in RedM. No SQL changes. Fishing is unchanged.

## Native skinning pelt cleanup
After the server successfully completes a hunting reward, it acknowledges the matching animal network ID. The client waits briefly for the native carried pelt, verifies it is a pelt and not an animal, and removes only that captured entity if it is still carried by the same player. No cleanup on rejected rewards; no change to inventory items, fishing, tool wear or XP. No SQL migration. Verify in RedM that the native skinning animation finishes and the pelt disappears from the hands, while the carcass remains.

## Sickle detection hotfix
Adds a curated 14-model wild-herb allowlist (existing two plus selected models from the bundled VORP herbs configuration), with the same model-to-reward mapping on client and server. When the normal scan finds nothing, a sickle triggers direct native model lookups within the existing reach. All outputs remain gather_herbs and use the existing depletion, skill, work and employment rules. Arbitrary plants, trees and cultivated crops are not accepted; strictSurvey still applies. These VORP model aliases are not verified as actual botanical species or live assets. No SQL change. Test both a personal and an employer sickle near eligible vegetation; /gather herbalism and /gatherdebug help diagnose remaining missing models. No live RedM test performed.
