# Frontier 0.9.7 — Patrons & Venue Events

Incremental patch for the tested Frontier 0.9.6.2 branch. Replace only the resources/files supplied. Restart the affected resources in dependency order or restart the server once. Event tables are created automatically; no manual SQL import or wipe.

## Hospitality
- NPC restaurant/café/saloon customers now select worker, local, traveler, wealthy or VIP profiles. Prices and order sizes depend on the profile; premium products draw a different customer mix. Quality and earned reputation gate richer patrons.
- Both automatic sales and manual orders continue through the existing regional market, real prepared stock, licenses, and payment settlement. Manual tickets preserve the profile when served. Sales show customer-type history.
- Earned venue reputation (0–100) comes from actual completed meals/drinks, eligible gaming sessions and successful events, not simply decor. Recent failed orders/events lower reputation. Gaming contribution is capped.
- VIP gambling sessions are rare, with durable 45/90/180-minute cooldowns and independent $20 daily premium allowance per beneficiary. Regular daily allowance remains $35.
- Company gambling commissions are recorded durably and credited to the company bank using immutable idempotent economy operations; personal counters continue using chips. Settlement can take a few seconds. Existing chip balances are untouched.

## Hosted events
Use company counter > Hospitality > Events & reputation. Requires a valid open gaming venue, entrance, functional linked seats, retail and finance rights, and the indicated rating/reputation. One active event per company. Costs in game dollars:

| Event | Fee | Duration | Quality | Rep | Seats |
|---|---:|---:|---:|---:|---:|
| Dice evening | $3 | 7 min | 25 | 0 | 2 |
| Poker competition | $8 | 10 min | 35 | 10 | 4 |
| Blackjack night | $12 | 12 min | 45 | 20 | 4 |
| High roller night | $25 | 15 min | 65 | 35 | 6 |
| Grand gambling tournament | $50 | 20 min | 80 | 60 | 8 |

Funding is charged from the company bank before the event is scheduled; a notice is posted in the Gazette. Existing social games can be played during the event. Actual paid NPC gaming groups count toward admission revenue; seats, player proximity, normal NPC commission allowance, and the venue remaining open govern turnout. Admission income is capped at three times the hosting cost; an empty event loses its fee. No separate human tournament bracket or prize pool is introduced in this patch. Event income and costs are distinct from ordinary gaming commissions. All currency is fictional Frontier money.

## Test in RedM
1. Open a registered company restaurant, load basic and premium prepared products, check automatic sales and manual order profile labels, then check Sales.
2. Open a registered company saloon, link gaming tables and chairs, observe company bank credits rather than chips; private venue fees should still be chips.
3. Host dice evening at a valid venue, check funding and Gazette, remain nearby but leave chairs free. Confirm admission receipts and final net result. Test an empty event and restart midway; there must be no duplicate debit/credit.
4. Higher event tiers require earned reputation. Rare guests are intentionally not guaranteed; server-side tests force the random path.

Automated Lua/JS mocks check new event state machine, company payout persistence, profiles and pre-existing hospitality, property and social behavior. Actual native NPC appearance, oxmysql integration and live multiplayer require a RedM smoke test.
