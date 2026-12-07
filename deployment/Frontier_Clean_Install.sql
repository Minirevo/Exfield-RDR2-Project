-- FRONTIER ROLEPLAY - CLEAN DATABASE INSTALL
-- Schema snapshot: Performance V2, base a7d896ab725c203e8bc96479d9c16bf8cdd9971f
-- MariaDB; select the existing EMPTY hosting database before importing.
-- Stop FXServer first. Do not use on a database with existing tables.
-- Requires CREATE/ALTER/INDEX/CREATE ROUTINE/ALTER ROUTINE/EXECUTE/TRIGGER
-- and normal DML privileges in the selected database.
-- Do not use a client configured to continue after SQL errors.
-- No database creation, credentials, legacy player data or DROP TABLE statements.
-- SQL DDL commits implicitly: if import fails, stop and investigate before retrying.
SET NAMES utf8mb4;
SET SESSION time_zone = '+00:00';
SET SESSION foreign_key_checks = 1;
SET SESSION default_storage_engine = InnoDB;

DELIMITER //
CREATE PROCEDURE frontier_clean_install_guard()
BEGIN
 IF DATABASE() IS NULL THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Select an empty database before importing';
 END IF;
 IF EXISTS (SELECT 1 FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE()) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Database is not empty. Clean install aborted; do not continue on error.';
 END IF;
END//
DELIMITER ;
CALL frontier_clean_install_guard();
DROP PROCEDURE frontier_clean_install_guard;

-- VORP base tables from VORPCORE/VORP_txAdmin MariaDB.sql, commit 74535e3593968091a534c7dd752d73f3a1a53098
-- Only active core/character tables; no legacy gameplay data or item seeds.
CREATE TABLE  `users` (
  `identifier` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `group` varchar(50) DEFAULT 'user',
  `warnings` int(11) DEFAULT 0,
  `banned` tinyint(1) DEFAULT NULL,
  `banneduntil` int(10) DEFAULT 0,
  `char` INT DEFAULT 5, /* max characters allowed*/
  `max_jobs` INT DEFAULT 3, /* max jobs allowed*/
  PRIMARY KEY (`identifier`),
  UNIQUE KEY `identifier` (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=UTF8MB4;

CREATE TABLE `characters` (
  `identifier` VARCHAR(50) COLLATE utf8mb4_bin NOT NULL DEFAULT '',
  `steamname` VARCHAR(50) COLLATE utf8mb4_bin NOT NULL DEFAULT '',
  `charidentifier` INT(11) NOT NULL AUTO_INCREMENT,
  `group` VARCHAR(10) COLLATE utf8mb4_bin DEFAULT 'user',
  `money` double(11, 2) DEFAULT 0.00,
  `gold` double(11, 2) DEFAULT 0.00,
  `rol` double(11, 2) NOT NULL DEFAULT 0.00,
  `xp` INT(11) DEFAULT 0,
  `healthouter` INT(4) DEFAULT 500,
  `healthinner` INT(4) DEFAULT 100,
  `staminaouter` INT(4) DEFAULT 100,
  `staminainner` INT(4) DEFAULT 100,
  `hours` float NOT NULL DEFAULT 0,
  `LastLogin` date DEFAULT NULL,
  `inventory` longtext COLLATE utf8mb4_bin DEFAULT NULL,
  `slots` DECIMAL(20,1) NOT NULL DEFAULT 35.0,
  `job` VARCHAR(50) COLLATE utf8mb4_bin DEFAULT 'unemployed',
  `joblabel` VARCHAR(255) COLLATE utf8mb4_bin DEFAULT 'Unemployed',
  `multijobs` LONGTEXT COLLATE utf8mb4_bin DEFAULT '{}',
  `meta` VARCHAR(255) COLLATE utf8mb4_bin NOT NULL DEFAULT '{}',
  `firstname` VARCHAR(50) COLLATE utf8mb4_bin DEFAULT ' ',
  `lastname` VARCHAR(50) COLLATE utf8mb4_bin DEFAULT ' ',
  `character_desc` MEDIUMTEXT NOT NULL DEFAULT ' ' COLLATE 'utf8mb4_bin',
  `gender` VARCHAR(50) NOT NULL DEFAULT ' ' COLLATE 'utf8mb4_bin',
  `age` INT(11) NOT NULL DEFAULT '0',
  `nickname` VARCHAR(50) NULL DEFAULT ' ' COLLATE 'utf8mb4_bin',
  `skinPlayer` longtext COLLATE utf8mb4_bin DEFAULT NULL,
  `compPlayer` longtext COLLATE utf8mb4_bin DEFAULT NULL,
  `compTints` LONGTEXT NULL DEFAULT NULL COLLATE 'utf8mb4_bin',
  `jobgrade` INT(11) DEFAULT 0,
  `coords` LONGTEXT COLLATE utf8mb4_bin DEFAULT '{}',
  `status` varchar(140) COLLATE utf8mb4_bin DEFAULT '{}',
  `isdead` tinyint(1) DEFAULT 0,
  `skills` LONGTEXT COLLATE utf8mb4_bin DEFAULT NULL,
  `walk` VARCHAR(50) COLLATE utf8mb4_bin DEFAULT 'noanim',
  `gunsmith` double(11, 2) DEFAULT 0.00,
  `ammo` longtext COLLATE utf8mb4_bin DEFAULT '{}',
  `discordid` VARCHAR(255) COLLATE utf8mb4_bin DEFAULT '0',
  `lastjoined` longtext COLLATE utf8mb4_bin DEFAULT '[]',
  UNIQUE KEY `identifier_charidentifier` (`identifier`, `charidentifier`) USING BTREE,
  KEY `charidentifier` (`charidentifier`) USING BTREE,
  KEY `identifier` (`identifier`), 
  KEY `compPlayer` (`compPlayer`(768)),
  KEY `inventory` (`inventory`(768)),

  KEY `money` (`money`),
  KEY `meta` (`meta`),
  KEY `steamname` (`steamname`),
  CONSTRAINT `FK_characters_users` FOREIGN KEY (`identifier`) REFERENCES `users` (`identifier`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_bin ROW_FORMAT = DYNAMIC;

CREATE TABLE `outfits` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`identifier` VARCHAR(50) NOT NULL COLLATE 'utf8mb4_bin',
	`charidentifier` INT(11) NULL DEFAULT NULL,
	`title` VARCHAR(255) NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`comps` LONGTEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',
	`compTints` LONGTEXT NULL DEFAULT NULL COLLATE 'utf8mb4_general_ci',

	PRIMARY KEY (`id`) USING BTREE,
	INDEX `idx_outfits_character` (`identifier`, `charidentifier`) USING BTREE,

	CONSTRAINT `FK_outfits_characters`
	FOREIGN KEY (`identifier`, `charidentifier`)
	REFERENCES `characters` (`identifier`, `charidentifier`)
	ON UPDATE CASCADE
	ON DELETE CASCADE
)
COLLATE='utf8mb4_general_ci'
ENGINE=InnoDB
ROW_FORMAT=DYNAMIC;

CREATE TABLE `whitelist` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`identifier` VARCHAR(50) NOT NULL COLLATE 'utf8mb4_bin',
	`status` TINYINT(1) NULL DEFAULT NULL,
	`firstconnection` TINYINT(1) NULL DEFAULT '1',
	`discordid` VARCHAR(255) NULL DEFAULT '0' COLLATE 'utf8mb4_general_ci',
	PRIMARY KEY (`id`) USING BTREE,
	UNIQUE INDEX `identifier` (`identifier`) USING BTREE
)COLLATE='utf8mb4_general_ci' ENGINE=InnoDB ROW_FORMAT=DYNAMIC AUTO_INCREMENT=1;


-- ===== frontier_core/sql/migrations/001_characters.sql =====
CREATE TABLE IF NOT EXISTS frontier_character_identities (
    id CHAR(34) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    provider VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    provider_character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_identifier VARCHAR(128) NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (provider, provider_character_id),
    UNIQUE KEY uq_frontier_character_id (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_character_data (
    character_id CHAR(34) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    firstname VARCHAR(96) NULL,
    lastname VARCHAR(96) NULL,
    full_name VARCHAR(193) NULL,
    date_of_birth DATE NULL,
    gender VARCHAR(48) NULL,
    metadata_json TEXT NOT NULL,
    attributes_json TEXT NOT NULL,
    version INT UNSIGNED NOT NULL DEFAULT 1,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    PRIMARY KEY (character_id),
    CONSTRAINT fk_frontier_character_data FOREIGN KEY (character_id)
        REFERENCES frontier_character_identities (id),
    CONSTRAINT ck_frontier_character_metadata CHECK (JSON_VALID(metadata_json)),
    CONSTRAINT ck_frontier_character_attributes CHECK (JSON_VALID(attributes_json))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_economy/sql/migrations/001_create_economy_tables.sql =====
-- Apply to the RedM schema with a migration account. MySQL 8.0.16+ or MariaDB 10.6+.
CREATE TABLE IF NOT EXISTS frontier_economy_accounts (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    owner_type VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    account_type VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    currency CHAR(3) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'USD',
    balance_minor BIGINT UNSIGNED NOT NULL DEFAULT 0,
    PRIMARY KEY (id),
    UNIQUE KEY uq_frontier_economy_owner_account (owner_type, owner_id, account_type, currency),
    CONSTRAINT ck_frontier_economy_balance CHECK (balance_minor <= 9000000000000),
    CONSTRAINT ck_frontier_economy_currency CHECK (currency = 'USD')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_economy_operations (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    actor VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    request_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    fingerprint BINARY(32) NOT NULL,
    kind ENUM('credit', 'debit', 'transfer') NOT NULL,
    reason VARCHAR(255) NOT NULL,
    reference_text VARCHAR(128) NOT NULL,
    metadata_json TEXT NOT NULL,
    completed BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (id),
    UNIQUE KEY uq_frontier_economy_request (actor, request_key),
    CONSTRAINT ck_frontier_economy_metadata CHECK (JSON_VALID(metadata_json))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_economy_ledger (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    operation_id BIGINT UNSIGNED NOT NULL,
    account_id BIGINT UNSIGNED NOT NULL,
    related_account_id BIGINT UNSIGNED NULL,
    entry_type ENUM('credit', 'debit') NOT NULL,
    amount_minor BIGINT UNSIGNED NOT NULL,
    currency CHAR(3) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    balance_before BIGINT UNSIGNED NOT NULL,
    balance_after BIGINT UNSIGNED NOT NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (id),
    KEY ix_frontier_economy_history (account_id, id),
    UNIQUE KEY uq_frontier_economy_entry (operation_id, account_id),
    CONSTRAINT fk_frontier_economy_operation FOREIGN KEY (operation_id) REFERENCES frontier_economy_operations (id),
    CONSTRAINT fk_frontier_economy_account FOREIGN KEY (account_id) REFERENCES frontier_economy_accounts (id),
    CONSTRAINT fk_frontier_economy_related FOREIGN KEY (related_account_id) REFERENCES frontier_economy_accounts (id),
    CONSTRAINT ck_frontier_economy_entry CHECK (
        amount_minor BETWEEN 1 AND 9000000000000
        AND balance_before <= 9000000000000 AND balance_after <= 9000000000000
        AND ((entry_type = 'credit' AND balance_after = balance_before + amount_minor)
          OR (entry_type = 'debit' AND balance_before = balance_after + amount_minor))
        AND currency = 'USD'
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_economy/sql/migrations/002_create_economy_routine.sql =====
-- Frontier Economy v1 stored procedures.
-- Apply this file with the RedM server stopped, using a database account
-- that can create/replace procedures and access the Frontier Economy tables.
-- MariaDB 10.6+ / MySQL 8.0.16+.
--
-- This file is intended for a SQL client that understands DELIMITER
-- (for example HeidiSQL). Do not execute the DELIMITER lines through oxmysql.

DROP PROCEDURE IF EXISTS frontier_economy_apply_v1;
DROP PROCEDURE IF EXISTS frontier_economy_provision_v1;

DELIMITER //

CREATE PROCEDURE frontier_economy_apply_v1 (
    IN p_actor VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin,
    IN p_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin,
    IN p_kind VARCHAR(8) CHARACTER SET ascii COLLATE ascii_bin,
    IN p_debit BIGINT UNSIGNED,
    IN p_credit BIGINT UNSIGNED,
    IN p_amount BIGINT UNSIGNED,
    IN p_reason VARCHAR(255) CHARACTER SET utf8mb4,
    IN p_reference VARCHAR(128) CHARACTER SET utf8mb4,
    IN p_metadata TEXT CHARACTER SET utf8mb4,
    IN p_currency CHAR(3) CHARACTER SET ascii COLLATE ascii_bin
)
SQL SECURITY DEFINER
apply_request: BEGIN
    DECLARE v_id BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_hash BINARY(32);
    DECLARE v_existing_hash BINARY(32) DEFAULT NULL;
    DECLARE v_completed BOOLEAN DEFAULT FALSE;
    DECLARE v_first_id BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_second_id BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_first_balance BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_second_balance BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_debit_balance BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_credit_balance BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_time DATETIME(6);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Validate all inputs here as well as in Lua. The procedure is the
    -- final authority for every balance-changing operation.
    IF p_actor IS NULL OR CHAR_LENGTH(p_actor) < 1 OR CHAR_LENGTH(p_actor) > 128
        OR p_key IS NULL OR CHAR_LENGTH(p_key) < 1 OR CHAR_LENGTH(p_key) > 96
        OR p_reason IS NULL OR CHAR_LENGTH(TRIM(p_reason)) < 1 OR CHAR_LENGTH(p_reason) > 255
        OR p_reference IS NULL OR CHAR_LENGTH(p_reference) > 128 THEN
        SELECT 'invalid_request' AS code;
        LEAVE apply_request;
    END IF;

    IF p_amount IS NULL OR p_amount < 1 OR p_amount > 9000000000000 THEN
        SELECT 'invalid_amount' AS code;
        LEAVE apply_request;
    END IF;

    IF p_currency IS NULL OR p_currency <> 'USD'
        OR p_kind IS NULL OR p_debit IS NULL OR p_credit IS NULL
        OR NOT (
            (p_kind = 'credit' AND p_debit = 0 AND p_credit > 0)
            OR (p_kind = 'debit' AND p_debit > 0 AND p_credit = 0)
            OR (p_kind = 'transfer' AND p_debit > 0 AND p_credit > 0 AND p_debit <> p_credit)
        ) THEN
        SELECT 'invalid_account' AS code;
        LEAVE apply_request;
    END IF;

    IF p_metadata IS NULL OR OCTET_LENGTH(p_metadata) > 4096 OR JSON_VALID(p_metadata) = 0 THEN
        SELECT 'invalid_metadata' AS code;
        LEAVE apply_request;
    END IF;

    -- Include field lengths in the fingerprint so concatenated values
    -- cannot produce ambiguous request fingerprints.
    SET v_hash = UNHEX(SHA2(CONCAT(
        p_kind, ':', p_debit, ':', p_credit, ':', p_amount, ':',
        OCTET_LENGTH(p_reason), ':', p_reason,
        OCTET_LENGTH(p_reference), ':', p_reference,
        OCTET_LENGTH(p_metadata), ':', p_metadata,
        p_currency
    ), 256));

    START TRANSACTION;

    -- Claim the idempotency key before locking accounts. A concurrent
    -- retry waits for this transaction to commit or roll back.
    INSERT INTO frontier_economy_operations (
        actor, request_key, fingerprint, kind, reason, reference_text, metadata_json
    )
    VALUES (
        p_actor, p_key, v_hash, p_kind, p_reason, p_reference, p_metadata
    )
    ON DUPLICATE KEY UPDATE id = LAST_INSERT_ID(id);

    SELECT id, fingerprint, completed
      INTO v_id, v_existing_hash, v_completed
      FROM frontier_economy_operations
     WHERE actor = p_actor AND request_key = p_key
     FOR UPDATE;

    IF v_existing_hash <> v_hash THEN
        ROLLBACK;
        SELECT 'idempotency_conflict' AS code;
        LEAVE apply_request;
    END IF;

    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, CAST(v_id AS CHAR) AS operation_id, 1 AS replayed;
        LEAVE apply_request;
    END IF;

    -- Lock account rows in ascending ID order to avoid opposing-transfer
    -- deadlocks. A zero account ID means that side of the operation is absent.
    SET v_first_id = CASE
        WHEN p_debit = 0 THEN p_credit
        WHEN p_credit = 0 THEN p_debit
        ELSE LEAST(p_debit, p_credit)
    END;
    SET v_second_id = CASE
        WHEN p_kind = 'transfer' THEN GREATEST(p_debit, p_credit)
        ELSE 0
    END;

    SELECT balance_minor
      INTO v_first_balance
      FROM frontier_economy_accounts
     WHERE id = v_first_id AND currency = p_currency
     FOR UPDATE;

    IF v_second_id <> 0 THEN
        SELECT balance_minor
          INTO v_second_balance
          FROM frontier_economy_accounts
         WHERE id = v_second_id AND currency = p_currency
         FOR UPDATE;
    END IF;

    IF v_first_balance IS NULL OR (v_second_id <> 0 AND v_second_balance IS NULL) THEN
        ROLLBACK;
        SELECT 'account_not_found' AS code;
        LEAVE apply_request;
    END IF;

    SET v_debit_balance = CASE
        WHEN p_debit = 0 THEN NULL
        WHEN p_debit = v_first_id THEN v_first_balance
        ELSE v_second_balance
    END;
    SET v_credit_balance = CASE
        WHEN p_credit = 0 THEN NULL
        WHEN p_credit = v_first_id THEN v_first_balance
        ELSE v_second_balance
    END;

    IF p_debit <> 0 AND v_debit_balance < p_amount THEN
        ROLLBACK;
        SELECT 'insufficient_funds' AS code;
        LEAVE apply_request;
    END IF;

    IF p_credit <> 0 AND v_credit_balance > 9000000000000 - p_amount THEN
        ROLLBACK;
        SELECT 'balance_limit' AS code;
        LEAVE apply_request;
    END IF;

    SET v_time = UTC_TIMESTAMP(6);

    IF p_debit <> 0 THEN
        UPDATE frontier_economy_accounts
           SET balance_minor = v_debit_balance - p_amount
         WHERE id = p_debit;

        INSERT INTO frontier_economy_ledger (
            operation_id, account_id, related_account_id, entry_type,
            amount_minor, currency, balance_before, balance_after, created_at
        )
        VALUES (
            v_id, p_debit, NULLIF(p_credit, 0), 'debit',
            p_amount, p_currency, v_debit_balance,
            v_debit_balance - p_amount, v_time
        );
    END IF;

    IF p_credit <> 0 THEN
        UPDATE frontier_economy_accounts
           SET balance_minor = v_credit_balance + p_amount
         WHERE id = p_credit;

        INSERT INTO frontier_economy_ledger (
            operation_id, account_id, related_account_id, entry_type,
            amount_minor, currency, balance_before, balance_after, created_at
        )
        VALUES (
            v_id, p_credit, NULLIF(p_debit, 0), 'credit',
            p_amount, p_currency, v_credit_balance,
            v_credit_balance + p_amount, v_time
        );
    END IF;

    UPDATE frontier_economy_operations
       SET completed = TRUE
     WHERE id = v_id;

    COMMIT;

    SELECT 'ok' AS code, CAST(v_id AS CHAR) AS operation_id, 0 AS replayed;
END//

CREATE PROCEDURE frontier_economy_provision_v1 (
    IN p_character VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_cash BIGINT UNSIGNED;
    DECLARE v_op BIGINT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    IF p_character IS NULL
        OR CHAR_LENGTH(p_character) < 1
        OR CHAR_LENGTH(p_character) > 64
        OR p_character NOT REGEXP '^[A-Za-z0-9_-]+$' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid Frontier character identifier';
    END IF;

    START TRANSACTION;
    -- The starter grant is atomic with creation of the cash account.
    -- Existing cash accounts, including zero-balance ones, are untouched.
    INSERT IGNORE INTO frontier_economy_accounts
        (owner_type, owner_id, account_type, currency, balance_minor)
    VALUES ('character', p_character, 'cash', 'USD', 2000);
    IF ROW_COUNT() = 1 THEN
        SET v_cash = LAST_INSERT_ID();
        INSERT INTO frontier_economy_operations
          (actor, request_key, fingerprint, kind, reason, reference_text, metadata_json, completed)
        VALUES ('system:provision', CONCAT('opening:',p_character), UNHEX(SHA2(CONCAT('opening:',p_character),256)),
          'credit', 'New character opening cash', p_character, '{}', TRUE);
        SET v_op = LAST_INSERT_ID();
        INSERT INTO frontier_economy_ledger
          (operation_id, account_id, related_account_id, entry_type, amount_minor, currency, balance_before, balance_after, created_at)
        VALUES (v_op, v_cash, NULL, 'credit', 2000, 'USD', 0, 2000, UTC_TIMESTAMP(6));
    END IF;
    INSERT INTO frontier_economy_accounts (owner_type, owner_id, account_type)
    VALUES ('character', p_character, 'bank') ON DUPLICATE KEY UPDATE id = id;
    COMMIT;
END//

DELIMITER ;

-- ===== frontier_economy/sql/migrations/003_frontier_character_owners.sql =====
-- With both Frontier resources stopped. Existing accounts came from VORP characters.
CREATE TABLE IF NOT EXISTS frontier_economy_identity_cutover (
    id TINYINT UNSIGNED NOT NULL PRIMARY KEY,
    completed_at DATETIME(6) NOT NULL,
    CONSTRAINT ck_frontier_economy_cutover CHECK (id = 1)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS frontier_economy_owner_upgrade (
    account_id BIGINT UNSIGNED NOT NULL PRIMARY KEY,
    old_owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    new_owner_id CHAR(34) CHARACTER SET ascii COLLATE ascii_bin NOT NULL
) ENGINE=InnoDB;

DROP PROCEDURE IF EXISTS frontier_economy_upgrade_owners;
DELIMITER //
CREATE PROCEDURE frontier_economy_upgrade_owners()
upgrade_owners: BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    IF EXISTS (SELECT 1 FROM frontier_economy_identity_cutover WHERE id = 1) THEN
        COMMIT;
        LEAVE upgrade_owners;
    END IF;
    IF EXISTS (SELECT 1 FROM frontier_economy_owner_upgrade) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Existing owner audit entries without a cutover marker';
    END IF;

    IF EXISTS (
        SELECT 1 FROM frontier_economy_accounts a
        WHERE a.owner_type = 'character'
          AND (a.owner_id NOT REGEXP '^[1-9][0-9]*$'
            OR (SELECT COUNT(*) FROM characters c
                WHERE CAST(c.charidentifier AS CHAR CHARACTER SET ascii) COLLATE ascii_bin = a.owner_id) <> 1)
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Unresolved or ambiguous legacy Economy owner; see preflight query';
    END IF;

    -- Generate one identity per legacy character. Preserve identities already resolved by Core.
    INSERT INTO frontier_character_identities
        (id, provider, provider_character_id, account_identifier, created_at, updated_at)
    SELECT CONCAT('f_', REPLACE(UUID(), '-', '')), 'vorp', legacy.owner_id, NULLIF(c.identifier, ''),
           UTC_TIMESTAMP(6), UTC_TIMESTAMP(6)
    FROM (SELECT DISTINCT owner_id FROM frontier_economy_accounts WHERE owner_type = 'character') legacy
    JOIN characters c ON CAST(c.charidentifier AS CHAR CHARACTER SET ascii) COLLATE ascii_bin = legacy.owner_id
    ON DUPLICATE KEY UPDATE id = frontier_character_identities.id;

    IF EXISTS (
        SELECT 1 FROM frontier_economy_accounts a
        JOIN characters c ON CAST(c.charidentifier AS CHAR CHARACTER SET ascii) COLLATE ascii_bin = a.owner_id
        LEFT JOIN frontier_character_identities i ON i.provider = 'vorp' AND i.provider_character_id = a.owner_id
        WHERE a.owner_type = 'character'
          AND (i.id IS NULL OR (i.account_identifier IS NOT NULL
             AND NOT (BINARY i.account_identifier <=> BINARY NULLIF(c.identifier, ''))))
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Conflicting Frontier identity mapping or account identifier';
    END IF;

    INSERT INTO frontier_economy_owner_upgrade (account_id, old_owner_id, new_owner_id)
    SELECT a.id, a.owner_id, i.id
    FROM frontier_economy_accounts a
    JOIN frontier_character_identities i ON i.provider = 'vorp' AND i.provider_character_id = a.owner_id
    WHERE a.owner_type = 'character';

    IF (SELECT COUNT(*) FROM frontier_economy_owner_upgrade) <>
       (SELECT COUNT(*) FROM frontier_economy_accounts WHERE owner_type = 'character') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Incomplete Frontier Economy owner mapping';
    END IF;

    UPDATE frontier_economy_accounts a
    JOIN frontier_economy_owner_upgrade m ON m.account_id = a.id AND m.old_owner_id = a.owner_id
    SET a.owner_id = m.new_owner_id
    WHERE a.owner_type = 'character';

    INSERT INTO frontier_economy_identity_cutover (id, completed_at) VALUES (1, UTC_TIMESTAMP(6));
    COMMIT;
END//
DELIMITER ;
CALL frontier_economy_upgrade_owners();
DROP PROCEDURE frontier_economy_upgrade_owners;

-- ===== frontier_economy/sql/migrations/004_trade_holds.sql =====
-- Use a persistent Economy procedure definer with INSERT/UPDATE on Economy accounts.
DROP PROCEDURE IF EXISTS frontier_economy_provision_trade_hold;
DELIMITER //
CREATE PROCEDURE frontier_economy_provision_trade_hold(
    IN p_reference CHAR(36) CHARACTER SET ascii COLLATE ascii_bin
)
SQL SECURITY DEFINER
BEGIN
    IF p_reference IS NULL OR p_reference NOT REGEXP '^[a-f0-9-]{36}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid trade hold reference';
    END IF;
    INSERT INTO frontier_economy_accounts (owner_type, owner_id, account_type, currency)
    VALUES ('trade_hold', p_reference, 'escrow', 'USD') ON DUPLICATE KEY UPDATE id = id;
END//
DELIMITER ;

-- ===== frontier_economy/sql/migrations/005_trade_npcs.sql =====
DROP PROCEDURE IF EXISTS frontier_economy_provision_trade_npc;
DELIMITER //
CREATE PROCEDURE frontier_economy_provision_trade_npc(IN p_owner VARCHAR(48))
SQL SECURITY DEFINER
BEGIN
    IF p_owner IS NULL OR p_owner NOT REGEXP '^npc_[a-z0-9_]+$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid NPC owner';
    END IF;
    INSERT INTO frontier_economy_accounts(owner_type,owner_id,account_type,currency)
    VALUES('trade_npc',p_owner,'bank','USD') ON DUPLICATE KEY UPDATE id=id;
END//
DELIMITER ;

-- ===== frontier_economy/sql/migrations/006_business_batch.sql =====
-- Atomic, replay-safe multi-recipient business transfers. Apply after Economy 001-005.
DROP PROCEDURE IF EXISTS frontier_economy_business_batch_v1;
DELIMITER //
CREATE PROCEDURE frontier_economy_business_batch_v1(
 IN p_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_debit BIGINT UNSIGNED,
 IN p_reserve BIGINT UNSIGNED,
 IN p_payments MEDIUMTEXT,
 IN p_skip BOOLEAN
)
SQL SECURITY DEFINER
batch: BEGIN
 DECLARE v_op BIGINT UNSIGNED;
 DECLARE v_hash BINARY(32);
 DECLARE v_old_hash BINARY(32);
 DECLARE v_complete BOOLEAN;
 DECLARE v_metadata TEXT;
 DECLARE v_count INT;
 DECLARE v_i INT DEFAULT 0;
 DECLARE v_id BIGINT UNSIGNED;
 DECLARE v_previous BIGINT UNSIGNED DEFAULT 0;
 DECLARE v_amount BIGINT UNSIGNED;
 DECLARE v_total BIGINT UNSIGNED DEFAULT 0;
 DECLARE v_balance BIGINT UNSIGNED;
 DECLARE v_credit BIGINT UNSIGNED;
 DECLARE v_failure VARCHAR(32) DEFAULT NULL;
 DECLARE v_time DATETIME(6);
 DECLARE v_kind VARCHAR(24);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 IF p_key IS NULL OR p_key NOT REGEXP '^business:[a-f0-9]{32}:batch$'
    OR p_debit IS NULL OR p_debit=0 OR p_reserve IS NULL OR p_reserve>9000000000000
    OR p_payments IS NULL OR JSON_VALID(p_payments)=0 OR p_skip IS NULL OR p_skip NOT IN (0,1) THEN
  SELECT 'invalid_request' AS code; LEAVE batch;
 END IF;
 IF JSON_TYPE(p_payments)<>'ARRAY' THEN SELECT 'invalid_request' AS code; LEAVE batch; END IF;
 SET v_count=JSON_LENGTH(p_payments);
 IF v_count NOT BETWEEN 1 AND 10000 OR (p_skip=1 AND (v_count<>1 OR p_reserve<>0)) THEN
  SELECT 'invalid_request' AS code; LEAVE batch;
 END IF;
 -- Validate the complete ordered payload before claiming the idempotency key.
 WHILE v_i<v_count DO
  IF JSON_TYPE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,']')))<>'ARRAY'
      OR JSON_LENGTH(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,']')))<>2
      OR JSON_TYPE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,'][0]')))<>'INTEGER'
      OR JSON_TYPE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,'][1]')))<>'INTEGER' THEN
   SELECT 'invalid_request' AS code; LEAVE batch;
  END IF;
  SET v_id=CAST(JSON_UNQUOTE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,'][0]'))) AS UNSIGNED);
  SET v_amount=CAST(JSON_UNQUOTE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,'][1]'))) AS UNSIGNED);
  IF v_id<=v_previous OR v_id=p_debit OR v_id>9007199254740991 OR v_amount NOT BETWEEN 1 AND 9000000000000
     OR v_total>9000000000000-v_amount THEN SELECT 'invalid_request' AS code; LEAVE batch; END IF;
  SET v_previous=v_id,v_total=v_total+v_amount,v_i=v_i+1;
 END WHILE;
 SET v_hash=UNHEX(SHA2(CONCAT(p_debit,':',p_reserve,':',p_skip,':',p_payments),256));
 START TRANSACTION;
 INSERT INTO frontier_economy_operations(actor,request_key,fingerprint,kind,reason,reference_text,metadata_json)
 VALUES('resource:frontier_business',p_key,v_hash,'transfer','Frontier business batch',p_key,'{}')
 ON DUPLICATE KEY UPDATE id=id;
 SELECT id,fingerprint,completed,metadata_json INTO v_op,v_old_hash,v_complete,v_metadata
 FROM frontier_economy_operations WHERE actor='resource:frontier_business' AND request_key=p_key FOR UPDATE;
 IF v_old_hash<>v_hash THEN ROLLBACK;SELECT 'idempotency_conflict' AS code;LEAVE batch;END IF;
 IF v_complete THEN
  COMMIT;
  SELECT COALESCE(JSON_UNQUOTE(JSON_EXTRACT(v_metadata,'$.result')),'ok') AS code,CAST(v_op AS CHAR) AS operation_id,1 AS replayed;
  LEAVE batch;
 END IF;
 SET v_balance=NULL,v_kind=NULL;
 SELECT balance_minor,owner_type INTO v_balance,v_kind FROM frontier_economy_accounts
 WHERE id=p_debit AND account_type='bank' AND currency='USD' FOR UPDATE;
 IF v_balance IS NULL OR v_kind<>'business' THEN ROLLBACK;SELECT 'invalid_account' AS code;LEAVE batch;END IF;
 IF v_balance<v_total+p_reserve THEN SET v_failure='insufficient_funds';END IF;
 -- Lock and validate every recipient before any balance changes. Deadlocks roll back for safe retry.
 SET v_i=0;
 WHILE v_i<v_count AND v_failure IS NULL DO
  SET v_id=CAST(JSON_UNQUOTE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,'][0]'))) AS UNSIGNED);
  SET v_amount=CAST(JSON_UNQUOTE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,'][1]'))) AS UNSIGNED);
  SET v_credit=NULL;
  SELECT balance_minor INTO v_credit FROM frontier_economy_accounts
  WHERE id=v_id AND owner_type='character' AND account_type='bank' AND currency='USD' FOR UPDATE;
  IF v_credit IS NULL THEN SET v_failure='invalid_account';
  ELSEIF v_credit>9000000000000-v_amount THEN SET v_failure='balance_limit';END IF;
  SET v_i=v_i+1;
 END WHILE;
 IF v_failure IS NOT NULL THEN
  -- A rejected wage is a terminal, durable result, not a debt that can be paid on later replay.
  IF p_skip=1 AND v_failure IN ('insufficient_funds','balance_limit') THEN
   UPDATE frontier_economy_operations SET completed=TRUE,metadata_json=JSON_OBJECT('result',v_failure) WHERE id=v_op;
   COMMIT;SELECT v_failure AS code,CAST(v_op AS CHAR) AS operation_id,0 AS replayed;
  ELSE
   ROLLBACK;SELECT v_failure AS code;
  END IF;
  LEAVE batch;
 END IF;
 SET v_time=UTC_TIMESTAMP(6);
 UPDATE frontier_economy_accounts SET balance_minor=v_balance-v_total WHERE id=p_debit;
 INSERT INTO frontier_economy_ledger(operation_id,account_id,related_account_id,entry_type,amount_minor,currency,balance_before,balance_after,created_at)
 VALUES(v_op,p_debit,NULL,'debit',v_total,'USD',v_balance,v_balance-v_total,v_time);
 SET v_i=0;
 WHILE v_i<v_count DO
  SET v_id=CAST(JSON_UNQUOTE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,'][0]'))) AS UNSIGNED);
  SET v_amount=CAST(JSON_UNQUOTE(JSON_EXTRACT(p_payments,CONCAT('$[',v_i,'][1]'))) AS UNSIGNED);
  SELECT balance_minor INTO v_credit FROM frontier_economy_accounts WHERE id=v_id FOR UPDATE;
  UPDATE frontier_economy_accounts SET balance_minor=v_credit+v_amount WHERE id=v_id;
  INSERT INTO frontier_economy_ledger(operation_id,account_id,related_account_id,entry_type,amount_minor,currency,balance_before,balance_after,created_at)
  VALUES(v_op,v_id,p_debit,'credit',v_amount,'USD',v_credit,v_credit+v_amount,v_time);
  SET v_i=v_i+1;
 END WHILE;
 UPDATE frontier_economy_operations SET completed=TRUE,metadata_json=JSON_OBJECT('result','ok') WHERE id=v_op;
 COMMIT;
 SELECT 'ok' AS code,CAST(v_op AS CHAR) AS operation_id,0 AS replayed;
END//
DELIMITER ;

-- ===== frontier_economy/sql/migrations/007_medical_account.sql =====
-- Reserved public-service wallet. No player-owned banking or business access.
INSERT IGNORE INTO frontier_economy_accounts(owner_type,owner_id,account_type,currency,balance_minor)
VALUES ('medical_service','frontier_medical','treasury','USD',0);


-- ===== frontier_economy/sql/migrations/008_market_accounts.sql =====
-- New protected owner types, no updates to existing balances.
DROP PROCEDURE IF EXISTS frontier_economy_provision_market_wallet;
DELIMITER //
CREATE PROCEDURE frontier_economy_provision_market_wallet(IN p_type VARCHAR(24), IN p_owner VARCHAR(48))
SQL SECURITY DEFINER
BEGIN
 IF p_type IS NULL OR p_type NOT IN ('market_population','market_merchant')
   OR p_owner IS NULL OR p_owner NOT REGEXP '^[a-z0-9_]{1,48}$' THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid market wallet';
 END IF;
 INSERT INTO frontier_economy_accounts(owner_type,owner_id,account_type,currency,balance_minor)
 VALUES(p_type,p_owner,'bank','USD',0) ON DUPLICATE KEY UPDATE id=id;
END//
DELIMITER ;

-- ===== frontier_economy/sql/migrations/009_market_retail_escrow.sql =====
-- Separate retail escrow namespace: cannot collide with Trade request UUIDs.
DROP PROCEDURE IF EXISTS frontier_economy_provision_market_retail_hold;
DELIMITER //
CREATE PROCEDURE frontier_economy_provision_market_retail_hold(IN p_order VARCHAR(36))
SQL SECURITY DEFINER
BEGIN
 IF p_order IS NULL OR CHAR_LENGTH(p_order)<>36 OR p_order NOT REGEXP '^[a-f0-9-]+$' THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Invalid market retail order';
 END IF;
 INSERT INTO frontier_economy_accounts(owner_type,owner_id,account_type,currency,balance_minor)
 VALUES('market_retail_hold',p_order,'escrow','USD',0) ON DUPLICATE KEY UPDATE id=id;
END//
DELIMITER ;

-- ===== frontier_economy/sql/migrations/010_opening_cash.sql =====
-- Frontier Multiplayer update: safe on an existing database; no table or character reset.
-- Stop FXServer first. Apply only this migration, not the clean installer.
DROP PROCEDURE IF EXISTS frontier_economy_provision_v1;
DELIMITER //
CREATE PROCEDURE frontier_economy_provision_v1 (
    IN p_character VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_cash BIGINT UNSIGNED;
    DECLARE v_op BIGINT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    IF p_character IS NULL
        OR CHAR_LENGTH(p_character) < 1
        OR CHAR_LENGTH(p_character) > 64
        OR p_character NOT REGEXP '^[A-Za-z0-9_-]+
CREATE TABLE IF NOT EXISTS frontier_inventory_items (
    id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    owner_resource VARCHAR(96) NOT NULL,
    definition TEXT NOT NULL,
    grams INT UNSIGNED NOT NULL,
    max_stack INT UNSIGNED NOT NULL,
    CONSTRAINT ck_fi_definition CHECK (JSON_VALID(definition)),
    CONSTRAINT ck_fi_item_limits CHECK (
        grams BETWEEN 1 AND 1000000
        AND max_stack BETWEEN 1 AND 10000
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS frontier_inventory_containers (
    id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    kind ENUM('player','storage','ground') NOT NULL,
    slot_limit SMALLINT UNSIGNED NOT NULL,
    weight_limit INT UNSIGNED NOT NULL,
    revision INT UNSIGNED NOT NULL DEFAULT 0,
    label VARCHAR(100) NULL,
    access_ace VARCHAR(128) NULL,
    x DOUBLE NULL,
    y DOUBLE NULL,
    z DOUBLE NULL,
    bucket INT UNSIGNED NULL,
    distance_limit DOUBLE NULL,
    expires_at DATETIME NULL,
    KEY ix_fi_ground (kind, bucket, expires_at),
    CONSTRAINT ck_fi_container_limits CHECK (
        slot_limit BETWEEN 1 AND 200
        AND weight_limit BETWEEN 1 AND 100000000
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS frontier_inventory_slots (
    container_id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    slot SMALLINT UNSIGNED NOT NULL,
    item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    metadata TEXT NOT NULL,
    instance_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
    PRIMARY KEY (container_id, slot),
    UNIQUE KEY uq_fi_instance (instance_id),
    CONSTRAINT fk_fi_container
        FOREIGN KEY (container_id)
        REFERENCES frontier_inventory_containers(id)
        ON DELETE CASCADE,
    CONSTRAINT fk_fi_item
        FOREIGN KEY (item_id)
        REFERENCES frontier_inventory_items(id),
    CONSTRAINT ck_fi_slot CHECK (
        slot BETWEEN 1 AND 200
        AND quantity BETWEEN 1 AND 10000
        AND OCTET_LENGTH(metadata) <= 8192
        AND JSON_VALID(metadata)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS frontier_inventory_receipts (
    request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    actor VARCHAR(100) NOT NULL,
    fingerprint TEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed BOOLEAN NOT NULL DEFAULT FALSE,
    KEY ix_fi_receipt_age (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


DROP PROCEDURE IF EXISTS frontier_inventory_commit_v1;

DELIMITER //

CREATE PROCEDURE frontier_inventory_commit_v1(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 2 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        DELETE FROM frontier_inventory_slots
        WHERE container_id = v_id;

        SET v_i = v_i + 1;

    END WHILE;


    /* Rebuild each container's slots */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_entry_count = JSON_LENGTH(v_entries);
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR v_slot > v_slots
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < 1
               OR v_quantity > 10000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack
            INTO v_item_grams, v_item_max_stack
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_quantity > v_item_max_stack
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF v_entry_count = 0
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;

-- ===== frontier_inventory/sql/migrations/012_inventory_delta.sql =====
-- Additive migration for MariaDB 10.4+. Existing v1 and logistics routines remain available.
DROP PROCEDURE IF EXISTS frontier_inventory_delta_v2;

DELIMITER //

CREATE PROCEDURE frontier_inventory_delta_v2(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_removed MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 16 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    IF v_count>2 AND NOT (p_actor='resource:frontier_logistics' OR (p_actor='resource:frontier_jobs' AND v_count=3)) THEN
        SELECT 'invalid_request' AS code; LEAVE commit_request;
    END IF;

    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        -- All changed slots are removed before any insert (including transfers
        -- of unique instances). Unchanged slots remain in place.
        SET v_removed = JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].removed'));
        IF JSON_TYPE(v_removed) = 'OBJECT' AND JSON_LENGTH(v_removed)=0 THEN SET v_removed='[]'; END IF;
        IF v_removed IS NULL OR JSON_TYPE(v_removed)<>'ARRAY' OR JSON_LENGTH(v_removed)>v_slots THEN
            ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
        END IF;
        SET v_j=0;
        WHILE v_j<JSON_LENGTH(v_removed) DO
            IF JSON_TYPE(JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']')))<>'INTEGER' THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            SET v_slot=JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']'));
            IF v_slot IS NULL OR v_slot<1 OR v_slot>v_slots THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            DELETE FROM frontier_inventory_slots WHERE container_id=v_id AND slot=v_slot;
            SET v_j=v_j+1;
        END WHILE;

        SET v_i = v_i + 1;

    END WHILE;


    /* Insert only new or changed slots; validate final capacity */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_entry_count = JSON_LENGTH(v_entries);
        IF v_entry_count>v_slots THEN ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request; END IF;
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR v_slot > v_slots
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < 1
               OR v_quantity > 10000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack
            INTO v_item_grams, v_item_max_stack
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_quantity > v_item_max_stack
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF NOT EXISTS (SELECT 1 FROM frontier_inventory_slots WHERE container_id=v_id)
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;

-- ===== frontier_property/sql/migrations/001_settlements.sql =====
-- Frontier Property relational storage. Fresh installation; old prototype is not read automatically.
CREATE TABLE IF NOT EXISTS fp_meta (id TINYINT PRIMARY KEY, revision BIGINT UNSIGNED NOT NULL DEFAULT 0, next_bucket INT UNSIGNED NOT NULL) ENGINE=InnoDB;
INSERT IGNORE INTO fp_meta VALUES (1,0,1500000000);
CREATE TABLE IF NOT EXISTS fp_settlements (
 id CHAR(32) PRIMARY KEY, name VARCHAR(60) NOT NULL, x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 radius INT UNSIGNED NOT NULL, primary_owner VARCHAR(64) NOT NULL, status VARCHAR(16) NOT NULL, map_public BOOLEAN NOT NULL DEFAULT FALSE,
 INDEX fp_location(status,x,y)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_owners (
 settlement_id CHAR(32) NOT NULL,character_id VARCHAR(64) NOT NULL,
 PRIMARY KEY(settlement_id,character_id),INDEX(character_id),
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_permissions (
 settlement_id CHAR(32) NOT NULL,character_id VARCHAR(64) NOT NULL,rights_json LONGTEXT NOT NULL CHECK(JSON_VALID(rights_json)),
 PRIMARY KEY(settlement_id,character_id),INDEX(character_id),
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_camps (
 settlement_id CHAR(32) PRIMARY KEY, storage_id VARCHAR(48) NOT NULL UNIQUE,
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_buildings (
 id CHAR(32) PRIMARY KEY,settlement_id CHAR(32) NOT NULL,exterior VARCHAR(48) NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,heading DOUBLE NOT NULL,radius DOUBLE NOT NULL,
 complete BOOLEAN NOT NULL,locked BOOLEAN NOT NULL,asset_value BIGINT UNSIGNED NOT NULL,
 INDEX(settlement_id),FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_interiors (
 building_id CHAR(32) PRIMARY KEY,template_id VARCHAR(48) NOT NULL,routing_bucket INT UNSIGNED NOT NULL UNIQUE,capacity INT UNSIGNED NOT NULL,
 FOREIGN KEY(building_id) REFERENCES fp_buildings(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_furniture (
 id CHAR(32) PRIMARY KEY,building_id CHAR(32) NOT NULL,item_id VARCHAR(48) NOT NULL,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,heading DOUBLE NOT NULL,
 INDEX(building_id),FOREIGN KEY(building_id) REFERENCES fp_interiors(building_id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_construction (
 building_id CHAR(32) PRIMARY KEY,stage_no INT UNSIGNED NOT NULL,progress_seconds INT UNSIGNED NOT NULL,
 FOREIGN KEY(building_id) REFERENCES fp_buildings(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_stages (
 building_id CHAR(32) NOT NULL,stage_no INT UNSIGNED NOT NULL,label VARCHAR(80) NOT NULL,seconds INT UNSIGNED NOT NULL,tools_json LONGTEXT NOT NULL CHECK(JSON_VALID(tools_json)),
 PRIMARY KEY(building_id,stage_no),FOREIGN KEY(building_id) REFERENCES fp_construction(building_id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_materials (
 building_id CHAR(32) NOT NULL,stage_no INT UNSIGNED NOT NULL,item_id VARCHAR(48) NOT NULL,required_qty INT UNSIGNED NOT NULL,delivered_qty INT UNSIGNED NOT NULL,
 PRIMARY KEY(building_id,stage_no,item_id),FOREIGN KEY(building_id,stage_no) REFERENCES fp_stages(building_id,stage_no) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_taxes (
 settlement_id CHAR(32) PRIMARY KEY,debt BIGINT UNSIGNED NOT NULL,next_tax BIGINT UNSIGNED NOT NULL,overdue BIGINT UNSIGNED NULL,
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_listings (
 settlement_id CHAR(32) PRIMARY KEY,price BIGINT UNSIGNED NOT NULL,active BOOLEAN NOT NULL,
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE,INDEX(active,price)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_approvals (
 settlement_id CHAR(32) NOT NULL,character_id VARCHAR(64) NOT NULL,PRIMARY KEY(settlement_id,character_id),
 FOREIGN KEY(settlement_id) REFERENCES fp_listings(settlement_id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_operations (
 id CHAR(32) PRIMARY KEY,kind VARCHAR(32) NOT NULL,settlement_id CHAR(32) NULL,payload LONGTEXT NOT NULL CHECK(JSON_VALID(payload)), INDEX(settlement_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_visits (
 character_id VARCHAR(64) PRIMARY KEY,settlement_id CHAR(32) NOT NULL,building_id CHAR(32) NOT NULL,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 INDEX(building_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_history (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,operation_id CHAR(32) NOT NULL UNIQUE,settlement_id CHAR(32) NULL,kind VARCHAR(32) NOT NULL,
 details LONGTEXT NOT NULL CHECK(JSON_VALID(details)),created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,INDEX(settlement_id,kind)
) ENGINE=InnoDB;

-- The procedure is called inside oxmysql's transaction; a stale cache must never write.
DROP PROCEDURE IF EXISTS fp_assert_revision;
DELIMITER $$
CREATE PROCEDURE fp_assert_revision(IN expected BIGINT UNSIGNED)
BEGIN
 UPDATE fp_meta SET revision=revision+1 WHERE id=1 AND revision=expected;
 IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Stale property revision'; END IF;
END$$
DELIMITER ;

-- ===== frontier_property/sql/migrations/002_physical_furniture.sql =====
-- Apply before starting the updated resource. Existing legacy furniture stays recoverable.
CREATE TABLE IF NOT EXISTS fp_plot_furniture (
 id CHAR(32) PRIMARY KEY, settlement_id CHAR(32) NOT NULL, item_id VARCHAR(48) NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,heading DOUBLE NOT NULL,
 INDEX(settlement_id),FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ===== frontier_property/sql/migrations/003_construction_contracts.sql =====
-- Apply after 001 and 002. Existing buildings are unchanged.
CREATE TABLE IF NOT EXISTS fp_build_contracts (
 building_id CHAR(32) PRIMARY KEY,
 contract_json LONGTEXT NOT NULL CHECK(JSON_VALID(contract_json)),
 FOREIGN KEY(building_id) REFERENCES fp_buildings(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ===== frontier_production/sql/migrations/001_production.sql =====
CREATE TABLE IF NOT EXISTS frontier_production_businesses (
    owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    bank_id BIGINT UNSIGNED NOT NULL,
    employee ENUM('none','hired','unpaid') NOT NULL DEFAULT 'none'
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS frontier_production_jobs (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    recipe VARCHAR(48) NOT NULL,
    mode ENUM('player','npc') NOT NULL,
    batches INT UNSIGNED NOT NULL,
    materials TEXT NOT NULL CHECK (JSON_VALID(materials)),
    output_item VARCHAR(48) NOT NULL,
    output_units INT UNSIGNED NOT NULL,
    duration_seconds INT UNSIGNED NOT NULL,
    remaining_seconds INT UNSIGNED NOT NULL,
    wage_minor BIGINT UNSIGNED NOT NULL,
    state ENUM('reserve','wage','unpaid','return','running','output','complete','cancelled','rejected') NOT NULL DEFAULT 'reserve',
    checkpoint DATETIME NULL,
    completes_at DATETIME NULL,
    retry_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (owner_id) REFERENCES frontier_production_businesses(owner_id),
    KEY ix_production_due (state,retry_at,id), KEY ix_production_owner (owner_id,state)
) ENGINE=InnoDB;

DROP PROCEDURE IF EXISTS frontier_production_start_v1;
DROP PROCEDURE IF EXISTS frontier_production_employee_v1;
DELIMITER //
CREATE PROCEDURE frontier_production_start_v1(IN p_id CHAR(36), IN p_owner VARCHAR(64),
    IN p_recipe VARCHAR(48), IN p_mode VARCHAR(8), IN p_batches INT,
    IN p_materials TEXT, IN p_output VARCHAR(48), IN p_units INT, IN p_seconds INT,
    IN p_wage BIGINT, IN p_limit INT)
start_job: BEGIN
    DECLARE v_employee VARCHAR(8);
    DECLARE v_existing VARCHAR(64);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT employee INTO v_employee FROM frontier_production_businesses WHERE owner_id=p_owner FOR UPDATE;
    SELECT owner_id INTO v_existing FROM frontier_production_jobs WHERE id=p_id;
    IF v_existing IS NOT NULL THEN
        COMMIT;
        SELECT IF(v_existing=p_owner AND EXISTS (
            SELECT 1 FROM frontier_production_jobs WHERE id=p_id AND recipe=p_recipe
                 AND mode=p_mode AND batches=p_batches
        ),'ok','conflict') AS code;
        LEAVE start_job;
    END IF;
    IF v_employee IS NULL OR p_mode NOT IN ('player','npc')
       OR (p_mode='npc' AND v_employee<>'hired')
       OR (SELECT COUNT(*) FROM frontier_production_jobs WHERE owner_id=p_owner
           AND state NOT IN ('complete','cancelled','rejected'))>=p_limit
       OR (p_mode='npc' AND EXISTS (SELECT 1 FROM frontier_production_jobs WHERE owner_id=p_owner
           AND mode='npc' AND state NOT IN ('complete','cancelled','rejected'))) THEN
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE start_job;
    END IF;
    INSERT INTO frontier_production_jobs
       (id,owner_id,recipe,mode,batches,materials,output_item,output_units,duration_seconds,remaining_seconds,wage_minor,retry_at,created_at)
    VALUES(p_id,p_owner,p_recipe,p_mode,p_batches,p_materials,p_output,p_units,p_seconds,p_seconds,p_wage,UTC_TIMESTAMP(),UTC_TIMESTAMP());
    COMMIT; SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_production_employee_v1(IN p_owner VARCHAR(64), IN p_action VARCHAR(8))
employee_action: BEGIN
    DECLARE v_employee VARCHAR(8);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT employee INTO v_employee FROM frontier_production_businesses WHERE owner_id=p_owner FOR UPDATE;
    IF v_employee IS NULL OR p_action NOT IN ('hire','dismiss') THEN
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE employee_action;
    END IF;
    IF p_action='hire' AND v_employee='none' THEN
        UPDATE frontier_production_businesses SET employee='hired' WHERE owner_id=p_owner;
    ELSEIF p_action='dismiss' AND v_employee<>'none' THEN
        IF EXISTS (SELECT 1 FROM frontier_production_jobs WHERE owner_id=p_owner AND mode='npc'
            AND state NOT IN ('complete','cancelled','rejected')) THEN
            ROLLBACK; SELECT 'unavailable' AS code; LEAVE employee_action;
        END IF;
        UPDATE frontier_production_businesses SET employee='none' WHERE owner_id=p_owner;
    END IF;
    COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;


-- ===== frontier_production/sql/migrations/002_stations.sql =====
-- Apply after 001_production.sql. No legacy data is changed.
CREATE TABLE IF NOT EXISTS frontier_production_stations (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 plot_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 owner_type ENUM('character','company') NOT NULL,
 owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 grantor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 input_stock VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 output_stock VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 employee TINYINT UNSIGNED NOT NULL DEFAULT 0,
 KEY ix_station_plot(plot_id), KEY ix_station_input(input_stock), KEY ix_station_output(output_stock)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS frontier_production_station_jobs (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 station_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 mode ENUM('manual','npc') NOT NULL,
 state VARCHAR(16) NOT NULL DEFAULT 'queued',
 payload MEDIUMTEXT NOT NULL CHECK (JSON_VALID(payload)),
 due_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 retry_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 created_at BIGINT UNSIGNED NOT NULL,
 issue VARCHAR(100) NOT NULL DEFAULT '',
 KEY ix_station_jobs(station_id,state,created_at,id),
 KEY ix_station_due(state,retry_at),
 KEY ix_station_actor(actor,state)
) ENGINE=InnoDB;

-- ===== frontier_business/sql/001_business.sql =====
CREATE TABLE IF NOT EXISTS fb_companies (
 id CHAR(32) PRIMARY KEY,name VARCHAR(80) NOT NULL UNIQUE,description VARCHAR(255) NOT NULL,account_id BIGINT UNSIGNED NOT NULL UNIQUE,
 status VARCHAR(20) NOT NULL,created BIGINT NOT NULL,next_tax BIGINT NOT NULL,debt BIGINT NOT NULL DEFAULT 0,overdue BIGINT NULL,liquidate_until BIGINT NULL,
 withdrawal_limit BIGINT NOT NULL DEFAULT 10000,daily_limit INT NOT NULL DEFAULT 10,dividend_mode VARCHAR(20) NOT NULL DEFAULT 'disabled',dividend_amount BIGINT NOT NULL DEFAULT 0,reserve_minor BIGINT NOT NULL DEFAULT 0,next_dividend BIGINT NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_shares (company_id CHAR(32) NOT NULL,character_id VARCHAR(64) NOT NULL,units INT NOT NULL,PRIMARY KEY(company_id,character_id),FOREIGN KEY(company_id) REFERENCES fb_companies(id),CHECK(units BETWEEN 1 AND 10000)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_ranks (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,name VARCHAR(60) NOT NULL,level_no INT NOT NULL,wage BIGINT NOT NULL,rights LONGTEXT NOT NULL,FOREIGN KEY(company_id) REFERENCES fb_companies(id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_employees (character_id VARCHAR(64) PRIMARY KEY,company_id CHAR(32) NOT NULL,rank_id CHAR(32) NOT NULL,seconds_online INT NOT NULL DEFAULT 0,pay_seq BIGINT NOT NULL DEFAULT 0,FOREIGN KEY(company_id) REFERENCES fb_companies(id),FOREIGN KEY(rank_id) REFERENCES fb_ranks(id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_invites (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,target_id VARCHAR(64) NOT NULL,rank_id CHAR(32) NOT NULL,wage BIGINT NOT NULL,expires BIGINT NOT NULL,INDEX(target_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_licenses (owner_type VARCHAR(12) NOT NULL,owner_id VARCHAR(64) NOT NULL,category VARCHAR(32) NOT NULL,active BOOLEAN NOT NULL,next_tax BIGINT NOT NULL,debt BIGINT NOT NULL DEFAULT 0,overdue BIGINT NULL,PRIMARY KEY(owner_type,owner_id,category)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_proposals (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,kind VARCHAR(32) NOT NULL,payload LONGTEXT NOT NULL,voters LONGTEXT NOT NULL,approvals LONGTEXT NOT NULL,status VARCHAR(20) NOT NULL,created BIGINT NOT NULL,expires BIGINT NOT NULL,INDEX(company_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_logs (id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,company_id CHAR(32) NOT NULL,actor VARCHAR(64) NOT NULL,action VARCHAR(48) NOT NULL,detail LONGTEXT NOT NULL,created BIGINT NOT NULL,INDEX(company_id,id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_jobs (id CHAR(32) PRIMARY KEY,kind VARCHAR(32) NOT NULL,payload LONGTEXT NOT NULL,created BIGINT NOT NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_locations (company_id CHAR(32) NOT NULL,property_id CHAR(32) NOT NULL,grantor VARCHAR(64) NOT NULL,rights LONGTEXT NOT NULL,PRIMARY KEY(company_id,property_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_storage (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,property_id CHAR(32) NOT NULL,name VARCHAR(60) NOT NULL,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,INDEX(company_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_receipts (id CHAR(32) PRIMARY KEY,owner_type VARCHAR(12) NOT NULL,owner_id VARCHAR(64) NOT NULL,reference_id VARCHAR(96) NOT NULL,detail LONGTEXT NOT NULL,hidden BOOLEAN NOT NULL DEFAULT FALSE,created BIGINT NOT NULL,UNIQUE(owner_type,owner_id,reference_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_withdrawals (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,day_no BIGINT NOT NULL,amount BIGINT NOT NULL,INDEX(company_id,day_no)) ENGINE=InnoDB;

-- ===== frontier_business/sql/002_fixtures.sql =====
CREATE TABLE IF NOT EXISTS fb_fixtures (
 id CHAR(32) PRIMARY KEY,property_id CHAR(32) NOT NULL,owner_type VARCHAR(12) NOT NULL,owner_id VARCHAR(64) NOT NULL,kind VARCHAR(12) NOT NULL,name VARCHAR(60) NOT NULL,grantor VARCHAR(64) NOT NULL,INDEX(owner_type,owner_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_prices (
 fixture_id CHAR(32) NOT NULL,item_id VARCHAR(48) NOT NULL,price BIGINT UNSIGNED NOT NULL,PRIMARY KEY(fixture_id,item_id),FOREIGN KEY(fixture_id) REFERENCES fb_fixtures(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_retail (
 id CHAR(32) PRIMARY KEY,fixture_id CHAR(32) NOT NULL,buyer VARCHAR(64) NOT NULL,buyer_bank BIGINT UNSIGNED NOT NULL,seller_type VARCHAR(12) NOT NULL,seller_id VARCHAR(64) NOT NULL,seller_bank BIGINT UNSIGNED NOT NULL,item_id VARCHAR(48) NOT NULL,quantity INT NOT NULL,price BIGINT UNSIGNED NOT NULL,state VARCHAR(16) NOT NULL,created BIGINT NOT NULL,INDEX(buyer,state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_storage_audit (
 request_id VARCHAR(96) NOT NULL,fixture_id CHAR(32) NOT NULL,actor VARCHAR(64) NOT NULL,action VARCHAR(24) NOT NULL,detail LONGTEXT NOT NULL,created BIGINT NOT NULL,PRIMARY KEY(request_id,actor)
) ENGINE=InnoDB;

-- ===== frontier_business/sql/003_trade_routes.sql =====
-- Routes are retained for replay/audit even after a fixture or company is archived.
CREATE TABLE IF NOT EXISTS fb_trade_routes (
 reference_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 company_id CHAR(32) NOT NULL,
 fixture_id CHAR(32) NOT NULL,
 created BIGINT UNSIGNED NOT NULL,
 PRIMARY KEY(reference_id,company_id),
 INDEX(fixture_id),
 FOREIGN KEY(company_id) REFERENCES fb_companies(id)
) ENGINE=InnoDB;

-- ===== frontier_business/sql/004_liquidation.sql =====
ALTER TABLE fb_companies
 ADD COLUMN IF NOT EXISTS final_tax_settled BOOLEAN NOT NULL DEFAULT FALSE,
 ADD COLUMN IF NOT EXISTS final_tax_paid BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS archived_at BIGINT UNSIGNED NULL;
ALTER TABLE fb_retail ADD COLUMN IF NOT EXISTS retry_at BIGINT UNSIGNED NOT NULL DEFAULT 0;
CREATE TABLE IF NOT EXISTS fb_confiscations (
 id CHAR(32) PRIMARY KEY, company_id CHAR(32) NOT NULL, fixture_id CHAR(32) NOT NULL,
 snapshot LONGTEXT NOT NULL CHECK(JSON_VALID(snapshot)), revision INT UNSIGNED NOT NULL,
 status VARCHAR(16) NOT NULL, created BIGINT UNSIGNED NOT NULL,
 UNIQUE(company_id,fixture_id),FOREIGN KEY(company_id) REFERENCES fb_companies(id)
) ENGINE=InnoDB;
ALTER TABLE fb_storage_audit ADD COLUMN IF NOT EXISTS company_id CHAR(32) NULL, ADD INDEX IF NOT EXISTS ix_fb_audit_company(company_id,created);

-- ===== frontier_business/sql/005_workplaces.sql =====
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

-- ===== frontier_inventory/sql/migrations/099_bulk_stock.sql =====
-- Stop all Frontier resources before applying. Existing NPC slot rows are retained
-- as an inert backup; the marker prevents reimport on subsequent executions.
CREATE TABLE IF NOT EXISTS frontier_stock_quantities (
 container_id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity BIGINT UNSIGNED NOT NULL,
 reserved BIGINT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(container_id,item_id),
 KEY ix_stock_item(item_id,container_id),
 FOREIGN KEY(container_id) REFERENCES frontier_inventory_containers(id) ON DELETE CASCADE,
 FOREIGN KEY(item_id) REFERENCES frontier_inventory_items(id),
 CHECK(reserved<=quantity AND quantity<=100000000)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_stock_migrations (
 id VARCHAR(64) PRIMARY KEY
) ENGINE=InnoDB;
START TRANSACTION;
INSERT INTO frontier_stock_quantities(container_id,item_id,quantity)
 SELECT s.container_id,s.item_id,SUM(s.quantity)
 FROM frontier_inventory_slots s JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE LEFT(s.container_id,4)='mkt_' AND s.instance_id IS NULL AND i.max_stack>1
 AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}')
 AND NOT EXISTS(SELECT 1 FROM frontier_stock_migrations WHERE id='npc_bulk_v3')
 GROUP BY s.container_id,s.item_id
 ON DUPLICATE KEY UPDATE quantity=frontier_stock_quantities.quantity;
INSERT IGNORE INTO frontier_stock_migrations(id) VALUES('npc_bulk_v3');
COMMIT;


-- Company, wagon, production and sealed commercial cargo retain stable slot
-- addresses for existing UI/SQL, but standard commodities use one consolidated
-- row rather than dozens of player-size stacks. Unique/metadata variants stay separate.
ALTER TABLE frontier_inventory_slots DROP CONSTRAINT ck_fi_slot,
 ADD CONSTRAINT ck_fi_slot CHECK(slot BETWEEN 1 AND 200 AND quantity BETWEEN 1 AND 100000000 AND OCTET_LENGTH(metadata)<=8192 AND JSON_VALID(metadata));
DROP TEMPORARY TABLE IF EXISTS frontier_v3_compaction;
CREATE TEMPORARY TABLE frontier_v3_compaction AS
 SELECT s.container_id,s.item_id,MIN(s.slot) AS keep_slot,SUM(s.quantity) AS total
 FROM frontier_inventory_slots s JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE (LEFT(s.container_id,5) IN ('lg_w_','lg_f_','prod_') OR LEFT(s.container_id,6)='trade_'
 OR (LEFT(s.container_id,11)='s_business_' AND EXISTS(SELECT 1 FROM fb_fixtures f WHERE f.id=SUBSTRING(s.container_id,12) AND f.owner_type='company')))
 AND s.instance_id IS NULL AND i.max_stack>1 AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}')
 GROUP BY s.container_id,s.item_id HAVING COUNT(*)>1 AND SUM(s.quantity)<=100000000;
START TRANSACTION;
UPDATE frontier_inventory_slots s JOIN frontier_v3_compaction x ON x.container_id=s.container_id AND x.keep_slot=s.slot SET s.quantity=x.total;
DELETE s FROM frontier_inventory_slots s JOIN frontier_v3_compaction x ON x.container_id=s.container_id AND x.item_id=s.item_id
 JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE s.slot<>x.keep_slot AND s.instance_id IS NULL AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}');
UPDATE frontier_inventory_containers c JOIN (SELECT DISTINCT container_id FROM frontier_v3_compaction) x ON x.container_id=c.id SET c.revision=c.revision+1;
COMMIT;
DROP TEMPORARY TABLE frontier_v3_compaction;

DROP PROCEDURE IF EXISTS frontier_stock_commit_v3;

DELIMITER //

CREATE PROCEDURE frontier_stock_commit_v3(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_removed MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;
    DECLARE v_bulk BOOLEAN;
    DECLARE v_commercial BOOLEAN;
    DECLARE v_default_metadata TEXT;
    DECLARE v_reserved BIGINT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 16 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    IF v_count>2 AND NOT (p_actor='resource:frontier_logistics' OR (p_actor='resource:frontier_jobs' AND v_count=3)) THEN
        SELECT 'invalid_request' AS code; LEAVE commit_request;
    END IF;

    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        -- All changed slots are removed before any insert (including transfers
        -- of unique instances). Unchanged slots remain in place.
        IF LEFT(v_id,4)<>'mkt_' THEN
        SET v_removed = JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].removed'));
        IF JSON_TYPE(v_removed) = 'OBJECT' AND JSON_LENGTH(v_removed)=0 THEN SET v_removed='[]'; END IF;
        IF v_removed IS NULL OR JSON_TYPE(v_removed)<>'ARRAY' OR JSON_LENGTH(v_removed)>v_slots THEN
            ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
        END IF;
        SET v_j=0;
        WHILE v_j<JSON_LENGTH(v_removed) DO
            IF JSON_TYPE(JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']')))<>'INTEGER' THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            SET v_slot=JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']'));
            IF v_slot IS NULL OR v_slot<1 OR v_slot>v_slots THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            DELETE FROM frontier_inventory_slots WHERE container_id=v_id AND slot=v_slot;
            SET v_j=v_j+1;
        END WHILE;
        END IF;

        SET v_i = v_i + 1;

    END WHILE;


    /* Insert only new or changed slots; validate final capacity */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_bulk=LEFT(v_id,4)='mkt_';
        SET v_commercial=LEFT(v_id,5) IN ('lg_w_','lg_f_','prod_') OR LEFT(v_id,6)='trade_' OR (LEFT(v_id,11)='s_business_' AND EXISTS(SELECT 1 FROM fb_fixtures WHERE id=SUBSTRING(v_id,12) AND owner_type='company'));
        SET v_entry_count = JSON_LENGTH(v_entries);
        IF NOT v_bulk AND v_entry_count>v_slots THEN ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request; END IF;
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR (NOT v_bulk AND v_slot > v_slots)
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < IF(v_bulk,0,1)
               OR v_quantity > 100000000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack, JSON_UNQUOTE(JSON_EXTRACT(definition,'$.metadata'))
            INTO v_item_grams, v_item_max_stack, v_default_metadata
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_bulk THEN
                IF v_item_max_stack<=1 OR v_instance IS NOT NULL OR BINARY v_metadata<>BINARY COALESCE(v_default_metadata,'{}') THEN
                    ROLLBACK; SELECT 'invalid_item' AS code; LEAVE commit_request;
                END IF;
                INSERT INTO frontier_stock_quantities(container_id,item_id,quantity)
                    VALUES(v_id,v_item,0) ON DUPLICATE KEY UPDATE item_id=item_id;
                SELECT reserved INTO v_reserved FROM frontier_stock_quantities WHERE container_id=v_id AND item_id=v_item FOR UPDATE;
                IF v_quantity<v_reserved THEN ROLLBACK; SELECT 'insufficient_stock' AS code; LEAVE commit_request; END IF;
                IF v_quantity=0 THEN DELETE FROM frontier_stock_quantities WHERE container_id=v_id AND item_id=v_item;
                ELSE UPDATE frontier_stock_quantities SET quantity=v_quantity WHERE container_id=v_id AND item_id=v_item; END IF;
            ELSE
            IF (v_quantity>v_item_max_stack AND NOT (v_commercial AND v_item_max_stack>1 AND v_instance IS NULL AND BINARY v_metadata=BINARY COALESCE(v_default_metadata,'{}')))
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );
            END IF;


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF v_bulk THEN
            IF (SELECT COALESCE(SUM(s.quantity*i.grams),0) FROM frontier_stock_quantities s JOIN frontier_inventory_items i ON i.id=s.item_id WHERE s.container_id=v_id)>v_weight THEN
                ROLLBACK; SELECT 'capacity' AS code; LEAVE commit_request;
            END IF;
        ELSEIF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF NOT EXISTS (SELECT 1 FROM frontier_inventory_slots WHERE container_id=v_id)
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;

-- ===== frontier_trade/sql/migrations/001_requests.sql =====
CREATE TABLE IF NOT EXISTS frontier_trade_requests (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    buyer_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    bank_id BIGINT UNSIGNED NOT NULL,
    market_id VARCHAR(48) NOT NULL,
    item_id VARCHAR(48) NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    price_minor BIGINT UNSIGNED NOT NULL,
    budget_minor BIGINT UNSIGNED NOT NULL,
    state ENUM('funding','open','refund','closed','rejected') NOT NULL,
    expires_at DATETIME NOT NULL,
    retry_at DATETIME NOT NULL,
    attempts INT UNSIGNED NOT NULL DEFAULT 0,
    last_error VARCHAR(64) NULL,
    CHECK (quantity BETWEEN 1 AND 1000 AND price_minor BETWEEN 1 AND 10000
        AND budget_minor = quantity * price_minor),
    KEY ix_trade_job (state, retry_at, id),
    KEY ix_trade_expiry (state, expires_at, id),
    KEY ix_trade_market (market_id, state, expires_at, id),
    KEY ix_trade_buyer (buyer_id, state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ===== frontier_trade/sql/migrations/002_deliveries.sql =====
ALTER TABLE frontier_trade_requests
    ADD COLUMN IF NOT EXISTS settled_quantity INT UNSIGNED NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS active_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
    ADD COLUMN IF NOT EXISTS base_quote_minor BIGINT UNSIGNED NULL,
    ADD COLUMN IF NOT EXISTS quote_minor BIGINT UNSIGNED NULL,
    ADD COLUMN IF NOT EXISTS next_quote_at DATETIME NULL,
    ADD COLUMN IF NOT EXISTS spent_minor BIGINT UNSIGNED NOT NULL DEFAULT 0,
    ADD INDEX IF NOT EXISTS ix_trade_quote (state,next_quote_at,id);

CREATE TABLE IF NOT EXISTS frontier_trade_price_history (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    market_id VARCHAR(48) NOT NULL,
    item_id VARCHAR(48) NOT NULL,
    price_minor BIGINT UNSIGNED NOT NULL,
    quoted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (request_id) REFERENCES frontier_trade_requests(id),
    KEY ix_trade_price_market (market_id,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_trade_contracts (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    seller_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    seller_bank BIGINT UNSIGNED NOT NULL,
    unit_minor BIGINT UNSIGNED NOT NULL,
    due_at DATETIME NOT NULL,
    active_delivery CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
    state ENUM('active','expired','cancelled','closed') NOT NULL DEFAULT 'active',
    FOREIGN KEY (request_id) REFERENCES frontier_trade_requests(id),
    KEY ix_trade_contract_due (state,due_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_trade_deliveries (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
    state ENUM('stock','payment','complete','rejected') NOT NULL DEFAULT 'stock',
    retry_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    claimed_at DATETIME NULL,
    FOREIGN KEY (contract_id) REFERENCES frontier_trade_contracts(id),
    KEY ix_trade_delivery_jobs (state,retry_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP PROCEDURE IF EXISTS frontier_trade_contract_v1;
DROP TRIGGER IF EXISTS frontier_trade_record_price;
DELIMITER //
CREATE PROCEDURE frontier_trade_contract_v1(IN p_action VARCHAR(12), IN p_id CHAR(36),
    IN p_parent CHAR(36), IN p_actor VARCHAR(64), IN p_value BIGINT UNSIGNED, IN p_quote BIGINT UNSIGNED)
operation: BEGIN
    DECLARE v_request CHAR(36);
    DECLARE v_contract CHAR(36);
    DECLARE v_done INT UNSIGNED;
    DECLARE v_total INT UNSIGNED;
    DECLARE v_qty INT UNSIGNED;
    DECLARE v_spent BIGINT UNSIGNED;
    DECLARE v_unit BIGINT UNSIGNED;
    DECLARE v_budget BIGINT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF p_action = 'accept' THEN
        UPDATE frontier_trade_requests SET active_contract = p_id
        WHERE id = p_parent AND state = 'open' AND active_contract IS NULL AND buyer_id <> p_actor
          AND expires_at > UTC_TIMESTAMP() AND settled_quantity < quantity
          AND (p_quote = 0 OR COALESCE(quote_minor, price_minor) = p_quote);
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_contracts(id, request_id, seller_id, seller_bank, unit_minor, due_at)
        SELECT p_id, id, p_actor, p_value, COALESCE(quote_minor, price_minor), LEAST(expires_at, DATE_ADD(UTC_TIMESTAMP(), INTERVAL 12 HOUR))
        FROM frontier_trade_requests WHERE id = p_parent;
    ELSEIF p_action = 'deliver' THEN
        UPDATE frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id = c.request_id
        SET c.active_delivery = p_id
        WHERE c.id = p_parent AND c.seller_id = p_actor AND c.state = 'active'
          AND c.active_delivery IS NULL AND r.active_contract = c.id AND r.state = 'open'
          AND c.due_at > UTC_TIMESTAMP() AND r.expires_at > UTC_TIMESTAMP()
          AND p_value BETWEEN 1 AND r.quantity - r.settled_quantity;
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_deliveries(id, contract_id, quantity) VALUES(p_id,p_parent,p_value);
    ELSEIF p_action IN ('complete','reject') THEN
        SELECT r.id, c.id, r.settled_quantity, r.quantity, d.quantity, r.spent_minor, c.unit_minor, r.budget_minor
        INTO v_request, v_contract, v_done, v_total, v_qty, v_spent, v_unit, v_budget
        FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id = d.contract_id
        JOIN frontier_trade_requests r ON r.id = c.request_id
        WHERE d.id = p_id AND c.active_delivery = d.id AND r.active_contract = c.id
          AND d.state = IF(p_action = 'complete','payment','stock') FOR UPDATE;
        IF v_request IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        IF p_action = 'complete' THEN
            SET v_done = v_done + v_qty, v_spent = v_spent + v_qty * v_unit;
        END IF;
        UPDATE frontier_trade_deliveries SET state = IF(p_action = 'complete','complete','rejected') WHERE id = p_id;
        UPDATE frontier_trade_contracts SET active_delivery = NULL,
          state = IF(v_done = v_total,'closed','active') WHERE id = v_contract;
        UPDATE frontier_trade_requests SET settled_quantity = v_done, spent_minor = v_spent, retry_at = UTC_TIMESTAMP(),
          active_contract = IF(v_done = v_total,NULL,v_contract),
          state = IF(v_done = v_total,IF(v_spent < v_budget,'refund','closed'),'open') WHERE id = v_request;
    ELSEIF p_action IN ('expire','cancel') THEN
        UPDATE frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id = c.request_id
        SET c.state = IF(p_action='expire','expired','cancelled'), r.active_contract = NULL
        WHERE c.id = p_id AND c.state = 'active'
          AND ((p_action='expire' AND c.due_at <= UTC_TIMESTAMP())
            OR (p_action='cancel' AND p_actor IN (c.seller_id,r.buyer_id)))
          AND c.active_delivery IS NULL AND r.active_contract = c.id;
        IF ROW_COUNT() = 0 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
    ELSE
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation;
    END IF;
    COMMIT;
    SELECT 'ok' AS code;
END//
CREATE TRIGGER frontier_trade_record_price AFTER UPDATE ON frontier_trade_requests
FOR EACH ROW
BEGIN
    IF NEW.state = 'open' AND (OLD.state = 'funding' OR NOT (OLD.quote_minor <=> NEW.quote_minor)) THEN
        INSERT INTO frontier_trade_price_history(request_id,market_id,item_id,price_minor)
        VALUES(NEW.id,NEW.market_id,NEW.item_id,COALESCE(NEW.quote_minor,NEW.price_minor));
    END IF;
END//
DELIMITER ;

-- ===== frontier_trade/sql/migrations/003_sales.sql =====
CREATE TABLE IF NOT EXISTS frontier_trade_offers (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    seller_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    seller_bank BIGINT UNSIGNED NOT NULL,
    market_id VARCHAR(48) NOT NULL,
    item_id VARCHAR(48) NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    available INT UNSIGNED NOT NULL,
    unit_minor BIGINT UNSIGNED NOT NULL,
    expires_at DATETIME NOT NULL,
    retry_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    active_sale CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
    state ENUM('stock','open','return','closed','rejected') NOT NULL DEFAULT 'stock',
    CHECK (quantity BETWEEN 1 AND 1000 AND available <= quantity AND unit_minor BETWEEN 1 AND 10000),
    KEY ix_market (market_id,state,expires_at,id),
    KEY ix_offer_jobs (state,retry_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_trade_sales (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    offer_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    buyer_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    buyer_bank BIGINT UNSIGNED NOT NULL,
    quantity INT UNSIGNED NOT NULL CHECK (quantity BETWEEN 1 AND 1000),
    state ENUM('stock','payment','reverse','complete','rejected') NOT NULL DEFAULT 'stock',
    claimed_at DATETIME NULL,
    retry_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (offer_id) REFERENCES frontier_trade_offers(id),
    KEY ix_sale_jobs (state,retry_at,id),
    KEY ix_sale_buyer (buyer_id,claimed_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP PROCEDURE IF EXISTS frontier_trade_sale_v1;
DELIMITER //
CREATE PROCEDURE frontier_trade_sale_v1(IN p_action VARCHAR(12), IN p_id CHAR(36),
    IN p_offer CHAR(36), IN p_actor VARCHAR(64), IN p_bank BIGINT UNSIGNED, IN p_quantity INT UNSIGNED)
operation: BEGIN
    DECLARE v_offer CHAR(36);
    DECLARE v_left INT UNSIGNED;
    DECLARE v_quantity INT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF p_action = 'buy' THEN
        UPDATE frontier_trade_offers SET active_sale = p_id
        WHERE id=p_offer AND state='open' AND active_sale IS NULL AND seller_id<>p_actor
          AND expires_at>UTC_TIMESTAMP() AND p_quantity BETWEEN 1 AND available;
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_sales(id,offer_id,buyer_id,buyer_bank,quantity)
        VALUES(p_id,p_offer,p_actor,p_bank,p_quantity);
    ELSEIF p_action IN ('complete','reject') THEN
        SELECT o.id,o.available,s.quantity INTO v_offer,v_left,v_quantity
        FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id
        WHERE s.id=p_id AND o.active_sale=s.id AND o.state='open'
          AND ((p_action='complete' AND s.state='payment') OR (p_action='reject' AND s.state='reverse'))
        FOR UPDATE;
        IF v_offer IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        IF p_action='complete' THEN SET v_left=v_left-v_quantity; END IF;
        UPDATE frontier_trade_sales SET state=IF(p_action='complete','complete','rejected') WHERE id=p_id;
        UPDATE frontier_trade_offers SET active_sale=NULL,available=v_left,
            state=IF(v_left=0,'closed','open') WHERE id=v_offer;
    ELSE
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation;
    END IF;
    COMMIT;
    SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_trade/sql/migrations/004_npcs.sql =====
CREATE TABLE IF NOT EXISTS frontier_trade_npc_ticks (
    owner_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    last_epoch BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_trade/sql/migrations/005_wagon_deliveries.sql =====
-- Additive source mapping for physical fulfillment. Existing delivery and escrow procedures remain unchanged.
CREATE TABLE IF NOT EXISTS ft_wagon_deliveries (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 destination_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 KEY ix_wagon_delivery(wagon_id)
) ENGINE=InnoDB;

-- ===== frontier_logistics/sql/migrations/001_logistics.sql =====
-- Additive migration: existing VORP and Frontier records are not modified.
CREATE TABLE IF NOT EXISTS fl_wagons (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 owner_type ENUM('character','company') NOT NULL,
 owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 name VARCHAR(60) NOT NULL,
 model VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 state ENUM('stored','world','wreck_pending','destroyed') NOT NULL DEFAULT 'stored',
 locked TINYINT NOT NULL DEFAULT 0,
 stolen TINYINT NOT NULL DEFAULT 0,
 quality TINYINT UNSIGNED NOT NULL DEFAULT 50,
 condition_value TINYINT UNSIGNED NOT NULL DEFAULT 100,
 x DOUBLE NOT NULL DEFAULT 0,y DOUBLE NOT NULL DEFAULT 0,z DOUBLE NOT NULL DEFAULT 0,heading DOUBLE NOT NULL DEFAULT 0,
 updated_at BIGINT UNSIGNED NOT NULL,
 KEY ix_owner(owner_type,owner_id),KEY ix_state(state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_harnesses (
 horse_id INT NOT NULL PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 slot_no TINYINT UNSIGNED NOT NULL,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 provider_id VARCHAR(64) NOT NULL,
 model VARCHAR(80) NOT NULL,
 UNIQUE KEY ix_slot(wagon_id,slot_no)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_jobs (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 kind VARCHAR(24) NOT NULL,
 actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 state VARCHAR(24) NOT NULL,
 payload MEDIUMTEXT NOT NULL CHECK(JSON_VALID(payload)),
 issue VARCHAR(255) NOT NULL DEFAULT '',
 created_at BIGINT UNSIGNED NOT NULL,
 KEY ix_job_wagon(wagon_id,state), KEY ix_job_state(state,created_at)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_crates (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 state ENUM('pending','available','empty') NOT NULL DEFAULT 'pending',
 created_at BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_contracts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 customer_type ENUM('character','company') NOT NULL,
 customer_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 customer_bank BIGINT UNSIGNED NOT NULL,
 carrier_type ENUM('character','company') NULL,
 carrier_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
 carrier_bank BIGINT UNSIGNED NULL,
 carrier_actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NULL,
 origin_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 destination_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 reward INT UNSIGNED NOT NULL,
 payload MEDIUMTEXT NOT NULL CHECK(JSON_VALID(payload)),
 state VARCHAR(24) NOT NULL,
 deadline BIGINT UNSIGNED NOT NULL,
 issue VARCHAR(255) NOT NULL DEFAULT '',
 created_at BIGINT UNSIGNED NOT NULL,
 KEY ix_contract_state(state,deadline),KEY ix_contract_wagon(wagon_id,state)
) ENGINE=InnoDB;

-- ===== frontier_logistics/sql/migrations/002_inventory_atomic.sql =====
-- Separate logistics-only routine. Existing inventory_commit_v1 remains unchanged.
DELIMITER //
DROP PROCEDURE IF EXISTS frontier_inventory_logistics_commit_v1//
CREATE PROCEDURE frontier_inventory_logistics_commit_v1(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 16 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        DELETE FROM frontier_inventory_slots
        WHERE container_id = v_id;

        SET v_i = v_i + 1;

    END WHILE;


    /* Rebuild each container's slots */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_entry_count = JSON_LENGTH(v_entries);
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR v_slot > v_slots
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < 1
               OR v_quantity > 10000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack
            INTO v_item_grams, v_item_max_stack
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_quantity > v_item_max_stack
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF v_entry_count = 0
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;

-- ===== frontier_logistics/sql/migrations/003_transport_stables.sql =====
-- Additive; legacy wagons have no fixed home until stored.
ALTER TABLE fl_wagons ADD COLUMN IF NOT EXISTS stable_id VARCHAR(32) NOT NULL DEFAULT '';
CREATE INDEX IF NOT EXISTS ix_wagon_stable ON fl_wagons(stable_id,state);

-- ===== frontier_horses/sql/001_horses.sql =====
CREATE TABLE IF NOT EXISTS `frontier_horses` (
 `id` VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 `owner_type` VARCHAR(16) NOT NULL,
 `owner_id` VARCHAR(64) NOT NULL,
 `stable` VARCHAR(32) NOT NULL,
 `status` VARCHAR(16) NOT NULL DEFAULT 'stored',
 `model` VARCHAR(80) NOT NULL,
 `name` VARCHAR(64) NOT NULL,
 `record` LONGTEXT NOT NULL,
 `updated` BIGINT UNSIGNED NOT NULL,
 KEY `horse_owner` (`owner_type`,`owner_id`),
 KEY `horse_stable` (`stable`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS `frontier_horse_orders` (
 `id` CHAR(36) PRIMARY KEY,
 `actor` VARCHAR(64) NOT NULL,
 `kind` VARCHAR(16) NOT NULL,
 `state` VARCHAR(16) NOT NULL,
 `account` BIGINT UNSIGNED NOT NULL DEFAULT 0,
 `amount` INT UNSIGNED NOT NULL DEFAULT 0,
 `payload` LONGTEXT NOT NULL,
 `created` BIGINT UNSIGNED NOT NULL,
 KEY `horse_order_state` (`state`,`created`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Run after Logistics 001; preserves all existing numeric VORP horse assignments.
ALTER TABLE `fl_harnesses` MODIFY COLUMN `horse_id` VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL;


-- ===== frontier_market/sql/001_market.sql =====
-- Only observation tables. No changes to financial or inventory tables.
CREATE TABLE IF NOT EXISTS frontier_market_merchants (
 id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 region_id VARCHAR(48) NOT NULL,
 name VARCHAR(100) NOT NULL,
 kind VARCHAR(24) NOT NULL,
 profile_json TEXT NOT NULL,
 enabled BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_snapshots (
 epoch BIGINT UNSIGNED NOT NULL PRIMARY KEY,
 created_at DATETIME(6) NOT NULL,
 payload MEDIUMTEXT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_market/sql/002_funding.sql =====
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

-- ===== frontier_market/sql/003_retail.sql =====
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

-- ===== frontier_market/sql/004_supply.sql =====
-- Durable Phase 4 tick age, NPC production and dispatch journals.
CREATE TABLE IF NOT EXISTS frontier_market_supply_age (
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 last_cycle VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 ticks INT UNSIGNED NOT NULL DEFAULT 0,
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_manufacture (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 merchant VARCHAR(48) NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 recipe VARCHAR(48) NOT NULL,
 inputs_json TEXT NOT NULL,
 item_id VARCHAR(48) NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 batches INT UNSIGNED NOT NULL,
 state ENUM('pending','done') NOT NULL DEFAULT 'pending',
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 UNIQUE KEY ix_market_manufacture_cycle(merchant,cycle_key),
 KEY ix_market_manufacture_pending(state,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_supply (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 supplier VARCHAR(48) NOT NULL,
 source_kind ENUM('local','import') NOT NULL,
 item_id VARCHAR(48) NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 unit_minor BIGINT UNSIGNED NOT NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY(delivery_id) REFERENCES frontier_trade_deliveries(id),
 FOREIGN KEY(contract_id) REFERENCES frontier_trade_contracts(id),
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id),
 UNIQUE KEY ix_market_supply_cycle(request_id,cycle_key),
 KEY ix_market_supply_request(request_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Reserve the same real Trade contract slot as players. No stealing accepted contracts.
DROP PROCEDURE IF EXISTS frontier_market_dispatch;
DELIMITER //
CREATE PROCEDURE frontier_market_dispatch(IN p_request CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),
 IN p_supplier VARCHAR(48),IN p_kind VARCHAR(8),IN p_quantity INT UNSIGNED,IN p_wait INT UNSIGNED,IN p_cycle VARCHAR(96))
dispatch: BEGIN
 DECLARE v_buyer VARCHAR(64);
 DECLARE v_item VARCHAR(48);
 DECLARE v_qty INT UNSIGNED;
 DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_cap BIGINT UNSIGNED;
 DECLARE v_bank BIGINT UNSIGNED;
 DECLARE v_expiry DATETIME;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.price_minor,r.bank_id,r.expires_at
 INTO v_buyer,v_item,v_qty,v_price,v_cap,v_bank,v_expiry
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 JOIN frontier_market_supply_age a ON a.request_id=r.id
 WHERE r.id=p_request AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() AND a.ticks>=p_wait AND a.last_cycle=p_cycle FOR UPDATE;
 IF v_buyer IS NULL OR p_quantity IS NULL OR p_quantity<1 OR p_quantity>v_qty OR p_quantity>100 OR p_supplier=v_buyer
 OR p_kind IS NULL OR p_kind NOT IN ('local','import') OR p_cycle IS NULL
 OR EXISTS(SELECT 1 FROM frontier_market_supply WHERE request_id=p_request AND cycle_key=p_cycle) THEN
  ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch;
 END IF;
 IF p_kind='local' THEN
  SET v_bank=NULL;
  SELECT id INTO v_bank FROM frontier_economy_accounts WHERE owner_type='market_merchant' AND owner_id=p_supplier AND account_type='bank' AND currency='USD';
  IF v_bank IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
 ELSE
  IF p_supplier<>'market_external' THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
  -- Imports use the original request's already-reserved ceiling. No repricing old promises.
  SET v_price=v_cap;
 END IF;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
 VALUES(p_contract,p_request,p_supplier,v_bank,v_price,LEAST(v_expiry,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity) VALUES(p_delivery,p_contract,p_quantity);
 INSERT INTO frontier_market_supply(delivery_id,contract_id,request_id,cycle_key,supplier,source_kind,item_id,quantity,unit_minor)
 VALUES(p_delivery,p_contract,p_request,p_cycle,p_supplier,p_kind,v_item,p_quantity,v_price);
 COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_market/sql/005_supply_utc.sql =====
-- Phase 4 hotfix. Stop server before applying. DATETIME has no timezone conversion.
-- New NPC deliveries must use the same UTC clock as the Trade worker.
DROP PROCEDURE IF EXISTS frontier_market_dispatch;
DELIMITER //
CREATE PROCEDURE frontier_market_dispatch(IN p_request CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),
 IN p_supplier VARCHAR(48),IN p_kind VARCHAR(8),IN p_quantity INT UNSIGNED,IN p_wait INT UNSIGNED,IN p_cycle VARCHAR(96))
dispatch: BEGIN
 DECLARE v_buyer VARCHAR(64);
 DECLARE v_item VARCHAR(48);
 DECLARE v_qty INT UNSIGNED;
 DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_cap BIGINT UNSIGNED;
 DECLARE v_bank BIGINT UNSIGNED;
 DECLARE v_expiry DATETIME;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.price_minor,r.bank_id,r.expires_at
 INTO v_buyer,v_item,v_qty,v_price,v_cap,v_bank,v_expiry
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 JOIN frontier_market_supply_age a ON a.request_id=r.id
 WHERE r.id=p_request AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() AND a.ticks>=p_wait AND a.last_cycle=p_cycle FOR UPDATE;
 IF v_buyer IS NULL OR p_quantity IS NULL OR p_quantity<1 OR p_quantity>v_qty OR p_quantity>100 OR p_supplier=v_buyer
 OR p_kind IS NULL OR p_kind NOT IN ('local','import') OR p_cycle IS NULL
 OR EXISTS(SELECT 1 FROM frontier_market_supply WHERE request_id=p_request AND cycle_key=p_cycle) THEN
  ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch;
 END IF;
 IF p_kind='local' THEN
  SET v_bank=NULL;
  SELECT id INTO v_bank FROM frontier_economy_accounts WHERE owner_type='market_merchant' AND owner_id=p_supplier AND account_type='bank' AND currency='USD';
  IF v_bank IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
 ELSE
  IF p_supplier<>'market_external' THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
  -- Imports use the original request's already-reserved ceiling. No repricing old promises.
  SET v_price=v_cap;
 END IF;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
 VALUES(p_contract,p_request,p_supplier,v_bank,v_price,LEAST(v_expiry,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,retry_at) VALUES(p_delivery,p_contract,p_quantity,UTC_TIMESTAMP());
 INSERT INTO frontier_market_supply(delivery_id,contract_id,request_id,cycle_key,supplier,source_kind,item_id,quantity,unit_minor,created_at)
 VALUES(p_delivery,p_contract,p_request,p_cycle,p_supplier,p_kind,v_item,p_quantity,v_price,UTC_TIMESTAMP(6));
 COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;

-- Existing pending NPC deliveries may have been scheduled in local time.
-- Preserve IDs, stock receipts, escrow, and state. Only bring their next retry forward.
UPDATE frontier_trade_deliveries d
JOIN frontier_market_supply s ON s.delivery_id=d.id
SET d.retry_at=UTC_TIMESTAMP()
WHERE d.state IN ('stock','payment') AND d.retry_at>UTC_TIMESTAMP();

-- ===== frontier_market/sql/006_retail_buffers.sql =====
-- One-time physical opening-stock adjustment; no modifications to existing stock or wallets.
CREATE TABLE IF NOT EXISTS frontier_market_stock_buffer (
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 state ENUM('pending','done') NOT NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 PRIMARY KEY(merchant,item_id),
 CHECK(quantity<=1000)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_market/sql/007_market_jobs.sql =====
-- Phase 5: employment board deliveries are partial Trade contracts, not duplicate demand.
CREATE TABLE IF NOT EXISTS frontier_market_job_deliveries (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) NOT NULL,
 item_id VARCHAR(48) NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 unit_minor BIGINT UNSIGNED NOT NULL,
 created_at DATETIME(6) NOT NULL,
 FOREIGN KEY(delivery_id) REFERENCES frontier_trade_deliveries(id),
 FOREIGN KEY(contract_id) REFERENCES frontier_trade_contracts(id),
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id),
 KEY ix_market_jobs_worker(worker,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
DROP PROCEDURE IF EXISTS frontier_market_job_dispatch;
DELIMITER //
CREATE PROCEDURE frontier_market_job_dispatch(IN p_request CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),
 IN p_worker VARCHAR(64),IN p_bank BIGINT UNSIGNED,IN p_qty INT UNSIGNED,IN p_quote BIGINT UNSIGNED,IN p_merchant VARCHAR(48))
job_dispatch: BEGIN
 DECLARE v_buyer VARCHAR(64) DEFAULT NULL;
 DECLARE v_item VARCHAR(48);
 DECLARE v_remaining INT UNSIGNED;
 DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_expiry DATETIME;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 IF p_qty IS NULL OR p_qty NOT BETWEEN 1 AND 10 OR p_quote IS NULL OR p_quote<1
 OR p_worker IS NULL OR NOT EXISTS(SELECT 1 FROM frontier_economy_accounts WHERE id=p_bank AND owner_type='character' AND owner_id=p_worker AND account_type='bank' AND currency='USD') THEN
  SELECT 'invalid_request' AS code; LEAVE job_dispatch;
 END IF;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.expires_at
 INTO v_buyer,v_item,v_remaining,v_price,v_expiry
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id AND p.merchant=r.buyer_id
 WHERE r.id=p_request AND p.merchant=p_merchant AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() FOR UPDATE;
 IF v_buyer IS NULL OR p_qty>v_remaining OR p_quote<>v_price OR p_worker=v_buyer THEN
  ROLLBACK; SELECT 'unavailable' AS code; LEAVE job_dispatch;
 END IF;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
 VALUES(p_contract,p_request,p_worker,p_bank,v_price,LEAST(v_expiry,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,retry_at) VALUES(p_delivery,p_contract,p_qty,UTC_TIMESTAMP());
 INSERT INTO frontier_market_job_deliveries(delivery_id,contract_id,request_id,worker,merchant,item_id,quantity,unit_minor,created_at)
 VALUES(p_delivery,p_contract,p_request,p_worker,v_buyer,v_item,p_qty,v_price,UTC_TIMESTAMP(6));
 COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_market/sql/008_real_prices.sql =====
-- Actual merchant pricing; existing orders and balances are not modified.
CREATE TABLE IF NOT EXISTS frontier_market_prices (
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 retail_minor INT UNSIGNED NULL,
 wholesale_minor INT UNSIGNED NOT NULL,
 cap_minor INT UNSIGNED NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 stock_ratio DOUBLE NOT NULL,
 updated_at DATETIME(6) NOT NULL,
 PRIMARY KEY(merchant,item_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ===== frontier_market/sql/009_exchange.sql =====
-- Phase 6A: all newly dispatched external imports come from the harbour's actual stock.
-- New NPC deliveries must use the same UTC clock as the Trade worker.
DROP PROCEDURE IF EXISTS frontier_market_dispatch;
DELIMITER //
CREATE PROCEDURE frontier_market_dispatch(IN p_request CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),
 IN p_supplier VARCHAR(48),IN p_kind VARCHAR(8),IN p_quantity INT UNSIGNED,IN p_wait INT UNSIGNED,IN p_cycle VARCHAR(96))
dispatch: BEGIN
 DECLARE v_buyer VARCHAR(64);
 DECLARE v_item VARCHAR(48);
 DECLARE v_qty INT UNSIGNED;
 DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_cap BIGINT UNSIGNED;
 DECLARE v_bank BIGINT UNSIGNED;
 DECLARE v_expiry DATETIME;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.price_minor,r.bank_id,r.expires_at
 INTO v_buyer,v_item,v_qty,v_price,v_cap,v_bank,v_expiry
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 JOIN frontier_market_supply_age a ON a.request_id=r.id
 WHERE r.id=p_request AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() AND a.ticks>=p_wait AND a.last_cycle=p_cycle FOR UPDATE;
 IF v_buyer IS NULL OR p_quantity IS NULL OR p_quantity<1 OR p_quantity>v_qty OR p_quantity>100 OR p_supplier=v_buyer
 OR p_kind IS NULL OR p_kind NOT IN ('local','import') OR p_cycle IS NULL
 OR EXISTS(SELECT 1 FROM frontier_market_supply WHERE request_id=p_request AND cycle_key=p_cycle) THEN
  ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch;
 END IF;
 IF p_kind='local' THEN
  SET v_bank=NULL;
  SELECT id INTO v_bank FROM frontier_economy_accounts WHERE owner_type='market_merchant' AND owner_id=p_supplier AND account_type='bank' AND currency='USD';
  IF v_bank IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
 ELSE
  IF p_supplier<>'saint_denis_harbour' THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
  -- Imports use the original request's already-reserved ceiling. No repricing old promises.
  SET v_price=v_cap;
 END IF;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
 VALUES(p_contract,p_request,p_supplier,v_bank,v_price,LEAST(v_expiry,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,retry_at) VALUES(p_delivery,p_contract,p_quantity,UTC_TIMESTAMP());
 INSERT INTO frontier_market_supply(delivery_id,contract_id,request_id,cycle_key,supplier,source_kind,item_id,quantity,unit_minor,created_at)
 VALUES(p_delivery,p_contract,p_request,p_cycle,p_supplier,p_kind,v_item,p_quantity,v_price,UTC_TIMESTAMP(6));
 COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;


CREATE TABLE IF NOT EXISTS frontier_market_source_runs (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL, stock_cap INT UNSIGNED NOT NULL,
 state ENUM('pending','done','skipped') NOT NULL DEFAULT 'pending',
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 UNIQUE KEY source_cycle(merchant,item_id,cycle_key), KEY pending_source(state,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_exchange_orders (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 owner_type ENUM('character','company') NOT NULL,
 owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 wagon_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 account_id BIGINT UNSIGNED NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 direction ENUM('buy','export') NOT NULL,
 quantity INT UNSIGNED NOT NULL, unit_minor INT UNSIGNED NOT NULL,
 amount BIGINT UNSIGNED NOT NULL, reserve_qty INT UNSIGNED NOT NULL DEFAULT 0,
 state ENUM('pay','goods','settle','refund','done','failed') NOT NULL,
 receipt VARCHAR(64) NULL, issue VARCHAR(160) NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 KEY exchange_pending(state,created_at), KEY exchange_wagon(wagon_id,state), KEY exchange_character(character_id,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_exchange_history (
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 recorded_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 payload MEDIUMTEXT NOT NULL, KEY exchange_time(recorded_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_market/sql/010_commercial.sql =====
-- Phase 6B. Apply after 009_exchange.sql with all resources stopped.
CREATE TABLE IF NOT EXISTS frontier_market_commercial_contracts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 company CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller_bank BIGINT UNSIGNED NOT NULL,buyer_bank BIGINT UNSIGNED NOT NULL,
 quantity INT UNSIGNED NOT NULL,unit_minor INT UNSIGNED NOT NULL,
 deposit BIGINT UNSIGNED NOT NULL,percent INT UNSIGNED NOT NULL,
 returned BIGINT UNSIGNED NOT NULL DEFAULT 0,delivered INT UNSIGNED NOT NULL DEFAULT 0,delta INT NOT NULL DEFAULT 0,
 state ENUM('fund','accept','active','refund','settle','done','failed') NOT NULL,
 issue VARCHAR(160) NULL,created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 KEY ix_commercial_company(company,state),KEY ix_commercial_work(state,created_at)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_company_supply (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 offer_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL,point_json TEXT NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 state ENUM('locked','done') NOT NULL DEFAULT 'locked',
 UNIQUE KEY ix_company_cycle(request_id,cycle_key),KEY ix_company_offer(offer_id,state)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_market_commercial_accept;
DROP PROCEDURE IF EXISTS frontier_market_company_dispatch;
DROP PROCEDURE IF EXISTS frontier_market_company_release;
DELIMITER //
CREATE PROCEDURE frontier_market_commercial_accept(IN p_id CHAR(36))
operation: BEGIN
 DECLARE v_req CHAR(36);DECLARE v_company VARCHAR(64);DECLARE v_bank BIGINT UNSIGNED;DECLARE v_quote BIGINT UNSIGNED;
 DECLARE v_qty INT UNSIGNED;DECLARE v_due DATETIME;DECLARE v_deposit BIGINT UNSIGNED;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT j.request_id,j.company,j.seller_bank,j.unit_minor,j.quantity,j.deposit INTO v_req,v_company,v_bank,v_quote,v_qty,v_deposit
 FROM frontier_market_commercial_contracts j WHERE j.id=p_id AND j.state='accept' FOR UPDATE;
 IF v_req IS NULL THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 IF NOT EXISTS(SELECT 1 FROM frontier_economy_operations o JOIN frontier_economy_ledger l ON l.operation_id=o.id WHERE o.actor='trade:escrow' AND o.request_key=CONCAT(p_id,':fund') AND o.completed=1 AND l.account_id=v_bank AND l.entry_type='debit' AND l.amount_minor=v_deposit)
 OR NOT EXISTS(SELECT 1 FROM fb_companies WHERE id=v_company AND status='active') THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 SET r.active_contract=p_id WHERE r.id=v_req AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()
 AND r.buyer_id<>v_company AND r.quantity-r.settled_quantity=v_qty AND COALESCE(r.quote_minor,r.price_minor)=v_quote;
 IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 SELECT LEAST(expires_at,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)) INTO v_due FROM frontier_trade_requests WHERE id=v_req;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at) VALUES(p_id,v_req,v_company,v_bank,v_quote,v_due);
 UPDATE frontier_market_commercial_contracts SET state='active' WHERE id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_market_company_dispatch(IN p_request CHAR(36),IN p_offer CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),IN p_qty INT UNSIGNED,IN p_point TEXT,IN p_cycle VARCHAR(96))
operation: BEGIN
 DECLARE v_buyer VARCHAR(64);DECLARE v_item VARCHAR(48);DECLARE v_qty INT UNSIGNED;DECLARE v_quote BIGINT UNSIGNED;DECLARE v_due DATETIME;
 DECLARE v_seller VARCHAR(64);DECLARE v_bank BIGINT UNSIGNED;DECLARE v_price BIGINT UNSIGNED;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.expires_at
 INTO v_buyer,v_item,v_qty,v_quote,v_due FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 WHERE r.id=p_request AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() FOR UPDATE;
 IF v_buyer IS NULL OR p_qty<1 OR p_qty>250 OR p_qty>v_qty OR EXISTS(SELECT 1 FROM frontier_market_company_supply WHERE request_id=p_request AND cycle_key=p_cycle) THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 SELECT o.seller_id,o.seller_bank,o.unit_minor INTO v_seller,v_bank,v_price FROM frontier_trade_offers o JOIN fb_companies b ON b.id=o.seller_id AND b.status='active'
 JOIN fb_trade_routes x ON x.reference_id=o.id AND x.company_id=o.seller_id
 WHERE o.id=p_offer AND o.state='open' AND o.active_sale IS NULL AND o.expires_at>UTC_TIMESTAMP() AND o.item_id=v_item AND o.available>=p_qty AND o.unit_minor<=v_quote FOR UPDATE;
 IF v_seller IS NULL OR v_seller=v_buyer THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_trade_offers SET active_sale=p_delivery WHERE id=p_offer;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery) VALUES(p_contract,p_request,v_seller,v_bank,v_price,LEAST(v_due,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,retry_at) VALUES(p_delivery,p_contract,p_qty,UTC_TIMESTAMP());
 INSERT INTO frontier_market_company_supply(delivery_id,contract_id,request_id,offer_id,quantity,point_json,cycle_key) VALUES(p_delivery,p_contract,p_request,p_offer,p_qty,p_point,p_cycle);
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_market_company_release(IN p_delivery CHAR(36))
operation: BEGIN
 DECLARE v_offer CHAR(36);DECLARE v_qty INT UNSIGNED;DECLARE v_state VARCHAR(16);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT s.offer_id,s.quantity,d.state INTO v_offer,v_qty,v_state FROM frontier_market_company_supply s JOIN frontier_trade_deliveries d ON d.id=s.delivery_id
 WHERE s.delivery_id=p_delivery AND s.state='locked' AND d.state IN ('complete','rejected') FOR UPDATE;
 IF v_offer IS NULL THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_trade_offers SET state=IF(v_state='complete' AND available=v_qty,'closed','open'),available=available-IF(v_state='complete',v_qty,0),active_sale=NULL WHERE id=v_offer AND active_sale=p_delivery;
 IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_market_company_supply SET state='done' WHERE delivery_id=p_delivery;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;
-- Force new dynamic prices on next normal tick without changing historical contract prices.
UPDATE frontier_market_prices SET cycle_key='rebalance:v2';

ALTER TABLE fl_contracts MODIFY customer_type ENUM('character','company','market') NOT NULL;
CREATE TABLE IF NOT EXISTS frontier_market_freight (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 state ENUM('pending','arrived','lost') NOT NULL DEFAULT 'pending',
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY(delivery_id) REFERENCES frontier_trade_deliveries(id)
) ENGINE=InnoDB;

DROP PROCEDURE IF EXISTS frontier_trade_contract_v1;
DELIMITER //
CREATE PROCEDURE frontier_trade_contract_v1(IN p_action VARCHAR(12), IN p_id CHAR(36),
    IN p_parent CHAR(36), IN p_actor VARCHAR(64), IN p_value BIGINT UNSIGNED, IN p_quote BIGINT UNSIGNED)
operation: BEGIN
    DECLARE v_request CHAR(36);
    DECLARE v_contract CHAR(36);
    DECLARE v_done INT UNSIGNED;
    DECLARE v_total INT UNSIGNED;
    DECLARE v_qty INT UNSIGNED;
    DECLARE v_spent BIGINT UNSIGNED;
    DECLARE v_unit BIGINT UNSIGNED;
    DECLARE v_budget BIGINT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF p_action = 'accept' THEN
        UPDATE frontier_trade_requests SET active_contract = p_id
        WHERE id = p_parent AND state = 'open' AND active_contract IS NULL AND buyer_id <> p_actor
          AND expires_at > UTC_TIMESTAMP() AND settled_quantity < quantity
          AND (p_quote = 0 OR COALESCE(quote_minor, price_minor) = p_quote);
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_contracts(id, request_id, seller_id, seller_bank, unit_minor, due_at)
        SELECT p_id, id, p_actor, p_value, COALESCE(quote_minor, price_minor), LEAST(expires_at, DATE_ADD(UTC_TIMESTAMP(), INTERVAL 12 HOUR))
        FROM frontier_trade_requests WHERE id = p_parent;
    ELSEIF p_action = 'deliver' THEN
        UPDATE frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id = c.request_id
        SET c.active_delivery = p_id
        WHERE c.id = p_parent AND c.seller_id = p_actor AND c.state = 'active'
          AND c.active_delivery IS NULL AND r.active_contract = c.id AND r.state = 'open'
          AND c.due_at > UTC_TIMESTAMP() AND r.expires_at > UTC_TIMESTAMP()
          AND p_value BETWEEN 1 AND r.quantity - r.settled_quantity;
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_deliveries(id, contract_id, quantity,retry_at) VALUES(p_id,p_parent,p_value,UTC_TIMESTAMP());
    ELSEIF p_action IN ('complete','reject') THEN
        SELECT r.id, c.id, r.settled_quantity, r.quantity, d.quantity, r.spent_minor, c.unit_minor, r.budget_minor
        INTO v_request, v_contract, v_done, v_total, v_qty, v_spent, v_unit, v_budget
        FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id = d.contract_id
        JOIN frontier_trade_requests r ON r.id = c.request_id
        WHERE d.id = p_id AND c.active_delivery = d.id AND r.active_contract = c.id
          AND d.state = IF(p_action = 'complete','payment','stock') FOR UPDATE;
        IF v_request IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        IF p_action = 'complete' THEN
            SET v_done = v_done + v_qty, v_spent = v_spent + v_qty * v_unit;
        END IF;
        UPDATE frontier_trade_deliveries SET state = IF(p_action = 'complete','complete','rejected') WHERE id = p_id;
        UPDATE frontier_trade_contracts SET active_delivery = NULL,
          state = IF(v_done = v_total,'closed','active') WHERE id = v_contract;
        UPDATE frontier_trade_requests SET settled_quantity = v_done, spent_minor = v_spent, retry_at = UTC_TIMESTAMP(),
          active_contract = IF(v_done = v_total,NULL,v_contract),
          state = IF(v_done = v_total,IF(v_spent < v_budget,'refund','closed'),'open') WHERE id = v_request;
    ELSEIF p_action IN ('expire','cancel') THEN
        UPDATE frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id = c.request_id
        SET c.state = IF(p_action='expire','expired','cancelled'), r.active_contract = NULL
        WHERE c.id = p_id AND c.state = 'active'
          AND ((p_action='expire' AND c.due_at <= UTC_TIMESTAMP())
            OR (p_action='cancel' AND p_actor IN (c.seller_id,r.buyer_id)))
          AND c.active_delivery IS NULL AND r.active_contract = c.id;
        IF ROW_COUNT() = 0 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
    ELSE
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation;
    END IF;
    COMMIT;
    SELECT 'ok' AS code;
END//

DELIMITER ;

-- ===== frontier_market/sql/011_specialty.sql =====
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
 mode ENUM('listing','commission','counter') NOT NULL DEFAULT 'listing',
 deadline DATETIME(6) NULL,
 reputation_delta INT NOT NULL DEFAULT 0,
 goods_taken TINYINT UNSIGNED NOT NULL DEFAULT 0,
 state ENUM('open','pay','commission','goods','settle','refund','done','failed','cancelled') NOT NULL DEFAULT 'open',
 active_asset VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('open','pay','commission','goods','settle','refund') THEN asset_id ELSE NULL END) STORED,
 issue VARCHAR(200) NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 matched_at DATETIME(6) NULL,
 completed_at DATETIME(6) NULL,
 UNIQUE KEY ix_specialty_active_asset(active_asset),
 KEY ix_specialty_work(state,created_at),
 KEY ix_specialty_demand(region,category,matched_at),
 KEY ix_specialty_company(company,created_at)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS frontier_market_specialty_requests (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 request_day DATE NOT NULL,
 region VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 category ENUM('weapon','tool','horse') NOT NULL,
 slot_no INT UNSIGNED NOT NULL,
 batch_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 profile VARCHAR(48) NOT NULL,
 title VARCHAR(100) NOT NULL,
 min_quality INT UNSIGNED NOT NULL,
 min_condition INT UNSIGNED NOT NULL,
 min_rep INT UNSIGNED NOT NULL,
 amount INT UNSIGNED NOT NULL,
 expires_at DATETIME(6) NOT NULL,
 UNIQUE KEY ix_specialty_request_day(request_day,region,category,slot_no),
 KEY ix_specialty_request_board(region,expires_at),KEY ix_specialty_request_batch(batch_id)
) ENGINE=InnoDB;

-- ===== frontier_market/sql/012_performance.sql =====
-- Apply once with server stopped, after 011_specialty.sql. Safe to reapply.
-- MariaDB 10.4 compatible; all business/market history is retained.
CREATE TABLE IF NOT EXISTS frontier_business_receipt_queue (
 seq BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
 source_kind ENUM('delivery','sale','specialty') NOT NULL,
 reference_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 UNIQUE KEY ix_receipt_event(source_kind,reference_id)
) ENGINE=InnoDB;

DROP TRIGGER IF EXISTS frontier_perf_delivery_receipt;
DROP TRIGGER IF EXISTS frontier_perf_sale_receipt;
DROP TRIGGER IF EXISTS frontier_perf_specialty_receipt;
DELIMITER //
CREATE TRIGGER frontier_perf_delivery_receipt AFTER UPDATE ON frontier_trade_deliveries
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND OLD.state<>'complete' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('delivery',NEW.id);
 END IF;
END//
CREATE TRIGGER frontier_perf_sale_receipt AFTER UPDATE ON frontier_trade_sales
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND OLD.state<>'complete' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('sale',NEW.id);
 END IF;
END//
CREATE TRIGGER frontier_perf_specialty_receipt AFTER UPDATE ON frontier_market_specialty
FOR EACH ROW BEGIN
 IF NEW.state='done' AND OLD.state<>'done' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('specialty',NEW.id);
 END IF;
END//
DELIMITER ;

-- Populate only outstanding receipts from older transactions. New events are
-- persisted in the same SQL transaction as completion; no historical scans at runtime.
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'delivery',d.id FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id
 JOIN frontier_trade_requests r ON r.id=c.request_id
 LEFT JOIN fb_companies b ON b.id=r.buyer_id LEFT JOIN fb_companies s ON s.id=c.seller_id
 WHERE d.state='complete' AND (
 ((b.id IS NOT NULL OR LEFT(r.buyer_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(b.id IS NULL,'character','company') AND x.owner_id=r.buyer_id AND x.reference_id=CONCAT('trade:delivery:',d.id)))
 OR ((s.id IS NOT NULL OR LEFT(c.seller_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(s.id IS NULL,'character','company') AND x.owner_id=c.seller_id AND x.reference_id=CONCAT('trade:delivery:',d.id))));
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'sale',s.id FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id
 LEFT JOIN fb_companies b ON b.id=s.buyer_id LEFT JOIN fb_companies c ON c.id=o.seller_id
 WHERE s.state='complete' AND (
 ((b.id IS NOT NULL OR LEFT(s.buyer_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(b.id IS NULL,'character','company') AND x.owner_id=s.buyer_id AND x.reference_id=CONCAT('trade:sale:',s.id)))
 OR ((c.id IS NOT NULL OR LEFT(o.seller_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(c.id IS NULL,'character','company') AND x.owner_id=o.seller_id AND x.reference_id=CONCAT('trade:sale:',s.id))));
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'specialty',j.id FROM frontier_market_specialty j WHERE j.state='done'
 AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type='company' AND x.owner_id=j.company AND x.reference_id=CONCAT('market:specialty:',j.id));

ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_match(state,item_id,active_sale,expires_at,unit_minor);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_region(market_id,item_id,state,active_sale,expires_at);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_request_region(market_id,item_id,state,active_contract,expires_at);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_request_match(state,active_contract,expires_at,item_id);
ALTER TABLE frontier_trade_deliveries ADD INDEX IF NOT EXISTS ix_perf_delivery_claim(contract_id,state,claimed_at);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_work(state,id);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_expiry(state,deadline);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_company_state(company,state);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_wallet(buyer_bank,state);
ALTER TABLE fb_receipts ADD INDEX IF NOT EXISTS ix_perf_receipt_view(owner_type,owner_id,hidden,created);
ALTER TABLE fb_companies ADD INDEX IF NOT EXISTS ix_perf_business_tax(status,next_tax);
ALTER TABLE fb_companies ADD INDEX IF NOT EXISTS ix_perf_business_dividend(status,next_dividend);
ALTER TABLE fb_licenses ADD INDEX IF NOT EXISTS ix_perf_license_tax(active,next_tax);
ALTER TABLE fb_proposals ADD INDEX IF NOT EXISTS ix_perf_proposal_expiry(status,expires);
ALTER TABLE frontier_inventory_containers ADD INDEX IF NOT EXISTS ix_perf_ground_expiry(kind,expires_at);

-- ===== frontier_market/sql/013_delivery_queue.sql =====
-- Apply with FXServer stopped, after 012_performance.sql.
-- Preserve all deliveries, transactions and receipts. Queue is a derived projection.
CREATE TABLE IF NOT EXISTS frontier_market_delivery_queue (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 KEY ix_market_delivery_queue_merchant(merchant,delivery_id)
) ENGINE=InnoDB;

DROP TRIGGER IF EXISTS frontier_market_queue_delivery_update;
DROP TRIGGER IF EXISTS frontier_market_queue_freight_insert;
DELIMITER //
CREATE TRIGGER frontier_market_queue_delivery_update AFTER UPDATE ON frontier_trade_deliveries
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND NEW.claimed_at IS NULL
 AND (OLD.state<>'complete' OR OLD.claimed_at IS NOT NULL) THEN
  INSERT IGNORE INTO frontier_market_delivery_queue(delivery_id,merchant)
  SELECT NEW.id,p.merchant FROM frontier_trade_contracts c
  JOIN frontier_market_procurement p ON p.request_id=c.request_id
  JOIN frontier_trade_requests r ON r.id=c.request_id AND r.buyer_id=p.merchant
  WHERE c.id=NEW.contract_id
  AND NOT EXISTS(SELECT 1 FROM frontier_market_freight f WHERE f.delivery_id=NEW.id);
 ELSEIF NEW.claimed_at IS NOT NULL OR NEW.state<>'complete' THEN
  IF OLD.state='complete' AND OLD.claimed_at IS NULL THEN
   DELETE FROM frontier_market_delivery_queue WHERE delivery_id=NEW.id;
  END IF;
 END IF;
END//
CREATE TRIGGER frontier_market_queue_freight_insert AFTER INSERT ON frontier_market_freight
FOR EACH ROW BEGIN
 DELETE FROM frontier_market_delivery_queue WHERE delivery_id=NEW.delivery_id;
END//
DELIMITER ;

-- Reconcile pre-upgrade unclaimed deliveries only; never reset a delivery.
DELETE q FROM frontier_market_delivery_queue q
 LEFT JOIN frontier_trade_deliveries d ON d.id=q.delivery_id
 LEFT JOIN frontier_market_freight f ON f.delivery_id=q.delivery_id
 WHERE d.id IS NULL OR d.state<>'complete' OR d.claimed_at IS NOT NULL OR f.id IS NOT NULL;
INSERT IGNORE INTO frontier_market_delivery_queue(delivery_id,merchant)
 SELECT d.id,p.merchant FROM frontier_trade_deliveries d
 JOIN frontier_trade_contracts c ON c.id=d.contract_id
 JOIN frontier_market_procurement p ON p.request_id=c.request_id
 JOIN frontier_trade_requests r ON r.id=c.request_id AND r.buyer_id=p.merchant
 LEFT JOIN frontier_market_freight f ON f.delivery_id=d.id
 WHERE d.state='complete' AND d.claimed_at IS NULL AND f.id IS NULL;

ALTER TABLE fb_storage_audit ADD INDEX IF NOT EXISTS ix_perf_audit_company_created(company_id,created,request_id,actor);
ALTER TABLE frontier_trade_deliveries ADD INDEX IF NOT EXISTS ix_perf_pending_claim(state,claimed_at,id);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_open_expiry(state,expires_at,id);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_seller(seller_id,expires_at,id);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_open(state,expires_at,id);

-- ===== frontier_market/sql/099_economy_v3.sql =====
-- Economy V3: apply after all V2 migrations and inventory 099, server stopped.
CREATE TABLE IF NOT EXISTS frontier_market_auctions (
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 stage ENUM('prepare','open','award','closed') NOT NULL,
 due_at DATETIME NOT NULL,
 close_at DATETIME NOT NULL,
 award_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
 winner VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
 winning_price BIGINT UNSIGNED NULL,
 KEY ix_auction_due(stage,due_at,request_id),
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_bids (
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller_bank BIGINT UNSIGNED NOT NULL,
 kind ENUM('npc','character','company') NOT NULL,
 price BIGINT UNSIGNED NOT NULL,
 submitted DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 PRIMARY KEY(request_id,seller), KEY ix_auction_rank(request_id,price,submitted,seller),
 FOREIGN KEY(request_id) REFERENCES frontier_market_auctions(request_id),
 CHECK(price>0)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_v3_suppliers (
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 cost_minor INT UNSIGNED NOT NULL, reserve_qty INT UNSIGNED NOT NULL DEFAULT 0,
 chance_pct INT UNSIGNED NOT NULL,
 PRIMARY KEY(item_id,merchant)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_bulk_transit (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 FOREIGN KEY(delivery_id) REFERENCES frontier_trade_deliveries(id)
) ENGINE=InnoDB;
-- Existing unassigned requests become auctions once; active contracts survive.
INSERT IGNORE INTO frontier_market_auctions(request_id,stage,due_at,close_at)
 SELECT id,'prepare',UTC_TIMESTAMP(),LEAST(DATE_SUB(expires_at,INTERVAL 1 SECOND),DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 MINUTE))
 FROM frontier_trade_requests WHERE state='open' AND active_contract IS NULL AND expires_at>UTC_TIMESTAMP();
DROP TRIGGER IF EXISTS frontier_auction_guard;
DROP TRIGGER IF EXISTS frontier_auction_publish;
DROP PROCEDURE IF EXISTS frontier_auction_prepare;
DROP PROCEDURE IF EXISTS frontier_auction_bid;
DROP PROCEDURE IF EXISTS frontier_auction_close;
DELIMITER //
CREATE TRIGGER frontier_auction_guard BEFORE UPDATE ON frontier_trade_requests FOR EACH ROW
BEGIN
 IF OLD.active_contract IS NULL AND NEW.active_contract IS NOT NULL
 AND EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=OLD.id AND (stage<>'award' OR NOT(award_id <=> NEW.active_contract))) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Auction must award this contract first';
 END IF;
END//
CREATE TRIGGER frontier_auction_publish AFTER UPDATE ON frontier_trade_requests FOR EACH ROW
BEGIN
 IF NEW.state='open' AND NEW.active_contract IS NULL AND (OLD.state='funding' OR OLD.active_contract IS NOT NULL) THEN
  DELETE FROM frontier_market_bids WHERE request_id=NEW.id;
  INSERT INTO frontier_market_auctions(request_id,stage,due_at,close_at)
   VALUES(NEW.id,'prepare',UTC_TIMESTAMP(),LEAST(DATE_SUB(NEW.expires_at,INTERVAL 1 SECOND),GREATEST(DATE_ADD(UTC_TIMESTAMP(),INTERVAL 5 MINUTE),LEAST(COALESCE(NEW.next_quote_at,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 MINUTE)),DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)))))
   ON DUPLICATE KEY UPDATE stage='prepare',due_at=UTC_TIMESTAMP(),close_at=LEAST(DATE_SUB(NEW.expires_at,INTERVAL 1 SECOND),DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 MINUTE)),award_id=NULL,winner=NULL,winning_price=NULL;
 END IF;
END//
CREATE PROCEDURE frontier_auction_prepare(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_item VARCHAR(48);DECLARE v_buyer VARCHAR(64);DECLARE v_cap BIGINT UNSIGNED;DECLARE v_qty INT UNSIGNED;DECLARE v_state VARCHAR(16);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT item_id,buyer_id,price_minor,quantity-settled_quantity,state INTO v_item,v_buyer,v_cap,v_qty,v_state
 FROM frontier_trade_requests WHERE id=p_id FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=p_id AND stage='prepare') THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 IF v_state<>'open' OR v_qty<1 THEN UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 INSERT IGNORE INTO frontier_market_bids(request_id,seller,seller_bank,kind,price)
 SELECT p_id,s.merchant,a.id,'npc',CEIL(s.cost_minor*(1.10+MOD(CRC32(CONCAT(p_id,s.merchant,'price')),31)/100))
 FROM frontier_market_v3_suppliers s
 JOIN frontier_stock_quantities q ON q.container_id=CONCAT('mkt_',s.merchant) AND q.item_id=s.item_id
 JOIN frontier_economy_accounts a ON a.owner_type='market_merchant' AND a.owner_id=s.merchant AND a.account_type='bank' AND a.currency='USD'
 WHERE s.item_id=v_item AND s.merchant<>v_buyer AND q.quantity-q.reserved>=v_qty+s.reserve_qty
 AND MOD(CRC32(CONCAT(p_id,s.merchant,'chance')),100)<s.chance_pct
 AND CEIL(s.cost_minor*(1.10+MOD(CRC32(CONCAT(p_id,s.merchant,'price')),31)/100))<=v_cap;
 UPDATE frontier_market_auctions SET stage='open',due_at=close_at WHERE request_id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_auction_bid(IN p_id CHAR(36),IN p_seller VARCHAR(64),IN p_bank BIGINT UNSIGNED,IN p_kind VARCHAR(12),IN p_price BIGINT UNSIGNED)
proc: BEGIN
 DECLARE v_cap BIGINT UNSIGNED;DECLARE v_buyer VARCHAR(64);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT price_minor,buyer_id INTO v_cap,v_buyer FROM frontier_trade_requests WHERE id=p_id AND state='open' AND active_contract IS NULL AND expires_at>UTC_TIMESTAMP() FOR UPDATE;
 IF v_cap IS NULL OR p_price<1 OR p_price>v_cap OR p_seller=v_buyer OR p_kind NOT IN ('character','company')
 OR NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=p_id AND stage IN ('prepare','open') AND close_at>UTC_TIMESTAMP())
 OR NOT EXISTS(SELECT 1 FROM frontier_economy_accounts WHERE id=p_bank AND owner_id=p_seller AND owner_type=IF(p_kind='company','business','character') AND account_type='bank' AND currency='USD') THEN
  ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_market_bids(request_id,seller,seller_bank,kind,price)
 VALUES(p_id,p_seller,p_bank,p_kind,p_price) ON DUPLICATE KEY UPDATE seller_bank=VALUES(seller_bank),price=LEAST(price,VALUES(price));
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_auction_close(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_item VARCHAR(48);DECLARE v_buyer VARCHAR(64);DECLARE v_cap BIGINT UNSIGNED;DECLARE v_qty INT UNSIGNED;
 DECLARE v_bank BIGINT UNSIGNED;DECLARE v_due DATETIME;DECLARE v_seller VARCHAR(64);DECLARE v_sbank BIGINT UNSIGNED;
 DECLARE v_kind VARCHAR(12);DECLARE v_price BIGINT UNSIGNED;DECLARE v_contract CHAR(36);DECLARE v_delivery CHAR(36);
 DECLARE v_percent INT;DECLARE v_rep INT;DECLARE v_revision INT;DECLARE v_grams INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT item_id,buyer_id,price_minor,quantity-settled_quantity,bank_id,expires_at INTO v_item,v_buyer,v_cap,v_qty,v_bank,v_due
 FROM frontier_trade_requests WHERE id=p_id AND state='open' AND active_contract IS NULL AND expires_at>UTC_TIMESTAMP() FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=p_id AND stage='open' AND close_at<=UTC_TIMESTAMP()) THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 IF v_buyer IS NULL THEN UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 SELECT b.seller,b.seller_bank,b.kind,b.price INTO v_seller,v_sbank,v_kind,v_price
 FROM frontier_market_bids b JOIN frontier_economy_accounts a ON a.id=b.seller_bank AND a.owner_id=b.seller AND a.currency='USD' AND a.account_type='bank'
 LEFT JOIN frontier_stock_quantities q ON q.container_id=CONCAT('mkt_',b.seller) AND q.item_id=v_item
 LEFT JOIN frontier_market_v3_suppliers s ON s.merchant=b.seller AND s.item_id=v_item
 LEFT JOIN fb_companies c ON c.id=b.seller
 WHERE b.request_id=p_id AND b.price<=v_cap AND b.seller<>v_buyer
 AND ((b.kind='npc' AND a.owner_type='market_merchant' AND q.quantity-q.reserved>=v_qty+s.reserve_qty)
 OR (b.kind='character' AND a.owner_type='character')
 OR (b.kind='company' AND a.owner_type='business' AND c.status='active' AND a.balance_minor>=CEIL(v_qty*b.price*0.05)))
 ORDER BY b.price,b.submitted,b.seller LIMIT 1;
 IF v_seller IS NULL THEN
  UPDATE frontier_trade_requests SET state='refund',retry_at=UTC_TIMESTAMP(),attempts=0 WHERE id=p_id;
  UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SET v_contract=LOWER(UUID());
 IF v_kind='npc' THEN
  -- The container revision lock serializes this stock debit with mixed inventory commits.
  SELECT revision INTO v_revision FROM frontier_inventory_containers WHERE id=CONCAT('mkt_',v_seller) FOR UPDATE;
  SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_item AND max_stack>1;
  IF v_revision IS NULL OR v_grams IS NULL OR v_qty*v_grams>100000000 THEN
   DELETE FROM frontier_market_bids WHERE request_id=p_id AND seller=v_seller;COMMIT;SELECT 'retry' AS code;LEAVE proc;
  END IF;
  UPDATE frontier_stock_quantities q JOIN frontier_market_v3_suppliers s ON s.merchant=v_seller AND s.item_id=q.item_id
   SET q.quantity=q.quantity-v_qty WHERE q.container_id=CONCAT('mkt_',v_seller) AND q.item_id=v_item AND q.quantity-q.reserved>=v_qty+s.reserve_qty;
  IF ROW_COUNT()<>1 THEN DELETE FROM frontier_market_bids WHERE request_id=p_id AND seller=v_seller;COMMIT;SELECT 'retry' AS code;LEAVE proc;END IF;
  UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=CONCAT('mkt_',v_seller);
  SET v_delivery=LOWER(UUID());
 END IF;
 UPDATE frontier_market_auctions SET stage='award',award_id=v_contract,winner=v_seller,winning_price=v_price,due_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL 15 SECOND) WHERE request_id=p_id;
 UPDATE frontier_trade_requests SET quote_minor=v_price WHERE id=p_id;
 IF v_kind='company' THEN
  SELECT GREATEST(0,LEAST(100,50+COALESCE(SUM(delta),0))) INTO v_rep FROM frontier_market_commercial_contracts WHERE company=v_seller AND state='done';
  SET v_percent=CASE WHEN v_rep>=90 THEN 5 WHEN v_rep>=75 THEN 10 WHEN v_rep>=50 THEN 15 WHEN v_rep>=25 THEN 25 ELSE 40 END;
  INSERT INTO frontier_market_commercial_contracts(id,request_id,company,seller_bank,buyer_bank,quantity,unit_minor,deposit,percent,state)
   VALUES(v_contract,p_id,v_seller,v_sbank,v_bank,v_qty,v_price,GREATEST(1,CEIL(v_qty*v_price*v_percent/100)),v_percent,'fund');
 ELSE
  UPDATE frontier_trade_requests SET active_contract=v_contract WHERE id=p_id;
  INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
   VALUES(v_contract,p_id,v_seller,v_sbank,v_price,LEAST(v_due,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),v_delivery);
  IF v_kind='npc' THEN
   INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,state,retry_at) VALUES(v_delivery,v_contract,v_qty,'payment',UTC_TIMESTAMP());
   INSERT INTO frontier_market_supply(delivery_id,contract_id,request_id,cycle_key,supplier,source_kind,item_id,quantity,unit_minor)
    VALUES(v_delivery,v_contract,p_id,CONCAT('auction:',v_contract),v_seller,'local',v_item,v_qty,v_price);
   INSERT INTO frontier_market_bulk_transit(delivery_id) VALUES(v_delivery);
   INSERT INTO frontier_inventory_containers(id,kind,slot_limit,weight_limit) VALUES(CONCAT('mkt_transit_',v_delivery),'storage',200,100000000);
   INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(CONCAT('mkt_transit_',v_delivery),v_item,v_qty);
  END IF;
  UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;
 END IF;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

CREATE TABLE IF NOT EXISTS frontier_market_v3_tasks (
 task_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 kind VARCHAR(20) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 subject VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 due_at BIGINT UNSIGNED NOT NULL,
 interval_seconds INT UNSIGNED NOT NULL,
 next_attempt BIGINT UNSIGNED NOT NULL DEFAULT 0,
 KEY ix_v3_due(due_at,task_key)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_v3_demand (
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 region VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 PRIMARY KEY(cycle_key,region)
) ENGINE=InnoDB;
ALTER TABLE frontier_market_manufacture ADD COLUMN IF NOT EXISTS due_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 ADD INDEX IF NOT EXISTS ix_manufacture_due(state,due_at,id);
-- Existing funded company intents from V2 can still finish when no auction exists.
DROP PROCEDURE IF EXISTS frontier_market_commercial_accept;
DELIMITER //
CREATE PROCEDURE frontier_market_commercial_accept(IN p_id CHAR(36))
operation: BEGIN
 DECLARE v_req CHAR(36);DECLARE v_company VARCHAR(64);DECLARE v_bank BIGINT UNSIGNED;DECLARE v_quote BIGINT UNSIGNED;
 DECLARE v_qty INT UNSIGNED;DECLARE v_due DATETIME;DECLARE v_deposit BIGINT UNSIGNED;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT j.request_id,j.company,j.seller_bank,j.unit_minor,j.quantity,j.deposit INTO v_req,v_company,v_bank,v_quote,v_qty,v_deposit
 FROM frontier_market_commercial_contracts j WHERE j.id=p_id AND j.state='accept' FOR UPDATE;
 IF v_req IS NULL THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 IF NOT EXISTS(SELECT 1 FROM frontier_economy_operations o JOIN frontier_economy_ledger l ON l.operation_id=o.id WHERE o.actor='trade:escrow' AND o.request_key=CONCAT(p_id,':fund') AND o.completed=1 AND l.account_id=v_bank AND l.entry_type='debit' AND l.amount_minor=v_deposit)
 OR NOT EXISTS(SELECT 1 FROM fb_companies WHERE id=v_company AND status='active') THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_trade_requests r SET r.active_contract=p_id WHERE r.id=v_req AND (NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=v_req) OR EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=v_req AND stage='award' AND award_id=p_id)) AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()
 AND r.buyer_id<>v_company AND r.quantity-r.settled_quantity=v_qty AND COALESCE(r.quote_minor,r.price_minor)=v_quote;
 IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 SELECT LEAST(expires_at,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)) INTO v_due FROM frontier_trade_requests WHERE id=v_req;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at) VALUES(p_id,v_req,v_company,v_bank,v_quote,v_due);
 UPDATE frontier_market_commercial_contracts SET state='active' WHERE id=p_id;
 UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=v_req AND award_id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//

DELIMITER ;

-- Reserve inputs before a production completion is scheduled.
ALTER TABLE frontier_market_manufacture ADD COLUMN IF NOT EXISTS v3_reserved BOOLEAN NOT NULL DEFAULT FALSE,
 ADD COLUMN IF NOT EXISTS issue VARCHAR(128) NULL;
DROP PROCEDURE IF EXISTS frontier_market_plan_v3;
DROP PROCEDURE IF EXISTS frontier_market_finish_v3;
DELIMITER //
CREATE PROCEDURE frontier_market_plan_v3(IN p_id CHAR(36),IN p_merchant VARCHAR(48),IN p_cycle VARCHAR(96),
 IN p_recipe VARCHAR(48),IN p_inputs TEXT,IN p_item VARCHAR(48),IN p_qty INT UNSIGNED,IN p_batches INT UNSIGNED,IN p_delay INT UNSIGNED)
proc: BEGIN
 DECLARE v_keys TEXT;DECLARE v_item VARCHAR(48);DECLARE v_count INT;DECLARE v_i INT DEFAULT 0;DECLARE v_rev INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 IF NOT JSON_VALID(p_inputs) OR JSON_TYPE(p_inputs)<>'OBJECT' OR p_qty<1 OR p_qty>10000 OR p_batches<1 OR p_delay<1 THEN SELECT 'invalid_request' AS code;LEAVE proc;END IF;
 START TRANSACTION;
 SELECT revision INTO v_rev FROM frontier_inventory_containers WHERE id=CONCAT('mkt_',p_merchant) FOR UPDATE;
 IF v_rev IS NULL OR EXISTS(SELECT 1 FROM frontier_market_manufacture WHERE merchant=p_merchant AND (cycle_key=p_cycle OR state='pending')) THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 SET v_keys=JSON_KEYS(p_inputs);
 WHILE v_i<JSON_LENGTH(v_keys) DO
  SET v_item=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(p_inputs,CONCAT('$."',v_item,'"'));
  IF v_count IS NULL OR v_count<1 OR v_count>10000 OR v_item=p_item THEN ROLLBACK;SELECT 'invalid_request' AS code;LEAVE proc;END IF;
  UPDATE frontier_stock_quantities SET reserved=reserved+v_count
   WHERE container_id=CONCAT('mkt_',p_merchant) AND item_id=v_item AND quantity-reserved>=v_count;
  IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'insufficient_stock' AS code;LEAVE proc;END IF;
  SET v_i=v_i+1;
 END WHILE;
 INSERT INTO frontier_market_manufacture(id,merchant,cycle_key,recipe,inputs_json,item_id,quantity,batches,due_at,v3_reserved)
  VALUES(p_id,p_merchant,p_cycle,p_recipe,p_inputs,p_item,p_qty,p_batches,DATE_ADD(UTC_TIMESTAMP(),INTERVAL p_delay SECOND),TRUE);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=CONCAT('mkt_',p_merchant);
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_market_finish_v3(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_merchant VARCHAR(48);DECLARE v_inputs TEXT;DECLARE v_item VARCHAR(48);DECLARE v_output VARCHAR(48);DECLARE v_qty INT;
 DECLARE v_keys TEXT;DECLARE v_count INT;DECLARE v_i INT DEFAULT 0;DECLARE v_weight BIGINT;DECLARE v_limit BIGINT;DECLARE v_grams INT;DECLARE v_consumed BIGINT DEFAULT 0;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT merchant,inputs_json,item_id,quantity INTO v_merchant,v_inputs,v_output,v_qty FROM frontier_market_manufacture
  WHERE id=p_id AND state='pending' AND v3_reserved=TRUE AND due_at<=UTC_TIMESTAMP() FOR UPDATE;
 IF v_merchant IS NULL THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 SELECT weight_limit INTO v_limit FROM frontier_inventory_containers WHERE id=CONCAT('mkt_',v_merchant) FOR UPDATE;
 SELECT COALESCE(SUM(s.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities s JOIN frontier_inventory_items i ON i.id=s.item_id WHERE s.container_id=CONCAT('mkt_',v_merchant);
 SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_output AND max_stack>1;
 SET v_keys=JSON_KEYS(v_inputs);
 WHILE v_i<JSON_LENGTH(v_keys) DO
  SET v_item=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(v_inputs,CONCAT('$."',v_item,'"'));
  SET v_consumed=v_consumed+v_count*(SELECT grams FROM frontier_inventory_items WHERE id=v_item);
  SET v_i=v_i+1;
 END WHILE;
 IF v_grams IS NULL OR v_limit IS NULL OR v_weight-v_consumed+v_qty*v_grams>v_limit THEN
  -- Keep the reservation and retry only this completion, not every recipe.
  UPDATE frontier_market_manufacture SET due_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL 300 SECOND),issue='Output capacity unavailable' WHERE id=p_id;
  COMMIT;SELECT 'deferred' AS code;LEAVE proc;
 END IF;
 SET v_i=0;
 WHILE v_i<JSON_LENGTH(v_keys) DO
  SET v_item=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(v_inputs,CONCAT('$."',v_item,'"'));
  UPDATE frontier_stock_quantities SET quantity=quantity-v_count,reserved=reserved-v_count WHERE container_id=CONCAT('mkt_',v_merchant) AND item_id=v_item AND reserved>=v_count AND quantity>=v_count;
  IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'reservation_mismatch' AS code;LEAVE proc;END IF;
  SET v_i=v_i+1;
 END WHILE;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(CONCAT('mkt_',v_merchant),v_output,v_qty)
 ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=CONCAT('mkt_',v_merchant);
 UPDATE frontier_market_manufacture SET state='done',issue=NULL WHERE id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_market/sql/100_auction_rivalry.sql =====
-- Economy V3 competitive NPC bidding. Apply once after 099_economy_v3.sql.
-- No balance, inventory, expiry or existing bids are reset.
ALTER TABLE frontier_market_auctions ADD COLUMN IF NOT EXISTS rivalry_round TINYINT UNSIGNED NOT NULL DEFAULT 0;
DROP PROCEDURE IF EXISTS frontier_auction_prepare;
DROP PROCEDURE IF EXISTS frontier_auction_rivalry;
DELIMITER //
CREATE PROCEDURE frontier_auction_prepare(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_item VARCHAR(48);DECLARE v_buyer VARCHAR(64);DECLARE v_cap BIGINT UNSIGNED;DECLARE v_qty INT UNSIGNED;DECLARE v_state VARCHAR(16);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT item_id,buyer_id,price_minor,quantity-settled_quantity,state INTO v_item,v_buyer,v_cap,v_qty,v_state
 FROM frontier_trade_requests WHERE id=p_id FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=p_id AND stage='prepare') THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 IF v_state<>'open' OR v_qty<1 THEN UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 INSERT IGNORE INTO frontier_market_bids(request_id,seller,seller_bank,kind,price)
 SELECT p_id,s.merchant,a.id,'npc',LEAST(v_cap,CEIL(s.cost_minor*(1.10+MOD(CRC32(CONCAT(p_id,s.merchant,'price')),31)/100)))
 FROM frontier_market_v3_suppliers s
 JOIN frontier_stock_quantities q ON q.container_id=CONVERT(CONCAT('mkt_',s.merchant) USING ascii) COLLATE ascii_bin AND q.item_id=s.item_id
 JOIN frontier_economy_accounts a ON a.owner_type='market_merchant' AND a.owner_id=s.merchant AND a.account_type='bank' AND a.currency='USD'
 WHERE s.item_id=v_item AND s.merchant<>v_buyer AND q.quantity-q.reserved>=v_qty+s.reserve_qty
 AND MOD(CRC32(CONCAT(p_id,s.merchant,'chance')),100)<s.chance_pct
 AND CEIL(s.cost_minor*1.05)<=v_cap;
 UPDATE frontier_market_auctions SET stage='open',rivalry_round=0,
 due_at=CASE WHEN TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),close_at)>=180
 THEN TIMESTAMPADD(SECOND,FLOOR(TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),close_at)/3),UTC_TIMESTAMP())
 ELSE close_at END WHERE request_id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//

CREATE PROCEDURE frontier_auction_rivalry(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_buyer VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_cap BIGINT UNSIGNED; DECLARE v_qty INT UNSIGNED;
 DECLARE v_close DATETIME; DECLARE v_due DATETIME; DECLARE v_round INT;
 DECLARE v_best BIGINT UNSIGNED; DECLARE v_target BIGINT UNSIGNED;
 DECLARE v_seller VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_bank BIGINT UNSIGNED; DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_changed INT DEFAULT 0;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 -- Same lock order as prepare, bid and close. A player cannot race the
 -- leading-price calculation or change a bid while we select a rival.
 SELECT item_id,buyer_id,price_minor,quantity-settled_quantity
 INTO v_item,v_buyer,v_cap,v_qty FROM frontier_trade_requests
 WHERE id=p_id AND state='open' AND active_contract IS NULL AND expires_at>UTC_TIMESTAMP() FOR UPDATE;
 SELECT close_at,due_at,rivalry_round INTO v_close,v_due,v_round
 FROM frontier_market_auctions WHERE request_id=p_id AND stage='open' FOR UPDATE;
 IF v_close IS NULL OR v_due>UTC_TIMESTAMP() OR v_close<=UTC_TIMESTAMP() THEN
  ROLLBACK;SELECT 'unavailable' AS code,0 AS counterbids;LEAVE proc;
 END IF;
 IF v_buyer IS NULL OR v_qty<1 THEN
  UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;
  COMMIT;SELECT 'ok' AS code,0 AS counterbids;LEAVE proc;
 END IF;
 -- Never snipe in the final minute, even after a delayed scheduler pass.
 IF v_round>=2 OR TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),v_close)<60 THEN
  UPDATE frontier_market_auctions SET due_at=close_at,rivalry_round=2 WHERE request_id=p_id;
  COMMIT;SELECT 'ok' AS code,0 AS counterbids;LEAVE proc;
 END IF;
 SELECT MIN(price) INTO v_best FROM frontier_market_bids WHERE request_id=p_id;
 SET v_target=IF(v_best IS NULL,v_cap,GREATEST(0,CAST(v_best AS SIGNED)-GREATEST(1,FLOOR(v_best*0.02))));
 -- At most ONE challenger per round. Existing leaders cannot outbid
 -- themselves; a new supplier may enter if it has enough stock now.
 -- Different suppliers accept different minimum margins (5-12%).
 SELECT s.merchant,a.id,IF(v_best IS NULL,LEAST(v_cap,CEIL(s.cost_minor*1.15)),v_target)
 INTO v_seller,v_bank,v_price
 FROM frontier_market_v3_suppliers s
 JOIN frontier_stock_quantities q ON q.container_id=CONVERT(CONCAT('mkt_',s.merchant) USING ascii) COLLATE ascii_bin AND q.item_id=s.item_id
 JOIN frontier_economy_accounts a ON a.owner_type='market_merchant' AND a.owner_id=s.merchant AND a.account_type='bank' AND a.currency='USD'
 LEFT JOIN frontier_market_bids b ON b.request_id=p_id AND b.seller=s.merchant
 WHERE s.item_id=v_item AND s.merchant<>v_buyer AND q.quantity-q.reserved>=v_qty+s.reserve_qty
 AND v_target>=CEIL(s.cost_minor*(1.05+MOD(CRC32(CONCAT(p_id,s.merchant,'margin')),8)/100))
 AND (b.price IS NULL OR (b.kind='npc' AND b.price>v_best AND b.price>v_target))
 AND MOD(CRC32(CONCAT(p_id,s.merchant,'rival',v_round)),100)<IF(b.price IS NULL,LEAST(70,s.chance_pct),LEAST(90,s.chance_pct))
 ORDER BY CRC32(CONCAT(p_id,s.merchant,'rank',v_round)),s.merchant LIMIT 1;
 IF v_seller IS NOT NULL AND v_price>0 THEN
  INSERT INTO frontier_market_bids(request_id,seller,seller_bank,kind,price,submitted)
   VALUES(p_id,v_seller,v_bank,'npc',v_price,UTC_TIMESTAMP(6))
   ON DUPLICATE KEY UPDATE seller_bank=VALUES(seller_bank),submitted=VALUES(submitted),price=LEAST(price,VALUES(price));
  SET v_changed=1;
 END IF;
 UPDATE frontier_market_auctions
 SET rivalry_round=v_round+1,
 due_at=CASE WHEN v_round=0 AND TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),v_close)>=180
 THEN TIMESTAMPADD(SECOND,FLOOR(TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),v_close)/2),UTC_TIMESTAMP())
 ELSE close_at END
 WHERE request_id=p_id;
 COMMIT;SELECT 'ok' AS code,v_changed AS counterbids;
END//
DELIMITER ;
-- Give still-open auctions a chance to participate, only before any round ran.
UPDATE frontier_market_auctions
 SET due_at=TIMESTAMPADD(SECOND,FLOOR(TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),close_at)/3),UTC_TIMESTAMP())
 WHERE stage='open' AND rivalry_round=0 AND due_at=close_at
 AND TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),close_at)>=180;

-- ===== frontier_jobs/sql/001_jobs.sql =====
CREATE TABLE IF NOT EXISTS frontier_jobs_contracts (
 id CHAR(36) PRIMARY KEY,
 kind VARCHAR(16) NOT NULL,
 state VARCHAR(24) NOT NULL,
 company VARCHAR(64) NULL,
 poster VARCHAR(64) NOT NULL,
 employer VARCHAR(80) NOT NULL,
 title VARCHAR(80) NOT NULL,
 description VARCHAR(500) NOT NULL,
 town VARCHAR(32) NULL,
 template VARCHAR(32) NULL,
 item VARCHAR(48) NULL,
 quantity INT UNSIGNED NOT NULL DEFAULT 0,
 loan VARCHAR(48) NULL,
 wants_loan TINYINT NOT NULL DEFAULT 0,
 reward INT UNSIGNED NOT NULL DEFAULT 0,
 company_bank BIGINT UNSIGNED NULL,
 worker VARCHAR(64) NULL,
 worker_bank BIGINT UNSIGNED NULL,
 worker_name VARCHAR(120) NULL,
 created BIGINT UNSIGNED NOT NULL,
 expires BIGINT UNSIGNED NOT NULL,
 receipt VARCHAR(64) NULL,
 KEY jobs_public(kind,state,expires),
 KEY jobs_worker(worker,state),
 KEY jobs_company(company,state),
 KEY jobs_quota(template,created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_jobs_applications (
 posting CHAR(36) NOT NULL,
 character_id VARCHAR(64) NOT NULL,
 name VARCHAR(120) NOT NULL,
 message VARCHAR(500) NOT NULL,
 state VARCHAR(16) NOT NULL DEFAULT 'pending',
 created BIGINT UNSIGNED NOT NULL,
 PRIMARY KEY(posting,character_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ===== frontier_jobs/sql/002_employment_v2.sql =====
-- Employment V2 pilot, apply after Economy V3 / auction rivalry.
CREATE TABLE IF NOT EXISTS frontier_employment_contracts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 profession VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 position_id VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 kind ENUM('permanent','temporary') NOT NULL,
 state ENUM('hired','resigning','resigned','completed','cancelled') NOT NULL DEFAULT 'hired',
 hourly INT UNSIGNED NOT NULL, quality INT UNSIGNED NOT NULL,
 quota INT UNSIGNED NOT NULL DEFAULT 0, reward INT UNSIGNED NOT NULL DEFAULT 0,
 units INT UNSIGNED NOT NULL DEFAULT 0, work_seconds BIGINT UNSIGNED NOT NULL DEFAULT 0,
 earned BIGINT UNSIGNED NOT NULL DEFAULT 0, penalty INT UNSIGNED NOT NULL DEFAULT 0,
 created BIGINT UNSIGNED NOT NULL,
 current_key VARCHAR(140) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('hired','resigning') THEN CONCAT(worker,':',employer,':',kind) ELSE NULL END) STORED,
 UNIQUE KEY ix_employment_contract(current_key),KEY ix_employment_worker(worker,state),KEY ix_employment_vacancy(employer,position_id,state),KEY ix_employment_contract_due(state,kind,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_shifts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 bank_id BIGINT UNSIGNED NOT NULL, cash_id BIGINT UNSIGNED NOT NULL,
 state ENUM('funding','active','paying','refunding','done','cancelled') NOT NULL DEFAULT 'funding',
 budget INT UNSIGNED NOT NULL, hourly INT UNSIGNED NOT NULL, bonus INT UNSIGNED NOT NULL DEFAULT 0,
 work_seconds INT UNSIGNED NOT NULL DEFAULT 0, units INT UNSIGNED NOT NULL DEFAULT 0,
 payout INT UNSIGNED NOT NULL DEFAULT 0,
 started BIGINT UNSIGNED NOT NULL,last_action BIGINT UNSIGNED NOT NULL,
 next_attempt BIGINT UNSIGNED NOT NULL DEFAULT 0,
 active_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('funding','active','paying','refunding') THEN worker ELSE NULL END) STORED,
 UNIQUE KEY ix_employment_active(active_worker), KEY ix_employment_recovery(state,next_attempt),
 FOREIGN KEY(contract_id) REFERENCES frontier_employment_contracts(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_reputation (
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 rating INT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(worker,employer)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_harvests (
 claim_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL, bonus INT UNSIGNED NOT NULL,
 created BIGINT UNSIGNED NOT NULL,
 KEY ix_employment_supply(merchant,item_id,created),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_harvest;
DELIMITER //
CREATE PROCEDURE frontier_employment_harvest(
 IN p_claim CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_count INT UNSIGNED,IN p_bonus INT UNSIGNED,IN p_at BIGINT UNSIGNED)
proc: BEGIN
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_state VARCHAR(12);DECLARE v_prof VARCHAR(24);
 DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;DECLARE v_seconds INT;
 DECLARE v_last BIGINT;DECLARE v_added INT;DECLARE v_pay INT;DECLARE v_quota INT;DECLARE v_total INT;
 DECLARE v_qty BIGINT DEFAULT 0;DECLARE v_weight BIGINT;DECLARE v_limit BIGINT;DECLARE v_revision BIGINT;DECLARE v_grams INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_harvests WHERE claim_id=p_claim AND shift_id=p_shift AND merchant=p_merchant AND item_id=p_item AND quantity=p_count) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,c.profession,s.state,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_prof,v_state,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_total
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker FOR UPDATE;
 IF v_contract IS NULL OR v_state<>'active' OR p_count<1 OR p_count>100 OR p_bonus>100
 OR NOT EXISTS(SELECT 1 FROM frontier_gather_claims g WHERE g.id=p_claim AND g.character_id=p_worker AND g.phase=0
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.employment')) USING ascii) COLLATE ascii_bin=p_shift
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.item')) USING ascii) COLLATE ascii_bin=p_item
 AND JSON_EXTRACT(g.payload,'$.count')=p_count)
 OR NOT ((v_prof='logging' AND p_merchant='strawberry_mill' AND p_item='wood') OR
 (v_prof='mining' AND ((p_merchant='annesburg_mine' AND p_item IN ('coal','iron_ore','gather_stone')) OR
 (p_merchant='annesburg_metals' AND p_item IN ('gather_copper_ore','gather_gold_ore'))))) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_added=LEAST(300,GREATEST(0,CAST(p_at AS SIGNED)-CAST(v_last AS SIGNED)));
 SET v_pay=IF(v_kind='permanent',FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus*p_count,0);
 IF v_pay>v_budget OR (v_kind='temporary' AND v_total>=v_quota) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_revision,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=p_item AND max_stack>1;
 SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
 SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=p_item;
 IF v_revision IS NULL OR v_grams IS NULL OR v_qty+p_count>1000 OR v_weight+p_count*v_grams>v_limit THEN
  ROLLBACK;SELECT 'employer_stock_full' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,p_item,p_count)
 ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;
 INSERT INTO frontier_employment_harvests VALUES(p_claim,p_shift,p_merchant,p_item,p_count,IF(v_kind='permanent',p_bonus*p_count,0),p_at);
 UPDATE frontier_employment_shifts SET units=units+p_count,work_seconds=work_seconds+v_added,
 bonus=bonus+IF(v_kind='permanent',p_bonus*p_count,0),last_action=GREATEST(last_action,p_at) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+p_count,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/003_employment_gathering.sql =====
-- Apply after 002_employment_v2.sql. Existing data and old procedure remain intact.
DROP PROCEDURE IF EXISTS frontier_employment_harvest_v3;
DELIMITER //
CREATE PROCEDURE frontier_employment_harvest_v3(
 IN p_claim CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_count INT UNSIGNED,IN p_bonus INT UNSIGNED,IN p_at BIGINT UNSIGNED)
proc: BEGIN
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_state VARCHAR(12);DECLARE v_prof VARCHAR(24);DECLARE v_employer VARCHAR(48);
 DECLARE v_extra_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL;
 DECLARE v_extra_count INT DEFAULT 0;DECLARE v_extra_bonus INT DEFAULT 0;DECLARE v_extra_grams INT DEFAULT 0;DECLARE v_extra_qty BIGINT DEFAULT 0;
 DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;DECLARE v_seconds INT;
 DECLARE v_last BIGINT;DECLARE v_added INT;DECLARE v_pay INT;DECLARE v_quota INT;DECLARE v_total INT;
 DECLARE v_qty BIGINT DEFAULT 0;DECLARE v_weight BIGINT;DECLARE v_limit BIGINT;DECLARE v_revision BIGINT;DECLARE v_grams INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_harvests WHERE claim_id=p_claim AND shift_id=p_shift AND merchant=p_merchant AND item_id=p_item AND quantity=p_count) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,c.profession,s.state,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units,s.employer
 INTO v_contract,v_kind,v_prof,v_state,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_total,v_employer
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker FOR UPDATE;
 IF v_contract IS NULL OR v_state<>'active' OR p_count<1 OR p_count>100 OR p_bonus>100
 OR NOT EXISTS(SELECT 1 FROM frontier_gather_claims g WHERE g.id=p_claim AND g.character_id=p_worker AND g.phase=0
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.employment')) USING ascii) COLLATE ascii_bin=p_shift
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.item')) USING ascii) COLLATE ascii_bin=p_item
 AND JSON_EXTRACT(g.payload,'$.count')=p_count
 AND JSON_EXTRACT(g.payload,'$.employment_bonus')=p_bonus
 AND JSON_EXTRACT(g.payload,'$.employment_at')=p_at
 AND (g.skill=v_prof OR (v_prof='clay' AND g.skill='sand')))
 OR NOT ((v_prof='logging' AND v_employer='strawberry_mill' AND p_merchant='strawberry_mill' AND p_item='wood') OR
 (v_prof='mining' AND v_employer='annesburg_mine' AND ((p_merchant='annesburg_mine' AND p_item IN ('coal','iron_ore','gather_stone')) OR
 (p_merchant='annesburg_metals' AND p_item IN ('gather_copper_ore','gather_gold_ore')))) OR
 (v_prof='hunting' AND v_employer='strawberry_hunters' AND p_merchant=v_employer AND p_item='meat') OR
 (v_prof='fishing' AND v_employer='blackwater_fish' AND p_merchant=v_employer AND p_item='gather_fish') OR
 (v_prof='clay' AND v_employer='rhodes_quarry' AND p_merchant=v_employer AND p_item IN ('gather_clay','gather_sand')) OR
 (v_prof='prospecting' AND v_employer='annesburg_metals' AND p_merchant=v_employer AND p_item IN ('gather_gold_dust','gather_gold_flakes','gather_gold_nugget')) OR
 (v_prof='herbalism' AND v_employer='valentine_herbalworks' AND p_merchant=v_employer AND p_item='gather_herbs')) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SELECT JSON_UNQUOTE(JSON_EXTRACT(payload,'$.extra.item')),
 COALESCE(JSON_EXTRACT(payload,'$.extra.count'),0),COALESCE(JSON_EXTRACT(payload,'$.employment_extra_bonus'),0)
 INTO v_extra_item,v_extra_count,v_extra_bonus FROM frontier_gather_claims WHERE id=p_claim;
 IF (v_prof='hunting' AND (v_extra_item IS NULL OR v_extra_item<>'gather_pelt' OR v_extra_count<>1 OR v_extra_bonus<0 OR v_extra_bonus>100))
 OR (v_prof<>'hunting' AND (v_extra_item IS NOT NULL OR v_extra_count<>0 OR v_extra_bonus<>0)) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_added=LEAST(300,GREATEST(0,CAST(p_at AS SIGNED)-CAST(v_last AS SIGNED)));
 SET v_pay=IF(v_kind='permanent',FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus*p_count+v_extra_bonus*v_extra_count,0);
 IF v_pay>v_budget OR (v_kind='temporary' AND v_total>=v_quota) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_revision,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=p_item AND max_stack>1;
 SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
 SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=p_item;
 IF v_extra_item IS NOT NULL THEN
  SELECT grams INTO v_extra_grams FROM frontier_inventory_items WHERE id=v_extra_item AND max_stack>1;
  SELECT COALESCE(SUM(quantity),0) INTO v_extra_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=v_extra_item;
  IF v_extra_grams IS NULL OR v_extra_grams<1 OR v_extra_qty+v_extra_count>1000 THEN
   ROLLBACK;SELECT 'employer_stock_full' AS code;LEAVE proc;
  END IF;
 END IF;
 IF v_revision IS NULL OR v_grams IS NULL OR v_qty+p_count>1000 OR v_weight+p_count*v_grams+v_extra_count*v_extra_grams>v_limit THEN
  ROLLBACK;SELECT 'employer_stock_full' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,p_item,p_count)
 ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 IF v_extra_item IS NOT NULL THEN
  INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,v_extra_item,v_extra_count)
  ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
  INSERT INTO frontier_employment_harvests VALUES(CONCAT(p_claim,':p'),p_shift,p_merchant,v_extra_item,v_extra_count,IF(v_kind='permanent',v_extra_bonus*v_extra_count,0),p_at);
 END IF;
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;
 INSERT INTO frontier_employment_harvests VALUES(p_claim,p_shift,p_merchant,p_item,p_count,IF(v_kind='permanent',p_bonus*p_count,0),p_at);
 UPDATE frontier_employment_shifts SET units=units+p_count+v_extra_count,work_seconds=work_seconds+v_added,
 bonus=bonus+IF(v_kind='permanent',p_bonus*p_count+v_extra_bonus*v_extra_count,0),last_action=GREATEST(last_action,p_at) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+p_count+v_extra_count,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/004_industrial_employment.sql =====
-- Apply after employment 003. Atomic company-stock conversion and wage credit.
CREATE TABLE IF NOT EXISTS frontier_employment_industry_xp(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 skill VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 applied TINYINT NOT NULL DEFAULT 0,
 KEY ix_industry_xp(applied,id),
 FOREIGN KEY(id) REFERENCES frontier_employment_harvests(claim_id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_industry_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_industry_finish(
 IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_skill VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_inputs TEXT,
 IN p_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_count INT UNSIGNED,IN p_bonus INT UNSIGNED)
proc: BEGIN
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;
 DECLARE v_seconds INT;DECLARE v_last BIGINT;DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_now BIGINT;DECLARE v_added INT;DECLARE v_rev BIGINT;DECLARE v_limit BIGINT;DECLARE v_weight BIGINT;
 DECLARE v_grams INT;DECLARE v_qty BIGINT;
 DECLARE v_keys TEXT;DECLARE v_i INT DEFAULT 0;DECLARE v_n INT;
 DECLARE v_input VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_count INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_harvests h JOIN frontier_employment_industry_xp x ON x.id=h.claim_id WHERE h.claim_id=p_id AND h.shift_id=p_shift AND x.worker=p_worker AND h.merchant=p_merchant AND h.item_id=p_item AND h.quantity=p_count) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_units
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker AND s.state='active' AND s.employer=CONCAT('ind_',p_merchant) AND c.employer=s.employer AND c.profession=p_skill FOR UPDATE;
 IF v_contract IS NULL OR p_bonus>40 OR COALESCE(JSON_VALID(p_inputs),0)<>1 THEN ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;END IF;
 IF JSON_TYPE(p_inputs)<>'OBJECT' OR NOT COALESCE(((p_merchant='strawberry_sawmill' AND p_skill='carpentry' AND p_item='wooden_planks' AND p_count=3 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.wood')=2)
 OR (p_merchant='strawberry_carpenter' AND p_skill='carpentry' AND p_item='prod_handle' AND p_count=2 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.wooden_planks')=1)
 OR (p_merchant='saint_denis_foundry' AND p_skill='metallurgy' AND p_item='iron_ingot' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.iron_ore')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='saint_denis_nailworks' AND p_skill='blacksmithing' AND p_item='prod_nails' AND p_count=8 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.iron_ingot')=1)
 OR (p_merchant='valentine_baker' AND p_skill='cooking' AND p_item='bread' AND p_count=3 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.flour')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='rhodes_mill' AND p_skill='milling' AND p_item='flour' AND p_count=2 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.farm_wheat')=3)
 OR (p_merchant='valentine_tannery' AND p_skill='leatherworking' AND p_item='prod_leather' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.farm_hide')=1 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='rhodes_leatherworks' AND p_skill='leatherworking' AND p_item='prod_leather_strap' AND p_count=3 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.prod_leather')=1)
 OR (p_merchant='saint_denis_glassworks' AND p_skill='glassmaking' AND p_item='prod_glass' AND p_count=2 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_sand')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='rhodes_brickworks' AND p_skill='ceramics' AND p_item='prod_brick' AND p_count=2 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_clay')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='rhodes_potteryworks' AND p_skill='ceramics' AND p_item='prod_raw_pottery' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_clay')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='valentine_herbalworks' AND p_skill='medicine' AND p_item='prod_herbal_extract' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_herbs')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='saint_denis_apothecary' AND p_skill='medicine' AND p_item='tonic' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.prod_herbal_extract')=1 AND JSON_EXTRACT(p_inputs,'$.prod_bottle')=1)),0) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_now=UNIX_TIMESTAMP();SET v_added=LEAST(300,GREATEST(0,CAST(v_now AS SIGNED)-CAST(v_last AS SIGNED)));
 IF (v_kind='temporary' AND (v_units>=v_quota OR p_bonus<>0)) OR (v_kind='permanent' AND FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus>v_budget) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_rev,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 IF v_rev IS NULL THEN ROLLBACK;SELECT 'stock_unavailable' AS code;LEAVE proc;END IF;
 SET v_keys=JSON_KEYS(p_inputs);SET v_n=JSON_LENGTH(v_keys);
 IF v_n<1 OR v_n>8 THEN ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;END IF;
 WHILE v_i<v_n DO
  SET v_input=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(p_inputs,CONCAT('$."',v_input,'"'));
  IF v_input NOT REGEXP '^[a-z0-9_]+$' OR v_input=p_item OR v_count IS NULL OR v_count<1 OR v_count>100 THEN
   ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;
  END IF;
  SET v_grams=NULL;SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_input AND max_stack>1;
  IF v_grams IS NULL THEN ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;END IF;
  UPDATE frontier_stock_quantities SET quantity=quantity-v_count WHERE container_id=v_box AND item_id=v_input AND quantity-reserved>=v_count;
  IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'insufficient_stock' AS code;LEAVE proc;END IF;
  SET v_i=v_i+1;
 END WHILE;
 SET v_grams=NULL;SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=p_item AND max_stack>1;
 SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
 SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=p_item;
 IF v_grams IS NULL OR v_qty+p_count>1000 OR v_weight+p_count*v_grams>v_limit THEN
  ROLLBACK;SELECT 'stock_full' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,p_item,p_count) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;
 INSERT INTO frontier_employment_harvests VALUES(p_id,p_shift,p_merchant,p_item,p_count,p_bonus,v_now);
 INSERT INTO frontier_employment_industry_xp(id,worker,skill) VALUES(p_id,p_worker,p_skill);
 UPDATE frontier_employment_shifts SET units=units+p_count,work_seconds=work_seconds+v_added,bonus=bonus+p_bonus,last_action=GREATEST(last_action,v_now) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+p_count,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/005_agricultural_employment.sql =====
-- Apply after 004. Only 13 aggregate lanes per farm.
CREATE TABLE IF NOT EXISTS frontier_employment_farm_lanes(
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 crop VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 phase VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 ready_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 revision BIGINT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(merchant,lane)
) ENGINE=InnoDB;
INSERT IGNORE INTO frontier_employment_farm_lanes(merchant,lane,crop,phase,ready_at) VALUES
('emerald_ranch_farm','field1','wheat','harvest',0),
('emerald_ranch_farm','field2','corn','water',0),
('emerald_ranch_farm','field3','potato','plant',0),
('emerald_ranch_farm','field4','wheat','fertilize',0),
('emerald_ranch_farm','field5','corn','harvest',0),
('emerald_ranch_farm','field6','potato','plant',0),
('emerald_ranch_farm','feed','','feed',0),
('emerald_ranch_farm','drink','','drink',0),
('emerald_ranch_farm','eggs','','eggs',0),
('emerald_ranch_farm','milk','','milk',0),
('emerald_ranch_farm','manure','','manure',0),
('emerald_ranch_farm','wool','','wool',0),
('emerald_ranch_farm','slaughter','','slaughter',0),
('rhodes_fields','field1','cotton','harvest',0),
('rhodes_fields','field2','tobacco','water',0),
('rhodes_fields','field3','broccoli','plant',0),
('rhodes_fields','field4','cotton','fertilize',0),
('rhodes_fields','field5','tobacco','harvest',0),
('rhodes_fields','field6','broccoli','plant',0),
('rhodes_fields','feed','','feed',0),
('rhodes_fields','drink','','drink',0),
('rhodes_fields','eggs','','eggs',0),
('rhodes_fields','milk','','milk',0),
('rhodes_fields','manure','','manure',0),
('rhodes_fields','wool','','wool',0),
('rhodes_fields','slaughter','','slaughter',0);
CREATE TABLE IF NOT EXISTS frontier_employment_farm_receipts(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 revision BIGINT UNSIGNED NOT NULL,
 bonus INT UNSIGNED NOT NULL,
 xp_applied TINYINT NOT NULL DEFAULT 0,
 created BIGINT UNSIGNED NOT NULL,
 KEY ix_farm_xp(xp_applied,id),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_farm_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_farm_finish(
 IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_revision BIGINT UNSIGNED,IN p_bonus INT UNSIGNED,IN p_seconds INT UNSIGNED)
proc: BEGIN
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_phase VARCHAR(24);DECLARE v_crop VARCHAR(24);DECLARE v_next VARCHAR(24);
 DECLARE v_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL;
 DECLARE v_input VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL;
 DECLARE v_count INT DEFAULT 0;DECLARE v_input_count INT DEFAULT 0;DECLARE v_wait INT;
 DECLARE v_kind VARCHAR(12);DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;
 DECLARE v_seconds INT;DECLARE v_last BIGINT;DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_now BIGINT;DECLARE v_added INT;DECLARE v_rev BIGINT;DECLARE v_limit BIGINT;DECLARE v_weight BIGINT;
 DECLARE v_grams INT;DECLARE v_qty BIGINT;DECLARE v_ready BIGINT;DECLARE v_lane_rev BIGINT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_farm_receipts WHERE id=p_id AND shift_id=p_shift AND worker=p_worker AND merchant=p_merchant AND lane=p_lane AND revision=p_revision AND bonus=p_bonus) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_units
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker AND s.state='active' AND s.employer=p_merchant AND c.employer=s.employer AND c.profession='farming' FOR UPDATE;
 IF v_contract IS NULL OR p_merchant NOT IN ('emerald_ranch_farm','rhodes_fields') OR p_bonus>30 OR p_seconds<1 OR p_seconds>30 THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_now=UNIX_TIMESTAMP();SET v_added=LEAST(p_seconds,GREATEST(0,CAST(v_now AS SIGNED)-CAST(v_last AS SIGNED)));
 IF (v_kind='temporary' AND (v_units>=v_quota OR p_bonus<>0)) OR (v_kind='permanent' AND FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus>v_budget) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SELECT phase,crop,ready_at,revision INTO v_phase,v_crop,v_ready,v_lane_rev FROM frontier_employment_farm_lanes WHERE merchant=p_merchant AND lane=p_lane FOR UPDATE;
 IF v_phase IS NULL OR v_ready>v_now OR v_lane_rev<>p_revision THEN ROLLBACK;SELECT 'task_changed' AS code;LEAVE proc;END IF;
 SET v_next=v_phase;
 CASE v_phase
 WHEN 'plant' THEN SET v_next='water',v_wait=8,v_input=CONCAT('farm_seed_',v_crop),v_input_count=2;
 WHEN 'water' THEN SET v_next='fertilize',v_wait=8,v_input='farm_water',v_input_count=2;
 WHEN 'fertilize' THEN SET v_next='harvest',v_wait=120,v_input='farm_fertilizer',v_input_count=1;
 WHEN 'harvest' THEN SET v_next='plant',v_wait=8,v_item=CONCAT('farm_',v_crop),v_count=8;
 WHEN 'feed' THEN SET v_wait=95,v_input='farm_hay',v_input_count=3;
 WHEN 'drink' THEN SET v_wait=110,v_input='farm_water',v_input_count=3;
 WHEN 'eggs' THEN SET v_wait=105,v_item='farm_egg',v_count=6;
 WHEN 'milk' THEN SET v_wait=120,v_item='farm_milk',v_count=5;
 WHEN 'manure' THEN SET v_wait=100,v_item='farm_manure',v_count=6;
 WHEN 'wool' THEN SET v_wait=150,v_item='farm_wool',v_count=4;
 WHEN 'slaughter' THEN SET v_wait=180,v_item='farm_meat',v_count=5;
 ELSE ROLLBACK;SELECT 'invalid_task' AS code;LEAVE proc;
 END CASE;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_rev,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 IF v_rev IS NULL THEN ROLLBACK;SELECT 'stock_unavailable' AS code;LEAVE proc;END IF;
 -- Missing operational supplies are provided internally and immediately consumed.
 IF v_input IS NOT NULL THEN
  UPDATE frontier_stock_quantities SET quantity=quantity-LEAST(v_input_count,quantity-reserved) WHERE container_id=v_box AND item_id=v_input AND quantity>reserved;
 END IF;
 IF v_item IS NOT NULL THEN
  SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_item AND max_stack>1;
  SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
  SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=v_item;
  IF v_grams IS NULL OR v_qty+v_count>240 OR v_weight+v_count*v_grams>v_limit THEN
   ROLLBACK;SELECT 'stock_full' AS code;LEAVE proc;
  END IF;
  INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,v_item,v_count) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
  INSERT INTO frontier_employment_harvests VALUES(p_id,p_shift,p_merchant,v_item,v_count,p_bonus,v_now);
 END IF;
 IF v_item IS NOT NULL OR v_input IS NOT NULL THEN UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;END IF;
 UPDATE frontier_employment_farm_lanes SET phase=v_next,ready_at=v_now+v_wait,revision=revision+1 WHERE merchant=p_merchant AND lane=p_lane;
 INSERT INTO frontier_employment_farm_receipts(id,shift_id,worker,merchant,lane,revision,bonus,created) VALUES(p_id,p_shift,p_worker,p_merchant,p_lane,p_revision,p_bonus,v_now);
 UPDATE frontier_employment_shifts SET units=units+1,work_seconds=work_seconds+v_added,bonus=bonus+p_bonus,last_action=GREATEST(last_action,v_now) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+1,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/006_logistics_employment.sql =====
-- Apply after 005 and the existing freight/market migrations.
ALTER TABLE fl_wagons MODIFY owner_type ENUM('character','company','employment') NOT NULL;
ALTER TABLE fl_contracts MODIFY carrier_type ENUM('character','company','employment') NULL;
ALTER TABLE fl_contracts ADD COLUMN IF NOT EXISTS employment_started BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS employment_picked BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS employment_delivered BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD INDEX IF NOT EXISTS ix_fleet_carrier (carrier_type,carrier_id,state);
CREATE TABLE IF NOT EXISTS fl_employment_leases(
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 returned_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
 courier_phase ENUM('none','pickup','transit','settling') NOT NULL DEFAULT 'none',
 courier_started BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_picked BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_delivered BIGINT UNSIGNED NOT NULL DEFAULT 0,
 active_wagon CHAR(32) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS (CASE WHEN returned_at=0 THEN RTRIM(wagon_id) ELSE NULL END) STORED,
 UNIQUE KEY ix_fleet_active_wagon(active_wagon),KEY ix_fleet_wagon_history(wagon_id,returned_at),
 KEY ix_fleet_open(returned_at,shift_id),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_employment_credits(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 kind ENUM('freight','courier') NOT NULL,
 seconds INT UNSIGNED NOT NULL,bonus INT UNSIGNED NOT NULL,
 created BIGINT UNSIGNED NOT NULL,
 xp_applied TINYINT NOT NULL DEFAULT 0,
 KEY ix_fleet_xp(xp_applied,created),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_transport_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_transport_finish(IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,IN p_kind VARCHAR(12))
proc:BEGIN
 DECLARE v_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_wagon CHAR(32) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_hourly INT;DECLARE v_budget INT;DECLARE v_bonus INT;DECLARE v_seconds INT;
 DECLARE v_started BIGINT;DECLARE v_picked BIGINT;DECLARE v_delivered BIGINT;
 DECLARE v_reward INT DEFAULT 25;DECLARE v_add INT;DECLARE v_pay INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM fl_employment_credits WHERE id=p_id AND shift_id=p_shift AND kind=p_kind) THEN COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 SELECT s.worker,l.wagon_id,s.contract_id,c.kind,c.quota,c.units,s.hourly,s.budget,s.bonus,s.work_seconds
 INTO v_worker,v_wagon,v_contract,v_kind,v_quota,v_units,v_hourly,v_budget,v_bonus,v_seconds
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 JOIN fl_employment_leases l ON l.shift_id=s.id AND l.worker=s.worker AND l.employer=s.employer
 WHERE s.id=p_shift AND s.state='active' AND c.profession='transportation' AND l.returned_at=0 FOR UPDATE;
 IF v_worker IS NULL THEN ROLLBACK;SELECT 'shift_unavailable' AS code;LEAVE proc;END IF;
 IF p_kind='freight' THEN
  SELECT employment_started,employment_picked,employment_delivered,LEAST(100,GREATEST(25,FLOOR(reward*.15))) INTO v_started,v_picked,v_delivered,v_reward
  FROM fl_contracts WHERE id=p_id AND carrier_type='employment' AND carrier_id=p_shift AND carrier_actor=v_worker AND wagon_id=v_wagon AND customer_type='market' AND state='xp' FOR UPDATE;
 ELSEIF p_kind='courier' THEN
  SELECT courier_started,courier_picked,courier_delivered INTO v_started,v_picked,v_delivered FROM fl_employment_leases WHERE shift_id=p_shift AND courier_id=p_id AND courier_phase='settling' FOR UPDATE;
 END IF;
 IF v_started IS NULL OR v_started=0 OR v_picked<v_started OR v_delivered<=v_picked OR v_delivered>UNIX_TIMESTAMP() THEN ROLLBACK;SELECT 'invalid_delivery' AS code;LEAVE proc;END IF;
 SET v_add=LEAST(1800,v_delivered-v_started);
 IF v_kind='temporary' THEN SET v_pay=0;
 ELSE
  SET v_pay=LEAST(v_reward,GREATEST(0,v_budget-v_bonus-FLOOR(v_seconds*v_hourly/3600)));
  IF v_hourly>0 THEN SET v_add=LEAST(v_add,GREATEST(0,FLOOR((v_budget-v_bonus-v_pay)*3600/v_hourly)-v_seconds));END IF;
 END IF;
 INSERT INTO fl_employment_credits(id,shift_id,worker,kind,seconds,bonus,created,xp_applied) VALUES(p_id,p_shift,v_worker,p_kind,v_add,v_pay,UNIX_TIMESTAMP(),IF(p_kind='freight',1,0));
 UPDATE frontier_employment_shifts SET units=units+1,work_seconds=work_seconds+v_add,bonus=bonus+v_pay,last_action=GREATEST(last_action,v_delivered) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+1,work_seconds=work_seconds+v_add WHERE id=v_contract;
 IF p_kind='freight' THEN UPDATE fl_contracts SET state='complete' WHERE id=p_id AND state='xp';
 ELSE UPDATE fl_employment_leases SET courier_phase='none',courier_id=NULL WHERE shift_id=p_shift AND courier_id=p_id;END IF;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/007_recovery_index.sql =====
-- Frontier Performance V2: additive recovery index; no destructive DDL.
CREATE INDEX IF NOT EXISTS jobs_recovery_due ON frontier_jobs_contracts(state,created,id);

-- ===== frontier_logistics/sql/migrations/004_transport_v2.sql =====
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

-- ===== frontier_horses/sql/002_showroom.sql =====
-- Apply after 001_horses.sql and Logistics 004_transport_v2.sql.
CREATE TABLE IF NOT EXISTS frontier_horse_stock (
 id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 stable VARCHAR(32) NOT NULL, data LONGTEXT NOT NULL CHECK(JSON_VALID(data)),
 state VARCHAR(16) NOT NULL DEFAULT 'open', order_id CHAR(36) NULL,
 created BIGINT UNSIGNED NOT NULL, KEY stock_site(stable,state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_horse_stock_clock (
 stable VARCHAR(32) PRIMARY KEY, next_rotation BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;

-- ===== frontier_skills/sql/001_skills.sql =====
CREATE TABLE IF NOT EXISTS frontier_skill_events (
 operation VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 skill VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 xp INT UNSIGNED NOT NULL,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 INDEX ix_skill_character(character_id,skill)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ===== frontier_gathering/sql/001_gathering.sql =====
CREATE TABLE IF NOT EXISTS frontier_gather_nodes(
 id VARCHAR(90) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 action VARCHAR(24) NOT NULL, model BIGINT NOT NULL DEFAULT 0,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 remaining INT NOT NULL,next_at BIGINT NOT NULL DEFAULT 0,
 INDEX ix_gather_respawn(next_at)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_gather_survey(
 id VARCHAR(90) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 action VARCHAR(24) NOT NULL,model BIGINT NOT NULL DEFAULT 0,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_gather_claims(
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 skill VARCHAR(24) NOT NULL,payload TEXT NOT NULL,phase TINYINT NOT NULL DEFAULT 0,
 created BIGINT NOT NULL,INDEX ix_gather_pending(character_id,phase)
) ENGINE=InnoDB;

-- ===== frontier_needs/sql/migrations/001_needs.sql =====
CREATE TABLE IF NOT EXISTS frontier_needs_state (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 hunger SMALLINT UNSIGNED NOT NULL DEFAULT 1000,
 thirst SMALLINT UNSIGNED NOT NULL DEFAULT 1000,
 energy SMALLINT UNSIGNED NOT NULL DEFAULT 1000,
 updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 CHECK (hunger<=1000 AND thirst<=1000 AND energy<=1000)
) ENGINE=InnoDB;

-- A pre-commit outbox. Effects are eligible only after the matching
-- inventory receipt exists and is completed. Never trust a client event.
CREATE TABLE IF NOT EXISTS frontier_needs_consumptions (
 request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item VARCHAR(48) NOT NULL,
 actor VARCHAR(100) NOT NULL,
 fingerprint TEXT NOT NULL,
 hunger SMALLINT UNSIGNED NOT NULL,
 thirst SMALLINT UNSIGNED NOT NULL,
 energy SMALLINT UNSIGNED NOT NULL,
 applied BOOLEAN NOT NULL DEFAULT FALSE,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 KEY idx_needs_pending (applied,created_at)
) ENGINE=InnoDB;

-- ===== frontier_needs/sql/migrations/002_stamina.sql =====
-- Apply after 001_needs.sql (MariaDB). Existing needs remain unchanged.
ALTER TABLE frontier_needs_state ADD COLUMN IF NOT EXISTS stamina SMALLINT UNSIGNED NOT NULL DEFAULT 1000;

-- ===== frontier_needs/sql/migrations/003_labour.sql =====
CREATE TABLE IF NOT EXISTS frontier_needs_labour (
 request_key VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 cost SMALLINT UNSIGNED NOT NULL, applied BOOLEAN NOT NULL DEFAULT FALSE,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ===== frontier_medical/sql/migrations/001_medical.sql =====
CREATE TABLE IF NOT EXISTS frontier_medical_state (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 state MEDIUMTEXT NOT NULL, revision BIGINT UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_medical_treatments (
 request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 patient VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 life INT UNSIGNED NOT NULL, item VARCHAR(48) NOT NULL, region VARCHAR(24) NOT NULL,
 actor VARCHAR(100) NOT NULL, fingerprint TEXT NOT NULL,
 applied BOOLEAN NOT NULL DEFAULT FALSE,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 KEY idx_med_pending(applied,created_at)
) ENGINE=InnoDB;

-- ===== frontier_medical/sql/migrations/002_professional.sql =====
CREATE TABLE IF NOT EXISTS frontier_medical_operations (
 request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 patient VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 life INT UNSIGNED NOT NULL,
 doctor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 region VARCHAR(24) NOT NULL,
 procedure_id VARCHAR(24) NOT NULL,
 fingerprint TEXT NOT NULL,
 outcome VARCHAR(16) NOT NULL DEFAULT 'pending',
 expires_at BIGINT UNSIGNED NOT NULL,
 applied BOOLEAN NOT NULL DEFAULT FALSE,
 xp_due BOOLEAN NOT NULL DEFAULT FALSE,
 xp_awarded BOOLEAN NOT NULL DEFAULT FALSE,
 testing BOOLEAN NOT NULL DEFAULT FALSE,
 KEY idx_med_operations_pending(applied,expires_at),
 KEY idx_med_operations_patient(patient,applied),
 KEY idx_med_operations_xp(xp_due,xp_awarded)
) ENGINE=InnoDB;

-- ===== frontier_medical/sql/migrations/003_hospital.sql =====
-- Run after economy 007 and medical 001/002. Durable department supply and billing records.
CREATE TABLE IF NOT EXISTS frontier_medical_supply_orders (
 id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 doctor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 doctor_name VARCHAR(193) NOT NULL, hospital VARCHAR(24) NOT NULL,
 items_json TEXT NOT NULL, amount_minor INT UNSIGNED NOT NULL,
 funding_hour BIGINT UNSIGNED NOT NULL, created_at BIGINT UNSIGNED NOT NULL,
 status VARCHAR(16) NOT NULL DEFAULT 'pending', debit_receipt VARCHAR(32) NULL,
 KEY ix_med_supply_doctor(doctor,funding_hour),KEY ix_med_supply_state(status)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_medical_invoices (
 id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
 patient VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, patient_name VARCHAR(193) NOT NULL,
 doctor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, doctor_name VARCHAR(193) NOT NULL,
 hospital VARCHAR(24) NOT NULL, amount_minor BIGINT UNSIGNED NOT NULL DEFAULT 0,
 status VARCHAR(16) NOT NULL, created_at BIGINT UNSIGNED NOT NULL, due_at BIGINT UNSIGNED NOT NULL,
 paid_at BIGINT UNSIGNED NULL,payer_account BIGINT UNSIGNED NULL, payment_receipt VARCHAR(32) NULL,
 previous_status VARCHAR(16) NULL, resolved_by VARCHAR(64) NULL, resolved_at BIGINT UNSIGNED NULL,
 reported_by VARCHAR(64) NULL,reported_at BIGINT UNSIGNED NULL,
 KEY ix_med_invoice_patient(patient,status), KEY ix_med_invoice_doctor(doctor,status), KEY ix_med_invoice_status(status)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_medical_charges (
 request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 patient VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, patient_name VARCHAR(193) NOT NULL,
 doctor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, doctor_name VARCHAR(193) NOT NULL,
 life INT UNSIGNED NOT NULL, hospital VARCHAR(24) NOT NULL, region VARCHAR(24) NOT NULL,
 treatment VARCHAR(48) NOT NULL, label VARCHAR(96) NOT NULL, price_minor INT UNSIGNED NOT NULL,
 created_at BIGINT UNSIGNED NOT NULL, eligible BOOLEAN NOT NULL DEFAULT FALSE,
 invoice_id BIGINT UNSIGNED NULL,
 KEY ix_med_charge_patient(patient,doctor,life,eligible,invoice_id),
 CONSTRAINT fk_med_charge_invoice FOREIGN KEY(invoice_id) REFERENCES frontier_medical_invoices(id)
) ENGINE=InnoDB;
-- Transaction: claim all unbilled successful treatment lines for one doctor/patient/life.
DROP PROCEDURE IF EXISTS frontier_medical_issue_invoice_v1;
DELIMITER $$
CREATE PROCEDURE frontier_medical_issue_invoice_v1(
 IN p_patient VARCHAR(64), IN p_doctor VARCHAR(64), IN p_life INT UNSIGNED,
 IN p_status VARCHAR(16), IN p_now BIGINT UNSIGNED, IN p_due BIGINT UNSIGNED
)
proc: BEGIN
 DECLARE v_id BIGINT UNSIGNED;
 DECLARE v_total BIGINT UNSIGNED DEFAULT 0;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 IF p_status NOT IN ('pending','waived') THEN SELECT 'invalid_status' AS code; LEAVE proc; END IF;
 START TRANSACTION;
 INSERT INTO frontier_medical_invoices(patient,patient_name,doctor,doctor_name,hospital,status,created_at,due_at)
 SELECT patient,patient_name,doctor,doctor_name,hospital,p_status,p_now,p_due
 FROM frontier_medical_charges WHERE patient=p_patient AND doctor=p_doctor AND life=p_life AND eligible=TRUE AND invoice_id IS NULL
 ORDER BY created_at,request_key LIMIT 1;
 IF ROW_COUNT()<>1 THEN ROLLBACK; SELECT 'no_charges' AS code; LEAVE proc; END IF;
 SET v_id=LAST_INSERT_ID();
 UPDATE frontier_medical_charges SET invoice_id=v_id
 WHERE patient=p_patient AND doctor=p_doctor AND life=p_life AND eligible=TRUE AND invoice_id IS NULL;
 SELECT COALESCE(SUM(price_minor),0) INTO v_total FROM frontier_medical_charges WHERE invoice_id=v_id;
 IF v_total=0 THEN ROLLBACK; SELECT 'no_charges' AS code; LEAVE proc; END IF;
 UPDATE frontier_medical_invoices SET amount_minor=v_total,
 resolved_by=IF(p_status='waived',p_doctor,NULL),resolved_at=IF(p_status='waived',p_now,NULL)
 WHERE id=v_id;
 COMMIT;
 SELECT 'ok' AS code,CAST(v_id AS CHAR) AS invoice_id,v_total AS amount_minor;
END$$
DELIMITER ;

-- ===== frontier_sheriff/sql/001_sheriff.sql =====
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


-- ===== frontier_sheriff/sql/002_duty_loadouts.sql =====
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

-- ===== frontier_outlaw/sql/001_outlaw.sql =====
CREATE TABLE IF NOT EXISTS fo_gangs (
 id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 name VARCHAR(64) NOT NULL UNIQUE, kind VARCHAR(8) NOT NULL, specialty VARCHAR(24) NOT NULL,
 leader VARCHAR(64) NOT NULL DEFAULT '', fame INT UNSIGNED NOT NULL DEFAULT 0,
 treasury INT UNSIGNED NOT NULL DEFAULT 0, home VARCHAR(24) NOT NULL DEFAULT '', created BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_members (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 name VARCHAR(193) NOT NULL, rank_no TINYINT UNSIGNED NOT NULL, joined BIGINT UNSIGNED NOT NULL,
 KEY fo_member_gang(gang_id,rank_no)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_invites (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, inviter VARCHAR(64) NOT NULL, expires BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_influence (
 town VARCHAR(24) NOT NULL, gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, points INT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(town,gang_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_towns (
 id VARCHAR(24) PRIMARY KEY, reserve INT UNSIGNED NOT NULL, heat INT UNSIGNED NOT NULL DEFAULT 0,
 protection VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '', next_protection BIGINT UNSIGNED NOT NULL DEFAULT 0,
 next_robbery BIGINT UNSIGNED NOT NULL DEFAULT 0, last_robber VARCHAR(32) NOT NULL DEFAULT ''
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_relations (
 gang_a VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, gang_b VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 feud INT UNSIGNED NOT NULL DEFAULT 0, pact_until BIGINT UNSIGNED NOT NULL DEFAULT 0, updated BIGINT UNSIGNED NOT NULL,
 PRIMARY KEY(gang_a,gang_b)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_nemeses (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 name VARCHAR(100) NOT NULL, trait VARCHAR(24) NOT NULL, rank_no INT UNSIGNED NOT NULL, combat INT UNSIGNED NOT NULL,
 leadership INT UNSIGNED NOT NULL, loyalty INT UNSIGNED NOT NULL, ambition INT UNSIGNED NOT NULL,
 grudge INT UNSIGNED NOT NULL DEFAULT 0, rival VARCHAR(32) NOT NULL DEFAULT '', state VARCHAR(16) NOT NULL DEFAULT 'active',
 encounters INT UNSIGNED NOT NULL DEFAULT 0, created BIGINT UNSIGNED NOT NULL, KEY fo_nemesis_gang(gang_id,state,rank_no)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_history (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, gang_id VARCHAR(32) NOT NULL DEFAULT '', town VARCHAR(24) NOT NULL DEFAULT '',
 npc_id VARCHAR(32) NOT NULL DEFAULT '', kind VARCHAR(24) NOT NULL, detail VARCHAR(255) NOT NULL, created BIGINT UNSIGNED NOT NULL,
 KEY fo_history_gang(gang_id,id), KEY fo_history_npc(npc_id,id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_market (
 town VARCHAR(24) NOT NULL, item VARCHAR(48) NOT NULL, stock INT UNSIGNED NOT NULL, demand INT UNSIGNED NOT NULL,
 PRIMARY KEY(town,item)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_orders (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 active_actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL UNIQUE, gang_id VARCHAR(32) NOT NULL DEFAULT '',
 town VARCHAR(24) NOT NULL, kind VARCHAR(24) NOT NULL, state VARCHAR(16) NOT NULL, changes LONGTEXT NOT NULL CHECK(JSON_VALID(changes)),
 cash_account BIGINT UNSIGNED NOT NULL DEFAULT 0, cash_delta INT NOT NULL DEFAULT 0, item VARCHAR(48) NOT NULL DEFAULT '',
 quantity INT UNSIGNED NOT NULL DEFAULT 0, fame INT UNSIGNED NOT NULL DEFAULT 0, skill VARCHAR(24) NOT NULL DEFAULT '',
 xp INT UNSIGNED NOT NULL DEFAULT 0, available_at BIGINT UNSIGNED NOT NULL, created BIGINT UNSIGNED NOT NULL,
 receipt VARCHAR(64) NOT NULL DEFAULT '', target VARCHAR(32) NOT NULL DEFAULT '', KEY fo_order_state(state,created), KEY fo_order_actor(actor,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_contracts (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, gang_id VARCHAR(32) NOT NULL, origin VARCHAR(24) NOT NULL, destination VARCHAR(24) NOT NULL,
 item VARCHAR(48) NOT NULL, quantity INT UNSIGNED NOT NULL, reward INT UNSIGNED NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'open',
 actor VARCHAR(64) NOT NULL DEFAULT '', expires BIGINT UNSIGNED NOT NULL, created BIGINT UNSIGNED NOT NULL, KEY fo_contract_state(state,expires)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_challenges (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, challenger VARCHAR(32) NOT NULL, rival VARCHAR(32) NOT NULL,
 town VARCHAR(24) NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'pending', expires BIGINT UNSIGNED NOT NULL, created BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_bounties (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, issuer VARCHAR(32) NOT NULL, target VARCHAR(32) NOT NULL,
 amount INT UNSIGNED NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'open', created BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_clock (id TINYINT PRIMARY KEY,last_tick BIGINT UNSIGNED NOT NULL);
INSERT IGNORE INTO fo_clock VALUES(1,0);

CREATE TABLE IF NOT EXISTS fo_shop_cash (site VARCHAR(48) PRIMARY KEY, reserve INT UNSIGNED NOT NULL, next_robbery BIGINT UNSIGNED NOT NULL DEFAULT 0) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS fo_event_robberies (event_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,site VARCHAR(48) NOT NULL,amount INT UNSIGNED NOT NULL,applied TINYINT NOT NULL DEFAULT 0) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_event_outcomes (event_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,town VARCHAR(24) NOT NULL,gain INT UNSIGNED NOT NULL,applied TINYINT NOT NULL DEFAULT 0) ENGINE=InnoDB;

-- ===== frontier_bank/sql/001_bank.sql =====
CREATE TABLE IF NOT EXISTS fbank_payments (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 owner_type VARCHAR(16) NOT NULL, owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 kind VARCHAR(16) NOT NULL, debit_id BIGINT UNSIGNED NOT NULL DEFAULT 0, credit_id BIGINT UNSIGNED NOT NULL DEFAULT 0,
 amount BIGINT UNSIGNED NOT NULL, reference_id VARCHAR(64) NOT NULL DEFAULT '', reason VARCHAR(255) NOT NULL,
 state VARCHAR(16) NOT NULL DEFAULT 'pending', receipt VARCHAR(64) NOT NULL DEFAULT '', created BIGINT UNSIGNED NOT NULL,
 KEY fbank_pending(state,created), KEY fbank_actor(actor,state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fbank_loans (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 owner_type VARCHAR(16) NOT NULL, owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 account_id BIGINT UNSIGNED NOT NULL, active_account BIGINT UNSIGNED NULL UNIQUE,
 applicant VARCHAR(64) NOT NULL, applicant_name VARCHAR(193) NOT NULL, branch VARCHAR(24) NOT NULL,
 principal INT UNSIGNED NOT NULL,total INT UNSIGNED NOT NULL,paid INT UNSIGNED NOT NULL DEFAULT 0,
 days INT UNSIGNED NOT NULL,installment INT UNSIGNED NOT NULL,rate INT UNSIGNED NOT NULL,
 state VARCHAR(16) NOT NULL, reviewer VARCHAR(64) NOT NULL DEFAULT '', reason VARCHAR(255) NOT NULL,
 created BIGINT UNSIGNED NOT NULL,started BIGINT UNSIGNED NOT NULL DEFAULT 0,late BOOLEAN NOT NULL DEFAULT FALSE,
 payment_id CHAR(32) NULL, KEY fbank_loan_owner(owner_type,owner_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fbank_boxes (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 branch VARCHAR(24) NOT NULL, tier VARCHAR(16) NOT NULL,
 paid_until BIGINT UNSIGNED NOT NULL DEFAULT 0, state VARCHAR(16) NOT NULL DEFAULT 'pending',
 payment_id CHAR(32) NULL, UNIQUE KEY fbank_box_owner(character_id,branch)
) ENGINE=InnoDB;

-- ===== frontier_shops/sql/001_shops.sql =====
CREATE TABLE IF NOT EXISTS `frontier_shops_orders` (
    `id` CHAR(36) PRIMARY KEY,
    `character_id` VARCHAR(64) NOT NULL,
    `shop` VARCHAR(48) NOT NULL,
    `mode` VARCHAR(8) NOT NULL,
    `state` VARCHAR(16) NOT NULL,
    `account` BIGINT UNSIGNED NOT NULL,
    `total` INT UNSIGNED NOT NULL,
    `lines` MEDIUMTEXT NOT NULL,
    `issue` VARCHAR(128) DEFAULT NULL,
    `receipt` VARCHAR(64) DEFAULT NULL,
    `created` BIGINT UNSIGNED NOT NULL,
    KEY `shop_worker` (`character_id`, `created`),
    KEY `shop_recovery` (`state`, `created`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_character/sql/001_gazette.sql =====
CREATE TABLE IF NOT EXISTS frontier_gazette (
 article_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 region VARCHAR(24) NOT NULL, category VARCHAR(24) NOT NULL,
 headline VARCHAR(160) NOT NULL, body TEXT NOT NULL,
 published BIGINT UNSIGNED NOT NULL, expires BIGINT UNSIGNED NOT NULL DEFAULT 0,
 KEY gazette_edition(region,published)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== Startup DDL from frontier_farming/server.lua =====
CREATE TABLE IF NOT EXISTS ff_water_sites(id CHAR(32) PRIMARY KEY,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,name VARCHAR(64) NOT NULL);
CREATE TABLE IF NOT EXISTS ff_confiscations(id CHAR(32) PRIMARY KEY,facility CHAR(32) NOT NULL,plot CHAR(32) NOT NULL,owner_type VARCHAR(16) NOT NULL,owner_id VARCHAR(64) NOT NULL,snapshot LONGTEXT NOT NULL,reason VARCHAR(32) NOT NULL,created BIGINT NOT NULL);
CREATE TABLE IF NOT EXISTS ff_horse_sales(id CHAR(32) PRIMARY KEY,source_id CHAR(32) NOT NULL,dest_id CHAR(32) NOT NULL,source_state LONGTEXT NOT NULL,dest_state LONGTEXT NOT NULL,debit BIGINT NOT NULL,credit BIGINT NOT NULL,amount BIGINT NOT NULL,phase VARCHAR(16) NOT NULL,INDEX(source_id,phase),INDEX(dest_id,phase));
CREATE TABLE IF NOT EXISTS ff_public_horse_sales(id CHAR(32) PRIMARY KEY,source_id CHAR(32) NOT NULL,horse_id VARCHAR(32) NOT NULL,buyer VARCHAR(64) NOT NULL,stable VARCHAR(32) NOT NULL,model VARCHAR(80) NOT NULL,name VARCHAR(64) NOT NULL,record LONGTEXT NOT NULL,source_state LONGTEXT NOT NULL,amount BIGINT NOT NULL,phase VARCHAR(16) NOT NULL,INDEX(source_id,phase));
CREATE TABLE IF NOT EXISTS ff_animal_orders(order_id CHAR(32) PRIMARY KEY,facility CHAR(32) NOT NULL,after_state LONGTEXT NOT NULL,INDEX(facility));
CREATE TABLE IF NOT EXISTS ff_orders(id CHAR(32) PRIMARY KEY,actor VARCHAR(64) NOT NULL,owner_type VARCHAR(16) NOT NULL,owner_id VARCHAR(64) NOT NULL,storage VARCHAR(80) NOT NULL,bank BIGINT NOT NULL,item VARCHAR(48) NOT NULL,quantity INT NOT NULL,amount INT NOT NULL,phase VARCHAR(16) NOT NULL,created BIGINT NOT NULL,INDEX(actor,phase),INDEX(owner_id,phase));
CREATE TABLE IF NOT EXISTS ff_facilities(id CHAR(32) PRIMARY KEY,plot CHAR(32) NOT NULL,owner_type VARCHAR(16) NOT NULL,owner_id VARCHAR(64) NOT NULL,kind VARCHAR(16) NOT NULL,size VARCHAR(16) NOT NULL,storage VARCHAR(80),state LONGTEXT NOT NULL,INDEX(owner_type,owner_id));
CREATE TABLE IF NOT EXISTS ff_operations(id CHAR(32) PRIMARY KEY,facility CHAR(32) NOT NULL UNIQUE,storage VARCHAR(80) NOT NULL,changes LONGTEXT NOT NULL,after_state LONGTEXT NOT NULL);

-- ===== Startup DDL from frontier_events/server.lua =====
CREATE TABLE IF NOT EXISTS frontier_world_events (id CHAR(32) PRIMARY KEY,template VARCHAR(32) NOT NULL,town VARCHAR(24) NOT NULL,destination VARCHAR(24) NOT NULL DEFAULT '',actor VARCHAR(64) NOT NULL DEFAULT '',step INT NOT NULL DEFAULT 1,expires BIGINT UNSIGNED NOT NULL,announced TINYINT NOT NULL DEFAULT 0,state VARCHAR(16) NOT NULL DEFAULT 'open',account_id BIGINT UNSIGNED NOT NULL DEFAULT 0,reward INT NOT NULL DEFAULT 0,KEY event_state(state,expires)) ENGINE=InnoDB;
ALTER TABLE frontier_world_events ADD COLUMN IF NOT EXISTS format_version TINYINT UNSIGNED NOT NULL DEFAULT 1;


-- All required resources seed their normal runtime records on startup.
SELECT 'Frontier clean schema installed; now start the matching resources.' AS result,
 (SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_TYPE='BASE TABLE') AS tables_created,
 (SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_TYPE='PROCEDURE') AS procedures_created,
 (SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA=DATABASE()) AS triggers_created;
 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid Frontier character identifier';
    END IF;

    START TRANSACTION;
    -- The starter grant is atomic with creation of the cash account.
    -- Existing cash accounts, including zero-balance ones, are untouched.
    INSERT IGNORE INTO frontier_economy_accounts
        (owner_type, owner_id, account_type, currency, balance_minor)
    VALUES ('character', p_character, 'cash', 'USD', 2000);
    IF ROW_COUNT() = 1 THEN
        SET v_cash = LAST_INSERT_ID();
        INSERT INTO frontier_economy_operations
          (actor, request_key, fingerprint, kind, reason, reference_text, metadata_json, completed)
        VALUES ('system:provision', CONCAT('opening:',p_character), UNHEX(SHA2(CONCAT('opening:',p_character),256)),
          'credit', 'New character opening cash', p_character, '{}', TRUE);
        SET v_op = LAST_INSERT_ID();
        INSERT INTO frontier_economy_ledger
          (operation_id, account_id, related_account_id, entry_type, amount_minor, currency, balance_before, balance_after, created_at)
        VALUES (v_op, v_cash, NULL, 'credit', 2000, 'USD', 0, 2000, UTC_TIMESTAMP(6));
    END IF;
    INSERT INTO frontier_economy_accounts (owner_type, owner_id, account_type)
    VALUES ('character', p_character, 'bank') ON DUPLICATE KEY UPDATE id = id;
    COMMIT;
END//
DELIMITER ;

-- ===== frontier_inventory/sql/migrations/001_inventory.sql =====
CREATE TABLE IF NOT EXISTS frontier_inventory_items (
    id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    owner_resource VARCHAR(96) NOT NULL,
    definition TEXT NOT NULL,
    grams INT UNSIGNED NOT NULL,
    max_stack INT UNSIGNED NOT NULL,
    CONSTRAINT ck_fi_definition CHECK (JSON_VALID(definition)),
    CONSTRAINT ck_fi_item_limits CHECK (
        grams BETWEEN 1 AND 1000000
        AND max_stack BETWEEN 1 AND 10000
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS frontier_inventory_containers (
    id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    kind ENUM('player','storage','ground') NOT NULL,
    slot_limit SMALLINT UNSIGNED NOT NULL,
    weight_limit INT UNSIGNED NOT NULL,
    revision INT UNSIGNED NOT NULL DEFAULT 0,
    label VARCHAR(100) NULL,
    access_ace VARCHAR(128) NULL,
    x DOUBLE NULL,
    y DOUBLE NULL,
    z DOUBLE NULL,
    bucket INT UNSIGNED NULL,
    distance_limit DOUBLE NULL,
    expires_at DATETIME NULL,
    KEY ix_fi_ground (kind, bucket, expires_at),
    CONSTRAINT ck_fi_container_limits CHECK (
        slot_limit BETWEEN 1 AND 200
        AND weight_limit BETWEEN 1 AND 100000000
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS frontier_inventory_slots (
    container_id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    slot SMALLINT UNSIGNED NOT NULL,
    item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    metadata TEXT NOT NULL,
    instance_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
    PRIMARY KEY (container_id, slot),
    UNIQUE KEY uq_fi_instance (instance_id),
    CONSTRAINT fk_fi_container
        FOREIGN KEY (container_id)
        REFERENCES frontier_inventory_containers(id)
        ON DELETE CASCADE,
    CONSTRAINT fk_fi_item
        FOREIGN KEY (item_id)
        REFERENCES frontier_inventory_items(id),
    CONSTRAINT ck_fi_slot CHECK (
        slot BETWEEN 1 AND 200
        AND quantity BETWEEN 1 AND 10000
        AND OCTET_LENGTH(metadata) <= 8192
        AND JSON_VALID(metadata)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


CREATE TABLE IF NOT EXISTS frontier_inventory_receipts (
    request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    actor VARCHAR(100) NOT NULL,
    fingerprint TEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed BOOLEAN NOT NULL DEFAULT FALSE,
    KEY ix_fi_receipt_age (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


DROP PROCEDURE IF EXISTS frontier_inventory_commit_v1;

DELIMITER //

CREATE PROCEDURE frontier_inventory_commit_v1(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 2 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        DELETE FROM frontier_inventory_slots
        WHERE container_id = v_id;

        SET v_i = v_i + 1;

    END WHILE;


    /* Rebuild each container's slots */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_entry_count = JSON_LENGTH(v_entries);
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR v_slot > v_slots
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < 1
               OR v_quantity > 10000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack
            INTO v_item_grams, v_item_max_stack
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_quantity > v_item_max_stack
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF v_entry_count = 0
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;

-- ===== frontier_inventory/sql/migrations/012_inventory_delta.sql =====
-- Additive migration for MariaDB 10.4+. Existing v1 and logistics routines remain available.
DROP PROCEDURE IF EXISTS frontier_inventory_delta_v2;

DELIMITER //

CREATE PROCEDURE frontier_inventory_delta_v2(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_removed MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 16 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    IF v_count>2 AND NOT (p_actor='resource:frontier_logistics' OR (p_actor='resource:frontier_jobs' AND v_count=3)) THEN
        SELECT 'invalid_request' AS code; LEAVE commit_request;
    END IF;

    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        -- All changed slots are removed before any insert (including transfers
        -- of unique instances). Unchanged slots remain in place.
        SET v_removed = JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].removed'));
        IF JSON_TYPE(v_removed) = 'OBJECT' AND JSON_LENGTH(v_removed)=0 THEN SET v_removed='[]'; END IF;
        IF v_removed IS NULL OR JSON_TYPE(v_removed)<>'ARRAY' OR JSON_LENGTH(v_removed)>v_slots THEN
            ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
        END IF;
        SET v_j=0;
        WHILE v_j<JSON_LENGTH(v_removed) DO
            IF JSON_TYPE(JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']')))<>'INTEGER' THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            SET v_slot=JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']'));
            IF v_slot IS NULL OR v_slot<1 OR v_slot>v_slots THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            DELETE FROM frontier_inventory_slots WHERE container_id=v_id AND slot=v_slot;
            SET v_j=v_j+1;
        END WHILE;

        SET v_i = v_i + 1;

    END WHILE;


    /* Insert only new or changed slots; validate final capacity */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_entry_count = JSON_LENGTH(v_entries);
        IF v_entry_count>v_slots THEN ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request; END IF;
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR v_slot > v_slots
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < 1
               OR v_quantity > 10000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack
            INTO v_item_grams, v_item_max_stack
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_quantity > v_item_max_stack
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF NOT EXISTS (SELECT 1 FROM frontier_inventory_slots WHERE container_id=v_id)
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;

-- ===== frontier_property/sql/migrations/001_settlements.sql =====
-- Frontier Property relational storage. Fresh installation; old prototype is not read automatically.
CREATE TABLE IF NOT EXISTS fp_meta (id TINYINT PRIMARY KEY, revision BIGINT UNSIGNED NOT NULL DEFAULT 0, next_bucket INT UNSIGNED NOT NULL) ENGINE=InnoDB;
INSERT IGNORE INTO fp_meta VALUES (1,0,1500000000);
CREATE TABLE IF NOT EXISTS fp_settlements (
 id CHAR(32) PRIMARY KEY, name VARCHAR(60) NOT NULL, x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 radius INT UNSIGNED NOT NULL, primary_owner VARCHAR(64) NOT NULL, status VARCHAR(16) NOT NULL, map_public BOOLEAN NOT NULL DEFAULT FALSE,
 INDEX fp_location(status,x,y)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_owners (
 settlement_id CHAR(32) NOT NULL,character_id VARCHAR(64) NOT NULL,
 PRIMARY KEY(settlement_id,character_id),INDEX(character_id),
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_permissions (
 settlement_id CHAR(32) NOT NULL,character_id VARCHAR(64) NOT NULL,rights_json LONGTEXT NOT NULL CHECK(JSON_VALID(rights_json)),
 PRIMARY KEY(settlement_id,character_id),INDEX(character_id),
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_camps (
 settlement_id CHAR(32) PRIMARY KEY, storage_id VARCHAR(48) NOT NULL UNIQUE,
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_buildings (
 id CHAR(32) PRIMARY KEY,settlement_id CHAR(32) NOT NULL,exterior VARCHAR(48) NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,heading DOUBLE NOT NULL,radius DOUBLE NOT NULL,
 complete BOOLEAN NOT NULL,locked BOOLEAN NOT NULL,asset_value BIGINT UNSIGNED NOT NULL,
 INDEX(settlement_id),FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_interiors (
 building_id CHAR(32) PRIMARY KEY,template_id VARCHAR(48) NOT NULL,routing_bucket INT UNSIGNED NOT NULL UNIQUE,capacity INT UNSIGNED NOT NULL,
 FOREIGN KEY(building_id) REFERENCES fp_buildings(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_furniture (
 id CHAR(32) PRIMARY KEY,building_id CHAR(32) NOT NULL,item_id VARCHAR(48) NOT NULL,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,heading DOUBLE NOT NULL,
 INDEX(building_id),FOREIGN KEY(building_id) REFERENCES fp_interiors(building_id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_construction (
 building_id CHAR(32) PRIMARY KEY,stage_no INT UNSIGNED NOT NULL,progress_seconds INT UNSIGNED NOT NULL,
 FOREIGN KEY(building_id) REFERENCES fp_buildings(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_stages (
 building_id CHAR(32) NOT NULL,stage_no INT UNSIGNED NOT NULL,label VARCHAR(80) NOT NULL,seconds INT UNSIGNED NOT NULL,tools_json LONGTEXT NOT NULL CHECK(JSON_VALID(tools_json)),
 PRIMARY KEY(building_id,stage_no),FOREIGN KEY(building_id) REFERENCES fp_construction(building_id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_materials (
 building_id CHAR(32) NOT NULL,stage_no INT UNSIGNED NOT NULL,item_id VARCHAR(48) NOT NULL,required_qty INT UNSIGNED NOT NULL,delivered_qty INT UNSIGNED NOT NULL,
 PRIMARY KEY(building_id,stage_no,item_id),FOREIGN KEY(building_id,stage_no) REFERENCES fp_stages(building_id,stage_no) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_taxes (
 settlement_id CHAR(32) PRIMARY KEY,debt BIGINT UNSIGNED NOT NULL,next_tax BIGINT UNSIGNED NOT NULL,overdue BIGINT UNSIGNED NULL,
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_listings (
 settlement_id CHAR(32) PRIMARY KEY,price BIGINT UNSIGNED NOT NULL,active BOOLEAN NOT NULL,
 FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE,INDEX(active,price)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_approvals (
 settlement_id CHAR(32) NOT NULL,character_id VARCHAR(64) NOT NULL,PRIMARY KEY(settlement_id,character_id),
 FOREIGN KEY(settlement_id) REFERENCES fp_listings(settlement_id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_operations (
 id CHAR(32) PRIMARY KEY,kind VARCHAR(32) NOT NULL,settlement_id CHAR(32) NULL,payload LONGTEXT NOT NULL CHECK(JSON_VALID(payload)), INDEX(settlement_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_visits (
 character_id VARCHAR(64) PRIMARY KEY,settlement_id CHAR(32) NOT NULL,building_id CHAR(32) NOT NULL,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 INDEX(building_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fp_history (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,operation_id CHAR(32) NOT NULL UNIQUE,settlement_id CHAR(32) NULL,kind VARCHAR(32) NOT NULL,
 details LONGTEXT NOT NULL CHECK(JSON_VALID(details)),created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,INDEX(settlement_id,kind)
) ENGINE=InnoDB;

-- The procedure is called inside oxmysql's transaction; a stale cache must never write.
DROP PROCEDURE IF EXISTS fp_assert_revision;
DELIMITER $$
CREATE PROCEDURE fp_assert_revision(IN expected BIGINT UNSIGNED)
BEGIN
 UPDATE fp_meta SET revision=revision+1 WHERE id=1 AND revision=expected;
 IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Stale property revision'; END IF;
END$$
DELIMITER ;

-- ===== frontier_property/sql/migrations/002_physical_furniture.sql =====
-- Apply before starting the updated resource. Existing legacy furniture stays recoverable.
CREATE TABLE IF NOT EXISTS fp_plot_furniture (
 id CHAR(32) PRIMARY KEY, settlement_id CHAR(32) NOT NULL, item_id VARCHAR(48) NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,heading DOUBLE NOT NULL,
 INDEX(settlement_id),FOREIGN KEY(settlement_id) REFERENCES fp_settlements(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ===== frontier_property/sql/migrations/003_construction_contracts.sql =====
-- Apply after 001 and 002. Existing buildings are unchanged.
CREATE TABLE IF NOT EXISTS fp_build_contracts (
 building_id CHAR(32) PRIMARY KEY,
 contract_json LONGTEXT NOT NULL CHECK(JSON_VALID(contract_json)),
 FOREIGN KEY(building_id) REFERENCES fp_buildings(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ===== frontier_production/sql/migrations/001_production.sql =====
CREATE TABLE IF NOT EXISTS frontier_production_businesses (
    owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    bank_id BIGINT UNSIGNED NOT NULL,
    employee ENUM('none','hired','unpaid') NOT NULL DEFAULT 'none'
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS frontier_production_jobs (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    recipe VARCHAR(48) NOT NULL,
    mode ENUM('player','npc') NOT NULL,
    batches INT UNSIGNED NOT NULL,
    materials TEXT NOT NULL CHECK (JSON_VALID(materials)),
    output_item VARCHAR(48) NOT NULL,
    output_units INT UNSIGNED NOT NULL,
    duration_seconds INT UNSIGNED NOT NULL,
    remaining_seconds INT UNSIGNED NOT NULL,
    wage_minor BIGINT UNSIGNED NOT NULL,
    state ENUM('reserve','wage','unpaid','return','running','output','complete','cancelled','rejected') NOT NULL DEFAULT 'reserve',
    checkpoint DATETIME NULL,
    completes_at DATETIME NULL,
    retry_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (owner_id) REFERENCES frontier_production_businesses(owner_id),
    KEY ix_production_due (state,retry_at,id), KEY ix_production_owner (owner_id,state)
) ENGINE=InnoDB;

DROP PROCEDURE IF EXISTS frontier_production_start_v1;
DROP PROCEDURE IF EXISTS frontier_production_employee_v1;
DELIMITER //
CREATE PROCEDURE frontier_production_start_v1(IN p_id CHAR(36), IN p_owner VARCHAR(64),
    IN p_recipe VARCHAR(48), IN p_mode VARCHAR(8), IN p_batches INT,
    IN p_materials TEXT, IN p_output VARCHAR(48), IN p_units INT, IN p_seconds INT,
    IN p_wage BIGINT, IN p_limit INT)
start_job: BEGIN
    DECLARE v_employee VARCHAR(8);
    DECLARE v_existing VARCHAR(64);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT employee INTO v_employee FROM frontier_production_businesses WHERE owner_id=p_owner FOR UPDATE;
    SELECT owner_id INTO v_existing FROM frontier_production_jobs WHERE id=p_id;
    IF v_existing IS NOT NULL THEN
        COMMIT;
        SELECT IF(v_existing=p_owner AND EXISTS (
            SELECT 1 FROM frontier_production_jobs WHERE id=p_id AND recipe=p_recipe
                 AND mode=p_mode AND batches=p_batches
        ),'ok','conflict') AS code;
        LEAVE start_job;
    END IF;
    IF v_employee IS NULL OR p_mode NOT IN ('player','npc')
       OR (p_mode='npc' AND v_employee<>'hired')
       OR (SELECT COUNT(*) FROM frontier_production_jobs WHERE owner_id=p_owner
           AND state NOT IN ('complete','cancelled','rejected'))>=p_limit
       OR (p_mode='npc' AND EXISTS (SELECT 1 FROM frontier_production_jobs WHERE owner_id=p_owner
           AND mode='npc' AND state NOT IN ('complete','cancelled','rejected'))) THEN
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE start_job;
    END IF;
    INSERT INTO frontier_production_jobs
       (id,owner_id,recipe,mode,batches,materials,output_item,output_units,duration_seconds,remaining_seconds,wage_minor,retry_at,created_at)
    VALUES(p_id,p_owner,p_recipe,p_mode,p_batches,p_materials,p_output,p_units,p_seconds,p_seconds,p_wage,UTC_TIMESTAMP(),UTC_TIMESTAMP());
    COMMIT; SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_production_employee_v1(IN p_owner VARCHAR(64), IN p_action VARCHAR(8))
employee_action: BEGIN
    DECLARE v_employee VARCHAR(8);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    SELECT employee INTO v_employee FROM frontier_production_businesses WHERE owner_id=p_owner FOR UPDATE;
    IF v_employee IS NULL OR p_action NOT IN ('hire','dismiss') THEN
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE employee_action;
    END IF;
    IF p_action='hire' AND v_employee='none' THEN
        UPDATE frontier_production_businesses SET employee='hired' WHERE owner_id=p_owner;
    ELSEIF p_action='dismiss' AND v_employee<>'none' THEN
        IF EXISTS (SELECT 1 FROM frontier_production_jobs WHERE owner_id=p_owner AND mode='npc'
            AND state NOT IN ('complete','cancelled','rejected')) THEN
            ROLLBACK; SELECT 'unavailable' AS code; LEAVE employee_action;
        END IF;
        UPDATE frontier_production_businesses SET employee='none' WHERE owner_id=p_owner;
    END IF;
    COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;


-- ===== frontier_production/sql/migrations/002_stations.sql =====
-- Apply after 001_production.sql. No legacy data is changed.
CREATE TABLE IF NOT EXISTS frontier_production_stations (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 plot_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 owner_type ENUM('character','company') NOT NULL,
 owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 grantor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 input_stock VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 output_stock VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 employee TINYINT UNSIGNED NOT NULL DEFAULT 0,
 KEY ix_station_plot(plot_id), KEY ix_station_input(input_stock), KEY ix_station_output(output_stock)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS frontier_production_station_jobs (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 station_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 mode ENUM('manual','npc') NOT NULL,
 state VARCHAR(16) NOT NULL DEFAULT 'queued',
 payload MEDIUMTEXT NOT NULL CHECK (JSON_VALID(payload)),
 due_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 retry_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 created_at BIGINT UNSIGNED NOT NULL,
 issue VARCHAR(100) NOT NULL DEFAULT '',
 KEY ix_station_jobs(station_id,state,created_at,id),
 KEY ix_station_due(state,retry_at),
 KEY ix_station_actor(actor,state)
) ENGINE=InnoDB;

-- ===== frontier_business/sql/001_business.sql =====
CREATE TABLE IF NOT EXISTS fb_companies (
 id CHAR(32) PRIMARY KEY,name VARCHAR(80) NOT NULL UNIQUE,description VARCHAR(255) NOT NULL,account_id BIGINT UNSIGNED NOT NULL UNIQUE,
 status VARCHAR(20) NOT NULL,created BIGINT NOT NULL,next_tax BIGINT NOT NULL,debt BIGINT NOT NULL DEFAULT 0,overdue BIGINT NULL,liquidate_until BIGINT NULL,
 withdrawal_limit BIGINT NOT NULL DEFAULT 10000,daily_limit INT NOT NULL DEFAULT 10,dividend_mode VARCHAR(20) NOT NULL DEFAULT 'disabled',dividend_amount BIGINT NOT NULL DEFAULT 0,reserve_minor BIGINT NOT NULL DEFAULT 0,next_dividend BIGINT NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_shares (company_id CHAR(32) NOT NULL,character_id VARCHAR(64) NOT NULL,units INT NOT NULL,PRIMARY KEY(company_id,character_id),FOREIGN KEY(company_id) REFERENCES fb_companies(id),CHECK(units BETWEEN 1 AND 10000)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_ranks (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,name VARCHAR(60) NOT NULL,level_no INT NOT NULL,wage BIGINT NOT NULL,rights LONGTEXT NOT NULL,FOREIGN KEY(company_id) REFERENCES fb_companies(id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_employees (character_id VARCHAR(64) PRIMARY KEY,company_id CHAR(32) NOT NULL,rank_id CHAR(32) NOT NULL,seconds_online INT NOT NULL DEFAULT 0,pay_seq BIGINT NOT NULL DEFAULT 0,FOREIGN KEY(company_id) REFERENCES fb_companies(id),FOREIGN KEY(rank_id) REFERENCES fb_ranks(id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_invites (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,target_id VARCHAR(64) NOT NULL,rank_id CHAR(32) NOT NULL,wage BIGINT NOT NULL,expires BIGINT NOT NULL,INDEX(target_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_licenses (owner_type VARCHAR(12) NOT NULL,owner_id VARCHAR(64) NOT NULL,category VARCHAR(32) NOT NULL,active BOOLEAN NOT NULL,next_tax BIGINT NOT NULL,debt BIGINT NOT NULL DEFAULT 0,overdue BIGINT NULL,PRIMARY KEY(owner_type,owner_id,category)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_proposals (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,kind VARCHAR(32) NOT NULL,payload LONGTEXT NOT NULL,voters LONGTEXT NOT NULL,approvals LONGTEXT NOT NULL,status VARCHAR(20) NOT NULL,created BIGINT NOT NULL,expires BIGINT NOT NULL,INDEX(company_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_logs (id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,company_id CHAR(32) NOT NULL,actor VARCHAR(64) NOT NULL,action VARCHAR(48) NOT NULL,detail LONGTEXT NOT NULL,created BIGINT NOT NULL,INDEX(company_id,id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_jobs (id CHAR(32) PRIMARY KEY,kind VARCHAR(32) NOT NULL,payload LONGTEXT NOT NULL,created BIGINT NOT NULL) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_locations (company_id CHAR(32) NOT NULL,property_id CHAR(32) NOT NULL,grantor VARCHAR(64) NOT NULL,rights LONGTEXT NOT NULL,PRIMARY KEY(company_id,property_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_storage (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,property_id CHAR(32) NOT NULL,name VARCHAR(60) NOT NULL,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,INDEX(company_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_receipts (id CHAR(32) PRIMARY KEY,owner_type VARCHAR(12) NOT NULL,owner_id VARCHAR(64) NOT NULL,reference_id VARCHAR(96) NOT NULL,detail LONGTEXT NOT NULL,hidden BOOLEAN NOT NULL DEFAULT FALSE,created BIGINT NOT NULL,UNIQUE(owner_type,owner_id,reference_id)) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_withdrawals (id CHAR(32) PRIMARY KEY,company_id CHAR(32) NOT NULL,day_no BIGINT NOT NULL,amount BIGINT NOT NULL,INDEX(company_id,day_no)) ENGINE=InnoDB;

-- ===== frontier_business/sql/002_fixtures.sql =====
CREATE TABLE IF NOT EXISTS fb_fixtures (
 id CHAR(32) PRIMARY KEY,property_id CHAR(32) NOT NULL,owner_type VARCHAR(12) NOT NULL,owner_id VARCHAR(64) NOT NULL,kind VARCHAR(12) NOT NULL,name VARCHAR(60) NOT NULL,grantor VARCHAR(64) NOT NULL,INDEX(owner_type,owner_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_prices (
 fixture_id CHAR(32) NOT NULL,item_id VARCHAR(48) NOT NULL,price BIGINT UNSIGNED NOT NULL,PRIMARY KEY(fixture_id,item_id),FOREIGN KEY(fixture_id) REFERENCES fb_fixtures(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_retail (
 id CHAR(32) PRIMARY KEY,fixture_id CHAR(32) NOT NULL,buyer VARCHAR(64) NOT NULL,buyer_bank BIGINT UNSIGNED NOT NULL,seller_type VARCHAR(12) NOT NULL,seller_id VARCHAR(64) NOT NULL,seller_bank BIGINT UNSIGNED NOT NULL,item_id VARCHAR(48) NOT NULL,quantity INT NOT NULL,price BIGINT UNSIGNED NOT NULL,state VARCHAR(16) NOT NULL,created BIGINT NOT NULL,INDEX(buyer,state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_storage_audit (
 request_id VARCHAR(96) NOT NULL,fixture_id CHAR(32) NOT NULL,actor VARCHAR(64) NOT NULL,action VARCHAR(24) NOT NULL,detail LONGTEXT NOT NULL,created BIGINT NOT NULL,PRIMARY KEY(request_id,actor)
) ENGINE=InnoDB;

-- ===== frontier_business/sql/003_trade_routes.sql =====
-- Routes are retained for replay/audit even after a fixture or company is archived.
CREATE TABLE IF NOT EXISTS fb_trade_routes (
 reference_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 company_id CHAR(32) NOT NULL,
 fixture_id CHAR(32) NOT NULL,
 created BIGINT UNSIGNED NOT NULL,
 PRIMARY KEY(reference_id,company_id),
 INDEX(fixture_id),
 FOREIGN KEY(company_id) REFERENCES fb_companies(id)
) ENGINE=InnoDB;

-- ===== frontier_business/sql/004_liquidation.sql =====
ALTER TABLE fb_companies
 ADD COLUMN IF NOT EXISTS final_tax_settled BOOLEAN NOT NULL DEFAULT FALSE,
 ADD COLUMN IF NOT EXISTS final_tax_paid BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS archived_at BIGINT UNSIGNED NULL;
ALTER TABLE fb_retail ADD COLUMN IF NOT EXISTS retry_at BIGINT UNSIGNED NOT NULL DEFAULT 0;
CREATE TABLE IF NOT EXISTS fb_confiscations (
 id CHAR(32) PRIMARY KEY, company_id CHAR(32) NOT NULL, fixture_id CHAR(32) NOT NULL,
 snapshot LONGTEXT NOT NULL CHECK(JSON_VALID(snapshot)), revision INT UNSIGNED NOT NULL,
 status VARCHAR(16) NOT NULL, created BIGINT UNSIGNED NOT NULL,
 UNIQUE(company_id,fixture_id),FOREIGN KEY(company_id) REFERENCES fb_companies(id)
) ENGINE=InnoDB;
ALTER TABLE fb_storage_audit ADD COLUMN IF NOT EXISTS company_id CHAR(32) NULL, ADD INDEX IF NOT EXISTS ix_fb_audit_company(company_id,created);

-- ===== frontier_business/sql/005_workplaces.sql =====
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

-- ===== frontier_inventory/sql/migrations/099_bulk_stock.sql =====
-- Stop all Frontier resources before applying. Existing NPC slot rows are retained
-- as an inert backup; the marker prevents reimport on subsequent executions.
CREATE TABLE IF NOT EXISTS frontier_stock_quantities (
 container_id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity BIGINT UNSIGNED NOT NULL,
 reserved BIGINT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(container_id,item_id),
 KEY ix_stock_item(item_id,container_id),
 FOREIGN KEY(container_id) REFERENCES frontier_inventory_containers(id) ON DELETE CASCADE,
 FOREIGN KEY(item_id) REFERENCES frontier_inventory_items(id),
 CHECK(reserved<=quantity AND quantity<=100000000)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_stock_migrations (
 id VARCHAR(64) PRIMARY KEY
) ENGINE=InnoDB;
START TRANSACTION;
INSERT INTO frontier_stock_quantities(container_id,item_id,quantity)
 SELECT s.container_id,s.item_id,SUM(s.quantity)
 FROM frontier_inventory_slots s JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE LEFT(s.container_id,4)='mkt_' AND s.instance_id IS NULL AND i.max_stack>1
 AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}')
 AND NOT EXISTS(SELECT 1 FROM frontier_stock_migrations WHERE id='npc_bulk_v3')
 GROUP BY s.container_id,s.item_id
 ON DUPLICATE KEY UPDATE quantity=frontier_stock_quantities.quantity;
INSERT IGNORE INTO frontier_stock_migrations(id) VALUES('npc_bulk_v3');
COMMIT;


-- Company, wagon, production and sealed commercial cargo retain stable slot
-- addresses for existing UI/SQL, but standard commodities use one consolidated
-- row rather than dozens of player-size stacks. Unique/metadata variants stay separate.
ALTER TABLE frontier_inventory_slots DROP CONSTRAINT ck_fi_slot,
 ADD CONSTRAINT ck_fi_slot CHECK(slot BETWEEN 1 AND 200 AND quantity BETWEEN 1 AND 100000000 AND OCTET_LENGTH(metadata)<=8192 AND JSON_VALID(metadata));
DROP TEMPORARY TABLE IF EXISTS frontier_v3_compaction;
CREATE TEMPORARY TABLE frontier_v3_compaction AS
 SELECT s.container_id,s.item_id,MIN(s.slot) AS keep_slot,SUM(s.quantity) AS total
 FROM frontier_inventory_slots s JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE (LEFT(s.container_id,5) IN ('lg_w_','lg_f_','prod_') OR LEFT(s.container_id,6)='trade_'
 OR (LEFT(s.container_id,11)='s_business_' AND EXISTS(SELECT 1 FROM fb_fixtures f WHERE f.id=SUBSTRING(s.container_id,12) AND f.owner_type='company')))
 AND s.instance_id IS NULL AND i.max_stack>1 AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}')
 GROUP BY s.container_id,s.item_id HAVING COUNT(*)>1 AND SUM(s.quantity)<=100000000;
START TRANSACTION;
UPDATE frontier_inventory_slots s JOIN frontier_v3_compaction x ON x.container_id=s.container_id AND x.keep_slot=s.slot SET s.quantity=x.total;
DELETE s FROM frontier_inventory_slots s JOIN frontier_v3_compaction x ON x.container_id=s.container_id AND x.item_id=s.item_id
 JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE s.slot<>x.keep_slot AND s.instance_id IS NULL AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}');
UPDATE frontier_inventory_containers c JOIN (SELECT DISTINCT container_id FROM frontier_v3_compaction) x ON x.container_id=c.id SET c.revision=c.revision+1;
COMMIT;
DROP TEMPORARY TABLE frontier_v3_compaction;

DROP PROCEDURE IF EXISTS frontier_stock_commit_v3;

DELIMITER //

CREATE PROCEDURE frontier_stock_commit_v3(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_removed MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;
    DECLARE v_bulk BOOLEAN;
    DECLARE v_commercial BOOLEAN;
    DECLARE v_default_metadata TEXT;
    DECLARE v_reserved BIGINT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 16 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    IF v_count>2 AND NOT (p_actor='resource:frontier_logistics' OR (p_actor='resource:frontier_jobs' AND v_count=3)) THEN
        SELECT 'invalid_request' AS code; LEAVE commit_request;
    END IF;

    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        -- All changed slots are removed before any insert (including transfers
        -- of unique instances). Unchanged slots remain in place.
        IF LEFT(v_id,4)<>'mkt_' THEN
        SET v_removed = JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].removed'));
        IF JSON_TYPE(v_removed) = 'OBJECT' AND JSON_LENGTH(v_removed)=0 THEN SET v_removed='[]'; END IF;
        IF v_removed IS NULL OR JSON_TYPE(v_removed)<>'ARRAY' OR JSON_LENGTH(v_removed)>v_slots THEN
            ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
        END IF;
        SET v_j=0;
        WHILE v_j<JSON_LENGTH(v_removed) DO
            IF JSON_TYPE(JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']')))<>'INTEGER' THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            SET v_slot=JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']'));
            IF v_slot IS NULL OR v_slot<1 OR v_slot>v_slots THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            DELETE FROM frontier_inventory_slots WHERE container_id=v_id AND slot=v_slot;
            SET v_j=v_j+1;
        END WHILE;
        END IF;

        SET v_i = v_i + 1;

    END WHILE;


    /* Insert only new or changed slots; validate final capacity */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_bulk=LEFT(v_id,4)='mkt_';
        SET v_commercial=LEFT(v_id,5) IN ('lg_w_','lg_f_','prod_') OR LEFT(v_id,6)='trade_' OR (LEFT(v_id,11)='s_business_' AND EXISTS(SELECT 1 FROM fb_fixtures WHERE id=SUBSTRING(v_id,12) AND owner_type='company'));
        SET v_entry_count = JSON_LENGTH(v_entries);
        IF NOT v_bulk AND v_entry_count>v_slots THEN ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request; END IF;
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR (NOT v_bulk AND v_slot > v_slots)
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < IF(v_bulk,0,1)
               OR v_quantity > 100000000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack, JSON_UNQUOTE(JSON_EXTRACT(definition,'$.metadata'))
            INTO v_item_grams, v_item_max_stack, v_default_metadata
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_bulk THEN
                IF v_item_max_stack<=1 OR v_instance IS NOT NULL OR BINARY v_metadata<>BINARY COALESCE(v_default_metadata,'{}') THEN
                    ROLLBACK; SELECT 'invalid_item' AS code; LEAVE commit_request;
                END IF;
                INSERT INTO frontier_stock_quantities(container_id,item_id,quantity)
                    VALUES(v_id,v_item,0) ON DUPLICATE KEY UPDATE item_id=item_id;
                SELECT reserved INTO v_reserved FROM frontier_stock_quantities WHERE container_id=v_id AND item_id=v_item FOR UPDATE;
                IF v_quantity<v_reserved THEN ROLLBACK; SELECT 'insufficient_stock' AS code; LEAVE commit_request; END IF;
                IF v_quantity=0 THEN DELETE FROM frontier_stock_quantities WHERE container_id=v_id AND item_id=v_item;
                ELSE UPDATE frontier_stock_quantities SET quantity=v_quantity WHERE container_id=v_id AND item_id=v_item; END IF;
            ELSE
            IF (v_quantity>v_item_max_stack AND NOT (v_commercial AND v_item_max_stack>1 AND v_instance IS NULL AND BINARY v_metadata=BINARY COALESCE(v_default_metadata,'{}')))
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );
            END IF;


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF v_bulk THEN
            IF (SELECT COALESCE(SUM(s.quantity*i.grams),0) FROM frontier_stock_quantities s JOIN frontier_inventory_items i ON i.id=s.item_id WHERE s.container_id=v_id)>v_weight THEN
                ROLLBACK; SELECT 'capacity' AS code; LEAVE commit_request;
            END IF;
        ELSEIF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF NOT EXISTS (SELECT 1 FROM frontier_inventory_slots WHERE container_id=v_id)
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;

-- ===== frontier_trade/sql/migrations/001_requests.sql =====
CREATE TABLE IF NOT EXISTS frontier_trade_requests (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
    buyer_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    bank_id BIGINT UNSIGNED NOT NULL,
    market_id VARCHAR(48) NOT NULL,
    item_id VARCHAR(48) NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    price_minor BIGINT UNSIGNED NOT NULL,
    budget_minor BIGINT UNSIGNED NOT NULL,
    state ENUM('funding','open','refund','closed','rejected') NOT NULL,
    expires_at DATETIME NOT NULL,
    retry_at DATETIME NOT NULL,
    attempts INT UNSIGNED NOT NULL DEFAULT 0,
    last_error VARCHAR(64) NULL,
    CHECK (quantity BETWEEN 1 AND 1000 AND price_minor BETWEEN 1 AND 10000
        AND budget_minor = quantity * price_minor),
    KEY ix_trade_job (state, retry_at, id),
    KEY ix_trade_expiry (state, expires_at, id),
    KEY ix_trade_market (market_id, state, expires_at, id),
    KEY ix_trade_buyer (buyer_id, state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ===== frontier_trade/sql/migrations/002_deliveries.sql =====
ALTER TABLE frontier_trade_requests
    ADD COLUMN IF NOT EXISTS settled_quantity INT UNSIGNED NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS active_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
    ADD COLUMN IF NOT EXISTS base_quote_minor BIGINT UNSIGNED NULL,
    ADD COLUMN IF NOT EXISTS quote_minor BIGINT UNSIGNED NULL,
    ADD COLUMN IF NOT EXISTS next_quote_at DATETIME NULL,
    ADD COLUMN IF NOT EXISTS spent_minor BIGINT UNSIGNED NOT NULL DEFAULT 0,
    ADD INDEX IF NOT EXISTS ix_trade_quote (state,next_quote_at,id);

CREATE TABLE IF NOT EXISTS frontier_trade_price_history (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    market_id VARCHAR(48) NOT NULL,
    item_id VARCHAR(48) NOT NULL,
    price_minor BIGINT UNSIGNED NOT NULL,
    quoted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (request_id) REFERENCES frontier_trade_requests(id),
    KEY ix_trade_price_market (market_id,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_trade_contracts (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    seller_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    seller_bank BIGINT UNSIGNED NOT NULL,
    unit_minor BIGINT UNSIGNED NOT NULL,
    due_at DATETIME NOT NULL,
    active_delivery CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
    state ENUM('active','expired','cancelled','closed') NOT NULL DEFAULT 'active',
    FOREIGN KEY (request_id) REFERENCES frontier_trade_requests(id),
    KEY ix_trade_contract_due (state,due_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_trade_deliveries (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    quantity INT UNSIGNED NOT NULL CHECK (quantity > 0),
    state ENUM('stock','payment','complete','rejected') NOT NULL DEFAULT 'stock',
    retry_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    claimed_at DATETIME NULL,
    FOREIGN KEY (contract_id) REFERENCES frontier_trade_contracts(id),
    KEY ix_trade_delivery_jobs (state,retry_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP PROCEDURE IF EXISTS frontier_trade_contract_v1;
DROP TRIGGER IF EXISTS frontier_trade_record_price;
DELIMITER //
CREATE PROCEDURE frontier_trade_contract_v1(IN p_action VARCHAR(12), IN p_id CHAR(36),
    IN p_parent CHAR(36), IN p_actor VARCHAR(64), IN p_value BIGINT UNSIGNED, IN p_quote BIGINT UNSIGNED)
operation: BEGIN
    DECLARE v_request CHAR(36);
    DECLARE v_contract CHAR(36);
    DECLARE v_done INT UNSIGNED;
    DECLARE v_total INT UNSIGNED;
    DECLARE v_qty INT UNSIGNED;
    DECLARE v_spent BIGINT UNSIGNED;
    DECLARE v_unit BIGINT UNSIGNED;
    DECLARE v_budget BIGINT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF p_action = 'accept' THEN
        UPDATE frontier_trade_requests SET active_contract = p_id
        WHERE id = p_parent AND state = 'open' AND active_contract IS NULL AND buyer_id <> p_actor
          AND expires_at > UTC_TIMESTAMP() AND settled_quantity < quantity
          AND (p_quote = 0 OR COALESCE(quote_minor, price_minor) = p_quote);
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_contracts(id, request_id, seller_id, seller_bank, unit_minor, due_at)
        SELECT p_id, id, p_actor, p_value, COALESCE(quote_minor, price_minor), LEAST(expires_at, DATE_ADD(UTC_TIMESTAMP(), INTERVAL 12 HOUR))
        FROM frontier_trade_requests WHERE id = p_parent;
    ELSEIF p_action = 'deliver' THEN
        UPDATE frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id = c.request_id
        SET c.active_delivery = p_id
        WHERE c.id = p_parent AND c.seller_id = p_actor AND c.state = 'active'
          AND c.active_delivery IS NULL AND r.active_contract = c.id AND r.state = 'open'
          AND c.due_at > UTC_TIMESTAMP() AND r.expires_at > UTC_TIMESTAMP()
          AND p_value BETWEEN 1 AND r.quantity - r.settled_quantity;
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_deliveries(id, contract_id, quantity) VALUES(p_id,p_parent,p_value);
    ELSEIF p_action IN ('complete','reject') THEN
        SELECT r.id, c.id, r.settled_quantity, r.quantity, d.quantity, r.spent_minor, c.unit_minor, r.budget_minor
        INTO v_request, v_contract, v_done, v_total, v_qty, v_spent, v_unit, v_budget
        FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id = d.contract_id
        JOIN frontier_trade_requests r ON r.id = c.request_id
        WHERE d.id = p_id AND c.active_delivery = d.id AND r.active_contract = c.id
          AND d.state = IF(p_action = 'complete','payment','stock') FOR UPDATE;
        IF v_request IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        IF p_action = 'complete' THEN
            SET v_done = v_done + v_qty, v_spent = v_spent + v_qty * v_unit;
        END IF;
        UPDATE frontier_trade_deliveries SET state = IF(p_action = 'complete','complete','rejected') WHERE id = p_id;
        UPDATE frontier_trade_contracts SET active_delivery = NULL,
          state = IF(v_done = v_total,'closed','active') WHERE id = v_contract;
        UPDATE frontier_trade_requests SET settled_quantity = v_done, spent_minor = v_spent, retry_at = UTC_TIMESTAMP(),
          active_contract = IF(v_done = v_total,NULL,v_contract),
          state = IF(v_done = v_total,IF(v_spent < v_budget,'refund','closed'),'open') WHERE id = v_request;
    ELSEIF p_action IN ('expire','cancel') THEN
        UPDATE frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id = c.request_id
        SET c.state = IF(p_action='expire','expired','cancelled'), r.active_contract = NULL
        WHERE c.id = p_id AND c.state = 'active'
          AND ((p_action='expire' AND c.due_at <= UTC_TIMESTAMP())
            OR (p_action='cancel' AND p_actor IN (c.seller_id,r.buyer_id)))
          AND c.active_delivery IS NULL AND r.active_contract = c.id;
        IF ROW_COUNT() = 0 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
    ELSE
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation;
    END IF;
    COMMIT;
    SELECT 'ok' AS code;
END//
CREATE TRIGGER frontier_trade_record_price AFTER UPDATE ON frontier_trade_requests
FOR EACH ROW
BEGIN
    IF NEW.state = 'open' AND (OLD.state = 'funding' OR NOT (OLD.quote_minor <=> NEW.quote_minor)) THEN
        INSERT INTO frontier_trade_price_history(request_id,market_id,item_id,price_minor)
        VALUES(NEW.id,NEW.market_id,NEW.item_id,COALESCE(NEW.quote_minor,NEW.price_minor));
    END IF;
END//
DELIMITER ;

-- ===== frontier_trade/sql/migrations/003_sales.sql =====
CREATE TABLE IF NOT EXISTS frontier_trade_offers (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    seller_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    seller_bank BIGINT UNSIGNED NOT NULL,
    market_id VARCHAR(48) NOT NULL,
    item_id VARCHAR(48) NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    available INT UNSIGNED NOT NULL,
    unit_minor BIGINT UNSIGNED NOT NULL,
    expires_at DATETIME NOT NULL,
    retry_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    active_sale CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
    state ENUM('stock','open','return','closed','rejected') NOT NULL DEFAULT 'stock',
    CHECK (quantity BETWEEN 1 AND 1000 AND available <= quantity AND unit_minor BETWEEN 1 AND 10000),
    KEY ix_market (market_id,state,expires_at,id),
    KEY ix_offer_jobs (state,retry_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS frontier_trade_sales (
    id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    offer_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    buyer_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    buyer_bank BIGINT UNSIGNED NOT NULL,
    quantity INT UNSIGNED NOT NULL CHECK (quantity BETWEEN 1 AND 1000),
    state ENUM('stock','payment','reverse','complete','rejected') NOT NULL DEFAULT 'stock',
    claimed_at DATETIME NULL,
    retry_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (offer_id) REFERENCES frontier_trade_offers(id),
    KEY ix_sale_jobs (state,retry_at,id),
    KEY ix_sale_buyer (buyer_id,claimed_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP PROCEDURE IF EXISTS frontier_trade_sale_v1;
DELIMITER //
CREATE PROCEDURE frontier_trade_sale_v1(IN p_action VARCHAR(12), IN p_id CHAR(36),
    IN p_offer CHAR(36), IN p_actor VARCHAR(64), IN p_bank BIGINT UNSIGNED, IN p_quantity INT UNSIGNED)
operation: BEGIN
    DECLARE v_offer CHAR(36);
    DECLARE v_left INT UNSIGNED;
    DECLARE v_quantity INT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF p_action = 'buy' THEN
        UPDATE frontier_trade_offers SET active_sale = p_id
        WHERE id=p_offer AND state='open' AND active_sale IS NULL AND seller_id<>p_actor
          AND expires_at>UTC_TIMESTAMP() AND p_quantity BETWEEN 1 AND available;
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_sales(id,offer_id,buyer_id,buyer_bank,quantity)
        VALUES(p_id,p_offer,p_actor,p_bank,p_quantity);
    ELSEIF p_action IN ('complete','reject') THEN
        SELECT o.id,o.available,s.quantity INTO v_offer,v_left,v_quantity
        FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id
        WHERE s.id=p_id AND o.active_sale=s.id AND o.state='open'
          AND ((p_action='complete' AND s.state='payment') OR (p_action='reject' AND s.state='reverse'))
        FOR UPDATE;
        IF v_offer IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        IF p_action='complete' THEN SET v_left=v_left-v_quantity; END IF;
        UPDATE frontier_trade_sales SET state=IF(p_action='complete','complete','rejected') WHERE id=p_id;
        UPDATE frontier_trade_offers SET active_sale=NULL,available=v_left,
            state=IF(v_left=0,'closed','open') WHERE id=v_offer;
    ELSE
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation;
    END IF;
    COMMIT;
    SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_trade/sql/migrations/004_npcs.sql =====
CREATE TABLE IF NOT EXISTS frontier_trade_npc_ticks (
    owner_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    last_epoch BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_trade/sql/migrations/005_wagon_deliveries.sql =====
-- Additive source mapping for physical fulfillment. Existing delivery and escrow procedures remain unchanged.
CREATE TABLE IF NOT EXISTS ft_wagon_deliveries (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 destination_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 KEY ix_wagon_delivery(wagon_id)
) ENGINE=InnoDB;

-- ===== frontier_logistics/sql/migrations/001_logistics.sql =====
-- Additive migration: existing VORP and Frontier records are not modified.
CREATE TABLE IF NOT EXISTS fl_wagons (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 owner_type ENUM('character','company') NOT NULL,
 owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 name VARCHAR(60) NOT NULL,
 model VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 state ENUM('stored','world','wreck_pending','destroyed') NOT NULL DEFAULT 'stored',
 locked TINYINT NOT NULL DEFAULT 0,
 stolen TINYINT NOT NULL DEFAULT 0,
 quality TINYINT UNSIGNED NOT NULL DEFAULT 50,
 condition_value TINYINT UNSIGNED NOT NULL DEFAULT 100,
 x DOUBLE NOT NULL DEFAULT 0,y DOUBLE NOT NULL DEFAULT 0,z DOUBLE NOT NULL DEFAULT 0,heading DOUBLE NOT NULL DEFAULT 0,
 updated_at BIGINT UNSIGNED NOT NULL,
 KEY ix_owner(owner_type,owner_id),KEY ix_state(state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_harnesses (
 horse_id INT NOT NULL PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 slot_no TINYINT UNSIGNED NOT NULL,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 provider_id VARCHAR(64) NOT NULL,
 model VARCHAR(80) NOT NULL,
 UNIQUE KEY ix_slot(wagon_id,slot_no)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_jobs (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 kind VARCHAR(24) NOT NULL,
 actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 state VARCHAR(24) NOT NULL,
 payload MEDIUMTEXT NOT NULL CHECK(JSON_VALID(payload)),
 issue VARCHAR(255) NOT NULL DEFAULT '',
 created_at BIGINT UNSIGNED NOT NULL,
 KEY ix_job_wagon(wagon_id,state), KEY ix_job_state(state,created_at)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_crates (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 state ENUM('pending','available','empty') NOT NULL DEFAULT 'pending',
 created_at BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_contracts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 customer_type ENUM('character','company') NOT NULL,
 customer_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 customer_bank BIGINT UNSIGNED NOT NULL,
 carrier_type ENUM('character','company') NULL,
 carrier_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
 carrier_bank BIGINT UNSIGNED NULL,
 carrier_actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NULL,
 origin_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 destination_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 reward INT UNSIGNED NOT NULL,
 payload MEDIUMTEXT NOT NULL CHECK(JSON_VALID(payload)),
 state VARCHAR(24) NOT NULL,
 deadline BIGINT UNSIGNED NOT NULL,
 issue VARCHAR(255) NOT NULL DEFAULT '',
 created_at BIGINT UNSIGNED NOT NULL,
 KEY ix_contract_state(state,deadline),KEY ix_contract_wagon(wagon_id,state)
) ENGINE=InnoDB;

-- ===== frontier_logistics/sql/migrations/002_inventory_atomic.sql =====
-- Separate logistics-only routine. Existing inventory_commit_v1 remains unchanged.
DELIMITER //
DROP PROCEDURE IF EXISTS frontier_inventory_logistics_commit_v1//
CREATE PROCEDURE frontier_inventory_logistics_commit_v1(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 16 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        DELETE FROM frontier_inventory_slots
        WHERE container_id = v_id;

        SET v_i = v_i + 1;

    END WHILE;


    /* Rebuild each container's slots */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_entry_count = JSON_LENGTH(v_entries);
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR v_slot > v_slots
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < 1
               OR v_quantity > 10000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack
            INTO v_item_grams, v_item_max_stack
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_quantity > v_item_max_stack
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF v_entry_count = 0
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;

-- ===== frontier_logistics/sql/migrations/003_transport_stables.sql =====
-- Additive; legacy wagons have no fixed home until stored.
ALTER TABLE fl_wagons ADD COLUMN IF NOT EXISTS stable_id VARCHAR(32) NOT NULL DEFAULT '';
CREATE INDEX IF NOT EXISTS ix_wagon_stable ON fl_wagons(stable_id,state);

-- ===== frontier_horses/sql/001_horses.sql =====
CREATE TABLE IF NOT EXISTS `frontier_horses` (
 `id` VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 `owner_type` VARCHAR(16) NOT NULL,
 `owner_id` VARCHAR(64) NOT NULL,
 `stable` VARCHAR(32) NOT NULL,
 `status` VARCHAR(16) NOT NULL DEFAULT 'stored',
 `model` VARCHAR(80) NOT NULL,
 `name` VARCHAR(64) NOT NULL,
 `record` LONGTEXT NOT NULL,
 `updated` BIGINT UNSIGNED NOT NULL,
 KEY `horse_owner` (`owner_type`,`owner_id`),
 KEY `horse_stable` (`stable`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS `frontier_horse_orders` (
 `id` CHAR(36) PRIMARY KEY,
 `actor` VARCHAR(64) NOT NULL,
 `kind` VARCHAR(16) NOT NULL,
 `state` VARCHAR(16) NOT NULL,
 `account` BIGINT UNSIGNED NOT NULL DEFAULT 0,
 `amount` INT UNSIGNED NOT NULL DEFAULT 0,
 `payload` LONGTEXT NOT NULL,
 `created` BIGINT UNSIGNED NOT NULL,
 KEY `horse_order_state` (`state`,`created`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Run after Logistics 001; preserves all existing numeric VORP horse assignments.
ALTER TABLE `fl_harnesses` MODIFY COLUMN `horse_id` VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL;


-- ===== frontier_market/sql/001_market.sql =====
-- Only observation tables. No changes to financial or inventory tables.
CREATE TABLE IF NOT EXISTS frontier_market_merchants (
 id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 region_id VARCHAR(48) NOT NULL,
 name VARCHAR(100) NOT NULL,
 kind VARCHAR(24) NOT NULL,
 profile_json TEXT NOT NULL,
 enabled BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_snapshots (
 epoch BIGINT UNSIGNED NOT NULL PRIMARY KEY,
 created_at DATETIME(6) NOT NULL,
 payload MEDIUMTEXT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_market/sql/002_funding.sql =====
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

-- ===== frontier_market/sql/003_retail.sql =====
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

-- ===== frontier_market/sql/004_supply.sql =====
-- Durable Phase 4 tick age, NPC production and dispatch journals.
CREATE TABLE IF NOT EXISTS frontier_market_supply_age (
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 last_cycle VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 ticks INT UNSIGNED NOT NULL DEFAULT 0,
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_manufacture (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 merchant VARCHAR(48) NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 recipe VARCHAR(48) NOT NULL,
 inputs_json TEXT NOT NULL,
 item_id VARCHAR(48) NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 batches INT UNSIGNED NOT NULL,
 state ENUM('pending','done') NOT NULL DEFAULT 'pending',
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 UNIQUE KEY ix_market_manufacture_cycle(merchant,cycle_key),
 KEY ix_market_manufacture_pending(state,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_supply (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 supplier VARCHAR(48) NOT NULL,
 source_kind ENUM('local','import') NOT NULL,
 item_id VARCHAR(48) NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 unit_minor BIGINT UNSIGNED NOT NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY(delivery_id) REFERENCES frontier_trade_deliveries(id),
 FOREIGN KEY(contract_id) REFERENCES frontier_trade_contracts(id),
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id),
 UNIQUE KEY ix_market_supply_cycle(request_id,cycle_key),
 KEY ix_market_supply_request(request_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- Reserve the same real Trade contract slot as players. No stealing accepted contracts.
DROP PROCEDURE IF EXISTS frontier_market_dispatch;
DELIMITER //
CREATE PROCEDURE frontier_market_dispatch(IN p_request CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),
 IN p_supplier VARCHAR(48),IN p_kind VARCHAR(8),IN p_quantity INT UNSIGNED,IN p_wait INT UNSIGNED,IN p_cycle VARCHAR(96))
dispatch: BEGIN
 DECLARE v_buyer VARCHAR(64);
 DECLARE v_item VARCHAR(48);
 DECLARE v_qty INT UNSIGNED;
 DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_cap BIGINT UNSIGNED;
 DECLARE v_bank BIGINT UNSIGNED;
 DECLARE v_expiry DATETIME;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.price_minor,r.bank_id,r.expires_at
 INTO v_buyer,v_item,v_qty,v_price,v_cap,v_bank,v_expiry
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 JOIN frontier_market_supply_age a ON a.request_id=r.id
 WHERE r.id=p_request AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() AND a.ticks>=p_wait AND a.last_cycle=p_cycle FOR UPDATE;
 IF v_buyer IS NULL OR p_quantity IS NULL OR p_quantity<1 OR p_quantity>v_qty OR p_quantity>100 OR p_supplier=v_buyer
 OR p_kind IS NULL OR p_kind NOT IN ('local','import') OR p_cycle IS NULL
 OR EXISTS(SELECT 1 FROM frontier_market_supply WHERE request_id=p_request AND cycle_key=p_cycle) THEN
  ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch;
 END IF;
 IF p_kind='local' THEN
  SET v_bank=NULL;
  SELECT id INTO v_bank FROM frontier_economy_accounts WHERE owner_type='market_merchant' AND owner_id=p_supplier AND account_type='bank' AND currency='USD';
  IF v_bank IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
 ELSE
  IF p_supplier<>'market_external' THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
  -- Imports use the original request's already-reserved ceiling. No repricing old promises.
  SET v_price=v_cap;
 END IF;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
 VALUES(p_contract,p_request,p_supplier,v_bank,v_price,LEAST(v_expiry,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity) VALUES(p_delivery,p_contract,p_quantity);
 INSERT INTO frontier_market_supply(delivery_id,contract_id,request_id,cycle_key,supplier,source_kind,item_id,quantity,unit_minor)
 VALUES(p_delivery,p_contract,p_request,p_cycle,p_supplier,p_kind,v_item,p_quantity,v_price);
 COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_market/sql/005_supply_utc.sql =====
-- Phase 4 hotfix. Stop server before applying. DATETIME has no timezone conversion.
-- New NPC deliveries must use the same UTC clock as the Trade worker.
DROP PROCEDURE IF EXISTS frontier_market_dispatch;
DELIMITER //
CREATE PROCEDURE frontier_market_dispatch(IN p_request CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),
 IN p_supplier VARCHAR(48),IN p_kind VARCHAR(8),IN p_quantity INT UNSIGNED,IN p_wait INT UNSIGNED,IN p_cycle VARCHAR(96))
dispatch: BEGIN
 DECLARE v_buyer VARCHAR(64);
 DECLARE v_item VARCHAR(48);
 DECLARE v_qty INT UNSIGNED;
 DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_cap BIGINT UNSIGNED;
 DECLARE v_bank BIGINT UNSIGNED;
 DECLARE v_expiry DATETIME;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.price_minor,r.bank_id,r.expires_at
 INTO v_buyer,v_item,v_qty,v_price,v_cap,v_bank,v_expiry
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 JOIN frontier_market_supply_age a ON a.request_id=r.id
 WHERE r.id=p_request AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() AND a.ticks>=p_wait AND a.last_cycle=p_cycle FOR UPDATE;
 IF v_buyer IS NULL OR p_quantity IS NULL OR p_quantity<1 OR p_quantity>v_qty OR p_quantity>100 OR p_supplier=v_buyer
 OR p_kind IS NULL OR p_kind NOT IN ('local','import') OR p_cycle IS NULL
 OR EXISTS(SELECT 1 FROM frontier_market_supply WHERE request_id=p_request AND cycle_key=p_cycle) THEN
  ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch;
 END IF;
 IF p_kind='local' THEN
  SET v_bank=NULL;
  SELECT id INTO v_bank FROM frontier_economy_accounts WHERE owner_type='market_merchant' AND owner_id=p_supplier AND account_type='bank' AND currency='USD';
  IF v_bank IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
 ELSE
  IF p_supplier<>'market_external' THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
  -- Imports use the original request's already-reserved ceiling. No repricing old promises.
  SET v_price=v_cap;
 END IF;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
 VALUES(p_contract,p_request,p_supplier,v_bank,v_price,LEAST(v_expiry,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,retry_at) VALUES(p_delivery,p_contract,p_quantity,UTC_TIMESTAMP());
 INSERT INTO frontier_market_supply(delivery_id,contract_id,request_id,cycle_key,supplier,source_kind,item_id,quantity,unit_minor,created_at)
 VALUES(p_delivery,p_contract,p_request,p_cycle,p_supplier,p_kind,v_item,p_quantity,v_price,UTC_TIMESTAMP(6));
 COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;

-- Existing pending NPC deliveries may have been scheduled in local time.
-- Preserve IDs, stock receipts, escrow, and state. Only bring their next retry forward.
UPDATE frontier_trade_deliveries d
JOIN frontier_market_supply s ON s.delivery_id=d.id
SET d.retry_at=UTC_TIMESTAMP()
WHERE d.state IN ('stock','payment') AND d.retry_at>UTC_TIMESTAMP();

-- ===== frontier_market/sql/006_retail_buffers.sql =====
-- One-time physical opening-stock adjustment; no modifications to existing stock or wallets.
CREATE TABLE IF NOT EXISTS frontier_market_stock_buffer (
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 state ENUM('pending','done') NOT NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 PRIMARY KEY(merchant,item_id),
 CHECK(quantity<=1000)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_market/sql/007_market_jobs.sql =====
-- Phase 5: employment board deliveries are partial Trade contracts, not duplicate demand.
CREATE TABLE IF NOT EXISTS frontier_market_job_deliveries (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) NOT NULL,
 item_id VARCHAR(48) NOT NULL,
 quantity INT UNSIGNED NOT NULL,
 unit_minor BIGINT UNSIGNED NOT NULL,
 created_at DATETIME(6) NOT NULL,
 FOREIGN KEY(delivery_id) REFERENCES frontier_trade_deliveries(id),
 FOREIGN KEY(contract_id) REFERENCES frontier_trade_contracts(id),
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id),
 KEY ix_market_jobs_worker(worker,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
DROP PROCEDURE IF EXISTS frontier_market_job_dispatch;
DELIMITER //
CREATE PROCEDURE frontier_market_job_dispatch(IN p_request CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),
 IN p_worker VARCHAR(64),IN p_bank BIGINT UNSIGNED,IN p_qty INT UNSIGNED,IN p_quote BIGINT UNSIGNED,IN p_merchant VARCHAR(48))
job_dispatch: BEGIN
 DECLARE v_buyer VARCHAR(64) DEFAULT NULL;
 DECLARE v_item VARCHAR(48);
 DECLARE v_remaining INT UNSIGNED;
 DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_expiry DATETIME;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 IF p_qty IS NULL OR p_qty NOT BETWEEN 1 AND 10 OR p_quote IS NULL OR p_quote<1
 OR p_worker IS NULL OR NOT EXISTS(SELECT 1 FROM frontier_economy_accounts WHERE id=p_bank AND owner_type='character' AND owner_id=p_worker AND account_type='bank' AND currency='USD') THEN
  SELECT 'invalid_request' AS code; LEAVE job_dispatch;
 END IF;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.expires_at
 INTO v_buyer,v_item,v_remaining,v_price,v_expiry
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id AND p.merchant=r.buyer_id
 WHERE r.id=p_request AND p.merchant=p_merchant AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() FOR UPDATE;
 IF v_buyer IS NULL OR p_qty>v_remaining OR p_quote<>v_price OR p_worker=v_buyer THEN
  ROLLBACK; SELECT 'unavailable' AS code; LEAVE job_dispatch;
 END IF;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
 VALUES(p_contract,p_request,p_worker,p_bank,v_price,LEAST(v_expiry,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,retry_at) VALUES(p_delivery,p_contract,p_qty,UTC_TIMESTAMP());
 INSERT INTO frontier_market_job_deliveries(delivery_id,contract_id,request_id,worker,merchant,item_id,quantity,unit_minor,created_at)
 VALUES(p_delivery,p_contract,p_request,p_worker,v_buyer,v_item,p_qty,v_price,UTC_TIMESTAMP(6));
 COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_market/sql/008_real_prices.sql =====
-- Actual merchant pricing; existing orders and balances are not modified.
CREATE TABLE IF NOT EXISTS frontier_market_prices (
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 retail_minor INT UNSIGNED NULL,
 wholesale_minor INT UNSIGNED NOT NULL,
 cap_minor INT UNSIGNED NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 stock_ratio DOUBLE NOT NULL,
 updated_at DATETIME(6) NOT NULL,
 PRIMARY KEY(merchant,item_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ===== frontier_market/sql/009_exchange.sql =====
-- Phase 6A: all newly dispatched external imports come from the harbour's actual stock.
-- New NPC deliveries must use the same UTC clock as the Trade worker.
DROP PROCEDURE IF EXISTS frontier_market_dispatch;
DELIMITER //
CREATE PROCEDURE frontier_market_dispatch(IN p_request CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),
 IN p_supplier VARCHAR(48),IN p_kind VARCHAR(8),IN p_quantity INT UNSIGNED,IN p_wait INT UNSIGNED,IN p_cycle VARCHAR(96))
dispatch: BEGIN
 DECLARE v_buyer VARCHAR(64);
 DECLARE v_item VARCHAR(48);
 DECLARE v_qty INT UNSIGNED;
 DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_cap BIGINT UNSIGNED;
 DECLARE v_bank BIGINT UNSIGNED;
 DECLARE v_expiry DATETIME;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.price_minor,r.bank_id,r.expires_at
 INTO v_buyer,v_item,v_qty,v_price,v_cap,v_bank,v_expiry
 FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 JOIN frontier_market_supply_age a ON a.request_id=r.id
 WHERE r.id=p_request AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() AND a.ticks>=p_wait AND a.last_cycle=p_cycle FOR UPDATE;
 IF v_buyer IS NULL OR p_quantity IS NULL OR p_quantity<1 OR p_quantity>v_qty OR p_quantity>100 OR p_supplier=v_buyer
 OR p_kind IS NULL OR p_kind NOT IN ('local','import') OR p_cycle IS NULL
 OR EXISTS(SELECT 1 FROM frontier_market_supply WHERE request_id=p_request AND cycle_key=p_cycle) THEN
  ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch;
 END IF;
 IF p_kind='local' THEN
  SET v_bank=NULL;
  SELECT id INTO v_bank FROM frontier_economy_accounts WHERE owner_type='market_merchant' AND owner_id=p_supplier AND account_type='bank' AND currency='USD';
  IF v_bank IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
 ELSE
  IF p_supplier<>'saint_denis_harbour' THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE dispatch; END IF;
  -- Imports use the original request's already-reserved ceiling. No repricing old promises.
  SET v_price=v_cap;
 END IF;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
 VALUES(p_contract,p_request,p_supplier,v_bank,v_price,LEAST(v_expiry,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,retry_at) VALUES(p_delivery,p_contract,p_quantity,UTC_TIMESTAMP());
 INSERT INTO frontier_market_supply(delivery_id,contract_id,request_id,cycle_key,supplier,source_kind,item_id,quantity,unit_minor,created_at)
 VALUES(p_delivery,p_contract,p_request,p_cycle,p_supplier,p_kind,v_item,p_quantity,v_price,UTC_TIMESTAMP(6));
 COMMIT; SELECT 'ok' AS code;
END//
DELIMITER ;


CREATE TABLE IF NOT EXISTS frontier_market_source_runs (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL, stock_cap INT UNSIGNED NOT NULL,
 state ENUM('pending','done','skipped') NOT NULL DEFAULT 'pending',
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 UNIQUE KEY source_cycle(merchant,item_id,cycle_key), KEY pending_source(state,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_exchange_orders (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 owner_type ENUM('character','company') NOT NULL,
 owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 wagon_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 account_id BIGINT UNSIGNED NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 direction ENUM('buy','export') NOT NULL,
 quantity INT UNSIGNED NOT NULL, unit_minor INT UNSIGNED NOT NULL,
 amount BIGINT UNSIGNED NOT NULL, reserve_qty INT UNSIGNED NOT NULL DEFAULT 0,
 state ENUM('pay','goods','settle','refund','done','failed') NOT NULL,
 receipt VARCHAR(64) NULL, issue VARCHAR(160) NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 KEY exchange_pending(state,created_at), KEY exchange_wagon(wagon_id,state), KEY exchange_character(character_id,created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_market_exchange_history (
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 recorded_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 payload MEDIUMTEXT NOT NULL, KEY exchange_time(recorded_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_market/sql/010_commercial.sql =====
-- Phase 6B. Apply after 009_exchange.sql with all resources stopped.
CREATE TABLE IF NOT EXISTS frontier_market_commercial_contracts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 company CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller_bank BIGINT UNSIGNED NOT NULL,buyer_bank BIGINT UNSIGNED NOT NULL,
 quantity INT UNSIGNED NOT NULL,unit_minor INT UNSIGNED NOT NULL,
 deposit BIGINT UNSIGNED NOT NULL,percent INT UNSIGNED NOT NULL,
 returned BIGINT UNSIGNED NOT NULL DEFAULT 0,delivered INT UNSIGNED NOT NULL DEFAULT 0,delta INT NOT NULL DEFAULT 0,
 state ENUM('fund','accept','active','refund','settle','done','failed') NOT NULL,
 issue VARCHAR(160) NULL,created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 KEY ix_commercial_company(company,state),KEY ix_commercial_work(state,created_at)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_company_supply (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 offer_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL,point_json TEXT NOT NULL,
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 state ENUM('locked','done') NOT NULL DEFAULT 'locked',
 UNIQUE KEY ix_company_cycle(request_id,cycle_key),KEY ix_company_offer(offer_id,state)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_market_commercial_accept;
DROP PROCEDURE IF EXISTS frontier_market_company_dispatch;
DROP PROCEDURE IF EXISTS frontier_market_company_release;
DELIMITER //
CREATE PROCEDURE frontier_market_commercial_accept(IN p_id CHAR(36))
operation: BEGIN
 DECLARE v_req CHAR(36);DECLARE v_company VARCHAR(64);DECLARE v_bank BIGINT UNSIGNED;DECLARE v_quote BIGINT UNSIGNED;
 DECLARE v_qty INT UNSIGNED;DECLARE v_due DATETIME;DECLARE v_deposit BIGINT UNSIGNED;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT j.request_id,j.company,j.seller_bank,j.unit_minor,j.quantity,j.deposit INTO v_req,v_company,v_bank,v_quote,v_qty,v_deposit
 FROM frontier_market_commercial_contracts j WHERE j.id=p_id AND j.state='accept' FOR UPDATE;
 IF v_req IS NULL THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 IF NOT EXISTS(SELECT 1 FROM frontier_economy_operations o JOIN frontier_economy_ledger l ON l.operation_id=o.id WHERE o.actor='trade:escrow' AND o.request_key=CONCAT(p_id,':fund') AND o.completed=1 AND l.account_id=v_bank AND l.entry_type='debit' AND l.amount_minor=v_deposit)
 OR NOT EXISTS(SELECT 1 FROM fb_companies WHERE id=v_company AND status='active') THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 SET r.active_contract=p_id WHERE r.id=v_req AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()
 AND r.buyer_id<>v_company AND r.quantity-r.settled_quantity=v_qty AND COALESCE(r.quote_minor,r.price_minor)=v_quote;
 IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 SELECT LEAST(expires_at,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)) INTO v_due FROM frontier_trade_requests WHERE id=v_req;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at) VALUES(p_id,v_req,v_company,v_bank,v_quote,v_due);
 UPDATE frontier_market_commercial_contracts SET state='active' WHERE id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_market_company_dispatch(IN p_request CHAR(36),IN p_offer CHAR(36),IN p_contract CHAR(36),IN p_delivery CHAR(36),IN p_qty INT UNSIGNED,IN p_point TEXT,IN p_cycle VARCHAR(96))
operation: BEGIN
 DECLARE v_buyer VARCHAR(64);DECLARE v_item VARCHAR(48);DECLARE v_qty INT UNSIGNED;DECLARE v_quote BIGINT UNSIGNED;DECLARE v_due DATETIME;
 DECLARE v_seller VARCHAR(64);DECLARE v_bank BIGINT UNSIGNED;DECLARE v_price BIGINT UNSIGNED;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT r.buyer_id,r.item_id,r.quantity-r.settled_quantity,COALESCE(r.quote_minor,r.price_minor),r.expires_at
 INTO v_buyer,v_item,v_qty,v_quote,v_due FROM frontier_trade_requests r JOIN frontier_market_procurement p ON p.request_id=r.id
 WHERE r.id=p_request AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP() FOR UPDATE;
 IF v_buyer IS NULL OR p_qty<1 OR p_qty>250 OR p_qty>v_qty OR EXISTS(SELECT 1 FROM frontier_market_company_supply WHERE request_id=p_request AND cycle_key=p_cycle) THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 SELECT o.seller_id,o.seller_bank,o.unit_minor INTO v_seller,v_bank,v_price FROM frontier_trade_offers o JOIN fb_companies b ON b.id=o.seller_id AND b.status='active'
 JOIN fb_trade_routes x ON x.reference_id=o.id AND x.company_id=o.seller_id
 WHERE o.id=p_offer AND o.state='open' AND o.active_sale IS NULL AND o.expires_at>UTC_TIMESTAMP() AND o.item_id=v_item AND o.available>=p_qty AND o.unit_minor<=v_quote FOR UPDATE;
 IF v_seller IS NULL OR v_seller=v_buyer THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_trade_offers SET active_sale=p_delivery WHERE id=p_offer;
 UPDATE frontier_trade_requests SET active_contract=p_contract WHERE id=p_request;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery) VALUES(p_contract,p_request,v_seller,v_bank,v_price,LEAST(v_due,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),p_delivery);
 INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,retry_at) VALUES(p_delivery,p_contract,p_qty,UTC_TIMESTAMP());
 INSERT INTO frontier_market_company_supply(delivery_id,contract_id,request_id,offer_id,quantity,point_json,cycle_key) VALUES(p_delivery,p_contract,p_request,p_offer,p_qty,p_point,p_cycle);
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_market_company_release(IN p_delivery CHAR(36))
operation: BEGIN
 DECLARE v_offer CHAR(36);DECLARE v_qty INT UNSIGNED;DECLARE v_state VARCHAR(16);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT s.offer_id,s.quantity,d.state INTO v_offer,v_qty,v_state FROM frontier_market_company_supply s JOIN frontier_trade_deliveries d ON d.id=s.delivery_id
 WHERE s.delivery_id=p_delivery AND s.state='locked' AND d.state IN ('complete','rejected') FOR UPDATE;
 IF v_offer IS NULL THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_trade_offers SET state=IF(v_state='complete' AND available=v_qty,'closed','open'),available=available-IF(v_state='complete',v_qty,0),active_sale=NULL WHERE id=v_offer AND active_sale=p_delivery;
 IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_market_company_supply SET state='done' WHERE delivery_id=p_delivery;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;
-- Force new dynamic prices on next normal tick without changing historical contract prices.
UPDATE frontier_market_prices SET cycle_key='rebalance:v2';

ALTER TABLE fl_contracts MODIFY customer_type ENUM('character','company','market') NOT NULL;
CREATE TABLE IF NOT EXISTS frontier_market_freight (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 state ENUM('pending','arrived','lost') NOT NULL DEFAULT 'pending',
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 FOREIGN KEY(delivery_id) REFERENCES frontier_trade_deliveries(id)
) ENGINE=InnoDB;

DROP PROCEDURE IF EXISTS frontier_trade_contract_v1;
DELIMITER //
CREATE PROCEDURE frontier_trade_contract_v1(IN p_action VARCHAR(12), IN p_id CHAR(36),
    IN p_parent CHAR(36), IN p_actor VARCHAR(64), IN p_value BIGINT UNSIGNED, IN p_quote BIGINT UNSIGNED)
operation: BEGIN
    DECLARE v_request CHAR(36);
    DECLARE v_contract CHAR(36);
    DECLARE v_done INT UNSIGNED;
    DECLARE v_total INT UNSIGNED;
    DECLARE v_qty INT UNSIGNED;
    DECLARE v_spent BIGINT UNSIGNED;
    DECLARE v_unit BIGINT UNSIGNED;
    DECLARE v_budget BIGINT UNSIGNED;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    IF p_action = 'accept' THEN
        UPDATE frontier_trade_requests SET active_contract = p_id
        WHERE id = p_parent AND state = 'open' AND active_contract IS NULL AND buyer_id <> p_actor
          AND expires_at > UTC_TIMESTAMP() AND settled_quantity < quantity
          AND (p_quote = 0 OR COALESCE(quote_minor, price_minor) = p_quote);
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_contracts(id, request_id, seller_id, seller_bank, unit_minor, due_at)
        SELECT p_id, id, p_actor, p_value, COALESCE(quote_minor, price_minor), LEAST(expires_at, DATE_ADD(UTC_TIMESTAMP(), INTERVAL 12 HOUR))
        FROM frontier_trade_requests WHERE id = p_parent;
    ELSEIF p_action = 'deliver' THEN
        UPDATE frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id = c.request_id
        SET c.active_delivery = p_id
        WHERE c.id = p_parent AND c.seller_id = p_actor AND c.state = 'active'
          AND c.active_delivery IS NULL AND r.active_contract = c.id AND r.state = 'open'
          AND c.due_at > UTC_TIMESTAMP() AND r.expires_at > UTC_TIMESTAMP()
          AND p_value BETWEEN 1 AND r.quantity - r.settled_quantity;
        IF ROW_COUNT() <> 1 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        INSERT INTO frontier_trade_deliveries(id, contract_id, quantity,retry_at) VALUES(p_id,p_parent,p_value,UTC_TIMESTAMP());
    ELSEIF p_action IN ('complete','reject') THEN
        SELECT r.id, c.id, r.settled_quantity, r.quantity, d.quantity, r.spent_minor, c.unit_minor, r.budget_minor
        INTO v_request, v_contract, v_done, v_total, v_qty, v_spent, v_unit, v_budget
        FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id = d.contract_id
        JOIN frontier_trade_requests r ON r.id = c.request_id
        WHERE d.id = p_id AND c.active_delivery = d.id AND r.active_contract = c.id
          AND d.state = IF(p_action = 'complete','payment','stock') FOR UPDATE;
        IF v_request IS NULL THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
        IF p_action = 'complete' THEN
            SET v_done = v_done + v_qty, v_spent = v_spent + v_qty * v_unit;
        END IF;
        UPDATE frontier_trade_deliveries SET state = IF(p_action = 'complete','complete','rejected') WHERE id = p_id;
        UPDATE frontier_trade_contracts SET active_delivery = NULL,
          state = IF(v_done = v_total,'closed','active') WHERE id = v_contract;
        UPDATE frontier_trade_requests SET settled_quantity = v_done, spent_minor = v_spent, retry_at = UTC_TIMESTAMP(),
          active_contract = IF(v_done = v_total,NULL,v_contract),
          state = IF(v_done = v_total,IF(v_spent < v_budget,'refund','closed'),'open') WHERE id = v_request;
    ELSEIF p_action IN ('expire','cancel') THEN
        UPDATE frontier_trade_contracts c JOIN frontier_trade_requests r ON r.id = c.request_id
        SET c.state = IF(p_action='expire','expired','cancelled'), r.active_contract = NULL
        WHERE c.id = p_id AND c.state = 'active'
          AND ((p_action='expire' AND c.due_at <= UTC_TIMESTAMP())
            OR (p_action='cancel' AND p_actor IN (c.seller_id,r.buyer_id)))
          AND c.active_delivery IS NULL AND r.active_contract = c.id;
        IF ROW_COUNT() = 0 THEN ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation; END IF;
    ELSE
        ROLLBACK; SELECT 'unavailable' AS code; LEAVE operation;
    END IF;
    COMMIT;
    SELECT 'ok' AS code;
END//

DELIMITER ;

-- ===== frontier_market/sql/011_specialty.sql =====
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
 mode ENUM('listing','commission','counter') NOT NULL DEFAULT 'listing',
 deadline DATETIME(6) NULL,
 reputation_delta INT NOT NULL DEFAULT 0,
 goods_taken TINYINT UNSIGNED NOT NULL DEFAULT 0,
 state ENUM('open','pay','commission','goods','settle','refund','done','failed','cancelled') NOT NULL DEFAULT 'open',
 active_asset VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('open','pay','commission','goods','settle','refund') THEN asset_id ELSE NULL END) STORED,
 issue VARCHAR(200) NULL,
 created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 matched_at DATETIME(6) NULL,
 completed_at DATETIME(6) NULL,
 UNIQUE KEY ix_specialty_active_asset(active_asset),
 KEY ix_specialty_work(state,created_at),
 KEY ix_specialty_demand(region,category,matched_at),
 KEY ix_specialty_company(company,created_at)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS frontier_market_specialty_requests (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 request_day DATE NOT NULL,
 region VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 category ENUM('weapon','tool','horse') NOT NULL,
 slot_no INT UNSIGNED NOT NULL,
 batch_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 profile VARCHAR(48) NOT NULL,
 title VARCHAR(100) NOT NULL,
 min_quality INT UNSIGNED NOT NULL,
 min_condition INT UNSIGNED NOT NULL,
 min_rep INT UNSIGNED NOT NULL,
 amount INT UNSIGNED NOT NULL,
 expires_at DATETIME(6) NOT NULL,
 UNIQUE KEY ix_specialty_request_day(request_day,region,category,slot_no),
 KEY ix_specialty_request_board(region,expires_at),KEY ix_specialty_request_batch(batch_id)
) ENGINE=InnoDB;

-- ===== frontier_market/sql/012_performance.sql =====
-- Apply once with server stopped, after 011_specialty.sql. Safe to reapply.
-- MariaDB 10.4 compatible; all business/market history is retained.
CREATE TABLE IF NOT EXISTS frontier_business_receipt_queue (
 seq BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
 source_kind ENUM('delivery','sale','specialty') NOT NULL,
 reference_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 UNIQUE KEY ix_receipt_event(source_kind,reference_id)
) ENGINE=InnoDB;

DROP TRIGGER IF EXISTS frontier_perf_delivery_receipt;
DROP TRIGGER IF EXISTS frontier_perf_sale_receipt;
DROP TRIGGER IF EXISTS frontier_perf_specialty_receipt;
DELIMITER //
CREATE TRIGGER frontier_perf_delivery_receipt AFTER UPDATE ON frontier_trade_deliveries
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND OLD.state<>'complete' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('delivery',NEW.id);
 END IF;
END//
CREATE TRIGGER frontier_perf_sale_receipt AFTER UPDATE ON frontier_trade_sales
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND OLD.state<>'complete' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('sale',NEW.id);
 END IF;
END//
CREATE TRIGGER frontier_perf_specialty_receipt AFTER UPDATE ON frontier_market_specialty
FOR EACH ROW BEGIN
 IF NEW.state='done' AND OLD.state<>'done' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('specialty',NEW.id);
 END IF;
END//
DELIMITER ;

-- Populate only outstanding receipts from older transactions. New events are
-- persisted in the same SQL transaction as completion; no historical scans at runtime.
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'delivery',d.id FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id
 JOIN frontier_trade_requests r ON r.id=c.request_id
 LEFT JOIN fb_companies b ON b.id=r.buyer_id LEFT JOIN fb_companies s ON s.id=c.seller_id
 WHERE d.state='complete' AND (
 ((b.id IS NOT NULL OR LEFT(r.buyer_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(b.id IS NULL,'character','company') AND x.owner_id=r.buyer_id AND x.reference_id=CONCAT('trade:delivery:',d.id)))
 OR ((s.id IS NOT NULL OR LEFT(c.seller_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(s.id IS NULL,'character','company') AND x.owner_id=c.seller_id AND x.reference_id=CONCAT('trade:delivery:',d.id))));
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'sale',s.id FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id
 LEFT JOIN fb_companies b ON b.id=s.buyer_id LEFT JOIN fb_companies c ON c.id=o.seller_id
 WHERE s.state='complete' AND (
 ((b.id IS NOT NULL OR LEFT(s.buyer_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(b.id IS NULL,'character','company') AND x.owner_id=s.buyer_id AND x.reference_id=CONCAT('trade:sale:',s.id)))
 OR ((c.id IS NOT NULL OR LEFT(o.seller_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(c.id IS NULL,'character','company') AND x.owner_id=o.seller_id AND x.reference_id=CONCAT('trade:sale:',s.id))));
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'specialty',j.id FROM frontier_market_specialty j WHERE j.state='done'
 AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type='company' AND x.owner_id=j.company AND x.reference_id=CONCAT('market:specialty:',j.id));

ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_match(state,item_id,active_sale,expires_at,unit_minor);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_region(market_id,item_id,state,active_sale,expires_at);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_request_region(market_id,item_id,state,active_contract,expires_at);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_request_match(state,active_contract,expires_at,item_id);
ALTER TABLE frontier_trade_deliveries ADD INDEX IF NOT EXISTS ix_perf_delivery_claim(contract_id,state,claimed_at);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_work(state,id);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_expiry(state,deadline);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_company_state(company,state);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_wallet(buyer_bank,state);
ALTER TABLE fb_receipts ADD INDEX IF NOT EXISTS ix_perf_receipt_view(owner_type,owner_id,hidden,created);
ALTER TABLE fb_companies ADD INDEX IF NOT EXISTS ix_perf_business_tax(status,next_tax);
ALTER TABLE fb_companies ADD INDEX IF NOT EXISTS ix_perf_business_dividend(status,next_dividend);
ALTER TABLE fb_licenses ADD INDEX IF NOT EXISTS ix_perf_license_tax(active,next_tax);
ALTER TABLE fb_proposals ADD INDEX IF NOT EXISTS ix_perf_proposal_expiry(status,expires);
ALTER TABLE frontier_inventory_containers ADD INDEX IF NOT EXISTS ix_perf_ground_expiry(kind,expires_at);

-- ===== frontier_market/sql/013_delivery_queue.sql =====
-- Apply with FXServer stopped, after 012_performance.sql.
-- Preserve all deliveries, transactions and receipts. Queue is a derived projection.
CREATE TABLE IF NOT EXISTS frontier_market_delivery_queue (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 KEY ix_market_delivery_queue_merchant(merchant,delivery_id)
) ENGINE=InnoDB;

DROP TRIGGER IF EXISTS frontier_market_queue_delivery_update;
DROP TRIGGER IF EXISTS frontier_market_queue_freight_insert;
DELIMITER //
CREATE TRIGGER frontier_market_queue_delivery_update AFTER UPDATE ON frontier_trade_deliveries
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND NEW.claimed_at IS NULL
 AND (OLD.state<>'complete' OR OLD.claimed_at IS NOT NULL) THEN
  INSERT IGNORE INTO frontier_market_delivery_queue(delivery_id,merchant)
  SELECT NEW.id,p.merchant FROM frontier_trade_contracts c
  JOIN frontier_market_procurement p ON p.request_id=c.request_id
  JOIN frontier_trade_requests r ON r.id=c.request_id AND r.buyer_id=p.merchant
  WHERE c.id=NEW.contract_id
  AND NOT EXISTS(SELECT 1 FROM frontier_market_freight f WHERE f.delivery_id=NEW.id);
 ELSEIF NEW.claimed_at IS NOT NULL OR NEW.state<>'complete' THEN
  IF OLD.state='complete' AND OLD.claimed_at IS NULL THEN
   DELETE FROM frontier_market_delivery_queue WHERE delivery_id=NEW.id;
  END IF;
 END IF;
END//
CREATE TRIGGER frontier_market_queue_freight_insert AFTER INSERT ON frontier_market_freight
FOR EACH ROW BEGIN
 DELETE FROM frontier_market_delivery_queue WHERE delivery_id=NEW.delivery_id;
END//
DELIMITER ;

-- Reconcile pre-upgrade unclaimed deliveries only; never reset a delivery.
DELETE q FROM frontier_market_delivery_queue q
 LEFT JOIN frontier_trade_deliveries d ON d.id=q.delivery_id
 LEFT JOIN frontier_market_freight f ON f.delivery_id=q.delivery_id
 WHERE d.id IS NULL OR d.state<>'complete' OR d.claimed_at IS NOT NULL OR f.id IS NOT NULL;
INSERT IGNORE INTO frontier_market_delivery_queue(delivery_id,merchant)
 SELECT d.id,p.merchant FROM frontier_trade_deliveries d
 JOIN frontier_trade_contracts c ON c.id=d.contract_id
 JOIN frontier_market_procurement p ON p.request_id=c.request_id
 JOIN frontier_trade_requests r ON r.id=c.request_id AND r.buyer_id=p.merchant
 LEFT JOIN frontier_market_freight f ON f.delivery_id=d.id
 WHERE d.state='complete' AND d.claimed_at IS NULL AND f.id IS NULL;

ALTER TABLE fb_storage_audit ADD INDEX IF NOT EXISTS ix_perf_audit_company_created(company_id,created,request_id,actor);
ALTER TABLE frontier_trade_deliveries ADD INDEX IF NOT EXISTS ix_perf_pending_claim(state,claimed_at,id);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_open_expiry(state,expires_at,id);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_seller(seller_id,expires_at,id);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_open(state,expires_at,id);

-- ===== frontier_market/sql/099_economy_v3.sql =====
-- Economy V3: apply after all V2 migrations and inventory 099, server stopped.
CREATE TABLE IF NOT EXISTS frontier_market_auctions (
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 stage ENUM('prepare','open','award','closed') NOT NULL,
 due_at DATETIME NOT NULL,
 close_at DATETIME NOT NULL,
 award_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
 winner VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
 winning_price BIGINT UNSIGNED NULL,
 KEY ix_auction_due(stage,due_at,request_id),
 FOREIGN KEY(request_id) REFERENCES frontier_trade_requests(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_bids (
 request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 seller_bank BIGINT UNSIGNED NOT NULL,
 kind ENUM('npc','character','company') NOT NULL,
 price BIGINT UNSIGNED NOT NULL,
 submitted DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
 PRIMARY KEY(request_id,seller), KEY ix_auction_rank(request_id,price,submitted,seller),
 FOREIGN KEY(request_id) REFERENCES frontier_market_auctions(request_id),
 CHECK(price>0)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_v3_suppliers (
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 cost_minor INT UNSIGNED NOT NULL, reserve_qty INT UNSIGNED NOT NULL DEFAULT 0,
 chance_pct INT UNSIGNED NOT NULL,
 PRIMARY KEY(item_id,merchant)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_bulk_transit (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 FOREIGN KEY(delivery_id) REFERENCES frontier_trade_deliveries(id)
) ENGINE=InnoDB;
-- Existing unassigned requests become auctions once; active contracts survive.
INSERT IGNORE INTO frontier_market_auctions(request_id,stage,due_at,close_at)
 SELECT id,'prepare',UTC_TIMESTAMP(),LEAST(DATE_SUB(expires_at,INTERVAL 1 SECOND),DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 MINUTE))
 FROM frontier_trade_requests WHERE state='open' AND active_contract IS NULL AND expires_at>UTC_TIMESTAMP();
DROP TRIGGER IF EXISTS frontier_auction_guard;
DROP TRIGGER IF EXISTS frontier_auction_publish;
DROP PROCEDURE IF EXISTS frontier_auction_prepare;
DROP PROCEDURE IF EXISTS frontier_auction_bid;
DROP PROCEDURE IF EXISTS frontier_auction_close;
DELIMITER //
CREATE TRIGGER frontier_auction_guard BEFORE UPDATE ON frontier_trade_requests FOR EACH ROW
BEGIN
 IF OLD.active_contract IS NULL AND NEW.active_contract IS NOT NULL
 AND EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=OLD.id AND (stage<>'award' OR NOT(award_id <=> NEW.active_contract))) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Auction must award this contract first';
 END IF;
END//
CREATE TRIGGER frontier_auction_publish AFTER UPDATE ON frontier_trade_requests FOR EACH ROW
BEGIN
 IF NEW.state='open' AND NEW.active_contract IS NULL AND (OLD.state='funding' OR OLD.active_contract IS NOT NULL) THEN
  DELETE FROM frontier_market_bids WHERE request_id=NEW.id;
  INSERT INTO frontier_market_auctions(request_id,stage,due_at,close_at)
   VALUES(NEW.id,'prepare',UTC_TIMESTAMP(),LEAST(DATE_SUB(NEW.expires_at,INTERVAL 1 SECOND),GREATEST(DATE_ADD(UTC_TIMESTAMP(),INTERVAL 5 MINUTE),LEAST(COALESCE(NEW.next_quote_at,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 MINUTE)),DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)))))
   ON DUPLICATE KEY UPDATE stage='prepare',due_at=UTC_TIMESTAMP(),close_at=LEAST(DATE_SUB(NEW.expires_at,INTERVAL 1 SECOND),DATE_ADD(UTC_TIMESTAMP(),INTERVAL 30 MINUTE)),award_id=NULL,winner=NULL,winning_price=NULL;
 END IF;
END//
CREATE PROCEDURE frontier_auction_prepare(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_item VARCHAR(48);DECLARE v_buyer VARCHAR(64);DECLARE v_cap BIGINT UNSIGNED;DECLARE v_qty INT UNSIGNED;DECLARE v_state VARCHAR(16);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT item_id,buyer_id,price_minor,quantity-settled_quantity,state INTO v_item,v_buyer,v_cap,v_qty,v_state
 FROM frontier_trade_requests WHERE id=p_id FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=p_id AND stage='prepare') THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 IF v_state<>'open' OR v_qty<1 THEN UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 INSERT IGNORE INTO frontier_market_bids(request_id,seller,seller_bank,kind,price)
 SELECT p_id,s.merchant,a.id,'npc',CEIL(s.cost_minor*(1.10+MOD(CRC32(CONCAT(p_id,s.merchant,'price')),31)/100))
 FROM frontier_market_v3_suppliers s
 JOIN frontier_stock_quantities q ON q.container_id=CONCAT('mkt_',s.merchant) AND q.item_id=s.item_id
 JOIN frontier_economy_accounts a ON a.owner_type='market_merchant' AND a.owner_id=s.merchant AND a.account_type='bank' AND a.currency='USD'
 WHERE s.item_id=v_item AND s.merchant<>v_buyer AND q.quantity-q.reserved>=v_qty+s.reserve_qty
 AND MOD(CRC32(CONCAT(p_id,s.merchant,'chance')),100)<s.chance_pct
 AND CEIL(s.cost_minor*(1.10+MOD(CRC32(CONCAT(p_id,s.merchant,'price')),31)/100))<=v_cap;
 UPDATE frontier_market_auctions SET stage='open',due_at=close_at WHERE request_id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_auction_bid(IN p_id CHAR(36),IN p_seller VARCHAR(64),IN p_bank BIGINT UNSIGNED,IN p_kind VARCHAR(12),IN p_price BIGINT UNSIGNED)
proc: BEGIN
 DECLARE v_cap BIGINT UNSIGNED;DECLARE v_buyer VARCHAR(64);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT price_minor,buyer_id INTO v_cap,v_buyer FROM frontier_trade_requests WHERE id=p_id AND state='open' AND active_contract IS NULL AND expires_at>UTC_TIMESTAMP() FOR UPDATE;
 IF v_cap IS NULL OR p_price<1 OR p_price>v_cap OR p_seller=v_buyer OR p_kind NOT IN ('character','company')
 OR NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=p_id AND stage IN ('prepare','open') AND close_at>UTC_TIMESTAMP())
 OR NOT EXISTS(SELECT 1 FROM frontier_economy_accounts WHERE id=p_bank AND owner_id=p_seller AND owner_type=IF(p_kind='company','business','character') AND account_type='bank' AND currency='USD') THEN
  ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_market_bids(request_id,seller,seller_bank,kind,price)
 VALUES(p_id,p_seller,p_bank,p_kind,p_price) ON DUPLICATE KEY UPDATE seller_bank=VALUES(seller_bank),price=LEAST(price,VALUES(price));
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_auction_close(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_item VARCHAR(48);DECLARE v_buyer VARCHAR(64);DECLARE v_cap BIGINT UNSIGNED;DECLARE v_qty INT UNSIGNED;
 DECLARE v_bank BIGINT UNSIGNED;DECLARE v_due DATETIME;DECLARE v_seller VARCHAR(64);DECLARE v_sbank BIGINT UNSIGNED;
 DECLARE v_kind VARCHAR(12);DECLARE v_price BIGINT UNSIGNED;DECLARE v_contract CHAR(36);DECLARE v_delivery CHAR(36);
 DECLARE v_percent INT;DECLARE v_rep INT;DECLARE v_revision INT;DECLARE v_grams INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT item_id,buyer_id,price_minor,quantity-settled_quantity,bank_id,expires_at INTO v_item,v_buyer,v_cap,v_qty,v_bank,v_due
 FROM frontier_trade_requests WHERE id=p_id AND state='open' AND active_contract IS NULL AND expires_at>UTC_TIMESTAMP() FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=p_id AND stage='open' AND close_at<=UTC_TIMESTAMP()) THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 IF v_buyer IS NULL THEN UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 SELECT b.seller,b.seller_bank,b.kind,b.price INTO v_seller,v_sbank,v_kind,v_price
 FROM frontier_market_bids b JOIN frontier_economy_accounts a ON a.id=b.seller_bank AND a.owner_id=b.seller AND a.currency='USD' AND a.account_type='bank'
 LEFT JOIN frontier_stock_quantities q ON q.container_id=CONCAT('mkt_',b.seller) AND q.item_id=v_item
 LEFT JOIN frontier_market_v3_suppliers s ON s.merchant=b.seller AND s.item_id=v_item
 LEFT JOIN fb_companies c ON c.id=b.seller
 WHERE b.request_id=p_id AND b.price<=v_cap AND b.seller<>v_buyer
 AND ((b.kind='npc' AND a.owner_type='market_merchant' AND q.quantity-q.reserved>=v_qty+s.reserve_qty)
 OR (b.kind='character' AND a.owner_type='character')
 OR (b.kind='company' AND a.owner_type='business' AND c.status='active' AND a.balance_minor>=CEIL(v_qty*b.price*0.05)))
 ORDER BY b.price,b.submitted,b.seller LIMIT 1;
 IF v_seller IS NULL THEN
  UPDATE frontier_trade_requests SET state='refund',retry_at=UTC_TIMESTAMP(),attempts=0 WHERE id=p_id;
  UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SET v_contract=LOWER(UUID());
 IF v_kind='npc' THEN
  -- The container revision lock serializes this stock debit with mixed inventory commits.
  SELECT revision INTO v_revision FROM frontier_inventory_containers WHERE id=CONCAT('mkt_',v_seller) FOR UPDATE;
  SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_item AND max_stack>1;
  IF v_revision IS NULL OR v_grams IS NULL OR v_qty*v_grams>100000000 THEN
   DELETE FROM frontier_market_bids WHERE request_id=p_id AND seller=v_seller;COMMIT;SELECT 'retry' AS code;LEAVE proc;
  END IF;
  UPDATE frontier_stock_quantities q JOIN frontier_market_v3_suppliers s ON s.merchant=v_seller AND s.item_id=q.item_id
   SET q.quantity=q.quantity-v_qty WHERE q.container_id=CONCAT('mkt_',v_seller) AND q.item_id=v_item AND q.quantity-q.reserved>=v_qty+s.reserve_qty;
  IF ROW_COUNT()<>1 THEN DELETE FROM frontier_market_bids WHERE request_id=p_id AND seller=v_seller;COMMIT;SELECT 'retry' AS code;LEAVE proc;END IF;
  UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=CONCAT('mkt_',v_seller);
  SET v_delivery=LOWER(UUID());
 END IF;
 UPDATE frontier_market_auctions SET stage='award',award_id=v_contract,winner=v_seller,winning_price=v_price,due_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL 15 SECOND) WHERE request_id=p_id;
 UPDATE frontier_trade_requests SET quote_minor=v_price WHERE id=p_id;
 IF v_kind='company' THEN
  SELECT GREATEST(0,LEAST(100,50+COALESCE(SUM(delta),0))) INTO v_rep FROM frontier_market_commercial_contracts WHERE company=v_seller AND state='done';
  SET v_percent=CASE WHEN v_rep>=90 THEN 5 WHEN v_rep>=75 THEN 10 WHEN v_rep>=50 THEN 15 WHEN v_rep>=25 THEN 25 ELSE 40 END;
  INSERT INTO frontier_market_commercial_contracts(id,request_id,company,seller_bank,buyer_bank,quantity,unit_minor,deposit,percent,state)
   VALUES(v_contract,p_id,v_seller,v_sbank,v_bank,v_qty,v_price,GREATEST(1,CEIL(v_qty*v_price*v_percent/100)),v_percent,'fund');
 ELSE
  UPDATE frontier_trade_requests SET active_contract=v_contract WHERE id=p_id;
  INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at,active_delivery)
   VALUES(v_contract,p_id,v_seller,v_sbank,v_price,LEAST(v_due,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)),v_delivery);
  IF v_kind='npc' THEN
   INSERT INTO frontier_trade_deliveries(id,contract_id,quantity,state,retry_at) VALUES(v_delivery,v_contract,v_qty,'payment',UTC_TIMESTAMP());
   INSERT INTO frontier_market_supply(delivery_id,contract_id,request_id,cycle_key,supplier,source_kind,item_id,quantity,unit_minor)
    VALUES(v_delivery,v_contract,p_id,CONCAT('auction:',v_contract),v_seller,'local',v_item,v_qty,v_price);
   INSERT INTO frontier_market_bulk_transit(delivery_id) VALUES(v_delivery);
   INSERT INTO frontier_inventory_containers(id,kind,slot_limit,weight_limit) VALUES(CONCAT('mkt_transit_',v_delivery),'storage',200,100000000);
   INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(CONCAT('mkt_transit_',v_delivery),v_item,v_qty);
  END IF;
  UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;
 END IF;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

CREATE TABLE IF NOT EXISTS frontier_market_v3_tasks (
 task_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 kind VARCHAR(20) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 subject VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 due_at BIGINT UNSIGNED NOT NULL,
 interval_seconds INT UNSIGNED NOT NULL,
 next_attempt BIGINT UNSIGNED NOT NULL DEFAULT 0,
 KEY ix_v3_due(due_at,task_key)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_market_v3_demand (
 cycle_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 region VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 PRIMARY KEY(cycle_key,region)
) ENGINE=InnoDB;
ALTER TABLE frontier_market_manufacture ADD COLUMN IF NOT EXISTS due_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 ADD INDEX IF NOT EXISTS ix_manufacture_due(state,due_at,id);
-- Existing funded company intents from V2 can still finish when no auction exists.
DROP PROCEDURE IF EXISTS frontier_market_commercial_accept;
DELIMITER //
CREATE PROCEDURE frontier_market_commercial_accept(IN p_id CHAR(36))
operation: BEGIN
 DECLARE v_req CHAR(36);DECLARE v_company VARCHAR(64);DECLARE v_bank BIGINT UNSIGNED;DECLARE v_quote BIGINT UNSIGNED;
 DECLARE v_qty INT UNSIGNED;DECLARE v_due DATETIME;DECLARE v_deposit BIGINT UNSIGNED;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT j.request_id,j.company,j.seller_bank,j.unit_minor,j.quantity,j.deposit INTO v_req,v_company,v_bank,v_quote,v_qty,v_deposit
 FROM frontier_market_commercial_contracts j WHERE j.id=p_id AND j.state='accept' FOR UPDATE;
 IF v_req IS NULL THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 IF NOT EXISTS(SELECT 1 FROM frontier_economy_operations o JOIN frontier_economy_ledger l ON l.operation_id=o.id WHERE o.actor='trade:escrow' AND o.request_key=CONCAT(p_id,':fund') AND o.completed=1 AND l.account_id=v_bank AND l.entry_type='debit' AND l.amount_minor=v_deposit)
 OR NOT EXISTS(SELECT 1 FROM fb_companies WHERE id=v_company AND status='active') THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 UPDATE frontier_trade_requests r SET r.active_contract=p_id WHERE r.id=v_req AND (NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=v_req) OR EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=v_req AND stage='award' AND award_id=p_id)) AND r.state='open' AND r.active_contract IS NULL AND r.expires_at>UTC_TIMESTAMP()
 AND r.buyer_id<>v_company AND r.quantity-r.settled_quantity=v_qty AND COALESCE(r.quote_minor,r.price_minor)=v_quote;
 IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE operation;END IF;
 SELECT LEAST(expires_at,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 12 HOUR)) INTO v_due FROM frontier_trade_requests WHERE id=v_req;
 INSERT INTO frontier_trade_contracts(id,request_id,seller_id,seller_bank,unit_minor,due_at) VALUES(p_id,v_req,v_company,v_bank,v_quote,v_due);
 UPDATE frontier_market_commercial_contracts SET state='active' WHERE id=p_id;
 UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=v_req AND award_id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//

DELIMITER ;

-- Reserve inputs before a production completion is scheduled.
ALTER TABLE frontier_market_manufacture ADD COLUMN IF NOT EXISTS v3_reserved BOOLEAN NOT NULL DEFAULT FALSE,
 ADD COLUMN IF NOT EXISTS issue VARCHAR(128) NULL;
DROP PROCEDURE IF EXISTS frontier_market_plan_v3;
DROP PROCEDURE IF EXISTS frontier_market_finish_v3;
DELIMITER //
CREATE PROCEDURE frontier_market_plan_v3(IN p_id CHAR(36),IN p_merchant VARCHAR(48),IN p_cycle VARCHAR(96),
 IN p_recipe VARCHAR(48),IN p_inputs TEXT,IN p_item VARCHAR(48),IN p_qty INT UNSIGNED,IN p_batches INT UNSIGNED,IN p_delay INT UNSIGNED)
proc: BEGIN
 DECLARE v_keys TEXT;DECLARE v_item VARCHAR(48);DECLARE v_count INT;DECLARE v_i INT DEFAULT 0;DECLARE v_rev INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 IF NOT JSON_VALID(p_inputs) OR JSON_TYPE(p_inputs)<>'OBJECT' OR p_qty<1 OR p_qty>10000 OR p_batches<1 OR p_delay<1 THEN SELECT 'invalid_request' AS code;LEAVE proc;END IF;
 START TRANSACTION;
 SELECT revision INTO v_rev FROM frontier_inventory_containers WHERE id=CONCAT('mkt_',p_merchant) FOR UPDATE;
 IF v_rev IS NULL OR EXISTS(SELECT 1 FROM frontier_market_manufacture WHERE merchant=p_merchant AND (cycle_key=p_cycle OR state='pending')) THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 SET v_keys=JSON_KEYS(p_inputs);
 WHILE v_i<JSON_LENGTH(v_keys) DO
  SET v_item=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(p_inputs,CONCAT('$."',v_item,'"'));
  IF v_count IS NULL OR v_count<1 OR v_count>10000 OR v_item=p_item THEN ROLLBACK;SELECT 'invalid_request' AS code;LEAVE proc;END IF;
  UPDATE frontier_stock_quantities SET reserved=reserved+v_count
   WHERE container_id=CONCAT('mkt_',p_merchant) AND item_id=v_item AND quantity-reserved>=v_count;
  IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'insufficient_stock' AS code;LEAVE proc;END IF;
  SET v_i=v_i+1;
 END WHILE;
 INSERT INTO frontier_market_manufacture(id,merchant,cycle_key,recipe,inputs_json,item_id,quantity,batches,due_at,v3_reserved)
  VALUES(p_id,p_merchant,p_cycle,p_recipe,p_inputs,p_item,p_qty,p_batches,DATE_ADD(UTC_TIMESTAMP(),INTERVAL p_delay SECOND),TRUE);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=CONCAT('mkt_',p_merchant);
 COMMIT;SELECT 'ok' AS code;
END//
CREATE PROCEDURE frontier_market_finish_v3(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_merchant VARCHAR(48);DECLARE v_inputs TEXT;DECLARE v_item VARCHAR(48);DECLARE v_output VARCHAR(48);DECLARE v_qty INT;
 DECLARE v_keys TEXT;DECLARE v_count INT;DECLARE v_i INT DEFAULT 0;DECLARE v_weight BIGINT;DECLARE v_limit BIGINT;DECLARE v_grams INT;DECLARE v_consumed BIGINT DEFAULT 0;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT merchant,inputs_json,item_id,quantity INTO v_merchant,v_inputs,v_output,v_qty FROM frontier_market_manufacture
  WHERE id=p_id AND state='pending' AND v3_reserved=TRUE AND due_at<=UTC_TIMESTAMP() FOR UPDATE;
 IF v_merchant IS NULL THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 SELECT weight_limit INTO v_limit FROM frontier_inventory_containers WHERE id=CONCAT('mkt_',v_merchant) FOR UPDATE;
 SELECT COALESCE(SUM(s.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities s JOIN frontier_inventory_items i ON i.id=s.item_id WHERE s.container_id=CONCAT('mkt_',v_merchant);
 SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_output AND max_stack>1;
 SET v_keys=JSON_KEYS(v_inputs);
 WHILE v_i<JSON_LENGTH(v_keys) DO
  SET v_item=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(v_inputs,CONCAT('$."',v_item,'"'));
  SET v_consumed=v_consumed+v_count*(SELECT grams FROM frontier_inventory_items WHERE id=v_item);
  SET v_i=v_i+1;
 END WHILE;
 IF v_grams IS NULL OR v_limit IS NULL OR v_weight-v_consumed+v_qty*v_grams>v_limit THEN
  -- Keep the reservation and retry only this completion, not every recipe.
  UPDATE frontier_market_manufacture SET due_at=DATE_ADD(UTC_TIMESTAMP(),INTERVAL 300 SECOND),issue='Output capacity unavailable' WHERE id=p_id;
  COMMIT;SELECT 'deferred' AS code;LEAVE proc;
 END IF;
 SET v_i=0;
 WHILE v_i<JSON_LENGTH(v_keys) DO
  SET v_item=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(v_inputs,CONCAT('$."',v_item,'"'));
  UPDATE frontier_stock_quantities SET quantity=quantity-v_count,reserved=reserved-v_count WHERE container_id=CONCAT('mkt_',v_merchant) AND item_id=v_item AND reserved>=v_count AND quantity>=v_count;
  IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'reservation_mismatch' AS code;LEAVE proc;END IF;
  SET v_i=v_i+1;
 END WHILE;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(CONCAT('mkt_',v_merchant),v_output,v_qty)
 ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=CONCAT('mkt_',v_merchant);
 UPDATE frontier_market_manufacture SET state='done',issue=NULL WHERE id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_market/sql/100_auction_rivalry.sql =====
-- Economy V3 competitive NPC bidding. Apply once after 099_economy_v3.sql.
-- No balance, inventory, expiry or existing bids are reset.
ALTER TABLE frontier_market_auctions ADD COLUMN IF NOT EXISTS rivalry_round TINYINT UNSIGNED NOT NULL DEFAULT 0;
DROP PROCEDURE IF EXISTS frontier_auction_prepare;
DROP PROCEDURE IF EXISTS frontier_auction_rivalry;
DELIMITER //
CREATE PROCEDURE frontier_auction_prepare(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_item VARCHAR(48);DECLARE v_buyer VARCHAR(64);DECLARE v_cap BIGINT UNSIGNED;DECLARE v_qty INT UNSIGNED;DECLARE v_state VARCHAR(16);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 SELECT item_id,buyer_id,price_minor,quantity-settled_quantity,state INTO v_item,v_buyer,v_cap,v_qty,v_state
 FROM frontier_trade_requests WHERE id=p_id FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM frontier_market_auctions WHERE request_id=p_id AND stage='prepare') THEN ROLLBACK;SELECT 'unavailable' AS code;LEAVE proc;END IF;
 IF v_state<>'open' OR v_qty<1 THEN UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 INSERT IGNORE INTO frontier_market_bids(request_id,seller,seller_bank,kind,price)
 SELECT p_id,s.merchant,a.id,'npc',LEAST(v_cap,CEIL(s.cost_minor*(1.10+MOD(CRC32(CONCAT(p_id,s.merchant,'price')),31)/100)))
 FROM frontier_market_v3_suppliers s
 JOIN frontier_stock_quantities q ON q.container_id=CONVERT(CONCAT('mkt_',s.merchant) USING ascii) COLLATE ascii_bin AND q.item_id=s.item_id
 JOIN frontier_economy_accounts a ON a.owner_type='market_merchant' AND a.owner_id=s.merchant AND a.account_type='bank' AND a.currency='USD'
 WHERE s.item_id=v_item AND s.merchant<>v_buyer AND q.quantity-q.reserved>=v_qty+s.reserve_qty
 AND MOD(CRC32(CONCAT(p_id,s.merchant,'chance')),100)<s.chance_pct
 AND CEIL(s.cost_minor*1.05)<=v_cap;
 UPDATE frontier_market_auctions SET stage='open',rivalry_round=0,
 due_at=CASE WHEN TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),close_at)>=180
 THEN TIMESTAMPADD(SECOND,FLOOR(TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),close_at)/3),UTC_TIMESTAMP())
 ELSE close_at END WHERE request_id=p_id;
 COMMIT;SELECT 'ok' AS code;
END//

CREATE PROCEDURE frontier_auction_rivalry(IN p_id CHAR(36))
proc: BEGIN
 DECLARE v_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_buyer VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_cap BIGINT UNSIGNED; DECLARE v_qty INT UNSIGNED;
 DECLARE v_close DATETIME; DECLARE v_due DATETIME; DECLARE v_round INT;
 DECLARE v_best BIGINT UNSIGNED; DECLARE v_target BIGINT UNSIGNED;
 DECLARE v_seller VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_bank BIGINT UNSIGNED; DECLARE v_price BIGINT UNSIGNED;
 DECLARE v_changed INT DEFAULT 0;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 -- Same lock order as prepare, bid and close. A player cannot race the
 -- leading-price calculation or change a bid while we select a rival.
 SELECT item_id,buyer_id,price_minor,quantity-settled_quantity
 INTO v_item,v_buyer,v_cap,v_qty FROM frontier_trade_requests
 WHERE id=p_id AND state='open' AND active_contract IS NULL AND expires_at>UTC_TIMESTAMP() FOR UPDATE;
 SELECT close_at,due_at,rivalry_round INTO v_close,v_due,v_round
 FROM frontier_market_auctions WHERE request_id=p_id AND stage='open' FOR UPDATE;
 IF v_close IS NULL OR v_due>UTC_TIMESTAMP() OR v_close<=UTC_TIMESTAMP() THEN
  ROLLBACK;SELECT 'unavailable' AS code,0 AS counterbids;LEAVE proc;
 END IF;
 IF v_buyer IS NULL OR v_qty<1 THEN
  UPDATE frontier_market_auctions SET stage='closed' WHERE request_id=p_id;
  COMMIT;SELECT 'ok' AS code,0 AS counterbids;LEAVE proc;
 END IF;
 -- Never snipe in the final minute, even after a delayed scheduler pass.
 IF v_round>=2 OR TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),v_close)<60 THEN
  UPDATE frontier_market_auctions SET due_at=close_at,rivalry_round=2 WHERE request_id=p_id;
  COMMIT;SELECT 'ok' AS code,0 AS counterbids;LEAVE proc;
 END IF;
 SELECT MIN(price) INTO v_best FROM frontier_market_bids WHERE request_id=p_id;
 SET v_target=IF(v_best IS NULL,v_cap,GREATEST(0,CAST(v_best AS SIGNED)-GREATEST(1,FLOOR(v_best*0.02))));
 -- At most ONE challenger per round. Existing leaders cannot outbid
 -- themselves; a new supplier may enter if it has enough stock now.
 -- Different suppliers accept different minimum margins (5-12%).
 SELECT s.merchant,a.id,IF(v_best IS NULL,LEAST(v_cap,CEIL(s.cost_minor*1.15)),v_target)
 INTO v_seller,v_bank,v_price
 FROM frontier_market_v3_suppliers s
 JOIN frontier_stock_quantities q ON q.container_id=CONVERT(CONCAT('mkt_',s.merchant) USING ascii) COLLATE ascii_bin AND q.item_id=s.item_id
 JOIN frontier_economy_accounts a ON a.owner_type='market_merchant' AND a.owner_id=s.merchant AND a.account_type='bank' AND a.currency='USD'
 LEFT JOIN frontier_market_bids b ON b.request_id=p_id AND b.seller=s.merchant
 WHERE s.item_id=v_item AND s.merchant<>v_buyer AND q.quantity-q.reserved>=v_qty+s.reserve_qty
 AND v_target>=CEIL(s.cost_minor*(1.05+MOD(CRC32(CONCAT(p_id,s.merchant,'margin')),8)/100))
 AND (b.price IS NULL OR (b.kind='npc' AND b.price>v_best AND b.price>v_target))
 AND MOD(CRC32(CONCAT(p_id,s.merchant,'rival',v_round)),100)<IF(b.price IS NULL,LEAST(70,s.chance_pct),LEAST(90,s.chance_pct))
 ORDER BY CRC32(CONCAT(p_id,s.merchant,'rank',v_round)),s.merchant LIMIT 1;
 IF v_seller IS NOT NULL AND v_price>0 THEN
  INSERT INTO frontier_market_bids(request_id,seller,seller_bank,kind,price,submitted)
   VALUES(p_id,v_seller,v_bank,'npc',v_price,UTC_TIMESTAMP(6))
   ON DUPLICATE KEY UPDATE seller_bank=VALUES(seller_bank),submitted=VALUES(submitted),price=LEAST(price,VALUES(price));
  SET v_changed=1;
 END IF;
 UPDATE frontier_market_auctions
 SET rivalry_round=v_round+1,
 due_at=CASE WHEN v_round=0 AND TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),v_close)>=180
 THEN TIMESTAMPADD(SECOND,FLOOR(TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),v_close)/2),UTC_TIMESTAMP())
 ELSE close_at END
 WHERE request_id=p_id;
 COMMIT;SELECT 'ok' AS code,v_changed AS counterbids;
END//
DELIMITER ;
-- Give still-open auctions a chance to participate, only before any round ran.
UPDATE frontier_market_auctions
 SET due_at=TIMESTAMPADD(SECOND,FLOOR(TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),close_at)/3),UTC_TIMESTAMP())
 WHERE stage='open' AND rivalry_round=0 AND due_at=close_at
 AND TIMESTAMPDIFF(SECOND,UTC_TIMESTAMP(),close_at)>=180;

-- ===== frontier_jobs/sql/001_jobs.sql =====
CREATE TABLE IF NOT EXISTS frontier_jobs_contracts (
 id CHAR(36) PRIMARY KEY,
 kind VARCHAR(16) NOT NULL,
 state VARCHAR(24) NOT NULL,
 company VARCHAR(64) NULL,
 poster VARCHAR(64) NOT NULL,
 employer VARCHAR(80) NOT NULL,
 title VARCHAR(80) NOT NULL,
 description VARCHAR(500) NOT NULL,
 town VARCHAR(32) NULL,
 template VARCHAR(32) NULL,
 item VARCHAR(48) NULL,
 quantity INT UNSIGNED NOT NULL DEFAULT 0,
 loan VARCHAR(48) NULL,
 wants_loan TINYINT NOT NULL DEFAULT 0,
 reward INT UNSIGNED NOT NULL DEFAULT 0,
 company_bank BIGINT UNSIGNED NULL,
 worker VARCHAR(64) NULL,
 worker_bank BIGINT UNSIGNED NULL,
 worker_name VARCHAR(120) NULL,
 created BIGINT UNSIGNED NOT NULL,
 expires BIGINT UNSIGNED NOT NULL,
 receipt VARCHAR(64) NULL,
 KEY jobs_public(kind,state,expires),
 KEY jobs_worker(worker,state),
 KEY jobs_company(company,state),
 KEY jobs_quota(template,created)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS frontier_jobs_applications (
 posting CHAR(36) NOT NULL,
 character_id VARCHAR(64) NOT NULL,
 name VARCHAR(120) NOT NULL,
 message VARCHAR(500) NOT NULL,
 state VARCHAR(16) NOT NULL DEFAULT 'pending',
 created BIGINT UNSIGNED NOT NULL,
 PRIMARY KEY(posting,character_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ===== frontier_jobs/sql/002_employment_v2.sql =====
-- Employment V2 pilot, apply after Economy V3 / auction rivalry.
CREATE TABLE IF NOT EXISTS frontier_employment_contracts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 profession VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 position_id VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 kind ENUM('permanent','temporary') NOT NULL,
 state ENUM('hired','resigning','resigned','completed','cancelled') NOT NULL DEFAULT 'hired',
 hourly INT UNSIGNED NOT NULL, quality INT UNSIGNED NOT NULL,
 quota INT UNSIGNED NOT NULL DEFAULT 0, reward INT UNSIGNED NOT NULL DEFAULT 0,
 units INT UNSIGNED NOT NULL DEFAULT 0, work_seconds BIGINT UNSIGNED NOT NULL DEFAULT 0,
 earned BIGINT UNSIGNED NOT NULL DEFAULT 0, penalty INT UNSIGNED NOT NULL DEFAULT 0,
 created BIGINT UNSIGNED NOT NULL,
 current_key VARCHAR(140) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('hired','resigning') THEN CONCAT(worker,':',employer,':',kind) ELSE NULL END) STORED,
 UNIQUE KEY ix_employment_contract(current_key),KEY ix_employment_worker(worker,state),KEY ix_employment_vacancy(employer,position_id,state),KEY ix_employment_contract_due(state,kind,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_shifts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 bank_id BIGINT UNSIGNED NOT NULL, cash_id BIGINT UNSIGNED NOT NULL,
 state ENUM('funding','active','paying','refunding','done','cancelled') NOT NULL DEFAULT 'funding',
 budget INT UNSIGNED NOT NULL, hourly INT UNSIGNED NOT NULL, bonus INT UNSIGNED NOT NULL DEFAULT 0,
 work_seconds INT UNSIGNED NOT NULL DEFAULT 0, units INT UNSIGNED NOT NULL DEFAULT 0,
 payout INT UNSIGNED NOT NULL DEFAULT 0,
 started BIGINT UNSIGNED NOT NULL,last_action BIGINT UNSIGNED NOT NULL,
 next_attempt BIGINT UNSIGNED NOT NULL DEFAULT 0,
 active_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('funding','active','paying','refunding') THEN worker ELSE NULL END) STORED,
 UNIQUE KEY ix_employment_active(active_worker), KEY ix_employment_recovery(state,next_attempt),
 FOREIGN KEY(contract_id) REFERENCES frontier_employment_contracts(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_reputation (
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 rating INT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(worker,employer)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_harvests (
 claim_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL, bonus INT UNSIGNED NOT NULL,
 created BIGINT UNSIGNED NOT NULL,
 KEY ix_employment_supply(merchant,item_id,created),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_harvest;
DELIMITER //
CREATE PROCEDURE frontier_employment_harvest(
 IN p_claim CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_count INT UNSIGNED,IN p_bonus INT UNSIGNED,IN p_at BIGINT UNSIGNED)
proc: BEGIN
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_state VARCHAR(12);DECLARE v_prof VARCHAR(24);
 DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;DECLARE v_seconds INT;
 DECLARE v_last BIGINT;DECLARE v_added INT;DECLARE v_pay INT;DECLARE v_quota INT;DECLARE v_total INT;
 DECLARE v_qty BIGINT DEFAULT 0;DECLARE v_weight BIGINT;DECLARE v_limit BIGINT;DECLARE v_revision BIGINT;DECLARE v_grams INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_harvests WHERE claim_id=p_claim AND shift_id=p_shift AND merchant=p_merchant AND item_id=p_item AND quantity=p_count) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,c.profession,s.state,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_prof,v_state,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_total
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker FOR UPDATE;
 IF v_contract IS NULL OR v_state<>'active' OR p_count<1 OR p_count>100 OR p_bonus>100
 OR NOT EXISTS(SELECT 1 FROM frontier_gather_claims g WHERE g.id=p_claim AND g.character_id=p_worker AND g.phase=0
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.employment')) USING ascii) COLLATE ascii_bin=p_shift
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.item')) USING ascii) COLLATE ascii_bin=p_item
 AND JSON_EXTRACT(g.payload,'$.count')=p_count)
 OR NOT ((v_prof='logging' AND p_merchant='strawberry_mill' AND p_item='wood') OR
 (v_prof='mining' AND ((p_merchant='annesburg_mine' AND p_item IN ('coal','iron_ore','gather_stone')) OR
 (p_merchant='annesburg_metals' AND p_item IN ('gather_copper_ore','gather_gold_ore'))))) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_added=LEAST(300,GREATEST(0,CAST(p_at AS SIGNED)-CAST(v_last AS SIGNED)));
 SET v_pay=IF(v_kind='permanent',FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus*p_count,0);
 IF v_pay>v_budget OR (v_kind='temporary' AND v_total>=v_quota) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_revision,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=p_item AND max_stack>1;
 SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
 SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=p_item;
 IF v_revision IS NULL OR v_grams IS NULL OR v_qty+p_count>1000 OR v_weight+p_count*v_grams>v_limit THEN
  ROLLBACK;SELECT 'employer_stock_full' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,p_item,p_count)
 ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;
 INSERT INTO frontier_employment_harvests VALUES(p_claim,p_shift,p_merchant,p_item,p_count,IF(v_kind='permanent',p_bonus*p_count,0),p_at);
 UPDATE frontier_employment_shifts SET units=units+p_count,work_seconds=work_seconds+v_added,
 bonus=bonus+IF(v_kind='permanent',p_bonus*p_count,0),last_action=GREATEST(last_action,p_at) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+p_count,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/003_employment_gathering.sql =====
-- Apply after 002_employment_v2.sql. Existing data and old procedure remain intact.
DROP PROCEDURE IF EXISTS frontier_employment_harvest_v3;
DELIMITER //
CREATE PROCEDURE frontier_employment_harvest_v3(
 IN p_claim CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_count INT UNSIGNED,IN p_bonus INT UNSIGNED,IN p_at BIGINT UNSIGNED)
proc: BEGIN
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_state VARCHAR(12);DECLARE v_prof VARCHAR(24);DECLARE v_employer VARCHAR(48);
 DECLARE v_extra_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL;
 DECLARE v_extra_count INT DEFAULT 0;DECLARE v_extra_bonus INT DEFAULT 0;DECLARE v_extra_grams INT DEFAULT 0;DECLARE v_extra_qty BIGINT DEFAULT 0;
 DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;DECLARE v_seconds INT;
 DECLARE v_last BIGINT;DECLARE v_added INT;DECLARE v_pay INT;DECLARE v_quota INT;DECLARE v_total INT;
 DECLARE v_qty BIGINT DEFAULT 0;DECLARE v_weight BIGINT;DECLARE v_limit BIGINT;DECLARE v_revision BIGINT;DECLARE v_grams INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_harvests WHERE claim_id=p_claim AND shift_id=p_shift AND merchant=p_merchant AND item_id=p_item AND quantity=p_count) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,c.profession,s.state,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units,s.employer
 INTO v_contract,v_kind,v_prof,v_state,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_total,v_employer
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker FOR UPDATE;
 IF v_contract IS NULL OR v_state<>'active' OR p_count<1 OR p_count>100 OR p_bonus>100
 OR NOT EXISTS(SELECT 1 FROM frontier_gather_claims g WHERE g.id=p_claim AND g.character_id=p_worker AND g.phase=0
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.employment')) USING ascii) COLLATE ascii_bin=p_shift
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.item')) USING ascii) COLLATE ascii_bin=p_item
 AND JSON_EXTRACT(g.payload,'$.count')=p_count
 AND JSON_EXTRACT(g.payload,'$.employment_bonus')=p_bonus
 AND JSON_EXTRACT(g.payload,'$.employment_at')=p_at
 AND (g.skill=v_prof OR (v_prof='clay' AND g.skill='sand')))
 OR NOT ((v_prof='logging' AND v_employer='strawberry_mill' AND p_merchant='strawberry_mill' AND p_item='wood') OR
 (v_prof='mining' AND v_employer='annesburg_mine' AND ((p_merchant='annesburg_mine' AND p_item IN ('coal','iron_ore','gather_stone')) OR
 (p_merchant='annesburg_metals' AND p_item IN ('gather_copper_ore','gather_gold_ore')))) OR
 (v_prof='hunting' AND v_employer='strawberry_hunters' AND p_merchant=v_employer AND p_item='meat') OR
 (v_prof='fishing' AND v_employer='blackwater_fish' AND p_merchant=v_employer AND p_item='gather_fish') OR
 (v_prof='clay' AND v_employer='rhodes_quarry' AND p_merchant=v_employer AND p_item IN ('gather_clay','gather_sand')) OR
 (v_prof='prospecting' AND v_employer='annesburg_metals' AND p_merchant=v_employer AND p_item IN ('gather_gold_dust','gather_gold_flakes','gather_gold_nugget')) OR
 (v_prof='herbalism' AND v_employer='valentine_herbalworks' AND p_merchant=v_employer AND p_item='gather_herbs')) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SELECT JSON_UNQUOTE(JSON_EXTRACT(payload,'$.extra.item')),
 COALESCE(JSON_EXTRACT(payload,'$.extra.count'),0),COALESCE(JSON_EXTRACT(payload,'$.employment_extra_bonus'),0)
 INTO v_extra_item,v_extra_count,v_extra_bonus FROM frontier_gather_claims WHERE id=p_claim;
 IF (v_prof='hunting' AND (v_extra_item IS NULL OR v_extra_item<>'gather_pelt' OR v_extra_count<>1 OR v_extra_bonus<0 OR v_extra_bonus>100))
 OR (v_prof<>'hunting' AND (v_extra_item IS NOT NULL OR v_extra_count<>0 OR v_extra_bonus<>0)) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_added=LEAST(300,GREATEST(0,CAST(p_at AS SIGNED)-CAST(v_last AS SIGNED)));
 SET v_pay=IF(v_kind='permanent',FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus*p_count+v_extra_bonus*v_extra_count,0);
 IF v_pay>v_budget OR (v_kind='temporary' AND v_total>=v_quota) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_revision,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=p_item AND max_stack>1;
 SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
 SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=p_item;
 IF v_extra_item IS NOT NULL THEN
  SELECT grams INTO v_extra_grams FROM frontier_inventory_items WHERE id=v_extra_item AND max_stack>1;
  SELECT COALESCE(SUM(quantity),0) INTO v_extra_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=v_extra_item;
  IF v_extra_grams IS NULL OR v_extra_grams<1 OR v_extra_qty+v_extra_count>1000 THEN
   ROLLBACK;SELECT 'employer_stock_full' AS code;LEAVE proc;
  END IF;
 END IF;
 IF v_revision IS NULL OR v_grams IS NULL OR v_qty+p_count>1000 OR v_weight+p_count*v_grams+v_extra_count*v_extra_grams>v_limit THEN
  ROLLBACK;SELECT 'employer_stock_full' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,p_item,p_count)
 ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 IF v_extra_item IS NOT NULL THEN
  INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,v_extra_item,v_extra_count)
  ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
  INSERT INTO frontier_employment_harvests VALUES(CONCAT(p_claim,':p'),p_shift,p_merchant,v_extra_item,v_extra_count,IF(v_kind='permanent',v_extra_bonus*v_extra_count,0),p_at);
 END IF;
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;
 INSERT INTO frontier_employment_harvests VALUES(p_claim,p_shift,p_merchant,p_item,p_count,IF(v_kind='permanent',p_bonus*p_count,0),p_at);
 UPDATE frontier_employment_shifts SET units=units+p_count+v_extra_count,work_seconds=work_seconds+v_added,
 bonus=bonus+IF(v_kind='permanent',p_bonus*p_count+v_extra_bonus*v_extra_count,0),last_action=GREATEST(last_action,p_at) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+p_count+v_extra_count,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/004_industrial_employment.sql =====
-- Apply after employment 003. Atomic company-stock conversion and wage credit.
CREATE TABLE IF NOT EXISTS frontier_employment_industry_xp(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 skill VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 applied TINYINT NOT NULL DEFAULT 0,
 KEY ix_industry_xp(applied,id),
 FOREIGN KEY(id) REFERENCES frontier_employment_harvests(claim_id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_industry_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_industry_finish(
 IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_skill VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_inputs TEXT,
 IN p_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_count INT UNSIGNED,IN p_bonus INT UNSIGNED)
proc: BEGIN
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;
 DECLARE v_seconds INT;DECLARE v_last BIGINT;DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_now BIGINT;DECLARE v_added INT;DECLARE v_rev BIGINT;DECLARE v_limit BIGINT;DECLARE v_weight BIGINT;
 DECLARE v_grams INT;DECLARE v_qty BIGINT;
 DECLARE v_keys TEXT;DECLARE v_i INT DEFAULT 0;DECLARE v_n INT;
 DECLARE v_input VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_count INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_harvests h JOIN frontier_employment_industry_xp x ON x.id=h.claim_id WHERE h.claim_id=p_id AND h.shift_id=p_shift AND x.worker=p_worker AND h.merchant=p_merchant AND h.item_id=p_item AND h.quantity=p_count) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_units
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker AND s.state='active' AND s.employer=CONCAT('ind_',p_merchant) AND c.employer=s.employer AND c.profession=p_skill FOR UPDATE;
 IF v_contract IS NULL OR p_bonus>40 OR COALESCE(JSON_VALID(p_inputs),0)<>1 THEN ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;END IF;
 IF JSON_TYPE(p_inputs)<>'OBJECT' OR NOT COALESCE(((p_merchant='strawberry_sawmill' AND p_skill='carpentry' AND p_item='wooden_planks' AND p_count=3 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.wood')=2)
 OR (p_merchant='strawberry_carpenter' AND p_skill='carpentry' AND p_item='prod_handle' AND p_count=2 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.wooden_planks')=1)
 OR (p_merchant='saint_denis_foundry' AND p_skill='metallurgy' AND p_item='iron_ingot' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.iron_ore')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='saint_denis_nailworks' AND p_skill='blacksmithing' AND p_item='prod_nails' AND p_count=8 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.iron_ingot')=1)
 OR (p_merchant='valentine_baker' AND p_skill='cooking' AND p_item='bread' AND p_count=3 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.flour')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='rhodes_mill' AND p_skill='milling' AND p_item='flour' AND p_count=2 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.farm_wheat')=3)
 OR (p_merchant='valentine_tannery' AND p_skill='leatherworking' AND p_item='prod_leather' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.farm_hide')=1 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='rhodes_leatherworks' AND p_skill='leatherworking' AND p_item='prod_leather_strap' AND p_count=3 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.prod_leather')=1)
 OR (p_merchant='saint_denis_glassworks' AND p_skill='glassmaking' AND p_item='prod_glass' AND p_count=2 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_sand')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='rhodes_brickworks' AND p_skill='ceramics' AND p_item='prod_brick' AND p_count=2 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_clay')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='rhodes_potteryworks' AND p_skill='ceramics' AND p_item='prod_raw_pottery' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_clay')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='valentine_herbalworks' AND p_skill='medicine' AND p_item='prod_herbal_extract' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_herbs')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='saint_denis_apothecary' AND p_skill='medicine' AND p_item='tonic' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.prod_herbal_extract')=1 AND JSON_EXTRACT(p_inputs,'$.prod_bottle')=1)),0) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_now=UNIX_TIMESTAMP();SET v_added=LEAST(300,GREATEST(0,CAST(v_now AS SIGNED)-CAST(v_last AS SIGNED)));
 IF (v_kind='temporary' AND (v_units>=v_quota OR p_bonus<>0)) OR (v_kind='permanent' AND FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus>v_budget) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_rev,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 IF v_rev IS NULL THEN ROLLBACK;SELECT 'stock_unavailable' AS code;LEAVE proc;END IF;
 SET v_keys=JSON_KEYS(p_inputs);SET v_n=JSON_LENGTH(v_keys);
 IF v_n<1 OR v_n>8 THEN ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;END IF;
 WHILE v_i<v_n DO
  SET v_input=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(p_inputs,CONCAT('$."',v_input,'"'));
  IF v_input NOT REGEXP '^[a-z0-9_]+$' OR v_input=p_item OR v_count IS NULL OR v_count<1 OR v_count>100 THEN
   ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;
  END IF;
  SET v_grams=NULL;SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_input AND max_stack>1;
  IF v_grams IS NULL THEN ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;END IF;
  UPDATE frontier_stock_quantities SET quantity=quantity-v_count WHERE container_id=v_box AND item_id=v_input AND quantity-reserved>=v_count;
  IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'insufficient_stock' AS code;LEAVE proc;END IF;
  SET v_i=v_i+1;
 END WHILE;
 SET v_grams=NULL;SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=p_item AND max_stack>1;
 SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
 SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=p_item;
 IF v_grams IS NULL OR v_qty+p_count>1000 OR v_weight+p_count*v_grams>v_limit THEN
  ROLLBACK;SELECT 'stock_full' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,p_item,p_count) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;
 INSERT INTO frontier_employment_harvests VALUES(p_id,p_shift,p_merchant,p_item,p_count,p_bonus,v_now);
 INSERT INTO frontier_employment_industry_xp(id,worker,skill) VALUES(p_id,p_worker,p_skill);
 UPDATE frontier_employment_shifts SET units=units+p_count,work_seconds=work_seconds+v_added,bonus=bonus+p_bonus,last_action=GREATEST(last_action,v_now) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+p_count,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/005_agricultural_employment.sql =====
-- Apply after 004. Only 13 aggregate lanes per farm.
CREATE TABLE IF NOT EXISTS frontier_employment_farm_lanes(
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 crop VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 phase VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 ready_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 revision BIGINT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(merchant,lane)
) ENGINE=InnoDB;
INSERT IGNORE INTO frontier_employment_farm_lanes(merchant,lane,crop,phase,ready_at) VALUES
('emerald_ranch_farm','field1','wheat','harvest',0),
('emerald_ranch_farm','field2','corn','water',0),
('emerald_ranch_farm','field3','potato','plant',0),
('emerald_ranch_farm','field4','wheat','fertilize',0),
('emerald_ranch_farm','field5','corn','harvest',0),
('emerald_ranch_farm','field6','potato','plant',0),
('emerald_ranch_farm','feed','','feed',0),
('emerald_ranch_farm','drink','','drink',0),
('emerald_ranch_farm','eggs','','eggs',0),
('emerald_ranch_farm','milk','','milk',0),
('emerald_ranch_farm','manure','','manure',0),
('emerald_ranch_farm','wool','','wool',0),
('emerald_ranch_farm','slaughter','','slaughter',0),
('rhodes_fields','field1','cotton','harvest',0),
('rhodes_fields','field2','tobacco','water',0),
('rhodes_fields','field3','broccoli','plant',0),
('rhodes_fields','field4','cotton','fertilize',0),
('rhodes_fields','field5','tobacco','harvest',0),
('rhodes_fields','field6','broccoli','plant',0),
('rhodes_fields','feed','','feed',0),
('rhodes_fields','drink','','drink',0),
('rhodes_fields','eggs','','eggs',0),
('rhodes_fields','milk','','milk',0),
('rhodes_fields','manure','','manure',0),
('rhodes_fields','wool','','wool',0),
('rhodes_fields','slaughter','','slaughter',0);
CREATE TABLE IF NOT EXISTS frontier_employment_farm_receipts(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 revision BIGINT UNSIGNED NOT NULL,
 bonus INT UNSIGNED NOT NULL,
 xp_applied TINYINT NOT NULL DEFAULT 0,
 created BIGINT UNSIGNED NOT NULL,
 KEY ix_farm_xp(xp_applied,id),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_farm_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_farm_finish(
 IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_revision BIGINT UNSIGNED,IN p_bonus INT UNSIGNED,IN p_seconds INT UNSIGNED)
proc: BEGIN
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_phase VARCHAR(24);DECLARE v_crop VARCHAR(24);DECLARE v_next VARCHAR(24);
 DECLARE v_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL;
 DECLARE v_input VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL;
 DECLARE v_count INT DEFAULT 0;DECLARE v_input_count INT DEFAULT 0;DECLARE v_wait INT;
 DECLARE v_kind VARCHAR(12);DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;
 DECLARE v_seconds INT;DECLARE v_last BIGINT;DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_now BIGINT;DECLARE v_added INT;DECLARE v_rev BIGINT;DECLARE v_limit BIGINT;DECLARE v_weight BIGINT;
 DECLARE v_grams INT;DECLARE v_qty BIGINT;DECLARE v_ready BIGINT;DECLARE v_lane_rev BIGINT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_farm_receipts WHERE id=p_id AND shift_id=p_shift AND worker=p_worker AND merchant=p_merchant AND lane=p_lane AND revision=p_revision AND bonus=p_bonus) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_units
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker AND s.state='active' AND s.employer=p_merchant AND c.employer=s.employer AND c.profession='farming' FOR UPDATE;
 IF v_contract IS NULL OR p_merchant NOT IN ('emerald_ranch_farm','rhodes_fields') OR p_bonus>30 OR p_seconds<1 OR p_seconds>30 THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_now=UNIX_TIMESTAMP();SET v_added=LEAST(p_seconds,GREATEST(0,CAST(v_now AS SIGNED)-CAST(v_last AS SIGNED)));
 IF (v_kind='temporary' AND (v_units>=v_quota OR p_bonus<>0)) OR (v_kind='permanent' AND FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus>v_budget) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SELECT phase,crop,ready_at,revision INTO v_phase,v_crop,v_ready,v_lane_rev FROM frontier_employment_farm_lanes WHERE merchant=p_merchant AND lane=p_lane FOR UPDATE;
 IF v_phase IS NULL OR v_ready>v_now OR v_lane_rev<>p_revision THEN ROLLBACK;SELECT 'task_changed' AS code;LEAVE proc;END IF;
 SET v_next=v_phase;
 CASE v_phase
 WHEN 'plant' THEN SET v_next='water',v_wait=8,v_input=CONCAT('farm_seed_',v_crop),v_input_count=2;
 WHEN 'water' THEN SET v_next='fertilize',v_wait=8,v_input='farm_water',v_input_count=2;
 WHEN 'fertilize' THEN SET v_next='harvest',v_wait=120,v_input='farm_fertilizer',v_input_count=1;
 WHEN 'harvest' THEN SET v_next='plant',v_wait=8,v_item=CONCAT('farm_',v_crop),v_count=8;
 WHEN 'feed' THEN SET v_wait=95,v_input='farm_hay',v_input_count=3;
 WHEN 'drink' THEN SET v_wait=110,v_input='farm_water',v_input_count=3;
 WHEN 'eggs' THEN SET v_wait=105,v_item='farm_egg',v_count=6;
 WHEN 'milk' THEN SET v_wait=120,v_item='farm_milk',v_count=5;
 WHEN 'manure' THEN SET v_wait=100,v_item='farm_manure',v_count=6;
 WHEN 'wool' THEN SET v_wait=150,v_item='farm_wool',v_count=4;
 WHEN 'slaughter' THEN SET v_wait=180,v_item='farm_meat',v_count=5;
 ELSE ROLLBACK;SELECT 'invalid_task' AS code;LEAVE proc;
 END CASE;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_rev,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 IF v_rev IS NULL THEN ROLLBACK;SELECT 'stock_unavailable' AS code;LEAVE proc;END IF;
 -- Missing operational supplies are provided internally and immediately consumed.
 IF v_input IS NOT NULL THEN
  UPDATE frontier_stock_quantities SET quantity=quantity-LEAST(v_input_count,quantity-reserved) WHERE container_id=v_box AND item_id=v_input AND quantity>reserved;
 END IF;
 IF v_item IS NOT NULL THEN
  SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_item AND max_stack>1;
  SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
  SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=v_item;
  IF v_grams IS NULL OR v_qty+v_count>240 OR v_weight+v_count*v_grams>v_limit THEN
   ROLLBACK;SELECT 'stock_full' AS code;LEAVE proc;
  END IF;
  INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,v_item,v_count) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
  INSERT INTO frontier_employment_harvests VALUES(p_id,p_shift,p_merchant,v_item,v_count,p_bonus,v_now);
 END IF;
 IF v_item IS NOT NULL OR v_input IS NOT NULL THEN UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;END IF;
 UPDATE frontier_employment_farm_lanes SET phase=v_next,ready_at=v_now+v_wait,revision=revision+1 WHERE merchant=p_merchant AND lane=p_lane;
 INSERT INTO frontier_employment_farm_receipts(id,shift_id,worker,merchant,lane,revision,bonus,created) VALUES(p_id,p_shift,p_worker,p_merchant,p_lane,p_revision,p_bonus,v_now);
 UPDATE frontier_employment_shifts SET units=units+1,work_seconds=work_seconds+v_added,bonus=bonus+p_bonus,last_action=GREATEST(last_action,v_now) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+1,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_jobs/sql/006_logistics_employment.sql =====
-- Apply after 005 and the existing freight/market migrations.
ALTER TABLE fl_wagons MODIFY owner_type ENUM('character','company','employment') NOT NULL;
ALTER TABLE fl_contracts MODIFY carrier_type ENUM('character','company','employment') NULL;
ALTER TABLE fl_contracts ADD COLUMN IF NOT EXISTS employment_started BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS employment_picked BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS employment_delivered BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD INDEX IF NOT EXISTS ix_fleet_carrier (carrier_type,carrier_id,state);
CREATE TABLE IF NOT EXISTS fl_employment_leases(
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 returned_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
 courier_phase ENUM('none','pickup','transit','settling') NOT NULL DEFAULT 'none',
 courier_started BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_picked BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_delivered BIGINT UNSIGNED NOT NULL DEFAULT 0,
 active_wagon CHAR(32) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS (CASE WHEN returned_at=0 THEN RTRIM(wagon_id) ELSE NULL END) STORED,
 UNIQUE KEY ix_fleet_active_wagon(active_wagon),KEY ix_fleet_wagon_history(wagon_id,returned_at),
 KEY ix_fleet_open(returned_at,shift_id),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_employment_credits(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 kind ENUM('freight','courier') NOT NULL,
 seconds INT UNSIGNED NOT NULL,bonus INT UNSIGNED NOT NULL,
 created BIGINT UNSIGNED NOT NULL,
 xp_applied TINYINT NOT NULL DEFAULT 0,
 KEY ix_fleet_xp(xp_applied,created),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_transport_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_transport_finish(IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,IN p_kind VARCHAR(12))
proc:BEGIN
 DECLARE v_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_wagon CHAR(32) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_hourly INT;DECLARE v_budget INT;DECLARE v_bonus INT;DECLARE v_seconds INT;
 DECLARE v_started BIGINT;DECLARE v_picked BIGINT;DECLARE v_delivered BIGINT;
 DECLARE v_reward INT DEFAULT 25;DECLARE v_add INT;DECLARE v_pay INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM fl_employment_credits WHERE id=p_id AND shift_id=p_shift AND kind=p_kind) THEN COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 SELECT s.worker,l.wagon_id,s.contract_id,c.kind,c.quota,c.units,s.hourly,s.budget,s.bonus,s.work_seconds
 INTO v_worker,v_wagon,v_contract,v_kind,v_quota,v_units,v_hourly,v_budget,v_bonus,v_seconds
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 JOIN fl_employment_leases l ON l.shift_id=s.id AND l.worker=s.worker AND l.employer=s.employer
 WHERE s.id=p_shift AND s.state='active' AND c.profession='transportation' AND l.returned_at=0 FOR UPDATE;
 IF v_worker IS NULL THEN ROLLBACK;SELECT 'shift_unavailable' AS code;LEAVE proc;END IF;
 IF p_kind='freight' THEN
  SELECT employment_started,employment_picked,employment_delivered,LEAST(100,GREATEST(25,FLOOR(reward*.15))) INTO v_started,v_picked,v_delivered,v_reward
  FROM fl_contracts WHERE id=p_id AND carrier_type='employment' AND carrier_id=p_shift AND carrier_actor=v_worker AND wagon_id=v_wagon AND customer_type='market' AND state='xp' FOR UPDATE;
 ELSEIF p_kind='courier' THEN
  SELECT courier_started,courier_picked,courier_delivered INTO v_started,v_picked,v_delivered FROM fl_employment_leases WHERE shift_id=p_shift AND courier_id=p_id AND courier_phase='settling' FOR UPDATE;
 END IF;
 IF v_started IS NULL OR v_started=0 OR v_picked<v_started OR v_delivered<=v_picked OR v_delivered>UNIX_TIMESTAMP() THEN ROLLBACK;SELECT 'invalid_delivery' AS code;LEAVE proc;END IF;
 SET v_add=LEAST(1800,v_delivered-v_started);
 IF v_kind='temporary' THEN SET v_pay=0;
 ELSE
  SET v_pay=LEAST(v_reward,GREATEST(0,v_budget-v_bonus-FLOOR(v_seconds*v_hourly/3600)));
  IF v_hourly>0 THEN SET v_add=LEAST(v_add,GREATEST(0,FLOOR((v_budget-v_bonus-v_pay)*3600/v_hourly)-v_seconds));END IF;
 END IF;
 INSERT INTO fl_employment_credits(id,shift_id,worker,kind,seconds,bonus,created,xp_applied) VALUES(p_id,p_shift,v_worker,p_kind,v_add,v_pay,UNIX_TIMESTAMP(),IF(p_kind='freight',1,0));
 UPDATE frontier_employment_shifts SET units=units+1,work_seconds=work_seconds+v_add,bonus=bonus+v_pay,last_action=GREATEST(last_action,v_delivered) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+1,work_seconds=work_seconds+v_add WHERE id=v_contract;
 IF p_kind='freight' THEN UPDATE fl_contracts SET state='complete' WHERE id=p_id AND state='xp';
 ELSE UPDATE fl_employment_leases SET courier_phase='none',courier_id=NULL WHERE shift_id=p_shift AND courier_id=p_id;END IF;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;

-- ===== frontier_logistics/sql/migrations/004_transport_v2.sql =====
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

-- ===== frontier_horses/sql/002_showroom.sql =====
-- Apply after 001_horses.sql and Logistics 004_transport_v2.sql.
CREATE TABLE IF NOT EXISTS frontier_horse_stock (
 id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 stable VARCHAR(32) NOT NULL, data LONGTEXT NOT NULL CHECK(JSON_VALID(data)),
 state VARCHAR(16) NOT NULL DEFAULT 'open', order_id CHAR(36) NULL,
 created BIGINT UNSIGNED NOT NULL, KEY stock_site(stable,state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_horse_stock_clock (
 stable VARCHAR(32) PRIMARY KEY, next_rotation BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;

-- ===== frontier_skills/sql/001_skills.sql =====
CREATE TABLE IF NOT EXISTS frontier_skill_events (
 operation VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 skill VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 xp INT UNSIGNED NOT NULL,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 INDEX ix_skill_character(character_id,skill)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- ===== frontier_gathering/sql/001_gathering.sql =====
CREATE TABLE IF NOT EXISTS frontier_gather_nodes(
 id VARCHAR(90) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 action VARCHAR(24) NOT NULL, model BIGINT NOT NULL DEFAULT 0,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,
 remaining INT NOT NULL,next_at BIGINT NOT NULL DEFAULT 0,
 INDEX ix_gather_respawn(next_at)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_gather_survey(
 id VARCHAR(90) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 action VARCHAR(24) NOT NULL,model BIGINT NOT NULL DEFAULT 0,
 x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_gather_claims(
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 skill VARCHAR(24) NOT NULL,payload TEXT NOT NULL,phase TINYINT NOT NULL DEFAULT 0,
 created BIGINT NOT NULL,INDEX ix_gather_pending(character_id,phase)
) ENGINE=InnoDB;

-- ===== frontier_needs/sql/migrations/001_needs.sql =====
CREATE TABLE IF NOT EXISTS frontier_needs_state (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 hunger SMALLINT UNSIGNED NOT NULL DEFAULT 1000,
 thirst SMALLINT UNSIGNED NOT NULL DEFAULT 1000,
 energy SMALLINT UNSIGNED NOT NULL DEFAULT 1000,
 updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 CHECK (hunger<=1000 AND thirst<=1000 AND energy<=1000)
) ENGINE=InnoDB;

-- A pre-commit outbox. Effects are eligible only after the matching
-- inventory receipt exists and is completed. Never trust a client event.
CREATE TABLE IF NOT EXISTS frontier_needs_consumptions (
 request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item VARCHAR(48) NOT NULL,
 actor VARCHAR(100) NOT NULL,
 fingerprint TEXT NOT NULL,
 hunger SMALLINT UNSIGNED NOT NULL,
 thirst SMALLINT UNSIGNED NOT NULL,
 energy SMALLINT UNSIGNED NOT NULL,
 applied BOOLEAN NOT NULL DEFAULT FALSE,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 KEY idx_needs_pending (applied,created_at)
) ENGINE=InnoDB;

-- ===== frontier_needs/sql/migrations/002_stamina.sql =====
-- Apply after 001_needs.sql (MariaDB). Existing needs remain unchanged.
ALTER TABLE frontier_needs_state ADD COLUMN IF NOT EXISTS stamina SMALLINT UNSIGNED NOT NULL DEFAULT 1000;

-- ===== frontier_needs/sql/migrations/003_labour.sql =====
CREATE TABLE IF NOT EXISTS frontier_needs_labour (
 request_key VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 cost SMALLINT UNSIGNED NOT NULL, applied BOOLEAN NOT NULL DEFAULT FALSE,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ===== frontier_medical/sql/migrations/001_medical.sql =====
CREATE TABLE IF NOT EXISTS frontier_medical_state (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 state MEDIUMTEXT NOT NULL, revision BIGINT UNSIGNED NOT NULL DEFAULT 0
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_medical_treatments (
 request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 patient VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 life INT UNSIGNED NOT NULL, item VARCHAR(48) NOT NULL, region VARCHAR(24) NOT NULL,
 actor VARCHAR(100) NOT NULL, fingerprint TEXT NOT NULL,
 applied BOOLEAN NOT NULL DEFAULT FALSE,
 created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
 KEY idx_med_pending(applied,created_at)
) ENGINE=InnoDB;

-- ===== frontier_medical/sql/migrations/002_professional.sql =====
CREATE TABLE IF NOT EXISTS frontier_medical_operations (
 request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 patient VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 life INT UNSIGNED NOT NULL,
 doctor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 region VARCHAR(24) NOT NULL,
 procedure_id VARCHAR(24) NOT NULL,
 fingerprint TEXT NOT NULL,
 outcome VARCHAR(16) NOT NULL DEFAULT 'pending',
 expires_at BIGINT UNSIGNED NOT NULL,
 applied BOOLEAN NOT NULL DEFAULT FALSE,
 xp_due BOOLEAN NOT NULL DEFAULT FALSE,
 xp_awarded BOOLEAN NOT NULL DEFAULT FALSE,
 testing BOOLEAN NOT NULL DEFAULT FALSE,
 KEY idx_med_operations_pending(applied,expires_at),
 KEY idx_med_operations_patient(patient,applied),
 KEY idx_med_operations_xp(xp_due,xp_awarded)
) ENGINE=InnoDB;

-- ===== frontier_medical/sql/migrations/003_hospital.sql =====
-- Run after economy 007 and medical 001/002. Durable department supply and billing records.
CREATE TABLE IF NOT EXISTS frontier_medical_supply_orders (
 id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 doctor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 doctor_name VARCHAR(193) NOT NULL, hospital VARCHAR(24) NOT NULL,
 items_json TEXT NOT NULL, amount_minor INT UNSIGNED NOT NULL,
 funding_hour BIGINT UNSIGNED NOT NULL, created_at BIGINT UNSIGNED NOT NULL,
 status VARCHAR(16) NOT NULL DEFAULT 'pending', debit_receipt VARCHAR(32) NULL,
 KEY ix_med_supply_doctor(doctor,funding_hour),KEY ix_med_supply_state(status)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_medical_invoices (
 id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
 patient VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, patient_name VARCHAR(193) NOT NULL,
 doctor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, doctor_name VARCHAR(193) NOT NULL,
 hospital VARCHAR(24) NOT NULL, amount_minor BIGINT UNSIGNED NOT NULL DEFAULT 0,
 status VARCHAR(16) NOT NULL, created_at BIGINT UNSIGNED NOT NULL, due_at BIGINT UNSIGNED NOT NULL,
 paid_at BIGINT UNSIGNED NULL,payer_account BIGINT UNSIGNED NULL, payment_receipt VARCHAR(32) NULL,
 previous_status VARCHAR(16) NULL, resolved_by VARCHAR(64) NULL, resolved_at BIGINT UNSIGNED NULL,
 reported_by VARCHAR(64) NULL,reported_at BIGINT UNSIGNED NULL,
 KEY ix_med_invoice_patient(patient,status), KEY ix_med_invoice_doctor(doctor,status), KEY ix_med_invoice_status(status)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_medical_charges (
 request_key VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 patient VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, patient_name VARCHAR(193) NOT NULL,
 doctor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, doctor_name VARCHAR(193) NOT NULL,
 life INT UNSIGNED NOT NULL, hospital VARCHAR(24) NOT NULL, region VARCHAR(24) NOT NULL,
 treatment VARCHAR(48) NOT NULL, label VARCHAR(96) NOT NULL, price_minor INT UNSIGNED NOT NULL,
 created_at BIGINT UNSIGNED NOT NULL, eligible BOOLEAN NOT NULL DEFAULT FALSE,
 invoice_id BIGINT UNSIGNED NULL,
 KEY ix_med_charge_patient(patient,doctor,life,eligible,invoice_id),
 CONSTRAINT fk_med_charge_invoice FOREIGN KEY(invoice_id) REFERENCES frontier_medical_invoices(id)
) ENGINE=InnoDB;
-- Transaction: claim all unbilled successful treatment lines for one doctor/patient/life.
DROP PROCEDURE IF EXISTS frontier_medical_issue_invoice_v1;
DELIMITER $$
CREATE PROCEDURE frontier_medical_issue_invoice_v1(
 IN p_patient VARCHAR(64), IN p_doctor VARCHAR(64), IN p_life INT UNSIGNED,
 IN p_status VARCHAR(16), IN p_now BIGINT UNSIGNED, IN p_due BIGINT UNSIGNED
)
proc: BEGIN
 DECLARE v_id BIGINT UNSIGNED;
 DECLARE v_total BIGINT UNSIGNED DEFAULT 0;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 IF p_status NOT IN ('pending','waived') THEN SELECT 'invalid_status' AS code; LEAVE proc; END IF;
 START TRANSACTION;
 INSERT INTO frontier_medical_invoices(patient,patient_name,doctor,doctor_name,hospital,status,created_at,due_at)
 SELECT patient,patient_name,doctor,doctor_name,hospital,p_status,p_now,p_due
 FROM frontier_medical_charges WHERE patient=p_patient AND doctor=p_doctor AND life=p_life AND eligible=TRUE AND invoice_id IS NULL
 ORDER BY created_at,request_key LIMIT 1;
 IF ROW_COUNT()<>1 THEN ROLLBACK; SELECT 'no_charges' AS code; LEAVE proc; END IF;
 SET v_id=LAST_INSERT_ID();
 UPDATE frontier_medical_charges SET invoice_id=v_id
 WHERE patient=p_patient AND doctor=p_doctor AND life=p_life AND eligible=TRUE AND invoice_id IS NULL;
 SELECT COALESCE(SUM(price_minor),0) INTO v_total FROM frontier_medical_charges WHERE invoice_id=v_id;
 IF v_total=0 THEN ROLLBACK; SELECT 'no_charges' AS code; LEAVE proc; END IF;
 UPDATE frontier_medical_invoices SET amount_minor=v_total,
 resolved_by=IF(p_status='waived',p_doctor,NULL),resolved_at=IF(p_status='waived',p_now,NULL)
 WHERE id=v_id;
 COMMIT;
 SELECT 'ok' AS code,CAST(v_id AS CHAR) AS invoice_id,v_total AS amount_minor;
END$$
DELIMITER ;

-- ===== frontier_sheriff/sql/001_sheriff.sql =====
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


-- ===== frontier_sheriff/sql/002_duty_loadouts.sql =====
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

-- ===== frontier_outlaw/sql/001_outlaw.sql =====
CREATE TABLE IF NOT EXISTS fo_gangs (
 id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 name VARCHAR(64) NOT NULL UNIQUE, kind VARCHAR(8) NOT NULL, specialty VARCHAR(24) NOT NULL,
 leader VARCHAR(64) NOT NULL DEFAULT '', fame INT UNSIGNED NOT NULL DEFAULT 0,
 treasury INT UNSIGNED NOT NULL DEFAULT 0, home VARCHAR(24) NOT NULL DEFAULT '', created BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_members (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 name VARCHAR(193) NOT NULL, rank_no TINYINT UNSIGNED NOT NULL, joined BIGINT UNSIGNED NOT NULL,
 KEY fo_member_gang(gang_id,rank_no)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_invites (
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, inviter VARCHAR(64) NOT NULL, expires BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_influence (
 town VARCHAR(24) NOT NULL, gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, points INT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(town,gang_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_towns (
 id VARCHAR(24) PRIMARY KEY, reserve INT UNSIGNED NOT NULL, heat INT UNSIGNED NOT NULL DEFAULT 0,
 protection VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '', next_protection BIGINT UNSIGNED NOT NULL DEFAULT 0,
 next_robbery BIGINT UNSIGNED NOT NULL DEFAULT 0, last_robber VARCHAR(32) NOT NULL DEFAULT ''
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_relations (
 gang_a VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL, gang_b VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 feud INT UNSIGNED NOT NULL DEFAULT 0, pact_until BIGINT UNSIGNED NOT NULL DEFAULT 0, updated BIGINT UNSIGNED NOT NULL,
 PRIMARY KEY(gang_a,gang_b)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_nemeses (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 name VARCHAR(100) NOT NULL, trait VARCHAR(24) NOT NULL, rank_no INT UNSIGNED NOT NULL, combat INT UNSIGNED NOT NULL,
 leadership INT UNSIGNED NOT NULL, loyalty INT UNSIGNED NOT NULL, ambition INT UNSIGNED NOT NULL,
 grudge INT UNSIGNED NOT NULL DEFAULT 0, rival VARCHAR(32) NOT NULL DEFAULT '', state VARCHAR(16) NOT NULL DEFAULT 'active',
 encounters INT UNSIGNED NOT NULL DEFAULT 0, created BIGINT UNSIGNED NOT NULL, KEY fo_nemesis_gang(gang_id,state,rank_no)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_history (
 id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY, gang_id VARCHAR(32) NOT NULL DEFAULT '', town VARCHAR(24) NOT NULL DEFAULT '',
 npc_id VARCHAR(32) NOT NULL DEFAULT '', kind VARCHAR(24) NOT NULL, detail VARCHAR(255) NOT NULL, created BIGINT UNSIGNED NOT NULL,
 KEY fo_history_gang(gang_id,id), KEY fo_history_npc(npc_id,id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_market (
 town VARCHAR(24) NOT NULL, item VARCHAR(48) NOT NULL, stock INT UNSIGNED NOT NULL, demand INT UNSIGNED NOT NULL,
 PRIMARY KEY(town,item)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_orders (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 active_actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL UNIQUE, gang_id VARCHAR(32) NOT NULL DEFAULT '',
 town VARCHAR(24) NOT NULL, kind VARCHAR(24) NOT NULL, state VARCHAR(16) NOT NULL, changes LONGTEXT NOT NULL CHECK(JSON_VALID(changes)),
 cash_account BIGINT UNSIGNED NOT NULL DEFAULT 0, cash_delta INT NOT NULL DEFAULT 0, item VARCHAR(48) NOT NULL DEFAULT '',
 quantity INT UNSIGNED NOT NULL DEFAULT 0, fame INT UNSIGNED NOT NULL DEFAULT 0, skill VARCHAR(24) NOT NULL DEFAULT '',
 xp INT UNSIGNED NOT NULL DEFAULT 0, available_at BIGINT UNSIGNED NOT NULL, created BIGINT UNSIGNED NOT NULL,
 receipt VARCHAR(64) NOT NULL DEFAULT '', target VARCHAR(32) NOT NULL DEFAULT '', KEY fo_order_state(state,created), KEY fo_order_actor(actor,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_contracts (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, gang_id VARCHAR(32) NOT NULL, origin VARCHAR(24) NOT NULL, destination VARCHAR(24) NOT NULL,
 item VARCHAR(48) NOT NULL, quantity INT UNSIGNED NOT NULL, reward INT UNSIGNED NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'open',
 actor VARCHAR(64) NOT NULL DEFAULT '', expires BIGINT UNSIGNED NOT NULL, created BIGINT UNSIGNED NOT NULL, KEY fo_contract_state(state,expires)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_challenges (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, challenger VARCHAR(32) NOT NULL, rival VARCHAR(32) NOT NULL,
 town VARCHAR(24) NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'pending', expires BIGINT UNSIGNED NOT NULL, created BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_bounties (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, issuer VARCHAR(32) NOT NULL, target VARCHAR(32) NOT NULL,
 amount INT UNSIGNED NOT NULL, state VARCHAR(16) NOT NULL DEFAULT 'open', created BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_clock (id TINYINT PRIMARY KEY,last_tick BIGINT UNSIGNED NOT NULL);
INSERT IGNORE INTO fo_clock VALUES(1,0);

CREATE TABLE IF NOT EXISTS fo_shop_cash (site VARCHAR(48) PRIMARY KEY, reserve INT UNSIGNED NOT NULL, next_robbery BIGINT UNSIGNED NOT NULL DEFAULT 0) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS fo_event_robberies (event_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,site VARCHAR(48) NOT NULL,amount INT UNSIGNED NOT NULL,applied TINYINT NOT NULL DEFAULT 0) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fo_event_outcomes (event_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,gang_id VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,town VARCHAR(24) NOT NULL,gain INT UNSIGNED NOT NULL,applied TINYINT NOT NULL DEFAULT 0) ENGINE=InnoDB;

-- ===== frontier_bank/sql/001_bank.sql =====
CREATE TABLE IF NOT EXISTS fbank_payments (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 actor VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 owner_type VARCHAR(16) NOT NULL, owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 kind VARCHAR(16) NOT NULL, debit_id BIGINT UNSIGNED NOT NULL DEFAULT 0, credit_id BIGINT UNSIGNED NOT NULL DEFAULT 0,
 amount BIGINT UNSIGNED NOT NULL, reference_id VARCHAR(64) NOT NULL DEFAULT '', reason VARCHAR(255) NOT NULL,
 state VARCHAR(16) NOT NULL DEFAULT 'pending', receipt VARCHAR(64) NOT NULL DEFAULT '', created BIGINT UNSIGNED NOT NULL,
 KEY fbank_pending(state,created), KEY fbank_actor(actor,state)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fbank_loans (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 owner_type VARCHAR(16) NOT NULL, owner_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 account_id BIGINT UNSIGNED NOT NULL, active_account BIGINT UNSIGNED NULL UNIQUE,
 applicant VARCHAR(64) NOT NULL, applicant_name VARCHAR(193) NOT NULL, branch VARCHAR(24) NOT NULL,
 principal INT UNSIGNED NOT NULL,total INT UNSIGNED NOT NULL,paid INT UNSIGNED NOT NULL DEFAULT 0,
 days INT UNSIGNED NOT NULL,installment INT UNSIGNED NOT NULL,rate INT UNSIGNED NOT NULL,
 state VARCHAR(16) NOT NULL, reviewer VARCHAR(64) NOT NULL DEFAULT '', reason VARCHAR(255) NOT NULL,
 created BIGINT UNSIGNED NOT NULL,started BIGINT UNSIGNED NOT NULL DEFAULT 0,late BOOLEAN NOT NULL DEFAULT FALSE,
 payment_id CHAR(32) NULL, KEY fbank_loan_owner(owner_type,owner_id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fbank_boxes (
 id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 character_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 branch VARCHAR(24) NOT NULL, tier VARCHAR(16) NOT NULL,
 paid_until BIGINT UNSIGNED NOT NULL DEFAULT 0, state VARCHAR(16) NOT NULL DEFAULT 'pending',
 payment_id CHAR(32) NULL, UNIQUE KEY fbank_box_owner(character_id,branch)
) ENGINE=InnoDB;

-- ===== frontier_shops/sql/001_shops.sql =====
CREATE TABLE IF NOT EXISTS `frontier_shops_orders` (
    `id` CHAR(36) PRIMARY KEY,
    `character_id` VARCHAR(64) NOT NULL,
    `shop` VARCHAR(48) NOT NULL,
    `mode` VARCHAR(8) NOT NULL,
    `state` VARCHAR(16) NOT NULL,
    `account` BIGINT UNSIGNED NOT NULL,
    `total` INT UNSIGNED NOT NULL,
    `lines` MEDIUMTEXT NOT NULL,
    `issue` VARCHAR(128) DEFAULT NULL,
    `receipt` VARCHAR(64) DEFAULT NULL,
    `created` BIGINT UNSIGNED NOT NULL,
    KEY `shop_worker` (`character_id`, `created`),
    KEY `shop_recovery` (`state`, `created`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== frontier_character/sql/001_gazette.sql =====
CREATE TABLE IF NOT EXISTS frontier_gazette (
 article_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 region VARCHAR(24) NOT NULL, category VARCHAR(24) NOT NULL,
 headline VARCHAR(160) NOT NULL, body TEXT NOT NULL,
 published BIGINT UNSIGNED NOT NULL, expires BIGINT UNSIGNED NOT NULL DEFAULT 0,
 KEY gazette_edition(region,published)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ===== Startup DDL from frontier_farming/server.lua =====
CREATE TABLE IF NOT EXISTS ff_water_sites(id CHAR(32) PRIMARY KEY,x DOUBLE NOT NULL,y DOUBLE NOT NULL,z DOUBLE NOT NULL,name VARCHAR(64) NOT NULL);
CREATE TABLE IF NOT EXISTS ff_confiscations(id CHAR(32) PRIMARY KEY,facility CHAR(32) NOT NULL,plot CHAR(32) NOT NULL,owner_type VARCHAR(16) NOT NULL,owner_id VARCHAR(64) NOT NULL,snapshot LONGTEXT NOT NULL,reason VARCHAR(32) NOT NULL,created BIGINT NOT NULL);
CREATE TABLE IF NOT EXISTS ff_horse_sales(id CHAR(32) PRIMARY KEY,source_id CHAR(32) NOT NULL,dest_id CHAR(32) NOT NULL,source_state LONGTEXT NOT NULL,dest_state LONGTEXT NOT NULL,debit BIGINT NOT NULL,credit BIGINT NOT NULL,amount BIGINT NOT NULL,phase VARCHAR(16) NOT NULL,INDEX(source_id,phase),INDEX(dest_id,phase));
CREATE TABLE IF NOT EXISTS ff_public_horse_sales(id CHAR(32) PRIMARY KEY,source_id CHAR(32) NOT NULL,horse_id VARCHAR(32) NOT NULL,buyer VARCHAR(64) NOT NULL,stable VARCHAR(32) NOT NULL,model VARCHAR(80) NOT NULL,name VARCHAR(64) NOT NULL,record LONGTEXT NOT NULL,source_state LONGTEXT NOT NULL,amount BIGINT NOT NULL,phase VARCHAR(16) NOT NULL,INDEX(source_id,phase));
CREATE TABLE IF NOT EXISTS ff_animal_orders(order_id CHAR(32) PRIMARY KEY,facility CHAR(32) NOT NULL,after_state LONGTEXT NOT NULL,INDEX(facility));
CREATE TABLE IF NOT EXISTS ff_orders(id CHAR(32) PRIMARY KEY,actor VARCHAR(64) NOT NULL,owner_type VARCHAR(16) NOT NULL,owner_id VARCHAR(64) NOT NULL,storage VARCHAR(80) NOT NULL,bank BIGINT NOT NULL,item VARCHAR(48) NOT NULL,quantity INT NOT NULL,amount INT NOT NULL,phase VARCHAR(16) NOT NULL,created BIGINT NOT NULL,INDEX(actor,phase),INDEX(owner_id,phase));
CREATE TABLE IF NOT EXISTS ff_facilities(id CHAR(32) PRIMARY KEY,plot CHAR(32) NOT NULL,owner_type VARCHAR(16) NOT NULL,owner_id VARCHAR(64) NOT NULL,kind VARCHAR(16) NOT NULL,size VARCHAR(16) NOT NULL,storage VARCHAR(80),state LONGTEXT NOT NULL,INDEX(owner_type,owner_id));
CREATE TABLE IF NOT EXISTS ff_operations(id CHAR(32) PRIMARY KEY,facility CHAR(32) NOT NULL UNIQUE,storage VARCHAR(80) NOT NULL,changes LONGTEXT NOT NULL,after_state LONGTEXT NOT NULL);

-- ===== Startup DDL from frontier_events/server.lua =====
CREATE TABLE IF NOT EXISTS frontier_world_events (id CHAR(32) PRIMARY KEY,template VARCHAR(32) NOT NULL,town VARCHAR(24) NOT NULL,destination VARCHAR(24) NOT NULL DEFAULT '',actor VARCHAR(64) NOT NULL DEFAULT '',step INT NOT NULL DEFAULT 1,expires BIGINT UNSIGNED NOT NULL,announced TINYINT NOT NULL DEFAULT 0,state VARCHAR(16) NOT NULL DEFAULT 'open',account_id BIGINT UNSIGNED NOT NULL DEFAULT 0,reward INT NOT NULL DEFAULT 0,KEY event_state(state,expires)) ENGINE=InnoDB;
ALTER TABLE frontier_world_events ADD COLUMN IF NOT EXISTS format_version TINYINT UNSIGNED NOT NULL DEFAULT 1;


-- All required resources seed their normal runtime records on startup.
SELECT 'Frontier clean schema installed; now start the matching resources.' AS result,
 (SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_TYPE='BASE TABLE') AS tables_created,
 (SELECT COUNT(*) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA=DATABASE() AND ROUTINE_TYPE='PROCEDURE') AS procedures_created,
 (SELECT COUNT(*) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA=DATABASE()) AS triggers_created;
