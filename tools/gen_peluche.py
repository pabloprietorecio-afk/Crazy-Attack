#!/usr/bin/env python3
"""Tela de peluche para los peluches del cuarto infantil (ronda 13).

    python3 tools/gen_peluche.py

Pablo quiere en el cuarto «peluches de verdad, no zombies, con textura de verdad». Esto dibuja
pelo corto de peluche (miles de hebras cortas casi paralelas, con remolinos suaves) en gris claro
para que el color de cada pieza lo tiña, y su mapa de normales. Se repite sin costuras.

Crea assets/tex/pelo.png y assets/tex/pelo_n.png (512x512).
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "tex", "pelo.png")
OUT_N = os.path.join(ROOT, "assets", "tex", "pelo_n.png")
N = 512
rnd = np.random.default_rng(1304)


def smooth_noise(cells: int, seed: int) -> np.ndarray:
    """Ruido suave que se repite (para los remolinos y las manchas de tono)."""
    g = np.random.default_rng(seed).random((cells, cells))
    # se repite: se amplía la rejilla puesta tres veces y se queda la del centro
    big = Image.fromarray((np.tile(g, (3, 3)) * 255).astype(np.uint8)).resize((N * 3, N * 3), Image.BICUBIC)
    return np.asarray(big).astype(np.float32)[N:2 * N, N:2 * N] / 255.0


def main() -> None:
    # dirección del pelo: casi toda hacia abajo, con remolinos suaves
    swirl = smooth_noise(6, 3)
    height = Image.new("L", (N, N), 0)
    dr = ImageDraw.Draw(height)
    n_strands = 60000
    xs = rnd.random(n_strands) * N
    ys = rnd.random(n_strands) * N
    for i in range(n_strands):
        x, y = xs[i], ys[i]
        ang = np.pi * 0.5 + (swirl[int(y) % N, int(x) % N] - 0.5) * 1.4 + rnd.normal(0, 0.18)
        ln = rnd.uniform(5.0, 12.0)
        dx, dy = np.cos(ang) * ln, np.sin(ang) * ln
        v = int(rnd.uniform(90, 255))
        w = 1 if rnd.random() < 0.8 else 2
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                dr.line([(x + ox, y + oy), (x + dx + ox, y + dy + oy)], fill=v, width=w)
    h = np.asarray(height.filter(ImageFilter.GaussianBlur(0.7))).astype(np.float32) / 255.0
    # fondo del tejido entre hebras, más oscuro
    tone = smooth_noise(9, 11)
    alb = 0.60 + 0.40 * h - 0.08 * (tone - 0.5)
    alb = np.clip(alb, 0, 1)
    rgb = np.stack([alb, alb * 0.995, alb * 0.985], axis=2)
    Image.fromarray((rgb * 255).astype(np.uint8), "RGB").save(OUT, optimize=True)
    # normales a partir del alto de las hebras (con vuelta en los bordes)
    hs = np.asarray(height.filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255.0
    gx = (np.roll(hs, -1, axis=1) - np.roll(hs, 1, axis=1)) * 2.2
    gy = (np.roll(hs, -1, axis=0) - np.roll(hs, 1, axis=0)) * 2.2
    nz = np.ones_like(gx)
    ln = np.sqrt(gx * gx + gy * gy + nz * nz)
    nrm = np.stack([-gx / ln, gy / ln, nz / ln], axis=2)
    Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(OUT_N, optimize=True)
    print("ok", OUT, OUT_N)


if __name__ == "__main__":
    main()
