#!/usr/bin/env python3
"""Captura la app real (build web en :8085) a 500x874 para comparar con Stitch.

Requisitos:
  - `frontend/build/web` compilado y servido en :8085 (serve_web.py, PORT=8085)
  - API Go en :8001 con los datos demo (carlos / juan / admin)
  - selenium + Pillow (ver README de este directorio)
Uso:
  python3 capture_implementacion.py            # pantallas principales
  python3 capture_implementacion.py --modals   # además, los 5 modales
"""
import io
import os
import sys
import time

from PIL import Image
from selenium import webdriver
from selenium.webdriver.common.action_chains import ActionChains
from selenium.webdriver.common.by import By
from selenium.webdriver.firefox.options import Options

BASE = os.environ.get("APP_URL", "http://localhost:8085/")
API = os.environ.get("API_URL", "http://localhost:8001/api")
OUT = os.path.abspath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "implementacion-f6")
)
os.makedirs(OUT, exist_ok=True)
W, H = 500, 874


def new_driver():
    o = Options()
    o.binary_location = "/snap/firefox/current/usr/lib/firefox/firefox"
    o.add_argument("--headless")
    d = webdriver.Firefox(options=o)
    set_viewport(d)
    return d


def set_viewport(d, w=W, h=H):
    d.set_window_size(w + 16, h + 150)
    for _ in range(10):
        iw, ih = d.execute_script("return [window.innerWidth, window.innerHeight]")
        if iw == w and ih == h:
            return True
        ow, oh = d.execute_script("return [window.outerWidth, window.outerHeight]")
        d.set_window_size(w + max(0, ow - iw), h + max(0, oh - ih))
        time.sleep(0.2)
    return False


def is_blue_splash(d):
    """True si la captura es casi toda el azul de marca del splash (app sin pintar)."""
    try:
        png = d.get_screenshot_as_png()
        img = Image.open(io.BytesIO(png)).convert("RGB").resize((80, 140))
        px = list(img.getdata())
        blue = sum(
            1 for (r, g, b) in px if abs(r - 8) < 24 and abs(g - 95) < 24 and abs(b - 255) < 24
        )
        return blue / len(px) > 0.90
    except Exception:
        return True


def wait_paint(d, timeout=80, settle=4.0):
    t0 = time.time()
    while time.time() - t0 < timeout:
        if not is_blue_splash(d):
            time.sleep(settle)
            if not is_blue_splash(d):
                return True
        time.sleep(2)
    print("    !! timeout esperando pintado")
    return False


def prepare_consent(d):
    """Fija el consentimiento de cookies antes de recargar (evita el banner)."""
    d.get(BASE)
    time.sleep(2.5)
    d.execute_script("localStorage.setItem('cookie_consent','accepted');")
    d.get(BASE)
    wait_paint(d, settle=3)


def login(d, email):
    prepare_consent(d)
    d.execute_script(
        """
      fetch('%s/auth/login', {method:'POST', credentials:'include',
        headers:{'Content-Type':'application/json'},
        body: JSON.stringify({email:'%s', password:'password'})});
    """
        % (API, email)
    )
    time.sleep(1.8)
    d.get(BASE)
    wait_paint(d, settle=4.5)


def shot(d, name):
    wait_paint(d, settle=2.5)
    d.save_screenshot(os.path.join(OUT, name + ".png"))
    print("    ok", name)


def goto(d, hash_route, settle=3.5):
    d.execute_script("location.hash='%s';" % hash_route)
    time.sleep(settle)


def tap(d, x, y):
    """Clic en coordenadas de viewport (x, y). Selenium mide offsets desde el
    centro del elemento, así que se compensa con el rect de <body>."""
    r = d.execute_script(
        "var b=document.body.getBoundingClientRect(); return [b.left, b.top, b.width, b.height];"
    )
    el = d.find_element(By.TAG_NAME, "body")
    dx = x - (r[0] + r[2] / 2.0)
    dy = y - (r[1] + r[3] / 2.0)
    ActionChains(d).move_to_element_with_offset(el, dx, dy).click().perform()
    time.sleep(1.2)


def main_screens():
    # ---------- Onboarding (sin sesión) ----------
    d = new_driver()
    prepare_consent(d)
    d.execute_script("location.hash='#/register';")
    time.sleep(3)
    shot(d, "onboarding_crea_tu_cuenta")
    d.quit()

    # ---------- Cliente ----------
    d = new_driver()
    login(d, "carlos@example.com")
    shot(d, "cliente_inicio_motociclista")
    goto(d, "#/requests")
    shot(d, "cliente_historial_de_solicitudes")
    goto(d, "#/vehicles")
    shot(d, "cliente_mis_motos")
    goto(d, "#/profile")
    shot(d, "cliente_perfil")
    goto(d, "#/request-service")
    shot(d, "cliente_solicitar_servicio")
    goto(d, "#/emergency-contacts")
    shot(d, "cliente_contactos_emergencia")
    goto(d, "#/sos")
    shot(d, "cliente_sos")
    d.quit()

    # ---------- Técnico ----------
    d = new_driver()
    login(d, "juan@roadassist.co")
    shot(d, "mec_nico_panel_principal")
    goto(d, "#/technician/available")
    shot(d, "mec_nico_solicitudes_disponibles")
    goto(d, "#/technician/requests")
    shot(d, "mec_nico_mis_servicios")
    goto(d, "#/profile")
    shot(d, "mec_nico_perfil")
    d.quit()

    # ---------- Admin ----------
    d = new_driver()
    login(d, "admin@roadassist.co")
    shot(d, "admin_panel_principal")
    goto(d, "#/admin/users")
    shot(d, "admin_gestionar_usuarios")
    goto(d, "#/admin/services")
    shot(d, "admin_gestionar_servicios")
    goto(d, "#/profile")
    shot(d, "admin_perfil")
    d.quit()


def modal_screens():
    """Los 5 modales del diseño. Los taps usan coordenadas del layout 500x874
    (los disparadores no tienen texto visible salvo "Nuevo"/"Cambiar rol")."""

    # --- modales de editar perfil (cliente, técnico, admin) ---
    for email, slot in [
        ("carlos@example.com", "modal_editar_perfil_motociclista"),
        ("juan@roadassist.co", "modal_editar_perfil_mec_nico"),
        ("admin@roadassist.co", "modal_editar_perfil_administrador"),
    ]:
        d = new_driver()
        login(d, email)
        goto(d, "#/profile")
        wait_paint(d, settle=2)
        # lápiz al extremo derecho de la tarjeta oscura de perfil
        tap(d, 423, 160)
        time.sleep(1.5)
        shot(d, slot)
        d.quit()

    # --- modal cambiar rol (admin usuarios) ---
    d = new_driver()
    login(d, "admin@roadassist.co")
    goto(d, "#/admin/users")
    wait_paint(d, settle=2)
    tap(d, 389, 341)  # botón "Cambiar rol" de la tarjeta de Carlos
    time.sleep(1.5)
    shot(d, "modal_cambiar_rol_de_usuario")
    d.quit()

    # --- modal crear servicio (admin servicios) ---
    d = new_driver()
    login(d, "admin@roadassist.co")
    goto(d, "#/admin/services")
    wait_paint(d, settle=2)
    tap(d, 395, 101)  # botón "+ Nuevo"
    time.sleep(1.5)
    shot(d, "modal_crear_o_editar_servicio")
    d.quit()


if __name__ == "__main__":
    main_screens()
    if "--modals" in sys.argv:
        modal_screens()
    print("DONE")
