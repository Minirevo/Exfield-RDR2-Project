-- Disposable CI schema: real economy routine verifies exactly-once money movement.
INSERT INTO frontier_economy_accounts(id,owner_type,owner_id,account_type,balance_minor)
VALUES (100,'character','bank_test_a','cash',20000),(101,'character','bank_test_a','bank',0),(102,'character','bank_test_b','bank',0),(103,'business','bank_test_company','bank',0);
CALL frontier_economy_apply_v1('bank:journal','fbank:test_deposit','transfer',100,101,10000,'Deposit','','{}','USD');
CALL frontier_economy_apply_v1('bank:journal','fbank:test_deposit','transfer',100,101,10000,'Deposit','','{}','USD');
CALL frontier_economy_apply_v1('bank:journal','fbank:test_transfer','transfer',101,102,2500,'Offline transfer','','{}','USD');
CALL frontier_economy_apply_v1('bank:journal','fbank:test_company','transfer',101,103,1000,'Company transfer','','{}','USD');
CALL frontier_economy_apply_v1('bank:journal','fbank:test_loan','credit',0,101,5000,'Loan','','{}','USD');
CALL frontier_economy_apply_v1('bank:journal','fbank:test_loan','credit',0,101,5000,'Loan','','{}','USD');
CALL frontier_economy_apply_v1('bank:journal','fbank:test_repay','debit',101,0,5500,'Repayment','','{}','USD');
CALL frontier_economy_apply_v1('bank:journal','fbank:test_repay','debit',101,0,5500,'Repayment','','{}','USD');
CALL frontier_economy_apply_v1('bank:journal','fbank:test_rent','debit',101,0,50,'Rent','','{}','USD');
DELIMITER //
CREATE PROCEDURE assert_bank_journal()
BEGIN
 IF (SELECT balance_minor FROM frontier_economy_accounts WHERE id=100)<>10000 OR
 (SELECT balance_minor FROM frontier_economy_accounts WHERE id=101)<>5950 OR
 (SELECT balance_minor FROM frontier_economy_accounts WHERE id=102)<>2500 OR
 (SELECT balance_minor FROM frontier_economy_accounts WHERE id=103)<>1000 OR
 (SELECT COUNT(*) FROM frontier_economy_operations WHERE completed=TRUE)<>6 THEN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Bank transaction or replay balance mismatch';
 END IF;
END//
DELIMITER ;
CALL assert_bank_journal();
SELECT 'Bank journal balances and replay verified' AS result;
