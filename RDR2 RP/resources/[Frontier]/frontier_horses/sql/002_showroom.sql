-- Apply after 001_horses.sql and Logistics 004_transport_v2.sql.
CREATE TABLE IF NOT EXISTS frontier_horse_stock (
 id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 stable VARCHAR(32) NOT NULL, data LONGTEXT NOT NULL CHECK(JSON_VALID(data)),
 state VARCHAR(16) NOT NULL DEFAULT 'open', order_id CHAR(36) NULL,
 created BIGINT UNSIGNED NOT NULL, KEY stock_site(stable,state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_horse_stock_clock (
 stable VARCHAR(32) PRIMARY KEY, next_rotation BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
