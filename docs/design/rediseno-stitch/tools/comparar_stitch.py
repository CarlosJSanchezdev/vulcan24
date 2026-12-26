#!/usr/bin/env python3
"""Comparación píxel a píxel entre los renders de Stitch y la app implementada.

Para cada pantalla emparejada (mismo nombre de archivo) calcula:
  - MAE (error absoluto medio por canal, 0-255) y similitud equivalente (1 - MAE/255)
  - % de píxeles con diferencia máxima por canal <= 24 / <= 48
  - SSIM RGB y SSIM en escala de grises
  - similitud de histograma por canal (intersección, 16 bins)
  - MAE por bandas verticales (cabecera / hero / contenido / lista / pie)
y genera en `../comparacion/`:
  - `<pantalla>_comparacion.png` (Stitch | implementación | diff amplificado x3)
  - `<pantalla>_diff.png`
  - `metrics.json`

Requisitos: numpy, Pillow, scikit-image.
"""
import json
import os

import numpy as np
from PIL import Image
from skimage.metrics import structural_similarity as ssim

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
IMPL = os.path.join(ROOT, "implementacion-f6")
OUT = os.path.join(ROOT, "comparacion")
os.makedirs(OUT, exist_ok=True)

PAIRS = [
    "cliente_inicio_motociclista",
    "cliente_historial_de_solicitudes",
    "cliente_mis_motos",
    "cliente_perfil",
    "cliente_solicitar_servicio",
    "mec_nico_panel_principal",
    "mec_nico_solicitudes_disponibles",
    "mec_nico_mis_servicios",
    "mec_nico_perfil",
    "admin_panel_principal",
    "admin_gestionar_usuarios",
    "admin_gestionar_servicios",
    "admin_perfil",
    "onboarding_crea_tu_cuenta",
    "modal_editar_perfil_motociclista",
    "modal_editar_perfil_mec_nico",
    "modal_editar_perfil_administrador",
    "modal_cambiar_rol_de_usuario",
    "modal_crear_o_editar_servicio",
]


def load(path, size=(500, 874)):
    img = Image.open(path).convert("RGB")
    if img.size != size:
        img = img.resize(size, Image.LANCZOS)
    return img


def hist_sim(a, b, bins=16):
    sims = []
    for ch in range(3):
        ha, _ = np.histogram(a[:, :, ch], bins=bins, range=(0, 256))
        hb, _ = np.histogram(b[:, :, ch], bins=bins, range=(0, 256))
        ha = ha / max(ha.sum(), 1)
        hb = hb / max(hb.sum(), 1)
        sims.append(np.minimum(ha, hb).sum())
    return float(np.mean(sims))


def metrics(tgt, imp):
    a = np.asarray(tgt, dtype=np.float32)
    b = np.asarray(imp, dtype=np.float32)
    diff = np.abs(a - b)
    mae = float(diff.mean())
    max_ch = diff.max(axis=2)
    ga = np.asarray(tgt.convert("L"), dtype=np.float32)
    gb = np.asarray(imp.convert("L"), dtype=np.float32)
    h = a.shape[0]
    bands = []
    for p0, p1 in [(0, 0.12), (0.12, 0.30), (0.30, 0.60), (0.60, 0.85), (0.85, 1.0)]:
        y0, y1 = int(h * p0), int(h * p1)
        bands.append(round(float(diff[y0:y1].mean()), 1))
    return {
        "mae": round(mae, 2),
        "similitud_mae_pct": round((1 - mae / 255) * 100, 1),
        "pixeles_dentro_24_pct": round(float((max_ch <= 24).mean() * 100), 1),
        "pixeles_dentro_48_pct": round(float((max_ch <= 48).mean() * 100), 1),
        "ssim_rgb": round(float(ssim(a, b, channel_axis=2, data_range=255)), 4),
        "ssim_gris": round(float(ssim(ga, gb, data_range=255)), 4),
        "hist_sim_pct": round(hist_sim(a, b) * 100, 1),
        "mae_bandas": bands,
    }


def side_by_side(tgt, imp, diff):
    gap = 12
    canvas = Image.new(
        "RGB", (tgt.width + imp.width + diff.width + gap * 2, tgt.height), (255, 255, 255)
    )
    canvas.paste(tgt, (0, 0))
    canvas.paste(imp, (tgt.width + gap, 0))
    canvas.paste(diff, (tgt.width + imp.width + gap * 2, 0))
    return canvas


def main():
    results = {}
    for name in PAIRS:
        tp = os.path.join(ROOT, name + ".png")
        ip = os.path.join(IMPL, name + ".png")
        if not (os.path.exists(tp) and os.path.exists(ip)):
            print("SKIP (falta):", name, "target" if not os.path.exists(tp) else "impl")
            continue
        tgt = load(tp)
        imp = load(ip)
        m = metrics(tgt, imp)
        a = np.asarray(tgt, dtype=np.int16)
        b = np.asarray(imp, dtype=np.int16)
        diff_img = Image.fromarray(
            np.clip(np.abs(a - b) * 3, 0, 255).astype(np.uint8)
        )
        side_by_side(tgt, imp, diff_img).save(
            os.path.join(OUT, name + "_comparacion.png")
        )
        diff_img.save(os.path.join(OUT, name + "_diff.png"))
        results[name] = m
        print(
            f"{name:38s} MAE {m['mae']:6.2f}  SSIM {m['ssim_rgb']:.3f}  "
            f"match24 {m['pixeles_dentro_24_pct']:5.1f}%  hist {m['hist_sim_pct']:5.1f}%  "
            f"bandas {m['mae_bandas']}"
        )

    with open(os.path.join(OUT, "metrics.json"), "w", encoding="utf-8") as f:
        json.dump(results, f, ensure_ascii=False, indent=2)
    print("\nPantallas comparadas:", len(results))
    if results:
        print(
            "Promedio: MAE %.2f | SSIM %.3f | match24 %.1f%% | hist %.1f%%"
            % (
                np.mean([r["mae"] for r in results.values()]),
                np.mean([r["ssim_rgb"] for r in results.values()]),
                np.mean([r["pixeles_dentro_24_pct"] for r in results.values()]),
                np.mean([r["hist_sim_pct"] for r in results.values()]),
            )
        )


if __name__ == "__main__":
    main()
