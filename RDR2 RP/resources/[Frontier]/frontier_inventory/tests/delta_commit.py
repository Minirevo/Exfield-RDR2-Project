"""Exercise both stored routines against disposable MariaDB 10.4+."""
import json
from pathlib import Path
import subprocess
import sys
from uuid import uuid4
from concurrent.futures import ThreadPoolExecutor

root = Path(__file__).resolve().parents[1]
schema = "fi_delta_" + uuid4().hex
client = [*sys.argv[1:], "--batch", "--skip-column-names", "--default-character-set=utf8mb4"]
def sql(statement, database=True):
    p = subprocess.run(client + ([schema] if database else []), input=statement,
                       text=True, capture_output=True, check=False)
    if p.returncode:
        raise RuntimeError(p.stderr)
    return p.stdout.strip()
def call(key, changes, actor="test", fingerprint="test", routine="frontier_inventory_delta_v2"):
    raw = json.dumps(changes, separators=(",", ":")).encode().hex()
    return sql(f"CALL {routine}('{key}','{actor}','{fingerprint}',CONVERT(UNHEX('{raw}') USING utf8mb4));").split("\t")[0]
def box(name, rev, removed, entries):
    return dict(id=name, revision=rev, removed=removed, entries=entries)
def entry(slot, item, quantity, instance=None):
    result = dict(slot=slot, item=item, quantity=quantity, metadata="{}")
    if instance is not None:
        result["instance"] = instance
    return result
def expect(query, expected):
    actual = sql(query)
    assert actual == str(expected), (actual, expected, query)
def main():
    sql(f"CREATE DATABASE {schema}", False)
    try:
        sql((root / "sql/migrations/001_inventory.sql").read_text())
        sql((root / "sql/migrations/012_inventory_delta.sql").read_text())
        sql("""
          INSERT INTO frontier_inventory_items(id,owner_resource,definition,grams,max_stack)
            VALUES ('food','test','{}',10,10),('unique','test','{}',100,1);
          INSERT INTO frontier_inventory_containers(id,kind,slot_limit,weight_limit)
            VALUES ('a','storage',20,500),('b','storage',20,500),('c','storage',20,500),
                   ('d','storage',20,500),('g','ground',1,500);
          INSERT INTO frontier_inventory_slots(container_id,slot,item_id,quantity,metadata,instance_id)
            VALUES ('a',1,'food',10,'{}',NULL),('a',2,'food',4,'{}',NULL),
                   ('a',3,'unique',1,'{}','11111111-1111-1111-1111-111111111111'),
                   ('g',1,'food',1,'{}',NULL);
        """)
        changes = [box("a",0,[1],[entry(1,"food",9)])]
        assert call("decrement",changes) == "ok"
        assert call("decrement",changes) == "ok"
        assert call("decrement",changes,fingerprint="different") == "request_conflict"
        expect("SELECT revision FROM frontier_inventory_containers WHERE id='a';",1)
        expect("SELECT quantity FROM frontier_inventory_slots WHERE container_id='a' AND slot=2;",4)
        assert call("old_revision",changes) == "conflict"
        move = [box("a",1,[3],[]),box("b",0,[],[entry(5,"unique",1,"11111111-1111-1111-1111-111111111111")])]
        assert call("unique_move",move) == "ok"
        expect("SELECT container_id FROM frontier_inventory_slots WHERE instance_id IS NOT NULL;","b")
        # A stale second container must roll back the first container's deletions.
        assert call("stale_second",[box("a",2,[2],[]),box("b",0,[],[])]) == "conflict"
        expect("SELECT quantity FROM frontier_inventory_slots WHERE container_id='a' AND slot=2;",4)
        # No room for five more unique goods: transaction and receipt roll back.
        heavy = [entry(i,"unique",1,f"22222222-2222-2222-2222-{i:012d}") for i in range(6,11)]
        assert call("weight",[box("b",1,[],heavy)]) == "capacity"
        expect("SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id='b';",1)
        expect("SELECT COUNT(*) FROM frontier_inventory_receipts WHERE request_key='weight';",0)
        # The original wider Logistics limit remains valid.
        assert call("wide",[box("a",2,[],[]),box("b",1,[],[]),box("c",0,[],[]),box("d",0,[],[])],actor="resource:frontier_logistics") == "ok"
        # New and legacy callers share the same optimistic revision/receipt system.
        assert call("legacy",[dict(id="c",revision=1,entries=[entry(1,"food",1)])],routine="frontier_inventory_commit_v1") == "ok"
        assert call("legacy",[box("c",1,[],[entry(1,"food",1)])]) == "ok"
        expect("SELECT revision FROM frontier_inventory_containers WHERE id='c';",2)
        # Race two players for the same ground stack: exactly one can win.
        def pickup(target, revision):
            changes = [box(target,revision,[],[entry(2,"food",1)]),box("g",0,[1],[])]
            changes.sort(key=lambda c:c["id"])
            return call("pickup_"+target,changes)
        with ThreadPoolExecutor(max_workers=2) as pool:
            jobs = [pool.submit(pickup,"c",2),pool.submit(pickup,"d",1)]
            results = sorted(j.result() for j in jobs)
        assert results == ["conflict","ok"], results
        expect("SELECT COUNT(*) FROM frontier_inventory_containers WHERE id='g';",0)
        expect("SELECT COUNT(*) FROM frontier_inventory_slots WHERE container_id IN ('c','d') AND slot=2;",1)
        print("Delta SQL: replay, unchanged slots, unique transfer, rollback, weight, legacy interoperability and ground race passed")
    finally:
        sql(f"DROP DATABASE {schema}",False)
if __name__ == "__main__":
    main()
