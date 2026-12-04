# Frontier Character Ledger
The Character wedge in the existing TAB wheel opens the western ledger directly on release. No additional keybinding is required. `/frontier_character` remains a fallback.

## Install
Deploy the whole PR together: new `frontier_ui` and `frontier_character` plus updated wheel and connected resources. Dependencies start the two resources automatically; if the server lists explicit ensures, add `ensure frontier_ui` before the other Frontier UIs and `ensure frontier_character` after core and before wheel. No SQL migration is needed for this feature.

## Design
The ledger has eleven working navigation pages, shared procedural wood/leather/brass/parchment materials, responsive layout, real character summaries and persistent local UI scale/hints. Inventory, regional trade (/handel), business, contracts, employment, property market/management, stable, wagons, documents, medical and bank management open the existing authoritative NUI rather than duplicating financial and inventory logic. Connected screens receive a dedicated return button only when launched through the ledger; Escape remains the regular close action. The existing management screens are separate NUI surfaces and their original controls/layouts remain intact; the shared return button uses the new style. The ledger only requests its selected section and has no database polling loop. The header's balances are fetched with the Character page. Company contract and transport details remain in the authoritative management screens, not the personal summary.
 
## Commands
Legitimate fallback commands are retained for testing and recovery. The old wheel diagnostics and employment debug/NPC recreation commands are off by default. To enable these **local developer diagnostics** on a test server, set `setr frontier_dev_commands 1` before starting the wheel and employment resources. This is a development toggle, not a permission boundary; never use client convars to authorize privileged server actions. Existing admin/recovery permissions are unchanged. A complete audit of all server-side developer commands remains separate.

## Live smoke test
- Load a character; hold TAB, select Character and release. Check identity, cash, bank and local needs/medical status.
- Select each page and verify actual data and empty/error states. Check professions and documents, and confirm document presentation still requires a nearby recipient.
- Open Trade, Inventory, Business, Freight, My Jobs, Property, Stable, Medical and Banking through the ledger. Test return button and Escape. Try location-restricted screens away from their location; server-side checks must still deny physical actions.
- Check an ordinary character cannot see unauthorized company licenses or another character's records.
- Switch characters; verify no old character info. Test a late response and disconnect/rejoin. Confirm native control/focus returns after ESC, NUI resource restart and failed launch.
- Confirm scale and hints persist, that diagnostics are not registered with default config, and that no new polling occurs while the ledger is closed.

## Direct inventory and storage
- Selecting Inventory in the Character Ledger opens the satchel immediately; no intermediate page. The return button restores the previous ledger page.
- Placed storage furniture opens the inventory with the chest and satchel side by side. First use by a property owner creates a personal storage registration; existing registered chests keep their owner, contents and access rules. Sales counters retain their retail UI. Camp chests and saddlebags keep their existing direct access and ownership.
- The chest header shows its owner; an eligible personal chest can be linked to a company with existing property stock rights and the appropriate company permissions. Empty it and unlink any active storage dependencies first. The confirmation changes ownership, not item contents. Company reassignment and unregistering remain business administration operations.
- The character overview displays the age stored in VORP, not an inferred birth date. Unknown age is shown as not registered. Restart the server so existing character sessions reload the provider data.
- Smoke test: direct satchel opening/return; first placed chest, existing personal and company chest, unauthorized player, full chest and empty chest link, denied company without a grant, after-link stock permissions, sales counter UI, and reconnect with saved age. No new migration is required.

## Frontier Gazette
Newspaper is a normal ledger tab with scrollable global and town editions. Local edition defaults to the nearest configured town; all ten editions may be browsed. Each edition returns the latest 20 public articles on opening or refresh. No background polling. Database table is created automatically if permissions permit; otherwise apply sql/001_gazette.sql. The server-only export is available to future event resources:
```lua
exports.frontier_character:PublishNews({
 key='event:unique-id:started',region='valentine',category='trade',
 headline='Local grain demand rises',body='Merchants report increased demand for wheat.',
 expires=os.time()+3600
})
```
Use region='global' for territorial news. Valid categories: general, trade, imports, exports, medical, law, weather, town, industry, agriculture. Keys are stable and duplicate publication is ignored. Publish public information only; do not include private dispatches or criminal identities. Expired notices remain readable as concluded reports. The future random-event generator is not included in this change.

## Spieler-Wiki (Deutsch)
Open TAB → Character → Wiki (or /frontier_character). 16 categories and 38 articles, German explanations with the current English menu names. Search across article titles, commands and descriptions; no server or database request, no permission changes. The guide is bundled in html/wiki.js and should be updated with future gameplay changes. No SQL migration. Restart frontier_character; reconnect if the old NUI is cached. Run node tests/wiki.cjs from the resource. Live NUI layout still needs verification.
