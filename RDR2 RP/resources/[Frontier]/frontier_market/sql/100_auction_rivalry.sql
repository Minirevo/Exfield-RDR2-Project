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
