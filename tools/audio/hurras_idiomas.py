#!/usr/bin/env python3
"""«¡Hurra!» del pelotón en cada idioma para el selector de idioma (6 dic).

Pablo: el grito, local en cada idioma: ¡Hurra! (es), Hooray! (en), Hourra ! (fr), Hurra! (de),
Urrà! (it), Hurra! (pt). Un coro de soldados gritando (varias voces de Kokoro, cada una con el
tratamiento de grito del sargento y un pelín de desfase), como el «¡hurra!» del juego.

    pip install kokoro-onnx soundfile      # y ffmpeg
    python3 tools/audio/hurras_idiomas.py MODELO.onnx CARPETA_VOCES

CARPETA_VOCES: los .bin de voices/ de huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX.
Escribe assets/audio/hurra_<idioma>.ogg.
"""
import os
import random
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from voces_kokoro import FX_GRITO, ROOT, ff  # noqa: E402

# idioma -> (texto, idioma de espeak para Kokoro)
GRITOS = {
    "es": ("¡Hurraaa!", "es"),
    "en": ("Hooray!", "en-us"),
    "fr": ("Hourra !", "fr-fr"),
    "de": ("Hurra!", "de"),
    "it": ("Urrà!", "it"),
    "pt": ("Hurra!", "pt-br"),
}
# voces de hombre de Kokoro: las del idioma primero (más peso), y otras para hacer coro
VOCES = ["am_michael", "am_adam", "am_eric", "am_fenrir", "am_puck", "bm_george", "bm_lewis",
         "em_alex", "im_nicola", "pm_alex"]
PROPIAS = {"es": ["em_alex"], "en": ["am_michael", "am_adam", "bm_george"], "it": ["im_nicola"],
           "pt": ["pm_alex"], "fr": [], "de": []}


def voices_npz(folder: str) -> str:
    d = {v: np.fromfile(os.path.join(folder, v + ".bin"), dtype=np.float32).reshape(-1, 1, 256) for v in VOCES}
    out = os.path.join(tempfile.mkdtemp(), "voces.npz")
    np.savez(out, **d)
    return out


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    import soundfile as sf
    from kokoro_onnx import Kokoro

    tts = Kokoro(sys.argv[1], voices_npz(sys.argv[2]))
    tmp = tempfile.mkdtemp()
    for lang, (text, el) in GRITOS.items():
        rnd = random.Random(lang)
        pool = PROPIAS[lang] * 2 + [v for v in VOCES if v not in PROPIAS[lang]]
        voices = pool[:7]
        wavs = []
        for k, v in enumerate(voices):
            samples, rate = tts.create(text, voice=v, speed=1.05 + 0.05 * (k % 3), lang=el)
            raw = os.path.join(tmp, "%s_%d_raw.wav" % (lang, k))
            sf.write(raw, samples, rate)
            w = os.path.join(tmp, "%s_%d.wav" % (lang, k))
            ff("-i", raw, "-filter_complex", FX_GRITO, "-map", "[o]", "-ac", "1", w)
            wavs.append(w)
        # coro: cada voz con su desfase (0-90 ms), su tono y su lado; la primera, delante
        inputs, parts, chain = [], [], ""
        for k, w in enumerate(wavs):
            inputs += ["-i", w]
            d = 0 if k == 0 else rnd.randint(15, 90)
            p = 1.0 if k == 0 else rnd.uniform(0.94, 1.06)
            vol = 1.0 if k == 0 else rnd.uniform(0.45, 0.7)
            pan = 0.0 if k == 0 else rnd.uniform(-0.7, 0.7)
            parts.append("[%d]aresample=44100,rubberband=pitch=%.3f,adelay=%d,volume=%.2f,"
                         "pan=stereo|c0=%.2f*c0|c1=%.2f*c0[v%d]" % (k, p, d, vol, 1.0 - max(pan, 0), 1.0 + min(pan, 0), k))
            chain += "[v%d]" % k
        parts.append(chain + "amix=inputs=%d:normalize=0,aecho=0.8:0.6:60|110:0.25|0.15,"
                     "highpass=f=120,loudnorm=I=-13:TP=-1.0:LRA=9[o]" % len(wavs))
        out = os.path.join(ROOT, "hurra_%s.ogg" % lang)
        ff(*inputs, "-filter_complex", ";".join(parts), "-map", "[o]", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5", out)
        print("ok", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
