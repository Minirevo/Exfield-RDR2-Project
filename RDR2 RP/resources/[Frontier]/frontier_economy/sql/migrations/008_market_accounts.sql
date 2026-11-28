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
