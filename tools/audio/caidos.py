#!/usr/bin/env python3
"""Música por los soldados caídos (6 dic, Pablo: «cuando se pierde una misión es mejor una
música de soldados caídos»).

Suena en la pantalla del resultado cuando se pierde: un redoble de caja apagado, el «Taps»
(toque de silencio de 1862, de dominio público) a la trompeta, lento y con calderones, y un
colchón de cuerdas graves debajo. Se escribe como MIDI, se toca con FluidSynth y la fuente de
sonidos FluidR3_GM (licencia MIT) y se deja como los cánticos: sin graves por debajo de 110 Hz
y a -15 LUFS.

Uso: python3 tools/audio/caidos.py  (necesita fluidsynth, fluid-soundfont-gm, mido y ffmpeg)
Sale assets/audio/caidos.ogg.
"""
import os
import subprocess
import sys
import tempfile

import mido

SF2 = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "caidos.ogg")
TPB = 480          # ticks por negra
BPM = 54

# Taps en Do (G3 = 55, C4 = 60, E4 = 64, G4 = 67). Duración en negras; los calderones alargan
# la nota larga de cada frase. Se toca una octava arriba de lo escrito para la corneta.
G, C, E, G2 = 67, 72, 76, 79
TAPS = [
    (G, 0.75), (G, 0.25), (C, 3.0),                       # Day is done
    (G, 0.75), (C, 0.25), (E, 3.0),                       # gone the sun
    (G, 0.75), (C, 0.25), (E, 1.0),
    (G, 0.75), (C, 0.25), (E, 1.0),
    (G, 0.75), (C, 0.25), (E, 3.0),                       # from the lake...
    (C, 0.75), (E, 0.25), (G2, 2.5),
    (E, 1.0), (C, 1.0), (G, 3.0),                         # all is well
    (G, 0.75), (G, 0.25), (C, 5.0),                       # God is nigh
]
ROLL = 4.0         # negras de redoble antes de la trompeta
# acordes de cuerdas (notas, negras) que acompañan cada frase
PAD = [
    ([48, 55, 60], 4.0), ([48, 52, 60], 4.0), ([45, 52, 57], 2.0), ([41, 48, 57], 2.0),
    ([43, 50, 55], 4.0), ([41, 48, 57], 3.5), ([43, 47, 55], 5.0), ([36, 43, 52], 6.0),
]


def build_midi(path: str) -> None:
    mid = mido.MidiFile(ticks_per_beat=TPB)
    meta = mido.MidiTrack()
    meta.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(BPM)))
    mid.tracks.append(meta)

    t = lambda q: int(round(q * TPB))  # noqa: E731

    # trompeta (canal 0, programa 56), con una pizca de rubato al final de cada frase
    tr = mido.MidiTrack()
    tr.append(mido.Message("program_change", channel=0, program=56))
    tr.append(mido.Message("control_change", channel=0, control=91, value=90))  # reverberación
    tr.append(mido.Message("control_change", channel=0, control=7, value=110))
    first = True
    for note, q in TAPS:
        vel = 92 if q >= 2.5 else 80
        tr.append(mido.Message("note_on", channel=0, note=note, velocity=vel,
                               time=t(ROLL) if first else 0))
        first = False
        tr.append(mido.Message("note_off", channel=0, note=note, velocity=0, time=t(q)))
    mid.tracks.append(tr)

    # cuerdas graves (canal 1, programa 48) que entran con la trompeta
    st = mido.MidiTrack()
    st.append(mido.Message("program_change", channel=1, program=48))
    st.append(mido.Message("control_change", channel=1, control=91, value=100))
    st.append(mido.Message("control_change", channel=1, control=7, value=70))
    wait = t(ROLL)
    for notes, q in PAD:
        for i, n in enumerate(notes):
            st.append(mido.Message("note_on", channel=1, note=n, velocity=55, time=wait if i == 0 else 0))
            wait = 0
        for i, n in enumerate(notes):
            st.append(mido.Message("note_off", channel=1, note=n, velocity=0, time=t(q) if i == 0 else 0))
    mid.tracks.append(st)

    # redoble de caja apagado (canal 9): crece y se apaga antes de la trompeta, y un golpe de
    # bombo suave al final
    dr = mido.MidiTrack()
    dr.append(mido.Message("control_change", channel=9, control=91, value=80))
    dr.append(mido.Message("control_change", channel=9, control=7, value=62))
    steps = int(ROLL * 8) - 4
    for k in range(steps):
        x = k / steps
        vel = int(25 + 45 * (1.0 - abs(x - 0.6) / 0.6) if x < 0.6 else 70 - 55 * (x - 0.6) / 0.4)
        dr.append(mido.Message("note_on", channel=9, note=38, velocity=max(vel, 12), time=0 if k == 0 else t(1 / 8)))
    dr.append(mido.Message("note_on", channel=9, note=35, velocity=60, time=t(1 / 8)))
    total = sum(q for _, q in TAPS)
    dr.append(mido.Message("note_on", channel=9, note=35, velocity=50, time=t(4 * 1 / 8 + total - 5.0)))
    mid.tracks.append(dr)
    mid.save(path)


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        midp = os.path.join(tmp, "caidos.mid")
        wav = os.path.join(tmp, "caidos.wav")
        build_midi(midp)
        subprocess.run(["fluidsynth", "-ni", "-g", "0.8", "-r", "44100", "-F", wav, SF2, midp],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        af = ("silenceremove=start_periods=1:start_threshold=-60dB,"
              "highpass=f=110,highpass=f=110,"
              "aecho=0.8:0.6:90|170:0.22|0.14,"
              "areverse,silenceremove=start_periods=1:start_threshold=-55dB,afade=t=in:d=0.8,areverse,"
              "loudnorm=I=-15:TP=-1.5:LRA=11")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-af", af, "-ar", "44100",
                        "-ac", "2", "-c:a", "libvorbis", "-q:a", "5", OUT], check=True)
    print("ok", os.path.abspath(OUT))


if __name__ == "__main__":
    sys.exit(main())
