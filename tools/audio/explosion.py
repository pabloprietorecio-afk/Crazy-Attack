"""Explosión (ronda 10): la explosión de barril de Freedoom (BSD-3) remuestreada, con un golpe
grave sintetizado debajo para que tenga cuerpo en el móvil.

    python3 tools/audio/explosion.py ruta/a/freedoom_ds assets/audio
Después se igualó el volumen al de los demás sonidos (media de unos -12.5 dB con ffmpeg:
volume + alimiter=limit=0.95), que salen unos 12 dB más flojos.
"""
import os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import cadencia as C

ds, out = sys.argv[1], sys.argv[2]
tmp = os.path.join(out, "_tmp_expl")
os.makedirs(tmp, exist_ok=True)


def load_ds(name):
    res = os.path.join(tmp, name + ".wav")
    C.run(["ffmpeg", "-y", "-i", os.path.join(ds, name + ".wav"), "-ar", str(C.SR), "-ac", "1",
           "-af", "lowpass=f=4800", res])
    return C.load(res)


def thump(dur=0.7):
    n = int(dur * C.SR)
    t = np.arange(n) / C.SR
    f = 34 + 60 * np.exp(-t * 14)
    ph = 2 * np.pi * np.cumsum(f) / C.SR
    return (np.sin(ph) * np.exp(-t * 5.5)).astype(np.float32)


def build(src, name, gain_low):
    a = load_ds(src)
    b = thump()
    n = max(len(a), len(b))
    mix = np.zeros(n, np.float32)
    mix[:len(a)] += a
    mix[:len(b)] += b * gain_low
    mix /= np.max(np.abs(mix)) + 1e-6
    chain = "acompressor=threshold=0.15:ratio=4:attack=2:release=150:makeup=2,alimiter=limit=0.95"
    mix = C.fx(mix, tmp, chain, name)
    wav = os.path.join(tmp, name + "_f.wav")
    C.save(mix * 0.95, wav)
    C.run(["ffmpeg", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", os.path.join(out, name + ".ogg")])
    print(name, len(mix) / C.SR)


build("dsbarexp", "explosion", 0.8)
build("dsrlaunc", "bazuca", 0.3)
