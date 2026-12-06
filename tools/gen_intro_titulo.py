#!/usr/bin/env python3
"""Piezas de la intro del título «TOY WAR Z» (scripts/intro_titulo.gd), hechas por código.

Imágenes (assets/ui/):
  intro_toy.png, intro_war.png  las palabras «TOY» y «WAR» de juguete con relieve, iguales que en el logo
                                del menú (tools/gen_logo.py) pero a 1,5 veces su tamaño y sin girar, para
                                que la intro las mueva, las gire y las vea nítidas en pantallas grandes.
  La Z es assets/ui/z_cosida.png (la del icono, del hilo del nombre); aquí no se toca.

Sonidos PROVISIONALES (assets/audio/), sintetizados; Pablo (6 dic) quiere una musiquita de miedo con una nota
más fuerte en cada palabra, y los definitivos serán de ElevenLabs (tools/audio/intro_eleven.py los pone con
estos mismos nombres, y ya no hace falta volver a correr esta parte):
  intro_musica.ogg   fondo de miedo de 5,8 s (cuerdas graves y caja de música desafinada), empieza con la intro
  intro_golpe_1.ogg  nota fuerte de «TOY» (acorde disonante de orquesta en la)
  intro_golpe_2.ogg  la de «WAR», un semitono más arriba
  intro_golpe_z.ogg  la de la Z: más grave, con metales y un «aaah» de coro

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


def bell(t, f, decay=0.9):
    """Nota de caja de música: parciales inarmónicos que se apagan rápido."""
    x = np.zeros_like(t)
    for m, a, d in ((1.0, 1.0, 1.0), (2.76, 0.45, 0.45), (5.4, 0.22, 0.22), (8.93, 0.1, 0.12)):
        x += a * np.sin(2 * np.pi * f * m * t) * np.exp(-t / (decay * d))
    return x * np.minimum(t / 0.002, 1.0)


def music_bed():
    """Musiquita de miedo de fondo (5,8 s, empieza con play()): cuerdas graves que tiemblan y una caja de música
    desafinada y lenta; crece hasta la Z, la caja se calla con el golpe de la Z y queda el acorde apagándose."""
    dur = 5.8
    t = np.arange(int(SR * dur)) / SR
    x = np.zeros_like(t)
    # cuerdas graves: la y mi con trémolo, y un si bemol que entra rozando (semitono = inquietud)
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * 7.0 * t)
    swell = np.clip(t / 2.5, 0, 1) ** 1.5 * np.where(t < 2.55, 1.0, np.exp(-(t - 2.55) / 1.6))
    strings = cluster(t, [55.0, 82.41, 110.0]) * 0.9 + cluster(t, [116.54]) * 0.5 * np.clip((t - 1.3) / 1.0, 0, 1)
    x += lp(strings, 700, 2) * trem * (0.25 + 0.75 * swell) * 0.9
    # caja de música desafinada (la menor con séptima disminuida), un poco lenta y torcida
    mel = [(0.05, 659.3), (0.42, 523.3), (0.78, 440.0), (1.12, 415.3), (1.46, 493.9), (1.8, 440.0),
           (2.05, 349.2), (2.25, 329.6), (2.42, 311.1)]
    for at, f in mel:
        i = int(at * SR)
        tt = t[: t.size - i]
        wob = 1.0 + 0.012 * np.sin(2 * np.pi * 1.7 * tt)  # la cuerda de la caja, cansada
        x[i:] += bell(tt, f * 0.985 * wob, 1.1) * 0.32
    # latido grave bajo todo, cada vez más rápido
    for at in (0.0, 0.85, 1.6, 2.15):
        i = int(at * SR)
        ln = int(SR * 0.2)
        tt = np.arange(ln) / SR
        x[i:i + ln] += np.sin(2 * np.pi * 52 * tt) * np.exp(-tt / 0.06) * 0.7
    x *= np.minimum((dur - t) / 0.8, 1.0)
    y = reverb(x, 2.6, 0.5, 2400)
    return y[: int(SR * dur)]


def choir(t, notes):
    """«Aaah» de coro sintético (formantes de la a) para el golpe de la Z."""
    src = cluster(t, notes)
    out = np.zeros_like(t)
    for f, bw, a in ((800, 120, 1.0), (1150, 140, 0.6), (2900, 220, 0.25)):
        out += bp(src, f - bw, f + bw) * a
    return out


def stab(root, big):
    """Nota fuerte de orquesta de miedo con cada palabra: piano grave, cuerdas en golpe, timbal y sala.
    No es un disparo: es un acorde disonante (raíz, tercera menor y tritono)."""
    dur = 3.2 if big else 1.8
    t = np.arange(int(SR * dur)) / SR
    n = rng.standard_normal(t.size)
    notes = [root, root * 1.189, root * 1.414]
    # piano grave: nota con su octava y un golpe de martillo
    piano = np.zeros_like(t)
    for f in (root / 2, root, root * 1.414):
        for h, a in ((1, 1.0), (2, 0.5), (3, 0.25), (4, 0.12)):
            piano += a * np.sin(2 * np.pi * f * h * 1.0008 ** h * t) * np.exp(-t / (1.4 / h))
    piano = piano * 0.18 + hp(n, 1500) * env(t, 0.0005, 0.01) * 0.3
    strings = np.tanh(lp(cluster(t, notes + [root * 2]), 2400, 2) * 2.5) * env(t, 0.006, 0.35 if big else 0.25) * 0.7
    f0 = (62 if big else 70) * (1 + 0.15 * np.exp(-t / 0.03))
    timp = np.sin(2 * np.pi * np.cumsum(f0) / SR) * env(t, 0.002, 0.7 if big else 0.45) * 0.8
    timp += lp(n, 500) * env(t, 0.001, 0.05) * 0.5
    x = piano + strings + timp
    if big:
        brass = np.tanh(lp(cluster(t, [root / 2, root / 2 * 1.06, root * 0.707]), 900, 2) * 3.0) * env(t, 0.02, 1.2) * 0.6
        x += brass + choir(t, [root, root * 1.189, root * 1.5, root * 2]) * env(t, 0.12, 1.5) * 1.4
    y = reverb(x, 3.2 if big else 2.2, 0.5 if big else 0.4, 2600)
    return np.tanh(y * 1.05)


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
    save_ogg(music_bed(), "intro_musica.ogg", 0.5)
    save_ogg(stab(110.0, False), "intro_golpe_1.ogg", 0.85)
    save_ogg(stab(116.54, False), "intro_golpe_2.ogg", 0.85)
    save_ogg(stab(82.41, True), "intro_golpe_z.ogg", 0.97)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "todo"
    if what in ("todo", "imagenes"):
        images()
    if what in ("todo", "sonidos"):
        sounds()
