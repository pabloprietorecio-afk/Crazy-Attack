"""Sonidos del mono de platillos, el pato descosido y el cascanueces de cuerda (9 dic).

    python3 tools/audio/mono_pato_engranajes.py [carpeta_destino]

- mono_chillido: chillido de mono de juguete con la cuerda rascando debajo.
- mono_platillazo: choque de platillos de latón con cola que vibra.
- mono_disco: platillo que zumba al volar girando.
- pato_graznido: graznido ronco y enfadado.
- pato_patitos: fila de patitos de goma que pitan a destiempo.
- pato_aleteo: aleteos pesados, graznido y golpe al caer.
- engr_cuerda: llave de cuerda con su carraca que acelera.
- engr_ruedas: ruedas dentadas que ruedan rechinando.

Provisionales hasta que Pablo suba los de ElevenLabs (rondas/ia3d_siete/sonidos_elevenlabs.md).
Usa las mismas reglas que tools/audio/ventrilocuo.py: paso alto a 110 Hz y volumen fijo.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ventrilocuo as v  # noqa: E402

if len(sys.argv) > 1:
    v.OUT = sys.argv[1]
SR = v.SR
rng = np.random.default_rng(23)
place, reson, finish = v.place, v.reson, v.finish


def tone_voice(f_curve, formants, buzz=0.35):
    """Voz simple: pulso glotal por la curva de tono y unos formantes."""
    ph = 2 * np.pi * np.cumsum(f_curve) / SR
    src = sum(np.sin(ph * h) / h ** 0.85 for h in range(1, 16))
    src += buzz * np.sign(np.sin(ph))
    out = np.zeros(len(src))
    for f, bw, g in formants:
        out += reson(src, f, bw) * g
    return out


def cymbal(dur=1.6, vel=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    # parciales inarmónicos de latón que se apagan a distinto ritmo
    for f in [530, 822, 1190, 1630, 2270, 3110, 4020, 5210, 6830]:
        x += np.sin(2 * np.pi * f * rng.uniform(0.98, 1.02) * t + rng.uniform(0, 6)) * np.exp(-t * rng.uniform(2.0, 5.0))
    noise = rng.standard_normal(n)
    hiss = reson(noise, 6500, 5000) * np.exp(-t * 3.0) * 1.4
    hit = reson(noise, 2500, 3000) * np.exp(-t * 40) * 2.0
    return (x * 0.25 + hiss + hit) * vel


def chillido():
    dur = 1.1
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = 520 + 380 * np.sin(np.pi * np.clip(t / 0.5, 0, 1)) + 200 * np.sin(2 * np.pi * 9 * t) * (t > 0.45)
    x = tone_voice(f, [(1100, 300, 1.0), (2600, 400, 0.6), (3800, 600, 0.3)], 0.5)
    env = np.clip(t / 0.02, 0, 1) * np.clip((dur - t) / 0.15, 0, 1) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 7 * t)))
    out = np.zeros(n + SR // 3)
    place(out, x * env, 0.0)
    # carraca de la cuerda por debajo
    tt = 0.0
    while tt < dur:
        place(out, v.clack(rng.uniform(1500, 1800), 0.25, 0.03), tt)
        tt += 0.055
    finish(out, "mono_chillido")


def platillazo():
    out = np.zeros(int(2.2 * SR))
    place(out, cymbal(1.9, 1.0), 0.0)
    place(out, cymbal(1.6, 0.6), 0.012)   # los dos platillos no chocan a la vez del todo
    finish(out, "mono_platillazo", -15.0)


def disco():
    dur = 0.9
    n = int(dur * SR)
    t = np.arange(n) / SR
    whirl = reson(rng.standard_normal(n), 1800, 900) * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t))
    ring = cymbal(dur, 0.25)[:n]
    env = np.clip(t / 0.05, 0, 1) * np.clip((dur - t) / 0.3, 0, 1)
    finish((whirl + ring) * env, "mono_disco", -18.0)


def graznido(f0=260.0, dur=0.42):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f0 * (1.15 - 0.3 * t / dur) * (1 + 0.04 * rng.standard_normal(n).cumsum() / np.sqrt(np.arange(1, n + 1)))
    x = tone_voice(f, [(900, 220, 1.0), (1500, 260, 0.8), (2900, 400, 0.4)], 0.9)
    x = np.tanh(x * 3.0)          # ronco y rasposo
    env = np.clip(t / 0.015, 0, 1) * np.exp(-t * 2.5) * np.clip((dur - t) / 0.05, 0, 1)
    return x * env


def pato_graznido():
    out = np.zeros(int(1.4 * SR))
    place(out, graznido(250, 0.4), 0.0)
    place(out, graznido(230, 0.5), 0.48)
    finish(out, "pato_graznido")


def squeak(f0):
    dur = 0.22
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f0 * (1 + 0.5 * np.sin(np.pi * t / dur))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.15 * reson(rng.standard_normal(n), f0 * 2, 600)
    return x * np.sin(np.pi * t / dur) ** 0.6


def pato_patitos():
    out = np.zeros(int(1.4 * SR))
    for k in range(7):
        place(out, squeak(rng.uniform(1100, 1700)) * rng.uniform(0.5, 0.9), 0.05 + k * 0.14 + rng.uniform(-0.03, 0.03))
    finish(out, "pato_patitos", -17.0)


def pato_aleteo():
    out = np.zeros(int(1.6 * SR))
    for k in range(4):
        n = int(0.16 * SR)
        t = np.arange(n) / SR
        flap = reson(rng.standard_normal(n), 700, 900) * np.exp(-t * 22) * 1.5
        place(out, flap, 0.05 + k * 0.17)
    place(out, graznido(280, 0.4), 0.2)
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    thud = (np.sin(2 * np.pi * np.cumsum(160 * np.exp(-t * 8) + 70) / SR) * np.exp(-t * 14)
            + reson(rng.standard_normal(n), 500, 600) * np.exp(-t * 30))
    place(out, thud * 1.2, 1.05)
    finish(out, "pato_aleteo")


def engr_cuerda():
    out = np.zeros(int(1.5 * SR))
    tt, gap = 0.0, 0.11
    while tt < 1.25:
        place(out, v.clack(rng.uniform(900, 1100), 0.6 + 0.3 * tt, 0.05), tt)
        tt += gap
        gap = max(gap * 0.9, 0.035)
    # muelle que se tensa
    n = int(1.25 * SR)
    t = np.arange(n) / SR
    place(out, np.sin(2 * np.pi * np.cumsum(300 + 500 * t) / SR) * 0.15 * t, 0.0)
    finish(out, "engr_cuerda", -17.0)


def engr_ruedas():
    dur = 1.2
    n = int(dur * SR)
    t = np.arange(n) / SR
    grind = reson(rng.standard_normal(n), 2400, 1800) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 18 * t)))
    out = np.zeros(n + SR // 4)
    place(out, grind * np.clip(t / 0.08, 0, 1) * np.clip((dur - t) / 0.3, 0, 1), 0.0)
    tt = 0.0
    while tt < dur - 0.1:
        place(out, v.clack(rng.uniform(600, 750), 0.4, 0.04), tt)
        tt += 1 / 18
    finish(out, "engr_ruedas", -18.0)


if __name__ == "__main__":
    chillido()
    platillazo()
    disco()
    pato_graznido()
    pato_patitos()
    pato_aleteo()
    engr_cuerda()
    engr_ruedas()
