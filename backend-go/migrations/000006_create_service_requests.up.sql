-- service_requests + payments + evidences — paridad con las migraciones
-- 000005/000007/000008 + 000011 (payment_link) de Laravel.
-- Extra fase 3: columna generada geography en technicians + índice GiST
-- para ST_DWithin en /technicians/nearby. Es aditiva (el Eloquent de Laravel
-- no la usa; los recursos siguen whitelisting).

BEGIN;
CREATE EXTENSION IF NOT EXISTS postgis;
COMMIT;

BEGIN;

CREATE TABLE IF NOT EXISTS service_requests (
    id            BIGSERIAL PRIMARY KEY,
    user_id       BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    vehicle_id    BIGINT NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
    service_id    BIGINT NOT NULL REFERENCES services(id) ON DELETE CASCADE,
    technician_id BIGINT REFERENCES technicians(id) ON DELETE SET NULL,
    latitude      NUMERIC(10, 8) NOT NULL,
    longitude     NUMERIC(11, 8) NOT NULL,
    status        TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending','assigned','on_way','on_site','in_progress','finished','cancelled')),
    notes         TEXT,
    total_price   NUMERIC(10, 2),
    scheduled_at  TIMESTAMP(0),
    finished_at   TIMESTAMP(0),
    created_at    TIMESTAMP(0),
    updated_at    TIMESTAMP(0)
);

CREATE TABLE IF NOT EXISTS payments (
    id                BIGSERIAL PRIMARY KEY,
    service_request_id BIGINT NOT NULL REFERENCES service_requests(id) ON DELETE CASCADE,
    method            TEXT NOT NULL CHECK (method IN ('pse','debit_card','credit_card','nequi','daviplata','cash')),
    amount            NUMERIC(10, 2) NOT NULL,
    status            TEXT NOT NULL DEFAULT 'pending'
                      CHECK (status IN ('pending','completed','failed','refunded')),
    transaction_id    VARCHAR(255),
    payment_gateway   VARCHAR(255) NOT NULL DEFAULT 'wompi',
    payment_link      VARCHAR(255),
    created_at        TIMESTAMP(0),
    updated_at        TIMESTAMP(0)
);

CREATE TABLE IF NOT EXISTS evidences (
    id                 BIGSERIAL PRIMARY KEY,
    service_request_id BIGINT NOT NULL REFERENCES service_requests(id) ON DELETE CASCADE,
    type               TEXT NOT NULL CHECK (type IN ('before','after')),
    file_path          TEXT NOT NULL,
    notes              TEXT,
    created_at         TIMESTAMP(0),
    updated_at         TIMESTAMP(0)
);

COMMIT;

-- ---------- Índices + PostGIS ----------

-- Las ORDER BY/FKs de recursos cargan por service_request_id y status.
CREATE INDEX IF NOT EXISTS idx_service_requests_user_id    ON service_requests (user_id);
CREATE INDEX IF NOT EXISTS idx_service_requests_technician ON service_requests (technician_id, status);

-- technicians TaG: la columna generada geography(location) y el índice GiST
-- reemplazan el Haversine del PHP (con los updates de lat/long y geometría
-- recalculada automáticamente al escribir).
ALTER TABLE technicians ADD COLUMN IF NOT EXISTS location geography(GEOMETRY, 4326)
    GENERATED ALWAYS AS (
        CASE WHEN latitude IS NULL OR longitude IS NULL THEN NULL
             ELSE ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)::geography
        END
    ) STORED;

CREATE INDEX IF NOT EXISTS idx_technician_location ON technicians USING GIST (location);
