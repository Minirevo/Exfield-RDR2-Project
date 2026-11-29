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
