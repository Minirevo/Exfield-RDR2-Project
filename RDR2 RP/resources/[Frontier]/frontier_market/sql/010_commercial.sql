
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
