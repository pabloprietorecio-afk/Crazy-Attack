"""Sonidos de los minijuegos de entrenamiento del cuartel (6 dic).

  entreno_marcha.ogg  marcha militar a 112 ppm: 4 golpes de baqueta para entrar y 44 tiempos
                      de marcha (bombo, caja con redobles, platos, metales y glockenspiel).
                      El primer golpe suena en t = 0: el juego cuenta los tiempos desde ahí.
  entreno_pisada.ogg  taconazo de bota en el patio (acierto en la marcha)
  entreno_diana.ogg   chasquido de madera y campanilla (diana acertada)
  entreno_frotar.ogg  chirrido de estropajo con espuma (limpiar el cuartel)
  entreno_silbato.ogg silbato del instructor (empieza / se acaba el tiempo)

Uso: python3 tools/gen_audio_entreno.py   (numpy, scipy y ffmpeg con libvorbis)
"""
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
BPM = 112.0
BEAT = 60.0 / BPM
COUNT_IN = 4
BEATS = 44
rng = np.random.default_rng(6)


def lp(x, f, o=2):
    b, a = butter(o, f / (SR / 2), "low")
    return lfilter(b, a, x)


def hp(x, f, o=2):
    b, a = butter(o, f / (SR / 2), "high")
    return lfilter(b, a, x)


def bp(x, f1, f2, o=2):
    b, a = butter(o, [f1 / (SR / 2), f2 / (SR / 2)], "band")
    return lfilter(b, a, x)


def env(n, a, d):
    t = np.arange(n) / SR
    e = np.exp(-np.maximum(t - a, 0) / d)
    e[t < a] = t[t < a] / a
    return e


def add(buf, x, at, g=1.0):
    i = int(at * SR)
    j = min(len(buf), i + len(x))
    if i < len(buf):
        buf[i:j] += g * x[: j - i]


def kick():
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 50 + 90 * np.exp(-t * 30)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * env(n, 0.002, 0.16) + 0.25 * lp(rng.uniform(-1, 1, n), 900) * env(n, 0.001, 0.01)


def snare(g=1.0, d=0.12):
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    noise = bp(rng.uniform(-1, 1, n), 1500, 9000) * env(n, 0.001, d)
    body = np.sin(2 * np.pi * 190 * t) * env(n, 0.001, 0.05)
    return g * (0.8 * noise + 0.5 * body)


def sticks():
    n = int(0.12 * SR)
    t = np.arange(n) / SR
    return (np.sin(2 * np.pi * 2300 * t) + 0.6 * np.sin(2 * np.pi * 3700 * t)) * env(n, 0.0005, 0.018) + \
        0.3 * hp(rng.uniform(-1, 1, n), 3000) * env(n, 0.0005, 0.01)


def cymbal(d=1.2):
    n = int(d * 1.6 * SR)
    x = hp(rng.uniform(-1, 1, n), 5000) * env(n, 0.002, d * 0.45)
    return x * 0.6


def bell(f, d=0.5):
    n = int(d * SR)
    t = np.arange(n) / SR
    return (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 3 * t) * np.exp(-t * 14) +
            0.15 * np.sin(2 * np.pi * f * 4.2 * t) * np.exp(-t * 25)) * env(n, 0.002, d * 0.35)


def brass(f, d):
    """Metal de banda: dientes de sierra un poco desafinados, filtro que se abre y vibrato."""
    n = int(d * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.25, 0, 1)
    x = np.zeros(n)
    for det in (0.997, 1.0, 1.004):
        ph = np.cumsum(f * det * vib) / SR
        x += 2 * (ph % 1.0) - 1
    a = np.clip(t / 0.03, 0, 1) * np.clip((d - t) / 0.06, 0, 1)
    bright = lp(x, 900 + 1800 * min(1.0, d * 2)) * a
    return bright / 3


NOTES = {"C4": 261.63, "D4": 293.66, "E4": 329.63, "F4": 349.23, "G4": 392.0, "A4": 440.0,
         "B4": 493.88, "C5": 523.25, "D5": 587.33, "E5": 659.25, "G3": 196.0, "C3": 130.81,
         "F3": 174.61, "E3": 164.81, "D3": 146.83, "A3": 220.0, "B3": 246.94}


def marcha():
    total = (COUNT_IN + BEATS) * BEAT + 2.5
    buf = np.zeros(int(total * SR))
    # entrada: cuatro golpes de baqueta
    for k in range(COUNT_IN):
        add(buf, sticks(), k * BEAT, 0.8 if k < 3 else 1.0)
    t0 = COUNT_IN * BEAT
    # melodía de metales: 4 frases de 8 tiempos + coda (nota, tiempos)
    mel = [("G4", 1), ("C5", 1), ("C5", 0.5), ("D5", 0.5), ("E5", 1), ("D5", 1), ("C5", 1), ("G4", 2),
           ("A4", 1), ("B4", 1), ("C5", 1), ("A4", 1), ("G4", 2), ("E4", 2),
           ("G4", 1), ("C5", 1), ("C5", 0.5), ("D5", 0.5), ("E5", 1), ("G4", 1), ("A4", 1), ("B4", 2),
           ("D5", 1), ("C5", 1), ("B4", 1), ("D5", 1), ("C5", 3), (None, 1),
           ("E5", 1), ("E5", 1), ("D5", 1), ("C5", 1), ("D5", 1), ("D5", 1), ("C5", 1), ("B4", 1),
           ("C5", 1), ("G4", 1), ("A4", 1), ("B4", 1), ("C5", 4)]
    tb = 0.0
    for nm, ln in mel:
        if nm is not None and tb < BEATS:
            add(buf, brass(NOTES[nm], ln * BEAT * 0.92), t0 + tb * BEAT, 0.34)
            add(buf, brass(NOTES[nm] / 2, ln * BEAT * 0.92), t0 + tb * BEAT, 0.16)
            add(buf, bell(NOTES[nm] * 2, 0.6), t0 + tb * BEAT, 0.09)
        tb += ln
    bass = ["C3", "G3", "C3", "G3", "F3", "C3", "G3", "G3"]
    for b in range(BEATS):
        at = t0 + b * BEAT
        # bombo en 1 y 3, caja acentuada en 2 y 4, redoble en el último tiempo de cada 4 compases
        if b % 2 == 0:
            add(buf, kick(), at, 0.9)
        else:
            add(buf, snare(1.0), at, 0.55)
        if b % 16 == 15:
            for k in range(8):
                add(buf, snare(0.35 + 0.08 * k, 0.05), at + k * BEAT / 8, 0.35)
        else:
            add(buf, snare(0.35, 0.05), at + BEAT * 0.5, 0.25)
            if b % 4 == 3:
                add(buf, snare(0.3, 0.04), at + BEAT * 0.75, 0.22)
        if b % 8 == 0:
            add(buf, cymbal(1.0), at, 0.35)
        n = NOTES[bass[(b // 2) % len(bass)]]
        add(buf, brass(n / 2, BEAT * 0.8), at, 0.22)
    # remate: platos y golpe final
    end = t0 + BEATS * BEAT
    add(buf, kick(), end, 1.0)
    add(buf, cymbal(2.0), end, 0.6)
    add(buf, brass(NOTES["C4"], 1.6), end, 0.3)
    add(buf, brass(NOTES["G4"], 1.6), end, 0.25)
    add(buf, brass(NOTES["C5"], 1.6), end, 0.25)
    return buf


def pisada():
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    thump = np.sin(2 * np.pi * (70 + 120 * np.exp(-t * 40)) * t) * env(n, 0.001, 0.05)
    grit = bp(rng.uniform(-1, 1, n), 800, 5000) * env(n, 0.001, 0.025)
    return 0.9 * thump + 0.6 * grit


def diana():
    n = int(0.5 * SR)
    t = np.arange(n) / SR
    tock = bp(rng.uniform(-1, 1, n), 600, 2500) * env(n, 0.0005, 0.02) + np.sin(2 * np.pi * 820 * t) * env(n, 0.0005, 0.03)
    ding = bell(1760, 0.5)[:n] * 0.5
    return 0.8 * tock + ding


def frotar():
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    f = 1500 + 500 * np.sin(2 * np.pi * 9 * t)
    sq = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.25
    bub = bp(rng.uniform(-1, 1, n), 2000, 7000) * (0.5 + 0.5 * np.sin(2 * np.pi * 31 * t) ** 2)
    a = np.sin(np.pi * t / t[-1])
    return (sq + 0.4 * bub) * a


def silbato():
    n = int(0.7 * SR)
    t = np.arange(n) / SR
    trill = 1 + 0.03 * np.sign(np.sin(2 * np.pi * 28 * t))
    x = np.sin(2 * np.pi * np.cumsum(2900 * trill) / SR) + 0.2 * hp(rng.uniform(-1, 1, n), 4000)
    a = np.clip(t / 0.02, 0, 1) * np.clip((0.7 - t) / 0.08, 0, 1)
    return x * a * 0.6


def write(name, x, peak=0.85):
    """peak=None: sin normalizar (pistas que suenan juntas)"""
    if peak is not None:
        x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with tempfile.TemporaryDirectory() as d:
        w = os.path.join(d, "a.wav")
        wavfile.write(w, SR, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-q:a", "6",
                        os.path.join(OUT, name)], check=True)
    print(name, round(len(x) / SR, 2), "s")


if __name__ == "__main__":
    write("entreno_marcha.ogg", marcha(), 0.8)
    write("entreno_pisada.ogg", pisada())
    write("entreno_diana.ogg", diana())
    write("entreno_frotar.ogg", frotar(), 0.6)
    write("entreno_silbato.ogg", silbato(), 0.7)
