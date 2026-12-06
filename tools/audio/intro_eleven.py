"""Sonidos de ElevenLabs para la intro del título (scripts/intro_titulo.gd), cuando Pablo los suba.

Pablo (6 dic): una musiquita de miedo con una nota más fuerte en cada palabra, de ElevenLabs y no sintetizada.
Prompts y duraciones en /mnt/project-files/crazy-attack/rondas/intro_titulo/elevenlabs_intro.md.

Dos maneras (la primera es la que se le pidió a Pablo el 6 dic: un golpe de terror de 6 s con tres golpes
fuertes hacia 1,5, 3 y 4,5 s):
A) Una sola pista llamada intro.* (.mp3 o .wav): se normaliza, se buscan sus tres golpes más fuertes y se escribe
   assets/audio/intro_eleven.ogg y scripts/intro_tiempos.gd con sus tiempos; cada palabra sale con su golpe, aunque
   ElevenLabs no los haya puesto exactos.
B) Cuatro archivos sueltos, con estos nombres:
  musica.*   fondo de miedo (unos 6 s; si es más largo se corta en 6 s con fundido)
  golpe_1.*  nota fuerte de «TOY»
  golpe_2.*  nota fuerte de «WAR»
  golpe_z.*  nota fuerte de la Z (la más grande)
Y escribe assets/audio/intro_musica.ogg, intro_golpe_1.ogg, intro_golpe_2.ogg e intro_golpe_z.ogg (los mismos que
usa la intro, así que no hay que tocar código). A los golpes les quita el silencio del principio para que el golpe
caiga justo cuando sale la palabra. A todos les quita lo que hay por debajo de 45 Hz y los deja a una sonoridad
fija con un limitador (la música más baja que los golpes).

Uso: python3 tools/audio/intro_eleven.py <carpeta>
"""
import glob
import os
import subprocess
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
# nombre en la carpeta -> (archivo del juego, sonoridad LUFS, recortar silencio inicial, duración máxima)
FILES = {
    "musica": ("intro_musica", -20.0, False, 6.0),
    "golpe_1": ("intro_golpe_1", -13.0, True, 4.0),
    "golpe_2": ("intro_golpe_2", -13.0, True, 4.0),
    "golpe_z": ("intro_golpe_z", -11.0, True, 6.5),
}


def single(path):
    import numpy as np
    out = os.path.join(OUT, "intro_eleven.ogg")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", path, "-af",
                    "highpass=f=45,atrim=0:8,afade=t=out:st=7.4:d=0.6,loudnorm=I=-13:TP=-1.0:LRA=11,aresample=44100",
                    "-ac", "2", "-c:a", "libvorbis", "-q:a", "6", out], check=True)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", out, "-ac", "1", "-ar", "22050", "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    hop = 220  # 10 ms
    e = np.sqrt(np.array([np.mean(x[i:i + hop * 2] ** 2) for i in range(0, x.size - hop * 2, hop)]) + 1e-12)
    db = 20 * np.log10(e)
    # fuerza del golpe: cuánto sube el nivel respecto a los 150 ms anteriores
    onset = np.array([db[i] - db[max(0, i - 15):i].mean() if i > 0 else 0.0 for i in range(db.size)])
    onset += (db - db.max()) * 0.3  # a igualdad, el golpe más fuerte
    order = np.argsort(onset)[::-1]
    hits = []
    for i in order:
        t = i * hop / 22050.0
        if t < 0.15 or any(abs(t - h) < 0.8 for h in hits):
            continue
        hits.append(t)
        if len(hits) == 3:
            break
    hits.sort()
    gd = os.path.join(os.path.dirname(OUT), "..", "scripts", "intro_tiempos.gd")
    with open(gd, "w") as f:
        f.write("class_name IntroTiempos\n")
        f.write("## Segundos (desde que empieza) de los tres golpes de la pista de ElevenLabs de la intro del título\n")
        f.write("## (assets/audio/intro_eleven.ogg). Lo escribe tools/audio/intro_eleven.py; vacío = sin pista única.\n")
        f.write("const HITS: Array = [%s]\n" % ", ".join("%.2f" % h for h in hits))
    print(path, "->", out, "golpes en", ["%.2f" % h for h in hits])


def main(folder):
    one = sorted(glob.glob(os.path.join(folder, "intro.*")))
    if one:
        single(one[0])
        return
    for key, (name, lufs, trim, maxd) in FILES.items():
        found = sorted(glob.glob(os.path.join(folder, key + ".*")))
        if not found:
            print("falta", key)
            continue
        flt = []
        if trim:
            flt.append("silenceremove=start_periods=1:start_threshold=-40dB:start_silence=0.005")
        flt += [
            "highpass=f=45",
            "atrim=0:%s" % maxd,
            "afade=t=out:st=%s:d=0.6" % (maxd - 0.6),
            "loudnorm=I=%s:TP=-1.0:LRA=11" % lufs,
            "aresample=44100",
        ]
        out = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", found[0], "-af", ",".join(flt), "-ac", "2",
                        "-c:a", "libvorbis", "-q:a", "6", out], check=True)
        print(found[0], "->", out)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
