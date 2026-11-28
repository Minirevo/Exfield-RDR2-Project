CREATE TABLE IF NOT EXISTS frontier_market_funding (
 request_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 owner_type VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 owner_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 account_id BIGINT UNSIGNED NOT NULL,
 hour_epoch BIGINT UNSIGNED NOT NULL,
 amount_minor BIGINT UNSIGNED NOT NULL,
 cap_minor BIGINT UNSIGNED NOT NULL,
 state ENUM('pending','done','skipped') NOT NULL,
 receipt VARCHAR(32) NULL,
 created_at DATETIME(6) NOT NULL,
 completed_at DATETIME(6) NULL,
 KEY ix_market_funding_pending(state,created_at),
 KEY ix_market_funding_owner(owner_type,owner_id,hour_epoch),
 CONSTRAINT fk_market_funding_account FOREIGN KEY(account_id) REFERENCES frontier_economy_accounts(id),
 CHECK(amount_minor<=cap_minor AND cap_minor<=400000)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
