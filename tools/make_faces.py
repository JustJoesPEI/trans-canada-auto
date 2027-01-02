#!/usr/bin/env python3
"""Paint the people's faces: flat, the way a car's lettering is a decal,
on a smooth head (tools/blender/person_body.py), with a whole range of
expressions the game swaps as things happen (HumanoidModel.set_expression).

Drawn bold (thick lids, brows and mouths, the eyes a touch big): the
faces have to read at street distance, not just close up.

Joe (2026-11-30): the sculpted face "looks like it's trying to be real
and it sucks"; paint the nose and the rest on. Then: not deadpan any
more; painted faces can have real expressions, the way printed toy faces
do ("this will help our branding and our own style"). Ours are drawn our
own way on real proportions: dark eyes shaped by the lids, brows that
carry the mood, a nose as one painted hook, mouths as shapes.

The sheet is 4 x 4 tiles: expression e (EXPRESSIONS, in order) for him
in tile 2e, for her in 2e + 1. Each tile is a mask, not a picture, so one
face suits every skin and hair colour (shaders/person.gdshader, FACE):
red = ink (eyes, lines, an open mouth), green = white (the whites of wide
eyes, teeth), blue = a shade of the skin (the nose's side, under the lip),
alpha = the brows, in the hair's colour.

A tile covers the front of the head, 18 cm square: x from -9 to 9 cm,
y from 1.57 to 1.75 m, projected straight on from the front
(PeopleKit, person_kit.gdshader).

    python3 tools/make_faces.py

Needs Pillow. Writes textures/people/faces.png (768 x 768). The order
must match HumanoidModel.EXPRESSIONS.
"""

import math
import os

from PIL import Image, ImageChops, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "textures", "people", "faces.png")
T = 192  # tile: about a pixel a millimetre, plenty at the distances people are seen (and a 768 sheet keeps graphics memory where it was)
SS = 8  # drawn at 8x and scaled down, for clean edges
X0, Y0, SIZE = -0.09, 1.75, 0.18

EYE_X, EYE_Y = 0.033, 1.666
BROW_Y = 1.689
MOUTH_Y = 1.612

# name: eyes, brows, mouth. Lids: "open" how far down the top lid comes
# over the eye (0 wide open, 1 shut), "tilt" its slope (+ the inner corner
# higher: worried; - lower: cross), "low" the bottom lid pushed up by a
# smile. Brows: lift, the inner end's extra lift, arch.
EXPRESSIONS = {
	"neutral": dict(open=0.1, brow=(0.0, 0.0, 0.0), mouth=("curve", 0.017, 0.0007)),
	"smile": dict(open=0.06, low=0.22, brow=(0.001, 0.0, 0.0015), mouth=("curve", 0.019, 0.0042)),
	"laugh": dict(shut="happy", brow=(0.003, 0.0, 0.002), mouth=("open", 0.02, 0.0052, 0.0105, True)),
	"smirk": dict(open=0.35, tilt=-0.1, brow=(0.0, 0.0, 0.0), brow_one=0.004, mouth=("smirk", 0.016, 0.0045)),
	"worried": dict(open=0.15, tilt=0.6, brow=(0.002, 0.0045, 0.0), mouth=("curve", 0.014, -0.0026)),
	"angry": dict(open=0.32, tilt=-0.6, brow=(-0.002, -0.0055, 0.0), brow_thick=1.25, mouth=("curve", 0.016, -0.0042)),
	"shocked": dict(wide=True, brow=(0.007, 0.001, 0.0035), mouth=("o", 0.0068, 0.0095)),
	"unimpressed": dict(open=0.55, brow=(-0.0005, 0.0, 0.0), mouth=("curve", 0.016, -0.0004)),
}


def px(x, y):
	"""Metres on the face to pixels on the tile (drawn at SS); u runs with x."""
	return ((x - X0) / SIZE * T * SS, (Y0 - y) / SIZE * T * SS)


def m(d):
	return d / SIZE * T * SS


def arc(n):
	return [math.pi * i / n for i in range(n + 1)]


class Tile:
	def __init__(self):
		self.ch = {k: Image.new("L", (T * SS, T * SS), 0) for k in "rgba"}
		self.d = {k: ImageDraw.Draw(v) for k, v in self.ch.items()}

	def ellipse(self, c, x, y, rx, ry, v=255):
		a, b = px(x - rx, y + ry), px(x + rx, y - ry)
		self.d[c].ellipse([a, b], fill=v)

	def poly(self, c, pts, v=255):
		self.d[c].polygon([px(x, y) for x, y in pts], fill=v)

	def line(self, c, pts, w, v=255):
		self.d[c].line([px(x, y) for x, y in pts], fill=v, width=max(1, int(m(w))), joint="curve")
		for x, y in (pts[0], pts[-1]):  # round ends
			self.ellipse(c, x, y, w / 2, w / 2, v)

	def image(self):
		# Each mask scaled down on its own (scaling RGBA would multiply the
		# others by the brows' alpha and lose them).
		return Image.merge("RGBA", [self.ch[k].resize((T, T), Image.LANCZOS) for k in "rgba"])


def eye(t, s, e, her):
	"""One eye; s is the side (+1 on +x). The inner corner is toward the nose."""
	x = EYE_X * s
	rx, ry = 0.0068, 0.0075 # a touch big: they read from the street
	inner = x - 0.0112 * s
	outer = x + 0.0112 * s
	if e.get("wide"):
		# Wide open: white round the dark, the lid an arch clear above it.
		t.ellipse("g", x, EYE_Y, 0.0088, 0.0092)
		t.ellipse("r", x, EYE_Y, 0.0042, 0.0042)
		t.line("r", [(x + 0.0088 * math.cos(a), EYE_Y + 0.0092 * math.sin(a)) for a in arc(12)], 0.0013)
		if her:
			t.line("r", [(x + 0.0088 * s, EYE_Y + 0.001), (x + 0.0118 * s, EYE_Y + 0.0045)], 0.0012)
		return
	if e.get("shut") == "happy":
		# Shut with laughing: an arch, high in the middle.
		pts = [(x + 0.0098 * math.cos(a), EYE_Y - 0.002 + 0.0055 * math.sin(a)) for a in arc(12)]
		t.line("r", pts, 0.0029)
		if her:
			t.line("r", [pts[0 if s > 0 else -1], (x + 0.0125 * s, EYE_Y - 0.0002)], 0.0012)
		return
	# The dark of the eye, then the lids cut it: the top lid from the inner
	# to the outer corner (its slope is the mood), arched over the eye the
	# more open it is (a straight cut across a nearly open eye read as a
	# heavy-lidded stare on everyone: the 2027-01-02 people pass), the
	# bottom lid a curve pushed up by a smile.
	t.ellipse("r", x, EYE_Y, rx, ry)
	op = e.get("open", 0.25)
	top = EYE_Y + ry - 2.0 * ry * op
	tilt = e.get("tilt", 0.0) * 0.0045
	yi, yo = top + tilt, top - tilt * 0.4
	lift = ry * 0.45 * max(0.0, 1.0 - op / 0.4)
	lid = []
	for i in range(13):
		f = i / 12.0
		lid.append((inner + (outer - inner) * f, yi + (yo - yi) * f + lift * (math.sin(math.pi * f) - 0.35)))
	t.poly("r", lid + [(outer, yo + 0.03), (inner, yi + 0.03)], 0)
	catch_light(t, x - 0.0019, EYE_Y + 0.0012)
	low = e.get("low", 0.0)
	if low > 0.0:
		cut = [(x + rx * 1.4 * math.cos(a), EYE_Y - ry - 0.001 + 2.0 * ry * low * math.sin(a)) for a in arc(12)]
		t.poly("r", cut + [(x - rx * 1.5, EYE_Y - 0.02), (x + rx * 1.5, EYE_Y - 0.02)], 0)
	# The lid: a heavy line along its edge, a little past the eye each side.
	t.line("r", lid, 0.0027)
	if her:
		t.line("r", [lid[-1], (outer + 0.0034 * s, lid[-1][1] + 0.003)], 0.0013)


def catch_light(t, x, y):
	"""A small white glint in the dark of the eye, always up and to the
	left, where the lids leave it showing: it's what makes a painted eye
	look at something instead of through it."""
	dot = Image.new("L", t.ch["r"].size, 0)
	a, b = px(x - 0.0016, y + 0.0016), px(x + 0.0016, y - 0.0016)
	ImageDraw.Draw(dot).ellipse([a, b], fill=255)
	dot = ImageChops.multiply(dot, t.ch["r"])
	t.ch["r"].paste(ImageChops.subtract(t.ch["r"], dot))
	t.ch["g"].paste(ImageChops.lighter(t.ch["g"], dot))


def brow(t, s, e, her):
	lift, inner_lift, arch = e.get("brow", (0.0, 0.0, 0.0))
	if e.get("brow_one") and s > 0:
		lift += e["brow_one"]
	thick = (0.0033 if her else 0.0048) * e.get("brow_thick", 1.0)
	x = EYE_X * s + 0.002 * s
	hw = 0.0185
	top, bot = [], []
	for i in range(9):
		f = i / 8.0  # 0 inner, 1 outer
		xx = x + (-hw + 2.0 * hw * f) * s
		yy = BROW_Y + lift + inner_lift * (1.0 - f) + arch * math.sin(math.pi * f)
		w = thick * (1.0 - 0.25 * f)
		top.append((xx, yy + w))
		bot.append((xx, yy - w))
	t.poly("a", top + bot[::-1])


def nose(t):
	# One painted hook down the shaded side and along the base, a soft
	# shade beside it.
	t.poly("b", [(-0.0025, 1.664), (-0.0102, 1.637), (-0.0036, 1.632), (0.0012, 1.66)], 130)
	t.line("r", [(-0.0078, 1.648), (-0.0094, 1.6345), (-0.0042, 1.6302), (0.0058, 1.6308)], 0.0022)


def span(w, n):
	return [w * (i / n * 2 - 1) for i in range(n + 1)]


def mouth(t, kind, her):
	k = kind[0]
	if k == "curve":
		w, bend = kind[1], kind[2]
		t.line("r", [(x, MOUTH_Y + bend * (x / w) ** 2 - bend * 0.3) for x in span(w, 8)], 0.0028)
		t.ellipse("b", 0.0, MOUTH_Y - 0.0055 - max(0.0, bend) * 0.2, 0.012, 0.0028, 150 if her else 110)
	elif k == "smirk":
		w, up = kind[1], kind[2]
		t.line("r", [(x, MOUTH_Y + up * max(0.0, x / w) ** 2.2) for x in span(w, 8)], 0.0028)
		t.ellipse("b", -0.002, MOUTH_Y - 0.0055, 0.011, 0.0026, 150 if her else 110)
	elif k == "open":
		# Open: the top edge bent like a smile (or flat for a snarl), the
		# bottom deeper; teeth along the top.
		w, bend, depth, teeth = kind[1:]
		top = [(x, MOUTH_Y + bend * (x / w) ** 2 - bend * 0.3) for x in span(w, 10)]
		bot = [(x, MOUTH_Y - depth * (1.0 - (x / w) ** 2) ** 0.8 + bend * (x / w) ** 2 - bend * 0.3) for x in span(w, 10)]
		t.poly("r", top + bot[::-1])
		if teeth:
			band = [(x * 0.86, y - 0.0003) for x, y in top] + [(x * 0.86, y - min(0.0024, depth * 0.35)) for x, y in top[::-1]]
			t.poly("g", band)
			t.poly("r", band, 0)
		t.ellipse("b", 0.0, min(y for _, y in bot) - 0.0035, 0.011, 0.0024, 140 if her else 100)
	elif k == "o":
		rx, ry = kind[1], kind[2]
		t.ellipse("r", 0.0, MOUTH_Y - 0.002, rx, ry)
		t.ellipse("b", 0.0, MOUTH_Y - 0.002 - ry - 0.0032, 0.009, 0.0022, 120)
	if her and k in ("curve", "smirk"):
		t.ellipse("b", 0.0, MOUTH_Y + 0.0031, 0.0135, 0.002, 100)


def face(e, her):
	t = Tile()
	for s in (-1, 1):
		brow(t, s, e, her)
		eye(t, s, e, her)
	nose(t)
	mouth(t, e["mouth"], her)
	return t.image()


def main():
	sheet = Image.new("RGBA", (T * 4, T * 4), (0, 0, 0, 0))
	for i, (name, e) in enumerate(EXPRESSIONS.items()):
		for her in (False, True):
			n = i * 2 + (1 if her else 0)
			sheet.paste(face(e, her), ((n % 4) * T, (n // 4) * T))
	os.makedirs(os.path.dirname(OUT), exist_ok=True)
	sheet.save(OUT)
	print("wrote", OUT, "expressions:", ", ".join(EXPRESSIONS))


if __name__ == "__main__":
	main()
