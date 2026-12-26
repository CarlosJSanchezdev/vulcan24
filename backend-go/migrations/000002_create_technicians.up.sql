-- technicians — paridad con 2024_01_01_000004_create_technicians_table.php
BEGIN;
CREATE TABLE IF NOT EXISTS technicians (
    id               BIGSERIAL PRIMARY KEY,
    user_id          BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    specialty        VARCHAR(255),
    availability     BOOLEAN NOT NULL DEFAULT TRUE,
    latitude         NUMERIC(10, 8),
    longitude        NUMERIC(11, 8),
    rating           NUMERIC(3, 2) NOT NULL DEFAULT 0,
    service_center_id BIGINT REFERENCES users(id) ON DELETE SET NULL,
    created_at       TIMESTAMP(0),
    updated_at       TIMESTAMP(0)
);
COMMIT;
