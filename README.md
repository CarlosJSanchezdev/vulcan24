# RoadAssist Colombia

Plataforma digital de asistencia vehicular tipo Uber/Rappi para Colombia.

> **Documentación técnica detallada:**
> - **API backend:** [`API.md`](API.md)
> - **Frontend Flutter:** [`FRONTEND.md`](FRONTEND.md)
> - **Modelo de datos:** [`database/README.md`](database/README.md)
> - **Guía para agentes/developers:** [`AGENTS.md`](AGENTS.md)
> - **Historial de versiones:** [`CHANGELOG.md`](CHANGELOG.md)

---

## Descripción

RoadAssist Colombia conecta usuarios (clientes) que necesitan asistencia vehicular con técnicos disponibles mediante una app móvil/web. La plataforma incluye:

- Autenticación JWT con roles (client, technician, service_center, admin)
- Gestión de vehículos
- Solicitud de servicios con geolocalización (OpenStreetMap)
- Asignación explícita de técnicos
- Seguimiento en tiempo real del técnico
- Pasarela de pagos Wompi
- Notificaciones push FCM
- Panel de administración (servicios, usuarios, tarifas)

---

## Estructura del Proyecto

```
/Panku
├── backend/                    # Laravel 12 API REST (referencia; migraciones/seeders en backend/database/)
├── backend-go/                 # Reescritura en Go del backend (mismo contrato JSON, :8001)
├── frontend/                   # Flutter App (ver frontend/README.md)
├── database/                   # Documentación del modelo de datos (database/README.md)
├── docker-compose.yml          # Docker Compose (postgres + redis + backend + backend-go)
├── Panku_PRD.docx              # Documento de requisitos (ignorado por git)
├── AGENTS.md                   # Guía interna para agentes/developers (fuente de verdad)
├── API.md                      # Documentación de la API REST
├── FRONTEND.md                 # Documentación del frontend
├── CHANGELOG.md                # Historial de versiones (Keep a Changelog)
├── ERRORS_LOG.md               # Bitácora histórica de bugs y correcciones
├── MONITOR_LOG.md              # Log residual de un watcher de archivos (histórico)
├── Agents.txt                  # ⚠️ Obsoleto — apunta a AGENTS.md
└── README.md                   # Este archivo
```

> Las migraciones, seeders y factories **ejecutables** viven en `backend/database/`.
> El directorio raíz `database/` solo contiene documentación del esquema.

---

## Tecnologías

### Backend (dos implementaciones del mismo contrato)

**Laravel 12 — `backend/` (fallback/rollback, `:8000` — sin tráfico tras la fase 8)**
- PHP 8.4, Eloquent, `tymon/jwt-auth`, Wompi, FCM, PHPUnit

**Go — `backend-go/` (backend principal, `:8001`)**
- Go 1.27, `chi` + GORM/pgx, JWT HS256, `validator/v10`
- PostgreSQL 16 + **PostGIS** (`technicians.location` + índice GiST para `nearby`)
- Migraciones SQL explícitas, tests de integración con `httptest`
- Ver [`backend-go/README.md`](backend-go/README.md)

**Común:** PostgreSQL, Redis, JWT, Wompi, Firebase Cloud Messaging

### Frontend
- **Flutter** (Dart ≥ 3.0)
- **Riverpod** para gestión de estado
- **Dio** para HTTP
- **go_router** para navegación
- **flutter_map** + **OpenStreetMap** para mapas
- **flutter_secure_storage** para persistencia JWT
- **firebase_messaging** para FCM

---

## Entorno de Desarrollo

### Requisitos
- Docker y Docker Compose
- Flutter (ruta absoluta sugerida: `$HOME/.flutter/flutter/bin/flutter`)
- No es necesario tener PHP/Composer en PATH (el backend corre en Docker)

### Backend

```bash
# Levantar servicios. El entrypoint del backend completa lo que falta en un clon
# limpio: ejecuta `composer install` si no hay vendor/, copia .env.example a .env
# y genera APP_KEY y JWT_SECRET si están vacías. Todo idempotente.
docker compose up -d

# Configurar JWT secret (una sola vez)
docker compose exec backend php artisan jwt:secret

# Migraciones y seeders
docker compose exec backend php artisan migrate:fresh --seed

# Tarifas: DatabaseSeeder no invoca RateSeeder, así que la tabla queda vacía
docker compose exec backend php artisan db:seed --class=RateSeeder

# Limpiar caché (útil si JWT cacheado causa 401)
docker compose exec backend php artisan config:clear

# Base de datos de test (la usan los tests; NO usar la de desarrollo).
# Se crea automáticamente al inicializar un volumen nuevo de Postgres; si ya
# existía el volumen, créala una vez a mano:
docker compose exec postgres createdb -U postgres roadassist_test

# Ejecutar tests (phpunit.xml apunta a roadassist_test, así que RefreshDatabase
# nunca migra la base de datos de desarrollo)
docker compose exec backend ./vendor/bin/phpunit
# o
docker compose exec backend php artisan test

# Tinker
docker compose exec backend php artisan tinker
```

- Laravel (fallback/rollback, sin tráfico): `http://localhost:8000` — API `http://localhost:8000/api`

#### Backend Go (`backend-go/` → `:8001`)

```bash
# Levantar solo el backend Go (postgres/redis ya arriba)
docker compose up -d --build backend-go

# Migraciones + seeds (8 servicios + 7 tarifas + usuarios demo)
cd backend-go
make migrate   # aplica migrations/*.up.sql en el Postgres de docker compose
make seed      # seed_data.up.sql + seed_rates.up.sql (idempotentes)

# Tests (BD roadassist_go_test; la crea docker/postgres-init en volumen nuevo)
TEST_DATABASE_URL="host=127.0.0.1 user=postgres password=postgres dbname=roadassist_go_test port=5432 sslmode=disable" \
  $HOME/.go-go1.27.2/bin/go test ./... -race

# Build/arranque local
export PATH=$HOME/.go-go1.27.2/bin:$PATH
go run ./cmd/api
```

- **Go (principal):** `http://localhost:8001` — API `http://localhost:8001/api`
- Detalle de variables, arquitectura y paridad: [`backend-go/README.md`](backend-go/README.md)

### Frontend

```bash
cd frontend

# Tras cambiar dependencias
flutter clean && flutter pub get

# Ejecutar en web
flutter run -d web-server --release --web-hostname=0.0.0.0 --web-port=8080

# Análisis estático
flutter analyze

# Tests
flutter test

# Test específico
flutter test test/api_exception_test.dart
```

---

## Datos de Prueba

| Rol | Email | Contraseña |
|---|---|---|
| Admin | `admin@roadassist.co` | `password` |
| Cliente | `carlos@example.com` | `password` |
| Técnico | `juan@roadassist.co` | `password` |

---

## Flujo Principal

1. **Cliente** crea una solicitud de servicio (status=`pending`, sin técnico asignado)
2. **Técnicos disponibles** ven la solicitud en "Solicitudes Disponibles"
3. Técnico acepta: `POST /api/requests/{id}/accept` → status=`assigned`
4. Cliente recibe notificación FCM
5. Técnico avanza el estado: `on_way` → `on_site` → `in_progress` → `finished`
6. Cada cambio de estado notifica al cliente vía FCM
7. Al finalizar (`finished`), el técnico se libera automáticamente (`availability=true`)
8. Cliente procede al pago por Wompi

---

## Estado de Desarrollo

### Sprints completados
- Auth JWT + registro de roles
- CRUD vehículos, servicios, tarifas
- Solicitudes y asignación explícita de técnicos
- Mapas OpenStreetMap y seguimiento
- FCM push notifications
- Pagos Wompi
- Tests backend y frontend
- CI/CD con GitHub Actions
- Panel de admin (usuarios, servicios, tarifas)
- Fix: self-degradation del último admin

### Migración a Go (`backend-go/`) — completada (Go es el backend principal)
- Fase 0-2: esqueleto, auth, vehículos/servicios/tarifas
- Fase 3: solicitudes + técnicos (PostGIS `nearby`, `accept` con lock)
- Fase 4: pagos (Wompi), calificaciones, usuarios/admin, token FCM
- Fase 5: push FCM real (paridad `FCMService`)
- Fase 6: seeders `DatabaseSeeder` + `ServiceSeeder` portados a SQL
- Fase 7: tests de paridad (401, show, mutaciones de servicios)
- Verificación 1:1 de `GET /api/*` contra Laravel (`jq -S` sin diferencias) y de
  mutaciones (42 pasos; mismos status/shape, textos de validación en español)
- Fase 8: documentación final y **corte de tráfico** (frontend → `:8001`;
  Laravel queda como fallback/rollback)

### Pendiente
- Configuración real de `google-services.json`
- Credenciales reales en `.env` (WOMPI_PUBLIC_KEY, WOMPI_PRIVATE_KEY, FCM_SERVER_KEY)
- Paquete legal: reemplazar placeholders de la empresa (`[RAZÓN SOCIAL]`, `[NIT]`, `[DOMICILIO]`, `[EMAIL]`, `[TELÉFONO]`) y revisión jurídica (páginas `/legal/*` y banner de cookies ya implementados)
- Features admin: Ciudades, Reportes, Configuración
- Registrar `RateSeeder` en `DatabaseSeeder` (solo Laravel; en Go `make seed` ya incluye las 7 tarifas) — ver [`database/README.md`](database/README.md)
- Endpoint de subida de evidencias (los botones "Antes"/"Después" son placeholders)
- Datos reales en `ServiceCenterHomeScreen` (métricas hardcodeadas)
- Despliegue a producción

---

## Documentación Adicional

| Documento | Contenido |
|---|---|
| [`API.md`](API.md) | Endpoints, parámetros, ejemplos, errores, inconsistencias |
| [`FRONTEND.md`](FRONTEND.md) | Arquitectura, providers, modelos, screens, widgets |
| [`database/README.md`](database/README.md) | Esquema de las 11 tablas, seeders y relaciones |
| [`AGENTS.md`](AGENTS.md) | Guía rápida, comandos, notas internas para desarrolladores |
| [`backend-go/README.md`](backend-go/README.md) | Backend Go: estructura, migraciones, seeds, tests y paridad |
| [`CHANGELOG.md`](CHANGELOG.md) | Historial de versiones (Keep a Changelog + SemVer) |
| [`ERRORS_LOG.md`](ERRORS_LOG.md) | Bitácora histórica de bugs (jun 2026) — referencia, no estado actual |
| [`frontend/README.md`](frontend/README.md) | Quickstart del frontend (build, tests, troubleshooting) |
| `Panku_PRD.docx` | Documento de requisitos de producto (no versionado) |

> ⚠️ [`Agents.txt`](Agents.txt) es un duplicado obsoleto de `AGENTS.md` y se conserva solo como
> redirección. No usar como referencia técnica.

---

## CI/CD

- `.github/workflows/backend.yml` — PHP 8.4 + PostgreSQL + phpunit
- `.github/workflows/backend-go.yml` — Go 1.27 + PostGIS + `fmt`/`vet`/`test -race`
- `.github/workflows/frontend.yml` — Flutter analyze + test

Ambos workflows bloquean merge si fallan los checks.

---

## Notas

- Respuestas del agente en español (según preferencia del proyecto).
- Para soporte técnico adicional, consultar [`AGENTS.md`](AGENTS.md).
