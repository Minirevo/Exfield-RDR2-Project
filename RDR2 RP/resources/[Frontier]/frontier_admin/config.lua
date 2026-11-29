FrontierAdminConfig = {
    -- Use a namespaced command to avoid collisions with generic /tp commands
    -- registered by VORP, admin menus, or other server resources.
    TeleportCommand = 'frontier_tp',
    CoordinatesCommand = 'coords',
    TeleportAce = 'frontier.admin.teleport',
    MenuCommand = 'frontieradmin',
    MenuAce = 'frontier.admin.menu',
    TestAce = 'frontier.admin.testing',
    GodCommand = 'frontier_god',
    MarkerCommand = 'frontier_tpm',
    MaxMoneyMinor = 10000000, -- $100,000 per explicit adjustment
    MaxItemQuantity = 10000,

    CoordinateLimits = {
        x = 10000.0,
        y = 10000.0,
        zMin = -1000.0,
        zMax = 3000.0,
    },
}
