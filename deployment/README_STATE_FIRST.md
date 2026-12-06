# Frontier state-first overlay

Requires the previous Economy V4 deployment (22d2e4a), including its SQL migrations.
Back up resources and MariaDB, stop FXServer, overlay resources/ at the server resources directory, restart all resources together. No new SQL migration. Keep existing tables and journals.

NPC stock and prices reset on restart. Routine XP and wagon movement are checkpointed every five minutes; unexpected crashes can lose unsaved progress. Financial and inventory ownership writes still commit immediately. Recovery workers retain bounded fallback scans. Before planned shutdown run frontierdbflush in the server console and confirm checkpoint completion.

Use frontierdbstats reset after startup finishes, then frontierdbstats after five minutes idle. Compare SQL counts and max latency by resource. Test buying/selling, weapons, employee wages, wagon reloads and XP across reconnects before public play. This is not a verified live RedM deployment.
