# RoadAssist Colombia

Plataforma digital de asistencia vehicular tipo Uber/Rappi para Colombia.

## Estructura del Proyecto

```
/Panku
├── backend/                    # Laravel 12 API REST
├── frontend/                   # Flutter App
├── database/                   # Documentación
├── docker-compose.yml
├── Panku_PRD.docx
└── AGENTS.md
```

## Info general
- Backend corre en Docker (postgres + redis), disponible en `http://localhost:8000`
- Frontend web: `flutter run -d web-server --release --web-hostname=0.0.0.0 --web-port=8080`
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

# Migraciones y seeders
php artisan migrate:fresh --seed

# Servidor (via Docker)
docker compose up -d

# JWT
php artisan jwt:secret

# Limpiar cache (JWT cacheado causa 401)
php artisan config:clear

# Tests
./vendor/bin/phpunit
# or
php artisan test

# Tinker
php artisan tinker
```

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
│   │   ├── client/ (Home, RequestService, RequestDetail, MyVehicles, TechnicianTracking, Payment)
│   │   ├── technician/ (TechnicianHome, TechnicianRequestDetail)
│   │   ├── service_center/ (ServiceCenterHome)
│   │   └── admin/ (AdminHome, AdminServices, AdminUsers, AdminTariffs)
│   ├── widgets/ (LocationPicker [flutter_map], status_badge, empty_state, section_header, metric_card)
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
- **Auth**: JWT token guardado en `flutter_secure_storage` (localStorage en web)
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
- `/` - Home (redirige según rol)
- `/request-service` - Solicitar servicio (con mapa flutter_map)
- `/request/:id` - Detalle de solicitud
- `/track/:id` - Seguimiento en tiempo real del técnico (timer 5s + refreshRequest)
- `/payment/:id` - Pantalla de pago (url_launcher a Wompi)
- `/vehicles` - Gestión de vehículos
- `/technician/request/:id` - Detalle para técnico (botones funcionales con loading state por botón)
- `/admin/services` - Gestión de servicios (admin)
- `/admin/users` - Gestión de usuarios (admin)
- `/admin/tariffs` - Gestión de tarifas (admin)

### Roles y Vistas
- **client** → HomeScreen, RequestServiceScreen, MyVehiclesScreen, TechnicianTrackingScreen, PaymentScreen
- **technician** → TechnicianHomeScreen (ConsumerStatefulWidget, updateLocation/toggleAvailability funcionales, stats dinámicos, polling 5s, botón refresh), TechnicianRequestDetailScreen
- **service_center** → ServiceCenterHomeScreen
- **admin** → AdminHomeScreen, AdminServicesScreen, AdminUsersScreen, AdminTariffsScreen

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
- **B.4 Manejo de errores de red** — `ApiException` mejorado con status codes (401 sesión expirada, 403 sin permisos, 404 no existe, 500 error interno, 422 errores Laravel), helpers `isServerError`/`isAuthError`/`isNetworkError`. Error display mejorado en 10 pantallas (icono `cloud_off`, título descriptivo, mensaje ApiException, botón reintentar). Sin más `Text('Error: $e')`.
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
- Tests frontend — service_request_model_test (4) + api_exception_test (7) + widget_test (1) = 12 tests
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
- Implementado en `_AdminCard` con un `Stack` que superpone un `Container` con fondo `Colors.amber.shade700` y texto blanco bold tamaño 9
- Posición: esquina superior derecha del ícono (`Positioned(right: -8, top: -4)`)
- Solo aparece si `badge != null` (parámetro opcional)

**Función helper `_showComingSoon(context, feature)`:**
```dart
void _showComingSoon(BuildContext context, String feature) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('$feature: funcionalidad en desarrollo'),
      backgroundColor: Colors.amber.shade700,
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
- 7 tarifas semilla creadas (batería, pinchazo, diagnóstico, mecánica ligera, mantenimiento, paso de corriente, grúa)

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
| Error de red crudo `'Error: \$e'` | `when(error:)` mostraba el error sin formato | ✅ **Resuelto** — 10 pantallas con icono `cloud_off`, título, mensaje ApiException, botón reintentar |
| CORS bloqueado en navegador | `config/cors.php` no publicado en Laravel 12 | ✅ **Resuelto** — publicado vía `artisan config:publish cors` con `allowed_origins: ['*']` |
| silentRefresh traga errores 401 | Catch silencioso sin actualizar estado | ✅ **Resuelto** — ahora propaga auth errors al estado para que la UI reaccione |
| Sin refresh manual en HomeScreen cliente | Solo dependía del polling automático | ✅ **Resuelto** — icono 🔄 en AppBar |
| RegisterScreen no compila | Falta `)` después del validator del teléfono | ✅ **Resuelto** — `}),` → `},),` |
| service_provider.dart no compila | Falta `import vehicle_model.dart` | ✅ **Resuelto** — import agregado |

## CI/CD
- `.github/workflows/backend.yml` — PHP 8.4 + PostgreSQL + phpunit en cada PR/push a `backend/**`
- `.github/workflows/frontend.yml` — Flutter analyze + test en cada PR/push a `frontend/**`
- Bloquea merge si fallan los checks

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
- `web/index.html` con `lang="es"`, `viewport` user-scalable=yes, `theme-color=#085FFF`, og:title/description/image/type, preload de `main.dart.js` + `flutter_bootstrap.js` + `logo_principal.png`, registro de service worker
- `web/llms.txt` para AI agents
- `web/robots.txt` con `User-agent: *` + `Allow: /`
- ~~`web/service-worker.js` cachea assets en runtime (2da carga rápida)~~ **Eliminado** — causaba errores CORS con `fonts.gstatic.com` (TypeError: NetworkError). Flutter web no se beneficia del SW y los assets críticos (`main.dart.js`, logos) son pequeños. PWA score baja de 100 a ~80 pero sin errores en consola.

### Backend compression
- `app/Http/Middleware/CompressResponse.php` — comprime JSON/text con gzip/deflate/br basado en `Accept-Encoding`. Reduce 88% del peso (10KB → 1.2KB en responses típicos).
- Registrado en `bootstrap/app.php` con `$middleware->append(CompressResponse::class)`.

### Color de marca
- `AppColors.primary` = `#085FFF` (azul brillante)
- Gradientes del HomeScreen cliente usan `#085FFF`
- `theme-color` y `background_color` del manifest usan `#085FFF`

### Score final de Lighthouse (Lighthouse 13, mobile throttling)
- **Performance: 25** — Limitado por `main.dart.js` (2.85MB) y `canvaskit.wasm` (1.5MB). Workaround futuro: `flutter build web --release` con nginx + brotli + Cache-Control: max-age=31536000.
- **Accessibility: 92** — Limitado por `flt-viewport` (Flutter SDK inyecta `user-scalable=no`).
- **Best Practices: 81** — Limitado por ausencia de CSP/HSTS/COOP (requiere nginx).
- **SEO: 100** ✅
- **Agentic Browsing: 100** ✅
- **Accessibility tree (PWA): 100** ✅
- DOM size: 16 elementos (excelente)
- CLS: 0
- Service worker: 100 (registrado, cachea assets)

## Comandos útiles
```bash
# Frontend
cd frontend
flutter clean && flutter pub get  # tras cambiar dependencias
flutter run -d web-server --release --web-hostname=0.0.0.0 --web-port=8080
flutter analyze
flutter test

# Backend (via Docker)
docker compose up -d
docker compose exec backend php artisan config:clear
docker compose exec backend php artisan config:publish cors  # si CORS no funciona en web
docker compose exec backend php artisan migrate:fresh --seed
docker compose exec backend ./vendor/bin/phpunit

# Tests frontend
cd frontend
flutter test                          # todos
flutter test test/api_exception_test.dart   # uno específico
```