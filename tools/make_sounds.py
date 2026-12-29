"""Makes the pull chain's click and clack from scratch:  python3 tools/make_sounds.py

Each impact is a tiny burst of noise that sets a few metal tones ringing. Standard library only.
"""
import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets"
RATE = 44100

# start (s), loudness, noise decay (s), [(tone Hz, loudness, decay s)]
CLICK = [
    (0.000, 1.0, 0.0012, [(2450, .55, .007), (4130, .45, .005), (6900, .25, .003)]),
    (0.011, 0.35, 0.0010, [(3300, .5, .005), (5600, .3, .003)]),
]
CLACK = [
    (0.000, 0.6, 0.0012, [(1900, .5, .008), (3700, .4, .005)]),
    (0.022, 1.0, 0.0020, [(980, .6, .014), (1720, .55, .011), (3150, .35, .006), (5200, .2, .003)]),
]


def render(impacts, seconds):
    noise = random.Random(7)  # the same sound every time
    out = [0.0] * int(RATE * seconds)
    for start, loud, noise_decay, tones in impacts:
        first = int(start * RATE)
        for i in range(first, len(out)):
            t = (i - first) / RATE
            v = noise.uniform(-1, 1) * math.exp(-t / noise_decay)
            v += sum(a * math.sin(2 * math.pi * f * t) * math.exp(-t / d) for f, a, d in tones)
            out[i] += loud * v
    peak = max(map(abs, out))
    fade = int(RATE * 0.01)
    return [v / peak * 0.8 * min(1, (len(out) - 1 - i) / fade) for i, v in enumerate(out)]


for name, impacts, seconds in (("sound_1", CLICK, 0.07), ("sound_2", CLACK, 0.11)):
    samples = render(impacts, seconds)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", round(v * 32767)) for v in samples))
