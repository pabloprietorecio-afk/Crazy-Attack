"""Marchas del minijuego MARCHA AL COMPÁS (7 dic, Pablo: «distintas marchas militares que suenan
bien si se marcha correctamente»). Tres marchas originales, cada una en dos pistas que suenan a la
vez: la base (percusión, tuba y contratiempos) y la melodía (metales, piccolo y glockenspiel). En el
juego la melodía se apaga cuando se falla y vuelve al marchar bien.

También sale la partitura de cada marcha (json) con lo que hay que tocar y desde qué nivel:
  paso     izquierda o derecha, uno por tiempo
  par      izquierda y derecha a la vez (golpe de platos en la música)
  redoble  toques seguidos en semicorcheas sobre un mismo lado (redoble de caja en la música)
  saludo / vista   toque en el centro: el pelotón saluda o mira a la derecha (silbato)

  entreno_marcha_<a|b|c>_base.ogg, entreno_marcha_<a|b|c>_mel.ogg, entreno_marcha_<a|b|c>.json
  entreno_pifia.ogg   caída de metales cuando se pierde el paso
  entreno_redoble.ogg  golpe corto de caja al acertar una nota de redoble

Uso: python3 tools/gen_marchas_entreno.py   (numpy, scipy, pyfluidsynth, FluidR3_GM y ffmpeg con libvorbis)
"""
import json
import os
import sys

import fluidsynth
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import gen_audio_entreno as ga  # noqa: E402

SR = ga.SR
OUT = ga.OUT
COUNT_IN = 4
BEATS = 48


def midi(name):
    """«C5», «F#4», «Bb3» → nota MIDI."""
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
    return 12 * (octv + 1) + n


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


# Programa MIDI, panorama (0–127), volumen.
DRUMS = {9: (128, 48, 64, 112)}
ACCOMPANIMENT = {
    0: (0, 58, 60, 105),  # tuba
    1: (0, 57, 48, 98),   # trombón
    2: (0, 60, 84, 98),   # trompa
    3: (0, 47, 68, 96),   # timbales
    4: (0, 78, 64, 84),   # silbato de las órdenes
}
MELODY = {
    0: (0, 56, 49, 112),  # trompeta
    1: (0, 60, 80, 107),  # trompa
    2: (0, 9, 88, 98),    # glockenspiel
    3: (0, 72, 81, 93),   # piccolo
}


def note(events, at, length, channel, pitch, velocity):
    events.append((round(at * SR), channel, pitch, velocity))
    events.append((round((at + length) * SR), channel, pitch, 0))


def sample_score(synth, soundfont, instruments, events, frames):
    """Render estéreo con tiempos en muestras y el mismo origen para cada pista."""
    synth.system_reset()
    # Da tiempo a que decaiga la cola del render anterior antes de empezar en cero.
    synth.get_samples(SR)
    for channel, (bank, program, pan, volume) in instruments.items():
        if synth.program_select(channel, soundfont, bank, program) != 0:
            raise RuntimeError(f"No se encontró el instrumento {bank}/{program}")
        synth.cc(channel, 7, volume)
        synth.cc(channel, 10, pan)
        synth.cc(channel, 91, 24)
        synth.cc(channel, 93, 0)
    pcm = np.empty((frames, 2), dtype=np.int16)
    cursor = 0
    for frame, channel, pitch, velocity in sorted(events):
        if frame >= frames:
            break
        if frame > cursor:
            pcm[cursor:frame] = synth.get_samples(frame - cursor).reshape(-1, 2)
            cursor = frame
        if velocity:
            synth.noteon(channel, pitch, velocity)
        else:
            synth.noteoff(channel, pitch)
    pcm[cursor:] = synth.get_samples(frames - cursor).reshape(-1, 2)
    return pcm.astype(np.float64) / 32768.0


def render(key, march, chart_events, synth, soundfont):
    beat = 60.0 / march["bpm"]
    start = COUNT_IN * beat
    end = start + BEATS * beat
    frames = round((end + 3.0) * SR)
    percussion, backing, lead = [], [], []
    for k in range(COUNT_IN):
        note(percussion, k * beat, 0.08, 9, 37, 91 if k < 3 else 115)
    rolls = {int(e["b"]) for e in chart_events if e["kind"] == "redoble"}
    pairs = {int(e["b"]) for e in chart_events if e["kind"] == "par"}
    orders = {int(e["b"]) for e in chart_events if e["kind"] in ("saludo", "vista")}
    roots = [midi(name) for name in march["bars"]]
    for b in range(BEATS):
        at = start + b * beat
        root = roots[b // 4]
        strong = b % 4 == 0
        if b % 2 == 0:
            note(percussion, at, 0.18, 9, 36, 110 if strong else 91)
        if b in rolls:
            for k, velocity in enumerate((109, 65, 87, 67, 93, 70, 102, 79)):
                note(percussion, at + k * beat / 8, beat / 12, 9, 38, velocity)
        else:
            note(percussion, at, 0.12, 9, 38, (93, 114, 84, 108)[b % 4])
            note(percussion, at + beat * 0.50, 0.07, 9, 38, 51 if b % 2 == 0 else 69)
            if b % 4 == 3:
                note(percussion, at + beat * 0.75, 0.06, 9, 38, 82)
        if b in pairs:
            note(percussion, at, 0.37, 9, 49, 99)
            note(backing, at, 0.38, 3, root, 83)
        if b in orders:
            note(backing, at, beat * 0.36, 4, 88, 82)

        bass = root - 12 if root >= 48 else root
        note(backing, at, beat * 0.64, 0, bass if b % 2 == 0 else bass + 7, 96 if strong else 82)
        offbeat = at + beat * 0.5
        note(backing, offbeat, beat * 0.33, 1, bass + 12, 79)
        for interval in (4, 7):
            note(backing, offbeat, beat * 0.32, 2, bass + 24 + interval, 74)
        if b % 8 == 5:
            for step, interval in enumerate((7, 4, 2, 0)):
                note(lead, at + (0.25 + 0.5 * step) * beat, beat * 0.4, 3, bass + 36 + interval, 78 - step * 3)

    note(percussion, end, 0.35, 9, 36, 121)
    note(percussion, end, 0.22, 9, 38, 119)
    note(percussion, end, 0.62, 9, 49, 110)
    note(backing, end, 1.22, 3, roots[-1], 97)
    note(backing, end, 1.22, 0, roots[-1], 99)
    for interval in (0, 4, 7):
        note(backing, end, 0.90, 2, roots[-1] + 12 + interval, 83)

    position = 0.0
    for idx, (name, length) in enumerate(march["mel"]):
        if name is not None:
            pitch = midi(name)
            when = start + position * beat
            accent = 8 if position % 4 == 0 else 0
            note(lead, when, length * beat * 0.88, 0, pitch - (12 if key == "c" else 0), 89 + accent)
            note(lead, when + 0.012, length * beat * 0.91, 1, pitch - 12, 73 + accent // 2)
            if idx % 3 == 0 or length >= 2.0:
                note(lead, when, min(beat * 0.7, length * beat), 2, min(pitch + 12, 91), 77)
        position += length
    assert position in (BEATS, BEATS + 4)

    drum_track = sample_score(synth, soundfont, DRUMS, percussion, frames)
    backing_track = sample_score(synth, soundfont, ACCOMPANIMENT, backing, frames)
    melody_track = sample_score(synth, soundfont, MELODY, lead, frames)
    # La caja y el bombo conservan el primer plano aun cuando vuelve toda la banda.
    base = 1.17 * drum_track + 0.78 * backing_track
    melody_track *= 0.83
    fade = np.linspace(1.0, 0.0, SR // 4)[:, None]
    base[-len(fade):] *= fade
    melody_track[-len(fade):] *= fade
    # Pico común para los dos extremos del control de melodía.
    gain = 0.83 / max(np.max(np.abs(base + melody_track)), np.max(np.abs(base)), 1e-9)
    ga.write(f"entreno_marcha_{key}_base.ogg", base * gain, None)
    ga.write(f"entreno_marcha_{key}_mel.ogg", melody_track * gain, None)
    with open(os.path.join(OUT, f"entreno_marcha_{key}.json"), "w") as f:
        json.dump({"title": march["title"], "bpm": march["bpm"], "count_in": COUNT_IN,
                   "beats": BEATS, "notes": chart_events}, f)


def effects(synth, soundfont):
    notes = []
    note(notes, 0.0, 0.07, 9, 37, 95)
    note(notes, 0.010, 0.14, 9, 38, 97)
    rim = sample_score(synth, soundfont, DRUMS, notes, round(0.20 * SR))
    rim[-1200:] *= np.linspace(1.0, 0.0, 1200)[:, None]
    ga.write("entreno_redoble.ogg", rim, 0.64)

    notes = []
    for pitch, start in ((59, 0.0), (57, 0.075), (54, 0.14)):
        note(notes, start, 0.14, 1, pitch, 88)
    note(notes, 0.0, 0.17, 9, 37, 88)
    instruments = {1: (0, 57, 66, 94), 9: DRUMS[9]}
    stumble = sample_score(synth, soundfont, instruments, notes, SR // 2)
    stumble[-4000:] *= np.linspace(1.0, 0.0, 4000)[:, None]
    ga.write("entreno_pifia.ogg", stumble, 0.59)


if __name__ == "__main__":
    synth = fluidsynth.Synth(gain=0.36, samplerate=SR)
    soundfont = synth.sfload(os.environ.get("MARCHA_SOUNDFONT", "/usr/share/sounds/sf2/FluidR3_GM.sf2"))
    if soundfont < 0:
        raise SystemExit("Indica la ruta de FluidR3_GM.sf2 mediante MARCHA_SOUNDFONT.")
    synth.set_reverb(roomsize=0.34, damping=0.52, width=48.0, level=0.28)
    try:
        ev = chart()
        for key, march in MARCHAS.items():
            render(key, march, ev, synth, soundfont)
        effects(synth, soundfont)
    finally:
        synth.delete()
