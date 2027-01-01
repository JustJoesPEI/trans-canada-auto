#!/usr/bin/env python3
"""Draws the paint on the big red year sign at Queen's Wharf (Monuments
"year_sign"): the numbers Downtown Charlatown Inc. puts up on the
waterfront every year, from Joe's photo of 2027 (2027-01-01).

* textures/signs/year_sign_faces.png: the paint on the numbers' faces, two
  cells side by side, each stretched over one numeral's face the way
  Godot's TextMesh lays its front-face UVs (the glyph's box, top down).
  The left cell is the first 2: red, with "P.E.I." in white up its neck.
  The right cell is the first 0: the Island flag painted across it (the
  red chief and its gold lion at the top, the oak and three saplings on
  their island, the red and white border), red at the rim. Everything
  round the paint is plain red, which the other numerals and every side
  are mapped onto, so the whole sign is one texture and one draw call.
* textures/signs/year_sign_edge.png: the platform's front edge, white on
  the dark steel: "#DiscoverCharlatown" at the left end and "Presented by -
  Downtown Charlatown Inc." at the right, as on the real one.

The numerals are Bevan (branding/fonts, SIL OFL), the closest open face to
the real ones' fat serif with a ball on the 2. Run from the repo root:
python3 tools/make_year_sign.py
"""
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "textures" / "signs"
NUMERALS = ROOT / "branding" / "fonts" / "Bevan-Regular.ttf"
SIGN_FONT = ROOT / "branding" / "fonts" / "LiberationSans-Bold.ttf"

# The sign's red: a deep signal red, a step calm (docs/style.md, Fix once).
RED = (196, 30, 36)
WHITE = (246, 244, 238)
GOLD = (238, 186, 44)
GOLD_DARK = (196, 140, 30)
GREEN = (46, 140, 70)
GREEN_DARK = (30, 104, 52)
TRUNK = (110, 78, 46)
STEEL = (38, 40, 42)

CELL_W, CELL_H = 512, 640
# Must match Monuments.YEAR_SIGN_RED_UV: a spot in the left cell, outside
# the 2, that's plain red.
RED_UV = (0.03, 0.03)


def glyph_mask(ch: str, w: int, h: int) -> Image.Image:
    """The numeral's ink stretched to fill w x h, as TextMesh's UVs do."""
    f = ImageFont.truetype(str(NUMERALS), 800)
    box = f.getbbox(ch)
    big = Image.new("L", (box[2] - box[0], box[3] - box[1]), 0)
    ImageDraw.Draw(big).text((-box[0], -box[1]), ch, font=f, fill=255)
    return big.resize((w, h), Image.LANCZOS)


def lettering_on_two(mask: Image.Image) -> Image.Image:
    """'P.E.I.' in white up the 2's neck, rotated to run along it, the
    biggest it fits inside the stroke with a margin."""
    cell = Image.new("RGB", mask.size, RED)
    inner = mask.filter(ImageFilter.MinFilter(31))
    best = None
    for size in range(150, 60, -6):
        f = ImageFont.truetype(str(NUMERALS), size)
        tb = f.getbbox("P.E.I.")
        tw, th = tb[2] - tb[0], tb[3] - tb[1]
        txt = Image.new("L", (tw + 8, th + 8), 0)
        ImageDraw.Draw(txt).text((4 - tb[0], 4 - tb[1]), "P.E.I.", font=f, fill=255)
        for angle in range(28, 56, 3):
            rot = txt.rotate(angle, expand=True, resample=Image.BICUBIC)
            # Search the neck: right of centre, between the bowl and the foot.
            for cy in range(int(mask.height * 0.30), int(mask.height * 0.72), 8):
                for cx in range(int(mask.width * 0.35), int(mask.width * 0.85), 8):
                    x0, y0 = cx - rot.width // 2, cy - rot.height // 2
                    if x0 < 0 or y0 < 0 or x0 + rot.width > mask.width or y0 + rot.height > mask.height:
                        continue
                    region = inner.crop((x0, y0, x0 + rot.width, y0 + rot.height))
                    outside = ImageChops.subtract(rot, region)
                    if outside.getbbox() is None:
                        best = (rot, x0, y0)
                        break
                if best:
                    break
            if best:
                break
        if best:
            break
    if best:
        rot, x0, y0 = best
        cell.paste(Image.new("RGB", rot.size, WHITE), (x0, y0), rot)
    return cell


def lion(d: ImageDraw.ImageDraw, x: float, y: float, s: float) -> None:
    """A gold lion walking left, looking out (the flag's lion passant
    guardant), about 100 x 60 at s = 1, (x, y) its top left."""
    def P(pts):
        return [(x + px * s, y + py * s) for px, py in pts]
    # Body, haunch and chest.
    d.polygon(P([(22, 22), (40, 18), (74, 20), (88, 24), (92, 34), (88, 44), (74, 44),
                 (50, 44), (32, 46), (22, 40)]), fill=GOLD)
    # Legs: two planted, two mid-stride.
    for lx, ly, dx in ((24, 40, -4), (36, 40, 2), (70, 40, -2), (82, 40, 4)):
        d.polygon(P([(lx, ly), (lx + 8, ly), (lx + 8 + dx, ly + 16), (lx + 12 + dx, ly + 18),
                     (lx - 1 + dx, ly + 18), (lx + dx, ly + 16)]), fill=GOLD)
    # The mane and the face turned out to us.
    d.ellipse(P([(4, 4), (36, 38)]), fill=GOLD)
    d.ellipse(P([(10, 10), (30, 32)]), fill=GOLD_DARK)
    d.ellipse(P([(13, 13), (27, 29)]), fill=GOLD)
    # The tail up over the back, a tuft at the end.
    d.line(P([(90, 28), (98, 20), (96, 8), (100, 2)]), fill=GOLD, width=max(2, int(4 * s)))
    d.ellipse(P([(96, -4), (106, 6)]), fill=GOLD)


def oak(d: ImageDraw.ImageDraw, x: float, ground: float, s: float) -> None:
    """An oak: a trunk and a full, round crown (Island trees, style.md)."""
    d.rectangle([x - 4 * s, ground - 34 * s, x + 4 * s, ground], fill=TRUNK)
    for cx, cy, r in ((0, -58, 26), (-18, -48, 18), (18, -48, 18), (-10, -70, 17), (12, -70, 17)):
        d.ellipse([x + (cx - r) * s, ground + (cy - r) * s, x + (cx + r) * s, ground + (cy + r) * s], fill=GREEN)
    for cx, cy, r in ((-12, -46, 9), (10, -62, 8)):
        d.ellipse([x + (cx - r) * s, ground + (cy - r) * s, x + (cx + r) * s, ground + (cy + r) * s], fill=GREEN_DARK)


def flag_on_zero(mask: Image.Image) -> Image.Image:
    """The Island flag painted across the 0, waving, red at the rim."""
    w, h = mask.size
    flag = Image.new("RGB", (w, h), WHITE)
    d = ImageDraw.Draw(flag)
    border = int(w * 0.05)
    # The red and white border: down the fly (right) and along the bottom.
    step = int(w * 0.09)
    for y in range(0, h, step):
        if (y // step) % 2 == 0:
            d.rectangle([w - border, y, w, y + step - 1], fill=RED)
    for x in range(0, w, step):
        if (x // step) % 2 == 0:
            d.rectangle([x, h - border * 3, x + step - 1, h - border * 2], fill=RED)
    d.rectangle([0, h - border * 2, w, h], fill=RED)
    # The top: a white edge, then the red chief with two lions, one seen
    # each side of the 0's hole, as the painter did it.
    chief_top = int(h * 0.1)
    chief_bottom = int(h * 0.36)
    d.rectangle([0, chief_top, w - border, chief_bottom], fill=RED)
    s = w / 330.0
    lion(d, w * 0.1, chief_top + 14 * s, s * 0.8)
    lion(d, w * 0.6, chief_top + 10 * s, s * 0.8)
    # The island: green ground, the big oak on the left, three saplings on
    # the right (from the real one: the oak left of the hole).
    ground = int(h * 0.76)
    d.polygon([(w * 0.04, ground + 10), (w * 0.2, ground - 12), (w * 0.5, ground - 4), (w * 0.8, ground - 16),
               (w * 0.94, ground + 6), (w * 0.9, ground + 24), (w * 0.08, ground + 26)], fill=GREEN)
    oak(d, w * 0.2, ground - 6, s * 1.5)
    for k in range(3):
        oak(d, w * (0.7 + k * 0.085), ground - 10 + k * 3, s * 0.62)
    # Waving: each column slides down with a slow wave, as a flag blowing.
    waved = Image.new("RGB", (w, h), RED)
    for x in range(w):
        dy = int(math.sin(x / w * math.pi * 2.2 + 0.6) * h * 0.025)
        col = flag.crop((x, 0, x + 1, h))
        waved.paste(col, (x, dy))
    # Red at the rim: the flag stops short of the 0's outside edge.
    rim = mask.filter(ImageFilter.MinFilter(25))
    out = Image.new("RGB", (w, h), RED)
    out.paste(waved, (0, 0), rim)
    return out


def faces() -> Image.Image:
    img = Image.new("RGB", (CELL_W * 2, CELL_H), RED)
    img.paste(lettering_on_two(glyph_mask("2", CELL_W, CELL_H)), (0, 0))
    img.paste(flag_on_zero(glyph_mask("0", CELL_W, CELL_H)), (CELL_W, 0))
    # Keep the red spot the plain faces sample red, whatever's painted.
    x, y = int(RED_UV[0] * img.width), int(RED_UV[1] * img.height)
    ImageDraw.Draw(img).rectangle([x - 12, y - 12, x + 12, y + 12], fill=RED)
    return img


# The platform's front edge: 13 m by 0.25 m (Monuments), drawn at the same
# pixels a metre both ways so the letters keep their shape.
EDGE_LENGTH = 13.0
EDGE_HEIGHT = 0.25
EDGE_PX = 315


def edge() -> Image.Image:
    w, h = int(EDGE_LENGTH * EDGE_PX), int(EDGE_HEIGHT * EDGE_PX)
    img = Image.new("RGB", (w, h), STEEL)
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(str(SIGN_FONT), int(h * 0.62))
    y = h * 0.5
    d.text((EDGE_PX * 0.4, y), "#DiscoverCharlatown", font=f, fill=WHITE, anchor="lm")
    d.text((w - EDGE_PX * 0.4, y), "Presented by - Downtown Charlatown Inc.", font=f, fill=WHITE, anchor="rm")
    return img


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    faces().save(OUT / "year_sign_faces.png")
    edge().save(OUT / "year_sign_edge.png")
    print("wrote", OUT / "year_sign_faces.png", OUT / "year_sign_edge.png")


if __name__ == "__main__":
    main()
