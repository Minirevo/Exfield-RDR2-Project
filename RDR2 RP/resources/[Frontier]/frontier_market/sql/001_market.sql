-- Only observation tables. No changes to financial or inventory tables.
CREATE TABLE IF NOT EXISTS frontier_market_merchants (
 id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 region_id VARCHAR(48) NOT NULL,
 name VARCHAR(100) NOT NULL,
 kind VARCHAR(24) NOT NULL,
 profile_json TEXT NOT NULL,
 enabled BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_snapshots (
 epoch BIGINT UNSIGNED NOT NULL PRIMARY KEY,
 created_at DATETIME(6) NOT NULL,
 payload MEDIUMTEXT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
