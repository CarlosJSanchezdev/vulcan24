# RoadAssist Colombia

Plataforma digital de asistencia vehicular tipo Uber/Rappi para Colombia.

## Estructura del Proyecto

```
/Panku
├── backend/                    # Laravel 12 API REST (fallback/rollback, :8000 — sin tráfico tras fase 8)
├── backend-go/                 # Go — backend principal (:8001) — ver sección "Backend Go"
├── frontend/                   # Flutter App
├── database/                   # Documentación del modelo de datos (database/README.md)
├── docker-compose.yml
├── Panku_PRD.docx
├── AGENTS.md                   # Este archivo (fuente de verdad interna)
├── API.md                      # Referencia de la API REST
├── FRONTEND.md                 # Arquitectura del frontend
├── CHANGELOG.md                # Historial de versiones
├── ERRORS_LOG.md               # Bitácora histórica de bugs
└── README.md                   # Visión general
```

> ⚠️ [`Agents.txt`](Agents.txt) es un duplicado **obsoleto** de este archivo; se conserva como
> redirección. No actualizarlo: editar `AGENTS.md`.
> Las migraciones/seeders ejecutables están en `backend/database/`; el `database/` de la raíz
> solo tiene documentación.

## Info general
- **Backend principal:** Go en Docker, `http://localhost:8001` (API `:8001/api`). El frontend apunta aquí por defecto desde el corte de la fase 8.
- **Fallback/rollback:** Laravel en Docker, `http://localhost:8000` (misma BD; sin tráfico).
- Frontend web: `flutter run -d web-server --release --web-renderer html --web-hostname=0.0.0.0 --web-port=8080` (el flag `--web-renderer html` evita descargar CanvasKit: ~1,5 MB menos en la primera carga; en Flutter 3.24 el release por defecto usa CanvasKit).
- Si se cambian dependencias: `flutter clean && flutter pub get` antes de run
- No hay PHP/Composer/Flutter en PATH — usar rutas absolutas: `$HOME/.flutter/flutter/bin/flutter`, Docker para backend
- Respuestas en español

## Backend - Laravel 12
- **Puerto:** 8000
- **Puerto API:** 8000/api
- **Base de datos:** PostgreSQL via Docker

### Comandos
```bash
cd backend

# 1) Arrancar. El entrypoint del contenedor se encarga del resto: si falta
#    vendor/ ejecuta `composer install`, si falta .env lo copia de .env.example,
#    y si APP_KEY o JWT_SECRET están vacías las genera. En un clon limpio,
#    `docker compose up -d` funciona sin pasos previos.
docker compose up -d

# 2) Migraciones y seeders
php artisan migrate:fresh --seed

# JWT (normalmente ya lo genera el entrypoint)
php artisan jwt:secret

# Limpiar cache (JWT cacheado causa 401)
php artisan config:clear

# Tests  (usan `roadassist_test`, no tocan la BD de desarrollo)
./vendor/bin/phpunit
# or
php artisan test
# or
composer test

# Tinker
php artisan tinker
```

> ℹ️ **Entrypoint del backend** ([`backend/docker-entrypoint.sh`](backend/docker-entrypoint.sh)).
> Existe porque el compose monta `./backend` sobre `/var/www/html` (ocultando lo que construya la
> imagen) y `vendor/` y `.env` están en `.gitignore`. Antes, un clon limpio moría con
> `Failed opening required '/var/www/html/vendor/autoload.php'`. Todas sus comprobaciones son
> idempotentes: en arranques normales no hace nada.
>
> Después de `composer install` el entrypoint iguala el propietario de `vendor/` al del
> directorio montado (`chown -R --reference=.`), porque Composer corre como root dentro del
> contenedor y si no dejaría `vendor/` con propietario root e imposible de borrar desde el host.
>
> Para forzar una reinstalación de dependencias: `rm -rf backend/vendor && docker compose up -d`,
> o `docker compose run --rm backend composer update`.

> ✅ **Los tests corren contra `roadassist_test`, nunca contra `roadassist`.**
>
> Históricamente `RefreshDatabase` ejecutaba `migrate:fresh` sobre la base de datos de
> **desarrollo** y la vaciaba. La causa: Laravel resuelve `env()` con el orden
> `$_SERVER → $_ENV → getenv()`, y `docker-compose.yml` exporta `DB_*` como variables reales del
> contenedor (por tanto en `$_SERVER`), así que los `<env force="true">` de `phpunit.xml` —que solo
> escriben `$_ENV` y `putenv`— **nunca ganaban**.
>
> Arreglado en tres capas:
> 1. `phpunit.xml` fija `DB_DATABASE=roadassist_test` con **`<server force="true">`**, que sí
>    escribe `$_SERVER` (el que Laravel lee primero).
> 2. `tests/TestCase.php` **aborta** si la base de datos resuelta es `roadassist`, y lo hace
>    **antes** de `parent::setUp()` porque es ahí donde `RefreshDatabase` migra.
> 3. `docker/postgres-init/01-create-test-database.sql` crea `roadassist_test` al inicializar el
>    volumen de Postgres. En un volumen ya existente, créala a mano una vez:
>    `docker compose exec postgres createdb -U postgres roadassist_test`
>
> Si algún día hay que restaurar datos de desarrollo (por otra causa):
> ```bash
> docker compose exec backend php artisan migrate:fresh --seed
> docker compose exec backend php artisan db:seed --class=RateSeeder
> ```

### API Endpoints

**Autenticación** `/api/auth/`
- POST register (auto-crea Technician si role=technician), login, logout, forgot-password
- POST refresh
- GET me (retorna User con technician relation cargada)

**Vehículos** `/api/vehicles`
- GET, POST (auth requerida)
- GET, PUT, DELETE /{id}

**Servicios** `/api/services`
- GET, POST, PUT, DELETE (auth requerida; POST/PUT/DELETE admin)
- GET lista: admin ve todos, otros usuarios solo `is_active=true`
- Nota: aunque AGENTS.md anterior decía "GET público", el código actual requiere autenticación en todo el grupo

**Solicitudes** `/api/requests`
- GET, POST
- GET, PUT /{id} (libera técnico cuando status=finished, envía FCM push al cliente)
- POST /{id}/accept (técnico acepta solicitud pendiente, role technician, envía FCM push al cliente)

**Técnicos** `/api/technicians`
- GET (lista)
- GET /nearby?latitude=&longitude=&radius=
- PUT /{id}/location, /{id}/status

**Pagos** `/api/payments`
- POST, GET /{id}
- POST /callback

**FCM** `/api/fcm`
- POST /update-token

**Calificaciones** `/api/ratings`
- POST

**Usuarios** `/api/users` (admin)
- GET (lista todos los usuarios)
- PUT /{id}/role (cambiar rol)

**Tarifas** `/api/rates` (admin)
- GET, POST, PUT, DELETE
- POST /calculate (calcula precio con recargos nocturnos/fin de semana)

### Roles
- client, technician, service_center, admin

### Estados Solicitud
pending → assigned → on_way → on_site → in_progress → finished/cancelled

### Datos de Prueba
- Admin: admin@roadassist.co / password
- Cliente: carlos@example.com / password
- Técnico: juan@roadassist.co / password

### Flujo asignación técnica
1. Cliente crea solicitud (status=pending, sin técnico)
2. Técnicos disponibles ven solicitudes pendientes en TechnicianHomeScreen ("Solicitudes Disponibles")
3. Técnico hace clic en "Aceptar" → POST /api/requests/{id}/accept → status=assigned, technician_id set, availability=false
4. FCMService envía push al cliente: "Solicitud asignada"
5. Técnico ve solicitud aceptada en "Mis Solicitudes" y avanza estado: on_way → on_site → in_progress → finished
6. FCMService envía push al cliente en cada cambio de estado
7. Al llegar a finished, `releaseTechnician()` libera al técnico (availability=true)

### Arquitectura Backend
- `TechnicianAssignmentService` — asigna técnico más cercano geográficamente + releaseTechnician
- `ServiceRequest::status` — constantes de estado
- `User::technician()` — relación 1:1 con Technician
- `auth:api` middleware usa JWT. Para API sin token: `$middleware->redirectGuestsTo(fn() => null)` en bootstrap/app.php + Exception handlers para AuthenticationException y UnauthorizedHttpException
- `RateLimiter::for('api')` — 300 rpm por usuario/IP, throttle:5,1 en auth routes (login, register) y throttle:3,1 en `forgot-password`. Definido en `bootstrap/app.php` `booted()`
- `FCMService` — envía push al cliente cuando técnico acepta (`notifyServiceRequestAssigned`) o cambia estado (`notifyServiceStatusChanged`)
- `PaymentController::store` — siempre usa `WompiService` y guarda `payment_gateway='wompi'`; aunque `StorePaymentRequest` valida `in:wompi,mercadopago`, el campo `payment_gateway` del request es funcionalmente ignorado
- `AuthController::forgotPassword` — valida existencia del email y responde mensaje de éxito, pero no envía correo real ni genera token de reset en la lógica actual
- `AuthController@register` — auto-crea registro `Technician` cuando `role=technician` (DB transaction). `Technician` con `availability=false`, `specialty='Mecánica general'`
- `bootstrap/app.php` — `RateLimiter::for('api')` definido en `booted()`, `throttle:api` aplicado en rutas autenticadas de `api.php`

## Backend Go (`backend-go/`) — backend principal

Reescritura del backend Laravel en **Go 1.27** con **paridad de contrato JSON**.
**Go es el backend principal desde el corte de la fase 8**; Laravel queda como
fallback/rollback (misma BD, sin tráfico). Documentación propia:
[`backend-go/README.md`](backend-go/README.md).

### Estado por fases

| Fase | Estado | Contenido |
|---|---|---|
| 0 | ✅ | esqueleto, Docker (`:8001`), CI, health, gzip, rate limit |
| 1 | ✅ | auth JWT + bcrypt (register/login/me/logout/refresh/forgot) |
| 2 | ✅ | vehicles, services, rates (`RateCalculator`, paridad de recargos) |
| 3 | ✅ | requests (aceptar con lock, transiciones, `releaseTechnician`) + technicians (PostGIS nearby) |
| 4 | ✅ | payments (Wompi + callback público), ratings, users/admin, FCM token |
| 5 | ✅ | push FCM real (`FCMNotifier`, paridad `FCMService`) |
| 6 | ✅ | seeders `DatabaseSeeder` + `ServiceSeeder` en SQL (`seed_data.up.sql`) |
| 7 | ✅ | tests de paridad (401, show, mutaciones de servicios) |
| 8 | ✅ | documentación + **corte de tráfico** (frontend → `:8001`; Laravel queda de rollback) |

### Comandos

```bash
cd backend-go
export PATH=$HOME/.go-go1.27.2/bin:$PATH   # Go NO está en PATH

# Docker (desde la raíz)
docker compose up -d --build backend-go

# Migraciones y seeds (sobre el Postgres de docker compose)
make migrate
make seed     # seed_data (usuarios/servicios) + seed_rates (7 tarifas)

# Tests: SIEMPRE contra roadassist_go_test (nunca roadassist)
TEST_DATABASE_URL="host=127.0.0.1 user=postgres password=postgres dbname=roadassist_go_test port=5432 sslmode=disable" \
  go test ./... -race
go vet ./...
gofmt -l .    # debe salir vacío
```

> `make migrate DB=roadassist_go_test` permite apuntar a otra base.
> `TEST_DATABASE_URL` explícita ⇒ si no conecta el test **falla** (no skip), para
> que CI no pase en falso. Sin variable usa el fallback local `roadassist_go_test`.

### Estructura

```
backend-go/internal/
├── auth/        # JWT manager + denylist de logout
├── config/      # env (PORT, DATABASE_URL, JWT_SECRET, FCM/Wompi, APP_URL)
├── dto/         # requests + resources (formas JSON de Laravel)
├── handlers/    # controllers + tests de integración (httptest)
├── httpx/       # JSON/Error/Message/Unauthenticated/ValidationErrors
├── middleware/  # Authenticate (precarga Technician), Roles, Compress
├── models/      # tablas + WasLoaded/MarkLoaded (paridad whenLoaded)
├── server/      # router completo /api/*
└── services/    # RateCalculator, WompiService, FCMNotifier, ReleaseTechnician
```

### Decisiones y convenciones

- **GORM sin `AutoMigrate`.** El esquema solo cambia con migraciones SQL en
  `backend-go/migrations/` (aplicadas en orden alfabético).
- **PostGIS:** `000006` añade `technicians.location geography(Point,4326)`
  GENERATED STORED + índice GiST. `nearby` usa `ST_DWithin`/`ST_Distance`
  (radio km, default 50). `latitude`/`longitude` se siguen escribiendo normal.
- **Errores:** usar `httpx.*`. Para parámetros `{id}` usar `requireID(w, r, msg)`
  (lee siempre `"id"`; los params de chi se unificaron a `{id}`).
- **Auth en handlers:** `middleware.UserFromCtx(r)` (no hay singletons).
- **JSON tolerante:** `decodeLooseJSON` para payloads donde Laravel valida en dos
  pasos; `decodeJSON` es el caso normal.
- **Tests:** `newRouter(t)` + `doJSON(...)` + `seedUser/seedService/seedVehicle`
  y `listData` para desenvolver `{"data":[...]}`. Aislamiento con
  `TRUNCATE users, services RESTART IDENTITY CASCADE`.
- **Regla de oro:** nunca usar `auth('api')->login()` (es Laravel); aquí los
  tokens se emiten con `auth.Manager`.

### Paridad JSON (verificada con `jq -S` contra `:8000`)

- **Colecciones** van en `{"data":[...]}`: `vehicles`, `services`,
  `technicians`, `nearby`, `requests`; `rates` y `users` ya lo estaban.
- **Recursos individuales** (`show`, `store`, `update`, `accept`) van sin envelope.
- **Decimales Eloquent** (`decimal:N`) se emiten como **string** (`"25000.00"`,
  `"4.71100000"`, `"4.50"`). `RateResource` es la excepción: Laravel castea a
  `float` y Go también.
- **Timestamps** estilo Laravel: `2026-09-29T18:39:58.000000Z` (`dto.ISO`).
- **`whenLoaded`**: relación no precargada ⇒ clave omitida (no `null`). Los
  handlers marcan las relaciones con `MarkLoaded` según el rol.
- **`/auth/me`**: diferencia conocida; Laravel expone la columna interna PostGIS
  `location` porque serializa el modelo crudo. Go la oculta a propósito.
- **Mutaciones (POST/PUT/DELETE)**: paridad verificada con un harness de 42 pasos
  sobre BD *scratch*. Mismo status y shape; **única diferencia intencional** son
  los textos de validación en español (Laravel los emite en inglés salvo
  `StoreRateRequest`). Detalles: `404` = `{"message":"No query results for model
  [App\\Models\\X] <id>"}`, `429` = `{"message":"Too Many Attempts."}`;
  `FormRequest`/`$request->validate()` incluyen `message`, pero
  `Validator::make()` (register/login/forgot) solo `{"errors":{...}}`. Ver
  `backend-go/README.md`.
- **Mensajes de validación:** decisión tomada — Go los mantiene en **español**
  (Laravel en inglés salvo `StoreRateRequest`). No traducir; el contrato
  estructural (status, claves, cantidades) es idéntico.
- **Paridad de mutaciones — notas de operación:** el harness necesita
  `Accept: application/json` (sin eso Laravel responde 302/HTML) y el contenedor
  de Laravel debe correr `php artisan serve --no-reload` con
  `-e DB_DATABASE=roadassist_parity_php`; sin `--no-reload` el hijo pierde las
  env y cae a `.env` (`roadassist`, la BD de desarrollo).
- **FCM:** endpoint legacy `https://fcm.googleapis.com/fcm/send`,
  `Authorization: key=<FCM_SERVER_KEY>`, payload
  `to/notification{sound}/data/priority`. Envío sincrónico (paridad). Sin token o
  sin key no hay HTTP.
- **Wompi:** sin llaves no se golpea la red y se responde 422
  `Payment creation failed` (mismo shape que el fallo real de Laravel).

### Seeds

| Archivo | Paridad |
|---|---|
| `migrations/seeds/seed_data.up.sql` | `DatabaseSeeder` + `ServiceSeeder`: admin, Carlos (+ Corolla `ABC123`), Juan Técnico (+ perfil 4.5), 8 servicios |
| `migrations/seeds/seed_rates.up.sql` | `RateSeeder`: 7 tarifas (25% nocturno / 15% finde) |

Ambos son **idempotentes**. A diferencia de Laravel, `seed_rates` sí forma parte
del seed estándar de Go.

### Corte de tráfico (fase 8)

- El frontend apunta por defecto a **Go** (`localhost:8001` web y `10.0.2.2:8001`
  en emulador). `ApiConstants.baseUrl` admite override:
  `--dart-define=API_BASE_URL=https://api.ejemplo.co/api`.
- Ambos backends comparten la **misma BD** (`roadassist`), así que el corte no
  requiere migrar datos. Laravel puede quedarse arriba como fallback; para
  apagarlo: `docker compose stop backend`.
- **Sesiones:** `docker-compose.yml` toma `JWT_SECRET_GO` del `.env` de la raíz
  (gitignored). Aquí ya está alineado con el `JWT_SECRET` de `backend/.env`, así
  que los tokens de Laravel siguen valiendo en Go y viceversa (verificado en
  ambos sentidos). En un clon limpio, crea `.env` con
  `JWT_SECRET_GO=<JWT_SECRET de backend/.env>`; si falta, Go usa
  `dev-insecure-secret` y los usuarios deben volver a iniciar sesión.
- **Rollback:** arrancar el frontend con
  `--dart-define=API_BASE_URL=http://localhost:8000/api` (Laravel sigue
  desplegado). No hay cambios de esquema ni de datos que revertir.
- Verificación recomendada tras el corte: login de los 3 roles, `/auth/me`,
  listados y una mutación (p. ej. aceptar solicitud).

### Diferencias operativas

- `GET /api/health` existe solo en Go; `/up` existe en ambos.
- `users` en Laravel no garantiza orden; Go ordena por `id`.
- Evidencias: Go tiene `POST /api/requests/{id}/evidences` (Laravel no) — feature exclusiva del backend principal. `file_path` es `TEXT` para caber el base64.

### Seguridad (auditoría y hardening)

- **Arnés de auditoría**: `security/audit.py` ejecuta 33 comprobaciones dinámicas contra el despliegue local (JWT, IDOR/roles, SQLi, rate limit, cabeceras, CORS, secreto del webhook de pagos). Ejecutar `python3 security/audit.py`; informe en [`security/SECURITY_AUDIT.md`](security/SECURITY_AUDIT.md) y resultados en `security/results.json`.
- **Webhook de Wompi firmado (S1)**: `POST /api/payments/callback` valida el checksum SHA256 del evento (`signature.checksum` o cabecera `X-Event-Checksum`): `SHA256(concat(propiedades firmadas en orden) + timestamp + WOMPI_EVENTS_SECRET)`. Firma inválida o ausente de `WOMPI_EVENTS_SECRET` → **401** (falla cerrado). Aplicado en Go **y** Laravel. El secreto de **eventos** es distinto de la llave privada; se obtiene en el Dashboard de Wompi.
- **Puertos**: Postgres se publica solo en `127.0.0.1:5432` (los tests del host lo necesitan); Redis **sin `ports`** (red interna de Docker; hoy no lo usa la app). No exponer BD/Redis en la LAN.
- **Proxies de confianza (S5)**: se eliminó `chi/middleware.RealIP`; ahora `appmw.TrustedProxy(cfg.TrustedProxies)` solo acepta `X-Real-IP`/`X-Forwarded-For` si la petición viene de una CIDR de `TRUSTED_PROXIES`. Vacío por defecto = no se confía en cabeceras; detrás de nginx, `TRUSTED_PROXIES=172.16.0.0/12`. El rate limit ya no se evade falsificando XFF.
- **`APP_DEBUG=false` (S4)**: `backend/.env` y `backend/.env.example` con `APP_DEBUG=false` (en producción también `APP_ENV=production`).
- **TLS (S14)**: [`deploy/nginx/roadassist.conf`](deploy/nginx/roadassist.conf) (HTTP→HTTPS, TLS 1.2/1.3, HSTS, cabeceras, SPA fallback, proxy al API, gzip, límite de body para evidencias) + [`deploy/README.md`](deploy/README.md) (DNS, certbot, build con `API_BASE_URL` HTTPS, verificación). Despliegue reproducible con [`deploy/docker-compose.prod.yml`](deploy/docker-compose.prod.yml) (nginx + certbot) y bootstrap [`deploy/setup-server.sh`](deploy/setup-server.sh) (build web + certbot webroot + recarga + verificación; `DRY_RUN=1` para revisar). Validado en local con `./deploy/validate-tls.sh` (levanta el **stack real de producción** en `:8081/:8443`): **29/29 PASS** (redirect 80→443, HSTS/CSP/cabeceras, SPA fallback, caché, gzip, HTTP/2, TLS 1.2+, proxy API, cookie `Secure` + revocación, CORS). Las cabeceras viven en `deploy/nginx/security-headers.conf` y se incluyen también en los locations con `add_header` propio (nginx no hereda).
- **Enumeración en forgot-password (S6)**: Go y Laravel responden siempre **200** con mensaje genérico ("Si el correo está registrado..."); respuesta idéntica exista o no la cuenta. Tests de no-enumeración en ambos.
- **Cabeceras de seguridad (S7)**: middleware `appmw.SecurityHeaders` en Go (XCTO, XFO, Referrer-Policy, Permissions-Policy, HSTS, CSP estricta `default-src 'none'` para JSON). `serve_web.py` (dev) y nginx añaden las suyas con CSP **enforcing** (validada: la app renderiza y la sesión se restaura).
- **CORS restringido (S8)**: `CORS_ALLOWED_ORIGINS` (lista explícita en producción). Sin lista: solo localhost/127.0.0.1 y el **mismo host** de la API (dev y LAN). Un tercero (`evil.example`) no recibe `Access-Control-Allow-Origin`.
- **Evidencias (S9)**: cuerpo **≤ 8 MB**, `file_path` debe ser data URL **JPEG/PNG/WebP** y los bytes decodificados deben llevar la firma real (magic bytes); máximo 5 MB decodificados. Tests: tipo no-imagen, JPEG falso y JPEG válido.
- **Contenedor non-root (S11)**: `backend-go/Dockerfile` con `USER 65532:65532` (verificado en `Config.User`).
- **`.env` (S12)**: `backend/.env` y `.env` raíz con permisos **600**.
- **`/api/health` (S13)**: solo `{"status":"ok"}` (sin servicio/timestamp). `serve_web.py` sin listado de directorios, `Server: RoadAssist` y fallback SPA.
- **Token en web (S10)**: el JWT viaja en cookie **HttpOnly; SameSite=Lax** (ya no en localStorage); `/auth/me` restaura la sesión con `withCredentials`; CSP **enforcing** en `serve_web.py` y nginx (compatible con Flutter web). El JSON del login sigue devolviendo `token` para nativo (Bearer).
- **Denylist JWT (S15)**: `REDIS_ADDR` activa `RedisDenylist` (cliente RESP mínimo en `internal/auth/redis_denylist.go`); el logout revoca en Redis y el token viejo da 401. Sin `REDIS_ADDR` usa memoria (una réplica). Si Redis cae, falla abierto (no tumba la API).
- **Pendiente** (ver informe): object storage para evidencias y aplicar `deploy/nginx` en el servidor real.

## Frontend - Flutter

### Estructura Clean Architecture
```
lib/
├── core/
│   ├── constants/api_constants.dart
│   ├── network/
│   │   ├── api_client.dart  (Dio + interceptor JWT refresh + Cache-Control: no-cache)
│   │   └── api_exception.dart  (mapeo de errores Dio a mensajes en español)
│   └── services/notification_service.dart (FCM, omitido en web)
├── data/
│   ├── models/ (User, Vehicle, Service, Technician, ServiceRequest [Equatable], Payment, Rate)
│   └── repositories/ (Auth, Vehicle, Service, ServiceRequest, Technician, Payment, Rate)
├── presentation/
│   ├── providers/ (Auth, Service, Router, Rate)
│   ├── screens/
│   │   ├── auth/ (Login, Register)
│   │   ├── client/ (Home, RequestService, RequestDetail, MyVehicles, ServiceRequests, TechnicianTracking, Payment)
│   │   ├── profile/ (Profile — datos, legales, cerrar sesión)
│   │   ├── technician/ (TechnicianHome, TechnicianAvailable, TechnicianMyRequests, TechnicianRequestDetail)
│   │   ├── service_center/ (ServiceCenterHome)
│   │   └── admin/ (AdminHome, AdminServices, AdminUsers, AdminTariffs)
│   ├── widgets/ (ui [UiBadge/UiPrimaryButton/UiFilterChip/UiCard/UiDarkCard], ui_header, service_icon, app_bottom_nav, request_card, technician_cards, technician_quick_sheet, status_badge, empty_state, section_header, metric_card)
│   └── themes/ (app_theme.dart)
```
Nota: directorios legacy vacíos (`lib/models/`, `lib/providers/`, etc.) fueron eliminados. Solo se usa `presentation/`.

### Riverpod Patterns
- **ServiceRequestsNotifier**: `StateNotifier<AsyncValue<List<ServiceRequest>>>`
  - `loadRequests()` — fetch + AsyncValue.loading completo
  - `silentRefresh()` — actualiza sin pasar por loading (reemplaza value interno), loggea errores con `debugPrint`
  - `updateStatus()` — usa response del PUT para reemplazar solo ese item (1 HTTP)
  - `cancelRequest()` — lo mismo con status=cancelled
  - `refreshRequest(id)` — trae solo 1 request por ID (usado en TechnicianTrackingScreen)
- **Reactividad granular**: `ServiceRequest extends Equatable` con props. Usar `ref.watch(provider.select(...))` para suscripciones por request ID
- **Auth**: JWT en `flutter_secure_storage` (Android/iOS). En **web** el JWT persistente viaja en una cookie **HttpOnly** (S10) y `TokenStore` solo guarda el token en memoria; la sesión se restaura con `/auth/me` + `withCredentials`.
- **Polling automático**: `Timer.periodic(5s)` en HomeScreen y TechnicianHomeScreen con `WidgetsBindingObserver`
  - Pausa en background (`paused`/`inactive`), reanuda en `resumed` con refresh inmediato
  - `_pollTick()` en `initState` para refresco inicial sin esperar primer intervalo
  - Botón refresh manual 🔄 en app bar del técnico
  - Detecta nuevas solicitudes pending → SnackBar "Nueva solicitud disponible"
- **JWT refresh**: interceptor en `Dio` detecta 401 → llama `/auth/refresh` → reintenta request original. Solo desloguea si el refresh también falla
- **ApiException**: mapea `DioException` a mensajes amigables en español (timeout, sin conexión, errores Laravel 422 con `errors` field)

### Rutas
- `/login` - Login
- `/register` - Registro
- `/legal/aviso` - Aviso legal (público, sin sesión)
- `/legal/privacidad` - Política de privacidad (público)
- `/legal/cookies` - Aviso de cookies + cambiar preferencia (público)
- `/legal/terminos` - Términos y condiciones (público)
- `/` - Home (redirige según rol)
- `/request-service` - Solicitar servicio (con mapa flutter_map)
- `/request/:id` - Detalle de solicitud
- `/track/:id` - Seguimiento en tiempo real del técnico (timer 5s + refreshRequest)
- `/payment/:id` - Pantalla de pago (url_launcher a Wompi)
- `/vehicles` - Gestión de vehículos (pestaña "Vehículos" del cliente)
- `/requests` - Solicitudes del cliente (pestaña "Solicitudes": lista completa con filtros Todas/Activas/Finalizadas)
- `/profile` - Perfil (pestaña "Perfil" de todos los roles: datos, legales, cerrar sesión)
- `/technician/available` - Solicitudes disponibles del técnico (pestaña "Disponibles")
- `/technician/requests` - Mis solicitudes del técnico (pestaña "Mis solicitudes")
- `/technician/request/:id` - Detalle para técnico (botones funcionales con loading state por botón)
- `/admin/services` - Gestión de servicios (admin)
- `/admin/users` - Gestión de usuarios (admin)
- `/admin/tariffs` - Gestión de tarifas (admin)

### Roles y Vistas
- **client** → HomeScreen, RequestServiceScreen, RequestDetailScreen, MyVehiclesScreen, ServiceRequestsScreen, TechnicianTrackingScreen, PaymentScreen, ProfileScreen
- **technician** → TechnicianHomeScreen (ConsumerStatefulWidget, updateLocation/toggleAvailability funcionales, stats dinámicos, polling 5s, botón refresh), TechnicianAvailableScreen, TechnicianMyRequestsScreen, TechnicianRequestDetailScreen, ProfileScreen
- **service_center** → ServiceCenterHomeScreen, ProfileScreen
- **admin** → AdminHomeScreen, AdminServicesScreen, AdminUsersScreen, AdminTariffsScreen, ProfileScreen

### Navegación móvil — barra inferior (diseño aprobado)

- **Barra inferior** (`widgets/app_bottom_nav.dart`), visible **solo < 768 px** (`kMobileNavBreakpoint`); en escritorio se conserva el AppBar + accesos de cada home. Cada pantalla de pestaña la declara con `bottomNavigationBar: const AppBottomNav(current: AppTab.x)`; `AppBottomNav` lee el rol de `authStateProvider` (los tests pueden pasar `role:` explícito).
- **Pestañas por rol** (izq → der; el centro es una **acción**, no una pestaña):

  | Rol | Tabs | Centro |
  |---|---|---|
  | cliente | Inicio · Vehículos · **[Solicitar]** · Solicitudes · Perfil | `push('/request-service')` |
  | técnico | Inicio · Disponibles · **[Ubicación]** · Mis solicitudes · Perfil | hoja rápida (`technician_quick_sheet.dart`): disponibilidad (Switch) + actualizar ubicación (Geolocator) |
  | admin | Inicio · Usuarios · **[Tarifas]** · Servicios · Perfil | `push('/admin/tariffs')` |
  | centro | Inicio · Perfil (sin botón central) | — |

- **Rutas nuevas**: `/requests`, `/profile`, `/technician/available`, `/technician/requests`. Navegación con `context.go` (rutas planas; no `StatefulShellRoute`: al cambiar de pestaña la pantalla se reconstruye y el polling de Inicio se reinicia; el scroll no se conserva — aceptable para el MVP).
- **Diseño**: barra blanca flotante redondeada (r=24) con recorte circular central (`CustomPainter` `_NavBarPainter` + `buildBarPath`), FAB central de 60 px con gradiente `#7B5CF0 → #6C4CE0` y sombra; activo = indicador superior 22×4 + icono relleno + label en negrita (no solo color); labels en caja de 16 px con `FittedBox` para no desbordar al 200 %.
- **Semántica**: cada pestaña es `Semantics(container: true, button: true, selected: …, label: …, onTap: …)` con `excludeSemantics` (el `InkWell` físico queda fuera del árbol); el FAB expone `semanticsLabel` ("Solicitar servicio", "Gestionar tarifas", "Actualizar ubicación o disponibilidad"). Keys de test: `bottom_nav_{inicio|segunda|tercera|perfil}` y `bottom_nav_center`.
- **Perfil** (`screens/profile/profile_screen.dart`): datos + rol, 4 enlaces legales, "Cerrar sesión" y versión. En móvil el logout vive aquí; en escritorio los homes conservan su botón de cerrar sesión. El avatar de Inicio (cliente) y un icono de perfil en los homes de técnico/admin/centro abren `/profile` también en escritorio.
- **Inicio (cliente)**: "Mis Solicitudes" (acceso rápido) y "Ver todas" navegan a `/requests`; la sección "Solicitudes recientes" queda como vista previa de 5 (`RequestCard` compartida en `widgets/request_card.dart`).
- **Técnico**: `refreshUser()` en `AuthNotifier` sincroniza `technicianAvailability` tras el toggle de Inicio o la hoja rápida; Inicio sincroniza `_availability` cuando cambia el usuario (la hoja y el toggle comparten estado).
- **Tarjetas del técnico**: `TechnicianAvailableRequestCard` / `TechnicianMyRequestCard` en `widgets/technician_cards.dart` (las usan Inicio y las pestañas Disponibles/Mis solicitudes).
- **Gotcha del renderer HTML**: `Path.combine` **no está implementado** en el renderer HTML de Flutter web (`combinePaths not implemented in HTML renderer` → `UnimplementedError`): una excepción en el `paint` deja sin pintar toda la barra (la navegación sigue funcionando porque el hit-test sí ocurre, pero la barra es invisible). Por eso `buildBarPath` construye el contorno con `arcToPoint` (soportado en HTML y CanvasKit) y `drawShadow(..., transparentOccluder: false)`; **no usar `Path.combine`** mientras el build sea `--web-renderer html`. El test de geometría (`buildBarPath`) fija el recorte del hueco.
- **Banner de cookies**: en `< 768 px` `web/cookie-consent.css` sube el banner (`bottom: 118px`) para no tapar la barra en la primera visita.
- **Capturas reales verificadas** (móvil 500×814 y escritorio 1024×774, Firefox headless): `docs/mockups/implementacion/`.
- **Tests**: `test/bottom_nav_test.dart` (10: tabs por rol, navegación, centro como acción, centro sin FAB, escritorio sin barra, semántica selected, guías de accesibilidad, escalado 200 %) y `test/profile_screen_test.dart` (1) + `test/f6_models_test.dart` (11). Total frontend: **79 tests**.

### Paleta de color (decisión)

Método: medir los colores reales de la app (capturas móviles: **65-67 % claros, 21-29 % azul, 7 % grises, 1.5 % tinta, ≤0.5 % rojo/verde**) → regla 60-30-10 → contraste WCAG. Ganadora: **#10 Minimalista Urbano** adaptada a la marca.

| Rol | Token | Hex | Uso / ratio |
|---|---|---|---|
| 60 % | `surface` | `#F3F4F6` | fondo (antes `#FAFAFA`); tarjeta blanca separa **1.10:1** (antes 1.05:1) |
| 30 % | `textPrimary` | `#111827` | 16.12:1 sobre surface · 17.74:1 sobre blanco |
| 30 % | `textSecondary` | `#4B5563` | 6.87:1 sobre surface · 7.56:1 sobre blanco |
| 10 % | `primary` | `#085FFF` | marca: 4.66:1 sobre surface · 5.13:1 con blanco (equivale a `#2563EB` de la paleta original: 4.70/5.17) |
| 10 % | `brandAccent` | `#6C4CE0` | FAB central: blanco 5.60:1 · sobre surface 5.09:1 |
| — | `heroGradient` | `#0B3D91 → #085FFF` | se conserva (marca) |
| — | `border` / `inputBorder` | `#E5E7EB` / `#8A8A8A` | inputBorder 3.14:1 sobre surface, 3.45:1 sobre blanco (≥3:1) |
| — | semánticos | `#2E7D32` `#8F6B00` `#C62828` `#6A1B9A` `#00696F` `#B45309` | intactos (ya medidos) |

- **Por qué #10 y no las otras 9**: solo su acento pasa WCAG AA como texto sobre el fondo claro (4.70:1) y con blanco encima (5.17:1); las demás fallan (1.80–3.83 / 1.92–4.22) y además chocan con la semántica (rojo=danger, verde=success, ámbar=warning, naranja=warning/secondary). La #7 es azul pero `#3B8DF3` da 3.34:1.
- **Solo tema claro**; el modo oscuro (P5) queda pendiente.
- Láminas: `docs/mockups/paleta_recomendada.{html,png}` y `docs/mockups/nav_inferior.{html,png}`.

### Rediseño Stitch (F0–F6 aplicado)

Rediseño visual aprobado por el usuario a partir de los 20 HTML de
`frontend/stitch_roadassist_app_redesign/` (revisión y renders en
`docs/design/rediseno-stitch/`). Decisiones: **D1** moto-first (copy "Motos"/"Mis
motos"; autos siguen soportados por tipo), **D2** columna centrada máx. 448 px con la
barra visible en todos los anchos, **D3** fuentes locales, **D4** Material Icons,
**D5** tiles oscuros con icono (sin fotos externas), **D6** UI primero (backend F6),
**D7** Tarifas funcional.

- **Sistema**: tokens de contenedor/on-contenedor, superficies oscuras
  (`darkCard`/`darkCardElevated`/`onDarkMuted`), `inkMuted`, `canvas`; radios
  `card=20 / input=20 / sheet=24 / tile=16 / pill`; fuentes OFL empaquetadas en
  `assets/fonts/` (Wix Madefor Display, Instrument Sans, Spline Sans Mono);
  tipografía en 11 roles (`AppTypography`); motion 120/240/160 ms (tokens).
- **Componentes** (`widgets/ui.dart`): `UiBadge`, `UiPrimaryButton` (pill,
  `expanded:false` anula el `minimumSize` infinito del tema), `UiFilterChip`
  (seleccionado ink/blanco), `UiCard`, `UiDarkCard`; `UiHeader` (cabecera de rol);
  `serviceIcon` (icono por nombre de servicio); `formatCop`/`solId`
  (`core/utils/format.dart`).
- **Barra de navegación**: pill flotante con FAB 56 px primario + anillo `surface`
  (sin etiqueta central), activo = icono relleno + azul, visible en todos los anchos.
  Labels: cliente `Inicio · Motos · [+] · Solicitudes · Perfil`; técnico `Inicio ·
  Disponibles · [📍] · Mis servicios · Perfil`; admin `Inicio · Usuarios · [🏷] ·
  Servicios · Perfil`; centro `Inicio · Perfil`.
- **Pantallas rediseñadas (F2–F5)**: cliente (Inicio, Solicitudes, Perfil, Solicitar
  asistencia, Seguimiento en vivo, Mis motos), técnico (Panel, Disponibles, Mis
  servicios, perfil), admin (Panel, Usuarios + modal cambiar rol, Servicios + modal
  crear/editar, perfil), onboarding (registro). Sin target Stitch (armonizadas por
  tema): Login, legales, centro de servicio, Tarifas, detalle de solicitud, pago.
- **Contraste**: se conservan las correcciones AA (inputBorder #8A8A8A, warning texto
  #8F6B00, success texto #2E7D32); los pares contenedor/on-contenedor nuevos están
  medidos y cubiertos por `accessibility_test`.
- **F6 · Perfil editable, moto con cilindraje/llanta y Moto SOS (✅)**:
  - **Migraciones Go** (`000009`–`000011`): `vehicles.engine_cc`, `vehicles.tire_type`,
    `users.primary_vehicle_id` (FK a `vehicles`), tablas `emergency_contacts` (máx. 5
    por usuario) y `sos_alerts` (una activa por usuario; CHECK de estado).
  - **API Go** — `PUT/PATCH /api/auth/me` (nombre, teléfono, `primary_vehicle_id` y
    contraseña con `current_password`), `GET/POST/PUT/DELETE /api/emergency-contacts`
    (solo el dueño; 403 si ajeno), `POST /api/sos` (alerta con GPS; resuelve la
    activa previa y devuelve contactos), `GET /api/sos/active` y
    `POST /api/sos/{id}/resolve`. Vehículos aceptan `engine_cc` (49–8000, `0` lo
    limpia en update) y `tire_type` (`neumatico|sellomatic|tubeless|camara`),
    ambos opcionales para no romper datos previos. Son features **Go-only** (igual
    que las evidencias): el fallback Laravel ignora las columnas nuevas y sus
    respuestas de vehículo no traen esas claves (el frontend tolera `null`).
  - **UI Flutter**: modal **"Editar perfil"** (nombre, correo de solo lectura,
    teléfono, moto principal y acceso a contacto SOS), **"Mis motocicletas"** con
    tarjeta oscura para la principal y columnas *Cilindraje / Tipo de llanta*,
    formulario con cc y llanta, acción *Hacer principal*; **"Contactos de
    emergencia"** (CRUD, máx. 5); **"Moto SOS"** (activar desde Inicio o la
    pantalla SOS, ubicación GPS, aviso por WhatsApp/SMS con enlace de mapa,
    llamada al 123 y finalizar); **Perfil** con tarjeta oscura, cabeceras por rol
    (cliente/técnico/admin) y contador real de contactos. El aviso a contactos se
    hace desde el dispositivo (no hay pasarela SMS): el backend registra la alerta
    y devuelve los contactos.
  - **Pruebas**: `backend-go/internal/handlers/f6_test.go` (5 tests nuevos; suite Go
    completa **65 tests** con `-race`) + `frontend/test/f6_models_test.go` (11 tests
    de modelos/URI SOS); Flutter **79/79**.
- **Verificación F7 (✅ completado)**: capturas reales en
  [`docs/design/rediseno-stitch/implementacion/README.md`](docs/design/rediseno-stitch/implementacion/README.md);
  `flutter analyze` limpio, tests verdes, 0 errores JS y fuentes locales verificadas
  (`document.fonts.check=true`). La comparación píxel a píxel contra Stitch (19 pantallas,
  métricas + diffs + hallazgos) vive en
  [`docs/design/rediseno-stitch/COMPARACION.md`](docs/design/rediseno-stitch/COMPARACION.md),
  con capturas nuevas en `docs/design/rediseno-stitch/implementacion-f6/` y scripts
  reproducibles en `docs/design/rediseno-stitch/tools/`.
- **Build web en este entorno**: `flutter build web --release --no-web-resources-cdn`
  (CanvasKit **local**, `useLocalCanvasKit: true`). El build con `--web-renderer html` de
  este Flutter 3.24 intenta descargar CanvasKit de `gstatic.com` al arrancar (bloqueado
  por la CSP de `serve_web.py`/sin red) y la app se queda en el splash azul; con CanvasKit
  local arranca en ~5-10 s. Las capturas usan Firefox headless 500×874 y esperan a que la
  app pinte (detección del splash azul).

### User Model — campos parseados
```dart
final int? technicianId;          // json['technician']['id']
final bool? technicianAvailability; // json['technician']['availability']
```
Requiere `$user->load('technician')` en backend AuthController@me.

### Mapas
- **Librería**: `flutter_map` ^7.0.2 + `latlong2` ^0.9.1 (migrado desde `google_maps_flutter`)
- **Tile source**: OpenStreetMap (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`)
- **userAgentPackageName**: `com.roadassist.app` (requerido por ToS de OSM)
- **Sin API key ni billing** — OSM es gratuito
- `LocationPicker` widget reutilizable (selección de ubicación + marcadores)
- `TechnicianTrackingScreen` con 2 marcadores (cliente azul + técnico verde)

### Paquete legal (privacidad, aviso legal y cookies)

- **Rutas públicas** (sin sesión): `/legal/aviso`, `/legal/privacidad`, `/legal/cookies`, `/legal/terminos`. El `redirect` de `router_provider.dart` las incluye en la allowlist (`isLegalRoute`).
- **Contenido**: `lib/core/constants/legal_content.dart` — `LegalEntity` con placeholders de la empresa (`[RAZÓN SOCIAL]`, `[NIT]`, `[DOMICILIO]`, `[CIUDAD]`, `[EMAIL]`, `[TELÉFONO]`), `LegalSection`/`LegalDocument` y 4 documentos en español para Colombia (privacidad según Ley 1581/2012 y Decreto 1377/2013; términos según Ley 1480/2011).
- **Pantalla**: `lib/presentation/screens/legal/legal_page_screen.dart` — reutilizable, `Semantics(header: true)` en secciones, `footer` opcional.
- **Enlaces**: `lib/presentation/widgets/legal_links.dart` — `LegalLinks` al pie de Login/Register y `CookiePreferenceButton` en `/legal/cookies`.
- **Banner de cookies**: `web/cookie-consent.js` + `web/cookie-consent.css`, incluidos en `web/index.html`. Guarda `cookie_consent=accepted|rejected` en `localStorage`, expone `window.__cookieConsent` y dispara `cookie-consent-changed` (gancho para la analítica futura). "Rechazar" deja constancia y no debe cargar analítica.
- **⚠️ Textos plantilla**: los datos de la empresa son placeholders y el texto debe revisarlo un abogado antes de publicar.

## Sprints Completados

### Sprint 2 ✅ — Auth + CRUDs básicos
- Auth backend (JWT) y frontend (Login, Register)
- CRUD Vehículos (frontend + backend)
- Solicitud de servicios
- Pantallas técnico, centro de servicio, admin
- CRUD Servicios (admin)

### Sprint 3 ✅ — Mapas (OpenStreetMap)
- Integración OpenStreetMap con flutter_map (migrado desde Google Maps)
- Selección de ubicación en mapa (LocationPicker con flutter_map)
- Mostrar técnicos cercanos
- Seguimiento en tiempo real del técnico
- Timeline de estados del servicio
- Sin API key ni billing requerido (OSM gratuito)

### Sprint 4 ✅ — FCM + Pagos
- Firebase Cloud Messaging (backend + frontend)
- FCMService para notificaciones
- FCMController para token registration
- Migración para fcm_token en users
- PaymentScreen con métodos de pago
- WompiService integración
- Botón "Proceder al pago" en RequestDetail

### Sprint 5 ✅ — Firebase/FCM
- Firebase packages en pubspec.yaml (firebase_core, firebase_messaging)
- NotificationService en Flutter
- Integración FCM con auth_provider (registro de token post-login)
- FCM route en api.php, config en services.php, FCM_SERVER_KEY en .env
- ⚠️ Requiere google-services.json (config manual en Firebase Console)

### Sprint 6 ✅ — Wompi Payment
- Wompi config en services.php
- Wompi env vars en .env
- PaymentController.store() llama a WompiService.createPayment()
- Campo payment_link en Payment model y migración
- PaymentResource incluye payment_link
- PaymentRepository retorna payment_link
- url_launcher package agregado
- PaymentScreen redirige a pasarela Wompi
- ⚠️ Requiere credenciales Wompi reales (WOMPI_PUBLIC_KEY, WOMPI_PRIVATE_KEY)

### Sprint 7 ✅ — Integration Tests
- Model Factories: User, Vehicle, Service, Technician, ServiceRequest, Payment, Rating
- Feature Tests: AuthController, VehicleController, ServiceController, ServiceRequestController, TechnicianController, PaymentController

### Sprint 8 ✅ — Bugfixes y optimización
- Botones vacíos en TechnicianHomeScreen y TechnicianRequestDetailScreen — ahora funcionales con Geolocator + API calls
- releaseTechnician() — ahora se llama cuando status=finished en ServiceRequestController.update()
- Cache browser — headers Cache-Control: no-cache añadidos en api_client.dart de Dio
- Spinner en cada cambio de estado — silentRefresh() + updateStatus() optimizados (1 HTTP en vez de 2)
- ServiceRequest extends Equatable — reactividad granular con select()
- HTTP 500 en endpoints sin token — redirectGuestsTo(fn() => null) en bootstrap/app.php
- Log limpiado
- Asignación explícita de técnico — eliminada auto-asignación en ServiceRequestController@store, creado endpoint POST /api/requests/{id}/accept con lock pesimista anti-race-condition
- TechnicianHomeScreen — dos secciones: "Solicitudes Disponibles" (pending, con botón Aceptar funcional) y "Mis Solicitudes" (asignadas, con botón Ver detalle)
- TechnicianTrackingScreen — select() granular + refreshRequest() (1 HTTP/5s en vez de todas las requests) + timer se detiene en finished/cancelled

### Sprint 10 ✅ — Validación UX, errores de red, CORS
- **B.3 Validación de formularios** — Mensajes específicos en español en LoginScreen (email formato, password 6+ chars), RegisterScreen (nombre 2+ chars, teléfono 7+ dígitos, password 8+ chars), MyVehiclesScreen (marca/modelo/placa descriptivos, año numérico 1900-2030), RequestServiceScreen (Snackbars naranjas con instrucciones, try/catch con ApiException)
- **B.4 Manejo de errores de red** — `ApiException` mejorado con status codes (401 sesión expirada, 403 sin permisos, 404 no existe, 500 error interno, 422 errores Laravel), helpers `isServerError`/`isAuthError`/`isNetworkError`. Error display mejorado en 10 pantallas (icono `cloud_off`, título descriptivo, mensaje ApiException, botón reintentar). Sin más `Text('Error: $e')` (verificado en la sesión de accesibilidad: quedaban 7, eliminados — ver Pendiente item 29).
- **CORS configurado** — `config/cors.php` publicado vía `artisan config:publish cors` con `allowed_origins: ['*']` para `api/*`. Permite requests desde Flutter web en navegador.
- **Botón refresh en HomeScreen cliente** — Icono 🔄 en AppBar que llama `loadRequests()`.
- **silentRefresh mejorado** — Ahora propaga errores 401/403 al estado (no los traga silenciosamente). Logs `debugPrint` en poll.
- **Fix build errors** — `register_screen.dart` (falta `)` en phone TextFormField), `service_provider.dart` (falta `import vehicle_model.dart`).
- Refresh automático JWT — interceptor en Dio detecta 401, llama /auth/refresh, reintenta request original
- Rate limiting — RateLimiter::for('api') 300 rpm + throttle:5,1 en auth routes (login, register) y throttle:3,1 en `forgot-password`
- Auto-crear Technician en register — DB transaction crea Technician cuando role=technician
- FCM push integrado — FCMService notifica al cliente al aceptar (notifyServiceRequestAssigned) y al cambiar estado (notifyServiceStatusChanged)
- ApiException — mapeo centralizado de errores Dio a mensajes en español (timeout, sin conexión, errores Laravel 422)
- Polling 5s en HomeScreen y TechnicianHomeScreen — Timer.periodic + WidgetsBindingObserver + SnackBar
- Migración Google Maps → OpenStreetMap — flutter_map + latlong2, sin API keys ni billing
- Tests frontend — service_request_model_test (4) + api_exception_test (8) + form_errors_test (3) + text_scaling_test (12) + widget_test (1) + accessibility_test (12) = 40 tests, **todos pasan** (verificado)
- CI GitHub Actions — backend.yml (phpunit) + frontend.yml (analyze + test)
- Directorios vacíos legacy eliminados de lib/ (models/, providers/, routes/, screens/, services/, themes/, widgets/)
- Endpoint /api/users para admin (GET lista, PUT /{id}/role)
- Endpoint /api/rates para admin (CRUD + cálculo) y pantalla AdminTariffsScreen
- .env.example con instrucciones de credenciales FCM/Wompi
- Google Maps API key removida de index.html (ya no se usa)
- `ServiceRequest` tipado en cards (dynamic → ServiceRequest)
- Botón refresh manual 🔄 en app bar del técnico

## Pendiente
1. ~~Arreglar HTTP 500 en auth no autenticado~~ ✅
2. ~~Reescribir AGENTS.md~~ ✅ (actualizado con correcciones: rate limit 300 rpm, GET /services requiere auth, tarifas documentadas, notas sobre Wompi/forgot-password)
3. ~~Asignación explícita del técnico~~ ✅
4. ~~Pantalla tracking sin recarga completa~~ ✅
5. Configurar google-services.json (Firebase Console)
6. Agregar credenciales reales al .env (WOMPI_PUBLIC_KEY, WOMPI_PRIVATE_KEY, FCM_SERVER_KEY)
7. Despliegue
8. ~~Refresh automático JWT~~ ✅
9. ~~Rate limiting~~ ✅
10. ~~Auto-crear Technician en register~~ ✅
11. ~~FCM push al aceptar/cambiar estado~~ ✅
12. ~~Migración a OpenStreetMap~~ ✅
13. ~~Tests frontend mínimos~~ ✅
14. ~~CI GitHub Actions~~ ✅
15. ~~**Features de admin pendientes** (mostradas con badge "Próximamente"):~~ ✅ Parcialmente completado — **Tarifas** implementado (ver sección "Tarifas implementadas" abajo). Quedan pendientes: Ciudades, Reportes, Configuración.
16. ~~**Fix self-degradation del último admin**~~ ✅ — `UserController::updateRole` ahora valida que el último admin no se degrade a sí mismo, permite ascender a `admin`, y registra todos los cambios en `Log::info('Role change')`. El frontend deshabilita el botón "Cambiar rol" en la fila del admin actual y muestra "Tu rol" en su lugar. **Status:** aplicado y verificado con 3 tests en curl + log de auditoría.
17. ~~**Tarifas implementado**~~ ✅ — CRUD completo de tarifas. Ver sección "Tarifas implementadas" abajo.
18. ~~**B.3 Validación de formularios**~~ ✅ — Mensajes específicos en español en Login, Register, MyVehicles, RequestService
19. ~~**B.4 Manejo de errores de red**~~ ✅ — ApiException mejorado, error display en 10 pantallas con iconos cloud_off + reintentar
20. ~~**CORS**~~ ✅ — config/cors.php publicado, permite requests desde Flutter web
21. ~~**Fix build errors**~~ ✅ — register_screen.dart y service_provider.dart compilan
22. ~~**Refresh manual en HomeScreen**~~ ✅ — Botón 🔄 en AppBar del cliente
23. ⏳ **`RateSeeder` no registrado en `DatabaseSeeder`** (solo Laravel; en Go `seed_rates` sí entra con `make seed`) — `php artisan migrate:fresh --seed` deja la tabla `rates` **vacía** (verificado: `DatabaseSeeder::run()` solo invoca `ServiceSeeder`). Mientras no se corrija, ejecutar `docker compose exec backend php artisan db:seed --class=RateSeeder`. Ver [`database/README.md`](database/README.md).
24. ✅ **Evidencias implementadas (Go)** — `POST /api/requests/{id}/evidences` (201; `file_path` `TEXT`, cuerpo **≤ 8 MB** con validación de data URL JPEG/PNG/WebP y magic bytes), UI de subida cámara/galería con compresión y galería antes/después en cliente y técnico. Laravel no tiene el endpoint (feature de Go).
25. ~~**2 tests frontend fallando**~~ ✅ — `test/api_exception_test.dart` quedó desactualizado tras reescribir los mensajes de `ApiException` en Sprint 10 (esperaba `'tiempo'` y `'500'`). Corregido: assert alineado al mensaje de timeout, test de rama genérica movido a **503** (500 tiene caso propio) y test nuevo para el mensaje específico de 500.
26. ~~**Accesibilidad P0**~~ ✅ — contraste (7/7 badges conformes, `inputBorder`, `textSecondary`), 15/15 `IconButton` con `tooltip`, 4 logos con `excludeFromSemantics`. Ver sección "Accesibilidad".
27. ~~**Accesibilidad P1 (localización + test)**~~ ✅ — `flutter_localizations` + `locale: es_CO` en `main.dart` (antes los textos internos de Material salían en inglés) y `test/accessibility_test.dart` con `meetsGuideline`. `intl` subido a `^0.19.0` porque es la versión que fija Flutter 3.24.
28. ~~**Accesibilidad P2 — paleta unificada**~~ ✅ — 149 reemplazos en 14 pantallas: los `Colors.grey`/`grey[600]`/`grey[300]`/`orange`/`amber`/`green`/`red`/`blue`/`purple`/`teal` hardcodeados pasan a tokens de `AppColors`. La lógica estado→color estaba **triplicada** (3 `_StatusChip`/`_buildStatusChip` + `_getStatusColor`) y las 3 versiones usaban texto blanco sobre colores de Material: los **8 estados fallaban** (1.63:1 a 3.68:1). Ahora las 4 delegan en `StatusBadge`. Los botones de acción del técnico pasan de `Colors.amber`/`teal`/`purple` (1.63-4.16:1) a `AppColors.warning`/`teal`/`purple` (4.92-7.06:1). Chips de rol de admin corregidos (4.04-4.19 → 4.63-8.79:1). No queda ningún color de Material salvo `Colors.white`/`Colors.black` sobre fondos de marca.
29. ~~**Errores de formulario que solo vivían en un `SnackBar`**~~ ✅ — `RequestServiceScreen` validaba vehículo, servicio y ubicación con 3 SnackBars que desaparecían a los 4 s y no quedaban asociados al control. Ahora hay errores **inline persistentes** junto a cada sección (`_FieldError` con `liveRegion`), se recogen **todos** los errores de una vez en lugar de uno por intento, la vista se desplaza al primero y cada error se limpia al corregir su campo. El fallo de creación (API) también pasó de SnackBar a mensaje persistente. Además se eliminaron los **7 `'Error: $e'` crudos** que quedaban (la doc los daba por resueltos en Sprint 10): ahora muestran `ApiException.message` con un texto de respaldo en español, y el tracking tiene estado de error con `cloud_off` + botón reintentar.
30. ~~**Accesibilidad — escalado de texto al 200% (WCAG 1.4.4)**~~ ✅ — nuevo `test/text_scaling_test.dart` (12 tests) que renderiza el sistema de diseño, Login, Register y `RequestServiceScreen` a **100%, 150% y 200%** y falla ante cualquier `RenderFlex overflowed`. Encontró 3 desbordes reales, corregidos: (a) `SectionHeader` con botón de acción — el título no tenía `Expanded` y no cabía en una línea; (b) Login y Register — el `Row` "¿No tiene cuenta? Regístrese" desbordaba 55px y 168px respectivamente, ahora es un `Wrap` que refluye. Bonus: esos dos enlaces pasaron de `GestureDetector` sobre un `Text` a `TextButton`, con semántica de botón y área táctil de 48 (antes eran texto sin rol de botón para el lector de pantalla).
31. ✅ **Botones Llamar/Mensaje/SMS/WhatsApp** — resueltos con `ContactService` + `ContactActions` (tracking, detalle cliente y detalle técnico): abren marcador/SMS/WhatsApp, fallback copiable en web y `tooltip` "Sin teléfono disponible" si falta el número.
32. ✅ **Notificaciones web (P4 fase 1)** — `BrowserNotification` (condicional web/nativo) muestra avisos del **navegador** (Notification API) cuando cambia el estado de una solicitud (cliente) o entra una solicitud nueva (técnico), además del SnackBar. Funciona con la pestaña abierta/en segundo plano y **sin credenciales**. El push real con la app cerrada es la **fase 2 (FCM)**, pendiente de `google-services.json`/config web de Firebase.
33. ✅ **P3 — peso del frontend** — release compilado con `--web-renderer html`: elimina la descarga de CanvasKit (~1,5 MB) y deja `main.dart.js` en ~3,2 MB sin referencias a canvaskit (verificado: bootstrap `"html"`). Build comando en "Comandos útiles".
34. ⏳ **Paquete legal** — páginas `/legal/*`, enlaces en Login/Register y banner de cookies implementados (ver "Paquete legal"). Falta reemplazar los placeholders de la empresa y la revisión jurídica antes de publicar.
35. ⏳ **Modo oscuro (P5)** — no implementado; la paleta y la barra inferior son solo claras. La imagen de diseño mostraba variante oscura: requiere tokens oscuros + `darkTheme`/`ThemeMode` y revisar contrastes (ver "Paleta de color").
36. ⏳ **Preservación de estado entre pestañas** — la barra inferior usa rutas planas (`context.go`): al cambiar de pestaña la pantalla se reconstruye (scroll y polling se reinician). `StatefulShellRoute.indexedStack` lo resolvería si se necesita.
37. ⏳ **Polling en pestañas de solicitudes** — `ServiceRequestsScreen`, `TechnicianAvailableScreen` y `TechnicianMyRequestsScreen` comparten `serviceRequestsProvider` (pull-to-refresh + botón ↻), sin `Timer.periodic` propio como Inicio/Técnico.
39. ✅ **Backend del rediseño (F6)** — perfil editable (`PUT /auth/me`), vehículos con **cilindraje + tipo de llanta** (`vehicles.engine_cc`, `vehicles.tire_type`, `users.primary_vehicle_id`) y **Moto SOS** (`emergency_contacts` + `sos_alerts`, endpoints `/api/sos*` y `/api/emergency-contacts`). Ver sección "Rediseño Stitch (F0–F6 aplicado)".
38. ⏳ **Deep links en carga en frío (pre-existente)** — al recargar/abrir directamente una ruta protegida (p. ej. `/#/requests`, `/#/admin/users`), `authState` aún no está restaurada cuando el router redirige a `/login` y, al recuperar la sesión, aterriza en `/` (home). Las pestañas y la navegación dentro de la app sí actualizan la URL (`/#/requests`, `/#/profile`, …). Resolverlo exige no redirigir mientras `authState.isLoading` o desacoplar el router de `authState`.

## Estado del admin home

**Archivo:** `frontend/lib/presentation/screens/admin/admin_home_screen.dart`

**Funcional** (navega a rutas reales):
- **Usuarios** → `/admin/users` → `AdminUsersScreen`
- **Servicios** → `/admin/services` → `AdminServicesScreen`
- **Tarifas** → `/admin/tariffs` → `AdminTariffsScreen` ✅ implementado (ver sección "Tarifas implementadas" abajo)

**Pendiente** (muestra badge "Próximamente" + `SnackBar`):
- **Ciudades** — mismo patrón
- **Reportes** — mismo patrón
- **Configuración** — mismo patrón

**Detalles técnicos del badge:**
- Implementado en `_AdminCard` con un `Stack` que superpone un `Container` con fondo `AppColors.warningLight` y texto `AppColors.warning` bold tamaño 12 (par accesible: 4.63:1). Antes era blanco sobre `Colors.amber.shade700` (2.2:1) a 9px
- Posición: esquina superior derecha del ícono (`Positioned(right: -8, top: -4)`)
- Solo aparece si `badge != null` (parámetro opcional)

**Función helper `_showComingSoon(context, feature)`:**
```dart
void _showComingSoon(BuildContext context, String feature) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('$feature: funcionalidad en desarrollo'),
      backgroundColor: AppColors.warning, // blanco encima: 4.92:1
      duration: const Duration(seconds: 3),
    ),
  );
}
```

**Para implementar estas features**, se necesita:
- Crear modelo backend (e.g., `Rate`, `City`, `Setting`) con migración
- Crear controller API con rutas registradas en `routes/api.php` bajo middleware `role:admin`
- Crear pantalla Flutter (e.g., `admin_tariffs_screen.dart`)
- Registrar ruta en `router_provider.dart`
- Quitar el badge y poner navegación real en la tarjeta del admin home

## Tarifas implementadas ✅

**Backend** (`backend/app/Models/Rate.php`, `backend/app/Http/Controllers/Api/RateController.php`, `backend/app/Http/Resources/RateResource.php`, `backend/app/Http/Requests/StoreRateRequest.php`, `backend/app/Services/RateCalculator.php`, migración `2024_01_01_000012_create_rates_table.php`, seeder `RateSeeder.php`):

- Modelo `Rate` con campos: `service_id`, `base_price`, `per_km_price`, `per_hour_price`, `night_surcharge_pct`, `weekend_surcharge_pct`, `active`, `effective_from`
- Relación `belongsTo` con `Service`
- `RateCalculator` service con método `calculate()` que aplica recargos nocturnos y de fin de semana
- `RateController` con CRUD completo + endpoint `POST /rates/calculate` para cálculo de precios
- `RateResource` para serialización JSON
- `StoreRateRequest` con validación completa (incluye mensajes en español)
- 7 tarifas definidas en `RateSeeder` (batería, pinchazo, diagnóstico, mecánica ligera, mantenimiento, paso de corriente, grúa)
  - ⚠️ **`RateSeeder` no lo invoca `DatabaseSeeder`**: tras `migrate:fresh --seed` la tabla `rates` queda vacía. Ejecutar `docker compose exec backend php artisan db:seed --class=RateSeeder`

**Frontend** (`frontend/lib/data/models/rate_model.dart`, `frontend/lib/data/repositories/rate_repository.dart`, `frontend/lib/presentation/providers/rate_provider.dart`, `frontend/lib/presentation/screens/admin/admin_tariffs_screen.dart`):

- `Rate` model con `fromJson`
- `RateRepository` con métodos CRUD + `calculateRate()`
- Provider Riverpod: `rateRepositoryProvider`, `ratesProvider`
- `AdminTariffsScreen` con lista agrupada por servicio, FAB para crear, bottom sheet formulario (dropdown servicio, campos numéricos, switches), acciones editar/eliminar con confirmación
- Integrado en `router_provider.dart`: ruta `/admin/tariffs` → `AdminTariffsScreen`

**Admin Home actualizado** (`frontend/lib/presentation/screens/admin/admin_home_screen.dart`):
- Tarjeta "Tarifas" ya no muestra badge "Próximamente"
- `onTap: () => context.push('/admin/tariffs')` navega a la pantalla real

## Bug crítico pre-existente: self-degradation del último admin

**Síntoma:** Un admin puede cambiar su propio rol a `service_center` (o cualquier otro) desde `/admin/users`, perdiendo acceso al panel admin. La API `PUT /api/users/{user}/role` no valida que el último admin no se degrade a sí mismo.

**Estado:** ✅ **Fix aplicado** (item 16 en Pendiente).

**Cambios aplicados:**
- **Backend** `backend/app/Http/Controllers/Api/UserController.php`:
  - `validate(['role' => ...])` ahora incluye `'admin'` (antes no se podía ascender)
  - Validación: si el admin actual se está degradando a sí mismo (`$isSelfUpdate && $isRemovingAdmin`) y es el último admin, retorna 403 con mensaje claro
  - `Log::info('Role change', [...])` registra todos los cambios con `changed_by`, `changed_user`, `old_role`, `new_role` para auditoría
- **Frontend** `frontend/lib/presentation/screens/admin/admin_users_screen.dart`:
  - `final currentUser = ref.watch(authStateProvider).user;` en `build()`
  - Botón "Cambiar rol" deshabilitado cuando `user['id'] == currentUser?.id`, muestra "Tu rol" en su lugar
- **AGENTS.md** actualizado con tests de validación

**Verificación con curl (3 tests pasan):**

| Test | Escenario | Resultado esperado | Resultado real |
|------|-----------|--------------------|-----------------|
| 1 | Último admin intenta degradarse | 403 con mensaje de error | ✅ 403 "No puedes degradar al último administrador..." |
| 2 | Admin asciende a otro user a admin | 200 con mensaje de éxito | ✅ 200 carlos ahora es admin |
| 3 | Con 2 admins, admin se degrada | 200 (permitido porque hay otro admin) | ✅ 200, sistema sigue teniendo admin (carlos) |
| 4 | Log de auditoría | Linea INFO en laravel.log | ✅ "Role change {"changed_by":1,"changed_user":2,...}" |

**Workaround operacional de respaldo** (si en producción falla el fix por alguna razón):
```bash
# Método 1: Tinker
docker compose exec backend php artisan tinker --execute="\App\Models\User::where('email', 'admin@roadassist.co')->first()->update(['role' => 'admin']);"

# Método 2: SQL directo
docker compose exec -T postgres psql -U postgres -d roadassist -c "UPDATE users SET role = 'admin' WHERE email = 'admin@roadassist.co';"
```

Después de ejecutar, **cerrar sesión y volver a iniciar sesión** en el frontend para regenerar el JWT.

## Bugs conocidos y soluciones
| Síntoma | Causa | Solución |
|---------|-------|----------|
| HTTP 500 en endpoints sin token | `auth` middleware redirige a ruta "login" inexistente | `$middleware->redirectGuestsTo(fn() => null)` en bootstrap/app.php |
| Spinner en cada cambio de estado | `loadRequests()` siempre pasa por AsyncValue.loading | Usar `silentRefresh()` o `updateStatus()` |
| Datos obsoletos mostrados | Browser cachea GETs de API | Headers `Cache-Control: no-cache` en Dio |
| Técnicos no se liberan | `releaseTechnician()` no se llama al finalizar | Llamar en ServiceRequestController.update() cuando status=finished |
| technician.id es null en frontend | `me()` no carga relación technician | Añadir `$user->load('technician')` en AuthController@me |
| Técnico asignado sin aceptar | `store()` llama `assignNearestTechnician()` automáticamente | Eliminar auto-asignación, técnico acepta vía `POST /requests/{id}/accept` |
| Pantalla tracking se recarga cada 5s | `silentRefresh()` trae TODAS las requests + watch completo del provider | Usar `select()` + `refreshRequest(id)` que trae solo 1 request por ID |
| JWT expira y desloguea silenciosamente | Sin refresh automático | Interceptor Dio en api_client.dart detecta 401 → /auth/refresh |
| 422 al re-aceptar solicitud ya aceptada | Técnico intenta aceptar solicitud en estado != pending | Comportamiento correcto; el botón debe ocultarse tras aceptar |
| Cache stale tras cambiar dependencias | .dart_tool/flutter_build/ cachea imports viejos | `flutter clean && flutter pub get` antes de run |
| Google Maps API key no funciona | Proyecto sin billing habilitado en Google Cloud | Migrado a OpenStreetMap (flutter_map), sin API keys |
| Admin se degrada a sí mismo accidentalmente | Ver sección "Bug crítico pre-existente: self-degradation" arriba | ✅ **Resuelto** (item 16 en Pendiente) |
| Rate limit documentado como 60 rpm | Código actual define 300 rpm | `AGENTS.md` actualizado a 300 rpm |
| GET /services parece público | Grupo de rutas está bajo `auth:api` | `AGENTS.md` actualizado: requiere auth |
| flutter.js.map 404 en DevTools | Source maps no generados en modo dev | Warning cosmético, no afecta funcionalidad |
| Formularios sin validación descriptiva | Validators genéricos como "Requerido" | ✅ **Resuelto** — mensajes específicos en español en Login, Register, Vehículos, Solicitud |
| Error de red crudo `'Error: \$e'` | `when(error:)` mostraba el error sin formato | ✅ **Resuelto** — 10 pantallas con icono `cloud_off`, título, mensaje ApiException, botón reintentar. En la sesión de accesibilidad aparecieron **7 restantes** (Sprint 10 lo dio por completo sin estarlo): eliminados en el item 29 |
| Validación visible solo en un SnackBar | El error desaparecía y no quedaba junto al campo | ✅ **Resuelto** — `_FieldError` inline persistente + `liveRegion` + scroll al primero (item 29) |
| CORS bloqueado en navegador | `config/cors.php` no publicado en Laravel 12 | ✅ **Resuelto** — publicado vía `artisan config:publish cors` con `allowed_origins: ['*']` |
| silentRefresh traga errores 401 | Catch silencioso sin actualizar estado | ✅ **Resuelto** — ahora propaga auth errors al estado para que la UI reaccione |
| Sin refresh manual en HomeScreen cliente | Solo dependía del polling automático | ✅ **Resuelto** — icono 🔄 en AppBar |
| RegisterScreen no compila | Falta `)` después del validator del teléfono | ✅ **Resuelto** — `}),` → `},),` |
| service_provider.dart no compila | Falta `import vehicle_model.dart` | ✅ **Resuelto** — import agregado |
| 2 tests de `api_exception_test.dart` fallan | Aserciones esperan mensajes previos al Sprint 10 (`'tiempo'`, `'500'`) | ✅ **Resuelto** — aserciones alineadas al mensaje real + cobertura del caso 500 (item 25) |
| `rates` vacía tras `migrate:fresh --seed` | `DatabaseSeeder` no invoca `RateSeeder` | ⏳ **Pendiente** — `php artisan db:seed --class=RateSeeder` (ver Pendiente item 23) |
| Chips de estado con texto blanco ilegible | Mapeo estado→color triplicado con colores de Material | ✅ **Resuelto** — los 4 usos delegan en `StatusBadge` (item 28) |
| Colores "grises" de texto con contraste al límite | `Colors.grey[600]` (#757575) da 4.41:1 sobre `surface` | ✅ **Resuelto** — token `AppColors.textSecondary` (#4B5563, 6.87:1 sobre surface) |
| Contenido cortado al subir el tamaño de letra del sistema | `Row` con texto sin `Expanded`/`Flexible` | ✅ **Resuelto** — cubierto por `text_scaling_test.dart` al 100/150/200% (item 30) |
| ✅ ~~Backend no arranca: `Exited (255)` y `Failed opening required '/var/www/html/vendor/autoload.php'`~~ | El Dockerfile instala Composer pero **no** ejecutaba `composer install`; `.gitignore` excluye `/vendor` y `.env`; y el compose monta `./backend` sobre `/var/www/html`, ocultando el `vendor/` de la imagen | **Resuelto:** `backend/docker-entrypoint.sh` instala `vendor/`, copia `.env` y genera `APP_KEY`/`JWT_SECRET` si faltan (idempotente), y corrige el propietario de `vendor/` para que no quede en root. Verificado en un clon limpio: `docker compose up -d` arranca solo |
| ✅ ~~**`phpunit` deja la BD de desarrollo vacía**~~ | `phpunit.xml` usaba `<env force="true">` para `DB_DATABASE`, pero Laravel resuelve `$_SERVER` antes que `$_ENV`, y el compose exporta `DB_*` al entorno real → `RefreshDatabase` migraba **Postgres de desarrollo** | **Resuelto en 3 capas:** `<server force="true">` en `phpunit.xml` (escribe `$_SERVER`), guarda en `tests/TestCase.php` que aborta si la BD es `roadassist` (y lo hace **antes** de `parent::setUp()`, donde ocurre la migración), y `docker/postgres-init` que crea `roadassist_test`. Verificado: 3 usuarios antes y después de la suite |
| ✅ ~~Tests `*_unauthenticated_*` esperan 401 y reciben 200~~ (y otros 13 fallos) | El `setUp()` de las 6 clases de Feature hacía `auth('api')->login($user)` para obtener un token, y eso **cachea el usuario en el guard**: `JWTGuard::user()` lo devuelve sin parsear el header `Authorization`, así que todas las peticiones del test iban como ese usuario | **Resuelto** — helper `Tests\TestCase::tokenFor()` con `JWTAuth::fromUser()` (firma el payload sin tocar la guard). Nunca usar `auth('api')->login()` en tests. Verificado en vivo que la API sí devolvía 403: nunca hubo agujero de autorización |
| ✅ ~~`GET /api/technicians/nearby` devuelve 500~~ | `having('distance', ...)` sin `GROUP BY`: PostgreSQL no permite referenciar un alias del `SELECT` en `HAVING` (`column "distance" does not exist`). SQLite lo toleraba y lo ocultaba. Además `selectRaw()` **sustituye** el `select *` por defecto, así que devolvía atributos `null` | **Resuelto** — `select('technicians.*')` + `whereRaw("{$distance} <= ?")` con la expresión Haversine reutilizada. La "búsqueda de técnicos cercanos" estaba caída en producción |
| ✅ ~~`GET /api/auth/me` revienta con *Call to a member function load() on null*~~ | Usaba `JWTAuth::user()`, que delega en un adaptador que **cachea una instancia de guard** al construirse (el guard por defecto, `web`). En una petición normal funciona porque `auth:api` ya llamó a `shouldUse('api')`; si algo resuelve el facade antes, devuelve `null` | **Resuelto** — usar `auth('api')->user()`, que no depende del orden de resolución |
| ✅ ~~Login desde el frontend falla con 401 y credenciales correctas~~ | El email se buscaba **tal cual** (sensible a mayúsculas en Postgres) y el campo de email del login no desactivaba la autocapitalización del teclado: `Cjsatlas@hotmail.com` no encontraba a `cjsatlas@hotmail.com`. Se diagnostica por el tiempo: sin bcrypt (~1 ms) el usuario no se encontró; con bcrypt (~500 ms) se encontró pero la contraseña no coincide | **Resuelto** — el backend normaliza con `mb_strtolower(trim(...))` en `login` **y** en `register` (así lo guardado y lo buscado coinciden), y los campos de email de Login/Register llevan `textCapitalization: none`, `autocorrect: false` y `.toLowerCase()` al enviar. Los intentos fallidos se registran con `Log::warning('Intento de login fallido', ['email', 'ip'])` (nunca la contraseña) |

## CI/CD
- `.github/workflows/backend.yml` — PHP 8.4 + PostgreSQL + phpunit en cada PR/push a `backend/**`
- `.github/workflows/backend-go.yml` — Go 1.27 + PostGIS 16 + `gofmt`/`go vet`/`go build`/`go test -race` en cada PR/push a `backend-go/**`
- `.github/workflows/frontend.yml` — Flutter analyze + test en cada PR/push a `frontend/**`
- Bloquea merge si fallan los checks
- ✅ **Frontend (`frontend.yml`) en verde:** `flutter test` pasa (**79 tests, exit 0**). `flutter analyze` reporta **1 info** (`await_only_futures` en `notification_service.dart:94`, código Firebase no testeable aquí) y 0 warnings/errors — el workflow usa `flutter analyze --no-fatal-infos` porque `flutter analyze` a secas **sale con código 1** si hay infos.
- ✅ **Backend (`backend.yml`) en verde:** `./vendor/bin/phpunit` pasa (**58 tests, 156 aserciones, exit 0**). El workflow crea `roadassist_test` antes de correr la suite (ver "Comandos → Tests").
  - **Regla de oro al escribir tests:** para obtener un token usa `$this->tokenFor($user)` (definido en `tests/TestCase.php`). **Nunca `auth('api')->login($user)`**: cachea el usuario en el guard y todas las peticiones posteriores del test van como ese usuario, aunque no lleven token o lleven el de otro rol.

## Branding y Mobile-First (Lighthouse 13)

### Assets de marca (PNGs originales en `RoadassistAssets/`)
- `logo_principal.png` (688x226) — Login hero
- `icon_color.png` (298x357) — Register header
- `icon_white.png` (150x154) — HomeScreen gradiente azul
- `icon_black.png` (153x148) — TechnicianHome AppBar
- `logo_tipografia.png` (339x58) — backup
- `logo_full_mix.png` (300x357) — backup
- `logo_full_gray.png` (298x357) — backup
- Copiados a `frontend/assets/images/` y `frontend/web/favicon.png` + `web/icons/Icon-192/512.png` (maskable)

### Mobile-first PWA
- `web/manifest.json` con `name="RoadAssist Colombia"`, `short_name="RoadAssist"`, `theme_color=#085FFF`, `background_color=#085FFF`, iconos 192/512
- `web/index.html` con `lang="es"`, `viewport` user-scalable=yes, `theme-color=#085FFF`, og:title/description/image/type, preload de `main.dart.js` + `flutter_bootstrap.js` + `logo_principal.png`. **Sin registro de service worker** (ver abajo).
- `web/llms.txt` para AI agents
- `web/robots.txt` con `User-agent: *` + `Allow: /`
- ~~`web/service-worker.js` cachea assets en runtime (2da carga rápida)~~ **Eliminado** — causaba errores CORS con `fonts.gstatic.com` (TypeError: NetworkError). Flutter web no se beneficia del SW y los assets críticos (`main.dart.js`, logos) son pequeños. PWA score baja de 100 a ~80 pero sin errores en consola.

### Backend compression
- `app/Http/Middleware/CompressResponse.php` — comprime JSON/text con gzip/deflate/br basado en `Accept-Encoding`. Reduce 88% del peso (10KB → 1.2KB en responses típicos).
- Registrado en `bootstrap/app.php` con `$middleware->append(CompressResponse::class)`.

### Color de marca (paleta #10 Minimalista Urbano adaptada)
- `AppColors.primary` = `#085FFF` (azul brillante, 10 % acento; 5.13:1 con blanco)
- `AppColors.surface` = `#F3F4F6` (60 %), `textPrimary` = `#111827`, `textSecondary` = `#4B5563` (30 % tinta)
- `AppColors.brandAccent` = `#6C4CE0` (FAB de la barra inferior; 5.60:1 con blanco)
- `heroGradient` = `#0B3D91 → #085FFF` (se conserva en el Home del cliente)
- `theme-color` y `background_color` del manifest usan `#085FFF` (pendiente alinear `theme_color` con `#F3F4F6` si se quiere barra de navegador clara)
- Detalle y evaluación de las 10 paletas: ver "Paleta de color (decisión)" y `docs/mockups/paleta_recomendada.png`

### Accesibilidad (reglas del proyecto)
Objetivo: **WCAG 2.2 nivel AA** (referente NTC 5854 en Colombia). Estado tras P0 + P1 + P2 (paleta):

- **Paleta única:** todo color sale de `AppColors`. **No usar `Colors.*` de Material** (excepto `Colors.white`/`Colors.black` sobre fondos de marca o blancos). El material de Material (`Colors.orange`, `Colors.amber`, `Colors.blue`, `Colors.grey`, `Colors.green[600]`, `Colors.grey[600]`…) falla el umbral como texto: 1.63:1 a 4.41:1.
- **Contraste:** los acentos se usan como texto/icono sobre fondos claros, así que deben cumplir 4.5:1 (texto normal) o 3:1 (texto grande ≥18.66px bold, e iconos por 1.4.11). Cada token lleva su ratio medido en el comentario. Cambiar un color sin recalcular el ratio es una regresión.
- **Pares fondo/texto:** para fondos claros usar los tokens `*Light` con su acento oscuro (`warningLight`+`warning`, `successLight`+`successDark`, `dangerLight`+`danger`, `primaryLight`+`navy`, `purpleLight`+`purple`, `tealLight`+`teal`). Nunca `color.withOpacity(0.15)` con el propio color como texto.
- **Bordes de input:** usan `AppColors.inputBorder` (#8A8A8A, 3.45:1), no `divider` (#EEEEEE, 1.16:1) — el borde es la única forma de percibir el campo.
- **Nombres accesibles:** los 15 `IconButton` tienen `tooltip`, que es lo que alimenta el nombre semántico. Todo botón nuevo con solo icono **debe** llevar `tooltip:` o `Semantics(label:)`.
- **Área táctil:** mínimo 48×48. No usar `minimumSize: Size(0,0)` ni `MaterialTapTargetSize.shrinkWrap` en botones con texto (rompía 2.5.8 en `SectionHeader`).
- **Imágenes:** los logos de marca son decorativos (el texto adyacente ya informa) y llevan `excludeFromSemantics: true`, para no crear nodos "imagen" sin etiqueta.
- **Badges de estado:** usar siempre `StatusBadge` — es la **fuente única** del mapeo estado→color. No duplicar el `switch` en pantallas (estaba triplicado y las 3 copias usaban colores inaccesibles).
- **Idioma:** `MaterialApp.router` fija `locale: es_CO` + `localizationsDelegates` (`flutter_localizations`). Sin eso Material usa `DefaultMaterialLocalizations` y los textos internos (toolbar de copiar/pegar, diálogos, anuncios de `Semantics`) salen en **inglés**. Ojo: `flutter_localizations` de Flutter 3.24 fija `intl: 0.19.0`, de ahí el pin `^0.19.0`.
- **Errores de formulario:** nunca como único canal un `SnackBar`. Los errores de validación van **junto al control que falla**, persistentes y en un `Semantics(liveRegion: true)` para que se anuncien (patrón `_FieldError` de `RequestServiceScreen`, o `validator:` → `errorText` en `TextFormField`). Recoger **todos** los errores de una vez, no uno por intento, y desplazar la vista al primero con `Scrollable.ensureVisible`. El SnackBar se reserva para confirmaciones transitorias y acciones puntuales.
- **Escalado de texto (1.4.4):** nada de `Row` con texto sin `Flexible`/`Expanded` (desborda al 200%), y para pares de textos que deben refluir usar `Wrap`. Evitar `SizedBox(height:)` fijos envolviendo texto; preferir `ConstrainedBox(minHeight:)` o padding.
- **Enlaces y acciones:** un `GestureDetector` sobre un `Text` **no** es un botón para el lector de pantalla ni tiene área táctil. Usar `TextButton`/`TextButton.icon`.
- **Tests:** `test/accessibility_test.dart` (12 tests) cubre **ratios WCAG de la paleta como números puros**, contraste renderizado, nombres, área táctil y localización, con `textContrastGuideline`, `labeledTapTargetGuideline` y `androidTapTargetGuideline`. Incluye un **control negativo** que verifica que la guía sí detecta un `IconButton` sin nombre. `test/form_errors_test.dart` (3 tests) fija el patrón de errores inline y `test/text_scaling_test.dart` (12 tests) renderiza a 100/150/200% y falla ante `RenderFlex overflowed`. **Cualquier cambio de color, de widget reutilizable, de manejo de errores o de layout debe pasar estos archivos.**

⚠️ **Flutter Web:** la app se pinta en canvas y el árbol de semántica **no se construye por defecto** (se activa con interacción del usuario o `WidgetsBinding.instance.ensureSemantics()`). Por eso los 100 de "Accessibility tree" y el DOM de 16 elementos de Lighthouse **no validan la accesibilidad de la app**: no había nada que auditar. La verificación real es TalkBack/VoiceOver en nativo y las `meetsGuideline` de `flutter_test`.

> ℹ️ `flutter analyze` **sale con código 1 si hay infos**; el workflow usa `--no-fatal-infos`. Para que ese check siga siendo significativo, mantener el árbol sin infos.

**Botones de contacto:** resueltos — `ContactActions` (llamar/SMS/WhatsApp) en tracking y detalles, con fallback copiable en web y `tooltip` "Sin teléfono disponible" cuando falta el número.

### Score final de Lighthouse (Lighthouse 13, mobile throttling)
- **Performance: 25** (medido con CanvasKit; desde P3 se compila con `--web-renderer html`, que **elimina la descarga de `canvaskit.wasm` (~1,5 MB)** y deja `main.dart.js` en ~3,2 MB, sin referencias a canvaskit. Verificado que el bootstrap lleva `"html"`). Workaround futuro: nginx + brotli + `Cache-Control: max-age=31536000` para los assets.
- **Accessibility: 92** — Limitado por `flt-viewport` (Flutter SDK inyecta `user-scalable=no`).
- **Best Practices: 81** — Limitado por ausencia de CSP/HSTS/COOP (requiere nginx).
- **SEO: 100** ✅
- **Agentic Browsing: 100** ✅
- **Accessibility tree (PWA): 100** ✅
- DOM size: 16 elementos (excelente)
- CLS: 0
- Service worker: **no registrado** (`index.html` no registra ni desregistra ninguno). El score de PWA de Lighthouse que dependía del SW ya no aplica.

## Comandos útiles
```bash
# Frontend
cd frontend
flutter clean && flutter pub get  # tras cambiar dependencias
# OJO: sin --web-renderer html, el release usa CanvasKit (~1,5 MB extra en 1ª carga)
flutter run -d web-server --release --web-renderer html --web-hostname=0.0.0.0 --web-port=8080
# Build estático para servir con serve_web.py (no-store, sin caché):
flutter build web --release --web-renderer html
flutter analyze
flutter test

# Backend Go
cd backend-go
export PATH=$HOME/.go-go1.27.2/bin:$PATH
docker compose up -d --build backend-go
make migrate && make seed
TEST_DATABASE_URL="host=127.0.0.1 user=postgres password=postgres dbname=roadassist_go_test port=5432 sslmode=disable" go test ./... -race
go vet ./... && gofmt -l .
cd ..

# Backend Laravel (via Docker)
docker compose up -d          # el entrypoint instala vendor/, .env y claves si faltan
docker compose exec backend php artisan config:clear
docker compose exec backend php artisan config:publish cors  # si CORS no funciona en web
docker compose exec backend php artisan migrate:fresh --seed
docker compose exec backend php artisan db:seed --class=RateSeeder  # DatabaseSeeder no lo invoca
docker compose exec backend ./vendor/bin/phpunit   # usa `roadassist_test`; ver aviso en "Comandos → Tests"

# Tests frontend
cd frontend
flutter test                          # todos
flutter test test/api_exception_test.dart   # uno específico
```