"""Texturas de los rincones 10 a 13 (6 dic 2026; Pablo: «Más escenarios: Hospital (botiquines,
vendas, jeringas), Librería (grandes libros, si pueden ser conocidos de aventura), Cine (grandes
rollos de película, cámaras, carteles de pelis de dibujos conocidas), Despacho (ordenador,
papeles e informes)»).
Mismo método que tools/gen_hamburgueseria.py (ruido periódico, sin costuras, normales OpenGL).
    python3 tools/gen_rincones5.py [nombre,nombre...]
Crea en assets/tex/:
  hospital:  gasa(+_n) linoleo(+_n) colchon(+_n) alicatado carteles_hosp monitor
  librería:  lomos(+_n) cantos(+_n) estante_libros portadas
  cine:      pelicula(+_n) moqueta_cine(+_n) terciopelo(+_n) carteles_cine pantalla_cine
  despacho:  teclado(+_n) folios(+_n) escritorio(+_n) corcho(+_n) informes pantallas
Los libros de la librería son clásicos de aventuras de dominio público (Verne, Stevenson, Defoe,
Melville, Dumas, Twain) con portadas dibujadas aquí; las películas de dibujos del cine son
inventadas (títulos y personajes propios). Nada copiado de portadas ni carteles reales.
"""
import os
import math
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
import gen_hamburgueseria as H   # noqa: E402  (ruido, guardado, normales, letra)

noise, save, normals, col, grid = H.noise, H.save, H.normals, H.col, H.grid
OUT = H.OUT
S2 = 3


def _font(px):
    return H._font(px)


def _text(d, xy, txt, px, fill, outline=(30, 20, 40), sw=None, anchor='mm'):
    H._text(d, xy, txt, px, fill, outline, sw, anchor)


def _fit_text(d, xy, txt, max_w, px, fill, outline=(30, 20, 40)):
    """Texto centrado que se encoge hasta caber en max_w (en varias líneas si lleva \n)."""
    lines = txt.split('\n')
    while px > 8:
        f = _font(px)
        w = max(d.textlength(t, font=f) for t in lines)
        if w <= max_w:
            break
        px *= 0.92
    lh = px * 1.05
    y0 = xy[1] - lh * (len(lines) - 1) * 0.5
    for k, t in enumerate(lines):
        _text(d, (xy[0], y0 + k * lh), t, px, fill, outline)


def _rgb(a):
    return tuple(int(v * 255) for v in a)


def _aged(im, amount=0.2, border=None, bcol=(0.98, 0.95, 0.88)):
    a = np.array(im).astype(float) / 255.0
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    e = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) / (w * 0.5)
    age = np.clip(1.0 - e * 4.0, 0, 1) * amount
    a = a * (1 - age[..., None]) + np.array([0.75, 0.6, 0.35]) * age[..., None]
    if border:
        b = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) < border
        a = np.where(b[..., None], np.array(bcol), a)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


# ================================================================== HOSPITAL

def gasa():
    """Venda de gasa: trama de hilos blancos cruzados con huecos, orillo a los lados (la pista
    mide 8 m y la textura la cubre de lado a lado), alguna mancha de yodo y una tirita."""
    n = 1024
    x, y = grid(n)
    p = 56.0
    wx = 0.5 + 0.5 * np.cos(x / p * math.tau)
    wy = 0.5 + 0.5 * np.cos(y / p * math.tau)
    thread = np.maximum(wx ** 3, wy ** 3)
    over = np.where((np.floor(x / p) + np.floor(y / p)) % 2 == 0, wx ** 3, wy ** 3)
    nz = noise(n, beta=2.4)
    fine = noise(n, beta=0.9)
    base = 0.95 + 0.05 * thread + 0.02 * over
    c = col('#FBFAF6')[None, None, :] * (base * (0.95 + 0.07 * nz))[..., None]
    c = c * (0.97 + 0.04 * fine)[..., None]
    # orillo: bandas más tupidas a 4 % de cada borde (la textura va de borde a borde de la pista)
    u = x / n
    sel = (np.abs(u - 0.04) < 0.018) | (np.abs(u - 0.96) < 0.018)
    c = np.where(sel[..., None], col('#EEF2F6')[None, None, :] * (0.9 + 0.1 * wy)[..., None], c)
    blue = (np.abs(u - 0.075) < 0.004) | (np.abs(u - 0.925) < 0.004)
    c = np.where(blue[..., None], col('#4A8FD8')[None, None, :], c)
    # manchas de yodo y de algo más oscuro (la venda ya se ha usado)
    rng = np.random.default_rng(3)
    for k in range(2):
        cx, cy = rng.uniform(0.15, 0.85) * n, rng.uniform(0, n)
        r = rng.uniform(30, 70)
        dd = np.sqrt(np.minimum((x - cx) % n, (cx - x) % n) ** 2 + np.minimum((y - cy) % n, (cy - y) % n) ** 2)
        m = np.clip(1 - dd / (r * (0.8 + 0.4 * nz)), 0, 1) ** 0.6
        tint = col('#C9792A') if k % 2 == 0 else col('#9A3A2A')
        c = c * (1 - m[..., None] * 0.25) + tint[None, None, :] * m[..., None] * 0.25
    h = thread * 0.25 + fine * 0.1
    save(c, 'gasa')
    normals(h, 1.5, 'gasa')


def linoleo():
    """Suelo de hospital: linóleo verde agua con motas y juntas de losetas grandes, brillo gastado."""
    n = 1024
    x, y = grid(n)
    w = n / 2
    u = x % w
    v = y % w
    e = np.minimum(np.minimum(u, w - u), np.minimum(v, w - v))
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=0.6)
    c = col('#7FC2B4')[None, None, :] * (0.92 + 0.1 * nz[..., None])
    speck = fine > 0.78
    c = np.where(speck[..., None], col('#E8F4EE')[None, None, :], c)
    speck2 = fine < 0.12
    c = np.where(speck2[..., None], col('#5E9488')[None, None, :], c)
    c = np.where((e < 3)[..., None], col('#6E9C92')[None, None, :], c)
    h = np.clip(e / 6, 0, 1) * 0.6 + fine * 0.05
    save(c, 'linoleo')
    normals(h, 4.0, 'linoleo')


def colchon():
    """Lateral del colchón de la camilla: plástico azul celeste acolchado en rombos con costuras."""
    n = 512
    x, y = grid(n)
    p = 128.0
    fu = (x / p) % 1.0 - 0.5
    fv = (y / p) % 1.0 - 0.5
    d = np.maximum(np.abs(fu), np.abs(fv))
    puff = np.cos(np.clip(d * 2, 0, 1) * math.pi * 0.5) ** 0.6
    seam = d > 0.47
    nz = noise(n, beta=2.0)
    c = col('#7FC4F2')[None, None, :] * (0.62 + 0.42 * puff[..., None]) * (0.96 + 0.06 * nz[..., None])
    c = np.where(seam[..., None], col('#3E7FB8')[None, None, :], c)
    h = puff * 0.8 - seam * 0.2
    save(c, 'colchon')
    normals(h, 8.0, 'colchon')


def alicatado():
    """Pared del hospital: azulejo blanco con una cenefa de azulejos verdes cada 8 filas."""
    n = 512
    x, y = grid(n)
    w = n / 8
    u = x % w
    v = y % w
    e = np.minimum(np.minimum(u, w - u), np.minimum(v, w - v))
    row = np.floor(y / w).astype(int)
    nz = noise(n, beta=2.0)
    c = np.where((row == 5)[..., None], col('#5FC2A8')[None, None, :], col('#F6FAF8')[None, None, :])
    c = c * (0.95 + 0.06 * nz[..., None]) * (0.88 + 0.12 * np.clip(e / 5.0, 0, 1))[..., None]
    c = np.where((e < 2.0)[..., None], col('#C9D6D2')[None, None, :], c)
    save(c, 'alicatado')


def _cross(d, cx, cy, s, c=(226, 36, 48)):
    d.rectangle([cx - s * 0.33, cy - s, cx + s * 0.33, cy + s], fill=c)
    d.rectangle([cx - s, cy - s * 0.33, cx + s, cy + s * 0.33], fill=c)


def carteles_hosp():
    """4 láminas de pared del hospital (atlas 4 x 1, 512 x 768): primeros auxilios, corazón con
    electro, radiografía de un osito (con su esqueleto de dibujos) y «silencio» con un osito."""
    W, Hh = 512 * S2, 768 * S2
    atlas = Image.new('RGB', (W * 4, Hh))
    for i in range(4):
        bg = [(250, 250, 246), (230, 246, 255), (24, 30, 40), (255, 244, 214)][i]
        im = Image.new('RGB', (W, Hh), bg)
        d = ImageDraw.Draw(im)
        if i == 0:
            d.rounded_rectangle([W * 0.12, Hh * 0.12, W * 0.88, Hh * 0.62], radius=W * 0.08, fill=(255, 255, 255), outline=(226, 36, 48), width=int(W * 0.03))
            _cross(d, W * 0.5, Hh * 0.37, W * 0.24)
            _fit_text(d, (W * 0.5, Hh * 0.74), 'PRIMEROS\nAUXILIOS', W * 0.86, Hh * 0.08, (226, 36, 48), outline=(255, 255, 255))
            _text(d, (W * 0.5, Hh * 0.92), 'BOTIQUÍN ▸', Hh * 0.05, (40, 60, 80), outline=(255, 255, 255))
        elif i == 1:
            cx, cy, s = W * 0.5, Hh * 0.36, W * 0.3
            d.ellipse([cx - s, cy - s * 0.9, cx, cy + s * 0.1], fill=(232, 40, 70))
            d.ellipse([cx, cy - s * 0.9, cx + s, cy + s * 0.1], fill=(232, 40, 70))
            d.polygon([(cx - s * 0.97, cy - s * 0.25), (cx + s * 0.97, cy - s * 0.25), (cx, cy + s * 1.1)], fill=(232, 40, 70))
            pts = []
            for k in range(60):
                t = k / 59.0
                xx = W * 0.06 + t * W * 0.88
                yy = Hh * 0.38
                ph = (t * 3.0) % 1.0
                if 0.42 < ph < 0.46:
                    yy -= Hh * 0.14
                elif 0.46 <= ph < 0.5:
                    yy += Hh * 0.08
                pts.append((xx, yy))
            d.line(pts, fill=(255, 255, 255), width=int(W * 0.03), joint='curve')
            _fit_text(d, (W * 0.5, Hh * 0.78), 'CUIDA TU\nCORAZÓN', W * 0.86, Hh * 0.08, (30, 110, 200), outline=(255, 255, 255))
        elif i == 2:
            # radiografía de un osito de peluche: cabeza, orejas, columna, costillas y huesos
            bone = (210, 236, 255)
            d.rectangle([W * 0.06, Hh * 0.05, W * 0.94, Hh * 0.95], outline=(80, 110, 130), width=int(W * 0.02))
            cx = W * 0.5
            glow = Image.new('L', (W, Hh), 0)
            g = ImageDraw.Draw(glow)
            g.ellipse([cx - W * 0.3, Hh * 0.08, cx + W * 0.3, Hh * 0.42], fill=90)
            g.ellipse([cx - W * 0.36, Hh * 0.38, cx + W * 0.36, Hh * 0.86], fill=70)
            for sx in (-1, 1):
                g.ellipse([cx + sx * W * 0.3 - W * 0.1, Hh * 0.05, cx + sx * W * 0.3 + W * 0.1, Hh * 0.17], fill=90)
            glow = glow.filter(ImageFilter.GaussianBlur(W * 0.03))
            im.paste(Image.new('RGB', (W, Hh), (120, 170, 210)), (0, 0), glow)
            d = ImageDraw.Draw(im)
            d.ellipse([cx - W * 0.2, Hh * 0.12, cx + W * 0.2, Hh * 0.36], outline=bone, width=int(W * 0.03))
            for sx in (-1, 1):
                d.ellipse([cx + sx * W * 0.09 - W * 0.05, Hh * 0.19, cx + sx * W * 0.09 + W * 0.05, Hh * 0.24], fill=(24, 30, 40), outline=bone, width=int(W * 0.015))
            for k in range(7):
                d.rectangle([cx - W * 0.03, Hh * (0.38 + k * 0.055), cx + W * 0.03, Hh * (0.38 + k * 0.055) + Hh * 0.035], fill=bone)
            for k in range(4):
                yy = Hh * (0.45 + k * 0.06)
                for sx in (-1, 1):
                    d.arc([cx - W * 0.28, yy - Hh * 0.03, cx + W * 0.28, yy + Hh * 0.06], 180 + (0 if sx < 0 else 90), 270 + (0 if sx < 0 else 90), fill=bone, width=int(W * 0.02))
            for sx in (-1, 1):
                d.line([(cx + sx * W * 0.08, Hh * 0.78), (cx + sx * W * 0.18, Hh * 0.92)], fill=bone, width=int(W * 0.04))
                d.line([(cx + sx * W * 0.2, Hh * 0.44), (cx + sx * W * 0.38, Hh * 0.6)], fill=bone, width=int(W * 0.035))
            # un muelle del relleno y un botón (es un peluche)
            d.arc([cx + W * 0.1, Hh * 0.6, cx + W * 0.2, Hh * 0.66], 0, 360, fill=(255, 220, 120), width=6)
            _text(d, (W * 0.5, Hh * 0.9), 'OSITO  -  RX', Hh * 0.04, (200, 230, 255), outline=(24, 30, 40))
        else:
            # «silencio»: osito con tirita y dedo en los labios
            cx, cy, s = W * 0.5, Hh * 0.4, W * 0.2
            brown = (170, 112, 70)
            for sx in (-1, 1):
                d.ellipse([cx + sx * s * 0.95 - s * 0.45, cy - s * 1.35, cx + sx * s * 0.95 + s * 0.45, cy - s * 0.45], fill=brown)
            d.ellipse([cx - s * 1.3, cy - s * 1.1, cx + s * 1.3, cy + s * 1.2], fill=brown)
            d.ellipse([cx - s * 0.55, cy + s * 0.05, cx + s * 0.55, cy + s * 0.8], fill=(236, 200, 160))
            for sx in (-1, 1):
                d.ellipse([cx + sx * s * 0.45 - s * 0.12, cy - s * 0.4, cx + sx * s * 0.45 + s * 0.12, cy - s * 0.12], fill=(30, 20, 30))
            d.ellipse([cx - s * 0.15, cy + s * 0.1, cx + s * 0.15, cy + s * 0.3], fill=(60, 30, 30))
            d.rounded_rectangle([cx - s * 0.06, cy + s * 0.35, cx + s * 0.06, cy + s * 1.0], radius=s * 0.05, fill=(140, 90, 56))
            d.rounded_rectangle([cx + s * 0.4, cy - s * 0.95, cx + s * 1.1, cy - s * 0.7], radius=s * 0.08, fill=(240, 200, 160))
            _fit_text(d, (W * 0.5, Hh * 0.82), '¡SILENCIO!', W * 0.86, Hh * 0.1, (60, 120, 200), outline=(255, 255, 255))
        im = _aged(im, 0.12, border=12 * S2)
        atlas.paste(im, (i * W, 0))
    atlas = atlas.resize((512 * 4, 768), Image.LANCZOS)
    save(np.array(atlas).astype(float) / 255.0, 'carteles_hosp')


def monitor():
    """Pantalla del monitor de constantes (512 x 256): electro verde, pulso, oxígeno y onda azul."""
    w, h = 512 * 2, 256 * 2
    im = Image.new('RGB', (w, h), (6, 16, 14))
    d = ImageDraw.Draw(im)
    for gx in range(0, w, 32):
        d.line([(gx, 0), (gx, h)], fill=(10, 34, 28), width=1)
    for gy in range(0, h, 32):
        d.line([(0, gy), (w, gy)], fill=(10, 34, 28), width=1)
    for row, (c, amp, kind) in enumerate([((60, 255, 120), 0.3, 'ecg'), ((80, 200, 255), 0.18, 'sine'), ((255, 230, 80), 0.14, 'saw')]):
        y0 = h * (0.2 + row * 0.3)
        pts = []
        for k in range(200):
            t = k / 199.0
            x = t * w * 0.72
            ph = (t * 4.0) % 1.0
            if kind == 'ecg':
                yy = -1.0 if 0.4 < ph < 0.44 else (0.5 if 0.44 <= ph < 0.48 else (-0.15 if 0.65 < ph < 0.75 else 0.0))
            elif kind == 'sine':
                yy = math.sin(t * math.tau * 5)
            else:
                yy = (ph * 2 - 1) * (1 if ph < 0.7 else -0.5)
            pts.append((x, y0 - yy * amp * h))
        d.line(pts, fill=c, width=5, joint='curve')
        _text(d, (w * 0.86, y0), ['72', '98%', '18'][row], h * 0.16, c, outline=(6, 16, 14), sw=1)
    im = im.filter(ImageFilter.GaussianBlur(0.6))
    glow = im.filter(ImageFilter.GaussianBlur(8))
    a = np.clip(np.array(im).astype(float) + np.array(glow).astype(float) * 0.8, 0, 255) / 255.0
    save(np.array(Image.fromarray((a * 255).astype(np.uint8)).resize((512, 256), Image.LANCZOS)).astype(float) / 255.0, 'monitor')


# ================================================================== LIBRERÍA

BOOK_COLS = ['#8E1E2A', '#1F3D6E', '#2E5E34', '#6E3A1E', '#3A2A5E', '#B0702A', '#1E5E5E', '#5E1E4A', '#2A2A30', '#A8322E']


def lomos():
    """Pista de la librería: lomos de libros gordos tumbados de lado a lado de la pista (la
    textura cubre los 8 m de ancho y se repite a lo largo): piel de colores, nervios dorados,
    tejuelo y desgaste en los cantos. 1024 x 1024 = 8 m x 8 m."""
    n = 1024
    x, y = grid(n)
    rng = np.random.default_rng(11)
    widths = []
    tot = 0
    while tot < n:
        w = int(rng.integers(90, 170))
        widths.append(w)
        tot += w
    widths[-1] -= tot - n
    c = np.zeros((n, n, 3))
    h = np.zeros((n, n))
    nz = noise(n, beta=2.0)
    fine = noise(n, beta=0.7)
    y0 = 0
    u = x / n
    for k, w in enumerate(widths):
        band = (y >= y0) & (y < y0 + w)
        t = (y - y0) / max(w, 1)
        round_ = np.sin(np.clip(t, 0, 1) * math.pi) ** 0.5
        base = col(BOOK_COLS[int(rng.integers(0, len(BOOK_COLS)))])
        leather = base[None, None, :] * (0.55 + 0.5 * round_[..., None]) * (0.9 + 0.15 * nz[..., None]) * (0.96 + 0.06 * fine[..., None])
        gold = col('#E8B94A')
        # nervios dorados cerca de cada punta y en el centro, tejuelo (etiqueta) en el medio
        ribs = np.zeros_like(u, dtype=bool)
        for rp in (0.1, 0.14, 0.86, 0.9, 0.3, 0.7):
            ribs |= np.abs(u - rp) < 0.007
        label = (np.abs(u - 0.5) < 0.12) & (t > 0.22) & (t < 0.78)
        frame = label & ((np.abs(np.abs(u - 0.5) - 0.11) < 0.006) | (np.abs(t - 0.26) < 0.025) | (np.abs(t - 0.74) < 0.025))
        lines = label & (np.abs(t - 0.5) < 0.05) & ((np.floor(u * 220) % 3) != 0)
        cc = np.where(ribs[..., None], gold[None, None, :] * (0.7 + 0.4 * round_[..., None]), leather)
        lab_c = col('#2A1A12') if k % 2 else col('#EADCB8')
        cc = np.where(label[..., None], lab_c[None, None, :] * (0.85 + 0.15 * round_[..., None]), cc)
        cc = np.where((frame | lines)[..., None], gold[None, None, :], cc)
        # cantos gastados
        wear = np.clip((1 - round_) * 2.2 - 0.3 + (fine - 0.5) * 0.8, 0, 1) * 0.35
        cc = cc * (1 - wear[..., None]) + col('#C9A87A')[None, None, :] * wear[..., None]
        c = np.where(band[..., None], cc, c)
        h = np.where(band, round_ * 0.9 + ribs * 0.25 + label * 0.05, h)
        y0 += w
    save(c, 'lomos')
    normals(h, 14.0, 'lomos')


def cantos():
    """Cantos de las hojas (el lateral de la pila de libros bajo la pista): rayitas crema finas,
    con bandas oscuras de las tapas cada pocos centímetros."""
    n = 512
    x, y = grid(n)
    nz = noise(n, beta=1.2)
    stripes = 0.5 + 0.5 * np.sin(y * math.tau / 3.0 + nz * 6)
    c = col('#F2E6C8')[None, None, :] * (0.82 + 0.16 * stripes[..., None])
    period = 128
    v = y % period
    cover = (v < 10) | (v > period - 10)
    cc = col('#7A2E22')[None, None, :] * (0.8 + 0.3 * nz[..., None])
    c = np.where(cover[..., None], cc, c)
    gilt = (np.abs(v - 10) < 2) | (np.abs(v - (period - 10)) < 2)
    c = np.where(gilt[..., None], col('#D8A840')[None, None, :], c)
    h = stripes * 0.2 + cover * 0.6
    save(c, 'cantos')
    normals(h, 5.0, 'cantos')


def estante_libros():
    """Pared de estanterías llenas (1024 x 1024 = 4 baldas): madera oscura y lomos de alturas y
    colores distintos, algún libro inclinado y huecos."""
    n = 1024
    im = Image.new('RGB', (n, n), (58, 34, 20))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(5)
    shelf_h = n // 4
    for s in range(4):
        top = s * shelf_h
        d.rectangle([0, top + shelf_h - 26, n, top + shelf_h], fill=(110, 66, 36))
        d.rectangle([0, top + shelf_h - 26, n, top + shelf_h - 20], fill=(150, 96, 56))
        x = 0
        while x < n:
            w = int(rng.integers(18, 44))
            if rng.random() < 0.05:
                x += w
                continue
            hgt = int(rng.integers(int(shelf_h * 0.55), int(shelf_h * 0.86)))
            c = col(BOOK_COLS[int(rng.integers(0, len(BOOK_COLS)))]) * rng.uniform(0.8, 1.15)
            cc = _rgb(np.clip(c, 0, 1))
            y1 = top + shelf_h - 26
            x1 = min(x + w, n)
            if x1 - x < 12:
                break
            d.rectangle([x, y1 - hgt, x1 - 2, y1], fill=cc)
            d.rectangle([x, y1 - hgt, x + 3, y1], fill=_rgb(np.clip(c * 1.3, 0, 1)))
            for b in (0.12, 0.85):
                d.rectangle([x + 2, y1 - hgt * b - 3, x1 - 4, y1 - hgt * b + 3], fill=(226, 180, 76))
            if rng.random() < 0.5:
                d.rectangle([x + 4, y1 - hgt * 0.6, x1 - 6, y1 - hgt * 0.42], fill=(236, 222, 186))
            x += w
    a = np.array(im).astype(float) / 255.0
    nz = noise(n, beta=1.6)
    a = a * (0.9 + 0.14 * nz[..., None])
    save(a, 'estante_libros')


BOOKS = [
    # título, autor, fondo, color del título, dibujo
    ('LA ISLA\nDEL TESORO', 'R. L. STEVENSON', (30, 70, 110), (255, 214, 90), 'cofre'),
    ('VIAJE AL\nCENTRO DE\nLA TIERRA', 'JULIO VERNE', (110, 36, 24), (255, 190, 80), 'volcan'),
    ('VEINTE MIL\nLEGUAS DE VIAJE\nSUBMARINO', 'JULIO VERNE', (16, 60, 80), (120, 230, 230), 'submarino'),
    ('LA VUELTA\nAL MUNDO EN\n80 DÍAS', 'JULIO VERNE', (110, 76, 30), (255, 236, 170), 'globo'),
    ('ROBINSON\nCRUSOE', 'DANIEL DEFOE', (36, 90, 50), (255, 226, 120), 'isla'),
    ('MOBY DICK', 'HERMAN MELVILLE', (20, 40, 70), (230, 240, 255), 'ballena'),
    ('LOS TRES\nMOSQUETEROS', 'ALEJANDRO DUMAS', (90, 20, 40), (255, 210, 90), 'espadas'),
    ('LAS AVENTURAS\nDE TOM\nSAWYER', 'MARK TWAIN', (70, 50, 30), (250, 230, 180), 'balsa'),
]


def _icon(d, kind, cx, cy, s):
    gold = (232, 185, 74)
    if kind == 'cofre':
        d.rounded_rectangle([cx - s, cy - s * 0.2, cx + s, cy + s * 0.7], radius=s * 0.08, fill=(130, 70, 30), outline=gold, width=int(s * 0.06))
        d.pieslice([cx - s, cy - s * 0.75, cx + s, cy + s * 0.35], 180, 360, fill=(150, 84, 36), outline=gold, width=int(s * 0.06))
        d.rectangle([cx - s * 0.12, cy - s * 0.25, cx + s * 0.12, cy + s * 0.1], fill=gold)
        for k in range(7):
            ox = cx + (k - 3) * s * 0.25
            d.ellipse([ox - s * 0.12, cy - s * 0.55 - (k % 2) * s * 0.1, ox + s * 0.12, cy - s * 0.31 - (k % 2) * s * 0.1], fill=(255, 220, 80))
        # mapa con la X
        d.line([(cx - s * 1.1, cy + s * 0.95), (cx + s * 1.1, cy + s * 0.95)], fill=gold, width=int(s * 0.04))
        _text(d, (cx + s * 0.8, cy + s * 0.95), 'X', s * 0.4, (220, 40, 40), outline=gold)
    elif kind == 'volcan':
        d.polygon([(cx - s * 1.2, cy + s * 0.8), (cx - s * 0.25, cy - s * 0.6), (cx + s * 0.25, cy - s * 0.6), (cx + s * 1.2, cy + s * 0.8)], fill=(70, 40, 30))
        for k in range(6):
            a = -math.pi * 0.5 + (k - 2.5) * 0.35
            d.line([(cx, cy - s * 0.6), (cx + math.cos(a) * s * 0.9, cy - s * 0.6 + math.sin(a) * s * 0.9)], fill=(255, 140, 40), width=int(s * 0.1))
        d.ellipse([cx - s * 0.3, cy - s * 1.6, cx + s * 0.3, cy - s * 1.2], fill=(255, 200, 80))
        # exploradores diminutos con cuerda
        d.line([(cx - s * 0.6, cy + s * 0.3), (cx - s * 0.2, cy - s * 0.2)], fill=(240, 220, 180), width=4)
    elif kind == 'submarino':
        d.ellipse([cx - s * 1.2, cy - s * 0.35, cx + s * 1.2, cy + s * 0.35], fill=(90, 110, 120), outline=(200, 220, 230), width=int(s * 0.05))
        d.rectangle([cx - s * 0.2, cy - s * 0.65, cx + s * 0.35, cy - s * 0.3], fill=(90, 110, 120))
        for k in range(4):
            ox = cx - s * 0.7 + k * s * 0.45
            d.ellipse([ox - s * 0.1, cy - s * 0.1, ox + s * 0.1, cy + s * 0.1], fill=(255, 230, 120))
        # calamar gigante con tentáculos
        for k in range(5):
            pts = [(cx + s * 1.0, cy + s * 0.5)]
            for q in range(8):
                t = q / 7
                pts.append((cx + s * (1.0 - t * 1.8) + math.sin(t * 7 + k) * s * 0.15, cy + s * (0.5 + t * (0.4 + k * 0.12))))
            d.line(pts, fill=(200, 60, 80), width=int(s * 0.1), joint='curve')
        for k in range(8):
            d.ellipse([cx - s + k * s * 0.3, cy - s * 1.2 - (k % 3) * s * 0.1, cx - s + k * s * 0.3 + s * 0.08, cy - s * 1.12 - (k % 3) * s * 0.1], outline=(160, 230, 255), width=3)
    elif kind == 'globo':
        d.ellipse([cx - s * 0.8, cy - s * 1.3, cx + s * 0.8, cy + s * 0.3], fill=(220, 60, 60))
        for k in range(5):
            ox = cx - s * 0.64 + k * s * 0.32
            d.line([(cx, cy - s * 1.3), (ox, cy + s * 0.05)], fill=(255, 214, 90), width=int(s * 0.06))
        d.line([(cx - s * 0.4, cy + s * 0.2), (cx - s * 0.25, cy + s * 0.7)], fill=(240, 220, 180), width=4)
        d.line([(cx + s * 0.4, cy + s * 0.2), (cx + s * 0.25, cy + s * 0.7)], fill=(240, 220, 180), width=4)
        d.rectangle([cx - s * 0.3, cy + s * 0.7, cx + s * 0.3, cy + s * 1.0], fill=(150, 100, 50))
        d.ellipse([cx - s * 1.3, cy + s * 0.6, cx - s * 0.5, cy + s * 1.4], outline=(230, 210, 160), width=int(s * 0.05))
    elif kind == 'isla':
        d.ellipse([cx - s * 1.2, cy + s * 0.3, cx + s * 1.2, cy + s * 0.9], fill=(240, 210, 140))
        d.line([(cx, cy + s * 0.5), (cx + s * 0.2, cy - s * 0.9)], fill=(120, 80, 40), width=int(s * 0.14))
        for k in range(5):
            a = math.pi + k * math.pi / 4
            d.chord([cx + s * 0.2 + math.cos(a) * s * 0.7 - s * 0.45, cy - s * 0.9 + math.sin(a) * s * 0.35 - s * 0.18,
                     cx + s * 0.2 + math.cos(a) * s * 0.7 + s * 0.45, cy - s * 0.9 + math.sin(a) * s * 0.35 + s * 0.18], 0, 180, fill=(60, 170, 70))
        for k in range(3):
            d.arc([cx - s * 1.5, cy + s * (0.7 + k * 0.2), cx + s * 1.5, cy + s * (1.1 + k * 0.2)], 200, 340, fill=(140, 210, 255), width=4)
    elif kind == 'ballena':
        d.chord([cx - s * 1.3, cy - s * 0.6, cx + s * 1.1, cy + s * 0.7], 160, 380, fill=(230, 236, 240))
        d.polygon([(cx + s * 1.0, cy), (cx + s * 1.5, cy - s * 0.5), (cx + s * 1.4, cy + s * 0.1)], fill=(230, 236, 240))
        d.ellipse([cx - s * 0.9, cy - s * 0.15, cx - s * 0.75, cy], fill=(20, 30, 40))
        for k in range(3):
            d.line([(cx - s * 0.4, cy - s * 0.6), (cx - s * 0.5 + k * s * 0.15, cy - s * 1.1)], fill=(160, 220, 255), width=5)
        for k in range(4):
            d.arc([cx - s * 1.6, cy + s * (0.5 + k * 0.15), cx + s * 1.6, cy + s * (0.9 + k * 0.15)], 200, 340, fill=(80, 140, 200), width=4)
        d.polygon([(cx + s * 0.3, cy + s * 1.0), (cx + s * 0.9, cy + s * 1.0), (cx + s * 0.6, cy + s * 0.7)], fill=(130, 80, 40))
    elif kind == 'espadas':
        for sx in (-1, 1):
            d.line([(cx - sx * s, cy + s), (cx + sx * s * 0.9, cy - s * 0.9)], fill=(220, 226, 236), width=int(s * 0.1))
            d.line([(cx - sx * s * 0.7, cy + s * 0.55), (cx - sx * s * 0.45, cy + s * 0.85)], fill=gold, width=int(s * 0.12))
        d.line([(cx, cy - s * 1.1), (cx, cy + s * 1.1)], fill=(220, 226, 236), width=int(s * 0.1))
        d.ellipse([cx - s * 0.18, cy + s * 0.78, cx + s * 0.18, cy + s * 1.0], fill=gold)
        d.ellipse([cx - s * 0.6, cy - s * 1.5, cx + s * 0.6, cy - s * 1.2], fill=(60, 30, 40))
        d.polygon([(cx + s * 0.4, cy - s * 1.45), (cx + s * 1.0, cy - s * 1.8), (cx + s * 0.6, cy - s * 1.35)], fill=(255, 255, 255))
    else:
        d.rectangle([cx - s * 1.1, cy + s * 0.2, cx + s * 1.1, cy + s * 0.5], fill=(150, 100, 50))
        for k in range(6):
            d.line([(cx - s * 1.1 + k * s * 0.44, cy + s * 0.2), (cx - s * 1.1 + k * s * 0.44, cy + s * 0.5)], fill=(100, 60, 30), width=4)
        d.line([(cx, cy + s * 0.2), (cx, cy - s * 1.0)], fill=(120, 80, 40), width=int(s * 0.07))
        d.polygon([(cx + s * 0.05, cy - s * 0.95), (cx + s * 0.8, cy - s * 0.3), (cx + s * 0.05, cy - s * 0.1)], fill=(240, 230, 200))
        for k in range(4):
            d.arc([cx - s * 1.7, cy + s * (0.4 + k * 0.18), cx + s * 1.7, cy + s * (0.8 + k * 0.18)], 200, 340, fill=(90, 150, 200), width=4)


def portadas():
    """8 portadas de libros gigantes de aventuras (atlas 4 x 2, cada una 384 x 512): clásicos de
    dominio público con dibujo propio, marco dorado, título y autor."""
    W, Hh = 384 * S2, 512 * S2
    atlas = Image.new('RGB', (W * 4, Hh * 2))
    for i, (title, author, bg, tc, icon) in enumerate(BOOKS):
        im = Image.new('RGB', (W, Hh), bg)
        d = ImageDraw.Draw(im)
        gold = (226, 180, 76)
        m = W * 0.06
        d.rectangle([m, m, W - m, Hh - m], outline=gold, width=int(W * 0.018))
        d.rectangle([m * 1.6, m * 1.6, W - m * 1.6, Hh - m * 1.6], outline=gold, width=int(W * 0.006))
        for cx2, cy2 in ((m * 1.6, m * 1.6), (W - m * 1.6, m * 1.6), (m * 1.6, Hh - m * 1.6), (W - m * 1.6, Hh - m * 1.6)):
            d.ellipse([cx2 - W * 0.03, cy2 - W * 0.03, cx2 + W * 0.03, cy2 + W * 0.03], fill=gold)
        _fit_text(d, (W * 0.5, Hh * 0.22), title, W * 0.78, Hh * 0.085, tc, outline=(20, 14, 10))
        _icon(d, icon, W * 0.5, Hh * 0.6, W * 0.24)
        _text(d, (W * 0.5, Hh * 0.88), author, Hh * 0.04, gold, outline=(20, 14, 10))
        im = _aged(im, 0.22)
        a = np.array(im).astype(float) / 255.0
        nz = noise(Hh // 4, W // 4, beta=1.4)
        nz = np.array(Image.fromarray((nz * 255).astype(np.uint8)).resize((W, Hh), Image.BILINEAR)).astype(float) / 255.0
        a = a * (0.88 + 0.16 * nz[..., None])
        im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
        atlas.paste(im, ((i % 4) * W, (i // 4) * Hh))
    atlas = atlas.resize((384 * 4, 512 * 2), Image.LANCZOS)
    save(np.array(atlas).astype(float) / 255.0, 'portadas')


# ================================================================== CINE

FILM_SCENES = [((255, 180, 70), (255, 110, 60)), ((90, 180, 255), (40, 90, 200)), ((140, 230, 120), (40, 140, 80)),
               ((255, 140, 200), (170, 70, 200)), ((255, 230, 120), (240, 150, 40)), ((120, 220, 230), (40, 120, 160))]


def pelicula():
    """Pista del cine: tira de película de 8 m de ancho (borde a borde) con perforaciones y
    fotogramas de dibujos animados en color (escenas propias: sol, montañas, un cohete...).
    1024 x 1024 = 8 m x 8 m, 4 fotogramas por textura."""
    n = 1024
    im = Image.new('RGB', (n, n), (22, 18, 16))
    d = ImageDraw.Draw(im)
    # perforaciones de los dos lados
    for k in range(16):
        y = k * n / 16 + n / 32
        for x0 in (n * 0.035, n * 0.965):
            d.rounded_rectangle([x0 - n * 0.022, y - n * 0.012, x0 + n * 0.022, y + n * 0.012], radius=6, fill=(205, 200, 190))
    rng = np.random.default_rng(9)
    for k in range(4):
        y0 = k * n / 4 + n * 0.015
        y1 = (k + 1) * n / 4 - n * 0.015
        x0, x1 = n * 0.1, n * 0.9
        top, bot = FILM_SCENES[k]
        fr = Image.new('RGB', (int(x1 - x0), int(y1 - y0)))
        fd = ImageDraw.Draw(fr)
        fw, fh = fr.size
        for yy in range(fh):
            t = yy / fh
            fd.line([(0, yy), (fw, yy)], fill=tuple(int(top[c] * (1 - t) + bot[c] * t) for c in range(3)))
        # dibujo de cada fotograma
        if k == 0:
            fd.ellipse([fw * 0.6, fh * 0.12, fw * 0.8, fh * 0.52], fill=(255, 240, 150))
            fd.polygon([(0, fh), (fw * 0.3, fh * 0.35), (fw * 0.6, fh)], fill=(120, 60, 90))
            fd.polygon([(fw * 0.4, fh), (fw * 0.75, fh * 0.45), (fw, fh)], fill=(90, 40, 80))
        elif k == 1:
            fd.polygon([(fw * 0.45, fh * 0.15), (fw * 0.55, fh * 0.15), (fw * 0.58, fh * 0.7), (fw * 0.42, fh * 0.7)], fill=(240, 240, 250))
            fd.polygon([(fw * 0.45, fh * 0.15), (fw * 0.5, fh * 0.02), (fw * 0.55, fh * 0.15)], fill=(230, 40, 60))
            fd.ellipse([fw * 0.47, fh * 0.3, fw * 0.53, fh * 0.42], fill=(120, 200, 255))
            fd.polygon([(fw * 0.44, fh * 0.7), (fw * 0.5, fh * 0.98), (fw * 0.56, fh * 0.7)], fill=(255, 170, 40))
            for q in range(14):
                sx, sy = rng.uniform(0, fw), rng.uniform(0, fh)
                fd.ellipse([sx - 3, sy - 3, sx + 3, sy + 3], fill=(255, 255, 255))
        elif k == 2:
            fd.rectangle([0, fh * 0.75, fw, fh], fill=(60, 120, 50))
            for q in range(4):
                tx = fw * (0.12 + q * 0.25)
                fd.rectangle([tx - 6, fh * 0.45, tx + 6, fh * 0.78], fill=(110, 70, 40))
                fd.ellipse([tx - fw * 0.08, fh * 0.15, tx + fw * 0.08, fh * 0.55], fill=(50, 150, 60))
            fd.ellipse([fw * 0.42, fh * 0.55, fw * 0.58, fh * 0.85], fill=(255, 140, 60))
            fd.ellipse([fw * 0.47, fh * 0.62, fw * 0.5, fh * 0.68], fill=(20, 20, 20))
            fd.ellipse([fw * 0.52, fh * 0.62, fw * 0.55, fh * 0.68], fill=(20, 20, 20))
        else:
            for q in range(5):
                cx = fw * (0.15 + q * 0.18)
                cy = fh * (0.4 + 0.15 * math.sin(q * 1.7))
                cc = [(255, 90, 110), (255, 210, 60), (90, 200, 255), (150, 230, 100), (255, 150, 230)][q]
                fd.ellipse([cx - fw * 0.06, cy - fh * 0.22, cx + fw * 0.06, cy + fh * 0.12], fill=cc)
                fd.line([(cx, cy + fh * 0.12), (cx + 6, fh * 0.95)], fill=(250, 250, 250), width=3)
        # brillo de proyector y grano
        im.paste(fr, (int(x0), int(y0)))
        d.rectangle([x0, y0, x1, y1], outline=(10, 8, 6), width=4)
    a = np.array(im).astype(float) / 255.0
    nz = noise(n, beta=0.5)
    a = a * (0.92 + 0.12 * nz[..., None])
    # rayas verticales de película vieja
    x, y = grid(n)
    scratch = np.zeros((n, n))
    for q in range(6):
        sx = rng.uniform(0.12, 0.88) * n
        scratch += np.exp(-((x - sx) ** 2) / 2.0) * 0.25
    a = np.clip(a + scratch[..., None], 0, 1)
    h = np.zeros((n, n))
    holes = (a.sum(-1) > 2.2) & ((x < n * 0.07) | (x > n * 0.93))
    h = np.where(holes, -0.6, 0.0) + np.where((x > n * 0.1) & (x < n * 0.9), -0.05, 0.0)
    save(a, 'pelicula')
    normals(h, 3.0, 'pelicula')


def moqueta_cine():
    """Moqueta del cine: rojo vino con un dibujo de rombos dorados y estrellas, pelo corto."""
    n = 1024
    x, y = grid(n)
    p = 256.0
    u = (x + y) / p
    v = (x - y) / p
    fu = u - np.floor(u) - 0.5
    fv = v - np.floor(v) - 0.5
    dm = np.abs(fu) + np.abs(fv)
    ring = np.abs(dm - 0.42) < 0.025
    inner = dm < 0.12
    fine = noise(n, beta=0.4)
    nz = noise(n, beta=2.0)
    c = col('#7A1424')[None, None, :] * (0.85 + 0.2 * nz[..., None]) * (0.9 + 0.15 * fine[..., None])
    c = np.where(ring[..., None], col('#D9A53E')[None, None, :] * (0.85 + 0.2 * fine[..., None]), c)
    c = np.where(inner[..., None], col('#1F2A5E')[None, None, :] * (0.85 + 0.2 * fine[..., None]), c)
    h = fine * 0.5 + ring * 0.2
    save(c, 'moqueta_cine')
    normals(h, 3.0, 'moqueta_cine')


def terciopelo():
    """Telón de terciopelo rojo: pliegues verticales con brillo en las crestas."""
    n = 512
    x, y = grid(n)
    nz = noise(n, beta=2.6)
    ph = x / n * math.tau * 4 + nz * 1.2
    fold = 0.5 + 0.5 * np.sin(ph)
    sheen = np.clip(np.sin(ph + 0.6), 0, 1) ** 8
    c = col('#B0122A')[None, None, :] * (0.35 + 0.75 * fold[..., None]) + col('#FF6A7E')[None, None, :] * sheen[..., None] * 0.35
    save(c, 'terciopelo')
    normals(fold, 18.0, 'terciopelo')


CINE_POSTERS = [
    # título, fondo arriba, fondo abajo, personaje, rótulo de abajo
    ('GALAXIA\nGATUNA', (40, 30, 110), (200, 80, 200), 'gato', 'ESTRENO'),
    ('DINO\nRODEO', (255, 190, 70), (220, 90, 40), 'dino', '¡YA EN CINES!'),
    ('PIRATAS DE\nGOMINOLA', (60, 190, 230), (20, 80, 160), 'pirata', 'ESTE VERANO'),
    ('EL BOSQUE\nDE LOS GLOBOS', (140, 230, 140), (30, 130, 90), 'globos', 'PARA TODOS'),
]


def _cartoon(d, kind, cx, cy, s):
    ink = (30, 20, 40)
    if kind == 'gato':
        d.ellipse([cx - s, cy - s * 0.4, cx + s, cy + s * 1.4], fill=(255, 150, 60), outline=ink, width=8)
        for sx in (-1, 1):
            d.polygon([(cx + sx * s * 0.9, cy), (cx + sx * s * 0.75, cy - s * 0.9), (cx + sx * s * 0.3, cy - s * 0.3)], fill=(255, 150, 60), outline=ink)
            d.ellipse([cx + sx * s * 0.38 - s * 0.22, cy + s * 0.2, cx + sx * s * 0.38 + s * 0.22, cy + s * 0.6], fill=(255, 255, 255), outline=ink, width=6)
            d.ellipse([cx + sx * s * 0.38 - s * 0.08, cy + s * 0.33, cx + sx * s * 0.38 + s * 0.08, cy + s * 0.55], fill=ink)
        d.ellipse([cx - s * 1.2, cy - s * 1.1, cx + s * 1.2, cy + s * 0.6], outline=(200, 240, 255), width=10)
        d.arc([cx - s * 0.3, cy + s * 0.7, cx + s * 0.3, cy + s * 1.0], 0, 180, fill=ink, width=8)
    elif kind == 'dino':
        d.ellipse([cx - s * 1.0, cy - s * 0.2, cx + s * 0.8, cy + s * 1.2], fill=(110, 200, 90), outline=ink, width=8)
        d.ellipse([cx + s * 0.2, cy - s * 1.0, cx + s * 1.3, cy + s * 0.1], fill=(110, 200, 90), outline=ink, width=8)
        d.ellipse([cx + s * 0.7, cy - s * 0.75, cx + s * 1.0, cy - s * 0.45], fill=(255, 255, 255), outline=ink, width=5)
        d.ellipse([cx + s * 0.8, cy - s * 0.66, cx + s * 0.92, cy - s * 0.52], fill=ink)
        for k in range(5):
            d.polygon([(cx - s * 0.8 + k * s * 0.3, cy - s * 0.1), (cx - s * 0.65 + k * s * 0.3, cy - s * 0.45), (cx - s * 0.5 + k * s * 0.3, cy - s * 0.1)], fill=(255, 210, 60), outline=ink)
        # sombrero de vaquero
        d.ellipse([cx + s * 0.1, cy - s * 1.15, cx + s * 1.4, cy - s * 0.9], fill=(140, 80, 40), outline=ink, width=5)
        d.rounded_rectangle([cx + s * 0.4, cy - s * 1.6, cx + s * 1.1, cy - s * 1.0], radius=s * 0.15, fill=(160, 95, 50), outline=ink, width=5)
        d.arc([cx + s * 0.6, cy - s * 0.3, cx + s * 1.15, cy], 10, 170, fill=ink, width=7)
    elif kind == 'pirata':
        d.chord([cx - s * 1.3, cy + s * 0.2, cx + s * 1.3, cy + s * 1.4], 0, 180, fill=(255, 120, 170), outline=ink, width=8)
        d.line([(cx, cy + s * 0.8), (cx, cy - s * 1.4)], fill=(120, 70, 30), width=14)
        d.polygon([(cx + 8, cy - s * 1.3), (cx + s * 1.0, cy - s * 0.4), (cx + 8, cy - s * 0.1)], fill=(255, 255, 255), outline=ink)
        d.ellipse([cx + s * 0.3, cy - s * 0.95, cx + s * 0.6, cy - s * 0.65], fill=ink)
        for k in range(6):
            gx = cx - s * 1.1 + k * s * 0.42
            d.rounded_rectangle([gx - s * 0.15, cy + s * 0.15, gx + s * 0.15, cy + s * 0.55], radius=s * 0.1,
                                fill=[(255, 80, 80), (255, 220, 60), (100, 220, 120), (120, 160, 255), (255, 150, 60), (220, 120, 255)][k], outline=ink, width=4)
    else:
        for k in range(7):
            gx = cx + (k - 3) * s * 0.4
            gy = cy - s * 0.4 + math.sin(k * 1.3) * s * 0.4
            cc = [(255, 90, 110), (255, 210, 60), (90, 200, 255), (150, 230, 100), (255, 150, 230), (255, 150, 60), (180, 120, 255)][k]
            d.line([(gx, gy + s * 0.3), (cx + (k - 3) * s * 0.08, cy + s * 1.2)], fill=(250, 250, 250), width=3)
            d.ellipse([gx - s * 0.25, gy - s * 0.35, gx + s * 0.25, gy + s * 0.3], fill=cc, outline=ink, width=5)
        d.ellipse([cx - s * 0.35, cy + s * 0.9, cx + s * 0.35, cy + s * 1.5], fill=(255, 220, 180), outline=ink, width=6)
        for sx in (-1, 1):
            d.ellipse([cx + sx * s * 0.13 - 7, cy + s * 1.1, cx + sx * s * 0.13 + 7, cy + s * 1.2], fill=ink)


def carteles_cine():
    """4 carteles de películas de dibujos INVENTADAS (atlas 4 x 1, 512 x 768): rayos de fondo,
    personaje propio, título grande y franja de «estreno»."""
    W, Hh = 512 * S2, 768 * S2
    atlas = Image.new('RGB', (W * 4, Hh))
    for i, (title, c1, c2, who, foot) in enumerate(CINE_POSTERS):
        im = Image.new('RGB', (W, Hh))
        d = ImageDraw.Draw(im)
        for yy in range(Hh):
            t = yy / Hh
            d.line([(0, yy), (W, yy)], fill=tuple(int(c1[c] * (1 - t) + c2[c] * t) for c in range(3)))
        H._sunburst(d, W, Hh, W * 0.5, Hh * 0.5, None, tuple(min(255, int(v * 1.12) + 10) for v in c1), n=20)
        _cartoon(d, who, W * 0.5, Hh * 0.5, W * 0.26)
        _fit_text(d, (W * 0.5, Hh * 0.15), title, W * 0.88, Hh * 0.1, (255, 236, 90), outline=(30, 20, 40))
        d.rectangle([0, Hh * 0.86, W, Hh * 0.96], fill=(20, 16, 30))
        _text(d, (W * 0.5, Hh * 0.91), foot, Hh * 0.05, (255, 255, 255), outline=(20, 16, 30))
        for k in range(5):
            sx = W * (0.2 + k * 0.15)
            _text(d, (sx, Hh * 0.81), '★', Hh * 0.035, (255, 214, 60), outline=(30, 20, 40))
        im = _aged(im, 0.08, border=10 * S2, bcol=(0.98, 0.97, 0.94))
        atlas.paste(im, (i * W, 0))
    atlas = atlas.resize((512 * 4, 768), Image.LANCZOS)
    save(np.array(atlas).astype(float) / 255.0, 'carteles_cine')


def pantalla_cine():
    """Lo que se proyecta en la pantalla grande del fondo (1024 x 512): una escena de dibujos
    inventada con colinas, castillo de nubes y el título de la película."""
    w, h = 1024 * 2, 512 * 2
    im = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(im)
    for yy in range(h):
        t = yy / h
        d.line([(0, yy), (w, yy)], fill=(int(120 + 120 * t), int(170 + 50 * t), int(255 - 40 * t)))
    d.ellipse([w * 0.72, h * 0.08, w * 0.86, h * 0.36], fill=(255, 240, 150))
    for k in range(5):
        cx = w * (0.1 + k * 0.2)
        d.ellipse([cx - w * 0.08, h * 0.15 + (k % 2) * h * 0.08, cx + w * 0.08, h * 0.32 + (k % 2) * h * 0.08], fill=(255, 255, 255))
    d.ellipse([-w * 0.2, h * 0.6, w * 0.6, h * 1.4], fill=(110, 200, 90))
    d.ellipse([w * 0.4, h * 0.65, w * 1.2, h * 1.5], fill=(80, 170, 80))
    # castillo de nubes
    for k in range(3):
        tx = w * (0.38 + k * 0.08)
        d.rectangle([tx, h * 0.25, tx + w * 0.05, h * 0.55], fill=(250, 220, 255))
        d.polygon([(tx - 10, h * 0.25), (tx + w * 0.025, h * 0.12), (tx + w * 0.05 + 10, h * 0.25)], fill=(255, 120, 170))
    _cartoon(d, 'gato', w * 0.25, h * 0.5, h * 0.17)
    _text(d, (w * 0.5, h * 0.86), 'GALAXIA GATUNA', h * 0.11, (255, 236, 90), outline=(30, 20, 40))
    im = im.resize((1024, 512), Image.LANCZOS)
    save(np.array(im).astype(float) / 255.0, 'pantalla_cine')


# ================================================================== DESPACHO

def teclado():
    """Pista del despacho: teclas gigantes de un teclado (de borde a borde de la pista, 8 m =
    7 teclas), gris claro con letra grabada y hueco oscuro entre teclas. 1024 x 1024 = 8 x 8 m."""
    n = 1024
    S = 2
    big = Image.new('RGB', (n * S, n * S), (40, 42, 48))
    d = ImageDraw.Draw(big)
    keys = 'QWERTYUIOPASDFGHJKLÑZXCVBNM1234567890'
    cols_ = 7
    rows = 7
    kw = n * S / cols_
    kh = n * S / rows
    rng = np.random.default_rng(4)
    k = 0
    for r in range(rows):
        off = (r % 2) * kw * 0.5
        for c in range(-1, cols_ + 1):
            x0 = c * kw + off + kw * 0.06
            y0 = r * kh + kh * 0.06
            special = rng.random() < 0.12
            fill = (200, 204, 212) if not special else (150, 156, 168)
            d.rounded_rectangle([x0, y0, x0 + kw * 0.88, y0 + kh * 0.88], radius=kw * 0.12, fill=fill)
            d.rounded_rectangle([x0 + kw * 0.08, y0 + kh * 0.06, x0 + kw * 0.8, y0 + kh * 0.74], radius=kw * 0.1, fill=tuple(min(255, v + 22) for v in fill))
            ch = keys[k % len(keys)]
            k += 1
            if not special:
                _text(d, (x0 + kw * 0.26, y0 + kh * 0.26), ch, kh * 0.22, (60, 64, 74), outline=(60, 64, 74), sw=0)
    big = big.resize((n, n), Image.LANCZOS)
    a = np.array(big).astype(float) / 255.0
    nz = noise(n, beta=1.6)
    a = a * (0.95 + 0.07 * nz[..., None])
    hgt = np.array(big.convert('L')).astype(float) / 255.0
    hgt = np.array(Image.fromarray((hgt * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))).astype(float) / 255.0
    save(a, 'teclado')
    normals(hgt, 10.0, 'teclado')


def folios():
    """Canto de un taco de folios y carpetas (lateral bajo la pista): hojas blancas finas con
    carpetas de colores intercaladas."""
    n = 512
    x, y = grid(n)
    nz = noise(n, beta=1.0)
    st = 0.5 + 0.5 * np.sin(y * math.tau / 2.5 + nz * 4)
    c = col('#F6F4EE')[None, None, :] * (0.84 + 0.14 * st[..., None])
    rng = np.random.default_rng(8)
    y0 = 0
    fc = ['#3A7BD5', '#E8B23A', '#D84A4A', '#4AAE6A', '#8A5AC8']
    while y0 < n:
        y0 += int(rng.integers(40, 110))
        th = int(rng.integers(5, 12))
        band = (y >= y0) & (y < y0 + th)
        c = np.where(band[..., None], col(fc[int(rng.integers(0, len(fc)))])[None, None, :] * (0.85 + 0.2 * nz[..., None]), c)
        y0 += th
    h = st * 0.25
    save(c, 'folios')
    normals(h, 4.0, 'folios')


def escritorio():
    """Tablero del escritorio: nogal barnizado con vetas largas y algún cerco de taza."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.8)
    n2 = noise(n, beta=1.3)
    v = np.sin((x / n * 24 + nz * 1.1 + n2 * 0.15) * math.tau) * 0.5 + 0.5
    grain = v ** 3
    c = col('#7A4A2A')[None, None, :] * (0.7 + 0.35 * grain[..., None]) * (0.92 + 0.1 * n2[..., None])
    planks = (x % (n / 4)) < 3
    c = np.where(planks[..., None], col('#3A2214')[None, None, :], c)
    for cx, cy, r in ((300, 400, 48), (760, 820, 40)):
        dd = np.sqrt((x - cx) ** 2 + (y - cy) ** 2)
        ring = np.abs(dd - r) < 4
        c = np.where(ring[..., None], c * 0.75, c)
    h = grain * 0.3 - planks * 0.4
    save(c, 'escritorio')
    normals(h, 4.0, 'escritorio')


def corcho():
    """Tablón de corcho de la pared."""
    n = 512
    nz = noise(n, beta=0.3)
    n2 = noise(n, beta=2.0)
    c = col('#C89A62')[None, None, :] * (0.7 + 0.4 * nz[..., None]) * (0.92 + 0.1 * n2[..., None])
    dark = nz < 0.18
    c = np.where(dark[..., None], col('#7A5530')[None, None, :], c)
    save(c, 'corcho')
    normals(nz, 4.0, 'corcho')


def _lines(d, x0, y0, x1, n, gap, c=(150, 156, 170), w=6):
    rng = np.random.default_rng(int(x0 + y0))
    for k in range(n):
        ln = x1 - x0 if rng.random() > 0.25 else (x1 - x0) * rng.uniform(0.4, 0.8)
        d.line([(x0, y0 + k * gap), (x0 + ln, y0 + k * gap)], fill=c, width=w)


def informes():
    """4 hojas de informe (atlas 4 x 1, 512 x 724): gráfica de barras, tarta, gráfica de líneas
    y hoja con sello «URGENTE»; títulos inventados, renglones de texto ilegibles."""
    W, Hh = 512 * S2, 724 * S2
    atlas = Image.new('RGB', (W * 4, Hh))
    titles = ['INFORME\nTRIMESTRAL', 'VENTAS DE\nJUGUETES', 'INVASIÓN DE\nPELUCHES', 'PLAN DE\nDEFENSA']
    for i in range(4):
        im = Image.new('RGB', (W, Hh), (252, 251, 246))
        d = ImageDraw.Draw(im)
        _fit_text(d, (W * 0.5, Hh * 0.1), titles[i], W * 0.8, Hh * 0.06, (30, 50, 90), outline=(252, 251, 246))
        d.line([(W * 0.08, Hh * 0.18), (W * 0.92, Hh * 0.18)], fill=(30, 50, 90), width=8)
        if i == 0:
            vals = [0.4, 0.65, 0.5, 0.85, 0.7]
            for k, v in enumerate(vals):
                bx = W * (0.14 + k * 0.15)
                d.rectangle([bx, Hh * (0.55 - v * 0.3), bx + W * 0.1, Hh * 0.55], fill=[(60, 130, 220), (240, 170, 50), (80, 180, 110), (220, 70, 70), (140, 90, 200)][k])
            d.line([(W * 0.1, Hh * 0.55), (W * 0.9, Hh * 0.55)], fill=(40, 40, 50), width=6)
        elif i == 1:
            box = [W * 0.22, Hh * 0.22, W * 0.78, Hh * 0.22 + W * 0.56]
            a0 = 0
            for k, frac in enumerate([0.35, 0.25, 0.2, 0.2]):
                d.pieslice(box, a0, a0 + frac * 360, fill=[(60, 130, 220), (240, 170, 50), (80, 180, 110), (220, 70, 70)][k], outline=(255, 255, 255), width=6)
                a0 += frac * 360
        elif i == 2:
            pts = [(W * (0.1 + k * 0.08), Hh * (0.5 - 0.25 * (k / 10) ** 2 - 0.03 * math.sin(k * 2))) for k in range(11)]
            for gy in range(5):
                d.line([(W * 0.1, Hh * (0.25 + gy * 0.075)), (W * 0.9, Hh * (0.25 + gy * 0.075))], fill=(220, 224, 232), width=3)
            d.line(pts, fill=(220, 50, 60), width=12, joint='curve')
            d.polygon([(W * 0.9, Hh * 0.22), (W * 0.84, Hh * 0.27), (W * 0.93, Hh * 0.28)], fill=(220, 50, 60))
        else:
            for k in range(3):
                _lines(d, W * 0.1, Hh * (0.26 + k * 0.1), W * 0.9, 3, Hh * 0.025)
            d.rounded_rectangle([W * 0.18, Hh * 0.62, W * 0.82, Hh * 0.74], radius=20, outline=(220, 40, 50), width=14)
            _text(d, (W * 0.5, Hh * 0.68), 'URGENTE', Hh * 0.07, (220, 40, 50), outline=(252, 251, 246), sw=0)
        _lines(d, W * 0.1, Hh * 0.8 if i == 3 else Hh * 0.64, W * 0.9, 6 if i < 3 else 4, Hh * 0.03)
        # clip y firma
        d.rounded_rectangle([W * 0.75, -20, W * 0.85, Hh * 0.07], radius=20, outline=(170, 176, 186), width=10)
        im = _aged(im, 0.05)
        atlas.paste(im, (i * W, 0))
    atlas = atlas.resize((512 * 4, 724), Image.LANCZOS)
    save(np.array(atlas).astype(float) / 255.0, 'informes')


def pantallas():
    """Pantallas del ordenador (atlas 1 x 2, cada una 1024 x 640): panel con gráficas que suben
    y hoja de cálculo con un radar que avisa de los peluches."""
    W, Hh = 1024, 640
    atlas = Image.new('RGB', (W, Hh * 2))
    for i in range(2):
        im = Image.new('RGB', (W, Hh), (18, 28, 52) if i == 0 else (236, 240, 246))
        d = ImageDraw.Draw(im)
        d.rectangle([0, 0, W, 48], fill=(40, 110, 210))
        for k in range(3):
            d.ellipse([W - 40 - k * 36, 12, W - 16 - k * 36, 36], fill=[(255, 90, 90), (255, 200, 60), (90, 210, 110)][k])
        if i == 0:
            for k in range(4):
                bx = 40 + (k % 2) * 490
                by = 80 + (k // 2) * 280
                d.rounded_rectangle([bx, by, bx + 450, by + 250], radius=16, fill=(28, 44, 80))
                if k == 0:
                    pts = [(bx + 20 + q * 41, by + 210 - (q * 13 + 30 * math.sin(q))) for q in range(11)]
                    d.line(pts, fill=(90, 230, 140), width=6, joint='curve')
                elif k == 1:
                    for q in range(7):
                        hh = 40 + (q * 37 % 160)
                        d.rectangle([bx + 30 + q * 58, by + 220 - hh, bx + 70 + q * 58, by + 220], fill=(80, 170, 255))
                elif k == 2:
                    d.pieslice([bx + 120, by + 20, bx + 330, by + 230], 0, 250, fill=(255, 170, 60))
                    d.pieslice([bx + 120, by + 20, bx + 330, by + 230], 250, 360, fill=(255, 90, 120))
                else:
                    _text(d, (bx + 225, by + 90), '¡ALERTA!', 64, (255, 90, 90), outline=(28, 44, 80))
                    _text(d, (bx + 225, by + 170), 'PELUCHES: 999', 40, (255, 255, 255), outline=(28, 44, 80))
        else:
            for r in range(14):
                for c in range(7):
                    x0 = 20 + c * 120
                    y0 = 64 + r * 40
                    d.rectangle([x0, y0, x0 + 120, y0 + 40], outline=(200, 206, 216), fill=(255, 255, 255) if r else (210, 226, 248))
                    if r and c < 6:
                        ww = 30 + ((r * 7 + c * 13) % 60)
                        d.line([(x0 + 10, y0 + 20), (x0 + 10 + ww, y0 + 20)], fill=(90, 96, 110), width=5)
            cx, cy = 920, 360
            for k in range(4):
                d.ellipse([cx - 30 - k * 25, cy - 30 - k * 25, cx + 30 + k * 25, cy + 30 + k * 25], outline=(60, 190, 110), width=4)
            d.pieslice([cx - 105, cy - 105, cx + 105, cy + 105], 300, 340, fill=(90, 230, 140))
            for q in range(5):
                a = q * 1.3
                d.ellipse([cx + math.cos(a) * 70 - 8, cy + math.sin(a) * 60 - 8, cx + math.cos(a) * 70 + 8, cy + math.sin(a) * 60 + 8], fill=(255, 70, 70))
        atlas.paste(im, (0, i * Hh))
    a = np.array(atlas).astype(float) / 255.0
    save(a, 'pantallas')


FUNCS = {'gasa': gasa, 'linoleo': linoleo, 'colchon': colchon, 'alicatado': alicatado, 'carteles_hosp': carteles_hosp, 'monitor': monitor,
         'lomos': lomos, 'cantos': cantos, 'estante_libros': estante_libros, 'portadas': portadas,
         'pelicula': pelicula, 'moqueta_cine': moqueta_cine, 'terciopelo': terciopelo, 'carteles_cine': carteles_cine, 'pantalla_cine': pantalla_cine,
         'teclado': teclado, 'folios': folios, 'escritorio': escritorio, 'corcho': corcho, 'informes': informes, 'pantallas': pantallas}

if __name__ == '__main__':
    only = sys.argv[1].split(',') if len(sys.argv) > 1 else None
    for k, fn in FUNCS.items():
        if only is None or k in only:
            fn()
            print(k)
    print('hecho')
