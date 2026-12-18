-- Existing active minor records now decay by online eligible gameplay rather than wall clock.
UPDATE fs_crime_profiles SET expires=0 WHERE state='active' AND stars=1;
