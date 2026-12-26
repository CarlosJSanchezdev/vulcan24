#!/usr/bin/env python3
"""Servidor estático de desarrollo para `build/web` (solo dev/LAN).

- `Cache-Control: no-store` para que el navegador no sirva el bundle viejo.
- Fallback SPA: rutas del cliente (`/login`, `/legal/*`, ...) sirven index.html.
- Sin listado de directorios y cabeceras de seguridad (S7/S13). En producción
  se usa nginx (`deploy/nginx/roadassist.conf`) con TLS y CSP real.
"""
import http.server
import os

PORT = int(os.environ.get("PORT", "8080"))
DIR = os.environ.get("SERVE_DIR") or os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "build", "web"
)


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=DIR, **kwargs)

    def version_string(self):
        # No revelar la versión del servidor (S13).
        return "RoadAssist"

    def list_directory(self, path):
        # Sin listado de directorios: 404 (S13).
        self.send_error(404, "File not found")
        return None

    def send_head(self):
        # Fallback SPA: rutas sin extensión que no existen → index.html.
        path = self.translate_path(self.path)
        if not os.path.exists(path) and not os.path.splitext(path)[1]:
            self.path = "/index.html"
        return super().send_head()

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, no-cache, must-revalidate")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Referrer-Policy", "strict-origin-when-cross-origin")
        self.send_header(
            "Permissions-Policy", "geolocation=(self), camera=(self), microphone=()"
        )
        # HSTS: el navegador lo ignora sobre HTTP; aplica cuando se sirva por TLS.
        self.send_header(
            "Strict-Transport-Security", "max-age=31536000; includeSubDomains"
        )
        # CSP enforcing (S10). Flutter web necesita inline/workers; `connect-src`
        # abierto a http/https porque en dev/LAN la API vive en otro puerto.
        # En producción nginx restringe connect-src al dominio del API.
        self.send_header(
            "Content-Security-Policy",
            "default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://tile.openstreetmap.org; font-src 'self' data:; connect-src 'self' http: https:; worker-src 'self' blob:; object-src 'none'; base-uri 'self'; frame-ancestors 'none'; form-action 'self'",
        )
        super().end_headers()

    def log_message(self, fmt, *args):
        pass  # silenciar


if __name__ == "__main__":
    http.server.ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
