-- ratings — paridad con la migración de Laravel.
BEGIN;
CREATE TABLE IF NOT EXISTS ratings (
    id                 BIGSERIAL PRIMARY KEY,
    service_request_id BIGINT NOT NULL REFERENCES service_requests(id) ON DELETE CASCADE,
    rater_id           BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    score              INT NOT NULL CHECK (score >= 1 AND score <= 5),
    comment            TEXT,
    created_at         TIMESTAMP(0),
    updated_at         TIMESTAMP(0)
);
CREATE INDEX IF NOT EXISTS idx_ratings_service_request ON ratings (service_request_id);
COMMIT;
