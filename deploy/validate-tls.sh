#!/usr/bin/env bash
# Valida en local el stack de producción REAL (deploy/docker-compose.prod.yml +
# deploy/nginx/roadassist.conf) sin tocar el entorno de desarrollo (:8080/:8001).
#
# Levanta nginx en :8081/:8443 con certificados self-signed colocados en la misma
# ruta que espera la config de producción (/etc/letsencrypt/live/<dominio>), de
# modo que se valida el artefacto exacto que se despliega (sin sustituciones).
#
# Comprueba: redirect 80→443, HSTS/CSP/cabeceras, SPA fallback, caché de assets,
# gzip, HTTP/2, TLS 1.2+ (1.1 rechazado), proxy del API, cookie Secure con
# revocación en logout y CORS.
#
# Uso:  ./deploy/validate-tls.sh
# Requisitos: docker (con compose), openssl, curl y el stack de desarrollo arriba.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d /tmp/roadassist-tls.XXXXXX)"
PROJECT="roadassist-tls-test"
NET="${COMPOSE_NETWORK:-panku_default}"
PORT_HTTP="${TLS_TEST_HTTP_PORT:-8081}"
PORT_HTTPS="${TLS_TEST_HTTPS_PORT:-8443}"
DOMAIN="roadassist.co"
API_DOMAIN="api.roadassist.co"
COMPOSE=(docker compose -p "$PROJECT" -f "$ROOT/deploy/docker-compose.prod.yml")
PASS=0
FAIL=0

ok()  { echo "  ✅ $1"; PASS=$((PASS + 1)); }
ko()  { echo "  ❌ $1"; FAIL=$((FAIL + 1)); }
chk() { if [ "$1" = "$2" ]; then ok "$3 ($1)"; else ko "$3 (esperado $2, got ${1:-vacío})"; fi; }

cleanup() {
  "${COMPOSE[@]}" down -v >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

echo "== 0. Preparación =="
if ! docker network inspect "$NET" >/dev/null 2>&1; then
  echo "  ❌ red docker '$NET' no existe (levanta el stack: docker compose up -d)" >&2
  exit 1
fi
if [ ! -d "$ROOT/frontend/build/web" ]; then
  echo "  ❌ falta frontend/build/web (compila: flutter build web --release --web-renderer html)" >&2
  exit 1
fi
command -v openssl >/dev/null || { echo "  ❌ falta openssl" >&2; exit 1; }
"${COMPOSE[@]}" config -q || { echo "  ❌ docker-compose.prod.yml inválido" >&2; exit 1; }
ok "compose válido y red '$NET' presente"

# Certificado self-signed en la MISMA estructura que deja certbot.
mkdir -p "$WORK/letsencrypt/live/$DOMAIN" "$WORK/letsencrypt/live/$API_DOMAIN"
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=$DOMAIN" \
  -addext "subjectAltName=DNS:$DOMAIN,DNS:www.$DOMAIN,DNS:$API_DOMAIN,IP:127.0.0.1" \
  -keyout "$WORK/frontend.key" -out "$WORK/frontend.crt" >/dev/null 2>&1
for d in "$DOMAIN" "$API_DOMAIN"; do
  cp "$WORK/frontend.crt" "$WORK/letsencrypt/live/$d/fullchain.pem"
  cp "$WORK/frontend.key" "$WORK/letsencrypt/live/$d/privkey.pem"
done
ok "certificado self-signed en /etc/letsencrypt/live/{$DOMAIN,$API_DOMAIN}"

CURL=(curl -sk --connect-timeout 5 --max-time 15 \
  --resolve "$DOMAIN:$PORT_HTTPS:127.0.0.1" \
  --resolve "$API_DOMAIN:$PORT_HTTPS:127.0.0.1")

echo "== 1. Arranque del stack de producción =="
HTTP_PORT="$PORT_HTTP" HTTPS_PORT="$PORT_HTTPS" \
CERTBOT_CERTS="$WORK/letsencrypt" \
WEB_ROOT="$ROOT/frontend/build/web" \
COMPOSE_NETWORK="$NET" \
  "${COMPOSE[@]}" up -d nginx >/dev/null
for _ in $(seq 1 60); do
  "${CURL[@]}" -o /dev/null "https://$DOMAIN:$PORT_HTTPS/" && break
  sleep 0.5
done
if "${CURL[@]}" -o /dev/null "https://$DOMAIN:$PORT_HTTPS/"; then
  ok "nginx (compose prod) responde por HTTPS"
else
  echo "  ❌ nginx no responde; logs:" >&2
  "${COMPOSE[@]}" logs nginx 2>&1 | tail -20 >&2
  exit 1
fi



echo "== 2. HTTP → HTTPS =="
chk "$(curl -s --connect-timeout 5 --max-time 10 -o /dev/null -w '%{http_code}' -H "Host: $DOMAIN" "http://127.0.0.1:$PORT_HTTP/")" "301" "redirect 80→443"
loc=$(curl -s --connect-timeout 5 --max-time 10 -o /dev/null -w '%{redirect_url}' -H "Host: $DOMAIN" "http://127.0.0.1:$PORT_HTTP/")
case "$loc" in https://*) ok "Location: $loc" ;; *) ko "Location no es https: $loc" ;; esac

echo "== 3. Frontend y cabeceras de seguridad =="
headers=$("${CURL[@]}" -D - -o /dev/null "https://$DOMAIN:$PORT_HTTPS/")
chk "$(printf '%s' "$headers" | head -1 | awk '{print $2}')" "200" "HTTPS frontend 200"
for h in strict-transport-security content-security-policy x-content-type-options \
         x-frame-options referrer-policy permissions-policy; do
  if printf '%s' "$headers" | grep -qi "^$h:"; then ok "cabecera $h"; else ko "falta cabecera $h"; fi
done
if printf '%s' "$headers" | grep -qi "content-security-policy:.*$API_DOMAIN"; then
  ok "CSP connect-src apunta al API ($API_DOMAIN)"
else
  ko "CSP no referencia el dominio del API"
fi

echo "== 4. SPA fallback y caché de assets =="
chk "$("${CURL[@]}" -o /dev/null -w '%{http_code}' "https://$DOMAIN:$PORT_HTTPS/login")" "200" "SPA fallback /login"
cc=$("${CURL[@]}" -D - -o /dev/null "https://$DOMAIN:$PORT_HTTPS/main.dart.js" | grep -i '^cache-control:' | tr -d '\r')
case "$cc" in *immutable*) ok "assets con caché larga ($cc)" ;; *) ko "cache de assets inesperada: ${cc:-vacío}" ;; esac

echo "== 5. Gzip y HTTP/2 =="
enc=$("${CURL[@]}" -H 'Accept-Encoding: gzip' -D - -o /dev/null "https://$DOMAIN:$PORT_HTTPS/" | grep -i '^content-encoding:' | tr -d '\r')
case "$enc" in *gzip*) ok "gzip activo ($enc)" ;; *) ko "sin gzip: ${enc:-vacío}" ;; esac
chk "$("${CURL[@]}" --http2 -o /dev/null -w '%{http_version}' "https://$DOMAIN:$PORT_HTTPS/")" "2" "HTTP/2"

echo "== 6. TLS =="
if "${CURL[@]}" --tlsv1.1 --tls-max 1.1 -o /dev/null "https://$DOMAIN:$PORT_HTTPS/"; then
  ko "TLS 1.1 aceptado (debería rechazarse)"
else
  ok "TLS 1.1 rechazado"
fi
if "${CURL[@]}" --tlsv1.2 -o /dev/null "https://$DOMAIN:$PORT_HTTPS/"; then
  ok "TLS 1.2 aceptado"
else
  ko "TLS 1.2 rechazado"
fi

echo "== 7. API a través de nginx =="
chk "$("${CURL[@]}" -o /dev/null -w '%{http_code}' "https://$API_DOMAIN:$PORT_HTTPS/api/health")" "200" "api /health 200"
chk "$("${CURL[@]}" "https://$API_DOMAIN:$PORT_HTTPS/api/health")" '{"status":"ok"}' "api /health sin metadatos"
chk "$("${CURL[@]}" "https://$API_DOMAIN:$PORT_HTTPS/up")" "ok" "/up ok"

echo "== 8. Cookie de sesión Secure + logout revoca (S10/S15) =="
JAR="$WORK/jar.txt"
login=$("${CURL[@]}" -c "$JAR" -D - -o /dev/null -X POST "https://$API_DOMAIN:$PORT_HTTPS/api/auth/login" \
  -H 'Content-Type: application/json' -H 'Accept: application/json' \
  -d '{"email":"carlos@example.com","password":"password"}')
set_cookie=$(printf '%s' "$login" | grep -i '^set-cookie:' | tr -d '\r')
case "$set_cookie" in *Secure*) ok "cookie marcada Secure (bajo HTTPS)" ;; *) ko "cookie sin Secure: ${set_cookie:-vacía}" ;; esac
case "$set_cookie" in *HttpOnly*) ok "cookie HttpOnly" ;; *) ko "cookie sin HttpOnly" ;; esac
chk "$("${CURL[@]}" -b "$JAR" -o /dev/null -w '%{http_code}' -H 'Accept: application/json' "https://$API_DOMAIN:$PORT_HTTPS/api/auth/me")" "200" "/auth/me con cookie"
chk "$("${CURL[@]}" -b "$JAR" -X POST -o /dev/null -w '%{http_code}' -H 'Accept: application/json' "https://$API_DOMAIN:$PORT_HTTPS/api/auth/logout")" "200" "logout"
chk "$("${CURL[@]}" -b "$JAR" -o /dev/null -w '%{http_code}' -H 'Accept: application/json' "https://$API_DOMAIN:$PORT_HTTPS/api/auth/me")" "401" "token revocado tras logout"

echo "== 9. CORS =="
# En producción el frontend debe estar en CORS_ALLOWED_ORIGINS; aquí se valida
# la política de mismo host y el rechazo de terceros.
acao=$("${CURL[@]}" -D - -o /dev/null -X OPTIONS "https://$API_DOMAIN:$PORT_HTTPS/api/auth/login" \
  -H "Origin: https://$API_DOMAIN:$PORT_HTTPS" -H 'Access-Control-Request-Method: POST' \
  -H 'Access-Control-Request-Headers: content-type' | grep -i '^access-control-allow-origin:' | tr -d '\r')
case "$acao" in *"$API_DOMAIN:$PORT_HTTPS"*) ok "CORS permite el mismo host" ;; *) ko "CORS no permite el mismo host: ${acao:-vacío}" ;; esac
acao_evil=$("${CURL[@]}" -D - -o /dev/null -X OPTIONS "https://$API_DOMAIN:$PORT_HTTPS/api/auth/login" \
  -H 'Origin: https://evil.example' -H 'Access-Control-Request-Method: POST' | grep -i '^access-control-allow-origin:' | tr -d '\r')
if [ -z "$acao_evil" ]; then ok "CORS rechaza terceros"; else ko "CORS acepta evil.example: $acao_evil"; fi

echo
echo "== Resultado: ${PASS} PASS, ${FAIL} FAIL =="
[ "$FAIL" -eq 0 ]
