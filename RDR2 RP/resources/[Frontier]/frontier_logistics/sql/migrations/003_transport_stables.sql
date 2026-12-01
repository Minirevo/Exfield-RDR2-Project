-- Additive; legacy wagons have no fixed home until stored.
ALTER TABLE fl_wagons ADD COLUMN IF NOT EXISTS stable_id VARCHAR(32) NOT NULL DEFAULT '';
CREATE INDEX IF NOT EXISTS ix_wagon_stable ON fl_wagons(stable_id,state);
