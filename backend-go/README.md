# backend-go — RoadAssist Colombia (reescritura en Go)

API REST en **Go** que replica el contrato JSON de `backend/` (Laravel 12). Es el
backend destino de la migración; Laravel se mantiene como referencia y fallback
hasta el corte definitivo.

- **Puerto:** `8001` — **backend principal** desde el corte de la fase 8
  (`:8000` queda como Laravel de fallback/rollback)
- **Prefijo API:** `/api`
- **Salud:** `GET /up`, `GET /api/health`
- **Contrato:** los endpoints, mensajes, envelopes y tipos coinciden con Laravel
  (verificado 1:1 en las fases de migración).

---

## Stack

| Aspecto | Elección |
|---|---|
| Router | `chi` v5 |
| ORM / DB | GORM + driver `pgx` |
| Auth | JWT HS256 (`golang-jwt/v5`) + bcrypt |
| Validación | `go-playground/validator/v10` |
| CORS / gzip | `rs/cors` + middleware propio |
| Rate limit | `golang.org/x/time/rate` (300 rpm; 5 rpm auth) |
| Migraciones | SQL plano en `migrations/` (no `AutoMigrate`) |
| Tests | stdlib `testing` + `httptest` (sin testify) |

## Estructura

```
backend-go/
├── cmd/api/                    # main: config, DB, server, graceful shutdown
├── internal/
│   ├── auth/                   # JWT manager + denylist de logout
│   ├── config/                 # variables de entorno
│   ├── database/               # conexión y ping
│   ├── dto/                    # requests/validación y resources (paridad JSON)
│   ├── handlers/               # controllers + tests de integración
│   ├── httpx/                  # JSON/Error/Message/ValidationErrors
│   ├── middleware/             # Authenticate, Roles, Compress
│   ├── models/                 # tablas + helpers whenLoaded
│   ├── server/                 # router (rutas /api/*)
│   └── services/               # RateCalculator, Wompi, FCM, asignación
├── migrations/                 # 000001..000007 (+ down)
│   └── seeds/                  # seed_data, seed_rates
└── Dockerfile / Makefile / .env.example
```

## Quickstart (Docker)

```bash
# Desde la raíz del repo: levanta postgres + redis + backend-go (:8001)
docker compose up -d postgres redis backend-go

# Aplicar migraciones y datos demo (incluye 8 servicios y 7 tarifas)
cd backend-go
make migrate
make seed

# Verificación
curl -s localhost:8001/api/health
curl -s localhost:8001/up
```

> Las migraciones y seeds se aplican sobre el Postgres de `docker-compose.yml`
> (`make migrate DB=roadassist_go_test` permite apuntar a otra base).
> En un volumen ya inicializado, `roadassist_go_test` debe existir para los tests:
> `docker compose exec postgres createdb -U postgres roadassist_go_test`.

## Local (sin Docker para la app)

```bash
export PATH=$HOME/.go-go1.27.2/bin:$PATH   # Go no está en PATH en esta máquina
go run ./cmd/api                          # lee variables del entorno
```

El binario escucha en `PORT` (default `8001`) y se conecta con `DATABASE_URL`
(formato DSN de pgx). Si `JWT_SECRET` está vacío en `APP_ENV != production`, usa
un secreto de desarrollo y emite un warning.

## Variables de entorno

Ver [`.env.example`](.env.example). Las relevantes:

| Variable | Default | Notas |
|---|---|---|
| `PORT` | `8001` | |
| `DATABASE_URL` | DSN local | formato pgx |
| `JWT_SECRET` | — | obligatorio en producción |
| `JWT_TTL_MINUTES` | `60` | |
| `BCRYPT_ROUNDS` | `12` | tests usan `4` |
| `FCM_SERVER_KEY` | — | API legacy `fcm/send` |
| `WOMPI_PUBLIC_KEY` / `WOMPI_PRIVATE_KEY` | — | sin llaves, `POST /payments` devuelve 422 (igual que Laravel) |
| `WOMPI_CURRENCY` / `WOMPI_SANDBOX` | `COP` / `true` | |
| `APP_URL` | `http://localhost:8001` | base del `redirect_url` de Wompi |

## Migraciones y seeds

Migraciones SQL explícitas, aplicadas en orden alfabético. **No** se usa
`AutoMigrate`. Además de las tablas de Laravel, la migración `000006`:

- activa **PostGIS** (`CREATE EXTENSION IF NOT EXISTS postgis`);
- añade `technicians.location geography(Point,4326)` como columna **GENERATED
  STORED** y un índice **GiST** `idx_technician_location`;
- `GET /api/technicians/nearby` usa `ST_DWithin` + `ST_Distance` (radio en km,
  default 50).

| Seed | Contenido |
|---|---|
| `seeds/seed_data.up.sql` | `DatabaseSeeder` + `ServiceSeeder`: admin, Carlos Sánchez (+ Toyota Corolla `ABC123`), Juan Técnico (+ perfil), 8 servicios |
| `seeds/seed_rates.up.sql` | 7 tarifas (paridad `RateSeeder`) |

Ambos seeds son **idempotentes**. `seed_rates` sí se ejecuta en Go (en Laravel
`RateSeeder` no está registrado en `DatabaseSeeder`).

## Tests

```bash
export PATH=$HOME/.go-go1.27.2/bin:$PATH
TEST_DATABASE_URL="host=127.0.0.1 user=postgres password=postgres dbname=roadassist_go_test port=5432 sslmode=disable" \
  go test ./... -race

go vet ./...
gofmt -l .
```

- La BD de tests es **`roadassist_go_test`** (nunca la de desarrollo).
- `TEST_DATABASE_URL` (o `DATABASE_URL`) explícita ⇒ si no conecta, el test
  **falla** (evita skips silenciosos en CI). Sin variable ⇒ fallback local; si no
  hay Postgres, se omite.
- Aislamiento: `TRUNCATE users, services RESTART IDENTITY CASCADE` entre tests.
- CI: [`.github/workflows/backend-go.yml`](../.github/workflows/backend-go.yml)
  (PostGIS 16, `gofmt`, `vet`, `build`, `test -race`).

## Corte de tráfico (fase 8)

- El frontend apunta a `:8001` por defecto (`localhost` en web, `10.0.2.2` en
  emulador). Override sin tocar código:
  `flutter run --dart-define=API_BASE_URL=https://api.ejemplo.co/api`.
- Laravel y Go comparten la BD `roadassist`: no hay migración de datos.
- **Sesiones:** `JWT_SECRET_GO` se toma del `.env` de la raíz (gitignored) y en
  este repo está alineado con el `JWT_SECRET` de `backend/.env`: los tokens de
  Laravel siguen valiendo en Go y viceversa (verificado). En un clon limpio,
  define `JWT_SECRET_GO`; si falta, Go usa `dev-insecure-secret` y los usuarios
  deben re-loguear.
- **Rollback:** `--dart-define=API_BASE_URL=http://localhost:8000/api` con el
  contenedor `backend` arriba. Sin cambios de esquema que revertir.
- **Apagar el fallback:** `docker compose stop backend` (postgres/redis siguen).

## Paridad con Laravel

Verificada contra `:8000` para los `GET` (mismos payloads, `jq -S` diff limpio):

- **Colecciones** (`vehicles`, `services`, `technicians`, `nearby`, `requests`)
  van envueltas en `{"data": [...]}`; `rates` y `users` ya lo estaban.
- **Decimales** de Eloquent (`decimal:N`) se serializan como **string** con N
  decimales (`"25000.00"`, `"4.71100000"`, `"4.50"`), no como número.
- **Timestamps** con formato Laravel: `2026-09-29T18:39:58.000000Z`.
- **`whenLoaded`**: una relación solo aparece si se precargó. Las relaciones no
  cargadas se omiten (no se emiten como `null`), igual que `MissingValue`.
- **`/auth/me`**: diferencia conocida — Laravel expone la columna interna
  `location` (PostGIS) porque serializa el modelo crudo; Go la oculta. Es una
  columna de implementación añadida por esta migración, no parte del contrato.
- **Wompi**: sin llaves no se hace HTTP y se responde 422 `Payment creation
  failed` (mismo shape que el fallo real de Laravel).
- **FCM**: endpoint legacy `https://fcm.googleapis.com/fcm/send` con
  `Authorization: key=<FCM_SERVER_KEY>`; envío **sincrónico** (paridad). Sin
  `fcm_token` o sin key no se golpea la red.

### Paridad de mutaciones (POST/PUT/DELETE)

Verificada con un harness de **42 pasos** (curl, `Accept: application/json`)
contra dos bases *scratch* (`roadassist_parity_php` / `roadassist_parity_go`)
sembradas desde cero: mismo status y mismo shape en **39/42**; los 3 restantes
solo difieren en el **texto** de los mensajes de validación (ver abajo).

Reglas descubiertas y ya replicadas:

- **404 de route-model-binding**: `{"message":"No query results for model
  [App\\Models\\X] <id>"}` (no `{"error":...}`). El `id` se concatena tal cual.
- **429**: `{"message":"Too Many Attempts."}` y `Retry-After`.
- **Validación de `FormRequest` / `$request->validate()`**:
  `{"message":"<primer error> (and N more errors)","errors":{...}}`.
- **Validación con `Validator::make()`** (register/login/forgot-password):
  solo `{"errors":{...}}`, **sin** `message`.
- **`confirmed` de Laravel**: el error de `password_confirmation` se reporta
  bajo la clave `password`.
- **Register** devuelve el modelo recién creado, es decir solo los atributos
  asignados (`id,name,email,phone,role,created_at,updated_at` y `technician` si
  aplica), no el `UserResource`.
- **Update/accept de request**: `user` aparece solo cuando la relación quedó
  cargada (el update de Laravel la carga para notificar por FCM).
- **Rate update** reutiliza `StoreRateRequest`: `service_id` y `base_price` son
  obligatorios y `service_id` se actualiza.

**Diferencia intencional (decisión tomada):** los mensajes de validación de Go se
mantienen en **español** (Laravel, salvo `StoreRateRequest`, los emite en inglés).
Claves, cantidades y status son idénticos; el `message` de Go usa el primer campo
en orden **alfabético** mientras Laravel usa el orden de las reglas. No se
traducirán: la app es en español y el contrato estructural es el mismo.

## Diferencias operativas conocidas

- `GET /api/health` existe solo en Go; `/up` existe en ambos.
- `users` no garantiza orden en Laravel (`get()` sin `ORDER BY`); Go ordena por
  `id`.
- Evidencias: Laravel no tiene endpoints de subida y Go tampoco (paridad).
