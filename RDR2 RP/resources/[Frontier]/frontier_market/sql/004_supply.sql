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
