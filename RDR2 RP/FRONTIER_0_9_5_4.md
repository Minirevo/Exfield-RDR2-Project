# Frontier 0.9.5.4 — Door creation hotfix

Incremental patch for 0.9.5.3 (3b14e4470f043306782bb69a0473dd39b5064e95). Stop the server, overwrite the included resource files, restart. No manual SQL, reset, price or item-ID changes. Keep the existing door opening, locking, permissions and persistence rules.

## Live feedback

The user confirmed that the chair, chest, card table and shelter collide normally even though the collision native reports unconfirmed. Keep the existing physics and diagnostic behavior; that state alone is not a physical collision bug.

All three primary door archetypes previously passed the load scan, but placement still reported "Model unavailable." The preview path used that message both for a failed model load and for a failed object creation (zero handle); it did not attempt the remaining loadable candidates after a creation rejection. This code defect is confirmed; the exact engine behavior requires the new live probe.

## Changes

- Try actual object creation for each loadable candidate. A nonzero handle must also exist. Cache a model only after successful creation, not after a load-only catalogue check.
- Door kits take a bounded, local-only compatibility path: standard creation, no-offset creation and alternate flag combinations if previous calls fail. The engine's p7/p8 behavior is incompletely documented; these compatibility attempts are experimental. The first existing handle is repositioned and frozen immediately. Ghosts remain non-colliding; completed entities retain collision.
- Preserve the existing primary wood, saloon and barn door models. Add a documented static wooden door candidate (`p_door_nbx_dctr01xr_static`) and two saloon leaf candidates (`p_doorvh_saloon_l`, `p_doorvh_saloon_r`). The barn keeps its existing static candidate. The selected model/creation mode is reused within the session if it works.
- No changes to the other 65 furniture definitions. No networked doors are created, since property world objects are streamed locally from authoritative server records.
- Preview now distinguishes model loading, terrain readiness and object creation errors. When every candidate fails, cancel without purchasing or placing the item.

## Live test

Run `/propertymodels doors` while standing in an open area with the property menu closed. This creates each door locally as a temporary ghost, verifies a real handle, immediately deletes it, and prints the actual selected model/creation mode or the failure type. It does not purchase, save, register map doors or change any other property. The original catalogue scan remains load-only.

If all three spawn, place them normally; check geometry and hinge orientation, G opening/closing, locking, walking into the closed door and through the opening, reload and second-client visibility. If one fails, return its F8 lines (loaded but creation rejected vs unavailable).

Native signatures: https://natives.borderlinerp.com/natives/OBJECT/CREATE_OBJECT ; https://natives.borderlinerp.com/natives/OBJECT/CREATE_OBJECT_NO_OFFSET .
Alternate names: https://natives.borderlinerp.com/props?cat=generic&sub=p_door ; https://www.rdr2mods.com/wiki/pages/list-of-object-models-in-rdr2-r16/ .

All 23 local Lua/JS regression tests pass. The new mock explicitly reproduces a loadable model whose object creation fails, including invalid nonzero handles, alternate native modes, model fallback, cache reuse, actual preview cancellation and diagnostic cleanup. A running RedM client is still required to establish which compatibility mode and candidates actually work.
