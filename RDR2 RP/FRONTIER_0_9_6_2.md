# Frontier 0.9.6.2 — Player venue gambling
Incremental update from 0.9.6.1 (d21b0211d1a5dd6da83b26bf01d5d0b718329b9d). No schema migration; restart the server so character, property, business and UI load together.

## Why old gaming venues felt empty
The old implementation sent two patrons to just one linked table every 300 seconds; they sat for 40 seconds. The owner received 2 chips ($0.02) each time, only 20 chips ($0.20) per real UTC day across all properties. Payment also drew from the finite global house reserve for player games. Dining and gambling shared a four-visit cap.

## New simulated NPC sessions
- Each ready table can seat 2–4 distinct linked NPC patrons; maximum 8 gaming patrons across up to four concurrent tables per venue, plus its existing four dining visits. Extra chairs and tables actually contribute. Closest compatible table receives the seat.
- The scheduler scans every 15 seconds, with a fair bounded maximum of three group starts per scan across the server. Each table has a persistent 150-second cooldown. Patrons are staggered and can sit for up to 105 seconds; the server visit expires after 145 seconds. One nearby player is sufficient; no offline earnings.
- Real human poker/dice lobbies and active blackjack games get priority, removing the cosmetic groups from the occupied table on the next scan. NPC patrons remain local, cosmetic actors, not human poker opponents. At most 16 patrons are created per observer. Native pathing/seat positioning still requires a live test.
- Valid open registered counter, entrance, linked card table and two valid linked chairs are required. As before, NPC commission is paid to a single property owner's personal chip wallet (not the company bank); jointly owned plots do not receive simulated commissions. Player game stakes, winnings and commissions are unchanged.

## Balancing and safeguards
100 chips = $1. Each session represents 8–12 virtual rounds depending on venue quality, 20-chip virtual stakes, a 5% service commission. A 50-rated venue's full session pays 10 chips per seat. With uninterrupted demand at a 150-second interval:
- 2 seats: $0.20/session, up to $4.80/hour.
- 4 seats: $0.40/session, up to $9.60/hour.
- 8 seats: $0.80 across two full tables, up to $19.20/hour.
Actual earnings may be lower (occupancy, quality, human games, downtime).
- The configured daily budget is **3,500 chips ($35)** per owner across all their venues, up from 20 chips. It resets at UTC midnight. NPC revenue is generated within this explicit allowance, separately from the finite house reserve used for actual player games.
- Existing wallet and receipt records are retained. Table cooldowns and budgets persist atomically with the credited chips and commission receipt. Restart, moving objects and client-issued requests cannot bypass the allowance. Stored receipt records are copied during recovery to prevent mutable references from skipping changed-ledger writes.
- Balancing knobs: frontier_character/living_config.lua (npcGambling); crowd limits and timings: frontier_property/config.lua (HospitalityGaming).

## Interface / testing
Establishment now shows ready gaming tables, active NPC visits and remaining daily allowance; Sales shows paid sessions, patron visits and NPC/player commissions separately. Owners redeem chips through the existing chip cashier. English/German guide and labels updated.
After install, stand in an open registered saloon with a linked entrance and at least one card table plus 2–4 linked chairs for 15–30 seconds. Add a second table with chairs to test the parallel groups; use /propertycustomers for actual local spawn/pathing counts. Check Establishment and Sales and your personal chip wallet; then start a real game to test priority. 
29 local regression tests passed including durable social ledger, old data migration, human table exclusion and multi-table occupancy. Visual AI and economic pacing are not live verified.
