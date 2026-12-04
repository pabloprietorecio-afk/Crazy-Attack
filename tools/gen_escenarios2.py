"""Texturas de los rincones nuevos (tanda 4, 4 dic 2026): playa, montaña de cojines, jardín y
espacio. Mismo método que tools/gen_escenarios.py (ruido periódico por FFT, sin costuras, con
mapa de normales en convención OpenGL), con su propio generador para no cambiar las texturas
que ya existen.
    python3 tools/gen_escenarios2.py
Crea assets/tex/{arena_playa,tablas,colcha,punto,piedras,alfombra_espacio,panel}.png y sus
*_n.png.
"""
import os
import numpy as np
from PIL import Image

R = np.random.default_rng(2024)
S = 1   # factor de resolución (--hd)
ROOT = os.path.join(os.path.dirname(__file__), '..')
OUT = os.path.join(ROOT, 'assets', 'tex')


def noise(n, m=None, beta=2.0, aniso=(1.0, 1.0)):
    m = m or n
    f = np.fft.fftfreq(n)[:, None] * aniso[0]
    g = np.fft.fftfreq(m)[None, :] * aniso[1]
    k = np.sqrt(f * f + g * g)
    k[0, 0] = 1.0
    spec = (R.normal(size=(n, m)) + 1j * R.normal(size=(n, m))) / k ** (beta / 2.0)
    spec[0, 0] = 0
    x = np.real(np.fft.ifft2(spec))
    x -= x.min()
    return x / x.max()


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,))
    xs = [s[0] for s in stops]
    for c in range(3):
        out[..., c] = np.interp(t, xs, [s[1][c] / 255.0 for s in stops])
    return out


def save(arr, name):
    a = np.clip(arr * 255, 0, 255).astype(np.uint8)
    Image.fromarray(a).save(os.path.join(OUT, name + '.png'), optimize=True)


def normals(h, strength, name):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    nz = np.ones_like(h)
    v = np.stack([-dx, dy, nz], -1)
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    save(v * 0.5 + 0.5, name + '_n')


def grid(n, m=None):
    m = m or n
    y, x = np.mgrid[0:n, 0:m]
    return x.astype(float), y.astype(float)


def wrap_d(a, c, n):
    return (a - c + n / 2) % n - n / 2


def col(hexs):
    h = hexs.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


# ------------------------------------------------------------------ playa

def beach_sand():
    """Arena fina de playa, clara, con ondas suaves y trocitos de concha."""
    n = 512 * S
    x, y = grid(n)
    warp = noise(n, n, 2.8)
    big = noise(n, n, 3.0)
    ph = 2 * np.pi * (10 * y / n + 2.0 * warp)
    rip = (0.5 + 0.5 * np.sin(ph)) ** 1.5
    grain = noise(n, n, 0.15)
    h = rip * 0.35 + big * 0.7 + grain * 0.15
    t = 0.55 + (rip - 0.5) * 0.12 + (big - 0.5) * 0.28 + (grain - 0.5) * 0.22
    c = ramp(t, [(0.0, (214, 182, 132)), (0.45, (240, 218, 172)), (0.8, (250, 236, 204)), (1.0, (255, 248, 230))])
    sp = R.uniform(size=(n, n))
    c = np.where((sp < 0.006)[..., None], c * 0.7, c)
    # trocitos de concha (blancos, rosados y anaranjados)
    for i in range(70):
        cx, cy = R.uniform(0, n, 2)
        r = R.uniform(1.5, 3.5) * S
        d = np.sqrt(wrap_d(x, cx, n) ** 2 + (wrap_d(y, cy, n) * 1.4) ** 2)
        m = d < r
        tint = [col('#FFFFFF'), col('#FFD1C4'), col('#FFC98A'), col('#F4E9FF')][i % 4]
        c = np.where(m[..., None], tint * 0.95, c)
        h = np.where(m, h + 0.3, h)
    save(c, 'arena_playa')
    normals(h, 10.0 * S, 'arena_playa')


def planks():
    """Tablas de la pasarela de la playa: atraviesan la pista, madera clara gastada por el sol,
    rendijas oscuras, vetas y clavos."""
    n = 512 * S
    x, y = grid(n)
    n_pl = 6
    w = n / n_pl
    idx = np.floor(y / w).astype(int)
    v = (y % w) / w
    gap = np.clip(np.minimum(v, 1 - v) * w / (3.0 * S), 0, 1)
    shade = np.array([R.uniform(-0.08, 0.08) for _ in range(n_pl)])[idx % n_pl]
    grain = noise(n, n, 1.0, aniso=(1.0, 0.08))
    knots = noise(n, n, 3.2)
    t = 0.55 + shade + (grain - 0.5) * 0.35 + (knots - 0.5) * 0.15
    c = ramp(t, [(0.0, (150, 112, 70)), (0.4, (196, 158, 108)), (0.75, (222, 192, 146)), (1.0, (240, 220, 184))])
    # extremos de las tablas escalonados
    ends = ((x + idx * 157 * S) % n) < 3 * S
    c = np.where(ends[..., None], c * 0.55, c)
    gap2 = np.where(ends, 0.0, gap)
    c = c * (0.25 + 0.75 * gap2[..., None])
    h = gap2 * 0.8 + grain * 0.25
    # clavos
    for k in range(n_pl):
        for xc in (n * 0.08, n * 0.58):
            for dyc in (0.25, 0.75):
                cx = (xc + k * 97 * S) % n
                cy = (k + dyc) * w
                d = np.sqrt(wrap_d(x, cx, n) ** 2 + wrap_d(y, cy, n) ** 2)
                m = d < 3.2 * S
                c = np.where(m[..., None], np.array([0.42, 0.4, 0.38]), c)
                h = np.where(m, h + 0.4, h)
    save(c, 'tablas')
    normals(h, 8.0 * S, 'tablas')


# ------------------------------------------------------------------ montaña de cojines

def quilt():
    """Colcha de retales: 4 x 4 cuadros de telas distintas (cuadros vichy, lunares, rayas,
    flores y lisas) con pespunte entre ellos y relieve acolchado."""
    n = 512 * S
    x, y = grid(n)
    k = 4
    w = n / k
    cx = np.floor(x / w).astype(int) % k
    cy = np.floor(y / w).astype(int) % k
    u = (x % w) / w
    v = (y % w) / w
    pal = ['#FF8FA3', '#7CC8FF', '#FFD45C', '#8EE08A', '#C9A2FF', '#FFB070', '#6FE0D0', '#FFFFFF']
    out = np.zeros((n, n, 3))
    rng = np.random.default_rng(77)
    for j in range(k):
        for i in range(k):
            m = (cx == i) & (cy == j)
            a = col(pal[rng.integers(len(pal))])
            b = col(pal[rng.integers(len(pal))])
            if np.allclose(a, b):
                b = col('#FFFFFF')
            kind = (i + j * 2 + rng.integers(3)) % 5
            uu, vv = u * w, v * w
            if kind == 0:  # vichy
                p = (((uu // (10 * S)) % 2) + ((vv // (10 * S)) % 2))
                c = np.where((p == 2)[..., None], a * 0.8, np.where((p == 1)[..., None], (a + 1) * 0.5, np.ones(3)))
            elif kind == 1:  # lunares
                du = (uu % (22 * S)) - 11 * S
                dv = (vv % (22 * S)) - 11 * S
                c = np.where(((du * du + dv * dv) < 30 * S * S)[..., None], b, a)
            elif kind == 2:  # rayas
                c = np.where((((uu + vv) // (9 * S)) % 2 == 0)[..., None], a, (a + b) * 0.5)
            elif kind == 3:  # flores
                du = (uu % (32 * S)) - 16 * S
                dv = (vv % (32 * S)) - 16 * S
                ang = np.arctan2(dv, du)
                rr = np.sqrt(du * du + dv * dv)
                petal = rr < (9 + 3 * np.cos(5 * ang)) * S
                c = np.where(petal[..., None], b, a)
                c = np.where((rr < 3.5 * S)[..., None], col('#FFE14A'), c)
            else:
                c = np.broadcast_to(a, (n, n, 3)).copy()
            out = np.where(m[..., None], c, out)
    # acolchado: cada cuadro abombado, costura hundida
    puff = np.sin(np.pi * u) * np.sin(np.pi * v)
    h = puff ** 0.6
    out = out * (0.78 + 0.22 * h[..., None])
    # pespunte: rayitas blancas junto al borde de cada cuadro
    edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) * w
    st = (edge > 3.5 * S) & (edge < 5.5 * S) & ((((x + y) // (6 * S)) % 2) == 0)
    out = np.where(st[..., None], np.array([1.0, 0.98, 0.94]), out)
    fib = noise(n, n, 0.3)
    out = out * (0.94 + 0.12 * fib[..., None])
    save(out, 'colcha')
    normals(h * 1.0 + fib * 0.05, 6.0 * S, 'colcha')


def knit():
    """Punto de lana (uves de los puntos) en gris claro: se tiñe con el color de cada manta."""
    n = 256
    x, y = grid(n)
    cw, ch = 16.0, 16.0
    u = (x % cw) / cw
    v = (y % ch) / ch
    # cada columna son dos medias uves
    left = u < 0.5
    uu = np.where(left, u * 2, (1 - u) * 2)
    lobe = np.sqrt(np.clip(1 - ((uu - 0.5) * 2) ** 2, 0, 1))
    slope = (v + uu * 0.6) % 1.0
    bump = lobe * np.sin(np.pi * slope) ** 0.7
    fuzz = noise(n, n, 0.2)
    h = bump + fuzz * 0.15
    t = 0.55 + bump * 0.35 + (fuzz - 0.5) * 0.15
    c = ramp(t, [(0, (150, 150, 150)), (0.6, (225, 225, 225)), (1, (255, 255, 255))])
    save(c, 'punto')
    normals(h, 6.0, 'punto')


# ------------------------------------------------------------------ jardín

def flagstones():
    """Losas de piedra irregulares (Voronoi) con césped corto en las juntas."""
    n = 512 * S
    x, y = grid(n)
    pts = R.uniform(0, n, (22, 2))
    d1 = np.full((n, n), 1e9)
    d2 = np.full((n, n), 1e9)
    idx = np.zeros((n, n), int)
    for i, (px, py) in enumerate(pts):
        d = np.sqrt(wrap_d(x, px, n) ** 2 + wrap_d(y, py, n) ** 2)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        idx = np.where(closer, i, idx)
        d1 = np.where(closer, d, d1)
    edge = d2 - d1
    stone = np.clip((edge - 5 * S) / (8.0 * S), 0, 1)
    tone = np.array([R.uniform(-0.12, 0.12) for _ in range(len(pts))])[idx]
    big = noise(n, n, 2.5)
    fine = noise(n, n, 0.4)
    t = 0.55 + tone + (big - 0.5) * 0.25 + (fine - 0.5) * 0.2
    c = ramp(t, [(0, (120, 112, 100)), (0.5, (178, 168, 150)), (0.8, (206, 198, 180)), (1, (228, 222, 206))])
    gr = noise(n, n, 0.6)
    g = ramp(0.4 + gr * 0.6, [(0, (52, 112, 44)), (1, (124, 186, 74))])
    c = np.where((stone[..., None] > 0.02), c * (0.72 + 0.28 * stone[..., None]), g)
    h = stone * 0.7 + fine * 0.15 + big * 0.2
    save(c, 'piedras')
    normals(h, 9.0 * S, 'piedras')


# ------------------------------------------------------------------ espacio

def space_rug():
    """Alfombra del cuarto de los astronautas: azul de noche con nebulosas, estrellas pequeñas,
    destellos de cuatro puntas, planetas estampados y constelaciones de puntos."""
    n = 1024 * S
    x, y = grid(n)
    neb = noise(n, n, 3.2)
    neb2 = noise(n, n, 2.6)
    t = 0.3 + (neb - 0.5) * 0.5
    c = ramp(t, [(0, (14, 16, 52)), (0.5, (30, 34, 96)), (1, (60, 40, 120))])
    c = c + (neb2[..., None] - 0.5) * np.array([0.18, 0.02, 0.2]) * 0.8
    fib = noise(n, n, 0.15)
    h = fib * 0.3
    # estrellas pequeñas
    # (a doble resolución, la misma cantidad de estrellas, de 2 x 2 píxeles)
    sp = np.kron(R.uniform(size=(n // S, n // S)), np.ones((S, S)))
    c = np.where((sp < 0.0016)[..., None], np.array([1.0, 1.0, 0.92]), c)
    c = np.where(((sp > 0.0016) & (sp < 0.0026))[..., None], np.array([0.7, 0.8, 1.0]), c)
    # destellos de cuatro puntas (amarillos, como las pegatinas que brillan)
    for i in range(46):
        cx, cy = R.uniform(0, n, 2)
        s = R.uniform(5, 11) * S
        dx = np.abs(wrap_d(x, cx, n))
        dy = np.abs(wrap_d(y, cy, n))
        star = (dx * dy < s * 1.2 * S) & (dx < s * 2) & (dy < s * 2) | (dx * dx + dy * dy < (s * 0.45) ** 2)
        c = np.where(star[..., None], np.array([1.0, 0.92, 0.45]), c)
        h = np.where(star, h + 0.4, h)
    # planetas estampados
    pl = [('#FF8A4C', '#FFD08A', True), ('#5FD0FF', '#2E7BD8', False), ('#C98CFF', '#8E5BE0', True),
          ('#7CE08A', '#2FA860', False), ('#FFD45C', '#E89A2E', True), ('#FF6F8E', '#C93A64', False)]
    for i, (a, b, ring) in enumerate(pl):
        cx, cy = (i % 3 + 0.35 + R.uniform(-0.1, 0.1)) * n / 3, (i // 3 + 0.4 + R.uniform(-0.1, 0.1)) * n / 2
        r = R.uniform(34, 52) * S
        dx = wrap_d(x, cx, n)
        dy = wrap_d(y, cy, n)
        d = np.sqrt(dx * dx + dy * dy)
        body = d < r
        band = (np.sin((dy / r) * 9 + np.sin(dx / r * 3)) > 0.2)
        pc = np.where(band[..., None], col(a), col(b))
        lit = np.clip(1.15 - (dx + dy) / (r * 2.2), 0.6, 1.15)
        c = np.where(body[..., None], pc * lit[..., None], c)
        h = np.where(body, h + 0.5 * np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1)), h)
        if ring:
            rx = dx * np.cos(0.4) + dy * np.sin(0.4)
            ry = (-dx * np.sin(0.4) + dy * np.cos(0.4)) * 3.2
            rd = np.sqrt(rx * rx + ry * ry)
            rm = (rd > r * 1.35) & (rd < r * 1.75) & ~(body & (ry < 0))
            c = np.where(rm[..., None], col('#F4E8C8'), c)
            h = np.where(rm, h + 0.25, h)
    # constelaciones: puntitos unidos por rayitas
    for i in range(6):
        p0 = R.uniform(0, n, 2)
        pts = [p0]
        for k in range(4):
            pts.append(pts[-1] + R.uniform(-70, 70, 2) * S)
        for a, b in zip(pts[:-1], pts[1:]):
            for s in np.linspace(0, 1, 40):
                if int(s * 40) % 3 == 0:
                    continue
                q = a + (b - a) * s
                m = (np.abs(wrap_d(x, q[0], n)) < 1.2 * S) & (np.abs(wrap_d(y, q[1], n)) < 1.2 * S)
                c = np.where(m[..., None], np.array([0.55, 0.62, 0.95]), c)
        for q in pts:
            m = (wrap_d(x, q[0], n) ** 2 + wrap_d(y, q[1], n) ** 2) < 12 * S * S
            c = np.where(m[..., None], np.array([1.0, 1.0, 1.0]), c)
    c = c * (0.9 + 0.15 * fib[..., None])
    save(c, 'alfombra_espacio')
    # relieve casi plano: el mapa de normales se queda en 1024 (a 2048 pesaba 10 MB en el APK)
    normals(h.reshape(n // S, S, n // S, S).mean(axis=(1, 3)), 5.0, 'alfombra_espacio')


def deck_panel():
    """Chapas de la pasarela de la estación espacial: 2 x 2 placas con bisel, remaches en las
    esquinas, rayado de metal cepillado y una rejilla antideslizante en dos de ellas."""
    n = 512 * S
    x, y = grid(n)
    k = 2
    w = n / k
    u = (x % w) / w
    v = (y % w) / w
    e = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) * w
    bevel = np.clip(e / (7.0 * S), 0, 1)
    brushed = noise(n, n, 0.6, aniso=(0.05, 1.0))
    t = 0.6 + (brushed - 0.5) * 0.18
    c = ramp(t, [(0, (120, 132, 150)), (0.6, (176, 188, 204)), (1, (214, 224, 236))])
    cxi = np.floor(x / w).astype(int)
    cyi = np.floor(y / w).astype(int)
    grip = ((cxi + cyi) % 2 == 0)
    dia = (((x + y) % (18 * S)) < 3 * S) | (((x - y) % (18 * S)) < 3 * S)
    inner = e > 22 * S
    gm = grip & dia & inner
    c = np.where(gm[..., None], c * 0.82, c)
    h = bevel * 0.6 + gm * 0.25 + brushed * 0.05
    c = c * (0.55 + 0.45 * bevel[..., None])
    for (uc, vc) in ((0.07, 0.07), (0.93, 0.07), (0.07, 0.93), (0.93, 0.93)):
        d = np.sqrt(((u - uc) * w) ** 2 + ((v - vc) * w) ** 2)
        m = d < 5 * S
        c = np.where(m[..., None], np.array([0.86, 0.88, 0.92]) * (0.8 + 0.2 * (1 - d / (5 * S)))[..., None], c)
        h = np.where(m, h + 0.5 * (1 - d / (5 * S)), h)
    save(c, 'panel')
    normals(h, 7.0 * S, 'panel')


def _main_hd(funcs):
    """--hd a,b: vuelve a generar SOLO esas texturas al doble de resolución (S = 2), con el mismo
    aspecto: los tamaños en píxeles se multiplican por S y el relieve de las normales también."""
    import sys
    global S
    if '--hd' not in sys.argv:
        return False
    names = sys.argv[sys.argv.index('--hd') + 1].split(',')
    for name in names:
        S = 2
        funcs[name]()
    S = 1
    print('hd', names)
    return True


if __name__ == '__main__':
    if _main_hd({'arena_playa': beach_sand, 'tablas': planks, 'colcha': quilt, 'piedras': flagstones,
                 'alfombra_espacio': space_rug, 'panel': deck_panel}):
        raise SystemExit
    beach_sand()
    planks()
    quilt()
    knit()
    flagstones()
    space_rug()
    deck_panel()
    print('hecho')
