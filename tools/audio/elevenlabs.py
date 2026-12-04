"""Sonidos de ElevenLabs que trajo Pablo (ronda 13, 4 dic): rugido del oso jefe, grito de la
muñeca, gruñido de oso pequeño, voz del conejo jefe (4 tomas), soldados con dolor y aviso de
radio. Sustituyen a los que se sintetizaban en tools/gen_audio.py (que siguen en
assets/audio/antes/ para el interruptor de la pausa).

Pablo los encontró demasiado realistas para un juego de dibujos animados: salvo el aviso de
radio, todos pasan por toon(): más agudos, más cortos, con un temblor y el tono doblado al
empezar y al acabar, y con menos cuerpo.

A todos les quita los graves por debajo de ~110 Hz (los que hacían vibrar el altavoz del móvil),
les recorta el silencio y los deja a una sonoridad fija con un limitador, para que ninguno
sature.

Uso: python3 tools/audio/elevenlabs.py <carpeta con los .wav de Pablo>
Los .wav se llaman como los descargó Pablo (p. ej. «Giant_zombie_teddy_b_1.wav»).
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy.signal import butter, resample_poly, sosfiltfilt

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
HP = butter(4, 110.0, "highpass", fs=SR, output="sos")
TOY = butter(2, 190.0, "highpass", fs=SR, output="sos")


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "2", "-ar", str(SR),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)


def trim(x, floor_db=-40.0, pre=0.02):
    """Quita el silencio del principio y del final (lo que queda 40 dB por debajo del pico)."""
    m = np.abs(x).max(axis=1)
    fr = int(SR * 0.01)
    n = len(m) // fr
    env = np.array([m[i * fr:(i + 1) * fr].max() for i in range(n)])
    thr = env.max() * 10 ** (floor_db / 20)
    on = np.nonzero(env > thr)[0]
    a = max(int(on[0] * fr - pre * SR), 0)
    b = min(int((on[-1] + 1) * fr + 0.03 * SR), len(x))
    return x[a:b]


def fades(x, fin=0.005, fout=0.12):
    x = x.copy()
    a = int(fin * SR)
    b = min(int(fout * SR), len(x) // 2)
    if a:
        x[:a] *= np.linspace(0, 1, a)[:, None]
    if b:
        x[-b:] *= (np.cos(np.linspace(0, np.pi / 2, b)) ** 2)[:, None]
    return x


def pitch(x, f):
    """Sube o baja el tono (y la duración) remuestreando, como el pitch_scale de Godot."""
    up, down = int(round(1000 / f)), 1000
    return resample_poly(x, up, down, axis=0)


def warp(x, base, vib=0.0, vib_hz=7.0, start=1.0, start_t=0.2, end=1.0, end_t=0.4):
    """Cinta a velocidad variable (como un dibujo animado): «base» sube el tono y acorta el
    sonido; «vib» lo hace temblar; «start» y «end» doblan el tono al empezar y al acabar."""
    n_out = int(len(x) / (base * min(start, end, 1.0) * (1 - vib)) + SR)
    t = np.arange(n_out) / SR
    dur = len(x) / SR / base
    r = base * (1 + vib * np.sin(2 * np.pi * vib_hz * t))
    r *= 1 + (start - 1) * np.clip(1 - t / start_t, 0, 1)
    r *= 1 + (end - 1) * np.clip((t - (dur - end_t)) / end_t, 0, 1)
    pos = np.concatenate([[0.0], np.cumsum(r[:-1])])
    pos = pos[pos < len(x) - 1]
    i = np.arange(len(x))
    return np.stack([np.interp(pos, i, x[:, c]) for c in range(x.shape[1])], axis=1)


def toon(x, base, cut, **kw):
    """Versión de dibujos animados (Pablo, 4 dic: «demasiado realista, se pierde el rollo
    cartoon»): más aguda, más corta y exagerada, con menos cuerpo (suena a juguete)."""
    y = warp(x, base, **kw)
    y = sosfiltfilt(TOY, y, axis=0)
    return y[:int(cut * SR)]


def lufs_of(path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128",
                        "-f", "null", "-"], capture_output=True, text=True)
    for line in r.stderr.splitlines()[::-1]:
        if line.strip().startswith("I:"):
            return float(line.split()[1])
    return None


def save(name, x, lufs, fout=0.12):
    x = sosfiltfilt(HP, x, axis=0)
    x = fades(x, fout=fout)
    dst = os.path.join(OUT, name)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        tmp = os.path.join(td, "a.wav")
        pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
        with wave.open(tmp, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        cur = lufs_of(tmp)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-af",
                        "volume=%.2fdB,alimiter=limit=0.7:level=disabled" % (lufs - cur),
                        "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    print("   %-28s %.2f s  %.1f -> %.1f LUFS" % (name, len(x) / SR, cur, lufs_of(dst)))


def main(src):
    def get(stem):
        for f in sorted(os.listdir(src)):
            if f.startswith(stem) and f.endswith(".wav"):
                return load(os.path.join(src, f))
        raise SystemExit("falta %s*.wav en %s" % (stem, src))

    # oso jefe: rugido entero (oso grande, jefe, gigantes) y uno corto (furia, relevos, muertes)
    roar = toon(trim(get("Giant_zombie_teddy_b_1")), 1.22, 1.9, vib=0.035, vib_hz=6.5,
                start=1.12, start_t=0.25, end=0.8, end_t=0.45)
    save("rugido.ogg", roar, -15.0, fout=0.35)
    save("rugido_corto.ogg", roar[:int(1.1 * SR)], -16.0, fout=0.35)

    # grito de la muñeca poseída (el del cono): tiembla como una caja de música rota
    save("grito_muneca.ogg", toon(trim(get("Creepy_possessed_por_1")), 1.12, 1.4, vib=0.06,
                                  vib_hz=8.0, end=0.85, end_t=0.35), -16.0, fout=0.2)

    # gruñido de oso pequeño: tres tonos para que no suenen todos iguales
    raw = trim(get("Small_zombie_plush_b_4"))
    gr = toon(raw, 1.25, 0.8, vib=0.05, vib_hz=9.0, start=1.1, start_t=0.12)
    save("grunido1.ogg", gr, -17.0, fout=0.08)
    save("grunido2.ogg", toon(raw, 1.12, 0.9, vib=0.05, vib_hz=8.0, end=0.85, end_t=0.25), -17.0, fout=0.08)
    save("grunido3.ogg", toon(raw, 1.42, 0.7, vib=0.06, vib_hz=10.0, start=1.15, start_t=0.1), -17.0, fout=0.08)

    # tanda de osos: el mismo gruñido muchas veces, a destiempo, con tonos y lados distintos
    rng = np.random.default_rng(13)
    mix = np.zeros((int(4.6 * SR), 2))
    for k in range(9):
        g = toon(raw, rng.uniform(1.05, 1.5), 1.0, vib=0.05, vib_hz=rng.uniform(7, 11)) * rng.uniform(0.55, 1.0)
        pan = rng.uniform(-0.6, 0.6)
        g = g * np.array([1 - max(pan, 0), 1 + min(pan, 0)])
        at = int((k * 0.42 + rng.uniform(0, 0.22)) * SR)
        end = min(at + len(g), len(mix))
        mix[at:end] += g[:end - at]
    save("osos.ogg", mix, -16.0, fout=0.6)

    # conejo jefe: cuatro tomas
    for k in range(1, 5):
        b = toon(trim(get("Sound_of_Giant_zombi_%d" % k)), 1.25, 1.7, vib=0.04, vib_hz=7.0,
                 start=1.1, start_t=0.2, end=0.82, end_t=0.4)
        save("jefe_conejo_%d.ogg" % k, b, -15.0, fout=0.35)

    # soldados con dolor (sustituye a los gritos sacados de Freedoom): soldaditos de juguete
    save("voz_dolor.ogg", toon(trim(get("Group_of_toy_soldier_4")), 1.15, 0.9, end=0.9, end_t=0.3),
         -12.0, fout=0.1)

    # aviso de radio «¡Cuidado, avión enemigo!»: va primero en cada misión (ver Sfx.say)
    save("voces/pablo_avion_1.ogg", trim(get("Military_radio_voice_2")), -16.0, fout=0.1)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
