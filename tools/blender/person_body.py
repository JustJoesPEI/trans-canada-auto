# The game's people, modelled in Blender the way the cars are: the
# reference pair (an Islander in his forties in a flannel shirt, jeans,
# work boots and a ball cap, and a woman in her thirties in a puffer
# jacket, leggings and sneakers), for Joe to approve before everyone else
# is brought to them.
#
#   python3 -I tools/blender/person_body.py man data/people/man.json
#   python3 -I tools/blender/person_body.py woman data/people/woman.json
#
# Needs Blender's Python module (pip install --target DIR bpy; DIR in
# BPY_PATH, or /tmp/bpyenv/lib). BodyBuilder reads what it writes (see
# BodyBuilder._handmade): every vertex's place, normal, bones and weights,
# and its slot (skin, hair, top, the top's trim, bottom, shoes, sole, hat,
# the face's parts) with a shade, which the game colours from the
# person's look and outfit, so one model dresses a crowd.
#
# The look is the cars' (docs/style.md, Joe 2026-11-30): smooth forms
# with crisp creases where real things have edges. Every garment is a
# shell with a real hem: it ends in a lip that turns under, creased, the
# way a car's panel ends at its shut line. Collars, cuffs, plackets,
# pockets, the puffer's baffles, the cap's brim and the soles are their
# own pieces laid on, like a car's trim. Under the clothes there's no
# body (docs/models.md rule 10). One face, the brand, on everyone:
# level brows, a heavy upper lid, a straight mouth.
#
# Standard adult proportions until Joe's photos correct them: a 1.75 m
# person in a relaxed A-pose, facing -z, feet at y = 0, on the game's
# skeleton (BodyBuilder.BONES); the game scales it to each person's
# height. Every number is a placed point, not a rule.
import json
import math
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh
from mathutils import Vector

WHO = sys.argv[1] if len(sys.argv) > 1 else 'man'
OUT = sys.argv[2] if len(sys.argv) > 2 else '/tmp/%s.json' % WHO
WOMAN = WHO == 'woman'
# Her shoulders are narrower: the arm joints come in (the game's `build`).
BUILD = 0.92 if WOMAN else 1.0

# The game's bones (BodyBuilder.BONES), in order.
HIPS, SPINE, CHEST, NECK, HEAD = 0, 1, 2, 3, 4
UPPER_LEG_L, LOWER_LEG_L, FOOT_L, UPPER_LEG_R, LOWER_LEG_R, FOOT_R = 5, 6, 7, 8, 9, 10
UPPER_ARM_L, LOWER_ARM_L, HAND_L, UPPER_ARM_R, LOWER_ARM_R, HAND_R = 11, 12, 13, 14, 15, 16

SLOTS = ['skin', 'lip', 'hair', 'brow', 'eye', 'iris', 'lash', 'top', 'top_trim', 'top_dark',
	'bottom', 'bottom_trim', 'shoes', 'sole', 'hat', 'hat_trim']

V = Vector
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))


def joint(y_or_vec):
	return V(y_or_vec)


# --- shapes ------------------------------------------------------------------------------

def ring(c, u, v, ru, rneg, rpos, n, sq=2.0, sq_neg=None, phase=0.0, fn=None):
	"""A closed ring of n points round c: u across (half width ru), v along
	the other way (rneg on the -v side, rpos on the +v side). A
	superellipse: sq 2 is an ellipse, higher is squarer. With v = Z the -v
	side is the front."""
	pts = []
	for i in range(n):
		t = 2.0 * math.pi * i / n + phase
		cu, sv = math.cos(t), math.sin(t)
		s = (sq_neg if (sq_neg and sv < 0.0) else sq)
		e = 2.0 / s
		cu = math.copysign(abs(cu) ** e, cu)
		sv = math.copysign(abs(sv) ** e, sv)
		p = c + u * (cu * ru) + v * (sv * (rneg if sv < 0.0 else rpos))
		if fn:
			p = fn(p, t)
		pts.append(p)
	return pts


def surface_r(rows, y, sq):
	"""Half width, front, back and centre z of a row-described shape at y."""
	if y <= rows[0][0]:
		return rows[0][1:]
	for a, b in zip(rows, rows[1:]):
		if a[0] <= y <= b[0]:
			f = (y - a[0]) / (b[0] - a[0])
			return tuple(a[i] + (b[i] - a[i]) * f for i in range(1, 5))
	return rows[-1][1:]


def front_z(rows, x, y, sq=2.0):
	"""Where the front of a row-described shape is, at (x, y)."""
	hw, rf, rb, zc = surface_r(rows, y, sq)
	q = min(abs(x) / hw, 0.999)
	return zc - rf * (1.0 - q ** sq) ** (1.0 / sq)


# --- pieces ------------------------------------------------------------------------------

PIECES = [] # (object, slot, shade, weigh(p) -> [(bone, w)], smooth angle)


def piece(name, rings, slot, weigh, cap0=False, cap1=False, crease=(), shade=1.0, levels=1, smooth=50.0, flip=False):
	"""Lofts rings into one shell. `crease` lists ring numbers whose loop is
	a hard edge (a hem's fold, a seam), kept crisp through the subdivision."""
	bm = bmesh.new()
	vs = [[bm.verts.new(p) for p in r] for r in rings]
	n = len(rings[0])
	faces = []
	for i in range(len(rings) - 1):
		for j in range(n):
			k = (j + 1) % n
			faces.append(bm.faces.new((vs[i][j], vs[i][k], vs[i + 1][k], vs[i + 1][j])))
	cent = [sum(r, V()) / len(r) for r in rings]
	# Face the side faces out: from the loft's axis through the middle face.
	mid = len(rings) // 2 - (1 if len(rings) % 2 == 0 else 0)
	f = faces[mid * n]
	f.normal_update()
	out = f.calc_center_median() - (cent[mid] + cent[mid + 1]) * 0.5
	if (f.normal.dot(out) < 0.0) != flip:
		for f in faces:
			f.normal_flip()
	for cap, i, other in ((cap0, 0, 1), (cap1, len(rings) - 1, len(rings) - 2)):
		if cap:
			cf = bm.faces.new(vs[i])
			cf.normal_update()
			if cf.normal.dot(cent[i] - cent[other]) < 0.0:
				cf.normal_flip()
	cl = bm.edges.layers.float.new('crease_edge')
	bm.edges.ensure_lookup_table()
	for i in crease:
		for j in range(n):
			e = bm.edges.get((vs[i][j], vs[i][(j + 1) % n]))
			if e:
				e[cl] = 1.0
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	ob = bpy.data.objects.new(name, me)
	bpy.context.scene.collection.objects.link(ob)
	if levels > 0:
		m = ob.modifiers.new('sub', 'SUBSURF')
		m.levels = levels
		m.render_levels = levels
		m.use_creases = True
		m.use_limit_surface = False
	PIECES.append((ob, slot, shade, weigh, smooth))
	return ob


# --- weights -----------------------------------------------------------------------------

def chain(segs, blend=0.05):
	"""Weights along a chain of bones: [(bone, start, end)]. A point goes to
	the nearest bone; within `blend` of a joint it's shared with the next,
	half and half at the joint, so the skin bends smoothly."""
	def weigh(p):
		best = None
		for i, (b, a, e) in enumerate(segs):
			d = e - a
			L = d.length
			t = max(0.0, min(L, (p - a).dot(d) / L))
			dist = (p - (a + d * (t / L))).length
			if best is None or dist < best[0] - 1e-6:
				best = (dist, i, t, L)
		_, i, t, L = best
		b = segs[i][0]
		if t < blend and i > 0:
			w = 0.5 + 0.5 * (t / blend)
			return [(b, w), (segs[i - 1][0], 1.0 - w)]
		if L - t < blend and i < len(segs) - 1:
			w = 0.5 + 0.5 * ((L - t) / blend)
			return [(b, w), (segs[i + 1][0], 1.0 - w)]
		return [(b, 1.0)]
	return weigh


def bone_at(b):
	return lambda p: [(b, 1.0)]


# The game's joints (BodyBuilder.BONES at 1.75 m; arms moved by BUILD).
def J(x, y, z=0.0):
	return V((x, y, z))


J_HIPS, J_SPINE, J_CHEST, J_NECK, J_HEAD = J(0, 0.93), J(0, 1.05), J(0, 1.27), J(0, 1.48), J(0, 1.57)
J_TOP = J(0, 1.8)


def arm_joints(s):
	return (J(0.19 * BUILD * s, 1.43), J(0.215 * BUILD * s, 1.155), J(0.228 * BUILD * s, 0.915))


def leg_joints(s):
	return (J(0.095 * s, 0.91), J(0.097 * s, 0.49), J(0.098 * s, 0.085))


def bones_for(s):
	if s > 0:
		return UPPER_ARM_R, LOWER_ARM_R, HAND_R, UPPER_LEG_R, LOWER_LEG_R, FOOT_R
	return UPPER_ARM_L, LOWER_ARM_L, HAND_L, UPPER_LEG_L, LOWER_LEG_L, FOOT_L


TORSO_W = chain([(HIPS, J(0, 0.75), J_SPINE), (SPINE, J_SPINE, J_CHEST), (CHEST, J_CHEST, J_NECK), (NECK, J_NECK, J_HEAD)], 0.06)
HEAD_W = chain([(NECK, J_NECK, J_HEAD), (HEAD, J_HEAD, J_TOP)], 0.035)


def arm_w(s):
	ua, la, h, *_ = bones_for(s)
	S, E, W = arm_joints(s)
	return chain([(ua, S + (S - E) * 0.3, E), (la, E, W), (h, W, W + (W - E) * 0.9)], 0.05)


def leg_w(s):
	*_, ul, ll, ft = bones_for(s)
	H, K, A = leg_joints(s)
	return chain([(ul, H + V((0, 0.2, 0)), K), (ll, K, A), (ft, A, A + V((0, -0.06, -0.2)))], 0.05)


def pelvis_w(p):
	# The seat follows the hips; low at the thighs it goes with the legs,
	# so a stride doesn't open a gap where the legs go in.
	ul = UPPER_LEG_R if p.x > 0 else UPPER_LEG_L
	f = max(0.0, min(1.0, (0.9 - p.y) / 0.08)) * max(0.0, min(1.0, (abs(p.x) - 0.02) / 0.06))
	if f <= 0.0:
		return [(HIPS, 1.0)]
	return [(HIPS, 1.0 - f * 0.6), (ul, f * 0.6)]


# --- the body's shapes, inside the clothes -----------------------------------------------
#
# Rows: y, half width, front, back, centre z. These are the clothes'
# outer surface (a shell with nothing inside).

if WOMAN:
	# A puffer jacket to the hip: baffles stitched every 9 cm, a stand-up
	# collar; under it a woman's shape (bust, waist, hips).
	TORSO = [
		(0.83, 0.176, 0.118, 0.122, 0.0),
		(0.86, 0.178, 0.12, 0.124, 0.0),
		(0.95, 0.176, 0.118, 0.124, 0.0),
		(1.04, 0.166, 0.114, 0.118, 0.0),
		(1.13, 0.168, 0.124, 0.116, 0.0),
		(1.22, 0.178, 0.138, 0.114, 0.0),
		(1.31, 0.186, 0.128, 0.11, 0.0),
		(1.38, 0.19, 0.106, 0.1, 0.0),
		(1.425, 0.184, 0.088, 0.09, 0.0),
		(1.452, 0.15, 0.076, 0.08, 0.004),
		(1.47, 0.1, 0.066, 0.07, 0.008),
		(1.49, 0.072, 0.06, 0.064, 0.01),
	]
	SEAMS = [0.86, 0.95, 1.04, 1.13, 1.22, 1.31, 1.40]
	PELVIS = [(0.79, 0.07, 0.05, 0.06, 0.0), (0.81, 0.13, 0.08, 0.09, 0.0), (0.85, 0.172, 0.094, 0.112, 0.0),
		(0.92, 0.178, 0.098, 0.112, 0.0), (0.99, 0.16, 0.096, 0.1, 0.0)]
	# Leggings: y, half width, front, back (centred on the leg's line).
	LEG = [(0.9, 0.085, 0.085, 0.09), (0.8, 0.082, 0.082, 0.088), (0.66, 0.066, 0.066, 0.07), (0.5, 0.05, 0.05, 0.052),
		(0.38, 0.05, 0.048, 0.06), (0.24, 0.04, 0.04, 0.044), (0.12, 0.032, 0.033, 0.034), (0.095, 0.032, 0.033, 0.034)]
else:
	# A flannel shirt worn open at the neck and untucked, loose on a man's
	# frame: broad at the chest, straight down to the hem.
	TORSO = [
		(0.845, 0.186, 0.12, 0.126, 0.0),
		(0.9, 0.184, 0.118, 0.124, 0.0),
		(1.0, 0.178, 0.114, 0.118, 0.0),
		(1.1, 0.174, 0.114, 0.114, 0.0),
		(1.2, 0.184, 0.122, 0.112, 0.0),
		(1.29, 0.196, 0.122, 0.11, 0.0),
		(1.36, 0.204, 0.11, 0.102, 0.0),
		(1.42, 0.206, 0.094, 0.094, 0.0),
		(1.448, 0.19, 0.084, 0.086, 0.002),
		(1.468, 0.142, 0.074, 0.078, 0.004),
		(1.49, 0.088, 0.062, 0.066, 0.008),
		(1.505, 0.07, 0.058, 0.062, 0.01),
	]
	SEAMS = []
	PELVIS = [(0.79, 0.07, 0.05, 0.06, 0.0), (0.81, 0.13, 0.08, 0.09, 0.0), (0.85, 0.168, 0.094, 0.11, 0.0),
		(0.92, 0.176, 0.102, 0.114, 0.0), (0.99, 0.17, 0.104, 0.11, 0.0)]
	# Straight-leg jeans: they fall straight past the calf and break over the boot.
	LEG = [(0.9, 0.086, 0.086, 0.09), (0.8, 0.082, 0.083, 0.086), (0.65, 0.07, 0.071, 0.073), (0.5, 0.058, 0.06, 0.061),
		(0.38, 0.057, 0.057, 0.062), (0.24, 0.057, 0.057, 0.059), (0.12, 0.059, 0.061, 0.059), (0.075, 0.061, 0.068, 0.059)]

T_SQ = 2.3 # the torso's cross-section, a little squarer than an ellipse
TN = 14 if WOMAN else 16 # points round the torso
LN = 8 if WOMAN else 10 # round a sleeve (the puffer's baffles take more rings)


def torso_rows_dense():
	"""The torso's rings: the rows, with the baffles' bulge between seams."""
	ys = sorted(set([r[0] for r in TORSO] + [s + d for s in SEAMS for d in (0.0, 0.045)] ))
	ys = [y for y in ys if TORSO[0][0] <= y <= TORSO[-1][0]]
	out = []
	for y in ys:
		hw, rf, rb, zc = surface_r(TORSO, y, T_SQ)
		puff = 0.0
		for a, b in zip(SEAMS, SEAMS[1:] + [1.47]):
			if a < y < b:
				puff = 0.013 * math.sin(math.pi * (y - a) / (b - a))
		out.append((y, hw + puff, rf + puff, rb + puff, zc, any(abs(y - s) < 1e-6 for s in SEAMS)))
	return out


def build_torso():
	rows = torso_rows_dense()
	rings, crease = [], []
	# The hem: the shell's edge turns under (a lip 1.5 cm up inside), the
	# fold creased like a panel's edge.
	y0, hw, rf, rb, zc, _ = rows[0]
	rings.append(ring(V((0, y0 + 0.015, zc)), X, Z, hw - 0.008, rf - 0.008, rb - 0.008, TN, T_SQ))
	if WOMAN:
		# The puffer's elastic band at the hem: a flat strip, darker.
		pass
	for i, (y, hw, rf, rb, zc, seam) in enumerate(rows):
		if i == 0:
			crease.append(len(rings))
		if seam:
			crease.append(len(rings))
		rings.append(ring(V((0, y, zc)), X, Z, hw, rf, rb, TN, T_SQ))
	# The neck opening: the edge turns in and down under the collar.
	y, hw, rf, rb, zc, _ = rows[-1]
	crease.append(len(rings) - 1)
	rings.append(ring(V((0, y - 0.012, zc)), X, Z, hw - 0.008, rf - 0.008, rb - 0.008, TN, T_SQ))
	piece('torso', rings, 'top', TORSO_W, crease=crease)
	if WOMAN:
		# The elastic band at the hem, and the stand-up collar.
		band = [ring(V((0, y, 0.0)), X, Z, 0.178 + d, 0.12 + d, 0.124 + d, TN, T_SQ) for y, d in
			((0.828, -0.004), (0.826, 0.003), (0.86, 0.003), (0.862, -0.003))]
		piece('hem_band', band, 'top_trim', TORSO_W, levels=0, smooth=45)
		collar = []
		for y, r, d in ((1.455, 0.074, 0.0), (1.47, 0.078, 0.0), (1.545, 0.07, 0.0), (1.548, 0.064, -0.004), (1.53, 0.06, -0.006)):
			collar.append(ring(V((0, y, 0.012)), X, Z, r + d, r + d - 0.004, r + d + 0.002, TN, 2.0))
		piece('collar', collar, 'top', TORSO_W, levels=0, smooth=45)
		# The zip, down the middle of the front, on the shell.
		zrings = []
		for y in [r[0] for r in rows if r[0] >= 0.835] + [1.545]:
			if y > 1.47:
				z = 0.012 - (0.074 + (0.07 - 0.074) * (y - 1.47) / 0.075) + 0.001
			else:
				hw, rf, rb, zc, _ = next(((r[1], r[2], r[3], r[4], 0) for r in rows if abs(r[0] - y) < 1e-6))
				z = zc - rf - 0.0005
			zrings.append(ring(V((0, y, z)), X, Z, 0.006, 0.0025, 0.002, 6, 4.0))
		piece('zip', zrings, 'top_dark', TORSO_W, cap0=True, cap1=True, levels=0, smooth=30)
	else:
		# The collar: a band round the neck folded down over itself, its
		# points spread at the front where the shirt is open.
		def spread(p, t):
			front = max(0.0, -math.sin(t))
			p.y -= 0.03 * front ** 6
			return p
		collar = [
			ring(V((0, 1.47, 0.012)), X, Z, 0.07, 0.064, 0.068, TN, 2.0),
			ring(V((0, 1.535, 0.014)), X, Z, 0.066, 0.06, 0.066, TN, 2.0),
			ring(V((0, 1.532, 0.014)), X, Z, 0.074, 0.066, 0.072, TN, 2.0),
			ring(V((0, 1.49, 0.012)), X, Z, 0.09, 0.078, 0.08, TN, 2.0, fn=spread),
			ring(V((0, 1.495, 0.012)), X, Z, 0.083, 0.072, 0.074, TN, 2.0, fn=spread),
		]
		piece('collar', collar, 'top', TORSO_W, levels=0, smooth=45)
		# The open neck: skin in a V down to the first button.
		vee = []
		for y, w in ((1.505, 0.03), (1.47, 0.02), (1.44, 0.004)):
			z = front_z(TORSO, 0.0, min(y, 1.49), T_SQ) + 0.002
			vee.append(ring(V((0, y, z)), X, Z, w, 0.003, 0.012, 8, 2.0))
		piece('vee', vee, 'skin', TORSO_W, cap1=True, levels=0, smooth=60)
		# The placket: a raised strip down the front, darker where it folds,
		# with its buttons; two chest pockets with flaps.
		prings = []
		for y in [0.85, 0.9, 1.0, 1.1, 1.2, 1.29, 1.36, 1.43]:
			z = front_z(TORSO, 0.0, y, T_SQ)
			prings.append(ring(V((0.004, y, z - 0.001)), X, Z, 0.016, 0.003, 0.004, 8, 5.0))
		piece('placket', prings, 'top', TORSO_W, cap0=True, cap1=True, levels=0, smooth=35, shade=0.92)
		for y in (0.93, 1.03, 1.13, 1.23, 1.33, 1.41):
			z = front_z(TORSO, 0.0, y, T_SQ) - 0.004
			b = [ring(V((0.004, y, z + d)), X, Y, r, r, r, 6, 2.0) for d, r in ((0.002, 0.0055), (-0.001, 0.0055), (-0.0015, 0.004))]
			piece('button', b, 'top_dark', TORSO_W, cap1=True, levels=0, smooth=60)
		for s in (-1.0, 1.0):
			x = 0.078 * s
			for y0, y1, d, slot, shade in ((1.2, 1.3, 0.004, 'top', 0.93), (1.282, 1.318, 0.009, 'top_trim', 0.72)):
				yc, hy = (y0 + y1) * 0.5, (y1 - y0) * 0.5
				z = front_z(TORSO, x, yc, T_SQ)
				pk = [ring(V((x, yc, z + dz)), X, Y, 0.046, hy, hy, 12, 6.0) for dz in (0.006, -d + 0.001, -d)]
				piece('pocket', pk, slot, TORSO_W, cap1=True, crease=(1,), levels=0, smooth=35, shade=shade)


def build_pelvis():
	rows = PELVIS
	rings = [ring(V((0, y, zc)), X, Z, hw, rf, rb, 16, 2.2) for y, hw, rf, rb, zc in rows]
	piece('pelvis', rings, 'bottom', pelvis_w, cap0=True, levels=0, smooth=60)


def build_leg(s):
	H, K, A = leg_joints(s)
	rings, crease = [], []
	x_at = lambda y: H.x + (A.x - H.x) * (H.y - y) / (H.y - A.y)
	y, hw, rf, rb = LEG[-1]
	for y, hw, rf, rb in LEG:
		rings.append(ring(V((x_at(y), y, 0.0)), X, Z, hw, rf, rb, 10, 2.0))
	# The hem turns under, creased.
	crease.append(len(rings) - 1)
	y, hw, rf, rb = LEG[-1]
	rings.append(ring(V((x_at(y), y + 0.015, 0.0)), X, Z, hw - 0.007, rf - 0.007, rb - 0.007, 10, 2.0))
	if s < 0:
		rings = [list(reversed(r)) for r in rings]
	piece('leg', rings, 'bottom', leg_w(s), crease=crease)


def build_shoe(s):
	_, _, A = leg_joints(s)
	x0 = A.x
	w = leg_w(s)
	if WOMAN:
		# Sneakers: a low upper, a thick white sole with its edge proud.
		upper = [(0.075, 0.034, 0.05, 0.028), (0.055, 0.042, 0.06, 0.042), (0.0, 0.045, 0.066, 0.046),
			(-0.07, 0.047, 0.055, 0.032), (-0.14, 0.046, 0.046, 0.024), (-0.185, 0.04, 0.043, 0.02), (-0.205, 0.026, 0.042, 0.014)]
		sole = [(0.085, 0.034, 0.018, 0.018), (0.07, 0.044, 0.018, 0.018), (0.0, 0.05, 0.018, 0.018), (-0.07, 0.052, 0.017, 0.017),
			(-0.15, 0.05, 0.017, 0.017), (-0.2, 0.042, 0.018, 0.018), (-0.218, 0.026, 0.019, 0.019)]
	else:
		# Work boots: a shaft to above the ankle under the jeans, a full toe,
		# a heavy sole with a heel.
		upper = [(0.075, 0.04, 0.066, 0.04), (0.055, 0.047, 0.078, 0.054), (0.0, 0.05, 0.072, 0.05),
			(-0.07, 0.052, 0.06, 0.036), (-0.14, 0.05, 0.052, 0.028), (-0.19, 0.044, 0.049, 0.024), (-0.21, 0.03, 0.048, 0.018)]
		sole = [(0.088, 0.04, 0.02, 0.02), (0.07, 0.05, 0.02, 0.02), (0.02, 0.054, 0.02, 0.02), (-0.01, 0.054, 0.014, 0.014),
			(-0.08, 0.056, 0.014, 0.014), (-0.16, 0.054, 0.014, 0.014), (-0.205, 0.046, 0.015, 0.015), (-0.225, 0.03, 0.016, 0.016)]
		shaft = []
		for y, r in ((0.12, 0.05), (0.09, 0.051), (0.06, 0.052)):
			shaft.append(ring(V((x0, y, 0.008)), X, Z, r, r, r + 0.004, 12, 2.0))
		if s < 0:
			shaft = [list(reversed(r)) for r in shaft]
		piece('shaft', shaft, 'shoes', w, levels=0, smooth=60)
	toe_out = 0.006 * s
	rings = []
	for z, hw, cy, rv in upper:
		rings.append(ring(V((x0 + toe_out * max(0.0, -z) / 0.2, cy, z)), X, Y, hw, rv, rv, 14, 2.4))
	if s < 0:
		rings = [list(reversed(r)) for r in rings]
	piece('shoe', rings, 'shoes', w, cap0=True, cap1=True, levels=0, smooth=60)
	srings = []
	for z, hw, cy, rv in sole:
		srings.append(ring(V((x0 + toe_out * max(0.0, -z) / 0.2, cy, z)), X, Y, hw, rv, rv, 12, 6.0))
	if s < 0:
		srings = [list(reversed(r)) for r in srings]
	piece('sole', srings, 'sole', w, cap0=True, cap1=True, levels=0, smooth=40)


def arm_frame(s, t):
	"""Centre and axes of the arm at t metres down from the shoulder joint."""
	S, E, W = arm_joints(s)
	L1 = (E - S).length
	if t <= L1:
		a = (E - S).normalized()
		c = S + a * t
	else:
		a = (W - E).normalized()
		c = E + a * (t - L1)
	u = V((-a.y, a.x, 0.0)) * (1.0 if s > 0 else -1.0)
	if u.x * s < 0:
		u = -u
	return c, a, u


def build_arm(s):
	w = arm_w(s)
	if WOMAN:
		# The puffer's sleeve: baffles every 9 cm, an elastic cuff.
		rows = [(-0.012, 0.03, 0.032), (0.0, 0.05, 0.052), (0.03, 0.064, 0.062)]
		seams = [0.04, 0.125, 0.21, 0.295, 0.38, 0.455]
		for a, b in zip(seams, seams[1:]):
			for f in (0.5, 1.0):
				t = a + (b - a) * f
				base = 0.064 - 0.02 * t / 0.45
				rows.append((t, base + (0.011 if f == 0.5 else 0.0), base + (0.011 if f == 0.5 else 0.0)))
		crease_t = seams
		cuff = (0.455, 0.505, 0.038)
	else:
		rows = [(-0.012, 0.03, 0.032), (0.0, 0.05, 0.052), (0.04, 0.059, 0.058), (0.1, 0.058, 0.056), (0.18, 0.055, 0.053),
			(0.276, 0.05, 0.05), (0.38, 0.047, 0.046), (0.47, 0.043, 0.042)]
		crease_t = []
		cuff = (0.47, 0.53, 0.046)
	rings, crease = [], []
	for t, ru, rv in rows:
		c, a, u = arm_frame(s, t)
		if any(abs(t - ct) < 1e-6 for ct in crease_t):
			crease.append(len(rings))
		rings.append(ring(c, u, Z, ru, rv, rv, LN, 2.0))
	# The sleeve's end turns in under the cuff.
	t = rows[-1][0]
	c, a, u = arm_frame(s, t + 0.012)
	rings.append(ring(c, u, Z, rows[-1][1] - 0.008, rows[-1][2] - 0.008, rows[-1][2] - 0.008, LN, 2.0))
	if s < 0:
		rings = [list(reversed(r)) for r in rings]
	piece('sleeve', rings, 'top', w, cap0=True, crease=crease)
	# The cuff: a band, its edge turned under.
	t0, t1, r = cuff
	crings = []
	for t, rr in ((t0, r - 0.006), (t0 + 0.002, r), (t1, r), (t1 - 0.012, r - 0.007)):
		c, a, u = arm_frame(s, t)
		crings.append(ring(c, u, Z, rr, rr, rr, 14, 2.0))
	if s < 0:
		crings = [list(reversed(r)) for r in crings]
	piece('cuff', crings, 'top_trim', w, levels=0, smooth=45)
	build_hand(s, w)


def build_hand(s, w):
	# A relaxed hand, palm to the thigh: the palm and the fingers together,
	# curled a little toward the body, and the thumb forward.
	rows = [(0.5, 0.021, 0.026), (0.54, 0.023, 0.036), (0.6, 0.025, 0.042), (0.635, 0.022, 0.041),
		(0.68, 0.018, 0.038), (0.71, 0.013, 0.032), (0.722, 0.007, 0.02)]
	rings = []
	for t, ru, rv in rows:
		c, a, u = arm_frame(s, t)
		c = c - u * (max(0.0, t - 0.62) * 0.35)
		rings.append(ring(c, u, Z, ru, rv, rv * 0.92, 10, 2.4))
	if s < 0:
		rings = [list(reversed(r)) for r in rings]
	piece('hand', rings, 'skin', w, cap1=True, levels=0, smooth=70)
	c0, a, u = arm_frame(s, 0.55)
	d = (a * 0.75 + V((0, 0, -1)) * 0.55 - u * 0.2).normalized()
	tu = d.cross(u).normalized()
	start = c0 + V((0, 0, -0.026)) - u * 0.004
	trings = []
	for f, r in ((0.0, 0.013), (0.025, 0.012), (0.05, 0.01), (0.062, 0.006)):
		trings.append(ring(start + d * f, u, tu, r, r * 0.85, r * 0.85, 6, 2.0))
	if s < 0:
		trings = [list(reversed(r)) for r in trings]
	piece('thumb', trings, 'skin', w, cap1=True, levels=0, smooth=70)


# --- the head: the brand -----------------------------------------------------------------

if WOMAN:
	HEAD_ROWS = [
		(1.44, 0.05, 0.05, 0.054, 0.012), (1.5, 0.048, 0.048, 0.052, 0.016), (1.535, 0.047, 0.046, 0.048, 0.02),
		(1.552, 0.056, 0.064, 0.068, 0.0), (1.57, 0.064, 0.08, 0.082, -0.01), (1.595, 0.074, 0.092, 0.092, -0.012),
		(1.63, 0.082, 0.098, 0.098, -0.008), (1.665, 0.087, 0.101, 0.101, -0.002), (1.7, 0.089, 0.103, 0.103, 0.002),
		(1.735, 0.085, 0.099, 0.099, 0.006), (1.765, 0.068, 0.082, 0.082, 0.01), (1.781, 0.04, 0.05, 0.05, 0.012),
		(1.787, 0.012, 0.015, 0.015, 0.012),
	]
else:
	HEAD_ROWS = [
		(1.44, 0.056, 0.056, 0.06, 0.01), (1.5, 0.055, 0.055, 0.058, 0.015), (1.535, 0.053, 0.05, 0.052, 0.02),
		(1.552, 0.063, 0.07, 0.072, 0.0), (1.57, 0.072, 0.086, 0.086, -0.012), (1.595, 0.081, 0.096, 0.096, -0.012),
		(1.63, 0.087, 0.101, 0.101, -0.008), (1.665, 0.091, 0.104, 0.104, -0.002), (1.7, 0.093, 0.106, 0.106, 0.002),
		(1.735, 0.088, 0.101, 0.101, 0.006), (1.765, 0.07, 0.084, 0.084, 0.01), (1.783, 0.04, 0.05, 0.05, 0.012),
		(1.789, 0.012, 0.015, 0.015, 0.012),
	]
HN = 28 # points round the head
H_SQF = 2.35 # the face flatter than the back of the head
JAW_SQ = 2.7 if not WOMAN else 2.45 # a squarer jaw


def head_sq(y):
	return JAW_SQ if 1.56 < y < 1.61 else H_SQF


def head_point(y, t, out=0.0):
	"""The head's surface at height y, angle t round it (t as in ring())."""
	hw, rf, rb, zc = surface_r(HEAD_ROWS, y, 2.0)
	cu, sv = math.cos(t), math.sin(t)
	sq = head_sq(y) if sv < 0 else 2.0
	e = 2.0 / sq
	cu = math.copysign(abs(cu) ** e, cu)
	sv = math.copysign(abs(sv) ** e, sv)
	p = V((cu * hw, y, zc + sv * (rf if sv < 0 else rb)))
	if out:
		p += (p - V((0.0, 1.655, 0.004))).normalized() * out
	return p


def face_z(x, y):
	hw, rf, rb, zc = surface_r(HEAD_ROWS, y, 2.0)
	sq = head_sq(y)
	q = min(abs(x) / hw, 0.999)
	return zc - rf * (1.0 - q ** sq) ** (1.0 / sq)


EYE_Y = 1.668
EYE_X = 0.033
MOUTH_Y = 1.612


def sculpt(p, t):
	"""Shapes the face: sockets under the brow, the brow over them, the
	dip under the lower lip, cheekbones."""
	if p.z > -0.04:
		return p
	for sx in (-1.0, 1.0):
		d = math.hypot((p.x - EYE_X * sx) / 0.024, (p.y - EYE_Y) / 0.016)
		if d < 1.0:
			p.z += 0.0075 * (1.0 - d * d)
		d = math.hypot((p.x - 0.036 * sx) / 0.03, (p.y - 1.689) / 0.008)
		if d < 1.0:
			p.z -= 0.003 * (1.0 - d * d)
		d = math.hypot((p.x - 0.055 * sx) / 0.025, (p.y - 1.64) / 0.02)
		if d < 1.0:
			p.z -= 0.003 * (1.0 - d * d)
	d = math.hypot(p.x / 0.022, (p.y - 1.596) / 0.008)
	if d < 1.0:
		p.z += 0.003 * (1.0 - d * d)
	return p


def build_head():
	ys = [r[0] for r in HEAD_ROWS]
	dense = []
	for a, b in zip(ys, ys[1:]):
		dense.append(a)
		if 1.55 <= a < 1.77:
			n = max(1, int(round((b - a) / 0.011)))
			for i in range(1, n):
				dense.append(a + (b - a) * i / n)
	dense.append(ys[-1])
	rings = [[sculpt(head_point(y, 2.0 * math.pi * i / HN), 0) for i in range(HN)] for y in dense]
	piece('head', rings, 'skin', HEAD_W, cap1=True, levels=0, smooth=70)
	features()
	ears()


def disc(name, c, ru, rv, depth, slot, shade=1.0, n=8, sq=2.0, tilt=0.0):
	"""A flat shape laid on the face, facing forward (-z)."""
	u = V((math.cos(tilt), math.sin(tilt), 0))
	v = V((-math.sin(tilt), math.cos(tilt), 0))
	rings = [ring(c + V((0, 0, dz)), u, v, ru * f, rv * f, rv * f, n, sq) for dz, f in ((depth, 0.9), (0.0, 1.0), (-0.0012, 0.75))]
	piece(name, rings, slot, bone_at(HEAD), cap1=True, levels=0, smooth=80, shade=shade)


def features():
	for s in (-1.0, 1.0):
		x = EYE_X * s
		z = face_z(x, EYE_Y) + 0.0075 * 0.4
		disc('eye', V((x, EYE_Y, z)), 0.0118, 0.0062, 0.003, 'eye', n=10)
		disc('iris', V((x + 0.0015 * s, EYE_Y - 0.0006, z - 0.0013)), 0.0056, 0.0056, 0.001, 'iris', n=8)
		# The upper lid: a heavy line across the top of the eye, level, so
		# everyone looks at you the same way.
		disc('lid', V((x, EYE_Y + 0.0045, z - 0.0026)), 0.0128, 0.0026, 0.002, 'lash', n=8, sq=3.0)
		disc('lid', V((x, EYE_Y + 0.0072, z - 0.0016)), 0.0122, 0.0024, 0.002, 'skin', shade=0.93, n=8, sq=3.0)
		# The brow: a level bar of hair, squared off.
		bx = 0.036 * s
		disc('brow', V((bx, 1.6895, face_z(bx, 1.6895) - 0.0025)), 0.0185, 0.0036 if WOMAN else 0.0046, 0.002, 'brow',
			n=8, sq=3.5, tilt=-0.06 * s)
	# The nose: a ridge from between the eyes to a tip, the nostrils under.
	rings = []
	for y, ru, rf, rb in ((1.672, 0.006, 0.002, 0.008), (1.66, 0.0085, 0.006, 0.01), (1.646, 0.011, 0.012, 0.012),
			(1.636, 0.0135, 0.017, 0.014), (1.63, 0.0125, 0.014, 0.014), (1.6255, 0.008, 0.007, 0.012)):
		z = face_z(0.0, y)
		rings.append(ring(V((0, y, z + 0.003)), X, Z, ru, rf, rb, 10, 2.0, sq_neg=1.6))
	piece('nose', rings, 'skin', bone_at(HEAD), cap0=True, cap1=True, levels=0, smooth=75)
	for s in (-1.0, 1.0):
		disc('nostril', V((0.0065 * s, 1.6275, face_z(0, 1.63) - 0.008)), 0.0035, 0.002, 0.001, 'lash', shade=1.0, n=6)
	# The mouth: straight, closed, the line between the lips darker.
	zm = face_z(0.0, MOUTH_Y)
	disc('lip', V((0, MOUTH_Y + 0.0035, zm - 0.0005)), 0.02, 0.0036, 0.003, 'lip', n=10, sq=2.6)
	disc('lip', V((0, MOUTH_Y - 0.004, zm - 0.0008)), 0.0165, 0.0048, 0.003, 'lip', shade=1.08, n=10, sq=2.4)
	disc('mouth', V((0, MOUTH_Y, zm - 0.0018)), 0.0195, 0.0011, 0.002, 'lash', n=8, sq=3.0)


def ears():
	for s in (-1.0, 1.0):
		x = 0.091 * s if not WOMAN else 0.087 * s
		rings = [ring(V((x + dx * s, 1.656, 0.008)), Z, Y, rz, ry, ry, 8, 2.0) for dx, rz, ry in
			((-0.004, 0.012, 0.022), (0.004, 0.016, 0.027), (0.009, 0.013, 0.024))]
		if s < 0:
			rings = [list(reversed(r)) for r in rings]
		piece('ear', rings, 'skin', bone_at(HEAD), cap1=True, levels=0, smooth=70, shade=0.96)


def around(t):
	"""0 at the face, pi at the back."""
	return abs(math.atan2(math.cos(t), -math.sin(t)))


def hairline(t):
	a = around(t)
	if a < 0.55:
		return 1.712
	if a < 1.15:
		return 1.712 + (1.672 - 1.712) * (a - 0.55) / 0.6
	return 1.672 + (1.6 - 1.672) * min(1.0, (a - 1.15) / 1.15)


def capline(t):
	# A ball cap: low at the forehead, round the crown, lower at the back.
	a = around(t)
	return 1.716 - 0.03 * (a / math.pi)


def build_hair():
	N = HN
	ts = [2.0 * math.pi * i / N for i in range(N)]
	if WOMAN:
		# A bob to the jaw at the sides and the collar behind, a side part,
		# the face open. Below the widest part of the skull the hair falls
		# straight.
		def bottom(t):
			a = around(t)
			if a < 0.62:
				return hairline(t)
			if a < 1.2:
				return 1.62 + (hairline(t) - 1.62) * (1.2 - a) / 0.58
			return 1.62 + (1.5 - 1.62) * min(1.0, (a - 1.2) / 1.0)

		def point(y, t, out):
			p = head_point(min(y, 1.786), t)
			if y < 1.705:
				w = head_point(1.705, t)
				# Hang from the widest ring, a little fuller toward the ends.
				p = V((w.x * (1.0 + (1.705 - y) * 0.5), y, w.z * (1.0 + (1.705 - y) * 0.3)))
			return p + (p - V((0.0, p.y if y < 1.705 else 1.655, 0.004))).normalized() * out
		fr = [0.0, 0.08, 0.25, 0.45, 0.65, 0.82, 0.93]
		rings = []
		for i, f in enumerate(fr):
			r = []
			for t in ts:
				b = bottom(t)
				y = b + (1.786 - b) * f
				out = 0.004 if i == 0 else 0.016 + 0.004 * f
				p = point(y, t, out)
				if i == 0:
					p = point(b, t, 0.011)
					p.y += 0.008
				r.append(p)
			rings.append(r)
		piece('hair', rings, 'hair', HEAD_W, cap1=True, levels=0, smooth=55)
		return
	top = lambda t: capline(t) + 0.012
	rings = []
	for i, f in enumerate([0.0, 0.0, 0.5, 1.0]):
		r = []
		for t in ts:
			y = hairline(t) + (top(t) - hairline(t)) * f
			out = 0.002 if i == 0 else 0.008
			r.append(head_point(y, t, out))
		rings.append(r)
	# The fade at the back and sides: the hair a close crop over the ears.
	piece('hair', rings, 'hair', HEAD_W, crease=(1,), levels=0, smooth=55)


def build_cap():
	N = HN
	ts = [2.0 * math.pi * i / N for i in range(N)]
	rings = []
	for i, f in enumerate([0.0, 0.0, 0.03, 0.35, 0.62, 0.84, 0.96]):
		r = []
		for t in ts:
			y0 = capline(t)
			y = y0 + (1.79 - y0) * f
			out = 0.009 if i == 0 else 0.014 + 0.004 * f
			p = head_point(min(y, 1.786), t, out)
			if i == 0:
				p = head_point(y0 + 0.004, t, 0.006)
			r.append(p)
		rings.append(r)
	piece('cap', rings, 'hat', HEAD_W, cap1=True, levels=0, smooth=55)
	# The button on top.
	b = [ring(V((0, 1.806 + dy, 0.012)), X, Z, r, r, r, 8, 2.0) for dy, r in ((-0.004, 0.009), (0.0, 0.009), (0.003, 0.005))]
	piece('cap_button', b, 'hat', HEAD_W, cap1=True, levels=0, smooth=70, shade=0.9)
	# The peak: a curved plate out from the forehead, tipped down a touch.
	y0 = capline(1.5 * math.pi) + 0.006
	outline = []
	M = 14
	for i in range(M + 1):
		ph = math.pi * i / M
		x = 0.094 * math.cos(ph)
		zf = face_z(x * 0.95, y0) - 0.004
		outline.append((x, zf - 0.078 * math.sin(ph) ** 0.8))
	for i in range(M - 1, 0, -1):
		ph = math.pi * i / M
		x = 0.094 * math.cos(ph)
		outline.append((x, face_z(x * 0.95, y0) + 0.01))
	def peak(dy):
		pts = []
		for x, z in outline:
			fwd = max(0.0, -(z - face_z(0, y0)))
			curve = 0.012 * (x / 0.094) ** 2 # the sides bent down
			pts.append(V((x, y0 + dy - fwd * 0.18 - curve, z)))
		return pts
	piece('peak', [peak(0.0), peak(0.006)], 'hat_trim', HEAD_W, cap0=True, cap1=True, levels=0, smooth=30)


# --- build it all ------------------------------------------------------------------------

for o in list(bpy.data.objects):
	bpy.data.objects.remove(o)
build_torso()
build_pelvis()
for s in (-1.0, 1.0):
	build_leg(s)
	build_shoe(s)
	build_arm(s)
build_head()
build_hair()
if not WOMAN:
	build_cap()

# --- write it out ------------------------------------------------------------------------

dg = bpy.context.evaluated_depsgraph_get()
# Round the body, for patterns (plaid, stripes) to run on: the angle round
# the limb or the trunk the point is on, as a length. Ten plaid repeats
# (7.5 cm) go round exactly, so the pattern meets itself at the back.
WRAP_R = 10 * 0.075 / (2.0 * math.pi)
ARM_BONES = {UPPER_ARM_L: -1, LOWER_ARM_L: -1, HAND_L: -1, UPPER_ARM_R: 1, LOWER_ARM_R: 1, HAND_R: 1}
LEG_BONES = {UPPER_LEG_L: -1, LOWER_LEG_L: -1, FOOT_L: -1, UPPER_LEG_R: 1, LOWER_LEG_R: 1, FOOT_R: 1}


def wrap(p, bone):
	cx = 0.0
	if bone in ARM_BONES:
		S, E, W = arm_joints(ARM_BONES[bone])
		cx = S.x + (W.x - S.x) * max(0.0, min(1.0, (S.y - p.y) / (S.y - W.y)))
	elif bone in LEG_BONES:
		cx = 0.096 * LEG_BONES[bone]
	return round(math.atan2(p.x - cx, -p.z) * WRAP_R, 4)


out = {"who": WHO, "build": BUILD, "slots": SLOTS, "verts": [], "normals": [], "bones": [], "weights": [], "wrap": [],
	"slot": [], "shade": [], "indices": []}
index = {}
tris = 0
COUNT = {}
for ob, slot, shade, weigh, smooth in PIECES:
	me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
	bm = bmesh.new()
	bm.from_mesh(me)
	bmesh.ops.triangulate(bm, faces=bm.faces, quad_method='BEAUTY', ngon_method='EAR_CLIP')
	bm.normal_update()
	cos_lim = math.cos(math.radians(smooth))
	si = SLOTS.index(slot)
	COUNT[ob.name.split('.')[0]] = COUNT.get(ob.name.split('.')[0], 0) + len(bm.faces)
	for f in bm.faces:
		ids = []
		for v in f.verts:
			# Smooth across soft curves, hard across creases and hems: the
			# corner's normal averages the faces round it that aren't
			# turned too far from this one.
			n = V()
			for g in v.link_faces:
				if g.normal.dot(f.normal) >= cos_lim:
					n += g.normal * g.calc_area()
			n = n.normalized() if n.length > 1e-9 else f.normal
			key = (round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5), round(n.x, 3), round(n.y, 3), round(n.z, 3), si, shade)
			if key not in index:
				index[key] = len(out["slot"])
				out["verts"] += [round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5)]
				out["normals"] += [round(n.x, 3), round(n.y, 3), round(n.z, 3)]
				ws = sorted(weigh(v.co), key=lambda bw: -bw[1])[:4]
				tot = sum(w for _, w in ws)
				ws = [(b, w / tot) for b, w in ws] + [(0, 0.0)] * (4 - len(ws))
				out["bones"] += [b for b, _ in ws]
				out["weights"] += [round(w, 4) for _, w in ws]
				out["wrap"].append(wrap(v.co, ws[0][0]))
				out["slot"].append(si)
				out["shade"].append(shade)
			ids.append(index[key])
		# Godot's front faces wind the other way round from Blender's.
		out["indices"] += [ids[0], ids[2], ids[1]]
		tris += 1
	bm.free()
os.makedirs(os.path.dirname(OUT) or '.', exist_ok=True)
json.dump(out, open(OUT, 'w'), separators=(',', ':'))
print('%s: %d triangles, %d vertices' % (WHO, tris, len(out["slot"])))
if '--count' in sys.argv:
	print(sorted(COUNT.items(), key=lambda kv: -kv[1]))
