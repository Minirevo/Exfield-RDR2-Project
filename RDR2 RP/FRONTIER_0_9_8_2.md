# Frontier 0.9.8.2 — Character Book & Quest Guidance

Incremental test build on **0.9.8.1 Workflow & Layout Repair**. Install only over that exact build; keep previous database and player data. No SQL migration or new balance tables.

## Character book
- Eight main categories: Overview, Journal, Work & skills, Possessions, Business & trade, Finances, World & help, Settings. Local tab bars keep the original ledger routes accessible. Inventory remains its dedicated interface; the saloon remains a dedicated interaction.
- Compact identity/cash/bank strip, available condition readings in three columns, medical condition, outstanding bills count, work status and tracked quest. No generic task-card dashboard or permanent medical/sheriff/outlaw/bank shortcut row. Current activities lists only actual records; unavailable registries are identified.
- **Finances → Bills & fines:** personal medical, sheriff and commercial obligations plus personal bank loan balances. Open items precede collapsed history. Explicit confirmation before payment; authoritative medical/sheriff/business payment flows, existing permissions, ownership and idempotent settlement are retained. Individual loan repayments remain at banks. Company invoices and finance remain in the Business Ledger. Status is obtained from the server, not guessed by the UI. Missing registries and capped history are marked.
- New labels in German and English; language switching updates menu guidance labels independently of stable action identifiers.

## Quest menu guidance
- Track any questline in Journal → Quests. A gold outline shows the next relevant group, local tab, or enabled control for the first incomplete objective. The menu guide is separate from the HUD and completion notifications. Disable **Menu guidance / Menühilfe** in Quests without losing quest tracking.
- Guidance covers the Character Book, bank, employment, inventory food/drink, properties, horses, businesses, freight, wholesale trade, production, social range and outlaw menus. It never clicks, confirms purchases, changes permissions or advances a quest. The normal server objective and reward logic is unchanged.
- Objectives that require a location, in-world action, unavailable resource or unavailable controls point back to the quest journal / available navigation and route button; not every object or world interaction has a menu button. Highlights are cleared on untracking, reward completion, character change and resource stop.
- Shops and ordinary shop menus are untouched.

## Deployment
Back up your current files. Extract the delta into your server root so the resources/[Frontier]/... paths overwrite the existing files. Restart affected resources together, preferably with a full server restart: frontier_ui, frontier_character, frontier_bank, frontier_medical, frontier_sheriff, frontier_business, frontier_jobs, frontier_property, frontier_horses, frontier_logistics, frontier_trade, frontier_production, frontier_inventory and frontier_outlaw. No database changes.

## Checks
- Existing Lua and JS mocks plus new character book, billing routing and quest guidance tests.
- Browser smoke test updated for 1280×720, 1600×900, 1920×1080, German and English; Chromium binary unavailable in the build environment, so visual and RedM live transaction/interaction checks are still required.
- Suggested smoke test: open TAB → check overview/8 nav categories; track Commerce license → navigate Finances → Licenses → bank, check gold outline, include disabled purchase scenario; switch language; untrack and check outline clears. Test eat/drink in inventory and employment duty progression. Issue a small medical bill, fine and commercial invoice, verify identity isolation and insufficient-funds behavior, then pay using Finances → Bills & fines and verify the source ledger and bank balance.
