-- rates — paridad con 2024_01_01_000012_create_rates_table.php
BEGIN;
CREATE TABLE IF NOT EXISTS rates (
    id                  BIGSERIAL PRIMARY KEY,
    service_id          BIGINT NOT NULL REFERENCES services(id) ON DELETE CASCADE,
    base_price          NUMERIC(10, 2) NOT NULL,
    per_km_price        NUMERIC(10, 2) NOT NULL DEFAULT 0,
    per_hour_price      NUMERIC(10, 2) NOT NULL DEFAULT 0,
    night_surcharge_pct NUMERIC(5, 2)  NOT NULL DEFAULT 0,
    weekend_surcharge_pct NUMERIC(5, 2) NOT NULL DEFAULT 0,
    active              BOOLEAN NOT NULL DEFAULT TRUE,
    effective_from      DATE,
    created_at          TIMESTAMP(0),
    updated_at          TIMESTAMP(0)
);
COMMIT;
