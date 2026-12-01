# The Hanaka Civique, the game's three-door hatch, modelled in Blender and
# placed by hand.
#
#   python3 -I tools/blender/civique_body.py data/vehicles/civique_body.json
#   python3 -I tools/blender/civique_body.py data/vehicles/civique_body_parked.json --parked
#
# Needs Blender's Python module (pip install --target DIR bpy; DIR in
# BPY_PATH, or /tmp/bpyenv/lib). CarBuilder reads what it writes (see
# CarBuilder._handmade): every triangle's corners, normals, colour (with
# ambient occlusion where baked), part (paint, glass, satin, lens, chrome,
# rubber) and whether it's near-only small trim; the plate's place; the
# tail lamps' outlines for LampGlow. --parked writes the cheap version for
# street parking (subdivided once, no small trim).
#
# After Joe's reference (a 1992-95 three-door hatch). Every number below is
# a placed point, not a rule: the body's sections station by station,
# where the glass goes on each (the hatch glass wraps round the back
# corners, a thin pillar between it and the quarter window), and the
# parts laid on it (lamps, the door strip, mirrors, handles, the plate).
# The body is a cage with its sharp lines creased, subdivided twice; the
# parts are bevelled blocks or shells laid on the body by rays. Car space:
# x right, y up, the nose toward -z, metres.
import json
import math
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh
from mathutils import Vector, Matrix, Euler

OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/civique_body.json'
PARKED = '--parked' in sys.argv
LAMPS = [] # tail lamps for LampGlow: kind, centre, width, height, normal
MIRRORS = [] # the door mirrors' glass: centre, half width, half height (vectors)

FRONT, REAR = -1.95, 2.12
FA, RA, R = -1.2, 1.37, 0.29
ARCH = R + 0.035
ZA, ZB, ZC, ZD = -0.86, -0.16, 1.6, 2.04 # windscreen foot, top; roof end; hatch foot
ZB_PIL = 0.47 # the B pillar
ZQ = 1.3 # the quarter window ends; the D pillar
ZQ2 = 1.46 # the hatch glass starts on the side
# The side windows: the door's, the quarter's, the hatch's round the corner.
SIDE_PANES = [(ZA + 0.18, ZB_PIL - 0.045), (ZB_PIL + 0.045, ZD - 0.03)]
# The pillar between the quarter window and the hatch glass: a band laid
# across the side glass, sloping forward up it, parallel to the hatch (on
# the real car the hatch's slope runs on into the window's back edge).
# Its front edge: z at the belt, z at the top of the glass; where it ends
# (the side glass ends under it: behind it the pillar is body to the
# hatch, as on Joe's photos of the real car).
D_PILLAR = (1.57, 1.12, None) # between the first try and Joe's line; the edge curves (see BULGE), as on his photo

GLASS = (0.025, 0.03, 0.035, 0.96)
INSIDE_TRIM = [0.46, 0.47, 0.49, 1.0] # the pillars and roof from inside: a '90s Hanaka grey
BLACK = (0.035, 0.035, 0.04, 1.0)
RED = (0.78, 0.07, 0.05, 1.0)
AMBER = (0.98, 0.55, 0.12, 1.0)
CLEAR = (0.86, 0.88, 0.9, 1.0)
WHITE = (1.0, 1.0, 1.0, 1.0)


def key(pts, z):
	"""A smooth curve through hand-placed (z, value) keys (monotone cubic:
	it never overshoots a key, and it doesn't come to a stop at each one,
	which rippled the panels between them)."""
	if z <= pts[0][0]:
		return pts[0][1]
	if z >= pts[-1][0]:
		return pts[-1][1]
	n = len(pts)
	d = [(pts[i + 1][1] - pts[i][1]) / (pts[i + 1][0] - pts[i][0]) for i in range(n - 1)]
	m = [d[0]] + [0.0 if d[i - 1] * d[i] <= 0 else 2.0 / (1.0 / d[i - 1] + 1.0 / d[i]) for i in range(1, n - 1)] + [d[-1]]
	for i in range(n - 1):
		z0, a = pts[i]
		z1, b = pts[i + 1]
		if z <= z1:
			hh = z1 - z0
			t = (z - z0) / hh
			return ((2 * t ** 3 - 3 * t ** 2 + 1) * a + (t ** 3 - 2 * t ** 2 + t) * hh * m[i]
				+ (-2 * t ** 3 + 3 * t ** 2) * b + (t ** 3 - t ** 2) * hh * m[i + 1])
	return pts[-1][1]


# Half width of the body (the widest point of the side).
W = [(FRONT, 0.7), (-1.88, 0.78), (-1.72, 0.82), (-1.4, 0.845), (1.5, 0.845), (1.9, 0.835), (2.04, 0.81), (REAR, 0.76)]
# The bottom of the body: deep bumpers at the ends, the sill between.
YB = [(FRONT, 0.27), (-1.9, 0.215), (-1.78, 0.185), (-1.6, 0.155), (-1.52, 0.2), (1.66, 0.2), (1.72, 0.15), (2.05, 0.15), (REAR, 0.26)]
# The shoulder: the bonnet's edge at the front, the waistline, the hatch's foot.
YS = [(FRONT, 0.56), (-1.88, 0.62), (-1.6, 0.68), (-1.2, 0.73), (ZA, 0.77), (0.0, 0.795), (1.0, 0.815), (1.6, 0.82), (ZD, 0.81), (2.08, 0.78), (REAR, 0.7)]
# The roofline over the cabin: up the windscreen, along, down the hatch.
ROOF = [(ZA, 0.8), (-0.62, 0.99), (-0.38, 1.17), (ZB, 1.3), (0.4, 1.335), (1.3, 1.325), (ZC, 1.3), (1.75, 1.18), (1.92, 0.98), (ZD, 0.83)]
# Half width of the roof's flat top.
WT = [(ZA, 0.66), (ZB, 0.6), (1.2, 0.6), (ZC, 0.61), (ZD, 0.7)]
# The character line on the side (where the strip runs).
LINE_Y = 0.5


BUMP_F = 0.46 # the bumpers' top edges
BUMP_R = 0.5


def lerp(a, b, t):
	return a + (b - a) * t


def smoothstep01(t):
	t = max(0.0, min(1.0, t))
	return t * t * (3 - 2 * t)


def arch_y(z):
	y = 0.0
	for az in (FA, RA):
		d = z - az
		if abs(d) < ARCH:
			y = max(y, R + math.sqrt(ARCH * ARCH - d * d))
	return y


def cabin(z):
	"""0 outside the cabin, 1 where it's full height."""
	if z <= ZA or z >= ZD:
		return 0.0
	return 1.0


def section(z):
	"""Twelve points from the underside's middle round the right side to
	the roof's middle, and their names."""
	w = key(W, z)
	# The arch opening goes up to its full circle (it was cut flat 10 cm
	# short of it); where it leaves only a thin strip of side above it,
	# the side's creases close up into that strip.
	yb = max(key(YB, z), min(arch_y(z), key(YS, z) - 0.1))
	ys = key(YS, z)
	h = ys - yb
	tuck = 0.05
	# The bumpers: ahead of the front arch and behind the rear one the body
	# below the bumper's top edge stands proud of the panel above it, with
	# a crisp edge and a lip tucked under.
	bf = smoothstep01((FA - ARCH - 0.01 - z) / 0.12)
	br = smoothstep01((z - (RA + ARCH + 0.01)) / 0.12)
	b = max(bf, br)
	bt = BUMP_F if bf >= br else BUMP_R
	# The wheel arches: the panel flares out a little round each one.
	fl = 0.0
	for az in (FA, RA):
		d = abs(z - az)
		fl = max(fl, 1.0 - smoothstep01((d - ARCH + 0.05) / 0.25))
	flare = 0.02 * fl * (1.0 - b) # the arches flared out, a blister round each wheel
	line_y = LINE_Y * (1.0 - b) + bt * b
	# Over the arches, where little side is left above the opening, its
	# lines fade into one smooth surface (squeezed together they wobbled).
	k = smoothstep01((h - 0.12) / 0.14)
	side = lambda x: lerp(w - 0.004 + flare * 0.6, x, k)
	pts = [
		(0.0, yb + 0.01, 'under'),
		(w - 0.09 - 0.02 * b, yb, 'under'),
		(w - tuck * (1.0 - 0.8 * fl) + flare * 0.7, yb + min(0.025 + 0.02 * b, h * 0.12), 'rocker'),
		(side(w - 0.012 + flare + 0.016 * b), min(max(yb + 0.12, min(line_y - 0.12 * (1 - b) - 0.1 * b, ys - 0.2)), yb + h * 0.35), 'lower'),
		(side(w + 0.006 + flare * 0.7 + 0.016 * b), min(max(yb + 0.15, min(line_y, ys - 0.12)), yb + h * 0.55), 'line'),
		(side(w - 0.004 + flare * 0.2 - 0.004 * b), min(max(ys - 0.06, min(line_y + 0.03 * b, ys - 0.02)), yb + h * 0.8), 'upper'),
		(w - 0.03, ys, 'shoulder'),
	]
	if cabin(z) > 0.0:
		roof = key(ROOF, z)
		if ZA <= z <= ZB:
			# The windscreen: one smooth curve from its foot to the header
			# (eased between keys, it had small S-bends that read as waves).
			t = (z - ZA) / (ZB - ZA)
			roof = key(ROOF, ZA) + (key(ROOF, ZB) - key(ROOF, ZA)) * t * (1.1 - 0.1 * t)
		wt = key(WT, z)
		h = roof - ys
		# The A pillars: along each side of the windscreen the roof's edge
		# comes in, so a band of paint frames the glass from the scuttle to
		# the roof.
		ap = smoothstep01((z - ZA) / 0.025) * (1.0 - smoothstep01((z - ZB) / 0.02)) # the pillar the same width all the way up
		pts += [
			(w - 0.055, ys + 0.012, 'glass_low'),
			(wt + 0.035, roof - min(0.07, h * 0.3), 'glass_high'),
			(wt - 0.075 * ap, roof - min(0.022, h * 0.1) - 0.012 * ap, 'roof_edge'),
			# Where the windscreen's rubber surround meets the glass.
			(lerp(wt - 0.075 * ap, wt * 0.55, 0.14), roof - min(0.022, h * 0.1) * 0.6 - 0.008 * ap, 'frame'),
			(wt * 0.55, roof + 0.012, 'roof'),
			(0.0, roof + 0.016, 'roof'),
		]
	else:
		# The bonnet (or the boot's top): from the shoulder across, crowned.
		hw = w - 0.03
		pts += [
			(hw - 0.03, ys + 0.006, 'deck'),
			(hw * 0.86, ys + 0.011, 'deck'),
			(hw * 0.72, ys + 0.016, 'deck'),
			(hw * 0.45, ys + 0.022, 'deck'),
			(hw * 0.2, ys + 0.025, 'deck'),
			(0.0, ys + 0.026, 'deck'),
		]
	return pts


def glass_kind(z, seg):
	"""What the face between point seg and seg + 1 is at z: glass, black
	(the B pillar's trim), or paint."""
	if cabin(z) == 0.0:
		return 'paint'
	if seg == 7: # the side band, from the waist to the top of the glass
		if ZB_PIL - 0.045 <= z <= ZB_PIL + 0.045:
			return 'paint' # the B pillar, body colour and wide enough to read
		for z0, z1 in SIDE_PANES:
			if z0 < z < z1:
				# Each pane's front and back edge in black trim (its top and
				# foot are strips laid along it).
				return 'black' if z < z0 + 0.03 or z > z1 - 0.03 else 'glass'
		return 'paint'
	if seg in (9, 10, 11) and ZA + 0.06 < z < ZB - 0.04:
		# The windscreen, inside its A pillars, set in a black rubber
		# surround: round the sides (seg 9) and along the top and bottom.
		if seg == 9 or z < ZA + 0.1 or z > ZB - 0.075:
			return 'black'
		return 'glass'
	if seg in (8, 9, 10, 11):
		if ZC + 0.03 < z < ZD - 0.03:
			# The hatch glass in a black surround (its sides, top and foot),
			# set into the body instead of floating on it.
			if seg == 8 or z < ZC + 0.07 or z > ZD - 0.08:
				return 'black'
			return 'glass' # the hatch
		return 'paint'
	return 'paint'


# The stations: close at the ends, the arches and every glass edge.
zs = set()
z = FRONT
while z < REAR:
	zs.add(round(z, 4))
	z += 0.16
for v in (FRONT, FRONT + 0.03, FRONT + 0.08, FRONT + 0.16, REAR - 0.16, REAR - 0.08, REAR - 0.03, REAR,
		1.47, 1.5, ZA + 0.21, ZB_PIL - 0.075, ZB_PIL + 0.075, ZQ - 0.03, ZQ2 + 0.03, ZD - 0.06, ZC + 0.07, ZD - 0.08, ZA, ZA + 0.06, ZA + 0.1, ZA + 0.18, ZB - 0.075, ZB - 0.04, ZB, ZB_PIL - 0.045, ZB_PIL + 0.045, ZQ, ZQ2, ZC, ZC + 0.03,
		ZD - 0.03, ZD, -0.62, -0.38, 1.68, 1.88):
	zs.add(round(v, 4))
for az in (FA, RA):
	for i in range(13):
		zs.add(round(az - ARCH + 2 * ARCH * i / 12.0, 4))
	# And either side of the arch, where the flare eases into the panel.
	for d in (0.07, 0.16):
		zs.add(round(az - ARCH - d, 4))
		zs.add(round(az + ARCH + d, 4))
zs = sorted(v for v in zs if FRONT <= v <= REAR)
# The cabin starts and ends on a station either side of ZA and ZD: put the
# collapsed (deck) section just outside and the cabin one just inside.
rings = []
for z in zs:
	zz = z
	if abs(z - ZA) < 1e-6:
		zz = ZA + 0.001
	if abs(z - ZD) < 1e-6:
		zz = ZD - 0.001
	half = section(zz)
	ring = [(x, y, z, tag) for x, y, tag in half]
	rings.append(ring)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bm = bmesh.new()
part_l = bm.faces.layers.int.new('part')
col_l = [bm.faces.layers.float.new('c%d' % k) for k in range(4)]
PARTS = ['paint', 'glass', 'satin', 'lens', 'chrome', 'rubber']


def set_face(f, part, col):
	f[part_l] = PARTS.index(part)
	for k in range(4):
		f[col_l[k]] = col[k]


crease_pairs = []
grid = []
for ring in rings:
	row = []
	n = len(ring)
	# Right half, then the left half mirrored back (skipping the centre points).
	for x, y, z, tag in ring:
		row.append((bm.verts.new((x, y, z)), tag))
	for i in range(n - 2, 0, -1):
		x, y, z, tag = ring[i]
		row.append((bm.verts.new((-x, y, z)), tag))
	grid.append(row)
np_ = len(grid[0])
half_n = len(rings[0])
SHARP = {'rocker', 'shoulder', 'glass_low', 'glass_high', 'line'}
for r in range(len(grid) - 1):
	za, zb = rings[r][0][2], rings[r + 1][0][2]
	zm = (za + zb) * 0.5
	for i in range(np_):
		j = (i + 1) % np_
		a, ta = grid[r][i]
		b, tb = grid[r + 1][i]
		c, _ = grid[r + 1][j]
		d, _ = grid[r][j]
		f = bm.faces.new((a, b, c, d))
		# Which segment of the half-section this is (mirrored on the left).
		seg = i if i < half_n - 1 else (np_ - 1 - i)
		kind = glass_kind(zm, seg)
		if kind == 'glass':
			set_face(f, 'glass', GLASS)
		elif kind == 'black':
			set_face(f, 'satin', BLACK)
		elif seg == 0:
			set_face(f, 'satin', (0.06, 0.06, 0.065, 1.0))
		else:
			set_face(f, 'paint', WHITE)
		if ta in SHARP and grid[r + 1][i][1] in SHARP:
			over_arch = min(abs(zm - FA), abs(zm - RA)) < ARCH + 0.03
			if over_arch and ta in ('line', 'lower'):
				pass # over the arch the side's lines close up: left soft, no ripple
			elif over_arch and ta == 'rocker':
				crease_pairs.append((a, b, 0.7)) # the arch's edge: one clean, rounded lip
			else:
				crease_pairs.append((a, b, 0.85 if ta == 'line' else 1.0))
# The nose and the tail: one face each.
for r, flip in ((0, True), (len(grid) - 1, False)):
	vs = [v for v, _ in grid[r]]
	if flip:
		vs = list(reversed(vs))
	f = bm.faces.new(vs)
	set_face(f, 'paint', WHITE)
	for i in range(np_):
		crease_pairs.append((grid[r][i][0], grid[r][(i + 1) % np_][0], 0.9))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
cl = bm.edges.layers.float.new('crease_edge')
for a, b, w in crease_pairs:
	if a.is_valid and b.is_valid:
		e = bm.edges.get((a, b))
		if e is not None:
			e[cl] = max(e[cl], w)
for e in bm.edges:
	if len(e.link_faces) == 2 and e.link_faces[0][part_l] != e.link_faces[1][part_l]:
		e[cl] = 1.0
me = bpy.data.meshes.new('body')
bm.to_mesh(me)
bm.free()
body = bpy.data.objects.new('body', me)
scene.collection.objects.link(body)
sub = body.modifiers.new('s', 'SUBSURF')
sub.levels = 1 if PARKED else 2
sub.render_levels = sub.levels
sub.use_creases = True
bpy.context.view_layer.objects.active = body
bpy.ops.object.modifier_apply(modifier='s')
# Merge the nearly flat stretches (roof, doors, bonnet) the subdivision
# filled with small squares; the curves and creases keep theirs.
# Each part its own material slot first, so the merging stops at their
# edges (a thin paint strip between two panes, the B pillar, stays).
for pn in PARTS:
	body.data.materials.append(bpy.data.materials.get(pn) or bpy.data.materials.new(pn))
pa = body.data.attributes['part'].data
for i, poly in enumerate(body.data.polygons):
	poly.material_index = pa[i].value
# The smooth surface's normals, kept for shading after the merge (long
# thin merged triangles would shade in lumps otherwise).
PRE_N = {}
for v in body.data.vertices:
	PRE_N[(round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5))] = v.normal.copy()
dec = body.modifiers.new('d', 'DECIMATE')
dec.delimit = {'MATERIAL'}
dec.decimate_type = 'DISSOLVE'
dec.angle_limit = math.radians(4.0 if PARKED else 2.5)
dec.use_dissolve_boundaries = False
bpy.ops.object.modifier_apply(modifier='d')


# --- the parts laid on the body --------------------------------------------------------

bpy.context.view_layer.update()
_bvh_mesh = body.data


def hit(origin, direction):
	"""Where a ray from origin along direction meets the body's surface."""
	ok, loc, nrm, _ = body.ray_cast(Vector(origin), Vector(direction).normalized(), distance=5.0)
	return (loc, nrm) if ok else (Vector(origin), Vector(direction) * -1.0)


def on_back(x, y, lift=0.0):
	loc, n = hit((x, y, REAR + 1.0), (0, 0, -1))
	return loc + n * lift, n


def on_front(x, y, lift=0.0):
	loc, n = hit((x, y, FRONT - 1.0), (0, 0, 1))
	return loc + n * lift, n


def on_side(z, y, lift=0.0, s=1.0):
	loc, n = hit((s * 2.0, y, z), (-s, 0, 0))
	return loc + n * lift, n


def facing(n):
	"""A rotation turning a block's +z face to look along n (upright)."""
	n = Vector(n).normalized()
	x = Vector((0, 1, 0)).cross(n)
	if x.length < 1e-4:
		x = Vector((1, 0, 0))
	x.normalize()
	y = n.cross(x).normalized()
	return Matrix((x, y, n)).transposed().to_euler()

def side_x(z, y):
	"""The body's surface at (z, y) on the right."""
	half = section(z if not abs(z - ZA) < 1e-6 else z + 0.001)
	best = 0.0
	for (x0, y0, _), (x1, y1, _) in zip(half[:7], half[1:7]):
		if (y - y0) * (y - y1) <= 0 and abs(y1 - y0) > 1e-6:
			best = max(best, x0 + (x1 - x0) * (y - y0) / (y1 - y0))
	return best or key(W, z)


parts = []


def block(c, size, col, part, rot=(0, 0, 0), bevel=0.006):
	"""A bevelled block: centre, full size, colour, part, rotation (radians, XYZ)."""
	bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
	o = bpy.context.active_object
	o.scale = size
	bpy.ops.object.transform_apply(scale=True)
	if bevel > 0:
		m = o.modifiers.new('b', 'BEVEL')
		m.width = bevel
		m.segments = 2
		bpy.ops.object.modifier_apply(modifier='b')
	o.rotation_euler = rot
	o.location = c
	bpy.ops.object.transform_apply(location=True, rotation=True)
	parts.append((o, part, col))
	return o


for s in (-1.0, 1.0):
	# Headlamps: wide, low, following the nose. Each is a set of shells
	# laid on the body by rays: a black housing, a chrome reflector with a
	# lamp in it, an amber corner, and a clear lens over the lot.
	def lamp_patch(x0, x1, y0, y1, lift, col, part, nx=10, ny=3):
		bm2 = bmesh.new()
		rows = []
		for j in range(ny + 1):
			row = []
			for i in range(nx + 1):
				x = s * lerp(x0, x1, i / nx)
				y = lerp(y0, y1, j / ny)
				c, n = on_front(x, y)
				# Toward its edges each layer comes down to just over the
				# housing, so nothing stands proud of the bonnet's edge.
				edge = min(i, nx - i, j, ny - j)
				k = 1.0 if edge > 0 else 0.45
				row.append(bm2.verts.new(c + n * (0.0015 + (lift - 0.0015) * k)))
			rows.append(row)
		for j in range(ny):
			for i in range(nx):
				bm2.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
		bm2.normal_update()
		for f in bm2.faces:
			if f.normal.z > 0:
				f.normal_flip()
		me2 = bpy.data.meshes.new('lamp')
		bm2.to_mesh(me2)
		bm2.free()
		o2 = bpy.data.objects.new('lamp', me2)
		scene.collection.objects.link(o2)
		parts.append((o2, part, col))
	# One layer of tiles laid on the nose (the housing round the edge, the
	# reflector, the lamp, the amber corner), none over another, and one
	# clear lens over them a clear step out.
	X0, X1, Y0, Y1, NX, NY = 0.2, 0.745, 0.548, 0.645, 16, 4
	grid2 = [[on_front(s * lerp(X0, X1, i / NX), lerp(Y0, Y1, j / NY)) for i in range(NX + 1)] for j in range(NY + 1)]
	tiles = {}
	for j in range(NY):
		for i in range(NX):
			xc = lerp(X0, X1, (i + 0.5) / NX)
			if i == 0 or i == NX - 1 or j == 0 or j == NY - 1:
				key2 = 'housing'
			elif xc > 0.615:
				key2 = 'amber'
			elif 0.37 < xc < 0.47 and 0 < j < NY - 1:
				key2 = 'bulb'
			elif xc > 0.59:
				key2 = 'housing' # the bar between the lamp and the corner
			else:
				key2 = 'reflector'
			tiles.setdefault(key2, []).append((i, j))
	looks = {'housing': ('satin', (0.03, 0.03, 0.035, 1.0)), 'reflector': ('chrome', (0.6, 0.61, 0.63, 1.0)),
		'bulb': ('lens', (0.95, 0.95, 0.9, 1.0)), 'amber': ('lens', AMBER)}

	def tile_mesh(cells, lift, part, col):
		bm2 = bmesh.new()
		vs = {}
		def vert(i, j):
			if (i, j) not in vs:
				c, n = grid2[j][i]
				vs[(i, j)] = bm2.verts.new(c + n * lift)
			return vs[(i, j)]
		for i, j in cells:
			bm2.faces.new((vert(i, j), vert(i + 1, j), vert(i + 1, j + 1), vert(i, j + 1)))
		bm2.normal_update()
		for f in bm2.faces:
			if f.normal.z > 0:
				f.normal_flip()
		me2 = bpy.data.meshes.new('lamp')
		bm2.to_mesh(me2)
		bm2.free()
		o2 = bpy.data.objects.new('lamp', me2)
		scene.collection.objects.link(o2)
		parts.append((o2, part, col))
	for key2, cells in tiles.items():
		tile_mesh(cells, 0.004, looks[key2][0], looks[key2][1])
	tile_mesh([(i, j) for j in range(NY) for i in range(NX)], 0.011, 'glass', (0.8, 0.86, 0.92, 0.2))
	# Tail lamps: across the back under the hatch glass and round onto the
	# sides: red, an amber band, a white reversing lamp inboard.
	for x, wid, col, y, h in ((0.51, 0.42, RED, 0.73, 0.125), (0.55, 0.32, AMBER, 0.65, 0.03), (0.22, 0.12, CLEAR, 0.73, 0.125)):
		c, n = on_back(s * x, y)
		block(c + n * 0.006, (wid, h, 0.03), col, 'lens', facing(n))
		if col == RED:
			# A black housing round it, ribs across the red, a clear cover.
			block(c + n * 0.003, (wid + 0.02, h + 0.02, 0.03), BLACK, 'satin', facing(n), 0.004)
			for k2 in (-1, 1):
				block(c + n * 0.0215 + Vector((0, k2 * h * 0.18, 0)), (wid - 0.02, 0.005, 0.002), (0.5, 0.03, 0.02, 1.0), 'lens', facing(n), 0.0)
			block(c + n * 0.026, (wid - 0.004, h - 0.004, 0.003), (0.95, 0.9, 0.9, 0.18), 'glass', facing(n), 0.0)
		if col in (RED, CLEAR):
			LAMPS.append(['brake' if col == RED else 'reverse', list(c + n * 0.022), wid, h, list(n)])
	for zz in (1.95, 2.02):
		c, n = on_side(zz, 0.74, 0.0, s)
		block(c + n * 0.006, (0.075, 0.1, 0.03), RED, 'lens', facing(n))
	# The door strip, black, along the character line; the door's seams;
	# the handle; the mirror.
	zl0, zl1 = FA + ARCH + 0.06, RA - ARCH - 0.06
	steps = 10
	for i in range(steps):
		za_ = zl0 + (zl1 - zl0) * i / steps
		zb_ = zl0 + (zl1 - zl0) * (i + 1) / steps
		c, n = on_side((za_ + zb_) * 0.5, LINE_Y, 0.0, s)
		block(c + n * 0.008, (zb_ - za_ + 0.004, 0.04, 0.02), BLACK, 'satin', facing(n), 0.0)
	for zz in (ZA - 0.02, ZB_PIL + 0.005):
		top = key(YS, zz) - 0.02
		bot = max(key(YB, zz), arch_y(zz)) + 0.04
		# One continuous thin line laid on the curve of the side, not a
		# stack of blocks (which stepped).
		bm2 = bmesh.new()
		rows = []
		for i in range(15):
			c, n = on_side(zz, bot + (top - bot) * i / 14, 0.0, s)
			c = c + n * 0.0015
			rows.append((bm2.verts.new(c + Vector((0, 0, -0.0032))), bm2.verts.new(c + Vector((0, 0, 0.0032))), n))
		for i in range(14):
			f = bm2.faces.new((rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]))
			f.normal_update()
			if f.normal.dot(rows[i][2]) < 0:
				f.normal_flip()
		me2 = bpy.data.meshes.new('seam')
		bm2.to_mesh(me2)
		bm2.free()
		o2 = bpy.data.objects.new('seam', me2)
		scene.collection.objects.link(o2)
		parts.append((o2, 'satin', BLACK))
	c, n = on_side(0.3, 0.71, 0.0, s)
	block(c + n * 0.008, (0.11, 0.022, 0.018), BLACK, 'satin', facing(n), 0.005)
	# The mirror's sail: a black plastic triangle filling the door glass's
	# front corner (the glass doesn't reach down into it), and the mirror
	# on it, big, reaching out from the corner.
	z0 = SIDE_PANES[0][0]
	yb_ = section(z0)[7][1]
	# Its top corner under the glass's top edge (the A pillar slopes down
	# over the door glass's front, so the glass is short there).
	zt = z0 + 0.1
	yt = min(yb_ + 0.16, section(zt)[8][1] - 0.015)
	corner = [(z0 + 0.004, yb_ + 0.004), (z0 + 0.24, yb_ + 0.004), (zt, yt), (z0 + 0.004, min(yt, section(z0 + 0.004)[8][1] - 0.01))]
	bm2 = bmesh.new()
	fan = []
	for zz, yy in corner:
		c, n = on_side(zz, yy, 0.0, s)
		fan.append((bm2.verts.new(c + n * 0.005), n))
	f = bm2.faces.new([v for v, _ in fan])
	f.normal_update()
	if f.normal.x * s < 0:
		f.normal_flip()
	me2 = bpy.data.meshes.new('sail')
	bm2.to_mesh(me2)
	bm2.free()
	o2 = bpy.data.objects.new('sail', me2)
	scene.collection.objects.link(o2)
	parts.append((o2, 'satin', BLACK))
	c, n = on_side(z0 + 0.03, yb_ + 0.05, 0.0, s)
	block(c + n * 0.02 + Vector((0, 0, 0.01)), (0.05, 0.07, 0.07), BLACK, 'satin', facing(n), 0.012)
	block(c + Vector((s * 0.1, 0.03, 0.0)), (0.17, 0.11, 0.065), BLACK, 'satin', (0, -s * 0.12, -s * 0.06), 0.02)
	gc, gsize, grot = c + Vector((s * 0.11, 0.03, 0.034)), (0.145, 0.088, 0.004), (0, -s * 0.12, -s * 0.06)
	block(gc, gsize, (0.55, 0.58, 0.62, 1.0), 'lens', grot, 0.0)
	# The glass's face toward the driver, for the game's working mirrors
	# (CarMirrors): its centre and half its width and height as vectors.
	gm = Euler(grot, 'XYZ').to_matrix()
	MIRRORS.append([list(gc + gm @ Vector((0, 0, gsize[2] * 0.5))), list(gm @ Vector((gsize[0] * 0.5, 0, 0))), list(gm @ Vector((0, gsize[1] * 0.5, 0)))])
	c, n = on_side(FRONT + 0.26, 0.52, 0.0, s)
	block(c + n * 0.004, (0.07, 0.03, 0.012), AMBER, 'lens', facing(n), 0.004)
# The grille: a slot between the lamps; the bumper's intake under it, its
# slats; the badge.
c, n = on_front(0.0, 0.6)
block(c + n * 0.002, (0.46, 0.05, 0.03), BLACK, 'satin', facing(n))
block(c + n * 0.016, (0.06, 0.034, 0.012), (0.85, 0.85, 0.83, 1.0), 'chrome', facing(n), 0.004)
c, n = on_front(0.0, 0.34)
block(c + n * 0.002, (0.82, 0.09, 0.03), BLACK, 'satin', facing(n))
for i in range(3):
	block(c + n * 0.018 + Vector((0, -0.025 + 0.025 * i, 0)), (0.8, 0.006, 0.008), (0.12, 0.12, 0.13, 1.0), 'satin', facing(n), 0.0)
# The plate's recess on the panel between the tail lamps, the rear wiper,
# the exhaust.
pc, pn = on_back(0.0, 0.56)
block(pc + pn * 0.002, (0.4, 0.14, 0.03), BLACK, 'satin', facing(pn))
block(pc + pn * 0.018, (0.34, 0.11, 0.006), (0.92, 0.92, 0.88, 1.0), 'lens', facing(pn), 0.002)
ok, wc, wn, _ = body.ray_cast(Vector((0.05, 0.95, REAR + 1.0)), Vector((0, 0, -1)), distance=3.0)
if ok:
	# On the hatch glass, near its foot: cast from behind, so it can't
	# miss and hang in the air.
	block(wc + wn * 0.01 + Vector((0.12, 0.04, 0)), (0.34, 0.016, 0.02), BLACK, 'satin', facing(wn), 0.004)
block((-0.42, 0.17, REAR - 0.1), (0.06, 0.06, 0.18), (0.25, 0.25, 0.26, 1.0), 'chrome', bevel=0.02)
PLATE = [pc.y, pc.z + 0.022]
# The bumpers' rub strips: a black rubber band round each bumper just
# under its top edge, from wheel arch to wheel arch, laid on the surface
# by rays cast outward from inside the car.
for front in (True, False):
	y = (BUMP_F if front else BUMP_R) - 0.035
	cz = FRONT + 0.75 if front else REAR - 0.75
	stop = FA - ARCH - 0.04 if front else RA + ARCH + 0.04
	pts = []
	for i in range(65):
		a = math.radians(-110 + 220 * i / 64.0)
		d = Vector((math.sin(a), 0.0, (-1.0 if front else 1.0) * math.cos(a)))
		ok, c, n, _ = body.ray_cast(Vector((0.0, y, cz)) + d * 3.0, -d, distance=5.0)
		if not ok:
			continue
		if (front and c.z > stop) or (not front and c.z < stop):
			continue
		pts.append((c, n))
	# Smoothed along its length (two passes of a three-point average), so
	# it runs as one even band round the corners.
	for _ in range(2):
		pts = [pts[0]] + [((pts[i - 1][0] + pts[i][0] * 2 + pts[i + 1][0]) / 4, (pts[i - 1][1] + pts[i][1] * 2 + pts[i + 1][1]).normalized())
			for i in range(1, len(pts) - 1)] + [pts[-1]]
	# Then pressed back onto the body (the average cuts the corners).
	laid = []
	for c, n in pts:
		ok, c2, n2, _ = body.ray_cast(c + n * 0.3, -n, distance=0.6)
		laid.append((c2, n2) if ok else (c, n))
	pts = laid
	bm2 = bmesh.new()
	rows = []
	for c, n in pts:
		up = Vector((0, 1, 0))
		rows.append([bm2.verts.new(c + n * k + up * h) for k, h in ((0.002, 0.03), (0.01, 0.026), (0.01, -0.026), (0.002, -0.03))])
	for r in range(len(rows) - 1):
		for k in range(3):
			bm2.faces.new((rows[r][k], rows[r][k + 1], rows[r + 1][k + 1], rows[r + 1][k]))
	bm2.normal_update()
	for f in bm2.faces:
		if f.normal.dot(f.calc_center_median() - Vector((0.0, y, cz))) < 0:
			f.normal_flip()
	me2 = bpy.data.meshes.new('rub')
	bm2.to_mesh(me2)
	bm2.free()
	o2 = bpy.data.objects.new('rub', me2)
	scene.collection.objects.link(o2)
	parts.append((o2, 'rubber', (0.035, 0.035, 0.04, 1.0)))
# The D pillar laid across the side glass (see D_PILLAR), in the paint,
# edged in the same black trim.
for s in (-1.0, 1.0):
	zb_, zt_, _ = D_PILLAR
	BULGE = 0.07 # how far the back edge bows back at its middle, rounding into the top
	NQ = 3 if PARKED else 8 # strips across the pillar (a parked car's are few)
	NR = 5 if PARKED else 10 # and up it
	ylo, yhi = 0.83, 1.27

	def glass_end(y):
		# Where the side glass ends at height y: its top edge comes down
		# with the hatch, so the higher the row, the further forward.
		lo, hi = 1.0, ZD - 0.03
		if section(hi)[8][1] >= y:
			return hi
		for _ in range(30):
			mid = (lo + hi) * 0.5
			if section(mid)[8][1] >= y:
				lo = mid
			else:
				hi = mid
		return lo
	rows = []
	bm2 = bmesh.new()
	for i in range(NR + 1):
		yy = lerp(ylo, yhi, i / float(NR))
		zf = lerp(zb_, zt_, i / float(NR)) + BULGE * math.sin(math.pi * min(1.0, i / float(NR) * 1.15))
		zend = max(zf + 0.01, glass_end(yy) + 0.01)
		row = []
		# Across: the black edge along the glass, then the pillar in eight
		# strips so it follows the corner's curve instead of cutting into it.
		for zz in [zf - 0.008] + [lerp(zf, zend, q / float(NQ)) for q in range(NQ + 1)]:
			c, n = on_side(zz, yy, 0.0, s)
			row.append(bm2.verts.new(c + n * 0.006))
		rows.append((row, n))
	faces_paint, faces_trim = [], []
	for i in range(NR):
		for k in range(NQ + 1):
			f = bm2.faces.new((rows[i][0][k], rows[i][0][k + 1], rows[i + 1][0][k + 1], rows[i + 1][0][k]))
			f.normal_update()
			if f.normal.x * s < 0:
				f.normal_flip()
			(faces_trim if k == 0 else faces_paint).append(f) # black only along the glass
	# Split into two objects: the paint, the trim either side.
	for keep, part, col in ((faces_paint, 'paint', WHITE), (faces_trim, 'rubber', (0.035, 0.035, 0.04, 1.0))):
		bm3 = bm2.copy()
		drop = [f for f, f0 in zip(bm3.faces, bm2.faces) if f0 not in keep]
		bmesh.ops.delete(bm3, geom=drop, context='FACES')
		me3 = bpy.data.meshes.new('dpillar')
		bm3.to_mesh(me3)
		bm3.free()
		o3 = bpy.data.objects.new('dpillar', me3)
		scene.collection.objects.link(o3)
		parts.append((o3, part, col))
	bm2.free()
# The side windows' top and foot: a black strip along each (the belt
# moulding at the foot), laid on the body along the glass's edges.
for s in (-1.0, 1.0):
	for z0, z1 in SIDE_PANES:
		for which in ('foot', 'top'):
			pts = []
			for i in range(13):
				zz = lerp(z0 + 0.005, z1 - 0.005, i / 12.0)
				sec = section(zz)
				gl, gh = sec[7], sec[8]
				yy = gl[1] + 0.006 if which == 'foot' else gh[1] - 0.008
				pts.append(on_side(zz, yy, 0.0, s))
			bm2 = bmesh.new()
			rows = []
			for c, n in pts:
				# Across the glass's slope, not straight up.
				up = Vector((0, 1, 0)) - n * n.y
				up.normalize()
				p = c + n * 0.003
				rows.append((bm2.verts.new(p + up * 0.011), bm2.verts.new(p - up * 0.011), n))
			for i in range(len(rows) - 1):
				f = bm2.faces.new((rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]))
				f.normal_update()
				if f.normal.dot(rows[i][2]) < 0:
					f.normal_flip()
			me2 = bpy.data.meshes.new('trim')
			bm2.to_mesh(me2)
			bm2.free()
			o2 = bpy.data.objects.new('trim', me2)
			scene.collection.objects.link(o2)
			parts.append((o2, 'rubber', (0.035, 0.035, 0.04, 1.0)))
# The wheel wells: a black liner, a half drum inside each arch, so the
# openings look deep instead of showing the underside.
for az in (FA, RA):
	for s in (-1.0, 1.0):
		bm2 = bmesh.new()
		n = 20
		x_out = s * (key(W, az) - 0.03) # tucked inside, so the arch's edge is paint
		x_in = s * (key(W, az) - 0.3)
		ring_o = []
		ring_i = []
		for i in range(n + 1):
			a = math.pi * i / n
			y = R + math.sin(a) * (ARCH + 0.012) # a touch bigger than the opening, its edge hidden behind it
			zz = az - math.cos(a) * (ARCH + 0.012)
			ring_o.append(bm2.verts.new((x_out, y, zz)))
			ring_i.append(bm2.verts.new((x_in, y, zz)))
		for i in range(n):
			bm2.faces.new((ring_o[i], ring_o[i + 1], ring_i[i + 1], ring_i[i]))
		# Its inner wall, facing out through the opening.
		bm2.faces.new(ring_i[::-1] if s > 0 else ring_i)
		me2 = bpy.data.meshes.new('liner')
		bm2.to_mesh(me2)
		bm2.free()
		o2 = bpy.data.objects.new('liner', me2)
		scene.collection.objects.link(o2)
		# Face the drum inward (toward the wheel).
		bm3 = bmesh.new()
		bm3.from_mesh(me2)
		for f in bm3.faces:
			if f.normal.dot(Vector((0, R, az)) - f.calc_center_median()) < 0:
				f.normal_flip()
		bm3.to_mesh(me2)
		bm3.free()
		parts.append((o2, 'satin', (0.02, 0.02, 0.022, 1.0)))

# --- export -----------------------------------------------------------------------------

out = {"verts": [], "normals": [], "colors": [], "parts": [], "indices": [], "near": [], "plate": PLATE}
bm = bmesh.new()
bm.from_mesh(body.data)
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.normal_update()
pl = bm.faces.layers.int['part']
cls = [bm.faces.layers.float['c%d' % k] for k in range(4)]
bm.verts.index_update()
vmap = {}
for f in bm.faces:
	p = f[pl]
	ids = []
	for v in f.verts:
		k = (v.index, p)
		if k not in vmap:
			ns = [lf.normal for lf in v.link_faces if lf[pl] == p]
			n = Vector((0, 0, 0))
			for x in ns:
				n += x
			n = n.normalized() if n.length > 0 else v.normal
			pre = PRE_N.get((round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5)))
			if pre is not None and len(ns) == len(v.link_faces) and pre.dot(n) > 0.8:
				n = pre # inside one part: the smooth surface's own normal
			vmap[k] = len(out["verts"]) // 3
			out["verts"] += [v.co.x, v.co.y, v.co.z]
			out["normals"] += [n.x, n.y, n.z]
		ids.append(vmap[k])
	out["indices"] += ids
	out["near"].append(0)
	out["parts"].append(PARTS[p])
	out["colors"] += [f[cls[k]] for k in range(4)]
	# The pillars and the roof seen from inside: the same faces turned in,
	# in the interior's grey trim (near only; the shell has no inside
	# otherwise). Not the windscreen's rubber surround: from the driver's
	# seat it made the A pillar a slab twice the real car's (Joe: "it's
	# kind of blocking some of the view"); the glass runs to the pillar's
	# trim instead. Outside it stays, as the dark surround the glass sits in.
	fc = f.calc_center_median()
	surround = PARTS[p] == 'satin' and f[cls[0]] < 0.05 and fc.z < ZB + 0.02
	if not PARKED and PARTS[p] != 'glass' and not surround and fc.y > 0.8 and ZA - 0.05 < fc.z < ZD + 0.05:
		inner = []
		for v in reversed(f.verts):
			inner.append(len(out["verts"]) // 3)
			nn = -f.normal
			q = v.co # culled from outside, the outside culled from in: no offset needed
			out["verts"] += [q.x, q.y, q.z]
			out["normals"] += [nn.x, nn.y, nn.z]
		out["indices"] += inner
		out["near"].append(1)
		out["parts"].append('satin')
		out["colors"] += INSIDE_TRIM
bm.free()
for o, part, col in parts:
	# Small trim (handles, seams, the badge, the wiper, slats, the exhaust)
	# goes in the near-only detail mesh: past 35 m it's a few pixels.
	dims = o.dimensions
	small = 1 if part in ('satin', 'chrome', 'rubber') and max(dims) < 0.35 else 0
	if PARKED and small:
		continue # a parked car has no small trim
	bm = bmesh.new()
	bm.from_mesh(o.data)
	bmesh.ops.triangulate(bm, faces=bm.faces)
	bm.normal_update()
	for f in bm.faces:
		ids = []
		for v in f.verts:
			ids.append(len(out["verts"]) // 3)
			# Painted pieces (the pillar laid on the side) shade smooth like
			# the body under them; trim and lamps keep their crisp faces.
			n = v.normal if part == 'paint' else f.normal
			out["verts"] += [v.co.x, v.co.y, v.co.z]
			out["normals"] += [n.x, n.y, n.z]
		out["indices"] += ids
		out["near"].append(small)
		out["parts"].append(part)
		out["colors"] += list(col)
	bm.free()
out["lamps"] = LAMPS
# The back end brought in (Joe: "the rear door area isn't quite as big"):
# the panel between the door and the rear wheel 15 cm shorter, the rear
# wheel, its arch, the hatch and the tail moved forward by as much (moved,
# not squeezed, so the arch stays round). The front and the door don't move.
SHORT_FROM, SHORT_TO, SHORTEN = 0.5, 1.0, 0.15
SQUEEZE = (SHORT_TO - SHORT_FROM - SHORTEN) / (SHORT_TO - SHORT_FROM)


def zmap(z):
	if z <= SHORT_FROM:
		return z
	if z <= SHORT_TO:
		return SHORT_FROM + (z - SHORT_FROM) * SQUEEZE
	return z - SHORTEN


for i in range(0, len(out["verts"]), 3):
	z = out["verts"][i + 2]
	if SHORT_FROM < z <= SHORT_TO:
		# Squeezed along z there: its normals lean the other way.
		nx, ny, nz = out["normals"][i], out["normals"][i + 1], out["normals"][i + 2] / SQUEEZE
		ln = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
		out["normals"][i], out["normals"][i + 1], out["normals"][i + 2] = nx / ln, ny / ln, nz / ln
	out["verts"][i + 2] = zmap(z)
out["plate"] = [PLATE[0], zmap(PLATE[1])]
for l in LAMPS:
	l[1][2] = zmap(l[1][2])
for m in MIRRORS:
	m[0][2] = zmap(m[0][2])
# The whole car 5% bigger (Joe, beside the Bucko and the Halfton: "the
# Civic maybe too small"), about its own origin on the ground: same shape.
SCALE = 1.05
out["verts"] = [v * SCALE for v in out["verts"]]
out["plate"] = [out["plate"][0] * SCALE, out["plate"][1] * SCALE]
for l in LAMPS:
	l[1] = [v * SCALE for v in l[1]]
	l[2] *= SCALE
	l[3] *= SCALE
out["mirrors"] = [[[round(v * SCALE, 4) for v in vec] for vec in m] for m in MIRRORS]
# Rounded to a tenth of a millimetre (and normals and colours to four
# places): a third the size, the same car.
for key, places in (("verts", 4), ("normals", 3), ("colors", 3)):
	out[key] = [round(v, places) for v in out[key]]
json.dump(out, open(OUT, 'w'), separators=(',', ':'))
print('hatch: %d triangles, %d of them near-only' % (len(out["indices"]) // 3, sum(out["near"])))
