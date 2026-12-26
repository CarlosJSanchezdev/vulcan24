BEGIN;
DROP TABLE IF EXISTS evidences;
DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS service_requests;
COMMIT;

-- Columna generada PostGIS: re-ejecutarla es idempotente en el up; el down la
-- elimina Las Laravel Technicians siguen teniendo lat/long de origen.
ALTER TABLE technicians DROP COLUMN IF EXISTS location;
