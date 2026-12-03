"""Voces del pelotón (ronda 10): gritos de grupo con palabras de verdad, hechos con la voz de
Pico en español (tools/audio/pico.py) repetida en 8-10 voces con distinto tono y un poco
desfasadas, comprimidas y con eco de pasillo. Sustituyen a los gritos de formantes de
tools/gen_audio.py (que no se entendían). Los gritos de dolor salen de los quejidos de
Freedoom (BSD-3, ver assets/audio/LICENCIAS.md) mezclados en grupo.

    python3 tools/audio/voces.py assets/audio [ruta/a/freedoom_ds]
Después se igualó el volumen al de los demás sonidos (media de unos -12.5 dB con ffmpeg:
volume + alimiter=limit=0.95), que salen unos 12 dB más flojos.
"""
import os, subprocess, sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import cadencia as C

GRITOS = {
    "voz_hurra": ("¡Hurra!", 10, (0.95, 1.3), 1.0),
    "voz_yeah": ("¡Toma ya!", 9, (0.95, 1.25), 0.9),
    "voz_oh": ("¡Oh, no!", 8, (0.8, 1.05), 1.15),
    "voz_cuidado": ("¡Cuidado!", 9, (0.95, 1.25), 0.85),
    "voz_victoria": ("¡Victoria! ¡Hurra, hurra!", 12, (0.95, 1.3), 1.0),
}


def shout(text, tmp, voices, prange, stretch, seed):
    a = C.tts(text, tmp)
    rng = np.random.default_rng(seed)
    target = len(a) / C.SR * stretch
    out = []
    for k in range(voices):
        p = rng.uniform(*prange)
        v = C.fit(a, tmp, target * rng.uniform(0.95, 1.05), p, "v%d" % k)
        d = int(rng.uniform(0.0, 0.06) * C.SR)
        out.append(np.concatenate([np.zeros(d, np.float32), v]) * rng.uniform(0.6, 1.0))
    n = max(len(v) for v in out)
    mix = np.zeros(n + C.SR // 2, np.float32)
    for v in out:
        mix[:len(v)] += v
    mix /= np.max(np.abs(mix)) + 1e-6
    chain = ("highpass=f=120,lowpass=f=5000,acompressor=threshold=0.08:ratio=6:attack=4:release=90:makeup=3,"
             "aecho=0.8:0.6:55|95|150:0.3|0.2|0.1,volume=1.2,alimiter=limit=0.92")
    return C.fx(mix, tmp, chain, "mix")


def pain(ds, tmp, seed):
    """Quejidos de varios soldados a la vez (Freedoom: dsplpain, dspdiehi, dsoof)"""
    rng = np.random.default_rng(seed)
    out = []
    for k in range(7):
        src = os.path.join(ds, ["dsplpain.wav", "dspdiehi.wav", "dsoof.wav"][k % 3])
        res = os.path.join(tmp, "p%d.wav" % k)
        C.run(["ffmpeg", "-y", "-i", src, "-ar", str(C.SR), "-ac", "1", res])
        a = C.load(res)
        v = C.fit(a, tmp, len(a) / C.SR * rng.uniform(1.0, 1.25), rng.uniform(0.85, 1.2), "pp%d" % k)
        d = int(rng.uniform(0.0, 0.12) * C.SR)
        out.append(np.concatenate([np.zeros(d, np.float32), v]) * rng.uniform(0.6, 1.0))
    n = max(len(v) for v in out)
    mix = np.zeros(n + C.SR // 2, np.float32)
    for v in out:
        mix[:len(v)] += v
    mix /= np.max(np.abs(mix)) + 1e-6
    chain = "highpass=f=100,lowpass=f=4500,aecho=0.8:0.5:60|110:0.25|0.15,alimiter=limit=0.92"
    return C.fx(mix, tmp, chain, "painmix")


def write(a, out_dir, name):
    tmp_wav = os.path.join(out_dir, "_" + name + ".wav")
    C.save(a * 0.95, tmp_wav)
    C.run(["ffmpeg", "-y", "-i", tmp_wav, "-c:a", "libvorbis", "-q:a", "4", os.path.join(out_dir, name + ".ogg")])
    os.remove(tmp_wav)


if __name__ == "__main__":
    out = sys.argv[1]
    tmp = os.path.join(out, "_tmp_voces")
    os.makedirs(tmp, exist_ok=True)
    for i, (name, (text, n, pr, st)) in enumerate(GRITOS.items()):
        write(shout(text, tmp, n, pr, st, i + 1), out, name)
        print(name)
    if len(sys.argv) > 2:
        write(pain(sys.argv[2], tmp, 9), out, "voz_dolor")
        print("voz_dolor")
