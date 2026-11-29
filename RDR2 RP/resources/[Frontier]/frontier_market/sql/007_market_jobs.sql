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
