"""Sonidos del muñeco de ventrílocuo (7 dic, primero de los siete personajes nuevos de IA).

    python3 tools/audio/ventrilocuo.py [carpeta_destino]

Salen tres archivos en assets/audio/:
- ventri_risa.ogg: risa hueca de madera (vocales graves con la mandíbula castañeteando), al
  entrar el jefe y al quedarse sin vida.
- ventri_dentellada.ogg: la mandíbula suelta castañetea cada vez más rápido y cierra de golpe.
- ventri_mirada.ogg: zumbido que sube mientras el ojo amarillo enfoca, con un temblor metálico.

Son provisionales: cuando Pablo suba los suyos de ElevenLabs (rondas/ia3d_siete/
sonidos_elevenlabs.md) estos se sustituyen, igual que con el oso y la muñeca.

Reglas de volumen del proyecto: nada por debajo de ~110 Hz (hacía vibrar el altavoz del móvil)
y unos -16 LUFS los efectos.
"""
import os
import subprocess
import sys
import wave

import numpy as np

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
TMP = "/tmp/_ventri_audio"
os.makedirs(TMP, exist_ok=True)
rng = np.random.default_rng(11)


def save_wav(x, path):
    x = np.clip(x / (np.max(np.abs(x)) + 1e-9) * 0.9, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def lufs(path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"],
                       capture_output=True, text=True)
    lines = [l for l in r.stderr.splitlines() if l.strip().startswith("I:")]
    return float(lines[-1].split()[1])


def finish(x, name, target=-16.0):
    """Paso alto a 110 Hz y dos pasadas de medida para dejarlo en el volumen del resto."""
    w = os.path.join(TMP, name + ".wav")
    save_wav(x, w)
    f1 = os.path.join(TMP, name + "_f.wav")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-af",
                    "highpass=f=110:poles=2,highpass=f=110:poles=2", f1], check=True)
    for _ in range(2):
        g = target - lufs(f1)
        f2 = os.path.join(TMP, name + "_g.wav")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f1, "-af",
                        "volume=%.2fdB,alimiter=limit=0.95:level=false" % g, f2], check=True)
        os.replace(f2, f1)
    dst = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f1, "-ar", str(SR),
                    "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    print("%-20s %4.2f s  %5.1f LUFS" % (name, len(x) / SR, lufs(dst)))


def place(buf, sig, t0):
    i = int(t0 * SR)
    n = min(len(sig), len(buf) - i)
    if n > 0:
        buf[i:i + n] += sig[:n]


def reson(x, f, bw):
    """Un formante: resonador de dos polos."""
    r = np.exp(-np.pi * bw / SR)
    th = 2 * np.pi * f / SR
    a1, a2 = -2 * r * np.cos(th), r * r
    g = 1 - 2 * r * np.cos(th) + r * r
    y = np.zeros(len(x))
    z1 = z2 = 0.0
    for i in range(len(x)):
        v = g * x[i] - a1 * z1 - a2 * z2
        y[i] = v
        z2, z1 = z1, v
    return y


def clack(f0, vel=1.0, dur=0.07):
    """Mandíbula de madera que cierra: chasquido seco y un tono hueco que se apaga."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    click = rng.standard_normal(n) * np.exp(-t * 620)
    click = reson(click, f0 * 2.2, 900)
    body = (np.sin(2 * np.pi * f0 * t) * np.exp(-t * 85)
            + 0.45 * np.sin(2 * np.pi * f0 * 2.63 * t) * np.exp(-t * 130)
            + 0.25 * np.sin(2 * np.pi * f0 * 4.1 * t) * np.exp(-t * 200))
    return (click * 1.2 + body * 0.8) * vel


def laugh(f0=112.0):
    """«je-je-je» grave y hueco: pulsos glotales por un par de formantes de madera."""
    syl = [0.16, 0.15, 0.15, 0.2, 0.26]
    out = np.zeros(int(2.0 * SR))
    tt = 0.12
    for k, d in enumerate(syl):
        n = int(d * SR)
        t = np.arange(n) / SR
        f = f0 * (1.0 - 0.06 * k) * np.linspace(1.12, 0.88, n)
        ph = 2 * np.pi * np.cumsum(f) / SR
        src = sum(np.sin(ph * h) / h ** 0.9 for h in range(1, 14))
        src += 0.3 * np.sign(np.sin(ph))          # aspereza de muñeco
        env = np.clip(t / 0.012, 0, 1) * np.exp(-t * 7.0)
        v = reson(src * env, 540, 130) + 0.6 * reson(src * env, 1180, 170) + 0.3 * reson(src * env, 2500, 240)
        place(out, v * (0.9 - 0.08 * k), tt)
        place(out, clack(430, 0.5), tt + d * 0.72)   # la mandíbula acompaña cada sílaba
        tt += d + 0.03
    return out


def render_risa():
    x = laugh()
    # eco de madera hueca
    e = np.zeros(len(x) + int(0.5 * SR))
    e[:len(x)] = x
    for d, g in [(0.13, 0.3), (0.27, 0.15), (0.41, 0.07)]:
        place(e, x * g, d)
    finish(e, "ventri_risa")


def render_dentellada():
    """Castañeteo que acelera (1 s) y cierre de golpe."""
    dur = 1.35
    out = np.zeros(int(dur * SR) + SR // 2)
    tt = 0.02
    rate = 7.0
    while tt < 0.95:
        out_vel = 0.45 + 0.5 * (tt / 0.95)
        place(out, clack(rng.uniform(400, 470), out_vel), tt)
        tt += 1.0 / rate
        rate = min(rate * 1.16, 26.0)
    # el mordisco: golpe grande con astillado
    place(out, clack(300, 1.0, 0.22) * 1.6, 1.0)
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    crunch = reson(rng.standard_normal(n) * np.exp(-t * 26), 900, 1400) * 0.8
    crunch += reson(rng.standard_normal(n) * np.exp(-t * 15), 320, 260) * 0.5
    place(out, crunch, 1.0)
    finish(out, "ventri_dentellada")


def render_mirada():
    """Zumbido que sube mientras el ojo enfoca, con temblor metálico y chispitas."""
    dur = 1.5
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = 210 * (4.2 ** (t / dur))
    vib = 1 + 0.035 * np.sin(2 * np.pi * (5 + 14 * t) * t)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    tone = np.sin(ph) * 0.55 + np.sin(ph * 2.01) * 0.3 + np.sin(ph * 3.02) * 0.12
    trem = 0.7 + 0.3 * np.sin(2 * np.pi * (7 + 22 * t) * t)
    sparkle = rng.standard_normal(n) * (rng.random(n) < 0.0035) * 2.5
    sparkle = reson(sparkle, 6200, 2500)
    env = np.clip(t / 0.06, 0, 1) * np.clip((dur - t) / 0.12, 0, 1) * (0.45 + 0.55 * t / dur)
    finish((tone * trem + sparkle * t) * env, "ventri_mirada", -18.0)


if __name__ == "__main__":
    render_risa()
    render_dentellada()
    render_mirada()
