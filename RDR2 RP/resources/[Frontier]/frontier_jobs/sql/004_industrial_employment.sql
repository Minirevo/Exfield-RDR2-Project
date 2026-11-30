-- Apply after employment 003. Atomic company-stock conversion and wage credit.
CREATE TABLE IF NOT EXISTS frontier_employment_industry_xp(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 skill VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 applied TINYINT NOT NULL DEFAULT 0,
 KEY ix_industry_xp(applied,id),
 FOREIGN KEY(id) REFERENCES frontier_employment_harvests(claim_id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_industry_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_industry_finish(
 IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_skill VARCHAR(24) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_inputs TEXT,
 IN p_item VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin,
 IN p_count INT UNSIGNED,IN p_bonus INT UNSIGNED)
proc: BEGIN
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_box VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_budget INT;DECLARE v_hourly INT;DECLARE v_bonus INT;
 DECLARE v_seconds INT;DECLARE v_last BIGINT;DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_now BIGINT;DECLARE v_added INT;DECLARE v_rev BIGINT;DECLARE v_limit BIGINT;DECLARE v_weight BIGINT;
 DECLARE v_grams INT;DECLARE v_qty BIGINT;
 DECLARE v_keys TEXT;DECLARE v_i INT DEFAULT 0;DECLARE v_n INT;
 DECLARE v_input VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_count INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM frontier_employment_harvests h JOIN frontier_employment_industry_xp x ON x.id=h.claim_id WHERE h.claim_id=p_id AND h.shift_id=p_shift AND x.worker=p_worker AND h.merchant=p_merchant AND h.item_id=p_item AND h.quantity=p_count) THEN
  COMMIT;SELECT 'ok' AS code;LEAVE proc;
 END IF;
 SELECT s.contract_id,c.kind,s.budget,s.hourly,s.bonus,s.work_seconds,s.last_action,c.quota,c.units
 INTO v_contract,v_kind,v_budget,v_hourly,v_bonus,v_seconds,v_last,v_quota,v_units
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 WHERE s.id=p_shift AND s.worker=p_worker AND s.state='active' AND s.employer=CONCAT('ind_',p_merchant) AND c.employer=s.employer AND c.profession=p_skill FOR UPDATE;
 IF v_contract IS NULL OR p_bonus>40 OR COALESCE(JSON_VALID(p_inputs),0)<>1 THEN ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;END IF;
 IF JSON_TYPE(p_inputs)<>'OBJECT' OR NOT COALESCE(((p_merchant='strawberry_sawmill' AND p_skill='carpentry' AND p_item='wooden_planks' AND p_count=3 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.wood')=2)
 OR (p_merchant='strawberry_carpenter' AND p_skill='carpentry' AND p_item='prod_handle' AND p_count=2 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.wooden_planks')=1)
 OR (p_merchant='saint_denis_foundry' AND p_skill='metallurgy' AND p_item='iron_ingot' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.iron_ore')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='saint_denis_nailworks' AND p_skill='blacksmithing' AND p_item='prod_nails' AND p_count=8 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.iron_ingot')=1)
 OR (p_merchant='valentine_baker' AND p_skill='cooking' AND p_item='bread' AND p_count=3 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.flour')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='rhodes_mill' AND p_skill='milling' AND p_item='flour' AND p_count=2 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.farm_wheat')=3)
 OR (p_merchant='valentine_tannery' AND p_skill='leatherworking' AND p_item='prod_leather' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.farm_hide')=1 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='rhodes_leatherworks' AND p_skill='leatherworking' AND p_item='prod_leather_strap' AND p_count=3 AND JSON_LENGTH(p_inputs)=1 AND JSON_EXTRACT(p_inputs,'$.prod_leather')=1)
 OR (p_merchant='saint_denis_glassworks' AND p_skill='glassmaking' AND p_item='prod_glass' AND p_count=2 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_sand')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='rhodes_brickworks' AND p_skill='ceramics' AND p_item='prod_brick' AND p_count=2 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_clay')=2 AND JSON_EXTRACT(p_inputs,'$.coal')=1)
 OR (p_merchant='rhodes_potteryworks' AND p_skill='ceramics' AND p_item='prod_raw_pottery' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_clay')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='valentine_herbalworks' AND p_skill='medicine' AND p_item='prod_herbal_extract' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.gather_herbs')=2 AND JSON_EXTRACT(p_inputs,'$.water')=1)
 OR (p_merchant='saint_denis_apothecary' AND p_skill='medicine' AND p_item='tonic' AND p_count=1 AND JSON_LENGTH(p_inputs)=2 AND JSON_EXTRACT(p_inputs,'$.prod_herbal_extract')=1 AND JSON_EXTRACT(p_inputs,'$.prod_bottle')=1)),0) THEN
  ROLLBACK;SELECT 'invalid_work' AS code;LEAVE proc;
 END IF;
 SET v_now=UNIX_TIMESTAMP();SET v_added=LEAST(300,GREATEST(0,CAST(v_now AS SIGNED)-CAST(v_last AS SIGNED)));
 IF (v_kind='temporary' AND (v_units>=v_quota OR p_bonus<>0)) OR (v_kind='permanent' AND FLOOR((v_seconds+v_added)*v_hourly/3600)+v_bonus+p_bonus>v_budget) THEN
  ROLLBACK;SELECT 'shift_limit' AS code;LEAVE proc;
 END IF;
 SET v_box=CONCAT('mkt_',p_merchant);
 SELECT revision,weight_limit INTO v_rev,v_limit FROM frontier_inventory_containers WHERE id=v_box FOR UPDATE;
 IF v_rev IS NULL THEN ROLLBACK;SELECT 'stock_unavailable' AS code;LEAVE proc;END IF;
 SET v_keys=JSON_KEYS(p_inputs);SET v_n=JSON_LENGTH(v_keys);
 IF v_n<1 OR v_n>8 THEN ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;END IF;
 WHILE v_i<v_n DO
  SET v_input=JSON_UNQUOTE(JSON_EXTRACT(v_keys,CONCAT('$[',v_i,']')));
  SET v_count=JSON_EXTRACT(p_inputs,CONCAT('$."',v_input,'"'));
  IF v_input NOT REGEXP '^[a-z0-9_]+$' OR v_input=p_item OR v_count IS NULL OR v_count<1 OR v_count>100 THEN
   ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;
  END IF;
  SET v_grams=NULL;SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=v_input AND max_stack>1;
  IF v_grams IS NULL THEN ROLLBACK;SELECT 'invalid_inputs' AS code;LEAVE proc;END IF;
  UPDATE frontier_stock_quantities SET quantity=quantity-v_count WHERE container_id=v_box AND item_id=v_input AND quantity-reserved>=v_count;
  IF ROW_COUNT()<>1 THEN ROLLBACK;SELECT 'insufficient_stock' AS code;LEAVE proc;END IF;
  SET v_i=v_i+1;
 END WHILE;
 SET v_grams=NULL;SELECT grams INTO v_grams FROM frontier_inventory_items WHERE id=p_item AND max_stack>1;
 SELECT COALESCE(SUM(q.quantity*i.grams),0) INTO v_weight FROM frontier_stock_quantities q JOIN frontier_inventory_items i ON i.id=q.item_id WHERE q.container_id=v_box;
 SELECT COALESCE(SUM(quantity),0) INTO v_qty FROM frontier_stock_quantities WHERE container_id=v_box AND item_id=p_item;
 IF v_grams IS NULL OR v_qty+p_count>1000 OR v_weight+p_count*v_grams>v_limit THEN
  ROLLBACK;SELECT 'stock_full' AS code;LEAVE proc;
 END IF;
 INSERT INTO frontier_stock_quantities(container_id,item_id,quantity) VALUES(v_box,p_item,p_count) ON DUPLICATE KEY UPDATE quantity=quantity+VALUES(quantity);
 UPDATE frontier_inventory_containers SET revision=revision+1 WHERE id=v_box;
 INSERT INTO frontier_employment_harvests VALUES(p_id,p_shift,p_merchant,p_item,p_count,p_bonus,v_now);
 INSERT INTO frontier_employment_industry_xp(id,worker,skill) VALUES(p_id,p_worker,p_skill);
 UPDATE frontier_employment_shifts SET units=units+p_count,work_seconds=work_seconds+v_added,bonus=bonus+p_bonus,last_action=GREATEST(last_action,v_now) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+p_count,work_seconds=work_seconds+v_added WHERE id=v_contract;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;
