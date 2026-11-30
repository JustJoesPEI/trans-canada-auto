#!/usr/bin/env python3
"""Paint the people's faces: flat, the way a car's lettering is a decal,
on a smooth head (tools/blender/person_body.py). Joe (2026-11-30): the
sculpted face "looks like it's trying to be real and it sucks"; paint the
nose and the rest on.

One face for everyone, the brand: deadpan, level, looking straight at
you. Three designs to choose from, each drawn for him and for her, on a
sheet of 4 x 2 tiles:

    0 A  "lidded":  dark eyes under a heavy flat lid, level brows, the nose
                    a painted line, a straight mouth
    1 A  hers
    2 B  "dots":    dot eyes, thin brows, a shadow under the nose, a short
                    mouth; the least drawn
    3 B  hers
    4 C  "almond":  white almonds with dark irises and a lid line, nostrils,
                    a straight mouth; the most drawn
    5 C  hers

Each tile is a mask, not a picture, so one face suits every skin and hair
colour (shaders/person.gdshader, FACE): red = ink (eyes, lines), green =
the whites of the eyes, blue = a shade of the skin (the nose's side, under
the lip), alpha = the brows, in the hair's colour.

A tile covers the front of the head, 18 cm square: x from -9 to 9 cm
(the person's right on the left), y from 1.57 to 1.75 m, as projected
straight on from the front (BodyBuilder._handmade_mesh).

    python3 tools/make_faces.py

Needs Pillow. Writes textures/people/faces.png (2048 x 1024).
"""

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "textures", "people", "faces.png")
T = 512  # tile
SS = 4  # drawn at 4x and scaled down, for clean edges
X0, Y0, SIZE = -0.09, 1.75, 0.18

EYE_X, EYE_Y = 0.033, 1.666
BROW_Y = 1.689
MOUTH_Y = 1.612


def px(x, y):
	"""Metres on the face to pixels on the tile (drawn at SS)."""
	# u runs with x, as BodyBuilder projects it.
	return ((x - X0) / SIZE * T * SS, (Y0 - y) / SIZE * T * SS)


def m(d):
	return d / SIZE * T * SS


class Tile:
	def __init__(self):
		self.ch = {k: Image.new("L", (T * SS, T * SS), 0) for k in "rgba"}
		self.d = {k: ImageDraw.Draw(v) for k, v in self.ch.items()}

	def ellipse(self, c, x, y, rx, ry, v=255):
		a, b = px(x - rx, y + ry), px(x + rx, y - ry)
		self.d[c].ellipse([a, b], fill=v)

	def rect(self, c, x0, y0, x1, y1, v=255):
		a, b = px(x0, y1), px(x1, y0)
		self.d[c].rectangle([min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])], fill=v)

	def poly(self, c, pts, v=255):
		self.d[c].polygon([px(x, y) for x, y in pts], fill=v)

	def line(self, c, pts, w, v=255):
		self.d[c].line([px(x, y) for x, y in pts], fill=v, width=max(1, int(m(w))), joint="curve")
		for x, y in (pts[0], pts[-1]):  # round ends
			self.ellipse(c, x, y, w / 2, w / 2, v)

	def clear(self, c, x0, y0, x1, y1):
		self.rect(c, x0, y0, x1, y1, 0)

	def image(self):
		# Each mask scaled down on its own (scaling RGBA would multiply the
		# others by the brows' alpha and lose them).
		return Image.merge("RGBA", [self.ch[k].resize((T, T), Image.LANCZOS) for k in "rgba"])


def brows(t, thick, tilt=0.0):
	for s in (-1, 1):
		x = EYE_X * s + 0.002 * s
		hw = 0.0185
		# Level, squared off: a bar of hair, the inner end a touch lower
		# with `tilt` (a little worried, never angry).
		y_in, y_out = BROW_Y - tilt, BROW_Y + tilt
		xi, xo = x - hw * s, x + hw * s
		t.poly("a", [(xi, y_in + thick), (xo, y_out + thick * 0.8), (xo, y_out - thick * 0.8), (xi, y_in - thick)])


def lidded(t, her):
	brows(t, 0.0028 if her else 0.0042)
	for s in (-1, 1):
		x = EYE_X * s
		# The eye: a dark oval, its top cut off flat by the lid.
		t.ellipse("r", x, EYE_Y, 0.0068, 0.0058)
		lid = EYE_Y + 0.0018
		t.clear("r", x - 0.008, lid, x + 0.008, lid + 0.01)
		# The lid: a heavy flat bar across, a little past the eye each side.
		t.rect("r", x - 0.0118, lid - 0.0006, x + 0.0118, lid + 0.0016)
		if her:
			# A small flick at the outer corner.
			t.poly("r", [(x + 0.0118 * s, lid - 0.0006), (x + 0.0152 * s, lid + 0.0036), (x + 0.0108 * s, lid + 0.0016)])
	# The nose: one line down its shaded side, turning along the base.
	t.poly("b", [(-0.0025, 1.664), (-0.0105, 1.636), (-0.0035, 1.631), (0.0015, 1.66)], 150)
	t.line("r", [(-0.007, 1.652), (-0.0095, 1.634), (-0.004, 1.6295), (0.007, 1.6305)], 0.0017)
	# The mouth: straight, closed; a shade under the lower lip.
	t.line("r", [(-0.019, MOUTH_Y), (0.019, MOUTH_Y)], 0.0021)
	t.ellipse("b", 0.0, MOUTH_Y - 0.0055, 0.014, 0.0032, 120 if not her else 170)
	if her:
		t.ellipse("b", 0.0, MOUTH_Y + 0.0032, 0.015, 0.0022, 110)


def dots(t, her):
	brows(t, 0.0022 if her else 0.003, 0.0006)
	for s in (-1, 1):
		x = EYE_X * s
		t.ellipse("r", x, EYE_Y - 0.0005, 0.0047, 0.0047)
		if her:
			t.line("r", [(x + 0.0058 * s, EYE_Y + 0.0018), (x + 0.0085 * s, EYE_Y + 0.0042)], 0.0013)
	# A shadow under the nose: a soft wedge, no outline.
	t.poly("b", [(-0.011, 1.629), (0.011, 1.629), (0.004, 1.6255), (-0.004, 1.6255)], 190)
	t.poly("b", [(-0.003, 1.662), (-0.0095, 1.632), (-0.004, 1.632)], 110)
	t.line("r", [(-0.013, MOUTH_Y), (0.013, MOUTH_Y)], 0.0019)
	t.ellipse("b", 0.0, MOUTH_Y - 0.005, 0.011, 0.0028, 110 if not her else 160)


def almond(t, her):
	brows(t, 0.0026 if her else 0.0038)
	for s in (-1, 1):
		x = EYE_X * s
		# The white: an almond, pointed at the corners.
		w, h = 0.0125, 0.0055
		pts = []
		for i in range(25):
			f = i / 24.0
			xx = x - w + 2 * w * f
			yy = h * (1 - (2 * f - 1) ** 2) ** 0.85
			pts.append((xx, EYE_Y + yy * 0.9))
		for i in range(24, -1, -1):
			f = i / 24.0
			xx = x - w + 2 * w * f
			yy = h * (1 - (2 * f - 1) ** 2) ** 0.85
			pts.append((xx, EYE_Y - yy * 0.75))
		t.poly("g", pts)
		# The iris, under the lid; then the lid line along the top.
		t.ellipse("r", x, EYE_Y - 0.0005, 0.0052, 0.0052)
		t.clear("r", x - 0.01, EYE_Y + 0.004, x + 0.01, EYE_Y + 0.012)
		top = [(xx, yy) for xx, yy in pts[:25]]
		t.line("r", top, 0.0016)
		if her:
			t.line("r", [top[-1 if s > 0 else 0], (x + 0.0158 * s, EYE_Y + 0.0035)], 0.0014)
	t.poly("b", [(-0.003, 1.664), (-0.0105, 1.635), (-0.0035, 1.632)], 120)
	for s in (-1, 1):
		t.ellipse("r", 0.0058 * s, 1.6312, 0.0021, 0.0013)
	t.line("r", [(-0.018, MOUTH_Y), (0.018, MOUTH_Y)], 0.0019)
	t.ellipse("b", 0.0, MOUTH_Y - 0.0052, 0.0135, 0.003, 130 if not her else 180)
	if her:
		t.ellipse("b", 0.0, MOUTH_Y + 0.003, 0.0145, 0.0021, 110)


def main():
	sheet = Image.new("RGBA", (T * 4, T * 2), (0, 0, 0, 0))
	for i, draw in enumerate((lidded, dots, almond)):
		for her in (False, True):
			t = Tile()
			draw(t, her)
			n = i * 2 + (1 if her else 0)
			sheet.paste(t.image(), ((n % 4) * T, (n // 4) * T))
	os.makedirs(os.path.dirname(OUT), exist_ok=True)
	sheet.save(OUT)
	print("wrote", OUT)


if __name__ == "__main__":
	main()
