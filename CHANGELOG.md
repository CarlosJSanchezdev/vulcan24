# Changelog

Todos los cambios notables de RoadAssist Colombia se documentan en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.0.0/), y este proyecto adhiere a [Semantic Versioning](https://semver.org/lang/es/).

---

## [Unreleased]

### Added
- **Comparación píxel a píxel contra Stitch + iteración de fidelidad visual.**
  - 19 pantallas comparadas (14 pantallas + 5 modales) a 500×874 con métricas
    MAE/SSIM/match/histograma y diffs lado a lado:
    [`docs/design/rediseno-stitch/COMPARACION.md`](docs/design/rediseno-stitch/COMPARACION.md).
  - Resultado: MAE medio **18.8/255** en pantallas (87.7 % píxeles a ≤24 niveles)
    y **54.3** en modales (antes 82.1); global 39.1 → **28.1**.
  - Correcciones: modales con backdrop navy `#101726`, tarjeta r=24, campos
    rellenos y etiquetas arriba (editar perfil, cambiar rol, servicio); "Mis
    servicios" con tarjeta oscura + `SOL-#`; "Solicitudes disponibles" compactas
    con categorías cortas, primera azul y resto ink; panel del técnico con
    Pausar/Reanudar en el hero; hero de Inicio a una línea y media más alta;
    "Mis motos" con Principal a la derecha; admin con cabecera "Administración";
    GPS oscuro con timeout en Solicitar asistencia.
  - Herramientas reproducibles en `docs/design/rediseno-stitch/tools/` y capturas
    en `docs/design/rediseno-stitch/implementacion-f6/`.
  - Build web en este entorno: `flutter build web --release --no-web-resources-cdn`
    (CanvasKit local; el build `--web-renderer html` intentaba bajar CanvasKit de
    gstatic y quedaba en el splash azul).
- **Rediseño Stitch — F6 (backend + perfil editable + Moto SOS).**
  - **Go**: migraciones `000009`–`000011` (`vehicles.engine_cc`, `vehicles.tire_type`,
    `users.primary_vehicle_id`, `emergency_contacts`, `sos_alerts`).
  - **API**: `PUT/PATCH /api/auth/me` (nombre, teléfono, moto principal, contraseña
    con `current_password`), CRUD `/api/emergency-contacts` (máx. 5, solo dueño),
    `POST /api/sos`, `GET /api/sos/active`, `POST /api/sos/{id}/resolve`.
  - **Flutter**: modal "Editar perfil", "Mis motocicletas" con cilindraje/tipo de
    llanta y moto principal (tarjeta oscura), "Contactos de emergencia", pantalla y
    activación de "Moto SOS" (GPS + WhatsApp/SMS con mapa + llamar 123 + finalizar),
    Perfil con cabeceras por rol y contador de contactos.
  - **Tests**: `f6_test.go` (Go) + `f6_models_test.go` (11).
- **Rediseño Stitch (F0–F5 aplicado; F6 backend pendiente).**
  - Fuentes locales OFL (Wix Madefor Display, Instrument Sans, Spline Sans Mono),
    tipografía en 11 roles, tokens de contenedor/on-contenedor y superficies
    oscuras, radios `card/input=20 · sheet=24 · tile=16 · pill`, motion 120/240/160 ms.
  - Componentes base (`widgets/ui.dart`: UiBadge, UiPrimaryButton, UiFilterChip,
    UiCard, UiDarkCard), `UiHeader`, `serviceIcon`, `formatCop`/`solId`.
  - Barra de navegación **pill flotante** con FAB 56 px primario + anillo `surface`,
    activo = icono relleno, visible en todos los anchos (columna centrada máx. 448 px,
    D2). Labels por rol: cliente `Motos`, técnico `Mis servicios`, admin `Usuarios/Servicios`.
  - Pantallas rediseñadas: cliente (Inicio con hero oscuro + Moto SOS + servicios +
    última solicitud; Solicitudes con tabs pill; Perfil con Seguridad vial; Solicitar
    asistencia en pasos; Seguimiento en vivo; Mis motos), técnico (Panel con
    hero + Pausar/Reanudar + métricas; Disponibles con filtros; Mis servicios en
    curso/completados), admin (Panel con módulos; Usuarios + modal cambiar rol;
    Servicios + modal crear/editar), onboarding (registro). Login/legales/centro/
    tarifas/detalle/pago armonizados por tema (sin target Stitch).
  - A11y conservada: correcciones de contraste (inputBorder 3.45:1, warning/success
    texto AA), pares contenedor medidos en `accessibility_test`, escalado 200 %
    sin desbordes. Total frontend: **68 tests**.
- **Barra de navegación inferior móvil (diseño aprobado) — solo < 768 px.**
  - `AppBottomNav` (`widgets/app_bottom_nav.dart`): barra blanca flotante con recorte
    central (`CustomPainter`), FAB de 60 px (`brandAccent #6C4CE0`) y estado activo por
    indicador + icono relleno + label en negrita. Tabs por rol: cliente
    Inicio·Vehículos·[Solicitar]·Solicitudes·Perfil; técnico
    Inicio·Disponibles·[Ubicación]·Mis solicitudes·Perfil; admin
    Inicio·Usuarios·[Tarifas]·Servicios·Perfil; centro Inicio·Perfil.
  - El centro es una **acción**: `push('/request-service')` (cliente),
    `push('/admin/tariffs')` (admin) o hoja rápida de disponibilidad/ubicación
    (técnico, `technician_quick_sheet.dart`).
  - Pantallas nuevas: `ServiceRequestsScreen` (`/requests`, filtros Todas/Activas/
    Finalizadas), `ProfileScreen` (`/profile`: datos, legales, cerrar sesión),
    `TechnicianAvailableScreen` (`/technician/available`) y
    `TechnicianMyRequestsScreen` (`/technician/requests`).
  - `AuthNotifier.refreshUser()` sincroniza `technicianAvailability`; Inicio del técnico
    refresca su estado desde `authState`.
  - Inicio del cliente: "Mis Solicitudes" y "Ver todas" abren `/requests`; avatar abre
    `/profile`; icono de perfil en los homes de técnico/admin/centro (escritorio).
  - Accesibilidad: `Semantics(button, selected, label, onTap)` por pestaña, FAB con
    `semanticsLabel`, targets ≥ 48 px, labels con `FittedBox` al 200 %. Tests:
    `test/bottom_nav_test.dart` (10, incluye geometría de `buildBarPath`) y
    `test/profile_screen_test.dart` (1); total frontend 69 tests.
  - Renderer HTML: el contorno se dibuja con `arcToPoint` (no `Path.combine`, que no
    está implementado en HTML y dejaba la barra sin pintar); banner de cookies elevado
    en móvil (`bottom: 118px`) para no tapar la barra.
- **Paleta #10 Minimalista Urbano adaptada a la marca (medida y verificada AA).**
  - `surface #F3F4F6` (60 %), `textPrimary #111827`, `textSecondary #4B5563` (30 %),
    `primary #085FFF` (10 %, se conserva), `brandAccent #6C4CE0` (FAB; blanco 5.60:1);
    semánticos intactos. Tarjeta sobre surface pasa de 1.05:1 a 1.10:1.
  - Evaluación de las 10 paletas de la lámina: solo la #10 pasa AA como texto y como
    botón (4.70 / 5.17); las demás fallan (1.80–3.83) y chocan con la semántica.
  - Láminas: `docs/mockups/paleta_recomendada.{html,png}` y `docs/mockups/nav_inferior.{html,png}`.
  - Pendientes documentados: modo oscuro (P5), preservación de estado entre pestañas,
    polling en pestañas de solicitudes y deep links en carga en frío (pre-existente).
- **Backend Go (`backend-go/`) — migración del backend Laravel con paridad JSON.**
  - **Fase 0:** esqueleto Go 1.27 (chi + GORM/pgx), Docker `:8001`, CI
    (`backend-go.yml`), `GET /up`, `GET /api/health`, compresión gzip y rate limit.
  - **Fase 1:** auth JWT HS256 + bcrypt (register/login/me/logout/refresh/forgot),
    auto-creación de `Technician` y rate limit de auth.
  - **Fase 2:** CRUD de vehículos, servicios y tarifas; `RateCalculator` con
    recargos nocturno 25 % y fin de semana 15 % (sobre subtotal).
  - **Fase 3:** solicitudes de servicio con aceptación transaccional
    (`lockForUpdate`), transiciones de estado y `releaseTechnician`; técnicos con
    `nearby` vía **PostGIS** (`ST_DWithin`/`ST_Distance`) y columna generada
    `technicians.location` + índice GiST.
  - **Fase 4:** pagos Wompi (store/show/callback público), calificaciones con
    recálculo del promedio, usuarios/admin (incluido el guard del último admin) y
    token FCM.
  - **Fase 5:** push FCM real (`FCMNotifier`), paridad con `FCMService`
    (endpoint legacy, `Authorization: key=`, payload y envío sincrónico).
  - **Fase 6:** seeders portados a SQL idempotente (`seed_data.up.sql` =
    `DatabaseSeeder` + `ServiceSeeder`; `seed_rates.up.sql` = 7 tarifas).
  - **Fase 7:** tests de paridad (401 sin token, `show` de servicios/técnicos,
    mutaciones de servicios por cliente) y suite con `-race`.
  - **Paridad de mutaciones:** harness de 42 pasos POST/PUT/DELETE contra BD
    *scratch*; mismo status y shape. Corregidos: orden determinista de los seeds
    (`ord`), `effective_from` en `NULL` como `RateSeeder`, `service_id` y
    `base_price` obligatorios en el update de tarifas, shape del usuario devuelto
    por `register`, `user` cargado en el update de solicitudes, `404` con
    `message` + id, `429` con `Too Many Attempts.` y `message` solo en las
    validaciones que lo emiten. Única diferencia intencional: textos de
    validación en español.
  - **Paridad verificada:** todos los `GET /api/*` comparados contra Laravel con
    `jq -S` (envelopes `{"data":[...]}`, decimales como string y timestamps de
    Laravel). Única diferencia conocida: `/auth/me` oculta la columna interna
    PostGIS `location`.
- Documentación del backend Go: `backend-go/README.md`, sección "Backend Go" en
  `AGENTS.md`, nota de doble implementación en `API.md` y comando `make seed`.

### Changed
- **Fase 8 — corte de tráfico:** el frontend apunta por defecto al backend Go
  (`:8001`) y `ApiConstants.baseUrl` admite `--dart-define=API_BASE_URL=...` para
  entornos y rollback. Laravel (`:8000`) queda como fallback/rollback sobre la
  misma BD. `JWT_SECRET_GO` se toma del `.env` raíz (gitignored, alineado con
  `backend/.env`) para que las sesiones existentes sigan valiendo; verificado en
  ambos sentidos. Documentado en `README.md`, `AGENTS.md`, `API.md`,
  `FRONTEND.md` y `backend-go/README.md`.
- `docker-compose.yml`: el servicio `backend-go` recibe `APP_URL`, `FCM_SERVER_KEY`
  y `WOMPI_*` por entorno.
- Documentación técnica consolidada en raíz: `README.md`, `API.md`, `FRONTEND.md`.
- **`database/README.md`**: esquema completo de las 11 tablas, migraciones, seeders, factories y diagrama de relaciones. El directorio raíz `database/` deja de estar vacío.
- Índice de documentación en `README.md` y `AGENTS.md` (incluye `CHANGELOG.md`, `ERRORS_LOG.md`, `database/README.md` y `frontend/README.md`).

### Changed
- **`frontend/README.md` reescrito**: eliminadas todas las referencias a Google Maps y `MAPS_API_KEY` (el proyecto usa OpenStreetMap vía `flutter_map`, sin API key). Comandos actualizados a la ruta absoluta de Flutter (`$HOME/.flutter/flutter/bin/flutter`), comandos de build sin `--dart-define`, y estado real verificado de `flutter analyze` y `flutter test`.
- **`Agents.txt` convertido en aviso de obsolescencia**: era un duplicado antiguo de `AGENTS.md` que contradecía al código (decía 60 rpm, `GET /services` público y omitía `/api/rates`). Ahora apunta a `AGENTS.md` con la tabla de correcciones.
- `README.md` y `AGENTS.md`: corregida la descripción de `database/`, el bloque de estructura y la sección de branding (el `index.html` **no** registra service worker).
- `AGENTS.md`: documentado que `RateSeeder` no está registrado en `DatabaseSeeder`; estado real de CI/tests sincronizado.
- `FRONTEND.md` y `API.md`: reflejan el estado real verificado de tests, analyze y datos semilla de tarifas.

### Fixed
- Correcciones en `AGENTS.md`: rate limit real (300 rpm), `GET /services` requiere auth, notas sobre Wompi/forgot-password.
- **Accesibilidad P0 (contraste y nombres accesibles):**
  - `AppColors`: `warning` `#F9A825`→`#8F6B00` (1.97:1 → 4.92:1), `secondary` `#FF6F00`→`#C2410C` (2.79:1 → 5.18:1), `textSecondary` `#757575`→`#5F5F5F` (4.41:1 → 6.12:1 sobre `surface`). Nuevo `inputBorder` `#8A8A8A` (3.45:1) que reemplaza a `divider` (1.16:1) en los bordes de los campos, para cumplir WCAG 1.4.11.
  - `StatusBadge`: pares texto/fondo fijos vía `getColor()` / `getBackgroundColor()` en lugar de `withOpacity(0.12)` sobre el propio color. Los **7 estados pasan de 2/7 a 7/7** conformes, y el badge se expone como un único nodo con `MergeSemantics`.
  - 10 `IconButton` que no tenían nombre accesible ahora llevan `tooltip` (los 15 del proyecto lo tienen).
  - 4 logos de marca marcados como decorativos con `excludeFromSemantics: true`, evitando nodos "imagen" sin etiqueta.
- **Accesibilidad P1 (localización, área táctil y test en CI):**
  - `flutter_localizations` añadido y `MaterialApp.router` con `locale: es_CO`, `supportedLocales` y los tres delegates. Sin esto Material usaba `DefaultMaterialLocalizations` y los textos internos (toolbar de copiar/pegar, etiquetas de diálogos, anuncios de `Semantics`) se servían en **inglés** en una app en español.
  - `intl` subido de `^0.18.1` a `^0.19.0`: es la versión exacta que fija `flutter_localizations` en Flutter 3.24, con la anterior la resolución de dependencias falla.
  - `SectionHeader`: eliminados `minimumSize: Size(0,0)` y `MaterialTapTargetSize.shrinkWrap` del `TextButton`, que dejaban el área táctil en ~20px de alto (incumplía WCAG 2.2 AA 2.5.8).
  - Badge "Próximamente" del admin home: blanco sobre `Colors.amber.shade700` a 9px (2.2:1) → par accesible `warningLight`/`warning` a 12px (4.63:1). El SnackBar asociado pasa de `amber.shade700` a `AppColors.warning` (4.92:1).
  - Nuevo `test/accessibility_test.dart` con `textContrastGuideline`, `labeledTapTargetGuideline` y `androidTapTargetGuideline` sobre el tema y la localización reales, más un control negativo que verifica que la guía detecta un `IconButton` sin nombre (7 tests en ese momento).
- **Accesibilidad P2 — paleta unificada en `AppColors`:**
  - **149 reemplazos en 14 archivos.** Desaparecen los `Colors.grey`, `Colors.grey[600]`, `Colors.grey[300]`, `Colors.orange`, `Colors.amber`, `Colors.green`, `Colors.red`, `Colors.blue`, `Colors.purple` y `Colors.teal` hardcodeados; solo quedan `Colors.white`/`Colors.black` sobre fondos de marca o blancos.
  - **El mapeo estado → color estaba cuadruplicado** (`_StatusChip`, dos `_buildStatusChip` y `_getStatusColor`) y las 4 copias pintaban texto blanco sobre colores de Material: **los 8 estados incumplían** (1.63:1 `amber`, 2.16:1 `orange`, 2.68:1 `grey`, 2.78:1 `green`, 3.12:1 `blue`, 3.68:1 `red`). Ahora las 4 delegan en `StatusBadge`.
  - Botones de acción del técnico: `Colors.amber`/`Colors.teal`/`Colors.purple` (1.63–4.16:1 con texto blanco) → `AppColors.warning`/`teal`/`purple` (4.92–7.06:1).
  - Chips de rol de `AdminUsersScreen`: color sobre su propio 15% de opacidad (4.04–4.19:1) → pares `*Light` + acento oscuro (4.63–8.79:1).
  - Nuevos tokens: `successDark`, `purple`, `purpleLight`, `teal`, `tealLight`, `navy`, `rating`. Los hex sueltos que vivían dentro de `StatusBadge` pasan a `AppColors`.
  - `test/accessibility_test.dart` crece a **12 tests** con un grupo que verifica los **ratios WCAG de la paleta como números puros**, para que un cambio de color que rompa un umbral falle aunque el widget no esté en el test (25 tests en ese momento).
  - Efecto colateral positivo: `flutter analyze` baja de 67 a **1 info** (los colores constantes permitieron `const` en 31 widgets vía `dart fix`). También se declaró `collection: ^1.18.0`, que `technician_tracking_screen.dart` importaba sin declarar.
- **Errores de formulario accesibles (y deuda del Sprint 10):**
  - `RequestServiceScreen` validaba vehículo, servicio y ubicación con **3 SnackBars** que desaparecían a los 4 s, no quedaban asociados al control y no se podían releer con un lector de pantalla. Ahora son errores **inline persistentes** (`_FieldError` con `Semantics(liveRegion: true)`) junto a cada sección, se recogen **todos** de una vez en lugar de uno por intento, la vista se desplaza al primero con `Scrollable.ensureVisible` y cada error se limpia al corregir su campo.
  - El fallo de creación de la solicitud (respuesta del backend) pasó de SnackBar a mensaje persistente junto al botón.
  - Eliminados los **7 `'Error: $e'` crudos** que seguían filtrando excepciones de Dio al usuario, pese a que el Sprint 10 los documentó como resueltos: ahora muestran `ApiException.message` con respaldo en español (técnico ubicación/disponibilidad, rol de usuario, tarifas crear/eliminar, pago y tracking). El tracking ganó estado de error con `cloud_off` y botón reintentar.
  - Los banners de error de Login y Register se marcan como `liveRegion` para que se anuncien al aparecer.
  - Nuevo `test/form_errors_test.dart` (3 tests). Total del proyecto: **28 tests**.
- **Escalado de texto al 200% (WCAG 1.4.4):**
  - Nuevo `test/text_scaling_test.dart` (12 tests) que renderiza el sistema de diseño, Login, Register y `RequestServiceScreen` a **100%, 150% y 200%** y falla ante cualquier `RenderFlex overflowed`. Alcance real medido, no supuesto.
  - **3 desbordes encontrados y corregidos:** `SectionHeader` con botón de acción (el título no tenía `Expanded` y no cabía en una línea); `LoginScreen` (55px) y `RegisterScreen` (168px) en el `Row` "¿No tiene cuenta? Regístrese", ahora un `Wrap` que refluye a dos líneas.
  - Los dos enlaces de auth pasan de `GestureDetector` sobre un `Text` a **`TextButton`**: ganan semántica de botón (antes el lector de pantalla los leía como texto plano) y área táctil de 48×48.
  - Total del proyecto: **40 tests**.
- **Tests de `ApiException` corregidos:** `frontend/test/api_exception_test.dart` quedó desactualizado tras reescribir los mensajes en Sprint 10 (2 fallos). El test de timeout valida ahora el mensaje real, el de "formato desconocido" usa **503** para ejercitar de verdad la rama genérica (500 tiene caso propio) y se añadió un test para el mensaje específico de 500. Resultado: **13 tests, 13 pasan**; `frontend.yml` vuelve a verde.

### Known Issues
- `RateSeeder` no lo invoca `DatabaseSeeder` → la tabla `rates` queda vacía tras `migrate:fresh --seed`.
- Sin endpoint de subida de evidencias (botones "Antes"/"Después" son placeholders).

### Fixed
- **Suite de tests del backend en verde: 54/54 (148 aserciones).** Partía de 19 fallos. 18 compartían una única causa raíz y 1 era un bug real de la aplicación:
  - **Causa raíz (18 fallos, bug de los tests):** las 6 clases de Feature hacían `auth('api')->login($user)` en `setUp()` para obtener un token. Ese método **cachea el usuario en el guard**, y `JWTGuard::user()` lo devuelve *sin parsear el header `Authorization`*. Tras el `login()` del `setUp()`, todas las peticiones del test iban como ese usuario: las "sin token" devolvían 200 en vez de 401, las de "otro rol" pasaban los checks de autorización (403 esperado, 201/200 obtenido) y las reglas que dependen del usuario autenticado (`Rule::exists(...)->where('user_id', $this->user()->id)`) validaban contra el usuario equivocado (422). Solución: helper `Tests\TestCase::tokenFor()` que usa `JWTAuth::fromUser()`, que solo firma el payload sin tocar la guard. **Verificado en vivo antes de tocar nada:** la API sí devuelve 403 a un cliente en `/services` y `/technicians/{id}/location`, así que nunca hubo un agujero de autorización.
  - **Bug real de la aplicación — `GET /api/technicians/nearby` devolvía 500 en PostgreSQL** (la "búsqueda de técnicos cercanos" estaba caída): usaba `having('distance', ...)` sin `GROUP BY`, y Postgres no permite referenciar un alias del `SELECT` en `HAVING`. Al arreglarlo apareció un segundo problema en la misma consulta: `selectRaw()` **sustituye** el `select *` por defecto, así que devolvía filas con todos los atributos a `null` (id incluido). Corregido con `select('technicians.*')` + `whereRaw` y verificado en vivo (200, técnico con `id`, `specialty` y `distance`).
  - **Bug latente — `AuthController::me()` usaba `JWTAuth::user()`**, que delega en un adaptador que **cachea una instancia de guard** al construirse (el guard por defecto en ese momento, `web`). En una petición HTTP funciona por casualidad, porque el middleware `auth:api` ya llamó a `shouldUse('api')`; si algo resuelve el facade antes, el endpoint revienta con *Call to a member function load() on null*. Ahora usa `auth('api')->user()`, que no depende del orden de resolución.
  - **Contratos de test desalineados** (la API era correcta): `access_token` → `token` (el frontend lee `response.data['token']`); `data` → `vehicle`/`request` en las respuestas de creación (el frontend lee `response.data['request']`); `204` → `200` en los `DELETE`, que devuelven `{message}`.
  - **Aserción invertida** en `test_user_can_find_nearby_technicians`: `assertLessThanOrEqual(count($data), 2)` afirmaba `2 <= count($data)`, al revés de lo que pretendía y sin comprobar el radio. Reescrita para verificar que aparece el técnico a 0 km y **no** el que está a ~4.000 km.
  - **Inconsistencia de API corregida:** `register` devolvía `token` sin `token_type` ni `expires_in`, a diferencia de `login`/`refresh`. Añadidos (cambio aditivo).
- **El backend ya arranca en un clon limpio con `docker compose up -d`.** Antes moría con `Failed opening required '/var/www/html/vendor/autoload.php'`: el Dockerfile instalaba Composer pero no ejecutaba `composer install`, `vendor/` y `.env` están en `.gitignore`, y el bind mount `./backend:/var/www/html` ocultaba lo que construyera la imagen. Nuevo `backend/docker-entrypoint.sh` (idempotente) que:
  - ejecuta `composer install` si falta `vendor/autoload.php`;
  - copia `.env.example` a `.env` si falta (en un clon limpio no existe y Laravel no arranca);
  - genera `APP_KEY` y `JWT_SECRET` si están vacías (`.env.example` las trae en blanco);
  - iguala el propietario de `vendor/` al del directorio montado, porque Composer corre como root dentro del contenedor y dejaba `vendor/` en `root:root`, imposible de borrar desde el host.
  - Verificado con un clon simulado sin `vendor/` ni `.env`: arranca, se auto-configura y una segunda ejecución no hace nada. También se corrigió la propiedad de `vendor/`, `storage/` y `bootstrap/cache/` del workspace.
- 🚨 **`phpunit` ya no puede vaciar la base de datos de desarrollo.** El `<env force="true">` de `phpunit.xml` no bastaba: Laravel resuelve `env()` con el orden `$_SERVER → $_ENV → getenv()`, y `docker-compose.yml` exporta `DB_*` al entorno real del contenedor (presente en `$_SERVER`), así que `RefreshDatabase` ejecutaba `migrate:fresh` contra `roadassist` y la dejaba a 0 filas.
  - `phpunit.xml` fija ahora `DB_DATABASE=roadassist_test` con **`<server force="true">`**, que sí escribe `$_SERVER`.
  - `tests/TestCase.php` **aborta** la ejecución si la base de datos resuelta es `roadassist`, y lo hace **antes** de `parent::setUp()` porque es ahí dentro donde `RefreshDatabase` migra. Verificado: la guarda dispara y la BD sobrevive.
  - `docker/postgres-init/01-create-test-database.sql` + mount en `docker-compose.yml` crean `roadassist_test` al inicializar el volumen.
  - `.github/workflows/backend.yml` crea `roadassist_test` antes de correr la suite.
  - Verificado de extremo a extremo: 3 usuarios antes y 3 después de `./vendor/bin/phpunit` y de `composer test`.
- **Accesibilidad pendiente:** los botones Llamar/Mensaje de `TechnicianTrackingScreen` con `onPressed: () {}` (tienen nombre accesible pero no acción) — requiere decisión de producto.
- `flutter analyze` reporta 1 info (`await_only_futures` en `notification_service.dart:94`); intencionalmente sin tocar porque es código de inicialización de Firebase que no se puede probar en este entorno.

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
