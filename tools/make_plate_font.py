#!/usr/bin/env python3
"""The licence plates' lettering (scripts/vehicles/licence_plate.gd):
textures/vehicles/plate_font.png, white on black. Ten characters a row,
0-9 A-Z, each in a 50 x 56 cell stamped tall and narrow as a real plate's
are; the province's name along the bottom 32 px."""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "textures", "vehicles", "plate_font.png")
FONT = os.path.join(HERE, "..", "branding", "fonts", "LiberationSans-Bold.ttf")
CHARS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
CELL_W, CELL_H, COLS, S = 50, 56, 10, 4


def fitted(text, w, h, pad_w):
    """Text filling w x h exactly up and down, squeezed across to fit."""
    f = ImageFont.truetype(FONT, 240)
    l, t, r, b = f.getbbox(text)
    im = Image.new("L", (r - l, b - t), 0)
    ImageDraw.Draw(im).text((-l, -t), text, font=f, fill=255)
    wide = min(w, round(im.width * h / im.height * 0.8)) if pad_w else w
    return im.resize((wide, h), Image.LANCZOS)


out = Image.new("L", (512, 256), 0)
for i, c in enumerate(CHARS):
    g = fitted(c, CELL_W - 8, CELL_H - 8, True)
    x, y = i % COLS * CELL_W, i // COLS * CELL_H
    out.paste(g, (x + (CELL_W - g.width) // 2, y + 4))
out.paste(fitted("PRINCE EDDIE ISLAND", 496, 24, False), (8, 228))
out.save(OUT, optimize=True)
print("saved", os.path.normpath(OUT), out.size)
