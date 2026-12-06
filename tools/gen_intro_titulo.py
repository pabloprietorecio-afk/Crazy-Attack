#!/usr/bin/env python3
"""Piezas de la intro del título «TOY WAR Z» (scripts/intro_titulo.gd), hechas por código.

Imágenes (assets/ui/):
  intro_toy.png, intro_war.png  las palabras «TOY» y «WAR» de juguete con relieve, iguales que en el logo
                                del menú (tools/gen_logo.py) pero a 1,5 veces su tamaño y sin girar, para
                                que la intro las mueva, las gire y las vea nítidas en pantallas grandes.
  La Z es assets/ui/z_cosida.png (la del icono, del hilo del nombre); aquí no se toca.

Sonidos (assets/audio/), sintetizados, sin muestras de terceros:
  canonazo.ogg         cañonazo TENEBROSO (Pablo, 6 dic: que contraste con el colorido): golpe grave, metales
                       graves en semitono, campana apagada y sala enorme
  canonazo_grande.ogg  el de la Z: más grave y largo, con un gruñido debajo
  presagio.ogg         soplo que sube justo antes de cada palabra
  presagio_grande.ogg  el de la carga de la Z, con dos latidos

Uso: python3 tools/gen_intro_titulo.py   (necesita pillow, numpy, scipy y ffmpeg con libvorbis)
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from scipy.signal import butter, fftconvolve, sosfilt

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


def reverb(x, secs=2.4, wet=0.45, tone=1800):
    """Sala grande y oscura: convolución con ruido que se apaga, sin agudos."""
    n = int(SR * secs)
    t = np.arange(n) / SR
    ir = lp(rng.standard_normal(n), tone) * np.exp(-t / (secs * 0.28))
    ir[: int(SR * 0.025)] = 0.0  # predelay
    ir /= np.sqrt(np.sum(ir ** 2))
    y = fftconvolve(np.concatenate([x, np.zeros(n)]), ir)[: x.size + n]
    return np.concatenate([x, np.zeros(n)]) + y * wet


def cluster(t, notes, saw=True):
    """Acorde disonante de metales graves (sierra filtrada con algo de desafinación)."""
    out = np.zeros_like(t)
    for f in notes:
        for det in (-0.4, 0.0, 0.5):
            ph = (f + det) * t
            out += (2 * (ph % 1.0) - 1) if saw else np.sin(2 * np.pi * ph)
    return out / (3 * len(notes))


def cannon(big):
    """Cañonazo tenebroso: golpe grave y seco, acorde disonante de metales que se arrastra y sala enorme."""
    dur = 2.4 if big else 1.6
    t = np.arange(int(SR * dur)) / SR
    n = rng.standard_normal(t.size)
    crack = hp(n, 2500) * env(t, 0.0005, 0.008) * 0.5
    f0 = (48 if big else 58) + (150 if big else 170) * np.exp(-t / 0.045)
    ph = 2 * np.pi * np.cumsum(f0) / SR
    body = np.tanh(np.sin(ph) * env(t, 0.002, 0.45 if big else 0.3) * 4.0) * 0.8
    blast = lp(n, 900) * env(t, 0.001, 0.08) * 1.2
    # metales graves en semitono (la, si bemol, mi): suena a amenaza, no a fiesta
    notes = [55.0, 58.27, 82.41, 87.31] if big else [55.0, 58.27, 82.41]
    brass = lp(cluster(t, notes), 650 if big else 520, 2) * env(t, 0.012, 0.9 if big else 0.55) * (1.6 if big else 1.2)
    brass = np.tanh(brass * 2.0)
    # golpe de campana grave y apagada (parcial inarmónico), como una campana de iglesia lejana
    bell = np.zeros_like(t)
    for fr, a, d in ((110.0, 1.0, 1.4), (164.0, 0.6, 1.0), (233.0, 0.45, 0.7), (299.0, 0.3, 0.5)):
        bell += a * np.sin(2 * np.pi * fr * t) * np.exp(-t / d)
    bell *= 0.22 if big else 0.16
    x = crack + body + blast + brass + bell
    if big:
        # gruñido distorsionado por debajo: el peluche que se despierta
        g = lp(rng.standard_normal(t.size), 220) * (1 + 0.8 * np.sin(2 * np.pi * 23 * t))
        x += np.tanh(g * 3) * env(t, 0.1, 0.7) * 0.35
    x = reverb(x, 3.0 if big else 2.2, 0.55 if big else 0.42)
    return np.tanh(x * 1.05)


def omen(big):
    """Lo que se oye justo antes del cañonazo: un soplo al revés que sube (latido de miedo)."""
    dur = 0.75 if big else 0.42
    t = np.arange(int(SR * dur)) / SR
    k = t / dur
    air = bp(rng.standard_normal(t.size), 180, 1400) * k ** 3
    f = 70 + 40 * k
    drone = cluster(t * (f / f[0]), [55.0, 58.27]) * k ** 2
    x = air * 0.6 + lp(drone, 500) * 0.8
    if big:
        # dos latidos de corazón
        for at in (0.12, 0.38):
            i = int(at * SR)
            ln = int(SR * 0.12)
            tt = np.arange(ln) / SR
            x[i:i + ln] += np.sin(2 * np.pi * 50 * tt) * np.exp(-tt / 0.04) * 0.9
    x *= np.minimum((dur - t) / 0.01, 1.0)
    return x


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
    save_ogg(omen(False), "presagio.ogg", 0.6)
    save_ogg(omen(True), "presagio_grande.ogg", 0.7)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "todo"
    if what in ("todo", "imagenes"):
        images()
    if what in ("todo", "sonidos"):
        sounds()
