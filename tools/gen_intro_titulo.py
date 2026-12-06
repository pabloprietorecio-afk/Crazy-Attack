#!/usr/bin/env python3
"""Piezas de la intro del título «TOY WAR Z» (scripts/intro_titulo.gd), hechas por código.

Imágenes (assets/ui/):
  intro_toy.png, intro_war.png  las palabras «TOY» y «WAR» de juguete con relieve, iguales que en el logo
                                del menú (tools/gen_logo.py) pero a 1,5 veces su tamaño y sin girar, para
                                que la intro las mueva, las gire y las vea nítidas en pantallas grandes.
  La Z es assets/ui/z_cosida.png (la del icono, del hilo del nombre); aquí no se toca.

Sonidos (assets/audio/), sintetizados, sin muestras de terceros:
  canonazo.ogg         cañonazo de dibujos animados: chasquido, «bum» saturado y cola de humo
  canonazo_grande.ogg  el de la Z: más grave, más largo, con eco y cascotes
  silbido_bala.ogg     la bala que sale del cañón hacia la cámara (silbido corto que sube)

Uso: python3 tools/gen_intro_titulo.py   (necesita pillow, numpy, scipy y ffmpeg con libvorbis)
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from scipy.signal import butter, sosfilt

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FONT = os.path.join(ROOT, "assets", "fonts", "LilitaOne-Regular.ttf")
UI = os.path.join(ROOT, "assets", "ui")
AUDIO = os.path.join(ROOT, "assets", "audio")
K = 1.5  # escala respecto a tools/gen_logo.py


# ------------------------------------------------------------------ palabras

def word(txt, size, top, bottom, depth, track=0):
    """Misma receta que word() de tools/gen_logo.py, con todas las medidas por K."""
    size, depth, track = int(size * K), int(depth * K), int(track * K)
    f = ImageFont.truetype(FONT, size)
    widths = [f.getbbox(c)[2] - f.getbbox(c)[0] for c in txt]
    tw = sum(widths) + track * (len(txt) - 1)
    asc = f.getbbox(txt)[3]
    pad = int(60 * K)
    m = Image.new("L", (tw + pad * 2, asc + pad * 2), 0)
    d = ImageDraw.Draw(m)
    x = pad
    for c, w in zip(txt, widths):
        d.text((x - f.getbbox(c)[0], pad), c, font=f, fill=255)
        x += w + track
    m = m.crop(m.getbbox())
    mw, mh = m.size
    b = int(20 * K)
    out = Image.new("RGBA", (mw + 2 * b + depth, mh + 2 * b + depth), (0, 0, 0, 0))
    o = (b, b)
    sw = int(8 * K)
    stroke = m.filter(ImageFilter.MaxFilter(2 * sw + 1))
    for i in range(depth, 0, -1):
        k = i / depth
        col = (int(28 + 20 * (1 - k)), int(32 + 18 * (1 - k)), int(22 + 10 * (1 - k)), 255)
        out.paste(Image.new("RGBA", stroke.size, col), (o[0] - sw + i, o[1] - sw + i), stroke)
    out.paste(Image.new("RGBA", stroke.size, (24, 26, 18, 255)), (o[0] - sw, o[1] - sw), stroke)
    g = Image.new("RGBA", m.size)
    gd = ImageDraw.Draw(g)
    for y in range(mh):
        t = y / max(1, mh - 1)
        c = [int(top[j] * (1 - t) + bottom[j] * t) for j in range(3)]
        gd.line([(0, y), (mw, y)], fill=tuple(c) + (255,))
    hi = Image.new("L", m.size, 0)
    ImageDraw.Draw(hi).rectangle([0, 0, mw, int(mh * 0.38)], fill=70)
    hi = ImageChops.multiply(hi, m.filter(ImageFilter.MinFilter(13)))
    g = Image.composite(Image.new("RGBA", m.size, (255, 255, 255, 255)), g, hi)
    out.paste(g, o, m)
    edge = ImageChops.subtract(m, m.filter(ImageFilter.MinFilter(11)))
    out.paste(Image.new("RGBA", m.size, (60, 50, 20, 255)), o, edge.point(lambda p: p * 0.55))
    return out


def images():
    toy = word("TOY", 210, (255, 236, 160), (232, 170, 50), 16, track=6)
    war = word("WAR", 300, (255, 236, 160), (226, 150, 40), 22, track=4)
    toy.save(os.path.join(UI, "intro_toy.png"), optimize=True)
    war.save(os.path.join(UI, "intro_war.png"), optimize=True)
    print("intro_toy.png", toy.size, "intro_war.png", war.size)


# ------------------------------------------------------------------ sonidos

SR = 44100
rng = np.random.default_rng(11)


def lp(x, f, order=2):
    return sosfilt(butter(order, min(f, SR * 0.45), "low", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def env(t, a, d):
    return np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-np.maximum(t - a, 0) / d)


def cannon(big):
    dur = 2.6 if big else 1.6
    t = np.arange(int(SR * dur)) / SR
    n = rng.standard_normal(t.size)
    # chasquido de la mecha y la pólvora (muy corto, brillante)
    crack = hp(n, 1800) * env(t, 0.0005, 0.012) * 0.9
    # «bum»: seno que cae de tono, saturado para que tenga armónicos y se oiga en el altavoz del móvil
    f0 = (95 if big else 120) + (190 if big else 230) * np.exp(-t / 0.05)
    ph = 2 * np.pi * np.cumsum(f0) / SR
    body = np.sin(ph) * env(t, 0.002, 0.33 if big else 0.2)
    body = np.tanh(body * 3.2) * 0.75
    # golpe de aire (ruido grave) y la cola de humo que retumba
    blast = lp(n, 1400 if big else 1800) * env(t, 0.001, 0.09 if big else 0.06) * 1.4
    rumble = lp(hp(n, 60), 380 if big else 520, 3) * env(t, 0.03, 0.75 if big else 0.42) * (1.5 if big else 1.0)
    x = crack + body + blast + rumble
    if big:
        # cascotes: chasquidos sueltos que caen tras la explosión
        for _ in range(26):
            at = 0.18 + rng.random() * 1.1
            i = int(at * SR)
            ln = int(SR * (0.01 + rng.random() * 0.03))
            if i + ln < x.size:
                g = bp(rng.standard_normal(ln), 900 + rng.random() * 2500, 5200) * np.exp(-np.arange(ln) / (ln * 0.25))
                x[i:i + ln] += g * (0.25 * np.exp(-(at - 0.18) / 0.6))
    # un eco corto, como en un patio
    dl = int(SR * (0.19 if big else 0.15))
    e = np.zeros_like(x)
    e[dl:] = lp(x[:-dl], 1600) * (0.32 if big else 0.22)
    x = x + e
    x = np.tanh(x * 1.1)
    return x


def whistle():
    dur = 0.42
    t = np.arange(int(SR * dur)) / SR
    f = 700 + 1900 * (t / dur) ** 1.4
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) * 0.35 + np.sin(2 * ph) * 0.08
    air = bp(rng.standard_normal(t.size), 1500, 6000) * 0.3
    a = np.minimum(t / 0.05, 1.0) * np.minimum((dur - t) / 0.08, 1.0)
    return (tone + air) * a


def save_ogg(x, name, peak=0.93):
    x = x / max(np.max(np.abs(x)), 1e-6) * peak
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with tempfile.TemporaryDirectory() as td:
        wp = os.path.join(td, "a.wav")
        with wave.open(wp, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        out = os.path.join(AUDIO, name)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wp, "-c:a", "libvorbis", "-q:a", "6", out], check=True)
    print(name, round(x.size / SR, 2), "s")


def sounds():
    save_ogg(cannon(False), "canonazo.ogg")
    save_ogg(cannon(True), "canonazo_grande.ogg", 0.97)
    save_ogg(whistle(), "silbido_bala.ogg", 0.6)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "todo"
    if what in ("todo", "imagenes"):
        images()
    if what in ("todo", "sonidos"):
        sounds()
