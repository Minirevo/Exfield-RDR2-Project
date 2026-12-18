# Frontier 0.9.4 — release verification

## Offline tests (passed)
Run in the complete server source root after applying the package. Requires Python 3, liblua5.4 and Node.js; no RedM server required.
- `python tests/run_lua_test.py tests/094_crime_death_mock.lua`
- `python tests/run_lua_test.py tests/094_mount_mock.lua`
- `python tests/run_lua_test.py tests/094_npc_law_mock.lua`
- `python tests/run_lua_test.py tests/094_rules_market_mock.lua`
- `python tests/run_lua_test.py tests/094_social_mock.lua`
- `node tests/094_social_ui.cjs`
- Previous 4 Hospitality Lua, Hospitality UI, quest server/UI and localization tests (8 suites): all passed.
- Lua syntax and changed JavaScript syntax checked separately.

## Live RedM checklist (not run)
- [ ] **Character:** create nickname of 3 characters; reject 2. Die and respawn in custom clothing; appearance and tint should match before death. Toggle German/English; inspect production job selection, production QTE/tabs, employment, stable, wagon freight, warehouse, trading stock, bank and wiki.
- [ ] **Law:** bump a pedestrian without attack input; no assault/wounding. Intentionally strike a civilian; verify correct crime report. Test town patrol pursuit at two stars and armed response at four/five; reduce the level and confirm redundant NPCs disappear. Confirm death with no existing profile but pending shop report; no wanted appears after respawn. Repeat with an active bounty; stars disappear and outstanding bounty stays payable at the office. Commit a new offence after respawn and confirm it is reportable.
- [ ] **Horse theft:** ride an unobserved wild horse and verify no NPC-theft report. Observe a synchronized NPC on a horse, then mount it and travel more than seven metres; should report horse theft. Repeat with registered own horse, allowed ranch/company horse and unauthorized horse. Test with two players and check F8 for native errors. Local non-networked horses remain a limitation.
- [ ] **Casino:** use actual Poker and Dice prompts (including near the prompt range edge), then test both public and property venues. Create lobby, join from second player, start, draw 0–3 cards, check both private hands and public result. Check balance/commission and repeat several times. Leave lobby (refund), leave active hand (fold), disconnect both before next tick (refund), close/reopen menu during a pending action and create a fresh round. Try late round ID and malformed draw. Test dice vs house repeatedly without refreshing.
- [ ] **Economy:** empty retail water/bread stock and check restoration to 60% roughly 2–3 minutes later at normal regional supply. Prices should still respond to stock and event modifiers. Confirm primary/wholesale quantities do not receive this accelerated refill. Check credit changes as savings pass thresholds and overdue loan is caught up.
- [ ] **Controls / NPCs:** G selects the displayed nearby target only, native E still works, no G interactions while driving a wagon. Test pin/cycle while moving and /frontieruireset (F8) while a ledger is open. Verify Eagle Eye/Dead Eye disabled across respawns. Check distinct law NPC spawn points and no recurring overlapping hospitality patrons.
- [ ] **Regression:** follow the Hospitality, Quest and localization checklists included in this archive; test persistent door state, manual player tickets, NPC purchases, job/production/freight and pet/horse functionality. Record `frontierdbstats` with players active; compare to the prior baseline, not to an empty server.

## Rollback
Stop server and restore prior files and database backup together if needed, especially if updating from an older pre-Hospitality social storage schema. Do not delete live receipts, payments or escrow rows to work around a bug.
