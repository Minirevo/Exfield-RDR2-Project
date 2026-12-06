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
