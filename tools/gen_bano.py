"""Texturas del baño (7 dic 2026; Pablo: «Empezamos en el dormitorio cuando nos levantamos. Pasamos
al baño (nuevo escenario). De ahí a desayunar a la cocina...»).
Mismo método que tools/gen_hamburgueseria.py (ruido periódico, sin costuras, normales OpenGL).
    python3 tools/gen_bano.py [nombre,nombre...]
Crea en assets/tex/ (todas con prefijo bano_ para no pisar las de otros hilos):
  bano_toalla(+_n)   la pista: toalla de rizo turquesa con franjas blancas y cenefa tejida,
                     de borde a borde (8,6 m) a 2048 px
  bano_azulejo(+_n)  pared: azulejo cuadrado verde agua con cenefa de olas y conchas
  bano_suelo(+_n)    suelo: mosaico hexagonal blanco con florecillas azules
  bano_alfombra(+_n) alfombrilla de rizo de colores (pelo largo)
  bano_esmalte(+_n)  esmalte de la bañera, con brillo y algún desconchón
Todo dibujado aquí: nada de marcas ni personajes.
"""
import os
import math
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import gen_hamburgueseria as H   # noqa: E402  (ruido, guardado, normales)

noise, save, normals, col, grid = H.noise, H.save, H.normals, H.col, H.grid


def _terry(n, m=None):
    """Rizo de toalla: bucles diminutos (ruido fino muy contrastado) más una trama suave."""
    m = m or n
    fine = noise(n, m, beta=0.4)
    mid = noise(n, m, beta=1.4)
    loops = np.clip((fine - 0.35) * 2.2, 0, 1)
    return loops, mid


def bano_toalla():
    """Pista: toalla de rizo turquesa. A lo ancho (X de la textura = de borde a borde de la pista)
    lleva dos franjas blancas y una fina amarilla a cada lado, y el dobladillo en los bordes;
    a lo largo (Y), una vez por textura (cada 8,6 m), una cenefa tejida lisa con dos hilos blancos."""
    n = 2048
    x, y = grid(n)
    u = x / n
    v = y / n
    loops, mid = _terry(n)
    base = col('#3CC4D4')
    c = np.ones((n, n, 3)) * base[None, None, :]
    d = np.minimum(u, 1 - u)   # distancia al borde
    white = ((d > 0.06) & (d < 0.1)) | ((d > 0.13) & (d < 0.15))
    yellow = (d > 0.105) & (d < 0.12)
    c = np.where(white[..., None], col('#F6F8F4')[None, None, :], c)
    c = np.where(yellow[..., None], col('#FFD23F')[None, None, :], c)
    hem = d < 0.018
    c = np.where(hem[..., None], col('#1E8EA0')[None, None, :], c)
    # cenefa tejida lisa (sin rizo), con dos hilos blancos finos (sin dibujos que parezcan pinchos)
    band = np.abs(v - 0.5) < 0.04
    thread = band & (np.abs(np.abs(v - 0.5) - 0.025) < 0.004)
    bandc = np.where(thread[..., None], col('#F6F8F4')[None, None, :], col('#2AA4B6')[None, None, :])
    flat = band | hem
    c = np.where(band[..., None], bandc, c)
    # rizo: luz y sombra de los bucles; lo liso apenas
    k = np.where(flat, 0.25, 1.0)
    shade = 0.78 + 0.3 * loops * k + 0.06 * (mid - 0.5)
    c = c * shade[..., None]
    save(c, 'bano_toalla')
    h = loops * k * 0.6 + np.where(flat, -0.25, 0.0) + mid * 0.1
    normals(h, 3.0, 'bano_toalla')


def bano_azulejo():
    """Pared: azulejo cuadrado verde agua con bisel y brillo; una fila de cenefa (fila 5 de 8)
    con olas azules y conchas, y una fila de azulejos azul oscuro por debajo."""
    n = 1024
    x, y = grid(n)
    t = n / 8
    row = np.floor(y / t).astype(int)
    u = x % t
    w = y % t
    e = np.minimum(np.minimum(u, t - u), np.minimum(w, t - w))
    nz = noise(n, beta=2.0)
    bevel = np.clip(e / 7.0, 0, 1)
    base = col('#A8E4DC')[None, None, :] * (0.94 + 0.07 * nz[..., None])
    c = base.copy()
    dark = row == 6
    c = np.where(dark[..., None], col('#2A7FB8')[None, None, :] * (0.92 + 0.08 * nz[..., None]), c)
    cen = row == 5
    uu = u / t
    ww = w / t
    wave = np.abs(ww - (0.55 + 0.14 * np.sin(uu * math.tau * 2))) < 0.07
    wave2 = np.abs(ww - (0.78 + 0.1 * np.sin(uu * math.tau * 2 + 1.5))) < 0.045
    # concha: abanico con rayos en la parte de arriba de la pieza
    sx = uu - 0.5
    sy = ww - 0.34
    r = np.sqrt(sx * sx + sy * sy)
    ang = np.arctan2(sy, sx)
    shell = (r < 0.2) & (sy < 0.04)
    rays = shell & (np.abs(np.sin(ang * 7)) < 0.3)
    cc = np.ones((n, n, 3)) * col('#F7F4EA')[None, None, :]
    cc = np.where(shell[..., None], col('#FFB49A')[None, None, :], cc)
    cc = np.where(rays[..., None], col('#E87A62')[None, None, :], cc)
    cc = np.where(wave[..., None] | wave2[..., None], col('#2A7FB8')[None, None, :], cc)
    c = np.where(cen[..., None], cc, c)
    c = c * (0.84 + 0.16 * bevel[..., None])
    # brillo en diagonal en cada azulejo
    gl = np.clip(1 - np.abs((u + w) / t - 0.55) * 6, 0, 1) * 0.12 * bevel
    c = c + gl[..., None]
    grout = e < 2.4
    c = np.where(grout[..., None], col('#E8ECE8')[None, None, :] * 0.92, c)
    save(c, 'bano_azulejo')
    normals(bevel * 0.6 + nz * 0.02, 2.2, 'bano_azulejo')


def bano_suelo():
    """Suelo: mosaico de hexágonos blancos con florecillas de siete piezas azules repartidas."""
    n = 1024
    x, y = grid(n)
    # rejilla hexagonal (sin costuras: 8 columnas x 8 filas dobles)
    cols_ = 9
    a = n / cols_                     # ancho entre centros (9 columnas)
    hgt = a * math.sqrt(3) / 2        # alto de fila
    rows = int(round(n / hgt / 2)) * 2   # par: las filas desplazadas encajan al repetir
    hgt = n / rows                    # ajusta para que encaje en la textura (casi regular)
    best = np.full((n, n), 1e9)
    second = np.full((n, n), 1e9)
    idr = np.zeros((n, n), int)
    idc = np.zeros((n, n), int)
    for r_ in range(-1, rows + 1):
        for c_ in range(-1, cols_ + 1):
            cx = c_ * a + (a * 0.5 if r_ % 2 else 0.0)
            cy = r_ * hgt
            dx = x - cx
            dy = (y - cy) * (a * math.sqrt(3) / 2) / hgt
            d = np.sqrt(dx * dx + dy * dy)
            upd = d < best
            second = np.where(upd, best, np.minimum(second, d))
            best = np.where(upd, d, best)
            idr = np.where(upd, r_ % rows, idr)
            idc = np.where(upd, c_ % cols_, idc)
    edge = (second - best) * 0.5
    nz = noise(n, beta=2.0)
    bevel = np.clip(edge / 4.0, 0, 1)
    c = col('#F6F4EE')[None, None, :] * (0.94 + 0.06 * nz[..., None]) * np.ones((n, n, 1))
    # florecillas: un hexágono azul oscuro rodeado de seis azul claro, repartidas en la rejilla
    ccx = idc * a + np.where(idr % 2 == 1, a * 0.5, 0.0)
    ccy = idr * hgt
    flower = np.zeros((n, n), bool)
    petal = np.zeros((n, n), bool)
    for fr in range(1, rows, 5):
        for fc in range(1, cols_, 3):
            fx = fc * a + (a * 0.5 if fr % 2 else 0.0)
            fy = fr * hgt
            dx = np.minimum((ccx - fx) % n, (fx - ccx) % n)
            dy = np.minimum((ccy - fy) % n, (fy - ccy) % n)
            dd = np.sqrt(dx * dx + dy * dy)
            flower |= dd < a * 0.3
            petal |= (dd > a * 0.3) & (dd < a * 1.1)
    c = np.where(petal[..., None], col('#8EC4F0')[None, None, :] * (0.92 + 0.08 * nz[..., None]), c)
    c = np.where(flower[..., None], col('#2A6FB8')[None, None, :] * (0.92 + 0.08 * nz[..., None]), c)
    c = c * (0.86 + 0.14 * bevel[..., None])
    grout = edge < 1.8
    c = np.where(grout[..., None], col('#B4B2AC')[None, None, :], c)
    save(c, 'bano_suelo')
    normals(bevel * 0.7 + nz * 0.03, 2.0, 'bano_suelo')


def bano_alfombra():
    """Alfombrilla de baño de pelo largo a franjas de colores alegres."""
    n = 512
    x, y = grid(n)
    loops, mid = _terry(n)
    pal = [col('#FF7A9A'), col('#FFD23F'), col('#5FD0E8'), col('#8EE06A'), col('#B49AF0')]
    band = (np.floor(y / (n / 10)).astype(int)) % len(pal)
    c = np.zeros((n, n, 3))
    for i, p in enumerate(pal):
        c = np.where((band == i)[..., None], p[None, None, :], c)
    shade = 0.72 + 0.4 * loops + 0.08 * (mid - 0.5)
    c = c * shade[..., None]
    save(c, 'bano_alfombra')
    normals(loops * 0.8 + mid * 0.15, 3.0, 'bano_alfombra')


def bano_esmalte():
    """Esmalte blanco de la bañera: ligeras aguas, brillo y algún desconchón con el hierro negro."""
    n = 512
    nz = noise(n, beta=2.6)
    fine = noise(n, beta=1.0)
    c = col('#F8F8F4')[None, None, :] * (0.95 + 0.05 * nz[..., None]) * np.ones((n, n, 1))
    chip = fine > 0.93
    c = np.where(chip[..., None], col('#2E2F35')[None, None, :], c)
    save(c, 'bano_esmalte')
    normals(nz * 0.08 - chip * 0.3, 1.5, 'bano_esmalte')


ALL = {f.__name__: f for f in [bano_toalla, bano_azulejo, bano_suelo, bano_alfombra, bano_esmalte]}

if __name__ == '__main__':
    names = sys.argv[1].split(',') if len(sys.argv) > 1 else list(ALL)
    for nm in names:
        ALL[nm]()
        print('ok', nm)
