# RoadAssist Frontend — Quickstart

Aplicación Flutter (Android / iOS / Web). Para la arquitectura detallada ver
[`../FRONTEND.md`](../FRONTEND.md); para el backend, [`../API.md`](../API.md).

---

## Prerrequisitos

- **Flutter 3.x** — no está en `PATH` en este entorno; usar la ruta absoluta
  `$HOME/.flutter/flutter/bin/flutter`
- **Backend corriendo** en `localhost:8001` (`docker compose up -d` desde la raíz del proyecto)
- **Opcional** (sin esto la app compila, pero push no funciona):
  - `google-services.json` en `android/app/` y `GoogleService-Info.plist` en `ios/Runner/` para FCM
  - `FCM_SERVER_KEY` y `WOMPI_*` en el `.env` raíz (compose/Go) y en
    `backend/.env` (Laravel)

> **Mapas:** el proyecto usa **OpenStreetMap** vía `flutter_map` + `latlong2`.
> **No requiere API key ni billing.** Los documentos antiguos que mencionan `MAPS_API_KEY` o
> `google_maps_flutter` están obsoletos (ver [`../AGENTS.md`](../AGENTS.md) → Sprint 3).

---

## Instalación (una vez)

```bash
cd frontend
$HOME/.flutter/flutter/bin/flutter pub get
```

Tras cambiar dependencias en `pubspec.yaml`:

```bash
$HOME/.flutter/flutter/bin/flutter clean && $HOME/.flutter/flutter/bin/flutter pub get
```

---

## Ejecución en desarrollo

### Web (recomendado para iterar rápido)

```bash
$HOME/.flutter/flutter/bin/flutter run -d web-server --release \
  --web-hostname=0.0.0.0 --web-port=8080
```

La app queda en `http://localhost:8080`. El backend debe estar en `http://localhost:8001`
(`ApiConstants.baseUrl` usa `localhost` en web y `10.0.2.2` en emulador Android).

Para apuntar a otro backend sin tocar código:

```bash
flutter run --dart-define=API_BASE_URL=https://api.ejemplo.co/api
```

Rollback temporal a Laravel: `--dart-define=API_BASE_URL=http://localhost:8000/api`.

### Android emulator

```bash
$HOME/.flutter/flutter/bin/flutter devices        # listar devices
$HOME/.flutter/flutter/bin/flutter run -d emulator-5554
```

---

## Build de producción

### Web (hosting estático: Netlify / Vercel / S3 / Nginx)

```bash
$HOME/.flutter/flutter/bin/flutter build web --release
# Output: build/web/
```

### Android

```bash
$HOME/.flutter/flutter/bin/flutter build apk --release        # APK
$HOME/.flutter/flutter/bin/flutter build appbundle --release  # AAB (Google Play)
```

---

## Análisis estático

```bash
$HOME/.flutter/flutter/bin/flutter analyze
```

**Estado actual verificado:** `1 issue found`, de nivel `info` — 0 errores y 0 warnings.

```dart
// lib/core/services/notification_service.dart:94
await FirebaseMessaging.instance; // await sobre algo que no es Future
```

Este info **se deja a propósito**: es código de inicialización de Firebase en el handler de background,
y en este entorno no hay `google-services.json` con el que probar que un cambio no altere el
comportamiento de FCM.

> ⚠️ **`flutter analyze` sale con código 1 si hay infos**, no solo errores. El workflow
> `.github/workflows/frontend.yml` usa `flutter analyze --no-fatal-infos` por eso. Si añades código,
> no dejes que el conteo suba: `dart fix --apply --code=prefer_const_constructors` resuelve el caso
> más común (al usar colores de `AppColors`, que son `const`, muchos widgets pueden serlo).

---

## Tests

```bash
$HOME/.flutter/flutter/bin/flutter test                      # todos
$HOME/.flutter/flutter/bin/flutter test test/api_exception_test.dart   # uno específico
```

**Estado actual verificado: 40 tests, 40 pasan, 0 fallan** (`flutter test` → exit code 0).

| Archivo | Tests | Estado |
|---|---|---|
| `test/service_request_model_test.dart` | 4 | ✅ Pasan |
| `test/widget_test.dart` | 1 | ✅ Pasa |
| `test/api_exception_test.dart` | 8 | ✅ Pasan |
| `test/accessibility_test.dart` | 12 | ✅ Pasan |
| `test/form_errors_test.dart` | 3 | ✅ Pasan |
| `test/text_scaling_test.dart` | 12 | ✅ Pasan |

> ℹ️ En Sprint 10 se reescribieron los mensajes de `ApiException` y `api_exception_test.dart` quedó
> desactualizado (2 aserciones fallaban). Se corrigieron: el test de timeout valida el mensaje
> actual, el de "formato desconocido" usa **503** para ejercitar de verdad la rama genérica
> (500 tiene caso propio) y se añadió un test para el mensaje específico de 500.

### `accessibility_test.dart`

Protege el sistema de diseño contra regresiones de accesibilidad usando las guías de `flutter_test`
sobre el tema y la localización reales de la app:

- **Localización:** `es_CO` soportado por los delegates y `MaterialLocalizations` resuelto como
  `GlobalMaterialLocalizations` (no el default en inglés).
- **Ratios WCAG de la paleta como números puros** (5 tests, sin renderizar): los 7 pares de
  `StatusBadge`, texto claro sobre los fondos de marca, `textSecondary` sobre blanco y `surface`,
  `inputBorder` a 3:1 (1.4.11) y los acentos sobre sus variantes `*Light`. Así un cambio de color que
  rompa un umbral falla aunque el widget afectado no esté en el test.
- **Contraste renderizado** (`textContrastGuideline`): los 7 estados de `StatusBadge` y una muestra
  del sistema de diseño (badges, `MetricCard`, `SectionHeader`, botones, `TextField`, `EmptyState`).
- **Nombres** (`labeledTapTargetGuideline`) y **área táctil** (`androidTapTargetGuideline`).
- **Control negativo:** comprueba que la guía *sí* falla con un `IconButton` sin `tooltip`, para que
  los tests positivos no sean vacuos.

No cubre pantallas completas a propósito (dependen de red, `flutter_secure_storage` y Firebase, lo
que lo haría no determinista); eso se verifica con TalkBack/VoiceOver en dispositivo.

### `form_errors_test.dart`

Fija el patrón de **errores de formulario**. Monta `RequestServiceScreen` con `vehiclesProvider` y
`servicesProvider` sobrescritos (determinista, sin red) y comprueba que:

- Al enviar sin selección aparecen **errores inline persistentes** junto a cada sección, no uno por
  intento de envío.
- Sobreviven a la duración de un SnackBar (siguen ahí 6 s después).
- **No se usa `SnackBar`** como canal de validación.
- Existen en el árbol de semántica (`liveRegion`), así que se anuncian.
- Al corregir un campo desaparece **solo su** error.

### `text_scaling_test.dart`

Cubre **WCAG 2.2 AA 1.4.4 (Redimensionar texto)**: renderiza el sistema de diseño, `LoginScreen`,
`RegisterScreen` y `RequestServiceScreen` a **100%, 150% y 200%** y falla ante cualquier
`RenderFlex overflowed` (recogido con `takeException()`), que es como se manifiesta en Flutter el
contenido cortado al subir el tamaño de letra del sistema.

Encontró y dejó corregidos 3 desbordes: `SectionHeader` con botón de acción, y los enlaces
"¿No tiene cuenta? Regístrese" de Login y Register.

> Para las pantallas de auth sobrescribe `apiClientProvider` con un cliente sin almacenamiento: el
> constructor de `AuthNotifier` llama a `getToken()` **sin** try/catch y `flutter_secure_storage` no
> tiene plugin en test.

> ⚠️ Tras cambiar dependencias (`pubspec.yaml`) hay que ejecutar `flutter pub get` antes de correr
> los tests, o fallará la resolución de `intl`/`flutter_localizations`.

---

## Solución de problemas

### Backend no responde

```bash
docker compose ps                   # verificar que backend esté Up
docker compose logs backend         # ver errores
docker compose restart backend      # reiniciar
```

### JWT 401 en todas las requests

El backend cachea `JWT_SECRET`. Limpiar cache:

```bash
docker compose exec backend php artisan config:clear
docker compose restart backend
```

### Mapas no cargan (OpenStreetMap)

- No requiere API key. Verificar conectividad a `https://tile.openstreetmap.org/{z}/{x}/{y}.png`
- El tile server de OSM requiere `userAgentPackageName` (`com.roadassist.app`) — ya configurado
  en `LocationPicker` y `TechnicianTrackingScreen`
- Un uso masivo del tile server público puede ser bloqueado por la ToS de OSM; para producción,
  considerar un proveedor de tiles

### Push notifications no llegan (móvil)

- `google-services.json` debe estar en `android/app/`
- `FCM_SERVER_KEY` configurado en `backend/.env`
- En **web las push no funcionan por diseño**: `main.dart` omite la inicialización de Firebase
  cuando `kIsWeb` es true
- Emulador: usar dispositivo físico para probar push real

### Polling consume batería

- `TechnicianHomeScreen` y `HomeScreen` tienen timer automático cada 5s
- Se pausa automáticamente al pasar a background (`WidgetsBindingObserver`)
- Para deshabilitar: comentar `_startPolling()` en `initState`

### Puerto 8080 ocupado

```bash
$HOME/.flutter/flutter/bin/flutter run -d web-server --web-port=9090
```

### Flutter no encontrado en PATH

```bash
export PATH="$HOME/.flutter/flutter/bin:$PATH"
# o usar ruta absoluta:
$HOME/.flutter/flutter/bin/flutter run -d web-server
```

### Datos obsoletos o versión antigua cacheada (web)

- El `ApiClient` envía `Cache-Control: no-cache, no-store, must-revalidate` en cada request
- **No hay service worker registrado** (el antiguo `web/service-worker.js` se eliminó por errores
  CORS con `fonts.gstatic.com`). Si el navegador conserva una versión vieja:
  - Hard refresh: `Ctrl+Shift+R`
  - DevTools → Application → Storage → Clear site data

### "Cache stale" tras cambiar dependencias

`.dart_tool/flutter_build/` cachea imports viejos → `flutter clean && flutter pub get`.

---

**Documentación relacionada:** [`../README.md`](../README.md) ·
[`../FRONTEND.md`](../FRONTEND.md) · [`../API.md`](../API.md) ·
[`../AGENTS.md`](../AGENTS.md)
