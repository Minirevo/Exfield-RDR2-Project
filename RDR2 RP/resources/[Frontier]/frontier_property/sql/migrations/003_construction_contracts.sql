-- Apply after 001 and 002. Existing buildings are unchanged.
CREATE TABLE IF NOT EXISTS fp_build_contracts (
 building_id CHAR(32) PRIMARY KEY,
 contract_json LONGTEXT NOT NULL CHECK(JSON_VALID(contract_json)),
 FOREIGN KEY(building_id) REFERENCES fp_buildings(id) ON DELETE CASCADE
) ENGINE=InnoDB;
