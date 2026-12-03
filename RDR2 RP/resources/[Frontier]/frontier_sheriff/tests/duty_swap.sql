-- Actual eight-container full atomic procedure, including unique instance IDs.
INSERT INTO frontier_inventory_items(id,owner_resource,definition,grams,max_stack) VALUES
 ('test_personal','test','{}',10,1),('test_duty','test','{}',10,1),('test_ammo','test','{}',1,100);
INSERT INTO frontier_inventory_containers(id,kind,slot_limit,weight_limit) VALUES
 ('b_test','storage',4,1000),('e_test','storage',4,1000),('p_test','player',10,1000),('r_test','storage',10,1000),
 ('lawhold_b_test','storage',4,1000),('lawhold_e_test','storage',4,1000),('lawhold_p_test','storage',10,1000),('lawhold_r_test','storage',10,1000);
INSERT INTO frontier_inventory_slots(container_id,slot,item_id,quantity,metadata,instance_id) VALUES
 ('e_test',2,'test_personal',1,'{"condition":42}','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
 ('lawhold_e_test',2,'test_duty',1,'{"condition":77,"sheriff_department":"valentine"}','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
 ('r_test',3,'test_ammo',12,'{}',NULL);
SET @enter=JSON_ARRAY(
 JSON_OBJECT('id','b_test','revision',0,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','e_test','revision',0,'entries',JSON_ARRAY(JSON_OBJECT('slot',2,'item','test_duty','quantity',1,'metadata','{"condition":77,"sheriff_department":"valentine"}','instance','bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'))),
 JSON_OBJECT('id','lawhold_b_test','revision',0,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','lawhold_e_test','revision',0,'entries',JSON_ARRAY(JSON_OBJECT('slot',2,'item','test_personal','quantity',1,'metadata','{"condition":42}','instance','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'))),
 JSON_OBJECT('id','lawhold_p_test','revision',0,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','lawhold_r_test','revision',0,'entries',JSON_ARRAY(JSON_OBJECT('slot',3,'item','test_ammo','quantity',12,'metadata','{}'))),
 JSON_OBJECT('id','p_test','revision',0,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','r_test','revision',0,'entries',JSON_ARRAY())
);
CALL frontier_inventory_logistics_commit_v1('lawswap:test_enter','resource:frontier_sheriff','enter',@enter);
CALL frontier_inventory_logistics_commit_v1('lawswap:test_enter','resource:frontier_sheriff','enter',@enter);
DELIMITER //
CREATE PROCEDURE assert_duty_swap()
BEGIN
 IF (SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id='e_test' AND item_id='test_duty' AND slot=2)<>1 OR
 (SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id='lawhold_e_test' AND instance_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' AND JSON_EXTRACT(metadata,'$.condition')=42)<>1 OR
 (SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id='lawhold_r_test' AND quantity=12 AND slot=3)<>1 OR
 (SELECT COUNT(*) FROM frontier_inventory_slots)<>3 OR
 (SELECT SUM(revision) FROM frontier_inventory_containers)<>8 THEN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Duty swap lost, duplicated or changed inventory';
 END IF;
END//
DELIMITER ;
CALL assert_duty_swap();
-- Restore by exchanging the same saved slot lists and using current revisions.
SET @leave=JSON_ARRAY(
 JSON_OBJECT('id','b_test','revision',1,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','e_test','revision',1,'entries',JSON_EXTRACT(@enter,'$[3].entries')),
 JSON_OBJECT('id','lawhold_b_test','revision',1,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','lawhold_e_test','revision',1,'entries',JSON_EXTRACT(@enter,'$[1].entries')),
 JSON_OBJECT('id','lawhold_p_test','revision',1,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','lawhold_r_test','revision',1,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','p_test','revision',1,'entries',JSON_ARRAY()),
 JSON_OBJECT('id','r_test','revision',1,'entries',JSON_EXTRACT(@enter,'$[5].entries'))
);
CALL frontier_inventory_logistics_commit_v1('lawswap:test_leave','resource:frontier_sheriff','leave',@leave);
CALL frontier_inventory_logistics_commit_v1('lawswap:test_leave','resource:frontier_sheriff','leave',@leave);
DELIMITER //
CREATE PROCEDURE assert_civilian_restore()
BEGIN
 IF (SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id='e_test' AND slot=2 AND instance_id='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' AND JSON_EXTRACT(metadata,'$.condition')=42)<>1 OR
 (SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id='lawhold_e_test' AND slot=2 AND instance_id='bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb')<>1 OR
 (SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id='r_test' AND quantity=12 AND slot=3)<>1 OR
 (SELECT COUNT(*) FROM frontier_inventory_slots)<>3 OR
 (SELECT SUM(revision) FROM frontier_inventory_containers)<>16 THEN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Civilian inventory restore failed';
 END IF;
END//
DELIMITER ;
CALL assert_civilian_restore();
SELECT 'Duty swap and replay verified' AS result;
