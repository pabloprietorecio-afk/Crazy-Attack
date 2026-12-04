#!/usr/bin/env python3
"""Suelo del camino del cuarto infantil (ronda 13): alfombra de puzle de goma EVA.

    python3 tools/gen_cuarto.py

Pablo veía el camino del cuarto como una carretera (moqueta azul oscura con rayas amarillas).
Ahora es una alfombra de piezas de puzle de colores pastel con letras y números en relieve,
lo típico del suelo de un cuarto de niños.

Crea assets/tex/puzle.png (1024x1024 = 2x2 piezas; se repite sin costuras).
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "tex", "puzle.png")
FONT = os.path.join(ROOT, "assets", "fonts", "LilitaOne-Regular.ttf")
N = 1024
T = N // 2   # una pieza
# rosa, menta, celeste y mantequilla, algo apagados para que los juguetes destaquen encima
COLS = [(238, 170, 186), (152, 214, 186), (156, 196, 232), (240, 218, 150)]
GLYPHS = ["A", "3", "B", "7"]
rnd = np.random.default_rng(13)


def color_of(i: int, j: int) -> tuple:
    return COLS[(i % 2) + 2 * (j % 2)]


def main() -> None:
    big = Image.new("RGB", (N * 3, N * 3))
    dr = ImageDraw.Draw(big)
    tiles = 6
    for j in range(tiles):
        for i in range(tiles):
            dr.rectangle([i * T, j * T, (i + 1) * T - 1, (j + 1) * T - 1], fill=color_of(i, j))
    # lengüetas del puzle: en cada borde, una pieza mete un saliente redondo en la vecina
    r = int(T * 0.1)
    neck = int(T * 0.075)
    for j in range(tiles):
        for i in range(tiles):
            c = color_of(i, j)
            # borde derecho
            out = (i + j) % 2 == 0
            cx = (i + 1) * T + (r * 0.75 if out else -r * 0.75)
            cy = j * T + T // 2
            col = c if out else color_of(i + 1, j)
            dr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)
            x0 = (i + 1) * T - 2 if out else cx
            x1 = cx if out else (i + 1) * T + 2
            dr.rectangle([min(x0, x1), cy - neck * 0.6, max(x0, x1), cy + neck * 0.6], fill=col)
            # borde de abajo
            out = (i + j) % 2 == 1
            cx = i * T + T // 2
            cy = (j + 1) * T + (r * 0.75 if out else -r * 0.75)
            col = c if out else color_of(i, j + 1)
            dr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)
            y0 = (j + 1) * T - 2 if out else cy
            y1 = cy if out else (j + 1) * T + 2
            dr.rectangle([cx - neck * 0.6, min(y0, y1), cx + neck * 0.6, max(y0, y1)], fill=col)
    img = np.asarray(big).astype(np.float32)
    # junta entre piezas: donde cambia el color, una raya oscura fina con sombra
    diff = np.zeros(img.shape[:2], bool)
    for ax in (0, 1):
        d = np.abs(np.diff(img, axis=ax)).sum(axis=2) > 30
        if ax == 0:
            diff[1:, :] |= d
            diff[:-1, :] |= d
        else:
            diff[:, 1:] |= d
            diff[:, :-1] |= d
    seam = Image.fromarray((diff * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2.2))
    s = np.asarray(seam).astype(np.float32)[..., None] / 255.0
    img = img * (1.0 - 0.45 * s)
    # letras y números en relieve (un poco más oscuros, con un filo claro)
    lay = Image.new("L", (N * 3, N * 3), 0)
    ld = ImageDraw.Draw(lay)
    font = ImageFont.truetype(FONT, int(T * 0.62))
    for j in range(tiles):
        for i in range(tiles):
            g = GLYPHS[(i % 2) + 2 * (j % 2)]
            bb = ld.textbbox((0, 0), g, font=font)
            w, h = bb[2] - bb[0], bb[3] - bb[1]
            ld.text((i * T + (T - w) / 2 - bb[0], j * T + (T - h) / 2 - bb[1]), g, font=font, fill=255)
    m = np.asarray(lay.filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32) / 255.0
    edge = np.clip(np.roll(m, 4, axis=0) - m, 0, 1)   # filo de luz arriba de cada letra
    img = img * (1.0 - 0.16 * m[..., None]) + 255 * 0.22 * edge[..., None]
    # goma: grano fino
    img += rnd.normal(0, 3.0, img.shape[:2])[..., None]
    out = np.clip(img, 0, 255).astype(np.uint8)[N:2 * N, N:2 * N]
    Image.fromarray(out, "RGB").save(OUT, optimize=True)
    print("ok", OUT)


if __name__ == "__main__":
    main()
