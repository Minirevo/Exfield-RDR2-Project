# Frontier 0.9.9.1 — Hospitality & Building Placement Polish

Delta over **Frontier 0.9.9 Hospitality V3**. The order HUD, item icons, shop menus, gambling economics, customer profiles and recipes are unchanged.

## Service

- Start service duty as an authorized waiter, bartender, general employee or manager with stock retrieval rights.
- Walk to the configured kitchen pickup storage (counter fallback if no linked same-owner storage has been configured).
- G **Collect ready orders** appears when there is enough stock to complete an outstanding ticket. Collect up to 20 portions per interaction. The server verifies the active venue, character, staff role, owner, stock permission, pickup location and ticket state. One atomic inventory commit transfers all selected prepared portions. A full inventory or revision conflict transfers none.
- Existing portions carried by that employee are counted; a different server's inventory covers a ticket only if it can cover the entire ticket. Repeated presses cannot collect more than outstanding need. Only drinks are eligible for bartenders. General-purpose stock access remains available normally once no ready pickup is outstanding.
- NPC service automation remains as configured. If it already served a ticket, that ticket is no longer available for pickup.

## Furniture

- Normal G prompts only display functional furniture and customer interactions. Open the **Establishment** tab of your sales counter or the venue overview to enter **Furniture editing mode**. Also available in the settlement Furniture tab or with /propertyedit on an authorized plot.
- In edit mode, G targets nearby editable furniture, not production/shop/service actions. Use /propertyedit to leave immediately, or step away from furniture to see Finish furniture editing. The finish option is also available near a sales counter. Mode expires after 10 minutes, death, leaving the plot or session. Existing permission checks, move/remove confirmation and bound-fixture protections remain intact.
- The furniture catalogue lists the potential hospitality contribution; the linked furniture list shows actual credited rating points, demand points, seating and unused/duplicate/capped bonuses. Rating/demand formulas and caps are unchanged.
- Local customer navigation detects lack of movement, retries once, and uses the existing safe seating fallback. If that is unavailable the local guest is retried rather than walking indefinitely. Visual navmesh and third-party asset geometry still need an in-game check.

## Buildings

- Terrain sampling checks each independent component of a compound instead of only the first house. Cottages, pavilion/annex/tents in the four compounds are individually aligned; roofs and matching interiors stay rigid.
- The normal automatic alignment favors the lower terrain edge to minimize floating, with 1.25m allowed variation per independent structure (previously 0.65m). The preview reports actual placement rejection reasons: outside plot, camp overlap, building overlap, distance or unsuitable terrain.
- PgUp/PgDn manual adjustment now survives automatic alignment and confirmation. /propertygroup cycles through independent structure groups; adjust height using PgUp/PgDn. Cycle again to return to all groups. G or /propertyground explicitly resets manual height adjustments.
- Optional **/propertyfoundation** in a building preview: test small native rock models as stone piers and lift foundations where the model's real measured dimensions can support the gap. This mode is off by default. Inspect the preview before confirming; switch it off again if it looks wrong. The feature never scales models or changes the actual map terrain; irregular native stones are an experimental option, not custom foundation meshes. If no suitable model loads, the ordinary alignment is used and the preview reports this. Steep land and clipping on custom models still require a better site, manual adjustment or a proper foundation asset pack.
- Existing completed buildings are not moved automatically. New group heights and any confirmed support pieces are saved and streamed with the construction; removal deletes their data. Moving an existing plot building preserves its previous position until the builder changes it.
- A new relational fp_building_terrain table is created automatically on resource startup. No manual SQL import is needed.

## Test checklist (RedM)

1. Two staff on duty, same pickup, mixed food/drinks and multiple orders. Collect, repeat, serve; make sure neither staff member is given extras or a split ticket.
2. Enable/disable furniture mode at a counter and camp, then use a chest, door, production station, dining table and NPC in normal mode. Check DE and EN.
3. Link a chair beside a dining table, an unmatched chair, two matching decor pieces, a third kitchen station and gaming seats. Verify credited effects and caps.
4. Spawn guests in a custom interior with a blocked entrance or chair; check recovery/visibility and that on-foot exits are reasonable.
5. Preview a normal house on a low slope, raise/lower with PgUp/PgDn, confirm and restart. Try Workers cottage pair across differing terrain heights, adjust one group, then check wall/floor alignment and collision.
6. Trial optional /propertyfoundation on a slope: inspect natural stone placement, switch off if unsuitable, and confirm only after checking the actual mesh. Reload and verify persisted supports. No assets are required beyond existing game models; availability and geometry depend on RedM.
