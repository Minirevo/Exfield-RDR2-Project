-- Employment V2 pilot, apply after Economy V3 / auction rivalry.
CREATE TABLE IF NOT EXISTS frontier_employment_contracts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 profession VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 position_id VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 kind ENUM('permanent','temporary') NOT NULL,
 state ENUM('hired','resigning','resigned','completed','cancelled') NOT NULL DEFAULT 'hired',
 hourly INT UNSIGNED NOT NULL, quality INT UNSIGNED NOT NULL,
 quota INT UNSIGNED NOT NULL DEFAULT 0, reward INT UNSIGNED NOT NULL DEFAULT 0,
 units INT UNSIGNED NOT NULL DEFAULT 0, work_seconds BIGINT UNSIGNED NOT NULL DEFAULT 0,
 earned BIGINT UNSIGNED NOT NULL DEFAULT 0, penalty INT UNSIGNED NOT NULL DEFAULT 0,
 created BIGINT UNSIGNED NOT NULL,
 current_key VARCHAR(140) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('hired','resigning') THEN CONCAT(worker,':',employer,':',kind) ELSE NULL END) STORED,
 UNIQUE KEY ix_employment_contract(current_key),KEY ix_employment_worker(worker,state),KEY ix_employment_vacancy(employer,position_id,state),KEY ix_employment_contract_due(state,kind,created)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_shifts (
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 bank_id BIGINT UNSIGNED NOT NULL, cash_id BIGINT UNSIGNED NOT NULL,
 state ENUM('funding','active','paying','refunding','done','cancelled') NOT NULL DEFAULT 'funding',
 budget INT UNSIGNED NOT NULL, hourly INT UNSIGNED NOT NULL, bonus INT UNSIGNED NOT NULL DEFAULT 0,
 work_seconds INT UNSIGNED NOT NULL DEFAULT 0, units INT UNSIGNED NOT NULL DEFAULT 0,
 payout INT UNSIGNED NOT NULL DEFAULT 0,
 started BIGINT UNSIGNED NOT NULL,last_action BIGINT UNSIGNED NOT NULL,
 next_attempt BIGINT UNSIGNED NOT NULL DEFAULT 0,
 active_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS
 (CASE WHEN state IN ('funding','active','paying','refunding') THEN worker ELSE NULL END) STORED,
 UNIQUE KEY ix_employment_active(active_worker), KEY ix_employment_recovery(state,next_attempt),
 FOREIGN KEY(contract_id) REFERENCES frontier_employment_contracts(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_reputation (
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 rating INT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(worker,employer)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_employment_harvests (
 claim_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity INT UNSIGNED NOT NULL, bonus INT UNSIGNED NOT NULL,
 created BIGINT UNSIGNED NOT NULL,
 KEY ix_employment_supply(merchant,item_id,created),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_harvest;
DELIMITER //
CREATE PROCEDURE frontier_employment_harvest(
 IN p_claim CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_count INT UNSIGNED,IN p_bonus INT UNSIGNED,IN p_at BIGINT UNSIGNED)
proc: BEGIN
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_state VARCHAR(12);DECLARE v_prof VARCHAR(24);
 DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;DECLARE v_seconds INT;
 DECLARE v_last BIGINT;DECLARE v_added INT;DECLARE v_pay INT;DECLARE v_quota INT;DECLARE v_total INT;
 DECLARE v_qty BIGINT DEFAULT 0;DECLARE v_weight BIGINT;DECLARE v_limit BIGINT;DECLARE v_revision BIGINT;DECLARE v_grams INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_harvests WHERE claim_id=p_claim AND shift_id=p_shift AND merchant=p_merchant AND item_id=p_item AND quantity=p_count) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,c.profession,s.state,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_prof,v_state,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_total
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker FOR UPDATE;
 IF v_contract IS NULL OR v_state<>'active' OR p_count<1 OR p_count>100 OR p_bonus>100
 OR NOT EXISTS(SELECT 1 FROM frontier_gather_claims g WHERE g.id=p_claim AND g.character_id=p_worker AND g.phase=0
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.employment')) USING ascii) COLLATE ascii_bin=p_shift
 AND CONVERT(JSON_UNQUOTE(JSON_EXTRACT(g.payload,'$.item')) USING ascii) COLLATE ascii_bin=p_item
 AND JSON_EXTRACT(g.payload,'$.count')=p_count)
 OR NOT ((v_prof='logging' AND p_merchant='strawberry_mill' AND p_item='wood') OR
 (v_prof='mining' AND ((p_merchant='annesburg_mine' AND p_item IN ('coal','iron_ore','gather_stone')) OR
 (p_merchant='annesburg_metals' AND p_item IN ('gather_copper_ore','gather_gold_ore'))))) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_added=LEAST(300,GREATEST(0,CAST(p_at AS SIGNED)-CAST(v_last AS SIGNED)));
 SET v_pay=IF(v_kind='permanent',FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus*p_count,0);
 IF v_pay>v_budget OR (v_kind='temporary' AND v_total>=v_quota) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_revision,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=p_item AND max_stack>1;
 SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
 SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=p_item;
 IF v_revision IS NULL OR v_grams IS NULL OR v_qty+p_count>1000 OR v_weight+p_count*v_grams>v_limit THEN
  ROLLBACK;SELECT 'employer_stock_full' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,p_item,p_count)
 ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;
 INSERT INTO frontier_employment_harvests VALUES(p_claim,p_shift,p_merchant,p_item,p_count,IF(v_kind='permanent',p_bonus*p_count,0),p_at);
 UPDATE frontier_employment_shifts SET units=units+p_count,work_seconds=work_seconds+v_added,
 bonus=bonus+IF(v_kind='permanent',p_bonus*p_count,0),last_action=GREATEST(last_action,p_at) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+p_count,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;
