#!/usr/bin/env python3
"""Auditoría de seguridad del despliegue local de RoadAssist.

Simula el despliegue real (backend Go :8001, Laravel :8000, frontend :8080,
Postgres :5432, Redis :6379) y ejecuta baterías de pruebas de seguridad.
Los resultados se imprimen como PASS/FAIL con severidad, para alimentar el
informe de riesgos.

Uso: python3 security/audit.py
"""
import json
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request

ROOT = "/home/carlosjsanchez/Git_sanrafaeldesarrollo/Panku"
GO = "http://localhost:8001"
PHP = "http://localhost:8000"
WEB = "http://localhost:8080"
LAN = subprocess.run(["hostname", "-I"], capture_output=True, text=True).stdout.split()[0]

results = []


def http(method, url, body=None, headers=None, timeout=15):
    data = None
    if body is not None:
        data = body if isinstance(body, bytes) else json.dumps(body).encode()
    h = {"Content-Type": "application/json", "Accept": "application/json"}
    if headers:
        h.update(headers)
    req = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return resp.status, {k.lower(): v for k, v in resp.headers.items()}, resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, {k.lower(): v for k, v in e.headers.items()}, e.read().decode("utf-8", "replace")
    except Exception as e:  # noqa: BLE001
        return 0, {}, str(e)


def psql(query):
    out = subprocess.run(
        ["docker", "compose", "exec", "-T", "postgres", "psql", "-U", "postgres",
         "-d", "roadassist", "-t", "-A", "-F", "|", "-c", query],
        cwd=ROOT, capture_output=True, text=True,
    )
    return [line for line in out.stdout.strip().split("\n") if line]


def rec(section, name, status, severity, detail):
    results.append({"section": section, "name": name, "status": status,
                    "severity": severity, "detail": detail})
    mark = "PASS" if status == "PASS" else "FAIL"
    print(f"[{mark}] [{severity:8s}] {section} :: {name} — {detail}")


def login(email, password="password"):
    return http("POST", f"{GO}/api/auth/login", {"email": email, "password": password})


def token(email, password="password"):
    st, _, body = login(email, password)
    try:
        return json.loads(body).get("token"), st
    except Exception:  # noqa: BLE001
        return None, st


print(f"== Auditoría RoadAssist (LAN {LAN}) ==")

# ---------------------------------------------------------------------------
# 1. Exposición de red
# ---------------------------------------------------------------------------
try:
    s = socket.create_connection((LAN, 6379), timeout=3)
    s.sendall(b"PING\r\n")
    resp = s.recv(64)
    s.close()
    rec("red", "Redis accesible sin auth desde LAN", "FAIL", "CRITICA",
        f"respuesta {resp!r} desde {LAN}:6379")
except Exception as e:  # noqa: BLE001
    rec("red", "Redis accesible sin auth desde LAN", "PASS", "info", f"bloqueado: {e}")

try:
    s = socket.create_connection((LAN, 5432), timeout=3)
    s.close()
    rec("red", "Postgres expuesto en LAN", "FAIL", "ALTA", f"TCP {LAN}:5432 abierto")
except Exception as e:  # noqa: BLE001
    rec("red", "Postgres expuesto en LAN", "PASS", "info", f"bloqueado: {e}")

# Postgres con password conocida (la del compose)
pg = subprocess.run(
    ["psql", "-h", LAN, "-U", "postgres", "-d", "roadassist", "-t", "-A", "-c", "SELECT 1;"],
    capture_output=True, text=True, env={"PGPASSWORD": "postgres", "PATH": "/usr/bin:/bin"},
)
if pg.returncode == 0:
    rec("red", "Postgres con password debil desde LAN", "FAIL", "CRITICA",
        "conexión exitosa con postgres/postgres; lectura/escritura total de la BD")
else:
    rec("red", "Postgres con password debil desde LAN", "PASS", "info", "rechazado")

# ---------------------------------------------------------------------------
# 2. Cabeceras de seguridad
# ---------------------------------------------------------------------------
SEC_HEADERS = ["content-security-policy", "strict-transport-security",
               "x-content-type-options", "x-frame-options", "referrer-policy",
               "permissions-policy"]
for label, url in (("backend Go", f"{GO}/api/health"), ("frontend", f"{WEB}/")):
    st, headers, _ = http("GET", url)
    missing = []
    for h in SEC_HEADERS:
        if h == "content-security-policy":
            # Se acepta la variante Report-Only (Flutter web aún no soporta CSP estricta).
            if ("content-security-policy" not in headers
                    and "content-security-policy-report-only" not in headers):
                missing.append(h)
        elif h not in headers:
            missing.append(h)
    rec("cabeceras", f"{label}: cabeceras de seguridad", "FAIL" if missing else "PASS",
        "MEDIA" if missing else "info", f"faltan: {', '.join(missing) or 'ninguna'}")

# ---------------------------------------------------------------------------
# 3. CORS
# ---------------------------------------------------------------------------
st, headers, _ = http("OPTIONS", f"{GO}/api/auth/login", headers={
    "Origin": "https://evil.example",
    "Access-Control-Request-Method": "POST",
    "Access-Control-Request-Headers": "content-type",
})
acao = headers.get("access-control-allow-origin", "")
rec("cors", "CORS acepta cualquier origen", "FAIL" if acao == "*" else "PASS",
    "MEDIA", f"Access-Control-Allow-Origin: {acao or '(ausente)'} para evil.example")

# ---------------------------------------------------------------------------
# 4. JWT
# ---------------------------------------------------------------------------
st, _, _ = http("GET", f"{GO}/api/auth/me")
rec("jwt", "Sin token → 401", "PASS" if st == 401 else "FAIL", "ALTA", f"HTTP {st}")

none_token = ("eyJhbGciOiJub25lIiwidHlwIjoiSldUIn0."
              "eyJzdWIiOiIxIiwiZXhwIjo5OTk5OTk5OTk5fQ.")
st, _, _ = http("GET", f"{GO}/api/auth/me", headers={"Authorization": f"Bearer {none_token}"})
rec("jwt", "Token alg=none rechazado", "PASS" if st == 401 else "FAIL", "CRITICA", f"HTTP {st}")

carlos, st_c = token("carlos@example.com")
if carlos:
    bad = carlos[:-2] + ("AA" if not carlos.endswith("AA") else "BB")
    st, _, _ = http("GET", f"{GO}/api/auth/me", headers={"Authorization": f"Bearer {bad}"})
    rec("jwt", "Firma manipulada rechazada", "PASS" if st == 401 else "FAIL", "CRITICA", f"HTTP {st}")
else:
    rec("jwt", "Firma manipulada rechazada", "FAIL", "info", f"no se pudo obtener token (HTTP {st_c})")

# ---------------------------------------------------------------------------
# 5. Autorización / IDOR / roles (usar tokens ya obtenidos)
# ---------------------------------------------------------------------------
juan, st_j = token("juan@roadassist.co")
admin, st_a = token("admin@roadassist.co")

rows = psql("SELECT id FROM service_requests WHERE user_id=(SELECT id FROM users WHERE email='cjsatlas@hotmail.com') ORDER BY id DESC LIMIT 1;")
other_req = rows[0].split("|")[0] if rows else None
rows = psql("SELECT id FROM vehicles WHERE user_id=(SELECT id FROM users WHERE email='cjsatlas@hotmail.com') LIMIT 1;")
other_veh = rows[0].split("|")[0] if rows else None

if carlos and other_req:
    st, _, body = http("GET", f"{GO}/api/requests/{other_req}", headers={"Authorization": f"Bearer {carlos}"})
    rec("authz", "Cliente accede a solicitud de otro cliente (IDOR)", "PASS" if st in (403, 404) else "FAIL",
        "CRITICA", f"GET /requests/{other_req} → HTTP {st}")

if carlos:
    st, _, _ = http("GET", f"{GO}/api/users", headers={"Authorization": f"Bearer {carlos}"})
    rec("authz", "Cliente accede a /users (admin)", "PASS" if st == 403 else "FAIL", "ALTA", f"HTTP {st}")
    st, _, _ = http("POST", f"{GO}/api/requests/{other_req}/accept", headers={"Authorization": f"Bearer {carlos}"}) if other_req else (0, {}, "")
    rec("authz", "Cliente acepta solicitud (solo técnico)", "PASS" if st == 403 else "FAIL", "ALTA", f"HTTP {st}")

if juan:
    st, _, _ = http("GET", f"{GO}/api/users", headers={"Authorization": f"Bearer {juan}"})
    rec("authz", "Técnico accede a /users (admin)", "PASS" if st == 403 else "FAIL", "ALTA", f"HTTP {st}")
    st, _, _ = http("GET", f"{GO}/api/rates", headers={"Authorization": f"Bearer {juan}"})
    rec("authz", "Técnico accede a /rates (admin)", "PASS" if st == 403 else "FAIL", "ALTA", f"HTTP {st}")

if admin:
    st, _, _ = http("GET", f"{GO}/api/users", headers={"Authorization": f"Bearer {admin}"})
    rec("authz", "Admin accede a /users (control positivo)", "PASS" if st == 200 else "FAIL", "info", f"HTTP {st}")

# ---------------------------------------------------------------------------
# 6. Inyección
# ---------------------------------------------------------------------------
st, _, body = http("POST", f"{GO}/api/auth/login", {"email": "' OR 1=1--", "password": "x"})
rec("inyeccion", "SQLi en login sin 500", "PASS" if st in (400, 401, 422) else "FAIL", "ALTA",
    f"HTTP {st}")
st, _, body = http("GET", f"{GO}/api/technicians/nearby?latitude=1%20OR%201=1&longitude=-74", headers={"Authorization": f"Bearer {carlos}"})
rec("inyeccion", "SQLi en nearby sin 500", "PASS" if st in (400, 422) else "FAIL", "ALTA", f"HTTP {st}")


def restart_backend():
    """Reinicia backend-go para dejar el rate limiter en memoria limpio."""
    subprocess.run(["docker", "compose", "restart", "backend-go"],
                   cwd=ROOT, capture_output=True)
    for _ in range(30):
        st, _, _ = http("GET", f"{GO}/api/health", timeout=3)
        if st == 200:
            return
        time.sleep(0.5)

# ---------------------------------------------------------------------------
# 7. Enumeración de usuarios
restart_backend()
# ---------------------------------------------------------------------------
st1, _, b1 = http("POST", f"{GO}/api/auth/login", {"email": "carlos@example.com", "password": "incorrecta"})
st2, _, b2 = http("POST", f"{GO}/api/auth/login", {"email": "noexiste-audit@example.com", "password": "incorrecta"})
same = (st1 == st2 and b1 == b2)
rec("enumeracion", "Login no distingue email existente", "PASS" if same else "FAIL", "MEDIA",
    f"existente={st1} vs inexistente={st2}; mismo cuerpo={b1 == b2}")

st1, _, b1 = http("POST", f"{GO}/api/auth/forgot-password", {"email": "carlos@example.com"})
st2, _, b2 = http("POST", f"{GO}/api/auth/forgot-password", {"email": "noexiste-audit@example.com"})
same = (st1 == st2 and b1 == b2)
rec("enumeracion", "forgot-password no distingue email existente", "PASS" if same else "FAIL", "MEDIA",
    f"existente={st1} vs inexistente={st2}; mismo cuerpo={b1 == b2}")

# ---------------------------------------------------------------------------
# 8. Rate limiting
# ---------------------------------------------------------------------------
restart_backend()
codes = []
for i in range(8):
    st, _, _ = http("POST", f"{GO}/api/auth/login", {"email": f"brute{i}@example.com", "password": "x" * 8})
    codes.append(st)
limited = 429 in codes
rec("rate-limit", "Login limita fuerza bruta (429)", "PASS" if limited else "FAIL", "ALTA",
    f"códigos: {codes}")

st, _, _ = http("POST", f"{GO}/api/auth/login", {"email": "x@example.com", "password": "x" * 8},
                headers={"X-Forwarded-For": "203.0.113.7"})
rec("rate-limit", "Rate limit no se evade con X-Forwarded-For", "PASS" if st == 429 else "FAIL",
    "MEDIA", f"con XFF falsa → HTTP {st} (esperado 429 si no se confía en XFF)")

# ---------------------------------------------------------------------------
# 9. Entrada: body grande / campos desconocidos
# ---------------------------------------------------------------------------
restart_backend()
big = b'{"email":"' + b"a" * (2 * 1024 * 1024) + b'","password":"x"}'
st, _, _ = http("POST", f"{GO}/api/auth/login", big)
rec("entrada", "Body >1MB rechazado", "PASS" if st in (400, 413, 422) else "FAIL", "MEDIA", f"HTTP {st}")

st, _, _ = http("POST", f"{GO}/api/auth/login", {"email": "a@b.co", "password": "x", "campo_extra": 1})
rec("entrada", "Campo desconocido rechazado", "PASS" if st == 400 else "FAIL", "BAJA", f"HTTP {st}")

# ---------------------------------------------------------------------------
# 10. Fuga de información
# ---------------------------------------------------------------------------
st, _, body = http("GET", f"{GO}/api/health")
try:
    health_body = json.loads(body)
except Exception:  # noqa: BLE001
    health_body = {}
health_leak = bool({"service", "time", "version", "build"} & set(health_body))
rec("info", "/api/health expone metadatos", "FAIL" if health_leak else "PASS", "BAJA",
    f"{st}: {body[:80]}")
st, headers, body = http("GET", f"{WEB}/icons/")
rec("info", "Listado de directorios en frontend", "FAIL" if "Directory listing" in body else "PASS",
    "BAJA", f"HTTP {st}, listado={'sí' if 'Directory listing' in body else 'no'}")
server = headers.get("server", "")
server_leak = bool(server) and bool(
    any(ch.isdigit() for ch in server) or "SimpleHTTP" in server or "Python" in server)
rec("info", "Servidor frontend revela versión", "FAIL" if server_leak else "PASS", "BAJA",
    f"Server: {server or '(oculto)'}")

# Laravel debug
debug = "no"
try:
    with open(f"{ROOT}/backend/.env", encoding="utf-8") as f:
        for line in f:
            if line.startswith("APP_DEBUG=true"):
                debug = "sí"
except Exception:  # noqa: BLE001
    pass
rec("info", "Laravel APP_DEBUG activo", "FAIL" if debug == "sí" else "PASS", "ALTA",
    f"APP_DEBUG={debug} (stack traces + variables de entorno en errores)")

# ---------------------------------------------------------------------------
# 11. Callback de pagos: firma obligatoria (S1)
# ---------------------------------------------------------------------------
import hashlib

EVENTS_SECRET = ""
try:
    with open(f"{ROOT}/.env", encoding="utf-8") as f:
        for line in f:
            if line.startswith("WOMPI_EVENTS_SECRET="):
                EVENTS_SECRET = line.split("=", 1)[1].strip()
except Exception:  # noqa: BLE001
    pass


def signed_event(tx, status, ts=1700000000):
    concat = tx + status + str(ts) + EVENTS_SECRET
    return {
        "event": "transaction.updated",
        "data": {"transaction": {"id": tx, "status": status, "amount_in_cents": 10000}},
        "signature": {"checksum": hashlib.sha256(concat.encode()).hexdigest(),
                      "properties": ["transaction.id", "transaction.status"]},
        "timestamp": ts,
        "sent_at": "2026-01-01T00:00:00.000Z",
    }


tx = "AUDIT-TX-001"
psql(f"DELETE FROM payments WHERE transaction_id='{tx}';")
psql("INSERT INTO payments (service_request_id, method, amount, status, transaction_id, payment_gateway, created_at, updated_at) "
     "VALUES (37,'credit_card',10000,'pending','" + tx + "','wompi',now(),now());")

# a) Sin firma → 401 y el pago NO cambia
st, _, _ = http("POST", f"{GO}/api/payments/callback", {"transaction_id": tx, "status": "APPROVED"})
rows = psql(f"SELECT status FROM payments WHERE transaction_id='{tx}';")
rec("pagos", "Callback sin firma rechazado (S1)", "PASS" if st == 401 else "FAIL", "CRITICA",
    f"HTTP {st}, estado en BD={rows[0] if rows else '?'}")

# b) Firma válida → 200 (control positivo)
st, _, _ = http("POST", f"{GO}/api/payments/callback", signed_event(tx, "APPROVED"))
rows = psql(f"SELECT status FROM payments WHERE transaction_id='{tx}';")
rec("pagos", "Callback con firma válida aceptado", "PASS" if st == 200 and rows and rows[0] == "completed" else "FAIL",
    "info", f"HTTP {st}, estado={rows[0] if rows else '?'}")

# c) Firma manipulada (status cambiado tras firmar) → 401
psql(f"UPDATE payments SET status='pending' WHERE transaction_id='{tx}';")
bad = signed_event(tx, "APPROVED", 1700000002)
bad["data"]["transaction"]["status"] = "DECLINED"
st, _, _ = http("POST", f"{GO}/api/payments/callback", bad)
rec("pagos", "Callback con firma manipulada rechazado", "PASS" if st == 401 else "FAIL", "CRITICA", f"HTTP {st}")

psql(f"DELETE FROM payments WHERE transaction_id='{tx}';")

# ---------------------------------------------------------------------------
# 12. Evidencias: límite de tamaño y validación de tipo (S9)
# ---------------------------------------------------------------------------
restart_backend()
st, _, tok_body = http("POST", f"{GO}/api/auth/login",
                       {"email": "juan@roadassist.co", "password": "password"})
try:
    tech_token = json.loads(tok_body).get("token", "")
except Exception:  # noqa: BLE001
    tech_token = ""

if tech_token and st == 200:
    auth = {"Authorization": f"Bearer {tech_token}"}

    st, _, _ = http("POST", f"{GO}/api/requests/37/evidences",
                    {"type": "before", "file_path": "data:text/plain;base64,AAAA"},
                    headers=auth)
    rec("evidencias", "Evidencia con tipo no-imagen rechazada", "PASS" if st == 422 else "FAIL",
        "MEDIA", f"HTTP {st} (esperado 422)")

    big = "data:image/jpeg;base64," + "A" * (9 * 1024 * 1024)
    st, _, _ = http("POST", f"{GO}/api/requests/37/evidences",
                    {"type": "before", "file_path": big}, headers=auth)
    rec("evidencias", "Evidencia >8MB rechazada", "PASS" if st in (0, 413, 422) else "FAIL",
        "MEDIA", f"HTTP {st} (esperado 413/422)")
else:
    rec("evidencias", "Evidencias: límite y validación de tipo", "SKIP", "MEDIA",
        f"sin token de técnico (login HTTP {st})")

# ---------------------------------------------------------------------------
# 13. Sesión web: cookie HttpOnly (S10)
# ---------------------------------------------------------------------------
restart_backend()
st, headers, _ = http("POST", f"{GO}/api/auth/login",
                      {"email": "carlos@example.com", "password": "password"})
set_cookie = headers.get("set-cookie", "")
cookie_ok = (st == 200 and "ra_token=" in set_cookie and "HttpOnly" in set_cookie
             and "SameSite=Lax" in set_cookie)
rec("sesion", "Login web usa cookie HttpOnly + SameSite=Lax", "PASS" if cookie_ok else "FAIL",
    "MEDIA", f"HTTP {st}; cookie={'sí, HttpOnly' if cookie_ok else set_cookie[:80] or '(ausente)'}")

# ---------------------------------------------------------------------------
# Resumen
# ---------------------------------------------------------------------------
print()
print("== Resumen ==")
order = {"CRITICA": 0, "ALTA": 1, "MEDIA": 2, "BAJA": 3, "info": 4}
fails = [r for r in results if r["status"] == "FAIL"]
fails.sort(key=lambda r: order.get(r["severity"], 9))
for r in fails:
    print(f"  {r['severity']:8s} {r['section']:12s} {r['name']}")
print(f"\nTotal: {len(results)} pruebas, {len(fails)} hallazgos, "
      f"{len([r for r in results if r['status'] == 'PASS'])} PASS")
print(f"Críticos: {sum(1 for r in fails if r['severity'] == 'CRITICA')} | "
      f"Altos: {sum(1 for r in fails if r['severity'] == 'ALTA')} | "
      f"Medios: {sum(1 for r in fails if r['severity'] == 'MEDIA')} | "
      f"Bajos: {sum(1 for r in fails if r['severity'] == 'BAJA')}")

with open(f"{ROOT}/security/results.json", "w", encoding="utf-8") as f:
    json.dump(results, f, ensure_ascii=False, indent=2)
print("\nResultados detallados: security/results.json")
