# Frontier 0.9.6 — Property Variety
Incremental update from the tested 0.9.5.4 door hotfix (e22c0ad2172e56c6bfa9e0c628d7780f96018cda). All existing furniture IDs, saved properties and production recipes are retained. No SQL migration or new mandatory asset resource.

## Catalogue
- 68 → 218 furniture kits (+150): new seating (15), dining tables (7), registered storage (7), sales counters (5), gaming tables (3), a wagon bench, a piano, doors/gates (10), production station designs (22) and 79 decorative variants. Seats have provisional seating heights; benches/sofas use one anchor each.
- Bedroom, lounge, hospitality, kitchen, industrial, retail, office, bathroom, garden, fencing, lighting and storage selections.
- 36 → 53 construction projects available with existing assets (+17); 54 when the optional free Tipi resource is started. Thirteen new native shelters and utility structures, four multi-structure layouts using existing streamed buildings (cabin with courtyard, workers cottage pair, workshop with annex, town house with market court). These layouts are not new bespoke enclosed house shells. Some utility structures are decorative or open; they do not automatically add inventories, businesses or production machines.
- All new native candidate names cross-checked against the femga RDR3 object catalogue: https://github.com/femga/rdr3_discoveries/tree/master/objects . A listed model name alone does not establish its runtime streamability, collision, scale, hinge or suitability.
- English and German item/building labels; property furniture catalogue has role/category filters, search and 24-result pages.

## Functional variants
New fixture kinds use the existing server-validated registration, storage, retail, pantry and move/remove safeguards. Linked dining seats/tables, gaming tables, kitchen stations, piano and doors participate in the existing hospitality rules. Additional piano/gaming styles cannot stack bonuses merely by having different item IDs. Station variants use the original station type, permissions, recipes and skill; workbench sizes and representations require live validation. No new blackjack rules: the blackjack-style table supports the existing gambling system. Existing production recipes still create their original items; the new kits can be acquired directly through the property catalogue. 

## Install
Stop the server, overwrite only the included files over 0.9.5.4, then start normally. Inventory seeds missing kit definitions automatically. Keep your database and streamed asset packs. The patch excludes the full server and third-party binaries.

## Free optional assets
- Kajoj, **Props, Furniture and Houses** (creator's free release, advertised with 15 props/houses): https://forum.cfx.re/t/props-furniture-and-houses/5214422 — useful for the next batch of distinct houses. Install only after reviewing the author's terms and files; exact model names and indoor bounds need inspecting before adding to Frontier.
- Spooni **Tipi**: https://github.com/Masterspooni/tippi — install as resource `spooni_tippi` and ensure it before frontier_property to expose the optional `tippi3` shelter. Safe to omit.
- Spooni **Mexican pavilion**: https://github.com/Spooni-Development/spooni_pavillon — free creator release, not yet integrated; model names/geometry must be confirmed.
No third-party archives are redistributed.

## Live validation
Run with the property menu closed:
1. `/propertymodels new` — only the 150 additional furniture definitions, load check. F8 shows the chosen candidate or unavailable.
2. `/propertymodels doors` — creates and deletes temporary non-colliding door ghosts, checking actual entity creation (including all old doors).
3. `/propertymodels buildings` — checks the new structural model names without creating buildings; optional resource is skipped if absent. Preview on flat land before confirmation.
4. Test representative new sales counter/storage registration, linked dining table + seat + kitchen + door, game table, wagon bench and production station. Place each building type; check clearance, terrain, walkability and streaming after restart. New geometry, seat heights and doors are not validated against a running RedM client here.
5. Existing `/propertymodels collision` is read-only. As previously confirmed, COLLISION UNCONFIRMED is not itself a collision failure.

All 24 local regression tests pass, including the new catalogue/role/compound mock. 
