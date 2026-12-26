# Documentación de API — RoadAssist Colombia

> Documentación generada a partir del código fuente en `backend/` (Laravel) y verificada
> contra `backend-go/` (Go). **Ambos backends implementan este mismo contrato JSON.**
> **Go es el backend principal (`:8001`) desde la fase 8**; Laravel sigue en
> `:8000` como fallback/rollback (misma BD, sin tráfico)
> de la migración. Ver [`backend-go/README.md`](backend-go/README.md).

---

## 1. Resumen de la API

API REST construida con **Laravel 12**, prefijo `/api`, formato JSON, sobre PostgreSQL. Autenticación mediante **JWT** (`tymon/jwt-auth`).

- **Base URL:** `http://localhost:8001/api` (Go, principal) · `http://localhost:8000/api` (Laravel, rollback)
- **Host de desarrollo (Docker):** `http://localhost:8001` (Go) / `http://localhost:8000` (Laravel)
- **Frontend:** apunta a `:8001` por defecto; override con `--dart-define=API_BASE_URL=...`
- **Health check:** `GET /up` (ambos); `GET /api/health` (solo Go)
- **Compresión:** middleware `CompressResponse` comprime respuestas JSON/texto según `Accept-Encoding` (gzip/deflate/br)
- **Rate limiting:** límite global `api` = **300 peticiones/minuto** por `user_id` o IP (`bootstrap/app.php`)
  - `POST /auth/login` y `POST /auth/register`: 5/min
  - `POST /auth/forgot-password`: 3/min
- **Roles:** `client`, `technician`, `service_center`, `admin`
- **Estados de solicitud (ServiceRequest):** `pending` → `assigned` → `on_way` → `on_site` → `in_progress` → `finished` / `cancelled`

### Diagrama de flujo de una solicitud

```mermaid
stateDiagram-v2
    [*] --> pending : Cliente crea solicitud\nPOST /api/requests
    pending --> assigned : Técnico acepta\nPOST /api/requests/{id}/accept
    assigned --> on_way : Técnico inicia camino\nPUT /api/requests/{id}
    on_way --> on_site : Técnico llega\nPUT /api/requests/{id}
    on_site --> in_progress : Técnico inicia trabajo\nPUT /api/requests/{id}
    in_progress --> finished : Técnico finaliza\nPUT /api/requests/{id}
    pending --> cancelled : Cliente cancela\nPUT /api/requests/{id}
    assigned --> cancelled : Cliente cancela\nPUT /api/requests/{id}

    finished --> [*] : Sistema libera técnico\nreleaseTechnician()
    cancelled --> [*]

    note right of assigned
        FCM: "Solicitud asignada"
    end note

    note right of on_way
        FCM: "Técnico en camino"
    end note

    note right of on_site
        FCM: "Técnico en sitio"
    end note

    note right of in_progress
        FCM: "Servicio en proceso"
    end note

    note right of finished
        FCM: "Servicio finalizado"
    end note
```

### Diagrama de flujo de pago

```mermaid
sequenceDiagram
    participant Cliente
    participant Frontend
    participant Backend
    participant Wompi

    Cliente->>Frontend: Toca "Proceder al pago"
    Frontend->>Backend: POST /api/payments
    Backend->>Wompi: createPayment()
    Wompi-->>Backend: payment_link + reference
    Backend-->>Frontend: payment_link
    Frontend->>Wompi: url_launcher (external)
    Cliente->>Wompi: Completa pago
    Wompi->>Backend: POST /api/payments/callback
    Backend->>Backend: Actualiza status: pending/completed/failed/refunded
    Backend-->>Wompi: 200 OK
```

---

## 2. Autenticación

- Esquema: **Bearer JWT**
- Header obligatorio en endpoints autenticados:
  ```
  Authorization: Bearer <token>
  ```
- El token se obtiene en `POST /api/auth/login` o `POST /api/auth/register`
- El claim personalizado del JWT incluye `role` (`User::getJWTCustomClaims()`)
- `expires_in` de login/refresh = `config('jwt.ttl') * 60` segundos. El valor exacto depende de la configuración del paquete; **no especificado en la fuente** (default Tymon JWTAuth = 60 minutos)
- Rutas sin token responden `401` con `{"message": "Unauthenticated."}`
- Middleware de roles: `role:admin` (`CheckRole`), retorna `403 {"error":"Unauthorized"}` si el rol no coincide

---

## 3. Endpoints

### 3.1 Autenticación — `/api/auth`

| Método | Ruta | Auth | Throttle | Descripción |
|---|---|---|---|---|
| POST | `/auth/register` | No | 5,1 | Registro. Si `role=technician`, crea registro `Technician` en transacción. |
| POST | `/auth/login` | No | 5,1 | Login, retorna JWT. |
| POST | `/auth/forgot-password` | No | 3,1 | Valida email existente; retorna mensaje. |
| POST | `/auth/logout` | Sí | api | Invalida el token actual. |
| POST | `/auth/refresh` | Sí | api | Refresca el token. |
| GET | `/auth/me` | Sí | api | Retorna el usuario autenticado con relación `technician` cargada. |
| PUT/PATCH | `/auth/me` | Sí | api | **F6 (Go)**: edita `name`, `phone`, `primary_vehicle_id` y (opcional) `password` + `current_password`. Devuelve `{message, user}`. `primary_vehicle_id: 0` limpia la moto principal. `current_password` incorrecto → 422. El email no se edita aquí. |

### 3.2 Vehículos — `/api/vehicles` (auth requerida)

`apiResource` → índice/show/store/update/destroy. Cada vehículo se asocia al `auth()->id()` y se verifica propiedad en show/update/destroy (403 si no pertenece).

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/vehicles` | Lista los vehículos del usuario autenticado. |
| POST | `/vehicles` | Crea un vehículo del usuario. |
| GET | `/vehicles/{vehicle}` | Detalle (verifica propiedad). |
| PUT/PATCH | `/vehicles/{vehicle}` | Actualiza (verifica propiedad). |
| DELETE | `/vehicles/{vehicle}` | Elimina (verifica propiedad). |

> **F6 — datos de la moto (Go):** `POST`/`PUT`/`PATCH` aceptan además `engine_cc`
> (entero, 49–8000; en update `0` lo limpia) y `tire_type`
> (`neumatico | sellomatic | tubeless | camara`). Ambos son **opcionales** (los datos
> previos devuelven `null`) y solo los implementa el backend Go; `/api/vehicles` es
> una ruta existente en Laravel, que no reconoce estas claves (rollback = 422 de
> campo desconocido si el frontend las envía).
>
> **Convención de respuestas (verificada):** las operaciones de escritura devuelven
> **200/201 con cuerpo JSON** `{"message": "...", "<recurso>": {...}}`, **no 204**. Es decir,
> `DELETE /vehicles/{id}` → `200 {"message":"Vehicle deleted successfully"}`. Los recursos
> nombrados son `vehicle`, `service`, `request`, `rate`… (no `data`); las **colecciones**
> (`GET`) sí usan `data`. El frontend lee estas claves (`response.data['request']`, etc.).
> Si añades un endpoint, mantén el patrón.

> **Autenticación:** `register`, `login` y `refresh` devuelven todos
> `{"token", "token_type": "bearer", "expires_in"}`. `register` incluye además `message` y
> `user`. No existe `access_token`; el frontend lee `response.data['token']`.
>
> El **email no distingue mayúsculas**: `login` y `register` lo normalizan con
> `mb_strtolower(trim(...))` antes de usarlo. Es necesario porque la consulta a la BD sí es
> sensible a mayúsculas y el teclado del móvil capitaliza la primera letra con facilidad
> (era la causa de 401 con credenciales correctas). Los intentos fallidos se registran en
> `laravel.log` como `Intento de login fallido {"email": ..., "ip": ...}` — nunca la contraseña.

### 3.3 Servicios — `/api/services` (auth requerida)

| Método | Ruta | Rol | Descripción |
|---|---|---|---|
| GET | `/services` | Cualquiera | Admin ve todos; otros ven solo `is_active=true`. |
| GET | `/services/{service}` | Cualquiera | Detalle. |
| POST | `/services` | admin | Crea. |
| PUT/PATCH | `/services/{service}` | admin | Actualiza. |
| DELETE | `/services/{service}` | admin | Elimina. |

> **Nota:** aunque `AGENTS.md` indica que `GET /services` es público, el código lo coloca dentro del grupo `auth:api`, por lo que **requiere autenticación**.

### 3.4 Solicitudes — `/api/requests` (auth requerida)

`apiResource` con parámetro de ruta `serviceRequest` + endpoint `accept`.

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/requests` | Cliente: propias. Técnico: sus asignadas + pendientes sin técnico. Admin: todas. Ordenadas por id desc. |
| POST | `/requests` | Crea solicitud (`status=pending`, `user_id` autenticado). Sin auto-asignación de técnico. |
| GET | `/requests/{serviceRequest}` | Detalle. Cliente/tecnico: solo si les pertenece (403). |
| PUT/PATCH | `/requests/{serviceRequest}` | Actualiza. Cliente: solo `status=cancelled`. Técnico: solo `status` en `{on_way,on_site,in_progress,finished}`. Admin: todos los campos. |
| POST | `/requests/{serviceRequest}/accept` | Técnico acepta solicitud `pending` (pessimistic lock). Cambia a `assigned`, técnico `availability=false`, push FCM al cliente. |
| DELETE | `/requests/{serviceRequest}` | Admin. Elimina. |

Efectos de `update` con `status`:
- Dispara `FCMService::notifyServiceStatusChanged`
- Si `status=finished` y `finished_at` es null: setea `finished_at=now()` y llama `TechnicianAssignmentService::releaseTechnician(technician_id)` (disponibilidad true)

### 3.5 Técnicos — `/api/technicians` (auth requerida)

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/technicians` | Lista técnicos con `availability=true` (con `user`). |
| GET | `/technicians/nearby` | Query `latitude`,`longitude`,`radius?` (km, default 50). Fórmula Haversine. Filtra por radio y ordena por distancia ASC; cada ítem incluye `distance`. |
| GET | `/technicians/{technician}` | Detalle (carga `user`). |
| PUT | `/technicians/{technician}/location` | Body `latitude`,`longitude`. Verifica `user_id===auth()` (403). |
| PUT | `/technicians/{technician}/status` | Body `availability` (boolean). Verifica propiedad (403). |

### 3.6 Pagos — `/api/payments`

| Método | Ruta | Auth | Descripción |
|---|---|---|---|
| POST | `/payments` | Sí | Crea pago vía `WompiService`. Requiere `service_request_id` propio, sin pago previo (422) y `status=finished` (422). Guarda `payment_gateway='wompi'`. |
| GET | `/payments/{payment}` | Sí | Detalle. Dueño o admin (403 si no). |
| POST | `/payments/callback` | No | Webhook Wompi. Mapea `APPROVED→completed`, `REJECTED/FAILED→failed`, `REFUNDED→refunded`, default→`pending`. 404 si no encuentra la transacción. |

### 3.7 Calificaciones — `/api/ratings` (auth requerida)

| Método | Ruta | Descripción |
|---|---|---|
| POST | `/ratings` | Crea rating. Requiere `service_request_id` propio, `status=finished` (422), no previamente calificada (422). Recalcula el `rating` promedio del técnico. |

### 3.8 FCM — `/api/fcm` (auth requerida)

| Método | Ruta | Descripción |
|---|---|---|
| POST | `/fcm/update-token` | Body `fcm_token`. Guarda en `users.fcm_token`. |

### 3.9 Usuarios (admin) — `/api/users`

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/users` | Lista usuarios con `technician` (proyección manual de campos). |
| PUT | `/users/{user}/role` | Cambia rol (`client,technician,service_center,admin`). Si el admin actual se degrada a sí mismo y es el último admin → 403. Crea `Technician` si pasa a `technician` y no lo tenía. Log de auditoría. |

### 3.11 Contactos de emergencia y Moto SOS (Go, auth requerida)

> Feature **Go-only** (como las evidencias): el fallback Laravel no expone estas
> rutas. Migraciones `backend-go/migrations/000010` y `000011` crean
> `emergency_contacts` y `sos_alerts`.

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/emergency-contacts` | Lista (`{"data":[...]}`) los contactos del usuario. |
| POST | `/emergency-contacts` | Crea contacto (`name`, `phone`, `relationship?`). Máx. **5** por usuario (6.º → 422). |
| PUT/PATCH | `/emergency-contacts/{id}` | Actualiza (solo dueño; ajeno → 403). |
| DELETE | `/emergency-contacts/{id}` | Elimina (solo dueño; ajeno → 403). |
| POST | `/sos` | Activa Moto SOS: `latitude`, `longitude` obligatorios; `vehicle_id?` y `message?`. Resuelve automáticamente cualquier alerta activa previa (una activa por usuario) y devuelve `{message, alert, contacts}` (201). |
| GET | `/sos/active` | `{alert: {...} | null, contacts: [...]}`. |
| POST | `/sos/{id}/resolve` | Finaliza la alerta (solo dueño; ajena → 403; inexistente → 404). Idempotente. |

El aviso a los contactos se hace **desde el dispositivo** (WhatsApp/SMS con enlace
`https://maps.google.com/?q=<lat>,<lng>` y llamada al 123); el backend registra la
alerta con GPS y devuelve los contactos. No hay pasarela SMS.

### 3.10 Tarifas (admin) — `/api/rates`

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/rates` | Lista tarifas con `service`, orden por `service_id`, `active` desc. |
| GET | `/rates/{rate}` | Detalle con `service`. |
| POST | `/rates` | Crea tarifa. |
| PUT/PATCH | `/rates/{rate}` | Actualiza (usa `StoreRateRequest`). |
| DELETE | `/rates/{rate}` | Elimina. |
| POST | `/rates/calculate` | Calcula precio: `rate_id`, `distance_km`, `estimated_hours`, `is_night?`, `is_weekend?`. Aplica recargos porcentuales sobre subtotal. |

---

## 4. Parámetros

### 4.1 Auth (`AuthController` validación inline)

**POST /auth/register**
| Campo | Regla |
|---|---|
| name | required \| string \| max:255 |
| email | required \| string \| email \| max:255 \| unique:users |
| password | required \| string \| min:6 \| confirmed |
| phone | nullable \| string \| max:20 |
| role | nullable \| in:client,technician,service_center (default client) |

**POST /auth/login**
| Campo | Regla |
|---|---|
| email | required \| email |
| password | required \| string |

**POST /auth/forgot-password**
| Campo | Regla |
|---|---|
| email | required \| email \| exists:users,email |

### 4.2 Vehicles

`Update` usa `sometimes` y omite la regla `unique` para el propio id de la ruta.

| Campo | Store | Update |
|---|---|---|
| brand | required \| string \| max:100 | sometimes \| string \| max:100 |
| model | required \| string \| max:100 | sometimes \| string \| max:100 |
| year | required \| integer \| min:1900 \| max:(Y+1) | sometimes \| integer \| min:1900 \| max:(Y+1) |
| plate | required \| string \| max:20 \| unique:vehicles,plate | sometimes \| unique:vehicles,plate,{id} |
| fuel_type | required \| in:gasoline,electric,hybrid | sometimes \| in:... |
| vehicle_type | required \| in:car,motorcycle | sometimes \| in:... |
| engine_cc | opcional \| integer 49–8000 (Go) | sometimes \| integer 49–8000; `0` limpia (Go) |
| tire_type | opcional \| in:neumatico,sellomatic,tubeless,camara (Go) | sometimes \| in:...; `""` limpia (Go) |

### 4.3 Services (admin)

| Campo | Store | Update |
|---|---|---|
| name | required \| string \| max:255 | sometimes \| string \| max:255 |
| description | nullable \| string | nullable \| string |
| base_price | required \| numeric \| min:0 | sometimes \| numeric \| min:0 |
| duration_minutes | nullable \| integer \| min:1 | sometimes \| integer \| min:1 |
| is_active | nullable \| boolean | sometimes \| boolean |

### 4.4 Service Requests

**POST /requests** (`StoreServiceRequestRequest`)
| Campo | Regla |
|---|---|
| vehicle_id | required \| exists:vehicles,id (filtrado por `user_id` del autenticado) |
| service_id | required \| exists:services,id |
| latitude | required \| numeric |
| longitude | required \| numeric |
| notes | nullable \| string |
| scheduled_at | nullable \| date \| after:now |

`user_id` y `status=pending` se asignan en servidor.

**PUT/PATCH /requests/{id}** (`UpdateServiceRequestRequest`)

Reglas base:
| Campo | Regla base |
|---|---|
| status | sometimes \| in:pending,assigned,on_way,on_site,in_progress,finished,cancelled |
| technician_id | sometimes \| exists:technicians,id |
| notes | nullable \| string |
| total_price | sometimes \| numeric \| min:0 |

Por rol:
- **Client:** `status` restringido a `sometimes|in:cancelled`; se quitan `technician_id` y `total_price`
- **Technician:** solo `status` (con el set permitido validado además en el controller: `on_way,on_site,in_progress,finished`)
- **Admin:** todas las reglas base

### 4.5 Payments

**POST /payments** (`StorePaymentRequest`)
| Campo | Regla |
|---|---|
| service_request_id | required \| exists:service_requests,id (filtrado por user_id) |
| method | required \| in:pse,debit_card,credit_card,nequi,daviplata,cash |
| payment_gateway | nullable \| string \| in:wompi,mercadopago |

> Nota: aunque `payment_gateway` admite `mercadopago`, el controller siempre instancia `WompiService` y guarda `payment_gateway='wompi'`.

**POST /payments/callback**
| Campo | Regla |
|---|---|
| transaction_id | required \| string |
| status | required \| string |

### 4.6 Ratings

**POST /ratings** (`StoreRatingRequest`)
| Campo | Regla |
|---|---|
| service_request_id | required \| exists:service_requests,id |
| score | required \| integer \| min:1 \| max:5 |
| comment | nullable \| string \| max:1000 |

### 4.7 Rates / Tarifas (admin)

**POST /rates** y **PUT /rates/{rate}** (`StoreRateRequest`)
| Campo | Regla |
|---|---|
| service_id | required \| integer \| exists:services,id |
| base_price | required \| numeric \| min:0 \| max:999999.99 |
| per_km_price | nullable \| numeric \| min:0 \| max:999999.99 |
| per_hour_price | nullable \| numeric \| min:0 \| max:999999.99 |
| night_surcharge_pct | nullable \| numeric \| min:0 \| max:100 |
| weekend_surcharge_pct | nullable \| numeric \| min:0 \| max:100 |
| active | nullable \| boolean |
| effective_from | nullable \| date |

Mensajes de validación en español definidos en `StoreRateRequest::messages()`.

**POST /rates/calculate**
| Campo | Regla |
|---|---|
| rate_id | required \| integer \| exists:rates,id |
| distance_km | required \| numeric \| min:0 |
| estimated_hours | required \| numeric \| min:0 |
| is_night | nullable \| boolean |
| is_weekend | nullable \| boolean |

### 4.8 Técnicos

**GET /technicians/nearby**
| Campo | Regla |
|---|---|
| latitude | required \| numeric |
| longitude | required \| numeric |
| radius | nullable \| numeric (default 50, km) |

**PUT /technicians/{id}/location**
| Campo | Regla |
|---|---|
| latitude | required \| numeric |
| longitude | required \| numeric |

**PUT /technicians/{id}/status**
| Campo | Regla |
|---|---|
| availability | required \| boolean |

### 4.9 Users (admin)

**PUT /users/{user}/role**
| Campo | Regla |
|---|---|
| role | required \| in:client,technician,service_center,admin |

### 4.10 FCM

**POST /fcm/update-token**
| Campo | Regla |
|---|---|
| fcm_token | required \| string |

### 4.11 Perfil, contactos y SOS (F6, Go)

| Endpoint | Campos | Reglas |
|---|---|---|
| `PUT /auth/me` | `name`, `phone`, `password`, `current_password`, `primary_vehicle_id` | Todos opcionales. `name` no vacío ≤255; `phone` ≤20 (vacío lo limpia); `password` ≥6 exige `current_password` correcta; `primary_vehicle_id` debe ser un vehículo **del usuario** (0 lo limpia). |
| `POST/PUT /emergency-contacts` | `name`, `phone`, `relationship?` | `name` obligatorio ≤100; `phone` obligatorio 7–20 caracteres; `relationship` ≤50. |
| `POST /sos` | `latitude`, `longitude`, `vehicle_id?`, `message?` | lat/lng obligatorios en rango; `vehicle_id` debe ser del usuario; `message` ≤255. |

---

## 5. Ejemplos de request/response

### POST /api/auth/register
```http
POST /api/auth/register
Content-Type: application/json

{
  "name": "Carlos",
  "email": "carlos@example.com",
  "password": "secret123",
  "password_confirmation": "secret123",
  "role": "client"
}
```

**201**
```json
{
  "message": "User registered successfully",
  "user": {
    "id": 1,
    "name": "Carlos",
    "email": "carlos@example.com",
    "phone": null,
    "role": "client",
    "photo": null,
    "address": null,
    "document": null,
    "created_at": "..."
  },
  "token": "<jwt>"
}
```

Si `role=technician`, el `user` incluye la relación `technician` con `specialty: "Mecánica general"`, `availability: false`, `rating: 0`.

### POST /api/auth/login
```http
POST /api/auth/login
Content-Type: application/json

{
  "email": "carlos@example.com",
  "password": "secret123"
}
```

**200**
```json
{
  "token": "<jwt>",
  "token_type": "bearer",
  "expires_in": 3600
}
```

**401**
```json
{ "error": "Invalid credentials" }
```

### GET /api/auth/me
**200**
```json
{
  "id": 1,
  "name": "Carlos",
  "email": "carlos@example.com",
  "phone": null,
  "role": "client",
  "photo": null,
  "address": null,
  "document": null,
  "created_at": "...",
  "technician": null
}
```

### POST /api/vehicles
```http
POST /api/vehicles
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "brand": "Mazda",
  "model": "3",
  "year": 2022,
  "plate": "ABC123",
  "fuel_type": "gasoline",
  "vehicle_type": "car"
}
```

**201**
```json
{
  "message": "Vehicle created successfully",
  "vehicle": {
    "id": 10,
    "brand": "Mazda",
    "model": "3",
    "year": 2022,
    "plate": "ABC123",
    "fuel_type": "gasoline",
    "vehicle_type": "car",
    "created_at": "..."
  }
}
```

### GET /api/requests
**200**
```json
{
  "data": [
    {
      "id": 5,
      "user_id": 1,
      "vehicle_id": 10,
      "service_id": 2,
      "technician_id": 3,
      "latitude": "4.71000000",
      "longitude": "-74.07200000",
      "status": "assigned",
      "notes": null,
      "total_price": null,
      "scheduled_at": null,
      "finished_at": null,
      "created_at": "...",
      "vehicle": { "id": 10, "brand": "Mazda", "model": "3", ... },
      "service": { "id": 2, "name": "Diagnóstico", ... },
      "technician": { "id": 3, "specialty": "Mecánica general", ... }
    }
  ]
}
```

> `ServiceRequestResource` incluye `user`, `evidences`, `payment`, `ratings` solo si están cargados (`whenLoaded`).

### POST /api/requests
```http
POST /api/requests
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "vehicle_id": 10,
  "service_id": 2,
  "latitude": 4.71,
  "longitude": -74.07,
  "notes": "Frente al parque"
}
```

**201**
```json
{
  "message": "Service request created successfully",
  "request": { "id": 5, "status": "pending", ... }
}
```

### POST /api/requests/{id}/accept
```http
POST /api/requests/5/accept
Authorization: Bearer <jwt>
```

**200**
```json
{
  "message": "Request accepted successfully",
  "request": { "id": 5, "status": "assigned", "technician_id": 3, ... }
}
```

**422**
```json
{ "error": "You are not available" }
{ "error": "Request is not available" }
{ "error": "Request already has a technician assigned" }
```

### PUT /api/requests/{id} (técnico avanza estado)
```http
PUT /api/requests/5
Authorization: Bearer <jwt>
Content-Type: application/json

{ "status": "on_way" }
```

**200**
```json
{
  "message": "Service request updated successfully",
  "request": { "id": 5, "status": "on_way", ... }
}
```

**422** (técnico con status fuera del set permitido)
```json
{ "error": "Invalid status transition" }
```

### POST /api/payments
```http
POST /api/payments
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "service_request_id": 5,
  "method": "credit_card"
}
```

**201**
```json
{
  "message": "Payment initiated successfully",
  "payment": {
    "id": 1,
    "service_request_id": 5,
    "method": "credit_card",
    "amount": "15000.00",
    "status": "pending",
    "transaction_id": "<reference>",
    "payment_link": "https://...",
    "payment_gateway": "wompi",
    "created_at": "..."
  },
  "payment_link": "https://..."
}
```

**422**
```json
{ "error": "Payment already exists" }
{ "error": "Service must be completed before payment" }
{ "error": "<mensaje de WompiService>" }
```

### POST /api/payments/callback
```http
POST /api/payments/callback
Content-Type: application/json

{
  "transaction_id": "ref-123",
  "status": "APPROVED"
}
```

**200**
```json
{ "message": "Payment status updated" }
```

**404**
```json
{ "error": "Payment not found" }
```

### POST /api/ratings
```http
POST /api/ratings
Authorization: Bearer <jwt>
Content-Type: application/json

{
  "service_request_id": 5,
  "score": 5,
  "comment": "Excelente servicio"
}
```

**201**
```json
{
  "message": "Rating submitted successfully",
  "rating": {
    "id": 1,
    "service_request_id": 5,
    "score": 5,
    "comment": "Excelente servicio",
    "created_at": "..."
  }
}
```

**422**
```json
{ "error": "Service must be finished to rate" }
{ "error": "Service already rated" }
```

### GET /api/users (admin)
**200**
```json
{
  "data": [
    {
      "id": 1,
      "name": "Admin",
      "email": "admin@roadassist.co",
      "phone": null,
      "role": "admin",
      "technician_id": null,
      "created_at": "..."
    }
  ]
}
```

### PUT /api/users/{user}/role
```http
PUT /api/users/2/role
Authorization: Bearer <jwt admin>
Content-Type: application/json

{ "role": "technician" }
```

**200**
```json
{
  "message": "Role updated successfully",
  "user": {
    "id": 2,
    "name": "...",
    "email": "...",
    "phone": null,
    "role": "technician",
    "technician_id": 4,
    "created_at": "..."
  }
}
```

**403** (último admin intenta degradarse)
```json
{
  "error": "No puedes degradar al último administrador. Crea otro admin primero."
}
```

### GET /api/rates
**200**
```json
{
  "data": [
    {
      "id": 1,
      "service_id": 2,
      "service": { "id": 2, "name": "Diagnóstico" },
      "base_price": 15000.0,
      "per_km_price": 500.0,
      "per_hour_price": 2000.0,
      "night_surcharge_pct": 20.0,
      "weekend_surcharge_pct": 10.0,
      "active": true,
      "effective_from": "2024-01-01",
      "created_at": "...",
      "updated_at": "..."
    }
  ]
}
```

### POST /api/rates/calculate
```http
POST /api/rates/calculate
Authorization: Bearer <jwt admin>
Content-Type: application/json

{
  "rate_id": 1,
  "distance_km": 12.5,
  "estimated_hours": 1.5,
  "is_night": true,
  "is_weekend": false
}
```

**200**
```json
{
  "data": {
    "rate_id": 1,
    "base_price": 15000.0,
    "per_km_price": 500.0,
    "per_hour_price": 2000.0,
    "night_surcharge_pct": 20.0,
    "weekend_surcharge_pct": 10.0,
    "total_price": 24400.0
  }
}
```

> Fórmula: `total = round(base + per_km*dist + per_hour*hours + recargos, 2)`; los recargos se aplican sobre el subtotal (acumulativos si `is_night` e `is_weekend`).

### GET /api/technicians/nearby
```http
GET /api/technicians/nearby?latitude=4.71&longitude=-74.07&radius=20
Authorization: Bearer <jwt>
```

**200** — colección de `TechnicianResource`, ordenada por distancia ASC. Cada ítem incluye
`distance` (km, Haversine) y solo se devuelven los técnicos con `availability=true` y
coordenadas no nulas dentro de `radius`.

> ⚠️ Este endpoint devolvía **500** en PostgreSQL (`column "distance" does not exist`): usaba
> `having('distance', ...)` sin `GROUP BY`, y Postgres no permite referenciar un alias del
> `SELECT` en `HAVING`. Además `selectRaw()` sustituía el `select *` por defecto, así que
> devolvía filas con todos los atributos a `null`. Corregido y cubierto por
> `TechnicianControllerTest::test_user_can_find_nearby_technicians`.

---

## 6. Errores

| Código | Body (formato) | Origen |
|---|---|---|
| 401 | `{"message":"Unauthenticated."}` | Middleware auth / exception handlers |
| 401 | `{"error":"Invalid credentials"}` | `AuthController@login` |
| 403 | `{"error":"Unauthorized"}` | `CheckRole` middleware y verificaciones de propiedad en controllers |
| 403 | `{"error":"No puedes degradar al último administrador. Crea otro admin primero."}` | `UserController::updateRole` |
| 403 | `{"error":"Only technicians can accept requests"}` | `ServiceRequestController::accept` |
| 404 | `{"message":"No query results for model ..."}` | Route-model binding de Laravel (default) |
| 404 | `{"error":"Payment not found"}` | `PaymentController::callback` |
| 422 | `{"message":"...","errors": { "<field>": ["..."] }}` | Form Requests y `$request->validate()` |
| 422 | `{"errors": { "<field>": ["..."] }}` | `Validator::make()` de `AuthController` (register/login/forgot), sin `message` |
| 422 | `{"error":"Invalid status transition"}` | `ServiceRequestController::update` (técnico) |
| 422 | `{"error":"You are not available"}` / `"Request is not available"` / `"Request already has a technician assigned"` | `ServiceRequestController::accept` |
| 422 | `{"error":"Payment already exists"}` / `"Service must be completed before payment"` | `PaymentController::store` |
| 422 | `{"error":"Service must be finished to rate"}` / `"Service already rated"` | `RatingController::store` |
| 422 | `{"message":"Request no longer available"}` | Race condition dentro de transacción de `accept` |
| 429 | `{"message":"Too Many Attempts."}` (default Laravel throttle) | `throttle:5,1`, `throttle:3,1`, `throttle:api` |

---

## 7. Notas y limitaciones

- **`ServiceRequest` polling y locking:** `accept` usa `lockForUpdate()` dentro de una transacción para evitar race condition al aceptar simultáneamente; aborta con 422 `"Request no longer available"` si el estado cambió entre lectura y bloqueo.
- **`payment_gateway`:** el campo admite `wompi`/`mercadopago` en validación, pero el controller siempre usa `WompiService` y forja `payment_gateway='wompi'`. No hay integración con MercadoPago.
- **`forgot-password`:** valida existencia del email y responde mensaje de éxito, pero **no envía link real** según el código mostrado. El envío de correo no está implementado en el método.
- **`ServiceRequestResource`** serializa `latitude`/`longitude`/`total_price` como strings decimales (casts `decimal:8` / `decimal:2`).
- **`UserResource`** expone `photo`, `address`, `document` y `role`, pero **no** `technician`. La relación technician en `/auth/me` se devuelve porque el controller carga `$user->load('technician')` y retorna el modelo sin resource.
- **`/users` y `/users/{user}/role`** no usan `UserResource`; serializan manualmente campos seleccionados.
- **Rates:** respuestas envueltas en `{ "data": ... }`. `RateResource` devuelve campos numéricos casteados a float y `effective_from` como `Y-m-d`.
- **`rates/calculate`** pertenece al grupo `role:admin` (requiere admin, a pesar de ser solo de cálculo).
- **Servicios `index`:** filtra por `is_active=true` para no-admin; para admin retorna todo (incluidos inactivos).
- **`expires_in` / TTL del JWT:** valor exacto no hardcoded; depende de `config('jwt.ttl')`. **No especificado en la fuente.**
- **Rate-limit del grupo `api`:** 300/min (no 60 como indica `AGENTS.md`).
- **Compresión:** respuestas se comprimen vía `CompressResponse` middleware.
- **Datos semilla de `rates`:** `RateSeeder` existe y define 7 tarifas, pero **no está registrado en `DatabaseSeeder`**, por lo que `php artisan migrate:fresh --seed` deja `GET /api/rates` devolviendo una colección vacía. Ejecutar `php artisan db:seed --class=RateSeeder` para poblarla. Ver [`database/README.md`](database/README.md).

---

## 8. Inconsistencias detectadas

1. ~~**Rate limiting:** `AGENTS.md` indicaba "60 rpm"; el código define `Limit::perMinute(300)`.~~ ✅ **Resuelto** — `AGENTS.md` ya documenta 300 rpm.
2. ~~**`AGENTS.md`** decía `GET /services` "público".~~ ✅ **Resuelto** — `AGENTS.md` ya indica que requiere autenticación (está bajo `auth:api`).
3. **`payment_gateway`:** la validación permite `mercadopago`, pero `PaymentController::store` siempre instancia `WompiService` y guarda `'wompi'` → el campo `payment_gateway` del request es funcionalmente ignorado.
4. **`forgot-password`:** el mensaje de éxito afirma "link sent to email" pero el método no envía correo ni genera token de reset en el código fuente. Comportamiento y mensaje contradictorios.
5. **Doble verificación de rol admin:** `/services` store/update/destroy ya están bajo `role:admin` en las rutas **y** re-verifican `auth()->user()->isAdmin()` dentro del controller (redundante; el middleware 403 ocurre primero).
6. **`ServiceRequestController::accept`** comprueba rol de técnico en el controller (403) en lugar de usar middleware `role:technician`; si un no-técnico llama, recibe 403 igualmente, pero la lógica de autorización está duplicada/dispersa frente al patrón de rutas.
7. **`/auth/me`** no usa `UserResource`; retorna el modelo `User` en bruto. El shape difiere del `UserResource` usado en otras respuestas.
8. **`UserController::updateRole`** crea `Technician` sin establecer `specialty` (el registro de usuario con `role=technician` sí llena `'specialty'=>'Mecánica general'`). Al cambiar rol a technician vía admin, `specialty` queda null salvo default de BD.
9. **`StoreServiceRequest`** (del Service) y `UpdateServiceRequest` están en namespace `App\Http\Requests` pero sus nombres pueden confundirse con `StoreServiceRequestRequest` y `UpdateServiceRequestRequest` (de ServiceRequest). Naming propenso a errores pero funcional.
10. ~~**`AGENTS.md`** no mencionaba `throttle:3,1` en `forgot-password`.~~ ✅ **Resuelto** — `AGENTS.md` ya lo documenta.
11. **Auto-asignación eliminada:** en versiones anteriores `ServiceRequestController@store` llamaba `assignNearestTechnician()`; actualmente crea la solicitud en `pending` y el técnico debe aceptarla explícitamente. `AGENTS.md` refleja esto correctamente, pero conviene validar que no haya legacy code referenciando auto-asignación.
12. **`RateSeeder` no registrado en `DatabaseSeeder`:** la tabla `rates` queda vacía tras `migrate:fresh --seed` (el seed no falla, simplemente no crea tarifas). Ver [`database/README.md`](database/README.md).

---

Documentación generada a partir del código fuente de `backend/` y validada contra
`backend-go/`. Ver la sección siguiente para las particularidades de la implementación Go.

---

## 9. Backend Go (`backend-go/`, `:8001`, principal)

Implementación en **Go 1.27** (chi + GORM/pgx) con el mismo contrato. Los
`GET /api/*` están verificados 1:1 con `jq -S` (sin diferencias). Las mutaciones
(`POST/PUT/DELETE`) se verificaron con un harness de 42 pasos: **mismo status y
shape**; la única diferencia es el **texto** de los mensajes de validación, que Go
emite en español (decisión de producto; Laravel en inglés salvo
`StoreRateRequest`).

Particularidades:

- **Colecciones** se devuelven en `{"data":[...]}` (`vehicles`, `services`,
  `technicians`, `nearby`, `requests`, `rates`, `users`).
- **Recursos individuales** (`show`, `store`, `update`, `accept`) van sin envelope,
  igual que Laravel.
- **Decimales** (`decimal:N` de Eloquent) salen como **string** (`"25000.00"`,
  `"4.71100000"`, `"4.50"`). `rates` usa números (`float`) por paridad de
  `RateResource`.
- **Timestamps** con el formato de Laravel (`...T18:39:58.000000Z`).
- **`whenLoaded`**: las relaciones no cargadas se **omiten** (no `null`).
- **`/auth/me`:** diferencia conocida. Laravel serializa el modelo crudo y
  expone la columna interna PostGIS `location`; Go la oculta (es un detalle de la
  migración `000006`, no parte del contrato).
- **404 de binding:** `{"message":"No query results for model [App\\Models\\X] <id>"}`.
  **429:** `{"message":"Too Many Attempts."}`.
- **Validación:** mismos `errors`, status y claves. Los textos van en español;
  register/login/forgot omiten `message`, como `Validator::make()` en Laravel.
- **FCM:** envía al endpoint legacy `https://fcm.googleapis.com/fcm/send` con
  `Authorization: key=<FCM_SERVER_KEY>` y payload `to/notification/data/priority`.
  Sin `fcm_token` o sin key no se hace HTTP.
- **Wompi:** sin llaves no se hace HTTP y `POST /payments` responde 422
  `Payment creation failed` (mismo shape que el fallo real de Laravel).
- **`GET /api/health`** existe solo en Go; **`/up`** existe en ambos.
- **`nearby`** usa PostGIS (`ST_DWithin`/`ST_Distance`); Laravel usa Haversine.
  El JSON es el mismo.