-- Additive migration; back up database and stop FXServer first.
CREATE TABLE IF NOT EXISTS fs_crime_profiles (
 case_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 suspect_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 active_actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL UNIQUE,
 department VARCHAR(24) NOT NULL, points INT UNSIGNED NOT NULL, stars TINYINT UNSIGNED NOT NULL,
 bounty INT UNSIGNED NOT NULL, identified BOOLEAN NOT NULL DEFAULT FALSE,
 suspect_name VARCHAR(100) NOT NULL DEFAULT '', model BIGINT NOT NULL DEFAULT 0,
 description VARCHAR(255) NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'active',
 updated BIGINT UNSIGNED NOT NULL, expires BIGINT UNSIGNED NOT NULL DEFAULT 0,
 KEY fs_crime_board(state,department,stars,updated), KEY fs_crime_expiry(state,expires)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_crime_reports (
 id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 case_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 dispatch_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 offence VARCHAR(24) NOT NULL, department VARCHAR(24) NOT NULL,
 witness VARCHAR(32) NOT NULL, description VARCHAR(255) NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 points INT UNSIGNED NOT NULL, created BIGINT UNSIGNED NOT NULL,
 KEY fs_crime_reports_case(case_id,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_crime_inbox (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 suspect_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 offence VARCHAR(24) NOT NULL, department VARCHAR(24) NOT NULL,
 model BIGINT NOT NULL, description VARCHAR(255) NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 created BIGINT UNSIGNED NOT NULL, KEY fs_crime_inbox_created(created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_pickpocket_cooldowns (
 actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 next_at BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
