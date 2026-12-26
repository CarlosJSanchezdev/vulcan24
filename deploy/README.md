# Despliegue en producción (S14)

RoadAssist con **HTTPS obligatorio**. Hay dos formas de desplegarlo; la
**recomendada es Docker Compose** porque es reproducible y reutiliza la red
interna donde ya viven `backend-go`/`postgres`/`redis`.

El entorno local sigue en HTTP (para el móvil en LAN); esto aplica al servidor real.

```
deploy/
├── docker-compose.prod.yml   # nginx + certbot (stack de producción)
├── setup-server.sh           # bootstrap: build web + certificados + nginx
├── validate-tls.sh           # validación local del stack real (29 checks)
└── nginx/
    ├── roadassist.conf       # HTTP→HTTPS, TLS, SPA, proxy API, gzip
    └── security-headers.conf # HSTS/CSP/XCTO/XFO/Referrer/Permissions
```

## 1. DNS

| Registro | Tipo | Valor |
|---|---|---|
| `roadassist.co` | A | IP del servidor |
| `www.roadassist.co` | A/CNAME | IP del servidor |
| `api.roadassist.co` | A | IP del servidor |

## 2. Stack base en el servidor

```bash
git clone <repo> && cd Panku
docker compose up -d          # backend-go :8001, postgres, redis (red panku_default)
```

Variables de producción del backend (`docker compose` las toma del `.env` de la raíz):

```bash
JWT_SECRET_GO=<64 chars>
WOMPI_PUBLIC_KEY=...  WOMPI_PRIVATE_KEY=...  WOMPI_EVENTS_SECRET=...
FCM_SERVER_KEY=...
CORS_ALLOWED_ORIGINS=https://roadassist.co
TRUSTED_PROXIES=172.16.0.0/12     # CIDR de Docker donde vive nginx
```

## 3. nginx + certificados (recomendado)

```bash
DOMAIN=roadassist.co EMAIL=admin@roadassist.co ./deploy/setup-server.sh
```

`setup-server.sh` es idempotente y hace:

1. Comprueba docker, red, Flutter y DNS.
2. Compila el frontend con `--dart-define=API_BASE_URL=https://api.roadassist.co/api`.
3. Si no hay certificados, siembra un self-signed temporal para poder arrancar nginx.
4. Levanta `deploy/docker-compose.prod.yml` (nginx).
5. Emite los certificados con certbot (`--webroot`, 3 dominios).
6. Recarga nginx y verifica frontend/API en local con `--resolve` (sin depender del DNS).

`DRY_RUN=1` muestra los pasos sin construir ni emitir certificados.

**Renovación automática** (certbot en el servicio `certbot`, perfil `certs`). Añade
a `/etc/cron.d/roadassist-tls`:

```bash
0 3 * * * root cd /opt/roadassist && \
  docker compose -p roadassist -f deploy/docker-compose.prod.yml --profile certs \
    run --rm certbot renew --webroot -w /var/www/certbot --quiet && \
  docker compose -p roadassist -f deploy/docker-compose.prod.yml exec -T nginx nginx -s reload
```

## 4. Verificación

```bash
curl -I http://roadassist.co            # 301 → https
curl -I https://roadassist.co           # 200 + Strict-Transport-Security + CSP
curl -I https://api.roadassist.co/up    # 200
# La sesión web viaja en cookie HttpOnly; con HTTPS se marca Secure automáticamente.
# Puertos que NO deben responder desde fuera:
nc -zv <ip> 5432  # refused
nc -zv <ip> 6379  # refused
nc -zv <ip> 8000  # refused
nc -zv <ip> 8001  # refused
```

## 5. Validación local (sin servidor)

```bash
./deploy/validate-tls.sh
```

Levanta **el stack real de producción** (`docker-compose.prod.yml` + config
nginx sin sustituciones) en `:8081`/`:8443` con un certificado self-signed en la
misma ruta que deja certbot, y comprueba **29 puntos**: redirect 80→443,
HSTS/CSP/cabeceras, SPA fallback, caché de assets, gzip, HTTP/2, TLS 1.2+
(1.1 rechazado), proxy del API, cookie `Secure` + revocación en logout y CORS.
No toca el entorno de dev (`:8080`/`:8001`) y sale con código 0 solo si todo pasa.

## 6. Alternativa: nginx en el host (manual)

```bash
sudo apt install nginx certbot
sudo mkdir -p /etc/nginx/snippets /var/www/certbot
sudo cp deploy/nginx/security-headers.conf /etc/nginx/snippets/security-headers.conf
sudo cp deploy/nginx/roadassist.conf /etc/nginx/conf.d/roadassist.conf
sudo certbot certonly --webroot -w /var/www/certbot \
  -d roadassist.co -d www.roadassist.co -d api.roadassist.co
sudo nginx -t && sudo systemctl reload nginx
```

> ⚠️ El snippet de cabeceras **se incluye también dentro de cada `location`** que
> define su propio `add_header` (assets, `index.html`): nginx **no hereda**
> `add_header` del server cuando el location declara uno, así que sin esos
> `include` la página principal salía sin CSP/HSTS.

Renovación: `certbot.timer` (systemd) o cron `certbot renew --quiet`, seguido de
`nginx -s reload`.

## 7. Checklist de cabeceras

- `Strict-Transport-Security`
- `X-Content-Type-Options: nosniff`
- `X-Frame-Options: DENY`
- `Referrer-Policy: strict-origin-when-cross-origin`
- `Permissions-Policy`
- `Content-Security-Policy` (enforcing; validada con la app en local)

## Alternativa gestionada

Frontend en **Netlify/Vercel** (TLS automático y HSTS) + API detrás de un proxy
TLS gestionado. En ese caso, copiar `deploy/nginx` solo si se autohospeda.
