# Herramientas de captura y comparación

Scripts usados para la comparación píxel a píxel entre los renders de Stitch
(`../*.png`, 500×874) y la app real.

## Dependencias

```bash
python3 -m venv /tmp/stitch-venv
/tmp/stitch-venv/bin/pip install selenium pillow numpy scikit-image
```

Requiere Firefox (`/snap/firefox/current/usr/lib/firefox/firefox`) y
`geckodriver` (`/snap/bin/geckodriver`); Selenium lo lanza solo.

## `capture_implementacion.py`

- Viewport exacto 500×874 (ajusta la ventana hasta que `innerWidth/innerHeight`
  coincidan).
- Login por API (`POST /api/auth/login` con cookie) y `localStorage.cookie_consent`
  para ocultar el banner.
- Detecta el **splash azul** (`#085FFF` > 90 % de la captura) y espera a que la
  app pinte antes de cada captura; así se evitan capturas en blanco/azul.
- `--modals` captura además los 5 modales con taps por coordenadas (el lápiz de
  perfil, "Cambiar rol" en usuarios, "+ Nuevo" en servicios). Los taps usan el
  rect de `<body>` porque Selenium mide offsets desde el centro del elemento.
- Salida: `../implementacion-f6/*.png`.

## `comparar_stitch.py`

Para cada pantalla emparejada (mismo nombre) calcula:

| Métrica | Qué mide |
|---|---|
| `mae` | Error absoluto medio por canal (0–255) |
| `similitud_mae_pct` | `(1 - MAE/255) × 100` |
| `pixeles_dentro_24_pct` | % de píxeles cuyo error máximo por canal ≤ 24 |
| `ssim_rgb` / `ssim_gris` | SSIM estructural (color y gris) |
| `hist_sim_pct` | Intersección de histogramas por canal (16 bins) |
| `mae_bandas` | MAE en 5 bandas verticales (cabecera, hero, contenido, lista, pie) |

Genera en `../comparacion/`: `<pantalla>_comparacion.png` (Stitch | app | diff ×3),
`<pantalla>_diff.png` y `metrics.json`.

## Notas

- Las capturas de Stitch son **mocks** (datos, fotos y tipografías de muestra); la
  app usa los datos demo reales y tiles de icono (decisión D5). Por eso el
  objetivo no es un diff de 0, sino cuantificar y localizar diferencias.
- La app limita su contenido a una columna centrada de 448 px (decisión D2); los
  renders de Stitch usan 500 px. En un móvil real (≤ 448) no hay diferencia; en
  la comparación a 500 introduce ~26 px de margen a cada lado.
