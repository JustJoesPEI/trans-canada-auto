exec(open('/tmp/bl/common.py').read())
import random

OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else '/tmp/bl/officer.json'
TRI_TARGET = 6200

clear()
scene = bpy.context.scene
ob, J, S = load_mh(("body",))
eyes, _, _ = load_mh(("helper-l-eye", "helper-r-eye"))
eyes.name = "eyes"

# --- a little more weight and muscle (MakeHuman CC0 targets) -----------------------------
def target(obj, name, w):
	"""Adds a MakeHuman .target (vertex index, dx dy dz in its own units) at
	weight w. The object holds the body group only, so map the indices."""
	path = '/tmp/mh/t/%s.target' % name
	used = []
	g = None
	for line in open('/tmp/mh/base.obj'):
		pass
	return

# The base mesh is an average adult; leave it (round three's straight face
# goes on top), the build comes from the clothes.

# --- the armature: our 17 bones, at MakeHuman's joints ------------------------------------
MH = {"hips": ("pelvis", "spine-3"), "spine": ("spine-3", "spine-1"), "chest": ("spine-1", "neck"),
	"neck": ("neck", "head"), "head": ("head", None),
	"upper_leg.L": ("l-upper-leg", "l-knee"), "lower_leg.L": ("l-knee", "l-ankle"), "foot.L": ("l-ankle", None),
	"upper_leg.R": ("r-upper-leg", "r-knee"), "lower_leg.R": ("r-knee", "r-ankle"), "foot.R": ("r-ankle", None),
	"upper_arm.L": ("l-shoulder", "l-elbow"), "lower_arm.L": ("l-elbow", "l-hand"), "hand.L": ("l-hand", "l-finger-3-4"),
	"upper_arm.R": ("r-shoulder", "r-elbow"), "lower_arm.R": ("r-elbow", "r-hand"), "hand.R": ("r-hand", "r-finger-3-4")}

def mh_tail(name):
	h, t = MH[name]
	if t is not None:
		return J[t]
	if name == "head":
		return J["head"] + Vector((0, 0.17, 0))
	side = -1 if name.endswith(".L") else 1
	return J[h] + Vector((0, -0.05, -0.14))

def our_head(i):
	return Vector(BONES[i][2])

def our_tail(i):
	name = BONES[i][0]
	if name in TAILS:
		return Vector(TAILS[name])
	for j, b in enumerate(BONES):
		if b[1] == i and not b[0].startswith(("upper_leg", "upper_arm")):
			return Vector(b[2])
	return Vector(BONES[i][2]) + Vector((0, 0.1, 0))

arm_data = bpy.data.armatures.new('rig')
rig = bpy.data.objects.new('rig', arm_data)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
ebs = []
for i, b in enumerate(BONES):
	eb = arm_data.edit_bones.new(b[0])
	eb.head = J[MH[b[0]][0]]
	eb.tail = mh_tail(b[0])
	eb.inherit_scale = 'NONE'
	if b[1] >= 0:
		eb.parent = ebs[b[1]]
	ebs.append(eb)
bpy.ops.object.mode_set(mode='OBJECT')

# The eyes ride on the head bone.
eg0 = eyes.vertex_groups.new(name="head")
eg0.add(list(range(len(eyes.data.vertices))), 1.0, 'REPLACE')
em0 = eyes.modifiers.new('arm', 'ARMATURE')
em0.object = rig
# Automatic (heat) weights.
for o in bpy.context.view_layer.objects:
	o.select_set(False)
ob.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
print('weights:', len(ob.vertex_groups), 'groups')

# --- pose it onto our skeleton, and make that its shape ----------------------------------
bpy.ops.object.mode_set(mode='POSE')
for i, b in enumerate(BONES):
	pb = rig.pose.bones[b[0]]
	bone = rig.data.bones[b[0]]
	rh = bone.head_local
	rt = bone.tail_local
	th = our_head(i)
	tt = our_tail(i)
	q = (rt - rh).normalized().rotation_difference((tt - th).normalized())
	sy = (tt - th).length / max((rt - rh).length, 1e-6)
	m = Matrix.Translation(th) @ q.to_matrix().to_4x4() @ bone.matrix_local.to_3x3().to_4x4() @ Matrix.Diagonal((1.0, sy, 1.0, 1.0))
	pb.matrix = m
	bpy.context.view_layer.update()
bpy.ops.object.mode_set(mode='OBJECT')
bpy.context.view_layer.objects.active = ob
for mod in ob.modifiers:
	if mod.type == 'ARMATURE':
		bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.context.view_layer.objects.active = eyes
bpy.ops.object.modifier_apply(modifier='arm')

# --- simplify to budget ------------------------------------------------------------------
def tris(o):
	return sum(len(p.vertices) - 2 for p in o.data.polygons)
# The face keeps its detail: a "keep" group over the face, decimated least
# (the modifier decimates high weights most, so it's inverted).
keep = ob.vertex_groups.new(name="keep")
hg = ob.vertex_groups["head"].index
face_ids = []
for v in ob.data.vertices:
	w = 0.0
	for g in v.groups:
		if g.group == hg:
			w = g.weight
	if w > 0.5 and v.co.z < -0.02 and 1.5 < v.co.y < 1.7:
		face_ids.append(v.index)
keep.add(face_ids, 1.0, 'REPLACE')
dec = ob.modifiers.new('dec', 'DECIMATE')
dec.vertex_group = "keep"
dec.invert_vertex_group = True
dec.vertex_group_factor = 6.0
dec.use_symmetry = True
dec.symmetry_axis = 'X'
lo, hi = 0.02, 1.0
for it in range(14):
	dec.ratio = (lo + hi) * 0.5
	dg = bpy.context.evaluated_depsgraph_get()
	n = sum(len(p.vertices) - 2 for p in ob.evaluated_get(dg).data.polygons)
	if n > TRI_TARGET:
		hi = dec.ratio
	else:
		lo = dec.ratio
dec.ratio = lo
bpy.context.view_layer.objects.active = ob
bpy.ops.object.modifier_apply(modifier='dec')
ob.vertex_groups.remove(ob.vertex_groups["keep"])
print('max y after decimate', max(v.co.y for v in ob.data.vertices))
print('body tris', tris(ob), 'eye tris', tris(eyes))

# --- the officer: colours and cloth by region ---------------------------------------------
SKIN = (0.87, 0.69, 0.57)
HAIR = (0.33, 0.21, 0.12)
SHIRT = (0.08, 0.09, 0.15)
PANTS = (0.06, 0.07, 0.12)
VEST = (0.045, 0.045, 0.05)
BOOT = (0.035, 0.035, 0.04)
BELT = (0.03, 0.03, 0.032)

me = ob.data
gi = {g.index: g.name for g in ob.vertex_groups}
def main_bone(v):
	best = None; bw = -1
	for g in v.groups:
		if g.weight > bw:
			bw = g.weight; best = gi[g.group]
	return best or "hips"
bm = bmesh.new()
bm.from_mesh(me)
bm.verts.ensure_lookup_table()
bm.normal_update()
cols = {}
push = {}
_ev = [v.co for v in eyes.data.vertices if v.co.x < 0]
EYE = sum(_ev, Vector()) / len(_ev)
print('eye centre', EYE)
for v in bm.verts:
	p = v.co
	b = main_bone(me.vertices[v.index])
	col = SKIN; d = 0.0
	torso = b in ("hips", "spine", "chest")
	arm = b.startswith(("upper_arm", "lower_arm"))
	if b in ("head", "neck") or b.startswith("hand"):
		col = SKIN
		if b == "neck" and p.y < 1.5:
			col = SHIRT; d = 0.006
	elif arm or torso:
		col = SHIRT; d = 0.006
		if b.startswith("lower_arm") and (p - Vector(BONES[13 if p.x < 0 else 16][2])).length < 0.04:
			col = SHIRT; d = 0.008 # the cuff
		if torso and 1.0 < p.y < 1.43:
			col = VEST; d = 0.024
		if torso and 0.945 < p.y < 1.0:
			col = BELT; d = 0.02
		if torso and p.y < 0.945:
			col = PANTS; d = 0.007
	if b.startswith(("upper_leg", "lower_leg")):
		col = PANTS; d = 0.008
	if b.startswith("foot") or p.y < 0.17:
		col = BOOT; d = 0.012
	# Hair: above a hairline round the head.
	if b == "head":
		around = math.atan2(abs(p.x), -p.z) # 0 at the face
		line = 1.705 - 0.05 * min(1.0, max(0.0, (around - 0.6) / 1.6))
		if around > 2.2:
			line = 1.64
		if p.y > line:
			col = HAIR; d = 0.007
		# The straight face: level, heavy brows, and a dark lash line along
		# each upper lid.
		ex = abs(p.x) - abs(EYE.x)
		if p.z < -0.07 and abs(ex) < 0.024 and EYE.y + 0.014 < p.y < EYE.y + 0.026:
			col = (HAIR[0] * 0.45, HAIR[1] * 0.45, HAIR[2] * 0.45); d = 0.003
		elif p.z < -0.07 and abs(ex) < 0.016 and EYE.y + 0.002 < p.y < EYE.y + 0.0075:
			col = (0.05, 0.035, 0.03)
		# Lips a shade warmer.
		if p.z < -0.08 and abs(p.x) < 0.024 and 1.583 < p.y < 1.598:
			col = (0.62, 0.38, 0.35)
	cols[v.index] = col
	push[v.index] = d
# Cloth: smooth the body's anatomy away under the clothes (more for the
# boots, which become one shape), keeping the volume, then push it out by
# the cloth's thickness.
# Taubin smoothing (a step in, then a slightly bigger step out): takes
# out the small shapes without shrinking the whole.
def taubin(sel, its, lam=0.5, mu=-0.53):
	for it in range(its):
		for f in (lam, mu):
			moves = {}
			for v in sel:
				nb = [e.other_vert(v).co for e in v.link_edges]
				if nb:
					avg = sum(nb, Vector()) / len(nb)
					moves[v] = (avg - v.co) * f
			for v, m in moves.items():
				v.co += m
cloth_v = [v for v in bm.verts if push[v.index] > 0.0 and cols[v.index] != BOOT and main_bone(me.vertices[v.index]) != "head"]
boot_v = [v for v in bm.verts if cols[v.index] == BOOT]
taubin(cloth_v, 10)
taubin(boot_v, 25)
bm.normal_update()
for v in bm.verts:
	d = push[v.index]
	if cols[v.index] == BOOT:
		d = 0.016
		if v.co.y < 0.03:
			cols[v.index] = (0.015, 0.015, 0.017) # the sole
	v.co += v.normal * d
bm.to_mesh(me)
bm.free()
ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
for i, c in cols.items():
	ca.data[i].color = (c[0], c[1], c[2], 1.0)
me.color_attributes.active_color = ca

# Eyes: white, an iris and pupil facing forward.
em = eyes.data
eca = em.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
centres = {}
for v in em.vertices:
	side = 'L' if v.co.x < 0 else 'R'
	centres.setdefault(side, []).append(v.co.copy())
cen = {s: sum(vs, Vector()) / len(vs) for s, vs in centres.items()}
for v in em.vertices:
	c = cen['L' if v.co.x < 0 else 'R']
	dvec = (v.co - c).normalized()
	f = -dvec.z # forward
	col = (0.92, 0.91, 0.87)
	if f > 0.86:
		col = (0.28, 0.18, 0.1)
	if f > 0.96:
		col = (0.02, 0.02, 0.02)
	eca.data[v.index].color = (col[0], col[1], col[2], 1.0)
em.color_attributes.active_color = eca

# --- the cap and the lettering (real geometry, in the game's type) -------------------------
def add_obj(o, bone, col):
	for oo in bpy.context.view_layer.objects:
		oo.select_set(False)
	o.select_set(True)
	bpy.context.view_layer.objects.active = o
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	m = o.data
	c = m.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
	for i in range(len(m.vertices)):
		c.data[i].color = (col[0], col[1], col[2], 1.0)
	m.color_attributes.active_color = c
	g = o.vertex_groups.new(name=bone)
	g.add(list(range(len(m.vertices))), 1.0, 'REPLACE')
	return o

def text_mesh(s, size, extrude, at, rot, col, bone):
	cu = bpy.data.curves.new('t', 'FONT')
	cu.body = s
	cu.font = bpy.data.fonts.load('/home/user/trans-canada-auto/branding/fonts/LiberationSans-Bold.ttf')
	cu.size = size
	cu.extrude = extrude
	cu.resolution_u = 2
	cu.align_x = 'CENTER'
	cu.align_y = 'CENTER'
	t = bpy.data.objects.new('t', cu)
	scene.collection.objects.link(t)
	t.location = at
	t.rotation_euler = rot
	bpy.context.view_layer.update()
	dg = bpy.context.evaluated_depsgraph_get()
	me2 = bpy.data.meshes.new_from_object(t.evaluated_get(dg))
	o = bpy.data.objects.new('tm', me2)
	scene.collection.objects.link(o)
	o.matrix_world = t.matrix_world
	bpy.data.objects.remove(t)
	bpy.context.view_layer.objects.active = o
	o.select_set(True)
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	return add_obj(o, bone, col)

# The head's size, from the fitted mesh.
hv = [v.co for v in me.vertices if main_bone(v) == "head"]
hc = sum(hv, Vector()) / len(hv)
hy = max(v.y for v in hv)
hw = max(abs(v.x) for v in hv if v.y > 1.69)
hd = max(v.z for v in hv) - min(v.z for v in hv)
bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=12, radius=1.0, location=(0, 0, 0))
cap = bpy.context.active_object
bm = bmesh.new(); bm.from_mesh(cap.data)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.05], context='VERTS')
bm.to_mesh(cap.data); bm.free()
cap.scale = (hw + 0.016, hd * 0.5 + 0.016, (hy - 1.67) + 0.03)
cap.rotation_euler = (-math.pi * 0.5, 0, 0)
cap.location = (0, 1.675, hc.z + 0.004)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
add_obj(cap, "head", (0.06, 0.07, 0.13))
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=1.0, depth=0.008, location=(0, 0, 0))
brim = bpy.context.active_object
bm = bmesh.new(); bm.from_mesh(brim.data)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > 0.25], context='VERTS')
bm.to_mesh(brim.data); bm.free()
brim.scale = (hw * 0.95, 0.075 / 1.0, 1.0)
brim.rotation_euler = (math.pi * 0.5 + 0.12, 0, 0)
brim.location = (0, 1.684, hc.z - hd * 0.36)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
add_obj(brim, "head", (0.04, 0.045, 0.08))
text_mesh("POLICE", 0.034, 0.0015, (0, 1.735, hc.z - hd * 0.53), (-0.35, math.pi, 0), (0.92, 0.92, 0.9), "head")
# The vest: POLICE across the back, a badge, a name tape, the radio.
_c = {}
for v in me.vertices:
	b = main_bone(v)
	_c.setdefault(b, [9, -9])
	_c[b][0] = min(_c[b][0], v.co.y); _c[b][1] = max(_c[b][1], v.co.y)
print({k: (round(a, 2), round(b, 2)) for k, (a, b) in _c.items()})
back_z = max([v.co.z for v in me.vertices if abs(v.co.x) < 0.1 and 1.22 < v.co.y < 1.34] + [0.08])
text_mesh("POLICE", 0.085, 0.002, (0, 1.29, back_z + 0.003), (0, 0, 0), (0.93, 0.93, 0.9), "chest")
front_z = min([v.co.z for v in me.vertices if abs(v.co.x - 0.09) < 0.05 and 1.3 < v.co.y < 1.38] + [-0.1])
bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.022, depth=0.006, location=(0.085, 1.345, front_z - 0.002))
add_obj(bpy.context.active_object, "chest", (0.85, 0.68, 0.25))
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.085, 1.35, front_z - 0.002))
nt = bpy.context.active_object
nt.scale = (0.08, 0.018, 0.004)
add_obj(nt, "chest", (0.75, 0.75, 0.72))
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.11, 1.405, front_z - 0.01))
rd = bpy.context.active_object
rd.scale = (0.035, 0.06, 0.02)
add_obj(rd, "chest", (0.03, 0.03, 0.035))
# Belt kit: holster, pouches.
belt_r = max([abs(v.co.x) for v in me.vertices if main_bone(v) in ("hips", "spine") and 0.94 < v.co.y < 1.0] + [0.17])
for x, s in [(belt_r + 0.01, (0.045, 0.13, 0.07)), (-belt_r - 0.005, (0.03, 0.06, 0.05)), (0.0, (0.06, 0.035, 0.02))]:
	bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0.95, 0.0 if x != 0.0 else -0.12))
	o = bpy.context.active_object
	o.scale = s
	bev = o.modifiers.new('b', 'BEVEL'); bev.width = 0.008; bev.segments = 2
	bpy.ops.object.modifier_apply(modifier='b')
	add_obj(o, "hips", (0.03, 0.03, 0.032) if x != 0.0 else (0.7, 0.7, 0.68))

# --- bake ambient occlusion into the colours ----------------------------------------------
parts = [o for o in scene.objects if o.type == 'MESH']
for o in parts:
	for f in o.data.polygons:
		f.use_smooth = True
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 48
mat = bpy.data.materials.new('bake')
mat.use_nodes = True
for o in parts:
	o.data.materials.clear()
	o.data.materials.append(mat)
	ao = o.data.color_attributes.new('AO', 'FLOAT_COLOR', 'POINT')
	o.data.color_attributes.active_color = ao
for o in bpy.context.view_layer.objects:
	o.select_set(False)
for o in parts:
	o.select_set(True)
bpy.context.view_layer.objects.active = ob
scene.render.bake.target = 'VERTEX_COLORS'
r = bpy.ops.object.bake(type='AO')
aov = [d.color[0] for d in ob.data.color_attributes['AO'].data]
print('baked AO', r, min(aov), max(aov), sum(aov) / len(aov))

# --- export for Godot ---------------------------------------------------------------------
names = [b[0] for b in BONES]
out = {"verts": [], "normals": [], "colors": [], "bones": [], "weights": [], "indices": []}
for o in parts:
	dg = bpy.context.evaluated_depsgraph_get()
	m = o.data
	bm = bmesh.new(); bm.from_mesh(m)
	bmesh.ops.triangulate(bm, faces=bm.faces)
	bm.to_mesh(m); bm.free()
	m.calc_loop_triangles() if hasattr(m, 'calc_loop_triangles') else None
	base = len(out["verts"])
	col = m.color_attributes['Col']
	ao = m.color_attributes['AO']
	gmap = {g.index: names.index(g.name) for g in o.vertex_groups if g.name in names}
	for v in m.vertices:
		c = col.data[v.index].color
		a = ao.data[v.index].color[0]
		k = 0.5 + 0.5 * a
		out["verts"] += [v.co.x, v.co.y, v.co.z]
		out["normals"] += [v.normal.x, v.normal.y, v.normal.z]
		out["colors"] += [c[0] * k, c[1] * k, c[2] * k]
		gw = sorted([(g.weight, gmap[g.group]) for g in v.groups if g.group in gmap and g.weight > 0.001], reverse=True)[:4]
		tot = sum(w for w, _ in gw) or 1.0
		bi = [b for _, b in gw] + [0] * (4 - len(gw))
		ws = [w / tot for w, _ in gw] + [0.0] * (4 - len(gw))
		if not gw:
			bi = [names.index("head") if o in parts[1:] else 0, 0, 0, 0]; ws = [1.0, 0, 0, 0]
		out["bones"] += bi
		out["weights"] += ws
	for p in m.polygons:
		out["indices"] += [base + p.vertices[0], base + p.vertices[2], base + p.vertices[1]]
print('export verts', len(out["verts"]) // 3, 'tris', len(out["indices"]) // 3)
json.dump(out, open(OUT, 'w'))
