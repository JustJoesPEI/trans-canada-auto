#!/usr/bin/env python3
"""Synthesizes the gearbox's click into gear.

    pip install numpy scipy
    python3 tools/make_dash_sounds.py          # writes sounds/cars/shared/...

  * gear_click_0..2.ogg: the lever going into gear and the gearbox taking
    it: a dull thunk through the floor and a small metal snick on top.

Seeded, so rebuilding gives the same files.
"""

import os
import subprocess
import sys
import wave

import numpy as np
from scipy import signal

FS = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds", "cars", "shared")


def click(rng):
    n = int(FS * 0.16)
    t = np.arange(n) / FS
    # The thunk: the lever and the floor ringing low and dying fast.
    f = rng.uniform(150.0, 190.0)
    thunk = np.sin(2 * np.pi * f * t + 0.3 * np.sin(2 * np.pi * f * 1.7 * t)) * np.exp(-t / 0.028)
    thunk += 0.4 * np.sin(2 * np.pi * f * 2.6 * t) * np.exp(-t / 0.012)
    # The snick: a little metal on metal, bright and very short, just ahead.
    noise = rng.standard_normal(n)
    b, a = signal.butter(2, [2200.0 / (FS / 2), 5200.0 / (FS / 2)], btype="band")
    snick = signal.lfilter(b, a, noise) * np.exp(-t / 0.006)
    y = 0.9 * thunk
    lead = int(FS * rng.uniform(0.004, 0.009))
    y[lead:] += 0.55 * snick[: n - lead]
    return y * np.minimum(1.0, t / 0.0008)


def write(name, y):
    y = y / np.max(np.abs(y)) * 0.89
    pcm = (y * 32767).astype("<i2")
    path = os.path.join(OUT, name)
    wav = path[:-4] + ".wav"
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(FS)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", path], check=True)
    os.remove(wav)
    print("wrote", os.path.relpath(path))


def main():
    rng = np.random.default_rng(7)
    for i in range(3):
        write("gear_click_%d.ogg" % i, click(rng))


if __name__ == "__main__":
    sys.exit(main())
