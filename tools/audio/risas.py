#!/usr/bin/env python3
"""Risas amenazantes de los villanos para la intro (5 dic).

PROVISIONALES: Kokoro TTS dice la risa y ffmpeg la deforma por personaje. En cuanto Pablo genere
las suyas en ElevenLabs (textos en rondas/ia3d_siete/sonidos_elevenlabs.md), se sustituyen con el
mismo nombre de archivo.

    pip install kokoro-onnx soundfile          # y ffmpeg en el sistema
    python3 tools/audio/risas.py MODELO.onnx CARPETA_VOCES [villano ...]

Con villanos, solo reescribe sus risas (y el coro); sin ellos, todo.

CARPETA_VOCES: los .bin de voices/ de huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX.

Escribe assets/audio/risa_<villano>.ogg, risas_coro.ogg (todas a la vez) y cajita.ogg (cajita
de música desafinada del principio de la intro, sintetizada aquí).
"""
import os
import subprocess
import sys
import tempfile

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
SR = 44100

# villano -> (voz, idioma, texto, semitonos, efecto extra de ffmpeg)
RISAS = {
    "muneca": ("ef_dora", "es", "¡Ji, ji, ji, ji, ji, ji!", 4.0, "vibrato=f=6:d=0.35"),
    "cascanueces": ("bm_george", "en-gb", "Ho ho ho ho ho!", -3.0, "tremolo=f=11:d=0.55"),
    "conejo": ("af_heart", "en-us", "Hee hee hee hee hee!", 2.0, "vibrato=f=8:d=0.2"),
    "robot": ("am_michael", "en-us", "Ha. Ha. Ha. Ha. Ha.", -1.0,
              "aeval=val(0)*(0.55+0.45*sin(2*PI*70*t)),acrusher=bits=7:mode=log:aa=1"),
    "cangrejo": ("em_santa", "es", "¡Jo, jo, jo, jo, jo!", 5.0, "tremolo=f=16:d=0.4"),
    "gorila": ("am_onyx", "en-us", "Huh huh huh, mwahahaha!", -4.0, "acrusher=bits=10:mode=log:aa=1"),
    "oso": ("em_alex", "es", "¡Ja, ja, ja, ja, ja, ja!", -5.0, "acrusher=bits=9:mode=log:aa=1"),
    "payaso": ("am_michael", "en-us", "Hyuk hyuk hyuk, ha ha ha ha!", 3.0, "vibrato=f=5:d=0.4"),
    "ventrilocuo": ("bm_george", "en-gb", "Ha ha ha ha ha ha!", -2.0, "tremolo=f=7:d=0.3,vibrato=f=4:d=0.3"),
    "mono": ("am_michael", "en-us", "Ooh ooh ah ah! Ee ee ee ee!", 4.0, "tremolo=f=9:d=0.35"),
    "pato": ("af_heart", "en-us", "Quack! Ha ha ha ha ha!", 5.0, "acrusher=bits=9:mode=log:aa=1,vibrato=f=7:d=0.3"),
    "jefe": ("am_onyx", "en-us", "Mwahahahahaha!", -7.0, "acrusher=bits=8:mode=log:aa=1"),
}

# sala grande y oscura: dos ecos cortos y uno largo, sin graves por debajo de 110 Hz
SALA = "aecho=0.8:0.7:60|140|380:0.35|0.25|0.18,highpass=f=110"


def ff(*args: str) -> None:
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *args], check=True)


def to_ogg(wav: str, out: str, lufs: float) -> None:
    ff("-i", wav, "-af", "loudnorm=I=%.1f:TP=-1.0:LRA=9" % lufs, "-ac", "1", "-ar", str(SR),
       "-c:a", "libvorbis", "-q:a", "5", out)
    print("ok", os.path.basename(out))


def risa(tts, who: str, tmp: str) -> str:
    import soundfile as sf

    voice, lang, text, semis, extra = RISAS[who]
    samples, rate = tts.create(text, voice=voice, speed=1.05, lang=lang)
    raw = os.path.join(tmp, who + ".raw.wav")
    sf.write(raw, samples, rate)
    k = 2.0 ** (semis / 12.0)
    wav = os.path.join(tmp, who + ".wav")
    # el cambio de tono también mueve los formantes: más grave = más monstruo, más agudo = más niña
    ff("-i", raw, "-af", "aresample=%d,asetrate=%d,aresample=%d,%s,%s,apad=pad_dur=0.5"
       % (SR, int(SR * k), SR, extra, SALA), "-ac", "1", wav)
    return wav


def cajita(path: str) -> None:
    """Nana en menor tocada por una cajita de música vieja: púas metálicas, notas que se
    desafinan y una cuerda que se acaba (tempo que cae al final)."""
    import soundfile as sf

    notas = [76, 72, 69, 72, 76, 75, 71, 68, 69, 72, 76, 81, 80, 76, 75, 71]
    out = np.zeros(int(SR * 4.6))
    t0 = 0.0
    rng = np.random.default_rng(3)
    for i, n in enumerate(notas):
        f = 440.0 * 2.0 ** ((n - 69) / 12.0) * (1.0 + rng.uniform(-0.012, 0.012))
        dur = 1.4
        t = np.arange(int(SR * dur)) / SR
        wow = 1.0 + 0.006 * np.sin(2 * np.pi * 0.7 * (t + t0))
        ph = 2 * np.pi * f * np.cumsum(wow) / SR
        tone = (np.sin(ph) + 0.35 * np.sin(2.76 * ph) + 0.18 * np.sin(5.4 * ph) * np.exp(-t * 9)) * np.exp(-t * 3.2)
        tone += 0.25 * rng.standard_normal(t.size) * np.exp(-t * 300)  # la púa
        a = int(SR * t0)
        b = min(out.size, a + tone.size)
        out[a:b] += tone[: b - a] * 0.22
        t0 += 0.26 * (1.0 + 0.045 * i * (i > 10))  # se le acaba la cuerda
        if t0 > 4.3:
            break
    sf.write(path, out, SR)


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    from kokoro_onnx import Kokoro

    d = {}
    for v in {r[0] for r in RISAS.values()}:
        d[v] = np.fromfile(os.path.join(sys.argv[2], v + ".bin"), dtype=np.float32).reshape(-1, 1, 256)
    tmp = tempfile.mkdtemp()
    npz = os.path.join(tmp, "voces.npz")
    np.savez(npz, **d)
    tts = Kokoro(sys.argv[1], npz)
    wavs = []
    for who in RISAS:
        w = risa(tts, who, tmp)
        wavs.append(w)
        if len(sys.argv) <= 3 or who in sys.argv[3:]:
            to_ogg(w, os.path.join(ROOT, "risa_%s.ogg" % who), -15.0)
    # coro: todas a la vez, cada una con un pequeño retraso para que no arranquen en seco
    ins = []
    parts = []
    for i, w in enumerate(wavs):
        ins += ["-i", w]
        parts.append("[%d]adelay=%d:all=1[d%d]" % (i, int(i * 90), i))
    mix = "".join("[d%d]" % i for i in range(len(wavs)))
    coro = os.path.join(tmp, "coro.wav")
    ff(*ins, "-filter_complex", ";".join(parts) + ";" + mix + "amix=inputs=%d:normalize=0:duration=longest[o]" % len(wavs),
       "-map", "[o]", "-ac", "1", coro)
    to_ogg(coro, os.path.join(ROOT, "risas_coro.ogg"), -14.0)
    if len(sys.argv) > 3:
        return 0
    cw = os.path.join(tmp, "cajita.wav")
    cajita(cw)
    ff("-i", cw, "-af", SALA, "-ac", "1", cw + ".r.wav")
    to_ogg(cw + ".r.wav", os.path.join(ROOT, "cajita.ogg"), -18.0)
    return 0


if __name__ == "__main__":
    sys.exit(main())
