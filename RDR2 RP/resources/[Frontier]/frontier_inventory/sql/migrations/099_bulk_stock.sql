-- Stop all Frontier resources before applying. Existing NPC slot rows are retained
-- as an inert backup; the marker prevents reimport on subsequent executions.
CREATE TABLE IF NOT EXISTS frontier_stock_quantities (
 container_id VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 item_id VARCHAR(48) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
 quantity BIGINT UNSIGNED NOT NULL,
 reserved BIGINT UNSIGNED NOT NULL DEFAULT 0,
 PRIMARY KEY(container_id,item_id),
 KEY ix_stock_item(item_id,container_id),
 FOREIGN KEY(container_id) REFERENCES frontier_inventory_containers(id) ON DELETE CASCADE,
 FOREIGN KEY(item_id) REFERENCES frontier_inventory_items(id),
 CHECK(reserved<=quantity AND quantity<=100000000)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS frontier_stock_migrations (
 id VARCHAR(64) PRIMARY KEY
) ENGINE=InnoDB;
START TRANSACTION;
INSERT INTO frontier_stock_quantities(container_id,item_id,quantity)
 SELECT s.container_id,s.item_id,SUM(s.quantity)
 FROM frontier_inventory_slots s JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE LEFT(s.container_id,4)='mkt_' AND s.instance_id IS NULL AND i.max_stack>1
 AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}')
 AND NOT EXISTS(SELECT 1 FROM frontier_stock_migrations WHERE id='npc_bulk_v3')
 GROUP BY s.container_id,s.item_id
 ON DUPLICATE KEY UPDATE quantity=frontier_stock_quantities.quantity;
INSERT IGNORE INTO frontier_stock_migrations(id) VALUES('npc_bulk_v3');
COMMIT;


-- Company, wagon, production and sealed commercial cargo retain stable slot
-- addresses for existing UI/SQL, but standard commodities use one consolidated
-- row rather than dozens of player-size stacks. Unique/metadata variants stay separate.
ALTER TABLE frontier_inventory_slots DROP CONSTRAINT ck_fi_slot,
 ADD CONSTRAINT ck_fi_slot CHECK(slot BETWEEN 1 AND 200 AND quantity BETWEEN 1 AND 100000000 AND OCTET_LENGTH(metadata)<=8192 AND JSON_VALID(metadata));
DROP TEMPORARY TABLE IF EXISTS frontier_v3_compaction;
CREATE TEMPORARY TABLE frontier_v3_compaction AS
 SELECT s.container_id,s.item_id,MIN(s.slot) AS keep_slot,SUM(s.quantity) AS total
 FROM frontier_inventory_slots s JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE (LEFT(s.container_id,5) IN ('lg_w_','lg_f_','prod_') OR LEFT(s.container_id,6)='trade_'
 OR (LEFT(s.container_id,11)='s_business_' AND EXISTS(SELECT 1 FROM fb_fixtures f WHERE f.id=SUBSTRING(s.container_id,12) AND f.owner_type='company')))
 AND s.instance_id IS NULL AND i.max_stack>1 AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}')
 GROUP BY s.container_id,s.item_id HAVING COUNT(*)>1 AND SUM(s.quantity)<=100000000;
START TRANSACTION;
UPDATE frontier_inventory_slots s JOIN frontier_v3_compaction x ON x.container_id=s.container_id AND x.keep_slot=s.slot SET s.quantity=x.total;
DELETE s FROM frontier_inventory_slots s JOIN frontier_v3_compaction x ON x.container_id=s.container_id AND x.item_id=s.item_id
 JOIN frontier_inventory_items i ON i.id=s.item_id
 WHERE s.slot<>x.keep_slot AND s.instance_id IS NULL AND BINARY s.metadata=BINARY COALESCE(JSON_UNQUOTE(JSON_EXTRACT(i.definition,'$.metadata')),'{}');
UPDATE frontier_inventory_containers c JOIN (SELECT DISTINCT container_id FROM frontier_v3_compaction) x ON x.container_id=c.id SET c.revision=c.revision+1;
COMMIT;
DROP TEMPORARY TABLE frontier_v3_compaction;

DROP PROCEDURE IF EXISTS frontier_stock_commit_v3;

DELIMITER //

CREATE PROCEDURE frontier_stock_commit_v3(
    IN p_key VARCHAR(80),
    IN p_actor VARCHAR(100),
    IN p_fingerprint TEXT,
    IN p_changes MEDIUMTEXT
)
SQL SECURITY INVOKER

commit_request: BEGIN

    DECLARE v_actor VARCHAR(100);
    DECLARE v_fingerprint TEXT;
    DECLARE v_completed BOOLEAN;

    DECLARE v_i INT DEFAULT 0;
    DECLARE v_j INT DEFAULT 0;

    DECLARE v_count INT;
    DECLARE v_entry_count INT;

    DECLARE v_id VARCHAR(80);
    DECLARE v_previous VARCHAR(80) DEFAULT '';

    DECLARE v_revision INT UNSIGNED;
    DECLARE v_slots INT UNSIGNED;
    DECLARE v_weight INT UNSIGNED;

    DECLARE v_entries MEDIUMTEXT;
    DECLARE v_removed MEDIUMTEXT;
    DECLARE v_entry MEDIUMTEXT;

    DECLARE v_slot INT;
    DECLARE v_item VARCHAR(48);
    DECLARE v_quantity INT;
    DECLARE v_metadata MEDIUMTEXT;
    DECLARE v_metadata_json MEDIUMTEXT;
    DECLARE v_instance VARCHAR(36);

    DECLARE v_item_grams INT UNSIGNED;
    DECLARE v_item_max_stack INT UNSIGNED;
    DECLARE v_bulk BOOLEAN;
    DECLARE v_commercial BOOLEAN;
    DECLARE v_default_metadata TEXT;
    DECLARE v_reserved BIGINT UNSIGNED;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;


    /* Validate request JSON */
    IF p_key IS NULL OR p_actor IS NULL OR p_fingerprint IS NULL
       OR p_changes IS NULL
       OR JSON_VALID(p_changes) = 0
       OR JSON_TYPE(p_changes) <> 'ARRAY' THEN

        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    SET v_count = JSON_LENGTH(p_changes);

    IF v_count IS NULL OR v_count NOT BETWEEN 1 AND 16 THEN
        SELECT 'invalid_request' AS code;
        LEAVE commit_request;
    END IF;


    IF v_count>2 AND NOT (p_actor='resource:frontier_logistics' OR (p_actor='resource:frontier_jobs' AND v_count=3)) THEN
        SELECT 'invalid_request' AS code; LEAVE commit_request;
    END IF;

    START TRANSACTION;


    /* Create or lock idempotency receipt */
    INSERT INTO frontier_inventory_receipts (
        request_key,
        actor,
        fingerprint
    )
    VALUES (
        p_key,
        p_actor,
        p_fingerprint
    )
    ON DUPLICATE KEY UPDATE request_key = request_key;


    SELECT actor, fingerprint, completed
    INTO v_actor, v_fingerprint, v_completed
    FROM frontier_inventory_receipts
    WHERE request_key = p_key
    FOR UPDATE;


    /* Prevent reusing a request key for another operation */
    IF BINARY v_actor <> BINARY p_actor
       OR BINARY v_fingerprint <> BINARY p_fingerprint THEN

        ROLLBACK;
        SELECT 'request_conflict' AS code;
        LEAVE commit_request;
    END IF;


    /* Return successful replay */
    IF v_completed THEN
        COMMIT;
        SELECT 'ok' AS code, 1 AS replayed;
        LEAVE commit_request;
    END IF;


    /* Lock containers in sorted order and validate revisions */
    SET v_i = 0;
    SET v_previous = '';

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        IF v_id IS NULL OR BINARY v_id <= BINARY v_previous THEN
            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;

        SET v_previous = v_id;
        SET v_revision = NULL;

        SELECT revision, slot_limit, weight_limit
        INTO v_revision, v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id
          AND (expires_at IS NULL OR expires_at > UTC_TIMESTAMP())
        FOR UPDATE;


        IF v_revision IS NULL
           OR v_revision <> JSON_EXTRACT(
               p_changes,
               CONCAT('$[', v_i, '].revision')
           ) THEN

            ROLLBACK;
            SELECT 'conflict' AS code;
            LEAVE commit_request;
        END IF;


        -- All changed slots are removed before any insert (including transfers
        -- of unique instances). Unchanged slots remain in place.
        IF LEFT(v_id,4)<>'mkt_' THEN
        SET v_removed = JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].removed'));
        IF JSON_TYPE(v_removed) = 'OBJECT' AND JSON_LENGTH(v_removed)=0 THEN SET v_removed='[]'; END IF;
        IF v_removed IS NULL OR JSON_TYPE(v_removed)<>'ARRAY' OR JSON_LENGTH(v_removed)>v_slots THEN
            ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
        END IF;
        SET v_j=0;
        WHILE v_j<JSON_LENGTH(v_removed) DO
            IF JSON_TYPE(JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']')))<>'INTEGER' THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            SET v_slot=JSON_EXTRACT(v_removed,CONCAT('$[',v_j,']'));
            IF v_slot IS NULL OR v_slot<1 OR v_slot>v_slots THEN
                ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request;
            END IF;
            DELETE FROM frontier_inventory_slots WHERE container_id=v_id AND slot=v_slot;
            SET v_j=v_j+1;
        END WHILE;
        END IF;

        SET v_i = v_i + 1;

    END WHILE;


    /* Insert only new or changed slots; validate final capacity */
    SET v_i = 0;

    WHILE v_i < v_count DO

        SET v_id = JSON_UNQUOTE(
            JSON_EXTRACT(p_changes, CONCAT('$[', v_i, '].id'))
        );

        SET v_entries = JSON_EXTRACT(
            p_changes,
            CONCAT('$[', v_i, '].entries')
        );


        /* Empty object is accepted as an empty inventory */
        IF JSON_TYPE(v_entries) = 'OBJECT'
           AND JSON_LENGTH(v_entries) = 0 THEN

            SET v_entries = '[]';

        END IF;


        /* Entries must be an array */
        IF v_entries IS NULL
           OR JSON_TYPE(v_entries) <> 'ARRAY'
           OR JSON_VALID(v_entries) = 0 THEN

            ROLLBACK;
            SELECT 'invalid_request' AS code;
            LEAVE commit_request;
        END IF;


        SELECT slot_limit, weight_limit
        INTO v_slots, v_weight
        FROM frontier_inventory_containers
        WHERE id = v_id;


        SET v_bulk=LEFT(v_id,4)='mkt_';
        SET v_commercial=LEFT(v_id,5) IN ('lg_w_','lg_f_','prod_') OR LEFT(v_id,6)='trade_' OR (LEFT(v_id,11)='s_business_' AND EXISTS(SELECT 1 FROM fb_fixtures WHERE id=SUBSTRING(v_id,12) AND owner_type='company'));
        SET v_entry_count = JSON_LENGTH(v_entries);
        IF NOT v_bulk AND v_entry_count>v_slots THEN ROLLBACK; SELECT 'invalid_request' AS code; LEAVE commit_request; END IF;
        SET v_j = 0;


        /* Validate and insert each slot */
        WHILE v_j < v_entry_count DO

            SET v_entry = JSON_EXTRACT(
                v_entries,
                CONCAT('$[', v_j, ']')
            );


            SET v_slot = JSON_EXTRACT(v_entry, '$.slot');

            SET v_item = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.item')
            );

            SET v_quantity = JSON_EXTRACT(
                v_entry,
                '$.quantity'
            );

            SET v_metadata_json = JSON_EXTRACT(
                v_entry,
                '$.metadata'
            );

            SET v_instance = JSON_UNQUOTE(
                JSON_EXTRACT(v_entry, '$.instance')
            );


            /* Default metadata */
            IF v_metadata_json IS NULL THEN

                SET v_metadata = '{}';

            ELSEIF JSON_TYPE(v_metadata_json) = 'STRING' THEN

                SET v_metadata = JSON_UNQUOTE(v_metadata_json);

            ELSE

                SET v_metadata = v_metadata_json;

            END IF;


            /* Basic entry validation */
            IF JSON_TYPE(v_entry) <> 'OBJECT'
               OR v_slot IS NULL
               OR v_slot < 1
               OR (NOT v_bulk AND v_slot > v_slots)
               OR v_item IS NULL
               OR v_quantity IS NULL
               OR v_quantity < IF(v_bulk,0,1)
               OR v_quantity > 100000000
               OR v_metadata IS NULL
               OR JSON_VALID(v_metadata) = 0
               OR OCTET_LENGTH(v_metadata) > 8192 THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Check item definition */
            SET v_item_grams = NULL;

            SELECT grams, max_stack, JSON_UNQUOTE(JSON_EXTRACT(definition,'$.metadata'))
            INTO v_item_grams, v_item_max_stack, v_default_metadata
            FROM frontier_inventory_items
            WHERE id = v_item;


            IF v_item_grams IS NULL THEN

                ROLLBACK;
                SELECT 'invalid_item' AS code;
                LEAVE commit_request;
            END IF;


            /* Validate stack and instance rules */
            IF v_bulk THEN
                IF v_item_max_stack<=1 OR v_instance IS NOT NULL OR BINARY v_metadata<>BINARY COALESCE(v_default_metadata,'{}') THEN
                    ROLLBACK; SELECT 'invalid_item' AS code; LEAVE commit_request;
                END IF;
                INSERT INTO frontier_stock_quantities(container_id,item_id,quantity)
                    VALUES(v_id,v_item,0) ON DUPLICATE KEY UPDATE item_id=item_id;
                SELECT reserved INTO v_reserved FROM frontier_stock_quantities WHERE container_id=v_id AND item_id=v_item FOR UPDATE;
                IF v_quantity<v_reserved THEN ROLLBACK; SELECT 'insufficient_stock' AS code; LEAVE commit_request; END IF;
                IF v_quantity=0 THEN DELETE FROM frontier_stock_quantities WHERE container_id=v_id AND item_id=v_item;
                ELSE UPDATE frontier_stock_quantities SET quantity=v_quantity WHERE container_id=v_id AND item_id=v_item; END IF;
            ELSE
            IF (v_quantity>v_item_max_stack AND NOT (v_commercial AND v_item_max_stack>1 AND v_instance IS NULL AND BINARY v_metadata=BINARY COALESCE(v_default_metadata,'{}')))
               OR (v_item_max_stack = 1 AND v_instance IS NULL)
               OR (v_item_max_stack > 1 AND v_instance IS NOT NULL) THEN

                ROLLBACK;
                SELECT 'invalid_request' AS code;
                LEAVE commit_request;
            END IF;


            /* Insert the slot */
            INSERT INTO frontier_inventory_slots (
                container_id,
                slot,
                item_id,
                quantity,
                metadata,
                instance_id
            )
            VALUES (
                v_id,
                v_slot,
                v_item,
                v_quantity,
                v_metadata,
                NULLIF(v_instance, '')
            );
            END IF;


            SET v_j = v_j + 1;

        END WHILE;


        /* Capacity validation */
        IF v_bulk THEN
            IF (SELECT COALESCE(SUM(s.quantity*i.grams),0) FROM frontier_stock_quantities s JOIN frontier_inventory_items i ON i.id=s.item_id WHERE s.container_id=v_id)>v_weight THEN
                ROLLBACK; SELECT 'capacity' AS code; LEAVE commit_request;
            END IF;
        ELSEIF (
            SELECT COUNT(*)
            FROM frontier_inventory_slots
            WHERE container_id = v_id
        ) > v_slots

        OR (
            SELECT COALESCE(SUM(s.quantity * i.grams), 0)
            FROM frontier_inventory_slots s
            JOIN frontier_inventory_items i
              ON i.id = s.item_id
            WHERE s.container_id = v_id
        ) > v_weight THEN

            ROLLBACK;
            SELECT 'capacity' AS code;
            LEAVE commit_request;
        END IF;


        /* Delete empty ground drops */
        IF NOT EXISTS (SELECT 1 FROM frontier_inventory_slots WHERE container_id=v_id)
           AND EXISTS (
               SELECT 1
               FROM frontier_inventory_containers
               WHERE id = v_id
                 AND kind = 'ground'
           ) THEN

            DELETE FROM frontier_inventory_containers
            WHERE id = v_id;

        ELSE

            UPDATE frontier_inventory_containers
            SET revision = revision + 1
            WHERE id = v_id;

        END IF;


        SET v_i = v_i + 1;

    END WHILE;


    /* Mark request complete */
    UPDATE frontier_inventory_receipts
    SET completed = TRUE
    WHERE request_key = p_key;


    COMMIT;


    SELECT 'ok' AS code, 0 AS replayed;

END//

DELIMITER ;
