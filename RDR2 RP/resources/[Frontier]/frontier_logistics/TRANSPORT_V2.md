# Transport V2 foundation
Apply sql/migrations/003_transport_stables.sql after existing migrations, then restart all changed resources. Backup first. No wipe.
- Existing stable exterior is small; medium/large capacity tiers use the same shell and larger land footprints. Stable heading defines a provisional spawn 12 m forward. Keep it clear.
- Completed private stables via G: board, transfer, retrieve, rename, fit tack. Public stables retain market and NPC services. Wagon registry is linked from the horse menu at supported public yards and private stables.
- Public wagon purchase supports wagon-only or a real two-Shire team, registered atomically with the wagon. Only validated supplywagon enabled.
- Assembly needs a completed private stable on the same plot and reserves a wagon space. Ordinary cargo may remain aboard, active freight remains blocked.
- Stored/deployed private assets reserve capacity. Empty stable before property listing, movement, demolition, upgrade or abandonment. Foreclosure deferred while bound.
- Company assets still require company permissions; plot work permission grants access, not asset ownership.
- Limitations: no new dealership/ownership transfer, additional wagon models, custom spawn editor or mounted HUD. No live RedM validation. Draft horse storage remains independently registered; existing assignment behavior preserved.

Follow-up: two existing ranch-compatible horse models (Turkoman and Standardbred) are offered in the public NPC catalogue. Horse care and bags have G interaction targets. Wagon storage location and state now commit in one update; regression tests cover loaded storage, full capacity and freight restrictions.

Wagon storage now moves the assigned horse certificates and wagon home together under the horse registry lock; private stable capacity must fit the entire team as well as the wagon. Cargo is untouched.
