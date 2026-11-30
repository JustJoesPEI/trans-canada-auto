# The Fjord Halfton 150, the game's full-size pickup (after Joe's photos:
# a 1987-91 regular-cab, short-bed 4x4), modelled in Blender and placed by
# hand. It shares the Bucko's front end (tools/blender/bucko_body.py): the
# bonnet, the chrome grille and bumper, the square lamps, the windscreen,
# the doors and mirrors, the wheels.
#
#   python3 -I tools/blender/halfton_body.py data/vehicles/halfton_body.json
#   python3 -I tools/blender/halfton_body.py data/vehicles/halfton_body_parked.json --parked
#
# Needs Blender's Python module (BPY_PATH, or /tmp/bpyenv/lib). Writes what
# CarBuilder._handmade reads (see civique_body.py's header).
#
# A regular cab with an upright back window, an open box behind it (its
# floor ribbed, the wheel wells inside it, a rail along each top), a
# two-line stripe nose to tail at the bonnet's height, black-and-chrome
# mouldings low on the sides, chrome wheel lips, a tailgate with a brushed
# band and the maker's name, a chrome step bumper. One colour, as on the
# photos. Car space: x right, y up, the nose toward -z, metres.
import json
import math
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh
from mathutils import Vector, Matrix

OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/halfton_body.json'
PARKED = '--parked' in sys.argv
# --bucko: the Fjord Bucko, the Bronco of the same years. The same truck
# from the windscreen forward and through the doors (Joe: "it is basically
# the Ford half-ton with a cab"); a hardtop instead of the box, a 104.7 in
# (2.66 m) wheelbase against the F-150 short bed's 116.8 in (2.97 m), so
# 31 cm shorter, and the XLT two-tone.
BUCKO = '--bucko' in sys.argv
LAMPS = []

# Measured off Joe's side-on photo, scaled by the 2.96 m wheelbase.
FRONT, REAR = -2.21, 2.88
FA, RA, R = -1.42, 1.54, 0.39 # a 2.96 m wheelbase
ARCH = R + 0.075
ZA, ZB, ZC, ZD = -0.73, -0.29, 0.48, 0.6 # windscreen foot, top; roof end; the cab's back
ZB_PIL = 0.5 # the door's back edge
BED0 = 0.64 # the box's front (a narrow gap behind the cab)
GATE = 0.06 # the tailgate's thickness
FLOOR = 0.8 # the box's floor
if BUCKO:
	RA -= 0.31
	REAR -= 0.31
	ZC, ZD = REAR - 0.12, REAR - 0.02 # the hardtop's roof runs back to the tailgate
	ZW, ZQ = ZB_PIL + 0.1, REAR - 0.22 # the hardtop's long side window
BW0, BW1 = ZC + 0.035, ZC + 0.105 # the back window (nearly upright)

GLASS = (0.025, 0.03, 0.035, 0.96)
BLACK = (0.035, 0.035, 0.04, 1.0)
CHARCOAL = (0.12, 0.125, 0.135, 1.0)
CHROME = (0.86, 0.87, 0.88, 1.0)
RED = (0.78, 0.07, 0.05, 1.0)
AMBER = (0.98, 0.55, 0.12, 1.0)
CLEAR = (0.86, 0.88, 0.9, 1.0)
WHITE = (1.0, 1.0, 1.0, 1.0)


def key(pts, z, eased=True):
	"""Piecewise-linear through hand-placed (z, value) keys, eased (or
	straight: the windscreen's a flat pane)."""
	if z <= pts[0][0]:
		return pts[0][1]
	for (z0, a), (z1, b) in zip(pts, pts[1:]):
		if z <= z1:
			t = (z - z0) / (z1 - z0)
			if eased:
				t = t * t * (3 - 2 * t)
			return a + (b - a) * t
	return pts[-1][1]


def lerp(a, b, t):
	return a + (b - a) * t


# Half width of the body: square, barely narrower at the nose and tail.
W = [(FRONT, 0.94), (-2.14, 0.975), (-1.95, 0.985), (REAR - 0.13, 0.985), (REAR, 0.965)]
# The bottom of the body: high, a 4x4's.
YB = [(FRONT, 0.62), (-2.1, 0.55), (-1.9, 0.49), (REAR - 0.48, 0.5), (REAR, 0.58)]
# The shoulder: the bonnet's edge, then the belt along the cab and the box.
# The top of the side: the fender rising from the nose to the cowl, the
# cab's belt (high: the door's glass starts at 1.3 m), down to the box's
# rail behind the cab.
YS = [(FRONT, 1.19), (-1.4, 1.22), (ZA, 1.24), (ZD, 1.24), (BED0, 1.25), (REAR, 1.25)] # Joe's line: a tall nose, the bonnet near flat, the box's rail level with the door's belt
if BUCKO:
	YS = [(FRONT, 1.19), (-1.4, 1.22), (ZA, 1.24), (REAR, 1.24)] # the belt nose to tail
# The roof: up a fairly upright windscreen, flat, then a short drop to the
# back glass's foot.
ROOF = [(ZA, 1.255), (ZB, 1.84), (-0.2, 1.865), (0.3, 1.87), (ZC, 1.865), (BW0, 1.8), (BW1, 1.4), (ZD, 1.32)]
if BUCKO:
	ROOF.insert(4, (ZC - 0.1, 1.87)) # the hardtop's roof flat to its back
WT = [(ZA, 0.88), (ZB, 0.88), (ZC, 0.87), (ZD, 0.9)]
LINE_Y = 0.78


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
	return 0.0 if z <= ZA or z >= ZD else 1.0


def section(z):
	"""Thirteen points from the underside's middle round the right side to
	the roof's middle (or the bonnet's), and their names."""
	w = key(W, z)
	yb = max(key(YB, z), min(arch_y(z), key(YS, z) - 0.25))
	ys = key(YS, z)
	pts = [
		(0.0, yb + 0.01, 'under'),
		(w - 0.08, yb, 'under'),
		(w - 0.018, yb + 0.012, 'rocker'),
		(w, max(yb + 0.08, min(LINE_Y - 0.1, ys - 0.3)), 'lower'),
		(w + 0.004, max(yb + 0.1, min(LINE_Y, ys - 0.25)), 'line'),
		(w, ys - 0.04, 'upper'),
		(w - 0.016, ys, 'shoulder'),
	]
	if cabin(z) > 0.0:
		roof = key(ROOF, z, not (ZA <= z <= ZB))
		wt = key(WT, z)
		h = roof - ys
		ap = smoothstep01((z - ZA) / 0.03) * (1.0 - smoothstep01((z - ZB) / 0.03))
		pts += [
			(w - 0.045, ys + 0.012, 'glass_low'),
			(wt + 0.03, roof - min(0.06, h * 0.3), 'glass_high'),
			(wt - 0.06 * ap, roof - min(0.02, h * 0.1) - 0.01 * ap, 'roof_edge'),
			(lerp(wt - 0.06 * ap, wt * 0.55, 0.12), roof - min(0.02, h * 0.1) * 0.5 - 0.006 * ap, 'frame'),
			(wt * 0.55, roof + 0.006, 'roof'),
			(0.0, roof + 0.008, 'roof'),
		]
	else:
		# The bonnet: flat, a low power dome down the middle.
		hw = w - 0.016
		pts += [
			(hw - 0.03, ys + 0.004, 'deck'),
			(hw * 0.86, ys + 0.008, 'deck'),
			(hw * 0.6, ys + 0.012, 'deck'),
			(hw * 0.42, ys + 0.014, 'deck'),
			(hw * 0.3, ys + 0.03, 'deck'),
			(0.0, ys + 0.032, 'deck'),
		]
	return pts


def face_kind(z, seg):
	"""What the face between point seg and seg + 1 is at z: glass, black,
	black (the door seal, the windscreen's surround), charcoal (the hardtop and the lower
	body) or paint."""
	if BUCKO and seg in (2, 3):
		return 'charcoal' # the Bucko's lower body, rocker to the chrome strip
	if cabin(z) == 0.0:
		return 'paint'
	if seg == 7: # the side band, from the belt to the top of the glass
		if ZA + 0.1 < z < ZB_PIL - 0.06:
			return 'glass' # the door's window
		if BUCKO:
			if ZB_PIL - 0.06 <= z <= ZB_PIL + 0.03:
				return 'black' # the seal where the door meets the hardtop
			if ZW < z < ZQ:
				return 'glass' # the hardtop's long side window
			return 'charcoal' if z > ZB_PIL else 'paint'
		return 'paint' # the cab's wide back corner
	if seg in (9, 10, 11) and ZA + 0.01 < z < ZB - 0.04:
		# The windscreen right down to the bonnet, a thin black surround.
		if seg == 9 or z < ZA + 0.03 or z > ZB - 0.075:
			return 'black' # the windscreen's surround, dark (Joe's call)
		return 'glass'
	if seg in (8, 9, 10, 11):
		if BW0 < z < BW1:
			# The back window, nearly upright, in a black surround.
			return 'black' if seg == 8 or z < BW0 + 0.01 or z > BW1 - 0.01 else 'glass'
		return 'charcoal' if BUCKO and z > ZB - 0.04 else 'paint' # the Bucko's hardtop
	return 'paint'


# The stations: close at the ends, round the arches and at every edge.
zs = set()
z = FRONT
while z < REAR:
	zs.add(round(z, 4))
	z += 0.2
for v in (FRONT, FRONT + 0.025, FRONT + 0.07, FRONT + 0.15, REAR - 0.15, REAR - 0.07, REAR - 0.025, REAR,
		ZA, ZA + 0.01, ZA + 0.03, ZB - 0.075, ZB - 0.04, ZB, ZB_PIL - 0.06, ZB_PIL + 0.03, ZC, BW0, BW0 + 0.01, BW1 - 0.01, BW1,
		ZD - 0.03, ZD, -0.32, BED0, REAR - GATE):
	zs.add(round(v, 4))
for az in (FA, RA):
	for i in range(15):
		zs.add(round(az - ARCH + 2 * ARCH * i / 14.0, 4))
zs = sorted(v for v in zs if FRONT <= v <= REAR)
rings = []
for z in zs:
	zz = z
	if abs(z - ZA) < 1e-6:
		zz = ZA + 0.001
	if abs(z - ZD) < 1e-6:
		zz = ZD - 0.001
	rings.append([(x, y, z, tag) for x, y, tag in section(zz)])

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
	for x, y, z, tag in ring:
		row.append((bm.verts.new((x, y, z)), tag))
	for i in range(n - 2, 0, -1):
		x, y, z, tag = ring[i]
		row.append((bm.verts.new((-x, y, z)), tag))
	grid.append(row)
np_ = len(grid[0])
half_n = len(rings[0])
SHARP = {'rocker', 'shoulder', 'glass_low', 'glass_high', 'line', 'roof_edge', 'frame'}
for r in range(len(grid) - 1):
	zm = (rings[r][0][2] + rings[r + 1][0][2]) * 0.5
	for i in range(np_):
		j = (i + 1) % np_
		a, ta = grid[r][i]
		b, tb = grid[r + 1][i]
		c, _ = grid[r + 1][j]
		d, _ = grid[r][j]
		seg = i if i < half_n - 1 else (np_ - 1 - i)
		if not BUCKO and BED0 < zm < REAR - GATE and 7 <= seg <= 11:
			continue # the box is open
		f = bm.faces.new((a, b, c, d))
		kind = face_kind(zm, seg)
		if seg == 0:
			set_face(f, 'satin', (0.05, 0.05, 0.055, 1.0))
		elif kind == 'glass':
			set_face(f, 'glass', GLASS)
		elif kind == 'black':
			set_face(f, 'satin', BLACK)
		elif kind == 'chrome':
			set_face(f, 'chrome', CHROME)
		elif kind == 'charcoal':
			set_face(f, 'lens', CHARCOAL)
		else:
			set_face(f, 'paint', WHITE)
		if ta in SHARP and grid[r + 1][i][1] in SHARP:
			crease_pairs.append((a, b, 1.0))
# The windscreen's top and foot, creased across: a square pane, not a bubble.
for r in range(len(grid)):
	zr = rings[r][0][2]
	if min(abs(zr - ZA - 0.06), abs(zr - ZB + 0.04), abs(zr - ZB)) < 1e-4:
		for i in range(np_):
			seg = i if i < half_n - 1 else (np_ - 1 - i)
			if seg >= 8:
				crease_pairs.append((grid[r][i][0], grid[r][(i + 1) % np_][0], 1.0))
for r, flip in ((0, True), (len(grid) - 1, False)):
	vs = [v for v, _ in grid[r]]
	if flip:
		vs = list(reversed(vs))
	f = bm.faces.new(vs)
	set_face(f, 'paint', WHITE)
	for i in range(np_):
		crease_pairs.append((grid[r][i][0], grid[r][(i + 1) % np_][0], 0.95))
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
	if len(e.link_faces) == 1:
		e[cl] = 1.0 # the box's top edges, crisp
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
for pn in PARTS:
	body.data.materials.append(bpy.data.materials.get(pn) or bpy.data.materials.new(pn))
pa = body.data.attributes['part'].data
for i, poly in enumerate(body.data.polygons):
	poly.material_index = pa[i].value
PRE_N = {}
for v in body.data.vertices:
	PRE_N[(round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5))] = v.normal.copy()
dec = body.modifiers.new('d', 'DECIMATE')
dec.delimit = {'MATERIAL'}
dec.decimate_type = 'DISSOLVE'
dec.angle_limit = math.radians(8.0 if PARKED else 2.5)
dec.use_dissolve_boundaries = False
bpy.ops.object.modifier_apply(modifier='d')

# --- the parts laid on the body --------------------------------------------------------

bpy.context.view_layer.update()


def hit(origin, direction):
	ok, loc, nrm, _ = body.ray_cast(Vector(origin), Vector(direction).normalized(), distance=6.0)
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
	n = Vector(n).normalized()
	x = Vector((0, 1, 0)).cross(n)
	if x.length < 1e-4:
		x = Vector((1, 0, 0))
	x.normalize()
	y = n.cross(x).normalized()
	return Matrix((x, y, n)).transposed().to_euler()


parts = []


def block(c, size, col, part, rot=(0, 0, 0), bevel=0.006):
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


def ribbon(points, half_h, lift, col, part, up_fn=None):
	"""A thin band laid along [(centre, normal), ...] on the body: `half_h`
	either side of the line, across `up_fn(i)` (default up), `lift` out."""
	bm2 = bmesh.new()
	rows = []
	for i, (c, n) in enumerate(points):
		up = up_fn(i) if up_fn else Vector((0, 1, 0))
		p = c + n * lift
		rows.append((bm2.verts.new(p + up * half_h), bm2.verts.new(p - up * half_h), n))
	for i in range(len(rows) - 1):
		f = bm2.faces.new((rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]))
		f.normal_update()
		if f.normal.dot(rows[i][2]) < 0:
			f.normal_flip()
	me2 = bpy.data.meshes.new('ribbon')
	bm2.to_mesh(me2)
	bm2.free()
	o2 = bpy.data.objects.new('ribbon', me2)
	scene.collection.objects.link(o2)
	parts.append((o2, part, col))
	return o2


def words(text, c, rot, size, col, part):
	"""Raised lettering (a badge), facing along the rotation's +z."""
	bpy.ops.object.text_add(location=(0, 0, 0))
	t = bpy.context.active_object
	t.data.body = text
	t.data.size = size
	t.data.extrude = 0.0 # flat letters just off the paint (docs/models.md, rule 10)
	t.data.align_x = 'CENTER'
	t.data.align_y = 'CENTER'
	t.data.resolution_u = 2
	bpy.ops.object.convert(target='MESH')
	o = bpy.context.active_object
	o.rotation_euler = rot
	o.location = c
	bpy.ops.object.transform_apply(location=True, rotation=True)
	parts.append((o, part, col))
	return o


# The bumpers: chrome, deep, square-ended, a black rubber pad along the top
# and a black valance under the front one.
fb = FRONT - 0.05
block((0, 0.62, fb), (1.98, 0.2, 0.15), CHROME, 'chrome', bevel=0.025)
block((0, 0.705, fb - 0.004), (1.9, 0.035, 0.13), BLACK, 'satin', bevel=0.006)
block((0, 0.5, FRONT + 0.06), (1.7, 0.08, 0.12), BLACK, 'satin', bevel=0.01)
rb = REAR + 0.08
# The step bumper: chrome, a black rubber step along its top, black pads
# on its ends, the plate in a recess in the middle.
block((0, 0.6, rb), (1.96, 0.2, 0.2), CHROME, 'chrome', bevel=0.025)
block((0, 0.705, rb - 0.01), (1.8, 0.012, 0.16), BLACK, 'satin', bevel=0.004)
for sx in (-1, 1):
	block((sx * 0.62, 0.58, rb + 0.1), (0.5, 0.09, 0.01), BLACK, 'satin', bevel=0.004)
block((0, 0.6, rb + 0.1), (0.34, 0.17, 0.012), BLACK, 'satin', bevel=0.004)
# The grille: a chrome frame, a black insert, three bars across and three
# down, the maker's blue oval in the middle.
gc, gn = on_front(0.0, 0.94)
block(gc + gn * 0.012, (0.84, 0.3, 0.025), CHROME, 'chrome', facing(gn), 0.008)
block(gc + gn * 0.022, (0.78, 0.25, 0.01), BLACK, 'satin', facing(gn), 0.0)
for yy in (-0.07, 0.0, 0.07):
	block(gc + gn * 0.03 + Vector((0, yy, 0)), (0.78, 0.016, 0.01), CHROME, 'chrome', facing(gn), 0.003)
for xx in (-0.26, 0.26):
	block(gc + gn * 0.03 + Vector((xx, 0, 0)), (0.016, 0.25, 0.01), CHROME, 'chrome', facing(gn), 0.003)
block(gc + gn * 0.036, (0.17, 0.085, 0.01), CHROME, 'chrome', facing(gn), 0.03)
block(gc + gn * 0.042, (0.15, 0.068, 0.008), (0.1, 0.22, 0.55, 1.0), 'lens', facing(gn), 0.028)
for s in (-1.0, 1.0):
	# Square headlamps in chrome bezels, the amber corner lamp outboard,
	# wrapping round the corner.
	hc, hn = on_front(s * 0.565, 0.95)
	block(hc + hn * 0.012, (0.25, 0.17, 0.025), CHROME, 'chrome', facing(hn), 0.008)
	block(hc + hn * 0.024, (0.225, 0.145, 0.008), (0.8, 0.84, 0.88, 1.0), 'lens', facing(hn), 0.004)
	block(hc + hn * 0.029, (0.18, 0.1, 0.004), (0.6, 0.62, 0.64, 1.0), 'chrome', facing(hn), 0.0)
	ac, an = on_front(s * 0.81, 0.95)
	block(ac + an * 0.012, (0.15, 0.16, 0.025), AMBER, 'lens', facing(an), 0.008)
	sc, sn = on_side(FRONT + 0.07, 0.95, 0.0, s)
	block(sc + sn * 0.008, (0.1, 0.16, 0.02), AMBER, 'lens', facing(sn), 0.006)
	# Tail lamps: tall, on the back corners, red over a white reversing
	# lamp, wrapping onto the sides.
	tc, tn = on_back(s * 0.86, 0.97)
	block(tc + tn * 0.012, (0.15, 0.27, 0.025), RED, 'lens', facing(tn), 0.006)
	LAMPS.append(['brake', list(tc + tn * 0.026), 0.15, 0.27, list(tn)])
	rc, rn = on_back(s * 0.86, 0.79)
	block(rc + rn * 0.012, (0.15, 0.1, 0.025), CLEAR, 'lens', facing(rn), 0.006)
	LAMPS.append(['reverse', list(rc + rn * 0.026), 0.15, 0.1, list(rn)])
	wc, wn = on_side(REAR - 0.04, 0.93, 0.0, s)
	block(wc + wn * 0.008, (0.07, 0.34, 0.02), RED, 'lens', facing(wn), 0.006) # under the rail, never above it
	# The mouldings low on the sides: a black band with a chrome line along
	# its top, between the arches (broken at the door and the box) and
	# behind the rear one.
	for z0, z1 in (() if BUCKO else ((FA + ARCH + 0.05, ZA - 0.045), (ZA - 0.015, ZB_PIL - 0.015), (ZB_PIL + 0.015, BED0 - 0.015),
			(BED0 + 0.02, RA - ARCH - 0.05), (RA + ARCH + 0.05, REAR - 0.12))):
		pts = [on_side(lerp(z0, z1, i / 8.0), 0.67, 0.0, s) for i in range(9)]
		ribbon(pts, 0.02, 0.004, BLACK, 'satin')
		pts = [on_side(lerp(z0, z1, i / 8.0), 0.692, 0.0, s) for i in range(9)]
		ribbon(pts, 0.004, 0.006, CHROME, 'chrome')
	if BUCKO:
		# The Bucko's chrome strip along the top of the charcoal.
		for z0, z1 in ((FRONT + 0.04, FA - ARCH - 0.01), (FA + ARCH + 0.01, RA - ARCH - 0.01), (RA + ARCH + 0.01, REAR - 0.04)):
			pts = [on_side(lerp(z0, z1, i / 12.0), LINE_Y, 0.0, s) for i in range(13)]
			ribbon(pts, 0.011, 0.004, CHROME, 'chrome')
	for az in (FA, RA):
		pts = []
		ups = []
		for i in range(31):
			a = math.pi * (i / 30.0)
			ar = ARCH + 0.014
			zz = az - math.cos(a) * ar
			yy = R + math.sin(a) * ar
			if yy < key(YB, zz) + 0.02:
				continue
			c, n = on_side(zz, yy, 0.0, s)
			pts.append((c, n))
			ups.append(Vector((0, math.sin(a), -math.cos(a))))
		ribbon(pts, 0.016, 0.006, CHROME, 'chrome', lambda i, ups=ups: ups[i])
	# The stripe: two light lines nose to tail at the bonnet's height, just
	# under the fender's top, never up onto the bonnet, stopping short of
	# the tail lamps.
	for dy, hh in ((0.0, 0.004),) if BUCKO else ((0.0, 0.007),) if PARKED else ((0.0, 0.007), (-0.022, 0.003)): # one line when parked; the Bucko's red pinstripe
		pts = []
		NS = 30 if PARKED else 80 # points along it (dense up close, so it never sinks)
		for i in range(NS + 1):
			zz = lerp(FRONT + 0.12, REAR - 0.2, i / float(NS))
			pts.append(on_side(zz, 1.06 + dy, 0.0, s)) # straight, a hand's width under the top
		ribbon(pts, hh, 0.004, RED if BUCKO else (0.9, 0.89, 0.86, 1.0), 'lens')
	if not BUCKO:
		# The gap between the cab and the box.
		pts = [on_side(BED0 - 0.02, lerp(key(YB, BED0) + 0.03, key(YS, BED0) - 0.01, i / 10.0), 0.0, s) for i in range(11)]
		ribbon(pts, 0.006, 0.0015, BLACK, 'satin', lambda i: Vector((0, 0, 1)))
	# The door's gaps, its chrome handle, the big chrome mirror on its arm.
	for zz in (ZA - 0.03, ZB_PIL):
		top = key(YS, zz) - 0.015
		bot = max(key(YB, zz), arch_y(zz)) + 0.03
		pts = [on_side(zz, lerp(bot, top, i / 10.0), 0.0, s) for i in range(11)]
		ribbon(pts, 0.0032, 0.0015, BLACK, 'satin', lambda i: Vector((0, 0, 1)))
	hc2, hn2 = on_side(ZB_PIL - 0.14, 1.16, 0.0, s)
	block(hc2 + hn2 * 0.01, (0.16, 0.035, 0.02), CHROME, 'chrome', facing(hn2), 0.006)
	# The mirror: a chrome arm from the middle of the door up past the
	# belt, the tall square head on it, its glass looking back.
	mz = ZA + 0.45
	mc, mn = on_side(mz, 0.98, 0.0, s)
	block(mc + Vector((s * 0.035, 0.02, 0)), (0.05, 0.08, 0.05), CHROME, 'chrome', bevel=0.01)
	block(mc + Vector((s * 0.08, 0.2, 0)), (0.016, 0.36, 0.02), CHROME, 'chrome', (0, 0, -s * 0.18), 0.005)
	block(mc + Vector((s * 0.14, 0.4, 0.0)), (0.05, 0.2, 0.15), CHROME, 'chrome', (0, -s * 0.1, 0), 0.012)
	block(mc + Vector((s * 0.14, 0.4, 0.027)), (0.04, 0.18, 0.004), (0.55, 0.58, 0.62, 1.0), 'lens', (0, -s * 0.1, 0), 0.0)
	# The A pillar: a body-colour band along the windscreen's side edge,
	# from the belt to the roof, so the door glass starts behind it.
	if True:
		y0, y1 = key(YS, ZA) + 0.015, key(ROOF, ZB) - 0.05
		z0, z1 = ZA + 0.05, ZB + 0.02
		d = Vector((0.0, y1 - y0, z1 - z0)).normalized()
		across = Vector((0.0, -d.z, d.y)) # in the side, square to the edge
		# A grid laid point by point on the side (so it hugs the curve), its
		# top running up into the roof's edge (it joins the roof, no gap).
		z1 = ZB + 0.06
		y1 = key(ROOF, ZB) - 0.02
		bm2 = bmesh.new()
		rows = []
		PR, PQ = (6, 2) if PARKED else (12, 4) # rows up it, strips across it
		for i in range(PR + 1):
			t = i / float(PR)
			row = []
			for k in range(PQ + 1):
				off = (k / float(PQ) - 0.5) * 0.07 # across the pillar
				zz = lerp(z0, z1, t) + 0.035 + across.z * off
				yy = lerp(y0, y1, t) + across.y * off
				top = section(zz)[8][1] + 0.012 # the side glass's top: the roof's paint starts there
				c, n = on_side(zz, min(yy, top), 0.0, s)
				row.append(bm2.verts.new(c + n * 0.002))
			rows.append(row)
		for i in range(PR):
			for k in range(PQ):
				f = bm2.faces.new((rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]))
				f.normal_update()
				if f.normal.x * s < 0:
					f.normal_flip()
		me2 = bpy.data.meshes.new('apillar')
		bm2.to_mesh(me2)
		bm2.free()
		o2 = bpy.data.objects.new('apillar', me2)
		scene.collection.objects.link(o2)
		parts.append((o2, 'paint', WHITE))
		pts = []
		for i in range(13):
			t = i / 12.0
			zz = lerp(z0, z1, t) + 0.035 + across.z * 0.037
			yy = lerp(y0, y1, t) + across.y * 0.037
			pts.append(on_side(zz, min(yy, section(zz)[8][1] + 0.005), 0.0, s))
		ribbon(pts, 0.004, 0.003, BLACK, 'rubber', lambda i: across) # the seal behind it
		# The vent window's post: black, upright in the door glass a hand
		# behind the A pillar's foot, up to meet the pillar (as on Joe's
		# close-up), so the glass's front corner is its own little window.
		zp = ZA + 0.27
		tp = (zp - 0.035 - z0) / (z1 - z0) # where the pillar passes over zp
		yp = lerp(y0, y1, max(0.0, min(1.0, tp)))
		pts3 = [on_side(zp, lerp(y0 - 0.01, yp - 0.05, i / 6.0), 0.0, s) for i in range(7)] # stops at the pillar's back edge
		ribbon(pts3, 0.012, 0.005, BLACK, 'rubber', lambda i: Vector((0, 0, 1)))
	# The badges: the model's name on the front fender, behind the arch.
	bc, bn = on_side(FA + ARCH + 0.2, 0.93, 0.0, s)
	if BUCKO:
		words('BUCKO', bc + bn * 0.003, facing(bn), 0.07, CHROME, 'chrome')
		words('XLT', bc + bn * 0.003 + Vector((0, -0.06, 0)), facing(bn), 0.035, (0.1, 0.1, 0.11, 1.0), 'satin')
	else:
		words('HALFTON 150', bc + bn * 0.003, facing(bn), 0.065, CHROME, 'chrome') # under the stripe
		# 4X4 on the box's side, behind the rear wheel.
		dc, dn = on_side(RA + 0.96, 0.95, 0.0, s)
		words('4X4', dc + dn * 0.002, facing(dn), 0.15, (0.9, 0.89, 0.86, 1.0), 'lens')
	if s < 0:
		# The fuel filler door, on the driver's side of the box.
		fc_, fn_ = on_side(RA + 0.72, 0.85, 0.0, s)
		block(fc_ + fn_ * 0.002, (0.16, 0.14, 0.006), WHITE, 'paint', facing(fn_), 0.02)
# The windscreen wipers; the mast aerial on the left fender; the plate on
# the tailgate, the exhaust.
for xx in (-0.35, 0.25):
	ok, wc, wn, _ = body.ray_cast(Vector((xx, 2.5, ZA + 0.05)), Vector((0, -1, 0.05)).normalized(), distance=3.0)
	if not ok:
		continue # never left hanging in the air
	block(wc + wn * 0.012 + Vector((0, 0, 0.03)), (0.5, 0.012, 0.016), BLACK, 'satin', (0.5, 0, -0.08), 0.003)
ac2, an2 = on_side(ZA - 0.15, key(YS, ZA - 0.15), 0.0, -1.0)
block(ac2 + Vector((0.0, 0.42, 0.0)), (0.006, 0.84, 0.006), CHROME, 'chrome', bevel=0.0)
block((0.62, 0.48, REAR - 0.25), (0.07, 0.07, 0.3), (0.25, 0.25, 0.26, 1.0), 'chrome', bevel=0.02)
PLATE = [0.6, rb + 0.108] # on the bumper
if BUCKO:
	# The Bucko's tailgate under its back window: the maker's name, the handle.
	tg, tn_ = on_back(0.0, 1.0)
	words('FJORD', tg + tn_ * 0.006, facing(tn_), 0.07, CHROME, 'chrome')
	hc3, hn3 = on_back(0.0, 1.16)
	block(hc3 + hn3 * 0.008, (0.16, 0.04, 0.02), CHROME, 'chrome', facing(hn3), 0.008)
else:
	# The tailgate: a brushed band across it, a darker band under that with
	# the maker's name, a chrome cap along its top, the handle.
	tg, tn_ = on_back(0.0, 1.0)
	block(tg + tn_ * 0.004, (1.56, 0.12, 0.008), (0.8, 0.8, 0.79, 1.0), 'lens', facing(tn_), 0.004) # brushed: bright, not a mirror
	block(tg + tn_ * 0.004 + Vector((0, -0.105, 0)), (1.56, 0.075, 0.008), (0.32, 0.04, 0.04, 1.0), 'lens', facing(tn_), 0.004)
	block(tg + tn_ * 0.004 + Vector((0, -0.165, 0)), (1.56, 0.02, 0.008), (0.8, 0.8, 0.79, 1.0), 'lens', facing(tn_), 0.002)
	words('FJORD', tg + tn_ * 0.01 + Vector((0.5, -0.105, 0)), facing(tn_), 0.06, CHROME, 'chrome')
	block((0, key(YS, REAR) + 0.004, REAR - GATE * 0.5), (1.74, 0.008, GATE + 0.01), CHROME, 'chrome', bevel=0.003)
	hc3, hn3 = on_back(0.0, 1.18)
	block(hc3 + hn3 * 0.008, (0.16, 0.04, 0.02), CHROME, 'chrome', facing(hn3), 0.008)
	# The third brake lamp on the cab's back, over the window.
	ok, bc3, bn3, _ = body.ray_cast(Vector((0.0, 1.83, BED0 + 0.5)), Vector((0, 0, -1)), distance=1.0)
	if ok:
		block(bc3 + bn3 * 0.01, (0.22, 0.04, 0.02), RED, 'lens', facing(bn3), 0.006)
	# Inside the box: the floor with its ribs, the walls, the wheel wells.
	BOX = (0.85, 0.85, 0.85, 1.0)
	zf0, zf1 = BED0 + 0.02, REAR - GATE - 0.005
	def quad(pts, n, col):
		bm2 = bmesh.new()
		f = bm2.faces.new([bm2.verts.new(p) for p in pts])
		f.normal_update()
		if f.normal.dot(Vector(n)) < 0:
			f.normal_flip()
		me2 = bpy.data.meshes.new('box')
		bm2.to_mesh(me2)
		bm2.free()
		o2 = bpy.data.objects.new('box', me2)
		scene.collection.objects.link(o2)
		parts.append((o2, 'paint', col))
	xi = key(W, 1.8) - 0.06
	quad([(-xi, FLOOR, zf0), (xi, FLOOR, zf0), (xi, FLOOR, zf1), (-xi, FLOOR, zf1)], (0, 1, 0), (0.7, 0.7, 0.7, 1.0))
	for sx in (-1, 1):
		quad([(sx * xi, FLOOR, zf0), (sx * xi, key(YS, 1.8) + 0.002, zf0), (sx * xi, key(YS, 1.8) + 0.002, zf1), (sx * xi, FLOOR, zf1)], (-sx, 0, 0), BOX)
	quad([(-xi, FLOOR, zf0), (xi, FLOOR, zf0), (xi, key(YS, BED0) + 0.002, zf0), (-xi, key(YS, BED0) + 0.002, zf0)], (0, 0, 1), BOX)
	quad([(-xi, FLOOR, zf1), (xi, FLOOR, zf1), (xi, key(YS, REAR) + 0.002, zf1), (-xi, key(YS, REAR) + 0.002, zf1)], (0, 0, -1), BOX)
	for k in range(0 if PARKED else 7): # a parked truck's box floor is plain
		block((-0.6 + k * 0.2, FLOOR + 0.008, (zf0 + zf1) * 0.5), (0.05, 0.016, zf1 - zf0 - 0.02), (0.8, 0.8, 0.8, 1.0), 'paint', bevel=0.004)
	for sx in (-1, 1):
		block((sx * (xi - 0.14), FLOOR + 0.13, RA), (0.28, 0.26, 0.9), BOX, 'paint', bevel=0.0 if PARKED else 0.05)
# The wheel wells: black liners, a touch bigger than the openings.
for az in (FA, RA):
	for s in (-1.0, 1.0):
		bm2 = bmesh.new()
		n = 20
		x_out = s * (key(W, az) - 0.03)
		x_in = s * (key(W, az) - 0.36)
		ring_o = []
		ring_i = []
		for i in range(n + 1):
			a = math.pi * i / n
			y = R + math.sin(a) * (ARCH + 0.012)
			zz = az - math.cos(a) * (ARCH + 0.012)
			ring_o.append(bm2.verts.new((x_out, y, zz)))
			ring_i.append(bm2.verts.new((x_in, y, zz)))
		for i in range(n):
			bm2.faces.new((ring_o[i], ring_o[i + 1], ring_i[i + 1], ring_i[i]))
		bm2.faces.new(ring_i[::-1] if s > 0 else ring_i)
		bm2.normal_update()
		for f in bm2.faces:
			if f.normal.dot(Vector((0, R, az)) - f.calc_center_median()) < 0:
				f.normal_flip()
		me2 = bpy.data.meshes.new('liner')
		bm2.to_mesh(me2)
		bm2.free()
		o2 = bpy.data.objects.new('liner', me2)
		scene.collection.objects.link(o2)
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
				n = pre
			vmap[k] = len(out["verts"]) // 3
			out["verts"] += [v.co.x, v.co.y, v.co.z]
			out["normals"] += [n.x, n.y, n.z]
		ids.append(vmap[k])
	out["indices"] += ids
	out["near"].append(0)
	out["parts"].append(PARTS[p])
	out["colors"] += [f[cls[k]] for k in range(4)]
	# The pillars and the roof seen from inside, in dark trim (near only).
	fc = f.calc_center_median()
	if not PARKED and PARTS[p] != 'glass' and fc.y > 1.12 and ZA - 0.05 < fc.z < ZD + 0.05:
		inner = []
		for v in reversed(f.verts):
			inner.append(len(out["verts"]) // 3)
			nn = -f.normal
			out["verts"] += [v.co.x, v.co.y, v.co.z]
			out["normals"] += [nn.x, nn.y, nn.z]
		out["indices"] += inner
		out["near"].append(1)
		out["parts"].append('satin')
		out["colors"] += [0.16, 0.16, 0.17, 1.0]
bm.free()
for o, part, col in parts:
	dims = o.dimensions
	small = 1 if part in ('satin', 'chrome', 'rubber') and max(dims) < 0.3 else 0
	if PARKED and small:
		continue
	bm = bmesh.new()
	bm.from_mesh(o.data)
	bmesh.ops.triangulate(bm, faces=bm.faces)
	bm.normal_update()
	for f in bm.faces:
		ids = []
		for v in f.verts:
			ids.append(len(out["verts"]) // 3)
			n = v.normal if part == 'paint' else f.normal # painted pieces shade smooth like the body
			out["verts"] += [v.co.x, v.co.y, v.co.z]
			out["normals"] += [n.x, n.y, n.z]
		out["indices"] += ids
		out["near"].append(small)
		out["parts"].append(part)
		out["colors"] += list(col)
	bm.free()
out["lamps"] = LAMPS
for key_, places in (("verts", 4), ("normals", 3), ("colors", 3)):
	out[key_] = [round(v, places) for v in out[key_]]
json.dump(out, open(OUT, 'w'), separators=(',', ':'))
print(('bucko' if BUCKO else 'halfton') + ': %d triangles, %d of them near-only' % (len(out["indices"]) // 3, sum(out["near"])))
