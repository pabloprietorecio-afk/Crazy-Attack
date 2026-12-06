"""Sonidos de los conejos, rehechos el 6 dic (Pablo: «ahora es un sonido estridente»).

De dónde venía lo estridente:
- La manada (conejos.ogg, al llegar cada tanda de conejos) era sintética desde el 3 dic
  (gen_audio.py): 30 chillidos de onda casi cuadrada entre 950 y 1900 Hz y bufidos de ruido
  entre 2,5 y 7 kHz, saturados. Centroide ~1500 Hz, el más agudo de todo el juego.
- El conejo jefe (jefe_conejo_1..4) usa las tomas de ElevenLabs de Pablo, pero el 4 dic se
  pasaron por toon() (tools/audio/elevenlabs.py): un 25 % más agudas, con temblor y cortadas
  a 1,7 s, porque las originales parecían «demasiado realistas».

Ahora los dos salen de las tomas originales de Pablo (las del commit 53aa04f, antes de toon()):
- jefe_conejo_N: la toma entera con el tono solo un 6 % más alto, sin temblor, con los agudos
  por encima de ~5 kHz suavizados y a -16 LUFS.
- conejos.ogg: la manada se monta con trozos de esas mismas tomas, más agudos (conejos más
  pequeños, x1,3-1,7), a destiempo y repartidos a izquierda y derecha, con paso bajo a 4 kHz.
  Así la manada suena a la misma especie que su jefe y no a pitidos.
Los anteriores quedan en assets/audio/antes/ (conejos.ogg y jefe_conejo_N.ogg) para el
interruptor RUGIDOS Y GRITOS: ANTERIORES de la pausa.

Uso: python3 tools/audio/conejos.py  (lee las tomas con git show, hace falta el historial)
"""
import os
import subprocess
import sys

import numpy as np
from scipy.signal import butter, sosfiltfilt

sys.path.insert(0, os.path.dirname(__file__))
from elevenlabs import SR, OUT, fades, pitch, save  # noqa: E402

SRC_COMMIT = "53aa04f"
LP_JEFE = butter(2, 5200.0, "lowpass", fs=SR, output="sos")
LP_MANADA = butter(4, 4000.0, "lowpass", fs=SR, output="sos")
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")


def take(k):
    ogg = subprocess.run(["git", "-C", ROOT, "show", "%s:assets/audio/jefe_conejo_%d.ogg" % (SRC_COMMIT, k)],
                         capture_output=True, check=True).stdout
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", "pipe:0", "-ac", "2", "-ar", str(SR),
                          "-f", "f32le", "-"], input=ogg, capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)


def main(out_dir=None):
    takes = [take(k) for k in range(1, 5)]
    # conejo jefe: casi como lo grabó Pablo
    for k, x in enumerate(takes, 1):
        y = sosfiltfilt(LP_JEFE, pitch(x, 1.06), axis=0)
        save(os.path.join(out_dir or "", "jefe_conejo_%d.ogg" % k), y[:int(2.4 * SR)], -16.0, fout=0.4)

    # manada: 11 trozos de 0,35-0,8 s de las cuatro tomas, más agudos, a destiempo
    rng = np.random.default_rng(31)
    mix = np.zeros((int(3.4 * SR), 2))
    for k in range(11):
        x = takes[k % 4]
        L = rng.uniform(0.35, 0.8)
        a = int(rng.uniform(0.1, len(x) / SR - L - 0.1) * SR)
        seg = fades(pitch(x[a:a + int(L * SR)], rng.uniform(1.3, 1.7)), fin=0.02, fout=0.12)
        pan = rng.uniform(-0.7, 0.7)
        seg = seg * np.array([1 - max(pan, 0), 1 + min(pan, 0)]) * rng.uniform(0.5, 1.0)
        at = int((k * 0.26 + rng.uniform(0, 0.15)) * SR)
        end = min(at + len(seg), len(mix))
        mix[at:end] += seg[:end - at]
    mix = sosfiltfilt(LP_MANADA, mix, axis=0)
    save(os.path.join(out_dir or "", "conejos.ogg"), mix, -17.0, fout=0.5)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
