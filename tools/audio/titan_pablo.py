"""Sonidos del titán que elige Pablo en Epidemic Sound (6 dic, ronda 2).

    python3 tools/audio/titan_pablo.py assets/audio <carpeta_con_sus_grabaciones>

Pablo los manda como grabaciones de pantalla del móvil (.mp4, audio AAC mono). Aquí se recorta
cada uno, paso alto a 105 Hz (regla del proyecto: sin graves que hagan vibrar el altavoz) y
volumen fijo en LUFS. Van por delante de los provisionales de tools/audio/titan.py, que ya no
pisa estos archivos. Origen y licencia en assets/audio/LICENCIAS.md.
"""
import os, subprocess, sys

out, src = sys.argv[1], sys.argv[2]
tmp = "/tmp/_titan_pablo"
os.makedirs(tmp, exist_ok=True)

# destino: (archivo, inicio s, fin s, entrada s, salida s, LUFS)
TOMAS = {
    # pisada: crece desde 1,4 s y el golpe cae en 3,24 s; se empieza justo antes del golpe para
    # que suene con el pie (el crescendo previo llegaría tarde a cada paso)
    "titan_paso": ("1_paso_gigante.mp4", 3.16, 6.2, 0.02, 1.2, -14.0),
    # regla que se parte: crujido que crece desde 0,7 s y se rompe hacia 1,8-2,3 s
    # puñetazo contra el suelo: la grabación trae un primer golpe flojo en 0,4 s y el bueno en
    # 5,2 s (la grabación se corta en 8,3 s con el sonido aún sonando): se usa el segundo
    "titan_golpe": ("3_punetazo.mp4", 5.17, 6.9, 0.01, 0.7, -14.0),
    # seis rugidos (4_rugido_1..6). El titán usa el más largo y grave (4) al llegar, el 6 (corto
    # y grave) en los rugidos de la pelea y el 1 al caer; los otros quedan para otros puntos
    # del juego (lista en rondas/titanes/pablo_epidemic/RUGIDOS.md)
    "titan_rugido": ("4_rugido_4.mp4", 0.8, 5.35, 0.03, 0.6, -14.0),
    "titan_rugido_corto": ("4_rugido_6.mp4", 0.75, 3.1, 0.03, 0.4, -14.0),
    "titan_rugido_muere": ("4_rugido_1.mp4", 0.75, 3.3, 0.03, 0.5, -14.0),
    "rugido_ep_agudo": ("4_rugido_2.mp4", 0.65, 3.5, 0.03, 0.5, -15.0),
    "rugido_ep_medio": ("4_rugido_3.mp4", 0.5, 2.95, 0.03, 0.4, -15.0),
    "rugido_ep_crece": ("4_rugido_5.mp4", 1.1, 4.1, 0.05, 0.4, -15.0),
    # caída del titán: se alarga a 4,6 s con capas (ver caida())
    "titan_caida": ("caida()", 0.0, 4.6, 0.005, 1.5, -14.0),
    "titan_madera": ("2_wood_crack.mp4", 0.65, 2.75, 0.03, 0.3, -16.0),
}


def run(cmd):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def lufs(path):
    r = subprocess.run(["ffmpeg", "-i", path, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True)
    return float([l for l in r.stderr.splitlines() if l.strip().startswith("I:")][-1].split()[1])


def load(path, a, b):
    import numpy as np
    raw = os.path.join(tmp, "in.raw")
    run(["ffmpeg", "-y", "-ss", str(a), "-t", str(b - a), "-i", path, "-vn", "-ac", "1", "-ar", "44100",
         "-f", "f32le", raw])
    return np.fromfile(raw, dtype="<f4").astype(float)


def caida():
    """Caída del titán. Pablo: «habrá que intentar alargarlo» (su toma dura ~1,2 s y la caída en
    el juego dura 4,4 s). Capas: su golpe; el mismo golpe más grave 0,45 s después (el cuerpo
    y luego los brazos contra el suelo); la cola de su pisada como retumbo de cascotes; y una
    reverberación larga (ruido que decae en 2,8 s) para que se quede sonando en el cuarto."""
    import numpy as np
    import wave
    sr = 44100
    p5, p1 = os.path.join(src, "5_caida.mp4"), os.path.join(src, "1_paso_gigante.mp4")
    if not (os.path.exists(p5) and os.path.exists(p1)):
        print("falta la caída o la pisada")
        return
    hit = load(p5, 0.85, 2.25)
    tail = load(p1, 3.24, 6.2)
    n = int(sr * 4.6)
    y = np.zeros(n)

    def put(x, t, g):
        i = int(t * sr)
        m = min(len(x), n - i)
        y[i:i + m] += x[:m] * g

    put(hit, 0.0, 1.0)
    slow = np.interp(np.arange(0, len(hit), 0.8), np.arange(len(hit)), hit)  # 0,8x: más grave
    put(slow, 0.45, 0.75)
    put(tail, 0.15, 0.6)
    rng = np.random.default_rng(3)
    ir_n = int(sr * 2.8)
    ir = rng.standard_normal(ir_n) * np.exp(-np.arange(ir_n) / (sr * 0.7))
    k = int(sr / 900)  # suaviza la cola (sin agudos de silbido)
    ir = np.convolve(ir, np.ones(k) / k, mode="same")
    ir /= np.sqrt((ir ** 2).sum())
    wet = np.fft.irfft(np.fft.rfft(y, 2 * n) * np.fft.rfft(ir, 2 * n))[:n]
    y = y + wet * (np.max(np.abs(y)) / (np.max(np.abs(wet)) + 1e-9)) * 0.45
    y /= np.max(np.abs(y)) + 1e-9
    w = os.path.join(tmp, "caida_mix.wav")
    with wave.open(w, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sr)
        f.writeframes((y * 0.9 * 32767).astype("<i2").tobytes())
    return w


for name, (f, a, b, fi, fo, target) in TOMAS.items():
    p = caida() if f == "caida()" else os.path.join(src, f)
    if not p or not os.path.exists(p):
        print("falta", p)
        continue
    d = b - a
    f1 = os.path.join(tmp, name + ".wav")
    run(["ffmpeg", "-y", "-ss", str(a), "-t", str(d), "-i", p, "-vn", "-ac", "1", "-ar", "44100", "-af",
         f"highpass=f=105:poles=2,highpass=f=105:poles=2,afade=t=in:d={fi},afade=t=out:st={d - fo}:d={fo}", f1])
    for _ in range(4):
        g = target - lufs(f1)
        f2 = os.path.join(tmp, name + "_g.wav")
        run(["ffmpeg", "-y", "-i", f1, "-af", f"volume={g:.2f}dB,alimiter=limit=0.95:level=false", f2])
        os.replace(f2, f1)
    o = os.path.join(out, name + ".ogg")
    run(["ffmpeg", "-y", "-i", f1, "-c:a", "libvorbis", "-q:a", "6", o])
    print(name, round(d, 2), "s", round(lufs(o), 1), "LUFS")
