-- Phase 7A: individual goods commerce. Apply after 010_commercial.sql.
CREATE TABLE IF NOT EXISTS frontier_market_specialty (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 company CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller_bank BIGINT UNSIGNED NOT NULL,
 region VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 category ENUM('weapon','tool','horse','commodity') NOT NULL,
 asset_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(80) NOT NULL,
 fixture_id VARCHAR(48) NOT NULL DEFAULT '',
 asset_snapshot LONGTEXT NOT NULL,
 horse_updated BIGINT UNSIGNED NOT NULL DEFAULT 0,
 quantity INT UNSIGNED NOT NULL DEFAULT 1,
 amount INT UNSIGNED NOT NULL,
 buyer_bank BIGINT UNSIGNED NULL,
 profile VARCHAR(48) NULL,
 goods_taken TINYINT UNSIGNED NOT NULL DEFAULT 0,
 state ENUM('open','pay','goods','settle','refund','done','failed','cancelled') NOT NULL DEFAULT 'open',
 active_asset VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('open','pay','goods','settle','refund') THEN asset_id ELSE NULL END) STORED,
 issue VARCHAR(200) NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 matched_at DATETIME(6) NULL,
 completed_at DATETIME(6) NULL,
 UNIQUE KEY ix_specialty_active_asset(active_asset),
 KEY ix_specialty_work(state,created_at),
 KEY ix_specialty_demand(region,category,matched_at),
 KEY ix_specialty_company(company,created_at)
) ENGINE=InnoDB;
