-- Phase 3: stock uses Inventory containers; these tables are durable journals.
CREATE TABLE IF NOT EXISTS frontier_market_seeds (
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 state ENUM('pending','done') NOT NULL DEFAULT 'pending',
 PRIMARY KEY(merchant,item_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_retail (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NULL UNIQUE,
 site VARCHAR(48) NOT NULL,
 merchant VARCHAR(48) NOT NULL,
 payer_type VARCHAR(24) NOT NULL,
 payer_id VARCHAR(64) NOT NULL,
 payer_account BIGINT UNSIGNED NOT NULL,
 merchant_account BIGINT UNSIGNED NOT NULL,
 amount BIGINT UNSIGNED NOT NULL,
 `lines` MEDIUMTEXT NOT NULL,
 state ENUM('pay','goods','settle','refund','done','failed') NOT NULL DEFAULT 'pay',
 receipt VARCHAR(32) NULL,
 issue VARCHAR(128) NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 KEY ix_market_retail_state(state,created_at),
 KEY ix_market_retail_merchant(merchant,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_procurement (
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 KEY ix_market_procurement_merchant(merchant,item_id),
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
