-- One-time physical opening-stock adjustment; no modifications to existing stock or wallets.
CREATE TABLE IF NOT EXISTS frontier_market_stock_buffer (
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 state ENUM('pending','done') NOT NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 PRIMARY KEY(merchant,item_id),
 CHECK(quantity<=1000)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
