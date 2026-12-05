"""Texturas procedurales repetibles (sin costuras) para Crazy Attack.

Se generan con ruido filtrado en frecuencia (FFT), que es periódico por construcción.
    python3 tools/gen_textures.py
Crea assets/tex/{madera,moqueta,papel_pared,regla}.png y assets/fx/noise.png.
"""
import numpy as np
from PIL import Image
import os

R = np.random.default_rng(7)
S = 1   # factor de resolución (--hd)
ROOT = os.path.join(os.path.dirname(__file__), '..')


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


def save(arr, path):
    Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8)).save(os.path.join(ROOT, path), optimize=True)


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,))
    xs = [s[0] for s in stops]
    for c in range(3):
        out[..., c] = np.interp(t, xs, [s[1][c] / 255.0 for s in stops])
    return out


def wood():
    # tablones: vetas alargadas en Y, cada tablón con su tono y juntas oscuras
    n = 512 * S
    grain = noise(n, n, 2.2, aniso=(1.0, 0.08))  # muy estirado en vertical
    fine = noise(n, n, 1.2, aniso=(1.0, 0.3))
    rings = (np.sin((grain * 22.0) + fine * 3.0) * 0.5 + 0.5)
    x = np.arange(n)[None, :].repeat(n, 0)
    plank = (x // (n // 4))
    shade = np.array([0.0, 0.08, -0.05, 0.04])[plank]
    t = 0.45 + (rings - 0.5) * 0.35 + (fine - 0.5) * 0.25 + shade
    col = ramp(t, [(0.0, (120, 70, 35)), (0.45, (178, 115, 62)), (0.75, (214, 160, 98)), (1.0, (232, 190, 130))])
    edge = (x % (n // 4))
    gap = ((edge < 2 * S) | (edge > n // 4 - 2 * S)).astype(float)
    # juntas transversales escalonadas por tablón
    y = np.arange(n)[:, None].repeat(n, 1)
    off = np.array([0, 200, 90, 330])[plank] * S
    gap = np.maximum(gap, (((y + off) % n) < 2 * S).astype(float))
    col *= (1.0 - gap[..., None] * 0.55)
    save(col, 'assets/tex/madera.png')


def carpet():
    # moqueta azul de pelo corto: fibra fina + manchas suaves + trama
    n = 256
    fib = noise(n, n, 0.6)
    blot = noise(n, n, 3.0)
    weave = (np.sin(np.arange(n)[:, None] * np.pi / 2) * np.sin(np.arange(n)[None, :] * np.pi / 2)) * 0.5 + 0.5
    t = 0.5 + (fib - 0.5) * 0.55 + (blot - 0.5) * 0.35 + (weave - 0.5) * 0.08
    col = ramp(t, [(0.0, (34, 46, 84)), (0.5, (58, 78, 128)), (1.0, (92, 112, 165))])
    save(col, 'assets/tex/moqueta.png')


def wallpaper():
    # papel pintado rosa con rayas anchas y textura de papel
    n = 256 * S
    x = np.arange(n)[None, :].repeat(n, 0)
    stripe = ((x % (64 * S)) < 26 * S).astype(float)
    pin = (np.abs(x % (64 * S) - 32 * S) < S).astype(float)
    paper = noise(n, n, 1.5)
    base = np.array([255, 170, 205]) / 255.0
    light = np.array([255, 214, 232]) / 255.0
    col = base * (1 - stripe[..., None]) + light * stripe[..., None]
    col = col * (1 - pin[..., None] * 0.18)
    col *= (0.92 + paper[..., None] * 0.12)
    save(col, 'assets/tex/papel_pared.png')


def ruler():
    # canto de la regla: plástico amarillo con brillo suave y rayas de uso
    n = 256
    scratch = noise(n, n, 1.0, aniso=(1.0, 0.05))
    t = 0.6 + (scratch - 0.5) * 0.25
    col = ramp(t, [(0.0, (220, 160, 20)), (0.6, (255, 205, 55)), (1.0, (255, 230, 120))])
    save(col, 'assets/tex/regla.png')


def fx_noise():
    n = 128
    a = noise(n, n, 2.0)
    b = noise(n, n, 1.4)
    c = noise(n, n, 2.6)
    img = np.stack([a, b, c], -1)
    save(img, 'assets/fx/noise.png')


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
    if _main_hd({'madera': wood, 'papel_pared': wallpaper}):
        raise SystemExit
    wood(); carpet(); wallpaper(); ruler(); fx_noise()
    print('ok')
