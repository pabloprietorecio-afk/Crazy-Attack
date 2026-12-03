#!/usr/bin/env python3
"""Grietas y socavón del camino roto por los gigantes de los lados (ronda 12).

    python3 tools/gen_grietas.py

Crea en assets/fx/ (RGBA, el color se tiñe en el juego según el rincón de la casa):
  grieta_estrella.png  estrella de grietas del golpe (centro = punto del manotazo)
  grieta_larga.png     grieta que corre hacia delante por la pista (empieza abajo, en el golpe)
  socavon.png          hundimiento: agujero oscuro con el borde roto y la pared del fondo
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "fx")
rnd = np.random.default_rng(12)
SS = 2   # sobremuestreo para que las líneas salgan suaves

RIM = (232, 222, 205, 120)   # borde desconchado (claro)
CORE = (14, 11, 9, 255)      # fondo de la grieta (oscuro)


def jag(x, y, ang, length, step, wobble, pull=None):
    """Polilínea quebrada: avanza a saltos con el ángulo temblando."""
    pts = [(x, y)]
    d = 0.0
    while d < length:
        ang += rnd.uniform(-wobble, wobble)
        if pull is not None:
            ang += (pull - ang) * 0.25
        s = step * rnd.uniform(0.6, 1.4)
        x += math.cos(ang) * s
        y += math.sin(ang) * s
        d += s
        pts.append((x, y))
    return pts


def stroke(dr_rim, dr_core, pts, w0, w1):
    n = len(pts) - 1
    for i in range(n):
        w = w0 + (w1 - w0) * i / max(n - 1, 1)
        a, b = pts[i], pts[i + 1]
        dr_rim.line([a, b], fill=RIM, width=max(int(w * 2.4 + 2 * SS), 1), joint="curve")
        dr_core.line([a, b], fill=CORE, width=max(int(w), 1), joint="curve")


def layers(w, h):
    rim = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    core = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return rim, core, ImageDraw.Draw(rim), ImageDraw.Draw(core)


def finish(rim, core, size, name):
    rim = rim.filter(ImageFilter.GaussianBlur(1.2 * SS))
    out = Image.alpha_composite(rim, core).resize(size, Image.LANCZOS)
    out.save(os.path.join(ROOT, name), optimize=True)
    print("ok", name)


def star():
    N = 512 * SS
    c = N / 2
    rim, core, dr, dc = layers(N, N)
    rays = 11
    ends = []
    for k in range(rays):
        a = 2 * math.pi * (k + rnd.uniform(-0.3, 0.3)) / rays
        ln = N * rnd.uniform(0.3, 0.48)
        pts = jag(c, c, a, ln, N * 0.022, 0.45, pull=a)
        stroke(dr, dc, pts, 16 * SS, 2 * SS)
        ends.append(pts)
        # ramas
        for _ in range(rnd.integers(1, 4)):
            i = rnd.integers(len(pts) // 4, len(pts) - 1)
            b = a + rnd.choice([-1, 1]) * rnd.uniform(0.4, 1.0)
            br = jag(pts[i][0], pts[i][1], b, ln * rnd.uniform(0.15, 0.35), N * 0.016, 0.5, pull=b)
            stroke(dr, dc, br, 4 * SS, 1 * SS)
    # anillos rotos que unen los rayos (el golpe hunde el centro)
    for r_frac, w in ((0.13, 5), (0.24, 3.5)):
        for k in range(rays):
            if rnd.random() < 0.35:
                continue
            p, q = ends[k], ends[(k + 1) % rays]
            ip = min(int(len(p) * r_frac / 0.4), len(p) - 1)
            iq = min(int(len(q) * r_frac / 0.4), len(q) - 1)
            a, b = p[ip], q[iq]
            mid = ((a[0] + b[0]) / 2 + rnd.uniform(-1, 1) * N * 0.015, (a[1] + b[1]) / 2 + rnd.uniform(-1, 1) * N * 0.015)
            stroke(dr, dc, [a, mid, b], w * SS, w * 0.6 * SS)
    # el centro, machacado
    for _ in range(40):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.uniform(0, N * 0.06)
        x, y = c + math.cos(a) * r, c + math.sin(a) * r
        s = rnd.uniform(3, 9) * SS
        dc.ellipse([x - s, y - s, x + s, y + s], fill=CORE)
    finish(rim, core, (512, 512), "grieta_estrella.png")


def long_crack():
    W, H = 256 * SS, 1536 * SS
    rim, core, dr, dc = layers(W, H)
    # tronco: del golpe (abajo, centro) hacia arriba, culebreando de un lado a otro
    x, y = W * 0.5, H - 4
    pts = [(x, y)]
    ang = -math.pi / 2
    while y > H * 0.03:
        ang += rnd.uniform(-0.55, 0.55)
        ang += (-math.pi / 2 - ang) * 0.35
        s = H * 0.012 * rnd.uniform(0.6, 1.4)
        x = min(max(x + math.cos(ang) * s, W * 0.12), W * 0.88)
        y += math.sin(ang) * s
        pts.append((x, y))
    n = len(pts)
    for i in range(n - 1):
        k = i / (n - 1)
        w = (30 - 24 * k) * SS
        dr.line([pts[i], pts[i + 1]], fill=RIM, width=int(w * 2.4 + 2 * SS), joint="curve")
        dc.line([pts[i], pts[i + 1]], fill=CORE, width=max(int(w), 1), joint="curve")
    # ramas cortas a los lados
    for _ in range(14):
        i = int(rnd.integers(2, n - 3))
        k = i / n
        b = -math.pi / 2 + rnd.choice([-1, 1]) * rnd.uniform(0.5, 1.2)
        br = jag(pts[i][0], pts[i][1], b, H * rnd.uniform(0.03, 0.09) * (1.2 - k), H * 0.008, 0.5, pull=b)
        br = [(min(max(p[0], 4), W - 4), p[1]) for p in br]
        stroke(dr, dc, br, (11 - 7 * k) * SS, 1.5 * SS)
    finish(rim, core, (256, 1536), "grieta_larga.png")


def pit():
    N = 256 * SS
    c = N / 2
    img = np.zeros((N, N, 4), np.float32)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    dx, dy = (xx - c) / c, (yy - c) / c
    ang = np.arctan2(dy, dx)
    rad = np.sqrt(dx * dx + dy * dy)
    # contorno roto: radio que salta a trozos (losas partidas), no un círculo
    edge = np.full_like(ang, 0.78)
    for k in range(14):
        a0 = rnd.uniform(-math.pi, math.pi)
        edge += rnd.uniform(-0.09, 0.09) * np.clip(np.cos(ang - a0) * 3 - 2, 0, 1)
    edge += 0.035 * np.sin(ang * 9 + 1.3) + 0.02 * np.sin(ang * 23)
    inside = rad < edge
    t = np.clip(rad / edge, 0, 1)
    # pared del fondo (arriba en la textura = más lejos de la cámara) iluminada; el resto, oscuro
    wall = np.clip(-dy / edge, 0, 1) * np.clip((t - 0.45) / 0.55, 0, 1)
    shade = 0.05 + 0.32 * wall + 0.06 * (1 - t)
    for ch, tint in enumerate((1.0, 0.92, 0.82)):
        img[..., ch] = shade * tint
    img[..., 3] = inside * np.clip((edge - rad) / 0.03 + 0.3, 0, 1)
    # borde claro desconchado alrededor
    ring = (rad >= edge) & (rad < edge + 0.06)
    a = np.clip(1 - (rad - edge) / 0.06, 0, 1) * ring
    for ch, v in enumerate((0.9, 0.86, 0.8)):
        img[..., ch] = np.where(ring, v, img[..., ch])
    img[..., 3] = np.where(ring, a * 0.55, img[..., 3])
    out = Image.fromarray(np.clip(img * 255, 0, 255).astype(np.uint8), "RGBA")
    out = out.filter(ImageFilter.GaussianBlur(0.8 * SS)).resize((256, 256), Image.LANCZOS)
    out.save(os.path.join(ROOT, "socavon.png"), optimize=True)
    print("ok socavon.png")


if __name__ == "__main__":
    star()
    long_crack()
    pit()
