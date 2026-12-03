-- Apply after 001_sheriff.sql. No destructive changes.
CREATE TABLE IF NOT EXISTS fs_duty_loadouts (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 department VARCHAR(24) NOT NULL,
 phase ENUM('civilian','entering','duty','leaving') NOT NULL,
 operation_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 first_swap TINYINT UNSIGNED NOT NULL DEFAULT 1,
 updated BIGINT UNSIGNED NOT NULL,
 KEY fs_loadout_phase(phase,updated)
) ENGINE=InnoDB;
