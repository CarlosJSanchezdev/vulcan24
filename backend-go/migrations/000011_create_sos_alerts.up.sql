-- F6: alertas Moto SOS. Registra la posición al activar el SOS y permite
-- finalizarlo. Un usuario puede tener como máximo una alerta activa: al crear
-- una nueva, las anteriores se resuelven automáticamente.
BEGIN;
CREATE TABLE IF NOT EXISTS sos_alerts (
    id          BIGSERIAL PRIMARY KEY,
    user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    vehicle_id  BIGINT REFERENCES vehicles(id) ON DELETE SET NULL,
    latitude    DOUBLE PRECISION NOT NULL,
    longitude   DOUBLE PRECISION NOT NULL,
    message     VARCHAR(255),
    status      VARCHAR(20) NOT NULL DEFAULT 'active'
                CHECK (status IN ('active', 'resolved')),
    created_at  TIMESTAMP(0),
    resolved_at TIMESTAMP(0)
);
CREATE INDEX IF NOT EXISTS sos_alerts_user_id_status_index ON sos_alerts (user_id, status);
COMMIT;
