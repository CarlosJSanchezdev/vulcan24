# Capturas F6 — app real vs Stitch

Capturas de la app real (build web servido en `:8085`, viewport 500×874 igual que
los renders de Stitch) tomadas con Firefox headless tras implementar **F6**
(perfil editable, cilindraje/tipo de llanta, contactos de emergencia y Moto SOS).

- Comparativa, métricas y hallazgos: [`../COMPARACION.md`](../COMPARACION.md)
- Lado a lado y diffs: [`../comparacion/`](../comparacion/)
- Scripts para regenerar todo: [`../tools/`](../tools/)

## Contenido (21 capturas)

| Archivo | Pantalla |
|---|---|
| `cliente_inicio_motociclista.png` | Inicio (hero oscuro, SOS, servicios, última solicitud) |
| `cliente_historial_de_solicitudes.png` | Mis solicitudes |
| `cliente_mis_motos.png` | Mis motocicletas (principal oscura + cc/llanta) |
| `cliente_perfil.png` | Perfil (tarjeta oscura + Seguridad vial) |
| `cliente_solicitar_servicio.png` | Solicitar asistencia |
| `cliente_contactos_emergencia.png` | **Nuevo (F6)** Contactos de emergencia |
| `cliente_sos.png` | **Nuevo (F6)** Moto SOS (sin alerta activa) |
| `mec_nico_panel_principal.png` | Panel del técnico |
| `mec_nico_solicitudes_disponibles.png` | Solicitudes disponibles |
| `mec_nico_mis_servicios.png` | Mis servicios (en curso + completados hoy) |
| `mec_nico_perfil.png` | Perfil técnico |
| `admin_panel_principal.png` | Panel de administración |
| `admin_gestionar_usuarios.png` | Gestionar usuarios |
| `admin_gestionar_servicios.png` | Gestionar servicios |
| `admin_perfil.png` | Perfil administrador |
| `onboarding_crea_tu_cuenta.png` | Onboarding / registro |
| `modal_editar_perfil_motociclista.png` | **Nuevo (F6)** Modal editar perfil |
| `modal_editar_perfil_mec_nico.png` | **Nuevo (F6)** Modal editar perfil técnico |
| `modal_editar_perfil_administrador.png` | **Nuevo (F6)** Modal editar perfil admin |
| `modal_cambiar_rol_de_usuario.png` | Modal cambiar rol |
| `modal_crear_o_editar_servicio.png` | Modal crear/editar servicio |

## Datos demo usados

- `carlos@example.com` (Carlos Sánchez, +57 300 412 8890): Honda XR 150 (ELQ-15E,
  149 cc, Con neumático) como principal + Yamaha MT-03 (KMT-426, 321 cc,
  Sellomática); 2 contactos de emergencia (Laura Sánchez, Andrés Gómez).
- `juan@roadassist.co` (Juan Pérez, técnico disponible): 1 solicitud en curso
  (`on_way`) y 3 pendientes para "Solicitudes disponibles".
- `admin@roadassist.co` (Administrador): usuarios demo (admin, Carlos, Juan,
  Julio); se limpiaron 4 cuentas de prueba (`Técnico Go`, `CLI CRUD`, `CLI SR`,
  `TEC SR`) de la BD de desarrollo para que la pantalla refleje datos reales.

## Regenerar

```bash
# 1. API Go (:8001) y Postgres arriba
docker compose up -d
# 2. Build web con CanvasKit LOCAL (la CSP de serve_web.py bloquea el CDN de gstatic)
cd frontend && flutter build web --release --no-web-resources-cdn
# 3. Servir en :8085
PORT=8085 python3 serve_web.py &
# 4. Capturas (necesita selenium + Pillow; ver tools/README.md)
python3 docs/design/rediseno-stitch/tools/capture_implementacion.py --modals
# 5. Comparación (numpy + scikit-image + Pillow)
python3 docs/design/rediseno-stitch/tools/comparar_stitch.py
```

> **Renderer**: el build con `--web-renderer html` en este Flutter 3.24 intenta
> cargar CanvasKit desde `gstatic.com` al arrancar (bloqueado por CSP/sin red) y
> deja la pantalla en el splash azul; el build que funciona en este entorno es
> CanvasKit **local** (`--no-web-resources-cdn`, `useLocalCanvasKit: true`).
