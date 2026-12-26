# Rediseño Stitch — revisión (2026-12-16)

Renders de referencia de los 20 HTML de `frontend/stitch_roadassist_app_redesign/`
(Firefox headless, 500×874, Tailwind CDN + Google Fonts cargados).

Los renders son **referencia de revisión**, no el objetivo 1:1 (el objetivo es el HTML
original a 390–448 px). Las imágenes externas de los HTML (`lh3.googleusercontent.com/aida`)
no cargaron en headless; se muestran los tiles oscuros de respaldo.

- `_contact_sheet.png` — vista general (20 pantallas)
- `cliente_*.png`, `mec_nico_*.png`, `admin_*.png`, `modal_*.png`, `onboarding_*.png`

## Implementación y comparación (F6)

- `implementacion/` — capturas del build F7 (14 pantallas, 500×814).
- `implementacion-f6/` — capturas del build F6 a 500×874 (16 pantallas + 5 modales).
- `comparacion/` — lado a lado Stitch | app | diff ×3, diffs y `metrics.json`.
- `tools/` — scripts de captura y comparación (reproducibles).
- **`COMPARACION.md`** — método, métricas finales (MAE/SSIM/match/histograma por
  pantalla), antes/después, hallazgos y diferencias residuales.

Resultado final F6: **MAE 18.82/255** en las 14 pantallas (87.7 % de píxeles a
≤ 24 niveles, histogramas 86 %) y **54.25** en los 5 modales (rediseñados en esta
iteración); global 28.14/255 (antes 39.12).
