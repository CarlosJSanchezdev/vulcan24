-- vehicles — paridad con 2024_01_01_000002_create_vehicles_table.php
BEGIN;
CREATE TABLE IF NOT EXISTS vehicles (
    id           BIGSERIAL PRIMARY KEY,
    user_id      BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    brand        VARCHAR(255) NOT NULL,
    model        VARCHAR(255) NOT NULL,
    year         INT NOT NULL,
    plate        VARCHAR(255) NOT NULL,
    fuel_type    VARCHAR(30) NOT NULL DEFAULT 'gasoline'
                 CHECK (fuel_type IN ('gasoline', 'electric', 'hybrid')),
    vehicle_type VARCHAR(30) NOT NULL DEFAULT 'car'
                 CHECK (vehicle_type IN ('car', 'motorcycle')),
    created_at   TIMESTAMP(0),
    updated_at   TIMESTAMP(0)
);
CREATE INDEX IF NOT EXISTS vehicles_user_id_index ON vehicles (user_id);
COMMIT;
