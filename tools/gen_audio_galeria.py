"""Sonidos de la galería de tiro del entrenamiento (7 dic).

  entreno_disparo.ogg    disparo de fusil: chasquido seco, cuerpo grave y cola de eco en la calle
  entreno_casquillo.ogg  casquillo de latón que rebota dos veces en la barra
  entreno_astillas.ogg   diana de contrachapado que revienta: crujido, astillas y trozos que caen
  entreno_recarga.ogg    cargador fuera, cargador dentro y cerrojo

Uso: python3 tools/gen_audio_galeria.py   (numpy, scipy y ffmpeg con libvorbis)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from gen_audio_entreno import SR, lp, hp, bp, env, add, write  # noqa: E402

rng = np.random.default_rng(77)


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def disparo():
    n = int(1.1 * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    # chasquido supersónico: ruido muy agudo y cortísimo
    crack = hp(noise(0.012), 2500, 2) * env(int(0.012 * SR), 0.0005, 0.003)
    add(out, crack, 0.0, 1.0)
    # explosión de la boca: ruido medio con caída rápida
    blast = bp(noise(0.25), 200, 3200, 2) * env(int(0.25 * SR), 0.001, 0.035)
    add(out, blast, 0.0, 1.3)
    # cuerpo grave: golpe de presión que baja de tono
    f = 120 * np.exp(-t[: int(0.3 * SR)] * 12) + 45
    thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(int(0.3 * SR), 0.001, 0.07)
    add(out, thump, 0.0, 1.1)
    # eco de la calle: dos rebotes y una cola grave y oscura
    tail = lp(noise(1.0), 900, 2) * env(int(1.0 * SR), 0.02, 0.28)
    add(out, tail, 0.03, 0.35)
    for d, g in ((0.11, 0.35), (0.23, 0.2)):
        add(out, lp(blast, 1800), d, g)
    out = np.tanh(out * 1.6)
    return out


def casquillo():
    out = np.zeros(int(0.6 * SR))
    for at, g in ((0.0, 1.0), (0.17, 0.55), (0.29, 0.3)):
        m = int(0.12 * SR)
        tt = np.arange(m) / SR
        ping = (np.sin(2 * np.pi * 3950 * tt) + 0.6 * np.sin(2 * np.pi * 6120 * tt) + 0.3 * np.sin(2 * np.pi * 8800 * tt))
        ping *= env(m, 0.0005, 0.03)
        tick = hp(noise(0.004), 3000) * env(int(0.004 * SR), 0.0002, 0.001)
        add(out, ping, at, g * 0.5)
        add(out, tick, at, g * 0.6)
    return out


def astillas():
    out = np.zeros(int(0.9 * SR))
    # crujido principal de la madera que se parte
    crack = bp(noise(0.08), 900, 5000, 2) * env(int(0.08 * SR), 0.001, 0.018)
    add(out, crack, 0.0, 1.4)
    knock = lp(noise(0.12), 500, 2) * env(int(0.12 * SR), 0.001, 0.03)
    add(out, knock, 0.0, 1.2)
    # chasquidos de astillas sueltas
    for i in range(14):
        at = 0.01 + rng.uniform(0, 0.16)
        c = bp(noise(0.01), 1500, 7000) * env(int(0.01 * SR), 0.0003, 0.0025)
        add(out, c, at, rng.uniform(0.3, 0.8))
    # trozos que caen y rebotan en el suelo
    for i in range(7):
        at = 0.28 + rng.uniform(0, 0.4)
        k = bp(noise(0.03), 300, 2200) * env(int(0.03 * SR), 0.001, 0.008)
        add(out, k, at, rng.uniform(0.15, 0.4))
    return np.tanh(out * 1.3)


def recarga():
    out = np.zeros(int(0.9 * SR))
    def clack(at, g, lo=700, hi=4500, d=0.012):
        c = bp(noise(0.05), lo, hi) * env(int(0.05 * SR), 0.0005, d)
        add(out, c, at, g)
    clack(0.0, 0.7)                 # cargador fuera
    clack(0.38, 1.0, 500, 3500)     # cargador dentro
    clack(0.40, 0.5, 2000, 7000, 0.004)
    clack(0.62, 0.8, 900, 5000)     # cerrojo atrás
    clack(0.72, 1.0, 600, 4000)     # cerrojo adelante
    return out


if __name__ == "__main__":
    write("entreno_disparo.ogg", disparo(), 0.95)
    write("entreno_casquillo.ogg", casquillo(), 0.6)
    write("entreno_astillas.ogg", astillas(), 0.9)
    write("entreno_recarga.ogg", recarga(), 0.8)
