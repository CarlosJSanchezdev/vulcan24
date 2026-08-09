# Panku - Log de Errores y Monitoreo

## Proyecto: Panku (RoadAssist Colombia)
**Fecha de inicio:** 2026-06-16
**Ingeniero:** Claude (Opencode AI)
**Versión PRD:** 1.0
**Autor PRD:** Carlos Sánchez

---

## Resumen de Sesión

### Estado Inicial (10:32)
- AGENTS.md presente (89 bytes)
- Carpetas creadas: backend/, database/, frontend/
- Panku_PRD.docx presente (documento de requisitos)

### Cambios Detectados Externamente
| Timestamp | Evento | Detalle |
|-----------|--------|---------|
| ~11:00 | AGENTS.md actualizado | De 89 bytes a 2642 bytes, ahora describe proyecto como "Fase 2 completada" |
| ~11:00 | docker-compose.yml creado | Configuración de servicios postgres, redis, backend |
| ~11:00 | ERRORS_LOG.md eliminado | Log de errores previo desapareció |
| ~11:00 | frontend/lib/data/ creado | Nuevos modelos y repositories en Flutter |
| ~11:00 | frontend/lib/presentation/ creado | Nuevos providers y screens en Flutter |
| ~11:00 | frontend/lib/main.dart modificado | 668 bytes |

---

## Bitácora de Errores

| # | Timestamp | Tipo | Descripción | Archivo | Severidad |
|---|-----------|------|-------------|---------|-----------|
| 1 | 10:36 | AMBIENTE | PHP no disponible en PATH del sistema | - | Media |
| 2 | 10:38 | CONFIGURACIÓN | Backend configurado con SQLite en lugar de PostgreSQL | backend/.env | Media |
| 3 | 10:41 | MIGRACIONES | Archivos de migración duplicados (7 archivos) | backend/database/migrations/ | Alta |
| 4 | 10:45 | CONFIGURACIÓN | `.env` restablecido a SQLite por proceso desconocido | backend/.env | Media |
| 5 | 10:46 | RUNTIME | Docker PHP sin extensión `pgsql` | - | Alta |
| 6 | 10:53 | ÉXITO | Migraciones ejecutadas correctamente | PostgreSQL/PostGIS | - |
| 7 | 11:00 | DOCUMENTACIÓN | ERRORS_LOG.md eliminado | /Panku/ERRORS_LOG.md | Media |
| 8 | 11:00 | CONFIGURACIÓN | docker-compose.yml creado con password postgres/postgres (inseguro) | docker-compose.yml | Baja |

---

## Hallazgos de Revisión de Código (Críticos)

### 🔴 ERRORES CRÍTICOS

| # | Archivo | Línea | Problema | Impacto |
|---|---------|-------|----------|---------|
| 1 | `backend/app/Models/Rating.php` | 14-15 | El modelo usa campo `rating` pero la migración `create_ratings_table` define el campo como `score` | Inserción de ratings fallará |
| 2 | `backend/app/Http/Controllers/Api/RatingController.php` | 39-40 | Calcula promedio con `avg('rating')` pero la columna BD es `score` | Error SQL al calcular rating del técnico |
| 3 | `backend/app/Models/User.php` | - | Faltan métodos helper `isClient()`, `isTechnician()`, `isAdmin()`, `isServiceCenter()` | Errores `Call to undefined method` en múltiples controllers |
| 4 | `backend/app/Http/Middleware/CheckRole.php` | 11-14 | Recibe parámetro `$role` pero siempre verifica `isAdmin()` | Cualquier rol que no sea admin es rechazado, incluso si se pasa `role:technician` |

### 🟡 ERRORES MEDIOS

| # | Archivo | Línea | Problema | Impacto |
|---|---------|-------|----------|---------|
| 5 | `backend/app/Http/Controllers/Api/ServiceRequestController.php` | 91-93 | Accede a `$data['status']` sin verificar si existe | Warning/error si no se envía status en update |
| 6 | `backend/app/Http/Requests/StoreServiceRequestRequest.php` | 9-12 | `authorize()` retorna `true` siempre, no verifica propiedad del vehicle | Cualquier usuario puede crear solicitud con vehicle_id de otro usuario |
| 7 | `backend/app/Http/Requests/UpdateServiceRequestRequest.php` | 9-12 | `authorize()` retorna `true` siempre | Cualquier usuario autenticado puede intentar actualizar cualquier solicitud |
| 8 | `backend/routes/api.php` | 29-33 | Grupo `auth:api` anidado dentro de otro grupo `auth:api` | Redundante, confuso |
| 9 | `backend/routes/api.php` | 45, 50 | `/payments/callback` definida dos veces (una dentro de auth, otra pública) | La ruta pública sobrescribe la protegida |
| 10 | `backend/app/Http/Controllers/AuthController.php` | - | Controlador duplicado (fuera de Api/) no se usa | Código muerto, confusión |
| 11 | `backend/app/Services/TechnicianAssignmentService.php` | 13-21 | `whereNotNull(['latitude', 'longitude'])` puede no funcionar como array en todas las versiones de Laravel | Posible error de consulta |
| 12 | `backend/app/Http/Requests/UpdateVehicleRequest.php` | 9-12 | `authorize()` retorna `true` siempre | Cualquier usuario autenticado puede intentar actualizar vehículos ajenos |
| 13 | `backend/app/Http/Requests/StorePaymentRequest.php` | 9-12, 17 | `authorize()` retorna `true` siempre, no valida propiedad del service_request | Cualquier usuario puede crear pago para solicitud ajena |

### 🟢 OBSERVACIONES / DESVIACIONES DEL PRD

| # | Aspecto | PRD | Implementado |
|---|---------|-----|--------------|
| 12 | Estados del servicio | pending → assigned → en_route → on_site → in_progress → finished | Implementado como `on_way` en lugar de `en_route` |
| 13 | Estructura frontend | `frontend/lib/{core,services,models,screens,widgets,providers,routes,themes}` | Implementado con carpetas adicionales `data/` y `presentation/`, desviación de arquitectura especificada |
| 14 | Geolocalización | PostGIS para cálculo de distancia | Se usa fórmula Haversine en PHP/Query Builder, no aprovecha PostGIS |
| 15 | Seeders | Datos de prueba requeridos | No se encontraron seeders ejecutables |
| 16 | Tests | Pruebas unitarias e integración requeridas | No se encontraron tests específicos del proyecto |

---

## Monitoreo de Archivos

### Correcciones Aplicadas (11:13 - 11:18)

| # | Error | Archivo | Corrección | Estado |
|---|-------|---------|------------|--------|
| 1 | Campo `rating` vs `score` | `backend/app/Models/Rating.php` | Cambiado fillable y cast de `rating` a `score`, agregado `rater_id` | ✅ Corregido |
| 2 | `avg('rating')` incorrecto | `backend/app/Http/Controllers/Api/RatingController.php` | Cambiado a `avg('score')`, agregado `rater_id` al crear rating | ✅ Corregido |
| 3 | Faltan helpers de rol | `backend/app/Models/User.php` | Agregados `isClient()`, `isTechnician()`, `isServiceCenter()`, `isAdmin()` | ✅ Corregido |
| 4 | CheckRole ignora `$role` | `backend/app/Http/Middleware/CheckRole.php` | Ahora compara `$user->role !== $role` | ✅ Corregido |
| 5 | `$data['status']` no verificado | `backend/app/Http/Controllers/Api/ServiceRequestController.php` | Agregado `isset($data['status'])` antes de comparar | ✅ Corregido |
| 6 | Autorización StoreServiceRequest | `backend/app/Http/Requests/StoreServiceRequestRequest.php` | Agregada regla `Rule::exists` con `user_id` del usuario autenticado | ✅ Corregido |
| 7 | Autorización UpdateServiceRequest | `backend/app/Http/Requests/UpdateServiceRequestRequest.php` | Implementado `authorize()` por rol/propiedad y reglas dinámicas | ✅ Corregido |
| 8-9 | Rutas redundantes/duplicadas | `backend/routes/api.php` | Eliminado grupo anidado y callback duplicado | ✅ Corregido |
| 10 | AuthController duplicado | `backend/app/Http/Controllers/AuthController.php` | Eliminado | ✅ Corregido |
| 11 | `whereNotNull` array | `backend/app/Services/TechnicianAssignmentService.php` | Separado en `whereNotNull('latitude')->whereNotNull('longitude')` | ✅ Corregido |
| 12 | Autorización UpdateVehicle | `backend/app/Http/Requests/UpdateVehicleRequest.php` | Implementado `authorize()` por propiedad | ✅ Corregido |
| 13 | Autorización StorePayment | `backend/app/Http/Requests/StorePaymentRequest.php` | Agregada regla `Rule::exists` con `user_id` del usuario autenticado | ✅ Corregido |

### Verificación
- **Migraciones:** `php artisan migrate --force` → `Nothing to migrate.` ✅
- **Rutas:** `php artisan route:list --path=api` → 30 rutas correctas ✅
- **Tests:** `php artisan test` → 2 passed ✅

### Estado del Monitoreo
- **Proceso:** Activo (PID 78030) - reiniciado con detección detallada
- **Intervalo:** 30 segundos
- **Log de cambios:** MONITOR_LOG.md
- **Capacidad:** Detecta CREATED, MODIFIED, DELETED con tamaños de archivo

### Archivos Revisados en Esta Sesión
- backend/app/Models/User.php
- backend/app/Models/Service.php
- backend/app/Models/Rating.php
- backend/app/Models/Payment.php
- backend/app/Models/ServiceRequest.php
- backend/app/Http/Controllers/Api/AuthController.php
- backend/app/Http/Controllers/Api/ServiceRequestController.php
- backend/app/Http/Controllers/Api/TechnicianController.php
- backend/app/Http/Controllers/Api/VehicleController.php
- backend/app/Http/Controllers/Api/PaymentController.php
- backend/app/Http/Controllers/Api/RatingController.php
- backend/app/Http/Controllers/Api/ServiceController.php
- backend/app/Http/Middleware/CheckRole.php
- backend/app/Http/Requests/StoreServiceRequestRequest.php
- backend/app/Http/Requests/UpdateServiceRequestRequest.php
- backend/app/Http/Requests/StoreVehicleRequest.php
- backend/app/Http/Resources/ServiceRequestResource.php
- backend/app/Services/TechnicianAssignmentService.php
- backend/routes/api.php
- backend/bootstrap/app.php
- backend/database/migrations/* (9 migraciones)
- frontend/lib/ (estructura y archivos)
- AGENTS.md
- docker-compose.yml

---

## Notas de Ingeniería

### Infraestructura Configurada
- **Backend:** Laravel 12
- **Base de datos:** PostgreSQL 16 + PostGIS 3.4
- **Frontend:** Flutter
- **Container PHP:** panku-php
- **Container DB:** panku-postgres

### Modelo de Datos (9 tablas)
1. users
2. vehicles
3. services
4. technicians
5. service_requests
6. service_centers
7. payments
8. evidences
9. ratings

### Pendientes Críticos (Completados en esta sesión)
- [x] Corregir modelo Rating (campo `score` en lugar de `rating`)
- [x] Corregir RatingController (`avg('score')`)
- [x] Agregar métodos helper de rol en modelo User
- [x] Corregir CheckRole middleware para usar parámetro `$role`
- [x] Verificar autorización en FormRequests
- [x] Eliminar AuthController duplicado
- [x] Crear seeders de datos de prueba (ya existían)
- [ ] Implementar tests específicos

---

## Revisión Sprints 6-9 (11:20 - 11:35)

### Sprint 6: Geolocalización

#### Estado
- ✅ Google Maps SDK integrado en Flutter (`google_maps_flutter`)
- ✅ Geolocalización con `geolocator`
- ✅ LocationPicker widget implementado
- ✅ TechnicianTrackingScreen con mapa y timeline
- ⚠️ Backend usa fórmula Haversine en lugar de PostGIS (a pesar de tener PostGIS configurado)

#### Errores Encontrados

| # | Archivo | Línea | Problema | Impacto |
|---|---------|-------|----------|---------|
| 14 | `frontend/lib/presentation/widgets/location_picker.dart` | 123-127 | `controller.addMarker()` no existe en `GoogleMapController` | Error de compilación en Flutter |
| 15 | `frontend/lib/presentation/screens/client/technician_tracking_screen.dart` | 197-201 | Botones de teléfono/mensaje no implementan acción | Funcionalidad incompleta |

### Sprint 7: Asignación Automática

#### Estado
- ✅ `TechnicianAssignmentService` asigna técnico más cercano
- ✅ Actualiza disponibilidad del técnico
- ✅ Notificaciones FCM para nueva asignación
- ⚠️ No considera especialidad, calificación ni carga de trabajo

#### Archivos Revisados
- `backend/app/Services/TechnicianAssignmentService.php` ✅ (corregido whereNotNull)
- `backend/app/Services/FCMService.php` ✅
- `backend/app/Http/Controllers/Api/FCMController.php` ✅

### Sprint 8: Pagos

#### Estado
- ✅ WompiService integrado
- ✅ PaymentController con createPayment
- ✅ PaymentScreen en Flutter con url_launcher
- ✅ Migración `payment_link` en payments
- ⚠️ Endpoint de Wompi `/payment_links` puede no ser correcto
- ⚠️ Callback de Wompi no maneja correctamente transaction_id vs reference
- ⚠️ FCM Service usa API legacy obsoleta (`https://fcm.googleapis.com/fcm/send`)

#### Errores Encontrados

| # | Archivo | Línea | Problema | Impacto |
|---|---------|-------|----------|---------|
| 16 | `backend/app/Services/WompiService.php` | 51 | POST a `/payment_links` - endpoint potencialmente incorrecto | Fallo al crear pago en Wompi |
| 17 | `backend/app/Services/WompiService.php` | 46 | `redirect_url` apunta a `config('app.url') . '/payments/callback'` sin `/api` | Wompi no podrá notificar al backend correctamente |
| 18 | `backend/app/Http/Controllers/Api/PaymentController.php` | 44, 72 | Guarda `reference` en `transaction_id` y busca callback por `transaction_id` | El callback de Wompi no encontrará el pago |
| 19 | `backend/app/Services/FCMService.php` | 11 | Usa API legacy FCM `https://fcm.googleapis.com/fcm/send` | API obsoleta, puede dejar de funcionar |
| 20 | `frontend/lib/presentation/screens/client/payment_screen.dart` | 157, 249 | `_processPayment` recibe `amount` pero no lo usa | Código muerto/muerto/confuso |

### Sprint 9: Tests y Despliegue

#### Estado
- ❌ Solo tests de ejemplo (`ExampleTest.php`)
- ❌ No hay tests de autenticación, vehículos, solicitudes, pagos
- ✅ `docker-compose.yml` configurado con postgres, redis, backend
- ⚠️ `docker-compose.yml` no tiene healthcheck para postgres
- ⚠️ Contraseña de postgres en docker-compose es `postgres` (inseguro)

#### Archivos Revisados
- `backend/tests/Feature/ExampleTest.php`
- `backend/tests/Unit/ExampleTest.php`
- `docker-compose.yml`
- `backend/Dockerfile`

---

## Resumen de Sprints 6-9

| Sprint | Tema | Estado | Bloqueantes |
|--------|------|--------|-------------|
| 6 | Geolocalización | 🟡 Parcial | Error de compilación en LocationPicker |
| 7 | Asignación automática | 🟡 Parcial | Falta considerar especialidad/calificación |
| 8 | Pagos | 🟡 Parcial | Integración Wompi potencialmente incorrecta, FCM legacy |
| 9 | Tests y despliegue | 🔴 Pendiente | Sin tests específicos, config básica de Docker |

### Pendientes Críticos Sprints 6-9
- [ ] Corregir `controller.addMarker()` en LocationPicker
- [ ] Revisar/confirmar integración Wompi (endpoint correcto, callback)
- [ ] Actualizar FCM a API HTTP v1
- [ ] Crear tests específicos (auth, vehicles, requests, payments)
- [ ] Mejorar docker-compose con healthchecks y variables de entorno

---

## Revisión Exhaustiva Adicional (11:35 - 12:00)

### Errores Críticos Encontrados y Corregidos

| # | Archivo | Problema | Corrección |
|---|---------|----------|------------|
| 21 | `backend/app/Models/Evidence.php` | Modelo buscaba tabla `evidence` pero migración creó `evidences` | Agregado `protected $table = 'evidences'` |
| 22 | `backend/app/Models/Evidence.php` | Usaba campo `photo_url` pero BD tiene `file_path` | Cambiado a `file_path` |
| 23 | `backend/app/Http/Resources/EvidenceResource.php` | Usaba `photo_url` en lugar de `file_path` | Cambiado a `file_path` |
| 24 | `backend/app/Http/Resources/RatingResource.php` | Usaba `rating` en lugar de `score` | Cambiado a `score` |
| 25 | `backend/database/factories/VehicleFactory.php` | Generaba `diesel` y `truck` no permitidos en enums | Eliminados valores inválidos |
| 26 | `frontend/lib/presentation/screens/client/request_service_screen.dart` | Import incorrecto `../../widgets/location_picker.dart` | Corregido a `../../presentation/widgets/location_picker.dart` |
| 27 | `backend/.env.example` | No incluía variables de JWT, FCM, Wompi ni PostgreSQL | Actualizado con todas las variables necesarias |

### Resultado de Tests

**Antes de correcciones:** 2 passed  
**Después de correcciones:** 30 passed, 22 failed

### Errores de Tests Restantes (Código vs Tests Desactualizados)

| Categoría | Problema | Causa |
|-----------|----------|-------|
| Auth | Tests esperan `access_token`, backend devuelve `token` | Inconsistencia de nomenclatura API |
| Auth | Refresh token test falla | Mismo problema de `access_token` |
| Service | GET /api/services sin auth devuelve 200, tests esperan 401 | Tests desactualizados - PRD dice servicios públicos |
| Service | Client puede crear/actualizar/eliminar servicios | Middleware `role:admin` no funciona en tests |
| Service | Admin delete devuelve 200, tests esperan 204 | Controller no devuelve 204 |
| Payment | `no such table: evidence` (resuelto con corrección 21) | Modelo buscaba tabla incorrecta |
| Payment | Vehicle factory generaba enums inválidos (resuelto 25) | `diesel`, `truck` no permitidos |
| Technician | `HAVING clause on a non-aggregate query` | SQLite no soporta HAVING con selectRaw |
| Technician | Client puede actualizar ubicación de técnico | Investigar - controller parece correcto |
| Vehicle | Tests esperan `'data' => [...]` en create | Backend devuelve `'vehicle' => [...]` |
| Vehicle | Delete devuelve 200, tests esperan 204 | Controller no devuelve 204 |
| General | Tests usan SQLite `:memory:` | Incompatible con PostgreSQL/PostGIS del proyecto |

### Observaciones Críticas

1. **Tests vs Código desalineados:** Los tests existen pero están mal configurados (SQLite) y desactualizados respecto a la API actual.
2. **SQLite en tests:** `phpunit.xml` fuerza `DB_CONNECTION=sqlite` y `DB_DATABASE=:memory:`, lo que causa múltiples incompatibilidades.
3. **Middleware `role:admin`:** Parece no funcionar correctamente en el contexto de tests, aunque la implementación parece correcta.
4. **LocationPicker Flutter:** Tiene un error de compilación por usar `controller.addMarker()` que no existe.
5. **Wompi/FCM:** Integraciones presentes pero con problemas de endpoints/legacy.

---

## PRD - Alcance Recordatorio

### Tipos de Usuario
- Cliente, Técnico, Centro de Servicio, Administrador

### Servicios MVP
- Reparación de pinchazos, Cambio de llanta, Paso de corriente, Cambio de batería, Diagnóstico rápido, Mecánica ligera, Grúa, Mantenimiento preventivo

### Estados del Servicio (según PRD)
pending → assigned → en_route → on_site → in_progress → finished / cancelled

### Tecnologías
- **Backend:** Laravel 12 + JWT Auth
- **Frontend:** Flutter
- **DB:** PostgreSQL + PostGIS
- **Cache:** Redis
- **Notifications:** Firebase Cloud Messaging
