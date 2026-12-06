-- Apply after 005 and the existing freight/market migrations.
ALTER TABLE fl_wagons MODIFY owner_type ENUM('character','company','employment') NOT NULL;
ALTER TABLE fl_contracts MODIFY carrier_type ENUM('character','company','employment') NULL;
ALTER TABLE fl_contracts ADD COLUMN IF NOT EXISTS employment_started BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS employment_picked BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD COLUMN IF NOT EXISTS employment_delivered BIGINT UNSIGNED NOT NULL DEFAULT 0,
 ADD INDEX IF NOT EXISTS ix_fleet_carrier (carrier_type,carrier_id,state);
CREATE TABLE IF NOT EXISTS fl_employment_leases(
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 wagon_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 employer VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 returned_at BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
 courier_phase ENUM('none','pickup','transit','settling') NOT NULL DEFAULT 'none',
 courier_started BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_picked BIGINT UNSIGNED NOT NULL DEFAULT 0,
 courier_delivered BIGINT UNSIGNED NOT NULL DEFAULT 0,
 active_wagon CHAR(32) CHARACTER SET ascii COLLATE ascii_bin GENERATED ALWAYS AS (CASE WHEN returned_at=0 THEN RTRIM(wagon_id) ELSE NULL END) STORED,
 UNIQUE KEY ix_fleet_active_wagon(active_wagon),KEY ix_fleet_wagon_history(wagon_id,returned_at),
 KEY ix_fleet_open(returned_at,shift_id),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fl_employment_credits(
 id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 shift_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 kind ENUM('freight','courier') NOT NULL,
 seconds INT UNSIGNED NOT NULL,bonus INT UNSIGNED NOT NULL,
 created BIGINT UNSIGNED NOT NULL,
 xp_applied TINYINT NOT NULL DEFAULT 0,
 KEY ix_fleet_xp(xp_applied,created),
 FOREIGN KEY(shift_id) REFERENCES frontier_employment_shifts(id)
) ENGINE=InnoDB;
DROP PROCEDURE IF EXISTS frontier_employment_transport_finish;
DELIMITER //
CREATE PROCEDURE frontier_employment_transport_finish(IN p_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,IN p_shift CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,IN p_kind VARCHAR(12))
proc:BEGIN
 DECLARE v_worker VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_wagon CHAR(32) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_contract CHAR(36) CHARACTER SET ascii COLLATE ascii_bin;
 DECLARE v_kind VARCHAR(12);DECLARE v_quota INT;DECLARE v_units INT;
 DECLARE v_hourly INT;DECLARE v_budget INT;DECLARE v_bonus INT;DECLARE v_seconds INT;
 DECLARE v_started BIGINT;DECLARE v_picked BIGINT;DECLARE v_delivered BIGINT;
 DECLARE v_reward INT DEFAULT 25;DECLARE v_add INT;DECLARE v_pay INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK;RESIGNAL;END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM fl_employment_credits WHERE id=p_id AND shift_id=p_shift AND kind=p_kind) THEN COMMIT;SELECT 'ok' AS code;LEAVE proc;END IF;
 SELECT s.worker,l.wagon_id,s.contract_id,c.kind,c.quota,c.units,s.hourly,s.budget,s.bonus,s.work_seconds
 INTO v_worker,v_wagon,v_contract,v_kind,v_quota,v_units,v_hourly,v_budget,v_bonus,v_seconds
 FROM frontier_employment_shifts s JOIN frontier_employment_contracts c ON c.id=s.contract_id
 JOIN fl_employment_leases l ON l.shift_id=s.id AND l.worker=s.worker AND l.employer=s.employer
 WHERE s.id=p_shift AND s.state='active' AND c.profession='transportation' AND l.returned_at=0 FOR UPDATE;
 IF v_worker IS NULL THEN ROLLBACK;SELECT 'shift_unavailable' AS code;LEAVE proc;END IF;
 IF p_kind='freight' THEN
  SELECT employment_started,employment_picked,employment_delivered,LEAST(100,GREATEST(25,FLOOR(reward*.15))) INTO v_started,v_picked,v_delivered,v_reward
  FROM fl_contracts WHERE id=p_id AND carrier_type='employment' AND carrier_id=p_shift AND carrier_actor=v_worker AND wagon_id=v_wagon AND customer_type='market' AND state='xp' FOR UPDATE;
 ELSEIF p_kind='courier' THEN
  SELECT courier_started,courier_picked,courier_delivered INTO v_started,v_picked,v_delivered FROM fl_employment_leases WHERE shift_id=p_shift AND courier_id=p_id AND courier_phase='settling' FOR UPDATE;
 END IF;
 IF v_started IS NULL OR v_started=0 OR v_picked<v_started OR v_delivered<=v_picked OR v_delivered>UNIX_TIMESTAMP() THEN ROLLBACK;SELECT 'invalid_delivery' AS code;LEAVE proc;END IF;
 SET v_add=LEAST(1800,v_delivered-v_started);
 IF v_kind='temporary' THEN SET v_pay=0;
 ELSE
  SET v_pay=LEAST(v_reward,GREATEST(0,v_budget-v_bonus-FLOOR(v_seconds*v_hourly/3600)));
  IF v_hourly>0 THEN SET v_add=LEAST(v_add,GREATEST(0,FLOOR((v_budget-v_bonus-v_pay)*3600/v_hourly)-v_seconds));END IF;
 END IF;
 INSERT INTO fl_employment_credits(id,shift_id,worker,kind,seconds,bonus,created,xp_applied) VALUES(p_id,p_shift,v_worker,p_kind,v_add,v_pay,UNIX_TIMESTAMP(),IF(p_kind='freight',1,0));
 UPDATE frontier_employment_shifts SET units=units+1,work_seconds=work_seconds+v_add,bonus=bonus+v_pay,last_action=GREATEST(last_action,v_delivered) WHERE id=p_shift;
 UPDATE frontier_employment_contracts SET units=units+1,work_seconds=work_seconds+v_add WHERE id=v_contract;
 IF p_kind='freight' THEN UPDATE fl_contracts SET state='complete' WHERE id=p_id AND state='xp';
 ELSE UPDATE fl_employment_leases SET courier_phase='none',courier_id=NULL WHERE shift_id=p_shift AND courier_id=p_id;END IF;
 COMMIT;SELECT 'ok' AS code;
END//
DELIMITER ;
