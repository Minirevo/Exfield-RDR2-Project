# Frontier 0.9.5.1 — Underworld usability hotfix

Incremental patch for 0.9.5 (865b12f08d5aa2c4ffa2bb8f79fcc4a747d7f417). Stop the RedM server, overwrite the included resource files, and restart. No manual SQL migration or database reset is required; new freight reserve rows are seeded by the existing startup logic. Old unused freight reserve rows are intentionally left alone.

## Bank test
1. At an existing managed bank, use the existing clerk compliance interaction and select **Small bank raid**. It starts the timed robbery immediately, not a second lobby. Remain in the displayed objective area until the cargo is secured.
2. Follow the GPS route to the named existing underworld contact. A distance, objective name, and gold ground cylinder guide the player. Press G to deliver; /underworldready is an explicit fallback. The server validates the position and active session.
3. Major raids still require an established gang, at least two members and a real on-duty sheriff. Recruit at the bank, then the leader presses G (or /underworldready). The HUD shows crew count. Only the active objective receives interaction priority; ordinary interaction ranking remains unchanged.
4. Verify the small raid, major crew recruitment, delivery/abort, duplicate-payout prevention, reserve cooldown, bank closure/resumption, and NPC response with at least two clients.

## Freight test
- /outlaw > Operations > Freight depot raids lists the existing Valentine and Blackwater freight yards and Emerald Ranch depot (locations reused directly from the Frontier logistics config).
- Select **Track freight depot**. The ledger closes and a named destination with distance, map route and gold ground cylinder persists until arrival or cancellation (/underworlduntrack).
- At the freight depot choose **Raid freight cargo** via G or via Operations. Actual depot proximity is checked server-side. Small raids begin immediately; major raids use the crew lobby. A locally streamed cosmetic crate uses the existing logistics asset.
- This is a stationary freight-depot encounter, not an actual train or moving carriage. Provisional field anchors are removed. Live RedM validation of terrain, crate placement, marker visibility and GPS routing is still necessary.

## Property cases
- Civilian: /outlaw > Witness reports; when near another player's currently active illicit workshop, report it or use /reportworkshop. No remote report, no self-report, and normal production creates no case.
- On duty: /sheriff > Property investigations. The cases show suspicion, independent witnesses, distance, warrant status and a button to track the observed workstation. New cases store its actual location; existing cases resolve the original fixture when it is still present.
- An officer can also record a nearby observed workshop directly (50 suspicion). Existing evidence rules are unchanged: one independent witness plus inspection, or three distinct witnesses. The Sheriff rank issues warrants; deputy or above executes. Mark the workstation, travel there, then reopen the property tab. Inspection requires proximity to active illicit work. The original NPC warrant-response and offline-protection rules remain.
- The exact suspicion score is a law registry value, not a public outlaw meter. The witness view indicates whether observable activity is nearby.

## Verification
Local Lua/JS syntax checks and regression mocks passed, including real server-module crew and settlement state, mocked native GPS/marker routing, authoritative case and fixture checks, and mocked outlaw/sheriff UI. Not tested on a running RedM server or real MySQL instance. Follow the live checklist above and capture the actual client/server console error if any stage fails.
