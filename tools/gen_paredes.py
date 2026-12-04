#!/usr/bin/env python3
"""Paredes del cuarto infantil (ronda 14): texturas del papel pintado, el friso, lo que se ve
por la ventana, la tela de las cortinas, los dibujos enmarcados y la luz que entra.

    python3 tools/gen_paredes.py

Pablo (4 dic): «hay que mejorar las paredes de la habitación, que son muy simples. Texturas
de papel infantil, ventana, cortinas...». Todo es dibujo propio hecho aquí con PIL.

Crea en assets/tex/:
  papel_infantil.png  papel pintado menta con nubes, globos aerostáticos, lunas, cometas y
                      estrellas (1024x1024, se repite sin costuras)
  friso.png           friso de tablas pintadas de blanco roto para la parte baja de la pared
  ventana_cielo.png   cielo con nubes y el jardín que se ve por la ventana
  cortina.png         tela clara con estrellitas (el color lo pone la malla)
  dibujos.png         ocho dibujos de niño hechos con ceras (atlas de 4x2)
  luz_ventana.png     mancha de luz de la ventana en el suelo (se suma a lo que hay debajo)
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TEX = os.path.join(ROOT, "assets", "tex")
rnd = np.random.default_rng(14)


def smooth_noise(n, cells, seed):
    """Ruido suave que se repite (para el grano del papel y las manchas)."""
    r = np.random.default_rng(seed)
    g = r.random((cells, cells))
    g = np.tile(g, (3, 3))
    im = Image.fromarray((g * 255).astype(np.uint8)).resize((n * 3, n * 3), Image.BICUBIC)
    a = np.asarray(im, np.float32)[n:2 * n, n:2 * n] / 255.0
    return a


def grain(n, seed, amt):
    r = np.random.default_rng(seed)
    return 1.0 + (r.random((n, n)) - 0.5) * amt


def save(img, name):
    path = os.path.join(TEX, name)
    img.save(path, optimize=True)
    print("  ", name, img.size)


# ------------------------------------------------------------------ papel pintado
def star(dr, cx, cy, r, fill, rot=0.0, inner=0.45):
    pts = []
    for k in range(10):
        a = rot - math.pi / 2 + k * math.pi / 5
        rr = r if k % 2 == 0 else r * inner
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    dr.polygon(pts, fill=fill)


def cloud(dr, cx, cy, s, fill, shade):
    # sombra abajo y luego el cuerpo de bolas
    blobs = [(-0.55, 0.1, 0.42), (-0.15, -0.18, 0.55), (0.35, -0.05, 0.48), (0.7, 0.15, 0.33), (0.1, 0.2, 0.42)]
    for bx, by, br in blobs:
        dr.ellipse([cx + (bx - br) * s, cy + (by - br + 0.08) * s, cx + (bx + br) * s, cy + (by + br + 0.08) * s], fill=shade)
    for bx, by, br in blobs:
        dr.ellipse([cx + (bx - br) * s, cy + (by - br) * s, cx + (bx + br) * s, cy + (by + br) * s], fill=fill)
    dr.rectangle([cx - 0.8 * s, cy + 0.12 * s, cx + 0.95 * s, cy + 0.42 * s], fill=fill)


def balloon(dr, cx, cy, s, cols):
    """Globo aerostático: gajos de colores (elipses cada vez más estrechas), cuerdas y cesta."""
    w, h = 0.62 * s, 0.78 * s
    for k, f in enumerate([1.0, 0.68, 0.36]):
        dr.ellipse([cx - w * f, cy - h, cx + w * f, cy + h * 0.9], fill=cols[k % 2])
    dr.polygon([(cx - w * 0.5, cy + h * 0.6), (cx + w * 0.5, cy + h * 0.6), (cx + w * 0.2, cy + h * 1.0),
                (cx - w * 0.2, cy + h * 1.0)], fill=cols[0])
    lw = max(2, int(s * 0.03))
    dr.line([(cx - w * 0.2, cy + h * 1.0), (cx - w * 0.2, cy + h * 1.3)], fill=(120, 96, 80), width=lw)
    dr.line([(cx + w * 0.2, cy + h * 1.0), (cx + w * 0.2, cy + h * 1.3)], fill=(120, 96, 80), width=lw)
    dr.rounded_rectangle([cx - w * 0.28, cy + h * 1.28, cx + w * 0.28, cy + h * 1.55], radius=s * 0.04,
                         fill=(176, 122, 82))


def moon(dr, cx, cy, s, fill, bg):
    dr.ellipse([cx - s, cy - s, cx + s, cy + s], fill=fill)
    dr.ellipse([cx - s * 0.45, cy - s * 1.1, cx + s * 1.45, cy + s * 0.8], fill=bg)


def kite(dr, cx, cy, s, cols, tail):
    p = [(cx, cy - s), (cx + s * 0.62, cy - s * 0.15), (cx, cy + s * 0.95), (cx - s * 0.62, cy - s * 0.15)]
    dr.polygon(p, fill=cols[0])
    dr.polygon([p[0], p[1], (cx, cy - s * 0.15)], fill=cols[1])
    dr.polygon([p[2], p[3], (cx, cy - s * 0.15)], fill=cols[1])
    pts = []
    for k in range(40):
        t = k / 39
        pts.append((cx + math.sin(t * 7.0) * s * 0.25, cy + s * 0.95 + t * s * 1.4))
    dr.line(pts, fill=tail, width=max(2, int(s * 0.03)))
    for k in (10, 22, 34):
        x, y = pts[k]
        dr.polygon([(x - s * 0.13, y - s * 0.08), (x + s * 0.13, y + s * 0.08), (x + s * 0.13, y - s * 0.08), (x - s * 0.13, y + s * 0.08)], fill=cols[k % 2])


def wallpaper():
    n = 1024
    ss = 2
    N = n * ss
    bg = (158, 220, 199)
    img = Image.new("RGB", (N, N), bg)
    dr = ImageDraw.Draw(img)
    # rayas verticales muy suaves
    for k in range(16):
        x = k * N // 16
        dr.rectangle([x, 0, x + N // 64, N], fill=(170, 228, 208))
    coral, butter, sky, lilac, white = (244, 150, 140), (250, 216, 120), (130, 190, 236), (190, 168, 226), (255, 255, 255)
    shade = (140, 196, 190)
    U = N / 4   # rejilla de 4x4 celdas con medio salto entre columnas

    def wrap(fn, x, y, *a):
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                fn(dr, x + ox, y + oy, *a)

    # cada fila y cada columna con dibujos distintos (que no salgan en hileras)
    layout = [["nube", "globo", "estrella", "cometa"], ["luna", "globo2", "nube", "estrella"],
              ["estrella", "nube", "cometa", "globo"], ["globo2", "luna", "estrella", "nube"]]
    for j in range(4):
        for i in range(4):
            cx = (i + 0.5) * U
            cy = (j + 0.5 + (0.5 if i % 2 else 0.0)) * U
            m = layout[j][i]
            jx, jy = rnd.uniform(-0.08, 0.08) * U, rnd.uniform(-0.08, 0.08) * U
            x, y = cx + jx, cy + jy
            if m == "nube":
                wrap(cloud, x, y, U * 0.32, white, shade)
            elif m == "globo":
                wrap(balloon, x, y - U * 0.08, U * 0.3, [coral, butter])
            elif m == "globo2":
                wrap(balloon, x, y - U * 0.08, U * 0.28, [sky, white])
            elif m == "estrella":
                wrap(star, x, y, U * 0.17, butter, rnd.uniform(-0.3, 0.3))
            elif m == "luna":
                wrap(moon, x, y, U * 0.17, butter, bg)
            elif m == "cometa":
                wrap(kite, x, y - U * 0.12, U * 0.2, [lilac, coral], (150, 130, 190))
    # estrellitas y puntos sueltos entre los dibujos
    for k in range(48):
        x, y = rnd.uniform(0, N), rnd.uniform(0, N)
        if k % 3 == 0:
            wrap(lambda d, a, b, r, f: d.ellipse([a - r, b - r, a + r, b + r], fill=f), x, y, U * 0.025, white)
        else:
            wrap(star, x, y, U * rnd.uniform(0.035, 0.06), [white, butter, coral][k % 3], rnd.uniform(0, 1))
    img = img.resize((n, n), Image.LANCZOS)
    a = np.asarray(img, np.float32) / 255.0
    paper = (0.97 + smooth_noise(n, 32, 3)[..., None] * 0.035) * grain(n, 4, 0.05)[..., None]
    a = np.clip(a * paper, 0, 1)
    save(Image.fromarray((a * 255).astype(np.uint8)), "papel_infantil.png")


# ------------------------------------------------------------------ friso de tablas
def wainscot():
    n = 512
    boards = 5
    w = n / boards
    x = np.arange(n)[None, :].repeat(n, 0).astype(np.float32)
    y = np.arange(n)[:, None].repeat(n, 1).astype(np.float32)
    base = np.array([246, 241, 230], np.float32) / 255.0
    col = np.ones((n, n, 3), np.float32) * base
    fx = (x % w) / w
    # ranura entre tablas: oscura con un filo de luz
    groove = np.exp(-((fx - 0.0) * w / 2.2) ** 2) + np.exp(-((fx - 1.0) * w / 2.2) ** 2)
    lip = np.exp(-((fx - 0.035) * w / 1.6) ** 2)
    shade = 1.0 - groove * 0.35 + lip * 0.06
    # veta de la madera bajo la pintura, cada tabla distinta
    vein = np.zeros((n, n), np.float32)
    for b in range(boards):
        r = np.random.default_rng(40 + b)
        ph = r.uniform(0, 6.28)
        m = (x >= b * w) & (x < (b + 1) * w)
        v = np.sin((x - b * w) * 0.35 + np.sin(y * 0.02 + ph) * 3.0 + ph) * 0.5 + 0.5
        vein[m] = v[m]
    shade *= 0.985 + vein * 0.03
    shade *= grain(n, 41, 0.035)
    col *= shade[..., None]
    save(Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)), "friso.png")


# ------------------------------------------------------------------ vista por la ventana
def window_view():
    w, h = 512, 832
    y = np.linspace(0, 1, h)[:, None, None]
    top = np.array([96, 176, 238], np.float32) / 255
    low = np.array([214, 238, 255], np.float32) / 255
    sky = top * (1 - y) + low * y
    a = np.ones((h, w, 3), np.float32) * sky
    img = Image.fromarray((a * 255).astype(np.uint8))
    dr = ImageDraw.Draw(img)
    # nubes blandas
    for cx, cy, s in [(150, 170, 120), (390, 330, 90), (260, 470, 70)]:
        cloud(dr, cx, cy, s, (255, 255, 255), (226, 238, 250))
    img = img.filter(ImageFilter.GaussianBlur(2.5))
    dr = ImageDraw.Draw(img)
    # jardín: copas de árboles al fondo, seto y valla de madera
    r = np.random.default_rng(7)
    for k in range(9):
        cx = k * 70 + r.uniform(-20, 20)
        rr = r.uniform(60, 95)
        dr.ellipse([cx - rr, 640 - rr, cx + rr, 640 + rr], fill=(118, 182, 120))
    for k in range(14):
        cx = k * 40 + r.uniform(-10, 10)
        rr = r.uniform(34, 50)
        dr.ellipse([cx - rr, 712 - rr, cx + rr, 712 + rr], fill=(92, 160, 98))
    dr.rectangle([0, 712, w, h], fill=(92, 160, 98))
    for k in range(0, w + 40, 46):
        dr.polygon([(k, 760), (k + 30, 760), (k + 30, 700), (k + 15, 688), (k, 700)], fill=(246, 236, 214))
    dr.rectangle([0, 724, w, 734], fill=(236, 224, 200))
    dr.rectangle([0, 790, w, h], fill=(132, 196, 112))
    img = img.filter(ImageFilter.GaussianBlur(1.2))
    save(img, "ventana_cielo.png")


# ------------------------------------------------------------------ tela de las cortinas
def curtain():
    n = 512
    ss = 2
    N = n * ss
    img = Image.new("RGB", (N, N), (214, 214, 214))
    dr = ImageDraw.Draw(img)
    for j in range(8):
        for i in range(8):
            cx = (i + 0.5 + (0.5 if j % 2 else 0)) * N / 8
            cy = (j + 0.5) * N / 8
            for ox in (-N, 0, N):
                star(dr, cx + ox, cy, N / 8 * 0.2, (255, 255, 255), 0.0)
    img = img.resize((n, n), Image.LANCZOS)
    a = np.asarray(img, np.float32) / 255.0
    yy = np.arange(n)[:, None].repeat(n, 1)
    xx = np.arange(n)[None, :].repeat(n, 0)
    weave = 1.0 + (((xx % 4) < 2) ^ ((yy % 4) < 2)) * 0.03 - 0.015
    a *= (weave * grain(n, 21, 0.04))[..., None]
    save(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)), "cortina.png")


# ------------------------------------------------------------------ dibujos de niño
def crayon(dr, pts, col, wd, r):
    """Trazo de cera: varias pasadas un poco movidas."""
    for k in range(3):
        jp = [(x + r.uniform(-1.5, 1.5), y + r.uniform(-1.5, 1.5)) for x, y in pts]
        dr.line(jp, fill=col, width=max(1, int(wd * r.uniform(0.6, 1.0))), joint="curve")


def scribble_fill(dr, poly, col, r, step=7):
    """Relleno a rayas de cera dentro de un polígono."""
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    mask = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    m = np.asarray(mask)
    for y0 in range(int(min(ys)), int(max(ys)) + 1, step):
        row = np.nonzero(m[min(max(y0, 0), 255)])[0]
        if row.size:
            dr.line([(row[0] + r.uniform(0, 3), y0 + r.uniform(-2, 2)), (row[-1] - r.uniform(0, 3), y0 + r.uniform(-2, 2) + 4)], fill=col, width=5)


def circle_pts(cx, cy, rad, n=24):
    return [(cx + math.cos(a) * rad, cy + math.sin(a) * rad) for a in np.linspace(0, 2 * math.pi, n)]


def drawings():
    W, H = 256, 256
    atlas = Image.new("RGB", (W * 4, H * 2), (250, 248, 240))
    r = np.random.default_rng(99)
    red, orange, yellow, green, blue, purple, brown, black, pink = (226, 64, 58), (244, 148, 40), (246, 206, 40), (70, 170, 70), (54, 120, 214), (140, 84, 190), (140, 90, 52), (50, 50, 60), (236, 120, 170)
    for idx in range(8):
        cell = Image.new("RGB", (W, H), (250, 248, 240))
        dr = ImageDraw.Draw(cell)
        if idx == 0:   # casa con sol
            scribble_fill(dr, [(60, 140), (190, 140), (190, 225), (60, 225)], (240, 120, 100), r)
            crayon(dr, [(60, 140), (190, 140), (190, 225), (60, 225), (60, 140)], red, 5, r)
            scribble_fill(dr, [(50, 142), (125, 80), (200, 142)], brown, r)
            crayon(dr, [(50, 142), (125, 80), (200, 142)], brown, 5, r)
            crayon(dr, [(108, 225), (108, 180), (138, 180), (138, 225)], blue, 5, r)
            crayon(dr, circle_pts(210, 50, 22), orange, 5, r)
            scribble_fill(dr, circle_pts(210, 50, 20), yellow, r, 5)
            for a in np.linspace(0, 2 * math.pi, 9)[:-1]:
                crayon(dr, [(210 + math.cos(a) * 30, 50 + math.sin(a) * 30), (210 + math.cos(a) * 44, 50 + math.sin(a) * 44)], orange, 4, r)
            crayon(dr, [(0, 228), (256, 226)], green, 7, r)
        elif idx == 1:   # arcoíris
            for k, c in enumerate([red, orange, yellow, green, blue, purple]):
                rad = 100 - k * 11
                crayon(dr, [(128 + math.cos(a) * rad, 190 - math.sin(a) * rad) for a in np.linspace(0, math.pi, 30)], c, 10, r)
            for cx in (40, 216):
                for dx, dy, rr in [(-18, 0, 18), (0, -10, 22), (18, 0, 18)]:
                    crayon(dr, circle_pts(cx + dx, 195 + dy, rr, 16), (120, 150, 200), 3, r)
        elif idx == 2:   # cohete con estrellas
            body = [(128, 30), (160, 90), (160, 180), (96, 180), (96, 90)]
            scribble_fill(dr, body, (220, 220, 230), r)
            crayon(dr, body + [body[0]], black, 4, r)
            crayon(dr, circle_pts(128, 110, 15), blue, 5, r)
            scribble_fill(dr, [(96, 150), (70, 195), (96, 180)], red, r, 4)
            scribble_fill(dr, [(160, 150), (186, 195), (160, 180)], red, r, 4)
            for k in range(3):
                crayon(dr, [(110 + k * 16, 185), (114 + k * 16 + r.uniform(-6, 6), 235)], orange, 6, r)
            for sx, sy in [(40, 50), (210, 70), (50, 200), (215, 190), (30, 120)]:
                crayon(dr, [(sx - 10, sy), (sx + 10, sy)], yellow, 4, r)
                crayon(dr, [(sx, sy - 10), (sx, sy + 10)], yellow, 4, r)
        elif idx == 3:   # flor grande
            crayon(dr, [(128, 120), (126, 240)], green, 7, r)
            scribble_fill(dr, [(126, 200), (80, 170), (126, 185)], green, r, 4)
            for a in np.linspace(0, 2 * math.pi, 7)[:-1]:
                cx, cy = 128 + math.cos(a) * 38, 100 + math.sin(a) * 38
                scribble_fill(dr, circle_pts(cx, cy, 24, 14), pink, r, 5)
                crayon(dr, circle_pts(cx, cy, 25, 14), (210, 60, 130), 3, r)
            scribble_fill(dr, circle_pts(128, 100, 20), yellow, r, 4)
            crayon(dr, [(0, 240), (256, 238)], green, 8, r)
        elif idx == 4:   # gato
            head = circle_pts(128, 140, 70, 30)
            scribble_fill(dr, head, (250, 180, 90), r)
            crayon(dr, head, orange, 5, r)
            for sx in (-1, 1):
                ear = [(128 + sx * 30, 85), (128 + sx * 65, 40), (128 + sx * 68, 108)]
                scribble_fill(dr, ear, (250, 180, 90), r, 4)
                crayon(dr, ear + [ear[0]], orange, 5, r)
                crayon(dr, circle_pts(128 + sx * 26, 128, 8, 10), black, 6, r)
                for k in (-1, 0, 1):
                    crayon(dr, [(128 + sx * 30, 160 + k * 8), (128 + sx * 80, 152 + k * 14)], black, 2, r)
            crayon(dr, [(120, 152), (136, 152), (128, 162), (120, 152)], pink, 5, r)
            crayon(dr, [(112, 172), (128, 180), (144, 172)], black, 3, r)
        elif idx == 5:   # barco en el mar
            hull = [(50, 160), (206, 160), (180, 200), (76, 200)]
            scribble_fill(dr, hull, brown, r)
            crayon(dr, hull + [hull[0]], brown, 5, r)
            crayon(dr, [(128, 160), (128, 50)], black, 4, r)
            sail = [(132, 55), (132, 150), (200, 150)]
            scribble_fill(dr, sail, (240, 80, 80), r, 5)
            crayon(dr, sail + [sail[0]], red, 4, r)
            for k in range(3):
                crayon(dr, [(x, 212 + k * 14 + math.sin(x * 0.08 + k) * 6) for x in range(0, 257, 16)], blue, 5, r)
        elif idx == 6:   # árbol con manzanas
            crayon(dr, [(120, 240), (122, 140)], brown, 14, r)
            crayon(dr, [(140, 240), (136, 140)], brown, 10, r)
            crown = circle_pts(128, 100, 72, 30)
            scribble_fill(dr, crown, (110, 190, 90), r)
            crayon(dr, crown, green, 5, r)
            for ax, ay in [(100, 80), (150, 70), (130, 120), (90, 125), (170, 115)]:
                scribble_fill(dr, circle_pts(ax, ay, 9, 10), red, r, 3)
        else:   # soldadito verde con bandera
            crayon(dr, circle_pts(110, 70, 20), green, 6, r)
            crayon(dr, [(110, 90), (110, 160)], green, 8, r)
            crayon(dr, [(110, 160), (85, 215)], green, 7, r)
            crayon(dr, [(110, 160), (135, 215)], green, 7, r)
            crayon(dr, [(80, 115), (140, 110)], green, 7, r)
            crayon(dr, [(140, 110), (150, 40)], brown, 5, r)
            flag = [(150, 40), (210, 55), (150, 75)]
            scribble_fill(dr, flag, red, r, 4)
            crayon(dr, flag + [flag[0]], red, 4, r)
            crayon(dr, [(96, 52), (124, 52)], green, 8, r)
        cell = cell.filter(ImageFilter.GaussianBlur(0.6))
        a = np.asarray(cell, np.float32) / 255.0
        a *= grain(W, 200 + idx, 0.12)[..., None]
        cell = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
        atlas.paste(cell, ((idx % 4) * W, (idx // 4) * H))
    save(atlas, "dibujos.png")


# ------------------------------------------------------------------ luz en el suelo
def window_light():
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / (n - 1)
    # cuatro cristales: rectángulo blando partido por la cruz del marco
    edge = np.clip(np.minimum.reduce([x, 1 - x, y, 1 - y]) / 0.12, 0, 1)
    cross = np.clip(np.abs(x - 0.5) / 0.03, 0, 1) * np.clip(np.abs(y - 0.5) / 0.03, 0, 1)
    v = edge ** 1.5 * (0.35 + 0.65 * cross)
    v *= 0.75 + 0.25 * (1 - y)   # más fuerte junto a la pared
    col = np.stack([v * 1.0, v * 0.93, v * 0.78], -1)
    save(Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)), "luz_ventana.png")


if __name__ == "__main__":
    wallpaper()
    wainscot()
    window_view()
    curtain()
    drawings()
    window_light()
