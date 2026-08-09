# Changelog

Todos los cambios notables de RoadAssist Colombia se documentan en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.0.0/), y este proyecto adhiere a [Semantic Versioning](https://semver.org/lang/es/).

---

## [Unreleased]

### Added
- Documentación técnica consolidada en raíz: `README.md`, `API.md`, `FRONTEND.md`.

### Fixed
- Correcciones en `AGENTS.md`: rate limit real (300 rpm), `GET /services` requiere auth, notas sobre Wompi/forgot-password.

---

## [0.9.0] - 2026-07-17

### Added
- **Tarifas (Rates):** CRUD completo backend (`/api/rates`) y frontend (`AdminTariffsScreen`).
  - Modelo `Rate`, `RateController`, `RateResource`, `StoreRateRequest`, `RateCalculator`.
  - Endpoint `POST /api/rates/calculate` para precios con recargos nocturnos/fin de semana.
  - 7 tarifas semilla (batería, pinchazo, diagnóstico, mecánica ligera, mantenimiento, paso de corriente, grúa).
  - Integración en panel de admin: tarjeta "Tarifas" funcional.
- **Gestión de usuarios (admin):** endpoint `/api/users` (GET lista, PUT `/{id}/role`).
- **Self-degradation fix:** validación backend para impedir que el último admin se degrade a sí mismo; log de auditoría `Role change`; frontend deshabilita el botón "Cambiar rol" en la fila del admin actual.

### Changed
- `AGENTS.md` actualizado para reflejar rate limit real (300 rpm), autenticación en servicios y documentación de tarifas.

---

## [0.8.0] - Sprint 9

### Added
- Refresh automático JWT en frontend: interceptor Dio detecta 401, llama `/auth/refresh` y reintenta el request original.
- Rate limiting backend: 300 rpm por usuario/IP (`throttle:api`) + 5/min en login/register y 3/min en forgot-password.
- Auto-creación de perfil `Technician` al registrar usuario con `role=technician` (transacción DB).
- Integración FCM push: notificaciones al cliente cuando un técnico acepta o cambia el estado de una solicitud.
- Polling automático cada 5s en `HomeScreen` (cliente) y `TechnicianHomeScreen` con `WidgetsBindingObserver`.
- Migración de Google Maps a OpenStreetMap (`flutter_map` + `latlong2`) sin API keys ni billing.
- Tests frontend: `service_request_model_test` (4), `api_exception_test` (7), `widget_test` (1) = 12 tests.
- CI/CD con GitHub Actions: `.github/workflows/backend.yml` (phpunit) + `.github/workflows/frontend.yml` (analyze + test).
- Botón refresh manual en app bar del técnico.

### Changed
- Optimización de reactividad: `ServiceRequest extends Equatable` con `select()` para suscripciones por request ID.
- `TechnicianTrackingScreen` usa `refreshRequest(id)` en lugar de recargar todas las solicitudes.

---

## [0.7.0] - Sprint 8

### Added
- Botones funcionales en `TechnicianHomeScreen` y `TechnicianRequestDetailScreen` (Geolocator + API calls).
- `releaseTechnician()` llamado automáticamente al llegar a `status=finished`.
- Headers `Cache-Control: no-cache` en cliente Dio para evitar datos obsoletos.
- Spinner por botón en cambios de estado usando `silentRefresh()` + `updateStatus()` (1 HTTP).
- Asignación explícita de técnico: endpoint `POST /api/requests/{id}/accept` con lock pesimista anti-race-condition.
- Secciones "Solicitudes Disponibles" y "Mis Solicitudes" en `TechnicianHomeScreen`.

### Removed
- Auto-asignación de técnico en `ServiceRequestController@store`.

### Fixed
- HTTP 500 en endpoints sin token: `redirectGuestsTo(fn() => null)` en `bootstrap/app.php` + handlers para excepciones de autenticación.
- `technician.id` null en frontend: `$user->load('technician')` en `AuthController@me`.

---

## [0.6.0] - Sprint 7

### Added
- Factories de modelos: `User`, `Vehicle`, `Service`, `Technician`, `ServiceRequest`, `Payment`, `Rating`.
- Tests de feature: `AuthController`, `VehicleController`, `ServiceController`, `ServiceRequestController`, `TechnicianController`, `PaymentController`.

---

## [0.5.0] - Sprint 6

### Added
- Integración con pasarela de pagos **Wompi**.
- `WompiService`, configuración en `services.php` y variables de entorno en `.env`.
- Campo `payment_link` en modelo/migración `Payment` y `PaymentResource`.
- `PaymentScreen` con redirección a pasarela Wompi vía `url_launcher`.
- Webhook `POST /api/payments/callback` para actualizar estado del pago.

---

## [0.4.0] - Sprint 5

### Added
- Integración **Firebase Cloud Messaging (FCM)**.
- Paquetes `firebase_core` y `firebase_messaging` en `pubspec.yaml`.
- `NotificationService` en Flutter.
- Registro de token FCM post-login.
- Ruta `/api/fcm/update-token` y configuración `FCM_SERVER_KEY` en `.env`.

### Notes
- Requiere configuración manual de `google-services.json` en Firebase Console.

---

## [0.3.0] - Sprint 4

### Added
- `FCMService` backend para envío de notificaciones push.
- `FCMController` para registro de tokens.
- Migración para campo `fcm_token` en tabla `users`.
- `PaymentScreen` con métodos de pago.
- Botón "Proceder al pago" en `RequestDetailScreen`.

---

## [0.2.0] - Sprint 3

### Added
- Integración de mapas con **OpenStreetMap** (`flutter_map`).
- Widget `LocationPicker` para selección de ubicación.
- Pantalla `TechnicianTrackingScreen` con seguimiento en tiempo real.
- Timeline de estados del servicio.
- Mostrar técnicos cercanos en el mapa.

### Removed
- Dependencia de Google Maps y API keys asociadas.

---

## [0.1.0] - Sprint 2

### Added
- Autenticación backend con JWT y pantallas `LoginScreen`/`RegisterScreen`.
- CRUD de vehículos (backend + frontend).
- Solicitud de servicios (`ServiceRequest`).
- Pantallas para técnico, centro de servicio y admin.
- CRUD de servicios (admin).

---

## Datos de referencia

- Backend: Laravel 12 API REST
- Frontend: Flutter 3.0+ con Riverpod
- Base de datos: PostgreSQL
- Notificaciones: Firebase Cloud Messaging
- Pagos: Wompi
- Mapas: OpenStreetMap (flutter_map)
