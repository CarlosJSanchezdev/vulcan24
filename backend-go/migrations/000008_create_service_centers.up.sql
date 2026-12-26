-- service_centers — paridad con 2024_01_01_000006_create_service_centers_table.php.
-- Tabla independiente (su id no es referenciado por technicians: technicians.service_center_id
-- apunta a users, igual que en Laravel). Replicada para uso futuro.
BEGIN;
CREATE TABLE IF NOT EXISTS service_centers (
    id          BIGSERIAL PRIMARY KEY,
    user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name        VARCHAR(255) NOT NULL,
    address     TEXT,
    phone       VARCHAR(255),
    latitude    NUMERIC(10, 8),
    longitude   NUMERIC(11, 8),
    is_active   BOOLEAN NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMP(0),
    updated_at  TIMESTAMP(0)
);
COMMIT;
