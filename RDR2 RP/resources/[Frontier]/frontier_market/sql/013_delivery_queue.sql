-- Apply with FXServer stopped, after 012_performance.sql.
-- Preserve all deliveries, transactions and receipts. Queue is a derived projection.
CREATE TABLE IF NOT EXISTS frontier_market_delivery_queue (
 delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL PRIMARY KEY,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 KEY ix_market_delivery_queue_merchant(merchant,delivery_id)
) ENGINE=InnoDB;

DROP TRIGGER IF EXISTS frontier_market_queue_delivery_update;
DROP TRIGGER IF EXISTS frontier_market_queue_freight_insert;
DELIMITER //
CREATE TRIGGER frontier_market_queue_delivery_update AFTER UPDATE ON frontier_trade_deliveries
FOR EACH ROW BEGIN
 IF NEW.state='complete' AND NEW.claimed_at IS NULL
 AND (OLD.state<>'complete' OR OLD.claimed_at IS NOT NULL) THEN
  INSERT IGNORE INTO frontier_market_delivery_queue(delivery_id,merchant)
  SELECT NEW.id,p.merchant FROM frontier_trade_contracts c
  JOIN frontier_market_procurement p ON p.request_id=c.request_id
  JOIN frontier_trade_requests r ON r.id=c.request_id AND r.buyer_id=p.merchant
  WHERE c.id=NEW.contract_id
  AND NOT EXISTS(SELECT 1 FROM frontier_market_freight f WHERE f.delivery_id=NEW.id);
 ELSEIF NEW.claimed_at IS NOT NULL OR NEW.state<>'complete' THEN
  IF OLD.state='complete' AND OLD.claimed_at IS NULL THEN
   DELETE FROM frontier_market_delivery_queue WHERE delivery_id=NEW.id;
  END IF;
 END IF;
END//
CREATE TRIGGER frontier_market_queue_freight_insert AFTER INSERT ON frontier_market_freight
FOR EACH ROW BEGIN
 DELETE FROM frontier_market_delivery_queue WHERE delivery_id=NEW.delivery_id;
END//
DELIMITER ;

-- Reconcile pre-upgrade unclaimed deliveries only; never reset a delivery.
DELETE q FROM frontier_market_delivery_queue q
 LEFT JOIN frontier_trade_deliveries d ON d.id=q.delivery_id
 LEFT JOIN frontier_market_freight f ON f.delivery_id=q.delivery_id
 WHERE d.id IS NULL OR d.state<>'complete' OR d.claimed_at IS NOT NULL OR f.id IS NOT NULL;
INSERT IGNORE INTO frontier_market_delivery_queue(delivery_id,merchant)
 SELECT d.id,p.merchant FROM frontier_trade_deliveries d
 JOIN frontier_trade_contracts c ON c.id=d.contract_id
 JOIN frontier_market_procurement p ON p.request_id=c.request_id
 JOIN frontier_trade_requests r ON r.id=c.request_id AND r.buyer_id=p.merchant
 LEFT JOIN frontier_market_freight f ON f.delivery_id=d.id
 WHERE d.state='complete' AND d.claimed_at IS NULL AND f.id IS NULL;

ALTER TABLE fb_storage_audit ADD INDEX IF NOT EXISTS ix_perf_audit_company_created(company_id,created,request_id,actor);
ALTER TABLE frontier_trade_deliveries ADD INDEX IF NOT EXISTS ix_perf_pending_claim(state,claimed_at,id);
ALTER TABLE frontier_trade_requests ADD INDEX IF NOT EXISTS ix_perf_open_expiry(state,expires_at,id);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_seller(seller_id,expires_at,id);
ALTER TABLE frontier_trade_offers ADD INDEX IF NOT EXISTS ix_perf_offer_open(state,expires_at,id);
