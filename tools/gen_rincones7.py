"""Texturas de los rincones 18 a 21 (6 dic 2026; Pablo: «Todos ellos. ¡Adelante! Como siempre con
máxima definición y resolución en escenarios, objetos y personajes propios»).
Mismo método que tools/gen_rincones5.py (ruido periódico, sin costuras, normales OpenGL).
    python3 tools/gen_rincones7.py [nombre,nombre...]
Crea en assets/tex/ (todas con prefijo propio para no pisar las de otros rincones):
  castillo: castillo_adarve(+_n) castillo_muro(+_n) castillo_estandartes castillo_tapiz
  barco:    barco_cubierta(+_n) barco_casco(+_n) barco_vela(+_n) barco_mapa
  volcán:   volcan_roca(+_n) volcan_ceniza(+_n) volcan_lava
  polo:     polo_hielo(+_n) polo_nieve(+_n) polo_regalo0..3 polo_taller(+_n)
Escudos, banderas, mapas y papeles de regalo dibujados aquí: nada copiado.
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


def _text(d, xy, txt, px, fill, outline=(30, 20, 40), sw=None, anchor='mm'):
    H._text(d, xy, txt, px, fill, outline, sw, anchor)


def _rgb(a):
    return tuple(int(max(0, min(1, v)) * 255) for v in a)


def _hex(h):
    return _rgb(col(h))


def _wrapd(a, b, n):
    d = np.abs(a - b) % n
    return np.minimum(d, n - d)


def _blocks(n, rows, cols_, mortar, rng, jitter=0.25, stagger=True):
    """Sillares en hileras (periódicos): devuelve (id de piedra, distancia al borde en px)."""
    x, y = grid(n)
    rh = n / rows
    r = np.floor(y / rh)
    cw = n / cols_
    off = np.where((r % 2 == 1) & stagger, cw * 0.5, 0.0) if stagger != 'azar' else ((np.sin(r * 91.7) * 43758.5453) % 1.0) * cw
    xx = (x + off) % n
    c = np.floor(xx / cw)
    u = xx - c * cw
    v = y - r * rh
    e = np.minimum(np.minimum(u, cw - u), np.minimum(v, rh - v))
    ident = (r * 97 + c * 31) % 1000
    return ident, e, u / cw, v / rh


# ================================================================== CASTILLO

def castillo_adarve():
    """Losas del adarve: piedra gris cálida en losas irregulares, juntas con musgo, desgaste en el
    centro (por donde se pasa) y algún escudo grabado en la piedra. Cubre los 8,6 m de la pista."""
    n = 2048
    rng = np.random.default_rng(18)
    x, y = grid(n)
    ident, e, fu, fv = _blocks(n, 5, 2, 10, rng, stagger='azar')
    tone = (np.sin(ident * 12.9898) * 43758.5453) % 1.0
    nz = noise(n, beta=2.4)
    fine = noise(n, beta=1.0)
    grain = noise(n, beta=0.4)
    base = col('#A89E90')[None, None, :] * (0.82 + 0.22 * tone[..., None]) * (0.9 + 0.16 * nz[..., None])
    base = base * (0.94 + 0.08 * grain[..., None])
    # rozadura clara por el centro de la pista
    u = x / n
    wear = np.exp(-((u - 0.5) / 0.22) ** 2) * 0.12
    base = base + wear[..., None] * col('#E8E0D0')[None, None, :] * 0.5
    # cantos redondeados y juntas
    bevel = np.clip(e / 26.0, 0, 1)
    base = base * (0.72 + 0.28 * bevel[..., None])
    joint = e < 9
    moss = np.clip((nz - 0.45) * 3.0, 0, 1)
    jc = col('#6E6658')[None, None, :] * (0.7 + 0.3 * fine[..., None])
    jc = jc * (1 - moss[..., None] * 0.7) + col('#5E8A3A')[None, None, :] * moss[..., None] * 0.7
    c = np.where(joint[..., None], jc, base)
    # grietas finas
    cr = np.abs(noise(n, beta=1.6) - 0.5) < 0.006
    c = np.where(cr[..., None], c * 0.6, c)
    # manchas de liquen amarillo
    lic = np.clip((fine - 0.8) * 6, 0, 1) * np.clip((nz - 0.5) * 4, 0, 1)
    c = c * (1 - lic[..., None] * 0.5) + col('#C8B24A')[None, None, :] * lic[..., None] * 0.5
    h = bevel * 0.7 + grain * 0.15 + fine * 0.1 - cr * 0.3
    save(c, 'castillo_adarve')
    normals(h, 5.0, 'castillo_adarve')


def castillo_muro():
    """Muro del castillo: sillares grandes de piedra con cantos gastados, mortero claro, hiedra
    que trepa desde abajo y manchas de humedad."""
    n = 2048
    rng = np.random.default_rng(19)
    x, y = grid(n)
    ident, e, fu, fv = _blocks(n, 8, 4, 8, rng)
    tone = (np.sin(ident * 78.233) * 43758.5453) % 1.0
    nz = noise(n, beta=2.3)
    fine = noise(n, beta=0.9)
    grain = noise(n, beta=0.3)
    c = col('#B4AA98')[None, None, :] * (0.8 + 0.26 * tone[..., None]) * (0.88 + 0.18 * nz[..., None])
    c = c * (0.93 + 0.09 * grain[..., None])
    # piedra abombada (sombreado del almohadillado)
    puff = np.sin(np.clip(fu, 0, 1) * math.pi) ** 0.35 * np.sin(np.clip(fv, 0, 1) * math.pi) ** 0.35
    c = c * (0.78 + 0.24 * puff[..., None])
    joint = e < 7
    c = np.where(joint[..., None], col('#D8CFBC')[None, None, :] * (0.75 + 0.2 * fine[..., None]), c)
    # humedad oscura que baja de las juntas
    damp = np.clip((noise(n, beta=2.8) - 0.6) * 3, 0, 1) * (y / n)
    c = c * (1 - damp[..., None] * 0.3)
    h = puff * 0.8 + grain * 0.15 - joint * 0.3
    save(c, 'castillo_muro')
    normals(h, 6.0, 'castillo_muro')


def _shield(d, cx, cy, s, field, charge, sec=(250, 210, 60)):
    """Escudo heráldico inventado (forma de escudo español con punta redonda)."""
    w, hgt = s, s * 1.2
    pts = [(cx - w / 2, cy - hgt / 2), (cx + w / 2, cy - hgt / 2), (cx + w / 2, cy + hgt * 0.1)]
    for k in range(13):
        a = k / 12 * math.pi
        pts.append((cx + math.cos(a) * w / 2, cy + hgt * 0.1 + math.sin(a) * hgt * 0.4))
    pts.append((cx - w / 2, cy + hgt * 0.1))
    d.polygon(pts, fill=field, outline=(40, 30, 30), width=int(s * 0.04))
    if charge == 'cheurón':
        d.polygon([(cx - w * 0.45, cy + hgt * 0.15), (cx, cy - hgt * 0.25), (cx + w * 0.45, cy + hgt * 0.15),
                   (cx + w * 0.45, cy + hgt * 0.32), (cx, cy - hgt * 0.06), (cx - w * 0.45, cy + hgt * 0.32)], fill=sec)
    elif charge == 'estrella':
        for k in range(10):
            pass
        pts2 = []
        for k in range(10):
            a = -math.pi / 2 + k * math.pi / 5
            rr = s * (0.3 if k % 2 == 0 else 0.13)
            pts2.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
        d.polygon(pts2, fill=sec, outline=(40, 30, 30))
    elif charge == 'torre':
        d.rectangle([cx - s * 0.18, cy - s * 0.15, cx + s * 0.18, cy + s * 0.35], fill=sec, outline=(40, 30, 30))
        for k in range(3):
            xx = cx - s * 0.18 + k * s * 0.13
            d.rectangle([xx, cy - s * 0.27, xx + s * 0.1, cy - s * 0.15], fill=sec, outline=(40, 30, 30))
        d.rectangle([cx - s * 0.06, cy + s * 0.15, cx + s * 0.06, cy + s * 0.35], fill=(40, 30, 30))
    elif charge == 'cuartelado':
        d.rectangle([cx - w / 2, cy - hgt / 2, cx, cy + hgt * 0.1 - 2], fill=sec)
        d.pieslice([cx - w / 2, cy - hgt * 0.3, cx + w / 2, cy + hgt * 0.5], 0, 90, fill=sec)
    elif charge == 'casco':
        # casco de soldadito (el del pelotón)
        d.chord([cx - s * 0.28, cy - s * 0.3, cx + s * 0.28, cy + s * 0.2], 180, 360, fill=sec, outline=(40, 30, 30), width=3)
        d.rectangle([cx - s * 0.34, cy - s * 0.06, cx + s * 0.34, cy + s * 0.0], fill=sec, outline=(40, 30, 30))
        d.line([(cx - s * 0.2, cy + s * 0.05), (cx + s * 0.2, cy + s * 0.05)], fill=(40, 30, 30), width=4)


def castillo_estandartes():
    """4 estandartes colgantes (atlas 4 x 1, 512 x 1024 cada uno): tela con flecos dorados y
    escudos inventados; cola en dos puntas."""
    W, Hh = 512 * S2, 1024 * S2
    designs = [((178, 28, 40), (250, 210, 60), 'torre'), ((30, 70, 150), (250, 236, 200), 'estrella'),
               ((40, 110, 60), (250, 210, 60), 'casco'), ((110, 40, 120), (250, 236, 200), 'cheurón')]
    atlas = Image.new('RGBA', (512 * 4, 1024), (0, 0, 0, 0))
    for i, (bg, fg, ch) in enumerate(designs):
        im = Image.new('RGBA', (W, Hh), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        tail = Hh * 0.86
        d.polygon([(0, 0), (W, 0), (W, Hh), (W / 2, tail), (0, Hh)], fill=bg + (255,))
        # franjas laterales y borde dorado
        d.rectangle([0, 0, W * 0.08, Hh], fill=tuple(int(v * 0.75) for v in bg) + (255,))
        d.rectangle([W * 0.92, 0, W, Hh], fill=tuple(int(v * 0.75) for v in bg) + (255,))
        d.rectangle([0, 0, W, Hh * 0.06], fill=(220, 180, 70, 255))
        for k in range(16):
            xx = k * W / 16
            d.rectangle([xx + 6, Hh * 0.06, xx + W / 16 - 6, Hh * 0.09], fill=(200, 160, 50, 255))
        _shield(d, W / 2, Hh * 0.42, W * 0.62, fg, ch, bg if fg != (250, 210, 60) else (250, 236, 200))
        # banda bajo el escudo
        d.rectangle([W * 0.18, Hh * 0.68, W * 0.82, Hh * 0.72], fill=fg + (255,))
        im = im.resize((512, 1024), Image.LANCZOS)
        a = np.array(im).astype(float) / 255.0
        nz = noise(1024, 512, beta=2.0)[..., None]
        folds = (0.88 + 0.14 * np.sin(np.linspace(0, math.tau * 3, 512))[None, :, None])
        a[..., :3] = a[..., :3] * folds * (0.94 + 0.08 * nz)
        atlas.paste(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)), (i * 512, 0))
    atlas.save(os.path.join(OUT, 'castillo_estandartes.png'), optimize=True)


def castillo_tapiz():
    """Tapiz grande para la pared del fondo del patio: torneo de soldaditos contra peluches."""
    W, Hh = 1024 * S2, 640 * S2
    im = Image.new('RGB', (W, Hh), (120, 30, 40))
    d = ImageDraw.Draw(im)
    s = S2
    d.rectangle([20 * s, 20 * s, W - 20 * s, Hh - 20 * s], outline=(220, 180, 70), width=14 * s)
    for k in range(40):
        xx = 40 * s + k * (W - 80 * s) / 40
        d.ellipse([xx, 28 * s, xx + 10 * s, 38 * s], fill=(220, 180, 70))
        d.ellipse([xx, Hh - 38 * s, xx + 10 * s, Hh - 28 * s], fill=(220, 180, 70))
    # campo verde y cielo
    d.rectangle([60 * s, 60 * s, W - 60 * s, Hh * 0.55], fill=(80, 130, 190))
    d.rectangle([60 * s, Hh * 0.55, W - 60 * s, Hh - 60 * s], fill=(70, 130, 60))
    # castillo al fondo
    cx = W / 2
    d.rectangle([cx - 140 * s, Hh * 0.28, cx + 140 * s, Hh * 0.56], fill=(190, 180, 160), outline=(60, 40, 40), width=4 * s)
    for k in range(7):
        xx = cx - 140 * s + k * 42 * s
        d.rectangle([xx, Hh * 0.24, xx + 26 * s, Hh * 0.28], fill=(190, 180, 160), outline=(60, 40, 40), width=3 * s)
    for sx in (-1, 1):
        tx = cx + sx * 170 * s
        d.rectangle([tx - 40 * s, Hh * 0.2, tx + 40 * s, Hh * 0.56], fill=(200, 190, 170), outline=(60, 40, 40), width=4 * s)
        d.polygon([(tx - 50 * s, Hh * 0.2), (tx + 50 * s, Hh * 0.2), (tx, Hh * 0.08)], fill=(180, 40, 50), outline=(60, 40, 40))
    d.chord([cx - 40 * s, Hh * 0.42, cx + 40 * s, Hh * 0.7], 180, 360, fill=(60, 40, 30))
    # soldaditos a la izquierda y peluches a la derecha
    for k in range(5):
        x0 = 140 * s + k * 60 * s
        y0 = Hh * 0.72 + (k % 2) * 20 * s
        d.rectangle([x0, y0, x0 + 26 * s, y0 + 70 * s], fill=(70, 110, 50), outline=(30, 30, 20), width=3 * s)
        d.ellipse([x0 - 2 * s, y0 - 30 * s, x0 + 28 * s, y0], fill=(240, 200, 160), outline=(30, 30, 20), width=3 * s)
        d.chord([x0 - 6 * s, y0 - 40 * s, x0 + 32 * s, y0 - 8 * s], 180, 360, fill=(60, 90, 40))
        d.line([(x0 + 26 * s, y0 + 20 * s), (x0 + 80 * s, y0 - 10 * s)], fill=(200, 200, 210), width=6 * s)
    for k in range(4):
        x0 = W - 200 * s - k * 70 * s
        y0 = Hh * 0.7 + (k % 2) * 24 * s
        d.ellipse([x0, y0, x0 + 60 * s, y0 + 80 * s], fill=(150, 100, 60), outline=(30, 20, 20), width=3 * s)
        d.ellipse([x0 + 5 * s, y0 - 40 * s, x0 + 55 * s, y0 + 8 * s], fill=(150, 100, 60), outline=(30, 20, 20), width=3 * s)
        for ex in (0, 1):
            d.ellipse([x0 + (2 + ex * 38) * s, y0 - 52 * s, x0 + (20 + ex * 38) * s, y0 - 34 * s], fill=(150, 100, 60), outline=(30, 20, 20), width=3 * s)
        d.ellipse([x0 + 14 * s, y0 - 26 * s, x0 + 24 * s, y0 - 16 * s], fill=(230, 30, 40))
        d.line([(x0 + 34 * s, y0 - 26 * s), (x0 + 44 * s, y0 - 16 * s)], fill=(20, 10, 10), width=3 * s)
        d.line([(x0 + 44 * s, y0 - 26 * s), (x0 + 34 * s, y0 - 16 * s)], fill=(20, 10, 10), width=3 * s)
    _text(d, (W / 2, Hh - 95 * s), 'LA GRAN BATALLA DEL PATIO', 46 * s, (250, 220, 120), (60, 20, 20))
    im = im.resize((1024, 640), Image.LANCZOS)
    a = np.array(im).astype(float) / 255.0
    # trama de tejido
    x, y = np.meshgrid(np.arange(1024), np.arange(640))
    weave = 0.93 + 0.07 * (np.sin(x * 1.6) * np.sin(y * 1.6))
    nz = noise(640, 1024, beta=2.2)
    a = a * weave[..., None] * (0.92 + 0.1 * nz[..., None])
    save(a, 'castillo_tapiz')


# ================================================================== BARCO

def _planks(n, rows, rng, base, seam_c, nails=True):
    x, y = grid(n)
    ph = n / rows
    r = np.floor(y / ph)
    v = y - r * ph
    # tablas de largo distinto: extremos escalonados
    ends = ((x + r * 337) % (n / 2)) < 4
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=0.7)
    stretch = noise(n, beta=2.6)
    grain = np.sin((y + stretch * 40) * 0.9 + np.sin(x * 0.01 + r) * 3.0) * 0.5 + 0.5
    tone = ((np.sin(r * 12.9898) * 43758.5453) % 1.0)
    c = col(base)[None, None, :] * (0.78 + 0.25 * tone[..., None]) * (0.86 + 0.16 * nz[..., None])
    c = c * (0.9 + 0.1 * grain[..., None])
    e = np.minimum(v, ph - v)
    seam = e < 5
    c = np.where(seam[..., None], col(seam_c)[None, None, :] * (0.7 + 0.3 * fine[..., None]), c)
    c = np.where(ends[..., None], col(seam_c)[None, None, :], c)
    bevel = np.clip(e / 10, 0, 1)
    c = c * (0.82 + 0.18 * bevel[..., None])
    nail = np.zeros_like(x, dtype=bool)
    if nails:
        cx = (x % (n / 4)) - n / 8
        for off in (ph * 0.3, ph * 0.7):
            cy = v - off
            nail |= (cx ** 2 + cy ** 2) < 25
        c = np.where(nail[..., None], col('#3A3430')[None, None, :], c)
    h = bevel * 0.7 + grain * 0.12 + fine * 0.05 - nail * 0.2
    return c, h


def barco_cubierta():
    """Cubierta: tablas de teca con juntas de brea, clavos, rozaduras de cuerdas y manchas de agua.
    Las tablas van a lo largo (la textura gira 90 grados: las juntas en V del mapa)."""
    n = 2048
    rng = np.random.default_rng(190)
    c, h = _planks(n, 14, rng, '#C8965E', '#2A1E16')
    c = np.transpose(c, (1, 0, 2))
    h = h.T
    wet = np.clip((noise(n, beta=2.8) - 0.55) * 3, 0, 1)
    c = c * (1 - wet[..., None] * 0.18)
    salt = np.clip((noise(n, beta=0.6) - 0.85) * 8, 0, 1)
    c = c + salt[..., None] * 0.12
    save(c, 'barco_cubierta')
    normals(h, 6.0, 'barco_cubierta')


def barco_casco():
    """Casco del galeón: tablas pintadas de negro con una franja amarilla y otra roja (pintura
    descascarillada que deja ver la madera)."""
    n = 1024
    rng = np.random.default_rng(191)
    c, h = _planks(n, 12, rng, '#2A2626', '#141010', nails=False)
    x, y = grid(n)
    wood, _ = _planks(n, 12, rng, '#8A5A32', '#3A2618', nails=False)
    band = ((y / n) % 1.0)
    yellow = (band > 0.33) & (band < 0.42)
    red = (band > 0.66) & (band < 0.75)
    c = np.where(yellow[..., None], col('#E8B43A')[None, None, :] * (0.85 + 0.15 * noise(n, beta=2.0)[..., None]), c)
    c = np.where(red[..., None], col('#A8242E')[None, None, :] * (0.85 + 0.15 * noise(n, beta=2.0)[..., None]), c)
    chip = noise(n, beta=1.4) > 0.78
    c = np.where(chip[..., None], wood, c)
    save(c, 'barco_casco')
    normals(h + chip * 0.15, 5.0, 'barco_casco')


def barco_vela():
    """Lona de vela: tela cruda con costuras horizontales, parches cosidos y, en el centro, la
    calavera de osito con dos huesos cruzados (bandera pirata inventada)."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.0)
    fine = noise(n, beta=0.5)
    weave = 0.96 + 0.04 * np.sin(x * 2.1) * np.sin(y * 2.1)
    c = col('#EEE2C6')[None, None, :] * (0.9 + 0.1 * nz[..., None]) * weave[..., None]
    seam = (y % (n / 6)) < 6
    c = np.where(seam[..., None], col('#C9B894')[None, None, :], c)
    stitch = ((y % (n / 6)) < 10) & ((y % (n / 6)) > 6) & ((x % 18) < 8)
    c = np.where(stitch[..., None], col('#8E7A58')[None, None, :], c)
    im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).resize((n * S2, n * S2), Image.BILINEAR)
    d = ImageDraw.Draw(im)
    s = S2
    for (px, py, w, hh, cc) in [(120, 640, 150, 120, (214, 196, 160)), (760, 180, 130, 110, (226, 206, 170))]:
        d.rectangle([px * s, py * s, (px + w) * s, (py + hh) * s], fill=cc, outline=(140, 120, 90), width=3 * s)
        for k in range(0, w, 12):
            d.line([((px + k) * s, (py - 4) * s), ((px + k + 6) * s, (py + 4) * s)], fill=(110, 90, 60), width=2 * s)
            d.line([((px + k) * s, (py + hh - 4) * s), ((px + k + 6) * s, (py + hh + 4) * s)], fill=(110, 90, 60), width=2 * s)
    # calavera de osito y huesos cruzados
    cx, cy = 512 * s, 470 * s
    for a in (35, -35):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        x0, y0 = cx - ca * 240 * s, cy + 120 * s - sa * 240 * s
        x1, y1 = cx + ca * 240 * s, cy + 120 * s + sa * 240 * s
        d.line([(x0, y0), (x1, y1)], fill=(36, 30, 32), width=48 * s)
        for (bx, by) in ((x0, y0), (x1, y1)):
            for o in (-1, 1):
                d.ellipse([bx - 30 * s + o * sa * 22 * s, by - 30 * s - o * ca * 22 * s, bx + 30 * s + o * sa * 22 * s, by + 30 * s - o * ca * 22 * s], fill=(36, 30, 32))
    for ex in (-1, 1):
        d.ellipse([cx + ex * 150 * s - 70 * s, cy - 230 * s, cx + ex * 150 * s + 70 * s, cy - 90 * s], fill=(36, 30, 32))
    d.ellipse([cx - 190 * s, cy - 200 * s, cx + 190 * s, cy + 150 * s], fill=(36, 30, 32))
    d.ellipse([cx - 110 * s, cy + 40 * s, cx + 110 * s, cy + 200 * s], fill=(36, 30, 32))
    # ojos: uno de botón con X y otro hueco
    d.ellipse([cx - 120 * s, cy - 100 * s, cx - 30 * s, cy - 10 * s], fill=(238, 226, 198))
    d.line([(cx - 105 * s, cy - 85 * s), (cx - 45 * s, cy - 25 * s)], fill=(36, 30, 32), width=14 * s)
    d.line([(cx - 45 * s, cy - 85 * s), (cx - 105 * s, cy - 25 * s)], fill=(36, 30, 32), width=14 * s)
    d.ellipse([cx + 30 * s, cy - 105 * s, cx + 125 * s, cy - 5 * s], fill=(238, 226, 198))
    d.ellipse([cx + 62 * s, cy - 70 * s, cx + 92 * s, cy - 40 * s], fill=(36, 30, 32))
    d.polygon([(cx, cy + 20 * s), (cx - 24 * s, cy + 55 * s), (cx + 24 * s, cy + 55 * s)], fill=(238, 226, 198))
    for k in range(6):
        xx = cx - 90 * s + k * 36 * s
        d.rectangle([xx, cy + 100 * s, xx + 26 * s, cy + 150 * s], fill=(238, 226, 198))
    # costura en la frente
    d.line([(cx - 20 * s, cy - 190 * s), (cx + 10 * s, cy - 120 * s)], fill=(238, 226, 198), width=6 * s)
    for k in range(4):
        yy = cy - 180 * s + k * 18 * s
        d.line([(cx - 25 * s + k * 7 * s, yy), (cx + 5 * s + k * 7 * s, yy - 6 * s)], fill=(238, 226, 198), width=5 * s)
    im = im.resize((n, n), Image.LANCZOS)
    a = np.array(im).astype(float) / 255.0
    a = a * (0.95 + 0.06 * fine[..., None])
    save(a, 'barco_vela')
    normals(nz * 0.3 + weave * 0.5, 2.0, 'barco_vela')


def barco_mapa():
    """Mapa del tesoro (pergamino) para la mesa del capitán y los carteles: islas, rosa de los
    vientos, barquito, línea de puntos y la X roja."""
    W, Hh = 1024 * S2, 768 * S2
    s = S2
    im = Image.new('RGB', (W, Hh), (236, 214, 164))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(7)
    # mar con ondas
    for k in range(60):
        x0, y0 = rng.uniform(60, 960) * s, rng.uniform(60, 700) * s
        d.arc([x0, y0, x0 + 30 * s, y0 + 14 * s], 200, 340, fill=(120, 140, 150), width=3 * s)
    # islas
    for (cx, cy, r) in ((300, 300, 120), (720, 520, 150), (780, 200, 70)):
        pts = []
        for k in range(28):
            a = k / 28 * math.tau
            rr = r * (0.75 + 0.35 * math.sin(a * 3 + cx) * math.cos(a * 2 + cy))
            pts.append(((cx + math.cos(a) * rr) * s, (cy + math.sin(a) * rr * 0.7) * s))
        d.polygon(pts, fill=(200, 170, 110), outline=(110, 80, 50))
        d.line(pts + [pts[0]], fill=(110, 80, 50), width=5 * s)
        for k in range(3):
            tx, ty = (cx - 30 + k * 30) * s, (cy - 10 + (k % 2) * 15) * s
            d.polygon([(tx - 14 * s, ty + 10 * s), (tx + 14 * s, ty + 10 * s), (tx, ty - 22 * s)], fill=(90, 120, 60), outline=(60, 50, 30))
    # camino de puntos hasta la X
    pts = [(300, 300), (420, 360), (520, 420), (620, 470), (700, 520)]
    for i in range(len(pts) - 1):
        for k in range(6):
            t = k / 6
            xx = (pts[i][0] * (1 - t) + pts[i + 1][0] * t) * s
            yy = (pts[i][1] * (1 - t) + pts[i + 1][1] * t) * s
            d.ellipse([xx - 5 * s, yy - 5 * s, xx + 5 * s, yy + 5 * s], fill=(120, 60, 40))
    d.line([(680 * s, 500 * s), (720 * s, 540 * s)], fill=(200, 30, 30), width=12 * s)
    d.line([(720 * s, 500 * s), (680 * s, 540 * s)], fill=(200, 30, 30), width=12 * s)
    # rosa de los vientos
    cx, cy = 140 * s, 620 * s
    for k in range(8):
        a = k * math.pi / 4
        rr = (80 if k % 2 == 0 else 45) * s
        d.polygon([(cx, cy), (cx + math.cos(a - 0.2) * 20 * s, cy + math.sin(a - 0.2) * 20 * s), (cx + math.cos(a) * rr, cy + math.sin(a) * rr)], fill=(150, 40, 40))
        d.polygon([(cx, cy), (cx + math.cos(a + 0.2) * 20 * s, cy + math.sin(a + 0.2) * 20 * s), (cx + math.cos(a) * rr, cy + math.sin(a) * rr)], fill=(60, 40, 30))
    _text(d, (cx, cy - 100 * s), 'N', 40 * s, (60, 40, 30), (236, 214, 164))
    _text(d, (W / 2, 60 * s), 'ISLA DEL PELUCHE PERDIDO', 52 * s, (90, 50, 30), (236, 214, 164))
    im = im.resize((1024, 768), Image.LANCZOS)
    a = np.array(im).astype(float) / 255.0
    nz = noise(768, 1024, beta=2.4)
    x, y = np.meshgrid(np.arange(1024), np.arange(768))
    e = np.minimum(np.minimum(x, 1024 - x), np.minimum(y, 768 - y)) / 120.0
    burn = np.clip(1 - e, 0, 1) ** 1.5
    a = a * (0.9 + 0.12 * nz[..., None])
    a = a * (1 - burn[..., None] * 0.55) + np.array([0.45, 0.28, 0.12]) * burn[..., None] * 0.55
    save(a, 'barco_mapa')


# ================================================================== VOLCÁN

def volcan_roca():
    """Roca volcánica de la pista: basalto oscuro en placas poligonales (celdas de Voronoi) con
    las grietas incandescentes entre placas. La luz de las grietas va en el canal emisivo del
    material (volcan_lava_glow); aquí van color y relieve."""
    n = 2048
    rng = np.random.default_rng(2020)
    x, y = grid(n)
    pts = rng.uniform(0, n, size=(70, 2))
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    for (px, py) in pts:
        dd = np.sqrt(_wrapd(x, px, n) ** 2 + _wrapd(y, py, n) ** 2)
        d2 = np.minimum(d2, np.maximum(d1, dd))
        d1 = np.minimum(d1, dd)
    edge = d2 - d1
    nz = noise(n, beta=2.3)
    fine = noise(n, beta=0.9)
    pores = noise(n, beta=0.3)
    c = col('#3A3236')[None, None, :] * (0.75 + 0.4 * nz[..., None]) * (0.85 + 0.2 * fine[..., None])
    vesic = pores > 0.72
    c = np.where(vesic[..., None], c * 0.55, c)
    crack = np.clip(1 - edge / 18.0, 0, 1)
    hot = np.clip(1 - edge / 7.0, 0, 1)
    glow = col('#FF6A1A')[None, None, :] * crack[..., None] ** 2 + col('#FFD34A')[None, None, :] * hot[..., None] ** 3
    c = c * (1 - crack[..., None] * 0.9) + glow
    plate = np.clip(edge / 30.0, 0, 1)
    h = plate * 0.8 + fine * 0.15 - vesic * 0.1
    save(c, 'volcan_roca')
    normals(h, 6.0, 'volcan_roca')
    g = np.stack([crack ** 2 * 1.0 + hot ** 3, crack ** 2 * 0.42 + hot ** 3 * 0.8, crack ** 2 * 0.1 + hot ** 3 * 0.3], -1)
    save(np.clip(g, 0, 1), 'volcan_roca_glow')


def volcan_ceniza():
    """Suelo de ceniza y lapilli: tierra gris oscura con piedrecitas rojizas y polvo claro."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=0.5)
    pebbles = noise(n, beta=1.2)
    c = col('#4E4446')[None, None, :] * (0.8 + 0.3 * nz[..., None])
    red = pebbles > 0.7
    c = np.where(red[..., None], col('#7A3A2A')[None, None, :] * (0.8 + 0.3 * fine[..., None]), c)
    dust = np.clip((nz - 0.6) * 3, 0, 1)
    c = c * (1 - dust[..., None] * 0.3) + col('#9A8E88')[None, None, :] * dust[..., None] * 0.3
    c = c * (0.9 + 0.12 * fine[..., None])
    h = pebbles * 0.6 + fine * 0.3
    save(c, 'volcan_ceniza')
    normals(h, 4.0, 'volcan_ceniza')


def volcan_lava():
    """Lava (la usa el shader del río): costras negras flotando sobre lava naranja y amarilla."""
    n = 1024
    rng = np.random.default_rng(21)
    x, y = grid(n)
    pts = rng.uniform(0, n, size=(40, 2))
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    for (px, py) in pts:
        dd = np.sqrt(_wrapd(x, px, n) ** 2 + _wrapd(y, py, n) ** 2)
        d2 = np.minimum(d2, np.maximum(d1, dd))
        d1 = np.minimum(d1, dd)
    edge = d2 - d1
    nz = noise(n, beta=2.0)
    crust = np.clip((edge - 14) / 20.0, 0, 1) * np.clip((nz - 0.25) * 3, 0, 1)
    heat = np.clip(1 - edge / 40.0, 0, 1)
    hot = col('#FF5A10')[None, None, :] * (0.8 + 0.3 * nz[..., None]) + col('#FFE070')[None, None, :] * heat[..., None] ** 2
    c = hot * (1 - crust[..., None]) + col('#2A1E1E')[None, None, :] * crust[..., None]
    a = np.concatenate([np.clip(c, 0, 1), crust[..., None]], -1)
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'volcan_lava.png'), optimize=True)


# ================================================================== POLO NORTE

def polo_hielo():
    """Camino de hielo: hielo azul claro con grietas blancas, burbujas atrapadas, nieve en polvo
    en los bordes y huellas de trineo. Cubre los 8,6 m de la pista."""
    n = 2048
    rng = np.random.default_rng(21)
    x, y = grid(n)
    nz = noise(n, beta=2.4)
    fine = noise(n, beta=0.9)
    deep = noise(n, beta=3.0)
    c = col('#BFE6F6')[None, None, :] * (0.85 + 0.15 * deep[..., None]) + col('#7FC0E8')[None, None, :] * (nz[..., None] - 0.5) * 0.3
    pts = rng.uniform(0, n, size=(50, 2))
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    for (px, py) in pts:
        dd = np.sqrt(_wrapd(x, px, n) ** 2 + _wrapd(y, py, n) ** 2)
        d2 = np.minimum(d2, np.maximum(d1, dd))
        d1 = np.minimum(d1, dd)
    crack = np.clip(1 - (d2 - d1) / 4.0, 0, 1) * (fine > 0.35)
    c = c * (1 - crack[..., None] * 0.5) + crack[..., None] * 0.5
    bub = (noise(n, beta=0.2) > 0.86)
    c = np.where(bub[..., None], c * 0.9 + 0.12, c)
    u = x / n
    snow = np.clip((np.abs(u - 0.5) - 0.36) * 9 + (nz - 0.5) * 1.2, 0, 1)
    c = c * (1 - snow[..., None]) + col('#F8FCFF')[None, None, :] * (0.95 + 0.05 * fine[..., None]) * snow[..., None]
    # dos rodadas del trineo a lo largo
    for cu in (0.38, 0.62):
        rut = np.exp(-((u - cu) / 0.006) ** 2)
        c = c * (1 - rut[..., None] * 0.25) + col('#9ED2EE')[None, None, :] * rut[..., None] * 0.25
    h = snow * 0.8 - crack * 0.3 + fine * 0.1
    save(c, 'polo_hielo')
    normals(h, 4.0, 'polo_hielo')


def polo_nieve():
    """Nieve: blanco azulado con ondulaciones del viento, brillos y sombras suaves."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.6)
    fine = noise(n, beta=0.8)
    sp = noise(n, beta=0.0)
    waves = np.sin((x * 0.7 + y * 0.3) / n * math.tau * 6 + nz * 6) * 0.5 + 0.5
    c = col('#F4F9FF')[None, None, :] * (0.9 + 0.1 * waves[..., None]) * (0.93 + 0.07 * nz[..., None])
    c = c * (1 - (1 - fine[..., None]) * 0.05) + col('#C8DEF4')[None, None, :] * (1 - waves[..., None]) * 0.08
    sparkle = sp > 0.985
    c = np.where(sparkle[..., None], 1.0, c)
    h = waves * 0.5 + nz * 0.4 + fine * 0.1
    save(c, 'polo_nieve')
    normals(h, 3.0, 'polo_nieve')


def polo_regalos():
    """4 papeles de regalo (polo_regalo0..3, 512 px cada uno): rayas de caramelo, estrellas, copos
    y lunares (la cinta y el lazo van en la malla)."""
    N = 512
    pal = [((210, 30, 50), (255, 255, 255)), ((30, 120, 70), (255, 214, 80)), ((40, 90, 190), (240, 248, 255)), ((150, 60, 170), (255, 200, 230))]
    for i, (bg, fg) in enumerate(pal):
        s = S2
        im = Image.new('RGB', (N * s, N * s), bg)
        d = ImageDraw.Draw(im)
        if i == 0:
            for k in range(-8, 16):
                x0 = k * 64 * s
                d.polygon([(x0, 0), (x0 + 30 * s, 0), (x0 + 30 * s + N * s, N * s), (x0 + N * s, N * s)], fill=fg)
        elif i == 1:
            for k in range(25):
                cx, cy = ((k % 5) * 104 + 52 + (k // 5 % 2) * 52) * s, (k // 5 * 104 + 52) * s
                pts = []
                for q in range(10):
                    a = -math.pi / 2 + q * math.pi / 5
                    rr = (30 if q % 2 == 0 else 13) * s
                    pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
                d.polygon(pts, fill=fg)
        elif i == 2:
            for k in range(16):
                cx, cy = ((k % 4) * 128 + 64 + (k // 4 % 2) * 32) * s, (k // 4 * 128 + 64) * s
                for q in range(6):
                    a = q * math.pi / 3
                    d.line([(cx, cy), (cx + math.cos(a) * 36 * s, cy + math.sin(a) * 36 * s)], fill=fg, width=6 * s)
                    for b in (-0.5, 0.5):
                        mx, my = cx + math.cos(a) * 22 * s, cy + math.sin(a) * 22 * s
                        d.line([(mx, my), (mx + math.cos(a + b) * 12 * s, my + math.sin(a + b) * 12 * s)], fill=fg, width=4 * s)
        else:
            for k in range(64):
                cx, cy = ((k % 8) * 64 + 32 + (k // 8 % 2) * 32) * s, (k // 8 * 64 + 32) * s
                d.ellipse([cx - 14 * s, cy - 14 * s, cx + 14 * s, cy + 14 * s], fill=fg)
        im = im.resize((N, N), Image.LANCZOS)
        a = np.array(im).astype(float) / 255.0
        nz = noise(N, beta=2.0)
        a = a * (0.94 + 0.08 * nz[..., None])
        save(a, 'polo_regalo%d' % i)


def polo_taller():
    """Tablas del taller de los duendes: madera roja pintada en tablas verticales con la pintura
    gastada y vetas."""
    n = 1024
    rng = np.random.default_rng(23)
    c, h = _planks(n, 8, rng, '#B8262E', '#5A1014', nails=False)
    c = np.transpose(c, (1, 0, 2))
    h = h.T
    wood, _ = _planks(n, 8, rng, '#C89A5E', '#6A4A2A', nails=False)
    wood = np.transpose(wood, (1, 0, 2))
    chip = noise(n, beta=1.5) > 0.8
    c = np.where(chip[..., None], wood, c)
    save(c, 'polo_taller')
    normals(h, 5.0, 'polo_taller')


FUNCS = {'castillo_adarve': castillo_adarve, 'castillo_muro': castillo_muro, 'castillo_estandartes': castillo_estandartes,
         'castillo_tapiz': castillo_tapiz,
         'barco_cubierta': barco_cubierta, 'barco_casco': barco_casco, 'barco_vela': barco_vela, 'barco_mapa': barco_mapa,
         'volcan_roca': volcan_roca, 'volcan_ceniza': volcan_ceniza, 'volcan_lava': volcan_lava,
         'polo_hielo': polo_hielo, 'polo_nieve': polo_nieve, 'polo_regalos': polo_regalos, 'polo_taller': polo_taller}

if __name__ == '__main__':
    only = sys.argv[1].split(',') if len(sys.argv) > 1 else None
    for k, fn in FUNCS.items():
        if only is None or k in only:
            fn()
            print(k)
    print('hecho')
