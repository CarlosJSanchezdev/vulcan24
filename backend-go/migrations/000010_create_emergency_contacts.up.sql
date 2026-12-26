-- F6: contactos de emergencia para Moto SOS (máximo 5 por usuario, validado en
-- la API). El envío del aviso se hace desde el dispositivo del usuario con
-- WhatsApp/SMS; aquí se guardan los datos para no tener que escribirlos.
BEGIN;
CREATE TABLE IF NOT EXISTS emergency_contacts (
    id           BIGSERIAL PRIMARY KEY,
    user_id      BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name         VARCHAR(100) NOT NULL,
    phone        VARCHAR(20) NOT NULL,
    relationship VARCHAR(50),
    created_at   TIMESTAMP(0),
    updated_at   TIMESTAMP(0)
);
CREATE INDEX IF NOT EXISTS emergency_contacts_user_id_index ON emergency_contacts (user_id);
COMMIT;
