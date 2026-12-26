#!/usr/bin/env bash
# Bootstrap idempotente de producción: build del frontend + certificados TLS +
# nginx (deploy/docker-compose.prod.yml). Pensado para un servidor nuevo.
#
# Uso:
#   DOMAIN=roadassist.co EMAIL=admin@roadassist.co ./deploy/setup-server.sh
#
# Requisitos:
#   - Docker con compose y el stack base levantado (`docker compose up -d`).
#   - Flutter (en PATH o FLUTTER_BIN=...).
#   - DNS: A de $DOMAIN, www.$DOMAIN y api.$DOMAIN apuntando a este servidor.
#   - Puertos 80 y 443 libres.
#
# DRY_RUN=1 imprime los pasos sin construir ni emitir certificados.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="${COMPOSE_PROJECT:-roadassist}"
COMPOSE=(docker compose -p "$PROJECT" -f "$ROOT/deploy/docker-compose.prod.yml")
DOMAIN="${DOMAIN:-roadassist.co}"
API_DOMAIN="api.$DOMAIN"
EMAIL="${EMAIL:-}"
FLUTTER="${FLUTTER_BIN:-$(command -v flutter || true)}"
[ -n "$FLUTTER" ] || FLUTTER="$HOME/.flutter/flutter/bin/flutter"
NET="${COMPOSE_NETWORK:-panku_default}"
DRY_RUN="${DRY_RUN:-0}"

log() { printf '\n== %s ==\n' "$1"; }
die() { echo "ERROR: $1" >&2; exit 1; }
run() {
  if [ "$DRY_RUN" = "1" ]; then
    printf '  [dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

log "0. Comprobaciones"
command -v docker >/dev/null 2>&1 || die "falta docker"
docker info >/dev/null 2>&1 || die "docker no responde"
docker network inspect "$NET" >/dev/null 2>&1 || die "red '$NET' no existe (levanta el stack base: docker compose up -d)"
[ -x "$FLUTTER" ] || die "flutter no encontrado (define FLUTTER_BIN o añádelo al PATH)"
[ -n "$EMAIL" ] || die "define EMAIL=tu@correo.com (Let's Encrypt lo exige)"
"${COMPOSE[@]}" config -q || die "deploy/docker-compose.prod.yml inválido"
getent hosts "$DOMAIN" >/dev/null 2>&1 \
  && echo "  DNS: $DOMAIN resuelve" \
  || echo "  AVISO: $DOMAIN no resuelve todavía; los certificados fallarán hasta que el DNS apunte aquí"

log "1. Build del frontend (API: https://$API_DOMAIN/api)"
run bash -c "cd '$ROOT/frontend' && '$FLUTTER' build web --release --web-renderer html --dart-define='API_BASE_URL=https://$API_DOMAIN/api'"

log "2. Certificados: comprobar si ya existen"
if [ "$DRY_RUN" = "1" ]; then
  echo "  [dry-run] comprobar /etc/letsencrypt/live/$DOMAIN y, si falta, sembrar self-signed"
elif "${COMPOSE[@]}" --profile certs run --rm --entrypoint sh certbot \
     -c "test -f /etc/letsencrypt/live/$DOMAIN/fullchain.pem" >/dev/null 2>&1; then
  echo "  certificados existentes: no se reemiten"
else
  echo "  generando certificado temporal self-signed para poder arrancar nginx"
  WORK="$(mktemp -d /tmp/roadassist-cert.XXXXXX)"
  trap 'rm -rf "$WORK"' EXIT
  openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj "/CN=$DOMAIN" \
    -addext "subjectAltName=DNS:$DOMAIN,DNS:www.$DOMAIN,DNS:$API_DOMAIN" \
    -keyout "$WORK/privkey.pem" -out "$WORK/fullchain.pem" >/dev/null 2>&1
  "${COMPOSE[@]}" --profile certs run --rm --entrypoint sh \
    -v "$WORK:/src:ro" certbot -c "
      mkdir -p /etc/letsencrypt/live/$DOMAIN /etc/letsencrypt/live/$API_DOMAIN
      cp /src/fullchain.pem /src/privkey.pem /etc/letsencrypt/live/$DOMAIN/
      cp /src/fullchain.pem /src/privkey.pem /etc/letsencrypt/live/$API_DOMAIN/
    "
fi

log "3. Arrancar nginx (HTTP + HTTPS con el certificado disponible)"
run "${COMPOSE[@]}" up -d nginx

log "4. Emitir/renovar certificados Let's Encrypt (webroot)"
run "${COMPOSE[@]}" --profile certs run --rm certbot certonly \
  --webroot -w /var/www/certbot \
  --email "$EMAIL" --agree-tos --no-eff-email --keep-until-expiring \
  -d "$DOMAIN" -d "www.$DOMAIN" -d "$API_DOMAIN"

log "5. Recargar nginx con los certificados reales"
run "${COMPOSE[@]}" exec -T nginx nginx -s reload

log "6. Verificación local (sin depender del DNS)"
if [ "$DRY_RUN" = "1" ]; then
  echo "  [dry-run] curl --resolve $DOMAIN:443:127.0.0.1 https://$DOMAIN/  y  https://$API_DOMAIN/up"
  exit 0
fi
CURL_CHECK=(curl -s --connect-timeout 5 --max-time 15 -o /dev/null -w '%{http_code}')
front=$("${CURL_CHECK[@]}" --resolve "$DOMAIN:443:127.0.0.1" "https://$DOMAIN/")
api=$("${CURL_CHECK[@]}" --resolve "$API_DOMAIN:443:127.0.0.1" "https://$API_DOMAIN/up" 2>/dev/null || echo "000")
printf '  frontend: HTTP %s\n  api /up:  HTTP %s\n' "$front" "$api"
[ "$front" = "200" ] || die "el frontend no responde 200 por HTTPS (revisa: ${COMPOSE[*]} logs nginx)"
[ "$api" = "200" ] || die "el API no responde 200 por HTTPS (revisa el stack base y el upstream backend-go)"

cat <<EOF

== Listo ==
Frontend: https://$DOMAIN
API:      https://$API_DOMAIN

Renovación automática (añade a /etc/cron.d/roadassist-tls):
0 3 * * * root cd $ROOT && \\
  docker compose -p $PROJECT -f deploy/docker-compose.prod.yml --profile certs run --rm certbot renew --webroot -w /var/www/certbot --quiet && \\
  docker compose -p $PROJECT -f deploy/docker-compose.prod.yml exec -T nginx nginx -s reload

Recuerda en el stack base (backend-go):
  CORS_ALLOWED_ORIGINS=https://$DOMAIN
  TRUSTED_PROXIES=<CIDR del servidor de nginx>   # p. ej. 172.16.0.0/12
EOF
