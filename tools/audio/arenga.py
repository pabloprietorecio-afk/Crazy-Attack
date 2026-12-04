#!/usr/bin/env python3
"""Arengas del sargento con el «¡hurra!» del pelotón (ronda 13, provisional en lugar del canto).

Pablo pidió, mientras busca una grabación de cadencia militar, que en los tramos tranquilos el
sargento hable con la voz de A Tank Story II y el pelotón conteste «¡hurra!» (el de siempre,
assets/audio/voz_hurra.ogg). Cada arenga se guarda como assets/audio/canto_NN.ogg, así que el
juego la toca con el mismo sistema que los versos del canto.

Dos modos:

    python3 tools/audio/arenga.py provisional RUTA_A_TANK_STORY_II
        Usa la frase «¡Todos conmigo!» (voz «em_alex» de Kokoro), recortada del clip
        assets/voice/follow_on.ogg de A Tank Story II («¡Todos conmigo! Recibido, os seguimos.»).

    pip install kokoro-onnx soundfile
    python3 tools/audio/arenga.py kokoro kokoro-v1.0.onnx voices-v1.0.bin
        Genera con Kokoro las frases de FRASES (voz «em_alex», la misma de A Tank Story II, con
        el mismo efecto de radio) y monta las arengas. Necesita los archivos del modelo de
        Kokoro, que desde la nube de Claude no se pueden descargar: se ejecuta en un PC.
"""
import os
import subprocess
import sys
import tempfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
HURRA = os.path.join(ROOT, "voz_hurra.ogg")

# Frases de Pablo (4 dic 2026). Se pueden añadir más: cada una sale como un canto_NN.ogg.
FRASES = [
    "¡Adelante, mis valientes! ¡No hay peluche que se nos resista!",
]
VOZ = "em_alex"
SPEED = 1.0

# Efecto de radio de A Tank Story II (tools/voice_gen/voices_commands.py), igual que allí
RADIO = (
    "[0]aresample=22050,highpass=f=350,lowpass=f=3000,acompressor=threshold=0.15:ratio=6:makeup=2,"
    "asoftclip=type=tanh,adelay=250[v];"
    "[1]aresample=22050,volume=0.06,afade=t=in:d=0.02,afade=t=out:st=0.1:d=0.05[b1];"
    "[2]aresample=22050,highpass=f=400,lowpass=f=3500,volume=0.08[n];"
    "[b1][v]concat=n=2:v=0:a=1[bv];[bv][n]amix=inputs=2:normalize=0:duration=first,"
    "apad=pad_dur=0.15,alimiter=limit=0.95"
)


def ff(*args: str) -> None:
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], check=True)


def arenga(sarg: str, out: str, hurras: int = 1) -> None:
    """Sargento, una pausa corta y el «¡hurra!» del pelotón (una o dos veces)."""
    inputs = ["-i", sarg] + ["-i", HURRA] * hurras
    parts = ["[0]aresample=44100,aformat=channel_layouts=mono,volume=2.0,apad=pad_dur=0.25[s]"]
    chain = "[s]"
    for k in range(hurras):
        # el segundo, un poco más agudo y más fuerte: el pelotón se viene arriba
        rate = 44100 * (1.0 + 0.04 * k)
        parts.append("[%d]aresample=44100,aformat=channel_layouts=mono,asetrate=%d,aresample=44100,volume=%.2f[h%d]"
                     % (k + 1, rate, 1.0 + 0.15 * k, k))
        chain += "[h%d]" % k
    parts.append(chain + "concat=n=%d:v=0:a=1,loudnorm=I=-13:TP=-1.0:LRA=11,aresample=44100[o]" % (hurras + 1))
    ff(*inputs, "-filter_complex", ";".join(parts), "-map", "[o]", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", out)
    print("ok", os.path.basename(out))


def clean_old() -> None:
    for k in range(1, 41):
        p = os.path.join(ROOT, "canto_%02d.ogg" % k)
        if os.path.exists(p):
            os.unlink(p)


def provisional(ats: str) -> None:
    src = os.path.join(ats, "assets", "voice", "follow_on.ogg")
    tmp = os.path.join(tempfile.mkdtemp(), "conmigo.wav")
    # «¡Todos conmigo!» acaba en la pausa de 1,42 a 1,51 s (medido con la envolvente del clip)
    ff("-i", src, "-t", "1.47", "-af", "afade=t=out:st=1.41:d=0.06", tmp)
    clean_old()
    arenga(tmp, os.path.join(ROOT, "canto_01.ogg"), 1)
    arenga(tmp, os.path.join(ROOT, "canto_02.ogg"), 2)


def kokoro(model: str, voices: str) -> None:
    import soundfile as sf
    from kokoro_onnx import Kokoro

    tts = Kokoro(model, voices)
    clean_old()
    n = 0
    for frase in FRASES:
        samples, rate = tts.create(frase, voice=VOZ, speed=SPEED, lang="es")
        d = tempfile.mkdtemp()
        raw = os.path.join(d, "raw.wav")
        sarg = os.path.join(d, "sarg.wav")
        sf.write(raw, samples, rate)
        ff("-i", raw, "-f", "lavfi", "-i", "sine=f=1200:d=0.15", "-f", "lavfi", "-i", "anoisesrc=d=40:c=white:a=0.5",
           "-filter_complex", RADIO, "-ac", "1", "-ar", "22050", sarg)
        for hurras in (1, 2):
            n += 1
            arenga(sarg, os.path.join(ROOT, "canto_%02d.ogg" % n), hurras)


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "provisional":
        provisional(sys.argv[2])
    elif len(sys.argv) >= 4 and sys.argv[1] == "kokoro":
        kokoro(sys.argv[2], sys.argv[3])
    else:
        print(__doc__)
        sys.exit(2)
