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
