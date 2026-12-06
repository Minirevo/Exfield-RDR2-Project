# Frontier fresh database installation

This directory contains a single SQL file assembled from all 69 non-legacy, non-test Frontier migrations at commit `29ab3941c38334858a52ddba3b40049cad733453`, plus the four VORP base tables from the official VORP txAdmin recipe (source revision in the SQL) and the startup schemas for farming and world events. Optional legacy horse import, rollback files, test SQL and superseded VORP gameplay tables are intentionally excluded.

1. Stop the RedM server. Back up any existing database. Select a completely empty existing hosting database in phpMyAdmin; do not create or drop the host-provided schema.
2. Check `SELECT VERSION();`. The migrations use MariaDB-specific syntax (including ADD COLUMN IF NOT EXISTS and DROP CONSTRAINT). The CI imports on MariaDB 10.4.32 and 10.11.
3. Use Import, select `Frontier_Clean_Install.sql`, UTF-8, SQL. The database user needs table/index/routine/trigger creation and execution privileges. Stop on any error; DDL is not transactional as a whole. Do not use a force/continue-on-error import.
4. Configure oxmysql with the hosting credentials privately, install the matching game resources, and start dependencies in order. Runtime initialization provisions NPCs, stock, item definitions and other initial records. Do not enable obsolete VORP inventory, banking, stables, metabolism, etc. alongside their Frontier replacements.
5. Check the console and create a disposable test character. This is a schema bootstrap, not a guarantee of game runtime compatibility. Do not import this file on a populated database, and do not run the individual migration files again afterwards.

No credentials or local player data are included. For upgrades after this snapshot use the applicable new migrations only.
