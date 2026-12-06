-- Existing ranks keep their legacy broad permissions until a shareholder enables scoped work.
CREATE TABLE IF NOT EXISTS fb_workplace_policies (
 rank_id CHAR(32) NOT NULL PRIMARY KEY,
 policy LONGTEXT NOT NULL,
 FOREIGN KEY(rank_id) REFERENCES fb_ranks(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_workplace_names (
 company_id CHAR(32) NOT NULL,
 facility_id CHAR(32) NOT NULL,
 label VARCHAR(60) NOT NULL,
 PRIMARY KEY(company_id,facility_id),
 FOREIGN KEY(company_id) REFERENCES fb_companies(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Station order progress derives from existing durable production jobs, not a second simulation.
CREATE TABLE IF NOT EXISTS fb_production_orders (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 company_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 station_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 recipe VARCHAR(64) NOT NULL, recipe_name VARCHAR(100) NOT NULL, output_item VARCHAR(64) NOT NULL,
 target_units INT UNSIGNED NOT NULL, units_per_batch INT UNSIGNED NOT NULL,
 state ENUM('open','closed') NOT NULL DEFAULT 'open',created BIGINT UNSIGNED NOT NULL,
 active_station CHAR(32) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS (CASE WHEN state='open' THEN RTRIM(station_id) ELSE NULL END) STORED,
 UNIQUE KEY ix_company_order_active(active_station),KEY ix_company_order_company(company_id,state)
) ENGINE=InnoDB;
ALTER TABLE frontier_production_station_jobs ADD COLUMN IF NOT EXISTS company_order_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NULL,
 ADD COLUMN IF NOT EXISTS company_order_units INT UNSIGNED NOT NULL DEFAULT 0,
 ADD INDEX IF NOT EXISTS ix_company_order_jobs(company_order_id,state);
