#!/usr/bin/env python3
"""Música y voces de Crazy Attack, sintetizadas por código (sin muestras de terceros).

Genera en assets/audio/:
  marcha.ogg   bucle de carrera: tambores de guerra, bajo, metales y cuerdas en re menor
  jefe.ogg     bucle de la pelea con el jefe: más rápido y pesado
  tension.ogg  dron oscuro que sube cuando los peluches están cerca (sin ritmo)
  fanfarria.ogg / derrota.ogg  remates de victoria y derrota
  impacto.ogg  golpe de tambor y metales graves (aparece el jefe)
  voz_hurra.ogg, voz_yeah.ogg, voz_grito.ogg, voz_huh.ogg, voz_dolor.ogg, voz_victoria.ogg
               grupo de soldados gritando (síntesis de formantes, varias voces a la vez)
  voz_oh.ogg   ¡ooooh! decepcionado del pelotón (algo sale mal)
  muneca.ogg   caja de música desafinada que se para y una voz de muñeca: «ma-má»
  horda.ogg    gemidos y gruñidos de muchos peluches a la vez
  conejos.ogg  chillidos y bufidos de una manada de conejos rabiosos
  cascanueces.ogg  redoble, castañeteo de dientes de madera y grito de terror (python3
               tools/gen_audio.py cascanueces)
  derrumbe.ogg crujido, golpe grave y cascotes: la pista se rompe bajo un gigante (python3
               tools/gen_audio.py derrumbe)
  grunido1-3.ogg, osos.ogg, rugido.ogg, rugido_corto.ogg, grito_muneca.ogg  gruñidos, rugidos
               y grito de la muñeca (python3 tools/gen_audio.py osos); ronda 13: más naturales,
               sin graves por debajo de 120 Hz y a una sonoridad fija, sin saturar.
               Ronda 13 (tarde): en el juego van los de ElevenLabs que trajo Pablo
               (tools/audio/elevenlabs.py); los de aquí van a assets/audio/antes/ (interruptor
               «sonidos anteriores» de la pausa) y la ejecución completa ya no los rehace

Solo los nuevos: python3 tools/gen_audio.py nuevos

Uso: python3 tools/gen_audio.py   (necesita numpy, scipy y ffmpeg con libvorbis)
"""
import os
import subprocess
import tempfile
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


# ------------------------------------------------------------------ utilidades

def note(name):
    """'D3' -> Hz (la4 = 440)."""
    names = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6,
             "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
    n, o = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[n] + 12 * (o + 1) - 69) / 12)


def lowpass(x, f, order=2):
    sos = butter(order, min(f, SR * 0.45), "low", fs=SR, output="sos")
    return sosfilt(sos, x)


def highpass(x, f, order=2):
    sos = butter(order, f, "high", fs=SR, output="sos")
    return sosfilt(sos, x)


def bandpass(x, lo, hi, order=2):
    sos = butter(order, [lo, min(hi, SR * 0.45)], "band", fs=SR, output="sos")
    return sosfilt(sos, x)


def env_adsr(n, a, d, s, r, hold=None):
    """Envolvente en muestras: ataque, caída, sostenido (nivel) y relajación (segundos)."""
    a, d, r = int(a * SR), int(d * SR), int(r * SR)
    hold = n - a - d - r if hold is None else int(hold * SR)
    hold = max(hold, 0)
    e = np.concatenate([np.linspace(0, 1, max(a, 1)), np.linspace(1, s, max(d, 1)),
                        np.full(hold, s), np.linspace(s, 0, max(r, 1))])
    return np.pad(e, (0, max(n - len(e), 0)))[:n]


def saw(freq, n, detune_cents=0.0, phase=None):
    f = freq * 2 ** (detune_cents / 1200)
    ph = (np.arange(n) * f / SR + (rng.random() if phase is None else phase)) % 1.0
    return 2.0 * ph - 1.0


def stereo(x, pan=0.0):
    l = np.cos((pan + 1) * np.pi / 4)
    r = np.sin((pan + 1) * np.pi / 4)
    return np.stack([x * l, x * r], axis=1)


def place(buf, sig, t):
    i = int(t * SR)
    if i >= len(buf):
        return
    j = min(len(buf), i + len(sig))
    buf[i:j] += sig[: j - i]


def reverb(x, secs=1.8, damp=4000.0, mix=0.25):
    """Sala sencilla: convolución con ruido que decae (distinto en cada canal)."""
    n = int(secs * SR)
    t = np.arange(n) / SR
    out = np.zeros((len(x) + n, 2))
    for c in range(2):
        ir = rng.standard_normal(n) * np.exp(-t * 6.9 / secs)
        ir = lowpass(ir, damp)
        ir[: int(0.012 * SR)] = 0.0
        ir /= np.sqrt(np.sum(ir ** 2))
        size = 1 << int(np.ceil(np.log2(len(x) + n)))
        y = np.fft.irfft(np.fft.rfft(x[:, c], size) * np.fft.rfft(ir, size), size)[: len(x) + n]
        out[:, c] = y * mix
    out[: len(x)] += x
    return out


def loop_wrap(x, length):
    """Bucle sin costura: la cola que sobra tras el final se suma al principio."""
    y = x[:length].copy()
    tail = x[length:]
    while len(tail):
        k = min(len(tail), length)
        y[:k] += tail[:k]
        tail = tail[k:]
    return y


def master(x, peak=0.89, drive=1.4):
    x = np.tanh(x * drive) / np.tanh(drive)
    m = np.max(np.abs(x)) + 1e-9
    return x * (peak / m)


def write_ogg(name, x, quality=5):
    os.makedirs(OUT, exist_ok=True)
    if x.ndim == 1:
        x = np.stack([x, x], axis=1)
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    dst = os.path.join(OUT, name)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis",
                    "-q:a", str(quality), dst], check=True)
    os.remove(path)
    print("escrito", dst, "%.1f s" % (len(x) / SR))


# ------------------------------------------------------------------ instrumentos

def war_drum(dur=0.9, f0=62.0, vel=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f0 * (1.0 + 1.6 * np.exp(-t * 28))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 4.5)
    skin = lowpass(rng.standard_normal(n), 900) * np.exp(-t * 25) * 0.6
    sub = np.sin(2 * np.pi * f0 * 0.5 * t) * np.exp(-t * 3.0) * 0.5
    return (body + skin + sub) * vel


def snare(dur=0.25, vel=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    tone = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 30) * 0.6
    wires = bandpass(rng.standard_normal(n), 1500, 9000) * np.exp(-t * 16)
    return (tone + wires) * vel


def tom(f0, vel=1.0, dur=0.5):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f0 * (1 + 0.5 * np.exp(-t * 20))
    return (np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7)
            + lowpass(rng.standard_normal(n), 2000) * np.exp(-t * 40) * 0.3) * vel


def shaker(vel=0.3, dur=0.06):
    n = int(dur * SR)
    t = np.arange(n) / SR
    return highpass(rng.standard_normal(n), 6000) * np.exp(-t * 60) * vel


def cymbal(vel=0.5, dur=2.5):
    n = int(dur * SR)
    t = np.arange(n) / SR
    return highpass(rng.standard_normal(n), 4500) * np.exp(-t * 1.6) * vel


def bass_note(freq, dur, vel=1.0):
    n = int(dur * SR)
    x = saw(freq, n) * 0.6 + saw(freq * 0.5, n) * 0.5
    t = np.arange(n) / SR
    x = lowpass(x * env_adsr(n, 0.004, 0.08, 0.7, 0.04), 380 + 900 * np.exp(-t[0] * 0), 2)
    return x * vel


def brass(freqs, dur, vel=1.0, bright=2600.0, attack=0.03):
    """Metales: sierras desafinadas con un filtro que se abre al atacar."""
    n = int(dur * SR)
    x = np.zeros(n)
    for f in freqs:
        for dc in (-8, 0, 7):
            x += saw(f, n, dc)
    x /= max(len(freqs) * 3, 1)
    e = env_adsr(n, attack, 0.15, 0.75, min(0.12, dur * 0.3))
    # filtro por bloques que sigue a la envolvente
    out = np.zeros(n)
    blk = 512
    zi = None
    for i in range(0, n, blk):
        fc = 500 + bright * e[min(i, n - 1)]
        b, a = butter(2, min(fc, SR * 0.45), "low", fs=SR)
        if zi is None:
            zi = np.zeros(max(len(a), len(b)) - 1)
        out[i:i + blk], zi = lfilter(b, a, x[i:i + blk], zi=zi)
    return out * e * vel


def strings(freq, dur, vel=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 3, 0, 1)
    ph = np.cumsum(freq * vib / SR)
    x = sum((2 * ((ph * 2 ** (dc / 1200) + rng.random()) % 1) - 1) for dc in (-6, 0, 5))
    x = lowpass(x / 3, 3500)
    return x * env_adsr(n, 0.06, 0.1, 0.85, min(0.15, dur * 0.4)) * vel


# ------------------------------------------------------------------ música

def render_march():
    bpm = 132.0
    beat = 60.0 / bpm
    bars = 8
    length = int(bars * 4 * beat * SR)
    drums = np.zeros(length + 3 * SR)
    bass = np.zeros_like(drums)
    br = np.zeros_like(drums)
    st = np.zeros_like(drums)
    # progresión heroica en re menor: i  i  VI  VI  VII  VII  i(v)  i
    chords = [["D3", "A3", "D4"], ["D3", "A3", "D4"], ["Bb2", "F3", "Bb3"], ["Bb2", "F3", "Bb3"],
              ["C3", "G3", "C4"], ["C3", "G3", "C4"], ["A2", "E3", "A3"], ["D3", "A3", "D4"]]
    roots = ["D2", "D2", "Bb1", "Bb1", "C2", "C2", "A1", "D2"]
    melody = [("D5", 1.5), ("F5", .5), ("A5", 2.0),
              ("G5", 1.0), ("F5", .5), ("E5", .5), ("D5", 2.0),
              ("D5", 1.5), ("F5", .5), ("Bb5", 2.0),
              ("A5", 1.0), ("G5", .5), ("F5", .5), ("G5", 2.0),
              ("E5", 1.5), ("G5", .5), ("C6", 2.0),
              ("Bb5", 1.0), ("A5", .5), ("G5", .5), ("A5", 2.0),
              ("F5", 1.0), ("E5", 1.0), ("D5", 1.0), ("C#5", 1.0),
              ("D5", 3.0), ("A4", 1.0)]
    for bar in range(bars):
        t0 = bar * 4 * beat
        # tambores de guerra: 1 y 3 fuertes, contratiempos suaves
        place(drums, war_drum(vel=1.0), t0)
        place(drums, war_drum(vel=0.55, f0=70), t0 + 1.5 * beat)
        place(drums, war_drum(vel=0.9), t0 + 2 * beat)
        place(drums, war_drum(vel=0.5, f0=70), t0 + 3.5 * beat)
        # caja de marcha
        for b in (1, 3):
            place(drums, snare(vel=0.7), t0 + b * beat)
        place(drums, snare(vel=0.25), t0 + 1.75 * beat)
        place(drums, snare(vel=0.3), t0 + 3.75 * beat)
        if bar % 2 == 1:
            for k in range(4):
                place(drums, snare(vel=0.25 + 0.12 * k), t0 + (3 + k * 0.25) * beat)
        for k in range(8):
            place(drums, shaker(0.18 if k % 2 else 0.3), t0 + k * 0.5 * beat)
        if bar == bars - 1:
            for k, f in enumerate([200, 170, 140, 110]):
                place(drums, tom(f, 0.8), t0 + (2 + k * 0.5) * beat)
        if bar == 0:
            place(drums, cymbal(0.35), t0)
        # bajo: corcheas con octava
        r = note(roots[bar])
        for k in range(8):
            f = r * (2 if k % 4 == 2 else 1)
            place(bass, bass_note(f, beat * 0.45, 0.9 if k % 2 == 0 else 0.6), t0 + k * 0.5 * beat)
        # metales: golpes en 1, "2 y" y 4
        fr = [note(n) for n in chords[bar]]
        place(br, brass(fr, beat * 1.2, 0.9), t0)
        place(br, brass(fr, beat * 0.45, 0.6, attack=0.01), t0 + 1.5 * beat)
        place(br, brass(fr, beat * 0.9, 0.75), t0 + 3 * beat)
    t = 0.0
    for nm, d in melody:
        place(st, strings(note(nm), d * beat * 0.98, 0.55) + strings(note(nm) * 0.5, d * beat * 0.98, 0.3), t)
        t += d * beat
    mix = (stereo(drums, 0.0) * 0.9 + stereo(bass, 0.0) * 0.55 + stereo(br, -0.25) * 0.5
           + stereo(br, 0.25) * 0.5 + stereo(st, 0.15) * 0.42)
    mix = reverb(mix, 1.6, 4500, 0.22)
    return master(loop_wrap(mix, length))


def render_boss():
    bpm = 150.0
    beat = 60.0 / bpm
    bars = 8
    length = int(bars * 4 * beat * SR)
    drums = np.zeros(length + 3 * SR)
    bass = np.zeros_like(drums)
    br = np.zeros_like(drums)
    roots = ["D2", "D2", "Eb2", "D2", "D2", "D2", "Bb1", "A1"]
    for bar in range(bars):
        t0 = bar * 4 * beat
        for k in range(8):
            v = 1.0 if k % 4 == 0 else 0.6
            place(drums, war_drum(vel=v, f0=58 if k % 2 == 0 else 66), t0 + k * 0.5 * beat)
        for b in (1, 3):
            place(drums, snare(vel=0.85), t0 + b * beat)
        for k in range(16):
            place(drums, shaker(0.22 if k % 4 else 0.35), t0 + k * 0.25 * beat)
        if bar % 4 == 0:
            place(drums, cymbal(0.5), t0)
        if bar % 2 == 1:
            for k, f in enumerate([220, 190, 160, 130, 110, 95]):
                place(drums, tom(f, 0.7), t0 + (2.5 + k * 0.25) * beat)
        r = note(roots[bar])
        for k in range(16):
            f = r * (2 if k % 8 in (3, 6) else 1)
            place(bass, bass_note(f, beat * 0.22, 0.9), t0 + k * 0.25 * beat)
        # metales graves en cromatismo (re - mi bemol): amenaza
        fr = [r * 2, r * 3, r * 4]
        place(br, brass(fr, beat * 1.4, 1.0, bright=3200), t0)
        place(br, brass([f * 2 ** (1 / 12) for f in fr], beat * 0.9, 0.8, bright=3200), t0 + 2 * beat)
        place(br, brass(fr, beat * 0.4, 0.7, attack=0.01), t0 + 3.5 * beat)
    mix = stereo(drums, 0.0) * 1.0 + stereo(bass, 0.0) * 0.6 + stereo(br, -0.2) * 0.55 + stereo(br, 0.2) * 0.55
    mix = reverb(mix, 1.4, 4000, 0.2)
    return master(loop_wrap(mix, length), drive=1.8)


def render_tension():
    dur = 8.0
    n = int(dur * SR)
    t = np.arange(n + 3 * SR) / SR
    x = np.zeros(n + 3 * SR)
    # cuerdas graves en trémolo con un semitono que roza (re / mi bemol)
    for f, a in ((note("D2"), 0.5), (note("Eb2"), 0.3), (note("A2"), 0.25), (note("D3"), 0.2)):
        trem = 0.6 + 0.4 * np.sin(2 * np.pi * 7.0 * t + rng.random() * 6)
        x += lowpass(saw(f, len(t)) * trem, 900) * a
    breath = bandpass(rng.standard_normal(len(t)), 300, 2500) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.25 * t)) * 0.12
    x = x + breath
    mix = reverb(stereo(x, 0.0), 2.5, 2500, 0.35)
    return master(loop_wrap(mix, n), drive=1.2)


def render_stinger(win=True):
    beat = 60.0 / 120.0
    n = int(3.5 * SR)
    x = np.zeros(n + 3 * SR)
    d = np.zeros_like(x)
    if win:
        seq = [(["D4", "F#4", "A4"], 0.0, 0.4), (["D4", "F#4", "A4"], 0.5, 0.25), (["E4", "G4", "B4"], 0.75, 0.25),
               (["F#4", "A4", "D5"], 1.0, 2.2)]
        place(d, war_drum(vel=1.0), 0)
        place(d, war_drum(vel=1.0), 1.0 * beat)
        place(d, cymbal(0.6, 3.0), 1.0 * beat)
    else:
        seq = [(["D4", "F4", "A4"], 0.0, 0.6), (["C#4", "E4", "A4"], 0.75, 0.6), (["C4", "Eb4", "G4"], 1.5, 0.6),
               (["A3", "D4", "F4"], 2.25, 2.0)]
        for k in range(4):
            place(d, war_drum(vel=0.8 - k * 0.12, f0=55), k * 0.75 * beat)
    for chord, at, du in seq:
        place(x, brass([note(c) for c in chord] + [note(chord[0]) * 0.5], du * beat * 2, 0.9, bright=3000), at * beat)
    mix = stereo(x, -0.1) * 0.7 + stereo(x, 0.1) * 0.7 + stereo(d, 0.0) * 0.9
    mix = reverb(mix, 2.0, 4500, 0.3)[: n + 2 * SR]
    return master(mix)


def render_impact():
    n = int(3.0 * SR)
    x = np.zeros(n)
    place(x, war_drum(1.8, 45, 1.4), 0)
    place(x, war_drum(1.2, 70, 0.7), 0.02)
    b = brass([note("D2"), note("Eb3"), note("A2"), note("D3")], 2.2, 1.0, bright=2200, attack=0.02)
    place(x, b, 0.0)
    place(x, cymbal(0.5, 2.5), 0)
    mix = reverb(stereo(x, 0.0), 2.2, 3500, 0.3)
    return master(mix, drive=1.6)


# ------------------------------------------------------------------ voces (síntesis de formantes)

VOWELS = {  # F1..F4 (Hz) de un hombre gritando (F1 alto, típico del grito)
    "a": (850, 1300, 2600, 3500),
    "e": (620, 1800, 2650, 3500),
    "o": (620, 1000, 2600, 3400),
    "u": (420, 900, 2400, 3300),
    "h": (850, 1300, 2600, 3500),
    "r": (650, 1350, 1900, 3200),
    "m": (280, 1250, 2300, 3300),   # murmullo nasal
    "i": (330, 2300, 3000, 3700),
}
BW = (110, 130, 180, 260)


def voice(segments, f0, fscale=1.0, breath=0.08):
    """segments: lista de (fonema, duración, f0 relativo al inicio, f0 relativo al final, voz 0..1).
    Fuente glotal con armónicos que caen, filtrada por formantes que se mueven."""
    total = sum(s[1] for s in segments)
    n = int(total * SR)
    f0c = np.zeros(n)
    voiced = np.zeros(n)
    targets = np.zeros((n, 4))
    i = 0
    for ph, d, a, b, v in segments:
        k = int(d * SR)
        if i + k > n:
            k = n - i
        f0c[i:i + k] = f0 * np.linspace(a, b, k)
        voiced[i:i + k] = v
        targets[i:i + k] = VOWELS[ph]
        i += k
    # transiciones suaves entre fonemas (coarticulación)
    win = int(0.035 * SR)
    ker = np.ones(win) / win
    for c in range(4):
        targets[:, c] = np.convolve(np.pad(targets[:, c], (win, win), mode="edge"), ker, "same")[win:-win]
    voiced = np.convolve(np.pad(voiced, (win, win), mode="edge"), ker, "same")[win:-win]
    # temblor y aspereza de grito
    jit = 1 + 0.012 * lowpass(rng.standard_normal(n), 12) * 8 + 0.01 * np.sin(2 * np.pi * 6 * np.arange(n) / SR)
    ph = np.cumsum(f0c * jit / SR)
    src = np.zeros(n)
    kmax = int(SR * 0.45 / max(f0c.max(), 50))
    for k in range(1, kmax):
        src += np.sin(2 * np.pi * k * ph) / k ** 0.95
    src += 0.25 * np.sign(np.sin(2 * np.pi * ph)) * 0.3  # rugosidad
    noise = bandpass(rng.standard_normal(n), 400, 7000)
    exc = src * voiced * 0.3 + noise * (breath + (1 - voiced) * 0.6)
    # banco de resonadores en cascada, por bloques
    out = exc
    blk = 256
    for c in range(4):
        y = np.zeros(n)
        zi = np.zeros(2)
        for s in range(0, n, blk):
            F = targets[min(s, n - 1), c] * fscale
            r = np.exp(-np.pi * BW[c] / SR)
            th = 2 * np.pi * F / SR
            a = [1.0, -2 * r * np.cos(th), r * r]
            g = 1 - 2 * r * np.cos(th) + r * r
            y[s:s + blk], zi = lfilter([g], a, out[s:s + blk], zi=zi)
        out = y
    out = np.diff(out, prepend=0.0)  # radiación de los labios
    e = env_adsr(n, 0.02, 0.05, 1.0, 0.12)
    return out * e


def crowd(segments, voices=8, f0_range=(140, 230), spread=0.09, dur_jit=0.12, gain=1.0):
    total = sum(s[1] for s in segments) * (1 + dur_jit) + spread + 0.1
    n = int(total * SR)
    mix = np.zeros((n + 2 * SR, 2))
    for v in range(voices):
        sc = 1 + rng.uniform(-dur_jit, dur_jit)
        segs = [(p, d * sc, a, b, vo) for p, d, a, b, vo in segments]
        x = voice(segs, rng.uniform(*f0_range), rng.uniform(0.92, 1.08), breath=rng.uniform(0.05, 0.14))
        x /= np.max(np.abs(x)) + 1e-9
        place_t = rng.uniform(0, spread)
        st = stereo(x, rng.uniform(-0.7, 0.7)) * rng.uniform(0.6, 1.0)
        i = int(place_t * SR)
        mix[i:i + len(st)] += st[: max(0, len(mix) - i)]
    mix = mix[: n + int(0.3 * SR)]
    mix = highpass(mix.T, 120).T
    mix = reverb(mix, 0.9, 5000, 0.18)
    return master(mix, drive=1.5 * gain)


def render_voices():
    # ¡hu-RRA!
    hurra = [("h", 0.07, 1.0, 1.0, 0.0), ("u", 0.14, 0.95, 1.05, 1.0), ("r", 0.06, 1.1, 1.15, 0.6),
             ("a", 0.42, 1.25, 0.95, 1.0)]
    write_ogg("voz_hurra.ogg", crowd(hurra, 9))
    # ¡yeeAAH!
    yeah = [("e", 0.16, 1.0, 1.2, 1.0), ("a", 0.5, 1.25, 0.9, 1.0)]
    write_ogg("voz_yeah.ogg", crowd(yeah, 8))
    # grito de guerra: ¡AAAAH! sostenido y ascendente (aparece el jefe)
    grito = [("h", 0.05, 1.0, 1.0, 0.0), ("a", 1.0, 0.95, 1.2, 1.0)]
    write_ogg("voz_grito.ogg", crowd(grito, 10, (120, 200), spread=0.15))
    # ¡HUH! corto y seco, a la vez (arranque)
    huh = [("h", 0.05, 1.0, 1.0, 0.0), ("u", 0.16, 1.0, 0.85, 1.0)]
    write_ogg("voz_huh.ogg", crowd(huh, 10, (110, 170), spread=0.03, dur_jit=0.05))
    # dolor: ¡aaah! que cae (muchas bajas de golpe)
    dolor = [("a", 0.55, 1.35, 0.75, 1.0), ("o", 0.15, 0.75, 0.65, 0.8)]
    write_ogg("voz_dolor.ogg", crowd(dolor, 6, (150, 240), spread=0.12))
    # victoria: ¡hurra, hurra! y vítores
    vic = hurra + [("a", 0.12, 0.9, 0.9, 0.0)] + hurra
    write_ogg("voz_victoria.ogg", crowd(vic, 12, spread=0.12))


def render_creatures():
    # ¡ooooh! decepcionado: cae al final
    oh = [("o", 0.55, 1.18, 0.82, 1.0), ("u", 0.22, 0.82, 0.7, 0.9)]
    write_ogg("voz_oh.ogg", crowd(oh, 9, (120, 200), spread=0.1))

    # muñeca: caja de música en menor que se queda sin cuerda + «ma-má» infantil y temblón
    dur = 2.6
    n = int(dur * SR)
    box = np.zeros(n)
    mel = ["E5", "G5", "B5", "A5", "F#5", "D#5", "E5", "B4"]
    t0 = 0.0
    for k, nm in enumerate(mel):
        slow = 1.0 + k * 0.12            # se va frenando
        f = note(nm) * (1.0 - 0.006 * k)  # y desafinando hacia abajo
        m = int(1.1 * SR)
        tt = np.arange(m) / SR
        tone = (np.sin(2 * np.pi * f * tt) + 0.35 * np.sin(2 * np.pi * f * 2.76 * tt) * np.exp(-tt * 9)
                + 0.2 * np.sin(2 * np.pi * f * 5.4 * tt) * np.exp(-tt * 18))
        tone *= np.exp(-tt * 3.2) * (0.55 if k < len(mel) - 1 else 0.7)
        i = int(t0 * SR)
        box[i:i + m] += tone[: max(0, n - i)]
        t0 += 0.16 * slow
    mama = voice([("m", 0.09, 1.0, 1.05, 0.7), ("a", 0.26, 1.1, 0.95, 1.0), ("m", 0.08, 0.95, 1.0, 0.7),
                  ("a", 0.55, 1.05, 0.72, 1.0)], 390.0, fscale=1.32, breath=0.12)
    mama /= np.max(np.abs(mama)) + 1e-9
    trem = 1.0 + 0.25 * np.sin(2 * np.pi * 7.5 * np.arange(len(mama)) / SR)
    mama = mama * trem
    mix = np.zeros(n + SR)
    mix[: len(box)] += box * 0.55
    i = int(1.15 * SR)
    mix[i:i + len(mama)] += mama[: max(0, len(mix) - i)] * 0.8
    st = np.stack([mix, np.roll(mix, int(0.012 * SR))], axis=1)
    st = reverb(st, 2.4, 4500, 0.38)
    write_ogg("muneca.ogg", master(st, drive=1.2))

    # horda de peluches: muchos gemidos graves y roncos, escalonados, apagados (relleno)
    moan = [("u", 0.7, 1.0, 0.86, 1.0), ("a", 1.0, 0.88, 0.7, 1.0)]
    m = crowd(moan, 14, (62, 112), spread=0.7, dur_jit=0.3, gain=1.3)
    tt = np.arange(len(m)) / SR
    grit = 1.0 + 0.55 * np.sin(2 * np.pi * 27 * tt) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.7 * tt))
    m = m * grit[:, None]
    m = lowpass(m.T, 2600).T
    write_ogg("horda.ogg", master(m, drive=1.4))

    # manada de conejos: chillidos cortos que bajan, con vibrato, y bufidos
    dur = 2.0
    n = int(dur * SR)
    mix = np.zeros((n + SR, 2))
    for k in range(30):
        L = rng.uniform(0.07, 0.2)
        m = int(L * SR)
        tt = np.arange(m) / SR
        f0 = rng.uniform(950, 1900)
        f = f0 * (1.0 - 0.35 * tt / L) * (1 + 0.04 * np.sin(2 * np.pi * rng.uniform(25, 45) * tt))
        ph = np.cumsum(f / SR)
        sq = np.sin(2 * np.pi * ph) + 0.4 * np.sin(4 * np.pi * ph) + 0.2 * np.sign(np.sin(2 * np.pi * ph))
        sq *= np.sin(np.pi * np.arange(m) / m) ** 0.6
        st = stereo(sq, rng.uniform(-0.8, 0.8)) * rng.uniform(0.35, 0.8)
        i = int(rng.uniform(0, dur - L) * SR)
        mix[i:i + m] += st
    for k in range(5):
        L = rng.uniform(0.15, 0.3)
        m = int(L * SR)
        hs = bandpass(rng.standard_normal(m), 2500, 7000) * np.sin(np.pi * np.arange(m) / m) * 0.5
        i = int(rng.uniform(0, dur - L) * SR)
        mix[i:i + m] += stereo(hs, rng.uniform(-0.6, 0.6))
    mix = reverb(mix, 1.0, 6000, 0.2)
    write_ogg("conejos.ogg", master(mix, drive=1.3))


def wood_clack(f0, vel=1.0):
    """Golpe de madera hueca (dientes de un cascanueces): chasquido muy corto y un tono agudo
    que se apaga enseguida."""
    n = int(0.06 * SR)
    t = np.arange(n) / SR
    click = bandpass(rng.standard_normal(n) * np.exp(-t * 700), f0 * 0.7, min(f0 * 3.5, 15000))
    body = np.sin(2 * np.pi * f0 * t) * np.exp(-t * 90) + 0.5 * np.sin(2 * np.pi * f0 * 2.71 * t) * np.exp(-t * 140)
    return (click * 0.9 + body * 0.6) * vel


def render_nutcrackers():
    """cascanueces.ogg: llega una tanda de cascanueces zombis. Redoble de tambor militar,
    castañeteo de muchas mandíbulas de madera y un grito de terror agudo y temblón."""
    dur = 2.4
    n = int(dur * SR)
    mix = np.zeros((n + SR, 2))
    t0 = 0.0
    for k in range(9):
        place(mix, stereo(snare(0.2, 0.45 + 0.05 * k), rng.uniform(-0.15, 0.15)), t0)
        t0 += 0.055
    place(mix, stereo(snare(0.4, 1.0) + 0.6 * tom(150, 0.8, 0.4)[: int(0.4 * SR)], 0.0), t0)
    for v in range(8):
        f0 = rng.uniform(850, 1700)
        rate = rng.uniform(10.0, 15.0)
        pan = rng.uniform(-0.85, 0.85)
        tt = rng.uniform(0.05, 0.35)
        end = rng.uniform(1.7, 2.3)
        while tt < end:
            place(mix, stereo(wood_clack(f0 * rng.uniform(0.96, 1.04), rng.uniform(0.3, 0.65)), pan), tt)
            tt += rng.uniform(0.8, 1.2) / rate
    scream = [("h", 0.04, 1.0, 1.0, 0.0), ("a", 0.3, 1.0, 1.3, 1.0), ("a", 0.65, 1.3, 1.12, 1.0),
              ("o", 0.3, 1.12, 0.78, 0.8)]
    cr = crowd(scream, 6, (270, 390), spread=0.15)
    tr = 1.0 + 0.35 * np.sin(2 * np.pi * 9.0 * np.arange(len(cr)) / SR)
    place(mix, cr * tr[:, None] * 0.5, 0.5)
    mix = reverb(mix, 1.2, 5000, 0.2)
    write_ogg("cascanueces.ogg", master(mix, drive=1.2))


def render_derrumbe():
    """derrumbe.ogg: la pista se rompe bajo el manotazo de un gigante. Crujido seco al partirse,
    golpe grave, cascotes que rebotan y van a menos, y piedrecitas cayendo al vacío."""
    dur = 2.2
    n = int(dur * SR)
    mix = np.zeros((n + SR, 2))
    t = np.arange(n) / SR
    # golpe grave que baja de tono
    f = 70.0 * np.exp(-t * 2.0) + 32.0
    thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 5.0)
    thump += lowpass(rng.standard_normal(n), 180) * np.exp(-t * 3.0) * 1.6
    place(mix, stereo(thump * 0.9, 0.0), 0.0)
    # crujido: chasquidos secos encadenados en los primeros 120 ms
    tt = 0.0
    for k in range(9):
        m = int(rng.uniform(0.004, 0.012) * SR)
        e = np.exp(-np.arange(m) / SR * rng.uniform(300, 600))
        snap = bandpass(rng.standard_normal(m), rng.uniform(900, 2000), rng.uniform(5000, 9000)) * e
        place(mix, stereo(snap * rng.uniform(0.6, 1.0), rng.uniform(-0.4, 0.4)), tt)
        tt += rng.uniform(0.006, 0.02)
    # cascotes: golpecitos de piedra, cada vez menos y más flojos
    for k in range(110):
        u = rng.uniform(0, 1) ** 1.8
        at = 0.08 + u * 1.7
        m = int(rng.uniform(0.008, 0.03) * SR)
        e = np.exp(-np.arange(m) / SR * rng.uniform(120, 260))
        lo = rng.uniform(300, 1500)
        grain = bandpass(rng.standard_normal(m), lo, lo * rng.uniform(2.0, 4.0)) * e
        place(mix, stereo(grain * (1.0 - u) * rng.uniform(0.25, 0.7), rng.uniform(-0.8, 0.8)), at)
    # trozos gordos que caen y rebotan
    for k in range(6):
        at = rng.uniform(0.15, 0.9)
        m = int(0.12 * SR)
        e = np.exp(-np.arange(m) / SR * 30)
        f0 = rng.uniform(110, 220)
        knock = (np.sin(2 * np.pi * f0 * np.arange(m) / SR) * 0.6 + lowpass(rng.standard_normal(m), 900) * 0.7) * e
        place(mix, stereo(knock * rng.uniform(0.35, 0.6), rng.uniform(-0.6, 0.6)), at)
    # rumor de fondo
    rum = lowpass(rng.standard_normal(n), 220) * np.exp(-t * 2.2) * 0.8
    place(mix, stereo(rum, 0.0), 0.02)
    mix = reverb(mix, 1.4, 3500, 0.22)
    write_ogg("derrumbe.ogg", master(mix, peak=0.92, drive=1.3))


def growl(dur, f0, contour=(1.0, 1.15, 0.85), rattle=31.0, rasp=0.6, drive=2.5):
    """Gruñido de oso: tono grave con «fritura» (modulación irregular rápida), raspado
    de aire y formantes bajos; contour es la curva de tono a lo largo del gruñido."""
    n = int(dur * SR)
    tt = np.arange(n) / SR
    k = np.interp(tt / dur, np.linspace(0, 1, len(contour)), contour)
    jit = lowpass(rng.standard_normal(n), 9.0)
    jit /= np.max(np.abs(jit)) + 1e-9
    f = f0 * k * (1.0 + 0.05 * jit)
    ph = np.cumsum(f / SR)
    src = 2.0 * (ph % 1.0) - 1.0
    wob = 2.0 * np.sin(2 * np.pi * rng.uniform(2.5, 4.5) * tt)
    am = np.clip(0.5 + 0.5 * np.sin(2 * np.pi * rattle * tt + wob), 0.0, 1.0) ** 1.6
    am = 0.35 + 0.65 * am
    noise = bandpass(rng.standard_normal(n), 250, 2200) * rasp
    x = (src + noise) * am
    y = lowpass(x, 170) * 0.9 + bandpass(x, 170, 850) * 1.0 + bandpass(x, 850, 1700) * 0.45
    env = np.minimum(1.0, tt / 0.09) * np.minimum(1.0, (dur - tt) / 0.25)
    env *= 0.8 + 0.2 * np.sin(np.pi * tt / dur)
    y = np.tanh(y * drive) * np.clip(env, 0.0, 1.0)
    return y / (np.max(np.abs(y)) + 1e-9)


def write_ogg_lufs(name, x, lufs, quality=5):
    """Como write_ogg, pero deja el sonido a una sonoridad fija (LUFS integrados) con un
    limitador suave: ronda 13, los rugidos salían a -3,5 LUFS y saturaban el móvil."""
    write_ogg(name, x, quality)
    dst = os.path.join(OUT, name)
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", dst, "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True)
    cur = None
    for line in r.stderr.splitlines()[::-1]:
        if line.strip().startswith("I:"):
            cur = float(line.split()[1])
            break
    if cur is None:
        return
    tmp = dst + ".tmp.ogg"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", dst, "-af",
                    "volume=%.2fdB,alimiter=limit=0.7:level=disabled" % (lufs - cur),
                    "-c:a", "libvorbis", "-q:a", str(quality), tmp], check=True)
    os.replace(tmp, dst)
    print("   %s: %.1f -> %.1f LUFS" % (name, cur, lufs))


def resonator(x, f, bw):
    """Formante: filtro de pico de segundo orden en f con ancho de banda bw (Hz)."""
    from scipy.signal import iirpeak
    b, a = iirpeak(f, f / bw, fs=SR)
    return lfilter(b, a, x)


def glottal(f_curve, jitter, shimmer, fry=0.0):
    """Tren de pulsos de garganta irregular (como una voz de verdad, no un diente de sierra
    perfecto): cada pulso llega con algo de adelanto o retraso (jitter), con fuerza distinta
    (shimmer) y, con fry, a veces se salta o se dobla (la «fritura» de un gruñido)."""
    n = len(f_curve)
    out = np.zeros(n)
    k = int(0.004 * SR)
    kern = np.sin(np.pi * np.arange(k) / k) ** 2
    kern = np.diff(np.concatenate([[0.0], kern]))   # derivada: pulso con cierre brusco
    pos = 0.0
    while pos < n - k:
        i = int(pos)
        amp = max(0.2, 1.0 + shimmer * rng.standard_normal())
        if fry > 0.0 and rng.random() < fry * 0.3:
            amp *= 0.35
        out[i:i + k] += kern * amp
        per = SR / max(f_curve[i], 20.0) * (1.0 + jitter * rng.standard_normal())
        if fry > 0.0 and rng.random() < fry * 0.15:
            per *= 2.0
        pos += max(per, SR / 400.0)
    return out


def growl_v2(dur, f0, contour, formants, breath=0.5, jitter=0.1, shimmer=0.3, fry=0.6, open_k=None):
    """Gruñido más natural (ronda 13, a Pablo los de antes le sonaban artificiales y hacían
    vibrar los altavoces): pulsos irregulares de garganta y aire por unos formantes de boca
    grande, sin graves por debajo de ~120 Hz ni saturación fuerte."""
    n = int(dur * SR)
    tt = np.arange(n) / SR
    k = np.interp(tt / dur, np.linspace(0, 1, len(contour)), contour)
    drift = lowpass(rng.standard_normal(n), 6.0)
    drift /= np.max(np.abs(drift)) + 1e-9
    f = f0 * k * (1.0 + 0.06 * drift)
    src = glottal(f, jitter, shimmer, fry)
    src /= np.max(np.abs(src)) + 1e-9
    env_p = lowpass(np.abs(src), 40.0)
    env_p /= np.max(env_p) + 1e-9
    air = bandpass(rng.standard_normal(n), 400, 5000) * (0.35 + 0.65 * env_p) * breath
    x = src + air
    ok = np.ones(n) if open_k is None else np.interp(tt / dur, np.linspace(0, 1, len(open_k)), open_k)
    y = np.zeros(n)
    # formantes que se abren con la boca (open_k sube F1 y F2)
    seg = int(0.05 * SR)
    for s0 in range(0, n, seg):
        s1 = min(n, s0 + seg + int(0.01 * SR))
        o = float(np.mean(ok[s0:s1]))
        part = np.zeros(s1 - s0)
        for (ff, bw, g) in formants:
            part += resonator(x[s0:s1], ff * (0.85 + 0.3 * o), bw) * g
        w = np.ones(s1 - s0)
        y[s0:s1] += part * w
    y = highpass(y, 120.0, 4)
    y = lowpass(y, 4200.0)
    env = np.minimum(1.0, tt / 0.07) * np.minimum(1.0, (dur - tt) / 0.22)
    env *= 0.75 + 0.25 * np.sin(np.pi * tt / dur)
    y = np.tanh(y / (np.max(np.abs(y)) + 1e-9) * 1.2) * np.clip(env, 0.0, 1.0)
    return y / (np.max(np.abs(y)) + 1e-9)


BEAR_FORMANTS = [(380.0, 140.0, 1.0), (820.0, 180.0, 0.8), (1350.0, 240.0, 0.45), (2500.0, 380.0, 0.18)]


def render_bears():
    # gruñidos sueltos (osos que se acercan) y coro de gruñidos (llega una tanda de osos)
    for i, (dur, f0, c) in enumerate([(0.9, 105.0, (1.0, 1.2, 0.8)), (0.7, 128.0, (0.9, 1.15, 1.0, 0.75)),
                                      (1.1, 92.0, (1.1, 0.95, 1.2, 0.7))]):
        g = growl_v2(dur, f0, c, BEAR_FORMANTS, breath=0.55, jitter=0.12, fry=0.7, open_k=(0.2, 0.8, 0.4))
        st = reverb(np.stack([g, np.roll(g, int(0.004 * SR))], axis=1), 0.6, 3500, 0.12)
        write_ogg_lufs("antes/grunido%d.ogg" % (i + 1), st, -17.0)
    dur = 3.2
    mix = np.zeros((int((dur + 1.0) * SR), 2))
    for k in range(9):
        L = rng.uniform(0.6, 1.4)
        g = growl_v2(L, rng.uniform(90, 150), (rng.uniform(0.9, 1.1), rng.uniform(1.05, 1.25), rng.uniform(0.7, 0.9)),
                     BEAR_FORMANTS, breath=0.5, jitter=0.12, fry=0.7, open_k=(0.2, 0.7, 0.3))
        i = 0 if k == 0 else int(rng.uniform(0, dur - L) * SR)   # el primero, sin esperar
        mix[i:i + len(g)] += stereo(g, rng.uniform(-0.8, 0.8)) * rng.uniform(0.45, 0.9)
    mix = reverb(mix, 1.2, 3000, 0.22)
    write_ogg_lufs("antes/osos.ogg", mix, -16.0)

    # rugido del oso grande: largo, abierto y con mucho aire, sin el zumbido de graves de antes
    for name, dur, f0, lufs in [("antes/rugido.ogg", 2.3, 98.0, -14.0), ("antes/rugido_corto.ogg", 1.3, 112.0, -15.0)]:
        g = growl_v2(dur, f0, (0.85, 1.2, 1.35, 1.1, 0.75), BEAR_FORMANTS, breath=0.95, jitter=0.14,
                     shimmer=0.35, fry=0.5, open_k=(0.1, 0.9, 1.0, 0.8, 0.3))
        n = len(g)
        tt = np.arange(n) / SR
        hit = highpass(lowpass(rng.standard_normal(n), 1500), 150) * np.exp(-tt * 10.0) * 0.5
        x = g + hit
        st = np.stack([x, np.roll(x, int(0.007 * SR))], axis=1)
        st = reverb(np.concatenate([st, np.zeros((SR // 2, 2))]), 1.4, 2800, 0.22)
        write_ogg_lufs(name, st, lufs)


def render_doll_scream():
    """Grito de la muñeca (ronda 13): antes era una onda casi cuadrada saturada a 800-1200 Hz
    que a Pablo le resultaba desagradable. Ahora es un lamento de niña muñeca, «iiiih», con
    voz aireada, vibrato y una caja de música desafinada que se apaga detrás."""
    dur = 1.7
    n = int(dur * SR)
    tt = np.arange(n) / SR
    u = tt / dur
    f0 = 560.0 * np.interp(u, [0, 0.2, 0.55, 1.0], [0.9, 1.18, 1.08, 0.78]) * (1.0 + 0.025 * np.sin(2 * np.pi * 6.2 * tt))
    src = glottal(f0, 0.02, 0.12, 0.0)
    src /= np.max(np.abs(src)) + 1e-9
    air = bandpass(rng.standard_normal(n), 1500, 6000) * 0.5
    x = src + air
    y = (resonator(x, 420.0, 120.0) * 0.7 + resonator(x, 2250.0, 260.0) * 0.9 + resonator(x, 3000.0, 350.0) * 0.35)
    y = highpass(y, 250.0, 2)
    y = lowpass(y, 5200.0, 4)
    env = np.minimum(1.0, tt / 0.12) * np.minimum(1.0, (dur - tt) / 0.5)
    y = y / (np.max(np.abs(y)) + 1e-9) * env
    # caja de música desafinada detrás
    box = np.zeros(n)
    for k, nt in enumerate(["E6", "C6", "G#5", "D#6", "B5"]):
        t0 = 0.08 + k * 0.27
        i0 = int(t0 * SR)
        m = n - i0
        tb = np.arange(m) / SR
        fr = note(nt) * (1.0 + rng.uniform(-0.02, 0.02))
        box[i0:] += np.sin(2 * np.pi * fr * tb) * np.exp(-tb * 5.0) * 0.18
    mix = y + box
    st = np.stack([mix, np.roll(mix, int(0.011 * SR))], axis=1)
    st = reverb(np.concatenate([st, np.zeros((SR // 2, 2))]), 1.3, 5000, 0.28)
    write_ogg_lufs("antes/grito_muneca.ogg", st, -16.0)


def render_ataques():
    """Ronda 15 (Pablo: el ataque de los jefes y del oso intermedio es simple; zarpazo lateral con
    las dos garras y rayos láser por los ojos del conejo). Sonidos de dibujos animados:
    zarpazo.ogg: silbido que barre de grave a agudo y tres rasgones de garra al final.
    laser_carga.ogg: zumbido que sube mientras se cargan los ojos.
    laser.ogg: disparo con «piu» inicial, zumbido eléctrico y chisporroteo que se apaga."""
    # zarpazo
    dur = 0.62
    n = int(dur * SR)
    t = np.arange(n) / SR
    mix = np.zeros((n + SR // 2, 2))
    noise = rng.standard_normal(n)
    # silbido: ruido por una banda que sube y baja (el brazo que pasa)
    sweep = np.zeros(n)
    hop = 256
    for i in range(0, n - hop, hop):
        u = i / n
        fc = 380 + 2600 * np.sin(np.pi * min(u / 0.55, 1.0)) ** 2
        seg = noise[i:i + hop * 2]
        sweep[i:i + len(seg)] += bandpass(seg, fc * 0.7, fc * 1.4) * np.hanning(len(seg))
    env = np.clip(t / 0.22, 0, 1) ** 1.5 * np.exp(-np.clip(t - 0.26, 0, None) * 14)
    place(mix, np.stack([sweep * env * 1.3 * np.linspace(1.2, 0.5, n), sweep * env * 1.3 * np.linspace(0.5, 1.2, n)], axis=1), 0.0)
    # tres rasgones secos (garras)
    for k in range(3):
        m = int(0.07 * SR)
        e = np.exp(-np.arange(m) / SR * 55)
        rip = bandpass(rng.standard_normal(m), 1800 + 500 * k, 7500) * e
        rip += np.sin(2 * np.pi * (900 - 200 * k) * np.arange(m) / SR) * e * 0.25
        place(mix, stereo(rip * 0.9, -0.5 + 0.5 * k), 0.25 + 0.035 * k)
    # golpe sordo al final
    m = int(0.25 * SR)
    tt = np.arange(m) / SR
    th = np.sin(2 * np.pi * np.cumsum(140 * np.exp(-tt * 9) + 60) / SR) * np.exp(-tt * 16)
    place(mix, stereo(th * 0.8, 0.0), 0.27)
    mix = reverb(mix, 0.8, 5000, 0.15)
    write_ogg_lufs("zarpazo.ogg", master(mix, peak=0.9, drive=1.2), -16)
    # carga de los ojos
    dur = 1.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = 260 * (5.5 ** (t / dur))
    vib = 1 + 0.03 * np.sin(2 * np.pi * (6 + 20 * t) * t)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    whine = np.sin(ph) * 0.6 + np.sin(ph * 2.01) * 0.25 + np.sign(np.sin(ph * 0.5)) * 0.08
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * (8 + 30 * t) * t)
    sparkle = highpass(rng.standard_normal(n), 5000) * (rng.random(n) < 0.004) * 3.0
    x = (whine * trem + sparkle * t) * np.clip(t / 0.08, 0, 1) * np.clip((dur - t) / 0.03, 0, 1) * (0.4 + 0.6 * t / dur)
    write_ogg_lufs("laser_carga.ogg", master(stereo(x, 0.0), peak=0.85, drive=1.3), -19)
    # disparo
    dur = 0.95
    n = int(dur * SR)
    t = np.arange(n) / SR
    pew_f = 2600 * np.exp(-t * 18) + 500
    pew = np.sin(2 * np.pi * np.cumsum(pew_f) / SR) * np.exp(-t * 10)
    buzz_f = 160 + 25 * np.sin(2 * np.pi * 31 * t)
    bph = 2 * np.pi * np.cumsum(buzz_f) / SR
    buzz = (2 * ((bph / (2 * np.pi)) % 1.0) - 1) * 0.5 + np.sin(bph * 3) * 0.3
    buzz = lowpass(buzz, 2400)
    hiss = bandpass(rng.standard_normal(n), 3000, 9000) * (0.5 + 0.5 * np.sin(2 * np.pi * 47 * t)) * 0.35
    env = np.clip(t / 0.01, 0, 1) * np.clip((dur - t) / 0.25, 0, 1)
    x = (pew * 0.8 + buzz * 0.75 + hiss) * env
    write_ogg_lufs("laser.ogg", master(reverb(stereo(x, 0.0), 0.6, 6000, 0.12), peak=0.9, drive=1.6), -16)


def render_ronda16():
    """Ronda 16. arrastre.ogg: ficha de juguete arrastrada por el suelo hasta el pelotón (roce
    con botes que se acelera). trueno.ogg: chasquido del rayo y retumbo lejano de la tormenta,
    de dibujos animados (sin graves por debajo de 70 Hz: el móvil no los da y hacen vibrar)."""
    # arrastre
    dur = 1.7
    n = int(dur * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    scrape = np.zeros(n)
    hop = 512
    for i in range(0, n - hop, hop):
        u = i / n
        fc = 520 + 900 * u
        seg = noise[i:i + hop * 2]
        scrape[i:i + len(seg)] += bandpass(seg, fc * 0.6, fc * 1.8) * np.hanning(len(seg))
    bumps = 0.55 + 0.45 * np.abs(np.sin(17.0 * t * (1 + 0.4 * t)))
    grit = highpass(rng.standard_normal(n), 2500) * (rng.random(n) < 0.0025) * 2.5
    env = np.clip(t / 0.05, 0, 1) * np.clip((dur - t) / 0.35, 0, 1)
    x = (scrape * bumps * 1.4 + grit) * env
    # golpecitos de madera en cada bote
    mix = np.zeros((n + SR // 4, 2))
    place(mix, stereo(x, 0.0), 0.0)
    for k in range(7):
        m = int(0.05 * SR)
        tt = np.arange(m) / SR
        knock = np.sin(2 * np.pi * (420 + 40 * k) * tt) * np.exp(-tt * 70) * 0.35
        place(mix, stereo(knock, 0.0), 0.12 + k * 0.2)
    write_ogg_lufs("arrastre.ogg", master(reverb(mix, 0.5, 5000, 0.1), peak=0.85, drive=1.1), -20)
    # trueno
    dur = 3.4
    n = int(dur * SR)
    t = np.arange(n) / SR
    mix = np.zeros((n + SR, 2))
    m = int(0.18 * SR)
    tt = np.arange(m) / SR
    crack = bandpass(rng.standard_normal(m), 1200, 9000) * np.exp(-tt * 22)
    crack += bandpass(rng.standard_normal(m), 300, 1500) * np.exp(-tt * 12) * 0.8
    place(mix, stereo(crack * 0.9, -0.2), 0.0)
    brown = np.cumsum(rng.standard_normal(n))
    brown = highpass(brown - np.mean(brown), 70)
    rumble = lowpass(brown, 420)
    rumble /= np.max(np.abs(rumble)) + 1e-9
    roll = np.zeros(n)
    for k in range(6):
        c = 0.12 + k * 0.42 + rng.random() * 0.15
        roll += np.exp(-((t - c) / (0.16 + 0.05 * k)) ** 2) * (1.0 - k * 0.12)
    env = np.clip(t / 0.04, 0, 1) * np.exp(-t * 0.9) * (0.35 + roll)
    place(mix, np.stack([rumble * env * 1.1, np.roll(rumble, 400) * env * 1.1], axis=1), 0.05)
    write_ogg_lufs("trueno.ogg", master(reverb(mix, 1.4, 3500, 0.25), peak=0.9, drive=1.2), -18)



def _nwave(n):
    """Onda en N: la forma de la onda de choque de una chispa (sube de golpe y baja recta)."""
    n = max(int(n), 2)
    return np.linspace(1.0, -1.0, n) * np.hanning(n) ** 0.25


def _thunder(seed, dur, close=True):
    """Trueno a partir de onda de choque (6 dic; Pablo: «el sonido del relámpago es muy malo»).
    El de antes era ruido filtrado con unos bultos y sonaba a viento. Un trueno de verdad es la
    suma de miles de ondas en N que salen de cada trozo del canal del rayo y llegan a destiempo:
    las cercanas, cortas y secas (el chasquido que rasga), las lejanas, largas y graves (el
    retumbo que rueda). Aquí se suman así, en racimos (cada racimo es un tramo del rayo y da un
    «rodar»), con ecos y cola. El móvil no da graves bajo ~100 Hz: se corta a 55 Hz y se añade
    algo de armónico (saturando la banda grave) para que el estruendo se lea en el altavoz."""
    r = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    crack = np.zeros(n)
    boom = np.zeros(n)
    roll = np.zeros(n)
    t0 = 0.0 if close else 0.25
    if close:
        # chasquido que rasga: tren de chispas muy cortas, cada vez más espaciadas
        for i in range(260):
            u = r.random()
            ti = 0.32 * u ** 1.7
            ln = r.uniform(0.00015, 0.0011) * (1 + 2.5 * u)
            a = r.uniform(0.3, 1.0) * (1.0 - 0.75 * u)
            place(crack, _nwave(ln * SR) * a * (1 if r.random() < 0.5 else -1), ti)
        m = int(0.09 * SR)
        tt = np.arange(m) / SR
        place(crack, bandpass(r.standard_normal(m), 1800, 7000) * np.exp(-tt * 45) * 0.5, 0.0)
        crack = highpass(crack, 350)
        # golpe: unas pocas ondas largas casi a la vez (el «¡BUM!»)
        for i in range(9):
            place(boom, _nwave(r.uniform(0.007, 0.02) * SR) * r.uniform(0.6, 1.0), 0.02 + r.uniform(0, 0.09))
    # retumbo: racimos de ondas que llegan de tramos del rayo cada vez más lejanos
    n_cl = 7 if close else 6
    centers = np.sort(t0 + 0.15 + r.uniform(0.0, dur * 0.62, n_cl))
    for ci, c in enumerate(centers):
        width = r.uniform(0.25, 0.7)
        strength = r.uniform(0.55, 1.0) * (1.0 / (1.0 + 0.55 * c))
        cnt = int(r.uniform(220, 420))
        for k in range(cnt):
            ti = c + r.normal(0, width * 0.45)
            if ti < t0 or ti > dur - 0.2:
                continue
            # más lejos = onda más larga = más grave
            far = (ti - t0) / dur
            ln = r.uniform(0.003, 0.009) + far * r.uniform(0.006, 0.02)
            if not close:
                ln *= 1.6
            a = strength * r.uniform(0.2, 1.0)
            place(roll, _nwave(ln * SR) * a * (1 if r.random() < 0.5 else -1), ti)
    # base de ruido grave que une los racimos (el aire que sigue temblando)
    brown = np.cumsum(r.standard_normal(n))
    brown = highpass(brown - np.mean(brown), 50)
    brown = lowpass(brown, 300 if close else 200, 4)
    brown /= np.max(np.abs(brown)) + 1e-9
    swell = np.zeros(n)
    for c in centers:
        swell += np.exp(-((t - c) / 0.55) ** 2)
    floor_env = np.clip((t - t0) / 0.15, 0, 1) * np.exp(-np.maximum(t - t0, 0) * 0.45) * (0.4 + 0.6 * np.minimum(swell, 1.0))
    roll = lowpass(roll, 2600 if close else 900, 2)
    roll /= np.max(np.abs(roll)) + 1e-9
    # cada parte a su nivel: en el rayo cercano manda el chasquido, luego el golpe y el retumbo
    # se va apagando
    crack /= np.max(np.abs(crack)) + 1e-9
    boom = lowpass(boom, 900)
    boom /= np.max(np.abs(boom)) + 1e-9
    decay = np.exp(-np.maximum(t - t0, 0) * (0.32 if close else 0.22))
    mono = crack * 1.0 + boom * 0.85 + roll * decay * 0.7 + brown * floor_env * 0.4
    if not close:
        mono = lowpass(mono, 800, 2)
    # armónicos de la banda grave para que el altavoz pequeño «oiga» el estruendo
    low = lowpass(mono, 160, 4)
    harm = bandpass(np.tanh(low * 3.0), 120, 500)
    mono = highpass(mono + harm * 0.35, 55, 4)
    # estéreo: algo ladeado y abierto (el canal derecho llega unos milisegundos tarde)
    pan = r.uniform(-0.35, 0.35)
    L = mono
    R = np.roll(mono, int(0.004 * SR)) * 0.9 + np.roll(roll, int(0.013 * SR)) * 0.15
    x = np.stack([L * np.cos((pan + 1) * np.pi / 4) * 1.4, R * np.sin((pan + 1) * np.pi / 4) * 1.4], axis=1)
    # ecos en el paisaje (más apagados) y cola larga
    out = np.zeros((n + int(1.8 * SR), 2))
    place(out, x, 0.0)
    for d, g, f in ((0.42, 0.35, 1500), (0.9, 0.22, 900), (1.6, 0.14, 600)):
        e = np.stack([lowpass(x[:, 0], f), lowpass(x[:, 1], f)], axis=1) * g
        place(out, e[:, ::-1] if d == 0.9 else e, d)
    out = reverb(out, 2.4, 2400, 0.3)[: len(out)]
    fade = np.ones(len(out))
    fl = int(1.2 * SR)
    fade[-fl:] = np.linspace(1, 0, fl)
    return out * fade[:, None]


def render_trueno():
    """trueno y trueno_2 (rayo cercano, chasquido + golpe + retumbo) y trueno_lejos (relámpago
    dentro de la nube y aviso de que se encapota: solo retumbo apagado)."""
    write_ogg_lufs("trueno.ogg", master(_thunder(1301, 5.5, True), peak=0.92, drive=1.3), -15)
    write_ogg_lufs("trueno_2.ogg", master(_thunder(2207, 5.5, True), peak=0.92, drive=1.3), -15)
    write_ogg_lufs("trueno_lejos.ogg", master(_thunder(3119, 4.5, False), peak=0.9, drive=1.2), -19)

def render_arranque():
    """Ronda 16. arranque.ogg: el oso jefe se arranca el ojo de botón. Tela que se rasga a
    tirones (crujidos de hilo cada vez más seguidos), «plop» del botón al soltarse y un
    chasquido de hilo que se tensa. Tiene su propio generador para no cambiar los demás."""
    r = np.random.default_rng(1616)
    dur = 0.9
    n = int(dur * SR)
    mix = np.zeros((n + SR // 2, 2))
    # rasgado: ráfagas cortas de ruido filtrado, cada vez más juntas y agudas
    tt0 = 0.0
    k = 0
    while tt0 < 0.42:
        m = int((0.012 + r.random() * 0.018) * SR)
        tt = np.arange(m) / SR
        lo = 900 + 120 * k
        burst = bandpass(r.standard_normal(m), lo, lo * 4.5) * np.exp(-tt * 90) * (0.5 + 0.5 * r.random())
        place(mix, stereo(burst * 1.2, -0.15 + 0.3 * r.random()), tt0)
        tt0 += 0.045 * (1.0 - 0.06 * k) + r.random() * 0.012
        k += 1
    # tirón final: rasgado largo
    m = int(0.16 * SR)
    tt = np.arange(m) / SR
    rip = bandpass(r.standard_normal(m), 1400, 7000) * np.clip(tt / 0.02, 0, 1) * np.exp(-tt * 18)
    place(mix, stereo(rip * 1.3, 0.1), 0.44)
    # plop del botón (caída de tono, de dibujos animados)
    m = int(0.14 * SR)
    tt = np.arange(m) / SR
    f = 620 * np.exp(-tt * 14) + 170
    plop = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 26)
    place(mix, stereo(plop * 0.9, 0.0), 0.5)
    # hilo tenso que chasquea
    m = int(0.2 * SR)
    tt = np.arange(m) / SR
    tw = (np.sin(2 * np.pi * 1180 * tt) + 0.4 * np.sin(2 * np.pi * 2360 * tt)) * np.exp(-tt * 30)
    place(mix, stereo(tw * 0.25, 0.25), 0.52)
    write_ogg_lufs("arranque.ogg", master(reverb(mix, 0.5, 6000, 0.12), peak=0.85, drive=1.15), -17)


def render_hospital():
    """enfermeras.ogg y doctores.ogg (6 dic): llegan las tandas del hospital.
    Enfermeras: monitor de constantes que se acelera hasta el pitido plano y risitas agudas de
    muñeca («ji-ji-ji») que se pisan. Doctores: serrucho que va y viene y carcajada de loco
    («ja-ja-ja-ja») de varias voces graves que suben de tono."""
    # --- enfermeras
    dur = 2.6
    n = int(dur * SR)
    mix = np.zeros((n + SR, 2))
    tt, gap = 0.0, 0.34
    while tt < 1.5:
        k = int(0.07 * SR)
        t = np.arange(k) / SR
        b = 0.32 * np.sin(2 * np.pi * 1046.5 * t) * np.minimum(1, t / 0.004) * np.minimum(1, (0.07 - t) / 0.01)
        place(mix, stereo(b, 0.0), tt)
        tt += gap
        gap *= 0.8
    k = int(0.9 * SR)
    t = np.arange(k) / SR
    flat = 0.3 * np.sin(2 * np.pi * 1046.5 * t) * np.minimum(1, t / 0.005) * np.minimum(1, (0.9 - t) / 0.15)
    place(mix, stereo(flat, 0.0), tt)
    hi = []
    for _ in range(5):
        hi += [("h", 0.04, 1.0, 1.0, 0.0), ("i", 0.09, 1.15, 1.0, 1.0)]
    hi[-1] = ("i", 0.22, 1.1, 0.85, 1.0)
    cr = crowd(hi, 5, (330, 470), spread=0.25)
    place(mix, cr * 0.55, 0.35)
    mix = reverb(mix, 1.4, 4500, 0.28)
    write_ogg("enfermeras.ogg", master(mix, drive=1.2))
    # --- doctores
    dur = 2.4
    n = int(dur * SR)
    mix = np.zeros((n + SR, 2))
    for k in range(5):
        sl = int(0.22 * SR)
        t = np.arange(sl) / SR
        f = 55 + 25 * np.sin(np.pi * t / 0.22)
        ph = np.cumsum(f / SR)
        teeth = (np.sign(np.sin(2 * np.pi * ph * 3)) * 0.5 + rng.standard_normal(sl) * 0.7)
        rasp = bandpass(teeth, 900, 6000) * np.sin(np.pi * t / 0.22) ** 0.6
        place(mix, stereo(rasp * 0.35, -0.3 + 0.15 * k), 0.02 + k * 0.24)
    ja = []
    up = 1.0
    for k in range(6):
        ja += [("h", 0.05, up, up, 0.0), ("a", 0.13, up * 1.06, up, 1.0)]
        up *= 1.06
    ja[-1] = ("a", 0.4, up * 1.1, up * 0.8, 1.0)
    cr = crowd(ja, 5, (105, 165), spread=0.12)
    place(mix, cr * 0.7, 0.5)
    mix = reverb(mix, 1.3, 4500, 0.25)
    write_ogg("doctores.ogg", master(mix, drive=1.2))


def _tone(f, dur, amp=0.3, att=0.005, rel=0.03):
    n = int(dur * SR)
    t = np.arange(n) / SR
    return amp * np.sin(2 * np.pi * f * t) * np.minimum(1, t / att) * np.minimum(1, (dur - t) / rel)


def _noise(dur, lo, hi, amp=0.3, att=0.02, rel=0.1):
    n = int(dur * SR)
    t = np.arange(n) / SR
    return amp * bandpass(rng.standard_normal(n), lo, hi) * np.minimum(1, t / att) * np.minimum(1, (dur - t) / rel)


def _moan(vowels, voices, f0r, gain=0.6, dur=0.9):
    segs = [("h", 0.05, 1.0, 1.0, 0.0)]
    for i, v in enumerate(vowels):
        segs.append((v, dur / len(vowels), 1.0 - 0.06 * i, 0.94 - 0.06 * i, 1.0))
    return crowd(segs, voices, f0r, spread=0.2) * gain


def render_casa():
    """Llegada de los enemigos propios de cada rincón de la casa (6 dic): un motivo de su oficio y
    el gemido de la tanda. arenosos, obreros, exploradores, banistas, ovejas, gnomos, astronautas,
    camareras, bibliotecarias, acomodadores y oficinistas (.ogg)."""
    def out(name, mix):
        write_ogg(name + ".ogg", master(reverb(mix, 1.1, 5000, 0.2), drive=1.2))

    def new(d=2.6):
        return np.zeros((int(d * SR) + SR, 2))

    # arena que se escurre y gemido grave
    m = new()
    place(m, stereo(_noise(1.6, 2500, 9000, 0.35, 0.3, 0.6) * (0.6 + 0.4 * np.sin(np.linspace(0, 30, int(1.6 * SR)))) , -0.3), 0.0)
    for k in range(30):
        place(m, stereo(_noise(0.02, 3000, 12000, 0.25, 0.001, 0.015), rng.uniform(-0.8, 0.8)), rng.uniform(0, 1.4))
    place(m, _moan(["u", "o"], 6, (90, 140)), 0.4)
    out("arenosos", m)
    # martillo neumático y gemido
    m = new()
    for k in range(32):
        place(m, stereo(wood_clack(180, 0.7) + _noise(0.06, 300, 3000, 0.4, 0.001, 0.04), 0.2), k / 26.0)
    place(m, _moan(["o", "a"], 6, (100, 160)), 0.6)
    out("obreros", m)
    # tambores de la selva y grito de loro
    m = new()
    for k in range(8):
        place(m, stereo(tom(110 if k % 2 else 150, 0.8, 0.4), -0.2 + 0.1 * k), k * 0.16)
    sq = voice([("i", 0.12, 1.0, 1.4, 1.0), ("a", 0.1, 1.3, 0.9, 1.0)], 900, 1.3)
    place(m, stereo(sq / (np.abs(sq).max() + 1e-9) * 0.35, 0.6), 0.2)
    place(m, _moan(["e", "o"], 6, (110, 170)), 0.7)
    out("exploradores", m)
    # burbujas y gemido ahogado
    m = new()
    for k in range(22):
        d = rng.uniform(0.04, 0.09)
        n = int(d * SR)
        t = np.arange(n) / SR
        f = rng.uniform(300, 900) * (1 + 3 * t / d)
        b = 0.3 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 30)
        place(m, stereo(b, rng.uniform(-0.7, 0.7)), rng.uniform(0, 1.6))
    mo = _moan(["u", "u"], 6, (90, 140))
    place(m, lowpass(mo.T, 900).T * 1.4, 0.3)
    out("banistas", m)
    # balido zombi en masa y cencerros
    m = new()
    be = crowd([("m", 0.06, 1.0, 1.0, 0.7), ("e", 0.8, 1.0, 0.9, 1.0)], 7, (230, 320), spread=0.3)
    tr = 1.0 + 0.6 * np.sin(2 * np.pi * 7.5 * np.arange(len(be)) / SR)
    place(m, be * tr[:, None] * 0.6, 0.2)
    for k in range(6):
        cb = _tone(560, 0.5, 0.2, 0.002, 0.4) + _tone(1460, 0.5, 0.1, 0.002, 0.35)
        place(m, stereo(cb * np.exp(-np.arange(len(cb)) / SR * 6), rng.uniform(-0.6, 0.6)), rng.uniform(0, 1.3))
    out("ovejas", m)
    # cerámica que tintinea y risitas agudas
    m = new()
    for k in range(14):
        place(m, stereo(wood_clack(rng.uniform(2200, 3400), 0.5), rng.uniform(-0.7, 0.7)), rng.uniform(0, 1.2))
    hi = []
    for _ in range(4):
        hi += [("h", 0.04, 1.0, 1.0, 0.0), ("i", 0.08, 1.2, 1.0, 1.0)]
    place(m, crowd(hi, 5, (420, 560), spread=0.25) * 0.5, 0.4)
    out("gnomos", m)
    # pitidos de radio de la NASA, estática y gemido por la radio
    m = new()
    place(m, stereo(_tone(2525, 0.25, 0.25), 0.0), 0.0)
    place(m, stereo(_noise(1.6, 800, 5000, 0.12, 0.05, 0.3), 0.0), 0.25)
    mo = _moan(["o", "a"], 5, (100, 150))
    place(m, bandpass(mo.T, 400, 2800).T * 1.6, 0.35)
    place(m, stereo(_tone(2475, 0.25, 0.25), 0.0), 1.9)
    out("astronautas", m)
    # timbre de «pedido listo», ruedas de patín y grito
    m = new()
    place(m, stereo(_tone(1568, 0.8, 0.3, 0.002, 0.7) * np.exp(-np.arange(int(0.8 * SR)) / SR * 5), 0.0), 0.0)
    place(m, stereo(_noise(1.8, 150, 900, 0.25, 0.2, 0.5), 0.4), 0.15)
    sc = [("h", 0.04, 1.0, 1.0, 0.0), ("a", 0.4, 1.0, 1.25, 1.0), ("a", 0.4, 1.25, 1.0, 1.0)]
    place(m, crowd(sc, 5, (300, 420), spread=0.2) * 0.5, 0.5)
    out("camareras", m)
    # «¡shhh!», libro que se cierra de golpe y susurros
    m = new()
    place(m, stereo(_noise(0.9, 2500, 8000, 0.45, 0.08, 0.3), 0.0), 0.0)
    place(m, stereo(tom(90, 1.0, 0.3), 0.0), 1.0)
    place(m, stereo(_noise(0.08, 200, 3000, 0.7, 0.001, 0.06), 0.0), 1.0)
    place(m, stereo(_noise(0.7, 2000, 7000, 0.3, 0.05, 0.3), -0.5), 1.25)
    place(m, stereo(_noise(0.6, 2200, 7500, 0.25, 0.05, 0.3), 0.5), 1.5)
    out("bibliotecarias", m)
    # proyector que traquetea y gemido
    m = new()
    for k in range(40):
        place(m, stereo(wood_clack(1200, 0.35), -0.3), k / 24.0)
    place(m, stereo(_noise(1.7, 100, 500, 0.15, 0.1, 0.4), -0.3), 0.0)
    place(m, _moan(["a", "o"], 6, (100, 160)), 0.5)
    out("acomodadores", m)
    # teléfono de oficina que no para y gemido de lunes
    m = new()
    for r in range(2):
        n = int(0.8 * SR)
        t = np.arange(n) / SR
        ring = 0.2 * (np.sin(2 * np.pi * 440 * t) + np.sin(2 * np.pi * 480 * t)) * (np.sin(2 * np.pi * 20 * t) > 0)
        place(m, stereo(ring * np.minimum(1, (0.8 - t) / 0.05), 0.3), r * 1.2)
    for k in range(10):
        place(m, stereo(wood_clack(2600, 0.3), -0.4), 0.2 + k * 0.09)
    place(m, _moan(["o", "u"], 6, (95, 150)), 0.5)
    out("oficinistas", m)


def render_extremos():
    """Llegada de esquiadores (viento helado y castañeteo de dientes), mineros (picos contra la
    roca con eco) y buzos (burbujas de escafandra y gemido ahogado) (6 dic)."""
    def out(name, mix):
        write_ogg(name + ".ogg", master(reverb(mix, 1.2, 5000, 0.22), drive=1.2))

    def new(d=2.6):
        return np.zeros((int(d * SR) + SR, 2))

    m = new()
    wind = _noise(2.0, 400, 2400, 0.3, 0.4, 0.6)
    wind *= 0.6 + 0.4 * np.sin(np.linspace(0, 9, len(wind)))
    place(m, stereo(wind, -0.2), 0.0)
    for k in range(24):
        place(m, stereo(wood_clack(rng.uniform(1800, 2600), 0.35), rng.uniform(-0.6, 0.6)), 0.2 + k * 0.05 + rng.uniform(0, 0.02))
    place(m, _moan(["u", "o"], 6, (110, 160)), 0.5)
    out("esquiadores", m)
    m = new()
    for k in range(6):
        hit = wood_clack(rng.uniform(700, 900), 1.0) + _noise(0.06, 1500, 8000, 0.5, 0.001, 0.05)
        place(m, stereo(hit, rng.uniform(-0.5, 0.5)), k * 0.3)
        place(m, stereo(hit * 0.3, rng.uniform(-0.5, 0.5)), k * 0.3 + 0.17)
    place(m, _moan(["o", "a"], 6, (95, 150)), 0.6)
    write_ogg("mineros.ogg", master(reverb(m, 2.4, 3000, 0.4), drive=1.2))
    m = new()
    for k in range(30):
        d = rng.uniform(0.05, 0.12)
        n = int(d * SR)
        t = np.arange(n) / SR
        f = rng.uniform(150, 500) * (1 + 2.5 * t / d)
        b = 0.35 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 20)
        place(m, stereo(b, rng.uniform(-0.5, 0.5)), rng.uniform(0, 1.8))
    mo = _moan(["o", "u"], 5, (85, 130))
    place(m, lowpass(mo.T, 700).T * 1.6, 0.3)
    out("buzos", m)


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == "nuevos":
        render_creatures()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "osos":
        render_bears()
        render_doll_scream()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "cascanueces":
        render_nutcrackers()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "derrumbe":
        render_derrumbe()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "ataques":
        render_ataques()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "ronda16":
        render_ronda16()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "trueno":
        render_trueno()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "extremos":
        render_extremos()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "casa":
        render_casa()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "hospital":
        render_hospital()
        raise SystemExit
    if len(sys.argv) > 1 and sys.argv[1] == "arranque":
        render_arranque()
        raise SystemExit
    write_ogg("marcha.ogg", render_march())
    write_ogg("jefe.ogg", render_boss())
    write_ogg("tension.ogg", render_tension())
    write_ogg("fanfarria.ogg", render_stinger(True))
    write_ogg("derrota.ogg", render_stinger(False))
    write_ogg("impacto.ogg", render_impact())
    render_voices()
    render_creatures()
    # rugidos, gruñidos y grito de la muñeca: los de ElevenLabs de Pablo (tools/audio/elevenlabs.py)
    # tienen prioridad; los de aquí solo se rehacen a mano con «python3 tools/gen_audio.py osos»
    render_nutcrackers()
    render_derrumbe()
    render_ataques()
    render_ronda16()
    render_trueno()
    render_arranque()
