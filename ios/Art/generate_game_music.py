#!/usr/bin/env python3
"""Synthesize six original Pixel Tetris loops. Standard library + macOS afconvert.

All events wrap through the loop boundary. The render and verification align
the exact duration to 64 frames (an IMA4 packet), with no encoder padding.
"""
from array import array
from dataclasses import dataclass
import math
from pathlib import Path
import random
import struct
import subprocess
import sys
import tempfile
import wave


RATE = 22050
BARS = 16
SIZE = 1024
SILENCE = 96
TAU = 2 * math.pi


@dataclass(frozen=True)
class Track:
    bpm: int
    # MIDI root with a seven-interval chord voicing for each bar in the cycle.
    chords: tuple
    melody: tuple
    lead: str
    pad: str
    bass: str
    rhythm: str
    arp: tuple
    swing: float = 0.0
    lead_gain: float = 1.0


MAJ = (0, 2, 4, 7, 9, 11, 14)
MIN = (0, 2, 3, 7, 8, 10, 14)
DOR = (0, 2, 3, 7, 9, 10, 14)
LID = (0, 2, 4, 6, 7, 9, 11)
DOM = (0, 2, 4, 7, 9, 10, 14)
SUS = (0, 2, 5, 7, 9, 10, 14)
# (sixteenth-step onset, voicing degree, length in sixteenths). The pairs
# are contrasting phrases, not transposed reproductions of a known tune.
TRACKS = {
    "classic": Track(113, ((48, MAJ), (45, MIN), (41, LID), (43, DOM)),
        (((1, 3, 2), (4, 2, 3), (8, 4, 2), (11, 5, 2), (14, 3, 1.3)),
         ((0, 2, 3), (6, 0, 2), (9, 1, 2), (12, 3, 3.2))),
        "round", "wave", "triangle", "pocket", (2, 6, 10, 14), .10),
    "arcade": Track(151, ((41, DOR), (46, DOM), (44, MAJ), (43, SUS)),
        (((0, 0, 1.5), (2, 3, 1.4), (5, 5, 1.4), (8, 4, 2), (12, 6, 1.4), (14, 5, 1.3)),
         ((0, 2, 1.2), (3, 3, 1.6), (6, 4, 2), (10, 2, 1.5), (13, 1, 2))),
        "bit", "round", "squarelow", "breaks", (1, 3, 6, 9, 11, 15), .04, .86),
    "harbor": Track(104, ((45, MAJ), (47, DOR), (42, MIN), (40, SUS)),
        (((2, 4, 3), (7, 5, 1.6), (10, 3, 4.5), (15, 2, 1.5)),
         ((0, 2, 4), (6, 3, 2), (10, 1, 3), (14, 0, 2))),
        "mallet", "wave", "triangle", "tide", (3, 7, 11, 15), .17),
    "desert": Track(120, ((43, MIN), (46, LID), (44, MAJ), (41, DOR)),
        (((0, 2, 2.9), (5, 1, 2), (8, 0, 2), (11, 4, 1.5), (14, 2, 2.3)),
         ((1, 3, 3.4), (6, 2, 1.4), (8, 4, 2.6), (13, 0, 2.7))),
        "reed", "mallet", "round", "dune", (0, 6, 9, 14), .06, .94),
    "snow": Track(96, ((50, LID), (47, MIN), (43, LID), (45, SUS)),
        (((1, 5, 3.4), (6, 3, 3.4), (11, 6, 3.8)),
         ((0, 4, 4.4), (7, 2, 2.5), (12, 3, 3.2))),
        "glass", "wave", "triangle", "frost", (1, 5, 9, 13), .00, .93),
    "station": Track(128, ((40, MIN), (38, MAJ), (45, DOR), (35, SUS)),
        (((0, 2, 3.4), (6, 2, 1), (8, 5, 2.5), (13, 3, 1.5)),
         ((2, 1, 2.5), (6, 4, 3.4), (11, 3, 2), (15, 1, 1))),
        "reed", "glass", "squarelow", "rail", (2, 6, 10, 14), .08, .90),
}

# Finite Fourier voices are soft around the upper harmonics; discrete drums
# evoke the console without the brittle buzz of raw, aliased square waves.
HARMONICS = {
    "triangle": (1, 0, -.10, 0, .027, 0, -.012),
    "round": (1, .11, .26, 0, .065, .022, .03),
    "bit": (1, .42, .32, -.17, .12, .04, .025),
    "wave": (1, .28, .13, .09, .042, .019),
    "mallet": (1, .05, .17, .045, .07, .026),
    "reed": (1, -.24, .22, -.08, .14, -.055),
    "glass": (1, .06, .04, .22, .04, .067, .033),
    "squarelow": (1, 0, .23, 0, .05, 0, .02),
}
TABLES = {}
for name, weights in HARMONICS.items():
    table = [sum(a * math.sin(TAU * index * (h + 1) / SIZE)
                 for h, a in enumerate(weights)) for index in range(SIZE)]
    scale = max(abs(x) for x in table)
    TABLES[name] = tuple(x / scale for x in table)


def choose_degree(chord, i):
    octaves, degree = divmod(i, len(chord))
    return chord[degree] + octaves * 12


class Render:
    def __init__(self, name, track):
        self.name, self.track = name, track
        self.count = round(RATE * (60 / track.bpm) * 4 * BARS / 64) * 64
        self.tick = self.count / (BARS * 16)
        self.samples = array("f", [0.0]) * self.count
        self.rng = random.Random(6351 + sum(ord(c) * (i + 1) for i, c in enumerate(name)))

    def sample_clock(self, ticks):
        return round(self.tick * ticks)

    def audio_start(self, tick):
        bar, local = divmod(tick, 16)
        if int(local) % 2:
            local += self.track.swing
        return self.sample_clock(bar * 16 + local) % self.count

    def note(self, tick, duration, pitch, voice, level, *, tail=.04, attack=.007):
        table = TABLES[voice]
        dest, count = self.samples, self.count
        onset = self.audio_start(tick)
        hold = max(1, self.sample_clock(duration))
        release = round(tail * RATE)
        attack = max(1, round(attack * RATE))
        phase_step = (440 * (2 ** ((pitch - 69) / 12))) * SIZE / RATE
        phase = 0.0
        # Put a short, analog-style droop on struck voices, no sudden gate edge.
        droop = .51 if voice in ("mallet", "glass") else .22
        for i in range(hold + release):
            envelope = (i / attack if i < attack else 1.0) * (1 - droop * min(1, i / hold))
            if i >= hold:
                envelope *= ((hold + release - i) / release) ** 2
            pos = int(phase)
            value = table[pos] + (table[(pos + 1) & (SIZE - 1)] - table[pos]) * (phase - pos)
            j = (onset + i) % count
            dest[j] += level * envelope * value
            phase = (phase + phase_step) % SIZE

    def drum(self, tick, kind, level):
        length = {"kick": .123, "rim": .097, "hat": .043, "brush": .11, "wood": .081}[kind]
        decay = {"kick": .033, "rim": .025, "hat": .012, "brush": .041, "wood": .019}[kind]
        size = round(length * RATE)
        start = self.audio_start(tick)
        phase, low = 0, 0
        for i in range(size):
            t = i / RATE
            spark = self.rng.random() * 2 - 1
            low = low * .79 + spark * .21
            hi = spark - low
            if kind == "kick":
                phase += TAU * (46 + 78 * math.exp(-t * 55)) / RATE
                tone = math.sin(phase) * .90 + hi * .13 * math.exp(-t * 120)
            elif kind == "rim":
                tone = (hi * .45 + low * .46) + math.sin(t * TAU * 179) * .30
            elif kind == "hat":
                tone = .75 * hi + .25 * (math.sin(t * TAU * 3600) * math.sin(t * TAU * 5113))
            elif kind == "brush":
                tone = .26 * hi + .64 * low
            else:
                tone = .18 * hi + .67 * math.sin(t * TAU * 393) + .15 * math.sin(t * TAU * 549)
            envelope = min(1, i / 27) * math.exp(-t / decay) * min(1, (size - i) / 128)
            self.samples[(start + i) % self.count] += tone * envelope * level

    def arranging(self):
        t = self.track
        rhythm = {
            # kick locations, secondary percussion, hats, bass triggers
            "pocket": ((0, 7, 11), "rim", (4, 12), (2, 6, 10, 14), (0, 6, 10, 14)),
            "breaks": ((0, 6, 8, 14), "rim", (4, 12), (1, 3, 5, 7, 9, 11, 13, 15), (0, 3, 6, 8, 11, 14)),
            "tide": ((0, 8), "wood", (6, 12), (3, 7, 11, 15), (0, 5, 8, 13)),
            "dune": ((0, 10), "wood", (3, 7, 12, 15), (2, 6, 9, 14), (0, 4, 7, 10, 14)),
            "frost": ((0, 10), "brush", (5, 13), (2, 10, 14), (0, 8, 14)),
            "rail": ((0, 4, 8, 12), "rim", (4, 12), (2, 6, 10, 14), (0, 2, 6, 8, 10, 14)),
        }[t.rhythm]
        kick, other, accents, closed, bass = rhythm
        for bar in range(BARS):
            root, chord = t.chords[bar % len(t.chords)]
            beat = bar * 16
            section = bar // 4
            lift = section == 2
            quiet = section == 1
            for i, step in enumerate(bass):
                degree = (0, 3, 0, 2, 3, 5)[i]
                pitch = root - 12 + choose_degree(chord, degree)
                if i == len(bass) - 1 and bar % 4 == 3:
                    pitch = t.chords[(bar + 1) % len(t.chords)][0] - 14
                self.note(beat + step, min(3.8, max(1, (bass + (16,))[i + 1] - step - .35)),
                          pitch, t.bass, .110 if i == 0 else .082)
            for i, step in enumerate(t.arp):
                if quiet and i == 1:
                    continue
                degree = (1, 3, 2, 5, 3, 4)[(i + (1 if lift else 0)) % 6]
                self.note(beat + step, (2.8 if self.name in ("snow", "harbor") else 1.5),
                          root + 12 + choose_degree(chord, degree), t.pad,
                          (.025 if self.name == "arcade" else .033) * (.75 if quiet else 1),
                          attack=.011, tail=.12)
            # Two quiet chord tones; a slow bed rather than a constantly loud
            # tremolo. Station uses staggered tones for alternating rail lights.
            for i, degree in enumerate((2, 5) if section % 2 else (3, 4)):
                self.note(beat + i * (1.5 if self.name == "station" else .25), 13 - i,
                          root + choose_degree(chord, degree), "wave",
                          .019 if self.name in ("snow", "station") else .014,
                          attack=.065, tail=.13)

            phrase = t.melody[(bar + (1 if quiet else 0)) % 2]
            for i, (step, degree, duration) in enumerate(phrase):
                if quiet and i % 3 == 2:
                    continue
                if lift and i in (1, 2):
                    degree = max(0, min(7, degree + (1 if bar % 2 else -1)))
                if bar % 4 == 3 and i == len(phrase) - 1:
                    degree = 1 if bar == 15 else 3
                pitch = root + 12 + choose_degree(chord, degree)
                level = (0.088 if i % 2 == 0 else .071) * t.lead_gain
                if quiet:
                    level *= .77
                self.note(beat + step, duration, pitch, t.lead, level, tail=.10)
                if i in (0, 2) and self.name not in ("arcade", "classic"):
                    self.note(beat + step + 1.44, duration * .67, pitch,
                              t.lead, level * .21, tail=.12)
                if lift and i == 1:
                    self.note(beat + step + .27, duration, root + 12 + choose_degree(chord, max(0, degree - 2)),
                              "round", level * .28, tail=.07)
            for i, step in enumerate(kick):
                if not (quiet and i % 2):
                    self.drum(beat + step, "kick", .087 if self.name in ("snow", "harbor") else .118)
            for i, step in enumerate(accents):
                self.drum(beat + step, other, .052 if quiet else .072)
            for i, step in enumerate(closed):
                if quiet and i % 2 == 1:
                    continue
                self.drum(beat + step, "hat", .029 if i % 2 == 0 else .021)
            if bar in (3, 7, 11, 15):
                self.drum(beat + 13.55, "wood" if self.name == "desert" else "hat", .051)
                self.drum(beat + 15.55, other, .031)

    def output_pcm(self, path):
        signal = self.samples
        # A four-millisecond raised-cosine stitch is below cue granularity;
        # it brings both decoded IMA4 packet boundary sides close to zero.
        for i in range(SILENCE):
            scale = .5 - .5 * math.cos(math.pi * i / SILENCE)
            signal[i] *= scale
            signal[-i - 1] *= scale
        raw_rms = math.sqrt(sum(x * x for x in signal) / len(signal))
        gain = .069 / raw_rms
        peak = max(abs(x) for x in signal) * gain
        gain *= min(1, .42 / peak)
        data = array("h", (round(max(-.5, min(.5, x * gain)) * 32767) for x in signal))
        if sys.byteorder != "little":
            data.byteswap()
        with wave.open(str(path), "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(RATE)
            out.writeframes(data.tobytes())


def run(*args):
    subprocess.run(args, check=True)


def verify(file, work, expected):
    decoded = work / "decoded.wav"
    decoded.unlink(missing_ok=True)
    run("/usr/bin/afconvert", str(file), str(decoded), "-f", "WAVE", "-d", f"LEI16@{RATE}")
    # afconvert emits extensible PCM WAV, which Python 3.9 wave cannot read.
    raw = decoded.read_bytes()
    assert raw[:4] == b"RIFF" and raw[8:12] == b"WAVE"
    chunks = {}
    offset = 12
    while offset + 8 <= len(raw):
        size = struct.unpack_from("<I", raw, offset + 4)[0]
        chunks[raw[offset:offset + 4]] = raw[offset + 8:offset + 8 + size]
        offset += 8 + size + (size & 1)
    f = chunks[b"fmt "]
    codec, channels, rate, _, block, bits = struct.unpack_from("<HHIIHH", f)
    assert (channels, rate, block, bits) == (1, RATE, 2, 16)
    assert codec == 1 or (codec == 65534 and f[24:40].hex() == "0100000000001000800000aa00389b71")
    pcm = chunks[b"data"]
    assert len(pcm) == expected * block, f"{file.name}: frame padding"
    data = array("h")
    data.frombytes(pcm)
    if sys.byteorder != "little":
        data.byteswap()
    peak = max(abs(x) for x in data) / 32768
    rms = math.sqrt(sum(x * x for x in data) / len(data)) / 32768
    seam = abs(data[0] - data[-1]) / 32768
    assert .10 < peak < .50 and .029 < rms < .12 and seam < .012, (file.name, peak, rms, seam)
    print(f"{file.name}: {expected/RATE:.2f}s | {file.stat().st_size//1024} KiB | "
          f"peak {20*math.log10(peak):.1f} dBFS | RMS {20*math.log10(rms):.1f} dBFS | "
          f"seam {seam:.5f}", flush=True)


def main():
    output = Path(__file__).resolve().parent.parent / "Music"
    output.mkdir(exist_ok=True)
    requested = sys.argv[1:] or list(TRACKS)
    with tempfile.TemporaryDirectory(prefix="pixel-music-") as tmp:
        scratch = Path(tmp)
        for name in requested:
            track = TRACKS[name]
            render = Render(name, track)
            render.arranging()
            source, caf = scratch / f"{name}.wav", scratch / f"{name}.caf"
            render.output_pcm(source)
            run("/usr/bin/afconvert", str(source), str(caf), "-f", "caff", "-d", f"ima4@{RATE}")
            verify(caf, scratch, render.count)
            (output / caf.name).write_bytes(caf.read_bytes())


if __name__ == "__main__":
    main()
