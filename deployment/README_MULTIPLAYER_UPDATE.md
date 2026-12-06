# Frontier multiplayer test update

**Install on top of the existing Frontier build (baseline 7c737e0). Do not replace the entire server or database.**

1. Stop FXServer in txAdmin. Back up the database, resources and server.cfg.
2. Extract this ZIP locally. Upload the contents of its resources directory into the existing server resources directory, merging and overwriting matching files (preserve all other files and folders). Do not delete the destination resources folder.
3. In phpMyAdmin select the existing RedM database and import only Frontier_Multiplayer_Update.sql. This replaces the account provisioning procedure, not tables or existing player balances. Never import Frontier_Clean_Install.sql over a populated server.
4. Add ensure frontier_doors to server.cfg after the Frontier resources. Keep vorp_doorlocks disabled. No additional ACE or license key is required.
5. The two VORP config files set initial money to $20, disable the long initial intro and resurrection ragdoll, and use Valentine as the initial spawn. If your server customized those files, merge the relevant settings instead of overwriting local customizations.
6. Start the server and reconnect both test players.

## Retest checklist
- Public entrances of Valentine, Rhodes, Blackwater and Saint Denis banks; doctor and sheriff entrances. Vaults/cells are not unlocked by this resource.
- New character starts in Valentine with $20 in new Frontier cash account; existing balances are unchanged; respawn standing.
- J nearby target / Shift+J self medical chart; H field / Shift+H sheriff overview while on duty. Native controls need live confirmation.
- Medic duty: $0.50 per 10 minutes ($3/hour), supply caps increased, per-item replenishment allowance three times carry cap per hour, safety limit 60 orders/hour; test failed orders, permissions and off-duty denial.
- Stabilize unconscious player first (stop bleeding, ensure oxygen, blood >=300); professional chest procedure Bewusstsein wiederherstellen consumes saline and runs two QTE stages. Terminal death cannot be reversed. Slower bleeding is a balance change, not guaranteed survival time.
- Verify hit regions (especially left calf, foot and arms); unmapped hits are now separately labeled.
- Jobs board 2m, employer/bank/shop 2.5m, hospital 3m, cargo load 35m. Verify indoors and near vehicles.
- Two clients watch regular and prison wagons, enter/exit streaming range, migrate network owner. /frontierdraftcheck prints actual/expected harness state. No arbitrary networked horses are deleted.
- Cuff/escort event suspect, complete delivery and check reward; temporary network gaps tolerated. Fear HUD while intimidating; confirm cleanup.
- Hospital and emergency markers, shop/stable/foreman position and event ground fixes; map and exact authored NPC coordinates still need live calibration.
- Open character skill guide, including thievery; observe hospital supply order/open latency and economic transactions.

## Known limitations
Live RedM multiplayer verification is not available in this package. Native door states, exact spawn locations, key bindings, wagon/horse synchronization, NPC escort and marker behavior remain retest items. This update adds targeted database optimizations, not a complete database performance overhaul. German localization is partial (new medical procedures, hospital supplies, fear HUD and selected notifications); other menus still contain English. NPC placement guards reduce large incorrect height snaps but do not validate every location. Existing character money is not reset. No full resource reinstall or destructive database migration is needed.


Packaging-only branch for sheriff duty recovery and department transfer hotfix 4803d94. No SQL migration required.
