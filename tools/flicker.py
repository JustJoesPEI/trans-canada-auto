#!/usr/bin/env python3
"""How much a view crawls: what a player sees as sparkle and shimmer.

    tools/shot.sh --low --scale=0.6 --no-hud lot+flicker:-2185,-3113,270,-6,2.5
    python3 tools/flicker.py /tmp/tca-shots/lot+flicker [more...]

tools/shot_server.gd saves a "+flicker" shot as frames NAME_f0.png ... with
the camera turned a third of a pixel further each time. Something drawn
smoothly slides across the pixels a little at a time: each pixel's value
changes steadily from frame to frame. Something thinner than a pixel, or a
pattern finer than the pixels, jumps: on in one frame, off in the next.
So the measure is each pixel's second difference over the frames,
|f[i+1] - 2 f[i] + f[i-1]| in brightness (0-255), averaged: near 0 for a
calm picture, high where it sparkles.

Prints the whole picture's score and the worst cells of a 16 x 9 grid
(where to look), and saves NAME_flicker.png: the first frame, dimmed, with
the crawl painted over it in red. Compare a change by its score at the same
spot; one number for the whole view, and the cells say what moved.
"""
import glob
import sys

import numpy as np
from PIL import Image


def measure(stem):
    paths = sorted(glob.glob(stem + "_f[0-9]*.png"), key=lambda p: int(p.rsplit("_f", 1)[1][:-4]))
    if len(paths) < 3:
        sys.exit("flicker.py: need at least 3 frames %s_f*.png" % stem)
    frames = [np.asarray(Image.open(p).convert("RGB"), dtype=np.float32) for p in paths]
    lum = [f @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32) for f in frames]
    second = [np.abs(lum[i + 1] - 2.0 * lum[i] + lum[i - 1]) for i in range(1, len(lum) - 1)]
    crawl = np.mean(second, axis=0)
    h, w = crawl.shape
    gy, gx = 9, 16
    cells = []
    for y in range(gy):
        for x in range(gx):
            c = crawl[y * h // gy:(y + 1) * h // gy, x * w // gx:(x + 1) * w // gx]
            cells.append((float(c.mean()), x, y))
    cells.sort(reverse=True)
    base = frames[0] * 0.45
    red = np.clip(crawl * 6.0, 0, 255)
    over = base.copy()
    over[..., 0] = np.clip(base[..., 0] + red, 0, 255)
    Image.fromarray(over.astype(np.uint8)).save(stem + "_flicker.png")
    return float(crawl.mean()), cells[:5]


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    for stem in sys.argv[1:]:
        score, worst = measure(stem.removesuffix(".png").removesuffix("_f0"))
        print("FLICKER %-40s %.2f   worst cells (col,row of 16x9): %s" % (
            stem, score, "  ".join("%d,%d %.1f" % (x, y, v) for v, x, y in worst)))
        print("        map: %s_flicker.png" % stem)


main()
