CREATE TABLE IF NOT EXISTS fb_invoices (
 id CHAR(32) PRIMARY KEY,issuer_type VARCHAR(12) NOT NULL,issuer_id VARCHAR(64) NOT NULL,payer_type VARCHAR(12) NOT NULL,payer_id VARCHAR(64) NOT NULL,
 description VARCHAR(180) NOT NULL,amount BIGINT UNSIGNED NOT NULL,state VARCHAR(16) NOT NULL DEFAULT 'pending',created BIGINT NOT NULL,
 debit_id BIGINT UNSIGNED NULL,credit_id BIGINT UNSIGNED NULL,paid_at BIGINT NULL,
 INDEX(issuer_type,issuer_id,created),INDEX(payer_type,payer_id,created),INDEX(state,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_recurring_orders (
 id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,author VARCHAR(64) NOT NULL,market VARCHAR(32) NOT NULL,item VARCHAR(48) NOT NULL,
 fixture_id CHAR(32) NOT NULL,quantity INT UNSIGNED NOT NULL,price INT UNSIGNED NOT NULL,interval_seconds INT UNSIGNED NOT NULL,next_due BIGINT NOT NULL,
 last_request CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,state VARCHAR(16) NOT NULL DEFAULT 'active',issue VARCHAR(180) NOT NULL DEFAULT '',
 INDEX(company_id),INDEX(state,next_due)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_counter_menu (
 fixture_id CHAR(32) NOT NULL,item_id VARCHAR(48) NOT NULL,title VARCHAR(60) NOT NULL,description VARCHAR(180) NOT NULL DEFAULT '',
 PRIMARY KEY(fixture_id,item_id),FOREIGN KEY(fixture_id,item_id) REFERENCES fb_prices(fixture_id,item_id) ON DELETE CASCADE
) ENGINE=InnoDB;
