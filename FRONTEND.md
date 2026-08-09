# Documentación Frontend — RoadAssist Colombia

> Documentación generada exclusivamente a partir del código fuente en `frontend/` (Dart, Flutter). Basada en `pubspec.yaml`, `lib/main.dart`, arquitectura clean, screens, providers, repositorios, modelos, widgets y tests.

---

## 1. Resumen

Aplicación móvil/web construida con **Flutter (Dart ≥ 3.0)**. Arquitectura Clean Architecture + Riverpod. Consumo de API REST mediante **Dio**. Navegación con **go_router**. Mapas con **flutter_map** (OpenStreetMap). Autenticación JWT persistida con **flutter_secure_storage`.

### Diagrama de flujo de autenticación JWT

```mermaid
sequenceDiagram
    participant Usuario
    participant App
    participant ApiClient
    participant Backend
    participant Storage

    Usuario->>App: Ingresa email/password
    App->>ApiClient: login()
    ApiClient->>Backend: POST /api/auth/login
    Backend-->>ApiClient: token + expires_in
    ApiClient->>Storage: guarda token
    ApiClient->>Backend: GET /api/auth/me
    Backend-->>ApiClient: User + technician
    ApiClient-->>App: AuthState.authenticated

    Note over App,Backend: Request posterior
    App->>ApiClient: petición autenticada
    ApiClient->>Backend: Authorization: Bearer <token>
    Backend-->>ApiClient: 401 (token expirado)
    ApiClient->>Backend: POST /api/auth/refresh
    Backend-->>ApiClient: nuevo token
    ApiClient->>Storage: actualiza token
    ApiClient->>Backend: reintenta petición original
    Backend-->>ApiClient: 200 OK
    ApiClient-->>App: datos

    Note over App,Backend: Logout
    App->>ApiClient: logout()
    ApiClient->>Backend: POST /api/auth/logout
    ApiClient->>Storage: clearToken()
    ApiClient-->>App: AuthState.unauthenticated
```

| Aspecto | Valor |
|---|---|
| Nombre del paquete | `roadassist` |
| Versión | `1.0.0+1` |
| SDK mínimo | 3.0.0 |
| Estado | Favor gestión `roadassist` versión `1.0.0+1` |
| Plataformas | Android, iOS, Web |
| Estado de red | Riverpod `2.4.9` |
| Render web | HTML (por defecto) |

### Dependencias principales (`pubspec.yaml`)

- `flutter_riverpod: ^2.4.9`
- `go_router: ^13.0.0`
- `dio: ^5.4.0`
- `shared_preferences: ^2.2.2`
- `geolocator: ^11.0.0`
- `flutter_local_notifications: ^16.3.0`
- `firebase_core: ^3.8.0`
- `firebase_messaging: ^15.1.0`
- `intl: ^0.18.1`
- `cached_network_image: ^3.3.1`
- `flutter_secure_storage: ^9.0.0`
- `json_annotation: ^4.8.1`
- `freezed_annotation: ^2.4.1`
- `equatable: ^2.0.5`
- `url_launcher: ^6.2.4`
- `flutter_map: ^7.0.2`
- `latlong2: ^0.9.1`

Dev-dependencies: `flutter_lints`, `build_runner`, `json_serializable`, `freezed`.

---

## 2. Arranque e inicialización

**`lib/main.dart`**

- `WidgetsFlutterBinding.ensureInitialized()` antes de async.
- **Web** (`kIsWeb`): NO se inicializa Firebase (solo para UI testing). Se loggea `Web platform detected - skipping Firebase initialization for UI testing`.
- **Nativo**: se llama `Firebase.initializeApp()` y `NotificationService().initialize()`. Si falla, se captura vía `try/catch` y se loggea (no bloquea arranque).
- Se envuelve la app en `ProviderScope` → `RoadAssistApp`.
- `RoadAssistApp` es un `ConsumerWidget` que retorna `MaterialApp.router` con:
  - `title`: `'RoadAssist Colombia'`
  - `theme`: `AppTheme.lightTheme`
  - `routerConfig`: `routerProvider` (go_router)
  - `debugShowCheckedModeBanner: false`

### Comandos (documentados en `AGENTS.md`)

```bash
cd frontend
flutter clean && flutter pub get        # tras cambiar dependencias
flutter run -d web-server --release --web-hostname=0.0.0.0 --web-port=8080
flutter analyze
flutter test
flutter test test/api_exception_test.dart # test específico
```

Limitación de entorno (según `AGENTS.md`): no hay Flutter en PATH, usar `$HOME/.flutter/flutter/bin/flutter`.

---

## 3. Configuración y constantes

### `lib/core/constants/api_constants.dart`

```dart
class ApiConstants {
  static String get baseUrl {
    if (kIsWeb) return 'http://localhost:8000/api';
    return 'http://10.0.2.2:8000/api';   // emulador Android → host
  }
  static const Duration timeout = Duration(seconds: 30);
}

class StorageKeys {
  static const String token = 'auth_token';
  static const String user  = 'user_data';
}
```

- **Web**: `http://localhost:8000/api`
- **Android (emulador)**: `http://10.0.2.2:8000/api`
- Timeout global: 30s (connect y receive).

---

## 4. Red y autenticación

### `lib/core/network/api_client.dart` — `ApiClient`

Cliente wrapper sobre **Dio**. Singleton por `Provider`.

BaseOptions:
- `baseUrl`: `ApiConstants.baseUrl`
- `connectTimeout` / `receiveTimeout`: 30s
- Headers por defecto:
  - `Content-Type: application/json`
  - `Accept: application/json`
  - `Cache-Control: no-cache, no-store, must-revalidate`

**Interceptor de request**: lee token desde `FlutterSecureStorage` (`StorageKeys.token`) y agrega `Authorization: Bearer <token>` si existe.

**Interceptor de error (401)**:
1. Si la respuesta es 401 y la ruta no es `/auth/login` ni `/auth/refresh`:
2. Llama a `_tryRefreshToken()` → `POST /auth/refresh` con el token actual.
3. Si refresca OK, guarda nuevo token y **reintenta el request original** con `dio.fetch(requestOptions)`.
4. Si el refresh falla, **borra el token** y propaga el error (lo que deriva en logout/navigation a `/login`).
5. `_isRefreshing` evita reentrancia concurrente.

Métodos expuestos:
- `setToken(String)`, `clearToken()`, `getToken(): Future<String?>`
- `get`, `post`, `put`, `patch`, `delete` con `(path, {data, queryParameters})`.

### `lib/core/network/api_exception.dart` — `ApiException`

`implements Exception` con `message` y `statusCode?`. Factory `fromDioError(DioException)` que mapea:

| `DioExceptionType` | Mensaje (`ApiException.message`) |
|---|---|
| `connectionTimeout` / `sendTimeout` / `receiveTimeout` | `"Tiempo de conexión agotado. Verifique su internet."` |
| `connectionError` | `"Sin conexión al servidor. Verifique su internet."` |
| `badResponse` | Prioriza `data['error']`; luego primer valor de `data['errors']` (Laravel 422); luego `data['message']`; default `"Error del servidor ($status)"` |
| `cancel` | `"Solicitud cancelada."` |
| `unknown` | `"Error inesperado. Intente nuevamente."` |
| default | `"Error de conexión. Intente nuevamente."` |

`toString()` retorna `message`.

### `lib/core/services/notification_service.dart` — `NotificationService`

Singleton (`factory` + `_internal`). Usa `firebase_messaging`.

- `initialize({onMessageReceived})`: solicita permisos (`alert`, `badge`, `sound`), escucha `onMessage` (foreground), `onMessageOpenedApp` (tap), y registra handler de background.
- `getToken(): Future<String?>` (null si no inicializado).
- `onTokenRefresh: Stream<String?>` (vacío si no inicializado).
- `parseNotificationData(RemoteMessage)` → `{id, title, body, data, timestamp}`.
- Handler de background `_handleBackgroundMessage` con `@pragma('vm:entry-point')`.
- Función top-level `firebaseMessagingBackgroundHandler` (también `vm:entry-point`).

**Web**: se omite inicialización desde `main.dart` (`kIsWeb`). En plataformas nativas, si no hay `google-services.json`/`GoogleService-Info.plist`, la inicialización falla pero es no-bloqueante.

---

## 5. Arquitectura y capas

```
lib/
├── main.dart
├── core/
│   ├── constants/api_constants.dart
│   ├── network/
│   │   ├── api_client.dart
│   │   └── api_exception.dart
│   └── services/notification_service.dart
├── data/
│   ├── models/   (User, Vehicle, Service, ServiceRequest, Technician, Payment, Rate)
│   └── repositories/ (Auth, Vehicle, Service, ServiceRequest, Technician, Payment, Rate)
└── presentation/
    ├── providers/ (auth, router, service, rate)
    ├── screens/
    │   ├── auth/        (LoginScreen, RegisterScreen)
    │   ├── client/      (HomeScreen, RequestServiceScreen, RequestDetailScreen,
    │   │                 MyVehiclesScreen, TechnicianTrackingScreen, PaymentScreen)
    │   ├── technician/  (TechnicianHomeScreen, TechnicianRequestDetailScreen)
    │   ├── service_center/ (ServiceCenterHomeScreen)
    │   └── admin/       (AdminHomeScreen, AdminServicesScreen,
    │                      AdminUsersScreen, AdminTariffsScreen)
    ├── themes/app_theme.dart
    └── widgets/ (location_picker, status_badge, empty_state,
                  section_header, metric_card)
```

---

## 6. Modelos de datos (`lib/data/models`)

Todos implementan un factory `fromJson(Map<String, dynamic>)` (excepto los que se indican). Fecha → `DateTime.parse` como string ISO.

### `User`
Campos: `id:int`, `name:String`, `email:String`, `phone:String?`, `role:String`, `photo:String?`, `address:String?`, `document:String?`, `technicianId:int?` (desde `json['technician']['id']`), `technicianAvailability:bool?` (desde `json['technician']['availability'] ?? false`), `createdAt:DateTime?`.

Getters: `isClient`, `isTechnician`, `isServiceCenter`, `isAdmin`.

`toJson()` expone `id`, `name`, `email`, `phone`, `role`, `photo`, `address`, `document` (NO `technicianId`).

### `Vehicle`
`id`, `brand`, `model`, `year:int`, `plate`, `fuelType`, `vehicleType`, `createdAt`.

`toJson()` expone `brand, model, year, plate, fuel_type, vehicle_type` (no `id`).

Getter: `displayName => '$brand $model ($year)'`.

### `Service`
`id`, `name`, `description?`, `basePrice:double` (vía `double.parse`), `durationMinutes:int` (default 30 si null), `isActive:bool` (default true), `createdAt`.

### `ServiceRequest` (extends `Equatable`)
`id, userId, vehicleId, serviceId, technicianId?, latitude:double, longitude:double, status, notes?, totalPrice:double?, scheduledAt?, finishedAt?, createdAt?, vehicle?, service?, technician?, user?, payment?`.

Constantes estáticas de estado: `statusPending`, `statusAssigned`, `statusOnWay`, `statusOnSite`, `statusInProgress`, `statusFinished`, `statusCancelled`.

Getter `statusDisplayName` → `'Pendiente'`, `'Asignado'`, `'En camino'`, `'En sitio'`, `'En proceso'`, `'Finalizado'`, `'Cancelado'`.

`props` (Equatable): `[id, userId, vehicleId, serviceId, technicianId, latitude, longitude, status, notes, totalPrice, scheduledAt, finishedAt, createdAt]` — **NO incluye relaciones** (`vehicle`, `service`, etc.).🔠

`toJson()` expone `vehicle_id, service_id, latitude, longitude, notes, scheduled_at`.

### `Technician`
`id, userId, specialty?, availability:bool (default true), latitude?, longitude?, rating:double (default 0), user?, createdAt?`. Solo `fromJson` (no `toJson`).

### `Payment`
`id, serviceRequestId, method, amount:double, status, transactionId?, paymentLink?, paymentGateway (default 'wompi'), createdAt?`.

Constantes de método: `methodPse`, `methodDebitCard`, `methodCreditCard`, `methodNequi`, `methodDaviplata`, `methodCash`.
Constantes de estado: `statusPending`, `statusCompleted`, `statusFailed`, `statusRefunded`.
Getter `methodDisplayName` → `'PSE'`, `'Tarjeta Débito'`, `'Tarjeta Crédito'`, `'Nequi'`, `'Daviplata'`, `'Efectivo'`.

### `Rate`
`id, serviceId, serviceName? (desde json['service']['name']), basePrice, perKmPrice, perHourPrice, nightSurchargePct, weekendSurchargePct, active:bool (default true), effectiveFrom?`. Solo `fromJson`. Todos los precios casteados a `double` (con default 0).

---

## 7. Repositorios (`lib/data/repositories`)

Todos reciben un `ApiClient` y delegan a los endpoints HTTP. Convención: las respuestas pueden venir como `{ "data": [...] }` o como array directo, por lo que se usa `response.data['data'] ?? response.data` en listados; y `response.data['<key>']['data'] ?? response.data['<key>']` en objetos individuales.

### `AuthRepository`
- `login(email, password)` → `POST /auth/login`, retorna `Map<String, dynamic>` (token).
- `register({name, email, password, phone, role='client'})` → `POST /auth/register` enviando `password_confirmation`. Retorna `Map`.
- `logout()` → `POST /auth/logout` + `clearToken()`.
- `getMe()` → `GET /auth/me` → `User.fromJson`.
- `refreshToken()` → `POST /auth/refresh`, actualiza token y retorna `String`.
- `forgotPassword(email)` → `POST /auth/forgot-password`.
- `updateFcmToken(token)` → `POST /fcm/update-token`.
- `getUsers()` → `GET /users` → `List<Map<String, dynamic>>` (desde `data`).
- `updateUserRole(userId, role)` → `PUT /users/$userId/role`.

### `VehicleRepository`
- `getVehicles()` → `GET /vehicles`.
- `getVehicle(id)` → `GET /vehicles/$id`.
- `createVehicle(Vehicle)` → `POST /vehicles` (body: `vehicle.toJson()`).
- `updateVehicle(id, Vehicle)` → `PUT /vehicles/$id`.
- `deleteVehicle(id)` → `DELETE /vehicles/$id`.

### `ServiceRepository`
- `getServices()` → `GET /services`.
- `getService(id)` → `GET /services/$id`.
- `createService({name, description, basePrice, durationMinutes=30, isActive=true})` → `POST /services`.
- `updateService(id, {campos opcionales})` → construye body solo con campos no null → `PUT /services/$id`.
- `deleteService(id)` → `DELETE /services/$id`.

### `ServiceRequestRepository`
- `getRequests()` → `GET /requests`.
- `getRequest(id)` → `GET /requests/$id`.
- `createRequest({vehicleId, serviceId, latitude, longitude, notes, scheduledAt})` → `POST /requests`.
- `updateRequest(id, Map<String, dynamic>)` → `PUT /requests/$id`.
- `acceptRequest(id)` → `POST /requests/$id/accept`.
- `cancelRequest(id)` → `PUT /requests/$id` con body `{'status':'cancelled'}`.

### `TechnicianRepository`
- `getTechnicians()` → `GET /technicians`.
- `getNearbyTechnicians({latitude, longitude, radius=50})` → `GET /technicians/nearby` (query params).
- `updateLocation(technicianId, latitude, longitude)` → `PUT /technicians/$id/location`.
- `updateStatus(technicianId, availability)` → `PUT /technicians/$id/status`.

### `PaymentRepository`
- `createPayment({serviceRequestId, method, paymentGateway='wompi'})` → `POST /payments`. Retorna `{'payment': Payment, 'payment_link': String?}`.
- `getPayment(id)` → `GET /payments/$id`.

### `RateRepository`
- `getRates()` → `GET /rates`.
- `createRate(Map)` → `POST /rates`.
- `updateRate(id, Map)` → `PUT /rates/$id`.
- `deleteRate(id)` → `DELETE /rates/$id`.
- `calculateRate({rateId, distanceKm, estimatedHours, isNight=false, isWeekend=false})` → `POST /rates/calculate` → `double` (toma `data.total_price`).

---

## 8. Providers (Riverpod)

### `lib/presentation/providers/auth_provider.dart`

Providers de repositorios (todos `Provider`):
- `apiClientProvider` → `ApiClient()` (nuevo por lectura).
- `authRepositoryProvider`, `vehicleRepositoryProvider`, `serviceRepositoryProvider`, `serviceRequestRepositoryProvider`, `technicianRepositoryProvider`, `paymentRepositoryProvider`.

> Nota: `authStateProvider` referencia `notificationServiceProvider` antes de su declaración en el archivo. Riverpod resuelve por lazy, funcional pero **orden de declaración invertido**.

`notificationServiceProvider` → `NotificationService()` (factory singleton interno).

**`authStateProvider`** = `StateNotifierProvider<AuthNotifier, AuthState>`.

`AuthState` (immutable con `copyWith`):
- `user: User?`
- `isLoading: bool` (default false)
- `isAuthenticated: bool` (default false)
- `error: String?` (se reemplaza, no se acumula)

`AuthNotifier`:
- En el constructor ejecuta `_checkAuth()` y `_setupFcmTokenRefresh()`.
- `_checkAuth()`: si hay token en storage, llama `getMe()` y marca `isAuthenticated=true`. Si falla, borra el token.
- `_setupFcmTokenRefresh()`: escucha `onTokenRefresh` y llama `updateFcmToken`.
- `_registerFcmToken()`: tras login/register, obtiene token FCM y lo envía al backend.
- `login(email, password)`: `AuthRepository.login` → guarda token → `getMe()` → actualiza state → `_registerFcmToken()`. Retorna `bool`.
- `register({name, email, password, phone, role='client'})`: igual que login pero con `register`. Retorna `bool`.
- `logout()`: `AuthRepository.logout()` → `state = AuthState()`.

### `lib/presentation/providers/router_provider.dart`

`routerProvider` = `Provider<GoRouter>`. Mira `authStateProvider`.

- `initialLocation: '/login'`.
- `redirect`: si no autenticado y no está en `/login` o `/register` → `/login`. Si autenticado y está en `/login` o `/register` → `/`.
- Rutas:

| Path | Pantalla | Notas |
|---|---|---|
| `/login` | `LoginScreen` | |
| `/register` | `RegisterScreen` | |
| `/` | depende de `user.role` | `technician` → TechnicianHomeScreen, `service_center` → ServiceCenterHomeScreen, `admin` → AdminHomeScreen, default → HomeScreen (client). Si `user==null`, HomeScreen. |
| `/request-service` | `RequestServiceScreen` | |
| `/request/:id` | `RequestDetailScreen(requestId: int.parse)` | |
| `/vehicles` | `MyVehiclesScreen` | |
| `/technician/request/:id` | `TechnicianRequestDetailScreen` | |
| `/admin/services` | `AdminServicesScreen` | |
| `/admin/tariffs` | `AdminTariffsScreen` | |
| `/admin/users` | `AdminUsersScreen` | |
| `/track/:id` | `TechnicianTrackingScreen` | |
| `/payment/:id` | `PaymentScreen` | |

### `lib/presentation/providers/service_provider.dart`

- `servicesProvider` = `FutureProvider<List<Service>>` → `getServices()`.
- `vehiclesProvider` = `FutureProvider<List<Vehicle>>` → `getVehicles()`.
- `serviceRequestsProvider` = `StateNotifierProvider<ServiceRequestsNotifier, AsyncValue<List<ServiceRequest>>>`.

**`ServiceRequestsNotifier`**:
- Inicial state: `AsyncValue.loading()`. Llama `loadRequests()` en el constructor.
- `loadRequests()`: si ya hay datos previos, refresca manteniendo datos y solo loguea errores; si no, pasa por `loading` y luego `data` o `error`.
- `refreshRequest(id)`: obtiene solo esa request (`getRequest(id)`) y reemplaza en la lista actual (sin pasar por loading).
- `acceptRequest(id)`: llama a `acceptRequest` del repo y reemplaza el item. Retorna `ServiceRequest?`.
- `createRequest({...})`: crea y luego `loadRequests()`. Retorna `ServiceRequest?`.
- `cancelRequest(id)`: PUT cancelado y luego `loadRequests()`. Retorna `bool`.
- `updateStatus(id, status)`: PUT `{'status': status}` y reemplaza el item con la respuesta. Retorna `bool`.
- `silentRefresh()`: `getRequests()` y reemplaza `state` con `AsyncValue.data`.captura errores con `debugPrint`.

### `lib/presentation/providers/rate_provider.dart`

- `rateRepositoryProvider` → `RateRepository(apiClientProvider)`.
- `ratesProvider` = `FutureProvider<List<Rate>>` → `getRates()`.

### Providers definidos dentro de screens (locales)
- `my_vehicles_screen.dart`: redefine `vehiclesProvider` (mismo nombre, archivo distinto) → posible shadowing si se importa ambos.
- `admin_services_screen.dart`: `serviceRepositoryProvider` (local) y `adminServicesProvider`.
- `admin_users_screen.dart`: `adminUsersProvider` → `AuthRepository.getUsers()`.
- `admin_tariffs_screen.dart`: `servicesListProvider` → `getServices()`.

---

## 9. Tema

### `lib/presentation/themes/app_theme.dart`

`AppColors` (constantes):
- `primary = 0xFF085FFF`
- `primaryLight = 0xFFE3F2FD`
- `secondary = 0xFFFF6F00`
- `secondaryLight = 0xFFFFF3E0`
- `success = 0xFF2E7D32`
- `danger = 0xFFC62828`
- `warning = 0xFFF9A825`
- `surface = 0xFFFAFAFA`
- `card = Colors.white`
- `textPrimary = 0xFF212121`
- `textSecondary = 0xFF757575`
- `divider = 0xFFEEEEEE`

`AppTheme.lightTheme`:
- `useMaterial3: true`, `scaffoldBackgroundColor: surface`.
- `ColorScheme.fromSeed(seedColor: primary, brightness: light)`.
- AppBar: `centerTitle:false`, elevation 0, fondo `surface`, tipografía 20 / `w600`.
- Card: elevation 0, border radius 16, margin 0.
- Inputs: filled, fillColor blanco, radius 12, focused border `AppColors.primary` width 2, error border `danger`.
- ElevatedButton: full width, height 52, radius 12, elevation 0, bg `primary`, texto blanco 16/w600.
- OutlinedButton: full width, border `primary` 1.5.
- TextButton: foreground `primary`.
- Chip: radius 8, sin side.
- Divider: color `divider`, thickness 1, space 1.
- FAB: bg `secondary`, foreground blanco, elevation 2, radius 16.
- BottomSheet: radius top 24, `showDragHandle: true`.
- ListTile: padding `horizontal 16, vertical 4`.
- SnackBar: floating, radius 12.

---

## 10. Rutas y navegación por rol

| Rol | Pantalla Home |
|---|---|
| `client` (default) | `HomeScreen` |
| `technician` | `TechnicianHomeScreen` |
| `service_center` | `ServiceCenterHomeScreen` |
| `admin` | `AdminHomeScreen` |

El redirect del `GoRouter` garantiza que sin sesión -> `/login`.

---

## 11. Widgets reutilizables (`lib/presentation/widgets`)

### `StatusBadge`
Widget + métodos estáticos:
- `getColor(status)` → retornos por valor de estado (ver tabla `status_badge.dart:11-29`).
- `getLabel(status)` → `'Pendiente'`, `'Asignado'`, `'En camino'`, `'En sitio'`, `'En proceso'`, `'Finalizado'`, `'Cancelado'`.
- `getIcon(status)` → `schedule_rounded`, `person_pin_rounded`, `directions_car_rounded`, `location_on_rounded`, `build_rounded`, `check_circle_rounded`, `cancel_rounded`, default `help_outline_rounded`.

Render: contenedor con color a 12% opacidad, icono + texto, variantes `small` (padding 8/4, font 11) o normal (padding 12/6, font 13).

### `EmptyState`
Props: `icon`, `title`, `subtitle?`, `actionLabel?`, `onAction?`. Caja circular de 96 con fondo `primary.withOpacity(0.08)` e icono 48. Opcional botón `ElevatedButton.icon` si hay `actionLabel` y `onAction`.

### `SectionHeader`
Fila con `title` (18/w700, `textPrimary`) y opcional `TextButton` (si `actionLabel` y `onAction`), foreground `primary`, padding cero.

### `MetricCard`
`Expanded` con contenedor de fondo `color.withOpacity(0.08)` y radius 12. Icono 24, valor 22/w700, label 11/textSecondary.

### `LocationPicker`
StatefulWidget con `flutter_map` + `latlong2` + `geolocator`.

Props: `initialLatitude?`, `initialLongitude?`, `technicians: List<Technician> = []`, `onLocationSelected(double, double)`, `showTechnicians: bool = false`.

- Centro default: `LatLng(4.7110, -74.0721)`.
- Tile: `https://tile.openstreetmap.org/{z}/{x}/{y}.png`, `userAgentPackageName: 'com.roadassist.app'`.
- `MapOptions.onTap` → actualiza `_selectedLocation` y dispara `onLocationSelected`.
- Marcadores: azul (selección) y verdes (técnicos, si `showTechnicians`).
- FABs: "mi ubicación" (geolocaliza y mueve el mapa) y "centrar" (si hay selección).
- Barra inferior con coordenadas a 6 decimales.

---

## 12. Pantallas — detalle por rol

### 12.1 Auth

#### `LoginScreen` (`auth/login_screen.dart`)
`ConsumerStatefulWidget`. Form con `email` y `password` (valida que no esté vacío y que el correo contenga `@`). Toggle `obscurePassword`. Muestra bloque de error `'Credenciales inválidas'` si `authState.error != null`. Botón `ElevatedButton` con spinner en `isLoading`. Link inferior a `/register`. Logo `assets/images/logo_principal.png` (height 120).

#### `RegisterScreen` (`auth/register_screen.dart`)
`ConsumerStatefulWidget`. Campos: `name`, `email`, `phone` (opcional), `password` (min 6), `confirmPassword` (coincidencia). AppBar con back a `/login`. Logo `assets/images/icon_color.png` (height 80). Llama `authStateProvider.notifier.register(...)` sin `role` (default `client`). En caso de error muestra `'Error al registrar. Intente nuevamente.'`.

---

### 12.2 Cliente

#### `HomeScreen` (`client/home_screen.dart`)
`ConsumerStatefulWidget` + `WidgetsBindingObserver`. **Polling 5s** con `Timer.periodic` y `silentRefresh()`; se pausa en `paused`/`inactive` y reanuda en `resumed` (con refresh inmediato).also`_pollTick()` en `initState` para refresco inicial. SnackBar `'Tus solicitudes han sido actualizadas'` si cambiaron los estados.

Contenido:
- AppBar con avatar inicial del nombre, saludo `'Hola, {primer_nombre}'`, logout.
- Card gradiente azul con CTA `'Solicitar servicio'` → `/request-service`.
- Indicador `'En tiempo real'` (punto verde).
- Quick actions: `'Mis Vehículos'` → `/vehicles`, `'Mis Solicitudes'` (sin acción).
- Lista `'Solicitudes recientes'` (top 5) usando `StatusBadge`/`EmptyState`.

#### `RequestServiceScreen` (`client/request_service_screen.dart`)
`ConsumerStatefulWidget`. Alterna entre lista y mapa (`_showMap`). Al iniciar pide ubicación con `Geolocator` (o fallback Bogotá 4.7110/-74.0721). Lista vehículos (`RadioListTile`), servicios (`RadioListTile` con precio y duración), notas (multiline). Validaciones por SnackBar antes de crear. Crea y navega a `/request/${request.id}`. Usa `LocationPicker` cuando `_showMap=true`.

#### `RequestDetailScreen` (`client/request_detail_screen.dart`)
`ConsumerWidget` con `requestId`. Obtiene la request de `serviceRequestsProvider` (firstWhere, lanza excepción si no existe). Card con info, timeline de estados hardcodeado (`Solicitud creada`, `Técnico asignado`, `En camino`, `En sitio`, `Servicio terminado`), botones condicionales:
- `Seguir técnico en tiempo real` → `/track/{id}` (si hay técnico y status en `assigned|on_way|on_site|in_progress`).
- `Cancelar solicitud` (confirmación) → `cancelRequest` (si `pending|assigned`).
- `Proceder al pago` → `/payment/{id}` (si `finished` y `payment == null`).

`_StatusChip` propio (local) con colores por status.

#### `MyVehiclesScreen` (`client/my_vehicles_screen.dart`)
`ConsumerStatefulWidget`. **Redefine `vehiclesProvider`** en este archivo. CRUD local: bottom sheetForm con marca, modelo, año (valida 1900-2030), placa, fuel_type (gasoline/electric/hybrid), vehicle_type (car/motorcycle). `FloatingActionButton` para crear. Popup menu editar/eliminar. Invalida `vehiclesProvider` tras cambios.

#### `TechnicianTrackingScreen` (`client/technician_tracking_screen.dart`)
`ConsumerStatefulWidget`. **Polling 5s** con `refreshRequest(widget.requestId)`; cancela timer cuando status `finished` o `cancelled`. Usa `serviceRequestsProvider.select(...)` para obtener solo la request relevante (reactividad granular). `FlutterMap` con `MarkerLayer`: marcador azul (cliente), marcador verde (técnico si tiene lat/lng). Tiles OSM. AppBar con botón refresh manual. Card inferior con timeline de estados. Card del técnico con avatar inicial, especialidad, rating, botones (no implementados) de teléfono/mensaje.

#### `PaymentScreen` (`client/payment_screen.dart`)
`ConsumerStatefulWidget` con `requestId`. Si la request tiene `payment != null` muestra estado (`completed`/`pending`/`failed`/`refunded`). Si no, muestra resumen (servicio, vehículo, técnico, precio, materiales adicionales si `totalPrice > basePrice`) y selector de método de pago (`PSE`, `Tarjeta de Crédito`, `Tarjeta de Débito`, `Nequi`, `Daviplata`, `Efectivo`). Botón `Pagar $X` → `paymentRepositoryProvider.createPayment` → si hay `payment_link`, usa `url_launcher` con `LaunchMode.externalApplication`. Invalida `serviceRequestsProvider`.

---

### 12.3 Técnico

#### `TechnicianHomeScreen` (`technician/technician_home_screen.dart`)
`ConsumerStatefulWidget` + `WidgetsBindingObserver`. **Polling 5s** con `silentRefresh()`. SnackBar `'Nueva solicitud disponible'` si aparecen nuevos IDs pending sin técnico. AppBar con logo `icon_black.png`, avatar, nombre, estado de disponibilidad (punto verde/gris), botones refresh y logout. Métricas: `'Disponibles'`, `'En proceso'`, `'Hechos'` (calculadas desde `requestsAsync`). Chips de acción: `Ubicación` (geolocalize + `updateLocation`) y `Desactivar`/`Activar` (toggle `availability`). Secciones:
- `'Solicitudes disponibles'`: filtra `status==pending && technicianId==null` con botón `Aceptar` (loading por id).
- `'Mis solicitudes'`: filtra `technicianId==user.technicianId && status en {assigned,on_way,on_site,in_progress}`.

#### `TechnicianRequestDetailScreen` (`technician/technician_request_detail_screen.dart`)
`ConsumerStatefulWidget`. Usa `select` para escuchar una sola request. Card con datos del cliente, teléfono, vehículo, ubicación, notas, precio. Sección `'Actualizar Estado'` con botones condicionales por estado actual:
- `assigned` → botón `'Iniciar camino'` (on_way)
- `on_way` → botón `'Llegué al sitio'` (on_site)
- `on_site` → botón `'Iniciar trabajo'` (in_progress)
- `in_progress` → botón `'Finalizar servicio'` (finished)

Si no hay botones muestra mensaje `Esta solicitud está $currentStatus`. Loading state por botón (`_loadingStatus`). Sección `'Evidencias del servicio'` con botones `'Antes'`/`'Después'` (**no implementados**).

---

### 12.4 Centro de servicio

#### `ServiceCenterHomeScreen` (`service_center/service_center_home_screen.dart`)
`ConsumerWidget`. Dashboard que muestra Card de usuario `'Taller verificado'`, estadísticas **hardcodeadas** (Técnicos: 3, Pendientes: 5, Ingresos: $1.2M), quick actions (sin acción), lista `'Servicios del día'` desde `serviceRequestsProvider` (top 5), y métricas **hardcodeadas** (Servicios 45, Calificación 4.8, Tiempo 32 min). AppBar con logout.

---

### 12.5 Admin

#### `AdminHomeScreen` (`admin/admin_home_screen.dart`)
`ConsumerWidget`. GridView 2 columnas con tarjetas:
- `Usuarios` → `/admin/users`
- `Servicios` → `/admin/services`
- `Tarifas` → `/admin/tariffs`
- `Ciudades`, `Reportes`, `Configuración` → SnackBar `'Próximamente'` con badge `'Próximamente'` (amber 700).

Sección `'Actividad Reciente'` con top 10 de `serviceRequestsProvider`.

#### `AdminServicesScreen` (`admin/admin_services_screen.dart`)
`ConsumerStatefulWidget`. Define `serviceRepositoryProvider` local y `adminServicesProvider`. CRUD de servicios vía bottom sheet con nombre, descripción, precio, duración (default 30), activo. FAB para crear. Invalida `adminServicesProvider` tras cambios. Cards con badge `Activo`/`Inactivo` y botones editar/eliminar.

#### `AdminUsersScreen` (`admin/admin_users_screen.dart`)
`ConsumerStatefulWidget`. Provider `adminUsersProvider` → `getUsers()`. Lista usuarios en Cards con avatar coloreado por rol, chips de rol y botón `'Cambiar rol'` (deshabilitado si es el usuario actual, muestra `'Tu rol'`). Bottom sheet `'Cambiar rol de {name}'` con opciones `client`, `technician`, `service_center` (no incluye admin). Llama `updateUserRole` y invalida provider.

#### `AdminTariffsScreen` (`admin/admin_tariffs_screen.dart`)
`ConsumerWidget`. Define `servicesListProvider`. Lista tarifas en `_RateCard` con chips (Base, km, h, Noche, Fin de semana). FAB + para nueva tarifa. Bottom sheetForm `_RateFormSheet` (`ConsumerStatefulWidget`):
- Dropdown de servicio (requerido).
- Campos: precio base (requerido), recargo/km, recargo/h, recargo nocturno (%), recargo fin de semana (%) — todos `FilteringTextInputFormatter.digitsOnly`.
- Switch `Activa`.
- Botonera `Cancelar`/`Guardar` (loading).

Validación de form: precio base no vacío y numérico ≥ 0. Llama a `createRate`/`updateRate` según `widget.rate == null` o no. Diálogo de confirmación para eliminar.

---

## 13. Assets

`pubspec.yaml` declara `assets/images/`. Assets de marca referenciados en pantallas:
- `assets/images/logo_principal.png` (Login)
- `assets/images/icon_color.png` (Register)
- `assets/images/icon_white.png` (HomeScreen cliente)
- `assets/images/icon_black.png` (TechnicianHomeScreen)

Web: `web/favicon.png`, `web/icons/`, `web/manifest.json`, `web/index.html`, `web/llms.txt`, `web/robots.txt` (ver doc de Branding en `AGENTS.md`).

---

## 14. Tests (`frontend/test/`)

3 archivos:

1. `widget_test.dart` — test widget básico (1 test según AGENTS.md).
2. `api_exception_test.dart` — 7 tests cubriendo `ApiException.fromDioError` para cada `DioExceptionType` y formatos de respuesta (`error`, `errors`, `message`).
3. `service_request_model_test.dart` — 4 tests cubriendo `ServiceRequest.fromJson` (status, numeric parse, relations, `statusDisplayName`).

Total: 12 tests (según AGENTS.md).

Configuración lint: `analysis_options.yaml` incluye `package:flutter_lints/flutter.yaml`, sin reglas custom.

---

## 15. CI/CD

Según AGENTS.md:
- `.github/workflows/frontend.yml` ejecuta `flutter analyze` + `flutter test` en cada PR/push a `frontend/**`.
- Bloquea merge si fallan los checks.

---

## 16. Notas y limitaciones (basadas en el código)

- **Firebase/FCM** solo se inicializa en plataformas nativas; web queda sin push notifications. La inicialización fallida no bloquea la app.
- **`flutter_secure_storage`** en web usa `localStorage` por debajo;存储 seguro depende del browser.
- **`payment_gateway`** del `StorePaymentRequest` admite `mercadopago`, pero el frontend (`PaymentRepository`) siempre envía `'wompi'` como default y la UI no expone selector de gateway.
- **`refreshTechnician`** y **notifications** (FCM) dependen del backend; el frontend solo refresca estados por polling o al recibir cambios del API.
- **`TechnicianRequestDetailScreen`** no implementa subida de evidencias (`'Antes'`/`'Después'` son placeholders).
- **`ServiceCenterHomeScreen`** tiene métricas y counts **hardcodeadas**; no consume endpoints específicos de centro de servicio.
- **`AdminUsersScreen._showRoleSelector`** excluye el rol `admin` del selector — el frontend no permite ascender a admin desde la UI (solo degradar a client/technician/service_center).
- **`routerProvider`** no tiene guardas de rol por ruta: rutas `/admin/*` no se protegen en cliente; el backend rechaza con 403 si no es admin.
- **`vehiclesProvider`** está declarado en `service_provider.dart` y redeclarado en `my_vehicles_screen.dart` (mismo nombre, archivos distintos). Si ambos comparten el namespace en una importación, Riverpod arroja error; en la práctica cada screen importa el suyo local. Es un **olor de diseño**.
- **`ServiceRequest.props`** (Equatable) excluye relaciones, por lo que cambios en `vehicle`/`service`/etc. no disparan rebuilds vía `select`; sí cambia si se actualizan los campos徒步.
- **URLs hardcoded** de OSM en `LocationPicker` y `TechnicianTrackingScreen`; el `userAgentPackageName` es `'com.roadassist.app'`.
- **Rate limiting**: el `ApiClient` no adjunta cliente HTTP custom; Dio usa el default. La compresión del backend (gzip/br) la maneja Dio automáticamente vía `Accept-Encoding`.
- **`AguaConstants` y HTTP/2**: no especificado en la fuente.

---

## 17. Inconsistencias detectadas

1. **`notificationServiceProvider` se referencia antes de declararse** en `auth_provider.dart` (línea 40 `ref.read(notificationServiceProvider)` vs línea 48 `final notificationServiceProvider = ...`). Riverpod lo permite por lazy, pero el orden es confuso.
2. **`vehiclesProvider` duplic**: definido en `presentation/providers/service_provider.dart` y redeclarado en `presentation/screens/client/my_vehicles_screen.dart` con el mismo nombre. Si se importan ambos archivos en un tercero, hay conflicto de nombres (los Providers son valores top-level).
3. **`PaymentModel.toJson()`** expone `service_request_id`, `method`, `payment_gateway` pero **no** `amount` ni `status`; el backend las asigna. El `Payment.fromJson` las espera en la respuesta. Consistencia parcial.
4. **`ServiceRequest.props`** (Equatable) **no incluye relaciones** (`vehicle`, `service`, `technician`, `user`, `payment`); si el backend devuelve la misma request con relaciones cargadas distintas, `select` no detectará el cambio y no se reconstruirá. Inconsistencia entre modelo de reactividad y datos serializados.
5. **`ServiceRequestModel.statusDisplayName`** traduce estados a español, pero `StatusBadge.getLabel` y los `_StatusChip` locales (en `RequestDetailScreen` y `TechnicianTrackingScreen`) los duplican en español. Triplicación de lógica.
6. **`AdminUsersScreen`** no expone `admin` en el selector, lo que impide ascender a admin desde la UI aunque el backend lo permite; posibles inconsistencias UX/backend.
7. **`ServiceCenterHomeScreen`** muestra campos y métricas **hardcodeados** (`'Técnicos': 3`, etc.), lo que no refleja datos reales; la API no expone endpoints de service_center específicos documentados.
8. **`main.dart`** no inicializa Firebase en web, pero `NotificationService.initialize` se invoca en nativo sin pasar `onMessageReceived`; las notificaciones foreground se loggean (`debugPrint`) y se delegan a `onMessageReceived?.call`, pero el `AuthNotifier` no registra un callback `onMessageReceived`. El flujo de notificación visual no está cableado.
9. **`router_provider.dart`** protege rutas solo por autenticación, no por rol. Rutas como `/admin/*` pueden ser accedidas por un `client` (el backend responderá 403); UX inconsistente.
10. **`pubspec.yaml`** depende de `flutter_secure_storage: ^9.0.0`; en web usa `localStorage` (no cifrado). El nombre "secure" puede inducir a creer que hay cifrado en web (no lo hay).
11. **`freezed`/`json_serializable`** están en dev-dependencies y `freezed_annotation`/`json_annotation` en dependencies, pero **ningún modelo usa freezed/json_serializable** (todos son clases manuales). Build_runner se mantiene sin generación de código.
12. **`AGENTS.md`** menciona "flutter.js.map 404 en DevTools" como warning cosmético; el frontend no configura source maps en `pubspec.yaml` ni en `web/index.html`.

---

Documentación generada solo a partir del código actual bajo `frontend/`. No se consultó el backend en este archivo (existe documentación de API separada).