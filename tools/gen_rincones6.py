"""Texturas de los rincones 14 a 17 (6 dic 2026; Pablo aprobó «Todos ellos. Adelante! Como
siempre con máxima definición y resolución en escenarios, objetos y personajes propios»):
cocina, feria nocturna, casa encantada de Halloween y fábrica de juguetes.
Mismo método que tools/gen_hamburgueseria.py (ruido periódico, sin costuras, normales OpenGL).
    python3 tools/gen_rincones6.py [nombre,nombre...]
Crea en assets/tex/ (todas con prefijo del rincón para no pisar las de otros hilos):
  cocina:    cocina_tabla(+_n) cocina_marmol(+_n) cocina_azulejo(+_n) cocina_suelo(+_n)
             cocina_madera(+_n) cocina_laminas
  feria:     feria_tablas(+_n) feria_cesped(+_n) feria_lona feria_carteles feria_madera(+_n)
  encantada: encantada_alfombra(+_n) encantada_tablas(+_n) encantada_papel(+_n)
             encantada_boiserie(+_n) encantada_cuadros encantada_telarana
  fábrica:   fabrica_cinta(+_n) fabrica_chapa(+_n) fabrica_ladrillo(+_n) fabrica_rayas
             fabrica_carteles
Las pistas (tabla, tablas de feria, alfombra, cinta) van de borde a borde (8,6 m) a 2048 px.
Todo dibujado aquí: carteles, cuadros y láminas son originales (nada de marcas ni personajes).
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
S2 = 2


def _font(px):
    return H._font(px)


def _text(d, xy, txt, px, fill, outline=(30, 20, 40), sw=None, anchor='mm'):
    H._text(d, xy, txt, px, fill, outline, sw, anchor)


def _fit_text(d, xy, txt, max_w, px, fill, outline=(30, 20, 40)):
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


def _wrapd(x, y, cx, cy, n):
    """Distancia con vuelta (textura sin costuras)"""
    dx = np.minimum((x - cx) % n, (cx - x) % n)
    dy = np.minimum((y - cy) % n, (cy - y) % n)
    return np.sqrt(dx * dx + dy * dy)


def _arr(im):
    return np.array(im).astype(float) / 255.0


def _wood(n, base, dark, ring_k=18.0, seed=0, along_y=True):
    """Veta de madera a lo largo de Y (o X): anillos ondulados con ruido."""
    x, y = grid(n)
    nz = noise(n, beta=2.6)
    nz2 = noise(n, beta=1.2)
    u = (x if along_y else y) / n
    g = np.sin((u * ring_k + nz * 3.0 + (seed * 0.37)) * math.tau) * 0.5 + 0.5
    g = g ** 3
    c = col(base)[None, None, :] * (1 - g[..., None] * 0.35) + col(dark)[None, None, :] * g[..., None] * 0.35
    c = c * (0.9 + 0.14 * nz2[..., None])
    return c, g, nz


# ================================================================== COCINA

def cocina_tabla():
    """Pista de la cocina: tabla de cortar de madera de haya hecha de listones encolados a lo
    largo, con cortes de cuchillo, manchas de tomate y de remolacha, y el canto redondeado."""
    n = 1024 * S2
    x, y = grid(n)
    strips = 9
    sw = n / strips
    k = np.floor(x / sw).astype(int)
    tones = [col(c) for c in ('#E8C08A', '#DDB27A', '#EBC995', '#D6A86E', '#E3BB84', '#EFD0A0', '#D9AE76', '#E6BF8A', '#DFB47E')]
    tone = np.stack([tones[i % 9] for i in range(strips)])[k]
    nz = noise(n, beta=2.4)
    fine = noise(n, beta=0.8)
    grain = np.sin((x / n * 160.0 + nz * 6.0 + k * 1.7) * math.tau) * 0.5 + 0.5
    c = tone * (0.86 + 0.1 * grain[..., None] + 0.08 * fine[..., None])
    u = x % sw
    seam = np.exp(-(np.minimum(u, sw - u) ** 2) / (2.0 * (1.6 * S2) ** 2))
    c = c * (1 - 0.35 * seam[..., None])
    # bordes de la tabla (las dos orillas de la pista): canto más oscuro y redondeado
    ue = x / n
    edge = np.clip(1 - np.minimum(ue, 1 - ue) / 0.035, 0, 1)
    c = c * (1 - 0.35 * edge[..., None])
    h = grain * 0.15 + fine * 0.1 - seam * 0.6 - edge * 1.0
    rng = np.random.default_rng(14)
    im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))
    hm = Image.fromarray((np.clip(h * 0.5 + 0.5, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    dh = ImageDraw.Draw(hm)
    # cortes de cuchillo: rayas finas en todas direcciones, más en el centro
    for q in range(520):
        cx, cy = rng.normal(0.5, 0.2) * n, rng.uniform(0, n)
        a = rng.uniform(0, math.pi)
        ln = rng.uniform(20, 140) * S2
        x0, y0 = cx - math.cos(a) * ln / 2, cy - math.sin(a) * ln / 2
        x1, y1 = cx + math.cos(a) * ln / 2, cy + math.sin(a) * ln / 2
        d.line([(x0, y0), (x1, y1)], fill=(150, 110, 70), width=max(1, S2))
        dh.line([(x0, y0), (x1, y1)], fill=40, width=max(1, S2))
    # manchas: tomate, remolacha y una de hierbas picadas
    sp = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    ds = ImageDraw.Draw(sp)
    for q in range(5):
        cx, cy = rng.uniform(0.15, 0.85) * n, rng.uniform(0, n)
        r = rng.uniform(25, 60) * S2
        cc = [(200, 40, 40, 70), (140, 20, 70, 60), (90, 120, 40, 55)][q % 3]
        for b in range(14):
            ox, oy = rng.normal(0, r * 0.5, 2)
            rr = r * rng.uniform(0.2, 0.55)
            ds.ellipse([cx + ox - rr, cy + oy - rr * 0.8, cx + ox + rr, cy + oy + rr * 0.8], fill=cc)
    sp = sp.filter(ImageFilter.GaussianBlur(6 * S2))
    im = Image.alpha_composite(im.convert('RGBA'), sp).convert('RGB')
    save(_arr(im), 'cocina_tabla')
    hh = _arr(hm.filter(ImageFilter.GaussianBlur(1)))
    normals(hh - 0.5, 4.0, 'cocina_tabla')


def cocina_marmol():
    """Encimera: mármol blanco con vetas grises y doradas, pulido."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.8)
    nz2 = noise(n, beta=2.2)
    v1 = np.abs(np.sin((x / n + nz * 1.6) * math.tau * 2.0 + nz2 * 3.0))
    vein = np.clip(1 - v1 / 0.14, 0, 1) ** 1.5
    v2 = np.abs(np.sin((y / n * 3.0 + nz2 * 2.2) * math.tau))
    vein2 = np.clip(1 - v2 / 0.08, 0, 1) * 0.8
    c = col('#F4F2EE')[None, None, :] * (0.94 + 0.06 * nz[..., None])
    c = c * (1 - vein[..., None] * 0.45) + col('#8E8A86')[None, None, :] * vein[..., None] * 0.45
    c = c * (1 - vein2[..., None] * 0.4) + col('#C9A867')[None, None, :] * vein2[..., None] * 0.4
    save(c, 'cocina_marmol')
    normals(nz * 0.1 - vein * 0.05, 1.0, 'cocina_marmol')


def cocina_azulejo():
    """Pared: azulejo metro blanco a matacán, con juntas grises y brillo; una fila de azulejos
    hidráulicos azules hace de cenefa."""
    n = 1024
    x, y = grid(n)
    th = n / 16
    tw = th * 2
    row = np.floor(y / th).astype(int)
    xs = x + (row % 2) * tw * 0.5
    u = xs % tw
    v = y % th
    e = np.minimum(np.minimum(u, tw - u), np.minimum(v, th - v))
    nz = noise(n, beta=2.0)
    base = col('#F7F5EF')[None, None, :] * (0.95 + 0.05 * nz[..., None])
    bevel = np.clip(e / 6.0, 0, 1)
    c = base * (0.86 + 0.14 * bevel[..., None])
    # cenefa de azulejos hidráulicos (fila 11)
    hyd = row == 11
    uu = (x % th) / th - 0.5
    vv = (y % th) / th - 0.5
    flower = (np.abs(np.abs(uu) + np.abs(vv) - 0.32) < 0.06) | (np.sqrt(uu ** 2 + vv ** 2) < 0.1)
    hcol = np.where(flower[..., None], col('#F7F5EF')[None, None, :], col('#2B6CB0')[None, None, :])
    c = np.where(hyd[..., None], hcol * (0.86 + 0.14 * bevel[..., None]), c)
    c = np.where((e < 2.2)[..., None], col('#B9B4AA')[None, None, :], c)
    save(c, 'cocina_azulejo')
    normals(bevel * 0.6 + nz * 0.02, 2.0, 'cocina_azulejo')


def cocina_suelo():
    """Suelo: baldosa de barro cocido (terracota) en cuadros grandes con juntas claras."""
    n = 1024
    x, y = grid(n)
    w = n / 4
    u = x % w
    v = y % w
    e = np.minimum(np.minimum(u, w - u), np.minimum(v, w - v))
    cell = (np.floor(x / w) * 7 + np.floor(y / w) * 3) % 5
    nz = noise(n, beta=2.3)
    fine = noise(n, beta=0.7)
    tones = np.array([col('#C8673E'), col('#B95A34'), col('#D27448'), col('#BE6440'), col('#C66C44')])
    c = tones[cell.astype(int)] * (0.88 + 0.16 * nz[..., None]) * (0.95 + 0.06 * fine[..., None])
    bevel = np.clip(e / 10.0, 0, 1)
    c = c * (0.85 + 0.15 * bevel[..., None])
    c = np.where((e < 5)[..., None], col('#E3D6C2')[None, None, :] * (0.9 + 0.1 * fine[..., None]), c)
    save(c, 'cocina_suelo')
    normals(bevel * 0.8 + fine * 0.05, 2.5, 'cocina_suelo')


def cocina_madera():
    """Puertas de los armarios: madera lacada verde salvia con veta (frentes de los muebles bajos)."""
    n = 1024
    c, g, nz = _wood(n, '#8FB39A', '#6E9479', ring_k=10.0, seed=2)
    save(c, 'cocina_madera')
    normals(g * 0.2 + nz * 0.05, 1.5, 'cocina_madera')


def cocina_laminas():
    """4 láminas de la pared de la cocina (atlas 4 x 1, 512 x 768): receta de la tarta de la
    abuela, calendario con frutas, dibujo infantil de una tarta y menú de la semana."""
    W, Hh = 512 * S2, 768 * S2
    atlas = Image.new('RGB', (W * 4, Hh))
    for i in range(4):
        bg = [(252, 246, 228), (255, 255, 255), (255, 252, 240), (40, 46, 44)][i]
        im = Image.new('RGB', (W, Hh), bg)
        d = ImageDraw.Draw(im)
        if i == 0:
            _fit_text(d, (W * 0.5, Hh * 0.09), 'TARTA DE\nLA ABUELA', W * 0.86, Hh * 0.07, (190, 60, 50), outline=(252, 246, 228))
            cx, cy = W * 0.5, Hh * 0.38
            d.ellipse([cx - W * 0.34, cy + Hh * 0.04, cx + W * 0.34, cy + Hh * 0.13], fill=(220, 220, 230))
            d.rectangle([cx - W * 0.28, cy - Hh * 0.08, cx + W * 0.28, cy + Hh * 0.08], fill=(240, 190, 120))
            d.ellipse([cx - W * 0.28, cy - Hh * 0.12, cx + W * 0.28, cy - Hh * 0.04], fill=(250, 240, 230))
            for k in range(7):
                ax = cx - W * 0.22 + k * W * 0.073
                d.ellipse([ax - 14 * S2, cy - Hh * 0.1, ax + 14 * S2, cy - Hh * 0.1 + 28 * S2], fill=(220, 30, 50))
            d.rectangle([cx - W * 0.28, cy - Hh * 0.005, cx + W * 0.28, cy + Hh * 0.015], fill=(250, 240, 230))
            for k in range(6):
                yy = Hh * (0.6 + k * 0.06)
                d.ellipse([W * 0.1, yy - 6 * S2, W * 0.1 + 12 * S2, yy + 6 * S2], fill=(190, 60, 50))
                ww = W * (0.5 + 0.25 * ((k * 37) % 7) / 7)
                d.line([(W * 0.16, yy), (W * 0.16 + ww * 0.9, yy)], fill=(120, 100, 90), width=5 * S2)
        elif i == 1:
            d.rectangle([0, 0, W, Hh * 0.1], fill=(220, 60, 60))
            _text(d, (W * 0.5, Hh * 0.05), 'OCTUBRE', Hh * 0.06, (255, 255, 255), outline=(150, 30, 30))
            # frutas: naranja, pera y uvas
            d.ellipse([W * 0.12, Hh * 0.15, W * 0.42, Hh * 0.35], fill=(255, 150, 30))
            d.ellipse([W * 0.5, Hh * 0.17, W * 0.7, Hh * 0.36], fill=(190, 220, 70))
            d.ellipse([W * 0.54, Hh * 0.12, W * 0.66, Hh * 0.24], fill=(190, 220, 70))
            for k in range(9):
                gx = W * (0.78 + (k % 3) * 0.05 - (k // 3) * 0.01)
                gy = Hh * (0.17 + (k // 3) * 0.05)
                d.ellipse([gx - 18 * S2, gy - 18 * S2, gx + 18 * S2, gy + 18 * S2], fill=(120, 60, 150))
            for r in range(5):
                for c2 in range(7):
                    x0 = W * 0.06 + c2 * W * 0.126
                    y0 = Hh * 0.42 + r * Hh * 0.105
                    d.rectangle([x0, y0, x0 + W * 0.12, y0 + Hh * 0.1], outline=(200, 200, 200), width=2 * S2)
                    num = r * 7 + c2 + 1
                    if num <= 31:
                        _text(d, (x0 + W * 0.035, y0 + Hh * 0.025), str(num), Hh * 0.025, (60, 60, 60), outline=(255, 255, 255), sw=0)
                    if num in (12, 31):
                        d.ellipse([x0 + 8, y0 + 8, x0 + W * 0.12 - 8, y0 + Hh * 0.1 - 8], outline=(220, 40, 40), width=4 * S2)
        elif i == 2:
            # dibujo infantil con ceras: tarta de cumpleaños con velas y una casa
            rng = np.random.default_rng(5)

            def crayon(pts, c, w):
                for k in range(3):
                    off = [(p[0] + rng.uniform(-4, 4) * S2, p[1] + rng.uniform(-4, 4) * S2) for p in pts]
                    d.line(off, fill=c, width=w * S2)
            crayon([(W * 0.2, Hh * 0.55), (W * 0.8, Hh * 0.55), (W * 0.8, Hh * 0.75), (W * 0.2, Hh * 0.75), (W * 0.2, Hh * 0.55)], (230, 80, 150), 8)
            crayon([(W * 0.2, Hh * 0.63), (W * 0.8, Hh * 0.63)], (90, 170, 240), 6)
            for k in range(4):
                cx = W * (0.3 + k * 0.13)
                crayon([(cx, Hh * 0.55), (cx, Hh * 0.45)], (255, 210, 40), 8)
                crayon([(cx, Hh * 0.43), (cx + 10 * S2, Hh * 0.4), (cx, Hh * 0.37)], (255, 120, 30), 6)
            crayon([(W * 0.15, Hh * 0.2), (W * 0.25, Hh * 0.12), (W * 0.35, Hh * 0.2)], (240, 60, 60), 7)
            d.ellipse([W * 0.66, Hh * 0.08, W * 0.86, Hh * 0.21], outline=(255, 200, 0), width=10 * S2)
            _fit_text(d, (W * 0.5, Hh * 0.88), '¡FELIZ CUMPLE!', W * 0.86, Hh * 0.07, (60, 130, 230), outline=(255, 252, 240))
        else:
            # pizarra con el menú de la semana
            d.rectangle([0, 0, W - 1, Hh - 1], outline=(150, 100, 60), width=24 * S2)
            _text(d, (W * 0.5, Hh * 0.1), 'MENÚ', Hh * 0.08, (250, 250, 240), outline=(40, 46, 44), sw=0)
            items = ['LUNES  sopa', 'MARTES  tortilla', 'MIÉRCOLES  pasta', 'JUEVES  croquetas', 'VIERNES  pizza']
            for k, t in enumerate(items):
                _text(d, (W * 0.12, Hh * (0.24 + k * 0.12)), t, Hh * 0.04, (240, 240, 230), outline=(40, 46, 44), sw=0, anchor='lm')
            d.ellipse([W * 0.6, Hh * 0.82, W * 0.75, Hh * 0.92], outline=(255, 180, 200), width=5 * S2)
        atlas.paste(im, (i * W, 0))
    save(_arr(atlas), 'cocina_laminas')


# ================================================================== FERIA

def feria_tablas():
    """Pista de la feria: tablones pintados de rojo y crema a lo largo, con la pintura gastada,
    clavos, y una fila de bombillas pintadas en los bordes (las de verdad van al lado)."""
    n = 1024 * S2
    x, y = grid(n)
    planks = 8
    pw = n / planks
    k = np.floor(x / pw).astype(int)
    seg = np.floor((y + (k * 97 % 5) * n / 5) / (n / 2)).astype(int)
    wood, g, nz = _wood(n, '#B98A5A', '#7A5432', ring_k=40.0, seed=3)
    paint = np.where((k % 2 == 0)[..., None], col('#D8283A')[None, None, :], col('#F4E6C4')[None, None, :])
    fine = noise(n, beta=0.9)
    wear = noise(n, beta=2.0)
    # la pintura se ha ido en el centro de cada tablón (por donde se pisa) y en manchas
    ux = (x % pw) / pw
    rub = np.clip((wear - 0.62) * 4.0, 0, 1) * (0.6 + 0.4 * np.sin(ux * math.pi))
    c = paint * (0.9 + 0.1 * fine[..., None]) * (1 - rub[..., None]) + wood * rub[..., None]
    u = x % pw
    gap = np.minimum(u, pw - u) < 3 * S2
    v = (y + (k * 97 % 5) * n / 5) % (n / 2)
    joint = np.minimum(v, n / 2 - v) < 2 * S2
    c = np.where((gap | joint)[..., None], col('#2A1A12')[None, None, :], c)
    # clavos en las juntas
    rng = np.random.default_rng(21)
    h = g * 0.1 + fine * 0.08 - gap * 0.8 - joint * 0.5 - rub * 0.15
    im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for kk in range(planks):
        for j in range(2):
            yy = (j * n / 2 - (kk * 97 % 5) * n / 5) % n + 14 * S2
            for xx in (kk * pw + pw * 0.25, kk * pw + pw * 0.75):
                d.ellipse([xx - 5 * S2, yy - 5 * S2, xx + 5 * S2, yy + 5 * S2], fill=(70, 70, 76))
    # dos franjas doradas de borde (pista de feria)
    save(_arr(im), 'feria_tablas')
    normals(h, 3.0, 'feria_tablas')


def feria_cesped():
    """Suelo de la feria por la noche: césped pisado con calvas de tierra y serrín."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=0.5)
    blades = noise(n, beta=0.2)
    grass = col('#2F6A2E')[None, None, :] * (0.7 + 0.4 * blades[..., None]) * (0.85 + 0.2 * nz[..., None])
    dirt = col('#6E5236')[None, None, :] * (0.8 + 0.3 * fine[..., None])
    saw = col('#D8B98A')[None, None, :] * (0.85 + 0.2 * fine[..., None])
    m = np.clip((nz - 0.58) * 6.0, 0, 1)
    c = grass * (1 - m[..., None]) + dirt * m[..., None]
    s = (fine > 0.8) & (nz > 0.5)
    c = np.where(s[..., None], saw, c)
    save(c, 'feria_cesped')
    normals(blades * 0.3 - m * 0.2, 2.0, 'feria_cesped')


def feria_lona():
    """Lona de carpa a rayas rojas y blancas (vertical), con arrugas y algo de suciedad."""
    n = 1024
    x, y = grid(n)
    nz = noise(n, beta=2.4)
    stripe = (np.floor(x / (n / 8)) % 2 == 0)
    c = np.where(stripe[..., None], col('#E0303E')[None, None, :], col('#FFF4E2')[None, None, :])
    fold = np.sin(x / n * math.tau * 16) * 0.5 + 0.5
    c = c * (0.85 + 0.15 * fold[..., None]) * (0.92 + 0.1 * nz[..., None])
    save(c, 'feria_lona')


def feria_madera():
    """Madera pintada de las casetas: azul con molduras doradas y desconchones."""
    n = 1024
    wood, g, nz = _wood(n, '#9A6A40', '#5E3E22', ring_k=24.0, seed=5)
    wear = noise(n, beta=2.0)
    x, y = grid(n)
    paint = col('#2D4FB8')[None, None, :] * (0.9 + 0.1 * nz[..., None])
    rub = np.clip((wear - 0.72) * 6.0, 0, 1)
    c = paint * (1 - rub[..., None]) + wood * rub[..., None]
    v = y % (n / 4)
    gold = np.minimum(v, n / 4 - v) < 10
    c = np.where(gold[..., None], col('#E8B84A')[None, None, :], c)
    save(c, 'feria_madera')
    normals(g * 0.1 + gold * 0.3 - rub * 0.1, 2.0, 'feria_madera')


def _bulbs(d, x0, y0, x1, y1, n, r, c=(255, 230, 120)):
    for k in range(n):
        t = k / max(n - 1, 1)
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t
        d.ellipse([x - r, y - r, x + r, y + r], fill=c, outline=(120, 80, 20), width=max(1, int(r * 0.2)))


def feria_carteles():
    """4 carteles de feria (atlas 4 x 1, 768 x 512, apaisados) con marco de bombillas: TIRO AL
    BLANCO, ALGODÓN DE AZÚCAR, LA NORIA y TÓMBOLA. Letras de circo propias."""
    W, Hh = 768 * S2, 512 * S2
    atlas = Image.new('RGB', (W * 4, Hh))
    specs = [('TIRO AL\nBLANCO', (200, 30, 50), (255, 220, 90)), ('ALGODÓN\nDE AZÚCAR', (255, 120, 190), (255, 255, 255)),
             ('LA NORIA', (40, 70, 190), (255, 220, 90)), ('TÓMBOLA', (30, 140, 90), (255, 240, 200))]
    for i, (txt, bg, fg) in enumerate(specs):
        im = Image.new('RGB', (W, Hh), bg)
        d = ImageDraw.Draw(im)
        # rayos de circo
        cx, cy = W * 0.5, Hh * 1.1
        for k in range(18):
            a0 = math.pi + k * math.pi / 18
            a1 = a0 + math.pi / 36
            R = W * 1.2
            d.polygon([(cx, cy), (cx + math.cos(a0) * R, cy + math.sin(a0) * R), (cx + math.cos(a1) * R, cy + math.sin(a1) * R)],
                      fill=tuple(min(255, int(v * 1.18)) for v in bg))
        d.rounded_rectangle([W * 0.04, Hh * 0.06, W * 0.96, Hh * 0.94], radius=40 * S2, outline=(255, 210, 80), width=18 * S2)
        _bulbs(d, W * 0.07, Hh * 0.1, W * 0.93, Hh * 0.1, 14, 12 * S2)
        _bulbs(d, W * 0.07, Hh * 0.9, W * 0.93, Hh * 0.9, 14, 12 * S2)
        _bulbs(d, W * 0.07, Hh * 0.2, W * 0.07, Hh * 0.8, 6, 12 * S2)
        _bulbs(d, W * 0.93, Hh * 0.2, W * 0.93, Hh * 0.8, 6, 12 * S2)
        if i == 0:
            for r, cc in ((0.2, (255, 255, 255)), (0.15, (220, 30, 40)), (0.1, (255, 255, 255)), (0.05, (220, 30, 40))):
                d.ellipse([W * 0.78 - Hh * r, Hh * 0.5 - Hh * r, W * 0.78 + Hh * r, Hh * 0.5 + Hh * r], fill=cc)
            _fit_text(d, (W * 0.4, Hh * 0.5), txt, W * 0.55, Hh * 0.2, fg, outline=(60, 10, 20))
        elif i == 1:
            d.polygon([(W * 0.8, Hh * 0.82), (W * 0.76, Hh * 0.5), (W * 0.84, Hh * 0.5)], fill=(240, 230, 200))
            for k in range(7):
                a = k * 0.9
                d.ellipse([W * 0.8 + math.cos(a) * 40 * S2 - 50 * S2, Hh * 0.38 + math.sin(a) * 30 * S2 - 45 * S2,
                           W * 0.8 + math.cos(a) * 40 * S2 + 50 * S2, Hh * 0.38 + math.sin(a) * 30 * S2 + 45 * S2], fill=(255, 190, 225))
            _fit_text(d, (W * 0.4, Hh * 0.5), txt, W * 0.55, Hh * 0.18, fg, outline=(170, 30, 100))
        elif i == 2:
            cx2, cy2, R = W * 0.8, Hh * 0.48, Hh * 0.28
            d.ellipse([cx2 - R, cy2 - R, cx2 + R, cy2 + R], outline=(255, 255, 255), width=6 * S2)
            for k in range(10):
                a = k * math.tau / 10
                d.line([(cx2, cy2), (cx2 + math.cos(a) * R, cy2 + math.sin(a) * R)], fill=(255, 255, 255), width=3 * S2)
                d.rectangle([cx2 + math.cos(a) * R - 12 * S2, cy2 + math.sin(a) * R, cx2 + math.cos(a) * R + 12 * S2, cy2 + math.sin(a) * R + 20 * S2],
                            fill=[(255, 80, 80), (255, 220, 60), (90, 200, 255)][k % 3])
            d.line([(cx2, cy2), (cx2 - R * 0.6, Hh * 0.88)], fill=(255, 255, 255), width=6 * S2)
            d.line([(cx2, cy2), (cx2 + R * 0.6, Hh * 0.88)], fill=(255, 255, 255), width=6 * S2)
            _fit_text(d, (W * 0.38, Hh * 0.5), txt, W * 0.55, Hh * 0.22, fg, outline=(10, 20, 80))
        else:
            for k in range(3):
                bx = W * (0.68 + k * 0.1)
                d.rectangle([bx - 30 * S2, Hh * 0.5, bx + 30 * S2, Hh * 0.75], fill=[(255, 90, 120), (90, 200, 255), (255, 220, 60)][k])
                d.rectangle([bx - 6 * S2, Hh * 0.5, bx + 6 * S2, Hh * 0.75], fill=(255, 255, 255))
                d.rectangle([bx - 30 * S2, Hh * 0.6, bx + 30 * S2, Hh * 0.64], fill=(255, 255, 255))
            _fit_text(d, (W * 0.38, Hh * 0.5), txt, W * 0.55, Hh * 0.22, fg, outline=(10, 60, 30))
        atlas.paste(im, (i * W, 0))
    save(_arr(atlas), 'feria_carteles')


# ================================================================== CASA ENCANTADA

def encantada_alfombra():
    """Pista de la casa encantada: alfombra de pasillo morada con cenefa dorada, medallones,
    rozaduras, quemaduras de vela y agujeros con las tablas debajo."""
    n = 1024 * S2
    x, y = grid(n)
    u = x / n
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=0.4)
    c = col('#4A1F5C')[None, None, :] * (0.85 + 0.2 * nz[..., None])
    # medallones a lo largo del centro (cada media textura)
    p = n / 2
    vv = (y % p) / p - 0.5
    uu = (u - 0.5) * 2.0
    dm = np.abs(uu) * 0.9 + np.abs(vv) * 1.6
    ring = np.abs(dm - 0.55) < 0.035
    inner = dm < 0.32
    c = np.where(inner[..., None], col('#7A2E6E')[None, None, :] * (0.85 + 0.2 * nz[..., None]), c)
    petals = (np.abs(np.sin(np.arctan2(vv, uu) * 4.0)) * 0.18 + 0.12 > dm) & inner
    c = np.where(petals[..., None], col('#C9963A')[None, None, :], c)
    c = np.where(ring[..., None], col('#C9963A')[None, None, :], c)
    # cenefa: dos franjas doradas y una greca negra entre ellas
    e = np.minimum(u, 1 - u)
    band = (e > 0.04) & (e < 0.11)
    c = np.where(band[..., None], col('#26102E')[None, None, :], c)
    greca = band & (np.abs(np.sin(y / n * math.tau * 24) + np.sin(e * math.tau * 14) * 0.4) < 0.25)
    c = np.where(greca[..., None], col('#C9963A')[None, None, :], c)
    gold = ((e > 0.035) & (e < 0.045)) | ((e > 0.105) & (e < 0.115))
    c = np.where(gold[..., None], col('#D8A845')[None, None, :], c)
    fringe = e < 0.02
    c = np.where(fringe[..., None], col('#CDBB94')[None, None, :] * (0.8 + 0.3 * (np.sin(y * 0.8) * 0.5 + 0.5))[..., None], c)
    # pelo de la alfombra
    c = c * (0.9 + 0.12 * fine[..., None])
    # rozado (más claro y gris) por donde se pisa
    wear = np.clip((noise(n, beta=2.0) - 0.55) * 3.0, 0, 1) * np.clip(1 - np.abs(uu) * 1.2, 0, 1)
    c = c * (1 - wear[..., None] * 0.45) + col('#8E7A86')[None, None, :] * wear[..., None] * 0.3
    # agujeros (se ven las tablas) y quemaduras de cera
    rng = np.random.default_rng(13)
    h = fine * 0.2
    for k in range(2):
        cx, cy = rng.uniform(0.25, 0.75) * n, rng.uniform(0, n)
        r = rng.uniform(30, 55) * S2
        dd = _wrapd(x, y, cx, cy, n) / (r * (0.75 + 0.5 * nz))
        hole = dd < 1.0
        frayed = (dd >= 1.0) & (dd < 1.25)
        board = col('#3A2618')[None, None, :] * (0.8 + 0.3 * (np.sin(x / n * 600) * 0.5 + 0.5))[..., None]
        c = np.where(hole[..., None], board, c)
        c = np.where(frayed[..., None], col('#B49A7A')[None, None, :] * (0.8 + 0.3 * fine[..., None]), c)
        h = np.where(hole, -0.8, h)
    for k in range(8):
        cx, cy = rng.uniform(0.15, 0.85) * n, rng.uniform(0, n)
        r = rng.uniform(12, 30) * S2
        dd = _wrapd(x, y, cx, cy, n) / r
        m = np.clip(1 - dd, 0, 1) ** 0.5
        c = c * (1 - m[..., None] * 0.6) + col('#F2EEDC')[None, None, :] * (m > 0.7)[..., None] * 0.6
    save(c, 'encantada_alfombra')
    normals(h, 2.5, 'encantada_alfombra')


def encantada_tablas():
    """Suelo de tablas viejas y oscuras, con polvo gris en las juntas."""
    n = 1024
    x, y = grid(n)
    pw = n / 6
    k = np.floor(x / pw).astype(int)
    wood, g, nz = _wood(n, '#4A3424', '#2A1C12', ring_k=30.0, seed=7)
    tone = (0.8 + 0.25 * ((k * 37) % 5) / 5.0)
    c = wood * tone[..., None]
    u = x % pw
    gap = np.minimum(u, pw - u) < 3
    dust = np.minimum(u, pw - u) < 12
    c = np.where(dust[..., None], c * 0.7 + col('#8A8A90')[None, None, :] * 0.3, c)
    c = np.where(gap[..., None], col('#120A06')[None, None, :], c)
    save(c, 'encantada_tablas')
    normals(g * 0.2 - gap * 0.8, 2.5, 'encantada_tablas')


def encantada_papel():
    """Papel pintado de damasco verde botella y morado, descolorido y con manchas de humedad."""
    n = 1024
    x, y = grid(n)
    p = n / 4
    u = (x % p) / p - 0.5
    v = (y % (p * 1.5)) / (p * 1.5) - 0.5
    nz = noise(n, beta=2.2)
    base = col('#23402E')[None, None, :]
    # motivo de damasco: rombo con hojas y un lirio
    ang = np.arctan2(v, u)
    r = np.sqrt(u * u + (v * 0.8) ** 2)
    leaf = (r < 0.32 + 0.08 * np.cos(ang * 4.0)) & (r > 0.18 + 0.05 * np.cos(ang * 8.0))
    lily = (np.abs(u) < 0.05 + 0.15 * np.clip(0.3 - np.abs(v + 0.05), 0, 1)) & (np.abs(v) < 0.35)
    dot = r < 0.06
    m = leaf | lily | dot
    c = np.where(m[..., None], col('#4E2A5A')[None, None, :], base)
    c = c * (0.85 + 0.2 * nz[..., None])
    damp = np.clip((noise(n, beta=2.6) - 0.6) * 4.0, 0, 1)
    c = c * (1 - damp[..., None] * 0.35) + col('#6E6A4A')[None, None, :] * damp[..., None] * 0.25
    save(c, 'encantada_papel')
    normals(m * 0.15 + nz * 0.05, 1.5, 'encantada_papel')


def encantada_boiserie():
    """Zócalo de madera oscura con cuarterones (paneles con moldura)."""
    n = 1024
    x, y = grid(n)
    wood, g, nz = _wood(n, '#3A2418', '#22140C', ring_k=12.0, seed=9, along_y=False)
    pw = n / 2
    u = x % pw
    e = np.minimum(np.minimum(u, pw - u), np.minimum(y, n - y))
    panel = np.clip((e - 60) / 14.0, 0, 1)
    frame = (e > 40) & (e < 60)
    c = wood * (0.8 + 0.25 * panel[..., None])
    c = np.where(frame[..., None], wood * 1.25, c)
    save(c, 'encantada_boiserie')
    normals(panel * 0.6 + frame * 0.4 + g * 0.05, 2.0, 'encantada_boiserie')


def encantada_cuadros():
    """4 cuadros encantados (atlas 4 x 1, 512 x 768): la dama de blanco (fantasma), el gato negro
    de ojos verdes, el caballero sin cabeza y la mansión bajo la luna llena. Retratos al óleo
    oscuros dibujados aquí, con los ojos que brillan."""
    W, Hh = 512 * S2, 768 * S2
    atlas = Image.new('RGB', (W * 4, Hh))
    for i in range(4):
        im = Image.new('RGB', (W, Hh), (30, 24, 30))
        g = Image.new('L', (W, Hh), 0)
        gd = ImageDraw.Draw(g)
        gd.ellipse([W * 0.1, Hh * 0.05, W * 0.9, Hh * 0.75], fill=120)
        g = g.filter(ImageFilter.GaussianBlur(W * 0.12))
        tint = [(70, 90, 110), (90, 60, 40), (70, 50, 60), (40, 50, 90)][i]
        im.paste(Image.new('RGB', (W, Hh), tint), (0, 0), g)
        d = ImageDraw.Draw(im)
        cx = W * 0.5
        if i == 0:
            # dama fantasma: vestido largo y pálido, pelo recogido, cara azulada sin ojos
            d.polygon([(cx - W * 0.1, Hh * 0.42), (cx + W * 0.1, Hh * 0.42), (cx + W * 0.36, Hh), (cx - W * 0.36, Hh)], fill=(200, 220, 230))
            d.ellipse([cx - W * 0.12, Hh * 0.2, cx + W * 0.12, Hh * 0.4], fill=(190, 215, 225))
            d.ellipse([cx - W * 0.15, Hh * 0.13, cx + W * 0.15, Hh * 0.26], fill=(60, 50, 60))
            for sx in (-1, 1):
                d.ellipse([cx + sx * W * 0.05 - 16 * S2, Hh * 0.28, cx + sx * W * 0.05 + 16 * S2, Hh * 0.3 + 12 * S2], fill=(20, 20, 30))
            d.ellipse([cx - 14 * S2, Hh * 0.35, cx + 14 * S2, Hh * 0.37 + 10 * S2], fill=(30, 20, 30))
        elif i == 1:
            # gato negro sentado con ojos verdes que brillan
            d.ellipse([cx - W * 0.25, Hh * 0.45, cx + W * 0.25, Hh * 0.95], fill=(14, 12, 16))
            d.ellipse([cx - W * 0.16, Hh * 0.25, cx + W * 0.16, Hh * 0.48], fill=(14, 12, 16))
            for sx in (-1, 1):
                d.polygon([(cx + sx * W * 0.15, Hh * 0.3), (cx + sx * W * 0.13, Hh * 0.16), (cx + sx * W * 0.04, Hh * 0.27)], fill=(14, 12, 16))
                d.ellipse([cx + sx * W * 0.07 - 22 * S2, Hh * 0.33, cx + sx * W * 0.07 + 22 * S2, Hh * 0.33 + 30 * S2], fill=(140, 255, 80))
                d.ellipse([cx + sx * W * 0.07 - 5 * S2, Hh * 0.33 + 2 * S2, cx + sx * W * 0.07 + 5 * S2, Hh * 0.33 + 28 * S2], fill=(10, 20, 0))
            d.arc([cx + W * 0.1, Hh * 0.6, cx + W * 0.4, Hh * 0.95], 270, 80, fill=(14, 12, 16), width=22 * S2)
        elif i == 2:
            # caballero sin cabeza: armadura con gorguera y la cabeza en la mano
            d.polygon([(cx - W * 0.3, Hh), (cx - W * 0.25, Hh * 0.45), (cx + W * 0.25, Hh * 0.45), (cx + W * 0.3, Hh)], fill=(40, 30, 50))
            d.ellipse([cx - W * 0.2, Hh * 0.36, cx + W * 0.2, Hh * 0.5], fill=(235, 230, 220))
            for k in range(6):
                d.arc([cx - W * 0.2, Hh * 0.36 + k * 6 * S2, cx + W * 0.2, Hh * 0.5 + k * 6 * S2], 0, 180, fill=(180, 170, 160), width=2 * S2)
            d.ellipse([cx - W * 0.08, Hh * 0.36, cx + W * 0.08, Hh * 0.4], fill=(60, 0, 10))
            hx, hy = cx + W * 0.2, Hh * 0.72
            d.ellipse([hx - W * 0.1, hy - W * 0.12, hx + W * 0.1, hy + W * 0.1], fill=(200, 190, 175))
            for sx in (-1, 1):
                d.ellipse([hx + sx * W * 0.04 - 8 * S2, hy - 20 * S2, hx + sx * W * 0.04 + 8 * S2, hy - 4 * S2], fill=(255, 60, 40))
            d.line([(hx - W * 0.05, hy + 30 * S2), (hx + W * 0.05, hy + 30 * S2)], fill=(40, 10, 10), width=6 * S2)
        else:
            # mansión en una colina bajo la luna llena, con murciélagos
            d.ellipse([W * 0.55, Hh * 0.08, W * 0.9, Hh * 0.31], fill=(255, 244, 200))
            d.polygon([(0, Hh), (0, Hh * 0.75), (W * 0.5, Hh * 0.62), (W, Hh * 0.78), (W, Hh)], fill=(20, 24, 30))
            d.rectangle([W * 0.25, Hh * 0.45, W * 0.7, Hh * 0.68], fill=(26, 26, 34))
            d.polygon([(W * 0.2, Hh * 0.46), (W * 0.47, Hh * 0.3), (W * 0.75, Hh * 0.46)], fill=(26, 26, 34))
            d.rectangle([W * 0.55, Hh * 0.25, W * 0.63, Hh * 0.46], fill=(26, 26, 34))
            for k in range(5):
                wx = W * (0.3 + k * 0.08)
                d.rectangle([wx, Hh * 0.52, wx + W * 0.04, Hh * 0.58], fill=(255, 200, 80) if k % 2 == 0 else (60, 50, 40))
            for k in range(4):
                bx, by = W * (0.15 + k * 0.18), Hh * (0.15 + 0.06 * (k % 2))
                s = 22 * S2
                d.polygon([(bx - s, by), (bx - s * 0.5, by - s * 0.4), (bx, by), (bx + s * 0.5, by - s * 0.4), (bx + s, by), (bx, by + s * 0.3)], fill=(10, 8, 12))
        # barniz viejo craquelado y viñeta
        a = _arr(im)
        nz = noise(W, Hh, beta=1.2) if False else None
        yy, xx = np.mgrid[0:Hh, 0:W]
        vig = np.clip(1 - ((xx / W - 0.5) ** 2 + (yy / Hh - 0.5) ** 2) * 1.6, 0.35, 1)
        a = a * vig[..., None] * np.array([1.0, 0.95, 0.82])
        atlas.paste(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)), (i * W, 0))
    save(_arr(atlas), 'encantada_cuadros')


def encantada_telarana():
    """Telaraña con transparencia (RGBA, 1024): radios, espiral y gotas de rocío."""
    n = 1024
    im = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = n * 0.5, n * 0.5
    rays = 14
    rng = np.random.default_rng(31)
    angs = [k * math.tau / rays + rng.uniform(-0.08, 0.08) for k in range(rays)]
    for a in angs:
        d.line([(cx, cy), (cx + math.cos(a) * n * 0.5, cy + math.sin(a) * n * 0.5)], fill=(235, 235, 245, 230), width=3)
    for k in range(1, 15):
        r = k * n * 0.034
        pts = []
        for j, a in enumerate(angs + [angs[0] + math.tau]):
            rr = r * (1 + 0.04 * math.sin(j * 2.1 + k))
            pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
        for j in range(len(pts) - 1):
            mx = (pts[j][0] + pts[j + 1][0]) * 0.5 * 0.97 + cx * 0.03
            my = (pts[j][1] + pts[j + 1][1]) * 0.5 * 0.97 + cy * 0.03
            d.line([pts[j], (mx, my), pts[j + 1]], fill=(235, 235, 245, 200), width=2)
    for k in range(40):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.05, 0.48) * n
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(255, 255, 255, 255))
    im.save(os.path.join(OUT, 'encantada_telarana.png'), optimize=True)


# ================================================================== FÁBRICA

def fabrica_cinta():
    """Pista de la fábrica: cinta transportadora de goma negra con tacos, flechas amarillas de
    sentido de marcha, rozaduras, y a los lados el bastidor de acero con tornillos."""
    n = 1024 * S2
    x, y = grid(n)
    u = x / n
    nz = noise(n, beta=2.2)
    fine = noise(n, beta=0.4)
    belt = (u > 0.07) & (u < 0.93)
    c = col('#26282C')[None, None, :] * (0.85 + 0.2 * nz[..., None]) * (0.9 + 0.15 * fine[..., None])
    # tacos transversales de la cinta
    p = n / 12
    v = y % p
    cleat = belt & (v < p * 0.12)
    c = np.where(cleat[..., None], col('#3A3D44')[None, None, :] * (0.9 + 0.15 * fine[..., None]), c)
    # flechas amarillas cada media textura (apuntan hacia -Y: hacia donde marcha el pelotón)
    q = (y % (n / 2)) / (n / 2)
    du = np.abs(u - 0.5)
    arrow = ((du < 0.14 * (q - 0.2) / 0.25) & (q > 0.2) & (q < 0.45)) | ((du < 0.045) & (q >= 0.45) & (q < 0.72))
    arrow = arrow & (np.abs(u - 0.5) < 0.2)
    paint = col('#F2C21A')[None, None, :] * (0.85 + 0.2 * fine[..., None])
    wornp = noise(n, beta=1.5) > 0.35
    c = np.where((arrow & wornp)[..., None], paint, c)
    # bastidor: chapa de acero con rayas de peligro y tornillos
    steel = col('#8E959E')[None, None, :] * (0.85 + 0.2 * nz[..., None]) * (0.95 + 0.08 * np.sin(y / n * 900)[..., None])
    side = ~belt
    e = np.minimum(u, 1 - u)
    hz = side & (e < 0.035) & ((np.floor((x + y) / (40 * S2)) % 2) == 0)
    c = np.where(side[..., None], steel, c)
    c = np.where(hz[..., None], col('#F2C21A')[None, None, :], c)
    c = np.where((side & (e < 0.035) & ~hz)[..., None], col('#1E1E22')[None, None, :], c)
    h = fine * 0.08 + cleat * 0.6 - (side & (np.abs(e - 0.07) < 0.004)) * 0.8
    im = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for k in range(8):
        yy = k * n / 8 + n / 16
        for xx in (n * 0.05, n * 0.95):
            d.ellipse([xx - 9 * S2, yy - 9 * S2, xx + 9 * S2, yy + 9 * S2], fill=(190, 196, 204), outline=(70, 74, 80), width=2 * S2)
            d.line([(xx - 5 * S2, yy), (xx + 5 * S2, yy)], fill=(70, 74, 80), width=2 * S2)
    save(_arr(im), 'fabrica_cinta')
    normals(h, 3.0, 'fabrica_cinta')


def fabrica_chapa():
    """Suelo de la fábrica: chapa de acero lagrimada (relieve en diagonales), con aceite y óxido."""
    n = 1024
    x, y = grid(n)
    p = 48.0
    u = (x % p) / p - 0.5
    v = (y % p) / p - 0.5
    off = (np.floor(x / p) + np.floor(y / p)) % 2
    a = np.where(off == 0, 0.785, -0.785)
    ru = u * np.cos(a) - v * np.sin(a)
    rv = u * np.sin(a) + v * np.cos(a)
    bump = np.clip(1 - (ru / 0.38) ** 2 - (rv / 0.08) ** 2, 0, 1)
    nz = noise(n, beta=2.3)
    c = col('#7E848C')[None, None, :] * (0.85 + 0.2 * nz[..., None]) * (0.9 + 0.2 * bump[..., None])
    oil = np.clip((noise(n, beta=2.6) - 0.62) * 5.0, 0, 1)
    c = c * (1 - oil[..., None] * 0.55)
    rust = np.clip((noise(n, beta=1.8) - 0.7) * 5.0, 0, 1)
    c = c * (1 - rust[..., None] * 0.6) + col('#8A4A22')[None, None, :] * rust[..., None] * 0.6
    save(c, 'fabrica_chapa')
    normals(bump * 0.8, 3.0, 'fabrica_chapa')


def fabrica_ladrillo():
    """Pared de la fábrica: ladrillo visto rojo oscuro con hollín y llagas grises."""
    n = 1024
    x, y = grid(n)
    bh = n / 16
    bw = bh * 2.4
    row = np.floor(y / bh).astype(int)
    xs = x + (row % 2) * bw * 0.5
    u = xs % bw
    v = y % bh
    e = np.minimum(np.minimum(u, bw - u), np.minimum(v, bh - v))
    bid = (np.floor(xs / bw) * 13 + row * 7) % 6
    tones = np.array([col('#8E3A2A'), col('#9A4430'), col('#7E3224'), col('#A24A34'), col('#86382A'), col('#944030')])
    nz = noise(n, beta=2.0)
    fine = noise(n, beta=0.6)
    c = tones[bid.astype(int)] * (0.85 + 0.2 * fine[..., None])
    soot = np.clip(1 - y / n * 1.6, 0, 1) * 0.0 + np.clip((nz - 0.5) * 2.0, 0, 1) * 0.35
    c = c * (1 - soot[..., None])
    mortar = e < 4
    c = np.where(mortar[..., None], col('#9A968E')[None, None, :] * (0.8 + 0.2 * fine[..., None]), c)
    save(c, 'fabrica_ladrillo')
    normals(np.clip(e / 6.0, 0, 1) * 0.7 + fine * 0.1, 2.5, 'fabrica_ladrillo')


def fabrica_rayas():
    """Rayas de peligro amarillas y negras gastadas (para vallas, columnas y bordes)."""
    n = 512
    x, y = grid(n)
    s = (np.floor((x + y) / (n / 4)) % 2) == 0
    nz = noise(n, beta=2.0)
    fine = noise(n, beta=0.6)
    c = np.where(s[..., None], col('#F2C21A')[None, None, :], col('#1E1E22')[None, None, :]) * (0.85 + 0.2 * fine[..., None])
    scr = np.clip((nz - 0.65) * 4.0, 0, 1)
    c = c * (1 - scr[..., None]) + col('#8E959E')[None, None, :] * scr[..., None]
    save(c, 'fabrica_rayas')


def fabrica_carteles():
    """4 carteles de la fábrica (atlas 4 x 1, 512 x 768): ¡PELIGRO! JUGUETES ZOMBIS, CONTROL DE
    CALIDAD (osito con lupa), LÍNEA 3: ROBOTS y USE CASCO (soldadito con casco). Originales."""
    W, Hh = 512 * S2, 768 * S2
    atlas = Image.new('RGB', (W * 4, Hh))
    for i in range(4):
        bg = [(250, 210, 30), (255, 255, 255), (40, 90, 170), (30, 130, 70)][i]
        im = Image.new('RGB', (W, Hh), bg)
        d = ImageDraw.Draw(im)
        if i == 0:
            d.polygon([(W * 0.5, Hh * 0.08), (W * 0.92, Hh * 0.6), (W * 0.08, Hh * 0.6)], fill=(20, 20, 24))
            d.polygon([(W * 0.5, Hh * 0.15), (W * 0.84, Hh * 0.56), (W * 0.16, Hh * 0.56)], fill=(250, 210, 30))
            # cabeza de osito zombi (silueta) en el triángulo
            cx, cy = W * 0.5, Hh * 0.42
            d.ellipse([cx - W * 0.13, cy - W * 0.12, cx + W * 0.13, cy + W * 0.12], fill=(20, 20, 24))
            for sx in (-1, 1):
                d.ellipse([cx + sx * W * 0.12 - W * 0.05, cy - W * 0.16, cx + sx * W * 0.12 + W * 0.05, cy - W * 0.06], fill=(20, 20, 24))
            d.line([(cx - W * 0.08, cy - W * 0.04), (cx - W * 0.03, cy + W * 0.01)], fill=(250, 210, 30), width=6 * S2)
            d.line([(cx - W * 0.08, cy + W * 0.01), (cx - W * 0.03, cy - W * 0.04)], fill=(250, 210, 30), width=6 * S2)
            d.ellipse([cx + W * 0.03, cy - W * 0.05, cx + W * 0.09, cy + W * 0.01], fill=(220, 30, 30))
            _fit_text(d, (W * 0.5, Hh * 0.75), '¡PELIGRO!\nJUGUETES ZOMBIS', W * 0.86, Hh * 0.08, (20, 20, 24), outline=(250, 210, 30))
        elif i == 1:
            d.rectangle([0, 0, W, Hh * 0.14], fill=(30, 120, 200))
            _text(d, (W * 0.5, Hh * 0.07), 'CONTROL', Hh * 0.07, (255, 255, 255), outline=(10, 60, 120))
            cx, cy = W * 0.42, Hh * 0.45
            d.ellipse([cx - W * 0.2, cy - W * 0.18, cx + W * 0.2, cy + W * 0.2], fill=(180, 120, 70))
            for sx in (-1, 1):
                d.ellipse([cx + sx * W * 0.17 - W * 0.07, cy - W * 0.25, cx + sx * W * 0.17 + W * 0.07, cy - W * 0.1], fill=(180, 120, 70))
                d.ellipse([cx + sx * W * 0.07 - 10 * S2, cy - 14 * S2, cx + sx * W * 0.07 + 10 * S2, cy + 6 * S2], fill=(30, 20, 20))
            d.ellipse([cx - W * 0.07, cy + W * 0.04, cx + W * 0.07, cy + W * 0.13], fill=(230, 200, 170))
            lx, ly = W * 0.7, Hh * 0.5
            d.ellipse([lx - W * 0.12, ly - W * 0.12, lx + W * 0.12, ly + W * 0.12], outline=(60, 60, 70), width=12 * S2)
            d.line([(lx + W * 0.08, ly + W * 0.08), (lx + W * 0.2, ly + W * 0.22)], fill=(120, 70, 30), width=20 * S2)
            _fit_text(d, (W * 0.5, Hh * 0.8), 'DE CALIDAD', W * 0.86, Hh * 0.08, (30, 120, 200), outline=(255, 255, 255))
            d.ellipse([W * 0.72, Hh * 0.86, W * 0.92, Hh * 0.97], outline=(40, 170, 80), width=8 * S2)
            d.line([(W * 0.76, Hh * 0.915), (W * 0.81, Hh * 0.945), (W * 0.88, Hh * 0.88)], fill=(40, 170, 80), width=8 * S2)
        elif i == 2:
            _fit_text(d, (W * 0.5, Hh * 0.12), 'LÍNEA 3', W * 0.8, Hh * 0.1, (255, 255, 255), outline=(10, 30, 80))
            cx, cy = W * 0.5, Hh * 0.48
            d.rounded_rectangle([cx - W * 0.2, cy - W * 0.1, cx + W * 0.2, cy + W * 0.25], radius=20 * S2, fill=(200, 210, 220))
            d.rounded_rectangle([cx - W * 0.15, cy - W * 0.34, cx + W * 0.15, cy - W * 0.12], radius=16 * S2, fill=(200, 210, 220))
            for sx in (-1, 1):
                d.ellipse([cx + sx * W * 0.07 - 16 * S2, cy - W * 0.26, cx + sx * W * 0.07 + 16 * S2, cy - W * 0.26 + 32 * S2], fill=(255, 80, 60))
            d.line([(cx, cy - W * 0.34), (cx, cy - W * 0.44)], fill=(200, 210, 220), width=6 * S2)
            d.ellipse([cx - 14 * S2, cy - W * 0.46 - 14 * S2, cx + 14 * S2, cy - W * 0.46 + 14 * S2], fill=(255, 80, 60))
            d.rectangle([cx - W * 0.1, cy + W * 0.02, cx + W * 0.1, cy + W * 0.12], fill=(60, 70, 90))
            _fit_text(d, (W * 0.5, Hh * 0.84), 'ROBOTS', W * 0.8, Hh * 0.1, (250, 210, 30), outline=(10, 30, 80))
        else:
            d.ellipse([W * 0.15, Hh * 0.08, W * 0.85, Hh * 0.55], fill=(255, 255, 255))
            cx, cy = W * 0.5, Hh * 0.36
            d.ellipse([cx - W * 0.12, cy - W * 0.05, cx + W * 0.12, cy + W * 0.17], fill=(255, 214, 186))
            d.chord([cx - W * 0.2, cy - W * 0.22, cx + W * 0.2, cy + W * 0.1], 180, 360, fill=(30, 130, 70))
            d.rectangle([cx - W * 0.22, cy - W * 0.07, cx + W * 0.22, cy - W * 0.04], fill=(20, 90, 50))
            _fit_text(d, (W * 0.5, Hh * 0.72), 'USE\nCASCO', W * 0.8, Hh * 0.12, (255, 255, 255), outline=(10, 60, 30))
        d.rectangle([0, 0, W - 1, Hh - 1], outline=(20, 20, 24), width=10 * S2)
        atlas.paste(im, (i * W, 0))
    save(_arr(atlas), 'fabrica_carteles')


FUNCS = {'cocina_tabla': cocina_tabla, 'cocina_marmol': cocina_marmol, 'cocina_azulejo': cocina_azulejo, 'cocina_suelo': cocina_suelo,
         'cocina_madera': cocina_madera, 'cocina_laminas': cocina_laminas,
         'feria_tablas': feria_tablas, 'feria_cesped': feria_cesped, 'feria_lona': feria_lona, 'feria_madera': feria_madera, 'feria_carteles': feria_carteles,
         'encantada_alfombra': encantada_alfombra, 'encantada_tablas': encantada_tablas, 'encantada_papel': encantada_papel,
         'encantada_boiserie': encantada_boiserie, 'encantada_cuadros': encantada_cuadros, 'encantada_telarana': encantada_telarana,
         'fabrica_cinta': fabrica_cinta, 'fabrica_chapa': fabrica_chapa, 'fabrica_ladrillo': fabrica_ladrillo, 'fabrica_rayas': fabrica_rayas,
         'fabrica_carteles': fabrica_carteles}

if __name__ == '__main__':
    only = sys.argv[1].split(',') if len(sys.argv) > 1 else None
    for k, fn in FUNCS.items():
        if only is None or k in only:
            fn()
            print(k, flush=True)
    print('hecho')
