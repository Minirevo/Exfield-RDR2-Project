-- Frontier Performance V2: additive recovery index; no destructive DDL.
CREATE INDEX IF NOT EXISTS jobs_recovery_due ON frontier_jobs_contracts(state,created,id);
