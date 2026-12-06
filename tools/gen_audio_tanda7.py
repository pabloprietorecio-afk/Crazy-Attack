"""Sonidos de llegada de los enemigos del castillo, el barco pirata, el volcán y el Polo Norte (6 dic).
Todo sintetizado con las piezas de gen_audio.py (sin grabaciones): un motivo de su mundo y la voz
de la tanda.
    python3 tools/gen_audio_tanda7.py   -> assets/audio/{esqueletos,fantasmas,piratas,loros,crias,duendes}.ogg
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import gen_audio as A  # noqa: E402

SR = A.SR
rng = np.random.default_rng(1707)


def new(d=2.6):
    return np.zeros((int(d * SR) + SR, 2))


def out(name, mix, verb=(1.1, 5000, 0.2)):
    A.write_ogg(name + ".ogg", A.master(A.reverb(mix, *verb), drive=1.2))


def bell(f, dur=0.6, amp=0.2):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = sum(a * np.sin(2 * np.pi * f * m * t) for m, a in ((1, 1.0), (2.76, 0.5), (5.4, 0.25), (8.9, 0.12)))
    return amp * x * np.exp(-t * 7) * np.minimum(1, t / 0.002)


def render():
    # esqueletos: huesos que castañetean (clacs secos en ráfagas) y gemido hueco
    m = new()
    for burst in range(5):
        t0 = 0.05 + burst * 0.33
        for k in range(rng.integers(5, 9)):
            place_t = t0 + k * rng.uniform(0.025, 0.045)
            A.place(m, A.stereo(A.wood_clack(rng.uniform(1400, 2600), 0.55), rng.uniform(-0.8, 0.8)), place_t)
    mo = A._moan(["o", "u"], 6, (85, 130), gain=0.55)
    A.place(m, A.bandpass(mo.T, 250, 2200).T * 1.5, 0.45)
    out("esqueletos", m)

    # fantasmas: «uuuuh» que sube y baja con vibrato lento, viento y cadenas
    m = new(3.0)
    segs = [("u", 0.5, 0.8, 1.35, 1.0), ("u", 0.6, 1.35, 0.95, 1.0), ("o", 0.6, 0.95, 0.7, 1.0)]
    cr = A.crowd(segs, 5, (180, 260), spread=0.3, dur_jit=0.05)
    A.place(m, A.lowpass(cr.T, 1800).T * 0.6, 0.2)
    A.place(m, A.stereo(A._noise(2.6, 300, 1400, 0.12, 0.6, 0.8), 0.0), 0.0)
    for k in range(9):
        A.place(m, A.stereo(bell(rng.uniform(2600, 3600), 0.18, 0.06), 0.5), 1.3 + k * 0.06)
    out("fantasmas", m, (2.2, 3500, 0.4))

    # piratas: madera que cruje, campana del barco y «¡aaarr!» de la tripulación
    m = new()
    for k in range(3):
        n = int(0.5 * SR)
        t = np.arange(n) / SR
        f = 140 + 60 * np.sin(np.pi * t / 0.5)
        cr_ = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * (rng.standard_normal(n) * 0.5 + 0.5)
        A.place(m, A.stereo(A.bandpass(cr_, 400, 2500) * 0.18 * np.sin(np.pi * t / 0.5), -0.4 + 0.4 * k), k * 0.45)
    for k in range(2):
        A.place(m, A.stereo(bell(880, 1.0, 0.22), 0.3), 0.0 + k * 0.3)
    arr = [("a", 0.1, 1.0, 1.1, 1.0), ("a", 0.25, 1.1, 1.0, 1.0), ("r", 0.35, 1.0, 0.8, 0.9)]
    A.place(m, A.crowd(arr, 7, (95, 150), spread=0.15) * 0.75, 0.6)
    out("piratas", m)

    # loros: graznidos agudos que se pisan y aleteo
    m = new()
    for k in range(7):
        sq = A.voice([("a", 0.08, 1.0, 1.5, 1.0), ("a", 0.12, 1.5, 1.0, 1.0)], rng.uniform(700, 1100), 1.35)
        sq = A.highpass(sq, 600)
        A.place(m, A.stereo(sq / (np.abs(sq).max() + 1e-9) * 0.3, rng.uniform(-0.8, 0.8)), rng.uniform(0, 1.4))
    for k in range(18):
        A.place(m, A.stereo(A._noise(0.05, 400, 3000, 0.25, 0.005, 0.04), rng.uniform(-0.6, 0.6)), 0.1 + k * 0.07)
    out("loros", m)

    # crías de dinosaurio: cáscaras que crujen y rugiditos agudos
    m = new()
    for k in range(12):
        A.place(m, A.stereo(A._noise(0.03, 2000, 9000, 0.35, 0.001, 0.025), rng.uniform(-0.7, 0.7)), rng.uniform(0, 0.6))
    rr = [("r", 0.05, 1.0, 1.0, 0.6), ("a", 0.35, 1.25, 0.75, 1.0)]
    for k in range(4):
        x = A.crowd(rr, 3, (240, 340), spread=0.05)
        x = A.bandpass(x.T, 200, 4000).T
        n = x.shape[0]
        grit = 1.0 + 0.5 * np.sign(np.sin(2 * np.pi * 38 * np.arange(n) / SR))
        A.place(m, x * grit[:, None] * 0.45, 0.4 + k * 0.38)
    out("crias", m)

    # duendes: cascabeles de trineo y risitas traviesas
    m = new()
    for k in range(26):
        A.place(m, A.stereo(bell(rng.uniform(3800, 5200), 0.25, 0.08), rng.uniform(-0.6, 0.6)), k * 0.06 + rng.uniform(0, 0.02))
    hi = []
    for _ in range(5):
        hi += [("h", 0.04, 1.0, 1.0, 0.0), ("e", 0.08, 1.15, 1.0, 1.0)]
    A.place(m, A.crowd(hi, 5, (380, 520), spread=0.25) * 0.5, 0.5)
    out("duendes", m)


if __name__ == "__main__":
    render()
