-- Actual merchant pricing; existing orders and balances are not modified.
CREATE TABLE IF NOT EXISTS frontier_market_prices (
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 retail_minor INT UNSIGNED NULL,
 wholesale_minor INT UNSIGNED NOT NULL,
 cap_minor INT UNSIGNED NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 stock_ratio DOUBLE NOT NULL,
 updated_at DATETIME(6) NOT NULL,
 PRIMARY KEY(merchant,item_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
