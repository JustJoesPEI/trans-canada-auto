# The loads (Cargo.KINDS), modelled in Blender the cars' way: a stringer
# pallet of planed boards, cartons with soft edges under a stretch wrap
# that bellies out between the corners, plump feed sacks, a cube of bricks
# with every face in its mortar, a planked crate with battens and braces,
# a bundle of lumber with sealed ends.
#
#   python3 -I tools/blender/cargo_loads.py data/vehicles/cargo [--count] [--only=crate,...]
#
# Needs Blender's Python module (BPY_PATH, or /tmp/bpyenv/lib). Writes
# DIR/KIND.json for each kind, which Cargo draws (CarBuilder.handmade_file).
# The sizes are read from Cargo.KINDS in scripts/vehicles/cargo.gd, so the
# meshes always fit the loads' collision. Faces -z, bottom at y = 0.
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from shapes import * # Kit, key, lerp, stations, facing, the colours

OUT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith('--') else '/tmp/cargo'
COUNT = '--count' in sys.argv
ONLY = next((a.split('=', 1)[1].split(',') for a in sys.argv if a.startswith('--only=')), None)

# Cargo's numbers.
SRC = open(os.path.join(HERE, '..', '..', 'scripts', 'vehicles', 'cargo.gd')).read()
KINDS = {}
for m in re.finditer(r'"(\w+)": \{\s*"name": "[^"]*", "pallet": (true|false), "mass": [\d.]+,\s*"goods": \[([\d., ]+)\], "colour": "(#[0-9a-f]+)"(.*?)\}', SRC, re.S):
	g = [float(v) for v in m.group(3).split(',')]
	KINDS[m.group(1)] = {"pallet": m.group(2) == 'true', "goods": g, "colour": m.group(4), "skids": '"skids": true' in m.group(5)}


def const(name):
	return float(re.search(r'const %s := ([\d.]+)' % name, SRC).group(1))


PALLET_W, PALLET_L, RUNNER_H, TOP_H, SKID_H = (const(n) for n in ('PALLET_W', 'PALLET_L', 'RUNNER_H', 'TOP_H', 'SKID_H'))


def hexcol(h, m=1.0):
	h = h.lstrip('#')
	return tuple(min(1.0, int(h[i:i + 2], 16) / 255.0 * m) for i in (0, 2, 4)) + (1.0,)


def shade(c, m):
	return tuple(min(1.0, v * m) for v in c[:3]) + (1.0,)


WOOD = (0.62, 0.49, 0.33, 1.0)
NAIL = (0.3, 0.3, 0.3, 1.0)
INK = (0.13, 0.13, 0.13, 1.0)
PAPER = (0.95, 0.95, 0.92, 1.0)
BAND = (0.55, 0.56, 0.58, 1.0)


def rect(c, n, w, h):
	"""The corners of a w by h rectangle on c facing n (an axis)."""
	c = Vector(c)
	n = Vector(n)
	if abs(n.y) > 0.5:
		u, v = Vector((1, 0, 0)), Vector((0, 0, 1))
	elif abs(n.x) > 0.5:
		u, v = Vector((0, 0, 1)), Vector((0, 1, 0))
	else:
		u, v = Vector((1, 0, 0)), Vector((0, 1, 0))
	return [c - u * w * 0.5 - v * h * 0.5, c + u * w * 0.5 - v * h * 0.5, c + u * w * 0.5 + v * h * 0.5, c - u * w * 0.5 + v * h * 0.5]


def pallet(K):
	"""A stringer pallet: three stringers, seven top boards, three bottom
	boards, nail heads. Its top at RUNNER_H + TOP_H."""
	xs = [-PALLET_W * 0.5 + 0.05, 0.0, PALLET_W * 0.5 - 0.05]
	for x in xs:
		K.block((x, RUNNER_H * 0.5, 0.0), (0.1, RUNNER_H - 0.002, PALLET_L), shade(WOOD, 0.88), 'satin', bevel=0.0)
	ends = []
	for x in xs:
		for sz in (-1.0, 1.0):
			ends.append((rect((x, RUNNER_H * 0.5, sz * (PALLET_L * 0.5 + 0.001)), (0, 0, sz), 0.09, RUNNER_H - 0.01), (0, 0, sz)))
	K.faces(ends, shade(WOOD, 0.68), 'satin') # end grain, darker
	nails = []
	for i in range(7):
		z = -PALLET_L * 0.5 + 0.07 + i * (PALLET_L - 0.14) / 6.0
		K.block((0.0, RUNNER_H + TOP_H * 0.5, z), (PALLET_W, TOP_H, 0.12), shade(WOOD, (1.05, 0.96, 1.0, 0.92, 1.03, 0.98, 0.95)[i]), 'satin', bevel=0.0)
		for x in xs:
			for nz in (-0.03, 0.03):
				nails.append((rect((x, RUNNER_H + TOP_H + 0.0008, z + nz), (0, 1, 0), 0.012, 0.012), (0, 1, 0)))
	K.faces(nails, NAIL, 'steel', near=True)
	for z in (-PALLET_L * 0.5 + 0.07, 0.0, PALLET_L * 0.5 - 0.07):
		K.block((0.0, 0.009, z), (PALLET_W, 0.018, 0.14), shade(WOOD, 0.92), 'satin', bevel=0.0)
	return RUNNER_H + TOP_H


def skids(K, g):
	for x in (-g[0] * 0.5 + 0.06, g[0] * 0.5 - 0.06):
		K.block((x, SKID_H * 0.5, 0.0), (0.1, SKID_H, g[2]), shade(WOOD, 0.8), 'satin', bevel=0.0)
		K.faces([(rect((x, SKID_H * 0.5, sz * (g[2] * 0.5 + 0.001)), (0, 0, sz), 0.09, SKID_H - 0.01), (0, 0, sz)) for sz in (-1.0, 1.0)], shade(WOOD, 0.65), 'satin')
	return SKID_H


def wrap(K, g, base, top_frac=0.92):
	"""Stretch wrap round the sides: a faint film, tight round the corners,
	bellying out a little between them, most at mid height."""
	hx, hz = g[0] * 0.5 + 0.012, g[2] * 0.5 + 0.012
	y0, y1 = base - 0.01, base + g[1] * top_frac
	r = 0.03
	outline = [] # (x, z, outward push for the side's middle, or None)
	for cx, cz, a0, side in ((hx - r, hz - r, 0.0, (0.0, 1.0)), (-(hx - r), hz - r, 90.0, (-1.0, 0.0)),
			(-(hx - r), -(hz - r), 180.0, (0.0, -1.0)), (hx - r, -(hz - r), 270.0, (1.0, 0.0))):
		for i in range(3):
			a = math.radians(a0 + 45.0 * i)
			outline.append((cx + math.cos(a) * r, cz + math.sin(a) * r, None))
		# The middle of the side after this corner (the next corner is a
		# quarter turn on), pushed out by the belly.
		mx = side[0] * hx if side[0] else 0.0
		mz = side[1] * hz if side[1] else 0.0
		outline.append((mx, mz, side))

	def build(bm2):
		rows = []
		for k in range(5):
			t = k / 4.0
			y = lerp(y0, y1, t)
			push = 0.006 + 0.012 * math.sin(t * math.pi)
			row = []
			for x, z, side in outline:
				if side:
					x += side[0] * push
					z += side[1] * push
				row.append(bm2.verts.new((x, y, z)))
			rows.append(row)
		n = len(outline)
		for k in range(4):
			for i in range(n):
				j = (i + 1) % n
				f = bm2.faces.new((rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i]))
				f.normal_update()
				c = f.calc_center_median()
				if f.normal.dot(Vector((c.x, 0, c.z))) < 0:
					f.normal_flip()
	K.parts.append((K.mesh_obj('wrap', build), 'glass', (0.9, 0.94, 1.0, 0.16), True, False))


def arrows(K, c, sz):
	"""Two 'this side up' arrows stencilled on a face facing +-z."""
	quads = []
	for dx in (-0.04, 0.04):
		p = Vector(c) + Vector((dx, 0, sz * 0.001))
		quads.append((rect(p, (0, 0, sz), 0.014, 0.06), (0, 0, sz)))
		t = p + Vector((0, 0.03, 0))
		quads.append(([t + Vector((-0.025, 0, 0)), t + Vector((0.025, 0, 0)), t + Vector((0, 0.035, 0))], (0, 0, sz)))
	quads.append((rect(Vector(c) + Vector((0, -0.045, sz * 0.001)), (0, 0, sz), 0.1, 0.008), (0, 0, sz)))
	K.faces(quads, INK, 'lens', near=True)


def boxes(K, g, base, col):
	"""Cartons three high, a little uneven, taped and labelled, corner
	boards up the edges, stretch-wrapped."""
	layers = 3
	tape, labels, print_ = [], [], []
	for row in range(layers):
		for ix in range(2):
			for iz in range(2):
				bx, bz, by = g[0] / 2.0, g[2] / 2.0, g[1] / layers
				cc = shade(col, 1.0 - 0.04 * ((ix + iz + row) % 3))
				jog = Vector((0.006 * ((ix + row) % 2), 0.0, -0.006 * ((iz + row) % 2)))
				bc = Vector((-g[0] * 0.5 + (ix + 0.5) * bx, base + (row + 0.5) * by, -g[2] * 0.5 + (iz + 0.5) * bz)) + jog
				bs = Vector((bx - 0.02, by - 0.015, bz - 0.02))
				K.block(bc, bs, cc, 'satin', bevel=0.012)
				tape.append((rect(bc + Vector((0, bs.y * 0.5 + 0.001, 0)), (0, 1, 0), 0.05, bs.z - 0.02), (0, 1, 0)))
				for sz in (-1.0, 1.0):
					tape.append((rect(bc + Vector((0, bs.y * 0.5 - 0.05, sz * (bs.z * 0.5 + 0.001))), (0, 0, sz), 0.05, 0.09), (0, 0, sz)))
				out = 1.0 if bc.x > 0 else -1.0
				lc = bc + Vector((out * (bs.x * 0.5 + 0.0015), 0.02, 0.0))
				labels.append((rect(lc, (out, 0, 0), 0.14, 0.1), (out, 0, 0)))
				for li in range(3):
					print_.append((rect(lc + Vector((out * 0.001, 0.03 - li * 0.022, -0.02 * (li % 2))), (out, 0, 0), 0.09 - 0.02 * li, 0.008), (out, 0, 0)))
				oz = 1.0 if bc.z > 0 else -1.0
				arrows(K, bc + Vector((0.0, -0.04, oz * (bs.z * 0.5 + 0.0015))), oz)
	K.faces(tape, shade(col, 1.25), 'lens')
	K.faces(labels, PAPER, 'lens')
	K.faces(print_, INK, 'lens', near=True)
	for sx in (-1.0, 1.0):
		for sz in (-1.0, 1.0):
			e = Vector((sx * (g[0] * 0.5 - 0.005), base + g[1] * 0.5, sz * (g[2] * 0.5 - 0.005)))
			K.block(e + Vector((-sx * 0.02, 0, 0)), (0.05, g[1] - 0.02, 0.006), (0.55, 0.45, 0.3, 1.0), 'satin', bevel=0.0)
			K.block(e + Vector((0, 0, -sz * 0.02)), (0.006, g[1] - 0.02, 0.05), (0.55, 0.45, 0.3, 1.0), 'satin', bevel=0.0)
	wrap(K, g, base)


def bricks(K, g, base, col):
	"""A cube of bricks: the mortar-dark block, every brick's face a flat
	quad just off it in one of a few shades, the top course on its beds,
	steel bands both ways."""
	K.block((0.0, base + g[1] * 0.5, 0.0), (g[0] - 0.01, g[1], g[2] - 0.01), shade(col, 0.55), 'satin', bevel=0.0)
	courses = 10
	bh = g[1] / courses
	shades = {}
	for row in range(courses):
		y = base + (row + 0.5) * bh
		for face in range(4):
			along = g[2] if face < 2 else g[0]
			bl = 0.215 if (row + face) % 2 == 0 else 0.1025
			n = int(along / 0.225)
			off = 0.0 if row % 2 == 0 else 0.11
			for i in range(n):
				t = -along * 0.5 + 0.01 + off + i * 0.225 + bl * 0.5
				if t + bl * 0.5 > along * 0.5:
					continue
				k = (i * 7 + row * 3 + face) % 4
				if face < 2:
					sx = -1.0 if face == 0 else 1.0
					q = (rect((sx * g[0] * 0.5, y, t), (sx, 0, 0), bl, bh - 0.012), (sx, 0, 0))
				else:
					sz = -1.0 if face == 2 else 1.0
					q = (rect((t, y, sz * g[2] * 0.5), (0, 0, sz), bl, bh - 0.012), (0, 0, sz))
				shades.setdefault(k, []).append(q)
	nx, nz = int(g[0] / 0.225), int(g[2] / 0.11)
	for i in range(nx):
		for j in range(nz):
			k = (i * 5 + j * 3) % 4
			c = (-nx * 0.1125 + (i + 0.5) * 0.225, base + g[1] + 0.002, -nz * 0.055 + (j + 0.5) * 0.11)
			shades.setdefault(k, []).append((rect(c, (0, 1, 0), 0.213, 0.1), (0, 1, 0)))
	for k, qs in shades.items():
		K.faces(qs, shade(col, (1.0, 0.92, 1.06, 0.86)[k]), 'satin')
	bands(K, g, base, BAND, 'steel')


def bands(K, g, base, col, part, w=0.025):
	"""Bands round the load both ways (or across only, for lumber: w)."""
	t = 0.004
	top = base + g[1]
	for bx in (-g[0] * 0.28, g[0] * 0.28):
		K.block((bx, top + t * 0.5, 0), (w, t, g[2] + t * 2.0), col, part, bevel=0.0)
		for sz in (-1.0, 1.0):
			K.block((bx, base + g[1] * 0.5, sz * (g[2] * 0.5 + t * 0.5)), (w, g[1], t), col, part, bevel=0.0)
	for bz in (-g[2] * 0.28, g[2] * 0.28):
		K.block((0, top + t * 0.5, bz), (g[0] + t * 2.0, t, w), col, part, bevel=0.0)
		for sx in (-1.0, 1.0):
			K.block((sx * (g[0] * 0.5 + t * 0.5), base + g[1] * 0.5, bz), (t, g[1], w), col, part, bevel=0.0)


def sacks(K, g, base, col):
	"""Plump feed sacks five layers high, crosswise in turns, a printed band
	across each, stretch-wrapped."""
	layers = 5
	sh = g[1] / layers
	bands_ = {0: [], 1: []}
	for row in range(layers):
		y = base + (row + 0.5) * sh
		cross = row % 2 == 1
		for i in range(3):
			sc = shade(col, 1.0 - 0.03 * ((i + row) % 3))
			if cross:
				pos = Vector((-g[0] * 0.5 + (i + 0.5) * g[0] / 3.0, y, 0.0))
				size = Vector((g[0] / 3.0 - 0.016, sh, g[2] - 0.02))
			else:
				pos = Vector((0.0, y, -g[2] * 0.5 + (i + 0.5) * g[2] / 3.0))
				size = Vector((g[0] - 0.02, sh, g[2] / 3.0 - 0.016))
			# Round as a full sack: bevelled hard, shaded round.
			K.block(pos, size, sc, 'satin', bevel=min(sh * 0.45, 0.07), segs=2, smooth=True)
			flat = min(sh * 0.45, 0.07)
			if cross:
				q = rect(pos + Vector((0, sh * 0.5 + 0.002, 0)), (0, 1, 0), 0.06, size.z - flat * 2.0)
			else:
				q = rect(pos + Vector((0, sh * 0.5 + 0.002, 0)), (0, 1, 0), size.x - flat * 2.0, 0.06)
			bands_[(i + row) % 2].append((q, (0, 1, 0)))
	K.faces(bands_[0], (0.15, 0.4, 0.2, 1.0), 'lens')
	K.faces(bands_[1], (0.7, 0.15, 0.1, 1.0), 'lens')
	wrap(K, g, base)


def crate(K, g, base, col):
	"""Planks on every face over a dark inside, battens round the edges,
	braces corner to corner on the long sides, stencils."""
	c = Vector((0.0, base + g[1] * 0.5, 0.0))
	K.block(c, (g[0] - 0.02, g[1] - 0.02, g[2] - 0.02), shade(col, 0.5), 'satin', bevel=0.0)
	planks = 7
	ph = g[1] / planks
	for i in range(planks):
		y = base + (i + 0.5) * ph
		pc = shade(col, (1.0, 0.94, 1.04, 0.97, 0.91, 1.02, 0.96)[i])
		for sx in (-1.0, 1.0):
			K.block((sx * (g[0] * 0.5 - 0.009), y, 0), (0.018, ph - 0.006, g[2] - 0.02), pc, 'satin', bevel=0.0)
		for sz in (-1.0, 1.0):
			K.block((0, y, sz * (g[2] * 0.5 - 0.009)), (g[0] - 0.02, ph - 0.006, 0.018), pc, 'satin', bevel=0.0)
	pw = g[0] / planks
	for i in range(planks):
		x = -g[0] * 0.5 + (i + 0.5) * pw
		K.block((x, base + g[1] - 0.009, 0), (pw - 0.006, 0.018, g[2] - 0.02), shade(col, (0.97, 1.02, 0.94, 1.0, 0.96, 1.03, 0.93)[i]), 'satin', bevel=0.0)
	dark = shade(col, 0.75)
	for sy in (-1.0, 1.0):
		for sz in (-1.0, 1.0):
			K.block(c + Vector((0.0, sy * (g[1] * 0.5 - 0.05), sz * (g[2] * 0.5 + 0.012))), (g[0] + 0.02, 0.1, 0.024), dark, 'satin', bevel=0.0)
			K.block(c + Vector((sy * (g[0] * 0.5 + 0.012), 0.0, sz * (g[2] * 0.5 - 0.05))), (0.024, g[1] + 0.02, 0.1), dark, 'satin', bevel=0.0)
			K.block(c + Vector((sy * (g[0] * 0.5 + 0.012), sz * (g[1] * 0.5 - 0.05), 0.0)), (0.024, 0.1, g[2] + 0.02), dark, 'satin', bevel=0.0)
	diag = math.sqrt(g[1] ** 2 + g[2] ** 2) - 0.2
	ang = math.atan2(g[1], g[2])
	for sx in (-1.0, 1.0):
		K.block(c + Vector((sx * (g[0] * 0.5 + 0.012), 0, 0)), (0.024, 0.09, diag - 0.08), dark, 'satin', (-ang, 0, 0), 0.0)
	for sz in (-1.0, 1.0):
		arrows(K, c + Vector((0.18, 0.08, sz * (g[2] * 0.5 + 0.025))), sz)
		K.faces([(rect(c + Vector((-0.2, -0.15, sz * (g[2] * 0.5 + 0.025))), (0, 0, sz), 0.36, 0.06), (0, 0, sz))], (0.6, 0.08, 0.05, 1.0), 'lens')
		K.words('FRAGILE', c + Vector((-0.2, -0.15, sz * (g[2] * 0.5 + 0.0265))), facing((0, 0, sz)), 0.045, PAPER, 'lens')


def lumber(K, g, base, col):
	"""Boards in rows, their ends showing (the far ends dipped in the mill's
	blue sealer), stickers between some rows, the mill's stencil, white
	bands round it."""
	rows, cols = 6, 8
	rh, cw = g[1] / rows, g[0] / cols
	ends_near, ends_far, grain = {}, {}, []
	for row in range(rows):
		for q in range(cols):
			x = -g[0] * 0.5 + (q + 0.5) * cw
			y = base + (row + 0.5) * rh
			k = (row * 3 + q * 5) % 3
			bc = shade(col, (1.0, 0.94, 1.04)[k])
			ln = g[2] - 0.01 * ((q + row) % 3)
			K.block((x, y, 0.0), (cw - 0.006, rh - 0.008, ln), bc, 'satin', bevel=0.0) # square: a chamfer this small only rounds it off far away (the LODs weld it)
			ends_near.setdefault(k, []).append((rect((x, y, -(ln * 0.5 + 0.001)), (0, 0, -1), cw - 0.014, rh - 0.016), (0, 0, -1)))
			ends_far.setdefault(k, []).append((rect((x, y, ln * 0.5 + 0.001), (0, 0, 1), cw - 0.014, rh - 0.016), (0, 0, 1)))
			for sz in (-1.0, 1.0):
				grain.append((rect((x + 0.01 * ((q % 2) * 2 - 1), y + 0.005, sz * (ln * 0.5 + 0.0018)), (0, 0, sz), cw * 0.35, 0.004), (0, 0, sz)))
		if row % 2 == 1 and row < rows - 1:
			for sz2 in (-g[2] * 0.38, 0.0, g[2] * 0.38):
				K.block((0, base + (row + 1) * rh, sz2), (g[0] + 0.01, 0.012, 0.035), shade(col, 0.65), 'satin', bevel=0.0)
	for k in ends_near:
		K.faces(ends_near[k], shade(col, (0.85, 0.8, 0.88)[k]), 'satin')
		blue = tuple(lerp(a, b, 0.6) for a, b in zip(shade(col, (1.0, 0.94, 1.04)[k])[:3], (0.2, 0.42, 0.72))) + (1.0,)
		K.faces(ends_far[k], blue, 'satin')
	K.faces(grain, shade(col, 0.7), 'satin', near=True)
	for sx in (-1.0, 1.0):
		K.faces([(rect((sx * (g[0] * 0.5 + 0.002), base + g[1] * 0.55, -0.6), (sx, 0, 0), 0.7, 0.12), (sx, 0, 0))], (0.1, 0.25, 0.5, 1.0), 'lens')
	t = 0.004
	for bz in (-g[2] * 0.3, g[2] * 0.3):
		K.block((0, base + g[1] + t * 0.5, bz), (g[0] + t * 2.0, t, 0.025), (0.92, 0.92, 0.9, 1.0), 'lens', bevel=0.0)
		for sx in (-1.0, 1.0):
			K.block((sx * (g[0] * 0.5 + t * 0.5), base + g[1] * 0.5, bz), (t, g[1], 0.025), (0.92, 0.92, 0.9, 1.0), 'lens', bevel=0.0)


BUILD = {"pallet_boxes": boxes, "pallet_bricks": bricks, "pallet_sacks": sacks, "crate": crate, "lumber": lumber}

os.makedirs(OUT, exist_ok=True)
for kind, k in KINDS.items():
	if ONLY and kind not in ONLY:
		continue
	K = Kit()
	g = k["goods"]
	base = 0.0
	if k["pallet"]:
		base = pallet(K)
	elif k["skids"]:
		base = skids(K, g)
	if g[1] > 0.0 and kind in BUILD:
		BUILD[kind](K, g, base, hexcol(k["colour"]))
	K.export(os.path.join(OUT, kind + '.json'), None, COUNT, kind)
