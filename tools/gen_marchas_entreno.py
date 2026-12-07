"""Marchas del minijuego MARCHA AL COMPÁS (7 dic, Pablo: «distintas marchas militares que suenan
bien si se marcha correctamente»). Tres marchas originales, cada una en dos pistas que suenan a la
vez: la base (tambores, bajo y acordes de «um-pa») y la melodía (metales y glockenspiel). En el
juego la melodía se apaga cuando se falla y vuelve al marchar bien.

También sale la partitura de cada marcha (json) con lo que hay que tocar y desde qué nivel:
  paso     izquierda o derecha, uno por tiempo
  par      izquierda y derecha a la vez (golpe de platos en la música)
  redoble  toques seguidos en semicorcheas sobre un mismo lado (redoble de caja en la música)
  saludo / vista   toque en el centro: el pelotón saluda o mira a la derecha (silbato)

  entreno_marcha_<a|b|c>_base.ogg, entreno_marcha_<a|b|c>_mel.ogg, entreno_marcha_<a|b|c>.json
  entreno_pifia.ogg   trompetazo desafinado cuando se pierde el paso

Uso: python3 tools/gen_marchas_entreno.py   (numpy, scipy y ffmpeg con libvorbis)
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import gen_audio_entreno as ga  # noqa: E402

SR = ga.SR
OUT = ga.OUT
COUNT_IN = 4
BEATS = 48


def hz(name):
    """«C5», «F#4», «Bb3» -> Hz"""
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    n = names[name[0]]
    i = 1
    if name[1] == "#":
        n += 1
        i = 2
    elif name[1] == "b":
        n -= 1
        i = 2
    octv = int(name[i:])
    midi = 12 * (octv + 1) + n
    return 440.0 * 2 ** ((midi - 69) / 12.0)


def chord(root, minor=False):
    r = hz(root)
    return [r, r * 2 ** ((3 if minor else 4) / 12), r * 2 ** (7 / 12)]


MARCHAS = {
    "a": {
        "title": "Soldaditos de plástico", "bpm": 112.0,
        "mel": [("G4", 1), ("C5", 1), ("C5", .5), ("D5", .5), ("E5", 1), ("D5", 1), ("C5", 1), ("G4", 2),
                ("A4", 1), ("B4", 1), ("C5", 1), ("A4", 1), ("G4", 2), ("E4", 2),
                ("G4", 1), ("C5", 1), ("C5", .5), ("D5", .5), ("E5", 1), ("G5", 1), ("E5", 1), ("C5", 2),
                ("D5", 1), ("E5", 1), ("F5", 1), ("D5", 1), ("C5", 3), (None, 1),
                ("E5", 1), ("E5", .5), ("F5", .5), ("G5", 1), ("E5", 1), ("D5", 1), ("D5", .5), ("E5", .5), ("F5", 1), ("D5", 1),
                ("C5", 1), ("E5", 1), ("D5", 1), ("B4", 1), ("C5", 4)],
        "bars": ["C3", "G2", "F2", "C3", "C3", "C3", "G2", "C3", "C3", "G2", "G2", "C3"],
    },
    "b": {
        "title": "Paso de los valientes", "bpm": 96.0,
        "mel": [("C5", 1.5), ("A4", .5), ("F4", 1), ("A4", 1), ("C5", 2), ("F5", 2),
                ("E5", 1), ("D5", 1), ("C5", 1), ("Bb4", 1), ("A4", 2), ("G4", 2),
                ("C5", 1.5), ("A4", .5), ("F4", 1), ("A4", 1), ("C5", 2), ("F5", 2),
                ("G5", 1), ("F5", 1), ("E5", 1), ("G5", 1), ("F5", 3), (None, 1),
                ("D5", 1), ("D5", 1), ("Bb4", 1), ("D5", 1), ("C5", 1), ("C5", 1), ("A4", 1), ("C5", 1),
                ("Bb4", 1), ("A4", 1), ("G4", 1), ("E5", 1), ("F5", 4)],
        "bars": ["F2", "F2", "C3", "C3", "F2", "F2", "C3", "F2", "Bb2", "F2", "C3", "F2"],
    },
    "c": {
        "title": "Carga de caballería", "bpm": 132.0,
        "mel": [("D5", .5), ("D5", .5), ("G5", 1), ("B5", 1), ("G5", 1), ("D5", .5), ("D5", .5), ("G5", 1), ("B5", 2),
                ("A5", 1), ("F#5", 1), ("D5", 1), ("F#5", 1), ("A5", 2), ("D5", 2),
                ("D5", .5), ("D5", .5), ("G5", 1), ("B5", 1), ("G5", 1), ("D6", 1), ("B5", 1), ("G5", 2),
                ("A5", 1), ("B5", 1), ("C6", 1), ("A5", 1), ("G5", 3), (None, 1),
                ("E5", 1), ("G5", 1), ("C6", 1), ("B5", 1), ("A5", 1), ("F#5", 1), ("D5", 1), ("A5", 1),
                ("B5", .5), ("A5", .5), ("G5", 1), ("F#5", 1), ("A5", 1), ("G5", 4)],
        "bars": ["G2", "G2", "D3", "D3", "G2", "G2", "D3", "G2", "C3", "D3", "D3", "G2"],
    },
}


def chart():
    """Partitura común a las tres marchas (en tiempos desde el primer tiempo de la marcha).
    lvl = nivel del minijuego desde el que aparece cada toque."""
    ev = []
    special = {}
    # a la par: final de cada frase y golpe final
    for b, lv in ((12, 0), (28, 2), (44, 1), (48, 0)):
        special[b] = ("par", lv)
    # centro: vista a la derecha y saludo
    for b, k, lv in ((8, "vista", 1), (24, "saludo", 0), (40, "saludo", 3), (32, "vista", 7)):
        special[b] = (k, lv)
    # redobles: toques seguidos en semicorcheas
    rolls = {6: (2, 2), 22: (0, 2), 38: (2, 5), 46: (0, 7)}
    for b in range(BEATS + 1):
        lane = 0 if b % 2 == 0 else 2
        if b in rolls:
            rl, lv = rolls[b]
            for k in range(4):
                ev.append({"b": b + k * 0.25, "lane": rl, "lvl": lv, "kind": "redoble"})
            # sin redoble (niveles bajos) queda el paso de siempre
            ev.append({"b": b, "lane": lane, "lvl": 0, "max": lv - 1, "kind": "paso"})
            continue
        if b in special:
            k, lv = special[b]
            if k == "par":
                ev.append({"b": b, "lane": 0, "lvl": lv, "kind": "par"})
                ev.append({"b": b, "lane": 2, "lvl": lv, "kind": "par"})
            else:
                ev.append({"b": b, "lane": 1, "lvl": lv, "kind": k})
            if lv > 0 and b < BEATS:
                ev.append({"b": b, "lane": lane, "lvl": 0, "max": lv - 1, "kind": "paso"})
            continue
        if b == BEATS:
            continue
        # descanso en el último tiempo de cada frase de 8 en los niveles 0-2
        if b % 8 == 7:
            ev.append({"b": b, "lane": lane, "lvl": 3, "kind": "paso"})
        else:
            ev.append({"b": b, "lane": lane, "lvl": 0, "kind": "paso"})
    # corcheas a contratiempo desde el nivel 4
    for b, lv in ((2.5, 4), (18.5, 4), (34.5, 5), (14.5, 6), (42.5, 6)):
        lane = 2 if int(b) % 2 == 0 else 0
        ev.append({"b": b, "lane": lane, "lvl": lv, "kind": "paso"})
    ev.sort(key=lambda e: (e["b"], e["lane"]))
    return ev


def tuba(f, d):
    n = int(d * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * 2 * f * t) + 0.25 * np.sin(2 * np.pi * 3 * f * t)
    a = np.clip(t / 0.02, 0, 1) * np.exp(-t * 3.0) * np.clip((d - t) / 0.04, 0, 1)
    return x * a


def horn_chord(freqs, d):
    x = sum(ga.brass(f, d) for f in freqs)
    return x / len(freqs)


def whistle(d=0.25):
    n = int(d * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * np.cumsum(np.full(n, 3100.0)) / SR)
    return x * np.clip(t / 0.01, 0, 1) * np.clip((d - t) / 0.05, 0, 1) * 0.5


def render(key, m, ev):
    beat = 60.0 / m["bpm"]
    total = (COUNT_IN + BEATS) * beat + 3.0
    base = np.zeros(int(total * SR))
    mel = np.zeros(int(total * SR))
    t0 = COUNT_IN * beat
    for k in range(COUNT_IN):
        ga.add(base, ga.sticks(), k * beat, 0.8 if k < 3 else 1.0)
    roll_beats = sorted({int(e["b"]) for e in ev if e["kind"] == "redoble"})
    par_beats = {int(e["b"]) for e in ev if e["kind"] == "par"}
    centro = {int(e["b"]) for e in ev if e["kind"] in ("saludo", "vista")}
    for b in range(BEATS):
        at = t0 + b * beat
        bar = b // 4
        root = m["bars"][bar]
        if b % 2 == 0:
            ga.add(base, ga.kick(), at, 0.9)
        else:
            ga.add(base, ga.snare(1.0), at, 0.5)
        if b in roll_beats:
            for k in range(8):
                ga.add(base, ga.snare(0.4 + 0.08 * k, 0.04), at + k * beat / 8, 0.42)
        else:
            ga.add(base, ga.snare(0.35, 0.05), at + beat * 0.5, 0.22)
        if b in par_beats:
            ga.add(base, ga.cymbal(1.2), at, 0.5)
            ga.add(base, ga.kick(), at, 0.6)
        if b in centro:
            ga.add(base, whistle(), at, 0.35)
        # um-pa: bajo en el tiempo, acorde a contratiempo
        r = hz(root)
        ga.add(base, tuba(r if b % 2 == 0 else r * 1.5, beat * 0.7), at, 0.5)
        ga.add(base, horn_chord(chord(root.replace("2", "4").replace("3", "4")), beat * 0.35), at + beat * 0.5, 0.16)
    end = t0 + BEATS * beat
    ga.add(base, ga.kick(), end, 1.0)
    ga.add(base, ga.cymbal(2.2), end, 0.7)
    ga.add(base, tuba(hz(m["bars"][-1]), 1.6), end, 0.6)
    # melodía: metales a dos octavas con glockenspiel
    tb = 0.0
    for nm, ln in m["mel"]:
        if nm is not None:
            f = hz(nm)
            d = ln * beat * 0.92
            ga.add(mel, ga.brass(f, d), t0 + tb * beat, 0.42)
            ga.add(mel, ga.brass(f / 2, d), t0 + tb * beat, 0.16)
            ga.add(mel, ga.bell(f * 2, 0.6), t0 + tb * beat, 0.1)
        tb += ln
    assert abs(tb - BEATS - 4) < 0.01 or abs(tb - BEATS) < 0.01, (key, tb)
    # mezcla: la base algo más baja para que la melodía mande
    peak = max(np.max(np.abs(base + mel)), 1e-9)
    ga.write("entreno_marcha_%s_base.ogg" % key, base / peak * 0.82, None)
    ga.write("entreno_marcha_%s_mel.ogg" % key, mel / peak * 0.82, None)
    with open(os.path.join(OUT, "entreno_marcha_%s.json" % key), "w") as f:
        json.dump({"title": m["title"], "bpm": m["bpm"], "count_in": COUNT_IN, "beats": BEATS, "notes": ev}, f)


def pifia():
    n = int(0.55 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for f0 in (233.0, 247.0, 262.0):   # tres metales desafinados que se caen
        f = f0 * (1 - 0.25 * t / t[-1])
        ph = np.cumsum(f) / SR
        x += 2 * (ph % 1.0) - 1
    a = np.clip(t / 0.02, 0, 1) * np.clip((0.55 - t) / 0.15, 0, 1)
    return ga.lp(x, 1400) * a


if __name__ == "__main__":
    ev = chart()
    for key, m in MARCHAS.items():
        render(key, m, ev)
    ga.write("entreno_pifia.ogg", pifia(), 0.7)
