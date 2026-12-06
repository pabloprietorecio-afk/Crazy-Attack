"""Sonidos del titán (6 dic): pisada que retumba, golpe del puño, regla que se parte, bloque que
cae, caída del titán, rugido profundo, retumbo lejano, carga y lanzamiento.

    python3 tools/audio/titan.py assets/audio [carpeta_freedoom_ds]

Ronda 2 (Pablo: «los pasos suenan falsos, estamos abusando del mismo sonido de disparo para
todo»): pisada, golpe, madera, bloque y caída parten de grabaciones de Freedoom (BSD, ver
assets/audio/LICENCIAS.md: dshoof, dsdorcls, dsbdcls, dspunch, dsstnmov), sacadas del WAD de
freedoom2 a .wav (carpeta_freedoom_ds), ya no de la explosión de los cañonazos. Son provisionales:
Pablo va a generar los definitivos en ElevenLabs.

Regla de volumen del proyecto: sin graves por debajo de ~110 Hz (hacían vibrar el altavoz del
móvil) y unos -15 LUFS. El peso de la pisada sale de la saturación de 120-250 Hz, del crujido de
madera y de la cola de cascotes, no de subgraves.
"""
import os, subprocess, sys
import numpy as np

SR = 44100
out = sys.argv[1]
fd = sys.argv[2] if len(sys.argv) > 2 else None
tmp = os.path.join("/tmp", "_titan_audio")
os.makedirs(tmp, exist_ok=True)
rng = np.random.default_rng(7)


def run(cmd):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def save_wav(x, path):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype("<i2").tobytes()
    import wave
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def load(path):
    raw = os.path.join(tmp, "in.raw")
    run(["ffmpeg", "-y", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", raw])
    return np.fromfile(raw, dtype="<f4")


def lufs(path):
    r = subprocess.run(["ffmpeg", "-i", path, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True)
    lines = [l for l in r.stderr.splitlines() if l.strip().startswith("I:")]
    return float(lines[-1].split()[1])


# los que ya son de Pablo (Epidemic Sound, tools/audio/titan_pablo.py): este script no los pisa
DE_PABLO = {"titan_paso", "titan_madera", "titan_golpe", "titan_rugido", "titan_caida"}


def finish(x, name, target=-15.0, extra=""):
    if name in DE_PABLO and os.path.exists(os.path.join(out, name + ".ogg")):
        print(name, "es de Pablo, no se toca")
        return
    # dos pasadas: filtros, se mide el volumen (ebur128) y se sube o baja hasta el objetivo con
    # un limitador (loudnorm de una pasada se queda corto con golpes tan breves)
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.9
    w = os.path.join(tmp, name + ".wav")
    save_wav(x, w)
    chain = "highpass=f=105:poles=2,highpass=f=105:poles=2" + ("," + extra if extra else "")
    f1 = os.path.join(tmp, name + "_f.wav")
    run(["ffmpeg", "-y", "-i", w, "-af", chain, f1])
    for _ in range(2):
        g = target - lufs(f1)
        f2 = os.path.join(tmp, name + "_g.wav")
        run(["ffmpeg", "-y", "-i", f1, "-af", f"volume={g:.2f}dB,alimiter=limit=0.95:level=false", f2])
        os.replace(f2, f1)
    run(["ffmpeg", "-y", "-i", f1, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5", os.path.join(out, name + ".ogg")])
    print(name, round(len(x) / SR, 2), "s", round(lufs(os.path.join(out, name + ".ogg")), 1), "LUFS")


def env(n, a, d):
    t = np.arange(n) / SR
    return np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-t / d)


def noise(n):
    return rng.standard_normal(n).astype(np.float32)


def onepole(x, fc, hp=False):
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return x - y if hp else y


def band(x, lo, hi):
    return onepole(onepole(x, hi), lo, hp=True)


def paso():
    n = int(2.4 * SR)
    t = np.arange(n) / SR
    # cuerpo: barrido 210 -> 115 Hz saturado (en el móvil suena gordo sin subgraves)
    f = 115 + 95 * np.exp(-t * 9)
    body = np.tanh(2.6 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * env(n, 0.004, 0.32)
    # golpe: crujido de madera (ruido 600-3000 Hz muy corto)
    crack = band(noise(n), 500, 3200) * env(n, 0.001, 0.035) * 1.4
    # retumbo: ruido de 120-450 Hz que tarda en apagarse
    rumble = band(noise(n), 120, 450) * env(n, 0.03, 0.7) * 0.9
    # cascotes: golpecitos sueltos durante el primer segundo
    deb = np.zeros(n, np.float32)
    for k in range(26):
        p = int(SR * (0.08 + rng.random() ** 1.6 * 1.3))
        ln = int(SR * 0.03)
        if p + ln < n:
            deb[p:p + ln] += band(noise(ln), 900, 4000) * env(ln, 0.0005, 0.008) * (0.5 * rng.random() + 0.1) * np.exp(-p / SR * 1.5)
    x = body * 1.0 + crack + rumble + deb * 0.7
    finish(x, "titan_paso", -14.0, "aecho=0.8:0.5:90|210:0.35|0.22")


def golpe():
    ex = load("assets/audio/explosion.ogg")
    raw = os.path.join(tmp, "golpe_src.wav")
    save_wav(ex / (np.max(np.abs(ex)) + 1e-9) * 0.9, raw)
    low = os.path.join(tmp, "golpe_low.wav")
    run(["ffmpeg", "-y", "-i", raw, "-af", f"asetrate={int(SR*0.72)},aresample={SR}", low])
    a = load(low)
    n = int(2.0 * SR)
    t = np.arange(n) / SR
    f = 120 + 120 * np.exp(-t * 12)
    body = np.tanh(3.0 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * env(n, 0.002, 0.25)
    x = np.zeros(n, np.float32)
    x[:min(n, len(a))] += a[:n] * 0.9
    x += body * 0.8 + band(noise(n), 700, 3500) * env(n, 0.0008, 0.05)
    finish(x, "titan_golpe", -14.0)


def rugido():
    r = load("assets/audio/rugido.ogg")
    src = os.path.join(tmp, "rug_src.wav")
    save_wav(r / (np.max(np.abs(r)) + 1e-9) * 0.9, src)
    parts = []
    for k, rate in enumerate([0.66, 0.8]):
        o = os.path.join(tmp, f"rug_{k}.wav")
        run(["ffmpeg", "-y", "-i", src, "-af", f"asetrate={int(SR*rate)},aresample={SR}", o])
        parts.append(load(o))
    n = max(len(p) for p in parts) + int(0.6 * SR)
    x = np.zeros(n, np.float32)
    x[:len(parts[0])] += parts[0]
    x[int(0.03 * SR):int(0.03 * SR) + len(parts[1])] += parts[1] * 0.55
    # aliento ronco por debajo
    x += band(noise(n), 150, 900) * env(n, 0.3, 1.6) * 0.15
    finish(x, "titan_rugido", -14.0, "aecho=0.8:0.6:120|260:0.3|0.2")


def retumbo():
    n = int(3.5 * SR)
    t = np.arange(n) / SR
    x = band(noise(n), 110, 380) * (0.4 + 0.6 * np.sin(np.pi * t / 3.5)) * (0.7 + 0.3 * np.sin(2 * np.pi * 3.3 * t))
    # dos golpes lejanos y sordos
    for p in (0.4, 1.6):
        i = int(p * SR)
        m = n - i
        f = 110 + 60 * np.exp(-np.arange(m) / SR * 8)
        x[i:] += np.tanh(2.0 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * env(m, 0.01, 0.4) * 0.8
    finish(x, "titan_retumbo", -18.0)


def carga():
    g = load("assets/audio/grunido2.ogg")
    src = os.path.join(tmp, "car_src.wav")
    save_wav(g / (np.max(np.abs(g)) + 1e-9) * 0.9, src)
    o = os.path.join(tmp, "car_low.wav")
    run(["ffmpeg", "-y", "-i", src, "-af", f"asetrate={int(SR*0.62)},aresample={SR}", o])
    a = load(o)
    a = a * np.linspace(0.5, 1.0, len(a))
    finish(a, "titan_carga", -16.0)


def lanza():
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    w = np.zeros(n, np.float32)
    nz = noise(n)
    # silbido de aire que baja: suma de bandas que se mueven
    for lo, hi in ((300, 900), (600, 1800)):
        w += band(nz, lo, hi)
    x = w * np.sin(np.pi * np.clip(t / 0.9, 0, 1)) ** 2
    finish(x, "titan_lanza", -17.0)


def fdload(name, rate=1.0):
    """Muestra de Freedoom remuestreada (rate < 1 = más grave y más lenta)"""
    src = os.path.join(fd, name + ".wav")
    o = os.path.join(tmp, f"fd_{name}_{rate}.wav")
    run(["ffmpeg", "-y", "-i", src, "-af", f"aresample={SR},asetrate={int(SR*rate)},aresample={SR}", "-ac", "1", o])
    a = load(o)
    return a / (np.max(np.abs(a)) + 1e-9)


def mix(n, *parts):
    x = np.zeros(n, np.float32)
    for a, g, at in parts:
        i = int(at * SR)
        ln = min(len(a), n - i)
        if ln > 0:
            x[i:i + ln] += a[:ln] * g
    return x


def splinters(n, count, t0, t1, seed):
    r = np.random.default_rng(seed)
    x = np.zeros(n, np.float32)
    for k in range(count):
        p = int(SR * (t0 + (t1 - t0) * r.random() ** 1.4))
        ln = int(SR * 0.05)
        if p + ln < n:
            x[p:p + ln] += band(noise(ln), 1200, 6000) * env(ln, 0.0003, 0.006 + 0.01 * r.random()) * (0.3 + r.random())
    return x


def paso_fd():
    # pezuña de Freedoom muy grave (cuerpo) + portazo grave (retumbo de madera) + cascotes
    n = int(2.6 * SR)
    hoof = fdload("dshoof", 0.55)
    door = fdload("dsdorcls", 0.5)
    t = np.arange(n) / SR
    rumble = band(noise(n), 110, 420) * env(n, 0.02, 0.8) * 0.5
    deb = splinters(n, 22, 0.1, 1.3, 3)
    x = mix(n, (hoof, 1.0, 0.0), (door, 0.55, 0.01)) + rumble + deb * 0.35
    finish(x, "titan_paso", -14.0, "aecho=0.8:0.45:110|260:0.3|0.18")


def golpe_fd():
    # puñetazo contra la regla: golpe grave + crujido de madera que se raja, sin explosión
    n = int(2.2 * SR)
    hit = fdload("dsbdcls", 0.55)
    punch = fdload("dspunch", 0.5)
    hoof = fdload("dshoof", 0.6)
    crack = band(noise(n), 700, 4500) * env(n, 0.0005, 0.09) * 0.9
    x = mix(n, (hit, 0.8, 0.0), (punch, 0.9, 0.0), (hoof, 0.7, 0.01)) + crack + splinters(n, 30, 0.05, 1.0, 5) * 0.5
    finish(x, "titan_golpe", -14.0, "aecho=0.8:0.4:90|200:0.25|0.15")


def madera_fd():
    # la regla se parte: chasquido seco, astillas y el trozo que cae
    n = int(2.0 * SR)
    crack = band(noise(n), 900, 5000) * env(n, 0.0004, 0.05)
    crack2 = band(noise(n), 600, 3000) * env(n, 0.0004, 0.08)
    stone = fdload("dsstnmov", 0.6)
    door = fdload("dsdorcls", 0.75)
    x = mix(n, (crack, 1.0, 0.0), (crack2, 0.8, 0.09), (stone, 0.6, 0.05), (door, 0.45, 0.35)) + splinters(n, 40, 0.0, 1.2, 9) * 0.6
    finish(x, "titan_madera", -16.0)


def bloque_fd():
    # bloque de juguete enorme que cae: golpe hueco de madera y rebote
    n = int(1.4 * SR)
    hit = fdload("dsbdcls", 0.7)
    punch = fdload("dspunch", 0.6)
    x = mix(n, (hit, 1.0, 0.0), (punch, 0.8, 0.0), (punch, 0.35, 0.28)) + splinters(n, 12, 0.02, 0.6, 11) * 0.4
    finish(x, "titan_bloque", -16.0)


def caida_fd():
    # el titán se desploma: dos golpes enormes encadenados y un retumbo largo
    n = int(4.0 * SR)
    hoof = fdload("dshoof", 0.42)
    door = fdload("dsdorcls", 0.38)
    rumble = band(noise(n), 110, 380) * env(n, 0.05, 1.4) * 0.8
    x = mix(n, (hoof, 1.0, 0.0), (door, 0.8, 0.02), (hoof, 0.6, 0.22)) + rumble + splinters(n, 50, 0.1, 2.5, 13) * 0.4
    finish(x, "titan_caida", -13.5, "aecho=0.8:0.5:140|320:0.35|0.22")


if fd:
    for fn in (paso_fd, golpe_fd, madera_fd, bloque_fd, caida_fd, rugido, retumbo, carga, lanza):
        fn()
else:
    for fn in (paso, golpe, rugido, retumbo, carga, lanza):
        fn()
