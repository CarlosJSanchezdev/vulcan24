-- services — paridad con 2024_01_01_000003_create_services_table.php
BEGIN;
CREATE TABLE IF NOT EXISTS services (
    id               BIGSERIAL PRIMARY KEY,
    name             VARCHAR(255) NOT NULL,
    description      TEXT,
    base_price       NUMERIC(10, 2) NOT NULL,
    duration_minutes INT  NOT NULL DEFAULT 30,
    is_active        BOOLEAN NOT NULL DEFAULT TRUE,
    created_at       TIMESTAMP(0),
    updated_at       TIMESTAMP(0)
);
COMMIT;
