-- Apply once with server stopped, after 011_specialty.sql. Safe to reapply.
-- MariaDB 10.4 compatible; all business/market history is retained.
CREATE TABLE IF NOT EXISTS frontier_business_receipt_queue (
 seq BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
 source_kind ENUM('delivery','sale','specialty') NOT NULL,
 reference_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 UNIQUE KEY ix_receipt_event(source_kind,reference_id)
) ENGINE=InnoDB;

DROP TRIGGER IF EXISTS frontier_perf_delivery_receipt;
DROP TRIGGER IF EXISTS frontier_perf_sale_receipt;
DROP TRIGGER IF EXISTS frontier_perf_specialty_receipt;
DELIMITER //
CREATE TRIGGER frontier_perf_delivery_receipt AFTER UPDATE ON frontier_trade_deliveries
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND OLD.state<>'complete' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('delivery',NEW.id);
 END IF;
END//
CREATE TRIGGER frontier_perf_sale_receipt AFTER UPDATE ON frontier_trade_sales
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND OLD.state<>'complete' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('sale',NEW.id);
 END IF;
END//
CREATE TRIGGER frontier_perf_specialty_receipt AFTER UPDATE ON frontier_market_specialty
FOR EACH ROW BEGIN
 IF NEW.state='done' AND OLD.state<>'done' THEN
  INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id) VALUES('specialty',NEW.id);
 END IF;
END//
DELIMITER ;

-- Populate only outstanding receipts from older transactions. New events are
-- persisted in the same SQL transaction as completion; no historical scans at runtime.
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'delivery',d.id FROM frontier_trade_deliveries d JOIN frontier_trade_contracts c ON c.id=d.contract_id
 JOIN frontier_trade_requests r ON r.id=c.request_id
 LEFT JOIN fb_companies b ON b.id=r.buyer_id LEFT JOIN fb_companies s ON s.id=c.seller_id
 WHERE d.state='complete' AND (
 ((b.id IS NOT NULL OR LEFT(r.buyer_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(b.id IS NULL,'character','company') AND x.owner_id=r.buyer_id AND x.reference_id=CONCAT('trade:delivery:',d.id)))
 OR ((s.id IS NOT NULL OR LEFT(c.seller_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(s.id IS NULL,'character','company') AND x.owner_id=c.seller_id AND x.reference_id=CONCAT('trade:delivery:',d.id))));
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'sale',s.id FROM frontier_trade_sales s JOIN frontier_trade_offers o ON o.id=s.offer_id
 LEFT JOIN fb_companies b ON b.id=s.buyer_id LEFT JOIN fb_companies c ON c.id=o.seller_id
 WHERE s.state='complete' AND (
 ((b.id IS NOT NULL OR LEFT(s.buyer_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(b.id IS NULL,'character','company') AND x.owner_id=s.buyer_id AND x.reference_id=CONCAT('trade:sale:',s.id)))
 OR ((c.id IS NOT NULL OR LEFT(o.seller_id,2)='f_') AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type=IF(c.id IS NULL,'character','company') AND x.owner_id=o.seller_id AND x.reference_id=CONCAT('trade:sale:',s.id))));
INSERT IGNORE INTO frontier_business_receipt_queue(source_kind,reference_id)
SELECT 'specialty',j.id FROM frontier_market_specialty j WHERE j.state='done'
 AND NOT EXISTS(SELECT 1 FROM fb_receipts x WHERE x.owner_type='company' AND x.owner_id=j.company AND x.reference_id=CONCAT('market:specialty:',j.id));

ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_match(state,item_id,active_sale,expires_at,unit_minor);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_region(market_id,item_id,state,active_sale,expires_at);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_request_region(market_id,item_id,state,active_contract,expires_at);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_request_match(state,active_contract,expires_at,item_id);
ALTER TABLE frontier_trade_deliveries ADD INDEX IF NOT EXISTS ix_perf_delivery_claim(contract_id,state,claimed_at);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_work(state,id);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_expiry(state,deadline);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_company_state(company,state);
ALTER TABLE frontier_market_specialty ADD INDEX IF NOT EXISTS ix_perf_specialty_wallet(buyer_bank,state);
ALTER TABLE fb_receipts ADD INDEX IF NOT EXISTS ix_perf_receipt_view(owner_type,owner_id,hidden,created);
ALTER TABLE fb_companies ADD INDEX IF NOT EXISTS ix_perf_business_tax(status,next_tax);
ALTER TABLE fb_companies ADD INDEX IF NOT EXISTS ix_perf_business_dividend(status,next_dividend);
ALTER TABLE fb_licenses ADD INDEX IF NOT EXISTS ix_perf_license_tax(active,next_tax);
ALTER TABLE fb_proposals ADD INDEX IF NOT EXISTS ix_perf_proposal_expiry(status,expires);
ALTER TABLE frontier_inventory_containers ADD INDEX IF NOT EXISTS ix_perf_ground_expiry(kind,expires_at);
