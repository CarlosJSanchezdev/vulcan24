-- F6: datos de la moto (cilindraje y tipo de llanta) + moto principal del
-- usuario (columna usada por "Mis motos" y el modal "Editar perfil").
BEGIN;
ALTER TABLE vehicles ADD COLUMN IF NOT EXISTS engine_cc INT;
ALTER TABLE vehicles ADD COLUMN IF NOT EXISTS tire_type VARCHAR(30);
ALTER TABLE users ADD COLUMN IF NOT EXISTS primary_vehicle_id BIGINT REFERENCES vehicles(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS users_primary_vehicle_id_index ON users (primary_vehicle_id);
COMMIT;
