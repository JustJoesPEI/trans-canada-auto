#!/usr/bin/env python3
"""Sheets for the style tour (tools/style_tour.sh).

    python3 tools/style_sheet.py NOW_DIR REFS_DIR OUT_DIR
        OUT_DIR/tour.jpg     every picture in NOW_DIR, labelled
        OUT_DIR/compare.jpg  each picture approved (REFS_DIR) against now
    python3 tools/style_sheet.py --approve NOW_DIR REFS_DIR [NAME_PREFIX...]
        copies NOW_DIR's pictures (only those whose names start with one of
        the prefixes, when given: approve only what Joe named) into REFS_DIR (as 960 px JPEGs, small
        enough to keep in the repository) and writes REFS_DIR/APPROVED.md
        with the date and commit.

Needs Pillow.
"""

import datetime
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 960, 540
PAD = 36


def font(size):
    for p in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "C:/Windows/Fonts/arialbd.ttf"]:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def pictures(d):
    if not os.path.isdir(d):
        return []
    return sorted(f for f in os.listdir(d) if f.lower().endswith((".png", ".jpg")))


def stem(f):
    return os.path.splitext(f)[0]


def fit(path):
    im = Image.open(path).convert("RGB")
    im.thumbnail((W, H))
    canvas = Image.new("RGB", (W, H), (24, 24, 26))
    canvas.paste(im, ((W - im.width) // 2, (H - im.height) // 2))
    return canvas


def tour(now, out):
    files = pictures(now)
    if not files:
        print("style_sheet: no pictures in", now)
        return
    rows = (len(files) + 1) // 2
    sheet = Image.new("RGB", (W * 2, (H + PAD) * rows), (24, 24, 26))
    d = ImageDraw.Draw(sheet)
    f = font(20)
    for i, name in enumerate(files):
        x, y = (i % 2) * W, (i // 2) * (H + PAD)
        d.text((x + 10, y + 7), stem(name), fill=(235, 235, 235), font=f)
        sheet.paste(fit(os.path.join(now, name)), (x, y + PAD))
    sheet.save(os.path.join(out, "tour.jpg"), quality=85)
    print("style_sheet:", os.path.join(out, "tour.jpg"))


def compare(now, refs, out):
    now_files = {stem(f): f for f in pictures(now)}
    ref_files = {stem(f): f for f in pictures(refs)}
    names = sorted(set(now_files) | set(ref_files))
    if not names:
        return
    sheet = Image.new("RGB", (W * 2, (H + PAD) * len(names)), (24, 24, 26))
    d = ImageDraw.Draw(sheet)
    f = font(20)
    for i, n in enumerate(names):
        y = i * (H + PAD)
        for col, (label, files, base) in enumerate([("approved", ref_files, refs), ("now", now_files, now)]):
            x = col * W
            d.text((x + 10, y + 7), "%s  (%s)" % (n, label), fill=(235, 235, 235) if col else (190, 190, 190), font=f)
            if n in files:
                sheet.paste(fit(os.path.join(base, files[n])), (x, y + PAD))
            else:
                d.text((x + 20, y + PAD + 20), "none yet", fill=(160, 160, 160), font=f)
    sheet.save(os.path.join(out, "compare.jpg"), quality=85)
    print("style_sheet:", os.path.join(out, "compare.jpg"))


def approve(now, refs, only=None):
    files = pictures(now)
    if only:
        # Only the pictures Joe named (by name prefix: s_car_civique, t03).
        files = [f for f in files if any(stem(f).startswith(o) for o in only)]
    if not files:
        print("style_sheet: nothing to approve in", now)
        return 1
    os.makedirs(refs, exist_ok=True)
    # Only what was taken this time is replaced: approving a cars-only
    # tour keeps the approved town and props as they were.
    for f in files:
        old = os.path.join(refs, stem(f) + ".jpg")
        if os.path.exists(old):
            os.remove(old)
    for f in files:
        im = Image.open(os.path.join(now, f)).convert("RGB")
        im.thumbnail((W, H))
        im.save(os.path.join(refs, stem(f) + ".jpg"), quality=82)
    try:
        commit = subprocess.check_output(["git", "rev-parse", "--short", "HEAD"], text=True).strip()
    except Exception:
        commit = "?"
    with open(os.path.join(refs, "APPROVED.md"), "a") as fh:
        fh.write("\n- **%s, commit %s:** %d pictures approved by Joe (%s ...). Say what in a\n"
                 "  line here: approve only what he named.\n"
                 % (datetime.date.today().isoformat(), commit, len(files), ", ".join(stem(f) for f in files[:4])))
    print("style_sheet: approved %d pictures into %s" % (len(files), refs))
    return 0


def main():
    a = sys.argv[1:]
    if a and a[0] == "--approve":
        return approve(a[1], a[2], a[3:])
    now, refs, out = a
    os.makedirs(out, exist_ok=True)
    tour(now, out)
    compare(now, refs, out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
