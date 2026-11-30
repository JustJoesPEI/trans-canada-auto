# The Hanaka Civique's wheel and tyre, modelled in Blender.
#
#   python3 -I tools/blender/civique_wheel.py data/vehicles/civique_wheel.json
#
# Writes the wheel and, beside it (_far.json), the far one, for
# CarBuilder.wheel_mesh's "eg7" style. Only the tyre and the rim (parts
# rubber and chrome) spin; the brake behind is the game's own.
#
# Needs Blender's Python module (BPY_PATH or /tmp/bpyenv/lib). Writes the
# mesh in the game's axes (y up, the wheel's outside face toward +x, its
# centre at the origin), metres, as civique_body.py does: positions, normals,
# a colour (ambient occlusion baked in) and a part per triangle.
#
# A 185/60R14 on a 14-inch seven-spoke alloy, as on the early-90s hatch:
# a tyre with a bead, a sidewall that bulges, square shoulders, three
# grooves round the tread and blocks across the shoulders; the rim with
# its lip, barrel and dish; seven tapered spokes; a raised hub with four
# lug nuts and a centre cap; behind it the brake disc and caliper.
import json
import math
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh
from mathutils import Vector

OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/wheel.json'
R = 0.3 # the tyre's radius
HW = 0.0975 # half the tread's width
RIM = 0.178 # the rim's radius (14 inch)
RUBBER = (0.045, 0.045, 0.05, 1.0)
WALL = (0.06, 0.06, 0.065, 1.0)
ALLOY = (0.66, 0.67, 0.69, 1.0)
DARK = (0.05, 0.05, 0.055, 1.0)
DISC = (0.36, 0.35, 0.34, 1.0)
CALIPER = (0.12, 0.12, 0.13, 1.0)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = []


def add(bm, name, part, col, smooth=True):
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	for p in me.polygons:
		p.use_smooth = smooth
	o = bpy.data.objects.new(name, me)
	scene.collection.objects.link(o)
	parts.append((o, part, col))
	return o


def lathe(profile, segs, radius_at=None):
	"""Turn [(x, r), ...] round the x axis. radius_at(i, j, r) can change a
	point's radius (the tread blocks)."""
	bm = bmesh.new()
	rows = []
	for i, (x, r) in enumerate(profile):
		row = []
		for j in range(segs):
			a = 2.0 * math.pi * j / segs
			rr = radius_at(i, j, r) if radius_at else r
			row.append(bm.verts.new((x, math.cos(a) * rr, math.sin(a) * rr)))
		rows.append(row)
	for i in range(len(rows) - 1):
		for j in range(segs):
			j2 = (j + 1) % segs
			bm.faces.new((rows[i][j], rows[i][j2], rows[i + 1][j2], rows[i + 1][j]))
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return bm


def whole_outward(bm):
	"""Keep a connected surface's own consistent winding (the lathe's) and
	turn the whole of it if it faces in: face by face, the walls of the
	grooves and lugs would be turned the wrong way and seen through."""
	bm.normal_update()
	far = max(bm.faces, key=lambda f: math.hypot(f.calc_center_median().y, f.calc_center_median().z))
	c = far.calc_center_median()
	if far.normal.dot(Vector((0.0, c.y, c.z))) < 0:
		for f in bm.faces:
			f.normal_flip()


def outward(bm, centre_fn):
	"""Face every face away from centre_fn(face centre)."""
	bm.normal_update()
	for f in bm.faces:
		c = f.calc_center_median()
		if f.normal.dot(c - centre_fn(c)) < 0:
			f.normal_flip()


def two_sided(bm):
	"""Copy every face facing the other way: thin sheets seen from both sides."""
	got = bmesh.ops.duplicate(bm, geom=list(bm.faces))
	new = [g for g in got['geom'] if isinstance(g, bmesh.types.BMFace)]
	bmesh.ops.reverse_faces(bm, faces=new)
	# Lift the copy a hair along its new normals so the two don't fight.
	bm.normal_update()
	for f in new:
		for v in f.verts:
			v.co += f.normal * 0.0002


def bevel(o, width, segs=1, angle=40):
	m = o.modifiers.new('b', 'BEVEL')
	m.width = width
	m.segments = segs
	m.limit_method = 'ANGLE'
	m.angle_limit = math.radians(angle)
	bpy.context.view_layer.objects.active = o
	bpy.ops.object.modifier_apply(modifier='b')


# --- the tyre --------------------------------------------------------------------------------
# Outside wall (x > 0) to inside wall, round the shoulder and over the tread.
side = [(0.083, RIM + 0.004), (0.096, RIM + 0.022), (0.103, 0.24), (0.097, 0.272),
	(0.084, 0.294), (0.072, 0.3)]
tread = [(0.072, R), (0.032, R), (0.032, R - 0.009), (0.02, R - 0.009), (0.02, R), (-0.02, R),
	(-0.02, R - 0.009), (-0.032, R - 0.009), (-0.032, R), (-0.072, R)]
inner = [(x * -1.0, r) for x, r in reversed(side)]
# The inside wall faces the axle and is never seen: it's its own plain,
# coarser ring (docs/models.md, rule 10). The tread and both shoulders,
# which show from the front and the back, keep the full pattern.
cut = next(i for i, (x, r) in enumerate(inner) if r < R * 0.92)
prof = side + tread[1:-1] + inner[:cut]
INNER = inner[cut - 1:]
SEGS = 40
shoulder_rows = set()
for i, (x, r) in enumerate(prof):
	if abs(x) > 0.032 and r > 0.29:
		shoulder_rows.add(i)


def blocks(i, j, r):
	# A groove across each shoulder every other step round: the blocks.
	if i in shoulder_rows and j % 2 == 0:
		return r - 0.007
	return r


bm = lathe(prof, SEGS, blocks)
whole_outward(bm)
o = add(bm, 'tyre', 'rubber', RUBBER)
bm = lathe(INNER, 24)
whole_outward(bm)
add(bm, 'tyre_inside', 'rubber', WALL)
# The sidewalls a shade lighter than the tread (they're seen more).
WALL_FACES = set(f.index for f in o.data.polygons if abs(f.center.x) > 0.075 and math.hypot(f.center.y, f.center.z) < 0.29)

# --- the rim ---------------------------------------------------------------------------------
# From the inside flange, along the barrel, up over the outside lip and down
# into the dish where the spokes start.
rim = [(-0.085, RIM + 0.012), (-0.08, RIM), (-0.07, RIM - 0.012), (0.05, RIM - 0.012),
	(0.066, RIM - 0.004), (0.074, RIM + 0.006), (0.084, RIM + 0.012), (0.088, RIM + 0.006),
	(0.086, RIM - 0.004), (0.078, RIM - 0.012), (0.066, RIM - 0.02)]
bm = lathe(rim, SEGS)
# One-sided, facing the way it's seen: out of the wheel and in toward the axle.
outward(bm, lambda c: c * 2.0 - Vector((0.5, 0.0, 0.0)))
o = add(bm, 'rim', 'chrome', ALLOY)
# Inside the barrel and the inside flange: dark, as in the shadow of a real one.
RIM_DARK = set(f.index for f in o.data.polygons if f.center.x < 0.05)

# The spokes: seven, tapered, the face sloping back from the hub to the rim.
for n in range(7):
	a = 2.0 * math.pi * (n + 0.5) / 7.0
	up = Vector((0.0, math.cos(a), math.sin(a)))
	across = Vector((0.0, -math.sin(a), math.cos(a)))
	bm = bmesh.new()
	vs = []
	for r, half, xf, xb in ((0.045, 0.017, 0.07, 0.035), (RIM - 0.016, 0.028, 0.06, 0.03)):
		for s in (-1, 1):
			for x in (xf, xb):
				vs.append(bm.verts.new(Vector((x, 0.0, 0.0)) + up * r + across * (half * s)))
	# vs: hub (-,f) (-,b) (+,f) (+,b), rim the same
	q = [(0, 2, 6, 4), (1, 5, 7, 3), (0, 4, 5, 1), (2, 3, 7, 6), (0, 1, 3, 2), (4, 6, 7, 5)]
	for f in q:
		bm.faces.new([vs[i] for i in f])
	outward(bm, lambda c, up=up: Vector((0.05, 0.0, 0.0)) + up * up.dot(c))
	o = add(bm, 'spoke', 'chrome', ALLOY, smooth=False)
	bevel(o, 0.004, 1)

# The hub: a raised boss, the four lug nuts, the centre cap with its badge ring.
hub = [(0.03, 0.0), (0.03, 0.06), (0.07, 0.06), (0.076, 0.052), (0.078, 0.032), (0.084, 0.03), (0.088, 0.024), (0.09, 0.0)]
bm = lathe([(x, max(r, 0.0005)) for x, r in hub], 24)
outward(bm, lambda c: Vector((0.0, 0.0, 0.0)))
o = add(bm, 'hub', 'chrome', ALLOY)
HUB_RING = set(f.index for f in o.data.polygons if 0.083 < f.center.x < 0.089)
for n in range(4):
	a = 2.0 * math.pi * n / 4.0 + math.pi / 4
	c = Vector((0.0, math.cos(a) * 0.046, math.sin(a) * 0.046))
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.0085, radius2=0.0065, depth=0.016)
	for v in bm.verts:
		v.co = Vector((v.co.z + 0.084, v.co.x, v.co.y)) + c
	outward(bm, lambda p, c=c: Vector((0.076, c.y, c.z)))
	add(bm, 'lug', 'chrome', (0.75, 0.76, 0.78, 1.0), smooth=False)
# The valve stem, between two spokes near the rim.
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.004, radius2=0.003, depth=0.02)
for v in bm.verts:
	v.co = Vector((v.co.z + 0.07, v.co.x, v.co.y + RIM - 0.026))
outward(bm, lambda p: Vector((p.x, 0.0, RIM - 0.026)))
add(bm, 'valve', 'satin', DARK, smooth=False)

# --- behind the spokes: the hub face, the brake disc, the caliper -------------------------
back = [(-0.04, 0.0005), (-0.04, RIM - 0.012)]
bm = lathe(back, 24)
outward(bm, lambda c: Vector((-1.0, 0.0, 0.0))) # seen only from outside: one-sided
add(bm, 'backplate', 'satin', DARK)
disc = [(-0.02, 0.07), (-0.02, 0.128), (0.0, 0.128), (0.0, 0.07)]
bm = lathe(disc, 24)
outward(bm, lambda c: Vector((-1.0, 0.0, 0.0)))
add(bm, 'disc', 'satin', DISC)
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
	v.co = Vector((v.co.x * 0.04 - 0.008, v.co.y * 0.075 + 0.105, v.co.z * 0.05 - 0.06))
o = add(bm, 'caliper', 'satin', CALIPER, smooth=False)
bevel(o, 0.008, 2, 30)

# --- ambient occlusion, baked into the colours -------------------------------------------
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 48
mat = bpy.data.materials.new('bake')
for o, part, col in parts:
	o.data.materials.append(mat)
	o.data.color_attributes.new('AO', 'FLOAT_COLOR', 'POINT')
	o.data.color_attributes.active_color = o.data.color_attributes['AO']
	o.select_set(True)
bpy.context.view_layer.objects.active = parts[0][0]
scene.render.bake.target = 'VERTEX_COLORS'
bpy.ops.object.bake(type='AO')

out = {"verts": [], "normals": [], "colors": [], "parts": [], "indices": []}
for o, part, col in parts:
	m = o.data
	ao = m.color_attributes['AO']
	for p in m.polygons:
		base = col
		if o.name.startswith('tyre') and p.index in WALL_FACES:
			base = WALL
		if o.name.startswith('rim') and p.index in RIM_DARK:
			base = DARK
		if o.name.startswith('hub') and p.index in HUB_RING:
			base = (0.15, 0.16, 0.18, 1.0)
		vids = list(p.vertices)
		loops = list(p.loop_indices)
		k = sum(ao.data[v].color[0] for v in vids) / len(vids)
		k = 0.35 + 0.65 * k
		c = [base[0] * k, base[1] * k, base[2] * k, base[3]]
		first = len(out["verts"]) // 3
		for v, li in zip(vids, loops):
			co = m.vertices[v].co
			nr = m.corner_normals[li].vector if hasattr(m, 'corner_normals') else m.loops[li].normal
			out["verts"] += [co.x, co.y, co.z]
			out["normals"] += [nr.x, nr.y, nr.z]
		for t in range(1, len(vids) - 1):
			out["indices"] += [first, first + t + 1, first + t]
			out["parts"].append(part)
			out["colors"] += c
for d in (out,):
	for key, places in (("verts", 4), ("normals", 3), ("colors", 3)):
		d[key] = [round(v, places) for v in d[key]]
json.dump(out, open(OUT, 'w'), separators=(',', ':'))
print('wheel: %d triangles' % (len(out["indices"]) // 3))

# --- the far wheel: seen from 30 m on, a few hundred triangles ---------------------------
far = {"verts": [], "normals": [], "colors": [], "parts": [], "indices": []}


def tri(a, b, c, part, col):
	n = (Vector(b) - Vector(a)).cross(Vector(c) - Vector(a)).normalized()
	first = len(far["verts"]) // 3
	for p in (a, b, c):
		far["verts"] += list(p)
		far["normals"] += list(n)
	far["indices"] += [first, first + 1, first + 2]
	far["parts"].append(part)
	far["colors"] += list(col)


def ring(x, r, a):
	return (x, math.cos(a) * r, math.sin(a) * r)


FS = 16
fprof = [(0.08, RIM), (0.1, 0.235), (0.075, R), (-0.075, R), (-0.1, 0.235), (-0.08, RIM)]
for i in range(len(fprof) - 1):
	for j in range(FS):
		a0 = 2 * math.pi * j / FS
		a1 = 2 * math.pi * (j + 1) / FS
		(x0, r0), (x1, r1) = fprof[i], fprof[i + 1]
		col = WALL if abs(x0) > 0.09 or abs(x1) > 0.09 else RUBBER
		tri(ring(x0, r0, a0), ring(x1, r1, a0), ring(x1, r1, a1), 'rubber', col)
		tri(ring(x0, r0, a0), ring(x1, r1, a1), ring(x0, r0, a1), 'rubber', col)
# The face: the lip, then seven spokes and the gaps between them, the hub.
for j in range(FS):
	a0 = 2 * math.pi * j / FS
	a1 = 2 * math.pi * (j + 1) / FS
	tri(ring(0.08, RIM, a0), ring(0.08, RIM - 0.02, a0), ring(0.08, RIM - 0.02, a1), 'chrome', ALLOY)
	tri(ring(0.08, RIM, a0), ring(0.08, RIM - 0.02, a1), ring(0.08, RIM, a1), 'chrome', ALLOY)
for j in range(14):
	a0 = 2 * math.pi * j / 14
	a1 = 2 * math.pi * (j + 1) / 14
	col = ALLOY if j % 2 == 1 else (0.1, 0.1, 0.11, 1.0)
	tri(ring(0.06, 0.05, a0), ring(0.06, RIM - 0.02, a0), ring(0.06, RIM - 0.02, a1), 'chrome', col)
	tri(ring(0.06, 0.05, a0), ring(0.06, RIM - 0.02, a1), ring(0.06, 0.05, a1), 'chrome', col)
	tri((0.075, 0.0, 0.0), ring(0.07, 0.05, a0), ring(0.07, 0.05, a1), 'chrome', ALLOY)
json.dump(far, open(OUT.replace('.json', '_far.json'), 'w'), separators=(',', ':'))
print('far wheel: %d triangles' % (len(far["indices"]) // 3))
