#!/usr/bin/env python3
"""Voces habladas de Crazy Attack con Kokoro TTS (ronda 13).

Pablo quiere la misma tecnología de voz que en A Tank Story II, pero con frases propias de este
juego («¡Cuidado, peluche gigante!», «¡Adelante, a por los peluches!»), no los clips de aquel.

    pip install kokoro-onnx soundfile          # y ffmpeg en el sistema
    python3 tools/audio/voces_kokoro.py MODELO.onnx VOCES [evento ...]

MODELO.onnx: el modelo Kokoro-82M v1.0 en ONNX (por ejemplo onnx/model.onnx de
huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX). VOCES: un .npz con em_alex y em_santa, o
una carpeta con los em_alex.bin / em_santa.bin de ese mismo repositorio (voices/).

Escribe:
  assets/audio/voces/<evento>_<n>.ogg   frases sueltas por situación (las toca Sfx.say)
  assets/audio/canto_<nn>.ogg           arengas del sargento con el «¡hurra!» del pelotón
                                        (las toca el sistema del canto en los tramos tranquilos)

Dos personajes, cada uno con su sonido:
  - el sargento (voz «em_alex»): grito seco con un poco de sala, en el pelotón;
  - la radio del cuartel (voz «em_santa»): walkie-talkie con chasquido al abrir y cerrar, para
    los avisos de lo que viene (aviones, globos, el jefe).
"""
import os
import subprocess
import sys
import tempfile

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
OUT = os.path.join(ROOT, "voces")
HURRA = os.path.join(ROOT, "voz_hurra.ogg")

# Arengas: el sargento habla y el pelotón contesta «¡hurra!». Las dos primeras son de Pablo.
ARENGAS = [
    "¡Adelante, mis valientes! ¡No hay peluche que se nos resista!",
    "¡Adelante, a por los peluches!",
    "¡Paso firme, soldados! ¡Esta casa es nuestra!",
    "¡Ni un paso atrás! ¡Que tiemble el algodón!",
    "¡Arriba esos fusiles! ¡Hoy no se rinde nadie!",
    "¡Seremos de plástico, pero no tenemos miedo!",
]

# evento -> (personaje, [frases]). «¡Cuidado, peluche gigante!» es de Pablo.
EVENTOS = {
    "gigante": ("sarg", ["¡Cuidado, peluche gigante!", "¡Gigante por el flanco! ¡Apartaos!",
                         "¡Viene un gigante! ¡Disparad a las manos!"]),
    "rodando": ("sarg", ["¡Osos rodando! ¡Cambiad de carril!", "¡Que vienen rodando! ¡A un lado!"]),
    "oso_grande": ("sarg", ["¡Oso grande al frente! ¡Todos contra él!", "¡Ese oso es enorme! ¡Fuego sin parar!"]),
    "avion": ("radio", ["¡Avión enemigo a la vista! ¡Ojo con lo que suelta!",
                        "¡Lluvia de osos! ¡Salid de los círculos!"]),
    "picado": ("radio", ["¡Avioneta en picado! ¡Cuerpo a tierra!", "¡Se nos echa encima! ¡Apartaos!"]),
    "globo": ("radio", ["¡Atención, globo enemigo! ¡Reventadlo antes de que aterrice!", "¡Un globo a la vista! ¡Todos a disparar!"]),
    "jefe": ("radio", ["¡Atención! ¡El jefe de la plaga se acerca!", "¡Es el jefe! ¡Todo el fuego contra él!"]),
    "misil": ("radio", ["¡Misil en camino! ¡Cabezas abajo!"]),
    "tanque": ("sarg", ["¡Paso al tanque!"]),
    "super": ("sarg", ["¡Súper soldado en primera línea!"]),
    "victoria": ("sarg", ["¡Misión cumplida! ¡Buen trabajo, soldados!", "¡Victoria! ¡Ni un peluche en pie!"]),
    "derrota": ("sarg", ["¡Retirada! ¡Retirada!", "¡Nos han superado! ¡Atrás!"]),
}

# el sargento va más deprisa (4 dic, 15:01; Pablo: «no se dice con ninguna emoción. Hay que hacer
# como que grita. Con ánimo»): Kokoro no sabe gritar, así que se simula después (FX_GRITO)
VOZ = {"sarg": ("em_alex", 1.15), "radio": ("em_santa", 1.1)}

# sargento gritando (4 dic): tono 2,5 semitonos más alto sin cambiar el timbre (un grito sube de
# tono), menos cuerpo y mucha presencia en 1,7 y 3,4 kHz (donde la voz se esfuerza), saturación
# fuerte, compresión y la voz doblada 21 ms después con un pelín menos de tono (suena más grande),
# en una sala corta. Va con -filter_complex: [0] -> [o]
FX_GRITO = ("[0]aresample=44100,rubberband=pitch=1.16:formant=preserved,highpass=f=170,"
            "equalizer=f=320:t=q:w=1:g=-4,equalizer=f=1700:t=q:w=1.1:g=6,equalizer=f=3400:t=q:w=1.4:g=3,"
            "volume=3.2,asoftclip=type=atan,acompressor=threshold=0.15:ratio=6:attack=3:release=70:makeup=2,"
            "asplit=2[a][b];[b]adelay=21,rubberband=pitch=0.985,volume=0.45[b2];"
            "[a][b2]amix=inputs=2:normalize=0,aecho=0.8:0.55:35|62:0.22|0.12,apad=pad_dur=0.12,"
            "loudnorm=I=-14:TP=-1.0:LRA=9[o]")
# sargento hasta el 4 dic (sin gritar): voz cercana, presencia y algo de saturación, sala corta
FX_SARG = ("highpass=f=110,equalizer=f=2600:t=q:w=1.2:g=4,equalizer=f=250:t=q:w=1:g=-2,"
           "acompressor=threshold=0.12:ratio=5:attack=5:release=80:makeup=2,asoftclip=type=tanh,"
           "aecho=0.8:0.5:28|46:0.18|0.1,apad=pad_dur=0.12")
# radio: banda estrecha, comprimida y rota, con ruido de fondo
FX_RADIO = ("highpass=f=320,lowpass=f=3300,acompressor=threshold=0.1:ratio=8:attack=2:release=60:makeup=3,"
            "asoftclip=type=hard,volume=0.9")


def ff(*args: str) -> None:
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], check=True)


def load_voices(path: str) -> str:
    """Devuelve un .npz con las voces (lo monta desde la carpeta de .bin si hace falta)."""
    if path.endswith(".npz"):
        return path
    d = {}
    for v in ("em_alex", "em_santa"):
        d[v] = np.fromfile(os.path.join(path, v + ".bin"), dtype=np.float32).reshape(-1, 1, 256)
    out = os.path.join(tempfile.mkdtemp(), "voces.npz")
    np.savez(out, **d)
    return out


def speak(tts, who: str, text: str, wav: str) -> None:
    import soundfile as sf

    voice, speed = VOZ[who]
    samples, rate = tts.create(text, voice=voice, speed=speed, lang="es")
    raw = wav + ".raw.wav"
    sf.write(raw, samples, rate)
    if who == "sarg":
        ff("-i", raw, "-filter_complex", FX_GRITO, "-map", "[o]", "-ac", "1", wav)
    else:
        # chasquido de abrir (ruido corto y clic), la voz con ruido de radio debajo y el de cerrar
        ff("-i", raw,
           "-f", "lavfi", "-i", "anoisesrc=d=0.06:c=pink:a=0.5",
           "-f", "lavfi", "-i", "anoisesrc=d=30:c=white:a=0.5",
           "-f", "lavfi", "-i", "anoisesrc=d=0.14:c=pink:a=0.4",
           "-filter_complex",
           "[0]aresample=44100," + FX_RADIO + "[v];"
           "[1]aresample=44100,highpass=f=900,lowpass=f=4000,afade=t=out:st=0.03:d=0.03[o];"
           "[2]aresample=44100,highpass=f=500,lowpass=f=3000,volume=0.035[n];"
           "[v][n]amix=inputs=2:normalize=0:duration=first[vn];"
           "[3]aresample=44100,highpass=f=700,lowpass=f=3500,afade=t=out:st=0.05:d=0.09[c];"
           "[o][vn][c]concat=n=3:v=0:a=1,loudnorm=I=-14:TP=-1.0:LRA=9[out]",
           "-map", "[out]", "-ac", "1", wav)
    os.unlink(raw)


def to_ogg(wav: str, out: str) -> None:
    ff("-i", wav, "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5", out)
    print("ok", os.path.relpath(out, ROOT))


def arenga(sarg_wav: str, out: str, hurras: int) -> None:
    """Sargento, una pausa corta y el «¡hurra!» del pelotón (una o dos veces)."""
    inputs = ["-i", sarg_wav] + ["-i", HURRA] * hurras
    parts = ["[0]aresample=44100,aformat=channel_layouts=mono,apad=pad_dur=0.2[s]"]
    chain = "[s]"
    for k in range(hurras):
        rate = int(44100 * (1.0 + 0.04 * k))
        parts.append("[%d]aresample=44100,aformat=channel_layouts=mono,asetrate=%d,aresample=44100,volume=%.2f[h%d]"
                     % (k + 1, rate, 1.0 + 0.15 * k, k))
        chain += "[h%d]" % k
    parts.append(chain + "concat=n=%d:v=0:a=1,loudnorm=I=-13:TP=-1.0:LRA=11,aresample=44100[o]" % (hurras + 1))
    ff(*inputs, "-filter_complex", ";".join(parts), "-map", "[o]", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", out)
    print("ok", os.path.basename(out))


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    from kokoro_onnx import Kokoro

    tts = Kokoro(sys.argv[1], load_voices(sys.argv[2]))
    wanted = sys.argv[3:] or ["arengas"] + list(EVENTOS)
    os.makedirs(OUT, exist_ok=True)
    tmp = tempfile.mkdtemp()
    if "arengas" in wanted:
        for k in range(1, 41):
            p = os.path.join(ROOT, "canto_%02d.ogg" % k)
            if os.path.exists(p):
                os.unlink(p)
        for i, text in enumerate(ARENGAS):
            wav = os.path.join(tmp, "arenga_%d.wav" % i)
            speak(tts, "sarg", text, wav)
            arenga(wav, os.path.join(ROOT, "canto_%02d.ogg" % (i + 1)), 1 + i % 2)
    for ev, (who, frases) in EVENTOS.items():
        if ev not in wanted:
            continue
        for f in os.listdir(OUT):
            if f.startswith(ev + "_") and f[len(ev) + 1:-4].isdigit():
                os.unlink(os.path.join(OUT, f))
        for i, text in enumerate(frases):
            wav = os.path.join(tmp, "%s_%d.wav" % (ev, i))
            speak(tts, who, text, wav)
            to_ogg(wav, os.path.join(OUT, "%s_%d.ogg" % (ev, i + 1)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
