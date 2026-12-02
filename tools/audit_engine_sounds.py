#!/usr/bin/env python3
"""Measures every car's engine sounds, the way CarAudio plays them.

    python3 tools/audit_engine_sounds.py              # every engine folder
    python3 tools/audit_engine_sounds.py civique pony_gt
    python3 tools/audit_engine_sounds.py --plots DIR  # also a spectrogram sheet per car

For each engine folder in sounds/cars it lists:

  * where it came from (engine.json "source", else synthesized) and its
    rev ladder against the car's idle and redline in CarModels: how far
    the game has to pitch a clip at idle, at the redline, and at worst
    between two rungs (past about 1.25 the tone goes chipmunk or slurred);
  * each clip's loop seam: the jump at the join against the clip's
    biggest usual sample-to-sample changes ("click", over 1.5 is a click),
    and the change of tone across the join against the usual
    frame-to-frame change ("seam", over 2.5 you hear the loop);
  * loudness per rung (RMS dB) on and off the throttle, and the biggest
    step between neighbouring rungs (a step you hear as the revs sweep);
  * tone: how much of the sound is in the firing's harmonics (low =
    noisy or hissy), the spectral centroid (high = thin or buzzy), and
    the on/off difference in level and brightness;
  * the crossfade: half-way between two rungs both clips are pitched to
    the same revs and mixed; if their firing lines don't land on the same
    frequencies the mix beats or smears ("blend" = the mix's harmonic
    share against the two clips' own, 1.0 is clean).

Nothing is written unless --plots is given.
"""

import argparse
import json
import os
import re
import subprocess
import sys

import numpy as np
from scipy import signal

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CARS = os.path.join(ROOT, "sounds", "cars")
FS = 44100


def load(path):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(FS), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, "<f4").astype(np.float64)


def models():
    """idle and redline per model id, and the "sound" a model borrows, from CarModels."""
    src = open(os.path.join(ROOT, "scripts", "vehicles", "car_models.gd")).read()
    out = {}
    starts = [(m.start(), m.group(1)) for m in re.finditer(r'\n\t"([a-z_]+)": \{', src)]
    for i, (s, mid) in enumerate(starts):
        e = starts[i + 1][0] if i + 1 < len(starts) else len(src)
        body = src[s:e]
        m = re.search(r'"idle_rpm":\s*([\d.]+),\s*"redline_rpm":\s*([\d.]+)', body)
        if not m:
            continue
        real = re.search(r'"real": \{"car": "([^"]+)"', body)
        snd = re.search(r'\n\t\t"sound":\s*"([^"]*)"', body)
        out[mid] = {"idle": float(m.group(1)), "redline": float(m.group(2)),
                    "real": real.group(1) if real else "", "sound": snd.group(1) if snd else mid}
    return out


def cylinders(car):
    """Firings per two turns, from make_car_sounds.py's ENGINES (4 if unknown)."""
    try:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import make_car_sounds as mcs
        cfg = mcs.ENGINES.get(car)
        if cfg and not cfg.get("electric"):
            return len(cfg["firings"])
    except Exception:
        pass
    return {"pony_gt": 8, "civique": 4}.get(car, 4)


def rms_db(y):
    return 20 * np.log10(np.sqrt(np.mean(y ** 2)) + 1e-12)


def seam(y):
    """(click, seam): the join's sample jump and tone change against the clip's usual."""
    d = np.abs(np.diff(y))
    jump = abs(y[0] - y[-1])
    click = jump / (np.percentile(d, 99) + 1e-9)
    n = 2048
    y2 = np.concatenate([y[-4 * n:], y[: 4 * n]])
    f, t, S = signal.stft(y2, FS, nperseg=n, noverlap=n // 2)
    L = np.log(np.abs(S) + 1e-6)
    flux = np.sqrt(np.mean(np.diff(L, axis=1) ** 2, axis=0))
    mid = len(flux) // 2
    at = flux[mid - 1:mid + 1].max()
    usual = np.median(np.concatenate([flux[: mid - 2], flux[mid + 2:]]))
    return click, at / (usual + 1e-9)


def harmonic_share(y, f0, n_harm=24):
    """Share of energy (20 Hz to 6 kHz) within a few Hz of the half-order lines of f0/2."""
    nper = 1 << 15
    f, P = signal.welch(y, FS, nperseg=min(nper, len(y)))
    band = (f > 20) & (f < 6000)
    base = f0 / 2.0  # half orders: a four-stroke's cycle rate
    mask = np.zeros_like(f, bool)
    k = 1
    while k * base < 6000:
        mask |= np.abs(f - k * base) < max(3.0, k * base * 0.012)
        k += 1
    return P[band & mask].sum() / (P[band].sum() + 1e-20)


def centroid(y):
    f, P = signal.welch(y, FS, nperseg=8192)
    band = f < 10000
    return float((f[band] * P[band]).sum() / (P[band].sum() + 1e-20))


def pitch(y, ratio):
    """Plays y at ratio times its speed (as AudioStreamPlayer.pitch_scale)."""
    idx = np.arange(0, len(y) - 1, ratio)
    return np.interp(idx, np.arange(len(y)), y)


def blend_check(a, ra, b, rb, cyl, rng):
    """Half-way between rungs ra and rb: the mix's harmonic share against the clips' own."""
    mid = np.sqrt(ra * rb)
    pa, pb = pitch(a, mid / ra), pitch(b, mid / rb)
    n = min(len(pa), len(pb))
    f0 = mid / 60.0 * cyl / 2.0  # firing frequency
    own = 0.5 * (harmonic_share(pa[:n], mid / 60.0) + harmonic_share(pb[:n], mid / 60.0))
    shares = []
    for k in range(4):  # the game starts each loop at a random place
        o = rng.integers(0, n)
        mix = (pa[:n] + np.roll(pb[:n], o)) * 0.7071
        shares.append(harmonic_share(mix, mid / 60.0))
    return min(shares) / (own + 1e-9), f0


def audit(car, info, plots, rng):
    d = os.path.join(CARS, car)
    files = os.listdir(d)
    rungs = sorted(int(f[3:-4]) for f in files if f.startswith("on_") and f.endswith(".ogg"))
    if not rungs:
        return None
    eng = {}
    if "engine.json" in files:
        eng = json.load(open(os.path.join(d, "engine.json")))
    src = eng.get("source", "synth")
    pe = float(eng.get("pitch_exponent", 1.0))
    cyl = cylinders(car)
    users = [m for m, v in info.items() if v["sound"] == car]
    spec = info.get(car) or (info[users[0]] if users else None)
    lines = []
    head = f"== {car} ({src}, {cyl} cyl, {len(rungs)} rungs {rungs[0]}-{rungs[-1]})"
    if spec:
        head += f"  game idle {spec['idle']:.0f}, redline {spec['redline']:.0f}"
        if spec["real"]:
            head += f"\n   real: {spec['real']}"
    lines.append(head)
    if users and users != [car]:
        lines.append(f"   played by: {', '.join(users)}")
    issues = []
    if spec:
        idle, red = spec["idle"], spec["redline"]
        p_idle = (idle / rungs[0]) ** pe
        p_red = (red * 1.05 / rungs[-1]) ** pe
        gaps = [(rungs[i + 1] / rungs[i]) ** pe for i in range(len(rungs) - 1)]
        lines.append(f"   pitch at idle x{p_idle:.2f}, at redline x{p_red:.2f}, worst half-gap x{np.sqrt(max(gaps)):.2f}"
                     f" (rungs {max(gaps):.2f} apart)")
        if p_idle < 0.9:
            issues.append(f"lowest rung {rungs[0]} well above idle {idle:.0f}: idle pitched down x{p_idle:.2f}")
        if p_red > 1.12:
            issues.append(f"top rung {rungs[-1]} below redline {red:.0f}: pitched up x{p_red:.2f}")
        if rungs[-1] > red * 1.25:
            issues.append(f"top rung {rungs[-1]} far past redline {red:.0f} (ladder from the old spec; rungs wasted)")
    rows = []
    clips = {}
    for r in rungs:
        for side in ("on", "off"):
            y = load(os.path.join(d, f"{side}_{r}.ogg"))
            clips[(side, r)] = y
    for r in rungs:
        row = [r]
        for side in ("on", "off"):
            y = clips[(side, r)]
            rr = r ** 1.0
            click, sm = seam(y)
            hs = harmonic_share(y, r / 60.0)
            row += [rms_db(y), click, sm, hs, centroid(y), len(y) / FS]
        rows.append(row)
    lines.append("   rung |  on dB click seam harm cent  len |  off dB click seam harm cent | on-off dB")
    for row in rows:
        r = row[0]
        on, off = row[1:7], row[7:13]
        lines.append(f"   {r:5d} | {on[0]:6.1f} {on[1]:5.2f} {on[2]:4.1f} {on[3]:4.2f} {on[4]:4.0f} {on[5]:4.1f} |"
                     f" {off[0]:6.1f} {off[1]:5.2f} {off[2]:4.1f} {off[3]:4.2f} {off[4]:4.0f} | {on[0] - off[0]:5.1f}")
        for side, v in (("on", on), ("off", off)):
            if v[1] > 1.5:
                issues.append(f"{side}_{r}: click at the loop join ({v[1]:.2f} of a big sample step)")
            if v[2] > 2.5:
                issues.append(f"{side}_{r}: tone jumps at the loop join ({v[2]:.1f}x the usual change)")
        if on[0] - off[0] < 2.0:
            issues.append(f"{r}: on and off barely differ in level ({on[0] - off[0]:.1f} dB)")
    on_db = np.array([row[1] for row in rows])
    steps = np.diff(on_db)
    lines.append(f"   biggest on-throttle level step between rungs: {np.abs(steps).max():.1f} dB"
                 f" (at {rungs[int(np.argmax(np.abs(steps)))]})")
    if np.abs(steps).max() > 3.0:
        issues.append(f"level jumps {np.abs(steps).max():.1f} dB between neighbouring rungs")
    # crossfade
    bl = []
    for i in range(len(rungs) - 1):
        b, f0 = blend_check(clips[("on", rungs[i])], rungs[i] ** pe, clips[("on", rungs[i + 1])], rungs[i + 1] ** pe, cyl, rng)
        bl.append(b)
    lines.append("   blend (on, between rungs): " + " ".join(f"{b:.2f}" for b in bl))
    if min(bl) < 0.75:
        issues.append(f"crossfade smears the firing lines (worst blend {min(bl):.2f})")
    cents = [row[5] for row in rows]
    lines.append(f"   brightness on: {cents[0]:.0f} Hz at idle to {cents[-1]:.0f} Hz on top;"
                 f" harmonic share on {np.mean([row[4] for row in rows]):.2f}, off {np.mean([row[10] for row in rows]):.2f}")
    if issues:
        lines.append("   ISSUES:")
        lines += ["    - " + s for s in issues]
    if plots:
        plot_sheet(car, rungs, clips, plots)
    return "\n".join(lines), issues


def plot_sheet(car, rungs, clips, out):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    os.makedirs(out, exist_ok=True)
    fig, ax = plt.subplots(2, len(rungs), figsize=(2.2 * len(rungs), 6), sharey=True)
    for j, r in enumerate(rungs):
        for i, side in enumerate(("on", "off")):
            y = clips[(side, r)]
            f, t, S = signal.spectrogram(y, FS, nperseg=4096, noverlap=3072)
            a = ax[i, j]
            a.pcolormesh(t, f, 10 * np.log10(S + 1e-12), shading="auto", vmin=-110, vmax=-30, cmap="magma")
            a.set_ylim(0, 2500)
            a.set_title(f"{side} {r}", fontsize=8)
            a.tick_params(labelsize=6)
    fig.suptitle(car)
    fig.tight_layout()
    fig.savefig(os.path.join(out, f"{car}.png"), dpi=80)
    plt.close(fig)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cars", nargs="*")
    ap.add_argument("--plots")
    ap.add_argument("--dir", help="engine folders here instead of sounds/cars (to check new ones)")
    args = ap.parse_args()
    info = models()
    global CARS
    if args.dir:
        CARS = args.dir
    cars = args.cars or sorted(c for c in os.listdir(CARS) if c != "shared" and os.path.isdir(os.path.join(CARS, c)))
    rng = np.random.default_rng(1)
    for c in cars:
        r = audit(c, info, args.plots, rng)
        if r:
            print(r[0])
            print()


if __name__ == "__main__":
    main()
