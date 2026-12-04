"""Tarareo de marcha del pelotón (ronda 13).

Pablo no quiere palabras: quiere el tarareo rítmico de los soldados al marchar («na-ra-ra,
ta-ta-ta-ta...») en plan cadencia militar de llamada y respuesta. Las voces de Pico eran de
mujer (Pico no tiene voces de hombre) y no se entendían. Aquí no hay sintetizador de habla:
cada voz es una fuente glotal de hombre (90–140 Hz) filtrada por cinco formantes, con
consonantes hechas a mano (t, r batida, n, h, p, m) y un coro de muchas voces desafinadas un
pelo, cada una con su garganta, su retraso y su sitio en el estéreo. El sargento canta la
frase y el pelotón la repite, sobre pisadas de botas y tambor.

    python3 tools/audio/tarareo.py assets/audio        (genera canto_01.ogg ... canto_NN.ogg)
    python3 tools/audio/tarareo.py carpeta muestra     (además, muestra.ogg con varios versos)

Necesita numpy, scipy y ffmpeg con libvorbis. Todo sale de este código (sin grabaciones).
"""
import os
import subprocess
import sys
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
BPM = 116.0
BEAT = 60.0 / BPM
BAR = BEAT * 4
E8 = BEAT / 2

# notas (Hz): recitado en Do3, caída a Sol2, La2 de paso y Mi3 para el grito
NOTE = {"H": 130.8, "M": 110.0, "L": 98.0, "U": 164.8, "D": 82.4}

# formantes de hombre (F1..F5) y anchos de banda
FORM = {
    "a": (730, 1090, 2440, 3300, 4100),
    "o": (520, 860, 2400, 3300, 4100),
    "e": (530, 1840, 2480, 3400, 4200),
    "i": (300, 2200, 2950, 3500, 4300),
    "uh": (640, 1190, 2390, 3300, 4100),
    "m": (260, 1100, 2150, 3200, 4000),
    "n": (260, 1550, 2500, 3300, 4100),
    "r": (520, 1250, 1700, 3200, 4000),
}
BWS = (90, 110, 160, 250, 320)

R = np.random.default_rng(13)


def lp(x, f, order=2):
    return sosfilt(butter(order, f / (SR / 2), "low", output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f / (SR / 2), "high", output="sos"), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo / (SR / 2), hi / (SR / 2)], "band", output="sos"), x)


# ------------------------------------------------------------------ sílabas

def syllable_plan(syl):
    """Devuelve (inicio, vocal, final): inicio en 'n', 'r', 't', 'h', 'm' o ''; final en 'p' o ''."""
    table = {
        "na": ("n", "a", ""), "ra": ("r", "a", ""), "ta": ("t", "a", ""),
        "hey": ("h", "ei", ""), "ho": ("h", "o", ""), "hup": ("h", "uh", "p"),
        "hm": ("m", "m", ""), "a": ("", "a", ""), "ya": ("", "a", ""),
    }
    return table[syl]


def build_line(line, t0, f0_scale, rng, swing=0.0):
    """Convierte una frase [(sílaba, corcheas, nota), ...] en pistas por muestra: f0, sonoridad,
    ruido (aspiración/explosión) y formantes objetivo. Devuelve el tamaño total usado."""
    events = []
    t = t0
    for syl, n8, note in line:
        dur = n8 * E8
        if syl != ".":
            jit = rng.normal(0.0, 0.012)
            events.append((t + jit + (swing if n8 == 1 and round((t - t0) / E8) % 2 == 1 else 0.0), dur, syl, NOTE[note] * f0_scale))
        t += dur
    return events


def render_voice(events, total, fscale=1.0, tilt=1.05, rough=0.15, breath=0.05, push=1.0, rng=R):
    n = int(total * SR)
    f0 = np.full(n, 110.0)
    amp = np.zeros(n)
    noise_amp = np.zeros(n)
    burst = np.zeros(n)
    tgt = np.zeros((n, 5))
    tgt[:] = FORM["a"]
    closed = np.zeros(n)   # 1 = boca cerrada (tarareo con 'm')
    last_f = 110.0
    for (st, dur, syl, f) in events:
        on, vow, off = syllable_plan(syl)
        i0 = max(int(st * SR), 0)
        i1 = min(int((st + dur) * SR), n)
        if i1 <= i0:
            continue
        L = i1 - i0
        # tono: entra un poco por debajo y sube (portamento corto); al final de las notas largas cae
        k = np.arange(L) / SR
        scoop = 1.0 - 0.06 * np.exp(-k / 0.035)
        fall = 1.0 - (0.05 * np.clip((k - dur * 0.7) / (dur * 0.3 + 1e-6), 0, 1) if dur > E8 * 1.5 else 0.0)
        f0[i0:i1] = f * scoop * fall
        # envolvente de la vocal
        att = 0.018
        rel = min(0.06, dur * 0.3)
        a = np.clip(k / att, 0, 1) * np.clip((dur - k) / rel, 0, 1)
        a *= push * (1.0 + 0.12 * (dur > E8 * 1.5))
        # vocal (con diptongo en 'hey')
        if vow == "ei":
            u = np.clip(k / max(dur * 0.75, 0.05), 0, 1)[:, None]
            tg = np.array(FORM["e"]) * (1 - u) + np.array(FORM["i"]) * u
        else:
            tg = np.tile(np.array(FORM[vow], float), (L, 1))
        # consonante de entrada
        if on == "t":
            cl = int(0.03 * SR)   # oclusión (silencio) y explosión
            a[:cl] = 0.0
            b0 = i0 + cl
            bl = int(0.012 * SR)
            if b0 + bl < n:
                burst[b0:b0 + bl] += np.exp(-np.arange(bl) / (0.004 * SR)) * 1.2
                noise_amp[b0:b0 + int(0.03 * SR)] += np.linspace(0.6, 0.0, min(int(0.03 * SR), n - b0))
            a[cl:cl + int(0.025 * SR)] *= np.linspace(0.2, 1.0, len(a[cl:cl + int(0.025 * SR)]))
        elif on == "r":
            tl = int(0.022 * SR)   # r batida: un golpe de lengua (bajón breve) y F3 que baja
            a[:tl] *= 0.25
            tg[:tl] = FORM["r"]
        elif on == "n":
            nl = int(0.055 * SR)
            a[:nl] = np.minimum(a[:nl], 0.45)
            tg[:nl] = FORM["n"]
        elif on == "m":
            closed[i0:i1] = 1.0
        elif on == "h":
            hl = int(0.06 * SR)
            noise_amp[i0:i0 + hl] += np.linspace(0.2, 0.9, min(hl, n - i0))
            a[:hl] *= np.linspace(0.0, 1.0, len(a[:hl])) ** 1.5
        if off == "p":
            # se corta de golpe con los labios cerrados
            pc = int(max(dur * 0.4, 0.06) * SR)
            a[-pc:] = 0.0
        amp[i0:i1] = np.maximum(amp[i0:i1], a)
        tgt[i0:i1] = tg
        last_f = f
    # suavizado de formantes (coarticulación) y del tono
    win = int(0.018 * SR)
    ker = np.ones(win) / win
    for c in range(5):
        tgt[:, c] = np.convolve(np.pad(tgt[:, c], (win, win), mode="edge"), ker, "same")[win:-win]
    f0 = np.convolve(np.pad(f0, (win, win), mode="edge"), ker, "same")[win:-win]
    # temblor natural: deriva lenta y vibrato muy leve
    drift = 1 + 0.008 * lp(rng.standard_normal(n), 6.0) * 12
    vib = 1 + 0.006 * np.sin(2 * np.pi * rng.uniform(4.8, 5.8) * np.arange(n) / SR + rng.uniform(0, 6.28))
    ph = np.cumsum(f0 * drift * vib / SR)
    # fuente glotal: armónicos con caída espectral + aspereza (shimmer)
    src = np.zeros(n)
    kmax = int(5200 / 90)
    for h in range(1, kmax):
        g = 1.0 / h ** tilt
        src += g * np.sin(2 * np.pi * h * ph + 0.3 * h)
    shimmer = 1 + rough * lp(rng.standard_normal(n), 80) * 4
    src *= shimmer
    asp = bp(rng.standard_normal(n), 500, 6500)
    exc = src * amp * 0.25 + asp * (noise_amp * 0.9 + breath * amp)
    # resonadores en cascada, por bloques
    out = exc
    blk = 128
    for c in range(5):
        y = np.zeros(n)
        zi = np.zeros(2)
        r = np.exp(-np.pi * BWS[c] / SR)
        for s in range(0, n, blk):
            F = tgt[min(s, n - 1), c] * fscale
            th = 2 * np.pi * F / SR
            a2 = [1.0, -2 * r * np.cos(th), r * r]
            gg = 1 - 2 * r * np.cos(th) + r * r
            y[s:s + blk], zi = lfilter([gg], a2, out[s:s + blk], zi=zi)
        out = y
    out = np.diff(out, prepend=0.0)
    # explosión de la t (ruido agudo, fuera del tracto)
    out += hp(rng.standard_normal(n), 2800) * burst * 0.04 * np.max(np.abs(out))
    # 'm': boca cerrada, se apagan los agudos y queda el zumbido grave
    if closed.any():
        cl = np.convolve(closed, np.ones(win) / win, "same")
        out = out * (1 - cl) + lp(out, 420, 2) * cl * 2.2
    return out


# ------------------------------------------------------------------ percusión

def env(n, dec):
    return np.exp(-np.arange(n) / SR * dec)


def boots(rng, vol=1.0):
    """Pisada de un pelotón: golpe grave, crujido de grava y muchas suelas no del todo a la vez."""
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    out = np.sin(2 * np.pi * (70 + 30 * np.exp(-t * 40)) * t) * env(n, 26) * 0.8
    for _ in range(10):
        d = int(rng.uniform(0, 0.03) * SR)
        g = bp(rng.standard_normal(n), rng.uniform(600, 1200), rng.uniform(2500, 5000)) * env(n, rng.uniform(35, 60))
        out[d:] += g[: n - d] * rng.uniform(0.08, 0.16)
    return out * vol


def snare(rng, vol=1.0):
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    nz = hp(rng.standard_normal(n), 1800) * env(n, 20)
    tone = np.sin(2 * np.pi * 185 * t) * env(n, 32)
    return (nz * 0.55 + tone * 0.45) * vol


def kick(vol=1.0):
    n = int(0.4 * SR)
    t = np.arange(n) / SR
    f = 46 + 60 * np.exp(-t * 28)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 8) * vol


def place(buf, s, at):
    i = int(at * SR)
    if i >= len(buf) or i < 0:
        return
    j = min(i + len(s), len(buf))
    buf[i:j] += s[: j - i]


def stereo(x, pan):
    l = np.cos((pan + 1) * np.pi / 4)
    r = np.sin((pan + 1) * np.pi / 4)
    return np.stack([x * l, x * r], axis=1)


def reverb(x, secs, mix, damp=5000.0, rng=R):
    n = int(secs * SR)
    t = np.arange(n) / SR
    out = np.zeros((len(x) + n, 2))
    for c in range(2):
        ir = rng.standard_normal(n) * np.exp(-t * 6.9 / secs)
        ir = lp(ir, damp)
        ir[: int(0.015 * SR)] = 0.0
        ir /= np.sqrt(np.sum(ir ** 2))
        size = 1 << int(np.ceil(np.log2(len(x) + n)))
        out[:, c] = np.fft.irfft(np.fft.rfft(x[:, c], size) * np.fft.rfft(ir, size), size)[: len(x) + n] * mix
    out[: len(x)] += x
    return out


# ------------------------------------------------------------------ frases

# Cada frase ocupa un compás (8 corcheas). Sílabas: na, ra, ta, hey, ho, hup, hm; "." es silencio.
FRASES = [
    [("na", 1, "H"), ("ra", 1, "H"), ("ra", 1, "H"), ("ta", 1, "H"), ("ta", 1, "H"), ("ta", 1, "H"), ("ta", 2, "L")],
    [("ta", 1, "H"), ("ta", 1, "H"), ("ta", 1, "H"), ("ta", 1, "H"), ("ta", 1, "M"), ("ta", 1, "M"), ("ho", 2, "L")],
    [("na", 1, "H"), ("ra", 1, "H"), ("ra", 1, "H"), ("ra", 1, "H"), ("hey", 2, "U"), ("ho", 2, "L")],
    [("ho", 2, "H"), ("ho", 2, "H"), ("na", 1, "H"), ("ra", 1, "M"), ("ta", 2, "L")],
    [("ta", 1, "H"), ("ra", 1, "H"), ("ta", 1, "H"), ("ta", 1, "H"), ("ta", 1, "H"), ("ra", 1, "H"), ("ta", 2, "L")],
    [("hm", 2, "H"), ("hm", 1, "H"), ("hm", 1, "H"), ("hm", 1, "M"), ("hm", 1, "M"), ("hm", 2, "L")],
    [("na", 1, "H"), ("ra", 1, "H"), ("na", 1, "H"), ("ra", 1, "H"), ("ta", 1, "M"), ("ta", 1, "M"), ("ta", 2, "L")],
    [("hup", 2, "H"), ("hup", 2, "H"), ("hup", 1, "H"), ("hup", 1, "M"), ("hey", 2, "U")],
]
# versos: (frase de la primera pareja, frase de la segunda pareja)
VERSOS = [(0, 1), (2, 3), (4, 1), (6, 2), (5, 0), (3, 4), (0, 2), (7, 1)]


def call_and_response(line, t_call, total, k):
    """Sargento (una voz, delante y seca) y pelotón (coro de 14 voces, un pelo detrás)."""
    rng = np.random.default_rng(500 + k)
    out = np.zeros((int(total * SR), 2))
    # sargento: algo más agudo y empujado, como quien grita la frase
    ev = build_line(line, t_call, 1.0, rng)
    s = render_voice(ev, total, fscale=0.97, tilt=1.45, rough=0.2, breath=0.05, push=1.1, rng=rng)
    s = np.tanh(s / (np.max(np.abs(s)) + 1e-9) * 1.6)
    out += stereo(s, 0.0) * 0.5
    # pelotón: misma frase un compás después
    voices = []
    for v in range(14):
        sc = rng.normal(1.0, 0.014) * (0.92 if v % 4 == 0 else 1.0)
        ev = build_line(line, t_call + BAR + rng.normal(0.025, 0.018), sc * 0.94, rng)
        x = render_voice(ev, total, fscale=rng.uniform(0.9, 1.02), tilt=rng.uniform(1.55, 1.85),
                         rough=rng.uniform(0.1, 0.25), breath=rng.uniform(0.03, 0.08), push=1.0, rng=rng)
        x /= np.max(np.abs(x)) + 1e-9
        voices.append(stereo(x, rng.uniform(-0.75, 0.75)) * rng.uniform(0.55, 1.0))
    ch = np.sum(voices, axis=0)
    ch /= np.max(np.abs(ch)) + 1e-9
    out += ch * 0.75
    return out


def build_verse(k, out_dir):
    """canto_%02d.ogg: dos parejas de frase (sargento y pelotón) sobre pisadas y tambor."""
    rng = np.random.default_rng(100 + k)
    a, b = VERSOS[k % len(VERSOS)]
    pick = BEAT * 2
    bars = 4
    total = pick + bars * BAR + 1.2
    n = int(total * SR)
    perc = np.zeros(n)
    for bar in range(-1, bars):
        t0 = pick + bar * BAR
        for q in range(4):
            if t0 + q * BEAT >= 0:
                place(perc, boots(rng, 1.0 if q % 2 == 0 else 0.85), t0 + q * BEAT)
        if bar >= 0:
            place(perc, kick(0.55), t0)
            place(perc, snare(rng, 0.35), t0 + BEAT)
            place(perc, snare(rng, 0.35), t0 + 3 * BEAT)
    voc = call_and_response(FRASES[a], pick, total, k * 2)
    voc += call_and_response(FRASES[b], pick + 2 * BAR, total, k * 2 + 1)
    voc = reverb(voc, 1.1, 0.16, rng=rng)[:n]
    mix = voc + stereo(perc, 0.0) * 0.32
    mix = reverb(mix, 0.6, 0.06, damp=3000, rng=rng)[:n]
    fade = int(0.08 * SR)
    mix[:fade] *= np.linspace(0, 1, fade)[:, None]
    fo = int(0.6 * SR)
    mix[-fo:] *= np.linspace(1, 0, fo)[:, None]
    mix /= np.max(np.abs(mix)) + 1e-9
    mix *= 0.9
    name = "canto_%02d" % (k + 1)
    wav = os.path.join(out_dir, "_" + name + ".wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((mix * 32000).astype(np.int16).tobytes())
    ogg = os.path.join(out_dir, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-af", "loudnorm=I=-13:TP=-1.0:LRA=9",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
    os.remove(wav)
    return ogg, total


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    files = []
    for k in range(len(VERSOS)):
        f, d = build_verse(k, out)
        files.append(f)
        print(f, round(d, 2))
    if len(sys.argv) > 2 and sys.argv[2] == "muestra":
        lst = os.path.join(out, "_lista.txt")
        with open(lst, "w") as fh:
            for f in files[:4]:
                fh.write("file '%s'\n" % os.path.abspath(f))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst,
                        "-c:a", "libvorbis", "-q:a", "5", os.path.join(out, "muestra.ogg")], check=True)
        os.remove(lst)
