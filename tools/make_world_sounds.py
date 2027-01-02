#!/usr/bin/env python3
"""Synthesizes the town's own sounds: the air, the harbour, the birds, the
bells, the crossings and footsteps. WorldAmbience and Footsteps play them.

    pip install numpy scipy
    python3 tools/make_world_sounds.py            # writes sounds/world/...
    python3 tools/make_world_sounds.py --wav      # also keeps .wav copies (for listening; not committed)
    python3 tools/make_world_sounds.py --only gull,bell

Like the car sounds (tools/make_car_sounds.py), nothing here is a recording
and none of it is a beep: each sound is built from what makes it.

  * Beds (stereo loops, seamless, 30 s): the breeze (gusting air, the low
    push and the whistle round corners); leaves (thousands of tiny
    crackles, more of them in each gust); the harbour (a low swell, and
    small waves slapping the shore, each leaving a fizz of bursting bubbles,
    a bubble being a tone that rises as it shrinks); the town (far traffic
    with the highs taken off by the air, a car swelling past now and then,
    rooftop fans downtown); a field in the afternoon (crickets, each one
    chirping its few pulses at its own pace and distance).
  * Birds: black-capped chickadee (the two-note "fee-bee" and the buzzy
    "chick-a-dee-dee"), white-throated sparrow (the "oh sweet Canada
    Canada" whistle), robin (caroling phrases), song sparrow (notes, a
    trill, a buzz), goldfinch (the bouncing twitter), crows (a harsh,
    rough-voiced caw: a pulse train with a subharmonic, through a bird's
    formants) and herring gulls (the long call, the mew, the alarm).
  * A dog behind the houses, a car door somewhere.
  * Church bells: a real bell's partials (hum, prime, tierce, quint,
    nominal and up, each ringing on at its own rate, each a close pair
    that beats), struck with a clank.
  * Crossings: the accessible walk signal's "cuckoo" and "chirp" and its
    locator tock, from a small speaker in a box on the pole.
  * Footsteps on pavement, grass, gravel and soft ground: heel then sole,
    each a thump and a click through the shoe, with the ground's own
    grains (grit, blades, stones) crushed under it.

Output is Ogg Vorbis in sounds/world/. Seeded: rebuilding gives the same files.
"""

import argparse
import os
import shutil
import subprocess
import sys
import wave

import numpy as np
from scipy import signal

FS = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "sounds", "world")
BED_S = 30.0

# ------------------------------------------------------------------------------------------
# Building blocks
# ------------------------------------------------------------------------------------------


def sos_filter(x, kind, f, order=2):
    nyq = FS / 2
    if kind == "band":
        sos = signal.butter(order, [f[0] / nyq, min(f[1] / nyq, 0.99)], "bandpass", output="sos")
    else:
        sos = signal.butter(order, min(f / nyq, 0.99), kind, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, f, order=2):
    return sos_filter(x, "low", f, order)


def hp(x, f, order=2):
    return sos_filter(x, "high", f, order)


def bp(x, lo, hi, order=2):
    return sos_filter(x, "band", (lo, hi), order)


def reson(x, f, q):
    """A single resonance (a ringing mode) at f Hz."""
    b, a = signal.iirpeak(min(f, FS / 2 - 100) / (FS / 2), q)
    return signal.lfilter(b, a, x)


def pink(rng, n):
    """Noise falling 3 dB an octave (the sound of most of nature's noise)."""
    white = rng.standard_normal(n)
    spec = np.fft.rfft(white)
    f = np.fft.rfftfreq(n, 1 / FS)
    f[0] = f[1]
    spec /= np.sqrt(f)
    y = np.fft.irfft(spec, n)
    return y / (np.std(y) + 1e-12)


def brown(rng, n, corner=40.0):
    y = lp(rng.standard_normal(n), corner, 1)
    return y / (np.std(y) + 1e-12)


def wander(rng, n, hz, lo=0.0, hi=1.0, loop=True):
    """A smooth random curve between lo and hi, about `hz` changes a second;
    with loop, it ends where it starts."""
    k = max(4, int(n / FS * hz) + 1)
    pts = rng.random(k)
    if loop:
        pts[-1] = pts[0]
    x = np.linspace(0, k - 1, n)
    from scipy.interpolate import CubicSpline
    cs = CubicSpline(np.arange(k), pts, bc_type="periodic" if loop else "not-a-knot")
    y = np.clip(cs(x), 0.0, 1.0)
    return lo + (hi - lo) * y


def tone(freq, amp, harmonics=((1, 1.0),), phase0=0.0):
    """A voice following a frequency curve, with its harmonics."""
    ph = 2 * np.pi * np.cumsum(freq) / FS + phase0
    y = np.zeros_like(ph)
    for h, a in harmonics:
        mask = (freq * h) < FS / 2 - 500
        y += a * np.sin(h * ph) * mask
    return y * amp


def curve(points, n):
    """A piecewise-linear curve through (share of the way, value) points."""
    xs, ys = zip(*points)
    return np.interp(np.linspace(0, 1, n), xs, ys)


def env(n, attack, release, shape=1.0):
    """Rises over `attack` s, falls over the last `release` s."""
    e = np.ones(n)
    a = max(1, int(attack * FS))
    r = max(1, int(release * FS))
    e[:a] = np.linspace(0, 1, a) ** shape
    e[-r:] *= np.linspace(1, 0, r) ** shape
    return e


def place(out, clip, at):
    i = int(at * FS)
    if i >= len(out):
        return
    j = min(len(out), i + len(clip))
    out[i:j] += clip[: j - i]


def place_loop(out, clip, at):
    """Adds a clip, wrapping round the end (for loops)."""
    i = int(at * FS) % len(out)
    for k in range(0, len(clip), len(out)):
        part = clip[k:k + len(out)]
        first = min(len(part), len(out) - i)
        out[i:i + first] += part[:first]
        if first < len(part):
            out[: len(part) - first] += part[first:]


def seamless(x, n, fade_s=2.0):
    """x is longer than n by the fade: the tail is crossfaded over the head
    (equal power, as these are noisy), so it loops with no join to hear."""
    f = int(fade_s * FS)
    out = x[:n].copy()
    t = np.linspace(0, np.pi / 2, f)
    out[:f] = x[n:n + f] * np.cos(t) + x[:f] * np.sin(t)
    return out


def air(x, dist):
    """What the air does to a sound `dist` metres off: the highs go first,
    and a little of the ground's reflection smears it."""
    if dist <= 1:
        return x
    cut = float(np.clip(16000.0 / (1.0 + dist / 60.0), 1200.0, 16000.0))
    y = lp(x, cut, 2)
    d = int(FS * 0.004 * min(dist / 100.0, 1.0)) + 1
    y[d:] += 0.35 * y[:-d]
    return y


# ------------------------------------------------------------------------------------------
# Beds
# ------------------------------------------------------------------------------------------


def bed_breeze(rng, n):
    gust = wander(rng, n, 0.12) ** 1.6
    flutter = wander(rng, n, 1.5, 0.7, 1.0)
    body = bp(pink(rng, n), 60, 900) * (0.25 + gust) * flutter
    rush = bp(pink(rng, n), 700, 3500) * (0.05 + gust ** 2) * 0.5
    # The whistle: air round a corner, a narrow band that drifts with the gust.
    w = rng.standard_normal(n)
    whistle = np.zeros(n)
    fc = 900 + 700 * gust
    for k in range(0, n, 4096):
        seg = w[k:k + 4096 + 512]
        whistle[k:k + 4096] = reson(seg, float(fc[k]), 18)[:min(4096, n - k)]
    whistle *= gust ** 3 * 0.18
    return body + rush + whistle


def bed_leaves(rng, n):
    gust = wander(rng, n, 0.15) ** 1.3
    y = hp(pink(rng, n), 1800) * (0.08 + 0.5 * gust) * 0.5
    # Crackles: each leaf knocking another, a few ms of bright noise.
    rate = 30 + 500 * gust # a second
    p = rate / FS
    hits = np.nonzero(rng.random(n) < p)[0]
    crack = np.zeros(n)
    crack[hits] = rng.standard_normal(len(hits)) * (0.4 + rng.random(len(hits)))
    grain = np.exp(-np.arange(int(0.004 * FS)) / (0.0008 * FS)) * rng.standard_normal(int(0.004 * FS))
    crack = np.convolve(crack, grain)[:n]
    crack = bp(crack, 2000, 9000)
    body = bp(pink(rng, n), 600, 3000) * (0.03 + 0.25 * gust) * 0.5
    return y + body + crack * 0.6


def bubble(rng, f0, tau):
    """A bubble bursting at the surface: a tone at the bubble's size that
    rises as it closes (van den Doel's model)."""
    n = int(tau * 6 * FS)
    t = np.arange(n) / FS
    f = f0 * (1.0 + 0.6 * f0 / 1000.0 * t / tau * 0.1)
    return np.sin(2 * np.pi * np.cumsum(f) / FS) * np.exp(-t / tau)


def lap(rng):
    """One small wave meeting the shore: the slap, the wash back, the fizz."""
    dur = rng.uniform(1.4, 2.6)
    n = int(dur * FS)
    t = np.arange(n) / FS
    slap = bp(rng.standard_normal(n), 200, rng.uniform(900, 1800)) * np.exp(-t / rng.uniform(0.08, 0.2))
    a = int(rng.uniform(0.02, 0.045) * FS)
    slap[:a] *= np.linspace(0, 1, a) ** 2
    wash_env = np.clip(t / 0.25, 0, 1) * np.exp(-np.maximum(t - 0.25, 0) / rng.uniform(0.4, 0.8))
    wash = lp(pink(rng, n), rng.uniform(700, 1400), 4) * wash_env * 0.5
    fizz = np.zeros(n)
    for _ in range(int(rng.uniform(25, 70))):
        f0 = float(np.exp(rng.uniform(np.log(500), np.log(3500))))
        b = bubble(rng, f0, rng.uniform(0.004, 0.015)) * rng.uniform(0.02, 0.12)
        at = abs(rng.normal(0.35, 0.3))
        place(fizz, b, min(at, dur - 0.1))
    return (slap * rng.uniform(0.5, 1.0) + wash + fizz) * env(n, 0.005, 0.3)


def bed_harbour(rng, n):
    swell = wander(rng, n, 0.13, 0.3, 1.0)
    low = lp(brown(rng, n, 80), 350) * swell * 0.6
    hiss = bp(pink(rng, n), 800, 5000) * (0.02 + 0.06 * swell)
    laps = np.zeros(n)
    t = rng.uniform(0, 1)
    while t < n / FS:
        place_loop(laps, lap(rng) * rng.uniform(0.35, 1.0), t)
        t += rng.uniform(1.1, 3.6)
    return low + hiss + laps * 0.9


def bed_town(rng, n):
    # The far roar: tyres on a thousand streets, with the air taking the top.
    hum = lp(pink(rng, n), 700) * wander(rng, n, 0.08, 0.6, 1.0)
    hum += lp(brown(rng, n, 60), 200) * 0.6
    # A car passing a block or two off: a swell of road noise.
    passes = np.zeros(n)
    t = rng.uniform(0, 2)
    while t < n / FS:
        d = rng.uniform(3, 7)
        m = int(d * FS)
        e = np.exp(-((np.arange(m) / m - 0.5) / 0.18) ** 2)
        c = lp(pink(rng, m), rng.uniform(500, 1400)) * e
        place_loop(passes, c * rng.uniform(0.3, 0.9), t)
        t += rng.uniform(1.5, 5.0)
    # Rooftop fans and the odd idling truck: low steady tones, wavering.
    fans = np.zeros(n)
    for f in (rng.uniform(58, 64), rng.uniform(88, 96), rng.uniform(118, 124)):
        fr = f * wander(rng, n, 0.2, 0.995, 1.005)
        fans += tone(fr, 0.05 * wander(rng, n, 0.1, 0.3, 1.0), ((1, 1.0), (2, 0.5), (3, 0.2)))
    return hum * 0.5 + passes + fans


def cricket(rng, f):
    """One chirp: a few pulses, each a wing stroke ringing at the insect's pitch."""
    pulses = int(rng.integers(3, 6))
    gap = rng.uniform(0.028, 0.04)
    n = int((pulses * gap + 0.05) * FS)
    y = np.zeros(n)
    pl = int(rng.uniform(0.012, 0.02) * FS)
    tt = np.arange(pl) / FS
    p = np.sin(2 * np.pi * f * tt) * np.sin(np.pi * np.arange(pl) / pl) ** 2
    p += 0.15 * np.sin(2 * np.pi * 2 * f * tt) * np.sin(np.pi * np.arange(pl) / pl) ** 2
    for i in range(pulses):
        place(y, p * (1.0 - 0.1 * i), i * gap)
    return y


def bed_field(rng, n):
    y = np.zeros(n)
    for _ in range(9):
        f = rng.uniform(4200, 5200)
        dist = rng.uniform(4, 40)
        gain = 1.0 / (1 + dist / 6)
        period = rng.uniform(0.45, 0.9)
        t = rng.uniform(0, period)
        c = air(cricket(rng, f), dist)
        while t < n / FS:
            place_loop(y, c * gain * rng.uniform(0.8, 1.0), t)
            t += period * rng.uniform(0.95, 1.05)
    # A grasshopper's dry buzz now and then.
    t = rng.uniform(0, 4)
    while t < n / FS:
        d = rng.uniform(0.6, 1.6)
        m = int(d * FS)
        rasp = (np.sin(2 * np.pi * rng.uniform(25, 40) * np.arange(m) / FS) > 0.3).astype(float)
        b = bp(rng.standard_normal(m), 5000, 11000) * lp(rasp, 400) * env(m, 0.05, 0.15)
        place_loop(y, b * rng.uniform(0.012, 0.03), t)
        t += rng.uniform(3, 9)
    return y + bp(pink(rng, n), 3000, 9000) * 0.01


BEDS = {"breeze": bed_breeze, "leaves": bed_leaves, "harbour": bed_harbour, "town": bed_town, "field": bed_field}


def render_bed(name, seed):
    n = int(BED_S * FS)
    m = n + int(2.0 * FS)
    chans = []
    for ch in range(2):
        rng = np.random.default_rng(seed * 10 + ch)
        chans.append(seamless(BEDS[name](rng, m), n))
    # A little of each side in the other, so it's wide but not hollow.
    l, r = chans
    return np.stack([l * 0.85 + r * 0.15, r * 0.85 + l * 0.15], axis=-1)


# ------------------------------------------------------------------------------------------
# Birds
# ------------------------------------------------------------------------------------------

WHISTLE = ((1, 1.0), (2, 0.04))


def note(f_points, dur, amp_points=((0, 0), (0.1, 1), (0.85, 1), (1, 0)), harm=WHISTLE, vib=(0, 0), rng=None):
    n = int(dur * FS)
    f = curve(f_points, n)
    if vib[0]:
        f = f * (1 + vib[1] * np.sin(2 * np.pi * vib[0] * np.arange(n) / FS))
    return tone(f, curve(amp_points, n), harm)


def song(parts):
    """(at seconds, clip) pieces into one clip."""
    end = max(at + len(c) / FS for at, c in parts) + 0.05
    y = np.zeros(int(end * FS))
    for at, c in parts:
        place(y, c, at)
    return y


def chickadee_feebee(rng):
    s = rng.uniform(0.96, 1.04)
    fee = note(((0, 4050 * s), (1, 3950 * s)), 0.38)
    bee_amp = ((0, 0), (0.08, 1), (0.4, 1), (0.48, 0.35), (0.56, 1), (0.9, 0.9), (1, 0))
    bee = note(((0, 3550 * s), (1, 3450 * s)), 0.34, bee_amp)
    y = song([(0, fee), (0.42, bee * 0.85)])
    if rng.random() < 0.5:
        y = song([(0, y), (len(y) / FS + rng.uniform(1.2, 2.0), y * 0.95)])
    return y


def chickadee_call(rng):
    parts = []
    chick = note(((0, 7500), (1, 3600)), 0.05, harm=((1, 1.0), (2, 0.2)))
    parts.append((0, chick))
    parts.append((0.08, note(((0, 6500), (1, 3900)), 0.04, harm=((1, 1.0), (2, 0.2))) * 0.8))
    t = 0.16
    for i in range(int(rng.integers(3, 6))):
        m = int(0.14 * FS)
        f = curve(((0, 3600), (0.5, 3900), (1, 3500)), m)
        # The "dee" is a buzz: the voice switched on and off some 300 times a
        # second, which smears each harmonic into a band.
        buzz = (0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(280, 340) * np.arange(m) / FS)) ** 4
        d = tone(f * 0.5, env(m, 0.01, 0.04) * buzz, tuple((h, 1.0 / h ** 0.5) for h in range(1, 9)))
        d += 0.2 * bp(rng.standard_normal(m), 3000, 8000) * buzz * env(m, 0.01, 0.04)
        parts.append((t, d * 0.7))
        t += 0.17
    return song(parts)


def whitethroat(rng):
    s = rng.uniform(0.95, 1.05)
    lo, hi = 3200 * s, 4300 * s
    parts = [(0, note(((0, lo), (1, lo * 0.99)), 0.55, vib=(6, 0.002))),
             (0.6, note(((0, hi), (1, hi * 0.995)), 0.5, vib=(6, 0.002)))]
    t = 1.15
    for _ in range(int(rng.integers(3, 5))):
        trip = [note(((0, hi * 1.01), (1, hi * 0.99)), 0.11),
                note(((0, hi * 0.93), (1, hi * 0.92)), 0.09),
                note(((0, hi * 0.92), (1, hi * 0.9)), 0.1)]
        for k, c in enumerate(trip):
            parts.append((t + k * 0.12, c * 0.85))
        t += 0.4
    return song(parts)


def robin(rng):
    parts = []
    t = 0.0
    for _ in range(int(rng.integers(3, 6))):
        base = rng.uniform(2100, 3000)
        for _ in range(int(rng.integers(2, 4))):
            d = rng.uniform(0.12, 0.22)
            shape = rng.integers(3)
            if shape == 0:
                fp = ((0, base * 0.9), (0.5, base * 1.15), (1, base))
            elif shape == 1:
                fp = ((0, base * 1.15), (1, base * 0.85))
            else:
                fp = ((0, base), (0.3, base * 1.2), (1, base * 0.9))
            parts.append((t, note(fp, d, harm=((1, 1.0), (2, 0.12), (3, 0.03))) * rng.uniform(0.6, 1.0)))
            t += d + rng.uniform(0.04, 0.09)
        t += rng.uniform(0.35, 0.8)
    return song(parts)


def song_sparrow(rng):
    parts = []
    t = 0.0
    for _ in range(3):
        parts.append((t, note(((0, 2600), (1, 2500)), 0.07, harm=((1, 1.0), (2, 0.1)))))
        t += 0.17
    t += 0.05
    for _ in range(int(rng.integers(6, 10))):
        parts.append((t, note(((0, 5200), (1, 2800)), 0.035) * 0.7))
        t += 0.055
    m = int(0.35 * FS)
    buzz_f = curve(((0, 3800), (1, 3500)), m)
    am = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 90 * np.arange(m) / FS))
    parts.append((t + 0.05, tone(buzz_f, env(m, 0.02, 0.08) * lp(am, 1500), ((1, 1.0), (2, 0.3))) * 0.5))
    t += 0.45
    parts.append((t, note(((0, 3000), (0.5, 3400), (1, 2700)), 0.12) * 0.8))
    return song(parts)


def goldfinch(rng):
    parts = []
    t = 0.0
    for _ in range(int(rng.integers(2, 4))):
        for k in range(4):
            f = rng.uniform(3000, 4500)
            parts.append((t, note(((0, f * 0.8), (0.5, f * 1.25), (1, f * 0.9)), 0.05, harm=((1, 1.0), (2, 0.15)))))
            t += 0.09
        t += rng.uniform(0.5, 1.0)
    return song(parts)


def caw(rng, f0, dur):
    n = int(dur * FS)
    f = curve(((0, f0 * 0.92), (0.3, f0 * 1.05), (1, f0 * 0.88)), n)
    f *= 1 + 0.02 * rng.standard_normal(n).cumsum() / np.sqrt(n) # jitter
    harm = tuple((h, 1.0 / h ** 0.6) for h in range(1, 14))
    y = tone(f, 1.0, harm)
    y += 0.45 * tone(f * 0.5, 1.0, tuple((h, 1.0 / h) for h in range(1, 10)))
    y += 0.5 * bp(rng.standard_normal(n), 600, 3500)
    y = reson(y, 1150, 3) * 0.6 + reson(y, 2000, 4) * 0.4 + 0.1 * y
    return y * env(n, 0.02, 0.1, 1.5)


def crow(rng):
    f0 = rng.uniform(480, 600)
    parts = []
    t = 0.0
    for _ in range(int(rng.integers(2, 5))):
        parts.append((t, caw(rng, f0 * rng.uniform(0.97, 1.03), rng.uniform(0.28, 0.4))))
        t += rng.uniform(0.5, 0.75)
    return song(parts)


def gull_note(rng, f0, dur, rise=0.45, top=1.6, end=1.05):
    n = int(dur * FS)
    f = curve(((0, f0), (rise, f0 * top), (1, f0 * end)), n)
    harm = ((1, 0.6), (2, 1.0), (3, 0.75), (4, 0.45), (5, 0.25), (6, 0.12), (7, 0.06))
    y = tone(f, 1.0, harm)
    y *= 1 + 0.15 * np.sin(2 * np.pi * rng.uniform(70, 110) * np.arange(n) / FS) # roughness
    y += 0.15 * bp(rng.standard_normal(n), 1500, 5000)
    y = reson(y, 2800, 2) * 0.6 + 0.4 * y
    return y * env(n, 0.03, 0.08, 1.3)


def gull(rng, kind):
    f0 = rng.uniform(800, 1000)
    if kind == 0: # the long call: two long notes, then a run that quickens
        parts = [(0, gull_note(rng, f0, 0.45, 0.3, 1.7, 1.1)), (0.55, gull_note(rng, f0, 0.4, 0.3, 1.7, 1.1))]
        t, gap = 1.05, 0.26
        for _ in range(int(rng.integers(5, 9))):
            parts.append((t, gull_note(rng, f0 * 1.1, 0.16, 0.3, 1.45, 1.2) * 0.85))
            t += gap
            gap = max(0.17, gap * 0.93)
        return song(parts)
    if kind == 1: # the mew, "kee-yow"
        return song([(0, gull_note(rng, f0 * 0.9, 0.55, 0.2, 1.9, 0.95))])
    if kind == 2: # the alarm, "kak-kak-kak"
        parts = []
        for i in range(int(rng.integers(3, 6))):
            parts.append((i * 0.2, gull_note(rng, f0 * 1.2, 0.1, 0.5, 1.2, 1.0)))
        return song(parts)
    return song([(0, gull_note(rng, f0, 0.35, 0.25, 1.8, 1.0)),
                 (rng.uniform(0.9, 1.4), gull_note(rng, f0 * 1.05, 0.3, 0.25, 1.75, 1.0) * 0.8)])


def dog(rng):
    f0 = rng.uniform(380, 520)
    parts = []
    t = 0.0
    for _ in range(int(rng.integers(2, 4))):
        n = int(rng.uniform(0.12, 0.18) * FS)
        f = curve(((0, f0 * 1.15), (0.3, f0), (1, f0 * 0.75)), n)
        y = tone(f, 1.0, tuple((h, 1.0 / h ** 0.8) for h in range(1, 12)))
        y += 0.8 * bp(rng.standard_normal(n), 400, 3000) * np.exp(-np.arange(n) / (0.03 * FS))
        y = reson(y, 800, 2.5) * 0.6 + reson(y, 1700, 3) * 0.3 + 0.1 * y
        parts.append((t, y * env(n, 0.008, 0.06)))
        t += rng.uniform(0.3, 0.55)
    return song(parts)


def door(rng):
    n = int(0.5 * FS)
    t = np.arange(n) / FS
    thump = np.sin(2 * np.pi * rng.uniform(70, 95) * t) * np.exp(-t / 0.07)
    body = reson(rng.standard_normal(n) * np.exp(-t / 0.02), rng.uniform(180, 260), 6) * 0.3
    latch = np.zeros(n)
    place(latch, bp(rng.standard_normal(int(0.01 * FS)), 2000, 6000) * 0.4, 0.004)
    return thump + body + latch


def horn_far(rng, kind):
    """Someone's horn a few blocks off: a pair of diaphragm horns (a low and a
    high, a third or so apart), buzzy with odd harmonics. A tap, a double
    tap, or a lean on it."""
    lo = rng.uniform(380, 440)
    hi = lo * rng.uniform(1.22, 1.28)
    taps = ((0, 0.14), (0.22, 0.16)) if kind == 1 else (((0, 0.9),) if kind == 2 else ((0, 0.25),))
    parts = []
    for at, d in taps:
        n = int(d * FS)
        y = np.zeros(n)
        for f in (lo, hi):
            ph = 2 * np.pi * f * np.arange(n) / FS
            y += np.tanh(3.0 * np.sin(ph)) + 0.3 * np.sin(3 * ph)
        y = reson(y, 2400, 2) * 0.3 + 0.7 * y
        parts.append((at, y * env(n, 0.01, 0.03)))
    return song(parts)


# ------------------------------------------------------------------------------------------
# Bells, crossings
# ------------------------------------------------------------------------------------------

# A tuned bell's partials against its nominal: (ratio, level, seconds to die away by 60 dB).
BELL = ((0.25, 0.5, 14.0), (0.5, 0.7, 9.0), (0.6, 0.55, 6.0), (0.75, 0.25, 4.5), (1.0, 1.0, 4.0),
        (1.25, 0.35, 2.4), (1.5, 0.3, 1.9), (2.0, 0.25, 1.3), (2.5, 0.12, 0.9), (3.0, 0.08, 0.6))


def bell(rng, nominal, length=9.0):
    n = int(length * FS)
    t = np.arange(n) / FS
    y = np.zeros(n)
    for ratio, level, t60 in BELL:
        f = nominal * ratio * rng.uniform(0.998, 1.002)
        beat = rng.uniform(0.4, 1.6) # the pair of modes either side of round
        decay = np.exp(-6.9 * t / t60)
        y += level * decay * (np.sin(2 * np.pi * f * t) + 0.6 * np.sin(2 * np.pi * (f + beat) * t + rng.uniform(0, 6)))
    strike = bp(rng.standard_normal(int(0.03 * FS)), 1500, 8000) * np.exp(-np.arange(int(0.03 * FS)) / (0.006 * FS))
    y[: len(strike)] += strike * 1.5
    y *= env(n, 0.002, 0.5)
    return y


def speaker(y):
    """A small horn speaker in a box: thin, a little hard."""
    y = bp(y, 450, 5000)
    return np.tanh(2.0 * y) / np.tanh(2.0)


def crossing_cuckoo(rng):
    parts = []
    for i, f in enumerate((1100, 880)):
        n = int(0.16 * FS)
        t = np.arange(n) / FS
        sq = np.sign(np.sin(2 * np.pi * f * t)) * 0.5 + 0.5 * np.sin(2 * np.pi * f * t)
        parts.append((i * 0.19, sq * env(n, 0.006, 0.03)))
    return speaker(song(parts))


def crossing_chirp(rng):
    n = int(0.11 * FS)
    f = curve(((0, 2700), (0.6, 3300), (1, 2100)), n)
    y = tone(f, env(n, 0.004, 0.03), ((1, 1.0), (3, 0.3), (5, 0.1)))
    return speaker(song([(0, y), (0.14, y * 0.9)]))


def crossing_tock(rng):
    n = int(0.04 * FS)
    t = np.arange(n) / FS
    y = np.sin(2 * np.pi * 880 * t) * np.exp(-t / 0.008) + 0.5 * bp(rng.standard_normal(n), 1500, 4000) * np.exp(-t / 0.002)
    return speaker(y)


# ------------------------------------------------------------------------------------------
# Footsteps
# ------------------------------------------------------------------------------------------


def grains(rng, n, rate, lo, hi, tau=0.0015, level=1.0, spread=0.06):
    y = np.zeros(n)
    count = int(rng.poisson(rate))
    m = int(tau * 8 * FS)
    k = np.exp(-np.arange(m) / (tau * FS))
    for _ in range(count):
        at = int(abs(rng.normal(0, spread)) * FS)
        if at + m < n:
            y[at:at + m] += rng.standard_normal(m) * k * rng.uniform(0.2, 1.0)
    return bp(y, lo, hi) * level


def hit(rng, n, thump_f, click_lo, click_hi, thump=1.0, click=0.5, tau=0.025):
    t = np.arange(n) / FS
    th = np.sin(2 * np.pi * thump_f * t) * np.exp(-t / tau) * thump
    th += reson(rng.standard_normal(n) * np.exp(-t / 0.004), thump_f * 2.5, 3) * 0.3 * thump
    cl = bp(rng.standard_normal(n), click_lo, click_hi) * np.exp(-t / 0.003) * click
    return th + cl


def step(rng, ground):
    n = int(0.35 * FS)
    y = np.zeros(n)
    sole_at = rng.uniform(0.05, 0.09)
    if ground == "pave":
        y += hit(rng, n, rng.uniform(90, 130), 1500, 6000, 1.0, 0.9)
        place(y, hit(rng, n, rng.uniform(110, 150), 1000, 4000, 0.5, 0.5) * 0.7, sole_at)
        y += grains(rng, n, 6, 3000, 10000, level=0.15, spread=0.08)
        sc = bp(rng.standard_normal(int(0.08 * FS)), 2000, 8000) * env(int(0.08 * FS), 0.02, 0.05) * 0.05
        place(y, sc, sole_at + 0.02)
    elif ground == "grass":
        y += hit(rng, n, rng.uniform(70, 100), 800, 2500, 0.7, 0.1, 0.03)
        y += grains(rng, n, 50, 1500, 9000, tau=0.002, level=0.35, spread=0.07)
        sw = hp(rng.standard_normal(int(0.2 * FS)), 2500) * env(int(0.2 * FS), 0.03, 0.12) * 0.08
        place(y, sw, 0.0)
    elif ground == "gravel":
        y += hit(rng, n, rng.uniform(80, 110), 800, 3000, 0.7, 0.2)
        y += grains(rng, n, 90, 800, 7000, tau=0.0012, level=0.7, spread=0.06)
        place(y, grains(rng, n, 50, 1000, 6000, tau=0.001, level=0.45, spread=0.05), sole_at)
    else: # soft: sand, mud, a field
        y += hit(rng, n, rng.uniform(55, 80), 300, 1200, 0.8, 0.15, 0.045)
        y += grains(rng, n, 25, 400, 3000, tau=0.004, level=0.25, spread=0.08)
        wet = np.zeros(n)
        for _ in range(int(rng.integers(2, 6))):
            place(wet, bubble(rng, float(rng.uniform(300, 900)), rng.uniform(0.006, 0.02)) * 0.15, abs(rng.normal(0.08, 0.05)))
        y += wet
    return y * env(n, 0.001, 0.1)


# ------------------------------------------------------------------------------------------
# What's written
# ------------------------------------------------------------------------------------------


def oneshots():
    """name -> (builder(rng), how many variants)."""
    return {
        "chickadee": (lambda r: chickadee_feebee(r), 3),
        "chickadee_call": (lambda r: chickadee_call(r), 2),
        "whitethroat": (lambda r: whitethroat(r), 2),
        "robin": (lambda r: robin(r), 3),
        "song_sparrow": (lambda r: song_sparrow(r), 2),
        "goldfinch": (lambda r: goldfinch(r), 2),
        "crow": (lambda r: crow(r), 3),
        "gull": (None, 4),
        "dog": (lambda r: dog(r), 3),
        "door": (lambda r: door(r), 3),
        "horn_far": (None, 3),
        "bell_big": (lambda r: bell(r, 560.0, 12.0), 1),
        "bell_small": (lambda r: bell(r, 880.0, 8.0), 1),
        "crossing_cuckoo": (lambda r: crossing_cuckoo(r), 1),
        "crossing_chirp": (lambda r: crossing_chirp(r), 1),
        "crossing_tock": (lambda r: crossing_tock(r), 1),
        "step_pave": (lambda r: step(r, "pave"), 6),
        "step_grass": (lambda r: step(r, "grass"), 6),
        "step_gravel": (lambda r: step(r, "gravel"), 6),
        "step_soft": (lambda r: step(r, "soft"), 6),
    }


def write(path, y, keep_wav, peak=0.89):
    y = np.asarray(y, float)
    y = y / (np.max(np.abs(y)) + 1e-12) * peak
    pcm = (np.clip(y, -0.999, 0.999) * 32767).astype("<i2")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    wav = path[:-4] + ".wav"
    with wave.open(wav, "wb") as w:
        w.setnchannels(1 if y.ndim == 1 else y.shape[1])
        w.setsampwidth(2)
        w.setframerate(FS)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    if not keep_wav:
        os.remove(wav)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--wav", action="store_true", help="keep .wav copies next to the .ogg files")
    ap.add_argument("--only", default="", help="only these (names, comma-separated)")
    args = ap.parse_args()
    if not shutil.which("ffmpeg"):
        sys.exit("needs ffmpeg (for the Ogg Vorbis encode)")
    only = set(s for s in args.only.split(",") if s)
    for i, name in enumerate(BEDS):
        if only and name not in only:
            continue
        write(os.path.join(OUT, "bed_%s.ogg" % name), render_bed(name, 100 + i), args.wav, 0.8)
        print("bed_%s" % name)
    for j, (name, (build, count)) in enumerate(oneshots().items()):
        if only and name not in only:
            continue
        for v in range(count):
            rng = np.random.default_rng(1000 + j * 50 + v)
            y = gull(rng, v) if name == "gull" else (horn_far(rng, v) if name == "horn_far" else build(rng))
            fn = name if count == 1 else "%s_%d" % (name, v)
            write(os.path.join(OUT, fn + ".ogg"), y, args.wav)
        print(name, count)


if __name__ == "__main__":
    main()
