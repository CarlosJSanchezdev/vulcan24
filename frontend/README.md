# RoadAssist Frontend — Quickstart

## Prerrequisitos

- Flutter 3.x (`$HOME/.flutter/flutter/bin/flutter`)
- Backend corriendo en `localhost:8000` (`docker compose up -d` desde la raíz del proyecto)
- Credenciales opcionales (sin estas, mapas/push no funcionan pero la app compila):
  - `MAPS_API_KEY` — Google Maps API key
  - `google-services.json` en `android/app/` para FCM
  - `FCM_SERVER_KEY` y `WOMPI_*` en `backend/.env`

## Instalación (una vez)

```bash
flutter pub get
```

## Ejecución en desarrollo

### Web (recomendado para iterar rápido)

```bash
flutter run -d web-server --web-hostname=0.0.0.0 --web-port=8080 \
  --dart-define=MAPS_API_KEY=tu_key_aqui
```

### Android emulator

```bash
flutter run -d emulator-5554 \
  --dart-define=MAPS_API_KEY=tu_key_aqui
```

### Listar devices disponibles

```bash
flutter devices
```

## Build de producción

### Web (hosting estático: Netlify / Vercel / S3 / Nginx)

```bash
flutter build web --release --dart-define=MAPS_API_KEY=tu_key_aqui
# Output: build/web/
```

### Android APK

```bash
flutter build apk --release --dart-define=MAPS_API_KEY=tu_key_aqui
# Output: build/app/outputs/flutter-apk/app-release.apk
```

### Android App Bundle (Google Play)

```bash
flutter build appbundle --release --dart-define=MAPS_API_KEY=tu_key_aqui
# Output: build/app/outputs/bundle/release/app-release.aab
```

## Análisis estático

```bash
flutter analyze
```

Warnings pre-existentes conocidos (no introducidos por cambios recientes):
- `home_screen.dart:118` — null-aware operator
- `technician_home_screen.dart:121` — null-aware operator
- `home_screen.dart:265`, `technician_home_screen.dart:300,336` — prefer const

## Tests

```bash
flutter test                        # todos
flutter test test/api_exception_test.dart   # uno específico
```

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

### Google Maps no carga (web)

- Verificar que `MAPS_API_KEY` es válida y pasada en `--dart-define`
- Verificar en Google Cloud Console que la key permite referrer `localhost:8080`
- Abrir DevTools → Console para ver errores de Maps API

### Push notifications no llegan (móvil)

- `google-services.json` debe estar en `android/app/`
- `FCM_SERVER_KEY` configurado en `backend/.env`
- Emulador: usar dispositivo físico para probar push real

### Polling consume batería

- `TechnicianHomeScreen` y `HomeScreen` tienen timer automático cada 5s
- Se pausa automáticamente al pasar a background (`WidgetsBindingObserver`)
- Para deshabilitar: comentar `_startPolling()` en `initState`

### Puerto 8080 ocupado

```bash
flutter run -d web-server --web-port=9090
```

### Flutter no encontrado en PATH

```bash
export PATH="$HOME/.flutter/flutter/bin:$PATH"
# o usar ruta absoluta:
$HOME/.flutter/flutter/bin/flutter run -d web-server
```

### Service worker cachea versión antigua (web)

El `index.html` desregistra service workers al cargar. Si persiste:
- Hard refresh: `Ctrl+Shift+R`
- DevTools → Application → Storage → Clear site data
