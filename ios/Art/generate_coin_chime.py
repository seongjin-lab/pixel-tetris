"""Render the original, two-strike pickup jingle; no third-party audio."""
from math import exp, pi, sin
from pathlib import Path
import struct
import wave

rate = 22050
samples = []
for i in range(int(rate * .44)):
    t = i / rate
    value = 0.
    for start, pitch, gain in [(0., 1046.50, .38), (.107, 1567.98, .30)]:
        dt = t - start
        if dt < 0:
            continue
        attack = min(1., dt / .003)
        value += gain * attack * (sin(2*pi*pitch*dt)*exp(-17*dt)
                                   + .22*sin(2*pi*pitch*2.43*dt)*exp(-35*dt)
                                   + .10*sin(2*pi*pitch*3.47*dt)*exp(-63*dt))
    samples.append(int(min(1., max(-1., value)) * min(1., (.44 - t)/.025) * 32767))
path = Path(__file__).resolve().parents[2] / "sounds" / "coin.wav"
with wave.open(str(path), "wb") as output:
    output.setparams((1, 2, rate, 0, "NONE", "not compressed"))
    output.writeframes(struct.pack("<" + "h" * len(samples), *samples))
