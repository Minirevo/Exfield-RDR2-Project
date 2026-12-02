-- MariaDB additive migration. Apply after 003_transport_stables and employment migrations.
ALTER TABLE fl_wagons ADD COLUMN IF NOT EXISTS rental_id VARCHAR(32) NOT NULL DEFAULT '';
CREATE INDEX IF NOT EXISTS ix_wagon_rental ON fl_wagons(rental_id);
CREATE TABLE IF NOT EXISTS fp_transport_settings (
 building_id CHAR(32) NOT NULL PRIMARY KEY, settings_json LONGTEXT NOT NULL CHECK(JSON_VALID(settings_json))
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_transport_rentals (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 renter_type VARCHAR(16) NOT NULL,renter_id VARCHAR(64) NOT NULL,renter_bank BIGINT UNSIGNED NOT NULL,
 provider_bank BIGINT UNSIGNED NOT NULL DEFAULT 0,home VARCHAR(32) NOT NULL,
 rate INT UNSIGNED NOT NULL,deposit INT UNSIGNED NOT NULL,fee INT UNSIGNED NOT NULL,
 initial_condition INT UNSIGNED NOT NULL,value_minor INT UNSIGNED NOT NULL,
 expires BIGINT UNSIGNED NOT NULL,state VARCHAR(16) NOT NULL,created BIGINT UNSIGNED NOT NULL,
 returned BIGINT UNSIGNED NOT NULL DEFAULT 0,refund INT UNSIGNED NOT NULL DEFAULT 0,
 debt INT UNSIGNED NOT NULL DEFAULT 0,provider_due INT UNSIGNED NOT NULL DEFAULT 0,
 INDEX ix_rental_renter(renter_type,renter_id,state),INDEX ix_rental_wagon(wagon_id,state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_transport_offers (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 asset_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 active_asset CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NULL UNIQUE,
 kind VARCHAR(16) NOT NULL,mode VARCHAR(16) NOT NULL,stable VARCHAR(32) NOT NULL,
 seller_type VARCHAR(16) NOT NULL,seller_id VARCHAR(64) NOT NULL,seller_bank BIGINT UNSIGNED NOT NULL,
 target_id VARCHAR(64) NOT NULL DEFAULT '',price INT UNSIGNED NOT NULL,deposit INT UNSIGNED NOT NULL DEFAULT 0,
 state VARCHAR(16) NOT NULL,details LONGTEXT NOT NULL CHECK(JSON_VALID(details)),
 buyer_type VARCHAR(16) NOT NULL DEFAULT '',buyer_id VARCHAR(64) NOT NULL DEFAULT '',
 buyer_bank BIGINT UNSIGNED NOT NULL DEFAULT 0,created BIGINT UNSIGNED NOT NULL,
 INDEX ix_offer_site(stable,state),INDEX ix_offer_owner(seller_type,seller_id,state)
) ENGINE=InnoDB;
UPDATE frontier_horses SET status='stored' WHERE status='dead';
