"""Voces gritadas de ElevenLabs que trajo Pablo (5 dic 2026): el sargento con la voz «Leónidas»
y otro soldado con la voz «Juanjo». Pablo: «tener más voces, como si hablasen los soldados,
queda bien». Sustituyen a las de Kokoro mientras estén puestos los sonidos nuevos (Sfx).

Entrada: una carpeta con los .mp3 tal como salen del Historial de ElevenLabs y un .tsv que dice
qué es cada uno (una línea por archivo, separada por tabuladores):

    <principio del nombre del .mp3>  <destino>  <voz>  <frase>

<destino> es «arenga» (sargento + «¡hurra!» del pelotón, suena en los tramos tranquilos),
un evento de Sfx.SAY_EVENTS (gigante, rodando, oso_grande, tanque, super, victoria, derrota…)
o «-» para no usarlo. Los archivos se numeran solos por orden: arenga_NN.ogg y
voces/pablo_<evento>_N.ogg. Las de Kokoro y pablo_avion_1 (radio) no se tocan.

Sonoridad (reglas de crazy-attack-sonido): sin graves bajo 110 Hz, silencio recortado,
avisos a -14 LUFS (como los de Kokoro) y arengas con el «¡hurra!» a -14 LUFS.

Uso: python3 tools/audio/elevenlabs_voces.py <carpeta de los .mp3> <lista.tsv>
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy.signal import sosfiltfilt

sys.path.insert(0, os.path.dirname(__file__))
from elevenlabs import HP, OUT, SR, fades, load, lufs_of, trim  # noqa: E402

HURRA = os.path.join(OUT, "voz_hurra.ogg")
AVISO_LUFS = -14.0
ARENGA_LUFS = -14.0


def write_ogg(dst, x, lufs):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        tmp = os.path.join(td, "a.wav")
        pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
        import wave
        with wave.open(tmp, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        cur = lufs_of(tmp)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-af",
                        "volume=%.2fdB,alimiter=limit=0.7:level=disabled" % (lufs - cur),
                        "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    out = lufs_of(dst)
    print("   %-30s %.2f s  %.1f -> %.1f LUFS" % (os.path.relpath(dst, OUT), len(x) / SR, cur, out))


def clean(x):
    x = sosfiltfilt(HP, trim(x), axis=0)
    return fades(x, fout=0.1)


def arenga(voice, hurras):
    """Sargento, una pausa corta y el «¡hurra!» del pelotón (una o dos veces), como en Kokoro."""
    h = clean(load(HURRA))
    # el «hurra» del pelotón a la misma fuerza (RMS) que el grito del sargento, un poco por debajo
    rms = lambda y: float(np.sqrt(np.mean(y ** 2))) or 1.0
    h = h * (0.85 * rms(voice) / rms(h))
    parts = [voice, np.zeros((int(0.18 * SR), 2))]
    for k in range(hurras):
        parts += [h, np.zeros((int(0.08 * SR), 2))]
    return np.concatenate(parts)


def main(src, tsv):
    files = sorted(f for f in os.listdir(src) if f.lower().endswith(".mp3"))
    count = {}
    with open(tsv, encoding="utf-8") as fh:
        rows = [ln.rstrip("\n").split("\t") for ln in fh if ln.strip() and not ln.startswith("#")]
    for stem, dest, voz, *frase in rows:
        if dest == "-":
            continue
        hit = [f for f in files if stem in f]
        if len(hit) != 1:
            raise SystemExit("«%s» casa con %d archivos" % (stem, len(hit)))
        x = clean(load(os.path.join(src, hit[0])))
        n = count[dest] = count.get(dest, 0) + 1
        print("%s (%s): %s" % (hit[0], voz, frase[0] if frase else ""))
        if dest == "arenga":
            write_ogg(os.path.join(OUT, "arenga_%02d.ogg" % n), arenga(x, 1 + (n + 1) % 2), ARENGA_LUFS)
        else:
            write_ogg(os.path.join(OUT, "voces", "pablo_%s_%d.ogg" % (dest, n)), x, AVISO_LUFS)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
