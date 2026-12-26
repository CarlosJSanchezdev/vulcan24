# Rediseño Stitch — Evidencias de implementación (F7)

Capturas reales de la app compilada (`flutter build web --release --web-renderer html`,
servida en `:8085` con `serve_web.py`) y verificada con Firefox headless.

## Resumen de verificación

| Chequeo | Resultado |
|---|---|
| `flutter analyze --no-fatal-infos` | 0 errores / 0 warnings (1 `info` Firebase) |
| `flutter test` | **68/68 PASS** (exit 0) |
| Errores JS en consola (login + 3 roles) | **0** |
| Fuentes locales (`document.fonts.check`) | `WixMadeforDisplay=true · InstrumentSans=true · SplineSansMono=true` |
| Columna centrada 448 px (escritorio) | ✅ `f7_client_home_desktop.png` (fondo `surfaceContainer` dominante) |
| Hero/tiles oscuros (`#111827`/`#141B2B`) | ✅ presente en cliente, técnico y onboarding |

> Nota: este modelo no tiene entrada de imagen, así que la comparación **píxel a píxel
> contra Stitch** queda pendiente de una revisión humana/vision-model. La verificación
> automática se hizo por histograma de color + fuentes + cero errores JS + tests.

## Capturas (móvil 500×814 y escritorio)

| Archivo | Pantalla |
|---|---|
| `f7_login.png` | Login (armonizado por tema) |
| `f7_register.png` | Onboarding "Crea tu cuenta" (hero oscuro) |
| `f7_client_home.png` | Cliente · Inicio (hero + Moto SOS + servicios + última solicitud) |
| `f7_client_requests.png` | Cliente · Mis solicitudes (tabs pill) |
| `f7_client_profile.png` | Cliente · Perfil (Seguridad vial + Legal) |
| `f7_client_vehicles.png` | Cliente · Mis motos |
| `f7_client_request_service.png` | Cliente · Solicitar asistencia (pasos 1/2/3 + total) |
| `f7_client_home_desktop.png` | Cliente · Inicio en escritorio (columna 448 centrada) |
| `f7_tech_home.png` | Técnico · Panel (hero "Listo para asistir motos" + métricas) |
| `f7_tech_available.png` | Técnico · Disponibles (filtros por servicio) |
| `f7_tech_my_requests.png` | Técnico · Mis servicios (en curso + completados) |
| `f7_admin_home.png` | Admin · Panel (módulos) |
| `f7_admin_users.png` | Admin · Gestionar usuarios |
| `f7_admin_services.png` | Admin · Gestionar servicios |

## Qué queda pendiente (F6, decisión D6)

- Perfil editable, cilindraje + tipo de llanta, Moto SOS — backend Go/migraciones.
- La UI ya está lista; esas tarjetas muestran "disponible próximamente".
