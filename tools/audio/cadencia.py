"""Canto de marcha de llamada y respuesta (el sargento canta un verso y el pelotón lo repite)
con letra propia sobre juguetes, voz de Pico en español procesada con ffmpeg (rubberband) y
tambor de marcha sintetizado. Escribe un .ogg por cadencia.

    python3 cadencia.py salida_dir
"""
import os, subprocess, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import pico

SR = 22050
BPM = 112.0
BEAT = 60.0 / BPM
BAR = BEAT * 4

CADENCIAS = {
    "cadencia1": [
        "¡Soldaditos de plástico!",
        "¡Verdes, duros y valientes!",
        "¡Ni un peluche pasará!",
        "¡Por la casa, a marchar!",
    ],
    "cadencia2": [
        "¡Del pasillo a la cocina!",
        "¡No hay peluche que resista!",
        "¡Si la muñeca chilla!",
        "¡Más fuerte canta el pelotón!",
    ],
}
CUENTA = ("¡Un, dos!", "¡Tres, cuatro!")


def run(cmd):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def load(path):
    w = wave.open(path)
    sr = w.getframerate()
    a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    if w.getnchannels() == 2:
        a = a.reshape(-1, 2).mean(axis=1)
    assert sr == SR, sr
    return a


def trim(a, thr=0.02):
    idx = np.where(np.abs(a) > thr)[0]
    if len(idx) == 0:
        return a
    return a[max(idx[0] - 200, 0): idx[-1] + 400]


def tts(text, tmp):
    raw = os.path.join(tmp, "raw.wav")
    pico.say(text, raw)
    out = os.path.join(tmp, "tts.wav")
    run(["ffmpeg", "-y", "-i", raw, "-ar", str(SR), "-ac", "1", out])
    return trim(load(out))


def fx(a, tmp, chain, name):
    src = os.path.join(tmp, name + "_in.wav")
    dst = os.path.join(tmp, name + "_out.wav")
    save(a, src)
    run(["ffmpeg", "-y", "-i", src, "-af", chain, "-ar", str(SR), "-ac", "1", dst])
    return load(dst)


def save(a, path):
    b = np.clip(a, -1.0, 1.0)
    w = wave.open(path, "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((b * 32000).astype(np.int16).tobytes())
    w.close()


def fit(a, tmp, target, pitch, name):
    """Estira o encoge el verso hasta 'target' segundos y cambia el tono (sin cambiar el ritmo)."""
    tempo = (len(a) / SR) / target
    tempo = min(max(tempo, 0.5), 2.0)
    chain = "rubberband=tempo=%.4f:pitch=%.4f:formant=preserved" % (tempo, pitch)
    return fx(a, tmp, chain, name)


def sergeant(a, tmp, target):
    b = fit(a, tmp, target, 0.9, "sarg")
    # voz de mando: más grave, comprimida y algo rota, en un pasillo
    chain = ("highpass=f=140,acompressor=threshold=0.08:ratio=6:attack=5:release=80:makeup=3,"
             "volume=1.6,alimiter=limit=0.9,aecho=0.8:0.6:45|80:0.22|0.12")
    return fx(b, tmp, chain, "sarg2")


def platoon(a, tmp, target, seed):
    rng = np.random.default_rng(seed)
    voices = []
    for k, p in enumerate([0.8, 0.86, 0.9, 0.95, 1.0, 1.06, 0.84, 0.92]):
        v = fit(a, tmp, target * rng.uniform(0.97, 1.03), p, "pel%d" % k)
        d = int(rng.uniform(0.0, 0.05) * SR)
        voices.append(np.concatenate([np.zeros(d, np.float32), v]) * rng.uniform(0.7, 1.0))
    n = max(len(v) for v in voices)
    mix = np.zeros(n, np.float32)
    for v in voices:
        mix[:len(v)] += v
    mix /= np.max(np.abs(mix)) + 1e-6
    chain = ("highpass=f=110,lowpass=f=4200,acompressor=threshold=0.1:ratio=4:attack=8:release=120:makeup=2,"
             "aecho=0.8:0.7:60|110|170:0.3|0.2|0.12,volume=1.1,alimiter=limit=0.9")
    return fx(mix, tmp, chain, "pel_mix")


# ---- tambor de marcha y pisadas (sintetizados)

def env(n, dec):
    t = np.arange(n) / SR
    return np.exp(-t * dec)


def snare(rng, vol=1.0):
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    noise = rng.uniform(-1, 1, n)
    # ruido filtrado a mano (diferencia = paso alto) y tono del parche
    hp = np.concatenate([[0], np.diff(noise)]) * 0.6
    tone = np.sin(2 * np.pi * 190 * t) * env(n, 30)
    return (hp * env(n, 22) + 0.5 * tone) * 0.55 * vol


def kick(vol=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 48 + 70 * np.exp(-t * 30)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * env(n, 9) * 0.9 * vol


def boots(rng, vol=1.0):
    # pisada de muchas botas: golpe grave y arenilla
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    thump = np.sin(2 * np.pi * 85 * t) * env(n, 28)
    grit = rng.uniform(-1, 1, n) * env(n, 40) * 0.35
    lp = np.convolve(grit, np.ones(6) / 6, mode="same")
    return (thump * 0.7 + lp) * 0.6 * vol


def place(buf, s, at):
    i = int(at * SR)
    if i >= len(buf):
        return
    j = min(i + len(s), len(buf))
    buf[i:j] += s[: j - i]


def drums(bars, rng):
    n = int(bars * BAR * SR) + SR
    buf = np.zeros(n, np.float32)
    for b in range(bars):
        t0 = b * BAR
        for k in range(4):
            place(buf, boots(rng, 0.9 if k % 2 == 0 else 0.75), t0 + k * BEAT)
        place(buf, kick(), t0)
        place(buf, kick(0.7), t0 + 2 * BEAT)
        place(buf, snare(rng, 0.8), t0 + BEAT)
        place(buf, snare(rng, 0.8), t0 + 3 * BEAT)
        # redoble corto al final de cada pareja de compases
        if b % 2 == 1:
            for r in range(4):
                place(buf, snare(rng, 0.35 + 0.1 * r), t0 + 3.5 * BEAT + r * BEAT / 8)
    return buf


def build(name, lines, out_dir):
    tmp = os.path.join(out_dir, "_tmp_" + name)
    os.makedirs(tmp, exist_ok=True)
    rng = np.random.default_rng(len(name) * 7 + 3)
    pairs = list(lines) + [None]
    bars = len(pairs) * 2 + 1
    mix = drums(bars, rng)
    voc = np.zeros_like(mix)
    line_t = BEAT * 2.9
    for i, line in enumerate(pairs):
        t_call = (1 + i * 2) * BAR + BEAT * 0.05
        if line is None:
            # cuenta final: el sargento "¡un, dos!" y el pelotón "¡tres, cuatro!"
            a = tts(CUENTA[0], tmp)
            place(voc, sergeant(a, tmp, BEAT * 1.6) * 0.95, t_call)
            b = tts(CUENTA[1], tmp)
            place(voc, platoon(b, tmp, BEAT * 1.8, i) * 1.0, t_call + BAR)
            continue
        a = tts(line, tmp)
        place(voc, sergeant(a, tmp, line_t) * 0.95, t_call)
        place(voc, platoon(a, tmp, line_t, i) * 1.0, t_call + BAR)
    mix = mix * 0.55 + voc
    # entrada y salida suaves
    fade = int(0.4 * SR)
    mix[:fade] *= np.linspace(0, 1, fade)
    mix[-fade:] *= np.linspace(1, 0, fade)
    mix /= np.max(np.abs(mix)) + 1e-6
    mix *= 0.9
    wav = os.path.join(tmp, name + ".wav")
    save(mix, wav)
    ogg = os.path.join(out_dir, name + ".ogg")
    run(["ffmpeg", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg])
    return ogg, len(mix) / SR


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name, lines in CADENCIAS.items():
        print(build(name, lines, out))
