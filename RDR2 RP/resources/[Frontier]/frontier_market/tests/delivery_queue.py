"""Run migration 013 against an isolated MariaDB fixture schema."""
import subprocess
import sys
from pathlib import Path
from uuid import uuid4

schema = "fm_queue_" + uuid4().hex
client = [*sys.argv[1:], "--batch", "--skip-column-names"]
def sql(statement, db=True):
    result = subprocess.run(client + ([schema] if db else []), input=statement,
                            text=True, capture_output=True)
    if result.returncode:
        raise RuntimeError(result.stderr)
    return result.stdout.strip()
def queued():
    return sql("SELECT delivery_id FROM frontier_market_delivery_queue ORDER BY delivery_id;").splitlines()
def main():
    sql(f"CREATE DATABASE {schema}", False)
    try:
        sql("""
        CREATE TABLE frontier_trade_requests(id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,buyer_id VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin,state VARCHAR(16),expires_at DATETIME) ENGINE=InnoDB;
        CREATE TABLE frontier_market_procurement(request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,merchant VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin) ENGINE=InnoDB;
        CREATE TABLE frontier_trade_contracts(id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin) ENGINE=InnoDB;
        CREATE TABLE frontier_trade_deliveries(id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,contract_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin,state VARCHAR(16),claimed_at DATETIME NULL) ENGINE=InnoDB;
        CREATE TABLE frontier_market_freight(id CHAR(36) PRIMARY KEY,delivery_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin UNIQUE) ENGINE=InnoDB;
        CREATE TABLE fb_storage_audit(company_id CHAR(32),created BIGINT,request_id VARCHAR(96),actor VARCHAR(64)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
        CREATE TABLE frontier_trade_offers(id CHAR(36) PRIMARY KEY,seller_id VARCHAR(64),state VARCHAR(16),expires_at DATETIME) ENGINE=InnoDB;
        CREATE TABLE receipt_fixture(id CHAR(36) PRIMARY KEY) ENGINE=InnoDB;
        CREATE TRIGGER receipt_fixture_complete AFTER UPDATE ON frontier_trade_deliveries FOR EACH ROW INSERT IGNORE INTO receipt_fixture SELECT NEW.id WHERE NEW.state='complete' AND OLD.state<>'complete';
        INSERT INTO frontier_trade_requests VALUES ('npc','valentine_store','open',NULL),('player','player','open',NULL);
        INSERT INTO frontier_market_procurement VALUES ('npc','valentine_store');
        INSERT INTO frontier_trade_contracts VALUES ('cn','npc'),('cp','player');
        INSERT INTO frontier_trade_deliveries VALUES ('old','cn','complete',NULL),('future','cn','payment',NULL),('player','cp','payment',NULL),('claimed','cn','complete',NOW()),('routed','cn','complete',NULL),('retry','cn','payment',NULL);
        INSERT INTO frontier_market_freight VALUES ('f1','routed');
        """)
        migration = (Path(__file__).resolve().parents[1] / "sql/013_delivery_queue.sql").read_text()
        sql(migration)
        assert queued() == ["old"]
        sql("UPDATE frontier_trade_deliveries SET state='complete' WHERE id IN ('future','player');")
        assert queued() == ["future","old"]
        assert sql("SELECT COUNT(*) FROM receipt_fixture;") == "2"
        sql("START TRANSACTION; UPDATE frontier_trade_deliveries SET state='complete' WHERE id='retry'; ROLLBACK;")
        assert queued() == ["future","old"]
        sql("UPDATE frontier_trade_deliveries SET state='complete' WHERE id='retry';")
        assert queued() == ["future","old","retry"]
        sql("UPDATE frontier_trade_deliveries SET claimed_at=NOW() WHERE id='old';")
        assert queued() == ["future","retry"]
        sql("START TRANSACTION; INSERT INTO frontier_market_freight VALUES ('f2','future'); ROLLBACK;")
        assert queued() == ["future","retry"]
        sql("INSERT INTO frontier_market_freight VALUES ('f2','future');")
        assert queued() == ["retry"]
        sql(migration)
        assert queued() == ["retry"]
        assert sql("SELECT COUNT(*) FROM frontier_trade_deliveries;") == "6"
        print("Delivery queue: historical backfill, new completion, player exclusion, atomic rollback, freight removal, claim removal and repeat migration passed")
    finally:
        sql(f"DROP DATABASE {schema}", False)
if __name__ == "__main__":
    main()
