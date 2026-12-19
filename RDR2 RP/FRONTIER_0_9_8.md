# Frontier 0.9.8 — Unified ledgers & usability

Incremental update from Frontier 0.9.7 (bd0cf48270a9a33ee2e447d6372c1675d4afd6ab). No new gameplay, economy rules or SQL migration. Existing western materials, permissions, interaction distances, live previews and purchase mechanics are retained.

## Shared navigation

The shared `frontier_ui/workspace.js` and `workspace.css` organize section buttons by task. Sidebars use expandable groups, with a section search in large ledgers. Active sections are highlighted. Search and title descriptions work in English and German; stable tab IDs avoid relying on translated strings. Existing action callbacks and disabled/hidden states are preserved. The framework never sends a gameplay request itself.

Menu audit:
- Character: personal affairs, work/company tasks, world/help.
- Business: company, operations, records; new on-demand establishment directory (retail permission) with GPS marking and nearby counter opening (server distance check).
- Hospitality: service, management, setup and records; dedicated events page, attention states, clear event requirements, appropriate customer-only tabs. Existing food-order purchase UI is retained.
- Horse and wagon: transport navigation; registry separates owned wagons, buy/rent, marketplace and freight. Existing horse and freight UI handoffs remain separate resources, not a merged server system. Horse retrieval requirements and advanced registration/equipment sections are clarified.
- Bank: money, business services, separately accessible statements. Economy terminal: common action and navigation conventions.
- Property: building/construction/furniture versus member, finance and settings groups; overview shortcuts use stable IDs.
- Jobs: current work, find work, recruitment, records. Farming: daily work and management grouped.
- Production/workshop: make/collect versus workshop/maintenance sections.
- Sheriff: duty and field work, investigations, administration. Outlaw: operations first, gang affairs and records.
- Medical: patient, treatment and hospital departments. Trade: market, delivery and records.
- Skills: practiced professions and highest skill on the overview; retains search and detail pages.
- Inventory: clarified empty inspector; existing item drag/drop, equipment, storage and actions retained.
- Admin, model lab and wheel/documents: shared readability and focus conventions; preserve specialized controls. G interaction prompt is more legible without moving or adding prompts.
- Dedicated storefront `frontier_shops`, shop catalogs and checkout behavior are left alone. HUD, fear/gathering/production gameplay feedback and other non-menu overlays are not redesigned.

Install changed files only, then restart server/resources (shared UI first). No manual database import.

## Recommended smoke test

Check English and German, at 1280×720 and 1920×1080.
1. Open personal and company ledgers; use grouped section navigation and search. Confirm role-restricted sections and controls stay restricted.
2. Open a company counter from the establishment directory when nearby; from elsewhere mark it, then approach. Confirm physical interaction checks still apply.
3. At a saloon, inspect attention states, order service, supplies, venue setup, sales and the dedicated event page. Verify customer table orders show only relevant options.
4. Switch from horses to wagons and back at a stable. Test retrieval, tack, draft team, repair, rental and freight work. Check live preview remains functional.
5. Check every other ledger's grouped navigation, translations, scrolling, focus, active tab, and request feedback. Check dedicated shop purchases are unchanged.

33 automated Lua/JS mocks passed; JavaScript/Lua syntax checks passed. Chromium executable was unavailable in the workspace, so live visual review and RedM native/integration smoke tests are pending. Optional browser test source is in tests/098_workspace_browser.manual.js for a machine with Playwright and Chromium.
