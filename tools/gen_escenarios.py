"""Texturas de los rincones de la casa (ronda 10, APK 3): arenero, ciudad de bloques y selva
entre macetas. Repetibles sin costuras (ruido filtrado por FFT, periódico por construcción),
cada una con su mapa de normales (convención OpenGL, la de Godot) para que tenga relieve.
    python3 tools/gen_escenarios.py
Crea assets/tex/{arena,arena_camino,asfalto,placa,ladrillo,ventana,cesped,tierra,musgo,
terracota,hoja,helecho}.png y los *_n.png de normales. No toca las texturas del cuarto.
"""
import os
import numpy as np
from PIL import Image

R = np.random.default_rng(1010)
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
    """Mapa de normales a partir de una altura periódica (diferencias con np.roll)."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    nz = np.ones_like(h)
    # OpenGL: +Y hacia arriba de la imagen (la fila 0 es arriba, por eso dy cambia de signo)
    v = np.stack([-dx, dy, nz], -1)
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    save(v * 0.5 + 0.5, name + '_n')


def grid(n, m=None):
    m = m or n
    y, x = np.mgrid[0:n, 0:m]
    return x.astype(float), y.astype(float)


def stamp_disks(n, count, rmin, rmax, rng=R):
    """Piedrecitas o granos: discos de altura redondeada, repetidos en los bordes (sin costuras)."""
    h = np.zeros((n, n))
    idx = np.zeros((n, n), int) - 1
    x, y = grid(n)
    for i in range(count):
        cx, cy = rng.uniform(0, n, 2)
        r = rng.uniform(rmin, rmax)
        sq = rng.uniform(0.6, 1.0)
        ang = rng.uniform(0, np.pi)
        dx = (x - cx + n / 2) % n - n / 2
        dy = (y - cy + n / 2) % n - n / 2
        u = dx * np.cos(ang) + dy * np.sin(ang)
        w = (-dx * np.sin(ang) + dy * np.cos(ang)) / sq
        d = np.sqrt(u * u + w * w) / r
        dome = np.sqrt(np.clip(1 - d * d, 0, 1))
        m = dome > h
        h = np.where(m, dome, h)
        idx = np.where(m & (dome > 0), i, idx)
    return h, idx


# ------------------------------------------------------------------ arenero (desierto)

def sand():
    n = 512 * S
    x, y = grid(n)
    warp = noise(n, n, 2.6)
    big = noise(n, n, 3.0)
    # ondas del viento: un número entero de crestas por baldosa para que no haya costura
    ph = 2 * np.pi * (14 * y / n + 3.0 * warp + 0.6 * big)
    rip = 0.5 + 0.5 * np.sin(ph)
    rip = rip ** 1.8  # cresta afilada y valle ancho
    grain = noise(n, n, 0.2)
    peb, _ = stamp_disks(n, 26, 2.0 * S, 5.0 * S)
    h = rip * 0.55 + big * 0.9 + grain * 0.12 + peb * 0.5
    t = 0.48 + (rip - 0.5) * 0.22 + (big - 0.5) * 0.35 + (grain - 0.5) * 0.25
    col = ramp(t, [(0.0, (176, 132, 78)), (0.4, (222, 184, 124)), (0.7, (240, 212, 158)), (1.0, (252, 236, 196))])
    # granos sueltos más oscuros y más claros
    sp = R.uniform(size=(n, n))
    col = np.where((sp < 0.012)[..., None], col * 0.62, col)
    col = np.where((sp > 0.992)[..., None], np.minimum(col * 1.18, 1), col)
    col = np.where((peb > 0)[..., None], ramp(0.35 + peb * 0.45, [(0, (120, 112, 104)), (1, (205, 196, 182))]), col)
    save(col, 'arena')
    normals(h, 14.0 * S, 'arena')


def sand_trail():
    """Camino de arena apretada y húmeda con las huellas de un camión de juguete."""
    n = 512 * S
    x, y = grid(n)
    big = noise(n, n, 3.0)
    grain = noise(n, n, 0.25)
    t = 0.45 + (big - 0.5) * 0.4 + (grain - 0.5) * 0.25
    h = big * 0.6 + grain * 0.15
    # dos rodadas con dibujo de espiga (la baldosa ocupa el ancho de la pista)
    tread = np.zeros((n, n))
    for cx in (0.25 * n, 0.75 * n):
        w = 0.085 * n
        d = np.abs(x - cx)
        inside = np.clip((w - d) / (6.0 * S), 0, 1)
        chev = ((y + d * 0.9) % (32 * S)) < 14 * S
        tread += inside * np.where(chev, 1.0, 0.45)
    tread = np.clip(tread, 0, 1)
    h -= tread * 0.55
    t -= tread * 0.14
    col = ramp(t, [(0.0, (196, 156, 102)), (0.5, (232, 200, 146)), (1.0, (248, 226, 182))])
    sp = R.uniform(size=(n, n))
    col = np.where((sp < 0.01)[..., None], col * 0.7, col)
    save(col, 'arena_camino')
    normals(h, 10.0 * S, 'arena_camino')


def grass():
    n = 256 * S
    blades = noise(n, n, 0.5, aniso=(0.25, 1.0))
    clump = noise(n, n, 2.4)
    t = 0.5 + (blades - 0.5) * 0.7 + (clump - 0.5) * 0.45
    col = ramp(t, [(0.0, (46, 110, 40)), (0.45, (86, 160, 58)), (0.8, (134, 200, 78)), (1.0, (196, 226, 120))])
    save(col, 'cesped')
    normals(blades * 0.6 + clump * 0.4, 6.0 * S, 'cesped')


# ------------------------------------------------------------------ ciudad de bloques

def asphalt():
    n = 512 * S
    agg = noise(n, n, 0.35)
    mid = noise(n, n, 1.6)
    big = noise(n, n, 3.2)
    cr = noise(n, n, 2.2)
    crack = np.clip(1 - np.abs(cr - 0.5) / 0.012, 0, 1) * (big > 0.55)
    peb, _ = stamp_disks(n, 380, 1.0 * S, 2.6 * S)
    t = 0.42 + (agg - 0.5) * 0.35 + (mid - 0.5) * 0.2 + (big - 0.5) * 0.22 + peb * 0.22
    col = ramp(t, [(0.0, (40, 42, 48)), (0.5, (78, 80, 88)), (1.0, (136, 138, 146))])
    col *= (1 - crack[..., None] * 0.55)
    # manchas de aceite
    oil = np.clip((noise(n, n, 3.4) - 0.72) * 5, 0, 1)
    col *= (1 - oil[..., None] * 0.25)
    save(col, 'asfalto')
    normals(agg * 0.3 + peb * 0.6 - crack * 0.7, 9.0 * S, 'asfalto')


def baseplate():
    """Placa de construcción con 8x8 tetones (blanca: el color lo pone el material)."""
    n = 256 * S
    x, y = grid(n)
    cell = n / 8
    u = (x % cell) / cell - 0.5
    v = (y % cell) / cell - 0.5
    d = np.sqrt(u * u + v * v)
    r = 0.30
    stud = np.clip((r - d) / 0.03, 0, 1)
    top = np.clip((r - 0.06 - d) / 0.03, 0, 1)
    h = stud * 0.75 + top * 0.25
    ring = np.clip(1 - np.abs(d - r - 0.03) / 0.05, 0, 1)
    # luz desde arriba a la izquierda sobre el tetón
    lit = np.clip(0.5 + (-u - v) * 1.4, 0, 1) * stud
    plast = noise(n, n, 1.2)
    t = 0.78 + (plast - 0.5) * 0.06 + lit * 0.16 - ring * 0.22
    col = np.stack([t, t, t], -1)
    save(np.clip(col, 0, 1), 'placa')
    normals(h, 22.0 * S, 'placa')


def bricks():
    """Pared de piezas de construcción: juntas horizontales cada pieza y verticales al tresbolillo."""
    n = 256 * S
    x, y = grid(n)
    bh = n / 8   # 8 hiladas por baldosa
    bw = n / 2
    row = (y // bh).astype(int)
    off = (row % 2) * bw * 0.5
    jx = ((x + off) % bw)
    jy = (y % bh)
    sw = 2.0 * S
    seam = np.maximum(np.clip(1 - jx / sw, 0, 1) + np.clip(1 - (bw - jx) / sw, 0, 1),
                      np.clip(1 - jy / sw, 0, 1) + np.clip(1 - (bh - jy) / sw, 0, 1))
    seam = np.clip(seam, 0, 1)
    # cada pieza con un tono un poco distinto y brillo de plástico en el canto de arriba
    pid = row * 7 + ((x + off) // bw).astype(int)
    tone = (np.sin(pid * 12.9898) * 43758.5453) % 1.0
    edge = np.clip(1 - jy / (5.0 * S), 0, 1) * (1 - seam)
    plast = noise(n, n, 1.0)
    t = 0.82 + (tone - 0.5) * 0.08 + edge * 0.12 + (plast - 0.5) * 0.05
    t = t * (1 - seam * 0.45)
    col = np.stack([t, t, t], -1)
    save(np.clip(col, 0, 1), 'ladrillo')
    normals(1 - seam, 4.0 * S, 'ladrillo')


def window():
    """Ventana de juguete: marco blanco, cristal azul con reflejo y cruceta."""
    n = 128
    x, y = grid(n)
    u = x / n
    v = y / n
    frame = (u < 0.1) | (u > 0.9) | (v < 0.1) | (v > 0.9) | (np.abs(u - 0.5) < 0.035) | (np.abs(v - 0.5) < 0.035)
    glass = ramp(v, [(0.0, (120, 190, 255)), (1.0, (40, 80, 170))])
    refl = np.clip(1 - np.abs((u + v) - 0.75) / 0.07, 0, 1) + 0.6 * np.clip(1 - np.abs((u + v) - 0.95) / 0.03, 0, 1)
    glass = np.minimum(glass + refl[..., None] * 0.5, 1)
    col = np.where(frame[..., None], np.array([0.96, 0.96, 0.94]), glass)
    sill = (v > 0.9)
    col = np.where(sill[..., None], col * 0.85, col)
    save(col, 'ventana')


# ------------------------------------------------------------------ selva entre macetas

def soil():
    n = 512 * S
    clump = noise(n, n, 1.4)
    big = noise(n, n, 3.0)
    fine = noise(n, n, 0.4)
    peb, pidx = stamp_disks(n, 70, 2.0 * S, 6.0 * S)
    t = 0.4 + (clump - 0.5) * 0.5 + (big - 0.5) * 0.3 + (fine - 0.5) * 0.2
    col = ramp(t, [(0.0, (34, 22, 14)), (0.45, (74, 50, 30)), (0.8, (112, 80, 50)), (1.0, (150, 112, 74))])
    h = clump * 0.6 + big * 0.5 + fine * 0.15
    # piedrecitas grises y rojizas
    pc = np.array([[0.55, 0.52, 0.48], [0.62, 0.45, 0.36], [0.7, 0.68, 0.62]])
    pcol = pc[np.where(pidx >= 0, pidx % 3, 0)] * (0.6 + 0.5 * peb[..., None])
    col = np.where((peb > 0)[..., None], pcol, col)
    h += peb * 0.8
    # hojarasca: hojitas secas alargadas (naranja, ocre, marrón)
    lc = np.array([[0.75, 0.42, 0.14], [0.62, 0.5, 0.2], [0.45, 0.26, 0.12], [0.55, 0.62, 0.25]])
    x, y = grid(n)
    for i in range(60):
        cx, cy = R.uniform(0, n, 2)
        L = R.uniform(7, 16) * S
        W = L * R.uniform(0.3, 0.45)
        a = R.uniform(0, np.pi)
        dx = (x - cx + n / 2) % n - n / 2
        dy = (y - cy + n / 2) % n - n / 2
        u = dx * np.cos(a) + dy * np.sin(a)
        w = -dx * np.sin(a) + dy * np.cos(a)
        m = (u / L) ** 2 + (w / (W * (1 - np.abs(u / L)) + 0.01)) ** 2 < 1.0
        vein = np.abs(w) < 0.8 * S
        c = lc[i % 4] * (0.85 + 0.15 * (u[..., None] / L))
        col = np.where(m[..., None], np.where(vein[..., None], c * 0.75, c), col)
        h = np.where(m, h + 0.25, h)
    save(col, 'tierra')
    normals(h, 10.0 * S, 'tierra')


def moss():
    n = 256 * S
    f = noise(n, n, 0.3)
    c = noise(n, n, 2.0)
    t = 0.5 + (f - 0.5) * 0.8 + (c - 0.5) * 0.4
    col = ramp(t, [(0.0, (30, 70, 24)), (0.5, (70, 130, 40)), (0.85, (130, 176, 60)), (1.0, (190, 210, 96))])
    save(col, 'musgo')
    normals(f * 0.7 + c * 0.3, 8.0 * S, 'musgo')


def terracotta():
    n = 256 * S
    x, y = grid(n)
    rings = 0.5 + 0.5 * np.sin(2 * np.pi * y / n * 24 + noise(n, n, 2.0) * 2.0)
    clay = noise(n, n, 1.0)
    salt = np.clip((noise(n, n, 3.0) - 0.68) * 3.0, 0, 1)
    t = 0.5 + (clay - 0.5) * 0.35 + (rings - 0.5) * 0.08
    col = ramp(t, [(0.0, (150, 64, 34)), (0.5, (196, 98, 56)), (1.0, (226, 136, 88))])
    col = col * (1 - salt[..., None] * 0.2) + salt[..., None] * np.array([0.85, 0.8, 0.72]) * 0.2
    sp = R.uniform(size=(n // S, n // S)).repeat(S, 0).repeat(S, 1)
    col = np.where((sp < 0.01)[..., None], col * 0.75, col)
    save(col, 'terracota')
    normals(clay * 0.4 + rings * 0.2, 5.0 * S, 'terracota')


def leaf(name, n_w, n_h, lobes, holes):
    """Hoja tropical con nervios (RGBA: el contorno va en el alfa). Base abajo, punta arriba."""
    x, y = grid(n_h, n_w)
    u = (x / n_w - 0.5) * 2.0          # -1..1 a lo ancho
    v = 1.0 - y / n_h                  # 0 base .. 1 punta
    half = np.sin(np.clip(v, 0, 1) * np.pi) ** 0.75 * (1 - 0.35 * v)
    half = np.maximum(half, 0.0)
    au = np.abs(u)
    inside = au < half * 0.98
    # nervios laterales que salen del central hacia la punta
    lat = np.abs(((v * 11.0 - au * 0.9) % 1.0) - 0.5) < 0.05
    mid = au < 0.025 + 0.02 * (1 - v)
    if lobes:
        # hoja partida (tipo costilla de Adán): cortes entre nervios desde el borde
        cut = (((v * 11.0 - au * 0.9) % 1.0) - 0.5)
        notch = (np.abs(cut) < 0.09) & (au > half * (0.45 + 0.2 * v))
        inside &= ~notch
    if holes:
        for k in range(5):
            hv = 0.25 + k * 0.12
            for s in (-1, 1):
                hu = s * 0.33 * np.sin(hv * np.pi)
                d = ((u - hu) / 0.07) ** 2 + ((v - hv) / 0.035) ** 2
                inside &= d > 1.0
    g = ramp(0.35 + 0.35 * v + 0.25 * (1 - au), [(0.0, (22, 80, 30)), (0.5, (48, 130, 46)), (1.0, (110, 190, 70))])
    g = np.where(lat[..., None], g * 1.12, g)
    g = np.where(mid[..., None], np.array([0.7, 0.85, 0.4]), g)
    edge = (au > half * 0.9) & inside
    g = np.where(edge[..., None], g * 0.75, g)
    a = inside.astype(float)
    rgba = np.concatenate([np.clip(g, 0, 1), a[..., None]], -1)
    Image.fromarray((rgba * 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.png'), optimize=True)


def fern():
    """Fronda de helecho: tallo central con foliolos a los dos lados (RGBA)."""
    w, h = 128 * S, 256 * S
    x, y = grid(h, w)
    u = (x / w - 0.5) * 2.0
    v = 1.0 - y / h
    width = np.sin(np.clip(v, 0, 1) * np.pi) ** 0.6 * 0.95 * (1 - 0.5 * v) + 0.05
    seg = (v * 22.0) % 1.0
    leaflet = (np.abs(u) < width) & (np.abs(seg - 0.5 - np.abs(u) * 0.25) < 0.36 * (1 - np.abs(u) / (width + 0.01)) + 0.05)
    stem = np.abs(u) < 0.04
    inside = (leaflet | stem) & (v > 0.02) & (v < 0.99)
    g = ramp(0.3 + 0.5 * v + 0.2 * (1 - np.abs(u)), [(0.0, (30, 90, 30)), (1.0, (120, 196, 80))])
    g = np.where(stem[..., None], np.array([0.45, 0.6, 0.25]), g)
    a = inside.astype(float)
    rgba = np.concatenate([np.clip(g, 0, 1), a[..., None]], -1)
    Image.fromarray((rgba * 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'helecho.png'), optimize=True)


def _main_hd(funcs):
    """--hd a,b: vuelve a generar SOLO esas texturas al doble de resolución (S = 2), con el mismo
    aspecto: los tamaños en píxeles se multiplican por S y el relieve de las normales también."""
    import sys
    global S
    if '--hd' not in sys.argv:
        return False
    names = sys.argv[sys.argv.index('--hd') + 1].split(',')
    for name in names:
        # nombre:factor para otro factor que 2 (ladrillo:4)
        name, _, k = name.partition(':')
        S = int(k) if k else 2
        funcs[name]()
    S = 1
    print('hd', names)
    return True


if __name__ == '__main__':
    if _main_hd({'arena': sand, 'cesped': grass, 'asfalto': asphalt, 'placa': baseplate, 'tierra': soil, 'musgo': moss,
                 'ladrillo': bricks, 'terracota': terracotta, 'arena_camino': sand_trail,
                 'hoja': lambda: leaf('hoja', 256 * S, 512 * S, lobes=False, holes=False),
                 'hoja_partida': lambda: leaf('hoja_partida', 256 * S, 512 * S, lobes=True, holes=True),
                 'helecho': fern}):
        raise SystemExit
    sand(); sand_trail(); grass()
    asphalt(); baseplate(); bricks(); window()
    soil(); moss(); terracotta()
    leaf('hoja', 256, 512, lobes=False, holes=False)
    leaf('hoja_partida', 256, 512, lobes=True, holes=True)
    fern()
    print('ok')
