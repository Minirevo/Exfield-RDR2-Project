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
