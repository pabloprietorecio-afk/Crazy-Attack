#!/usr/bin/env python3
"""Piezas de la intro del título «TOY SOLDIER Z» (scripts/intro_titulo.gd), hechas por código.

Imágenes (assets/ui/):
  intro_toy.png, intro_soldier.png  las palabras «TOY» y «SOLDIER» de juguete con relieve, iguales que en el logo
                                del menú (tools/gen_logo.py) pero a 1,5 veces su tamaño y sin girar, para
                                que la intro las mueva, las gire y las vea nítidas en pantallas grandes.
  La Z es assets/ui/z_cosida.png (la del icono, del hilo del nombre); aquí no se toca.

Música PROVISIONAL (assets/audio/intro_musica.ogg), sintetizada: Pablo (6 dic) quiere solo música de miedo, sin
golpes ni «hurra», que se intensifique con cada palabra (ver music_bed). La definitiva puede ser de ElevenLabs
(tools/audio/intro_eleven.py).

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
    soldier = word("SOLDIER", 215, (255, 236, 160), (226, 150, 40), 22, track=3)
    toy.save(os.path.join(UI, "intro_toy.png"), optimize=True)
    soldier.save(os.path.join(UI, "intro_soldier.png"), optimize=True)
    print("intro_toy.png", toy.size, "intro_soldier.png", soldier.size)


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


# momentos de las palabras (iguales que SHOT_TOY, SHOT_SOLDIER y SHOT_Z de scripts/intro_titulo.gd)
T_TOY, T_SOLDIER, T_Z = 0.7, 1.6, 2.7
DUR = 5.6


def ramp(t, at, rise=0.35):
    """0 antes de «at», sube suave hasta 1 (sin golpe: la música crece, no pega)."""
    k = np.clip((t - at + rise) / rise, 0, 1)
    return k * k * (3 - 2 * k)


def music_bed():
    """Música de miedo de toda la intro (Pablo, 6 dic: sin golpes ni «hurra», solo música que se intensifica con
    cada palabra y que dure lo bastante para dar miedo de verdad). Empieza con play().
      0 s      dron grave, viento y caja de música desafinada que va lenta; latido lento
      TOY      entran las cuerdas graves en trémolo
      SOLDIER  cuerdas agudas que rozan un semitono, metales graves, el latido se acelera
      Z        todo a la vez con coro «aaah»; la caja de música se tuerce y se para; se apaga hasta el final"""
    t = np.arange(int(SR * DUR)) / SR
    x = np.zeros_like(t)
    fade = np.minimum((DUR - t) / 1.8, 1.0) ** 1.5
    # dron y viento desde el principio
    x += lp(cluster(t, [55.0, 82.41]), 300, 2) * (0.25 + 0.15 * ramp(t, T_SOLDIER, 1.0)) * 0.9
    wind = bp(rng.standard_normal(t.size), 300, 1400) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.23 * t + 1.0)) ** 2
    x += wind * 0.12
    # TOY: cuerdas graves en trémolo
    trem = 0.7 + 0.3 * np.sin(2 * np.pi * 7.0 * t)
    x += lp(cluster(t, [110.0, 130.81, 164.81]), 900, 2) * trem * ramp(t, T_TOY) * 0.55
    # SOLDIER: cuerdas agudas en semitono (si bemol contra la) y metales graves
    trem2 = 0.6 + 0.4 * np.sin(2 * np.pi * 9.0 * t)
    x += lp(cluster(t, [440.0, 466.16]), 2600, 2) * trem2 * ramp(t, T_SOLDIER) * 0.28
    x += np.tanh(lp(cluster(t, [55.0, 58.27, 77.78]), 700, 2) * 2.5) * ramp(t, T_SOLDIER) * 0.35
    # Z: coro y metales a tope
    x += choir(t, [220.0, 261.63, 311.13, 440.0]) * ramp(t, T_Z) * 1.6
    x += np.tanh(lp(cluster(t, [41.2, 43.65, 61.74, 82.41]), 900, 2) * 3.0) * ramp(t, T_Z) * 0.45
    # redoble de timbal que crece hasta la Z (es un crescendo, no un golpe)
    roll_t = np.clip((t - (T_Z - 0.9)) / 0.9, 0, 1) * (t < T_Z + 0.2)
    hits = np.zeros_like(t)
    step = int(SR * 0.055)
    for i in range(int((T_Z - 0.9) * SR), int((T_Z + 0.2) * SR), step):
        ln = int(SR * 0.08)
        tt = np.arange(ln) / SR
        hits[i:i + ln] += np.sin(2 * np.pi * 68 * tt) * np.exp(-tt / 0.05)
    x += lp(hits, 400) * roll_t ** 2 * 0.5
    # caja de música desafinada: frase lenta que se repite y al final se tuerce y se para
    mel = [659.3, 523.3, 440.0, 415.3, 493.9, 440.0, 349.2, 329.6]
    at = 0.1
    k = 0
    while at < T_Z + 0.45:
        f = mel[k % len(mel)]
        slow = 1.0
        if at > T_Z - 0.2:
            slow = 0.94 - 0.05 * (at - T_Z)  # la cuerda se acaba: notas más graves y torcidas
        i = int(at * SR)
        tt = t[: t.size - i]
        wob = 1.0 + 0.012 * np.sin(2 * np.pi * 1.7 * tt)
        x[i:] += bell(tt, f * 0.985 * slow * wob, 1.1) * (0.3 + 0.1 * ramp(t[i:i + 1], T_SOLDIER)[0])
        at += 0.3 if at < T_SOLDIER else 0.24
        k += 1
    # latido: lento al principio, más rápido con SOLDIER, se para con la Z
    beat_at = 0.0
    while beat_at < T_Z:
        for dbl in (0.0, 0.16):
            i = int((beat_at + dbl) * SR)
            ln = int(SR * 0.2)
            tt = np.arange(ln) / SR
            x[i:i + ln] += np.sin(2 * np.pi * 52 * tt) * np.exp(-tt / 0.06) * (0.55 if dbl == 0 else 0.35)
        beat_at += 0.7 if beat_at < T_SOLDIER else 0.45
    x *= fade
    y = reverb(x, 2.8, 0.5, 2400)[: int(SR * DUR)]
    # limitador suave: más presencia sin saturar (como el resto de la música del juego, ~-12 LUFS)
    y = y / np.max(np.abs(y))
    return np.tanh(y * 2.6)


def choir(t, notes):
    """«Aaah» de coro sintético (formantes de la a)."""
    src = cluster(t, notes)
    out = np.zeros_like(t)
    for f, bw, a in ((800, 120, 1.0), (1150, 140, 0.6), (2900, 220, 0.25)):
        out += bp(src, f - bw, f + bw) * a
    return out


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
    save_ogg(music_bed(), "intro_musica.ogg", 0.9)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "todo"
    if what in ("todo", "imagenes"):
        images()
    if what in ("todo", "sonidos"):
        sounds()
