-- Disposable database smoke test: independent world state, duplicate operation and item receipts.
INSERT INTO fo_gangs(id,name,kind,specialty,fame,treasury,created) VALUES('npc','Test NPC','npc','theft',100,1000,1);
INSERT INTO fo_towns(id,reserve) VALUES('test',1000);
INSERT INTO fo_influence(town,gang_id,points) VALUES('test','npc',65);
INSERT INTO fo_orders(id,actor,active_actor,town,kind,state,changes,cash_account,cash_delta,available_at,created)
 VALUES('aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa','f_test','f_test','test','buy','debit','[]',1,-100,1,1);
INSERT IGNORE INTO fo_orders(id,actor,active_actor,town,kind,state,changes,cash_account,cash_delta,available_at,created)
 VALUES('bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb','f_test','f_test','test','buy','debit','[]',1,-100,1,1);
DELIMITER //
CREATE PROCEDURE assert_outlaw()
BEGIN
 IF (SELECT COUNT(*) FROM fo_orders)<>1 OR (SELECT points FROM fo_influence WHERE town='test' AND gang_id='npc')<>65 THEN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Outlaw journal or territory invariant failed';
 END IF;
END//
DELIMITER ;
CALL assert_outlaw();
