# Comparación píxel a píxel Stitch ↔ app implementada (F6)

Comparación cuantitativa y revisión visual entre los **renders de Stitch**
(`docs/design/rediseno-stitch/*.png`, 500×874) y **capturas reales de la app
compilada** tras F6 (`implementacion-f6/*.png`, mismo viewport 500×874).

- Capturas y datos demo: [`implementacion-f6/README.md`](implementacion-f6/README.md)
- Lado a lado (Stitch | app | diff ×3) y `metrics.json`: [`comparacion/`](comparacion/)
- Scripts reproducibles: [`tools/`](tools/)

## Método

1. `flutter build web --release --no-web-resources-cdn` (CanvasKit local).
2. `serve_web.py` en `:8085` con la API Go en `:8001` (BD de desarrollo con datos
   demo alineados con el mock: Carlos con 2 motos y cilindraje/llanta, 2 contactos
   de emergencia, Juan Pérez técnico disponible con 1 servicio en ruta + 3
   pendientes, admin con usuarios demo).
3. `tools/capture_implementacion.py --modals`: Firefox headless 500×874; espera a
   que la app pinte (detecta el splash `#085FFF`), fija consentimiento de cookies
   y captura 16 pantallas + 5 modales (los modales se abren con taps por
   coordenadas).
4. `tools/comparar_stitch.py`: para cada par calcula

| Métrica | Definición | Lectura |
|---|---|---|
| **MAE** | error absoluto medio por canal (0–255) | menor = más parecido |
| **Similitud MAE** | `(1 − MAE/255) × 100` | % de parecido “ingenuo” |
| **match24** | % de píxeles con error máximo por canal ≤ 24 | robusto a antialias/compresión |
| **SSIM RGB / gris** | similitud estructural | 1 = idéntico |
| **Hist** | intersección de histogramas por canal (16 bins) | paleta/luminancia global |
| **Bandas** | MAE en 5 franjas verticales | localiza dónde difiere |

**Nota metodológica (importante):** Stitch son *mocks* con fotos, tipografías y
datos de ejemplo; la app usa datos demo reales y **tiles de icono** en lugar de
fotos (decisión D5), y limita el contenido a **448 px centrados** (decisión D2)
frente a los 500 px del mock. Por eso un diff de 0 no es alcanzable: la
comparación sirve para **medir y localizar** diferencias, y para demostrar la
mejora tras cada iteración. En un móvil real (≤ 448 px) la diferencia de ancho
desaparece.

## Resultados finales (19 pantallas)

| Pantalla | MAE | Similitud | match24 | SSIM | Hist | Bandas (cab→pie) |
|---|---|---|---|---|---|---|
| cliente · inicio | 30.35 | 88.1 % | 82.5 % | 0.659 | 85.5 % | 19 / 5 / 41 / 30 / 49 |
| cliente · historial de solicitudes | 17.67 | 93.1 % | 85.3 % | 0.638 | 85.8 % | 16 / 20 / 19 / 19 / 12 |
| cliente · mis motos | 18.90 | 92.6 % | 86.8 % | 0.746 | 81.3 % | 18 / 22 / 33 / 6 / 10 |
| cliente · perfil | 12.27 | 95.2 % | 91.9 % | 0.757 | 86.1 % | 12 / 18 / 13 / 8 / 10 |
| cliente · solicitar servicio | 27.67 | 89.1 % | 81.8 % | 0.576 | 86.5 % | 28 / 38 / 19 / 25 / 37 |
| técnico · panel principal | 21.86 | 91.4 % | 86.5 % | 0.747 | 84.7 % | 25 / 44 / 31 / 2 / 8 |
| técnico · solicitudes disponibles | 27.53 | 89.2 % | 84.0 % | 0.657 | 86.3 % | 25 / 22 / 39 / 31 / 8 |
| técnico · mis servicios | 15.63 | 93.9 % | 90.2 % | 0.766 | 87.9 % | 19 / 17 / 24 / 8 / 8 |
| técnico · perfil | 20.39 | 92.0 % | 88.5 % | 0.739 | 83.8 % | 14 / 24 / 35 / 10 / 8 |
| admin · panel principal | 14.68 | 94.2 % | 89.8 % | 0.745 | 87.9 % | 23 / 21 / 13 / 13 / 7 |
| admin · gestionar usuarios | 10.50 | 95.9 % | 91.0 % | 0.755 | 88.4 % | 16 / 12 / 11 / 8 / 7 |
| admin · gestionar servicios | 18.40 | 92.8 % | 87.4 % | 0.678 | 86.5 % | 22 / 25 / 19 / 18 / 9 |
| admin · perfil | 10.31 | 96.0 % | 93.3 % | 0.809 | 86.8 % | 12 / 21 / 10 / 5 / 7 |
| onboarding · crea tu cuenta | 17.29 | 93.2 % | 89.0 % | 0.724 | 89.7 % | 13 / 25 / 15 / 19 / 14 |
| modal · editar perfil (cliente) | 49.70 | 80.5 % | 74.3 % | 0.625 | 88.3 % | 23 / 59 / 55 / 67 / 22 |
| modal · editar perfil (técnico) | 62.64 | 75.4 % | 67.4 % | 0.612 | 82.1 % | 23 / 92 / 56 / 94 / 22 |
| modal · editar perfil (admin) | 63.42 | 75.1 % | 67.1 % | 0.610 | 81.6 % | 23 / 95 / 56 / 95 / 22 |
| modal · cambiar rol | 47.21 | 81.5 % | 73.6 % | 0.653 | 86.5 % | 23 / 41 / 58 / 66 / 22 |
| modal · crear/editar servicio | 48.30 | 81.1 % | 75.1 % | 0.647 | 88.9 % | 23 / 57 / 55 / 62 / 22 |

**Promedios**

| Conjunto | MAE | SSIM | match24 | Hist |
|---|---|---|---|---|
| 14 pantallas | **18.82** | 0.702 | **87.7 %** | 85.8 % |
| 5 modales | **54.25** | 0.629 | 71.5 % | 85.5 % |
| **19 en total** | **28.14** | 0.692 | 83.4 % | 86.0 % |

## Antes vs después de la iteración F6

La comparación se hizo **dos veces**: línea base al terminar F7 (capturas en
`implementacion/`, build previo a F6) y tras las correcciones de esta iteración
(`implementacion-f6/`). La línea base tenía además huecos de datos (sin motos con
cc/llanta, sin contactos, técnico sin solicitudes) que se resolvieron al
implementar F6.

| Pantalla | MAE línea base | MAE final | Δ |
|---|---|---|---|
| cliente · inicio | 32.55 | **30.35** | −2.20 |
| cliente · perfil | 18.20 | **12.27** | −5.93 |
| cliente · solicitar servicio | 37.27 | **27.67** | −9.60 |
| cliente · mis motos | 19.12 | **18.90** | −0.22 |
| cliente · historial | 17.71 | **17.67** | −0.04 |
| técnico · panel | 25.54 | **21.86** | −3.68 |
| técnico · disponibles | 29.46 | **27.53** | −1.93 |
| técnico · mis servicios | 49.89 | **15.63** | **−34.26** |
| técnico · perfil | 20.41 | **20.39** | −0.02 |
| admin · panel | 14.68 | **14.68** | 0.00 |
| admin · usuarios | 13.99 | **10.50** | −3.49 |
| admin · servicios | 21.38 | **18.40** | −2.98 |
| admin · perfil | 15.20 | **10.31** | −4.89 |
| onboarding | 17.29 | **17.29** | 0.00 |
| **Promedio 14 pantallas** | **23.76** | **18.82** | **−4.94 (−21 %)** |
| **Promedio 5 modales** | **82.14** | **54.25** | **−27.89 (−34 %)** |
| **Promedio 19 pantallas** | **39.12** | **28.14** | **−10.98 (−28 %)** |

`match24` en pantallas: 85.4 % → **87.7 %**.

## Hallazgos y correcciones aplicadas

### Fidelidad visual (esta iteración)

1. **Modal "editar perfil"** (los 3 roles): antes inexistente (mostraba aviso
   "próximamente"). Ahora es un modal real con chip de rol, título, cierre,
   campos con etiqueta arriba, selector de moto principal, acceso al contacto SOS
   y acciones "Cancelar / Guardar cambios" → MAE del modal cliente 71.85 → 49.70.
2. **Fondo de modales**: el scrim gris de Material se sustituyó por el **navy
   opaco `#101726`** de Stitch (`AppColors.scrim`) en todos los diálogos de
   rediseño; tarjeta blanca r=24 con inset 42 y campos rellenos `#F3F4F6` con
   borde sutil y radio pill (`UiDialogShell`, `UiFieldLabel`,
   `uiModalInputDecoration`, `UiModalActions`, `UiOptionCard`).
3. **Modal "cambiar rol"**: rehecho con chip "Permisos de cuenta", tarjeta del
   usuario, opciones tipo radio-card con descripción y botón "Confirmar cambio"
   (antes: lista de radios plana).
4. **Modal "crear/editar servicio"**: rehecho con chip "Catálogo moto", dos
   columnas para tarifa/tiempo, tarjeta "Servicio activo" con check azul y
   botones pill.
5. **"Mis servicios" (técnico)**: la tarjeta "En curso ahora" pasó a **tarjeta
   oscura** con `SOL-#`, vehículo, cliente, ubicación, "Llamar" y "Marcar
   completado"; los completados muestran `SOL-#` + moto + precio → MAE 49.89 →
   15.63.
6. **"Solicitudes disponibles"**: tarjetas compactas con categoría corta a la
   izquierda, precio a la derecha, vehículo, ubicación, botón "Aceptar servicio"
   a ancho completo (primera azul, resto ink), badge de conteo, chips cortos
   "Todas (N) · Pinchazos · Batería · Grúa moto" y orden ascendente por id (como
   el mock) → MAE 29.46 → 27.53.
7. **Panel del técnico**: cabecera con nombre completo, botón **Pausar/Reanudar**
   en la esquina del hero (antes botón grande abajo), "Ver todas (N)", y preview
   de 1 tarjeta como en el diseño.
8. **Inicio (cliente)**: título del hero a una línea (24 px), bloque de media
   más alto (176 px), CTA "Solicitar asistencia ahora", nombres de servicio a 2
   líneas; botones circulares blancos en la cabecera (`UiCircleIconButton`).
9. **Mis motos**: badge "Principal" a la derecha, botón "Pedir asistencia" sin
   icono, tarjeta principal oscura con `Cilindraje / Tipo de llanta`, botón
   "Agregar motocicleta" outlined a ancho completo (sin FAB naranja).
10. **Perfil**: tarjeta oscura con avatar azul, teléfono + chip en la misma
    línea; cabeceras por rol (cliente/técnico/admin); "Seguridad vial" con
    contador real de contactos; "Cerrar sesión" pill rojo claro.
11. **Solicitar asistencia**: tarjeta GPS oscura con pill "Editar", timeout de
    geolocalización (8 s) con respaldo Medellín (antes quedaba "Obteniendo
    ubicación…" en headless), descripción del servicio a 1 línea y precio azul
    cuando está seleccionado.
12. **Admin**: cabecera "Administración" añadida a "Gestionar usuarios" y
    "Gestionar servicios"; usuarios/roles con etiquetas del mock ("Motociclista
    (Cliente)", "Mecánico certificado", …).

### Datos demo alineados para la comparación

- Carlos: `Honda XR 150 · ELQ-15E` (149 cc, Con neumático, principal) y
  `Yamaha MT-03 · KMT-426` (321 cc, Sellomática); nombre/teléfono del mock;
  2 contactos de emergencia.
- Juan Pérez: disponible; 1 solicitud en ruta (`on_way`) y 3 pendientes
  (pinchazos, paso de corriente, grúa).
- Se eliminaron 4 cuentas de prueba de la BD de desarrollo (las creaban los
  arneses de paridad/seguridad: `Técnico Go`, `CLI CRUD`, `CLI SR`, `TEC SR`).

## Diferencias residuales (documentadas, no son bugs)

| Diferencia | Por qué |
|---|---|
| **Fotos** en heroes/tarjetas de Stitch vs **tiles oscuros con icono** | Decisión D5 (sin imágenes externas) |
| Columna de 448 px centrada vs 500 px del mock | Decisión D2; en móvil real ≤ 448 no aplica |
| Modales: gutters grises a los lados en viewport > 448 | El barrier vive dentro de la columna D2 (en móvil ≤ 448 no hay gutters) |
| Modales: tarjeta más baja y algo más arriba que el mock | El mock tiene más relleno vertical; alto real depende del contenido (p. ej. email en gris) |
| Direcciones ("Av. Las Palmas Km 4") vs coordenadas GPS | No hay geocodificación inversa (fuera de F6) |
| Distancia/ETA en tarjetas del técnico (mock: "1.2 km · 6 min") | Requiere ubicación del técnico + request; se muestra en el detalle |
| Servicios del mock ("Pinchazos", "Batería y carga") vs catálogo real ("Reparación de pinchazos", "Cambio de batería") | Datos reales del seeder |
| Nombres de motos del mock (Suzuki V-Strom 650) vs datos demo | Datos reales |
| "14 mecánicos cerca · Medellín" vs "Mecánicos certificados · 24/7" | No hay conteo por ciudad; se mantiene copy veraz |
| Etiquetas de formulario dentro/encima del campo | Inputs del tema vs labels externas del mock: se replicaron solo en modales; registro/login mantienen el estilo del tema |
| Modales de admin con menos campos que el mock | El mock de perfil admin tiene "Nivel de permisos" y "Alertas SOS críticas": no existen en el modelo; se muestra lo real (nombre, correo, teléfono, moto/SOS) |
| Scroll de "Servicios" cortado por la barra | Comportamiento real con datos; el mock hace scroll igual |

## Verificación funcional de F6 (no solo visual)

- **Go** (`backend-go`): `go test ./... -race` **OK** (65 tests; 5 nuevos en
  `internal/handlers/f6_test.go`: perfil+contraseña, propiedad de moto principal,
  cc/llanta, contactos CRUD/ownership, flujo SOS). `go vet` y `gofmt` limpios.
- **Prueba en vivo** contra `:8001` (curl): `PUT /auth/me`, `PUT /vehicles/{id}`
  con cc/llanta, `POST /vehicles`, CRUD `/emergency-contacts`, `POST /sos` →
  `GET /sos/active` → `POST /sos/{id}/resolve`; datos persistidos verificados.
- **Flutter**: `flutter analyze` limpio (solo el info de Firebase);
  `flutter test` **79/79** (68 previos + 11 de `f6_models_test.dart`).
- **Migraciones**: `000009`–`000011` aplicadas en `roadassist` y en
  `roadassist_go_test` (los tests las ejecutan en cada corrida).
- **Capturas**: 21 PNG (16 pantallas + 5 modales) verificadas visualmente;
  0 errores JS en consola.

## Cómo se reproduce

```bash
docker compose up -d
cd frontend && flutter build web --release --no-web-resources-cdn
PORT=8085 python3 serve_web.py &
python3 docs/design/rediseno-stitch/tools/capture_implementacion.py --modals
python3 docs/design/rediseno-stitch/tools/comparar_stitch.py
```

Ver [`tools/README.md`](tools/README.md) para dependencias (selenium, Pillow,
numpy, scikit-image).

## Conclusión

- La app implementada reproduce la **estructura, jerarquía, paleta y
  componentes** de Stitch en las 14 pantallas y los 5 modales: MAE medio de
  **18.8/255** en pantallas (≈ 92.6 % de similitud MAE, 87.7 % de píxeles a ≤ 24
  niveles, histogramas 86 %) y **54.3/255** en modales tras rediseñarlos.
- Las diferencias que quedan son **deliberadas** (D2/D5, datos reales, sin
  geocoder) o de **detalle fino** (posiciones exactas de tarjeta/etiquetas en
  modales); se listan arriba para que una revisión humana decida si vale la pena
  afinar alguna.
- Lo que no se puede demostrar con métricas (fluidez, gestos, scroll, foco,
  lector de pantalla) está cubierto por los tests de accesibilidad/escalado y por
  la verificación funcional de F6.
