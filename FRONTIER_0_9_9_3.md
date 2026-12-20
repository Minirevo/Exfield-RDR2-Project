# Frontier 0.9.9.3 — Free and slope placement, private plot markers

Delta over 0.9.9.2. Existing construction inventory, progression, hospitality, business permissions and property radius checks remain intact.

## Placement

- During a preview, **G cycles Level → Slope → Free → Level**. The HUD shows the active mode.
  - **Level**: horizontal object, automatically calculates the ground/surface height.
  - **Slope**: measures the terrain plane (or the floor surface normal for aimed furniture); tilts the object to match, limited to 5 degrees combined inclination. Larger slopes display a warning rather than automatically blocking placement.
  - **Free**: stops automatic height/orientation adjustment and retains the current pose. Move and lift the object manually. Existing objects begin in Free when moved, so previous placement is retained.
- PgUp/PgDn immediately lift/lower the ghost, with Shift coarse and Ctrl fine. In aligned modes the manual offset is retained when the object is moved. Free mode does not require successful terrain sampling, but still requires the regular claim, distance, height and overlap checks.
- `/propertyalign level|slope|free` selects a mode directly; `/propertyground` returns to Level. `/property_raise` and `/property_lower` provide command fallbacks.
- `/propertytilt 2 -3` manually sets pitch and roll in degrees, switching to Free. Combined inclination cannot exceed 8 degrees. `/propertytilt 0 0` levels the object without snapping its height.
- `/propertygroup` selects individual groups in compounds. PgUp/PgDn and manual tilt then apply to the selected group. Roofs/interiors belonging to the same group rotate rigidly about their primary model, and indoor checks use the same transform. Farm/transport assemblies keep their existing special geometry; generic pitch/roll is not applied to them.
- F switches furniture aim placement on/off; switching it on from Free selects Level. Manual movement/height exits aim placement.
- Existing tilt and heading are persisted across restart and replayed to all clients. Furniture pose data uses an automatically created `fp_furniture_pose` table. No manual SQL import.
- Automatic foundation placement is retired; existing saved rock/wall foundations are grandfathered until their building is moved and the new placement is confirmed. Canceling leaves them intact. Hand-placed walls are independent furniture and remain where the player placed them.
- The wooden plank wall and stone wall section remain purchasable through the property furniture catalogue, general-store property kits and direct property placement. Their adjacent placement tolerance is finer when both pieces are construction components. No new wall models are presumed valid. Existing wall plaque remains available.

## Plot maps

- Your own land and shared property appear as private markers regardless of public visibility.
- Company shareholders and employees (even off duty) see plots officially granted to their active company, not all land privately owned by shareholders. Marker grants do not confer any access rights. Unrelated players still only see publicly marked plots.
- Company lookups are cached per character for 30 seconds; removal/revocation is refreshed within that interval. Live property ownership is checked before revealing a company marker. Owner/co-owner/member changes are projected immediately. Markers use the existing home icon and localized labels.

## Validation

Mock tests cover rigid transforms and inverse indoor coordinates, automatic slope cap, manual lift with missing terrain, retired foundations, old data migration, furniture pose save/delete, private markers, stale grants and cache refresh. Real RedM model collision, tilted door swing, NPC sitting and extreme uneven terrain still need a live check. The tilt limit reduces those risks but does not guarantee every streamed model will work perfectly.
