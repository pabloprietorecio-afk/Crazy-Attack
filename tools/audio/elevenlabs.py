"""Sonidos de ElevenLabs que trajo Pablo (ronda 13, 4 dic): rugido del oso jefe, grito de la
muñeca, gruñido de oso pequeño, voz del conejo jefe (4 tomas), soldados con dolor y aviso de
radio. Sustituyen a los que se sintetizaban en tools/gen_audio.py.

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
    roar = trim(get("Giant_zombie_teddy_b_1"))
    save("rugido.ogg", roar, -15.0, fout=0.3)
    save("rugido_corto.ogg", roar[:int(1.5 * SR)], -16.0, fout=0.45)

    # grito de la muñeca poseída (el del cono)
    save("grito_muneca.ogg", trim(get("Creepy_possessed_por_1")), -16.0, fout=0.2)

    # gruñido de oso pequeño: tres tonos para que no suenen todos iguales
    gr = trim(get("Small_zombie_plush_b_4"))
    save("grunido1.ogg", gr, -17.0, fout=0.08)
    save("grunido2.ogg", pitch(gr, 0.86), -17.0, fout=0.08)
    save("grunido3.ogg", pitch(gr, 1.14), -17.0, fout=0.08)

    # tanda de osos: el mismo gruñido muchas veces, a destiempo, con tonos y lados distintos
    rng = np.random.default_rng(13)
    mix = np.zeros((int(5.2 * SR), 2))
    for k in range(9):
        g = pitch(gr, rng.uniform(0.78, 1.2)) * rng.uniform(0.55, 1.0)
        pan = rng.uniform(-0.6, 0.6)
        g = g * np.array([1 - max(pan, 0), 1 + min(pan, 0)])
        at = int((k * 0.48 + rng.uniform(0, 0.25)) * SR)
        end = min(at + len(g), len(mix))
        mix[at:end] += g[:end - at]
    save("osos.ogg", mix, -16.0, fout=0.6)

    # conejo jefe: cuatro tomas
    for k in range(1, 5):
        save("jefe_conejo_%d.ogg" % k, trim(get("Sound_of_Giant_zombi_%d" % k)), -15.0, fout=0.35)

    # soldados con dolor (sustituye a los gritos sacados de Freedoom)
    save("voz_dolor.ogg", trim(get("Group_of_toy_soldier_4")), -12.0, fout=0.1)

    # aviso de radio «¡Cuidado, avión enemigo!»: va primero en cada misión (ver Sfx.say)
    save("voces/pablo_avion_1.ogg", trim(get("Military_radio_voice_2")), -16.0, fout=0.1)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
