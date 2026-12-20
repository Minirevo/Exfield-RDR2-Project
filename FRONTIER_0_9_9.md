# Frontier 0.9.9 — Hospitality V3

Incremental test build on **Frontier 0.9.8.2 (Character Book & Quest Guidance)**. Existing venues, inventory, employee ranks, receipts, production jobs, recipes, player social games and event records are retained. The old fixed NPC commission and counter ticket-completion paths are disabled.

## Restaurant / saloon workflow

1. Register a company-owned sales counter and set the venue type (Saloon, Restaurant or Café). Link an entrance, dining tables, chairs, kitchen stations, and a registered same-owner storage chest.
2. In the venue overview, select the kitchen pickup chest under Kitchen & staffing settings. Set the linked production stations' input to the pantry and output to this chest. Existing station ownership, manufacturing grants and workplace permissions still apply.
3. List food/drinks on the menu. Both NPC guests and players at linked dining tables place waiting orders. Players may place up to four open orders; the venue permits up to twelve player tickets. Payment follows delivery, not order creation. Waiting tickets expire after four minutes.
4. Assign current company employees as waiter, cook, bartender, all-rounder or supplier in Staff roles. The existing company rank still controls access. Start a venue shift in the overview/orders/kitchen view. The compact HUD shows outstanding orders and readiness. Nearby customers have item/quantity labels above them; shifts end when you leave the venue or lose access.
5. Collect prepared items in your personal inventory using G at the kitchen chest. Walk to the guest and use the normal G interaction **Serve order**. The server validates the target, staff role, distance, exact ticket, item and quantity. Bartenders deliver drinks only. There is no desk completion shortcut.
6. Existing production QTEs remain. If NPC cooks are enabled, a hired station worker queues suitable recipes using actual pantry stock and the normal wage and output system. A player cook on duty pauses automatic kitchen queueing. The optional paid NPC service consumes prepared pickup stock and charges $0.02 per ticket; it is an automated service operation, not a fully animated waiter. It is off by default. Normal counter takeout sales remain separate from table orders.

The environment uses existing streamed local customer actors; order labels appear for staff on duty only. Existing linked table proximity validation permits ordering while seated or standing beside the table. Strict seated-animation validation is not part of this patch.

## Gaming reserve / Spielkasse

- Company venues must deposit real in-game funds from their company bank before NPC gaming starts. Deposit and withdrawal are durable bank operations; only uncommitted reserve can be withdrawn. Managers need finance and withdrawal permissions to move funds.
- NPC guests purchase chips using bounded fictional visitor budgets. Cash in the reserve increases, but outstanding chips are a liability, not profit. Winning rounds increase chip liability; losing rounds reduce it. On departure, the guest redeems the remaining chips from the reserve. A visitor can leave with more than their initial purchase, and a venue can record a loss.
- Each linked card table can be opened/closed and configured with minimum/maximum stakes and either a house game (fixed 44% win, 52% loss, 4% push) or an abstract NPC poker game (5% pot fee). The house must have funds to cover a round before starting it. Actual player card games still use their existing rules and wallets.
- Casual, regular, cautious, competitive, quick, wealthy, high-roller and VIP profiles differ in initial budget, stake and session length. Wealthy visitors are conditional on layout quality and earned reputation. The initial balancing is $300 in total NPC chip purchases per company per UTC day, $100 of which can be premium visitor purchases. These are demand ceilings, not guaranteed income. Default stakes are $0.10–$2.00; reserve deposits are adjustable.
- Gamblers may place ordinary drink tickets. A settled drink extends the visit and the bounded number of rounds. Managers in service duty can ask a nearby guest to leave; their remaining chips are redeemed first.
- Visible NPC groups are limited by existing physical seats, nearby players, and human game occupancy. Gameplay outcomes, outstanding chips and the recent settlement ledger survive restarts. On business resource restart all outstanding NPC chips are redeemed, rather than duplicated. Existing tournament scheduling, entrance fees, attendance and reputation remain; admission is based on actual new guests.
- The gambling tab shows reserve, outstanding chip liability, free funds, chip sales, redemptions, settled result, active patrons and recent settlements. Legacy commission entries remain in historic receipts, not as the new live income source.

## Installation

Back up your current files and SQL database. Extract only this delta over 0.9.8.2. **Full server restart recommended** due to shared inventory, property, UI and business changes. No manual SQL import: frontier_business creates three InnoDB tables (fb_hospitality_gaming, fb_hospitality_budget, fb_hospitality_dispatch) at startup. The database account must have CREATE TABLE permission (as used by the existing hospitality tables). Do not remove the new tables after taking customer orders or funding the reserve. Rollback requires settling/withdrawing the reserve and completing all outstanding delivery intents first.

## Verification

- Run tests/099_hospitality_rules_mock.lua and tests/099_hospitality_dispatch_mock.lua using the existing Python Lua test runner. Existing event, property, market, player order, UI and locale tests are retained/updated.
- Manual RedM multiplayer smoke test: create a café and linked pantry/pickup/stations; assign two different employees, start their shifts, place NPC and player orders and confirm the HUD shows localized item names. Cook, collect the output and deliver via G. Test insufficient bag items, cancellation, insufficient customer funds, full buyer inventory, restart during delivery and removal/closing of a linked venue. Verify the buyer's inventory and bank, original carrier's bag and business receipts.
- Test NPC kitchen with ingredients and a hired worker, then automatic NPC service with $0.02 wage; disable each separately and verify orders wait.
- Fund a saloon reserve, link a card table and two chairs, run both modes, check reserves after wins and losses and use G to dismiss a guest. Add a drink to the menu and verify a gambler may order/extend a session. Test closing a table, starting a human game, restart with outstanding chips, and withdrawing only free funds.
- Native NPC paths, seating geometry, actual NUI layout at different screen sizes and SQL/oxmysql integration require live RedM tests. This environment runs Lua/JS mocks, not RedM.

The separate shop redesign and a full item illustration library are not included. Hospitality uses compact food/drink category glyphs and localized item names as a temporary visual system.
