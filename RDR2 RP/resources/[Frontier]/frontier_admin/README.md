# Frontier Admin

Small, standalone staff utility resource. The first feature is coordinate-based teleportation.

## Installation

Add the resource to `server.cfg` after the other Frontier resources:

```cfg
ensure frontier_admin
add_ace group.admin frontier.admin.teleport allow
```

Make sure your own license identifier is assigned to `group.admin` (only once):

```cfg
add_principal identifier.license:YOUR_LICENSE_HERE group.admin
```

Replace the placeholder with your full `license:...` identifier. Restart the server after changing permissions.

## Commands

- `/frontier_tp X Y Z` — teleport yourself to the supplied world coordinates. Example: `/frontier_tp -278 807 119`.
- `/coords` — print your current coordinates and a ready-to-copy `/frontier_tp` command in the client F8 console.

The teleport command uses a Frontier-specific name to avoid collisions with generic `/tp` commands from other resources. It requires the `frontier.admin.teleport` ACE permission. Coordinates are validated server-side.

The client logs both the received target and resulting position in F8, so a failed or redirected teleport can be diagnosed without guessing.

Player-facing messages are German. The resource does not depend on VORP or Frontier Core.


## Admin menu (first module)
Add `add_ace group.admin frontier.admin.menu allow` to server.cfg. /frontieradmin opens the read-only Economy overview. Start frontier_market before frontier_admin for market and ledger data; existing teleport/coords remain independent. Refresh while open, Escape closes. No balance/stock controls or other menu modules yet. Every data request checks ACE server-side. Revocation closes the menu at the next refresh. No admin database migration; see frontier_market/README.md.

Phase 2 adds the controlled funding overview, real protected NPC and population balances, hourly budgets, caps, ledger receipts, and non-funding inflow/outflow. Commerce and shadow stock remain observational. No new admin permissions. See frontier_market/README.md for both Phase 2 migrations.

Accelerated market testing uses the existing menu ACE and private-server convar `set frontier_market_testmode 1`. Test controls are disabled unless enabled. 1x ends the global accelerated session; test funding remains in protected wallets. See Market README.

## Financial dashboard redesign
The menu opens on Overview with wallet/escrow totals, stock warnings, latest tick price changes, selectable price and physical inventory charts, and UTC-day ledger flows. Sidebar pages separate Shops & prices, Supply & employment, Money & funding, NPC businesses and Regional projections. Detailed journals are collapsible. Market captures up to 97 real tick samples server-side even when no admin has the menu open. History is memory-only and starts anew on Market restart; persisted prices, ledger and stock are unchanged. Test ticks and normal time are labelled separately; chart spacing represents recorded ticks, not exact wall time. Existing ACE, refresh and test speed controls remain unchanged. No migration; restart Market and Admin. In-game verification required.

## Self testing tools
Add `add_ace group.admin frontier.admin.testing allow` to server.cfg (in addition to existing menu and teleport ACEs). /frontieradmin → Testing tools. /frontier_god [on|off] toggles self-only god mode, /frontier_tpm teleports to the map waypoint; existing /frontier_tp X Y Z remains. Teleport uses existing teleport ACE, financial and inventory tools use testing ACE. The server leases invincibility only to the current authorised character; it clears on unload, disconnect, permission loss or admin stop (client lease timeout). Native invincibility is maintained client-side; Frontier Medical acknowledges but does not apply damage batches, skips deprivation and deterioration while protected. It does not clear wounds, revive, or stop hunger/thirst meters. Marker teleport freezes and fades the ped, resolves ground and returns to the original position if ground/collision cannot be confirmed. Money amounts are dollars parsed to cents, max $100,000 each; credit/debit only current personal cash/bank, ledger receipts recorded. Search live registered item catalog and grant normal default items (inventory capacity applies). No generic trusted-resource access added. No SQL migration. Full restart recommended because Economy, Inventory, Medical and Admin changed. Native waypoint and god mode require in-game verification.
