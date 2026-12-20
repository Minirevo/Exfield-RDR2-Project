# Frontier 0.9.9.2 — Wall foundations & building components

Delta over 0.9.9.1. No gameplay changes outside property construction and its catalogue.

## Building components

- Wooden plank wall: `p_plankwall_02`.
- Stone wall section: `p_wallnbd01x`.
- Wall plaque: `p_wallplaque01x` (manual decorative candidate, scale not confirmed).
- The two walls are construction components, not hospitality decorations. They cannot be linked for rating/demand bonuses. They have normal placement, movement and removal and are sold through the existing dynamic property catalogue. Both languages are supported.

## Optional automatic wall foundation

- While previewing a building, type `/propertyfoundation`. The ghost now uses the stone wall candidate instead of rock piers. It does not lift the house automatically. Use PgUp/PgDn to choose the floor height; the wall meshes fill eligible gaps below that height.
- The model is measured at runtime. Unsupported proportions, unavailable models, edges shorter than a whole panel, missing terrain, gaps taller than the wall, and the 24-panel limit are handled without blocking ordinary placement. Inspect before confirming; switch off to place without foundations. Old saved rock supports still load.
- The primary model in each independent group has a local rectangle, initially derived from 84% of its measured X/Y bounds as an overhang allowance. It rotates with that group's model. This is an estimate, **not an exact wall outline**. No automatically inferred entrance/door or stair positions. The wall is aligned along each edge using measured length, actual local mesh center and top height; no scaling. Whole panels can overlap where dimensions do not match exactly. Angled/nonrectangular structures, deep gaps and irregular geometry still need manual work.
- `/propertyoutline` displays the current width, depth and local center offset in F8. For example, `/propertyoutline 6.4 4.2 0.15 -0.3` sets a rectangular 6.4 x 4.2 m footprint with a local offset. `/propertyoutline reset` restores the estimate. On a compound, first select the specific building with `/propertygroup`. Calibrated rectangles are saved with the building, alongside the support transforms in the existing terrain table. Config also supports permanent model-specific calibrations in `FoundationFootprints`; currently empty pending RedM measurements.
- `/propertymeasure p_wallnbd01x` prints size, min/max coordinates and current native collision status to F8. It only requests/reads the local model; no persistent entity is spawned. Native collision unconfirmed is not proof of missing collision.

## Verify in RedM

1. Place both wall kits and the plaque; check size and collision. If plaque is unsuitable, remove it. In F8 run the measurement command for all three models.
2. On slight terrain, preview a rectangular cabin, toggle the foundation, raise/lower and rotate it. Check the skirt does not extend into entrances, porches or stairs. Set a smaller outline and adjust center if necessary.
3. Preview a cottage pair; select each group, adjust outline and height independently. Confirm, restart, move, and verify persisted outline/settings. Disable the foundation where it looks wrong.
4. Existing stone piers and ordinary placements remain compatible. No new SQL import. In-game prop collision/visual fit cannot be proven from mocks.
