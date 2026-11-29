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
