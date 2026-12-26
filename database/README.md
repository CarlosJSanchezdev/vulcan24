# Base de Datos — RoadAssist Colombia

> Este directorio contiene **documentación** del modelo de datos. Las migraciones, seeders y
> factories ejecutables viven en [`backend/database/`](../backend/database/).
> Fuente de verdad: los 12 archivos de migración en
> [`backend/database/migrations/`](../backend/database/migrations/).

---

## 1. Tecnología

| Aspecto | Valor |
|---|---|
| Motor | **PostgreSQL 16** (contenedor `postgres` en [`docker-compose.yml`](../docker-compose.yml)) |
| PostGIS | Usado por **backend-go** (`ST_DWithin`/`ST_Distance`). Laravel sigue calculando distancias con Haversine en PHP (`TechnicianController@nearby`) |
| ORM | Eloquent (Laravel 12) / GORM (Go) |
| Nombre de BD (dev) | `roadassist` |
| Credenciales (dev) | `postgres` / `postgres` (inseguras, solo desarrollo) |

---

## 2. Migraciones

Ejecutar con:

```bash
docker compose exec backend php artisan migrate:fresh --seed
```

| # | Archivo | Tabla |
|---|---|---|
| 1 | `2024_01_01_000001_create_users_table.php` | `users` |
| 2 | `2024_01_01_000002_create_vehicles_table.php` | `vehicles` |
| 3 | `2024_01_01_000003_create_services_table.php` | `services` |
| 4 | `2024_01_01_000004_create_technicians_table.php` | `technicians` |
| 5 | `2024_01_01_000005_create_service_requests_table.php` | `service_requests` |
| 6 | `2024_01_01_000006_create_service_centers_table.php` | `service_centers` |
| 7 | `2024_01_01_000007_create_payments_table.php` | `payments` |
| 8 | `2024_01_01_000008_create_evidences_table.php` | `evidences` |
| 9 | `2024_01_01_000009_create_ratings_table.php` | `ratings` |
| 10 | `2024_01_01_000010_add_fcm_token_to_users_table.php` | `users.fcm_token` |
| 11 | `2024_01_01_000011_add_payment_link_to_payments_table.php` | `payments.payment_link` |
| 12 | `2024_01_01_000012_create_rates_table.php` | `rates` |

### Migraciones del backend Go

El backend Go usa SQL explícito en [`backend-go/migrations/`](../backend-go/migrations/)
(sin `AutoMigrate`). Se aplican en orden alfabético con `make migrate` o:

```bash
docker compose exec -T postgres psql -U postgres -d roadassist -v ON_ERROR_STOP=1 \
  < backend-go/migrations/000006_create_service_requests.up.sql
```

| # | Archivo | Contenido |
|---|---|---|
| 1-5 | `000001`..`000005` | users, technicians, services, vehicles, rates (paridad con Laravel) |
| 6 | `000006_create_service_requests.up.sql` | `service_requests`, `payments`, `evidences` + `technicians.location` (PostGIS) |
| 7 | `000007_create_ratings.up.sql` | `ratings` |

La migración `000006`:

```sql
CREATE EXTENSION IF NOT EXISTS postgis;
ALTER TABLE technicians
  ADD COLUMN IF NOT EXISTS location geography(Point,4326)
  GENERATED ALWAYS AS (
    ST_SetSRID(ST_MakePoint(longitude::double precision, latitude::double precision), 4326)::geography
  ) STORED;
CREATE INDEX IF NOT EXISTS idx_technician_location ON technicians USING GIST (location);
```

> La columna `location` es un detalle de implementación del backend Go. La API
> (`TechnicianResource`) no la expone; solo `/auth/me` de Laravel puede mostrarla
> porque serializa el modelo crudo (ver `backend-go/README.md`).

---

## 3. Esquema

### `users`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `name` | varchar | |
| `email` | varchar | unique |
| `email_verified_at` | timestamp null | |
| `password` | varchar | hash bcrypt |
| `phone` | varchar null | |
| `role` | enum | `client`, `technician`, `service_center`, `admin` (default `client`) |
| `photo` | varchar null | |
| `address` | varchar null | |
| `document` | varchar null | |
| `fcm_token` | varchar null | agregado en migración 10 |
| `remember_token` | varchar null | |
| `created_at` / `updated_at` | timestamp | |

### `vehicles`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `user_id` | FK → `users` | `onDelete('cascade')` |
| `brand`, `model` | varchar | |
| `year` | integer | |
| `plate` | varchar | validado `unique` a nivel de FormRequest |
| `fuel_type` | enum | `gasoline`, `electric`, `hybrid` (default `gasoline`) |
| `vehicle_type` | enum | `car`, `motorcycle` (default `car`) |
| `created_at` / `updated_at` | timestamp | |

### `services`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `name` | varchar | |
| `description` | text null | |
| `base_price` | decimal(10,2) | |
| `duration_minutes` | integer | default 30 |
| `is_active` | boolean | default true |
| `created_at` / `updated_at` | timestamp | |

### `technicians`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `user_id` | FK → `users` | `onDelete('cascade')` |
| `specialty` | varchar null | |
| `availability` | boolean | default true |
| `latitude` | decimal(10,8) null | |
| `longitude` | decimal(11,8) null | |
| `rating` | decimal(3,2) | default 0 |
| `service_center_id` | FK → `users` null | `onDelete('set null')` |
| `location` | `geography(Point,4326)` | **generada** por backend-go: `ST_MakePoint(longitude, latitude)`; índice GiST |
| `created_at` / `updated_at` | timestamp | |

### `service_requests`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `user_id` | FK → `users` | `onDelete('cascade')` |
| `vehicle_id` | FK → `vehicles` | `onDelete('cascade')` |
| `service_id` | FK → `services` | `onDelete('cascade')` |
| `technician_id` | FK → `technicians` null | `onDelete('set null')` |
| `latitude` / `longitude` | decimal | |
| `status` | enum | `pending`, `assigned`, `on_way`, `on_site`, `in_progress`, `finished`, `cancelled` (default `pending`) |
| `notes` | text null | |
| `total_price` | decimal(10,2) null | |
| `scheduled_at` | timestamp null | |
| `finished_at` | timestamp null | |
| `created_at` / `updated_at` | timestamp | |

### `service_centers`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `user_id` | FK → `users` | `onDelete('cascade')` |
| `name` | varchar | |
| `address` | text null | |
| `phone` | varchar null | |
| `latitude` / `longitude` | decimal null | |
| `is_active` | boolean | default true |
| `created_at` / `updated_at` | timestamp | |

> Sin endpoints ni controlador expuestos: la tabla existe pero no se usa desde la API.

### `payments`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `service_request_id` | FK → `service_requests` | `onDelete('cascade')` |
| `method` | enum | `pse`, `debit_card`, `credit_card`, `nequi`, `daviplata`, `cash` |
| `amount` | decimal(10,2) | |
| `status` | enum | `pending`, `completed`, `failed`, `refunded` (default `pending`) |
| `transaction_id` | varchar null | referencia de la pasarela |
| `payment_link` | varchar null | agregado en migración 11 |
| `payment_gateway` | varchar | default `wompi` |
| `created_at` / `updated_at` | timestamp | |

### `evidences`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `service_request_id` | FK → `service_requests` | `onDelete('cascade')` |
| `type` | enum | `before`, `after` |
| `file_path` | varchar | **no** `photo_url` (bug histórico corregido) |
| `notes` | text null | |
| `created_at` / `updated_at` | timestamp | |

> Modelo y resource existen, pero **no hay endpoint de subida**; el frontend muestra los
> botones "Antes"/"Después" como placeholders.

### `ratings`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `service_request_id` | FK → `service_requests` | `onDelete('cascade')` |
| `rater_id` | FK → `users` | `onDelete('cascade')` |
| `score` | integer unsigned | 1–5 (**no** `rating`; el modelo usa `score`) |
| `comment` | text null | |
| `created_at` / `updated_at` | timestamp | |

### `rates`
| Columna | Tipo | Notas |
|---|---|---|
| `id` | bigint PK | |
| `service_id` | FK → `services` | `onDelete('cascade')` |
| `base_price` | decimal(10,2) | |
| `per_km_price` | decimal(10,2) | default 0 |
| `per_hour_price` | decimal(10,2) | default 0 |
| `night_surcharge_pct` | decimal(5,2) | default 0 |
| `weekend_surcharge_pct` | decimal(5,2) | default 0 |
| `active` | boolean | default true |
| `effective_from` | date null | |
| `created_at` / `updated_at` | timestamp | |

---

## 4. Datos semilla (seeders)

| Seeder | Contenido | ¿Se ejecuta con `migrate:fresh --seed`? |
|---|---|---|
| [`DatabaseSeeder`](../backend/database/seeders/DatabaseSeeder.php) | Admin, cliente, 1 vehículo (Toyota Corolla), técnico Juan | ✅ Sí (orquesta) |
| [`ServiceSeeder`](../backend/database/seeders/ServiceSeeder.php) | 8 servicios (pinchazos, cambio de llanta, paso de corriente, batería, diagnóstico, mecánica ligera, grúa, mantenimiento) | ✅ Sí (invocado por `DatabaseSeeder`) |
| [`RateSeeder`](../backend/database/seeders/RateSeeder.php) | 7 tarifas con recargo nocturno 25% y fin de semana 15% | ❌ **No** — `DatabaseSeeder` no lo invoca |

> ⚠️ **Limitación conocida:** `RateSeeder` no está registrado en `DatabaseSeeder`, por lo que
> `php artisan migrate:fresh --seed` deja la tabla `rates` **vacía**. Ejecutarlo manualmente:
>
> ```bash
> docker compose exec backend php artisan db:seed --class=RateSeeder
> ```
>
> Igual que `AGENTS.md`/`CHANGELOG.md`, este dato viene del código, no de la documentación previa,
> que afirmaba que las 7 tarifas se creaban con el seed estándar.

#### Equivalencia en backend-go

| Seed Go | Equivale a |
|---|---|
| [`seed_data.up.sql`](../backend-go/migrations/seeds/seed_data.up.sql) | `DatabaseSeeder` + `ServiceSeeder` (admin, Carlos + Corolla `ABC123`, Juan Técnico, 8 servicios) |
| [`seed_rates.up.sql`](../backend-go/migrations/seeds/seed_rates.up.sql) | `RateSeeder` (7 tarifas, 25 % nocturno / 15 % fin de semana) |

Ambos son idempotentes y se ejecutan con `make seed`. **A diferencia de Laravel,
en Go las tarifas sí forman parte del seed estándar.**

### Usuarios de prueba

| Rol | Email | Contraseña |
|---|---|---|
| Admin | `admin@roadassist.co` | `password` |
| Cliente | `carlos@example.com` | `password` |
| Técnico | `juan@roadassist.co` | `password` |

---

## 5. Factories (tests)

En [`backend/database/factories/`](../backend/database/factories/):
`UserFactory`, `VehicleFactory`, `ServiceFactory`, `TechnicianFactory`,
`ServiceRequestFactory`, `PaymentFactory`, `RatingFactory`.

> `phpunit.xml` fuerza `DB_CONNECTION=sqlite` / `:memory:` en tests, lo que provoca
> incompatibilidades con funcionalidades PostgreSQL (p. ej. `HAVING` con `selectRaw`).
> Ver [`ERRORS_LOG.md`](../ERRORS_LOG.md).

---

## 6. Diagrama de relaciones

```mermaid
erDiagram
    users ||--o{ vehicles : "posee"
    users ||--o| technicians : "perfil técnico"
    users ||--o{ service_requests : "solicita"
    users ||--o{ ratings : "califica"
    users ||--o{ service_centers : "perfil centro"
    users ||--o{ technicians : "service_center_id (taller)"
    vehicles ||--o{ service_requests : "usa"
    services ||--o{ service_requests : "tipo"
    services ||--o{ rates : "tarifa"
    technicians ||--o{ service_requests : "atiende"
    service_requests ||--o{ payments : "pago"
    service_requests ||--o{ evidences : "evidencias"
    service_requests ||--o{ ratings : "calificación"
```

---

**Mantenido junto con** [`API.md`](../API.md) y [`AGENTS.md`](../AGENTS.md).
