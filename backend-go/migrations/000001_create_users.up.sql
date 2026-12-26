-- users — paridad con 2024_01_01_000001_create_users_table.php
-- El enum de Laravel se replica con CHECK constraint (portable, mismo semántico).
BEGIN;
CREATE TABLE IF NOT EXISTS users (
    id                BIGSERIAL PRIMARY KEY,
    name              VARCHAR(255) NOT NULL,
    email             VARCHAR(255) NOT NULL UNIQUE,
    email_verified_at TIMESTAMP(0),
    password          VARCHAR(255) NOT NULL,
    phone             VARCHAR(20),
    role              VARCHAR(20)  NOT NULL DEFAULT 'client'
                      CHECK (role IN ('client', 'technician', 'service_center', 'admin')),
    photo             VARCHAR(255),
    address           VARCHAR(255),
    document          VARCHAR(255),
    remember_token    VARCHAR(100),
    fcm_token         VARCHAR(255),
    created_at        TIMESTAMP(0),
    updated_at        TIMESTAMP(0)
);
CREATE INDEX IF NOT EXISTS users_role_index ON users (role);
COMMIT;
