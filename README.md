# RoadAssist Colombia

Plataforma digital de asistencia vehicular tipo Uber/Rappi para Colombia.

> **Documentación técnica detallada:**
> - **API backend:** [`API.md`](API.md)
> - **Frontend Flutter:** [`FRONTEND.md`](FRONTEND.md)
> - **Guía para agentes/developers:** [`AGENTS.md`](AGENTS.md)

---

## Descripción

RoadAssist Colombia conecta usuarios (clientes) que necesitan asistencia vehicular con técnicos disponibles mediante una app móvil/web. La plataforma incluye:

- Autenticación JWT con roles (client, technician, service_center, admin)
- Gestión de vehículos
- Solicitud de servicios con geolocalización (OpenStreetMap)
- Asignación explícita de técnicos
- Seguimiento en tiempo real del técnico
- Pasarela de pagos Wompi
- Notificaciones push FCM
- Panel de administración (servicios, usuarios, tarifas)

---

## Estructura del Proyecto

```
/Panku
├── backend/                    # Laravel 12 API REST
├── frontend/                   # Flutter App
├── database/                   # Documentación
├── docker-compose.yml          # Docker Compose (postgres + redis + backend)
├── Panku_PRD.docx              # Documento de requisitos
├── AGENTS.md                   # Guía interna para agentes
├── API.md                      # Documentación de la API REST
├── FRONTEND.md                 # Documentación del frontend
└── README.md                   # Este archivo
```

---

## Tecnologías

### Backend
- **Laravel 12** (PHP 8.4)
- **PostgreSQL** (base de datos)
- **Redis** (cache/sesiones)
- **JWT** (tymon/jwt-auth) para autenticación
- **Wompi** para pagos
- **Firebase Cloud Messaging** para notificaciones push
- **PHPUnit** para tests

### Frontend
- **Flutter** (Dart ≥ 3.0)
- **Riverpod** para gestión de estado
- **Dio** para HTTP
- **go_router** para navegación
- **flutter_map** + **OpenStreetMap** para mapas
- **flutter_secure_storage** para persistencia JWT
- **firebase_messaging** para FCM

---

## Entorno de Desarrollo

### Requisitos
- Docker y Docker Compose
- Flutter (ruta absoluta sugerida: `$HOME/.flutter/flutter/bin/flutter`)
- No es necesario tener PHP/Composer en PATH (el backend corre en Docker)

### Backend

```bash
# Levantar servicios
docker compose up -d

# Configurar JWT secret (una sola vez)
docker compose exec backend php artisan jwt:secret

# Migraciones y seeders
docker compose exec backend php artisan migrate:fresh --seed

# Limpiar caché (útil si JWT cacheado causa 401)
docker compose exec backend php artisan config:clear

# Ejecutar tests
docker compose exec backend ./vendor/bin/phpunit
# o
docker compose exec backend php artisan test

# Tinker
docker compose exec backend php artisan tinker
```

- Backend: `http://localhost:8000`
- API: `http://localhost:8000/api`

### Frontend

```bash
cd frontend

# Tras cambiar dependencias
flutter clean && flutter pub get

# Ejecutar en web
flutter run -d web-server --release --web-hostname=0.0.0.0 --web-port=8080

# Análisis estático
flutter analyze

# Tests
flutter test

# Test específico
flutter test test/api_exception_test.dart
```

---

## Datos de Prueba

| Rol | Email | Contraseña |
|---|---|---|
| Admin | `admin@roadassist.co` | `password` |
| Cliente | `carlos@example.com` | `password` |
| Técnico | `juan@roadassist.co` | `password` |

---

## Flujo Principal

1. **Cliente** crea una solicitud de servicio (status=`pending`, sin técnico asignado)
2. **Técnicos disponibles** ven la solicitud en "Solicitudes Disponibles"
3. Técnico acepta: `POST /api/requests/{id}/accept` → status=`assigned`
4. Cliente recibe notificación FCM
5. Técnico avanza el estado: `on_way` → `on_site` → `in_progress` → `finished`
6. Cada cambio de estado notifica al cliente vía FCM
7. Al finalizar (`finished`), el técnico se libera automáticamente (`availability=true`)
8. Cliente procede al pago por Wompi

---

## Estado de Desarrollo

### Sprints completados
- Auth JWT + registro de roles
- CRUD vehículos, servicios, tarifas
- Solicitudes y asignación explícita de técnicos
- Mapas OpenStreetMap y seguimiento
- FCM push notifications
- Pagos Wompi
- Tests backend y frontend
- CI/CD con GitHub Actions
- Panel de admin (usuarios, servicios, tarifas)
- Fix: self-degradation del último admin

### Pendiente
- Configuración real de `google-services.json`
- Credenciales reales en `.env` (WOMPI_PUBLIC_KEY, WOMPI_PRIVATE_KEY, FCM_SERVER_KEY)
- Features admin: Ciudades, Reportes, Configuración
- Despliegue a producción

---

## Documentación Adicional

- [`API.md`](API.md): endpoints, parámetros, ejemplos, errores, inconsistencias
- [`FRONTEND.md`](FRONTEND.md): arquitectura, providers, modelos, screens, widgets
- [`AGENTS.md`](AGENTS.md): guía rápida, comandos, notas internas para desarrolladores
- `Panku_PRD.docx`: documento de requisitos de producto

---

## CI/CD

- `.github/workflows/backend.yml` — PHP 8.4 + PostgreSQL + phpunit
- `.github/workflows/frontend.yml` — Flutter analyze + test

Ambos workflows bloquean merge si fallan los checks.

---

## Notas

- Respuestas del agente en español (según preferencia del proyecto).
- Para soporte técnico adicional, consultar [`AGENTS.md`](AGENTS.md).
