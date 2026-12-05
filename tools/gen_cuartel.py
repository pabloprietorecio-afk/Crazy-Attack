"""Texturas del cuartel como maqueta de base militar (5 dic 2026; Pablo: «hay que darle textura,
complejidad y más parecido a una vista aérea de un cuartel de verdad»). Mismo método que
tools/gen_escenarios2.py: ruido periódico por FFT (sin costuras) y mapa de normales en
convención OpenGL. Los colores son neutros donde el juego los tiñe (chapa, hormigón, lona).
    python3 tools/gen_cuartel.py
Crea assets/tex/{chapa,chapa_t,hormigon,grava,lona,arpillera,valla,camuflaje}.png (y las *_n.png
de las que tienen relieve).
"""
import os
import numpy as np
from PIL import Image

R = np.random.default_rng(1205)
ROOT = os.path.join(os.path.dirname(__file__), '..')
OUT = os.path.join(ROOT, 'assets', 'tex')
N = 512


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


def save(arr, name):
    a = np.clip(arr * 255, 0, 255).astype(np.uint8)
    Image.fromarray(a).save(os.path.join(OUT, name + '.png'), optimize=True)


def normals(h, strength, name):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    v = np.stack([-dx, dy, np.ones_like(h)], -1)
    v /= np.linalg.norm(v, axis=-1, keepdims=True)
    save(v * 0.5 + 0.5, name + '_n')


def grid(n=N):
    y, x = np.mgrid[0:n, 0:n]
    return x.astype(float), y.astype(float)


def gray(v):
    return np.repeat(v[..., None], 3, -1)


def chapa():
    """Chapa ondulada pintada (gris claro para teñir), con óxido en regueros y suciedad abajo.
    Las ondas cambian a lo largo de x (columnas): en un tejado visto desde arriba, las ondas bajan
    por la pendiente."""
    x, y = grid()
    waves = 0.5 + 0.5 * np.sin(x / N * 2 * np.pi * 24)
    h = waves * 0.9 + noise(N, beta=3.0) * 0.1
    paint = 0.78 + 0.1 * noise(N, beta=2.6) + 0.06 * (waves - 0.5)
    # regueros de óxido que bajan desde las juntas (cada 128 px una junta de chapa)
    streak = noise(N, beta=2.0, aniso=(0.08, 1.0))
    joint = np.exp(-((y % 128) / 128.0) * 4.0)
    rust = np.clip((streak - 0.55) * 3.0, 0, 1) * (0.3 + 0.7 * joint)
    rust *= np.clip((noise(N, beta=2.4) - 0.35) * 2.5, 0, 1)
    col = gray(paint)
    rustc = np.array([0.55, 0.32, 0.18])
    col = col * (1 - rust[..., None] * 0.75) + rustc * rust[..., None] * 0.75
    # junta horizontal (solape) y tornillos
    lap = np.exp(-((y % 128) - 2.0) ** 2 / 3.0)
    col *= (1 - 0.25 * lap)[..., None]
    bolt = ((x % (N / 24) - N / 48) ** 2 + ((y % 128) - 6.0) ** 2) < 4.0
    col[bolt] *= 0.55
    save(col, 'chapa')
    normals(h - lap * 0.6, 6.0, 'chapa')
    # la misma, girada: ondas a lo largo de y (para la nave de medio cilindro)
    img = Image.open(os.path.join(OUT, 'chapa.png')).transpose(Image.Transpose.TRANSPOSE)
    img.save(os.path.join(OUT, 'chapa_t.png'), optimize=True)
    nimg = np.asarray(Image.open(os.path.join(OUT, 'chapa_n.png'))).astype(float) / 255.0
    nt = np.transpose(nimg, (1, 0, 2)).copy()
    # al girar, x e y del relieve se intercambian
    nt = nt[..., [1, 0, 2]]
    nt[..., 0] = 1.0 - nt[..., 0]
    nt[..., 1] = 1.0 - nt[..., 1]
    save(nt, 'chapa_t_n')


def hormigon():
    """Hormigón claro (para teñir): losas de 256 px con juntas, poros, manchas de humedad."""
    x, y = grid()
    base = 0.74 + 0.12 * noise(N, beta=2.2) + 0.06 * noise(N, beta=1.2)
    pores = (R.random((N, N)) < 0.012).astype(float)
    pores = np.clip(pores + np.roll(pores, 1, 0) * 0.5, 0, 1)
    stain = np.clip((noise(N, beta=3.0) - 0.62) * 2.5, 0, 1)
    jx = np.exp(-((x % 256) - 0.5) ** 2 / 2.0)
    jy = np.exp(-((y % 256) - 0.5) ** 2 / 2.0)
    joint = np.clip(jx + jy, 0, 1)
    v = base * (1 - 0.18 * stain) * (1 - 0.35 * pores) * (1 - 0.45 * joint)
    col = gray(v) * np.array([1.0, 0.99, 0.96])
    save(col, 'hormigon')
    normals(noise(N, beta=1.6) * 0.3 - joint * 0.8 - pores * 0.5, 3.0, 'hormigon')


def grava():
    """Grava: piedrecitas redondeadas de tonos grises y tostados, con sombra entre ellas."""
    x, y = grid()
    h = np.zeros((N, N))
    col = np.zeros((N, N, 3))
    tones = np.array([[0.62, 0.6, 0.56], [0.7, 0.66, 0.58], [0.52, 0.51, 0.5], [0.76, 0.72, 0.64], [0.58, 0.53, 0.46]])
    for _ in range(2600):
        cx, cy = R.random() * N, R.random() * N
        r = R.uniform(4.0, 9.0)
        rx, ry = r * R.uniform(0.8, 1.2), r * R.uniform(0.7, 1.0)
        dx = (x - cx + N / 2) % N - N / 2
        dy = (y - cy + N / 2) % N - N / 2
        d = (dx / rx) ** 2 + (dy / ry) ** 2
        m = d < 1.0
        hh = np.sqrt(np.clip(1.0 - d, 0, 1)) * r / 9.0
        upd = m & (hh > h)
        h[upd] = hh[upd]
        t = tones[R.integers(len(tones))] * R.uniform(0.85, 1.1)
        col[upd] = t
    gaps = h < 0.05
    col[gaps] = np.array([0.32, 0.3, 0.27])
    shade = 0.75 + 0.35 * np.clip(h, 0, 1)
    col *= shade[..., None]
    col *= (0.92 + 0.12 * noise(N, beta=2.0))[..., None]
    save(col, 'grava')
    normals(h, 5.0, 'grava')


def lona():
    """Lona de tienda y de camión (clara, para teñir): tejido fino, arrugas suaves y manchas."""
    x, y = grid()
    weave = 0.5 + 0.25 * np.sin(x * np.pi / 2.0) * np.sign(np.sin(y * np.pi / 4.0)) + 0.25 * np.sin(y * np.pi / 2.0)
    folds = noise(N, beta=3.2, aniso=(1.0, 0.3))
    dirt = np.clip((noise(N, beta=2.6) - 0.55) * 2.0, 0, 1)
    v = 0.8 + 0.06 * weave + 0.12 * (folds - 0.5) - 0.18 * dirt
    save(gray(v) * np.array([1.0, 0.98, 0.93]), 'lona')
    normals(folds * 1.2 + weave * 0.08, 4.0, 'lona')


def arpillera():
    """Arpillera de saco terrero: trama gruesa beis con hilos sueltos."""
    x, y = grid()
    p = 8.0
    wx = np.abs(np.sin(x * np.pi / p))
    wy = np.abs(np.sin(y * np.pi / p))
    over = (np.floor(x / p) + np.floor(y / p)) % 2
    thread = np.where(over > 0, wx, wy)
    v = 0.55 + 0.35 * thread + 0.1 * (noise(N, beta=2.0) - 0.5)
    dirt = np.clip((noise(N, beta=2.8) - 0.5) * 1.8, 0, 1)
    col = gray(v) * np.array([0.86, 0.74, 0.52])
    col *= (1 - 0.3 * dirt)[..., None]
    save(col, 'arpillera')
    normals(thread * 0.6 + noise(N, beta=2.0) * 0.2, 4.0, 'arpillera')


def valla():
    """Malla de alambre en rombos con transparencia (RGBA)."""
    x, y = grid()
    c = 32.0
    u = (x + y) / c
    v = (x - y) / c
    du = np.abs(u - np.round(u)) * c
    dv = np.abs(v - np.round(v)) * c
    w = 2.2
    a = np.clip(w - np.minimum(du, dv), 0, 1)
    shine = 0.7 + 0.3 * np.clip(1 - np.minimum(du, dv) / w, 0, 1)
    rgba = np.zeros((N, N, 4))
    rgba[..., 0] = 0.72 * shine
    rgba[..., 1] = 0.75 * shine
    rgba[..., 2] = 0.78 * shine
    rgba[..., 3] = a
    save(rgba, 'valla')


def camuflaje():
    """Red de camuflaje: retales de hoja en verdes y tostados, con huecos (RGBA)."""
    x, y = grid()
    n1 = noise(N, beta=3.0)
    n2 = noise(N, beta=3.4)
    leaf = noise(N, beta=1.4)
    col = np.zeros((N, N, 3))
    col[:] = np.array([0.33, 0.38, 0.2])
    col[n1 > 0.55] = np.array([0.45, 0.47, 0.26])
    col[n2 > 0.62] = np.array([0.52, 0.43, 0.28])
    col[(n1 < 0.35)] = np.array([0.22, 0.27, 0.15])
    col *= (0.8 + 0.4 * leaf)[..., None]
    # retales cortados: huecos entre las hojas y la malla de debajo
    holes = leaf < 0.36
    mesh = (np.abs(((x + y) / 24.0) % 1 - 0.5) < 0.06) | (np.abs(((x - y) / 24.0) % 1 - 0.5) < 0.06)
    a = np.where(holes, np.where(mesh, 1.0, 0.0), 1.0)
    col[holes & mesh] = np.array([0.2, 0.2, 0.17])
    rgba = np.concatenate([col, a[..., None]], -1)
    save(rgba, 'camuflaje')


if __name__ == '__main__':
    chapa()
    hormigon()
    grava()
    lona()
    arpillera()
    valla()
    camuflaje()
    print('hecho')
