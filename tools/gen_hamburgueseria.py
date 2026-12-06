"""Texturas de la hamburguesería de los años 60 (6 dic 2026; Pablo: «otro escenario tipo
hamburguesería de estas estilo años 60 con pinups y hamburguesas y batidos gigantes»).
Mismo método que tools/gen_escenarios2.py (ruido periódico, sin costuras, normales OpenGL).
    python3 tools/gen_hamburgueseria.py
Crea en assets/tex/:
  ajedrez(+_n)   suelo de baldosas blancas y negras, brillantes y algo gastadas
  formica(+_n)   encimera de la barra: fórmica turquesa con bumeranes y destellos
  vinilo(+_n)    frente de la barra: escay rojo acolchado con botones
  azulejo        zócalo de la pared: azulejitos rojos y blancos
  pintura_diner  pared de arriba: pintura crema con algo de textura
  carteles       4 carteles pin-up (atlas 4 x 1, cada uno 512 x 768), dibujados aquí
  neones         4 letreros de neón con transparencia (atlas 2 x 2, cada uno 1024 x 320)
Los carteles son originales: chicas de cartel al estilo de los anuncios de los 50 y 60 (pelo
con rulos, labios rojos, guiño), vestidas, con un producto de la casa y su rótulo.
"""
import os
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

R = np.random.default_rng(1960)
ROOT = os.path.join(os.path.dirname(__file__), '..')
OUT = os.path.join(ROOT, 'assets', 'tex')
FONT = os.path.join(ROOT, 'assets', 'fonts', 'LilitaOne-Regular.ttf')


def noise(n, m=None, beta=2.0):
    m = m or n
    f = np.fft.fftfreq(n)[:, None]
    g = np.fft.fftfreq(m)[None, :]
    k = np.sqrt(f * f + g * g)
    k[0, 0] = 1.0
    spec = (R.normal(size=(n, m)) + 1j * R.normal(size=(n, m))) / k ** (beta / 2.0)
    spec[0, 0] = 0
    x = np.real(np.fft.ifft2(spec))
    x -= x.min()
    return x / x.max()


def save(arr, name):
    a = np.clip(arr * 255, 0, 255).astype(np.uint8)
    Image.fromarray(a).save(os.path.join(OUT, name + '.png'), optimize=True)


def normals(h, strength, name):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    v = np.stack([-dx, dy, np.ones_like(h)], -1)
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    save(v * 0.5 + 0.5, name + '_n')


def col(hexs):
    h = hexs.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def grid(n):
    y, x = np.mgrid[0:n, 0:n]
    return x.astype(float), y.astype(float)


# ------------------------------------------------------------------ suelo
def checker():
    """2 x 2 baldosas por textura (se repite): blanco roto y negro, junta gris, desgaste y brillo."""
    n = 1024
    x, y = grid(n)
    w = n / 2
    cx = np.floor(x / w).astype(int)
    cy = np.floor(y / w).astype(int)
    black = (cx + cy) % 2 == 1
    u = x % w
    v = y % w
    e = np.minimum(np.minimum(u, w - u), np.minimum(v, w - v))
    grout = e < 5
    bevel = np.clip(e / 14.0, 0, 1)
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=1.0)
    white = col('#F4EFE4')[None, None, :] * (0.93 + 0.07 * nz[..., None])
    dark = col('#1C1A22')[None, None, :] * (0.85 + 0.35 * nz[..., None])
    c = np.where(black[..., None], dark, white)
    # rozaduras (más claras en las negras, más oscuras en las blancas)
    scuff = np.clip((fine - 0.62) * 4.0, 0, 1) * 0.12
    c = np.where(black[..., None], c + scuff[..., None], c - scuff[..., None] * 0.6)
    c = np.where(grout[..., None], col('#8E8A86')[None, None, :] * (0.8 + 0.2 * fine[..., None]), c)
    c = c * (0.8 + 0.2 * bevel[..., None])
    h = bevel * 0.8 + fine * 0.05
    save(c, 'ajedrez')
    normals(h, 6.0, 'ajedrez')


# ------------------------------------------------------------------ encimera
def formica():
    """Fórmica turquesa de los 50: bumeranes de colores, destellos y motas doradas."""
    n = 1024
    img = Image.new('RGB', (n, n), (104, 214, 206))
    base = np.array(img).astype(float) / 255.0
    nz = noise(n, beta=2.6)
    base = base * (0.94 + 0.08 * nz[..., None])
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8))
    S = 2
    big = img.resize((n * S, n * S), Image.BILINEAR)
    d = ImageDraw.Draw(big)
    cols = [(255, 95, 110), (255, 210, 63), (40, 128, 140), (255, 255, 255), (255, 140, 60)]
    rng = np.random.default_rng(7)

    def wrap_draw(fn):
        for ox in (-n * S, 0, n * S):
            for oy in (-n * S, 0, n * S):
                fn(ox, oy)

    # bumeranes: dos óvalos alargados unidos en V
    for i in range(70):
        cx, cy = rng.uniform(0, n * S, 2)
        a = rng.uniform(0, math.tau)
        L = rng.uniform(60, 110) * S
        c = cols[i % len(cols)]

        def boom(ox, oy, cx=cx, cy=cy, a=a, L=L, c=c):
            for s in (-1, 1):
                b = a + s * 0.55
                pts = []
                for k in range(16):
                    t = k / 15.0
                    r = L * t
                    wdt = (1 - abs(t - 0.5) * 2) * 9 * S + 4 * S
                    px = cx + ox + math.cos(b) * r
                    py = cy + oy + math.sin(b) * r
                    pts.append((px - math.sin(b) * wdt * 0.5, py + math.cos(b) * wdt * 0.5))
                for k in range(15, -1, -1):
                    t = k / 15.0
                    r = L * t
                    wdt = (1 - abs(t - 0.5) * 2) * 9 * S + 4 * S
                    px = cx + ox + math.cos(b) * r
                    py = cy + oy + math.sin(b) * r
                    pts.append((px + math.sin(b) * wdt * 0.5, py - math.cos(b) * wdt * 0.5))
                d.polygon(pts, fill=c)
        wrap_draw(boom)
    # destellos de cuatro puntas y motas
    for i in range(120):
        cx, cy = rng.uniform(0, n * S, 2)
        r = rng.uniform(8, 18) * S
        c = (255, 255, 255) if i % 3 else (255, 210, 63)

        def star(ox, oy, cx=cx, cy=cy, r=r, c=c):
            x0, y0 = cx + ox, cy + oy
            d.polygon([(x0, y0 - r), (x0 + r * 0.18, y0 - r * 0.18), (x0 + r, y0), (x0 + r * 0.18, y0 + r * 0.18),
                       (x0, y0 + r), (x0 - r * 0.18, y0 + r * 0.18), (x0 - r, y0), (x0 - r * 0.18, y0 - r * 0.18)], fill=c)
        wrap_draw(star)
    for i in range(900):
        cx, cy = rng.uniform(0, n * S, 2)
        r = rng.uniform(1.5, 3.5) * S
        c = [(255, 255, 255), (50, 140, 150), (255, 210, 63)][i % 3]
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=c)
    img = big.resize((n, n), Image.LANCZOS)
    c = np.array(img).astype(float) / 255.0
    save(c, 'formica')
    normals(nz * 0.2, 2.0, 'formica')


# ------------------------------------------------------------------ escay acolchado
def vinyl():
    """Escay rojo acolchado en rombos (capitoné), con botones y brillo en las lomas."""
    n = 1024
    x, y = grid(n)
    p = 256.0
    u = (x + y) / p
    v = (x - y) / p
    fu = u - np.floor(u) - 0.5
    fv = v - np.floor(v) - 0.5
    dmax = np.maximum(np.abs(fu), np.abs(fv))
    puff = np.cos(np.clip(dmax * 2.0, 0, 1) * math.pi * 0.5) ** 0.7
    # botones en los cruces
    bu = u - np.round(u)
    bv = v - np.round(v)
    bd = np.sqrt(bu * bu + bv * bv) * p
    button = bd < 11
    nz = noise(n, beta=1.6)
    red = col('#D81E33')
    c = red[None, None, :] * (0.45 + 0.62 * puff[..., None]) * (0.95 + 0.08 * nz[..., None])
    c = np.where(button[..., None], col('#8E0F1E')[None, None, :] * (0.7 + 0.4 * (1 - bd / 11))[..., None], c)
    h = puff * 0.9 + nz * 0.04 - button * 0.3
    save(c, 'vinilo')
    normals(h, 10.0, 'vinilo')


def tiles():
    """Azulejitos rojos y blancos del zócalo (8 x 8 por textura) con junta blanca."""
    n = 512
    x, y = grid(n)
    w = n / 8
    cx = np.floor(x / w).astype(int)
    cy = np.floor(y / w).astype(int)
    red = (cx + cy) % 2 == 0
    u = x % w
    v = y % w
    e = np.minimum(np.minimum(u, w - u), np.minimum(v, w - v))
    nz = noise(n, beta=2.0)
    c = np.where(red[..., None], col('#E0263A')[None, None, :], col('#FBF6EC')[None, None, :])
    c = c * (0.94 + 0.08 * nz[..., None]) * (0.86 + 0.14 * np.clip(e / 6.0, 0, 1))[..., None]
    c = np.where((e < 2.5)[..., None], col('#E8E2D6')[None, None, :], c)
    save(c, 'azulejo')


def wall_paint():
    """Pintura de la pared: crema con algo de grano y manchitas."""
    n = 512
    nz = noise(n, beta=2.4)
    fine = noise(n, beta=0.8)
    c = col('#FFF3DA')[None, None, :] * (0.92 + 0.07 * nz[..., None] + 0.03 * fine[..., None])
    save(c, 'pintura_diner')


# ------------------------------------------------------------------ carteles pin-up
S2 = 3   # se dibuja al triple y se reduce (bordes suaves)


def _font(px):
    return ImageFont.truetype(FONT, int(px))


def _sunburst(d, w, h, cx, cy, c1, c2, n=24):
    R2 = max(w, h) * 2
    for k in range(n):
        a0 = k * math.tau / n
        a1 = (k + 0.5) * math.tau / n
        d.polygon([(cx, cy), (cx + math.cos(a0) * R2, cy + math.sin(a0) * R2), (cx + math.cos(a1) * R2, cy + math.sin(a1) * R2)],
                  fill=c2)


def _text(d, xy, txt, px, fill, outline=(30, 20, 40), sw=None, anchor='mm'):
    f = _font(px)
    d.text(xy, txt, font=f, fill=fill, anchor=anchor, stroke_width=sw if sw is not None else max(2, int(px * 0.08)), stroke_fill=outline)


def _girl(d, cx, cy, s, hair, outfit, wink=True, scarf=None, dots=False, look=0.0):
    """Busto de chica de cartel: pelo con rulos, cara, ojos con pestañas (uno guiñado), labios
    rojos, colorete, cuello y hombros con el vestido. cx, cy = centro de la cara; s = escala."""
    skin = (255, 214, 186)
    skin_d = (236, 170, 140)
    ink = (60, 30, 40)
    # pelo de detrás (melena con ondas)
    d.ellipse([cx - 1.25 * s, cy - 1.05 * s, cx + 1.25 * s, cy + 1.25 * s], fill=hair)
    for k in range(5):
        a = math.pi * (0.15 + 0.7 * k / 4)
        d.ellipse([cx + math.cos(a) * 1.05 * s - 0.42 * s, cy + 0.85 * s + math.sin(a) * 0.35 * s - 0.42 * s,
                   cx + math.cos(a) * 1.05 * s + 0.42 * s, cy + 0.85 * s + math.sin(a) * 0.35 * s + 0.42 * s], fill=hair)
    # cuello, hombros y vestido de tirantes al cuello (halter)
    d.rectangle([cx - 0.3 * s, cy + 0.6 * s, cx + 0.3 * s, cy + 1.4 * s], fill=skin_d)
    d.rounded_rectangle([cx - 1.35 * s, cy + 1.15 * s, cx + 1.35 * s, cy + 4.8 * s], radius=int(0.62 * s), fill=skin)
    top = cy + 2.05 * s
    d.polygon([(cx - 1.32 * s, top + 0.1 * s), (cx - 0.7 * s, top - 0.12 * s), (cx - 0.25 * s, top - 0.02 * s), (cx, top + 0.06 * s),
               (cx + 0.25 * s, top - 0.02 * s), (cx + 0.7 * s, top - 0.12 * s), (cx + 1.32 * s, top + 0.1 * s),
               (cx + 1.35 * s, cy + 4.8 * s), (cx - 1.35 * s, cy + 4.8 * s)], fill=outfit)
    for sd in (-1, 1):
        d.polygon([(cx + sd * 0.22 * s, cy + 1.0 * s), (cx + sd * 0.42 * s, cy + 1.05 * s), (cx + sd * 0.75 * s, top - 0.08 * s),
                   (cx + sd * 0.35 * s, top)], fill=outfit)
    if dots:
        for i in range(-3, 4):
            for j in range(0, 6):
                px = cx + i * 0.42 * s + (j % 2) * 0.21 * s
                py = top + 0.3 * s + j * 0.42 * s
                if abs(px - cx) < 1.2 * s:
                    d.ellipse([px - 0.08 * s, py - 0.08 * s, px + 0.08 * s, py + 0.08 * s], fill=(255, 255, 255))
    # cara
    d.ellipse([cx - 0.78 * s, cy - 0.95 * s, cx + 0.78 * s, cy + 0.85 * s], fill=skin)
    d.ellipse([cx - 0.62 * s, cy + 0.2 * s, cx - 0.32 * s, cy + 0.45 * s], fill=(255, 160, 160))
    d.ellipse([cx + 0.32 * s, cy + 0.2 * s, cx + 0.62 * s, cy + 0.45 * s], fill=(255, 160, 160))
    # ojos
    ex = 0.33 * s
    ey = cy - 0.08 * s
    for side in (-1, 1):
        x0 = cx + side * ex + look * s
        if wink and side == 1:
            d.arc([x0 - 0.2 * s, ey - 0.12 * s, x0 + 0.2 * s, ey + 0.12 * s], 200, 340, fill=ink, width=int(0.06 * s))
            for k in range(3):
                a = math.radians(210 + k * 30)
                d.line([(x0 + math.cos(a) * 0.2 * s, ey + math.sin(a) * 0.12 * s),
                        (x0 + math.cos(a) * 0.32 * s, ey + math.sin(a) * 0.22 * s)], fill=ink, width=int(0.04 * s))
        else:
            d.ellipse([x0 - 0.19 * s, ey - 0.13 * s, x0 + 0.19 * s, ey + 0.15 * s], fill=(255, 255, 255))
            d.ellipse([x0 - 0.1 * s, ey - 0.1 * s, x0 + 0.1 * s, ey + 0.12 * s], fill=(60, 120, 200))
            d.ellipse([x0 - 0.05 * s, ey - 0.05 * s, x0 + 0.05 * s, ey + 0.06 * s], fill=ink)
            d.ellipse([x0 - 0.06 * s, ey - 0.08 * s, x0 - 0.01 * s, ey - 0.03 * s], fill=(255, 255, 255))
            d.arc([x0 - 0.21 * s, ey - 0.16 * s, x0 + 0.21 * s, ey + 0.16 * s], 190, 350, fill=ink, width=int(0.06 * s))
            for k in range(3):
                a = math.radians(205 + k * 25 if side == -1 else 285 + k * 25)
                d.line([(x0 + math.cos(a) * 0.2 * s, ey + math.sin(a) * 0.15 * s),
                        (x0 + math.cos(a) * 0.32 * s, ey + math.sin(a) * 0.26 * s)], fill=ink, width=int(0.04 * s))
        # ceja
        d.arc([x0 - 0.24 * s, ey - 0.42 * s, x0 + 0.24 * s, ey - 0.12 * s], 200, 330, fill=(110, 60, 50), width=int(0.05 * s))
    # nariz y boca
    d.arc([cx - 0.08 * s + look * s, cy + 0.08 * s, cx + 0.08 * s + look * s, cy + 0.25 * s], 0, 140, fill=skin_d, width=int(0.04 * s))
    mx = cx + look * s * 0.6
    my = cy + 0.48 * s
    d.chord([mx - 0.26 * s, my - 0.12 * s, mx + 0.26 * s, my + 0.18 * s], 0, 180, fill=(214, 22, 50))
    d.polygon([(mx - 0.26 * s, my + 0.02 * s), (mx - 0.1 * s, my - 0.1 * s), (mx, my - 0.03 * s), (mx + 0.1 * s, my - 0.1 * s),
               (mx + 0.26 * s, my + 0.02 * s)], fill=(214, 22, 50))
    d.line([(mx - 0.2 * s, my + 0.02 * s), (mx + 0.2 * s, my + 0.02 * s)], fill=(140, 10, 30), width=int(0.025 * s))
    # lunar
    d.ellipse([cx + 0.42 * s, cy + 0.42 * s, cx + 0.48 * s, cy + 0.48 * s], fill=ink)
    # flequillo con rulos (victory rolls) encima
    d.ellipse([cx - 0.95 * s, cy - 1.35 * s, cx - 0.05 * s, cy - 0.45 * s], fill=hair)
    d.ellipse([cx + 0.05 * s, cy - 1.35 * s, cx + 0.95 * s, cy - 0.45 * s], fill=hair)
    hl = tuple(min(255, int(c * 1.35 + 20)) for c in hair)
    d.arc([cx - 0.82 * s, cy - 1.22 * s, cx - 0.18 * s, cy - 0.58 * s], 200, 320, fill=hl, width=int(0.06 * s))
    d.arc([cx + 0.18 * s, cy - 1.22 * s, cx + 0.82 * s, cy - 0.58 * s], 200, 320, fill=hl, width=int(0.06 * s))
    d.ellipse([cx - 0.95 * s, cy - 0.75 * s, cx - 0.62 * s, cy + 0.05 * s], fill=hair)
    d.ellipse([cx + 0.62 * s, cy - 0.75 * s, cx + 0.95 * s, cy + 0.05 * s], fill=hair)
    if scarf:
        # pañuelo anudado con lunares, lazo arriba
        d.chord([cx - 1.0 * s, cy - 1.55 * s, cx + 1.0 * s, cy - 0.55 * s], 180, 360, fill=scarf)
        d.polygon([(cx + 0.55 * s, cy - 1.45 * s), (cx + 1.05 * s, cy - 1.9 * s), (cx + 0.95 * s, cy - 1.3 * s)], fill=scarf)
        d.polygon([(cx + 0.55 * s, cy - 1.45 * s), (cx + 1.25 * s, cy - 1.45 * s), (cx + 0.9 * s, cy - 1.15 * s)], fill=scarf)
        for i in range(-3, 4):
            px = cx + i * 0.26 * s
            py = cy - 1.2 * s + abs(i) * 0.05 * s
            d.ellipse([px - 0.06 * s, py - 0.06 * s, px + 0.06 * s, py + 0.06 * s], fill=(255, 255, 255))


def _arm(d, x0, y0, x1, y1, s, skin=(255, 214, 186)):
    """Brazo doblado: del hombro (x0, y0) baja al codo, por fuera, y sube a la mano (x1, y1)."""
    sd = 1 if x1 > x0 else -1
    ex, ey = x0 + sd * 0.55 * s, y0 + 1.35 * s
    sh = (230, 190, 165)
    d.line([(x0, y0), (ex, ey)], fill=sh, width=int(0.4 * s))
    d.ellipse([ex - 0.2 * s, ey - 0.2 * s, ex + 0.2 * s, ey + 0.2 * s], fill=sh)
    d.line([(ex, ey), (x1, y1)], fill=skin, width=int(0.36 * s))
    d.ellipse([x1 - 0.24 * s, y1 - 0.24 * s, x1 + 0.24 * s, y1 + 0.24 * s], fill=skin)


def _shake(d, x, y, s, flavour=(255, 150, 190)):
    """Batido en copa alta: cristal, batido, nata, guinda y pajita a rayas."""
    d.polygon([(x - 0.45 * s, y - 1.2 * s), (x + 0.45 * s, y - 1.2 * s), (x + 0.22 * s, y + 0.3 * s), (x - 0.22 * s, y + 0.3 * s)], fill=(220, 240, 255))
    d.polygon([(x - 0.4 * s, y - 1.1 * s), (x + 0.4 * s, y - 1.1 * s), (x + 0.2 * s, y + 0.22 * s), (x - 0.2 * s, y + 0.22 * s)], fill=flavour)
    d.rectangle([x - 0.06 * s, y + 0.3 * s, x + 0.06 * s, y + 0.7 * s], fill=(220, 240, 255))
    d.ellipse([x - 0.35 * s, y + 0.62 * s, x + 0.35 * s, y + 0.8 * s], fill=(220, 240, 255))
    for k, (dx, dy, r) in enumerate([(-0.25, -1.25, 0.24), (0.22, -1.27, 0.24), (0, -1.45, 0.26), (0, -1.65, 0.18)]):
        d.ellipse([x + (dx - r) * s, y + (dy - r) * s, x + (dx + r) * s, y + (dy + r) * s], fill=(255, 252, 245))
    d.ellipse([x - 0.12 * s, y - 2.0 * s, x + 0.12 * s, y - 1.76 * s], fill=(220, 20, 40))
    d.line([(x, y - 1.95 * s), (x + 0.12 * s, y - 2.2 * s)], fill=(60, 120, 40), width=int(0.04 * s))
    # pajita
    for k in range(6):
        t0 = k / 6.0
        t1 = (k + 1) / 6.0
        a = (x + 0.15 * s + t0 * 0.5 * s, y - 1.3 * s - t0 * 1.1 * s)
        b = (x + 0.15 * s + t1 * 0.5 * s, y - 1.3 * s - t1 * 1.1 * s)
        d.line([a, b], fill=(230, 30, 50) if k % 2 == 0 else (255, 255, 255), width=int(0.12 * s))


def _burger(d, x, y, s):
    d.chord([x - 0.8 * s, y - 0.75 * s, x + 0.8 * s, y + 0.25 * s], 180, 360, fill=(232, 150, 60))
    for k in range(7):
        px = x + (k - 3) * 0.2 * s
        py = y - 0.45 * s + abs(k - 3) * 0.06 * s
        d.ellipse([px - 0.05 * s, py - 0.03 * s, px + 0.05 * s, py + 0.03 * s], fill=(255, 245, 220))
    for k in range(9):
        px = x - 0.8 * s + k * 0.2 * s
        d.ellipse([px - 0.13 * s, y - 0.28 * s, px + 0.13 * s, y - 0.05 * s], fill=(100, 190, 60))
    d.polygon([(x - 0.8 * s, y - 0.12 * s), (x + 0.8 * s, y - 0.12 * s), (x + 0.5 * s, y + 0.1 * s), (x, y + 0.02 * s), (x - 0.5 * s, y + 0.1 * s)], fill=(255, 200, 40))
    d.rounded_rectangle([x - 0.8 * s, y - 0.05 * s, x + 0.8 * s, y + 0.2 * s], radius=int(0.1 * s), fill=(110, 55, 30))
    d.rounded_rectangle([x - 0.75 * s, y + 0.18 * s, x + 0.75 * s, y + 0.42 * s], radius=int(0.12 * s), fill=(232, 150, 60))


def _fries(d, x, y, s):
    for k in range(9):
        px = x - 0.38 * s + k * 0.095 * s
        d.rectangle([px - 0.04 * s, y - 1.3 * s + (k % 3) * 0.12 * s, px + 0.04 * s, y - 0.2 * s], fill=(255, 214, 70))
    d.polygon([(x - 0.5 * s, y - 0.55 * s), (x + 0.5 * s, y - 0.55 * s), (x + 0.38 * s, y + 0.4 * s), (x - 0.38 * s, y + 0.4 * s)], fill=(230, 30, 50))
    for k in range(3):
        px = x - 0.24 * s + k * 0.24 * s
        d.polygon([(px - 0.06 * s, y - 0.55 * s), (px + 0.06 * s, y - 0.55 * s), (px + 0.05 * s, y + 0.4 * s), (px - 0.05 * s, y + 0.4 * s)], fill=(255, 255, 255))


def _soda(d, x, y, s):
    d.polygon([(x - 0.38 * s, y - 1.1 * s), (x + 0.38 * s, y - 1.1 * s), (x + 0.28 * s, y + 0.4 * s), (x - 0.28 * s, y + 0.4 * s)], fill=(255, 255, 255))
    d.polygon([(x - 0.36 * s, y - 0.75 * s), (x + 0.36 * s, y - 0.75 * s), (x + 0.33 * s, y - 0.25 * s), (x - 0.33 * s, y - 0.25 * s)], fill=(230, 30, 50))
    d.ellipse([x - 0.4 * s, y - 1.2 * s, x + 0.4 * s, y - 1.0 * s], fill=(230, 230, 236))
    d.line([(x + 0.05 * s, y - 1.1 * s), (x + 0.25 * s, y - 1.8 * s)], fill=(40, 160, 220), width=int(0.08 * s))


def _scratches(d, x, y, s):
    """Zarpazo de peluche zombi: tres rasgones que dejan ver el papel de detrás."""
    for k in range(3):
        x0 = x + k * 0.28 * s
        pts = [(x0, y), (x0 + 0.3 * s, y + 0.6 * s), (x0 + 0.55 * s, y + 1.7 * s), (x0 + 0.66 * s, y + 1.62 * s),
               (x0 + 0.5 * s, y + 0.7 * s), (x0 + 0.16 * s, y - 0.06 * s)]
        d.polygon([(px + 0.06 * s, py + 0.03 * s) for px, py in pts], fill=(250, 240, 220))
        d.polygon(pts, fill=(70, 20, 30))


def posters():
    W, H = 512 * S2, 768 * S2
    atlas = Image.new('RGB', (W * 4, H))
    specs = [
        # fondo, rayos, pelo, vestido, pañuelo, lunares, rótulo, color del rótulo, producto, guiño, zarpazo
        ((255, 214, 90), (255, 190, 60), (150, 60, 40), (230, 30, 50), (230, 30, 50), True, 'SHAKES!', (255, 255, 255), 'shake', True, False),
        ((110, 210, 210), (90, 190, 196), (240, 190, 90), (40, 120, 200), None, False, 'BURGERS', (255, 214, 60), 'burger', True, True),
        ((255, 150, 170), (255, 130, 156), (40, 30, 40), (255, 255, 255), (60, 140, 220), True, 'FRIES', (255, 240, 120), 'fries', False, False),
        ((160, 220, 140), (140, 206, 120), (200, 70, 40), (255, 200, 40), None, False, 'SODA POP', (230, 30, 50), 'soda', True, True),
    ]
    for i, sp in enumerate(specs):
        bg, ray, hair, outfit, scarf, dots, label, lcol, prod, wink, scratch = sp
        im = Image.new('RGB', (W, H), bg)
        d = ImageDraw.Draw(im)
        _sunburst(d, W, H, W * 0.5, H * 0.38, bg, ray)
        s = W * 0.17
        cx, cy = W * (0.42 if prod != 'fries' else 0.56), H * 0.36
        _girl(d, cx, cy, s, hair, outfit, wink=wink, scarf=scarf, dots=dots, look=0.05 if i % 2 else -0.05)
        # brazo con el producto
        if prod == 'shake':
            _arm(d, cx + 1.1 * s, cy + 1.55 * s, cx + 1.95 * s, cy + 1.35 * s, s)
            _shake(d, cx + 2.05 * s, cy + 0.9 * s, s * 1.05)
        elif prod == 'burger':
            _arm(d, cx + 1.1 * s, cy + 1.55 * s, cx + 1.9 * s, cy + 1.75 * s, s)
            _burger(d, cx + 1.95 * s, cy + 1.25 * s, s * 0.95)
        elif prod == 'fries':
            _arm(d, cx - 1.1 * s, cy + 1.55 * s, cx - 1.95 * s, cy + 1.7 * s, s)
            _fries(d, cx - 1.95 * s, cy + 1.35 * s, s)
        else:
            _arm(d, cx + 1.1 * s, cy + 1.55 * s, cx + 1.95 * s, cy + 1.6 * s, s)
            _soda(d, cx + 2.0 * s, cy + 1.2 * s, s)
        # cinta del rótulo
        by = H * 0.83
        d.polygon([(W * 0.02, by - H * 0.07), (W * 0.98, by - H * 0.07), (W * 0.93, by), (W * 0.98, by + H * 0.07), (W * 0.02, by + H * 0.07), (W * 0.07, by)],
                  fill=(30, 40, 70))
        _text(d, (W * 0.5, by), label, H * 0.1, lcol, outline=(20, 20, 30))
        _text(d, (W * 0.5, H * 0.06), '¡RIQUÍSIMO!' if i % 2 == 0 else 'DESDE 1960', H * 0.045, (255, 255, 255), outline=(30, 40, 70))
        if scratch:
            _scratches(d, W * 0.08, H * 0.12, s)
        # papel viejo: borde blanco y algo de amarilleo y manchas
        a = np.array(im).astype(float) / 255.0
        h, w = a.shape[:2]
        yy, xx = np.mgrid[0:h, 0:w]
        e = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) / (w * 0.5)
        age = np.clip(1.0 - e * 4.0, 0, 1) * 0.25
        a = a * (1 - age[..., None]) + np.array([0.75, 0.6, 0.35]) * age[..., None]
        border = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) < 14 * S2
        a = np.where(border[..., None], np.array([0.98, 0.95, 0.88]), a)
        im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
        atlas.paste(im, (i * W, 0))
    atlas = atlas.resize((512 * 4, 768), Image.LANCZOS)
    small = np.array(atlas).astype(float) / 255.0
    nz = noise(768, 2048, beta=1.8)
    small = small * (0.93 + 0.08 * nz[..., None])
    save(small, 'carteles')


# ------------------------------------------------------------------ neones
def neons():
    """Letreros de neón con transparencia: tubo blanco por dentro, color por fuera y halo."""
    cw, ch = 1024, 320
    specs = [('BURGERS', (255, 60, 90)), ('SHAKES', (60, 230, 255)), ('OPEN', (255, 220, 60)), ('EAT', (120, 255, 110))]
    atlas = Image.new('RGBA', (cw * 2, ch * 2), (0, 0, 0, 0))
    for i, (txt, c) in enumerate(specs):
        px = 210 if len(txt) > 4 else 240
        # contorno del tubo: texto hueco, se dibuja el borde y se difumina
        base = Image.new('L', (cw, ch), 0)
        d = ImageDraw.Draw(base)
        f = _font(px)
        d.text((cw / 2, ch / 2), txt, font=f, fill=255, anchor='mm')
        # marco de tubo alrededor
        d2 = Image.new('L', (cw, ch), 0)
        dd = ImageDraw.Draw(d2)
        dd.rounded_rectangle([24, 24, cw - 24, ch - 24], radius=60, outline=255, width=10)
        edges = base.filter(ImageFilter.FIND_EDGES).filter(ImageFilter.MaxFilter(9))
        tube = Image.fromarray(np.maximum(np.array(edges), np.array(d2)))
        halo = tube.filter(ImageFilter.GaussianBlur(18))
        core = tube.filter(ImageFilter.GaussianBlur(1.5))
        t = np.array(core).astype(float) / 255.0
        hl = np.array(halo).astype(float) / 255.0
        cc = np.array(c, float) / 255.0
        rgb = cc[None, None, :] * np.clip(t * 1.2 + hl * 1.5, 0, 1)[..., None]
        rgb = rgb + np.clip(t - 0.55, 0, 1)[..., None] * 1.6   # centro casi blanco
        alpha = np.clip(t * 1.3 + hl * 1.4, 0, 1)
        out = np.dstack([np.clip(rgb, 0, 1), alpha])
        im = Image.fromarray((out * 255).astype(np.uint8), 'RGBA')
        atlas.paste(im, ((i % 2) * cw, (i // 2) * ch))
    atlas.save(os.path.join(OUT, 'neones.png'), optimize=True)


if __name__ == '__main__':
    import sys
    only = sys.argv[1].split(',') if len(sys.argv) > 1 else None
    funcs = {'ajedrez': checker, 'formica': formica, 'vinilo': vinyl, 'azulejo': tiles, 'pintura_diner': wall_paint,
             'carteles': posters, 'neones': neons}
    for k, fn in funcs.items():
        if only is None or k in only:
            fn()
    print('hecho')
