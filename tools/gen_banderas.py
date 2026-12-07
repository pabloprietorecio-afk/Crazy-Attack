#!/usr/bin/env python3
"""Banderas del abanderado del pelotón (6 dic): una por país de los cuerpos de élite.

    python3 tools/gen_banderas.py

Se dibujan a 3x y se reducen (bordes suaves). Alto final 600 px; el ancho sigue la proporción
oficial de cada bandera. Crea assets/flags/<código>.png (con transparencia: Nepal no es rectangular).
España va con la bandera sin escudo (la civil, también oficial).
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "flags")
H = 600
SS = 3
WHITE = (255, 255, 255, 255)


def rgb(h: str) -> tuple:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def canvas(ratio: float):
    w, h = round(H * ratio) * SS, H * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img), w, h


def star(cx, cy, r, rot=-math.pi / 2):
    pts = []
    for k in range(10):
        rr = r if k % 2 == 0 else r * 0.381966
        a = rot + k * math.pi / 5
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def save(img: Image.Image, code: str):
    w, h = img.size
    img = img.resize((w // SS, h // SS), Image.LANCZOS)
    img.save(os.path.join(OUT, code + ".png"), optimize=True)
    print(code, img.size)


def es():
    img, d, w, h = canvas(1.5)
    d.rectangle([0, 0, w, h], fill=rgb("AA151B"))
    d.rectangle([0, h / 4, w, h * 3 / 4], fill=rgb("F1BF00"))
    save(img, "es")


def us():
    img, d, w, h = canvas(1.9)
    red, blue = rgb("B22234"), rgb("3C3B6E")
    s = h / 13
    for i in range(13):
        d.rectangle([0, i * s, w, (i + 1) * s], fill=red if i % 2 == 0 else WHITE)
    d.rectangle([0, 0, 0.76 * h, 7 * s], fill=blue)
    for row in range(9):
        y = 0.054 * h * (row + 1)
        cols = range(1, 12, 2) if row % 2 == 0 else range(2, 11, 2)
        for c in cols:
            d.polygon(star(0.063 * h * c, y, 0.0616 * h / 2), fill=WHITE)
    save(img, "us")


def co():
    img, d, w, h = canvas(1.5)
    d.rectangle([0, 0, w, h / 2], fill=rgb("FCD116"))
    d.rectangle([0, h / 2, w, h * 3 / 4], fill=rgb("003893"))
    d.rectangle([0, h * 3 / 4, w, h], fill=rgb("CE1126"))
    save(img, "co")


def tri_v(code, cols):
    img, d, w, h = canvas(1.5)
    for i, c in enumerate(cols):
        d.rectangle([i * w / 3, 0, (i + 1) * w / 3, h], fill=c)
    save(img, code)


def sco():
    img, d, w, h = canvas(5 / 3)
    d.rectangle([0, 0, w, h], fill=rgb("005EB8"))
    t = h / 5 / 2   # medio ancho del aspa
    k = t * math.hypot(w, h) / h
    d.polygon([(0, 0), (k, 0), (w, h - 0), (w - k, h)], fill=WHITE)
    d.polygon([(w - k, 0), (w, 0), (k, h), (0, h)], fill=WHITE)
    # el corte en las esquinas: aspa que llega justo al borde
    save(img, "sco")


def gb():
    img, d, w, h = canvas(2.0)
    u = h / 30.0   # bandera de 60 x 30 unidades
    arr = np.zeros((h, w, 4), np.uint8)
    arr[:] = rgb("012169")
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = (xs + 0.5) / u, (ys + 0.5) / u   # unidades
    cx, cy = x - 30, y - 15
    n = math.hypot(60, 30)
    d1 = (cx * 30 - cy * 60) / n   # distancia a la diagonal que baja hacia el batiente
    d2 = (cx * 30 + cy * 60) / n   # la otra
    white_salt = (np.abs(d1) < 3) | (np.abs(d2) < 3)
    arr[white_salt] = WHITE
    # aspa roja de San Patricio, desplazada en molinete (en cada brazo, hacia el mismo giro)
    red = np.array(rgb("C8102E"), np.uint8)
    # brazo arriba-izq y abajo-dcha están sobre la diagonal d1; arriba-dcha y abajo-izq sobre d2
    q_tl = (cx < 0) & (cy < 0)
    q_br = (cx > 0) & (cy > 0)
    q_tr = (cx > 0) & (cy < 0)
    q_bl = (cx < 0) & (cy > 0)
    # arriba-izq: rojo por debajo de la diagonal; abajo-dcha: por encima; arriba-dcha: por encima;
    # abajo-izq: por debajo (giro de 180 grados)
    arr[q_tl & (d1 < 0) & (d1 > -2)] = red
    arr[q_br & (d1 > 0) & (d1 < 2)] = red
    arr[q_tr & (d2 > 0) & (d2 < 2)] = red
    arr[q_bl & (d2 < 0) & (d2 > -2)] = red
    arr[(np.abs(cx) < 5) | (np.abs(cy) < 5)] = WHITE
    arr[(np.abs(cx) < 3) | (np.abs(cy) < 3)] = red
    save(Image.fromarray(arr, "RGBA"), "gb")


def cu():
    img, d, w, h = canvas(2.0)
    blue, red = rgb("002A8F"), rgb("CB1515")
    for i in range(5):
        d.rectangle([0, i * h / 5, w, (i + 1) * h / 5], fill=blue if i % 2 == 0 else WHITE)
    tx = h * math.sqrt(3) / 2
    d.polygon([(0, 0), (tx, h / 2), (0, h)], fill=red)
    d.polygon(star(tx / 3, h / 2, h * 0.16), fill=WHITE)
    save(img, "cu")


def np_():
    ratio = 0.82
    img, d, w, h = canvas(ratio)
    crimson, blue = rgb("DC143C"), rgb("003893")
    def outline(b):
        # borde interior a b unidades (aproximado: se encoge hacia dentro cada vértice)
        W = w / h
        pts = [(0, 0), (W, 0.59), (0.33, 0.59), (W, 1.0), (0, 1.0)]
        cxm, cym = 0.3, 0.6
        out = []
        for (px, py) in pts:
            out.append((px, py))
        if b > 0:
            out = [(0 + b, 0 + b * 2.4), (W - b * 2.6, 0.59 - b), (0.33 - b * 0.2, 0.59 - b),
                   (W - b * 2.2, 1.0 - b), (0 + b, 1.0 - b)]
        return [(px * h, py * h) for (px, py) in out]
    d.polygon(outline(0), fill=blue)
    d.polygon(outline(0.045), fill=crimson)
    # luna (arriba): media luna blanca con su disco de rayos
    mx, my = 0.22 * h, 0.36 * h
    rr = 0.105 * h
    d.ellipse([mx - rr, my - rr * 0.2, mx + rr, my + rr * 1.8 - rr * 0.2], fill=WHITE)
    d.ellipse([mx - rr * 1.1, my - rr * 0.55, mx + rr * 1.1, my + rr * 1.45], fill=crimson)
    for k in range(8):
        a = math.pi + (k + 0.5) * math.pi / 8
        d.polygon([(mx + math.cos(a - 0.12) * rr * 0.45, my + rr * 0.55 + math.sin(a - 0.12) * rr * 0.45),
                   (mx + math.cos(a) * rr * 0.85, my + rr * 0.55 + math.sin(a) * rr * 0.85),
                   (mx + math.cos(a + 0.12) * rr * 0.45, my + rr * 0.55 + math.sin(a + 0.12) * rr * 0.45)], fill=WHITE)
    d.ellipse([mx - rr * 0.48, my + rr * 0.07, mx + rr * 0.48, my + rr * 1.03], fill=WHITE)
    # sol (abajo): disco con 12 rayos
    sx, sy = 0.22 * h, 0.80 * h
    pts = []
    for k in range(24):
        a = k * math.pi / 12
        r = 0.115 * h if k % 2 == 0 else 0.075 * h
        pts.append((sx + math.cos(a) * r, sy + math.sin(a) * r))
    d.polygon(pts, fill=WHITE)
    save(img, "np")


def de():
    img, d, w, h = canvas(5 / 3)
    for i, c in enumerate(["000000", "DD0000", "FFCC00"]):
        d.rectangle([0, i * h / 3, w, (i + 1) * h / 3], fill=rgb(c))
    save(img, "de")


def br():
    """Brasil (selector de idioma, 6 dic: el portugués va con la de Brasil): rombo, esfera azul con
    la franja blanca y estrellas; sin el lema, que a este tamaño no se lee."""
    img, d, w, h = canvas(10 / 7)
    d.rectangle([0, 0, w, h], fill=rgb("009C3B"))
    m = h * 1.7 / 20
    d.polygon([(m, h / 2), (w / 2, m), (w - m, h / 2), (w / 2, h - m)], fill=rgb("FFDF00"))
    cx, cy, r = w / 2, h / 2, h * 3.5 / 20
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rgb("002776"))
    # franja blanca: arco ancho que cruza la esfera (círculo grande con centro abajo a la izquierda)
    mask = Image.new("L", img.size, 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    band = Image.new("L", img.size, 0)
    bd = ImageDraw.Draw(band)
    R, ox, oy = r * 2.3, cx - r * 0.45, cy + r * 1.95
    bd.ellipse([ox - R, oy - R, ox + R, oy + R], fill=255)
    bd.ellipse([ox - R + r * 0.17, oy - R + r * 0.17, ox + R - r * 0.17, oy + R - r * 0.17], fill=0)
    white = Image.new("RGBA", img.size, WHITE)
    img.paste(white, (0, 0), Image.fromarray(np.minimum(np.array(mask), np.array(band))))
    d = ImageDraw.Draw(img)
    for sx, sy, sr in [(0.42, 0.62, 0.05), (0.55, 0.66, 0.045), (0.48, 0.74, 0.04), (0.62, 0.58, 0.035),
                       (0.38, 0.52, 0.03), (0.58, 0.78, 0.035), (0.45, 0.85, 0.03), (0.66, 0.70, 0.03),
                       (0.52, 0.30, 0.03)]:
        d.polygon(star(cx - r + sx * 2 * r, cy - r + sy * 2 * r, sr * r * 2), fill=WHITE)
    save(img, "br")


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1:
        for name in sys.argv[1:]:
            globals()[name]()
        raise SystemExit
    os.makedirs(OUT, exist_ok=True)
    es(); us(); co(); sco(); gb(); cu(); np_()
    tri_v("it", [rgb("009246"), WHITE, rgb("CE2B37")])
    tri_v("fr", [rgb("000091"), WHITE, rgb("E1000F")])
