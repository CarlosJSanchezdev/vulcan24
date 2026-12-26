# Auditoría de seguridad — RoadAssist (simulación de despliegue)

> Fecha: 2026-11-24 · Alcance: backend Go `:8001` (activo), Laravel `:8000` (fallback), frontend `:8080`, Postgres `:5432`, Redis `:6379`.
> Herramienta: `security/audit.py` (29 comprobaciones dinámicas + revisión estática). Resultados crudos: `security/results.json`.
> Entorno: `docker compose up -d` + frontend estático (`serve_web.py`), es decir, el despliegue real montado en local y accesible desde la LAN.

## Resumen ejecutivo

**16 hallazgos: 3 críticos, 3 altos, 8 medios, 4 bajos.** Los controles de autorización (IDOR/roles), JWT y SQLi **pasan**, pero hay tres exposiciones críticas: **callback de pagos sin firma**, **Postgres/Redis abiertos a la LAN** y **Laravel en modo debug**. El MVP no debe desplegarse tal cual.

> **Estado tras remediación (2026-11-24):** **S1–S13, S15 y S16 corregidos y verificados** (re-auditoría: **33/33 PASS, 0 hallazgos**). S14 (TLS) está configurado y validado; falta aplicarlo en el servidor real.

## Estado de remediación

| ID | Hallazgo | Estado | Verificación |
|---|---|---|---|
| S1 | Callback de pagos sin firma | ✅ **Corregido** (Go y Laravel) | Sin firma → 401; firma válida → 200/completed; firma manipulada → 401. Tests: Go `TestPaymentCallbackRequiresSignature`, Laravel 6 tests de callback (58/58 OK) |
| S2 | Postgres expuesto en LAN con password débil | ✅ **Corregido** | Publicado solo en `127.0.0.1:5432`; desde LAN → `ConnectionRefused`; host sigue conectando (tests OK) |
| S3 | Redis sin auth en LAN | ✅ **Corregido** | Sin `ports` (solo red interna de Docker); desde LAN → `ConnectionRefused` |
| S4 | Laravel `APP_DEBUG=true` | ✅ **Corregido** | `backend/.env` y `.env.example` con `APP_DEBUG=false`; `config:clear` aplicado |
| S5 | Rate limit evadible con XFF | ✅ **Corregido** | Se quitó `RealIP`; middleware `TrustedProxy` + `TRUSTED_PROXIES` (vacío por defecto). Probado: 5 intentos → 429; XFF/X-Real-IP falsos → 429; login real → 200. Tests unitarios del middleware |
| S6 | Enumeración en forgot-password | ✅ **Corregido** | Go y Laravel responden **200** genérico idéntico exista o no el email; tests de no-enumeración en ambos |
| S7 | Cabeceras de seguridad | ✅ **Corregido** | Middleware `SecurityHeaders` en Go + `serve_web.py`; nginx en producción. Auditoría: "faltan: ninguna" en ambos |
| S8 | CORS `*` | ✅ **Corregido** | `CORS_ALLOWED_ORIGINS` + mismo host/localhost; `evil.example` no recibe ACAO |
| S9 | Evidencias 25 MB sin validar | ✅ **Corregido** | Cuerpo ≤ 8 MB, data URL JPEG/PNG/WebP + magic bytes (máx. 5 MB decodificados); tests Go y auditoría en vivo (no-imagen → 422, >8MB → 422) |
| S10 | JWT en localStorage / sin CSP | ✅ **Corregido** | Web: JWT en cookie **HttpOnly; SameSite=Lax** (sin localStorage); `/auth/me` restaura la sesión con `withCredentials`; CSP **enforcing** en `serve_web.py` y nginx. Tests Go: login setea cookie, `/auth/me` con cookie, logout la limpia. **E2E en navegador real** (geckodriver): login → recarga → sesión restaurada sin nada en `localStorage` |
| S11 | Contenedor root | ✅ **Corregido** | `USER 65532:65532` (verificado `Config.User`) |
| S12 | `.env` 777 | ✅ **Corregido** | `chmod 600` en `backend/.env` y `.env` raíz |
| S13 | Metadatos `/health`, listado, Server | ✅ **Corregido** | `/api/health` → `{"status":"ok"}`; sin listado de directorios; `Server: RoadAssist` |
| S14 | TLS / HTTPS | ✅ **Validado en local** | `deploy/nginx/roadassist.conf` + `security-headers.conf`, stack [`deploy/docker-compose.prod.yml`](deploy/docker-compose.prod.yml) (nginx+certbot) y bootstrap [`deploy/setup-server.sh`](deploy/setup-server.sh). `./deploy/validate-tls.sh` sobre el **stack real**: **29/29 PASS** (HTTPS, HSTS/CSP, HTTP/2, TLS 1.2+, cookie `Secure`, revocación, CORS, proxy API). Falta aplicarlo en el servidor real (DNS + certbot) |
| S15 | Denylist JWT en memoria | ✅ **Corregido** | `RedisDenylist` (cliente RESP mínimo, `REDIS_ADDR`); el logout revoca en Redis y el token viejo → 401 (verificado). Sin `REDIS_ADDR` usa memoria; falla abierto si Redis cae |
| S16 | `ExposedHeaders: Link` en CORS | ✅ **Corregido** | Eliminado |

**Re-auditoría final** (`python3 security/audit.py`, con reinicio del rate limiter entre secciones): **33 pruebas, 33 PASS, 0 hallazgos** (0 críticos, 0 altos, 0 medios, 0 bajos). Incluye check de sesión web: login con cookie `HttpOnly` + `SameSite=Lax`.

**Cómo se verificó S1:** `WOMPI_EVENTS_SECRET` en `.env`/compose; el callback valida `SHA256(concat(propiedades firmadas) + timestamp + secreto)` con comparación en tiempo constante. Falla cerrado si falta el secreto. El formato legado `{transaction_id, status}` ya **no** se acepta.

## S14 — Solución para forzar HTTPS (TLS)

El despliegue actual es HTTP plano (`serve_web.py` y el API en `:8001`). La solución de producción es poner **nginx como proxy inverso con TLS** delante del frontend estático y del API:

1. **DNS**: `roadassist.co` (frontend) y `api.roadassist.co` (API) con registros A al servidor.
2. **Certificados**: Let's Encrypt con `certbot` (webroot o standalone). Renovación automática con systemd timer/cron (`certbot renew`).
3. **nginx — puerto 80**: redirigir todo con `301` a HTTPS.
4. **nginx — puerto 443**:
   - `ssl_certificate`/`ssl_certificate_key` de Let's Encrypt; TLS 1.2/1.3 y cifrados modernos.
   - `add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;` (HSTS, solo tras confirmar HTTPS estable).
   - Frontend: `root /var/www/roadassist/build/web;` con `try_files $uri $uri/ /index.html;` (fallback SPA) y caché inmutable para assets con hash, `no-cache` para `index.html`.
   - API: `location /api/ { proxy_pass http://backend-go:8001; proxy_set_header Host $host; proxy_set_header X-Real-IP $remote_addr; proxy_set_header X-Forwarded-Proto $scheme; }` (con la corrección de S5: proxies de confianza o no confiar en XFF).
   - Cabeceras de seguridad (S7): CSP, `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Permissions-Policy`.
5. **Build del frontend** con la API HTTPS: `flutter build web --release --web-renderer html --dart-define=API_BASE_URL=https://api.roadassist.co/api`.
6. **Sin puertos públicos** para `:8000`, `:8001`, `:5432`, `:6379`: nginx habla con los backends por la red interna de Docker.
7. **Alternativa gestionada**: desplegar el frontend en Netlify/Vercel (TLS automático) y el API detrás de un proxy gestionado; HSTS y redirect incluidos por la plataforma.
8. **Extra**: `csp` en Flutter web requiere cuidado (scripts inline/workers); empezar en report-only, validar la consola y luego aplicar.

Criterio de aceptación: `curl -I http://roadassist.co` → `301 https://...`; `curl -I https://roadassist.co` → `200` con HSTS; API solo por HTTPS; los puertos 5432/6379/8000/8001 no responden desde fuera del host.

## Hallazgos y riesgo

| ID | Hallazgo | Severidad | Prob. | Impacto | Evidencia |
|---|---|---|---|---|---|
| S1 | **Callback de pagos sin firma** (Go y Laravel): `POST /api/payments/callback` público actualiza `payments.status` con solo `transaction_id` + `status` | **Crítica** | Alta | Crítico (fraude de pagos) | Probado: HTTP 200 y estado `completed` sin firma |
| S2 | **Postgres con password `postgres` accesible desde LAN** | **Crítica** | Alta | Crítico (datos personales, Ley 1581) | `psql -h 192.168.1.8 -U postgres` conectó; lectura/escritura total |
| S3 | **Redis sin autenticación expuesto en LAN** | **Crítica** | Alta | Alto (caché/colas; escritura remota) | `PING` → `+PONG` desde `192.168.1.8:6379` |
| S4 | **Laravel `APP_DEBUG=true` / `APP_ENV=local`** en el despliegue | Alta | Media | Crítico (fuga de secretos en trazas) | `backend/.env`; cualquier 500 expone stack + env |
| S5 | **Rate limit evadible con `X-Forwarded-For`** (chi `RealIP` reescribe `RemoteAddr` antes del limitador) | Alta | Alta | Alto (fuerza bruta ilimitada) | Tras agotar el límite, una petición con XFF falsa pasó (401) |
| S6 | **Enumeración de usuarios en `forgot-password`**: 200 si existe, 422 si no | Media | Alta | Medio (privacidad/phishing) | `{"message":"...sent"}` vs `{"errors":{"email":["El email seleccionado es inválido."]}}` |
| S7 | **Sin cabeceras de seguridad** (CSP, HSTS, XCTO, XFO, Referrer-Policy, Permissions-Policy) en backend y frontend | Media | Media | Medio (clickjacking, MIME sniffing, XSS) | Cabeceras ausentes en `:8001` y `:8080` |
| S8 | **CORS `Access-Control-Allow-Origin: *`** para cualquier origen | Media | Media | Medio (ataques desde terceros) | Preflight desde `evil.example` → `*` |
| S9 | **Evidencias 25 MB base64 en BD, sin validar tipo real** | Media | Media | Medio (DoS, bloat, bomba de descompresión) | `decodeJSONLarge` 25 MB; `file_path` TEXT |
| S10 | **JWT en `localStorage` sin CSP** (si hay XSS, robo de token) | Media | Baja | Alto | `token_store_web.dart` + ausencia de CSP |
| S11 | **Contenedor Go corre como root** (`FROM scratch`, `User=""`) | Baja | Baja | Medio | `docker inspect` |
| S12 | **`backend/.env` con permisos 777** | Baja | Baja | Medio | `ls -la backend/.env` |
| S13 | **Fuga de información menor**: `/api/health` con metadatos, listado de directorios en `/icons/`, `Server: SimpleHTTP/0.6 Python/3.12.3` | Baja | Alta | Bajo | Probado |
| S14 | **Sin HTTPS/TLS** en el despliegue (HTTP plano) | Alta (producción) | — | Alto | No hay proxy TLS; `serve_web.py` es HTTP |
| S15 | **Denylist de JWT en memoria**: logout no se propaga entre réplicas | Media (futuro) | Baja | Medio | `auth/denylist.go` |
| S16 | **CORS expone `Link`** (menor) | Baja | — | Bajo | `ExposedHeaders` |

### Controles que SÍ pasan (13 PASS)

- JWT: token ausente → 401; **alg=none rechazado**; firma manipulada rechazada; denylist de logout activa.
- Autorización: cliente no lee solicitudes de otro cliente (403), no acepta (403), no entra a `/users` ni `/rates` (403); técnico tampoco; admin sí (200).
- Inyección: SQLi en login y en `nearby` → 422 (consultas parametrizadas).
- Entrada: body >1 MB rechazado (400); campos desconocidos rechazados (400, `DisallowUnknownFields`).
- Rate limiting existe y devuelve 429 (aunque evadible por XFF, S5).
- Login no enumera (mismo 401 y mismo cuerpo).
- Secretos no rastreados en git (solo `.env.example`); `.env` raíz 600; `JWT_SECRET` de 64 caracteres.
- El servidor estático no sirve `.env`; `go vet` limpio.

## Plan de remediación (pasado por ub-mode)

### 1. First Make it Work — contención (P0, mismo día)

| Acción | Cómo | Esfuerzo |
|---|---|---|
| Cerrar S1 | Validar la **firma/checksum de Wompi** en el webhook (header `signature` + `checksum` con el secreto de integridad). Alternativa rápida: exigir cabecera secreta compartida. Volver idempotente el update. Aplicar en Go **y** Laravel. | 2–3 h |
| Cerrar S2/S3 | En `docker-compose.yml`: **no publicar** 5432/6379 (solo red interna) o bind a `127.0.0.1`; password fuerte a Postgres por env; `--requirepass` en Redis. | 0,5 h |
| Cerrar S4 | En despliegue: `APP_ENV=production`, `APP_DEBUG=false`; no exponer Laravel en LAN. | 0,25 h |

**Criterio:** re-ejecutar `python3 security/audit.py` → 0 críticos.

### 2. Then Make it Right — causas raíz (P1/P2)

| Acción | Cómo | Esfuerzo |
|---|---|---|
| S5 | Quitar `middleware.RealIP` o implementar lista de proxies de confianza; limitar por IP real + usuario; añadir bloqueo de cuenta tras N fallos. | 1–2 h |
| S6 | `forgot-password` responde **siempre 200** con mensaje genérico y envía correo real. | 0,5 h |
| S7 | Middleware de cabeceras en Go (CSP, HSTS, XCTO, XFO, Referrer-Policy, Permissions-Policy) y en nginx para el frontend. | 1–2 h |
| S8 | CORS restringido a `FRONTEND_ORIGIN` configurable; métodos/headers mínimos. | 0,5 h |
| S9 | Bajar límite a ~8 MB, validar magic bytes/tipo MIME y mover evidencias a almacenamiento de objetos (S3/MinIO) en lugar de base64 en BD. | 3–4 h |
| S10 | CSP estricta; evaluar token en cookie `HttpOnly`/`SameSite`. | 1–2 h |
| S14 | nginx + TLS (Let's Encrypt) + HSTS + redirect 80→443 (bloque D del plan de lanzamiento). | 2,5 h |

**Criterio:** 0 altos; pruebas S5/S6/S7/S8 pasan.

### 3. Follow Practice — proceso (P3)

- Contenedor Go non-root (`USER 10001`), `.env` chmod 600, ocultar `Server`, desactivar listado de directorios (nginx), health sin metadatos.
- Añadir `security/audit.py` como **job de CI** (bloquea merge si aparece CRÍTICA/ALTA).
- `govulncheck` + `flutter pub outdated` periódicos; denylist de logout en Redis para multi-réplica.
- Revisión OWASP ASVS L1 antes de la primera venta real.

## Opciones a evaluar (tradeoffs)

| Hallazgo | Opción A (correcta) | Opción B (rápida) | Opción C (no hacer) |
|---|---|---|---|
| S1 callback | Firma Wompi (checksum) | Cabecera secreta compartida | Deshabilitar hasta integrar (bloquea pagos) |
| S2/S3 red | Sacar puertos del compose (red interna) | Bind a 127.0.0.1 + passwords fuertes | Dejarlo (asume LAN confiable) |
| S5 rate limit | Quitar RealIP / proxies de confianza | Límite por usuario + IP | Aceptar el riesgo (brute force) |
| S9 evidencias | Validar + object storage | Solo bajar límite y validar tipo | Aceptar bloat/DoS |
| S14 TLS | nginx + certbot | TLS en el hosting (Netlify/Vercel) | Solo local |

## Mapa de riesgo (probabilidad × impacto)

```
Impacto
  Alto  │ S4,S10        S1,S2,S3
  Medio │ S13           S5,S7,S8,S9,S15
  Bajo  │               S11,S12,S16
        └──────────────────────────────
          Baja          Media        Alta  → Probabilidad
```

Prioridad: **S1, S2, S3** (P0) → **S4, S5, S14** (P1) → **S6–S10** (P2) → **S11–S16** (P3).

## Supuestos

- El entorno auditado es la simulación local del despliegue; en producción los puertos deben gestionarse distinto (proxy + red privada).
- `APP_DEBUG=true` y los secretos locales son de desarrollo; el riesgo es **desplegar este `.env` tal cual**.
- Los hallazgos S1 (callback) y S4 (debug) aplican a ambos backends por paridad de implementación.
