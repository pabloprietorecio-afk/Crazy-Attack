"""Build the Sousa excerpts and gesture charts. Run with numpy, scipy and imageio-ffmpeg."""
import json
from pathlib import Path

import numpy as np
import subprocess
import imageio_ffmpeg
import gen_audio_entreno as band

OUT = Path(band.OUT)

# Upper voice, trio mm. 39-70. John Church, 1897. The public-domain Mutopia
# transcription by Benjamin Bloomfield follows Sousa's piano edition.
# https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=626
# Each bar is two marching pulses. Numbers after / count quarter notes.
STARS = """
75/2 73 72 |72/2 71 72 |72/4 |72/2 71 72 |
72/2 71 72 |75/2 72/1.5 75/.5 |73/4 |70/2 70/2 |
70/2 69 70 |70/2 69 70 |73/4 |73/2 72 70 |
72 75/3 |80/3 77 |70/4 |70/2 75/2 |
75/2 73 72 |72/2 71 72 |72/4 |72/2 71 72 |
72/2 71 72 |73 72 70/1.5 79/.5 |70/4 |68/2 68/2 |
68/2 67 68 |71/2 70 68 |80/4 |80 68 70 72 |
75/.5 -/.5 68 70 72 |75/.5 -/.5 63 65 72 |70/4 |68 -/3
"""
# First strain, upper line of Harry Coleman's 1889 piano score, page 1.
# https://www.loc.gov/item/2018563911/
# Durations here are eighth notes, three to each marching pulse.
POST = """
76 -/2 76/3 |78 -/2 78/3 |81 -/2 79/3 |79/2 79 79 78 76 |
74 - 75 76 - 75 |74/2 74 74 74 74 |74 - 75 76 - 75 |74/2 74 74 73 74 |
76 -/2 76/3 |78 -/2 78/3 |81 -/2 79/3 |79/2 79 79 78 79 |
78/2 78 78 79 80 |81/2 81 81 83 85 |86 - 85 86 - 85 |86/3 74/3
"""
SCORES = {
    "stars": ("The Stars and Stripes Forever", 120, STARS, 2),
    "post": ("The Washington Post", 116, POST, 3),
}


def write_json(name, data):
    (OUT / f"entreno_marcha_{name}.json").write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")


def playing_chart(pulses, accents, subdivision):
    notes = []
    for beat in range(pulses):
        lane = (0, 2, 2, 0)[beat % 4]
        if beat % 8 == 0 and beat:
            kind = "vista" if beat % 16 else "saludo"
            notes.append(dict(b=beat, lane=1, kind=kind, lvl=0))
        else:
            notes.append(dict(b=beat, lane=lane, kind="paso", lvl=int(beat % 8 == 7)))
        if beat in accents:
            notes.append(dict(b=beat + subdivision, lane=2-lane, kind="redoble", lvl=4))
    for lane in (0, 2):
        notes.append(dict(b=pulses, lane=lane, kind="par", lvl=0))
    return notes


def render(key, title, bpm, score, units, roots):
    beat = 60 / bpm
    bars = score.strip().split("|")
    assert len(bars) == len(roots)
    pulses = 2 * len(bars)
    backing, lead = np.zeros((2, round(((4+pulses)*beat + 1.65)*band.SR), 2))
    def place(track, sample, pulse, gain, pan=0):
        pos = (4 + pulse)*beat
        for channel, scale in enumerate((1-pan, 1+pan)):
            band.add(track[:, channel], sample, pos, gain*scale)
    def horn(pitch, duration):
        return band.brass(440*2**((pitch-69)/12), duration)
    for count in range(-4, 0):
        place(backing, band.sticks(), count, .39)
    accents = set()
    for bar, tokens in enumerate(bars):
        start = bar*2
        offset = 0
        for token in tokens.split():
            note, _, length = token.partition("/")
            span = float(length or 1) / units
            if note != "-":
                pitch = int(note)
                at = start + offset
                place(lead, horn(pitch, beat*span*.95), at, .47, -.16)
                place(lead, horn(pitch-12, beat*span*.88), at+.018, .22, .25)
                if offset == 0 and bar % 2 == 0:
                    place(lead, band.bell(440*2**((pitch-57)/12)), at, .10, .45)
                if abs(offset % 1 - (units-1)/units) < .001:
                    accents.add(int(at))
            offset += span
        assert abs(offset - 2) < .00001, (bar, offset)
        for pulse in range(2):
            at = start + pulse
            root = roots[bar]
            place(backing, band.kick() if not pulse else band.snare(), at, .55)
            place(backing, horn(root-12 + 7*pulse, beat*.65), at, .55)
            off = at + (units-1)/units
            for interval in (0, 7):
                place(backing, horn(root+interval, beat*.26), off, .21, .22)
            if bar % 4 == 3 and pulse:
                for tick in range(1, units):
                    place(backing, band.snare(d=.045), at+tick/units, .24)
    place(backing, band.cymbal(), pulses, .7)
    place(backing, band.kick(), pulses, .7)
    place(lead, horn(roots[-1]+12, .7), pulses, .45)
    for track in (backing, lead):
        for ch, delay in enumerate((.043, .066)):
            n = round(delay*band.SR)
            track[n:, ch] += .11*track[:-n, ch]
    gain = .84 / max(np.abs(backing+lead).max(), np.abs(backing).max())
    for name, track in (("base", backing), ("mel", lead)):
        destination = OUT / f"entreno_marcha_{key}_{name}.ogg"
        encoder = [imageio_ffmpeg.get_ffmpeg_exe(), "-loglevel", "error", "-y", "-f", "f32le",
                   "-ar", str(band.SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(destination)]
        subprocess.run(encoder, input=(track*gain).astype("<f4").tobytes(), check=True)
    write_json(key, dict(title=title, bpm=bpm, count_in=4, beats=pulses,
                         notes=playing_chart(pulses, accents, (units-1)/units)))


if __name__ == "__main__":
    catalog = json.loads((OUT / "entreno_marcha_catalog.json").read_text(encoding="utf-8-sig"))
    for key, args in SCORES.items():
        render(key, *args, catalog["songs"][key]["roots"])
    for key, accents in (("a2", [2, 10, 18, 26, 34, 38]), ("b2", [1, 17, 33, 37, 41])):
        write_json(key, playing_chart(48, accents, .5))
