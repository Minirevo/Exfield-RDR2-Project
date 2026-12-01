-- Apply after 004. Only 13 aggregate lanes per farm.
CREATE TABLE IF NOT EXISTS frontier_employment_farm_lanes(
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 crop VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT '',
 phase VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 ready_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 revision BIGINT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(merchant,lane)
) ENGINE=InnoDB;
INSERT IGNORE INTO frontier_employment_farm_lanes(merchant,lane,crop,phase,ready_at) VALUES
('emerald_ranch_farm','field1','wheat','harvest',0),
('emerald_ranch_farm','field2','corn','water',0),
('emerald_ranch_farm','field3','potato','plant',0),
('emerald_ranch_farm','field4','wheat','fertilize',0),
('emerald_ranch_farm','field5','corn','harvest',0),
('emerald_ranch_farm','field6','potato','plant',0),
('emerald_ranch_farm','feed','','feed',0),
('emerald_ranch_farm','drink','','drink',0),
('emerald_ranch_farm','eggs','','eggs',0),
('emerald_ranch_farm','milk','','milk',0),
('emerald_ranch_farm','manure','','manure',0),
('emerald_ranch_farm','wool','','wool',0),
('emerald_ranch_farm','slaughter','','slaughter',0),
('rhodes_fields','field1','cotton','harvest',0),
('rhodes_fields','field2','tobacco','water',0),
('rhodes_fields','field3','broccoli','plant',0),
('rhodes_fields','field4','cotton','fertilize',0),
('rhodes_fields','field5','tobacco','harvest',0),
('rhodes_fields','field6','broccoli','plant',0),
('rhodes_fields','feed','','feed',0),
('rhodes_fields','drink','','drink',0),
('rhodes_fields','eggs','','eggs',0),
('rhodes_fields','milk','','milk',0),
('rhodes_fields','manure','','manure',0),
('rhodes_fields','wool','','wool',0),
('rhodes_fields','slaughter','','slaughter',0);
CREATE TABLE IF NOT EXISTS frontier_employment_farm_receipts(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 revision BIGINT UNSIGNED NOT NULL,
 bonus INT UNSIGNED NOT NULL,
 xp_applied TINYINT NOT NULL DEFAULT 0,
 created BIGINT UNSIGNED NOT NULL,
 KEY ix_farm_xp(xp_applied,id),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_farm_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_farm_finish(
 IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_lane VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_revision BIGINT UNSIGNED,IN p_bonus INT UNSIGNED,IN p_seconds INT UNSIGNED)
proc: BEGIN
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_phase VARCHAR(24);DECLARE v_crop VARCHAR(24);DECLARE v_next VARCHAR(24);
 DECLARE v_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL;
 DECLARE v_input VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL;
 DECLARE v_count INT DEFAULT 0;DECLARE v_input_count INT DEFAULT 0;DECLARE v_wait INT;
 DECLARE v_kind VARCHAR(12);DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;
 DECLARE v_seconds INT;DECLARE v_last BIGINT;DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_now BIGINT;DECLARE v_added INT;DECLARE v_rev BIGINT;DECLARE v_limit BIGINT;DECLARE v_weight BIGINT;
 DECLARE v_grams INT;DECLARE v_qty BIGINT;DECLARE v_ready BIGINT;DECLARE v_lane_rev BIGINT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_farm_receipts WHERE id=p_id AND shift_id=p_shift AND worker=p_worker AND merchant=p_merchant AND lane=p_lane AND revision=p_revision AND bonus=p_bonus) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_units
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker AND s.state='active' AND s.employer=p_merchant AND c.employer=s.employer AND c.profession='farming' FOR UPDATE;
 IF v_contract IS NULL OR p_merchant NOT IN ('emerald_ranch_farm','rhodes_fields') OR p_bonus>30 OR p_seconds<1 OR p_seconds>30 THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_now=UNIX_TIMESTAMP();SET v_added=LEAST(p_seconds,GREATEST(0,CAST(v_now AS SIGNED)-CAST(v_last AS SIGNED)));
 IF (v_kind='temporary' AND (v_units>=v_quota OR p_bonus<>0)) OR (v_kind='permanent' AND FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus>v_budget) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SELECT phase,crop,ready_at,revision INTO v_phase,v_crop,v_ready,v_lane_rev FROM frontier_employment_farm_lanes WHERE merchant=p_merchant AND lane=p_lane FOR UPDATE;
 IF v_phase IS NULL OR v_ready>v_now OR v_lane_rev<>p_revision THEN ROLLBACK;SELECT 'task_changed' AS code;LEAVE proc;END IF;
 SET v_next=v_phase;
 CASE v_phase
 WHEN 'plant' THEN SET v_next='water',v_wait=8,v_input=CONCAT('farm_seed_',v_crop),v_input_count=2;
 WHEN 'water' THEN SET v_next='fertilize',v_wait=8,v_input='farm_water',v_input_count=2;
 WHEN 'fertilize' THEN SET v_next='harvest',v_wait=120,v_input='farm_fertilizer',v_input_count=1;
 WHEN 'harvest' THEN SET v_next='plant',v_wait=8,v_item=CONCAT('farm_',v_crop),v_count=8;
 WHEN 'feed' THEN SET v_wait=95,v_input='farm_hay',v_input_count=3;
 WHEN 'drink' THEN SET v_wait=110,v_input='farm_water',v_input_count=3;
 WHEN 'eggs' THEN SET v_wait=105,v_item='farm_egg',v_count=6;
 WHEN 'milk' THEN SET v_wait=120,v_item='farm_milk',v_count=5;
 WHEN 'manure' THEN SET v_wait=100,v_item='farm_manure',v_count=6;
 WHEN 'wool' THEN SET v_wait=150,v_item='farm_wool',v_count=4;
 WHEN 'slaughter' THEN SET v_wait=180,v_item='farm_meat',v_count=5;
 ELSE ROLLBACK;SELECT 'invalid_task' AS code;LEAVE proc;
 END CASE;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_rev,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 IF v_rev IS NULL THEN ROLLBACK;SELECT 'stock_unavailable' AS code;LEAVE proc;END IF;
 -- Missing operational supplies are provided internally and immediately consumed.
 IF v_input IS NOT NULL THEN
  UPDATE frontier_stock_quantities SET quantity=quantity-LEAST(v_input_count,quantity-reserved) WHERE container_id=v_box AND item_id=v_input AND quantity>reserved;
 END IF;
 IF v_item IS NOT NULL THEN
  SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_item AND max_stack>1;
  SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
  SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=v_item;
  IF v_grams IS NULL OR v_qty+v_count>240 OR v_weight+v_count*v_grams>v_limit THEN
   ROLLBACK;SELECT 'stock_full' AS code;LEAVE proc;
  END IF;
  INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,v_item,v_count) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
  INSERT INTO frontier_employment_harvests VALUES(p_id,p_shift,p_merchant,v_item,v_count,p_bonus,v_now);
 END IF;
 IF v_item IS NOT NULL OR v_input IS NOT NULL THEN UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;END IF;
 UPDATE frontier_employment_farm_lanes SET phase=v_next,ready_at=v_now+v_wait,revision=revision+1 WHERE merchant=p_merchant AND lane=p_lane;
 INSERT INTO frontier_employment_farm_receipts(id,shift_id,worker,merchant,lane,revision,bonus,created) VALUES(p_id,p_shift,p_worker,p_merchant,p_lane,p_revision,p_bonus,v_now);
 UPDATE frontier_employment_shifts SET units=units+1,work_seconds=work_seconds+v_added,bonus=bonus+p_bonus,last_action=GREATEST(last_action,v_now) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+1,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;
