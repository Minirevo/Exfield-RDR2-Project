-- Apply after the existing economy, inventory and logistics migrations. No wipe.
CREATE TABLE IF NOT EXISTS fs_members (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 department VARCHAR(24) NOT NULL, rank_no TINYINT UNSIGNED NOT NULL,
 name VARCHAR(100) NOT NULL, appointed_by VARCHAR(64) NOT NULL,
 locker_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 active BOOLEAN NOT NULL DEFAULT TRUE, created BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_payments (
 id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 kind VARCHAR(16) NOT NULL, department VARCHAR(24) NOT NULL,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 debit_id BIGINT UNSIGNED NOT NULL DEFAULT 0, credit_id BIGINT UNSIGNED NOT NULL DEFAULT 0,
 amount INT UNSIGNED NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'pending',
 receipt VARCHAR(64) NOT NULL DEFAULT '', created BIGINT UNSIGNED NOT NULL,
 KEY fs_payment_state(state,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_supply_orders (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 officer VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, department VARCHAR(24) NOT NULL,
 items LONGTEXT NOT NULL CHECK(JSON_VALID(items)), amount INT UNSIGNED NOT NULL,
 state VARCHAR(16) NOT NULL DEFAULT 'pending', created BIGINT UNSIGNED NOT NULL,
 KEY fs_supply_officer(officer,state,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_cases (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, department VARCHAR(24) NOT NULL,
 officer VARCHAR(64) NOT NULL, suspect VARCHAR(64) NOT NULL DEFAULT '', suspect_name VARCHAR(100) NOT NULL DEFAULT '',
 title VARCHAR(120) NOT NULL, description TEXT NOT NULL, status VARCHAR(16) NOT NULL DEFAULT 'open',
 created BIGINT UNSIGNED NOT NULL, KEY fs_case_suspect(suspect,status)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_notes (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, case_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 officer VARCHAR(64) NOT NULL, body TEXT NOT NULL, created BIGINT UNSIGNED NOT NULL,
 KEY fs_notes_case(case_id,id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_warrants (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, case_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 suspect VARCHAR(64) NOT NULL, suspect_name VARCHAR(100) NOT NULL, officer VARCHAR(64) NOT NULL,
 department VARCHAR(24) NOT NULL, kind VARCHAR(16) NOT NULL, reason VARCHAR(255) NOT NULL,
 bounty INT UNSIGNED NOT NULL DEFAULT 0, status VARCHAR(16) NOT NULL DEFAULT 'active', created BIGINT UNSIGNED NOT NULL,
 KEY fs_warrant_suspect(suspect,status)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_fines (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, case_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 department VARCHAR(24) NOT NULL, officer VARCHAR(64) NOT NULL, officer_name VARCHAR(100) NOT NULL,
 suspect VARCHAR(64) NOT NULL, suspect_name VARCHAR(100) NOT NULL, reason VARCHAR(255) NOT NULL,
 amount INT UNSIGNED NOT NULL, status VARCHAR(16) NOT NULL DEFAULT 'pending', payment_id VARCHAR(80) NULL,
 created BIGINT UNSIGNED NOT NULL, due_at BIGINT UNSIGNED NOT NULL, paid_at BIGINT UNSIGNED NULL,
 KEY fs_fine_suspect(suspect,status)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_custody (
 suspect VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 case_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, officer VARCHAR(64) NOT NULL,
 department VARCHAR(24) NOT NULL, status VARCHAR(16) NOT NULL,
 remaining INT UNSIGNED NOT NULL DEFAULT 0, expires BIGINT UNSIGNED NOT NULL DEFAULT 0,
 updated BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_evidence (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, case_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 officer VARCHAR(64) NOT NULL, department VARCHAR(24) NOT NULL, suspect VARCHAR(64) NOT NULL,
 container_kind CHAR(1) NOT NULL, slot_no INT UNSIGNED NOT NULL, revision BIGINT UNSIGNED NOT NULL,
 item_id VARCHAR(48) NOT NULL, instance_id VARCHAR(64) NOT NULL DEFAULT '', quantity INT UNSIGNED NOT NULL,
 reason VARCHAR(255) NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'pending', created BIGINT UNSIGNED NOT NULL,
 KEY fs_evidence_case(case_id,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_dispatch (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, reporter VARCHAR(64) NOT NULL DEFAULT '',
 category VARCHAR(32) NOT NULL, description VARCHAR(255) NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 status VARCHAR(16) NOT NULL DEFAULT 'open', responder VARCHAR(64) NOT NULL DEFAULT '',
 created BIGINT UNSIGNED NOT NULL, KEY fs_dispatch_status(status,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fs_audit (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, actor VARCHAR(64) NOT NULL, department VARCHAR(24) NOT NULL,
 action VARCHAR(32) NOT NULL, subject VARCHAR(80) NOT NULL, detail TEXT NOT NULL, created BIGINT UNSIGNED NOT NULL,
 KEY fs_audit_department(department,id)
) ENGINE=InnoDB;
INSERT IGNORE INTO frontier_economy_accounts(owner_type,owner_id,account_type,currency,balance_minor)
SELECT 'sheriff_service',d.id,'treasury','USD',0 FROM (
 SELECT 'valentine' id UNION ALL SELECT 'strawberry' UNION ALL SELECT 'blackwater' UNION ALL SELECT 'rhodes' UNION ALL SELECT 'saintdenis' UNION ALL SELECT 'tumbleweed' UNION ALL SELECT 'annesburg' UNION ALL SELECT 'armadillo'
) d;
