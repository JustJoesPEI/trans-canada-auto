# The Westerly long-nose: the game's big conventional, after the old
# square-cab Peterbilts of the late 1970s and 80s (the 359's look: a long
# narrow bonnet with a tall chrome grille, wide fenders that sweep out and
# down over the front wheels, round headlamps paired in chrome pods on the
# fenders, round chrome air cleaners standing either side of the cowl, a
# square aluminium cab with a flat two-piece windscreen and a sun visor,
# chrome tanks under the doors and twin stacks). Modelled in Blender and
# placed by hand, the cars' way (tools/blender/halfton_body.py).
#
#   python3 -I tools/blender/westerly_body.py data/vehicles/hauler_body.json
#   python3 -I tools/blender/westerly_body.py data/vehicles/rollback_body.json --rollback
#
# Needs Blender's Python module (BPY_PATH, or /tmp/bpyenv/lib).
#
# One truck, two jobs (docs/style.md, "Fix once": one maker and era, one
# script and one front): the Hauler (TruckModels "hauler", the tractor) with
# a flat-top sleeper behind the cab and the stacks behind that, and the
# Rollback (TruckModels "rollback"), the same cab and nose on low-profile
# 19.5 in wheels (8 cm lower), a light bar on the roof, the stacks right
# behind the cab. Sized from the real truck: about 3.65 m (144 in) bumper
# to back of cab (the long bonnet), the front axle a metre behind the bumper, the cab 2.0 m
# wide and 2.95 m to the roof.
#
# Only the outside is here: the cab shell with its glass, the bonnet and
# fenders, grille, bumper, lamps, air cleaners, mirrors, visor, steps, tanks
# and stacks. TruckBuilder draws the interior, frame, axles and the working
# parts from code, placed by the "cab" numbers written with the mesh, so
# keep them matching. Car space: x right, y up, the nose toward -z, metres.
import json
import math
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh
from mathutils import Vector, Matrix

OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/hauler_body.json'
ROLLBACK = '--rollback' in sys.argv

# Where the front axle is and how big the wheels are, from TruckModels.
FA, R, DY = (-3.5, 0.42, -0.08) if ROLLBACK else (-2.7, 0.52, 0.0)


def U(u):
	"""z from a distance behind the front axle (everything is placed so)."""
	return FA + u


FRONT = U(-0.95) # the bumper's face
HZ0 = U(-0.74) # the bonnet's nose, behind the grille's shell
CZ0 = U(1.25) # the cab's front (the cowl)
CZ1 = U(2.7) # the cab's back
ZA = CZ0 + 0.03 # the windscreen's foot
ZB = ZA + 0.21 # its top (nearly upright, flat)
ZDB = CZ1 - 0.34 # the door's back edge
SZ0, SZ1 = CZ1 + 0.09, CZ1 + 0.99 # the sleeper (the Hauler's: a 36 in box)
Y0 = 1.2 + DY # the cab's floor pan, underneath
BELT = 2.1 + DY # the windows' sill
ROOFY = 2.95 + DY
CW = 1.0 # the cab's half width
AC, AR = R + 0.02, R + 0.1 # the front wheel arch: centre height, radius

GLASS = (0.025, 0.03, 0.035, 0.96)
BLACK = (0.035, 0.035, 0.04, 1.0)
CHROME = (0.86, 0.87, 0.88, 1.0)
BRUSHED = (0.62, 0.63, 0.64, 1.0)
STEEL = (0.08, 0.08, 0.085, 1.0)
RED = (0.72, 0.05, 0.04, 1.0)
AMBER = (0.98, 0.55, 0.12, 1.0)
CLEAR = (0.88, 0.9, 0.92, 1.0)
WHITE = (1.0, 1.0, 1.0, 1.0)
TREAD = (0.55, 0.56, 0.56, 1.0)


def key(pts, z, straight=False):
	"""A smooth curve through hand-placed (z, value) keys (monotone cubic,
	never overshooting a key), or straight between them."""
	if z <= pts[0][0]:
		return pts[0][1]
	if z >= pts[-1][0]:
		return pts[-1][1]
	n = len(pts)
	if straight:
		for (z0, a), (z1, b) in zip(pts, pts[1:]):
			if z <= z1:
				return a + (b - a) * (z - z0) / (z1 - z0)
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


def lerp(a, b, t):
	return a + (b - a) * t


def smooth01(t):
	t = max(0.0, min(1.0, t))
	return t * t * (3 - 2 * t)


# --- the bonnet and fenders: one shell, nose to cowl -------------------------------------

# The bonnet: narrow, near flat on top, a touch wider and higher at the cowl.
HW = [(HZ0, 0.48), (CZ0, 0.53)]
HT = [(HZ0, 1.93 + DY), (CZ0, 2.0 + DY)]
# The fenders: from just outside the grille, sweeping out over the wheel
# to wider than the cab, down behind it, and ending a hand short of the
# air cleaners. FW is the half width, FT the top, FB the bottom edge.
FEND1 = U(0.78) # where the fender ends
FW = [(HZ0, 0.6), (U(-0.6), 0.9), (U(-0.35), 1.12), (U(-0.05), 1.2), (U(0.45), 1.2), (U(0.64), 1.16), (U(0.73), 1.06), (FEND1, 0.6)]
FT = [(HZ0, 0.96 + DY), (U(-0.5), 1.09 + DY), (U(-0.1), 1.2 + DY), (U(0.3), 1.2 + DY), (U(0.6), 1.08 + DY), (FEND1, 0.98 + DY), (CZ0, 1.08 + DY)]
FB = [(HZ0, 0.8 + DY), (U(-0.6), 0.76 + DY), (U(0.66), 0.78 + DY), (U(0.74), 0.86 + DY), (FEND1, 0.95 + DY), (CZ0, 1.0 + DY)]


def arch_y(z):
	d = z - FA
	if abs(d) < AR:
		return AC + math.sqrt(AR * AR - d * d)
	return 0.0


def nose_section(z):
	"""Thirteen points from the underside's middle round the fender and up
	the bonnet's side to the middle of its top."""
	hw = key(HW, z, True)
	ht = key(HT, z, True)
	fw = max(hw + 0.012, key(FW, z))
	ft = key(FT, z)
	yb = max(key(FB, z), arch_y(z))
	ft = max(ft, yb + 0.1)
	d = fw - hw
	return [
		(0.0, yb + 0.01, 'under'),
		(max(0.0, fw - 0.06), yb, 'under'),
		(fw - 0.012, yb + 0.006, 'lip'),
		(fw, yb + 0.05, 'side'),
		(fw, max(yb + 0.06, ft - 0.1), 'side'),
		(fw - min(0.025, d * 0.3), ft - 0.012, 'fshoulder'),
		(hw + d * 0.6, ft, 'crown'),
		(hw + min(0.012, d * 0.2), ft - 0.004, 'valley'),
		(hw, ft + 0.04, 'hside'),
		(hw, ht - 0.07, 'hside'),
		(hw - 0.02, ht - 0.008, 'hshoulder'),
		(hw * 0.6, ht + 0.004, 'top'),
		(0.0, ht + 0.008, 'top'),
	]


def nose_kind(z, seg):
	if seg == 0:
		return ('satin', BLACK) # under the bonnet: the engine bay's shadow
	return ('paint', WHITE)


# --- the cab: a square box, the windscreen and the door glass let into it ----------------

ROOF = [(CZ0, BELT - 0.01), (ZA, BELT - 0.01), (ZB, ROOFY - 0.015), (ZB + 0.06, ROOFY), (CZ1 - 0.05, ROOFY), (CZ1, ROOFY - 0.03)]


def cab_section(z):
	roof = max(BELT + 0.012, key(ROOF, z, z < ZB + 0.001))
	h = roof - BELT
	w = CW
	return [
		(0.0, Y0, 'under'),
		(w - 0.06, Y0, 'under'),
		(w - 0.012, Y0 + 0.012, 'sill'),
		(w, Y0 + 0.08, 'side'),
		(w + 0.004, BELT - 0.05, 'side'),
		(w, BELT, 'belt'),
		(w - 0.022, BELT + min(0.012, h * 0.1), 'glass_low'),
		(w - 0.038, roof - min(0.13, h * 0.35), 'glass_high'),
		(w - 0.05, roof - min(0.03, h * 0.08), 'roof_edge'),
		(w - 0.11, roof, 'frame'),
		(0.045, roof + 0.006, 'post'),
		(0.0, roof + 0.007, 'roof'),
	]


DOOR_GLASS = (ZA + 0.06, ZDB - 0.05)


def cab_kind(z, seg):
	if seg == 0:
		return ('satin', BLACK)
	if seg == 5 and DOOR_GLASS[0] - 0.02 < z < DOOR_GLASS[1] + 0.02:
		return ('satin', BLACK) # the door glass's sill seal
	if seg == 6 and DOOR_GLASS[0] - 0.02 < z < DOOR_GLASS[1] + 0.02:
		if z < DOOR_GLASS[0] + 0.005 or z > DOOR_GLASS[1] - 0.005:
			return ('satin', BLACK) # its run channels
		return ('glass', GLASS)
	if seg in (9, 10) and ZA + 0.004 < z < ZB - 0.004:
		# The windscreen: two flat panes in a black surround, a black post
		# between them.
		if seg == 10 or z < ZA + 0.02 or z > ZB - 0.02:
			return ('satin', BLACK)
		return ('glass', GLASS)
	if seg == 8 and ZA + 0.004 < z < ZB - 0.004:
		return ('paint', WHITE) # the A pillar
	return ('paint', WHITE)


# --- the sleeper: a flat-top box behind the cab (the Hauler's) ---------------------------

def sleeper_section(z):
	w = CW - 0.01
	top = ROOFY - 0.01
	return [
		(0.0, Y0 + 0.02, 'under'),
		(w - 0.06, Y0 + 0.02, 'under'),
		(w - 0.012, Y0 + 0.032, 'sill'),
		(w, Y0 + 0.1, 'side'),
		(w + 0.004, top - 0.25, 'side'),
		(w, top - 0.06, 'side'),
		(w - 0.05, top - 0.01, 'roof_edge'),
		(w - 0.12, top, 'roof'),
		(0.0, top + 0.008, 'roof'),
	]


def sleeper_kind(z, seg):
	return ('satin', BLACK) if seg == 0 else ('paint', WHITE)


# --- building ----------------------------------------------------------------------------

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
PARTS = ['paint', 'glass', 'satin', 'lens', 'chrome', 'rubber', 'steel']
PRE_N = {}


def loft(name, zs, section, kind, sharp, cap0, cap1, cross_creases=(), levels=2, angle=2.5):
	"""A shell lofted through half sections at each z (mirrored), its faces
	sorted by kind(z, segment), the sharp-tagged lines and the parts' edges
	creased, subdivided and its flat stretches merged."""
	rings = [[(x, y, z, tag) for x, y, tag in section(z)] for z in zs]
	bm = bmesh.new()
	part_l = bm.faces.layers.int.new('part')
	col_l = [bm.faces.layers.float.new('c%d' % k) for k in range(4)]

	def set_face(f, part, col):
		f[part_l] = PARTS.index(part)
		for k in range(4):
			f[col_l[k]] = col[k]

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
	creases = []
	for r in range(len(grid) - 1):
		zm = (rings[r][0][2] + rings[r + 1][0][2]) * 0.5
		for i in range(np_):
			j = (i + 1) % np_
			a, ta = grid[r][i]
			b, tb = grid[r + 1][i]
			c, _ = grid[r + 1][j]
			d, _ = grid[r][j]
			seg = i if i < half_n - 1 else (np_ - 1 - i)
			f = bm.faces.new((a, b, c, d))
			set_face(f, *kind(zm, seg))
			if ta in sharp and tb in sharp:
				creases.append((a, b, 1.0))
	for r in range(len(grid)):
		zr = rings[r][0][2]
		for zc, segs in cross_creases:
			if abs(zr - zc) < 1e-4:
				for i in range(np_):
					seg = i if i < half_n - 1 else (np_ - 1 - i)
					if seg in segs:
						creases.append((grid[r][i][0], grid[r][(i + 1) % np_][0], 1.0))
	for r, flip, cap in ((0, True, cap0), (len(grid) - 1, False, cap1)):
		vs = [v for v, _ in grid[r]]
		if flip:
			vs = list(reversed(vs))
		f = bm.faces.new(vs)
		set_face(f, *cap)
		for i in range(np_):
			creases.append((grid[r][i][0], grid[r][(i + 1) % np_][0], 0.95))
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	cl = bm.edges.layers.float.new('crease_edge')
	for a, b, w in creases:
		if a.is_valid and b.is_valid:
			e = bm.edges.get((a, b))
			if e is not None:
				e[cl] = max(e[cl], w)
	for e in bm.edges:
		if len(e.link_faces) == 2 and e.link_faces[0][part_l] != e.link_faces[1][part_l]:
			e[cl] = 1.0
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	o = bpy.data.objects.new(name, me)
	scene.collection.objects.link(o)
	sub = o.modifiers.new('s', 'SUBSURF')
	sub.levels = levels
	sub.render_levels = levels
	sub.use_creases = True
	bpy.context.view_layer.objects.active = o
	bpy.ops.object.modifier_apply(modifier='s')
	for pn in PARTS:
		o.data.materials.append(bpy.data.materials.get(pn) or bpy.data.materials.new(pn))
	pa = o.data.attributes['part'].data
	for i, poly in enumerate(o.data.polygons):
		poly.material_index = pa[i].value
	for v in o.data.vertices:
		PRE_N[(round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5))] = v.normal.copy()
	dec = o.modifiers.new('d', 'DECIMATE')
	dec.delimit = {'MATERIAL'}
	dec.decimate_type = 'DISSOLVE'
	dec.angle_limit = math.radians(angle)
	dec.use_dissolve_boundaries = False
	bpy.ops.object.modifier_apply(modifier='d')
	return o


def stations(z0, z1, step, extra=()):
	s = set()
	z = z0
	while z < z1:
		s.add(round(z, 4))
		z += step
	for v in list(extra) + [z0, z1]:
		if z0 <= v <= z1:
			s.add(round(v, 4))
	return sorted(s)


# The bonnet and fenders.
nz = [FA - AR + 2 * AR * i / 12.0 for i in range(13)]
nose = loft('nose', stations(HZ0, CZ0 + 0.08, 0.2, nz + [HZ0 + 0.02, HZ0 + 0.06, U(-0.6), U(-0.45), U(0.66), U(0.7), U(0.74), FEND1 - 0.02, FEND1, FEND1 + 0.03, CZ0]),
	nose_section, nose_kind, {'lip', 'valley', 'hshoulder'}, ('satin', BLACK), ('paint', WHITE), angle=6.0)
# The cab.
cz = [CZ0 + 0.01, ZA, ZA + 0.006, ZA + 0.02, ZB - 0.02, ZB - 0.006, ZB, ZB + 0.03, ZB + 0.06,
	DOOR_GLASS[0] - 0.02, DOOR_GLASS[0], DOOR_GLASS[0] + 0.005, DOOR_GLASS[1] - 0.005, DOOR_GLASS[1], DOOR_GLASS[1] + 0.02,
	CZ1 - 0.1, CZ1 - 0.05, CZ1 - 0.02]
cz += [lerp(ZA, ZB, i / 6.0) for i in range(1, 6)]
cab = loft('cab', stations(CZ0, CZ1, 0.2, cz), cab_section, cab_kind,
	{'sill', 'belt', 'glass_low', 'glass_high', 'frame'}, ('paint', WHITE), ('paint', WHITE),
	((ZA + 0.02, (8, 9, 10)), (ZB - 0.02, (8, 9, 10)), (ZB, (8, 9, 10, 11))), angle=5.0)
bodies = [nose, cab]
if not ROLLBACK:
	bodies.append(loft('sleeper', stations(SZ0, SZ1, 0.25, [SZ0 + 0.03, SZ1 - 0.03]), sleeper_section, sleeper_kind,
		{'sill'}, ('paint', WHITE), ('paint', WHITE), levels=1))

bpy.context.view_layer.update()


def hit(origin, direction, objs=None):
	best = None
	for o in objs or bodies:
		ok, loc, nrm, _ = o.ray_cast(Vector(origin), Vector(direction).normalized(), distance=8.0)
		if ok and (best is None or (loc - Vector(origin)).length < (best[0] - Vector(origin)).length):
			best = (loc, nrm)
	return best if best else (Vector(origin), Vector(direction).normalized() * -1.0)


def on_side(z, y, s=1.0, objs=None):
	return hit((s * 3.0, y, z), (-s, 0, 0), objs)


def on_front(x, y, objs=None):
	return hit((x, y, FRONT - 2.0), (0, 0, 1), objs)


def on_back(x, y, z_from, objs=None):
	return hit((x, y, z_from), (0, 0, -1), objs)


def facing(n):
	n = Vector(n).normalized()
	x = Vector((0, 1, 0)).cross(n)
	if x.length < 1e-4:
		x = Vector((1, 0, 0))
	x.normalize()
	y = n.cross(x).normalized()
	return Matrix((x, y, n)).transposed().to_euler()


parts = [] # (object, part, colour, smooth, near-only or None to decide by size)


def block(c, size, col, part, rot=(0, 0, 0), bevel=0.006, near=None, segs=1):
	bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0))
	o = bpy.context.active_object
	o.scale = size
	bpy.ops.object.transform_apply(scale=True)
	if bevel > 0:
		m = o.modifiers.new('b', 'BEVEL')
		m.width = bevel
		m.segments = segs
		bpy.ops.object.modifier_apply(modifier='b')
	o.rotation_euler = rot
	o.location = c
	bpy.ops.object.transform_apply(location=True, rotation=True)
	parts.append((o, part, col, False, near))
	return o


def mesh_obj(name, build):
	bm2 = bmesh.new()
	build(bm2)
	me2 = bpy.data.meshes.new(name)
	bm2.to_mesh(me2)
	bm2.free()
	o2 = bpy.data.objects.new(name, me2)
	scene.collection.objects.link(o2)
	return o2


def cyl(a, b, r, col, part, segs=16, caps=(True, True), near=None, r1=None):
	"""A cylinder (or a cone, to r1) from a to b, its side shaded round and
	its ends flat (the side and the ends don't share corners)."""
	a, b = Vector(a), Vector(b)
	ax = (b - a).normalized()
	u = ax.cross(Vector((0, 1, 0)) if abs(ax.y) < 0.9 else Vector((1, 0, 0))).normalized()
	v = ax.cross(u)
	r1 = r if r1 is None else r1

	def build(bm2):
		ra = [bm2.verts.new(a + (u * math.cos(t) + v * math.sin(t)) * r) for t in (2 * math.pi * i / segs for i in range(segs))]
		rb = [bm2.verts.new(b + (u * math.cos(t) + v * math.sin(t)) * r1) for t in (2 * math.pi * i / segs for i in range(segs))]
		for i in range(segs):
			j = (i + 1) % segs
			bm2.faces.new((ra[i], ra[j], rb[j], rb[i]))
		for ends, c, out, rr in ((caps[0], a, -ax, r), (caps[1], b, ax, r1)):
			if ends and rr > 0.0:
				ring = [bm2.verts.new(c + (u * math.cos(t) + v * math.sin(t)) * rr) for t in (2 * math.pi * i / segs for i in range(segs))]
				f = bm2.faces.new(ring)
				f.normal_update()
				if f.normal.dot(out) < 0:
					f.normal_flip()
		bm2.normal_update()
		for f in bm2.faces:
			if len(f.verts) == 4 and f.normal.dot(f.calc_center_median() - (a + b) * 0.5 - ax * ax.dot(f.calc_center_median() - (a + b) * 0.5)) < 0:
				f.normal_flip()
	o = mesh_obj('cyl', build)
	parts.append((o, part, col, True, near))
	return o


def dome(c, r, axis, col, part, segs=12, rings=4, near=None):
	"""A half sphere on c, bulging along axis (a lamp's lens, a tank's end)."""
	c, ax = Vector(c), Vector(axis).normalized()
	u = ax.cross(Vector((0, 1, 0)) if abs(ax.y) < 0.9 else Vector((1, 0, 0))).normalized()
	v = ax.cross(u)

	def build(bm2):
		rows = []
		for k in range(rings):
			p = (math.pi * 0.5) * k / rings
			rows.append([bm2.verts.new(c + ax * (math.sin(p) * r) + (u * math.cos(t) + v * math.sin(t)) * math.cos(p) * r) for t in (2 * math.pi * i / segs for i in range(segs))])
		tip = bm2.verts.new(c + ax * r)
		for k in range(rings - 1):
			for i in range(segs):
				j = (i + 1) % segs
				bm2.faces.new((rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i]))
		for i in range(segs):
			bm2.faces.new((rows[-1][i], rows[-1][(i + 1) % segs], tip))
		bm2.normal_update()
		for f in bm2.faces:
			if f.normal.dot(f.calc_center_median() - c) < 0:
				f.normal_flip()
	o = mesh_obj('dome', build)
	parts.append((o, part, col, True, near))
	return o


def ribbon(points, half_h, lift, col, part, up_fn=None, near=None):
	"""A thin band laid along [(centre, normal), ...] on the body."""
	def build(bm2):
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
	o = mesh_obj('ribbon', build)
	parts.append((o, part, col, False, near))
	return o


def words(text, c, rot, size, col, part, near=None):
	"""Flat lettering just off the paint (docs/models.md, rule 10)."""
	bpy.ops.object.text_add(location=(0, 0, 0))
	t = bpy.context.active_object
	t.data.body = text
	t.data.size = size
	t.data.extrude = 0.0
	t.data.align_x = 'CENTER'
	t.data.align_y = 'CENTER'
	t.data.resolution_u = 2
	bpy.ops.object.convert(target='MESH')
	o = bpy.context.active_object
	o.rotation_euler = rot
	o.location = c
	bpy.ops.object.transform_apply(location=True, rotation=True)
	parts.append((o, part, col, False, True if near is None else near)) # lettering is small trim
	return o


def tread(c, w, d, near=None):
	"""A step: a galvanised plate with its grip slots (flat quads)."""
	block(c, (w, 0.02, d), TREAD, 'chrome', bevel=0.004)
	n = max(2, int(w / 0.06))
	for i in range(n):
		x = c[0] - w * 0.5 + (i + 0.5) * w / n
		block((x, c[1] + 0.0105, c[2]), (0.018, 0.001, d - 0.04), STEEL, 'steel', bevel=0.0, near=True)


# --- the grille ------------------------------------------------------------------------

GT = key(HT, HZ0, True) + 0.05 # the shell's top
GB = 0.86 + DY # its foot, on the bumper
GX = key(HW, HZ0, True) + 0.035 # its half width
GZ = HZ0 - 0.07 # its face
# The shell: a deep chrome frame round the front of the bonnet, a crown on
# top, its sides a little proud of the bonnet.
for s in (-1.0, 1.0):
	block((s * (GX - 0.035), (GB + GT) * 0.5, GZ + 0.06), (0.07, GT - GB, 0.14), CHROME, 'chrome', bevel=0.02)
block((0, GT - 0.04, GZ + 0.06), (GX * 2.0, 0.08, 0.14), CHROME, 'chrome', bevel=0.02)
block((0, GT + 0.012, GZ + 0.07), (GX * 2.0 - 0.06, 0.03, 0.12), CHROME, 'chrome', bevel=0.012)
block((0, GB + 0.03, GZ + 0.06), (GX * 2.0, 0.06, 0.14), CHROME, 'chrome', bevel=0.015)
# Behind it the black radiator, and the bars: upright chrome slats close
# together, a bar across the middle.
block((0, (GB + GT) * 0.5 - 0.01, GZ + 0.1), (GX * 2.0 - 0.1, GT - GB - 0.12, 0.02), BLACK, 'satin', bevel=0.0)
NB = 17
for i in range(NB):
	x = -GX + 0.07 + (i + 0.5) * (GX * 2.0 - 0.14) / NB
	block((x, (GB + GT) * 0.5 - 0.01, GZ + 0.07), (0.02, GT - GB - 0.12, 0.022), CHROME, 'chrome', bevel=0.0)
block((0, (GB + GT) * 0.5 + 0.05, GZ + 0.03), (GX * 2.0 - 0.1, 0.03, 0.02), CHROME, 'chrome', bevel=0.006)
# The maker's oval on the crown: red, the name in chrome.
oc = Vector((0, GT - 0.04, GZ - 0.012))
block(oc, (0.42, 0.11, 0.02), CHROME, 'chrome', bevel=0.05)
block(oc + Vector((0, 0, -0.008)), (0.38, 0.08, 0.008), RED, 'lens', bevel=0.035)
words('WESTERLY', oc + Vector((0, -0.002, -0.0135)), (0, math.pi, 0), 0.05, CHROME, 'chrome')

# --- the bumper: a deep chrome bar, a tow pin in the middle ---------------------------------

BY = 0.66 + DY
block((0, BY, FRONT + 0.08), (2.38, 0.34, 0.16), CHROME, 'chrome', bevel=0.03)
for s in (-1.0, 1.0):
	block((s * 0.55, BY - 0.2, FRONT + 0.16), (0.08, 0.1, 0.12), STEEL, 'steel', bevel=0.01) # tow hooks
	block((s * 0.42, BY, FRONT + 0.25), (0.08, 0.2, 0.22), STEEL, 'steel', bevel=0.0) # brackets to the frame
block((0, BY - 0.24, FRONT + 0.3), (1.0, 0.08, 0.3), STEEL, 'steel', bevel=0.0)

# --- on the fenders: headlamps, turn lamps, marker lamps, hood mirrors ----------------------

for s in (-1.0, 1.0):
	# Two round headlamps side by side in a chrome pod on a bracket off the
	# fender's nose, beside the grille.
	pz = U(-0.58)
	fc, fn = hit((s * 0.76, 3.0, pz), (0, -1, 0), [nose])
	py = fc.y + 0.2
	pc = Vector((s * 0.76, py, pz))
	cyl(fc - Vector((0, 0.02, 0)), pc, 0.03, CHROME, 'chrome', 10) # its stalk
	block(pc, (0.4, 0.19, 0.17), CHROME, 'chrome', bevel=0.05)
	for lx in (-0.095, 0.095):
		lc = pc + Vector((s * lx, 0, -0.086))
		cyl(lc + Vector((0, 0, 0.004)), lc - Vector((0, 0, 0.004)), 0.082, CHROME, 'chrome', 14, (False, True))
		dome(lc - Vector((0, 0, 0.002)), 0.072, (0, 0, -1), CLEAR, 'lens', 14, 2)
	# The turn lamp: amber, on the fender's nose under the pod.
	tc, tn = hit((s * 0.82, 0.94 + DY, FRONT - 1.0), (0, 0, 1), [nose])
	block(tc + tn * 0.01, (0.18, 0.07, 0.03), CHROME, 'chrome', facing(tn), 0.01)
	block(tc + tn * 0.024, (0.16, 0.055, 0.01), AMBER, 'lens', facing(tn), 0.006)
	# An amber marker on the fender's top over the wheel, and one on its
	# side.
	mc, mn = hit((s * 1.05, 3.0, FA - 0.1), (0, -1, 0), [nose])
	dome(mc, 0.035, mn, AMBER, 'lens', 8, 2)
	sc, sn = on_side(FA - 0.45, 0.98 + DY, s, [nose])
	block(sc + sn * 0.008, (0.1, 0.04, 0.016), AMBER, 'lens', facing(sn), 0.006)
	# A round convex mirror on a stalk off the fender, looking back.
	hm, _ = hit((s * 1.0, 3.0, FA + 0.25), (0, -1, 0), [nose])
	cyl(hm, hm + Vector((s * 0.08, 0.3, 0)), 0.011, CHROME, 'chrome', 8)
	head = hm + Vector((s * 0.1, 0.34, 0.0))
	cyl(head + Vector((0, 0, -0.03)), head, 0.07, BLACK, 'satin', 16, (True, False))
	dome(head + Vector((0, 0, 0.002)), 0.064, (0, 0, 1), (0.6, 0.64, 0.68, 1.0), 'chrome', 12, 2)

# --- the air cleaners: chrome cans standing either side of the cowl ---------------------

ACZ = CZ0 - 0.24
for s in (-1.0, 1.0):
	ax_ = s * (key(HW, ACZ, True) + 0.2)
	y0 = 1.42 + DY
	y1 = 1.94 + DY
	cyl((ax_, y0, ACZ), (ax_, y1, ACZ), 0.18, CHROME, 'chrome', 18, (False, False))
	dome((ax_, y1, ACZ), 0.18, (0, 1, 0), CHROME, 'chrome', 18, 2)
	cyl((ax_, y0 - 0.1, ACZ), (ax_, y0, ACZ), 0.1, CHROME, 'chrome', 14, (True, False), r1=0.18) # its funnel underneath
	for yy in (y0 + 0.08, y1 - 0.1):
		cyl((ax_, yy, ACZ), (ax_, yy + 0.035, ACZ), 0.188, BLACK, 'satin', 18, (False, False), near=True) # the straps
	# The pipe into the bonnet's side, and the bracket to the cowl.
	cyl((ax_ - s * 0.14, y1 - 0.2, ACZ), (s * key(HW, ACZ, True), y1 - 0.2, ACZ), 0.065, CHROME, 'chrome', 12)
	block((ax_, y0 + 0.2, ACZ + 0.19), (0.06, 0.3, 0.05), STEEL, 'steel', bevel=0.0)

# --- the cab's dressing: visor, marker lamps, door gaps, handles, mirrors, steps ------------

# The sun visor across the top of the windscreen, painted, on two brackets.
vz = ZB - 0.02
block((0, ROOFY - 0.04, vz - 0.17), (CW * 2.0 - 0.1, 0.03, 0.36), WHITE, 'paint', (-0.22, 0, 0), 0.01) # its front edge lower
for s in (-1.0, 1.0):
	block((s * 0.7, ROOFY - 0.03, vz - 0.02), (0.04, 0.06, 0.1), STEEL, 'steel', bevel=0.0)
	# Five amber clearance lamps along the visor's front edge.
for i in range(5):
	mx = (i - 2) * 0.28
	dome((mx, ROOFY - 0.1, vz - 0.345), 0.03, (0, -0.25, -1), AMBER, 'lens', 8, 2)
# The wipers: hung from the top of the windscreen, parked upright at the
# panes' outer edges (laid on the glass by a ray, never in the air).
for s in (-1.0, 1.0):
	ok_c, wn = hit((s * 0.82, BELT + 0.45, ZA - 1.0), (0, 0, 1), [cab])
	if wn.z < -0.5:
		block(ok_c + wn * 0.015, (0.016, 0.6, 0.012), BLACK, 'satin', facing(wn), 0.003)
		block(ok_c + wn * 0.02 + Vector((0, 0.32, 0.0)), (0.03, 0.05, 0.02), BLACK, 'satin', facing(wn), 0.004)
for s in (-1.0, 1.0):
	# The door's gaps: its front edge along the A pillar, its back edge,
	# under the glass along its foot.
	zf = ZA + 0.025
	for zz, top in ((zf, BELT - 0.02), (ZDB, ROOFY - 0.1)):
		pts = [on_side(zz, lerp(Y0 + 0.06, top, i / 10.0), s, [cab]) for i in range(11)]
		ribbon(pts, 0.004, 0.0015, BLACK, 'satin', lambda i: Vector((0, 0, 1)), near=True)
	pts = [on_side(lerp(zf, ZDB, i / 10.0), Y0 + 0.06, s, [cab]) for i in range(11)]
	ribbon(pts, 0.004, 0.0015, BLACK, 'satin', near=True)
	pts = [on_side(lerp(DOOR_GLASS[0] - 0.04, ZDB, i / 10.0), ROOFY - 0.1, s, [cab]) for i in range(11)]
	ribbon(pts, 0.004, 0.0015, BLACK, 'satin', near=True)
	# The vent window's post in the door glass's front corner.
	zp = DOOR_GLASS[0] + 0.22
	pts = [on_side(zp, lerp(BELT + 0.01, ROOFY - 0.14, i / 6.0), s, [cab]) for i in range(7)]
	ribbon(pts, 0.012, 0.004, BLACK, 'rubber', lambda i: Vector((0, 0, 1)))
	# The handle and its lock, a chrome strip along the door's foot.
	hc, hn = on_side(ZDB - 0.16, BELT - 0.14, s, [cab])
	block(hc + hn * 0.012, (0.2, 0.04, 0.025), CHROME, 'chrome', facing(hn), 0.01)
	block(hc + hn * 0.006 + Vector((0, 0, 0.13)), (0.035, 0.035, 0.012), CHROME, 'chrome', facing(hn), 0.006, near=True)
	# Grab handles: one up the A pillar, one up the cab's back corner.
	for gz, g0, g1 in ((ZA + 0.06, BELT - 0.6, BELT + 0.35), (CZ1 - 0.1, Y0 + 0.3, BELT + 0.1)):
		gx = s * (CW + 0.06)
		cyl((gx, g0, gz), (gx, g1, gz), 0.016, CHROME, 'chrome', 8, near=True)
		for gy in (g0, g1):
			cyl((s * (CW - 0.01), gy, gz), (gx, gy, gz), 0.014, CHROME, 'chrome', 8, (False, False), near=True)
	# West-coast mirrors: two chrome arms off the door's front to a tall
	# black head, the glass looking back, a round convex under it.
	mz = ZA + 0.14
	mx = s * (CW + 0.34)
	for ay, by in ((BELT - 0.05, BELT + 0.02), (ROOFY - 0.25, BELT + 0.6)):
		cyl((s * CW, ay, mz), (mx, by, mz), 0.013, CHROME, 'chrome', 8)
	head = Vector((mx, BELT + 0.32, mz))
	block(head, (0.09, 0.52, 0.06), BLACK, 'satin', bevel=0.02)
	block(head + Vector((0, 0, 0.031)), (0.075, 0.48, 0.004), (0.6, 0.64, 0.68, 1.0), 'chrome', bevel=0.0)
	cyl((mx, BELT - 0.06, mz), (mx, BELT + 0.06, mz), 0.01, CHROME, 'chrome', 8)
	cc = Vector((mx, BELT - 0.14, mz))
	cyl(cc + Vector((0, 0, -0.03)), cc, 0.075, BLACK, 'satin', 16, (True, False))
	dome(cc + Vector((0, 0, 0.002)), 0.068, (0, 0, 1), (0.6, 0.64, 0.68, 1.0), 'chrome', 12, 2)
	# The cab's back window (dark, set in the back wall).
	if s > 0:
		bc, bn = on_back(0.0, BELT + 0.33, CZ1 + 0.5, [cab])
		block(bc + bn * 0.005, (0.86, 0.38, 0.012), BLACK, 'satin', facing(bn), 0.02)
		block(bc + bn * 0.01, (0.8, 0.32, 0.006), (0.03, 0.035, 0.04, 1.0), 'lens', facing(bn), 0.015)
	# The maker's name on the bonnet's side, ahead of the air cleaner, and
	# the model's on the cowl.
	bc2, bn2 = on_side(CZ0 - 0.62, 1.7 + DY, s, [nose])
	words('WESTERLY', bc2 + bn2 * 0.003, facing(bn2), 0.09, CHROME, 'chrome')
	# Little round amber cab lamps on the top corners, front of the roof.
	dome((s * (CW - 0.09), ROOFY + 0.004, ZB + 0.12), 0.03, (0, 1, 0), AMBER, 'lens', 8, 2)

# --- under the doors: chrome tanks, steps, the battery box -----------------------------------

TANK_Y, TANK_R = 0.74 + DY, 0.3
T0, T1 = (U(1.42), U(2.35)) if ROLLBACK else (U(1.42), U(2.62))
for s in (-1.0, 1.0):
	tx = s * (CW - 0.12)
	cyl((tx, TANK_Y, T0), (tx, TANK_Y, T1), TANK_R, CHROME, 'chrome', 16)
	for tz in (T0 + 0.16, T1 - 0.16):
		cyl((tx, TANK_Y, tz), (tx, TANK_Y, tz + 0.05), TANK_R + 0.012, BLACK, 'satin', 16, (False, False), near=True) # its straps
	cyl((tx, TANK_Y + TANK_R - 0.02, (T0 + T1) * 0.5), (tx, TANK_Y + TANK_R + 0.03, (T0 + T1) * 0.5), 0.05, CHROME, 'chrome', 12)
	block((s * 0.62, TANK_Y + 0.1, (T0 + T1) * 0.5), (0.26, 0.07, T1 - T0 - 0.2), STEEL, 'steel', bevel=0.0) # bracket to the frame
	# Steps up to the door ahead of the tank, a tread on the tank's top.
	sz_ = T0 - 0.1
	tread((s * (CW - 0.05), 0.5 + DY, sz_), 0.34, 0.16)
	tread((s * (CW - 0.07), TANK_Y + 0.24, sz_ - 0.02), 0.3, 0.16)
	block((s * (CW - 0.24), 0.78 + DY, sz_ + 0.02), (0.03, 0.62, 0.14), STEEL, 'steel', bevel=0.0)
	tread((s * (CW - 0.12), TANK_Y + TANK_R + 0.005, (T0 + T1) * 0.5 - 0.15), 0.32, 0.5)

# --- stacks: twin chrome pipes behind the cab (or the sleeper) -----------------------------

STZ = CZ1 + 0.14 if ROLLBACK else SZ1 + 0.13
for s in (-1.0, 1.0):
	x = s * 0.92
	top = ROOFY + 0.75
	cyl((x, 1.1 + DY, STZ), (x, top, STZ), 0.085, CHROME, 'chrome', 12, (False, False))
	cyl((x, 1.6 + DY, STZ), (x, 2.55 + DY, STZ), 0.108, BRUSHED, 'chrome', 14, (True, True)) # the heat shield
	cyl((x, top, STZ), (x, top + 0.16, STZ - 0.07), 0.085, CHROME, 'chrome', 12, (False, True)) # mitred
	for y in (1.75 + DY, 2.85 + DY):
		block((x, y, STZ - 0.11), (0.05, 0.05, 0.14), STEEL, 'steel', bevel=0.0)

if not ROLLBACK:
	# The boot between the cab and the sleeper, the sleeper's little side
	# windows, a grab handle on its back corner, air horns on the cab roof.
	block((0, (Y0 + ROOFY) * 0.5, (CZ1 + SZ0) * 0.5), (CW * 2.0 - 0.1, ROOFY - Y0 - 0.12, SZ0 - CZ1 + 0.04), BLACK, 'satin', bevel=0.02)
	for s in (-1.0, 1.0):
		wc, wn = on_side((SZ0 + SZ1) * 0.5, BELT + 0.25, s, [bodies[2]])
		block(wc + wn * 0.004, (0.42, 0.26, 0.012), BLACK, 'satin', facing(wn), 0.03)
		block(wc + wn * 0.009, (0.38, 0.22, 0.006), (0.03, 0.035, 0.04, 1.0), 'lens', facing(wn), 0.025)
		cyl((s * 0.36, ROOFY + 0.08, CZ1 - 0.5), (s * 0.36, ROOFY + 0.08, CZ1 - 1.0 - 0.12 * s), 0.025, CHROME, 'chrome', 12, r1=0.07)
	block((0, ROOFY + 0.03, CZ1 - 0.48), (0.8, 0.05, 0.08), CHROME, 'chrome', bevel=0.01)
else:
	# The tow truck's light bar across the roof: amber and white domes in a
	# black housing on feet.
	lz = (ZB + CZ1) * 0.5
	block((0, ROOFY + 0.08, lz), (1.6, 0.08, 0.26), BLACK, 'satin', bevel=0.025)
	for s in (-1.0, 1.0):
		block((s * 0.6, ROOFY + 0.02, lz), (0.06, 0.06, 0.2), STEEL, 'steel', bevel=0.0)
	for i in range(6):
		x = -0.62 + i * 0.248
		dome((x, ROOFY + 0.12, lz), 0.1, (0, 1, 0), AMBER if i % 2 == 0 else CLEAR, 'lens', 12, 2)

# --- export ------------------------------------------------------------------------------

out = {"verts": [], "normals": [], "colors": [], "parts": [], "indices": [], "near": [], "plate": [], "lamps": []}


def export_body(o, inner):
	bm = bmesh.new()
	bm.from_mesh(o.data)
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
		# The cab's walls and roof seen from inside, in dark trim (near only):
		# above the door cards, round the glass and the headliner.
		fc = f.calc_center_median()
		if inner and PARTS[p] != 'glass' and fc.y > BELT - 0.15 and fc.z > ZA - 0.01 and fc.z < CZ1 + 0.01:
			inn = []
			for v in reversed(f.verts):
				inn.append(len(out["verts"]) // 3)
				nn = -f.normal
				out["verts"] += [v.co.x, v.co.y, v.co.z]
				out["normals"] += [nn.x, nn.y, nn.z]
			out["indices"] += inn
			out["near"].append(1)
			out["parts"].append('satin')
			out["colors"] += [0.16, 0.16, 0.17, 1.0]
	bm.free()


COUNT = '--count' in sys.argv
for o in bodies:
	n0 = len(out["indices"])
	export_body(o, o is cab)
	if COUNT:
		print('  %-10s %6d' % (o.name, (len(out["indices"]) - n0) // 3))
tally = {}
for o, part, col, smooth, near in parts:
	dims = o.dimensions
	small = near if near is not None else (1 if part in ('satin', 'chrome', 'rubber', 'steel') and max(dims) < 0.12 else 0)
	bm = bmesh.new()
	bm.from_mesh(o.data)
	bmesh.ops.triangulate(bm, faces=bm.faces)
	bm.normal_update()
	for f in bm.faces:
		ids = []
		for v in f.verts:
			ids.append(len(out["verts"]) // 3)
			if smooth:
				# Round shading on a cylinder's side or a dome; its flat ends flat.
				ns = [lf.normal for lf in v.link_faces if lf.normal.dot(f.normal) > 0.5]
				n = Vector((0, 0, 0))
				for x in ns:
					n += x
				n = n.normalized() if n.length > 0 else f.normal
			else:
				n = v.normal if part == 'paint' else f.normal
			out["verts"] += [v.co.x, v.co.y, v.co.z]
			out["normals"] += [n.x, n.y, n.z]
		out["indices"] += ids
		out["near"].append(1 if small else 0)
		out["parts"].append(part)
		out["colors"] += list(col)
	if COUNT:
		k = (o.name.split('.')[0], part, 1 if small else 0)
		tally[k] = tally.get(k, 0) + len(bm.faces)
	bm.free()
for k in sorted(tally, key=lambda k: -tally[k]):
	print('  %-10s %-7s near %d %6d' % (k[0], k[1], k[2], tally[k]))

# Where TruckBuilder puts the interior: the cab's inside, the windscreen's
# foot and top, the door's back edge.
out["cab"] = {"hw": CW, "z0": CZ0, "z1": CZ1, "y0": Y0, "roof": ROOFY, "belt": BELT, "za": ZA, "zb": ZB, "door": ZDB,
	"front": FRONT, "sleeper": [] if ROLLBACK else [SZ0, SZ1], "stacks": STZ}
for key_, places in (("verts", 4), ("normals", 3), ("colors", 3)):
	out[key_] = [round(v, places) for v in out[key_]]
json.dump(out, open(OUT, 'w'), separators=(',', ':'))
print(('rollback' if ROLLBACK else 'hauler') + ': %d triangles, %d of them near-only' % (len(out["indices"]) // 3, sum(out["near"])))
