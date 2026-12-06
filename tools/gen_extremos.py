"""Texturas de la montaña de hielo, la caverna y el fondo marino (6 dic 2026; Pablo: «Más
escenarios. Ya que no habrá límite de número de misiones necesitamos más escenarios y personajes:
Montaña de hielo y yeti, Caverna, Undersea»).
Mismo método que tools/gen_hamburgueseria.py (ruido periódico, sin costuras, normales OpenGL).
    python3 tools/gen_extremos.py [nombre,nombre...]
Crea en assets/tex/:
  hielo:   hielo_pista(+_n) nieve(+_n) roca_nieve(+_n) madera_refugio(+_n)
  caverna: vias_mina(+_n) roca_cueva(+_n) suelo_cueva(+_n) pinturas_cueva
  fondo:   cubierta(+_n) arena_mar(+_n) coral_roca(+_n)
Las pinturas de la caverna son dibujos propios al estilo rupestre (soldaditos, osos, el yeti).
"""
import os
import math
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
import gen_hamburgueseria as H   # noqa: E402  (ruido, guardado, normales)

noise, save, normals, col, grid = H.noise, H.save, H.normals, H.col, H.grid
RNG = np.random.default_rng(2414)


def _periodic_dist(n, pts):
    """Distancia (periódica) al punto más cercano y al segundo: celdas de Voronoi sin costuras."""
    x, y = grid(n)
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    idx = np.zeros((n, n), dtype=int)
    for k, (px, py) in enumerate(pts):
        dx = np.abs(x - px)
        dx = np.minimum(dx, n - dx)
        dy = np.abs(y - py)
        dy = np.minimum(dy, n - dy)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        idx = np.where(closer, k, idx)
        d1 = np.where(closer, d, d1)
    return d1, d2, idx


# ================================================================== MONTAÑA DE HIELO

def hielo_pista():
    """Pista de la montaña: hielo de glaciar azul con grietas (celdas), burbujas atrapadas, escarcha
    y nieve en polvo amontonada en los dos bordes (la textura cubre la pista de lado a lado)."""
    n = 1024
    x, y = grid(n)
    pts = RNG.uniform(0, n, size=(26, 2))
    d1, d2, idx = _periodic_dist(n, pts)
    crack = np.clip(1.0 - (d2 - d1) / 7.0, 0, 1)
    nz = noise(n, beta=2.4)
    fine = noise(n, beta=0.8)
    shade = (idx * 37 % 11) / 11.0
    deep = col('#3E8FD0')
    light = col('#CDEFFF')
    t = np.clip(0.35 + 0.45 * nz + 0.15 * shade - 0.2, 0, 1)
    c = deep[None, None, :] * (1 - t[..., None]) + light[None, None, :] * t[..., None]
    # vetas blancas dentro del hielo y burbujas
    streak = np.clip((noise(n, beta=1.6) - 0.62) * 5, 0, 1)
    c = c * (1 - streak[..., None] * 0.5) + np.array([0.95, 0.99, 1.0]) * streak[..., None] * 0.5
    bub = fine > 0.83
    c = np.where(bub[..., None], np.array([0.9, 0.97, 1.0])[None, None, :], c)
    # grietas: blancas por dentro con borde oscuro
    c = c * (1 - crack[..., None] * 0.55) + np.array([0.12, 0.3, 0.55]) * crack[..., None] * 0.55
    thin = np.clip(1.0 - (d2 - d1) / 2.2, 0, 1)
    c = c * (1 - thin[..., None]) + np.array([0.96, 0.99, 1.0]) * thin[..., None]
    # escarcha en manchas
    frost = np.clip((nz - 0.55) * 3.0 + (fine - 0.5) * 0.6, 0, 1) * 0.55
    c = c * (1 - frost[..., None]) + np.array([0.93, 0.97, 1.0]) * frost[..., None]
    # nieve en los bordes (u = x/n de 0 a 1 de lado a lado)
    u = x / n
    edge = np.minimum(u, 1 - u)
    lim = 0.09 + 0.05 * noise(n, beta=2.6)
    snow = np.clip((lim - edge) / 0.03, 0, 1)
    sn = np.array([0.97, 0.98, 1.0])[None, None, :] * (0.9 + 0.1 * fine[..., None])
    c = c * (1 - snow[..., None]) + sn * snow[..., None]
    h = (1 - crack) * 0.4 + snow * 0.8 + frost * 0.15 + fine * 0.04
    save(c, 'hielo_pista')
    normals(h, 5.0, 'hielo_pista')


def nieve():
    """Nieve del suelo: blanco azulado con ondas de viento, huellas, sombras azules y destellos."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.6)
    mid = noise(n, beta=1.8)
    fine = noise(n, beta=0.5)
    waves = 0.5 + 0.5 * np.sin((y / n * 6 + nz * 1.8) * math.tau)
    h = nz * 0.7 + waves * 0.18 + mid * 0.12
    c = np.array([0.93, 0.96, 1.0])[None, None, :] * (0.86 + 0.16 * h[..., None])
    shadow = np.clip((0.45 - h) * 2.0, 0, 1) * 0.25
    c = c * (1 - shadow[..., None]) + np.array([0.55, 0.7, 0.95]) * shadow[..., None]
    spark = fine > 0.9
    c = np.where(spark[..., None], np.array([1.0, 1.0, 1.0])[None, None, :], c)
    save(c, 'nieve')
    normals(h, 6.0, 'nieve')


def roca_nieve():
    """Roca gris de montaña con estratos y nieve en lo alto de los salientes."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=0.9)
    strata = 0.5 + 0.5 * np.sin((y / n * 9 + nz * 2.5) * math.tau)
    h = nz * 0.6 + strata * 0.3 + fine * 0.1
    rock = col('#6E7686')[None, None, :] * (0.65 + 0.5 * h[..., None])
    rock = rock * (1 - strata[..., None] * 0.08) + col('#8C7A6A')[None, None, :] * strata[..., None] * 0.08
    snow = np.clip((h - 0.58) * 6.0, 0, 1)
    c = rock * (1 - snow[..., None]) + np.array([0.94, 0.97, 1.0]) * snow[..., None]
    save(c, 'roca_nieve')
    normals(h, 7.0, 'roca_nieve')


def madera_refugio():
    """Troncos del refugio de montaña: tablas horizontales de pino con vetas y nudos."""
    n = 512
    x, y = grid(n)
    nz = noise(n, beta=2.0)
    fine = noise(n, beta=0.8)
    p = 64.0
    v = (y % p) / p
    round_ = np.sin(v * math.pi) ** 0.6
    grain = 0.5 + 0.5 * np.sin((x / n * 3 + nz * 3 + (y // p) * 0.37) * math.tau * 4)
    c = col('#A0663A')[None, None, :] * (0.55 + 0.45 * round_[..., None]) * (0.85 + 0.18 * grain[..., None]) * (0.95 + 0.08 * fine[..., None])
    knot = np.clip((noise(n, beta=0.3) - 0.93) * 20, 0, 1)
    c = c * (1 - knot[..., None] * 0.5)
    h = round_ * 0.8 + grain * 0.06
    save(c, 'madera_refugio')
    normals(h, 6.0, 'madera_refugio')


# ================================================================== CAVERNA

def vias_mina():
    """Pista de la caverna: vía de vagonetas. Traviesas de madera de lado a lado sobre grava, con
    dos raíles de hierro a lo largo y las tablas de un pasillo de madera junto a cada borde.
    1024 x 1024 = 8,6 m de ancho; se repite a lo largo."""
    n = 1024
    x, y = grid(n)
    u = x / n
    nz = noise(n, beta=2.0)
    fine = noise(n, beta=0.7)
    # grava
    grav = noise(n, beta=0.4)
    c = col('#5A4E48')[None, None, :] * (0.6 + 0.6 * grav[..., None]) * (0.9 + 0.2 * nz[..., None])
    h = grav * 0.3
    # traviesas cada 128 px (1,07 m)
    p = 128.0
    v = (y % p) / p
    tie = (np.abs(v - 0.5) < 0.2) & (np.abs(u - 0.5) < 0.36)
    tround = np.cos(np.clip((v - 0.5) / 0.2, -1, 1) * math.pi * 0.5) ** 0.5
    grain = 0.5 + 0.5 * np.sin((u * 14 + nz * 2) * math.tau)
    wood = col('#6E4A2E')[None, None, :] * (0.6 + 0.4 * tround[..., None]) * (0.85 + 0.2 * grain[..., None])
    c = np.where(tie[..., None], wood, c)
    h = np.where(tie, 0.55 + tround * 0.2, h)
    # clavos de las traviesas
    for rx in (0.33, 0.67):
        for dx in (-0.025, 0.025):
            nail = tie & ((u - rx - dx) ** 2 * n * n + ((v - 0.5) * p) ** 2 < 36)
            c = np.where(nail[..., None], np.array([0.25, 0.24, 0.26])[None, None, :], c)
    # raíles: dos a lo largo
    for rx in (0.33, 0.67):
        d = np.abs(u - rx)
        rail = d < 0.012
        top = d < 0.006
        steel = np.array([0.42, 0.4, 0.42]) * (0.85 + 0.2 * fine[..., None])
        rust = np.clip((nz - 0.5) * 2.0, 0, 1)[..., None] * 0.5
        rc = steel * (1 - rust) + np.array([0.55, 0.3, 0.16]) * rust
        c = np.where(rail[..., None], rc, c)
        c = np.where(top[..., None], np.array([0.78, 0.78, 0.8])[None, None, :] * (0.9 + 0.1 * fine[..., None]), c)
        h = np.where(rail, 1.0, h)
    # pasillo de tablas junto a cada borde
    side = (u < 0.13) | (u > 0.87)
    pw = 1024 / 7.0
    plank_v = (y % pw) / pw
    seam = np.abs(plank_v - 0.5) > 0.47
    pc = col('#8A5E3A')[None, None, :] * (0.75 + 0.3 * nz[..., None]) * (0.88 + 0.14 * grain[..., None])
    pc = np.where(seam[..., None], col('#3A2618')[None, None, :], pc)
    c = np.where(side[..., None], pc, c)
    h = np.where(side, 0.6 - seam * 0.3, h)
    # borde: viga oscura
    beam = (np.abs(u - 0.13) < 0.008) | (np.abs(u - 0.87) < 0.008)
    c = np.where(beam[..., None], col('#2A1C12')[None, None, :], c)
    save(c, 'vias_mina')
    normals(h, 10.0, 'vias_mina')


def roca_cueva():
    """Roca de la caverna: piedra oscura violácea con estratos, vetas brillantes y humedad."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.3)
    mid = noise(n, beta=1.5)
    fine = noise(n, beta=0.8)
    strata = 0.5 + 0.5 * np.sin((y / n * 7 + nz * 3) * math.tau)
    h = nz * 0.6 + strata * 0.25 + mid * 0.15
    c = col('#6A5A74')[None, None, :] * (0.5 + 0.7 * h[..., None])
    c = c * (1 - strata[..., None] * 0.15) + col('#7A5E4A')[None, None, :] * strata[..., None] * 0.15
    vein = np.clip(1.0 - np.abs(mid - 0.5) * 40, 0, 1) * (nz > 0.45)
    c = c * (1 - vein[..., None]) + col('#7FE6FF')[None, None, :] * vein[..., None]
    wet = np.clip((fine - 0.7) * 3, 0, 1) * 0.15
    c = c + wet[..., None] * 0.4
    save(np.clip(c, 0, 1), 'roca_cueva')
    normals(h, 8.0, 'roca_cueva')


def suelo_cueva():
    """Suelo de la caverna: tierra oscura con piedras, charcos que brillan y polvo de cristal."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=0.6)
    peb = noise(n, beta=1.0)
    stones = np.clip((peb - 0.66) * 8, 0, 1)
    c = col('#54485A')[None, None, :] * (0.7 + 0.5 * nz[..., None])
    c = c * (1 - stones[..., None]) + col('#6A6070')[None, None, :] * (0.8 + 0.3 * fine[..., None]) * stones[..., None]
    pud = np.clip((0.22 - nz) * 12, 0, 1)
    c = c * (1 - pud[..., None]) + col('#2A5A6E')[None, None, :] * pud[..., None]
    glint = (fine > 0.93) & (nz > 0.4)
    c = np.where(glint[..., None], col('#B48CFF')[None, None, :], c)
    h = nz * 0.4 + stones * 0.4 - pud * 0.2
    save(c, 'suelo_cueva')
    normals(h, 6.0, 'suelo_cueva')


def _stick(d, x, y, s, c, gun=True):
    """Soldadito rupestre: monigote con casco y fusil."""
    w = max(3, int(s * 0.09))
    d.ellipse([x - s * 0.12, y - s * 0.95, x + s * 0.12, y - s * 0.72], fill=c)
    d.chord([x - s * 0.17, y - s * 1.02, x + s * 0.17, y - s * 0.8], 180, 360, fill=c)
    d.line([(x, y - s * 0.72), (x, y - s * 0.3)], fill=c, width=w)
    d.line([(x, y - s * 0.3), (x - s * 0.2, y)], fill=c, width=w)
    d.line([(x, y - s * 0.3), (x + s * 0.2, y)], fill=c, width=w)
    d.line([(x, y - s * 0.6), (x + s * 0.3, y - s * 0.55)], fill=c, width=w)
    if gun:
        d.line([(x + s * 0.05, y - s * 0.5), (x + s * 0.55, y - s * 0.7)], fill=c, width=w)


def _bear(d, x, y, s, c):
    """Oso rupestre de perfil."""
    d.ellipse([x - s * 0.6, y - s * 0.7, x + s * 0.45, y - s * 0.15], fill=c)
    d.ellipse([x + s * 0.3, y - s * 0.85, x + s * 0.7, y - s * 0.45], fill=c)
    d.ellipse([x + s * 0.32, y - s * 0.95, x + s * 0.44, y - s * 0.8], fill=c)
    for lx in (-0.45, -0.2, 0.1, 0.3):
        d.rectangle([x + s * lx, y - s * 0.3, x + s * (lx + 0.12), y], fill=c)


def _yeti(d, x, y, s, c):
    d.ellipse([x - s * 0.35, y - s * 1.3, x + s * 0.35, y - s * 0.3], fill=c)
    d.ellipse([x - s * 0.22, y - s * 1.6, x + s * 0.22, y - s * 1.15], fill=c)
    for sd in (-1, 1):
        d.line([(x + sd * s * 0.3, y - s * 1.0), (x + sd * s * 0.7, y - s * 1.35)], fill=c, width=int(s * 0.14))
        d.rectangle([x + sd * s * 0.12 - s * 0.08, y - s * 0.45, x + sd * s * 0.12 + s * 0.08, y], fill=c)


def _mammoth(d, x, y, s, c):
    d.ellipse([x - s * 0.7, y - s * 0.9, x + s * 0.5, y - s * 0.2], fill=c)
    d.ellipse([x + s * 0.25, y - s * 0.95, x + s * 0.75, y - s * 0.45], fill=c)
    d.line([(x + s * 0.7, y - s * 0.6), (x + s * 0.85, y - s * 0.1)], fill=c, width=int(s * 0.1))
    d.arc([x + s * 0.4, y - s * 0.6, x + s * 1.1, y - s * 0.05], 20, 160, fill=(240, 230, 210), width=int(s * 0.05))
    for lx in (-0.55, -0.3, 0.05, 0.3):
        d.rectangle([x + s * lx, y - s * 0.35, x + s * (lx + 0.15), y], fill=c)


def _hand(d, x, y, s, c):
    d.rounded_rectangle([x - s * 0.22, y - s * 0.15, x + s * 0.22, y + s * 0.35], radius=s * 0.1, fill=c)
    d.line([(x, y + s * 0.3), (x, y + s * 0.55)], fill=c, width=int(s * 0.24))
    for k, a in enumerate((-62, -14, 0, 14, 28)):
        r = math.radians(a - 90)
        bx = x - s * 0.24 if k == 0 else x - s * 0.17 + (k - 1) * s * 0.113
        by = y + (s * 0.12 if k == 0 else -s * 0.1)
        ln = s * (0.3 if k == 0 else (0.5 if k in (2, 3) else 0.42))
        d.line([(bx, by), (bx + math.cos(r) * ln, by + math.sin(r) * ln)], fill=c, width=int(s * 0.085))
        d.ellipse([bx + math.cos(r) * ln - s * 0.045, by + math.sin(r) * ln - s * 0.045, bx + math.cos(r) * ln + s * 0.045, by + math.sin(r) * ln + s * 0.045], fill=c)


def pinturas_cueva():
    """Atlas de 4 pinturas rupestres para las paredes (cada una 512 x 512): soldaditos contra
    osos, la caza del mamut de peluche, el yeti y manos en negativo; ocre, rojo y carbón sobre
    roca clara."""
    W = 512
    atlas = Image.new('RGBA', (W * 4, W), (0, 0, 0, 0))
    ochre = (196, 98, 40, 255)
    red = (150, 40, 30, 255)
    char = (40, 30, 30, 255)
    for i in range(4):
        base = noise(W, beta=2.0)
        rough = noise(W, beta=0.8)
        x, y = grid(W)
        cx, cy = x - W / 2, y - W / 2
        blob = np.sqrt(cx * cx + cy * cy) / (W * 0.5) + (base - 0.5) * 0.4
        alpha = np.clip((0.95 - blob) * 6, 0, 1)
        stone = col('#B8A08A')[None, None, :] * (0.75 + 0.35 * base[..., None])
        a = np.concatenate([stone, alpha[..., None]], -1)
        im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA')
        d = ImageDraw.Draw(im)
        if i == 0:
            for k in range(4):
                _stick(d, 80 + k * 52, 380 - (k % 2) * 14, 150, ochre if k % 2 else red)
            _bear(d, 360, 330, 160, char)
            _bear(d, 410, 420, 90, char)
        elif i == 1:
            _mammoth(d, 250, 330, 230, char)
            for k in range(3):
                _stick(d, 90 + k * 40, 430, 110, red)
                d.line([(110 + k * 40, 380), (190 + k * 40, 330)], fill=red, width=5)
        elif i == 2:
            _yeti(d, 260, 430, 230, (230, 235, 245, 255))
            _yeti(d, 260, 430, 222, (90, 120, 160, 255))
            for k in range(5):
                d.ellipse([60 + k * 90, 70, 82 + k * 90, 92], fill=ochre)
        else:
            for k in range(6):
                _hand(d, 110 + (k % 3) * 150, 160 + (k // 3) * 190, 130, red if k % 2 else ochre)
        # desgaste: se borra a manchas con la textura de la roca
        arr = np.array(im).astype(float) / 255.0
        fade = np.clip((rough - 0.25) * 2.0, 0.55, 1.0)
        stone_rgb = stone * 1.0
        arr[..., :3] = arr[..., :3] * fade[..., None] + stone_rgb * (1 - fade[..., None])
        im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), 'RGBA').filter(ImageFilter.GaussianBlur(0.8))
        atlas.paste(im, (i * W, 0))
    atlas.save(os.path.join(H.OUT, 'pinturas_cueva.png'), optimize=True)


# ================================================================== FONDO MARINO

def cubierta():
    """Pista del fondo marino: tablas de la cubierta de un barco hundido a lo largo, con algas,
    percebes, lapas y clavos oxidados; en los bordes la regala con musgo."""
    n = 1024
    x, y = grid(n)
    u = x / n
    nz = noise(n, beta=2.0)
    fine = noise(n, beta=0.7)
    pw = n / 9.0
    k = np.floor(x / pw)
    t = (x % pw) / pw
    round_ = np.sin(t * math.pi) ** 0.4
    seam = (t < 0.04) | (t > 0.96)
    grain = 0.5 + 0.5 * np.sin((y / n * 3 + nz * 2 + k * 0.31) * math.tau * 5)
    shade = 0.85 + 0.15 * np.sin(k * 2.7)
    c = col('#9A7550')[None, None, :] * (0.68 + 0.4 * round_[..., None]) * (0.85 + 0.18 * grain[..., None]) * shade[..., None]
    # juntas transversales de las tablas (desfasadas)
    jp = (y + (k * 173) % n) % (n * 0.5)
    joint = jp < 4
    c = np.where((seam | joint)[..., None], col('#1E2A26')[None, None, :], c)
    # algas verdes a manchas y lama
    alg = np.clip((nz - 0.5) * 3.5 + (fine - 0.5) * 0.8, 0, 1)
    c = c * (1 - alg[..., None] * 0.6) + col('#4E9A44')[None, None, :] * alg[..., None] * 0.6
    # percebes y lapas (puntitos claros con centro oscuro)
    bar = noise(n, beta=0.2)
    b1 = bar > 0.9
    c = np.where(b1[..., None], col('#E8E2D0')[None, None, :], c)
    b2 = bar > 0.95
    c = np.where(b2[..., None], col('#4A3A30')[None, None, :], c)
    # clavos oxidados
    nail = ((y % (n * 0.5)) < 10) & (np.abs(t - 0.5) < 0.06)
    c = np.where(nail[..., None], col('#8A4A22')[None, None, :], c)
    # tono azul del agua
    c = c * np.array([0.82, 0.95, 1.05])
    h = round_ * 0.7 - seam * 0.3 - joint * 0.2 + alg * 0.1 + b1 * 0.3
    save(np.clip(c, 0, 1), 'cubierta')
    normals(h, 9.0, 'cubierta')


def arena_mar():
    """Arena del fondo con ondas (rizos), conchitas y piedrecitas."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.4)
    fine = noise(n, beta=0.5)
    ripple = 0.5 + 0.5 * np.sin((y / n * 16 + nz * 3.0 + x / n * 2) * math.tau)
    ripple = ripple ** 2.2
    h = ripple * 0.7 + nz * 0.25 + fine * 0.05
    c = col('#F2DDA8')[None, None, :] * (0.62 + 0.5 * h[..., None])
    dots = noise(n, beta=0.2)
    shell = dots > 0.93
    c = np.where(shell[..., None], col('#FFF2E8')[None, None, :], c)
    peb = dots < 0.05
    c = np.where(peb[..., None], col('#8A8070')[None, None, :], c)
    save(np.clip(c, 0, 1), 'arena_mar')
    normals(h, 6.0, 'arena_mar')


def coral_roca():
    """Roca de arrecife: piedra porosa con coral incrustado (rosa, naranja, morado) y agujeritos."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.0)
    mid = noise(n, beta=1.3)
    fine = noise(n, beta=0.5)
    pores = np.clip((0.2 - fine) * 8, 0, 1)
    m2 = noise(n, beta=2.6)
    patch = np.clip(np.floor(m2 * 5.5).astype(int), 0, 4) % 4
    pal = np.array([col('#C8A890'), col('#FF7E8E'), col('#FF9E4A'), col('#A06ED8')])
    base = pal[patch] * (0.7 + 0.4 * nz[..., None])
    bump = 0.5 + 0.5 * np.sin(mid * 40)
    c = base * (0.85 + 0.2 * bump[..., None]) * (1 - pores[..., None] * 0.6)
    h = nz * 0.6 + mid * 0.3 - pores * 0.4
    save(np.clip(c, 0, 1), 'coral_roca')
    normals(h, 8.0, 'coral_roca')


FUNCS = {'hielo_pista': hielo_pista, 'nieve': nieve, 'roca_nieve': roca_nieve, 'madera_refugio': madera_refugio,
         'vias_mina': vias_mina, 'roca_cueva': roca_cueva, 'suelo_cueva': suelo_cueva, 'pinturas_cueva': pinturas_cueva,
         'cubierta': cubierta, 'arena_mar': arena_mar, 'coral_roca': coral_roca}

if __name__ == '__main__':
    only = sys.argv[1].split(',') if len(sys.argv) > 1 else None
    for k, fn in FUNCS.items():
        if only is None or k in only:
            fn()
            print(k)
    print('hecho')
